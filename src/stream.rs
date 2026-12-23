//! Lock order: the track map, a track's `st`, then its `path`.
use crate::{paths, ytdlp};
use std::collections::HashMap;
use std::fs::{self, File};
use std::io::{Read, Seek, SeekFrom, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Condvar, Mutex, OnceLock};
use std::time::{Duration, Instant};

const CHUNK: u64 = 4 * 1024 * 1024;

/// decoder reads waiting for bytes
static WAITING: AtomicUsize = AtomicUsize::new(0);

pub fn waiting() -> bool {
    WAITING.load(Ordering::Relaxed) > 0
}

fn in_use(p: &Path) -> bool {
    tracks().lock().unwrap().values().any(|t| {
        // the map holds one reference; any other is a user
        let held = Arc::strong_count(t) > 1 || t.st.lock().unwrap().started_only();
        held && *t.path.lock().unwrap() == p
    })
}

/// (bytes, files)
pub fn cache_usage() -> (u64, usize) {
    let Ok(rd) = fs::read_dir(audio_dir()) else { return (0, 0) };
    rd.flatten()
        .filter(|e| e.path().extension().is_some_and(|x| x != "ok"))
        .filter_map(|e| e.metadata().ok())
        .fold((0, 0), |(b, n), m| (b + m.len(), n + 1))
}

/// skips tracks in use; returns bytes freed
pub fn clear_cache() -> u64 {
    let Ok(rd) = fs::read_dir(audio_dir()) else { return 0 };
    let mut freed = 0;
    for e in rd.flatten() {
        let p = e.path();
        let audio = if p.extension().is_some_and(|x| x == "ok") { p.with_extension("") } else { p.clone() };
        if in_use(&audio) {
            continue;
        }
        freed += e.metadata().map(|m| m.len()).unwrap_or(0);
        let _ = fs::remove_file(&p);
    }
    freed
}

#[derive(Default)]
struct State {
    url: String,
    headers: Vec<(String, String)>,
    size: u64,
    ext: String,
    have: u64,
    done: bool,
    started: bool,
    err: Option<String>,
}

impl State {
    fn started_only(&self) -> bool {
        self.started && !self.done
    }
}

pub struct Track {
    vid: String,
    path: Mutex<PathBuf>,
    st: Mutex<State>,
    cv: Condvar,
}

fn tracks() -> &'static Mutex<HashMap<String, Arc<Track>>> {
    static T: OnceLock<Mutex<HashMap<String, Arc<Track>>>> = OnceLock::new();
    T.get_or_init(Default::default)
}

fn audio_dir() -> PathBuf {
    paths::dir("cache/audio")
}

pub fn safe_id(v: &str) -> bool {
    !v.is_empty() && v.len() <= 20 && v.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'-')
}

pub fn local(path: &str) -> Result<Arc<Track>, String> {
    // a network path makes Windows log in to that server, so only the user's own folders may be on one
    if path.starts_with(['\\', '/']) && !crate::local::folders().iter().any(|f| f.len() > 4 && path.starts_with(f.as_str()) && !path.contains("..")) {
        return Err("error: that file is not in one of your music folders".into());
    }
    let p = PathBuf::from(path);
    let md = fs::metadata(&p).map_err(|e| format!("error: cannot open the file ({e})"))?;
    let ext = p.extension().map(|e| e.to_string_lossy().to_lowercase()).unwrap_or_default();
    let mut st = State::default();
    st.size = md.len();
    st.have = md.len();
    st.done = true;
    st.ext = ext;
    Ok(Arc::new(Track { vid: "local".into(), path: Mutex::new(p), st: Mutex::new(st), cv: Condvar::new() }))
}

impl Track {
    pub fn extension(&self) -> String {
        self.st.lock().unwrap().ext.clone()
    }
}

pub fn cached_ids() -> Vec<String> {
    let mut out = Vec::new();
    if let Ok(rd) = fs::read_dir(audio_dir()) {
        for e in rd.flatten() {
            // "<id>.<ext>.ok" marks a complete download
            let name = e.file_name().to_string_lossy().into_owned();
            let Some(audio) = name.strip_suffix(".ok") else { continue };
            if let Some((id, _)) = audio.rsplit_once('.').filter(|_| audio_dir().join(audio).is_file()) {
                out.push(id.to_string());
            }
        }
    }
    out
}

