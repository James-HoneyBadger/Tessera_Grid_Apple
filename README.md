# TesseraGrid Lab for Apple Platforms

<!-- hbu-portfolio-badges -->
[![Apple build](https://github.com/James-HoneyBadger/Tessera_Grid_Apple/actions/workflows/apple-build.yml/badge.svg?branch=main)](https://github.com/James-HoneyBadger/Tessera_Grid_Apple/actions/workflows/apple-build.yml) [![License](https://img.shields.io/github/license/James-HoneyBadger/Tessera_Grid_Apple)](https://github.com/James-HoneyBadger/Tessera_Grid_Apple/blob/main/LICENSE)
<!-- /hbu-portfolio-badges -->

[![Download on the App Store](docs/assets/app-store.svg)](https://apps.apple.com/us/app/tesseragrid-lab/id6846962721)

TesseraGrid Lab is a cellular automata simulator for **iPhone and iPad**. Start with a glider, draw your own pattern, or change the rules and watch the grid evolve one generation at a time.

[Tessera_Grid_Apple](https://github.com/James-HoneyBadger/Tessera_Grid_Apple) is James Temple’s personal Apple project. It pairs a SwiftUI interface with the MIT-licensed Rust engine from [Honey Badger Universe LLC’s TesseraGrid](https://github.com/HoneyBadgerUniverseLLC/TesseraGrid).

## Platform support

The current Xcode project targets iPhone running iOS 17 or later and iPad running iPadOS 17 or later. It has no separate native macOS or visionOS target.

## Getting the app

[Get TesseraGrid Lab on the App Store](https://apps.apple.com/us/app/tesseragrid-lab/id6846962721) or build it from source for free. There are no subscriptions or paid feature locks.

## Features

- Explore eleven models including Conway’s Game of Life, High Life, Hexagonal Life, Elementary 1D, Immigration, Rainbow, Langton’s Ant, Wireworld, Brian’s Brain, Generations and Custom Rules.
- Load a built-in pattern, edit cells by touch and choose colors for models with multiple cell states.
- Run, pause, adjust the speed or advance one generation at a time.
- Change the elementary rule number or define custom birth and survival rules.
- In version 1.1, save one experiment per model on your device. Scroll below Speed to save or restore. Restore pauses the board at the saved generation. Apply custom rules before saving.

Simulations run offline. The app has no ads, analytics, telemetry, accounts or tracking. See the [privacy policy](PRIVACY.md).

## Build for iPhone and iPad

Install Xcode and Rust on an Apple silicon Mac, then run these commands from the repository root.

```sh
rustup target add aarch64-apple-ios aarch64-apple-ios-sim
(cd engine && cargo test --locked)
(cd engine && cargo build --locked --release --target aarch64-apple-ios)
(cd engine && cargo build --locked --release --target aarch64-apple-ios-sim)
open TesseraGrid.xcodeproj
```

In Xcode, choose an iPhone or iPad simulator and click Run. For a physical device, select your own development team under Signing & Capabilities. Free personal-team signing may require periodic renewal. This repository includes no signing keys or provisioning profiles.

## License

TesseraGrid Lab is available under the [MIT license](LICENSE). See [UPSTREAM.md](UPSTREAM.md) for the Rust engine’s origin and attribution.

[App support](https://honeybadgeruniverse.com/apps/tesseragrid-lab/support.html) · [Privacy policy](https://honeybadgeruniverse.com/apps/tesseragrid-lab/privacy.html)

Maintained by James Temple as a personal project; existing copyright and third-party license notices remain in effect.
