# TesseraGrid Lab for iOS

A native SwiftUI cellular automata application by James Temple, using the MIT-licensed Rust engine from the separate [Honey Badger Universe LLC TesseraGrid project](https://github.com/HoneyBadgerUniverseLLC/TesseraGrid).

## Features

- Eleven models: Conway's Game of Life, High Life, Hexagonal Life, Elementary 1D, Immigration, Rainbow, Langton's Ant, Wireworld, Brian's Brain, Generations, and Custom Rules.
- Default glider, model-specific patterns, touch editing, multiple cell colors, speed control and run/pause/step.
- Editable elementary rule and custom B/S rule.
- Save one experiment per model on this device. Scroll below Speed to save or restore. Restore pauses the board at the saved generation. Apply custom rules before saving.
- Local simulation; no app telemetry, analytics, advertisements, accounts or tracking. No internet connection required.

## Build

Requires Xcode, Rust and iOS 17 or later. From the repository root:

```sh
rustup target add aarch64-apple-ios aarch64-apple-ios-sim
(cd engine && cargo test --locked)
(cd engine && cargo build --locked --release --target aarch64-apple-ios)
(cd engine && cargo build --locked --release --target aarch64-apple-ios-sim)
open TesseraGrid.xcodeproj
```

Select your own Apple development team for physical device builds. No signing keys or profiles are included.

## License and ownership

MIT license; see LICENSE and UPSTREAM.md. The iOS edition is a personal project maintained by James Temple, distinct from the LLC's upstream repository. See [Privacy](PRIVACY.md).

## Distribution

Build the full application for free using the instructions above, or purchase the planned $4.99 US App Store edition once approved by Apple. Both editions have the same functionality and privacy; no subscriptions or paid feature locks. Free personal-team signing may require periodic renewal. App Store availability and price are not yet confirmed.
