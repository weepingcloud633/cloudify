use windows_sys::Win32::System::Registry::{RegCloseKey, RegDeleteValueW, RegOpenKeyExW, RegQueryValueExW, RegSetValueExW, HKEY, HKEY_CURRENT_USER, KEY_READ, KEY_SET_VALUE, REG_SZ};

const KEY: &str = "Software\\Microsoft\\Windows\\CurrentVersion\\Run";
const NAME: &str = "Cloudify";

fn wide(s: &str) -> Vec<u16> {
    s.encode_utf16().chain(std::iter::once(0)).collect()
}

/// on, and the program it starts is still there (its file name changed in 0.20)
pub fn enabled() -> bool {
    unsafe {
        let mut k: HKEY = std::ptr::null_mut();
        if RegOpenKeyExW(HKEY_CURRENT_USER, wide(KEY).as_ptr(), 0, KEY_READ, &mut k) != 0 {
            return false;
        }
        let mut buf = [0u16; 1024];
        let mut size = (buf.len() * 2) as u32;
        let r = RegQueryValueExW(k, wide(NAME).as_ptr(), std::ptr::null(), std::ptr::null_mut(), buf.as_mut_ptr() as *mut u8, &mut size);
        RegCloseKey(k);
        let line = String::from_utf16_lossy(&buf);
        r == 0 && line.split('"').nth(1).is_some_and(|exe| std::path::Path::new(exe).exists())
    }
}

pub fn set(on: bool) -> bool {
    unsafe {
        let mut k: HKEY = std::ptr::null_mut();
        if RegOpenKeyExW(HKEY_CURRENT_USER, wide(KEY).as_ptr(), 0, KEY_SET_VALUE, &mut k) != 0 {
            return false;
        }
        let ok = if on {
            let exe = std::env::current_exe().map(|p| p.to_string_lossy().into_owned()).unwrap_or_default();
            let v = wide(&format!("\"{exe}\" --tray"));
            RegSetValueExW(k, wide(NAME).as_ptr(), 0, REG_SZ, v.as_ptr() as *const u8, (v.len() * 2) as u32) == 0
        } else {
            let r = RegDeleteValueW(k, wide(NAME).as_ptr());
            r == 0 || r == 2 // 2 = was not there
        };
        RegCloseKey(k);
        ok
    }
}
