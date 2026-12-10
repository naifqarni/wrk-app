# vaultdrive iOS: status (parked 2026-12-10)

Paused until a Mac is available; the GitHub-hosted macOS runners were too slow and,
on 2026-12-10, arm64 ones were not being acquired at all.

## Works (verified in CI against drive.ranlab.dev, arm64 runner)
- Build of ProtonDriveApps/ios-drive @ d8966b7 + ProtonCore 37.3.0 with vaultdrive host,
  branding and ranlab.dev links (`patch.py`), Release-Store, ad-hoc signed.
- Launch, sign up (throwaway `ci-ios-*` account), first screens, create folder,
  sign in on a fresh install with the folder visible.
- Server fixes this needed (vaultdrive PRs 82, 83, 90, all merged and deployed):
  user settings fields, root link `Hash`, share owner membership.

## Left
- Share via link, Upload a photo, Download/open: flows are written in `steps.txt`
  but never got a clean run (alpha network drops from Azure runners, then no runners).
- x86_64 (macos-26-intel) build: last fix `EXCLUDED_ARCHS=` was pushed but not verified.
  On a local Apple Silicon Mac, use the arm64 path (`runner=macos-26` equivalent).

## Running locally on a Mac
Follow `.github/workflows/vaultdrive-ios.yml` step by step: fetch, `patch.py`, xcodebuild,
`simctl install`, then `python3 vaultdrive-ios/run-steps.py` with Maestro installed.
