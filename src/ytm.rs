use serde_json::{json, Value};

const SONGS: &str = "EgWKAQIIAWoMEA4QChADEAQQCRAF";
const UA: &str = "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:128.0) Gecko/20100101 Firefox/128.0";

fn send(path: &str, client: (&str, &str), mut body: Value) -> Result<Value, String> {
    body["context"] = json!({"client": {"clientName": client.0, "clientVersion": client.1, "hl": "en", "gl": "US"}});
    ureq::post(&format!("https://music.youtube.com/youtubei/v1/{path}?prettyPrint=false"))
        .set("User-Agent", UA)
        .set("Origin", "https://music.youtube.com")
        .timeout(std::time::Duration::from_secs(20))
        .send_json(body)
        .map_err(|e| e.to_string())?
        .into_json()
        .map_err(|e| e.to_string())
}

pub fn post(path: &str, body: Value) -> Result<Value, String> {
    send(path, ("WEB_REMIX", "1.20250101.01.00"), body)
}

/// every value under `key`, in document order; does not look inside a match
pub fn find<'a>(v: &'a Value, key: &str, out: &mut Vec<&'a Value>) {
    match v {
        Value::Object(m) => match m.get(key) {
            Some(x) => out.push(x),
            None => m.values().for_each(|c| find(c, key, out)),
        },
        Value::Array(a) => a.iter().for_each(|c| find(c, key, out)),
        _ => {}
    }
}

pub fn found<'a>(v: &'a Value, key: &str) -> Vec<&'a Value> {
    let mut out = Vec::new();
    find(v, key, &mut out);
    out
}

pub fn text(v: &Value) -> String {
    v["runs"].as_array().map(|a| a.iter().filter_map(|x| x["text"].as_str()).collect()).unwrap_or_default()
}

pub fn column(row: &Value, i: usize) -> &Value {
    &row["flexColumns"][i]["musicResponsiveListItemFlexColumnRenderer"]["text"]
}

pub fn biggest(thumbnails: &Value) -> &str {
    thumbnails.as_array().and_then(|a| a.last()).and_then(|t| t["url"].as_str()).unwrap_or("")
}

pub fn parse_dur(s: &str) -> Option<u32> {
    if !s.contains(':') {
        return None;
    }
    s.split(':').try_fold(0u32, |t, p| t.checked_mul(60)?.checked_add(p.trim().parse().ok()?))
}

/// a year, a length, "3.3M views" or a type: never a name
fn is_detail(s: &str) -> bool {
    let s = s.trim();
    (s.len() == 4 && s.bytes().all(|b| b.is_ascii_digit()))
        || parse_dur(s).is_some()
        || ["Song", "Video", "Album", "Single", "EP", "Episode"].contains(&s)
        || (s.starts_with(|c: char| c.is_ascii_digit()) && [" views", " view", " plays", " play", " likes", " like"].iter().any(|e| s.ends_with(e)))
}

#[derive(Default)]
pub struct Byline {
    pub artists: Vec<Value>, // {name, id}
    pub album: String,
    pub album_id: String,
    pub dur: u32,
    pub plays: String,
}

impl Byline {
    pub fn artist(&self) -> String {
        self.artists.iter().filter_map(|a| a["name"].as_str()).collect::<Vec<_>>().join(", ")
    }

    /// "Artist, Artist • Album • 2024 • 3:21" in any order: the links say which part is which
    pub fn read(&mut self, line: &Value) {
        let empty = Vec::new();
        let runs = line["runs"].as_array().unwrap_or(&empty);
        for part in runs.split(|r| r["text"].as_str().is_some_and(|t| t.trim() == "•")) {
            let id = |r: &Value| r["navigationEndpoint"]["browseEndpoint"]["browseId"].as_str().unwrap_or("").to_string();
            let whole: String = part.iter().filter_map(|r| r["text"].as_str()).collect();
            let whole = whole.trim();
            if let Some(r) = part.iter().find(|r| id(r).starts_with("MPRE")) {
                self.album = r["text"].as_str().unwrap_or("").into();
                self.album_id = id(r);
            } else if part.iter().any(|r| id(r).starts_with("UC") || id(r).starts_with("MPLA")) || (self.artists.is_empty() && self.album.is_empty() && !whole.is_empty() && !is_detail(whole)) {
                for r in part {
                    let name = r["text"].as_str().unwrap_or("").trim().trim_matches(',').trim();
                    if !name.is_empty() && !["&", "and", "x"].contains(&name) && !self.artists.iter().any(|a| a["name"] == name) {
                        self.artists.push(json!({"name": name, "id": id(r).trim_start_matches("MPLA")}));
                    }
                }
            } else if let Some(d) = parse_dur(whole) {
                self.dur = d;
            } else if whole.ends_with("plays") {
                self.plays = whole.into();
            }
        }
    }

