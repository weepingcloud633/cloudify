use crate::paths;
use serde_json::{json, Value};
use sha2::Digest;

const UA: &str = "Cloudify (https://github.com/weepingcloud633/cloudify)";

fn enc(s: &str) -> String {
    let mut o = String::new();
    for b in s.bytes() {
        if b.is_ascii_alphanumeric() || b"-_.~".contains(&b) {
            o.push(b as char);
        } else {
            o.push_str(&format!("%{b:02X}"));
        }
    }
    o
}

fn get(url: &str) -> Option<Value> {
    ureq::get(url).set("User-Agent", UA).timeout(std::time::Duration::from_secs(12)).call().ok()?.into_json().ok()
}

/// "[01:23.45] text" to `[{t: ms, text}]`
pub fn parse_lrc(lrc: &str) -> Vec<Value> {
    let mut out = Vec::new();
    // [offset:+250] shows every line 250 ms earlier
    let shift = lrc.lines().find_map(|l| l.trim().strip_prefix("[offset:")?.strip_suffix(']')?.trim().parse::<f64>().ok()).unwrap_or(0.0);
    for line in lrc.lines() {
        let mut rest = line.trim();
        let mut stamps = Vec::new();
        while let Some(r) = rest.strip_prefix('[') {
            let Some((tag, after)) = r.split_once(']') else { break };
            let ms = tag.split_once(':').and_then(|(m, s)| Some(m.parse::<f64>().ok()? * 60000.0 + s.parse::<f64>().ok()? * 1000.0));
            match ms {
                Some(ms) => stamps.push((ms - shift).max(0.0) as u64),
                None => break, // [ar:...] style tag
            }
            rest = after;
        }
        for t in stamps {
            out.push((t, rest.trim().to_string()));
        }
    }
    out.sort_by_key(|x| x.0);
    out.into_iter().map(|(t, text)| json!({"t": t, "text": text})).collect()
}

fn from_record(r: &Value) -> Option<Value> {
    if let Some(s) = r["syncedLyrics"].as_str().filter(|s| !s.trim().is_empty()) {
        let lines = parse_lrc(s);
        if !lines.is_empty() {
            return Some(json!({"synced": true, "lines": lines}));
        }
    }
    let plain = r["plainLyrics"].as_str().filter(|s| !s.trim().is_empty())?;
    let lines: Vec<Value> = plain.lines().map(|l| json!({"t": 0, "text": l.trim()})).collect();
    Some(json!({"synced": false, "lines": lines}))
}

/// "Song (feat. X) - Remastered 2011 [Official Video]" -> "Song"
fn clean_title(t: &str) -> String {
    let mut s = t.to_string();
    for (open, close) in [('(', ')'), ('[', ']')] {
        while let (Some(a), Some(b)) = (s.find(open), s.find(close)) {
            if b < a {
                break;
            }
            s.replace_range(a..=b, "");
        }
    }
    for sep in [" - ", " – ", " feat.", " ft.", " featuring "] {
        if let Some(i) = s.find(sep) {
            s.truncate(i);
        }
    }
    s.split_whitespace().collect::<Vec<_>>().join(" ")
}

/// letters and digits only
fn bare(s: &str) -> String {
    s.to_lowercase().chars().filter(|c| c.is_alphanumeric()).collect()
}

/// the same song by one of its artists; anything else is somebody else's text
fn same_song(r: &Value, title: &str, artists: &[String]) -> bool {
    let (a, b) = (bare(&clean_title(r["trackName"].as_str().unwrap_or(""))), bare(&clean_title(title)));
    let who = bare(r["artistName"].as_str().unwrap_or(""));
    !a.is_empty() && a == b && !who.is_empty() && artists.iter().map(|x| bare(x)).any(|x| !x.is_empty() && (who.contains(&x) || x.contains(&who)))
}

/// Times made for another recording are worse than none: they count only if the length fits.
fn best_hit(list: &[Value], title: &str, artists: &[String], dur: u64) -> Option<Value> {
    let off = |r: &Value| if dur == 0 { f64::MAX } else { (r["duration"].as_f64().unwrap_or(0.0) - dur as f64).abs() };
    let mut ok: Vec<&Value> = list.iter().filter(|r| same_song(r, title, artists)).collect();
    ok.sort_by(|a, b| off(a).total_cmp(&off(b)));
    let synced = ok.iter().filter(|r| off(r) <= 2.5).filter_map(|r| from_record(r)).find(|l| l["synced"] == true);
    synced.or_else(|| {
        ok.iter().find_map(|r| {
            let mut plain = (*r).clone();
            plain["syncedLyrics"] = Value::Null;
            from_record(&plain)
        })
    })
}

fn file(vid: &str) -> std::path::PathBuf {
    // a local id is a path, not a valid file name
    let key = if vid.starts_with("local:") || !crate::stream::safe_id(vid) { format!("local-{:x}", sha2::Sha256::digest(vid)) } else { vid.to_string() };
    // files without the 2 are from before the song was checked
    paths::dir("cache/lyrics").join(format!("{key}.2.json"))
}

