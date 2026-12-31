// no console window
#![recursion_limit = "256"]
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod audio;
mod backend;
mod decoder;
mod discord;
mod download;
mod eq;
mod fullscreen;
mod fx;
mod exportify;
mod hotkeys;
mod lyrics;
mod mixes;
mod library;
mod local;
mod palette;
mod plugins;
mod paths;
mod profiles;
mod spectrum;
mod settings;
mod stream;
mod smtc;
mod startup;
mod stats;
mod taskbar;
mod tray;
mod update;
mod vault;
mod ytdlp;
mod ytm;
mod ytm_more;

use cxx_qt_lib::{QGuiApplication, QQmlApplicationEngine, QUrl};

fn selftest() {
    let t0 = std::time::Instant::now();
    let r = ytm::search_songs("daft punk get lucky").expect("search");
    let a = r.as_array().unwrap();
    println!("results: {}", a.len());
    for t in a.iter().take(3) {
        println!("  {} | {} | {} | {}s", t["id"], t["title"], t["artist"], t["dur"]);
    }
    let id = a[0]["id"].as_str().unwrap().to_string();
    let track = stream::prepare(&id).expect("prepare");
    println!("prepared in {:?}", t0.elapsed());
    let mut buf = vec![0u8; 4096];
    let n = std::io::Read::read(&mut stream::GrowingFile::open(&track).expect("open"), &mut buf).expect("read");
    println!("read {n} bytes, header {:02x?}", &buf[..n.min(12)]);
}

extern "C" {
    fn _putenv_s(name: *const std::ffi::c_char, value: *const std::ffi::c_char) -> i32;
}

/// `--silent`: test runs make no sound and leave the media keys alone
pub fn silent() -> bool {
    std::env::args().any(|a| a == "--silent")
}

fn set_qt_env(name: &str, value: &str) {
    // the user's own value wins
    if std::env::var_os(name).is_some() {
        return;
    }
    let (n, v) = (std::ffi::CString::new(name).unwrap(), std::ffi::CString::new(value).unwrap());
    unsafe {
        _putenv_s(n.as_ptr(), v.as_ptr());
    }
}

/// A second launch wakes the first and quits.
fn first_instance() -> bool {
    // test runs never collide with the real app
    let testing = std::env::var_os("CLOUDIFY_DATA").is_some() || std::env::args().any(|a| a == "--autotest" || a == "--play" || a == "--fstest");
    if testing {
        return true;
    }
    use windows_sys::Win32::Foundation::{GetLastError, ERROR_ALREADY_EXISTS};
    use windows_sys::Win32::System::Threading::CreateMutexW;
    let name: Vec<u16> = "Local\\Cloudify.SingleInstance".encode_utf16().chain(std::iter::once(0)).collect();
    unsafe {
        // held until exit
        let h = CreateMutexW(std::ptr::null(), 0, name.as_ptr());
        if !h.is_null() && GetLastError() == ERROR_ALREADY_EXISTS {
            tray::ask_to_show();
            return false;
        }
    }
    true
}

fn main() {
    // never load a DLL from whatever folder the app was started in
    unsafe {
        windows_sys::Win32::System::LibraryLoader::SetDllDirectoryW([0u16].as_ptr());
    }
    if std::env::args().any(|a| a == "--selftest") {
        selftest();
        return;
    }
    if !first_instance() {
        return;
    }
    // Qt reads the C runtime's environment, which std::env::set_var does not touch on Windows
    set_qt_env("QT_QUICK_CONTROLS_STYLE", "Basic");
    // small shared texture: less memory
    set_qt_env("QSG_ATLAS_WIDTH", "512");
    set_qt_env("QSG_ATLAS_HEIGHT", "512");
    // another API can fix pointer stutter on some drivers
    match settings::get()["graphics"].as_str() {
        Some("d3d12") => set_qt_env("QSG_RHI_BACKEND", "d3d12"),
        Some("opengl") => set_qt_env("QSG_RHI_BACKEND", "opengl"),
        _ => {}
    }
    let mut app = QGuiApplication::new();
    let mut engine = QQmlApplicationEngine::new();
    if let Some(engine) = engine.as_mut() {
        engine.load(&QUrl::from("qrc:/qt/qml/CloudMusic/qml/Main.qml"));
    }
    if let Some(app) = app.as_mut() {
        app.exec();
    }
    // no thread may keep a hidden copy alive
    tray::remove();
    std::process::exit(0);
}

#[cfg(test)]
mod tests {
    /// a plain Text reads titles as HTML, which can load pictures from anywhere
    #[test]
    fn every_text_is_plain() {
        for f in std::fs::read_dir("qml").unwrap().flatten().filter(|f| f.file_name() != "Txt.qml") {
            for line in std::fs::read_to_string(f.path()).unwrap().lines() {
                let bad = line.match_indices("Text {").any(|(i, _)| !line[..i].ends_with(|c: char| c.is_alphanumeric() || c == '.'));
                assert!(!bad, "use Txt in {:?}: {line}", f.file_name());
            }
        }
    }
}
