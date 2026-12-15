# TesseraGrid Lab 1.1 (13)

## What's New

Save one experiment for each of the 11 models and pick up where you left off, even after closing the app. Restore brings back the board, generation, rules and speed. The simulation stays paused until you tap Step or Run.

## App Review notes

No sign-in, network connection or special permissions are needed. On iPhone or iPad, tap Step, then scroll below Speed and tap Save. Tap Clear, then Restore. The original board and generation return. Step again to continue. Close and reopen the app to check persistence. Select the same model before restoring. Tap Save a second time to see the replacement confirmation. For Custom Rules, tap Apply before saving a changed rule.

## Local verification

Based on a76fca8 from the personal iOS project. Bundle com.jamestemple.tesseragrid, iOS 17 or later. Build with Xcode 27.2 and the locked Rust dependencies. No dependency changes.

- Tests/check.sh completed three forward and three reverse passes. Each ran the Swift bridge checks and 91 Rust tests. The Swift checks use temporary storage, compare 50 steps after restore in every model and reject damaged JSON without changing the board. The Rust test compares 80 steps per model and checks truncated input.
- Release archive and extracted App Store Connect IPA passed strict, deep code signature verification. The IPA has an Apple Distribution signature and debugging disabled. Use the system PATH for xcodebuild export to avoid mixing Apple and Homebrew rsync.
- iPhone 17 and iPad Pro 13-inch (M5), iOS 27.2 simulators, each passed all three UI tests including relaunch, interruptions and model switching.
- Cargo audit completed with 22 locked dependencies and 1,651 advisories. No vulnerabilities reported.
- IPA SHA-256 e2f1611bd3d47f9d389c3e6861dd559332fb56c035ff158cd8245254fa8c231c

Physical device testing, upload, Apple processing and App Review remain separate steps.
