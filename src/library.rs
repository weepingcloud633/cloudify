use crate::ytm;
use base64::{engine::general_purpose::URL_SAFE_NO_PAD, Engine};
use flate2::{read::ZlibDecoder, write::ZlibEncoder, Compression};
use serde_json::{json, Value};
use std::io::{Read, Write};
use std::sync::Mutex;

pub const CODE_PREFIX: &str = "CLOUD-";
const MAX_CODE: u64 = 40 * 1024 * 1024;

static LIB: Mutex<Option<Value>> = Mutex::new(None);

fn file() -> std::path::PathBuf {
    crate::profiles::dir().join("library.json")
}

pub fn reset() {
    *LIB.lock().unwrap_or_else(|e| e.into_inner()) = None;
}

fn read<R>(f: impl FnOnce(&Value) -> R) -> R {
    locked(|v| f(v), false)
}

fn with<R>(f: impl FnOnce(&mut Value) -> R) -> R {
    locked(f, true)
}

fn locked<R>(f: impl FnOnce(&mut Value) -> R, save: bool) -> R {
    let mut g = LIB.lock().unwrap_or_else(|e| e.into_inner());
    let v = g.get_or_insert_with(|| {
        let bytes = std::fs::read(file()).ok();
        let parsed: Option<Value> = bytes.as_ref().and_then(|b| serde_json::from_slice(b).ok());
        if bytes.is_some() && parsed.is_none() {
            // unreadable: keep a copy, or the next save would wipe it
            let _ = std::fs::copy(file(), file().with_extension("bad"));
        }
        parsed.filter(|v| v.is_object()).unwrap_or_else(|| json!({"liked": [], "playlists": []}))
    });
    for k in ["liked", "playlists"] {
        if !v[k].is_array() {
            v[k] = json!([]);
        }
    }
    // a playlist without tracks must not crash the app
    for p in v["playlists"].as_array_mut().into_iter().flatten().filter(|p| p.is_object()) {
        if !p["tracks"].is_array() {
            p["tracks"] = json!([]);
        }
    }
    let r = f(v);
    if !save {
        return r;
    }
    let tmp = file().with_extension("tmp");
    if std::fs::write(&tmp, serde_json::to_vec(v).unwrap_or_default()).is_ok() {
        let _ = std::fs::rename(&tmp, file());
    }
    r
}

fn new_id() -> String {
    let t = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_nanos()).unwrap_or(0);
    format!("{:x}", t)
}

/// a song as it is saved
pub fn slim(t: &Value) -> Value {
    let mut s = json!({
        "id": t["id"], "title": t["title"], "artist": t["artist"],
        "album": t["album"], "dur": t["dur"], "thumb": t["thumb"],
    });
    for k in ["artists", "albumId"] {
        if !t[k].is_null() {
            s[k] = t[k].clone();
        }
    }
    s
}

fn each_song(v: &mut Value, f: &mut dyn FnMut(&mut Value)) {
    v["liked"].as_array_mut().into_iter().flatten().for_each(&mut *f);
    for p in v["playlists"].as_array_mut().into_iter().flatten() {
        p["tracks"].as_array_mut().into_iter().flatten().for_each(&mut *f);
    }
}

/// writes better details of songs wherever they are saved
pub fn update_songs(songs: &[Value]) {
    let hit = |t: &Value| songs.iter().find(|s| s["id"] == t["id"]);
    let mut saved = false;
    locked(|v| each_song(v, &mut |t| saved |= hit(t).is_some()), false);
    if saved {
        with(|v| {
            each_song(v, &mut |t| {
                if let Some(s) = hit(t) {
                    *t = crate::ytm::repair(t, s)
                }
            })
        });
    }
}

/// songs saved before artists and albums were kept properly
pub fn old_songs() -> Vec<String> {
    let mut out = std::collections::BTreeSet::new();
    locked(
        |v| {
            each_song(v, &mut |t| {
                if let (false, Some(id)) = (t["artists"].is_array(), t["id"].as_str()) {
                    out.insert(id.to_string());
                }
            })
        },
        false,
    );
    out.into_iter().collect()
}

