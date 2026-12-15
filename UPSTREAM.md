# Upstream provenance

The Rust automata, grid, boundary, patterns and RLE modules in `upstream/` are based on a snapshot from [HoneyBadgerUniverseLLC/TesseraGrid](https://github.com/HoneyBadgerUniverseLLC/TesseraGrid/tree/3b2c443ecf54ad49d194970cc499014b9b10caca/tessera-grid-rs/src).

The upstream project retains its original MIT copyright notice in LICENSE. The separate iOS edition is developed and maintained by James Temple. Future upstream engine updates should be reviewed and accompanied by bridge tests.

Rule Explorer uses the MIT-licensed desktop module at 466eae5be0217f57420c9aaea05144f642c45f0f from `tessera-grid-rs/src/explorer.rs`, copied into `engine/src/explorer.rs`. The upstream RLE parser's `parse_document` function is exposed within the crate so the lab can enforce a strict 2,304-cell limit. The Swift bridge lives in `engine/src/lab_bridge.rs`.
