use crate::ytm::{biggest, column, found, post, row_track, text, Byline};
use serde_json::{json, Value};

const UA: &str = "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:128.0) Gecko/20100101 Firefox/128.0";
const ALBUMS: &str = "EgWKAQIYAWoMEA4QChADEAQQCRAF";
const ARTISTS: &str = "EgWKAQIgAWoMEA4QChADEAQQCRAF";

fn search_kind(q: &str, params: &str) -> Vec<Value> {
    let Ok(resp) = post("search", json!({"query": q, "params": params})) else { return vec![] };
    found(&resp, "musicResponsiveListItemRenderer")
        .into_iter()
        .filter_map(|r| {
            let id = r["navigationEndpoint"]["browseEndpoint"]["browseId"].as_str()?;
            Some(json!({"browseId": id, "title": text(column(r, 0)), "sub": text(column(r, 1)), "thumb": biggest(&r["thumbnail"]["musicThumbnailRenderer"]["thumbnail"]["thumbnails"])}))
        })
        .collect()
}

pub fn search_all(q: &str) -> Value {
    let (a, b) = (q.to_string(), q.to_string());
    let albums = std::thread::spawn(move || search_kind(&a, ALBUMS));
    let artists = std::thread::spawn(move || search_kind(&b, ARTISTS));
    let songs = crate::ytm::search_songs(q).unwrap_or(Value::Array(vec![]));
    json!({
        "songs": songs,
        "albums": albums.join().unwrap_or_default().into_iter().take(10).collect::<Vec<_>>(),
        "artists": artists.join().unwrap_or_default().into_iter().take(8).collect::<Vec<_>>(),
    })
}

/// `{title, sub, artists, thumb, tracks}`; `album` and `thumb` are what the page that led here shows
pub fn album_tracks(browse_id: &str, album: &str, thumb: &str) -> Result<Value, String> {
    read_album(&post("browse", json!({"browseId": browse_id}))?, browse_id, album, thumb).ok_or_else(|| "Could not open that album".into())
}

fn read_album(resp: &Value, browse_id: &str, album: &str, thumb: &str) -> Option<Value> {
    let headers = found(resp, "musicResponsiveHeaderRenderer");
    let head = headers.first().copied().unwrap_or(&Value::Null);
    let title = Some(text(&head["title"])).filter(|t| !t.is_empty()).unwrap_or_else(|| album.to_string());
    let mut by = Byline::default();
    by.read(&head["straplineTextOne"]);
    let pic = found(&head["thumbnail"], "thumbnails").first().map(|t| biggest(t).to_string()).filter(|p| !p.is_empty()).unwrap_or_else(|| thumb.to_string());
    let tracks: Vec<Value> = found(resp, "musicResponsiveListItemRenderer")
        .into_iter()
        .filter_map(row_track)
        .map(|mut t| {
            if t["artist"] == "" {
                t["artist"] = json!(by.artist());
                t["artists"] = json!(by.artists);
            }
            t["album"] = json!(title);
            t["albumId"] = json!(browse_id);
            t["thumb"] = json!(pic);
            t
        })
        .collect();
    // "Album • 2022", then "18 songs • 1 hour, 14 minutes"
    let sub = [by.artist(), text(&head["subtitle"]), text(&head["secondSubtitle"])].into_iter().filter(|s| !s.is_empty()).collect::<Vec<_>>().join(" • ");
    (!tracks.is_empty()).then(|| json!({"title": title, "sub": sub, "artists": by.artists, "thumb": pic, "tracks": tracks}))
}

/// (browse id, name, picture); the same name beats the first hit
pub fn find_artist(name: &str) -> Option<(String, String, String)> {
    let hits = search_kind(name, ARTISTS);
    let same = |h: &&Value| h["title"].as_str().is_some_and(|t| t.to_lowercase() == name.to_lowercase());
    let hit = hits.iter().find(same).or(hits.first())?;
    Some((hit["browseId"].as_str()?.to_string(), hit["title"].as_str().unwrap_or(name).to_string(), hit["thumb"].as_str().unwrap_or("").to_string()))
}

