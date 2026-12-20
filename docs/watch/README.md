# TesseraGrid Lab — Apple Watch
Development candidate for the release after iOS 1.2. A genuinely small native watchOS 10+ app, not a phone UI or a streamed simulation.

![Native Watch simulator](tessera-watch.png)

- 24 × 16 toroidal grid; Conway's Game of Life and HighLife.
- 1–8 generations/second, adjusted with Digital Crown or plus/minus buttons.
- Run/pause, single step, current generation and live population.
- Tap cells on the paused board. Open the options for glider, blinker, block, pulsar, random and clear presets or switch rules.
- Starts paused, stops running when inactive, no background execution. Offline, no data collection or third-party services. No saved experiments on Watch; the full Lab on the phone retains its existing functionality.

A small Swift-native binary automaton is included directly in the watch app, rather than attempting to link the full Rust engine. This supports arm64 and arm64_32 watch hardware. The 48 × 48 Golly oracle fixtures from the main engine are also exercised by the Watch engine, which supports arbitrary test dimensions.

## Verification
From the project root, run:
```sh
Tests/watch.sh
xcodebuild -project TesseraGrid.xcodeproj -scheme TesseraWatch -configuration Debug -destination 'generic/platform=watchOS Simulator' CODE_SIGNING_ALLOWED=NO build
```
The reference checks matched all 73 frames in five cases: Life block, blinker, wrapped glider, collision and HighLife soup. Additional local tests cover pulsar periodicity, clear and editing. A Series 46 mm simulator launched successfully and captured the screenshot above; hardware interaction and Crown testing remain outstanding.

The Watch target has bundle ID com.jamestemple.tesseragrid.watchkitapp and is embedded in the iPhone/iPad project. It can run independently. The candidate version is 1.3 (15), isolated from release/ios-1.2. A generic iOS signed archive with the embedded watch app built successfully.

## Submission preparation
- Use the existing TesseraGrid Lab App Store record (ID 6846962721).
- What's New: "TesseraGrid Lab now runs on Apple Watch. Explore Conway's Game of Life and HighLife in a pocket-sized grid, with Digital Crown speed control, pattern presets, and direct cell editing."
- Review notes: Start the Watch app, tap Run or Step; scroll for speed fallback buttons. Tap cells while paused, open options to choose rule or pattern. No account, network, health data, or permissions. This edition has a separate, simplified engine verified against Golly fixtures.
- Support URL: https://honeybadgeruniverse.com/apps/tesseragrid-lab/support.html
- Privacy URL: https://honeybadgeruniverse.com/apps/tesseragrid-lab/privacy.html
- Both endpoints returned HTTP 200 on 2026-12-17. Before upload/submission, update public support and privacy descriptions to include Watch; verify saved URLs in App Store Connect per AGENTS.md. Do not alter or withdraw the iOS 1.2 review.
- No physical Watch test or App Store upload/submission yet.