pub fn prepare(vid: &str) -> Result<Arc<Track>, String> {
    if !safe_id(vid) {
        return Err("bad id".into());
    }
    let t = {
        let mut map = tracks().lock().unwrap();
        // the cache may have been trimmed since
        if map.get(vid).is_some_and(|t| t.st.lock().unwrap().done && !t.path.lock().unwrap().is_file()) {
            map.remove(vid);
        }
        map.entry(vid.to_string())
            .or_insert_with(|| {
                Arc::new(Track {
                    vid: vid.into(),
                    path: Mutex::new(PathBuf::new()),
                    st: Mutex::new(State::default()),
                    cv: Condvar::new(),
                })
            })
            .clone()
    };
    {
        let mut st = t.st.lock().unwrap();
        if st.done || st.started {
            return Ok(t.clone());
        }
        if let Some((p, ext)) = cached(vid) {
            st.size = fs::metadata(&p).map(|m| m.len()).unwrap_or(0);
            st.have = st.size;
            st.ext = ext;
            st.done = true;
            *t.path.lock().unwrap() = p;
            return Ok(t.clone());
        }
        st.started = true;
        st.err = None;
    }
    let fail = |t: &Arc<Track>, e: String| {
        let mut st = t.st.lock().unwrap();
        st.started = false;
        st.err = Some(e.clone());
        t.cv.notify_all();
        e
    };
    let r = resolve_cached(vid).map_err(|e| fail(&t, e))?;
    // ask the server only if yt-dlp gave no size
    let size = if r.size > 0 {
        r.size
    } else {
        let (size, code) = verify(&r).map_err(|e| fail(&t, e))?;
        if size == 0 {
            return Err(fail(&t, format!("Stream refused (HTTP {code})")));
        }
        size
    };
    let path = audio_dir().join(format!("{vid}.{}", if safe_id(&r.ext) { r.ext.as_str() } else { "m4a" }));
    {
        let mut st = t.st.lock().unwrap();
        st.url = r.url;
        st.headers = r.headers;
        st.size = size;
        st.ext = r.ext;
        st.have = 0;
    }
    *t.path.lock().unwrap() = path;
    let t2 = t.clone();
    std::thread::spawn(move || download(t2));
    Ok(t)
}

fn cached(vid: &str) -> Option<(PathBuf, String)> {
    for ext in ["m4a", "webm", "mp4"] {
        let p = audio_dir().join(format!("{vid}.{ext}"));
        if p.is_file() && PathBuf::from(format!("{}.ok", p.display())).is_file() {
            return Some((p, ext.into()));
        }
    }
    None
}

fn req(url: &str, headers: &[(String, String)], range: (u64, u64)) -> Result<ureq::Response, String> {
    let mut r = ureq::get(url).timeout(Duration::from_secs(30));
    for (k, v) in headers {
        if !k.eq_ignore_ascii_case("range") {
            r = r.set(k, v);
        }
    }
    r.set("Range", &format!("bytes={}-{}", range.0, range.1))
        .call()
        .map_err(|e| e.to_string())
}

fn verify(r: &ytdlp::Resolved) -> Result<(u64, u16), String> {
    let resp = req(&r.url, &r.headers, (0, 1))?;
    let size = resp
        .header("Content-Range")
        .and_then(|c| c.rsplit('/').next())
        .and_then(|s| s.parse().ok())
        .unwrap_or(r.size);
    Ok((size, resp.status()))
}

