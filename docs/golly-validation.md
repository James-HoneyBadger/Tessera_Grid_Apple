# Golly cross-validation — Apple engine

The Apple app's Rust simulation and Rule Explorer bridges are tested against the independent Golly 3.3 reference data from [TesseraGrid desktop](https://github.com/HoneyBadgerUniverseLLC/TesseraGrid/blob/7e1ac2a565a54dcead11334261a0b860633072a5/docs/golly-validation.md). The same exact 48 × 48 reference frames are checked into `engine/fixtures/golly-vectors.json`. No Golly software is linked into the app.

On December 17, 2026, a host test of the Apple crate on Apple Silicon compared every cell in the tested frames through the Apple FFI bridges:

- Main simulation bridge: 562,176 comparisons, including Life, HighLife, Seeds, Brian's Brain and Generations.
- Rule Explorer bridge: 274,176 comparisons across the eight wrapping-edge experiments.
- Total: 836,352 comparisons, zero mismatches.

Both tests passed. The main simulation test checks the engine at its 48 × 48 reference size and both boundary conditions; the mobile app may expose a different board size and narrower controls. These are tests of the Apple engine and bridge on macOS, not direct Golly comparisons of the iPhone/iPad UI, all rules, all sizes, or the generated-rule engines. They do not establish universal equivalence or scientific certification.

To reproduce from the Apple repository:

```sh
cd engine
cargo test --locked --release golly_reference -- --nocapture
```

The desktop report describes the original independent oracle, checksums, generation procedure and limitations.
