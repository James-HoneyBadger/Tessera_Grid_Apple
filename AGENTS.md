# Repository instructions

## App Store release gate

Applies to every new TesseraGrid Lab release, including the next release after iOS 1.1 (Apple app ID 6846962721).

Before submitting any new version for review, update and save the English (U.S.) App Store Connect metadata:

- Version page → Support URL: https://honeybadgeruniverse.com/apps/tesseragrid-lab/support.html
- App Privacy → Privacy Policy URL: https://honeybadgeruniverse.com/apps/tesseragrid-lab/privacy.html

Use the same URLs for any additional localizations. Verify both public pages return HTTP 200 over valid HTTPS and that the privacy policy accurately describes the release. Reopen both App Store Connect settings and verify that the saved URLs match before submission. Do not reuse the older GitHub issue or raw privacy links for App Store metadata.

Version 1.1 is already distributed and Apple locks these fields until a new version exists. Its existing links remain operational. Do not create a version solely to edit the URLs; apply this requirement as part of the next normal release. Do not withdraw or resubmit an existing review without the owner's approval.

Keep the GitHub repository policy and public website policy consistent. Do not modify the publisher account or seller identity as part of this URL change.
