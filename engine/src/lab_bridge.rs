//! Swift owns one lab and releases each returned UTF-8 string after decoding.
use crate::explorer::Lab;
use std::ffi::{c_char, CString};

#[no_mangle]
pub extern "C" fn tg_lab_new() -> *mut Lab {
    Box::into_raw(Box::new(Lab::default()))
}

/// # Safety
/// Pass a live handle returned by tg_lab_new exactly once.
#[no_mangle]
pub unsafe extern "C" fn tg_lab_free(p: *mut Lab) {
    if !p.is_null() {
        drop(Box::from_raw(p))
    }
}

/// # Safety
/// Pass a string returned by tg_lab_action exactly once.
#[no_mangle]
pub unsafe extern "C" fn tg_lab_release(p: *mut c_char) {
    if !p.is_null() {
        drop(CString::from_raw(p))
    }
}

/// # Safety
/// p is an exclusive live handle. text must be readable for len bytes during import.
#[no_mangle]
pub unsafe extern "C" fn tg_lab_action(
    p: *mut Lab,
    op: u32,
    arg: usize,
    text: *const u8,
    len: usize,
) -> *mut c_char {
    let Some(lab) = p.as_mut() else {
        return std::ptr::null_mut();
    };
    let mut notice = None;
    let mut error = None;
    let mut exported = None;
    match op {
        0 => {}
        1 if arg <= 3 => notice = lab.advance(arg as u8),
        2 => lab.reset(),
        3 if arg < lab.count() => lab.cursor = arg,
        4 if !text.is_null() && (1..=32768).contains(&len) => {
            error = std::str::from_utf8(std::slice::from_raw_parts(text, len))
                .map_err(|_| "Invalid UTF-8".to_owned())
                .and_then(|s| lab.import(s))
                .err()
        }
        5 => exported = Some(lab.rle()),
        6 => exported = Some(lab.rule.json()),
        _ => error = Some("Use up to 32 KiB of rule or RLE text.".into()),
    }
    let data = serde_json::json!({"rule":lab.rule,"code":lab.rule.code(),"cells":lab.cells(),"population":lab.population(),
 "generation":lab.generation(),"cursor":lab.cursor,"count":lab.count(),"notice":notice,"error":error,"exported":exported});
    CString::new(data.to_string()).unwrap().into_raw()
}