/// artists and albums the user follows; `item`: `{browseId, title, sub, thumb}`
pub fn toggle_saved(item: &Value) -> bool {
    let id = item["browseId"].as_str().unwrap_or("");
    if !(id.starts_with("UC") || id.starts_with("MPRE")) || id.len() > 60 || !id.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'-') {
        return false;
    }
    with(|v| {
        if !v["saved"].is_array() {
            v["saved"] = json!([]);
        }
        let list = v["saved"].as_array_mut().unwrap();
        let before = list.len();
        list.retain(|x| x["browseId"] != id);
        if list.len() < before {
            return false;
        }
        let thumb = item["thumb"].as_str().filter(|u| known_picture(u)).unwrap_or("");
        list.insert(0, json!({"browseId": id, "title": shared_text(&item["title"], "Untitled", 200), "sub": shared_text(&item["sub"], "", 200), "thumb": thumb}));
        true
    })
}

/// a song moves to another place in its playlist
pub fn move_in_playlist(id: &str, from: usize, to: usize) {
    with(|v| {
        if let Some(list) = v["playlists"].as_array_mut().and_then(|a| a.iter_mut().find(|p| p["id"] == id)).and_then(|p| p["tracks"].as_array_mut()) {
            if from < list.len() && to < list.len() {
                let t = list.remove(from);
                list.insert(to, t);
            }
        }
    });
}

pub fn snapshot() -> Value {
    read(|v| v.clone())
}

pub fn create_playlist(name: &str, tracks: Vec<Value>, desc: &str) -> Value {
    let pl = json!({"id": new_id(), "name": name, "desc": desc, "tracks": tracks.iter().map(slim).collect::<Vec<_>>()});
    with(|v| v["playlists"].as_array_mut().unwrap().insert(0, pl.clone()));
    pl
}

pub fn add_to_playlist(id: &str, track: &Value) {
    with(|v| {
        if let Some(pl) = v["playlists"].as_array_mut().and_then(|a| a.iter_mut().find(|p| p["id"] == id)) {
            let list = pl["tracks"].as_array_mut().unwrap();
            if !list.iter().any(|t| t["id"] == track["id"]) {
                list.push(slim(track));
            }
        }
    });
}

pub fn remove_from_playlist(id: &str, song: &str) {
    with(|v| {
        if let Some(pl) = v["playlists"].as_array_mut().and_then(|a| a.iter_mut().find(|p| p["id"] == id)) {
            pl["tracks"].as_array_mut().unwrap().retain(|t| t["id"] != song);
        }
    });
}

/// by place: duplicates can share an id
pub fn remove_at(id: &str, places: &[usize]) {
    with(|v| {
        if let Some(pl) = v["playlists"].as_array_mut().and_then(|a| a.iter_mut().find(|p| p["id"] == id)) {
            let mut i = 0;
            pl["tracks"].as_array_mut().unwrap().retain(|_| {
                i += 1;
                !places.contains(&(i - 1))
            });
        }
    });
}

pub fn delete_playlist(id: &str) {
    with(|v| v["playlists"].as_array_mut().unwrap().retain(|p| p["id"] != id));
}

/// file URL to path; plain paths pass through
pub fn local_path(src: &str) -> String {
    let Some(rest) = src.strip_prefix("file:") else { return src.to_string() };
    // file:///C:/x is a drive, file://server/x a share
    let s = rest.strip_prefix("///").unwrap_or(rest);
    let mut out = Vec::new();
    let b = s.as_bytes();
    let mut i = 0;
    while i < b.len() {
        if b[i] == b'%' {
            if let Some(v) = s.get(i + 1..i + 3).and_then(|h| u8::from_str_radix(h, 16).ok()) {
                out.push(v);
                i += 3;
                continue;
            }
        }
        out.push(b[i]);
        i += 1;
    }
    String::from_utf8_lossy(&out).into_owned()
}

