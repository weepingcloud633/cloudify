//! Plugins: small Rhai scripts (docs/plugins.md). A script can only call the functions registered in `engine`,
//! so files, the network, other programs, the library and the settings are out of reach.
use rhai::{CallFnOptions, Dynamic, Engine, EvalAltResult, Map, OptimizationLevel, Scope, AST, FLOAT, INT};
use serde_json::{json, Value};
use std::cell::RefCell;
use std::collections::HashMap;
use std::io::Read;
use std::path::PathBuf;
use std::rc::Rc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::mpsc::{channel, Sender};
use std::sync::{Mutex, OnceLock};
use std::time::{Duration, Instant};

const PERMISSIONS: [&str; 3] = ["songs", "control", "notify"];
const MAX_ZIP: u64 = 1024 * 1024;
const MAX_MANIFEST: u64 = 16 * 1024;
const MAX_CODE: u64 = 64 * 1024;
const MAX_PLUGINS: usize = 20;
const MAX_CALL: Duration = Duration::from_millis(200);
const MAX_ACTIONS: usize = 20; // every 10 seconds
const MAX_WAITING: usize = 32;

enum Msg {
    Reload,
    /// `to`: one plugin, or all of them
    Event { to: Option<String>, name: &'static str, args: Value },
}

static WORKER: OnceLock<Sender<Msg>> = OnceLock::new();
static WAITING: AtomicUsize = AtomicUsize::new(0);
static ERRORS: Mutex<Option<HashMap<String, String>>> = Mutex::new(None);
static PENDING: Mutex<Option<Value>> = Mutex::new(None);

fn folder() -> PathBuf {
    crate::paths::dir("plugins")
}
// the prefix keeps ids like "con" away from Windows' reserved names
fn file(id: &str) -> PathBuf {
    folder().join(format!("p-{id}.json"))
}
fn data_file(id: &str) -> PathBuf {
    folder().join(format!("p-{id}.data"))
}

fn write(path: PathBuf, v: &Value) -> Result<(), String> {
    let tmp = path.with_extension("tmp");
    std::fs::write(&tmp, v.to_string()).and_then(|_| std::fs::rename(&tmp, path)).map_err(|e| e.to_string())
}

fn valid_id(id: &str) -> bool {
    (2..=40).contains(&id.len()) && id.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-')
}

/// no control, invisible or direction-changing characters: they can disguise a name
fn clean(v: &Value, max: usize) -> String {
    let odd = |c: char| c.is_control() || matches!(c, '\u{200b}'..='\u{200f}' | '\u{202a}'..='\u{202e}' | '\u{2060}'..='\u{2069}' | '\u{feff}');
    v.as_str().unwrap_or("").chars().filter(|c| !odd(*c)).take(max).collect::<String>().trim().to_string()
}

fn commands(v: &Value) -> Result<Vec<Value>, String> {
    let mut out = Vec::new();
    for c in v.as_array().into_iter().flatten().take(8) {
        let (id, title) = (c["id"].as_str().unwrap_or(""), clean(&c["title"], 40));
        if !valid_id(id) || title.is_empty() {
            return Err("A command in manifest.json has no valid id or title".into());
        }
        out.push(json!({"id": id, "title": title}));
    }
    Ok(out)
}

/// only the known fields, checked; also used for what is read back from disk
fn manifest(m: &Value, code: &str) -> Result<Value, String> {
    let id = m["id"].as_str().unwrap_or("");
    if !valid_id(id) {
        return Err("manifest.json: \"id\" must be 2 to 40 small letters, digits or dashes".into());
    }
    let name = clean(&m["name"], 40);
    if name.is_empty() {
        return Err("manifest.json has no name".into());
    }
    let asked: Vec<&str> = m["permissions"].as_array().into_iter().flatten().map(|p| p.as_str().unwrap_or("?")).collect();
    if let Some(p) = asked.iter().find(|p| !PERMISSIONS.contains(p)) {
        return Err(format!("It asks for \"{}\", which plugins cannot have", clean(&json!(p), 40)));
    }
    let songs = commands(&m["songCommands"])?;
    if !songs.is_empty() && !asked.contains(&"songs") {
        return Err("Song menu commands need the \"songs\" permission".into());
    }
    if code.len() as u64 > MAX_CODE {
        return Err("The script is too large".into());
    }
    Ok(json!({
        "id": id, "name": name, "version": clean(&m["version"], 20), "author": clean(&m["author"], 40), "desc": clean(&m["description"], 200),
        "permissions": PERMISSIONS.iter().filter(|p| asked.contains(p)).collect::<Vec<_>>(),
        "commands": commands(&m["commands"])?, "songCommands": songs, "code": code,
    }))
}

fn read_limited(mut r: impl Read, max: u64, what: &str) -> Result<Vec<u8>, String> {
    let mut b = Vec::new();
    r.by_ref().take(max + 1).read_to_end(&mut b).map_err(|_| format!("Could not read {what}"))?;
    if b.len() as u64 > max {
        return Err(format!("{what} is too large"));
    }
    Ok(b)
}

/// reads two files into memory by name; nothing is unpacked to disk
fn read_zip(bytes: Vec<u8>) -> Result<Value, String> {
    let mut z = zip::ZipArchive::new(std::io::Cursor::new(bytes)).map_err(|_| "That is not a plugin file")?;
    let mut get = |name: &str, max| -> Result<String, String> {
        let f = z.by_name(name).map_err(|_| format!("The plugin has no {name}"))?;
        String::from_utf8(read_limited(f, max, name)?).map_err(|_| format!("{name} is not text"))
    };
    let m: Value = serde_json::from_str(get("manifest.json", MAX_MANIFEST)?.trim_start_matches('\u{feff}')).map_err(|e| format!("manifest.json: {e}"))?;
    let p = manifest(&m, get("main.rhai", MAX_CODE)?.trim_start_matches('\u{feff}'))?;
    engine(Rc::default()).compile(p["code"].as_str().unwrap_or("")).map_err(|e| format!("main.rhai: {e}"))?;
    Ok(p)
}

fn load(id: &str) -> Option<Value> {
    if !valid_id(id) {
        return None;
    }
    let v: Value = serde_json::from_slice(&std::fs::read(file(id)).ok()?).ok()?;
    let mut m = v.clone();
    m["description"] = v["desc"].clone();
    let mut p = manifest(&m, v["code"].as_str()?).ok()?;
    p["enabled"] = json!(v["enabled"] == true);
    (p["id"] == id).then_some(p)
}

fn installed() -> Vec<Value> {
    let mut out: Vec<Value> = std::fs::read_dir(folder())
        .into_iter()
        .flatten()
        .flatten()
        .filter_map(|e| load(e.file_name().to_str()?.strip_prefix("p-")?.strip_suffix(".json")?))
        .collect();
    out.sort_by_key(|p| p["name"].as_str().unwrap_or("").to_lowercase());
    out.truncate(MAX_PLUGINS);
    out
}

fn shown(mut p: Value) -> Value {
    p.as_object_mut().map(|m| m.remove("code"));
    p
}

pub fn list() -> Value {
    let e = ERRORS.lock().unwrap();
    installed()
        .into_iter()
        .map(|p| {
            let err = e.as_ref().and_then(|m| m.get(p["id"].as_str().unwrap_or(""))).cloned().unwrap_or_default();
            let mut p = shown(p);
            p["error"] = json!(err);
            p
        })
        .collect()
}

/// what the user is asked to approve; `install` then uses exactly these bytes
pub fn inspect(path: &str) -> Result<Value, String> {
    *PENDING.lock().unwrap() = None;
    let f = std::fs::File::open(path).map_err(|e| e.to_string())?;
    let p = read_zip(read_limited(f, MAX_ZIP, "The file")?)?;
    let mut out = shown(p.clone());
    out["replaces"] = json!(load(p["id"].as_str().unwrap_or("")).map(|o| o["version"].clone()));
    *PENDING.lock().unwrap() = Some(p);
    Ok(out)
}

pub fn install() -> Result<(), String> {
    let mut p = PENDING.lock().unwrap().take().ok_or("Choose the plugin file again")?;
    let id = p["id"].as_str().unwrap_or("").to_string();
    if load(&id).is_none() && installed().len() >= MAX_PLUGINS {
        return Err("Remove a plugin first: 20 is the most".into());
    }
    p["enabled"] = json!(true);
    write(file(&id), &p)?;
    set_error(&id, None);
    reload();
    Ok(())
}

pub fn set_enabled(id: &str, on: bool) {
    if let Some(mut p) = load(id) {
        p["enabled"] = json!(on);
        let _ = write(file(id), &p);
        if on {
            set_error(id, None);
        }
        reload();
    }
}

pub fn remove(id: &str) {
    if valid_id(id) {
        let _ = std::fs::remove_file(file(id));
        reload();
        let _ = std::fs::remove_file(data_file(id));
        set_error(id, None);
    }
}

fn set_error(id: &str, e: Option<String>) {
    let mut g = ERRORS.lock().unwrap();
    let m = g.get_or_insert_with(Default::default);
    match e {
        Some(e) => m.insert(id.into(), e),
        None => m.remove(id),
    };
}

pub fn reload() {
    if let Some(w) = WORKER.get() {
        let _ = w.send(Msg::Reload);
    }
}

pub fn event(to: Option<String>, name: &'static str, args: Value) {
    let Some(w) = WORKER.get() else { return };
    // a busy worker drops events instead of piling them up
    if WAITING.load(Ordering::Relaxed) < MAX_WAITING {
        WAITING.fetch_add(1, Ordering::Relaxed);
        let _ = w.send(Msg::Event { to, name, args });
    }
}

/// `on_action` gets `{id, name, a, v}` from the plugin thread
pub fn start(on_action: impl Fn(Value) + Send + 'static) {
    let (tx, rx) = channel();
    if WORKER.set(tx).is_err() {
        return;
    }
    let _ = std::thread::Builder::new().name("plugins".into()).stack_size(8 * 1024 * 1024).spawn(move || {
        let mut live: Vec<Plugin> = Vec::new();
        for msg in rx {
            match msg {
                Msg::Reload => {
                    live.clear();
                    if crate::settings::get()["plugins"] == true {
                        live = installed().into_iter().filter(|p| p["enabled"] == true).filter_map(|p| Plugin::new(&p).ok()).collect();
                    }
                }
                Msg::Event { to, name, args } => {
                    WAITING.fetch_sub(1, Ordering::Relaxed);
                    live.retain_mut(|p| {
                        if to.as_ref().is_some_and(|t| *t != p.id) {
                            return true;
                        }
                        let res = p.call(name, &args);
                        for (a, v) in p.host.borrow_mut().actions.drain(..) {
                            on_action(json!({"id": p.id, "name": p.name, "a": a, "v": v}));
                        }
                        let Err(e) = res else { return true };
                        // stopped until the user turns it on again
                        if let Some(mut saved) = load(&p.id) {
                            saved["enabled"] = json!(false);
                            let _ = write(file(&p.id), &saved);
                        }
                        set_error(&p.id, Some(e));
                        on_action(json!({"id": p.id, "name": p.name, "a": "stopped", "v": ""}));
                        false
                    });
                }
            }
        }
    });
    reload();
}

/// what a script can reach
#[derive(Default)]
struct Host {
    allowed: Vec<String>,
    actions: Vec<(&'static str, Value)>,
    store: serde_json::Map<String, Value>,
    changed: bool,
    started: Option<Instant>,
}

type Shared = Rc<RefCell<Host>>;
type Res<T> = Result<T, Box<EvalAltResult>>;

fn act(h: &Shared, perm: &str, a: &'static str, v: Value) -> Res<()> {
    let mut h = h.borrow_mut();
    if !h.allowed.iter().any(|p| p == perm) {
        return Err(format!("{a}() needs the \"{perm}\" permission").into());
    }
    if h.actions.len() >= MAX_ACTIONS {
        return Err("too many actions at once".into());
    }
    h.actions.push((a, v));
    Ok(())
}

fn engine(host: Shared) -> Engine {
    let mut e = Engine::new();
    e.set_optimization_level(OptimizationLevel::None);
    e.set_max_operations(300_000);
    e.set_max_call_levels(24);
    e.set_max_expr_depths(48, 32);
    e.set_max_functions(100);
    e.set_max_variables(64);
    // small: replace() checks its result only afterwards, so the worst case is this squared
    e.set_max_string_size(4096);
    e.set_max_array_size(1000);
    e.set_max_map_size(1000);
    e.disable_symbol("eval");
    e.on_print(|_| {});
    e.on_debug(|_, _, _| {});
    // Rhai's own sleep() would hold the thread past the time limit
    e.register_fn("sleep", |_: INT| {});
    e.register_fn("sleep", |_: FLOAT| {});
    let h = host.clone();
    e.on_progress(move |_| h.borrow().started.is_some_and(|t| t.elapsed() > MAX_CALL).then_some(Dynamic::UNIT));

    for (name, a) in [("play", "play"), ("pause", "pause"), ("next", "next"), ("previous", "previous")] {
        let h = host.clone();
        e.register_fn(name, move || act(&h, "control", a, Value::Null));
    }
    let h = host.clone();
    e.register_fn("seek", move |s: INT| act(&h, "control", "seek", json!(s.clamp(0, 86_400))));
    let h = host.clone();
    e.register_fn("volume", move |v: FLOAT| act(&h, "control", "volume", json!(if v.is_finite() { v.clamp(0.0, 1.0) } else { 0.0 })));
    let h = host.clone();
    e.register_fn("notify", move |t: &str| act(&h, "notify", "notify", json!(clean(&json!(t), 120))));

    let h = host.clone();
    e.register_fn("load", move |k: &str| match h.borrow().store.get(k) {
        Some(Value::String(s)) => Dynamic::from(s.clone()),
        Some(Value::Bool(b)) => Dynamic::from(*b),
        Some(Value::Number(n)) => n.as_i64().map(Dynamic::from).or(n.as_f64().map(Dynamic::from)).unwrap_or(Dynamic::UNIT),
        _ => Dynamic::UNIT,
    });
    let h = host;
    e.register_fn("save", move |k: &str, v: Dynamic| -> Res<()> {
        let v = if let Ok(b) = v.as_bool() {
            json!(b)
        } else if let Ok(i) = v.as_int() {
            json!(i)
        } else if let Ok(f) = v.as_float() {
            json!(f)
        } else if let Ok(s) = v.into_string() {
            json!(s)
        } else {
            return Err("save() takes text, a number or true/false".into());
        };
        let mut h = h.borrow_mut();
        if k.len() > 64 || v.as_str().is_some_and(|s| s.len() > 1024) || (h.store.len() >= 100 && !h.store.contains_key(k)) {
            return Err("save() keeps 100 values of 1 KB at most".into());
        }
        h.store.insert(k.into(), v);
        h.changed = true;
        Ok(())
    });
    e
}

struct Plugin {
    id: String,
    name: String,
    engine: Engine,
    ast: AST,
    host: Shared,
    fails: u32,
    recent: Vec<Instant>,
}

impl Plugin {
    fn new(p: &Value) -> Result<Self, String> {
        let id = p["id"].as_str().unwrap_or("").to_string();
        let store = std::fs::read(data_file(&id)).ok().and_then(|b| serde_json::from_slice(&b).ok()).unwrap_or_default();
        let allowed = p["permissions"].as_array().into_iter().flatten().filter_map(|x| x.as_str().map(String::from)).collect();
        let host: Shared = Rc::new(RefCell::new(Host { allowed, store, ..Default::default() }));
        let engine = engine(host.clone());
        let ast = engine.compile(p["code"].as_str().unwrap_or("")).map_err(|e| e.to_string())?;
        Ok(Plugin { id, name: p["name"].as_str().unwrap_or("").into(), engine, ast, host, fails: 0, recent: Vec::new() })
    }