pub fn artist_page(browse_id: &str, name: &str, thumb_url: &str) -> Result<Value, String> {
    let resp = post("browse", json!({"browseId": browse_id}))?;
    let h = &resp["header"];
    let hdr = if h["musicImmersiveHeaderRenderer"].is_object() { &h["musicImmersiveHeaderRenderer"] } else { &h["musicVisualHeaderRenderer"] };
    let title = Some(text(&hdr["title"])).filter(|t| !t.is_empty()).unwrap_or_else(|| name.to_string());
    let desc = text(&hdr["description"]).chars().take(280).collect::<String>();
    let pic = Some(biggest(&hdr["thumbnail"]["musicThumbnailRenderer"]["thumbnail"]["thumbnails"])).filter(|p| !p.is_empty()).unwrap_or(thumb_url).to_string();
    let mut songs: Vec<Value> = found(&resp["contents"], "musicResponsiveListItemRenderer").into_iter().filter_map(row_track).collect();
    for s in songs.iter_mut().filter(|s| s["artist"] == "") {
        s["artist"] = json!(title);
        s["artists"] = json!([{"name": title, "id": browse_id}]);
    }
    let (mut albums, mut fans): (Vec<Value>, Vec<Value>) = (Vec::new(), Vec::new());
    for r in found(&resp["contents"], "musicTwoRowItemRenderer") {
        let id = r["navigationEndpoint"]["browseEndpoint"]["browseId"].as_str().unwrap_or("");
        let item = json!({"browseId": id, "title": text(&r["title"]), "sub": text(&r["subtitle"]), "thumb": biggest(&r["thumbnailRenderer"]["musicThumbnailRenderer"]["thumbnail"]["thumbnails"])});
        if id.starts_with("MPRE") {
            albums.push(item);
        } else if id.starts_with("UC") {
            fans.push(item);
        }
    }
    if songs.is_empty() && albums.is_empty() {
        return Err("Could not open that artist".into());
    }
    songs.truncate(25);
    albums.truncate(20);
    fans.truncate(12);
    Ok(json!({"id": browse_id, "name": title, "desc": desc, "listeners": text(&hdr["monthlyListenerCount"]), "thumb": pic, "songs": songs, "albums": albums, "fans": fans}))
}

pub fn suggest(q: &str) -> Vec<String> {
    let Ok(resp) = post("music/get_search_suggestions", json!({"input": q})) else { return vec![] };
    let mut out = Vec::new();
    if let Some(sections) = resp["contents"].as_array() {
        for s in sections {
            for it in s["searchSuggestionsSectionRenderer"]["contents"].as_array().into_iter().flatten() {
                let runs = it["searchSuggestionRenderer"]["suggestion"]["runs"].as_array();
                if let Some(r) = runs {
                    let t: String = r.iter().filter_map(|x| x["text"].as_str()).collect::<Vec<_>>().concat();
                    if !t.is_empty() && !out.contains(&t) {
                        out.push(t);
                    }
                }
            }
        }
    }
    out.truncate(6);
    out
}

// Spotify, with the user's own keys

fn spotify_token(id: &str, secret: &str) -> Result<String, String> {
    use base64::{engine::general_purpose::STANDARD, Engine};
    let auth = STANDARD.encode(format!("{id}:{secret}"));
    let r: Value = ureq::post("https://accounts.spotify.com/api/token")
        .set("Authorization", &format!("Basic {auth}"))
        .send_form(&[("grant_type", "client_credentials")])
        .map_err(|_| "Spotify rejected the Client ID or secret".to_string())?
        .into_json()
        .map_err(|e| e.to_string())?;
    r["access_token"].as_str().map(String::from).ok_or_else(|| "Spotify sent no token".into())
}

/// no YouTube id: matched when played
pub fn spotify_search(q: &str, id: &str, secret: &str) -> Result<Value, String> {
    let token = spotify_token(id, secret)?;
    let r: Value = ureq::get("https://api.spotify.com/v1/search")
        .set("Authorization", &format!("Bearer {token}"))
        .query("q", q)
        .query("type", "track")
        .query("limit", "10")
        .call()
        .map_err(|e| format!("Spotify search failed: {e}"))?
        .into_json()
        .map_err(|e| e.to_string())?;
    let items: Vec<Value> = r["tracks"]["items"]
        .as_array()
        .map(|a| {
            a.iter()
                .map(|t| {
                    json!({
                        "id": "", "spotify": t["id"],
                        "title": t["name"],
                        "artist": t["artists"].as_array().map(|x| x.iter().filter_map(|a| a["name"].as_str()).collect::<Vec<_>>().join(", ")).unwrap_or_default(),
                        "album": t["album"]["name"],
                        "dur": t["duration_ms"].as_u64().unwrap_or(0) / 1000,
                        "thumb": t["album"]["images"].as_array().and_then(|i| i.get(1).or(i.first())).and_then(|i| i["url"].as_str()).unwrap_or(""),
                    })
                })
                .collect()
        })
        .unwrap_or_default();
    Ok(Value::Array(items))
}