fn store_cover(id: &str, src: &str) -> Result<String, String> {
    let path = local_path(src);
    let img = image::open(&path).map_err(|e| format!("That image could not be used: {e}"))?;
    let side = img.width().min(img.height()).max(1);
    let sq = img.crop_imm((img.width() - side) / 2, (img.height() - side) / 2, side, side).resize(512, 512, image::imageops::FilterType::Lanczos3);
    let dir = crate::profiles::dir().join("covers");
    std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    let stamp = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0);
    // a new name makes the image reload
    if let Ok(rd) = std::fs::read_dir(&dir) {
        for e in rd.flatten() {
            if e.file_name().to_string_lossy().starts_with(&format!("{id}-")) {
                let _ = std::fs::remove_file(e.path());
            }
        }
    }
    let out = dir.join(format!("{id}-{stamp}.jpg"));
    sq.to_rgb8().save_with_format(&out, image::ImageFormat::Jpeg).map_err(|e| e.to_string())?;
    Ok(format!("file:///{}", out.to_string_lossy().replace('\\', "/")))
}

/// empty `id` creates. `cover`: "" keeps, "none" clears, "design:N", or an image path
pub fn save_playlist(id: &str, name: &str, desc: &str, cover: &str) -> Result<Value, String> {
    let name = name.trim();
    if name.is_empty() {
        return Err("Give the playlist a name".into());
    }
    let id = if id.is_empty() { create_playlist(name, vec![], desc)["id"].as_str().unwrap_or("").to_string() } else { id.to_string() };
    let cover_val = match cover {
        "" => None,
        "none" => Some(String::new()),
        c if c.starts_with("design:") && c[7..].bytes().all(|b| b.is_ascii_digit()) && c.len() < 12 => Some(c.to_string()),
        c => Some(store_cover(&id, c)?),
    };
    with(|v| {
        let pl = v["playlists"].as_array_mut().and_then(|a| a.iter_mut().find(|p| p["id"] == id.as_str()))?;
        pl["name"] = json!(name);
        pl["desc"] = json!(desc.chars().take(300).collect::<String>());
        if let Some(c) = cover_val {
            pl["cover"] = json!(c);
        }
        Some(pl.clone())
    })
    .ok_or_else(|| "Playlist not found".to_string())
}

/// `kind`: "disliked" or "excluded"; empty `id` with `on == false` clears it
pub fn set_flag(kind: &str, id: &str, on: bool) {
    if kind != "disliked" && kind != "excluded" {
        return;
    }
    with(|v| {
        if !v[kind].is_array() {
            v[kind] = json!([]);
        }
        let list = v[kind].as_array_mut().unwrap();
        if id.is_empty() {
            if !on {
                list.clear();
            }
            return;
        }
        list.retain(|x| x.as_str() != Some(id));
        if on {
            list.push(json!(id));
        }
        // disliked means no longer liked
        if kind == "disliked" && on {
            if let Some(liked) = v["liked"].as_array_mut() {
                liked.retain(|t| t["id"].as_str() != Some(id));
            }
        }
    });
}

pub fn flagged(kind: &str) -> std::collections::HashSet<String> {
    read(|v| v[kind].as_array().map(|a| a.iter().filter_map(|x| x.as_str().map(String::from)).collect()).unwrap_or_default())
}

/// it stays in the playlist, out of sight
pub fn hide_in_playlist(playlist: &str, song: &str, on: bool) {
    with(|v| {
        if let Some(pl) = v["playlists"].as_array_mut().and_then(|a| a.iter_mut().find(|p| p["id"] == playlist)) {
            if !pl["hidden"].is_array() {
                pl["hidden"] = json!([]);
            }
            let list = pl["hidden"].as_array_mut().unwrap();
            list.retain(|x| x.as_str() != Some(song));
            if on {
                list.push(json!(song));
            }
        }
    });
}

pub fn toggle_pin(id: &str) {
    with(|v| {
        if let Some(pl) = v["playlists"].as_array_mut().and_then(|a| a.iter_mut().find(|p| p["id"] == id)) {
            let on = pl["pinned"].as_bool().unwrap_or(false);
            pl["pinned"] = json!(!on);
        }
    });
}

pub fn toggle_like(track: &Value) -> bool {
    with(|v| {
        let liked = v["liked"].as_array_mut().unwrap();
        if let Some(i) = liked.iter().position(|t| t["id"] == track["id"]) {
            liked.remove(i);
            false
        } else {
            liked.insert(0, slim(track));
            true
        }
    })
}

// share codes and files