fn download(t: Arc<Track>) {
    let (mut url, mut headers, size) = {
        let s = t.st.lock().unwrap();
        (s.url.clone(), s.headers.clone(), s.size)
    };
    let path = t.path.lock().unwrap().clone();
    let mut f = match File::create(&path) {
        Ok(f) => f,
        Err(e) => {
            let mut st = t.st.lock().unwrap();
            st.err = Some(format!("Could not write to the song cache: {e}"));
            st.started = false;
            t.cv.notify_all();
            return;
        }
    };
    let mut pos = 0u64;
    let mut tries = 0u64;
    while pos < size {
        let end = (pos + CHUNK).min(size) - 1;
        let from = pos;
        let res = req(&url, &headers, (pos, end)).and_then(|resp| {
            let mut rd = resp.into_reader();
            let mut buf = [0u8; 65536];
            let mut got = 0u64;
            loop {
                let n = rd.read(&mut buf).map_err(|e| e.to_string())?;
                if n == 0 {
                    break;
                }
                f.write_all(&buf[..n]).map_err(|e| e.to_string())?;
                f.flush().ok();
                got += n as u64;
                pos += n as u64;
                t.st.lock().unwrap().have = pos;
                t.cv.notify_all();
            }
            if got == 0 {
                Err("empty reply".to_string())
            } else {
                Ok(())
            }
        });
        if let Err(e) = res {
            // slow but moving is not a failure
            tries = if pos > from { 1 } else { tries + 1 };
            if tries > 4 {
                let mut st = t.st.lock().unwrap();
                st.err = Some(format!("Download failed: {e}"));
                st.started = false;
                t.cv.notify_all();
                let _ = fs::remove_file(&path);
                return;
            }
            std::thread::sleep(Duration::from_millis(600 * tries));
            if tries >= 1 {
                RESOLVED.lock().unwrap().as_mut().map(|m| m.remove(&t.vid));
                if let Ok(r) = resolve_cached(&t.vid) {
                    url = r.url;
                    headers = r.headers;
                }
            }
            let _ = f.seek(SeekFrom::Start(pos));
        }
    }
    let _ = fs::write(format!("{}.ok", path.display()), size.to_string());
    {
        let mut st = t.st.lock().unwrap();
        st.done = true;
        t.cv.notify_all();
    }
    trim();
}

fn trim() {
    let Ok(rd) = fs::read_dir(audio_dir()) else { return };
    let mut files: Vec<_> = rd
        .flatten()
        .filter(|e| e.path().extension().is_some_and(|x| x != "ok"))
        .filter_map(|e| {
            let m = e.metadata().ok()?;
            Some((m.accessed().or(m.modified()).ok()?, m.len(), e.path()))
        })
        .collect();
    let mut total: u64 = files.iter().map(|f| f.1).sum();
    files.sort();
    for (_, len, p) in files {
        if total <= crate::settings::cache_limit_bytes() {
            break;
        }
        if !in_use(&p) {
            let _ = fs::remove_file(&p);
            let _ = fs::remove_file(format!("{}.ok", p.display()));
            total -= len;
        }
    }
}

/// Reads wait for the download, seeks never do.
pub struct GrowingFile {
    t: Arc<Track>,
    file: File,
    pos: u64,
    size: u64,
}

impl GrowingFile {
    pub fn len(&self) -> u64 {
        self.size
    }

    pub fn open(t: &Arc<Track>) -> Result<Self, String> {
        // the download thread creates the file
        let deadline = Instant::now() + Duration::from_secs(70); // a lookup may take 60
        loop {
            let path = t.path.lock().unwrap().clone();
            if path.is_file() {
                let size = t.st.lock().unwrap().size;
                let file = File::open(&path).map_err(|e| e.to_string())?;
                return Ok(GrowingFile { t: t.clone(), file, pos: 0, size });
            }
            if let Some(e) = t.st.lock().unwrap().err.clone() {
                return Err(e);
            }
            if Instant::now() > deadline {
                return Err("The track did not start downloading".into());
            }
            std::thread::sleep(Duration::from_millis(50));
        }
    }
}

impl Read for GrowingFile {
    fn read(&mut self, out: &mut [u8]) -> std::io::Result<usize> {
        if self.pos >= self.size || out.is_empty() {
            return Ok(0);
        }
        let deadline = Instant::now() + Duration::from_secs(30);
        let mut st = self.t.st.lock().unwrap();
        if st.have <= self.pos && !st.done && st.err.is_none() {
            WAITING.fetch_add(1, Ordering::Relaxed);
            while st.have <= self.pos && !st.done && st.err.is_none() && Instant::now() < deadline {
                st = self.t.cv.wait_timeout(st, Duration::from_millis(300)).unwrap().0;
            }
            WAITING.fetch_sub(1, Ordering::Relaxed);
            if st.have <= self.pos && !st.done && st.err.is_none() {
                return Err(std::io::Error::new(std::io::ErrorKind::TimedOut, "stalled"));
            }
        }
        let avail = st.have.saturating_sub(self.pos) as usize;
        drop(st);
        if avail == 0 {
            return Ok(0);
        }
        self.file.seek(SeekFrom::Start(self.pos))?;
        let take = out.len().min(avail);
        let n = self.file.read(&mut out[..take])?;
        self.pos += n as u64;
        Ok(n)
    }
}