    pub fn track(&self, id: &str, title: &str, thumb: &str) -> Value {
        json!({"id": id, "title": title, "artist": self.artist(), "artists": self.artists, "album": self.album, "albumId": self.album_id, "dur": self.dur, "thumb": thumb, "plays": self.plays})
    }
}

/// `[{id,title,artist,artists,album,albumId,dur,thumb}]`
pub fn search_songs(q: &str) -> Result<Value, String> {
    let resp = post("search", json!({"query": q, "params": SONGS})).map_err(|e| format!("search failed: {e}"))?;
    Ok(Value::Array(found(&resp, "musicResponsiveListItemRenderer").into_iter().filter_map(row_track).collect()))
}

/// a song in a list: search results, an artist's top songs, an album
pub fn row_track(r: &Value) -> Option<Value> {
    let id = r["playlistItemData"]["videoId"].as_str()?;
    let mut b = Byline::default();
    for i in 1..r["flexColumns"].as_array()?.len() {
        b.read(column(r, i));
    }
    if let Some(d) = parse_dur(&text(&r["fixedColumns"][0]["musicResponsiveListItemFixedColumnRenderer"]["text"])) {
        b.dur = d;
    }
    Some(b.track(id, &text(column(r, 0)), biggest(&r["thumbnail"]["musicThumbnailRenderer"]["thumbnail"]["thumbnails"])))
}

fn panel_track(r: &Value) -> Option<Value> {
    let mut b = Byline::default();
    b.read(&r["longBylineText"]);
    b.dur = parse_dur(&text(&r["lengthText"])).unwrap_or(0);
    Some(b.track(r["videoId"].as_str()?, &text(&r["title"]), biggest(&r["thumbnail"]["thumbnails"])))
}

/// the songs of a queue. A song and its music video come as a pair: only the first counts
fn panel(resp: &Value) -> Vec<Value> {
    fn walk<'a>(v: &'a Value, out: &mut Vec<&'a Value>) {
        match v {
            Value::Object(m) => {
                if let Some(w) = m.get("playlistPanelVideoWrapperRenderer") {
                    walk(&w["primaryRenderer"], out)
                } else if let Some(r) = m.get("playlistPanelVideoRenderer") {
                    out.push(r)
                } else {
                    m.values().for_each(|c| walk(c, out))
                }
            }
            Value::Array(a) => a.iter().for_each(|c| walk(c, out)),
            _ => {}
        }
    }
    let mut rows = Vec::new();
    walk(resp, &mut rows);
    rows.into_iter().filter_map(panel_track).collect()
}

fn next(vid: &str) -> Result<Value, String> {
    post("next", json!({"videoId": vid, "playlistId": format!("RDAMVM{vid}"), "params": "wAEB", "isAudioOnly": true}))
}

pub fn radio(vid: &str) -> Result<Value, String> {
    let items = panel(&next(vid).map_err(|e| format!("radio failed: {e}"))?);
    if items.is_empty() {
        return Err("No radio for this song".into());
    }
    Ok(Value::Array(crate::mixes::spread(items, 3, 4)))
}

/// a saved song with what YouTube Music says about it; its title stays
pub fn repair(old: &Value, info: &Value) -> Value {
    let mut t = old.clone();
    if info["artist"].as_str().is_some_and(|a| !a.is_empty()) {
        t["artist"] = info["artist"].clone();
    }
    t["artists"] = info["artists"].clone();
    if info["album"].as_str().is_some_and(|a| !a.is_empty()) || is_detail(old["album"].as_str().unwrap_or("")) {
        t["album"] = info["album"].clone();
    }
    t["albumId"] = info["albumId"].clone();
    if old["dur"].as_f64().unwrap_or(0.0) <= 0.0 {
        t["dur"] = info["dur"].clone();
    }
    t
}