pub fn playlist_payload(id: &str, by: &str) -> Option<Value> {
    read(|v| {
        let pl = v["playlists"].as_array()?.iter().find(|p| p["id"] == id)?;
        // local files stay out: their ids are paths on this computer
        let tracks: Vec<&Value> = pl["tracks"].as_array()?.iter().filter(|t| !t["id"].as_str().unwrap_or("").starts_with("local:")).collect();
        let tracks: Vec<Value> = tracks.into_iter().map(|t| json!({"id": t["id"], "title": t["title"], "artist": t["artist"], "album": t["album"], "dur": t["dur"], "thumb": t["thumb"]})).collect();
        Some(json!({"app": "cloud-music", "v": 1, "kind": "playlist", "name": pl["name"], "desc": pl["desc"], "by": by, "tracks": tracks}))
    })
}

pub fn encode(obj: &Value, strip_thumbs: bool) -> String {
    let mut o = obj.clone();
    if strip_thumbs {
        if let Some(a) = o["tracks"].as_array_mut() {
            a.iter_mut().for_each(|t| t["thumb"] = json!(""));
        }
    }
    let raw = serde_json::to_vec(&o).unwrap_or_default();
    let mut z = ZlibEncoder::new(Vec::new(), Compression::best());
    let _ = z.write_all(&raw);
    format!("{CODE_PREFIX}{}", URL_SAFE_NO_PAD.encode(z.finish().unwrap_or_default()))
}

/// a CLOUD- code or raw .cloud JSON
pub fn decode(text: &str) -> Result<Value, String> {
    let s = text.trim();
    let obj: Value = if let Some(i) = s.find(CODE_PREFIX) {
        let body: String = s[i + CODE_PREFIX.len()..]
            .chars()
            .take_while(|c| c.is_ascii_alphanumeric() || *c == '-' || *c == '_')
            .collect();
        let bytes = URL_SAFE_NO_PAD.decode(body.trim_end_matches('=')).map_err(|_| "Code is damaged")?;
        let mut raw = Vec::new();
        ZlibDecoder::new(&bytes[..]).take(MAX_CODE).read_to_end(&mut raw).map_err(|_| "Code is damaged")?;
        serde_json::from_slice(&raw).map_err(|_| "Code is damaged")?
    } else {
        serde_json::from_str(s).map_err(|_| "Not a Cloudify share")?
    };
    match obj["app"].as_str() {
        Some("cloud-music") => Ok(obj),
        _ => Err("Not a Cloudify share".into()),
    }
}

/// A share comes from someone else: only YouTube songs with pictures from known hosts get in.
/// A `local:` id or a file:// picture could make Windows log in to a stranger's server.
fn shared_tracks(v: &Value) -> Vec<Value> {
    let text = |x: &Value| x.as_str().unwrap_or("").chars().filter(|c| !c.is_control()).take(300).collect::<String>();
    v.as_array()
        .into_iter()
        .flatten()
        .filter_map(|t| {
            let id = t["id"].as_str().filter(|i| i.len() == 11 && crate::stream::safe_id(i))?;
            let thumb = t["thumb"].as_str().filter(|u| known_picture(u)).map(String::from).unwrap_or_else(|| format!("https://i.ytimg.com/vi/{id}/hqdefault.jpg"));
            Some(json!({"id": id, "title": text(&t["title"]), "artist": text(&t["artist"]), "album": text(&t["album"]), "dur": t["dur"].as_f64().unwrap_or(0.0).clamp(0.0, 86_400.0) as u64, "thumb": thumb}))
        })
        .take(10_000)
        .collect()
}

fn known_picture(url: &str) -> bool {
    let host = url.strip_prefix("https://").and_then(|r| r.split(['/', '?', '#', '\\']).next()).unwrap_or("");
    ["ytimg.com", "googleusercontent.com", "ggpht.com", "scdn.co"].iter().any(|h| host.strip_suffix(h).is_some_and(|s| s.is_empty() || s.ends_with('.')))
}

fn shared_text(v: &Value, or: &str, max: usize) -> String {
    let s: String = v.as_str().unwrap_or("").chars().filter(|c| !c.is_control()).take(max).collect();
    if s.trim().is_empty() { or.into() } else { s }
}

