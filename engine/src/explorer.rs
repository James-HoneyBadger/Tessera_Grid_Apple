//! Rule Explorer v1. MIT, Honey Badger Universe LLC.
use crate::{core::Grid, rle};
use base64::{engine::general_purpose::URL_SAFE_NO_PAD, Engine};
use serde::{Deserialize, Serialize};
use std::collections::VecDeque;

pub const COLLISION: &str = "x = 14, y = 14, rule = B3/S23\nbo$2bo$3o9$11b3o$11bo$12bo!";
pub const N: usize = 48;
const CAP: usize = 257;
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Rule {
    pub version: u8,
    pub seed: u32,
    pub mode: u8,
    pub diamond: bool,
    pub radius: u8,
    pub states: u8,
    pub activation: u8,
    pub density: u8,
    pub quiet: bool,
    pub notation: String,
}
impl Default for Rule {
    fn default() -> Self {
        Self {
            version: 1,
            seed: 1981,
            mode: 0,
            diamond: false,
            radius: 1,
            states: 2,
            activation: 35,
            density: 30,
            quiet: true,
            notation: "B3/S23".into(),
        }
    }
}
fn mask(s: &str) -> Option<u16> {
    let mut bits = 0;
    for b in s.bytes() {
        if !(b'0'..=b'8').contains(&b) {
            return None;
        }
        let bit = 1 << (b - b'0');
        if bits & bit != 0 {
            return None;
        }
        bits |= bit;
    }
    Some(bits)
}
fn parse_bs(text: &str) -> Option<(u16, u16, u8)> {
    let text = text.trim().to_ascii_uppercase();
    let parts = text.split('/').collect::<Vec<_>>();
    let (birth, survival, states) = match parts.as_slice() {
        [b, s] => (b.strip_prefix('B')?, s.strip_prefix('S')?, "2"),
        [b, s, c] if b.starts_with('B') => (
            b.strip_prefix('B')?,
            s.strip_prefix('S')?,
            c.strip_prefix('C').unwrap_or(c),
        ),
        [s, b, c] => (*b, *s, *c),
        _ => return None,
    };
    let n = states.parse().ok()?;
    if !(2..=8).contains(&n) {
        return None;
    }
    Some((mask(birth)?, mask(survival)?, n))
}
fn mix(mut x: u64) -> u64 {
    x = (x ^ (x >> 30)).wrapping_mul(0xbf58476d1ce4e5b9);
    x = (x ^ (x >> 27)).wrapping_mul(0x94d049bb133111eb);
    x ^ (x >> 31)
}
impl Rule {
    pub fn checked(mut self) -> Result<Self, String> {
        if self.version != 1
            || self.mode > 5
            || !(1..=3).contains(&self.radius)
            || !(2..=8).contains(&self.states)
            || self.activation > 100
            || self.density > 100
            || self.notation.len() > 32
        {
            return Err("Invalid rule settings".into());
        }
        if self.mode == 0 {
            let (_, _, n) = parse_bs(&self.notation)
                .ok_or("Use B3/S23, B2/S/C3 or 23/3/4. Counts 0–8, states 2–8.")?;
            self.states = n;
            self.diamond = false;
            self.radius = 1;
            self.notation = self.notation.trim().to_ascii_uppercase();
        } else {
            self.notation = "B3/S23".into();
        }
        Ok(self)
    }
    pub fn json(&self) -> String {
        serde_json::to_string(self).expect("primitive fields")
    }
    pub fn code(&self) -> String {
        let mut bytes = self.seed.to_le_bytes().to_vec();
        bytes.extend([
            self.mode,
            self.diamond as u8,
            self.radius,
            self.states,
            self.activation,
            self.density,
            self.quiet as u8,
        ]);
        if self.mode == 0 {
            bytes.extend(self.notation.as_bytes())
        }
        format!("TG1-{}", URL_SAFE_NO_PAD.encode(bytes))
    }
    pub fn decode(s: &str) -> Result<Self, String> {
        let s = s.trim();
        if s.len() > 1024 {
            return Err("Rule too long".into());
        }
        let r: Self = if let Some(code) = s.strip_prefix("TG1-") {
            let b = URL_SAFE_NO_PAD
                .decode(code)
                .map_err(|_| "Invalid TG1 code")?;
            if b.len() < 11 || b[5] > 1 || b[10] > 1 || (b[4] != 0 && b.len() != 11) {
                return Err("Invalid TG1 data".into());
            }
            Self {
                version: 1,
                seed: u32::from_le_bytes(b[..4].try_into().unwrap()),
                mode: b[4],
                diamond: b[5] == 1,
                radius: b[6],
                states: b[7],
                activation: b[8],
                density: b[9],
                quiet: b[10] == 1,
                notation: std::str::from_utf8(&b[11..])
                    .map_err(|_| "Invalid notation")?
                    .into(),
            }
        } else {
            serde_json::from_str(s).map_err(|_| "Expected TG1 code or rule JSON")?
        };
        r.checked()
    }
    fn choose(&self, key: u64, percent: u8) -> u8 {
        let h = mix(key ^ u64::from(self.seed).wrapping_mul(0x9e3779b97f4a7c15));
        if h % 100 < u64::from(percent) {
            1 + ((h >> 16) % u64::from(self.states - 1)) as u8
        } else {
            0
        }
    }
    fn start(&self) -> Vec<u8> {
        (0..N * N)
            .map(|i| self.choose(0xd516000000000000 + i as u64, self.density))
            .collect()
    }
    fn step(&self, src: &[u8]) -> Vec<u8> {
        let bs = parse_bs(&self.notation);
        let r = i32::from(self.radius);
        let mut offsets = Vec::new();
        for y in -r..=r {
            for x in -r..=r {
                if self.diamond && x.abs() + y.abs() > r {
                    continue;
                }
                let mut index = [0usize; 8];
                for (i, (a, b)) in [
                    (x, y),
                    (-x, y),
                    (x, -y),
                    (-x, -y),
                    (y, x),
                    (-y, x),
                    (y, -x),
                    (-y, -x),
                ]
                .into_iter()
                .enumerate()
                {
                    index[i] = ((b + r) * 7 + a + r) as usize;
                }
                offsets.push((
                    (x + N as i32) as usize,
                    (y + N as i32) as usize,
                    index,
                    (x * x + y * y) as usize,
                ));
            }
        }
        let mut dst = vec![0; N * N];
        for (i, out) in dst.iter_mut().enumerate() {
            let mut vals = [0u8; 49];
            let mut sums = [0u16; 19];
            let mut total = 0u16;
            for &(x, y, pos, shell) in &offsets {
                let v = src[((i / N + y) % N) * N + (i % N + x) % N];
                total += u16::from(v);
                match self.mode {
                    0 => sums[0] += u16::from(v == 1 && shell != 0),
                    1 | 2 => vals[pos[0]] = v,
                    4 => sums[shell] += u16::from(v),
                    5 => sums[v as usize] += 1,
                    _ => {}
                }
            }
            if self.mode == 0 {
                let (b, s, c) = bs.unwrap();
                let bit = 1 << sums[0];
                *out = match src[i] {
                    0 => u8::from(b & bit != 0),
                    1 if s & bit != 0 => 1,
                    v => (v + 1) % c,
                };
                continue;
            }
            if self.quiet && total == 0 {
                continue;
            }
            let fold = |h: u64, v: u16| (h ^ u64::from(v)).wrapping_mul(0x100000001b3);
            let salt = 0xcbf29ce484222325 ^ u64::from(self.mode);
            let key = match self.mode {
                1 | 2 => {
                    let hash = |k: usize| {
                        offsets
                            .iter()
                            .fold(salt, |h, e| fold(h, u16::from(vals[e.2[k]])))
                    };
                    if self.mode == 1 {
                        hash(0)
                    } else {
                        (0..8).map(hash).min().unwrap()
                    }
                }
                3 => fold(salt, total),
                _ => sums.into_iter().fold(salt, fold),
            };
            *out = self.choose(key, self.activation);
        }
        dst
    }
}

