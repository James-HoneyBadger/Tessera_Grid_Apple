use super::*;
fn cells(p: *const Session) -> Vec<u8> {
    let mut v = vec![0; 1296];
    unsafe {
        tg_copy(p, v.as_mut_ptr(), v.len());
    }
    v
}

#[test]
fn all_presets() {
    unsafe {
        for i in 0..Mode::ALL.len() {
            let p = tg_create(i, 36, 36);
            for (j, name) in (*p).engine.available_patterns().iter().enumerate() {
                tg_pattern(p, j);
                let start = cells(p);
                let pop = |s: &[u8]| s.iter().filter(|&&x| x > 0).count();
                if *name == "Empty" {
                    assert_eq!(pop(&start), 0);
                }
                if *name == "Color Mix" {
                    assert!((1..=3).all(|c| start.contains(&c)));
                }
                let mut prev = start.clone();
                let mut stop = 0;
                for n in 1..=300 {
                    tg_advance(p);
                    let next = cells(p);
                    assert!(next.iter().all(|&c| c <= tg_max_state(p)));
                    if next == prev && stop == 0 {
                        stop = n;
                    }
                    prev = next;
                }
                if matches!(
                    *name,
                    "Clock" | "Color Mix" | "Rainbow Mix" | "Replicator" | "Single Cell"
                ) {
                    assert_eq!(stop, 0, "{name} became stationary");
                    assert!(pop(&prev) > 0);
                }
            }
            tg_destroy(p);
        }
    }
}

// Each 5x5 tile isolates one center. Test all 18 decisions per B/S rule
// on one 36x36 board, exercising the actual bridge and simulation step.
#[test]
fn all_custom_masks() {
    unsafe {
        let p = tg_create(10, 36, 36);
        let mut seed = vec![0u8; 1296];
        let mut probes = vec![];
        for i in 0..18 {
            let center = (2 + 5 * (i / 6)) * 36 + 2 + 5 * (i % 6);
            probes.push(center);
            seed[center] = (i / 9) as u8;
            for off in [0, 1, 2, 36, 38, 72, 73, 74].iter().take(i % 9) {
                seed[center - 37 + off] = 1;
            }
        }
        let mut buf = [0u8; 1296];
        for rule in 0..(1u32 << 18) {
            let mask = if std::env::var_os("TG_REVERSE").is_some() {
                262143 - rule
            } else {
                rule
            };
            assert!(tg_rules(p, (mask & 511) as u16, (mask >> 9) as u16));
            (*p).engine
                .get_grid_mut()
                .cells_mut()
                .copy_from_slice(&seed);
            tg_advance(p);
            tg_copy(p, buf.as_mut_ptr(), buf.len());
            for (i, &c) in probes.iter().enumerate() {
                assert_eq!(buf[c], ((mask >> i) & 1) as u8, "mask {mask} case {i}");
            }
        }
        tg_destroy(p);
    }
}
#[test]
fn all_wolfram_tables() {
    unsafe {
        let p = tg_create(3, 36, 36);
        for i in 0..=255u8 {
            let rule = if std::env::var_os("TG_REVERSE").is_some() {
                255 - i
            } else {
                i
            };
            tg_reset(p);
            assert!(tg_elementary_rule(p, rule));
            for n in 0..8 {
                for x in 0..3 {
                    tg_paint(p, 4 * n + x, 0, ((n >> (2 - x)) & 1) as u8);
                }
            }
            tg_advance(p);
            let s = cells(p);
            for n in 0..8 {
                assert_eq!(s[37 + 4 * n], (rule >> n) & 1);
            }
        }
        tg_destroy(p);
    }
}

