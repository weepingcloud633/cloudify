use crate::paths;
use serde_json::Value;
use sha2::{Digest, Sha256};
use std::io::Read;
use std::os::windows::process::CommandExt;
use std::path::PathBuf;
use std::process::Command;

const BASE: &str = "https://github.com/yt-dlp/yt-dlp/releases/latest/download/";
const NO_WINDOW: u32 = 0x0800_0000;

#[derive(Clone)]
pub struct Resolved {
    pub url: String,
    pub headers: Vec<(String, String)>,
    pub size: u64,
    pub ext: String,
}

fn exe() -> PathBuf {
    paths::dir("tools").join("yt-dlp.exe")
}

fn get_bytes(url: &str) -> Result<Vec<u8>, String> {
    let mut buf = Vec::new();
    ureq::get(url)
        .call()
        .map_err(|e| format!("download failed: {e}"))?
        .into_reader()
        .take(200 * 1024 * 1024)
        .read_to_end(&mut buf)
        .map_err(|e| e.to_string())?;
    Ok(buf)
}

pub fn ensure() -> Result<PathBuf, String> {
    let path = exe();
    if path.is_file() {
        return Ok(path);
    }
    install(&path)?;
    Ok(path)
}

fn sha_hex(data: &[u8]) -> String {
    Sha256::digest(data).iter().map(|b| format!("{b:02x}")).collect()
}

fn published_hash() -> Result<String, String> {
    let sums = String::from_utf8_lossy(&get_bytes(&format!("{BASE}SHA2-256SUMS"))?).into_owned();
    sums.lines()
        .find_map(|l| {
            let (h, n) = l.split_once(char::is_whitespace)?;
            (n.trim().trim_start_matches('*') == "yt-dlp.exe").then(|| h.to_lowercase())
        })
        .ok_or_else(|| "no checksum for yt-dlp.exe".to_string())
}

fn install(path: &std::path::Path) -> Result<(), String> {
    let want = published_hash()?;
    let data = get_bytes(&format!("{BASE}yt-dlp.exe"))?;
    if sha_hex(&data) != want {
        return Err("yt-dlp checksum mismatch".into());
    }
    let tmp = path.with_extension("part");
    std::fs::write(&tmp, &data).map_err(|e| e.to_string())?;
    std::fs::rename(&tmp, path).map_err(|e| e.to_string())
}

pub fn version() -> String {
    let Ok(exe) = ensure() else { return String::new() };
    Command::new(exe)
        .arg("--version")
        .creation_flags(NO_WINDOW)
        .output()
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .unwrap_or_default()
}

/// at most once a day unless `force`; returns a message for Settings
pub fn update(force: bool) -> Result<String, String> {
    let path = ensure()?;
    let stamp = paths::dir("tools").join(".checked");
    let now = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0);
    let last: u64 = std::fs::read_to_string(&stamp).ok().and_then(|s| s.trim().parse().ok()).unwrap_or(0);
    if !force && now.saturating_sub(last) < 24 * 3600 {
        return Ok("Checked today".into());
    }
    let want = published_hash()?;
    let have = sha_hex(&std::fs::read(&path).map_err(|e| e.to_string())?);
    let _ = std::fs::write(&stamp, now.to_string());
    if have == want {
        return Ok("Up to date".into());
    }
    install(&path).map_err(|e| format!("Update failed: {e}"))?;
    Ok("Updated".into())
}

fn is_youtube(url: &str) -> bool {
    let Some(rest) = url.strip_prefix("https://").or_else(|| url.strip_prefix("http://")) else { return false };
    let host = rest.split(['/', '?', '#', '\\']).next().unwrap_or("").to_lowercase();
    ["youtube.com", "youtu.be"].iter().any(|h| host.strip_suffix(h).is_some_and(|s| s.is_empty() || s.ends_with('.')))
}

/// -> `(name, tracks)`
pub fn playlist(url: &str) -> Result<(String, Vec<Value>), String> {
    if !is_youtube(url) {
        return Err("That is not a YouTube link".into());
    }
    let exe = ensure()?;
    // --ignore-config: a config file can hold --exec
    let mut cmd = Command::new(exe);
    cmd.args(["--ignore-config", "-J", "--flat-playlist", "--no-warnings", "--playlist-end", "1000", "--socket-timeout", "15", "--", url])
        .creation_flags(NO_WINDOW)
        .stdout(std::process::Stdio::piped())
        .stderr(std::process::Stdio::piped());
    let out = run_limited(cmd, 180)?;
    if !out.status.success() {
        let err = String::from_utf8_lossy(&out.stderr);
        return Err(nice(err.lines().last().unwrap_or("")));
    }
    let v: Value = serde_json::from_slice(&out.stdout).map_err(|e| e.to_string())?;
    let name = v["title"].as_str().unwrap_or("Imported playlist").to_string();
    let entries: Vec<Value> = match v["entries"].as_array() {
        Some(a) => a.clone(),
        None => vec![v.clone()],
    };
    let tracks: Vec<Value> = entries
        .iter()
        .filter_map(|e| {
            let id = e["id"].as_str().filter(|i| i.len() == 11 && crate::stream::safe_id(i))?;
            let title = e["title"].as_str().unwrap_or("");
            if title.starts_with("[Private") || title.starts_with("[Deleted") || title.is_empty() {
                return None;
            }
            let artist = e["artist"].as_str().or(e["channel"].as_str()).or(e["uploader"].as_str()).unwrap_or("");
            let artist = artist.trim_end_matches(" - Topic");
            Some(serde_json::json!({
                "id": id, "title": title, "artist": artist, "album": e["album"].as_str().unwrap_or(""),
                "dur": e["duration"].as_f64().unwrap_or(0.0) as u64,
                "thumb": format!("https://i.ytimg.com/vi/{id}/hqdefault.jpg"),
            }))
        })
        .collect();
    if tracks.is_empty() {
        return Err("No playable songs in that link".into());
    }
    Ok((name, tracks))
}

