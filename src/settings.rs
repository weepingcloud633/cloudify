use crate::paths;
use serde_json::{json, Value};
use std::sync::Mutex;

static S: Mutex<Option<Value>> = Mutex::new(None);

fn file() -> std::path::PathBuf {
    paths::dir("data").join("settings.json")
}

fn defaults() -> Value {
    json!({"quality": "high", "dynamicColor": true, "reduceMotion": false, "autoRadio": true, "cacheLimitMB": 2048, "volume": 0.8, "graphics": "auto", "themeMode": "dark", "accent": "", "spotifyId": "", "spotifySecret": "", "themeId": "", "recent": [], "eq": [0, 0, 0, 0, 0, 0], "eqPreset": "Flat", "localFolders": [], "autoUpdate": true, "closeToTray": true, "autostart": false, "speed": 1.0, "pitch": 0, "normalize": false, "crossfade": 0, "preamp": 0, "outputDevice": "", "eqCustom": [], "offline": false, "discordAppId": "", "discordPresence": false, "searchHistory": [], "language": "auto", "rightPanel": "now", "layout": "spotify", "classicPanel": "", "libraryCompact": false, "plugins": false, "window": {}, "immShape": "wavy", "immTheme": "liquid", "immLayout": "center", "immBars": "bars", "lyricsSize": 1.0})
}

fn load() -> Value {
    let mut v = defaults();
    if let Some(Value::Object(saved)) = std::fs::read(file()).ok().and_then(|b| serde_json::from_slice::<Value>(&b).ok()) {
        for (k, x) in saved {
            if v.get(&k).is_some_and(|d| std::mem::discriminant(d) == std::mem::discriminant(&x)) {
                v[k] = x;
            }
        }
    }
    let secret = v["spotifySecret"].as_str().unwrap_or("").to_string();
    if crate::vault::is_sealed(&secret) {
        v["spotifySecret"] = json!(crate::vault::open(&secret).unwrap_or_default());
    } else if !secret.is_empty() {
        store(&v); // saved in plain text by an older version
    }
    v
}

/// the secret is written sealed, or not at all
fn store(v: &Value) {
    let mut out = v.clone();
    if let Some(s) = v["spotifySecret"].as_str().filter(|s| !s.is_empty()) {
        out["spotifySecret"] = json!(crate::vault::seal(s).unwrap_or_default());
    }
    let tmp = file().with_extension("tmp");
    if std::fs::write(&tmp, serde_json::to_vec(&out).unwrap_or_default()).is_ok() {
        let _ = std::fs::rename(&tmp, file());
    }
}

/// for the interface: says that there is a secret, not what it is
pub fn shown(mut v: Value) -> Value {
    v["spotifySecretSet"] = json!(v["spotifySecret"].as_str().is_some_and(|s| !s.is_empty()));
    v["spotifySecret"] = json!("");
    v
}

pub fn get() -> Value {
    S.lock().unwrap().get_or_insert_with(load).clone()
}