#[test]
fn periods_and_spaceships() {
    unsafe {
        let p = tg_create(0, 36, 36);
        for (idx, period, dx, dy) in [
            (0, 4, 1, 1),
            (1, 2, 0, 0),
            (2, 2, 0, 0),
            (3, 2, 0, 0),
            (4, 1, 0, 0),
            (5, 1, 0, 0),
            (6, 1, 0, 0),
            (7, 1, 0, 0),
            (8, 4, -2, 0),
            (9, 4, -2, 0),
            (13, 3, 0, 0),
        ] {
            tg_pattern(p, idx);
            let start = cells(p);
            for t in 1..=period {
                tg_advance(p);
                if t < period {
                    assert!(cells(p) != start, "early repeat {idx}");
                }
            }
            let end = cells(p);
            for (i, &original) in start.iter().enumerate() {
                let j = (i as i32 + dy * 36 + dx).rem_euclid(1296) as usize;
                assert_eq!(original, end[j], "index {idx}, cell {i}");
            }
        }
        tg_pattern(p, 10);
        let gun = cells(p);
        assert_eq!(gun.iter().sum::<u8>(), 36);
        for _ in 0..30 {
            tg_advance(p);
        }
        let after = cells(p);
        assert!(gun.iter().zip(&after).all(|(a, b)| a <= b));
        assert_eq!(after.iter().sum::<u8>(), 41);
        tg_destroy(p);
        let p = tg_create(1, 36, 36);
        let start = cells(p);
        for _ in 0..12 {
            tg_advance(p);
        }
        let end = cells(p);
        for i in 0..1296 {
            if start[i] == 1 {
                assert_eq!((end[i - 74], end[i + 74]), (1, 1));
            }
        }
        assert_eq!(end.iter().sum::<u8>(), 24);
        tg_destroy(p);
    }
}

#[test]
fn defensive_bridge() {
    unsafe {
        use std::ptr::null_mut;
        assert!(tg_create(usize::MAX, 36, 36).is_null());
        for bad in [0, 513, usize::MAX] {
            assert!(tg_create(0, bad, 36).is_null());
            assert!(tg_create(0, 36, bad).is_null());
        }
        tg_destroy(null_mut());
        tg_reset(null_mut());
        tg_advance(null_mut());
        tg_copy(null_mut(), null_mut(), 0);
        assert_eq!(tg_marker(null_mut()), -1);
        assert!(!tg_rules(null_mut(), 0, 0));
        assert!(!tg_elementary_rule(null_mut(), 1));
        for i in 0..11 {
            for (w, h) in [(1, 1), (1, 3), (3, 1), (2, 2), (5, 7), (36, 36), (512, 512)] {
                let p = tg_create(i, w, h);
                assert!(!p.is_null());
                assert_eq!(tg_rules(p, 8, 12), i == 10);
                assert_eq!(tg_elementary_rule(p, 110), i == 3);
                assert!(!tg_rules(p, 512, 65535));
                let mut buf = vec![255; w * h + 2];
                tg_copy(p, buf.as_mut_ptr(), w * h + 1);
                assert!(buf.iter().all(|&c| c == 255));
                tg_copy(p, null_mut(), w * h);
                tg_pattern(p, usize::MAX);
                tg_paint(p, usize::MAX, usize::MAX, 255);
                assert_eq!(tg_pattern_name(p, 0, buf.as_mut_ptr(), 1), 0);
                assert_eq!(tg_pattern_name(p, 0, null_mut(), 120), 0);
                assert_eq!(tg_pattern_name(p, usize::MAX, buf.as_mut_ptr(), 1), 0);
                for j in 0..tg_pattern_count(p) {
                    tg_pattern(p, j);
                    tg_advance(p);
                    tg_copy(p, buf.as_mut_ptr().add(1), w * h);
                    assert_eq!((buf[0], buf[w * h + 1]), (255, 255));
                    assert!(buf[1..=w * h].iter().all(|&x| x <= tg_max_state(p)));
                }
                tg_destroy(p);
            }
        }
    }
}

