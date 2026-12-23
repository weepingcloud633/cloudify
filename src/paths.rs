use std::path::PathBuf;

fn base() -> PathBuf {
    // tests never touch the real library
    if cfg!(test) {
        return std::env::temp_dir().join(format!("cloudify-test-{}", std::process::id()));
    }
    // test runs use their own folder
    if let Some(d) = std::env::var_os("CLOUDIFY_DATA") {
        return PathBuf::from(d);
    }
    let root = std::env::var_os("LOCALAPPDATA")
        .map(PathBuf::from)
        .unwrap_or_else(std::env::temp_dir);
    root.join("Cloud Music")
}

pub fn dir(sub: &str) -> PathBuf {
    let p = base().join(sub);
    let _ = std::fs::create_dir_all(&p);
    p
}

/// never panics without a console
pub fn log(msg: &str) {
    use std::io::Write;
    let _ = writeln!(std::io::stderr(), "{msg}");
}

/// seconds east of UTC
pub fn utc_offset_secs() -> i64 {
    use windows_sys::Win32::System::Time::{GetTimeZoneInformation, TIME_ZONE_INFORMATION};
    let mut tz: TIME_ZONE_INFORMATION = unsafe { std::mem::zeroed() };
    let id = unsafe { GetTimeZoneInformation(&mut tz) };
    let bias = tz.Bias + if id == 2 { tz.DaylightBias } else { 0 };
    -(bias as i64) * 60
}
