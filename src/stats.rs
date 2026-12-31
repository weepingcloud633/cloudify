use crate::profiles;
use serde_json::{json, Value};
use std::collections::HashMap;
use std::io::Write;

fn file() -> std::path::PathBuf {
    profiles::dir().join("plays.jsonl")
}

fn now() -> u64 {
    std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0)
}

pub fn log_play(track: &Value, secs: u64) {
    let id = track["id"].as_str().unwrap_or("");
    if id.is_empty() || secs < 20 {
        return;
    }
    let line = json!({"t": now(), "id": id, "title": track["title"], "artist": track["artist"], "artists": track["artists"], "album": track["album"], "dur": track["dur"], "thumb": track["thumb"], "secs": secs});
    // past 3 MB the older half goes
    if std::fs::metadata(file()).map(|m| m.len() > 3_000_000).unwrap_or(false) {
        if let Ok(text) = std::fs::read_to_string(file()) {
            let lines: Vec<&str> = text.lines().collect();
            let _ = std::fs::write(file(), lines[lines.len() / 2..].join("\n") + "\n");
        }
    }
    if let Ok(mut f) = std::fs::OpenOptions::new().create(true).append(true).open(file()) {
        let _ = writeln!(f, "{line}");
    }
}

pub fn on_repeat() -> Vec<Value> {
    most_played(&std::fs::read_to_string(file()).unwrap_or_default(), now().saturating_sub(30 * 86400))
}

/// at least three plays since `since`, most first
fn most_played(text: &str, since: u64) -> Vec<Value> {
    let mut songs: HashMap<String, (Value, u64)> = HashMap::new();
    for v in text.lines().filter_map(|l| serde_json::from_str::<Value>(l).ok()).filter(|v| v["t"].as_u64().unwrap_or(0) >= since) {
        let id = v["id"].as_str().unwrap_or("").to_string();
        let e = songs.entry(id).or_insert((Value::Null, 0));
        *e = (v, e.1 + 1);
    }
    let mut top: Vec<_> = songs.into_values().filter(|s| s.1 >= 3).collect();
    top.sort_by(|a, b| b.1.cmp(&a.1).then(b.0["t"].as_u64().cmp(&a.0["t"].as_u64())));
    top.into_iter().take(30).map(|(v, _)| json!({"id": v["id"], "title": v["title"], "artist": v["artist"], "artists": v["artists"], "album": v["album"].as_str().unwrap_or(""), "dur": v["dur"].as_u64().unwrap_or(0), "thumb": v["thumb"]})).collect()
}

/// `{totalSecs, plays, weekSecs, songs, artists, days: [secs x14]}`
pub fn summary() -> Value {
    let text = std::fs::read_to_string(file()).unwrap_or_default();
    let off = crate::paths::utc_offset_secs();
    let today = (now() as i64 + off) / 86400;
    let (mut total, mut plays, mut week) = (0u64, 0u64, 0u64);
    let mut songs: HashMap<String, (Value, u64)> = HashMap::new();
    let mut artists: HashMap<String, (u64, u64)> = HashMap::new();
    let mut days = [0u64; 14];
    for l in text.lines() {
        let Ok(v) = serde_json::from_str::<Value>(l) else { continue };
        let secs = v["secs"].as_u64().unwrap_or(0);
        let day = (v["t"].as_u64().unwrap_or(0) as i64 + off) / 86400;
        total += secs;
        plays += 1;
        let ago = today - day;
        if (0..7).contains(&ago) {
            week += secs;
        }
        if (0..14).contains(&ago) {
            days[(13 - ago) as usize] += secs;
        }
        let e = songs.entry(v["id"].as_str().unwrap_or("").to_string()).or_insert((v.clone(), 0));
        e.1 += 1;
        let name = crate::mixes::lead_artist(&v);
        if !name.is_empty() {
            let a = artists.entry(name).or_default();
            a.0 += secs;
            a.1 += 1;
        }
    }
    let mut s: Vec<_> = songs.into_values().collect();
    s.sort_by(|a, b| b.1.cmp(&a.1));
    let mut a: Vec<_> = artists.into_iter().collect();
    a.sort_by(|x, y| y.1 .0.cmp(&x.1 .0));
    json!({
        "totalSecs": total, "plays": plays, "weekSecs": week,
        "songs": s.iter().take(10).map(|(v, n)| json!({"id": v["id"], "title": v["title"], "artist": v["artist"], "thumb": v["thumb"], "plays": n})).collect::<Vec<_>>(),
        "artists": a.iter().take(10).map(|(n, (secs, p))| json!({"name": n, "secs": secs, "plays": p})).collect::<Vec<_>>(),
        "days": days,
    })
}

#[cfg(test)]
mod tests {
    #[test]
    fn on_repeat_needs_three_recent_plays() {
        let line = |t: u64, id: &str| format!("{{\"t\":{t},\"id\":\"{id}\",\"title\":\"{id}\"}}\n");
        let text: String = [(1, "old"), (2, "old"), (3, "old"), (50, "a"), (51, "a"), (52, "a"), (53, "b"), (54, "b"), (55, "c"), (56, "c"), (57, "c"), (58, "c")].iter().map(|(t, i)| line(*t, i)).collect();
        let got = super::most_played(&text, 40);
        assert_eq!(got.iter().map(|v| v["id"].as_str().unwrap()).collect::<Vec<_>>(), ["c", "a"]);
    }
}