// Scalar oracle: no production grid helpers, cached neighbors or rule masks.
#[test]
fn independent_wrap_rules() {
    unsafe {
        for mode in [0, 1, 2, 4, 5, 7, 8, 9, 10] {
            let p = tg_create(mode, 36, 36);
            for seed in [0, 1, 1981, u64::MAX] {
                tg_random(p, seed);
                let mut old = cells(p);
                for generation in 1..=60 {
                    tg_advance(p);
                    let actual = cells(p);
                    for i in 0..1296 {
                        let x = (i % 36) as i32;
                        let y = (i / 36) as i32;
                        let mut freq = [0u8; 8];
                        let mut sum = 0;
                        for dy in -1..=1 {
                            for dx in -1..=1 {
                                if dx == 0 && dy == 0 {
                                    continue;
                                }
                                if mode == 2 && dy != 0 && dx == 1 - 2 * (y % 2) {
                                    continue;
                                }
                                let v =
                                    old[(((y + dy + 36) % 36) * 36 + (x + dx + 36) % 36) as usize];
                                freq[v as usize] += 1;
                                sum += v;
                            }
                        }
                        let s = old[i];
                        let n = freq[1];
                        let expected = match mode {
                            0 | 10 => u8::from(n == 3 || s == 1 && n == 2),
                            1 => u8::from(n == 3 || s == 1 && n == 2 || s == 0 && n == 6),
                            2 => u8::from(if s == 0 { n == 2 } else { n == 3 || n == 4 }),
                            4 | 5 => match (s, 8 - freq[0]) {
                                (0, 3) if mode == 4 => {
                                    if freq[3] >= 2 {
                                        3
                                    } else if freq[2] >= 2 {
                                        2
                                    } else {
                                        1
                                    }
                                }
                                (0, 3) => sum / 3,
                                (_, 2 | 3) => s,
                                _ => 0,
                            },
                            7 => match s {
                                1 => 2,
                                2 => 3,
                                3 if n == 1 || n == 2 => 1,
                                _ => s,
                            },
                            8 => match s {
                                0 => u8::from(n == 2),
                                1 => 2,
                                _ => 0,
                            },
                            9 => match s {
                                0 => u8::from(n == 3),
                                1 if n == 2 || n == 3 => 1,
                                7 => 0,
                                _ => s + 1,
                            },
                            _ => unreachable!(),
                        };
                        assert_eq!(
                            actual[i], expected,
                            "mode {mode} seed {seed} generation {generation} cell {i}"
                        );
                    }
                    old = actual;
                }
            }
            tg_destroy(p);
        }
        let p = tg_create(6, 36, 36);
        let mut pos = (18i32, 18i32);
        let mut dir = (0i32, -1i32);
        let mut board = vec![0; 1296];
        for _ in 0..12000 {
            let i = (pos.1 * 36 + pos.0) as usize;
            assert_eq!(tg_marker(p), i as isize);
            dir = if board[i] == 0 {
                (-dir.1, dir.0)
            } else {
                (dir.1, -dir.0)
            };
            board[i] ^= 1;
            pos = ((pos.0 + dir.0 + 36) % 36, (pos.1 + dir.1 + 36) % 36);
            tg_advance(p);
            assert!(cells(p) == board);
        }
        tg_destroy(p);
    }
}

#[test]
fn every_brush_and_board_cell() {
    unsafe {
        for m in 0..11 {
            let p = tg_create(m, 36, 36);
            tg_reset(p);
            let max = tg_max_state(p);
            for state in (0..=max).chain([255, 0]) {
                for i in 0..1296 {
                    tg_paint(p, i % 36, i / 36, state);
                    assert_eq!(cells(p)[i], state.min(max));
                }
                assert!(cells(p).iter().all(|&s| s == state.min(max)));
            }
            tg_destroy(p);
        }
    }
}

