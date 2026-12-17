//! Independent reference frames from the desktop Golly 3.3 qualification.
use super::*;
use crate::core::BoundaryMode;
use base64::{engine::general_purpose::STANDARD, Engine};
use serde::Deserialize;
use std::ffi::CStr;

#[derive(Deserialize)]
struct Vectors {
    schema: u8,
    oracle: String,
    cases: Vec<Case>,
}
#[derive(Deserialize)]
struct Case {
    name: String,
    rule: String,
    boundary: String,
    width: usize,
    height: usize,
    modes: Vec<String>,
    steps: usize,
    initial_rle: String,
    frames: Vec<String>,
}
fn vectors() -> Vectors {
    let v: Vectors = serde_json::from_str(include_str!("../fixtures/golly-vectors.json")).unwrap();
    assert_eq!(v.schema, 1);
    assert!(v.oracle.contains("bgolly 3.3"));
    assert_eq!(v.cases.len(), 10);
    v
}
fn decode(frame: &str) -> Vec<u8> {
    STANDARD.decode(frame).unwrap()
}
fn compare(c: &Case, label: &str, generation: usize, actual: &[u8], expected: &[u8]) {
    assert_eq!(
        actual.len(),
        expected.len(),
        "{} {label} grid length",
        c.name
    );
    if let Some(i) = actual.iter().zip(expected).position(|(a, b)| a != b) {
        panic!(
            "{} {label} generation {generation}, ({},{}): actual {} expected {}",
            c.name,
            i % c.width,
            i / c.width,
            actual[i],
            expected[i]
        );
    }
}
#[test]
fn apple_simulation_bridge_matches_golly() {
    let mut total = 0usize;
    for c in vectors().cases {
        let boundary = match c.boundary.as_str() {
            "wrap" => BoundaryMode::Wrap,
            "fixed" => BoundaryMode::Fixed,
            _ => panic!("unexpected boundary"),
        };
        assert_eq!(c.frames.len(), c.steps + 1);
        for name in &c.modes {
            let mode = Mode::from_name(name).expect("supported mode");
            let idx = Mode::ALL.iter().position(|&x| x == mode).unwrap();
            let p = tg_create(idx, c.width, c.height);
            assert!(!p.is_null());
            unsafe {
                (*p).engine.set_boundary(boundary);
                if mode == Mode::Custom {
                    let (b, s) = automata::LifeLike::try_parse_bs(&c.rule).unwrap();
                    let mask = |v: &[u8]| v.iter().fold(0u16, |m, &n| m | (1 << n));
                    assert!(tg_rules(p, mask(&b), mask(&s)));
                }
                (*p).engine
                    .get_grid_mut()
                    .cells_mut()
                    .copy_from_slice(&decode(&c.frames[0]));
                let mut actual = vec![0; c.width * c.height];
                for (g, frame) in c.frames.iter().enumerate() {
                    tg_copy(p, actual.as_mut_ptr(), actual.len());
                    let expected = decode(frame);
                    compare(&c, name, g, &actual, &expected);
                    total += expected.len();
                    if g < c.steps {
                        tg_advance(p);
                    }
                }
                tg_destroy(p);
            }
        }
    }
    assert_eq!(total, 562_176);
    println!("Apple simulation bridge: {total} Golly cell-state comparisons");
}
#[test]
fn apple_explorer_bridge_matches_golly() {
    use crate::lab_bridge::*;
    let mut total = 0usize;
    unsafe fn action(p: *mut crate::explorer::Lab, op: u32, data: &[u8]) -> serde_json::Value {
        let out = tg_lab_action(p, op, 0, data.as_ptr(), data.len());
        assert!(!out.is_null());
        let result = serde_json::from_slice(CStr::from_ptr(out).to_bytes()).unwrap();
        tg_lab_release(out);
        result
    }
    for c in vectors().cases.into_iter().filter(|c| c.boundary == "wrap") {
        let p = tg_lab_new();
        unsafe {
            let mut data = action(p, 4, c.initial_rle.as_bytes());
            for (g, frame) in c.frames.iter().enumerate() {
                assert!(data["error"].is_null(), "{}: {}", c.name, data["error"]);
                assert_eq!(data["generation"].as_u64(), Some(g as u64));
                let actual: Vec<u8> = serde_json::from_value(data["cells"].clone()).unwrap();
                let expected = decode(frame);
                compare(&c, "Apple Rule Explorer", g, &actual, &expected);
                assert_eq!(
                    data["population"].as_u64(),
                    Some(expected.iter().filter(|&&v| v != 0).count() as u64)
                );
                total += expected.len();
                if g < c.steps {
                    data = action(p, 1, &[]);
                }
            }
            tg_lab_free(p);
        }
    }
    assert_eq!(total, 274_176);
    println!("Apple Rule Explorer bridge: {total} Golly cell-state comparisons");
}