pub fn resolve(vid: &str) -> Result<Resolved, String> {
    let exe = ensure()?;
    let mut out = Command::new(exe);
    out.args([
            "--ignore-config",
            "-j",
            "--no-playlist",
            "--no-warnings",
            "--no-progress",
            "--socket-timeout",
            "15",
            "-f",
            if crate::settings::quality_low() {
                "bestaudio[ext=m4a][abr<=72][protocol^=http]/bestaudio[ext=m4a][protocol^=http]/bestaudio[protocol^=http]/best[protocol^=http]"
            } else {
                "bestaudio[ext=m4a][protocol^=http]/bestaudio[protocol^=http]/best[protocol^=http]"
            },
            &format!("https://music.youtube.com/watch?v={vid}"),
        ])
        .creation_flags(NO_WINDOW)
        .stdout(std::process::Stdio::piped())
        .stderr(std::process::Stdio::piped());
    let out = run_limited(out, 60)?;
    if !out.status.success() {
        let err = String::from_utf8_lossy(&out.stderr);
        return Err(nice(err.lines().last().unwrap_or("")));
    }
    let v: Value = serde_json::from_slice(&out.stdout).map_err(|e| e.to_string())?;
    let headers = v["http_headers"]
        .as_object()
        .map(|m| m.iter().filter_map(|(k, x)| Some((k.clone(), x.as_str()?.to_string()))).collect())
        .unwrap_or_default();
    Ok(Resolved {
        url: v["url"].as_str().ok_or("no stream url")?.to_string(),
        headers,
        size: v["filesize"].as_u64().unwrap_or(0),
        ext: v["ext"].as_str().unwrap_or("m4a").to_string(),
    })
}

fn nice(m: &str) -> String {
    let l = m.to_lowercase();
    if l.contains("age") && l.contains("restricted") {
        "This track is age-restricted".into()
    } else if l.contains("unviewable") {
        "That playlist can't be opened (YouTube mixes can't be imported)".into()
    } else if l.contains("private") {
        "This track is private".into()
    } else if l.contains("not available in your country") {
        "This track is not available in your country".into()
    } else if l.contains("unavailable") {
        "This track is unavailable".into()
    } else if l.contains("sign in to confirm") {
        "YouTube is asking for a sign-in check. Try again in a minute".into()
    } else if l.contains("getaddrinfo") || l.contains("connection") {
        "No internet connection".into()
    } else {
        "Could not load this track".into()
    }
}

/// killed after `secs`, so a hung yt-dlp cannot block playback
fn run_limited(mut c: Command, secs: u64) -> Result<std::process::Output, String> {
    let mut child = c.spawn().map_err(|e| e.to_string())?;
    let (mut so, mut se) = (child.stdout.take(), child.stderr.take());
    let h1 = std::thread::spawn(move || { let mut b = Vec::new(); if let Some(s) = so.as_mut() { let _ = std::io::Read::read_to_end(s, &mut b); } b });
    let h2 = std::thread::spawn(move || { let mut b = Vec::new(); if let Some(s) = se.as_mut() { let _ = std::io::Read::read_to_end(s, &mut b); } b });
    let end = std::time::Instant::now() + std::time::Duration::from_secs(secs);
    let status = loop {
        if let Some(s) = child.try_wait().map_err(|e| e.to_string())? {
            break s;
        }
        if std::time::Instant::now() > end {
            let _ = child.kill();
            let _ = child.wait();
            return Err("The song lookup timed out. Try again.".into());
        }
        std::thread::sleep(std::time::Duration::from_millis(100));
    };
    Ok(std::process::Output { status, stdout: h1.join().unwrap_or_default(), stderr: h2.join().unwrap_or_default() })
}

#[cfg(test)]
mod tests {
    #[test]
    fn only_youtube_links_reach_yt_dlp() {
        assert!(super::is_youtube("https://music.youtube.com/playlist?list=PL1") && super::is_youtube("https://youtu.be/abcdefghijk"));
        for bad in ["https://evil.example/youtube.com/x", "https://youtube.com.evil.example/", "https://notyoutube.com/", "https://youtube.com@evil.example/", "file:///c:/youtube.com", "--exec calc"] {
            assert!(!super::is_youtube(bad), "{bad}");
        }
    }
}
