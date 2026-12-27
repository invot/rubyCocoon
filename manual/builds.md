# Builds and releases

[◀ Manual index](index.md)

## Local Windows build

Run `build_windows.bat` in the project root. It finds Godot 4.8 beta 3 through `tools/godot_toolchain.py` (or the `GODOT` environment variable), imports the assets, exports the `Windows Desktop` preset and packs `build\windows\RubyCocoon-windows.zip`. It needs the matching `4.8.beta3` export templates. The game is written to `build\windows\RubyCocoon.exe`.

## GitHub builds

Every push to `main` or `master` runs one job on GitHub (`.github/workflows/windows-build.yml`): it builds the full
game for Web, Windows and Android, then the separate public Web demo, reusing the same import and quick checks.
Godot exports headless on Linux after the quick checks and publishes the full native downloads as "Latest build".
Successful runs on `main` also publish the full Web game to production Pages, and the demo steps that follow update
the demo alias. A build can also be started by hand from the Actions tab, as before.

- `RubyCocoon-windows.zip`: one portable `RubyCocoon.exe` (unzip and run; it isn't signed, so the first time Windows
  SmartScreen asks: More info, Run anyway).
- `RubyCocoon-android.apk`: the phone app "Ruby Cocoon" (`com.rubycocoon.x`, beside the original Ruby Cocoon app). It's
  signed with the `ANDROID_KEYSTORE_BASE64` repository secret (Godot's debug keystore from the computer that builds the
  phone copies, base64-encoded), so a download installs over a copy built there. Without the secret the Android build is
  skipped with a warning; Windows and Web still build.

