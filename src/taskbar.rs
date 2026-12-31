//! Previous, play and next under the taskbar preview. Adapted from Rustify (MIT, see NOTICE.txt).
use std::cell::RefCell;
use std::ffi::c_void;
use std::sync::OnceLock;
use windows_sys::core::GUID;
use windows_sys::Win32::Foundation::{HWND, LPARAM, LRESULT, WPARAM};
use windows_sys::Win32::Graphics::Gdi::{CreateBitmap, DeleteObject};
use windows_sys::Win32::System::Com::{CoCreateInstance, CLSCTX_INPROC_SERVER};
use windows_sys::Win32::System::Registry::{RegGetValueW, HKEY_CURRENT_USER, RRF_RT_REG_DWORD};
use windows_sys::Win32::UI::Shell::{DefSubclassProc, SetWindowSubclass};
use windows_sys::Win32::UI::WindowsAndMessaging::{CreateIconIndirect, GetSystemMetrics, RegisterWindowMessageW, HICON, ICONINFO, SM_CXSMICON, WM_COMMAND};

const TASKBAR_LIST: GUID = GUID { data1: 0x56FDF344, data2: 0xFD6D, data3: 0x11D0, data4: [0x95, 0x8A, 0x00, 0x60, 0x97, 0xC9, 0xA0, 0x90] };
const TASKBAR_LIST3: GUID = GUID { data1: 0xEA1AFB91, data2: 0x9E28, data3: 0x4B86, data4: [0x90, 0xE9, 0x9E, 0x9F, 0x8A, 0x5E, 0xEF, 0xAF] };
// places in ITaskbarList3's method table
const HR_INIT: usize = 3;
const MARK_FULL: usize = 8;
const ADD_BUTTONS: usize = 15;
const UPDATE_BUTTONS: usize = 16;
const ICON_TIP_FLAGS: u32 = 2 | 4 | 8;
const DISABLED: u32 = 1;
const CLICKED: usize = 0x1800;
const ACTIONS: [&str; 3] = ["prev", "playpause", "next"];

type Init = unsafe extern "system" fn(*mut c_void) -> i32;
type MarkFull = unsafe extern "system" fn(*mut c_void, HWND, i32) -> i32;
type SetButtons = unsafe extern "system" fn(*mut c_void, HWND, u32, *const Button) -> i32;

#[repr(C)]
struct Button {
    mask: u32,
    id: u32,
    bitmap: u32,
    icon: HICON,
    tip: [u16; 260],
    flags: u32,
}

struct Bar {
    hwnd: HWND,
    list: *mut c_void,
    icons: [HICON; 4], // prev, play, next, pause
    added: bool,
    state: (bool, bool), // playing, has a song
}