#[derive(Clone)]
struct Frame {
    cells: Vec<u8>,
    population: usize,
    generation: u64,
}
impl Frame {
    fn new(cells: Vec<u8>, generation: u64) -> Self {
        let population = cells.iter().filter(|&&v| v != 0).count();
        Self {
            cells,
            population,
            generation,
        }
    }
}
pub struct Lab {
    pub rule: Rule,
    history: VecDeque<Frame>,
    pub cursor: usize,
    initial: Vec<u8>,
}
impl Default for Lab {
    fn default() -> Self {
        let rule = Rule::default();
        Self::new(rule.clone(), rule.start())
    }
}
impl Lab {
    fn new(rule: Rule, initial: Vec<u8>) -> Self {
        Self {
            rule,
            history: VecDeque::from([Frame::new(initial.clone(), 0)]),
            cursor: 0,
            initial,
        }
    }
    pub fn count(&self) -> usize {
        self.history.len()
    }
    pub fn cells(&self) -> &[u8] {
        &self.history[self.cursor].cells
    }
    pub fn generation(&self) -> u64 {
        self.history[self.cursor].generation
    }
    pub fn population(&self) -> usize {
        self.history[self.cursor].population
    }
    pub fn reset(&mut self) {
        *self = Self::new(self.rule.clone(), self.initial.clone())
    }
    pub fn apply(&mut self, r: Rule) -> Result<(), String> {
        let r = r.checked()?;
        let cells = r.start();
        *self = Self::new(r, cells);
        Ok(())
    }
    pub fn advance(&mut self, stop: u8) -> Option<String> {
        self.history.truncate(self.cursor + 1);
        let next = Frame::new(self.rule.step(self.cells()), self.generation() + 1);
        let reason = match stop {
            1 if self.history.len() >= 5
                && self
                    .history
                    .iter()
                    .rev()
                    .take(5)
                    .all(|f| f.population == next.population) =>
            {
                Some("Population unchanged for 5 steps".into())
            }
            2 => self
                .history
                .iter()
                .rev()
                .find(|f| f.cells == next.cells)
                .map(|f| {
                    format!(
                        "Period {} · matches generation {}",
                        next.generation - f.generation,
                        f.generation
                    )
                }),
            _ => None,
        };
        self.history.push_back(next);
        if self.count() > CAP {
            self.history.pop_front();
        }
        self.cursor = self.count() - 1;
        reason
    }
    pub fn rle(&self) -> String {
        let g = Grid::from_cells(N, N, self.cells().to_vec()).unwrap();
        let code = self.rule.code();
        let name = if self.rule.mode == 0 {
            &self.rule.notation
        } else {
            &code
        };
        format!("#C {}\n{}", code, rle::encode_exact(&g, name))
    }
    pub fn import(&mut self, text: &str) -> Result<(), String> {
        if text.len() > 32768 {
            return Err("Input exceeds 32 KiB".into());
        }
        let text = text.trim();
        if text.starts_with("TG1-") || text.starts_with('{') {
            return self.apply(Rule::decode(text)?);
        }
        if parse_bs(text).is_some() {
            return self.apply(Rule {
                mode: 0,
                notation: text.into(),
                ..self.rule.clone()
            });
        }
        let p = rle::parse_document(text, N * N, true)?;
        if p.truncated || p.width > N || p.height > N || p.width == 0 || p.height == 0 {
            return Err("Use RLE with dimensions 1–48".into());
        }
        let mut r = self.rule.clone();
        if let Some(code) = text.lines().find_map(|line| line.strip_prefix("#C TG1-")) {
            r = Rule::decode(&format!("TG1-{code}"))?;
        } else if let Some(name) = p.rule {
            r = if name.starts_with("TG1-") {
                Rule::decode(&name)?
            } else {
                Rule {
                    mode: 0,
                    notation: name,
                    ..r
                }
                .checked()?
            };
        }
        let mut cells = vec![0; N * N];
        for (x, y, v) in p.cells {
            if x as usize >= p.width || y as usize >= p.height || v >= r.states {
                return Err("RLE cell outside grid or state range".into());
            }
            cells[(y as usize + (N - p.height) / 2) * N + x as usize + (N - p.width) / 2] = v;
        }
        *self = Self::new(r, cells);
        Ok(())
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn collision_and_rewind() {
        let mut l = Lab::default();
        l.import(COLLISION).unwrap();
        for _ in 0..22 {
            assert_eq!(l.advance(2), None);
        }
        assert_eq!(l.population(), 4);
        assert_eq!(
            l.advance(2).as_deref(),
            Some("Period 1 · matches generation 22")
        );
        l.cursor = 21;
        assert_eq!(l.population(), 4);
        let before = l.cells().to_vec();
        l.advance(0);
        assert_ne!(before, l.cells());
        l.reset();
        assert_eq!(l.population(), 10);
    }
    #[test]
    fn generated_rules_obey_symmetry_and_limits() {
        let flip = |a: &[u8]| {
            a.chunks(N)
                .flat_map(|row| row.iter().rev().copied())
                .collect::<Vec<_>>()
        };
        for mode in 2..=5 {
            let r = Rule {
                mode,
                states: 5,
                radius: 2,
                ..Rule::default()
            };
            assert_eq!(flip(&r.step(&r.start())), r.step(&flip(&r.start())));
        }
        let r = Rule {
            mode: 1,
            density: 0,
            activation: 100,
            ..Rule::default()
        };
        assert_eq!(r.start(), r.step(&r.start()));
        assert_eq!(
            Rule {
                quiet: false,
                ..r.clone()
            }
            .step(&r.start()),
            vec![1; N * N]
        );
    }
    #[test]
    fn oscillator() {
        let mut lab = Lab::default();
        lab.import("x = 3, y = 1, rule = B3/S23\n3o!").unwrap();
        assert_eq!(lab.advance(2), None);
        assert_eq!(
            lab.advance(2).as_deref(),
            Some("Period 2 · matches generation 0")
        );
        lab.cursor = 0;
        lab.advance(0);
        assert_eq!(lab.count(), 2);
    }
    #[test]
    fn moving_is_not_static() {
        let mut lab = Lab::default();
        lab.import("x = 3, y = 3, rule = B3/S23\nbo$2bo$3o!")
            .unwrap();
        for _ in 0..4 {
            assert_eq!(lab.advance(2), None)
        }
        assert_eq!(
            lab.advance(1).as_deref(),
            Some("Population unchanged for 5 steps")
        );
        for _ in 0..260 {
            lab.advance(0);
        }
        assert_eq!(lab.count(), CAP);
        lab.cursor = 0;
        assert_eq!(lab.generation(), 9);
    }
    #[test]
    fn generations() {
        let mut l = Lab::default();
        l.import("x = 1, y = 1, rule = B2/S/C3\no!").unwrap();
        l.advance(0);
        assert!(l.cells().contains(&2));
        l.advance(0);
        assert_eq!(l.population(), 0);
        assert_eq!(parse_bs("/2/3"), parse_bs("B2/S/C3"));
    }
    #[test]
    fn formats() {
        for mode in 0..=5 {
            for diamond in [true, false] {
                for radius in 1..=3 {
                    let r = Rule {
                        mode,
                        diamond,
                        radius,
                        states: 8,
                        seed: u32::MAX,
                        ..Rule::default()
                    }
                    .checked()
                    .unwrap();
                    assert_eq!(Rule::decode(&r.code()).unwrap(), r);
                    assert_eq!(Rule::decode(&r.json()).unwrap(), r);
                    let mut l = Lab::default();
                    l.apply(r.clone()).unwrap();
                    l.advance(0);
                    let before = l.cells().to_vec();
                    let data = l.rle();
                    l.import(&data).unwrap();
                    assert_eq!(l.cells(), before);
                    assert_eq!(l.rule, r);
                }
            }
        }
    }
    #[test]
    fn invalid_input_is_atomic() {
        let mut l = Lab::default();
        let before = l.rle();
        for s in [
            "TG1-!",
            "{}",
            "B9/S",
            "B3/S23/C9",
            "B33/S",
            "x = 3, y = 1\n99999999o!",
            "x = 1, y = 1\nB!",
            "x = 1, y = 1\no",
            "",
        ] {
            assert!(l.import(s).is_err(), "{s}");
            assert_eq!(l.rle(), before);
        }
    }
}