pub fn import_payload(obj: &Value) -> Result<Value, String> {
    match obj["kind"].as_str() {
        Some("playlist") => {
            let name = shared_text(&obj["name"], "Imported playlist", 80);
            Ok(create_playlist(&name, shared_tracks(&obj["tracks"]), &shared_text(&obj["desc"], "", 300)))
        }
        Some("profile") => {
            let mut first = Value::Null;
            for p in obj["playlists"].as_array().into_iter().flatten().take(500) {
                let pl = create_playlist(&shared_text(&p["name"], "Playlist", 80), shared_tracks(&p["tracks"]), &shared_text(&p["desc"], "", 300));
                if first.is_null() {
                    first = pl;
                }
            }
            with(|v| {
                let liked = v["liked"].as_array_mut().unwrap();
                for t in shared_tracks(&obj["liked"]).iter().rev() {
                    if !liked.iter().any(|x| x["id"] == t["id"]) {
                        liked.insert(0, slim(t));
                    }
                }
            });
            Ok(first)
        }
        _ => Err("Unknown share type".into()),
    }
}

// import from CSV or pasted lines

pub struct Wanted {
    pub title: String,
    pub artist: String,
    pub dur: u32,
    pub raw: String,
}

pub struct Parsed {
    pub name: String,
    pub songs: Vec<Wanted>,
}

fn parse_csv(text: &str) -> Vec<Vec<String>> {
    // one separator per file: "A;B" in a comma file is one cell
    let head = text.lines().next().unwrap_or("");
    let sep = [',', ';', '\t'].into_iter().rev().max_by_key(|s| head.matches(*s).count()).unwrap_or(',');
    let mut rows = Vec::new();
    let (mut row, mut cell, mut q) = (Vec::new(), String::new(), false);
    let mut it = text.chars().peekable();
    while let Some(c) = it.next() {
        if q {
            if c == '"' {
                if it.peek() == Some(&'"') {
                    cell.push('"');
                    it.next();
                } else {
                    q = false;
                }
            } else {
                cell.push(c);
            }
        } else if c == '"' {
            q = true;
        } else if c == sep {
            row.push(std::mem::take(&mut cell));
        } else if c == '\n' || c == '\r' {
            if c == '\r' && it.peek() == Some(&'\n') {
                it.next();
            }
            row.push(std::mem::take(&mut cell));
            if row.iter().any(|x| !x.trim().is_empty()) {
                rows.push(std::mem::take(&mut row));
            } else {
                row.clear();
            }
        } else {
            cell.push(c);
        }
    }
    row.push(cell);
    if row.iter().any(|x| !x.trim().is_empty()) {
        rows.push(row);
    }
    rows
}

pub fn from_csv(text: &str) -> Option<Parsed> {
    let rows = parse_csv(text.trim_start_matches('\u{feff}'));
    if rows.len() < 2 {
        return None;
    }
    let head: Vec<String> = rows[0].iter().map(|x| x.trim().to_lowercase()).collect();
    let col = |names: &[&str]| -> Option<usize> {
        names
            .iter()
            .find_map(|n| head.iter().position(|x| x == n))
            .or_else(|| names.iter().find_map(|n| head.iter().position(|x| x.contains(n))))
    };
    let ti = col(&["track name", "title", "song", "name", "track"])?;
    let ai = col(&["artist name(s)", "artist name", "artists", "artist"]);
    let di = col(&["duration (ms)", "duration_ms", "duration"]);
    let pi = col(&["playlist name", "playlist"]);
    let cell = |r: &Vec<String>, i: Option<usize>| i.and_then(|i| r.get(i)).map(|s| s.trim().to_string()).unwrap_or_default();
    let songs = rows[1..]
        .iter()
        .filter_map(|r| {
            let title = cell(r, Some(ti));
            if title.is_empty() {
                return None;
            }
            let mut dur: f64 = cell(r, di).parse().unwrap_or(0.0);
            if dur > 10000.0 {
                dur /= 1000.0;
            }
            let artist = cell(r, ai).split([',', ';']).next().unwrap_or("").trim().to_string();
            Some(Wanted { title, artist, dur: dur.round() as u32, raw: String::new() })
        })
        .collect();
    Some(Parsed { name: cell(&rows[1], pi), songs })
}