thread_local! {
    static BAR: RefCell<Option<Bar>> = const { RefCell::new(None) };
}
static ON_ACTION: OnceLock<Box<dyn Fn(&'static str) + Send + Sync>> = OnceLock::new();
static CREATED: OnceLock<u32> = OnceLock::new();

fn wide(s: &str) -> Vec<u16> {
    s.encode_utf16().chain(Some(0)).collect()
}

unsafe fn method<T: Copy>(object: *mut c_void, index: usize) -> T {
    let table = *(object as *const *const *const c_void);
    std::mem::transmute_copy(&*table.add(index))
}

/// tells Windows to keep the taskbar behind this window
pub fn mark_full(on: bool) {
    BAR.with_borrow(|b| {
        if let Some(b) = b {
            unsafe { method::<MarkFull>(b.list, MARK_FULL)(b.list, b.hwnd, on as i32) };
        }
    });
}

fn light_taskbar() -> bool {
    let (mut v, mut n) = (0u32, 4u32);
    let (key, name) = (wide("Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize"), wide("SystemUsesLightTheme"));
    unsafe { RegGetValueW(HKEY_CURRENT_USER, key.as_ptr(), name.as_ptr(), RRF_RT_REG_DWORD, std::ptr::null_mut(), &mut v as *mut u32 as *mut _, &mut n) == 0 && v == 1 }
}

fn triangle(x: f32, y: f32, tip: f32, base: f32) -> bool {
    let along = (x - base) / (tip - base);
    (0.0..=1.0).contains(&along) && (y - 0.5).abs() <= 0.25 * (1.0 - along)
}
fn bar(x: f32, y: f32, left: f32, right: f32) -> bool {
    x >= left && x <= right && (y - 0.5).abs() <= 0.25
}
fn play(x: f32, y: f32) -> bool {
    triangle(x, y, 0.78, 0.32)
}
fn pause(x: f32, y: f32) -> bool {
    bar(x, y, 0.30, 0.43) || bar(x, y, 0.57, 0.70)
}
fn next(x: f32, y: f32) -> bool {
    triangle(x, y, 0.64, 0.26) || bar(x, y, 0.66, 0.75)
}
fn prev(x: f32, y: f32) -> bool {
    next(1.0 - x, y)
}

fn icon(size: i32, shade: u32, shape: fn(f32, f32) -> bool) -> HICON {
    const N: i32 = 4; // samples per side, for smooth edges
    let mut px = Vec::with_capacity((size * size * 4) as usize);
    for i in 0..size * size {
        let hits = (0..N * N).filter(|s| shape(((i % size) as f32 + ((s % N) as f32 + 0.5) / N as f32) / size as f32, ((i / size) as f32 + ((s / N) as f32 + 0.5) / N as f32) / size as f32)).count();
        let alpha = hits as u32 * 255 / (N * N) as u32;
        let level = (shade * alpha / 255) as u8;
        px.extend_from_slice(&[level, level, level, alpha as u8]);
    }
    let mask = vec![0u8; (((size + 15) / 16) * 2 * size) as usize];
    unsafe {
        let color = CreateBitmap(size, size, 1, 32, px.as_ptr().cast());
        let mono = CreateBitmap(size, size, 1, 1, mask.as_ptr().cast());
        let icon = CreateIconIndirect(&ICONINFO { fIcon: 1, xHotspot: 0, yHotspot: 0, hbmMask: mono, hbmColor: color });
        DeleteObject(color);
        DeleteObject(mono);
        icon
    }
}

unsafe extern "system" fn hook(hwnd: HWND, msg: u32, wp: WPARAM, lp: LPARAM, _id: usize, _data: usize) -> LRESULT {
    if msg == WM_COMMAND && (wp >> 16) & 0xffff == CLICKED {
        if let (Some(f), Some(a)) = (ON_ACTION.get(), ACTIONS.get(wp & 0xffff)) {
            f(a);
        }
        return 0;
    }
    let out = DefSubclassProc(hwnd, msg, wp, lp);
    // Explorer restarted, or the window came back from the tray
    if CREATED.get() == Some(&msg) {
        BAR.with(|b| {
            if let Ok(mut b) = b.try_borrow_mut() {
                if let Some(b) = b.as_mut() {
                    b.added = false;
                    show(b);
                }
            }
        });
    }
    out
}

fn show(b: &mut Bar) {
    let (playing, has_song) = b.state;
    let buttons: Vec<Button> = [("Previous", 0), (if playing { "Pause" } else { "Play" }, if playing { 3 } else { 1 }), ("Next", 2)]
        .iter()
        .enumerate()
        .map(|(i, (tip, icon))| {
            let mut t = [0u16; 260];
            t.iter_mut().zip(tip.encode_utf16()).for_each(|(a, c)| *a = c);
            Button { mask: ICON_TIP_FLAGS, id: i as u32, bitmap: 0, icon: b.icons[*icon], tip: t, flags: if has_song { 0 } else { DISABLED } }
        })
        .collect();
    let call = |index| unsafe { method::<SetButtons>(b.list, index)(b.list, b.hwnd, 3, buttons.as_ptr()) >= 0 };
    b.added = if b.added { call(UPDATE_BUTTONS) } else { call(ADD_BUTTONS) || call(UPDATE_BUTTONS) };
}

/// on the window's own thread
pub fn start(hwnd: isize, on_action: impl Fn(&'static str) + Send + Sync + 'static) -> bool {
    if hwnd == 0 || ON_ACTION.set(Box::new(on_action)).is_err() {
        return false;
    }
    let hwnd = hwnd as HWND;
    let mut list = std::ptr::null_mut();
    unsafe {
        if CoCreateInstance(&TASKBAR_LIST, std::ptr::null_mut(), CLSCTX_INPROC_SERVER, &TASKBAR_LIST3, &mut list) < 0 || list.is_null() || method::<Init>(list, HR_INIT)(list) < 0 {
            return false;
        }
        CREATED.get_or_init(|| RegisterWindowMessageW(wide("TaskbarButtonCreated").as_ptr()));
        SetWindowSubclass(hwnd, Some(hook), 1, 0);
    }
    let size = unsafe { GetSystemMetrics(SM_CXSMICON) }.max(16);
    let shade = if light_taskbar() { 0x1f } else { 0xff };
    let mut b = Bar { hwnd, list, icons: [icon(size, shade, prev), icon(size, shade, play), icon(size, shade, next), icon(size, shade, pause)], added: false, state: (false, false) };
    show(&mut b);
    let ok = b.added;
    BAR.with(|slot| *slot.borrow_mut() = Some(b));
    ok
}

pub fn update(playing: bool, has_song: bool) {
    BAR.with(|slot| {
        if let Ok(mut slot) = slot.try_borrow_mut() {
            if let Some(b) = slot.as_mut().filter(|b| b.state != (playing, has_song) || !b.added) {
                b.state = (playing, has_song);
                show(b);
            }
        }
    });
}

#[cfg(test)]
mod tests {
    #[test]
    fn icons_are_drawn_where_expected() {
        assert!(super::play(0.4, 0.5) && !super::play(0.9, 0.5));
        assert!(super::pause(0.35, 0.5) && !super::pause(0.5, 0.5));
        assert!(super::prev(0.3, 0.5) && super::next(0.7, 0.5));
    }
}