/// many songs at once. One unknown id fails the whole request, so its halves are tried
pub fn infos(ids: &[String]) -> Vec<Value> {
    match post("music/get_queue", json!({"videoIds": ids})) {
        Ok(r) => panel(&r["queueDatas"]),
        Err(e) if ids.len() > 1 && (e.contains("404") || e.contains("400")) => {
            let (a, b) = ids.split_at(ids.len() / 2);
            [infos(a), infos(b)].concat()
        }
        Err(_) => vec![],
    }
}

pub struct Info {
    pub track: Value,
    /// where YouTube Music keeps the lyrics
    pub lyrics: Option<String>,
    /// their times fit this recording (a music video can have an intro)
    pub same_length: bool,
}

/// what YouTube Music itself says about one song
pub fn info(vid: &str) -> Result<Info, String> {
    read_info(vid, &next(vid)?).ok_or_else(|| "Unknown song".into())
}

fn read_info(vid: &str, resp: &Value) -> Option<Info> {
    let rows = found(resp, "playlistPanelVideoRenderer");
    let own = rows.iter().find(|r| r["videoId"] == vid)?;
    let mut track = panel_track(own)?;
    let audio = found(own, "musicVideoType").iter().any(|t| *t == "MUSIC_VIDEO_TYPE_ATV");
    let mut same_length = audio;
    // the album is only on the song's half of the pair
    let pair = found(resp, "playlistPanelVideoWrapperRenderer").into_iter().find(|w| found(w, "videoId").iter().any(|v| *v == vid));
    let twin = pair.and_then(|w| found(w, "playlistPanelVideoRenderer").into_iter().find(|r| r["videoId"] != vid)).and_then(panel_track);
    if let Some(t) = twin {
        same_length |= t["dur"].as_i64().unwrap_or(0).abs_diff(track["dur"].as_i64().unwrap_or(0)) <= 1;
        if track["album"] == "" {
            for k in ["album", "albumId", "artist", "artists"] {
                track[k] = t[k].clone();
            }
        }
    }
    let lyrics = found(resp, "tabRenderer").iter().flat_map(|t| found(&t["endpoint"], "browseId")).filter_map(|b| b.as_str()).find(|b| b.starts_with("MPLY")).map(String::from);
    Some(Info { track, lyrics, same_length })
}

/// `{synced, lines, source}`
pub fn lyrics(browse_id: &str) -> Option<Value> {
    // only the phone app gets the times
    if let Ok(r) = send("browse", ("ANDROID_MUSIC", "7.21.50"), json!({"browseId": browse_id})) {
        if let Some(v) = timed(&r) {
            return Some(v);
        }
    }
    let r = post("browse", json!({"browseId": browse_id})).ok()?;
    let shelf = *found(&r, "musicDescriptionShelfRenderer").first()?;
    let lines: Vec<Value> = text(&shelf["description"]).lines().map(|l| json!({"t": 0, "text": l.trim()})).collect();
    (!lines.is_empty()).then(|| json!({"synced": false, "lines": lines, "source": text(&shelf["footer"]).trim_start_matches("Source: ")}))
}

fn timed(r: &Value) -> Option<Value> {
    let lines: Vec<Value> = found(r, "timedLyricsData")
        .first()?
        .as_array()?
        .iter()
        .filter_map(|l| {
            let t: u64 = l["cueRange"]["startTimeMilliseconds"].as_str()?.parse().ok()?;
            let words = l["lyricLine"].as_str()?.trim();
            Some(json!({"t": t, "text": if words == "♪" { "" } else { words }}))
        })
        .collect();
    let source = found(r, "sourceMessage").first().and_then(|s| s.as_str()).unwrap_or("").trim_start_matches("Source: ").to_string();
    (!lines.is_empty()).then(|| json!({"synced": true, "lines": lines, "source": source}))
}