pub struct Link {
    pub kind: String,
    pub id: String,
}

pub fn parse_spotify_link(url: &str) -> Option<Link> {
    let rest = url.split("open.spotify.com/").nth(1)?;
    let mut parts = rest.split(|c| c == '/' || c == '?').filter(|p| !p.is_empty() && !p.starts_with("intl-"));
    let kind = parts.next()?.to_string();
    let id = parts.next()?.to_string();
    if !["playlist", "album", "track"].contains(&kind.as_str()) || id.len() != 22 || !id.bytes().all(|b| b.is_ascii_alphanumeric()) {
        return None;
    }
    Some(Link { kind, id })
}

fn wanted(title: &str, artist: &str, ms: u64) -> crate::library::Wanted {
    crate::library::Wanted { title: title.into(), artist: artist.split(',').next().unwrap_or("").trim().into(), dur: (ms / 1000) as u32, raw: String::new() }
}

fn api_get(token: &str, url: &str) -> Result<Value, String> {
    ureq::get(url).set("Authorization", &format!("Bearer {token}")).call().map_err(|e| format!("Spotify said no ({e}). The playlist may be private."))?.into_json().map_err(|e| e.to_string())
}

fn names(artists: &Value) -> String {
    artists.as_array().map(|a| a.iter().filter_map(|x| x["name"].as_str()).collect::<Vec<_>>().join(", ")).unwrap_or_default()
}

/// the API with keys, else the public embed page (first 100 songs)
pub fn spotify_link(url: &str, id: &str, secret: &str) -> Result<(String, Vec<crate::library::Wanted>), String> {
    let link = parse_spotify_link(url).ok_or("That is not a Spotify playlist, album or song link")?;
    if !id.is_empty() && !secret.is_empty() {
        let token = spotify_token(id, secret)?;
        let mut songs = Vec::new();
        let name;
        match link.kind.as_str() {
            "track" => {
                let t = api_get(&token, &format!("https://api.spotify.com/v1/tracks/{}", link.id))?;
                name = t["name"].as_str().unwrap_or("Song").to_string();
                songs.push(wanted(t["name"].as_str().unwrap_or(""), &names(&t["artists"]), t["duration_ms"].as_u64().unwrap_or(0)));
            }
            "album" => {
                let a = api_get(&token, &format!("https://api.spotify.com/v1/albums/{}", link.id))?;
                name = a["name"].as_str().unwrap_or("Album").to_string();
                for t in a["tracks"]["items"].as_array().cloned().unwrap_or_default() {
                    songs.push(wanted(t["name"].as_str().unwrap_or(""), &names(&t["artists"]), t["duration_ms"].as_u64().unwrap_or(0)));
                }
            }
            _ => {
                let p = api_get(&token, &format!("https://api.spotify.com/v1/playlists/{}?fields=name,tracks.items(track(name,duration_ms,artists(name))),tracks.next", link.id))?;
                name = p["name"].as_str().unwrap_or("Playlist").to_string();
                let mut page = p["tracks"].clone();
                loop {
                    for it in page["items"].as_array().cloned().unwrap_or_default() {
                        let t = &it["track"];
                        if t["name"].is_string() {
                            songs.push(wanted(t["name"].as_str().unwrap_or(""), &names(&t["artists"]), t["duration_ms"].as_u64().unwrap_or(0)));
                        }
                    }
                    match page["next"].as_str() {
                        Some(next) if songs.len() < 3000 => page = api_get(&token, next)?,
                        _ => break,
                    }
                }
            }
        }
        return Ok((name, songs));
    }
    let html = ureq::get(&format!("https://open.spotify.com/embed/{}/{}", link.kind, link.id))
        .set("User-Agent", UA)
        .call()
        .map_err(|_| "Could not read that Spotify link. Add developer keys in Settings, or use Exportify.".to_string())?
        .into_string()
        .map_err(|e| e.to_string())?;
    let start = html.find("__NEXT_DATA__").and_then(|i| html[i..].find('>').map(|j| i + j + 1)).ok_or("Spotify did not return the song list. Add developer keys in Settings, or use Exportify.")?;
    let end = html[start..].find("</script>").map(|e| start + e).ok_or("Unreadable Spotify page")?;
    let data: Value = serde_json::from_str(&html[start..end]).map_err(|e| e.to_string())?;
    let entity = &data["props"]["pageProps"]["state"]["data"]["entity"];
    let name = entity["name"].as_str().or(entity["title"].as_str()).unwrap_or("Spotify playlist").to_string();
    let songs: Vec<_> = entity["trackList"]
        .as_array()
        .map(|a| a.iter().map(|t| wanted(t["title"].as_str().unwrap_or(""), t["subtitle"].as_str().unwrap_or(""), t["duration"].as_u64().unwrap_or(0))).collect())
        .unwrap_or_default();
    if songs.is_empty() {
        return Err("Spotify did not return the song list. Add developer keys in Settings, or use Exportify.".into());
    }
    Ok((name, songs))
}