impl Seek for GrowingFile {
    fn seek(&mut self, to: SeekFrom) -> std::io::Result<u64> {
        let p = match to {
            SeekFrom::Start(n) => n as i64,
            SeekFrom::End(n) => self.size as i64 + n,
            SeekFrom::Current(n) => self.pos as i64 + n,
        };
        if p < 0 {
            return Err(std::io::Error::new(std::io::ErrorKind::InvalidInput, "seek before start"));
        }
        self.pos = p as u64;
        Ok(self.pos)
    }
}

/// blocks until fully cached
pub fn wait_done(t: &Arc<Track>) -> Result<(PathBuf, String), String> {
    let mut st = t.st.lock().unwrap();
    let deadline = Instant::now() + Duration::from_secs(600);
    while !st.done {
        if let Some(e) = &st.err {
            return Err(e.clone());
        }
        if Instant::now() > deadline {
            return Err("Download timed out".into());
        }
        st = t.cv.wait_timeout(st, Duration::from_millis(500)).unwrap().0;
    }
    Ok((t.path.lock().unwrap().clone(), st.ext.clone()))
}

// resolved URLs, kept 3 hours

static RESOLVED: Mutex<Option<HashMap<String, (ytdlp::Resolved, Instant)>>> = Mutex::new(None);
static INFLIGHT: Mutex<Option<std::collections::HashSet<String>>> = Mutex::new(None);

fn cache_get(vid: &str) -> Option<ytdlp::Resolved> {
    let g = RESOLVED.lock().unwrap();
    g.as_ref()?.get(vid).filter(|(_, at)| at.elapsed() < Duration::from_secs(3 * 3600)).map(|(r, _)| r.clone())
}

/// concurrent callers wait for the first
fn resolve_cached(vid: &str) -> Result<ytdlp::Resolved, String> {
    loop {
        if let Some(r) = cache_get(vid) {
            return Ok(r);
        }
        let mine = INFLIGHT.lock().unwrap().get_or_insert_with(Default::default).insert(vid.to_string());
        if mine {
            let res = ytdlp::resolve(vid);
            INFLIGHT.lock().unwrap().as_mut().map(|s| s.remove(vid));
            if let Ok(r) = &res {
                let mut g = RESOLVED.lock().unwrap();
                let m = g.get_or_insert_with(Default::default);
                if m.len() > 200 {
                    m.clear();
                }
                m.insert(vid.to_string(), (r.clone(), Instant::now()));
            }
            return res;
        }
        std::thread::sleep(Duration::from_millis(40));
    }
}

pub fn prefetch(vid: &str) {
    if !safe_id(vid) || cached(vid).is_some() || cache_get(vid).is_some() {
        return;
    }
    let v = vid.to_string();
    std::thread::spawn(move || {
        let _ = resolve_cached(&v);
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_complete_songs_count_and_a_trimmed_one_is_refetched() {
        let d = audio_dir();
        fs::write(d.join("whole000001.m4a"), b"x").unwrap();
        fs::write(d.join("whole000001.m4a.ok"), b"1").unwrap();
        fs::write(d.join("partial0001.m4a"), b"x").unwrap();
        assert_eq!(cached_ids(), vec!["whole000001".to_string()]);

        let t = prepare("whole000001").unwrap();
        assert!(in_use(&d.join("whole000001.m4a")));
        assert_eq!(clear_cache(), 1, "only the partial file may go while the song is held");
        drop(t);
        clear_cache();
        assert!(cached("whole000001").is_none());
        let stale = tracks().lock().unwrap().get("whole000001").cloned().unwrap();
        assert!(stale.st.lock().unwrap().done && !stale.path.lock().unwrap().is_file());
        let _ = fs::remove_dir_all(&d);
    }
}
