pub mod core {
    #[path = "../../../upstream/tessera-grid-rs/src/core/boundary.rs"]
    pub mod boundary;
    #[path = "../../../upstream/tessera-grid-rs/src/core/grid.rs"]
    pub mod grid;
    pub use boundary::BoundaryMode;
    pub use grid::{Grid, NeighborBuffers, PARALLEL_CELL_THRESHOLD};
}
#[path = "../../upstream/tessera-grid-rs/src/automata/mod.rs"]
mod automata;
#[path = "../../upstream/tessera-grid-rs/src/patterns.rs"]
mod patterns;
mod sim {
    pub const MAX_GRID_SIDE: usize = 4096;
}
#[path = "../../upstream/tessera-grid-rs/src/rle.rs"]
mod rle;
use automata::{Automaton, Mode};

/// Each Swift session owns a single engine, including its auxiliary state.
pub struct Session {
    mode: Mode,
    engine: Box<dyn Automaton>,
}

mod presets;
use presets::load_pattern;

#[no_mangle]
pub extern "C" fn tg_create(mode: usize, width: usize, height: usize) -> *mut Session {
    if !(1..=512).contains(&width) || !(1..=512).contains(&height) {
        return std::ptr::null_mut();
    }
    let Some(mode) = Mode::ALL.get(mode) else {
        return std::ptr::null_mut();
    };
    let mut engine = mode.build(width, height);
    if let Some(pattern) = engine.available_patterns().first() {
        load_pattern(engine.as_mut(), pattern);
    }
    Box::into_raw(Box::new(Session {
        mode: *mode,
        engine,
    }))
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
/// Consumes the handle. Do not use or free it again.
#[no_mangle]
pub unsafe extern "C" fn tg_destroy(session: *mut Session) {
    if !session.is_null() {
        drop(Box::from_raw(session));
    }
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
#[no_mangle]
pub unsafe extern "C" fn tg_advance(session: *mut Session) {
    if let Some(s) = session.as_mut() {
        s.engine.step();
    }
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
#[no_mangle]
pub unsafe extern "C" fn tg_reset(session: *mut Session) {
    if let Some(s) = session.as_mut() {
        s.engine.set_boundary(crate::core::BoundaryMode::Wrap);
        s.engine.reset();
    }
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
/// A non-null output must point to len writable bytes disjoint from the session.
#[no_mangle]
pub unsafe extern "C" fn tg_copy(session: *const Session, out: *mut u8, len: usize) {
    if let Some(s) = session.as_ref() {
        let cells = s.engine.get_grid().cells();
        if !out.is_null() && len == cells.len() {
            std::slice::from_raw_parts_mut(out, len).copy_from_slice(cells);
        }
    }
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
#[no_mangle]
pub unsafe extern "C" fn tg_marker(session: *const Session) -> isize {
    session
        .as_ref()
        .and_then(|s| s.engine.marker())
        .map_or(-1, |(i, _)| i as isize)
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
#[no_mangle]
pub unsafe extern "C" fn tg_paint(session: *mut Session, x: usize, y: usize, state: u8) {
    if let Some(s) = session.as_mut() {
        s.engine.paint(y, x, state);
    }
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
#[no_mangle]
pub unsafe extern "C" fn tg_max_state(session: *const Session) -> u8 {
    session.as_ref().map_or(1, |s| s.engine.max_state())
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
#[no_mangle]
pub unsafe extern "C" fn tg_pattern_count(session: *const Session) -> usize {
    session
        .as_ref()
        .map_or(0, |s| s.engine.available_patterns().len())
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
/// A non-null output must point to len writable bytes disjoint from the session.
#[no_mangle]
pub unsafe extern "C" fn tg_pattern_name(
    session: *const Session,
    index: usize,
    out: *mut u8,
    len: usize,
) -> usize {
    let Some(name) = session
        .as_ref()
        .and_then(|s| s.engine.available_patterns().get(index))
    else {
        return 0;
    };
    if out.is_null() || len < name.len() {
        return 0;
    }
    std::slice::from_raw_parts_mut(out, name.len()).copy_from_slice(name.as_bytes());
    name.len()
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
#[no_mangle]
pub unsafe extern "C" fn tg_pattern(session: *mut Session, index: usize) {
    if let Some(s) = session.as_mut() {
        if let Some(name) = s.engine.available_patterns().get(index) {
            load_pattern(s.engine.as_mut(), name);
        }
    }
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
#[no_mangle]
pub unsafe extern "C" fn tg_random(session: *mut Session, seed: u64) {
    if let Some(s) = session.as_mut() {
        s.engine.set_boundary(crate::core::BoundaryMode::Wrap);
        s.engine.randomize(seed);
    }
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
#[no_mangle]
pub unsafe extern "C" fn tg_rules(session: *mut Session, birth: u16, survival: u16) -> bool {
    let b: Vec<u8> = (0..=8).filter(|&n| birth & (1 << n) != 0).collect();
    let a: Vec<u8> = (0..=8).filter(|&n| survival & (1 << n) != 0).collect();
    session.as_mut().is_some_and(|s| {
        s.mode == Mode::Custom && (birth | survival) <= 511 && s.engine.set_rules(&b, &a)
    })
}

/// # Safety
/// A non-null session must be a live handle from tg_create with exclusive access.
#[no_mangle]
pub unsafe extern "C" fn tg_elementary_rule(session: *mut Session, rule: u8) -> bool {
    session
        .as_mut()
        .is_some_and(|s| s.mode == Mode::Elementary1D && s.engine.set_rules(&[rule], &[]))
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
                    assert_eq!(
                        tg_marker(p),
                        reference.marker().map_or(-1, |(i, _)| i as isize)
                    );
                }
                tg_reset(p);
                assert_eq!((*p).engine.state_cells(), vec![0; 1296]);
                tg_destroy(p);
            }
        }
    }
    #[test]
    fn rainbow_mix_survives_run_and_reload() {
        let index = Mode::ALL
            .iter()
            .position(|m| matches!(m, Mode::Rainbow))
            .unwrap();
        let p = tg_create(index, 36, 36);
        unsafe {
            let snapshot = || {
                let mut cells = vec![0; 36 * 36];
                tg_copy(p, cells.as_mut_ptr(), cells.len());
                cells
            };
            let initial = snapshot();
            assert!((1..=6).all(|color| initial.contains(&color)));
            for pass in 0..2 {
                if pass == 1 {
                    tg_pattern(p, 0);
                    assert_eq!(snapshot(), initial);
                }
                let mut prev = initial.clone();
                for step in 1..=300 {
                    tg_advance(p);
                    let next = snapshot();
                    let live = next.iter().filter(|&&c| c != 0).count();
                    assert!(live > 0, "Rainbow Mix empty at step {step}");
                    assert!(next != prev, "Rainbow Mix frozen at step {step}");
                    if matches!(step, 1 | 50 | 150 | 300) {
                        println!("generation {step}: {live} live");
                    }
                    prev = next;
                }
            }
            tg_destroy(p);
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

#[cfg(test)]
mod audit;

// The Swift envelope stores the model, rule, generation and clock settings.
// Store simulation cells, never the rendered ant overlay.
fn snapshot(s: &Session) -> Vec<u8> {
    let mut bytes = s.engine.state_cells();
    bytes.push(u8::from(s.engine.boundary() == core::BoundaryMode::Fixed));
    bytes.extend(s.engine.aux_state());
    bytes
}

fn restore(s: &mut Session, bytes: &[u8]) -> bool {
    let n = s.engine.get_grid().cells().len();
    if bytes.len() <= n
        || bytes[n] > 1
        || bytes[..n].iter().any(|&v| v > s.engine.max_state())
        || s.engine.validate_aux_state(&bytes[n + 1..]).is_err()
    {
        return false;
    }
    s.engine.set_boundary(if bytes[n] == 1 {
        core::BoundaryMode::Fixed
    } else {
        core::BoundaryMode::Wrap
    });
    s.engine.set_cells(&bytes[..n]);
    s.engine.set_aux_state(&bytes[n + 1..]);
    true
}

/// # Safety
/// Session must be live and out must hold cap writable bytes without aliasing it.
#[no_mangle]
pub unsafe extern "C" fn tg_save(session: *const Session, out: *mut u8, cap: usize) -> usize {
    let Some(s) = session.as_ref() else { return 0 };
    let data = snapshot(s);
    if out.is_null() || data.len() > cap {
        return 0;
    }
    std::ptr::copy_nonoverlapping(data.as_ptr(), out, data.len());
    data.len()
}

/// # Safety
/// Session must be exclusive and data must point to len independent readable bytes.
#[no_mangle]
pub unsafe extern "C" fn tg_load(session: *mut Session, data: *const u8, len: usize) -> bool {
    if data.is_null() || len > 512 * 512 + 18 {
        return false;
    }
    session
        .as_mut()
        .is_some_and(|s| restore(s, std::slice::from_raw_parts(data, len)))
}

#[cfg(test)]
mod checkpoint_tests {
    use super::*;
    #[test]
    fn continuation() {
        for i in 0..Mode::ALL.len() {
            unsafe {
                let a = tg_create(i, 36, 36);
                let b = tg_create(i, 36, 36);
                if i == 0 {
                    (*a).engine.set_boundary(core::BoundaryMode::Fixed);
                }
                for _ in 0..17 {
                    tg_advance(a);
                }
                let bytes = snapshot(&*a);
                let before = snapshot(&*b);
                assert!(!restore(&mut *b, &bytes[1..]));
                assert_eq!(before, snapshot(&*b));
                assert!(restore(&mut *b, &bytes));
                for _ in 0..80 {
                    assert_eq!(snapshot(&*a), snapshot(&*b), "model {i}");
                    tg_advance(a);
                    tg_advance(b);
                }
                tg_destroy(a);
                tg_destroy(b);
            }
        }
    }
}
mod explorer;
mod lab_bridge;

#[cfg(test)]
mod golly_reference;