// Exportify

use std::sync::Mutex;
static WATCH: Mutex<Option<(std::time::SystemTime, std::collections::HashSet<String>)>> = Mutex::new(None);

pub fn watch_start() {
    *WATCH.lock().unwrap() = Some((std::time::SystemTime::now(), Default::default()));
}

/// each export is reported once
pub fn watch_poll() -> Value {
    let mut g = WATCH.lock().unwrap();
    let Some((since, seen)) = g.as_mut() else { return json!([]) };
    let dir = std::env::var_os("USERPROFILE").map(std::path::PathBuf::from).unwrap_or_default().join("Downloads");
    let mut out = Vec::new();
    if let Ok(rd) = std::fs::read_dir(dir) {
        for e in rd.flatten() {
            let p = e.path();
            if p.extension().map_or(true, |x| !x.eq_ignore_ascii_case("csv")) {
                continue;
            }
            let Ok(m) = e.metadata() else { continue };
            if m.len() > 8 * 1024 * 1024 || m.modified().map_or(true, |t| t + std::time::Duration::from_secs(2) < *since) {
                continue;
            }
            let key = p.display().to_string();
            if seen.contains(&key) {
                continue;
            }
            let head = std::fs::read_to_string(&p).unwrap_or_default();
            let first = head.lines().next().unwrap_or("").to_lowercase();
            if first.contains("track") {
                seen.insert(key.clone());
                let songs = head.lines().count().saturating_sub(1);
                out.push(json!({"name": p.file_stem().map(|s| s.to_string_lossy().into_owned()).unwrap_or_default(), "path": key, "songs": songs}));
            }
        }
    }
    Value::Array(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_album_page_names_the_album_and_the_guests() {
        let link = |t: &str, id: &str| json!({"text": t, "navigationEndpoint": {"browseEndpoint": {"browseId": id}}});
        let col = |runs: Value| json!({"musicResponsiveListItemFlexColumnRenderer": {"text": {"runs": runs}}});
        let row = |id: &str, by: Value| json!({"musicResponsiveListItemRenderer": {"playlistItemData": {"videoId": id}, "flexColumns": [col(json!([{"text": id}])), col(by), col(json!([{"text": "4M plays"}]))], "fixedColumns": [{"musicResponsiveListItemFixedColumnRenderer": {"text": {"runs": [{"text": "2:05"}]}}}]}});
        let resp = json!({"h": {"musicResponsiveHeaderRenderer": {"title": {"runs": [{"text": "Real Album"}]}, "straplineTextOne": {"runs": [link("A", "UC1")]}, "subtitle": {"runs": [{"text": "Single"}, {"text": " • "}, {"text": "2026"}]}}},
            "s": [row("one", json!([])), row("two", json!([link("A", "UC1"), {"text": " & "}, link("B", "UC2")]))]});
        let a = read_album(&resp, "MPRE1", "2026", "pic").unwrap();
        assert_eq!((a["title"].as_str(), a["sub"].as_str()), (Some("Real Album"), Some("A • Single • 2026")));
        assert_eq!((a["tracks"][0]["artist"].as_str(), a["tracks"][0]["album"].as_str(), a["tracks"][0]["dur"].as_u64()), (Some("A"), Some("Real Album"), Some(125)));
        assert_eq!((a["tracks"][1]["artist"].as_str(), a["tracks"][1]["thumb"].as_str()), (Some("A, B"), Some("pic")));
    }
}