#[test]
fn mixed_actions() {
    use rand::{RngExt, SeedableRng};
    let reverse = std::env::var_os("TG_REVERSE").is_some();
    let mut rng = rand::rngs::StdRng::seed_from_u64(if reverse { 0xbadcafe } else { 0xc0ffee });
    unsafe {
        let mut mode = 0;
        let mut p = tg_create(mode, 36, 36);
        for _ in 0..100_000 {
            match rng.random_range(0..16) {
                0 => {
                    mode = rng.random_range(0..11);
                    let next = tg_create(mode, 36, 36);
                    assert!(!next.is_null());
                    tg_destroy(p);
                    p = next;
                }
                1 => tg_random(p, rng.random()),
                2 => tg_pattern(p, rng.random_range(0..tg_pattern_count(p) + 2)),
                3 => tg_reset(p),
                4 => assert_eq!(
                    tg_rules(p, rng.random_range(0..512), rng.random_range(0..512)),
                    mode == 10
                ),
                5 => assert_eq!(tg_elementary_rule(p, rng.random()), mode == 3),
                6..=8 => tg_paint(
                    p,
                    rng.random_range(0..38),
                    rng.random_range(0..38),
                    rng.random(),
                ),
                _ => tg_advance(p),
            }
            let s = cells(p);
            let max = tg_max_state(p);
            assert!(s.iter().all(|&c| c <= max));
            if mode == 6 {
                assert!((0..1296).contains(&tg_marker(p)));
            } else {
                assert_eq!(tg_marker(p), -1);
            }
        }
        tg_destroy(p);
    }
}

// Replay each rule on every preset supported by that rule editor.
// The random soup is captured once so both the oracle and the engine see the same cells.
#[test]
fn rule_preset_pairs() {
    let reverse = std::env::var_os("TG_REVERSE").is_some();
    unsafe {
        let p = tg_create(10, 36, 36);
        for pat in 0..tg_pattern_count(p) {
            tg_pattern(p, pat);
            let original = cells(p);
            let mut counts = vec![0; 1296];
            for i in 0..1296 {
                for dy in [-1i32, 0, 1] {
                    for dx in [-1i32, 0, 1] {
                        if dy == 0 && dx == 0 {
                            continue;
                        }
                        let y = (i as i32 / 36 + dy + 36) % 36;
                        let x = (i as i32 % 36 + dx + 36) % 36;
                        counts[i] += original[(y * 36 + x) as usize];
                    }
                }
            }
            for k in 0..262144u32 {
                let bits = if reverse { 262143 - k } else { k };
                assert!(tg_rules(p, (bits & 511) as u16, (bits >> 9) as u16));
                (*p).engine
                    .get_grid_mut()
                    .cells_mut()
                    .copy_from_slice(&original);
                tg_advance(p);
                let output = cells(p);
                for i in 0..1296 {
                    let expected = (bits >> (counts[i] + 9 * original[i])) & 1;
                    assert_eq!(
                        output[i], expected as u8,
                        "preset {pat} rule {bits} index {i}"
                    );
                }
            }
        }
        tg_destroy(p);
        let p = tg_create(3, 36, 36);
        for r in 0..=255u8 {
            let rule = if reverse { 255 - r } else { r };
            assert!(tg_elementary_rule(p, rule));
            for pat in 0..tg_pattern_count(p) {
                tg_pattern(p, pat);
                let mut old = cells(p);
                for step in 1..=72usize {
                    let line = (step - 1).min(35) * 36;
                    let row = &old[line..line + 36];
                    let mut next = [0; 36];
                    for x in 0..36 {
                        let idx = 4 * row[(x + 35) % 36] + 2 * row[x] + row[(x + 1) % 36];
                        next[x] = (rule >> idx) & 1;
                    }
                    if step >= 36 {
                        old.copy_within(36.., 0);
                    }
                    let cursor = step.min(35) * 36;
                    old[cursor..cursor + 36].copy_from_slice(&next);
                    tg_advance(p);
                    assert!(old == cells(p), "rule {rule} pattern {pat} step {step}");
                }
            }
        }
        tg_destroy(p);
    }
}
