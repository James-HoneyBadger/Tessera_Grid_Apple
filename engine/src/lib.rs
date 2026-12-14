pub mod core {
    #[path = "../../../upstream/tessera-grid-rs/src/core/boundary.rs"]
    pub mod boundary;
    #[path = "../../../upstream/tessera-grid-rs/src/core/grid.rs"]
    pub mod grid;
    pub use boundary::BoundaryMode;
    pub use grid::{Grid, NeighborBuffers, PARALLEL_CELL_THRESHOLD};
}
#[path = "../../upstream/tessera-grid-rs/src/patterns.rs"]
mod patterns;
#[path = "../../upstream/tessera-grid-rs/src/automata/mod.rs"]
mod automata;
#[cfg(test)]
mod sim { pub const MAX_GRID_SIDE: usize = 4096; }
#[cfg(test)]
#[path = "../../upstream/tessera-grid-rs/src/rle.rs"]
mod rle;
use automata::{Automaton, Mode};

/// Each Swift session owns a single engine, including its auxiliary state.
pub struct Session {
    engine: Box<dyn Automaton>,
}

#[no_mangle]
pub extern "C" fn tg_create(mode: usize, width: usize, height: usize) -> *mut Session {
    if !(1..=512).contains(&width) || !(1..=512).contains(&height) {
        return std::ptr::null_mut();
    }
    let Some(mode) = Mode::ALL.get(mode) else { return std::ptr::null_mut() };
    let mut engine = mode.build(width, height);
    if let Some(pattern) = engine.available_patterns().first() {
        engine.load_pattern(pattern);
    }
    Box::into_raw(Box::new(Session { engine }))
}

#[no_mangle]
pub unsafe extern "C" fn tg_destroy(session: *mut Session) {
    if !session.is_null() { drop(Box::from_raw(session)); }
}

#[no_mangle]
pub unsafe extern "C" fn tg_advance(session: *mut Session) {
    if let Some(s) = session.as_mut() { s.engine.step(); }
}

#[no_mangle]
pub unsafe extern "C" fn tg_reset(session: *mut Session) {
    if let Some(s) = session.as_mut() { s.engine.reset(); }
}

#[no_mangle]
pub unsafe extern "C" fn tg_copy(session: *const Session, out: *mut u8, len: usize) {
    if let Some(s) = session.as_ref() {
        let cells = s.engine.get_grid().cells();
        if !out.is_null() && len == cells.len() {
            std::slice::from_raw_parts_mut(out, len).copy_from_slice(cells);
        }
    }
}

#[no_mangle]
pub unsafe extern "C" fn tg_marker(session: *const Session) -> isize {
    session.as_ref().and_then(|s| s.engine.marker()).map_or(-1, |(i, _)| i as isize)
}

#[no_mangle]
pub unsafe extern "C" fn tg_paint(session: *mut Session, x: usize, y: usize, state: u8) {
    if let Some(s) = session.as_mut() { s.engine.paint(y, x, state); }
}

#[no_mangle]
pub unsafe extern "C" fn tg_max_state(session: *const Session) -> u8 {
    session.as_ref().map_or(1, |s| s.engine.max_state())
}

#[no_mangle]
pub unsafe extern "C" fn tg_pattern_count(session: *const Session) -> usize {
    session.as_ref().map_or(0, |s| s.engine.available_patterns().len())
}

#[no_mangle]
pub unsafe extern "C" fn tg_pattern_name(session: *const Session, index: usize, out: *mut u8, len: usize) -> usize {
    let Some(name) = session.as_ref().and_then(|s| s.engine.available_patterns().get(index)) else { return 0 };
    if out.is_null() || len < name.len() { return 0; }
    std::slice::from_raw_parts_mut(out, name.len()).copy_from_slice(name.as_bytes());
    name.len()
}

#[no_mangle]
pub unsafe extern "C" fn tg_pattern(session: *mut Session, index: usize) {
    if let Some(s) = session.as_mut() {
        if let Some(name) = s.engine.available_patterns().get(index) {
            s.engine.load_pattern(name);
        }
    }
}

#[no_mangle]
pub unsafe extern "C" fn tg_random(session: *mut Session, seed: u64) {
    if let Some(s) = session.as_mut() { s.engine.randomize(seed); }
}

#[no_mangle]
pub unsafe extern "C" fn tg_rules(session: *mut Session, birth: u16, survival: u16) -> bool {
    let b: Vec<u8> = (0..=8).filter(|&n| birth & (1 << n) != 0).collect();
    let a: Vec<u8> = (0..=8).filter(|&n| survival & (1 << n) != 0).collect();
    session.as_mut().is_some_and(|s| s.engine.set_rules(&b, &a))
}

#[no_mangle]
pub unsafe extern "C" fn tg_elementary_rule(session: *mut Session, rule: u8) -> bool {
    session.as_mut().is_some_and(|s| s.engine.set_rules(&[rule], &[]))
}

#[cfg(test)]
mod bridge_tests {
    use super::*;
    #[test]
    fn every_mode_matches_persistent_upstream_engine() {
        for (i, mode) in Mode::ALL.iter().enumerate() {
            let p = tg_create(i, 36, 36);
            assert!(!p.is_null());
            let mut reference = mode.build(36, 36);
            unsafe {
                tg_random(p, 1234);
                reference.randomize(1234);
                let mut cells = vec![0; 1296];
                for _ in 0..80 {
                    tg_advance(p);
                    reference.step();
                    tg_copy(p, cells.as_mut_ptr(), cells.len());
                    assert_eq!(cells, reference.get_grid().cells(), "{}", mode.name());
                    assert_eq!(tg_marker(p), reference.marker().map_or(-1, |(i, _)| i as isize));
                }
                tg_reset(p);
                assert_eq!((*p).engine.state_cells(), vec![0; 1296]);
                tg_destroy(p);
            }
        }
    }
    #[test]
    fn patterns_and_rule_controls() {
        unsafe {
            for (i, mode) in Mode::ALL.iter().enumerate() {
                let p = tg_create(i, 36, 36);
                let reference = mode.build(36, 36);
                assert_eq!(tg_pattern_count(p), reference.available_patterns().len());
                for (j, name) in reference.available_patterns().iter().enumerate() {
                    let mut bytes = [0u8; 128];
                    let n = tg_pattern_name(p, j, bytes.as_mut_ptr(), bytes.len());
                    assert_eq!(&bytes[..n], name.as_bytes());
                    tg_pattern(p, j);
                    tg_advance(p);
                }
                tg_destroy(p);
            }
            let p = tg_create(10, 36, 36);
            assert!(tg_rules(p, 1 << 0, 0));
            tg_reset(p);
            tg_advance(p);
            assert_eq!((*p).engine.state_cells(), vec![1; 1296]);
            tg_destroy(p);
            let p = tg_create(3, 36, 36);
            assert!(tg_elementary_rule(p, 30));
            assert_eq!((*p).engine.rule_string(), "W30");
            tg_destroy(p);
        }
    }
}