pub fn from_lines(text: &str) -> Parsed {
    let mut songs = Vec::new();
    for line in text.lines() {
        let mut l = line.trim();
        if l.is_empty() || l.contains("open.spotify.com/") {
            continue;
        }
        // "1. Song" loses its number, "99 Luftballons" keeps it
        let after = l.trim_start_matches(|c: char| c.is_ascii_digit());
        if after.len() < l.len() && after.starts_with(['.', ')', ':']) {
            l = &after[1..];
        }
        l = l.trim_start_matches(['-', '*', '•', ' ']);
        let (mut title, mut artist) = (l.to_string(), String::new());
        if let Some((a, t)) = l.split_once(" - ").or_else(|| l.split_once(" – ")).or_else(|| l.split_once(" — ")) {
            artist = a.trim().into();
            title = t.trim().into();
        } else if let Some((t, a)) = l.rsplit_once(" by ") {
            title = t.trim().into();
            artist = a.trim().into();
        }
        songs.push(Wanted { title, artist, dur: 0, raw: l.to_string() });
    }
    Parsed { name: String::new(), songs }
}

fn norm(s: &str) -> String {
    let mut out = String::new();
    let mut depth = 0;
    for c in s.to_lowercase().chars() {
        match c {
            '(' | '[' => depth += 1,
            ')' | ']' => depth = (depth - 1).max(0),
            _ if depth > 0 => {}
            c if c.is_alphanumeric() => out.push(c),
            _ => out.push(' '),
        }
    }
    out.split_whitespace().collect::<Vec<_>>().join(" ")
}