/// `[{title, names}]`: performed by, written by, produced by
pub fn credits(vid: &str) -> Result<Value, String> {
    let r = post("browse", json!({"browseId": format!("MPTC{vid}")}))?;
    let out: Vec<Value> = found(&r, "dismissableDialogContentSectionRenderer")
        .into_iter()
        .map(|s| json!({"title": text(&s["title"]), "names": text(&s["subtitle"]).lines().map(str::trim).filter(|n| !n.is_empty()).collect::<Vec<_>>()}))
        .filter(|s| s["names"].as_array().is_some_and(|n| !n.is_empty()))
        .collect();
    if out.is_empty() { Err("No credits for this song".into()) } else { Ok(Value::Array(out)) }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn line(runs: &[(&str, &str)]) -> Value {
        json!({"runs": runs.iter().map(|(t, id)| if id.is_empty() { json!({"text": t}) } else { json!({"text": t, "navigationEndpoint": {"browseEndpoint": {"browseId": id}}}) }).collect::<Vec<_>>()})
    }

    fn read(runs: &[(&str, &str)]) -> Value {
        let mut b = Byline::default();
        b.read(&line(runs));
        b.track("x", "t", "")
    }

    #[test]
    fn every_artist_is_named_and_a_year_is_never_a_name() {
        let t = read(&[("Song", ""), (" • ", ""), ("Kendrick Lamar", "UC1"), (" & ", ""), ("Travis Scott", "UC2"), (" • ", ""), ("Album", "MPREb_1"), (" • ", ""), ("3:21", "")]);
        assert_eq!((t["artist"].as_str(), t["album"].as_str(), t["dur"].as_u64()), (Some("Kendrick Lamar, Travis Scott"), Some("Album"), Some(201)));
        assert_eq!(t["artists"][1], json!({"name": "Travis Scott", "id": "UC2"}));
        let t = read(&[("HOL!", "UC1"), (" • ", ""), ("3.3M views", ""), (" • ", ""), ("36K likes", "")]);
        assert_eq!((t["artist"].as_str(), t["album"].as_str()), (Some("HOL!"), Some("")));
        let t = read(&[("Single", ""), (" • ", ""), ("2026", "")]);
        assert_eq!((t["artist"].as_str(), t["album"].as_str()), (Some(""), Some("")));
        let fixed = repair(&json!({"id": "x", "title": "Mine", "artist": "Paramore", "album": "2026", "dur": 9}), &read(&[("Paramore", "UC1"), (", ", ""), ("Guest", "UC2"), (" • ", ""), ("Brand New Eyes", "MPREb_2"), (" • ", ""), ("2026", "")]));
        assert_eq!((fixed["title"].as_str(), fixed["artist"].as_str(), fixed["album"].as_str(), fixed["dur"].as_u64()), (Some("Mine"), Some("Paramore, Guest"), Some("Brand New Eyes"), Some(9)));
        // no links at all, and an artist whose name is a year
        assert_eq!(read(&[("Someone", ""), (" • ", ""), ("2026", "")])["artist"], "Someone");
        assert_eq!(read(&[("1914", "UC9"), (" • ", ""), ("2018", "")])["artist"], "1914");
    }

    #[test]
    fn a_video_borrows_the_album_of_its_song_but_not_the_lyrics_times() {
        let row = |id: &str, by: Value, len: &str| json!({"playlistPanelVideoRenderer": {"videoId": id, "title": {"runs": [{"text": "T"}]}, "longBylineText": by, "lengthText": {"runs": [{"text": len}]}}});
        let resp = json!({"a": [{"playlistPanelVideoWrapperRenderer": {
            "primaryRenderer": row("vid", line(&[("A", "UC1"), (" • ", ""), ("5M views", "")]), "4:10"),
            "counterpart": [{"counterpartRenderer": row("aud", line(&[("A", "UC1"), (", ", ""), ("B", "UC2"), (" • ", ""), ("Real", "MPREb_1"), (" • ", ""), ("2026", "")]), "3:50")}]}}]});
        assert_eq!(panel(&resp).len(), 1);
        let i = read_info("vid", &resp).unwrap();
        assert_eq!((i.track["album"].as_str(), i.track["artist"].as_str(), i.same_length), (Some("Real"), Some("A, B"), false));
    }
}
