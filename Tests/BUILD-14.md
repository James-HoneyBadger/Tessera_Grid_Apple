# TesseraGrid Lab 1.2 (14) — App Store release candidate

Version 1.1 Build 13 is already live, so the next normal update is 1.2, Build 14. Preserve the existing shipping archive and version. Bundle ID com.jamestemple.tesseragrid; minimum iOS 17; iPhone and iPad.

## What's New

Explore custom cellular automata with the new Rule Explorer. Create rules using B/S or Generations notation, try glider collisions, and move backward through recent generations. Stop automatically when the pattern repeats or the population stabilizes. Import and copy patterns using RLE, and exchange reproducible rule codes. The original simulation and saved experiments remain separate.

## App Review notes

No account, network connection or special permissions are required. On the main simulation screen tap Rule Explorer. Choose Collision, select Repeat and tap Run. The simulation stops when it reaches a repeated pattern. Move the History slider back and tap Step, then close the explorer; the original simulation remains unchanged. Try Import to enter B3/S23 or paste RLE. Export uses explicit copy controls. Saved experiments remain local.

## Metadata to set and verify before submission

- Support URL: https://honeybadgeruniverse.com/apps/tesseragrid-lab/support.html
- Privacy Policy URL: https://honeybadgeruniverse.com/apps/tesseragrid-lab/privacy.html
- Both URLs returned valid HTTPS HTTP 200 on December 17, 2026.
- Review and update any additional localizations; reopen App Store Connect fields to verify saved URLs before submission.
- The feature adds no analytics, tracking, accounts, networking or cloud sync. Existing App Privacy disclosures should remain consistent; verify the public policy still accurately describes the app.

## Existing and updated evidence

The same Rule Explorer feature commit previously passed 98 Rust tests, iPhone and iPad simulator UI tests (including repeat, stable population and original-state preservation), and a device build on December 15. Reuse those results; no repeated endurance test is necessary.

The new Apple bridge Golly tests passed on December 17: 836,352 exact cell-state comparisons, zero discrepancies. See [validation details](../docs/golly-validation.md). Host-engine validation is distinct from physical mobile testing.

Xcode archive and App Store Connect IPA export succeeded on December 17. Strict deep codesign verification passed on the extracted IPA. The signature is Apple Distribution; get-task-allow is false. Verified 1.2 (14), com.jamestemple.tesseragrid, minimum iOS 17.0, iPhone/iPad device families.

IPA SHA-256: `cb23be63995c74791a1334d1976092b9f84d57acffe67b62b5ff0f035f57ca7c`.

The exact Build 14 IPA has not been installed on a physical iPhone/iPad. Prior feature UI tests are reused. App Store Connect upload, processing and review submission remain pending.