    /// an error means: stop this plugin
    fn call(&mut self, name: &str, args: &Value) -> Result<(), String> {
        let list: Vec<Dynamic> = args.as_array().into_iter().flatten().map(dynamic).collect();
        if !self.ast.iter_functions().any(|f| f.name == name && f.params.len() == list.len()) {
            return Ok(());
        }
        // whether a plugin may know about songs is decided here, not by the caller
        if name != "on_command" && !self.host.borrow().allowed.iter().any(|p| p == "songs") {
            return Ok(());
        }
        self.host.borrow_mut().started = Some(Instant::now());
        let opts = CallFnOptions::new().eval_ast(false);
        let res = self.engine.call_fn_with_options::<Dynamic>(opts, &mut Scope::new(), &self.ast, name, list);
        let mut h = self.host.borrow_mut();
        h.started = None;
        if std::mem::take(&mut h.changed) {
            let _ = write(data_file(&self.id), &Value::Object(h.store.clone()));
        }
        self.recent.retain(|t| t.elapsed() < Duration::from_secs(10));
        self.recent.extend(h.actions.iter().map(|_| Instant::now()));
        if self.recent.len() > MAX_ACTIONS {
            h.actions.clear();
            return Err("Stopped: it did too many things at once".into());
        }
        let Err(e) = res else {
            self.fails = 0;
            return Ok(());
        };
        self.fails += 1;
        let inner = e.unwrap_inner();
        let limit = matches!(
            inner,
            EvalAltResult::ErrorTooManyOperations(..) | EvalAltResult::ErrorTerminated(..) | EvalAltResult::ErrorStackOverflow(..) | EvalAltResult::ErrorDataTooLarge(..) | EvalAltResult::ErrorTooManyVariables(..)
        );
        if limit || self.fails >= 3 {
            h.actions.clear();
            return Err(clean(&json!(format!("Stopped: {e}")), 200));
        }
        Ok(())
    }
}

fn dynamic(v: &Value) -> Dynamic {
    match v {
        Value::Bool(b) => Dynamic::from(*b),
        Value::Number(n) => Dynamic::from(n.as_i64().unwrap_or(0)),
        Value::String(s) => Dynamic::from(s.chars().take(300).collect::<String>()),
        Value::Object(m) => Dynamic::from(m.iter().map(|(k, x)| (k.as_str().into(), dynamic(x))).collect::<Map>()),
        _ => Dynamic::UNIT,
    }
}

/// local songs go without their id, which is a path on this computer
pub fn song(t: &Value) -> Value {
    let id = t["id"].as_str().filter(|i| crate::stream::safe_id(i)).unwrap_or("");
    json!({"id": id, "title": t["title"].as_str().unwrap_or(""), "artist": t["artist"].as_str().unwrap_or(""), "album": t["album"].as_str().unwrap_or(""), "duration": t["dur"].as_f64().unwrap_or(0.0) as i64})
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;

    fn made(id: &str, perms: &[&str], code: &str) -> Plugin {
        Plugin::new(&manifest(&json!({"id": id, "name": "T", "permissions": perms}), code).unwrap()).unwrap()
    }
    fn acts(p: &Plugin) -> Vec<&'static str> {
        p.host.borrow().actions.iter().map(|a| a.0).collect()
    }
    fn zipped(files: &[(&str, &[u8])]) -> Vec<u8> {
        let mut w = zip::ZipWriter::new(std::io::Cursor::new(Vec::new()));
        for (n, b) in files {
            w.start_file(*n, zip::write::SimpleFileOptions::default()).unwrap();
            w.write_all(b).unwrap();
        }
        w.finish().unwrap().into_inner()
    }