/// only known keys of the right type
pub fn patch(p: &Value) -> Value {
    let mut g = S.lock().unwrap();
    let cur = g.get_or_insert_with(load);
    if let Value::Object(m) = p {
        for (k, x) in m {
            if cur.get(k).is_some_and(|d| std::mem::discriminant(d) == std::mem::discriminant(x)) {
                cur[k.as_str()] = x.clone();
            }
        }
    }
    if !["dark", "light", "amoled"].contains(&cur["themeMode"].as_str().unwrap_or("")) {
        cur["themeMode"] = json!("dark");
    }
    let tid = cur["themeId"].as_str().unwrap_or("").to_string();
    if !tid.is_empty() && !tid.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-') {
        cur["themeId"] = json!("");
    }
    let acc = cur["accent"].as_str().unwrap_or("").to_string();
    if !acc.is_empty() && !(acc.len() == 7 && acc.starts_with('#')) {
        cur["accent"] = json!("");
    }
    if !["auto", "d3d12", "opengl"].contains(&cur["graphics"].as_str().unwrap_or("")) {
        cur["graphics"] = json!("auto");
    }
    if cur["quality"] != "low" && cur["quality"] != "high" {
        cur["quality"] = json!("high");
    }
    if let Some(a) = cur["eq"].as_array_mut() {
        a.resize(6, json!(0));
        for g in a.iter_mut() {
            *g = json!(g.as_f64().unwrap_or(0.0).clamp(-12.0, 12.0));
        }
    }
    if cur["eqPreset"].as_str().is_some_and(|n| n.len() > 40) {
        cur["eqPreset"] = json!("Flat");
    }
    let sp = cur["speed"].as_f64().unwrap_or(1.0).clamp(0.5, 2.0);
    cur["speed"] = json!(sp);
    cur["pitch"] = json!(cur["pitch"].as_f64().unwrap_or(0.0).clamp(-12.0, 12.0).round());
    cur["crossfade"] = json!(cur["crossfade"].as_f64().unwrap_or(0.0).clamp(0.0, 12.0).round());
    cur["preamp"] = json!(cur["preamp"].as_f64().unwrap_or(0.0).clamp(-12.0, 12.0));
    if cur["outputDevice"].as_str().is_some_and(|n| n.len() > 200) {
        cur["outputDevice"] = json!("");
    }
    if let Some(a) = cur["searchHistory"].as_array_mut() {
        a.retain(|x| x.as_str().is_some_and(|s| !s.is_empty() && s.len() < 120));
        a.truncate(12);
    }
    if !["auto", "en", "es", "fr", "de", "pt", "ru", "ar"].contains(&cur["language"].as_str().unwrap_or("")) {
        cur["language"] = json!("auto");
    }
    let did = cur["discordAppId"].as_str().unwrap_or("").to_string();
    if !did.bytes().all(|b| b.is_ascii_digit()) || did.len() > 24 {
        cur["discordAppId"] = json!("");
    }
    if let Some(a) = cur["eqCustom"].as_array_mut() {
        a.truncate(30);
    }
    if let Some(a) = cur["localFolders"].as_array_mut() {
        a.retain(|f| f.as_str().is_some_and(|s| !s.is_empty() && s.len() < 400));
        a.truncate(12);
    }
    if let Some(a) = cur["recent"].as_array_mut() {
        a.truncate(24);
    }
    for (k, known) in [("immShape", &["wavy", "circle", "rounded"][..]), ("immTheme", &["liquid", "cover", "aurora", "duotone", "sunset", "ink", "paper", "vinyl"]), ("immLayout", &["center", "split", "lyrics", "poster"]), ("immBars", &["bars", "line", "dots", "off"])] {
        if !known.contains(&cur[k].as_str().unwrap_or("")) {
            cur[k] = json!(known[0]);
        }
    }
    cur["lyricsSize"] = json!(cur["lyricsSize"].as_f64().unwrap_or(1.0).clamp(0.7, 1.6));
    let mb = cur["cacheLimitMB"].as_i64().unwrap_or(2048).clamp(256, 51200);
    cur["cacheLimitMB"] = json!(mb);
    store(cur);
    cur.clone()
}

pub fn quality_low() -> bool {
    get()["quality"] == "low"
}

pub fn cache_limit_bytes() -> u64 {
    get()["cacheLimitMB"].as_u64().unwrap_or(2048) * 1024 * 1024
}

#[cfg(test)]
mod tests {
    use super::*;

    static ONE: Mutex<()> = Mutex::new(()); // both tests write the same file

    #[test]
    fn patch_checks_types_and_ranges() {
        let _one = ONE.lock().unwrap();
        let _ = patch(&json!({"quality": "low", "cacheLimitMB": 99999999, "bogus": 1, "autoRadio": "yes", "immTheme": "x"}));
        let s = get();
        assert_eq!(s["quality"], "low");
        assert_eq!(s["cacheLimitMB"], 51200);
        assert!(s.get("bogus").is_none() && s["immTheme"] == "liquid");
        assert_eq!(s["autoRadio"], true);
        let _ = patch(&json!({"quality": "high", "cacheLimitMB": 2048}));
    }

    #[test]
    fn the_spotify_secret_is_sealed_on_disk_and_old_plain_text_is_migrated() {
        let _one = ONE.lock().unwrap();
        let mut plain = defaults();
        plain["spotifySecret"] = json!("s3cret-value");
        std::fs::write(file(), plain.to_string()).unwrap();
        assert_eq!(load()["spotifySecret"], "s3cret-value");
        let disk = std::fs::read_to_string(file()).unwrap();
        assert!(!disk.contains("s3cret-value") && disk.contains("dpapi:"));
        assert_eq!(load()["spotifySecret"], "s3cret-value");
        let s = shown(load());
        assert!(s["spotifySecretSet"] == true && s["spotifySecret"] == "");
    }
}
