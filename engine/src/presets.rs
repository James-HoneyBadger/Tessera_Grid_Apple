//! Mobile layouts for presets that clip or fail to evolve on the phone board.
use super::*;
use crate::core::BoundaryMode;

pub(super) fn load_pattern(engine: &mut dyn Automaton, name: &str) {
    if engine.name() == "Conway's Game of Life" {
        // The two ends of a 36-column gun would touch across a wrapped edge.
        engine.set_boundary(if name == "Glider Gun" {
            BoundaryMode::Fixed
        } else {
            BoundaryMode::Wrap
        });
    }
    let rows: &[&str] = match name {
        "Beacon" => &["11", "11", "..11", "..11"],
        "MWSS" => &["...1", ".1...1", "1", "1....1", "11111"],
        "Glider Gun" => &[
            "........................1",
            "......................1.1",
            "............11......11............11",
            "...........1...1....11............11",
            "11........1.....1...11",
            "11........1...1.11....1.1",
            "..........1.....1.......1",
            "...........1...1",
            "............11",
        ],
        "Pulsar" => &[
            "..111...111..",
            "",
            "1....1.1....1",
            "1....1.1....1",
            "1....1.1....1",
            "..111...111..",
            "",
            "..111...111..",
            "1....1.1....1",
            "1....1.1....1",
            "1....1.1....1",
            "",
            "..111...111..",
        ],
        "Replicator" => &["..111", ".1..1", "1...1", "1..1", "111"],
        "Color Mix" => &[".1.....2.....3", "..1.....2.....3", "111...222...333"],
        _ => &[],
    };
    if !rows.is_empty() {
        engine.reset();
        let g = engine.get_grid_mut();
        let width = rows.iter().map(|r| r.len()).max().unwrap_or_default();
        let left = g.width().saturating_sub(width) / 2;
        let top = g.height().saturating_sub(rows.len()) / 2;
        for (y, row) in rows.iter().enumerate() {
            for (x, c) in row.bytes().enumerate() {
                if c != b'.' && top + y < g.height() && left + x < g.width() {
                    g.set(top + y, left + x, c - b'0');
                }
            }
        }
        return;
    }
    engine.load_pattern(name);
    if name == "Rainbow Mix" {
        // The upstream rings are solid. Keep their colors, but leave room
        // for B3/S23 births. A fixed seed makes replaying the preset repeatable.
        use rand::{RngExt, SeedableRng};
        let mut rng = rand::rngs::StdRng::seed_from_u64(1981);
        for cell in engine.get_grid_mut().cells_mut() {
            if rng.random::<f32>() >= 0.35 {
                *cell = 0;
            }
        }
    }
}