    #[test]
    fn a_plugin_reads_the_song_controls_playback_and_remembers() {
        let track = json!([song(&json!({"id": "abcdefghijk", "title": "Song (Live)", "artist": "A", "dur": 20}))]);
        let mut p = made("skipper", &["songs", "control"], r#"fn on_track(t) { let n = load("n"); save("n", if n == () { 1 } else { n + 1 }); if t.title.contains("(Live)") && t.duration < 30 { next(); } }"#);
        p.call("on_track", &track).unwrap();
        assert_eq!(acts(&p), ["next"]);
        assert_eq!(p.host.borrow().store["n"], 1);
        let q = made("skipper", &["songs"], "");
        assert_eq!(q.host.borrow().store["n"], 1);
    }

    #[test]
    fn nothing_works_without_its_permission() {
        let mut p = made("quiet", &[], r#"fn on_command(c) { next(); } fn on_track(t) { save("saw", t.title); }"#);
        p.call("on_command", &json!(["x"])).unwrap();
        p.call("on_track", &json!([song(&json!({"title": "secret"}))])).unwrap();
        assert!(acts(&p).is_empty() && p.host.borrow().store.is_empty());
        assert!(p.call("on_command", &json!(["x"])).is_ok());
        assert!(p.call("on_command", &json!(["x"])).unwrap_err().contains("permission"));
        for bad in ["files", "network", "settings"] {
            assert!(manifest(&json!({"id": "ab", "name": "x", "permissions": [bad]}), "").is_err());
        }
    }

    #[test]
    fn hostile_scripts_are_stopped_quickly() {
        for (i, body) in [
            "loop { }",
            "let s = \"aaaaaaaa\"; loop { s += s; }",
            "let a = []; loop { a.push([0, 1, 2, 3, 4, 5, 6, 7]); }",
            "let a = []; a.pad(2000000000, 0);",
            "let b = blob(2000000000);",
            "let s = \"a\"; s.pad(2000000000, 'b');",
            "let s = \"\"; s.pad(4000, 'a'); let r = \"\"; r.pad(4000, 'b'); s.replace(\"a\", r);",
            "f(0);",
            "loop { try { loop { } } catch { } }",
            "sleep(1000000); loop { sleep(5.0); }",
            "loop { notify(\"x\"); }",
            "eval(\"loop { }\");",
            "let m = #{}; let i = 0; loop { m[\"k\" + i] = i; i += 1; }",
        ]
        .iter()
        .enumerate()
        {
            let code = format!("fn f(n) {{ f(n + 1) }} fn on_command(c) {{ {body} }}");
            let t = Instant::now();
            let stopped = match engine(Rc::default()).compile(&code) {
                Err(_) => true, // eval is not even accepted
                Ok(_) => {
                    let mut p = made(&format!("bad-{i}"), &["notify"], &code);
                    (0..3).any(|_| p.call("on_command", &json!(["x"])).is_err())
                }
            };
            assert!(stopped, "still running: {body}");
            assert!(t.elapsed() < Duration::from_secs(3), "slow: {body} {:?}", t.elapsed());
        }
    }

    #[test]
    fn scripts_cannot_reach_files_modules_or_other_programs() {
        for code in ["import \"x\" as x;", "fn on_command(c) { open_file(\"C:/x\") }", "fn on_command(c) { system(\"calc\") }", "fn on_command(c) { fetch(\"http://x\") }"] {
            if engine(Rc::default()).compile(code).is_ok() {
                let mut p = made("reach", &PERMISSIONS, code);
                assert!((0..3).any(|_| p.call("on_command", &json!(["x"])).is_err()), "{code}");
            }
        }
    }

    #[test]
    fn plugin_files_are_checked() {
        let m = br#"{"id": "ok-one", "name": "Ok\u202e one", "permissions": ["notify"], "commands": [{"id": "hi", "title": "Say hi"}]}"#;
        let p = read_zip(zipped(&[("manifest.json", m), ("main.rhai", b"fn on_command(c) { notify(\"hi\") }"), ("../../evil.exe", b"MZ")])).unwrap();
        assert_eq!(p["name"], "Ok one");
        assert!(read_zip(b"not a zip".to_vec()).is_err());
        assert!(read_zip(zipped(&[("manifest.json", m)])).is_err());
        assert!(read_zip(zipped(&[("manifest.json", m), ("main.rhai", b"fn (")])).is_err());
        // a few KB that unpack to 5 MB
        assert!(read_zip(zipped(&[("manifest.json", m), ("main.rhai", &vec![b' '; 5_000_000])])).unwrap_err().contains("too large"));
        for id in ["../x", "A", "a b", "", "c:x"] {
            assert!(manifest(&json!({"id": id, "name": "x"}), "").is_err());
        }
    }

    #[test]
    fn local_paths_never_reach_a_plugin() {
        assert_eq!(song(&json!({"id": "local:C:\\Users\\me\\a.mp3", "title": "a"}))["id"], "");
    }
}