fn saved(vid: &str) -> Option<Value> {
    serde_json::from_slice(&std::fs::read(file(vid)).ok()?).ok()
}

pub fn cached(vid: &str) -> bool {
    file(vid).is_file()
}

/// the user's own correction, kept with the text
pub fn set_offset(vid: &str, ms: i32) {
    if let Some(mut v) = saved(vid) {
        v["offset"] = json!(ms.clamp(-20_000, 20_000));
        let _ = std::fs::write(file(vid), v.to_string());
    }
}

/// `{synced, lines, source, offset}`
pub fn fetch(vid: &str, track: &Value, info: Option<&crate::ytm::Info>) -> Value {
    if let Some(v) = saved(vid) {
        return v;
    }
    let title = track["title"].as_str().unwrap_or("");
    let artist = track["artist"].as_str().unwrap_or("");
    let dur = track["dur"].as_f64().unwrap_or(0.0) as u64;
    let artists: Vec<String> = match track["artists"].as_array().filter(|a| !a.is_empty()) {
        Some(a) => a.iter().filter_map(|x| x["name"].as_str().map(String::from)).collect(),
        None => artist.split([',', '&']).map(|x| x.trim().to_string()).collect(),
    };
    // made for this very recording
    let own = info.and_then(|i| i.lyrics.as_deref()).and_then(crate::ytm::lyrics);
    let fits = info.is_some_and(|i| i.same_length);
    let mut found = own.clone().filter(|l| l["synced"] == true && fits);
    if found.is_none() {
        let (name, who) = (clean_title(title), artists.first().cloned().unwrap_or_default());
        let name = if name.is_empty() { title.to_string() } else { name };
        let mut list = Vec::new();
        for q in [
            format!("https://lrclib.net/api/search?track_name={}&artist_name={}", enc(&name), enc(&who)),
            format!("https://lrclib.net/api/search?q={}", enc(&format!("{who} {name}"))),
        ] {
            if let Some(Value::Array(l)) = get(&q) {
                list.extend(l);
            }
            found = best_hit(&list, title, &artists, dur);
            if found.as_ref().is_some_and(|f| f["synced"] == true) {
                break;
            }
        }
        if let Some(f) = found.as_mut() {
            f["source"] = json!("LRCLIB");
        }
    }
    // the right words without times
    if found.as_ref().map_or(true, |f| f["synced"] != true) {
        if let Some(mut l) = own {
            l["synced"] = json!(false);
            found = Some(l);
        }
    }
    match found {
        Some(v) => {
            let _ = std::fs::write(file(vid), v.to_string());
            v
        }
        None => json!({"synced": false, "lines": []}),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn titles_lose_decorations() {
        assert_eq!(clean_title("Get Lucky (feat. Pharrell) [Official Video]"), "Get Lucky");
        assert_eq!(clean_title("Song - Remastered 2011"), "Song");
        assert_eq!(clean_title("Plain"), "Plain");
    }

    #[test]
    fn lrc_parsing() {
        let l = parse_lrc("[ar:X]\n[00:12.50] Hello\n[00:05.00][00:30.25] Echo\n[01:00.00]\n");
        assert_eq!(l[0]["text"], "Echo");
        assert_eq!(l[0]["t"], 5000);
        assert_eq!(l[1]["t"], 12500);
        assert_eq!(l.len(), 4);
        assert_eq!(l[3]["t"], 60000);
    }

    #[test]
    fn an_offset_moves_every_line() {
        let l = parse_lrc("[offset:+500]\n[00:10.00] a\n[00:00.10] b\n");
        assert_eq!((l[0]["t"].as_u64(), l[1]["t"].as_u64()), (Some(0), Some(9500)));
    }

    #[test]
    fn only_the_same_song_counts_and_times_need_the_same_length() {
        let r = |t: &str, a: &str, d: f64, text: &str| json!({"trackName": t, "artistName": a, "duration": d, "syncedLyrics": format!("[00:01.00] {text}"), "plainLyrics": text});
        let who = ["Paramore".to_string(), "Guest".to_string()];
        let list = [r("Ignorance", "Someone Else", 219.0, "wrong artist"), r("Ignorance Is Bliss", "Paramore", 219.0, "wrong song"), r("Ignorance (Live)", "Paramore", 260.0, "live"), r("Ignorance", "Paramore feat. Guest", 218.0, "right")];
        let hit = best_hit(&list, "Ignorance", &who, 219).unwrap();
        assert!(hit["synced"] == true && hit["lines"][0]["text"] == "right");
        let far = best_hit(&list[..3], "Ignorance", &who, 219).unwrap();
        assert!(far["synced"] == false && far["lines"][0]["text"] == "live");
        assert!(best_hit(&list[..2], "Ignorance", &who, 219).is_none());
    }
}
