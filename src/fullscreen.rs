use windows_sys::Win32::Foundation::HWND;
use windows_sys::Win32::Graphics::Dwm::{DwmExtendFrameIntoClientArea, DwmSetWindowAttribute};
use windows_sys::Win32::UI::Controls::MARGINS;

/// Full screen has square corners, no shadow edge, and no taskbar over it.
pub fn frame(hwnd: isize, on: bool) {
    if hwnd == 0 {
        return;
    }
    let h = hwnd as HWND;
    let corners: i32 = if on { 1 } else { 2 }; // DWMWCP_DONOTROUND, DWMWCP_ROUND
    let edge = MARGINS { cxLeftWidth: 0, cxRightWidth: 0, cyTopHeight: 0, cyBottomHeight: !on as i32 };
    unsafe {
        DwmSetWindowAttribute(h, 33, &corners as *const i32 as *const _, 4);
        DwmExtendFrameIntoClientArea(h, &edge);
    }
    crate::taskbar::mark_full(on);
}