/// scored on title, artist and length
pub fn match_song(w: &Wanted) -> Option<Value> {
    let q = if w.artist.is_empty() { if w.raw.is_empty() { w.title.clone() } else { w.raw.clone() } } else { format!("{} {}", w.title, w.artist) };
    let found = ytm::search_songs(&q.chars().take(150).collect::<String>()).ok()?;
    let (nt, na) = (norm(&w.title), norm(&w.artist));
    let mut best: Option<(i32, Value)> = None;
    for (i, x) in found.as_array()?.iter().take(8).enumerate() {
        let (xt, xa) = (norm(x["title"].as_str().unwrap_or("")), norm(x["artist"].as_str().unwrap_or("")));
        let mut sc = -(i as i32) * 2;
        let title_ok = xt == nt || xt.contains(&nt) || nt.contains(&xt);
        let artist_ok = !na.is_empty() && xa.contains(&na);
        if xt == nt {
            sc += 30;
        } else if title_ok {
            sc += 15;
        }
        if artist_ok {
            sc += 20;
        }
        let d = x["dur"].as_u64().unwrap_or(0) as i64;
        if w.dur > 0 && d > 0 {
            let diff = (d - w.dur as i64).abs();
            sc += if diff <= 3 { 18 } else if diff <= 8 { 8 } else if diff > 40 { -15 } else { 0 };
        }
        if !title_ok && !artist_ok {
            sc -= 100;
        }
        if best.as_ref().map_or(true, |b| sc > b.0) {
            best = Some((sc, x.clone()));
        }
    }
    best.filter(|b| b.0 > -50).map(|b| b.1)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn songs_move_get_repaired_and_artists_are_followed() {
        let t = |id: &str| json!({"id": id, "title": id, "artist": "A", "album": "2026", "dur": 1, "thumb": ""});
        let pl = create_playlist("Move", vec![t("m1"), t("m2"), t("m3")], "")["id"].as_str().unwrap().to_string();
        move_in_playlist(&pl, 2, 0);
        move_in_playlist(&pl, 0, 9);
        let mut fixed = t("m1");
        fixed["album"] = json!("Real");
        fixed["artists"] = json!([{"name": "A", "id": "UC1"}]);
        update_songs(&[fixed]);
        let find = || snapshot()["playlists"].as_array().unwrap().iter().find(|p| p["id"] == pl.as_str()).unwrap()["tracks"].clone();
        assert_eq!((find()[0]["id"].as_str(), find()[1]["album"].as_str(), find()[2]["album"].as_str()), (Some("m3"), Some("Real"), Some("2026")));
        assert_eq!(find()[1]["artists"][0]["id"], "UC1");
        delete_playlist(&pl);
        assert!(!toggle_saved(&json!({"browseId": "../../x", "title": "bad"})));
        let a = json!({"browseId": "UCabc", "title": "A", "thumb": "file://evil/x"});
        assert!(toggle_saved(&a) && snapshot()["saved"][0]["thumb"] == "");
        assert!(!toggle_saved(&a) && snapshot()["saved"].as_array().unwrap().is_empty());
    }

    #[test]
    fn a_hostile_share_loses_its_paths_and_foreign_links() {
        let t = |id: &str, thumb: &str| json!({"id": id, "title": "a\u{7}b", "thumb": thumb, "dur": -5});
        let got = shared_tracks(&json!([
            t("local:\\\\evil\\share\\x.mp3", ""),
            t("--exec calc", ""),
            t("abcdefghijk", "file://evil/x.jpg"),
            t("abcdefghij1", "https://evil.example/i.ytimg.com/x.jpg"),
            t("abcdefghij2", "https://evilytimg.com/x.jpg"),
            t("abcdefghij3", "https://lh3.googleusercontent.com/x=w60"),
        ]));
        assert_eq!(got.len(), 4);
        assert!(got[..3].iter().all(|x| x["thumb"].as_str().unwrap().starts_with("https://i.ytimg.com/vi/")));
        assert_eq!(got[3]["thumb"], "https://lh3.googleusercontent.com/x=w60");
        assert!(got[0]["title"] == "ab" && got[0]["dur"] == 0);
        assert!(!known_picture("https://evil\\.ytimg.com/x") && !known_picture("http://i.ytimg.com/x"));
        // the parser refuses extreme nesting instead of running out of stack
        assert!(decode(&"[".repeat(200_000)).is_err());
    }

    #[test]
    fn code_roundtrip() {
        let obj = json!({"app": "cloud-music", "v": 1, "kind": "playlist", "name": "x", "tracks": [{"id": "a", "title": "T", "artist": "A", "album": "", "dur": 3, "thumb": "u"}]});
        let code = encode(&obj, true);
        assert!(code.starts_with("CLOUD-"));
        assert_eq!(decode(&code).unwrap()["tracks"][0]["thumb"], "");
        assert!(decode(&format!("hi {code} bye")).is_ok());
        assert!(decode("CLOUD-!!!").is_err());
    }

    #[test]
    fn csv_and_lines() {
        let p = from_csv("Track URI,Track Name,Artist Name(s),Duration (ms)\nx,\"Blinding, Lights\",\"The Weeknd;Other\",200040\n").unwrap();
        assert_eq!(p.songs[0].title, "Blinding, Lights");
        assert_eq!(p.songs[0].artist, "The Weeknd");
        assert_eq!(p.songs[0].dur, 200);
        let l = from_lines("1. Daft Punk - Get Lucky\nGet Lucky by Daft Punk\n");
        assert_eq!((l.songs[0].artist.as_str(), l.songs[0].title.as_str()), ("Daft Punk", "Get Lucky"));
        assert_eq!(l.songs[1].artist, "Daft Punk");
        let l = from_lines("99 Luftballons by Nena\n2) 24K Magic\n- 7 Rings\n");
        assert_eq!(l.songs.iter().map(|s| s.title.as_str()).collect::<Vec<_>>(), ["99 Luftballons", "24K Magic", "7 Rings"]);
        let p = from_csv("Track Name,Artist Name(s),Album\nSong,A;B,Record\n").unwrap();
        assert_eq!((p.songs[0].title.as_str(), p.songs[0].artist.as_str()), ("Song", "A"));
        assert_eq!(from_csv("Title;Artist\nSong;Someone, Else\n").unwrap().songs[0].title, "Song");
    }

    #[test]
    fn file_urls() {
        assert_eq!(local_path("file:///C:/My%20Music/%D9%85.csv"), "C:/My Music/م.csv");
        assert_eq!(local_path("file:///C:/100%é.csv"), "C:/100%é.csv");
        assert_eq!(local_path("file://nas/a%20b"), "//nas/a b");
        assert_eq!(local_path("C:/50%25 off.csv"), "C:/50%25 off.csv");
    }
}
