//! Secrets sealed by Windows (DPAPI): only this Windows user can open them.
use base64::{engine::general_purpose::STANDARD, Engine};
use windows_sys::Win32::Foundation::LocalFree;
use windows_sys::Win32::Security::Cryptography::{CryptProtectData, CryptUnprotectData, CRYPTPROTECT_UI_FORBIDDEN, CRYPT_INTEGER_BLOB};

const MARK: &str = "dpapi:";

pub fn is_sealed(s: &str) -> bool {
    s.starts_with(MARK)
}

fn run(data: &[u8], seal: bool) -> Option<Vec<u8>> {
    let input = CRYPT_INTEGER_BLOB { cbData: data.len() as u32, pbData: data.as_ptr() as *mut u8 };
    let mut out = CRYPT_INTEGER_BLOB { cbData: 0, pbData: std::ptr::null_mut() };
    let (n, no) = (std::ptr::null(), std::ptr::null());
    unsafe {
        let ok = if seal {
            CryptProtectData(&input, n, std::ptr::null(), no, std::ptr::null(), CRYPTPROTECT_UI_FORBIDDEN, &mut out)
        } else {
            CryptUnprotectData(&input, std::ptr::null_mut(), std::ptr::null(), no, std::ptr::null(), CRYPTPROTECT_UI_FORBIDDEN, &mut out)
        };
        if ok == 0 || out.pbData.is_null() {
            return None;
        }
        let v = std::slice::from_raw_parts(out.pbData, out.cbData as usize).to_vec();
        LocalFree(out.pbData as _);
        Some(v)
    }
}

pub fn seal(s: &str) -> Option<String> {
    run(s.as_bytes(), true).map(|b| format!("{MARK}{}", STANDARD.encode(b)))
}

pub fn open(s: &str) -> Option<String> {
    let raw = STANDARD.decode(s.strip_prefix(MARK)?).ok()?;
    String::from_utf8(run(&raw, false)?).ok()
}
