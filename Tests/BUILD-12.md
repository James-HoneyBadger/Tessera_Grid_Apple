# TesseraGrid Lab 1.0 (12) verification

December 14, 2026. Local personal iOS project. The device archive passed strict code signature verification. No upload or device installation was performed.

## Repeating the checks

Run `Tests/check.sh` on a Mac with the pinned Rust toolchain and Xcode. It builds a host library and links the Swift model and parser taken from the app. It repeats the checks three times, forward and backward. Model order, rule order and mixed-action seeds vary. Cargo controls the order of individual Rust tests. Rust tests include model-specific reference cases and the bundled upstream tests.

Run `Tests/ui.sh SIMULATOR_UDID` for each booted disposable iOS simulator. It creates a temporary test project and prints the working directory. The generated project references the release Rust simulator library. The shipping project has no UI test target.

## Observations and corrections

- A live simulation could interfere with presenting the choices. The model control stays visible when the board scrolls. The list replaces the grid while choosing. Cancel or reselect resumes a previously running board unless interrupted. A different model starts paused. Patterns and brushes use the same presentation.
- Rainbow Mix filled all 1,296 cells and died on the first update. Reproducible gaps retain the rings and permit births. Both creation and reload run for 300 steps in the regression test.
- The pre-fix sweep caught a stationary Beacon, disappearing MWSS and Pulsar, clipped gun and Color Mix, and a High Life seed that did not replicate. Mobile presets now provide a period-2 Beacon, period-3 Pulsar, translating MWSS, a complete 36-cell gun, three gliders and a 12-cell replicator. The gun uses fixed edges to keep its ends separate. Reset, random and other Conway presets restore wrap. The upstream snapshot is unchanged.
- Higher speed now means shorter delays. The privacy control is individually accessible. Opening privacy pauses play. Custom and elementary rule setters reject cross-model calls. Invalid masks are rejected. Non-null Rust handles and buffer ownership remain caller obligations.

## Scope and evidence

| Area | Checks |
| --- | --- |
| App/TesseraGrid.swift | Swift host checks covered all 110 directed changes between distinct models per pass, same-model selection, patterns, paint, reset and rule text. Six successful passes. |
| engine/src | 90 Rust tests per release pass, six passes. Every 18-bit custom rule was tested against all birth and survival counts, then every cell for both available presets. All 256 elementary rules ran all three presets for 72 steps including scroll. |
| Engine stress | All 41 model/preset entries ran for 300 steps. Paint covered all 1,296 cells in each model and each brush state. 100,000 mixed actions per pass with two deterministic seeds, repeated. Checked nulls, wrong lengths, invalid indices, small and maximum grids. |
| Bundled automata | Independent scalar reference for nine grid models, 12,000 ant steps, elementary truth tables, pattern periods and translations. Stationary patterns and natural extinction are valid in some cases. |
| Bundled grid, boundary, patterns, RLE | Included upstream tests for wrap, fixed, reflect, parallel grid counts, shape transforms and malformed RLE. RLE is test-only in this target. |
| UI | iPhone 17, iPhone 17 Pro and 13-inch iPad Pro M5 simulators on iOS 27.2. Each passed the 20-switch round trip and interruption test. Checked speed samples, cancel, reselect, double tap, clear/run, drag outside, Pulsar, invalid rule, brush change, rotation, background/return and privacy. |
| Project, assets, manifests | iOS and simulator arm64 release builds, Info.plist, bundle ID, build number, opaque 1024px icon, bundled license and signed archive. Cargo used the lockfile. Clippy reported unused bundled code. |

## Remaining checks

Run build 12 on physical hardware, especially the original failed sequence, before recording or submitting. Check small screens, accessibility text sizes, VoiceOver, split view, older supported OS versions and extended battery use. The automated runs did not cover every possible board, random seed, touch path, interaction timing or cross-product of settings. They do not establish full line coverage or a security audit of third-party dependencies.
