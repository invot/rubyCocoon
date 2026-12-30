# Builds and releases

[◀ Manual index](index.md)

## Local builds

Run these commands from the project root. Git ignores the entire `dist` folder. Each script creates its own output folder and keeps working files, test results and caches in `build`.

| Command | Finished files |
| --- | --- |
| `build_apk.bat` | `dist\android\RubyCocoon-android.apk` |
| `build_windows.bat` | `dist\windows\RubyCocoon.exe` and `dist\windows\RubyCocoon-windows.zip` |
| `python tools/make_web.py` | `dist/web/` |
| `python tools/make_web.py --demo` | `dist/web_demo/` |

The native build scripts stop if their output folders contain unrelated files. Keep personal files outside these folders. The [web packager](mobile-and-web.md#building-it) replaces the selected web folder on each build.

### Android APK

`build_apk.bat` builds a signed ARM64 release for `com.rubycocoon.x`, the same package as the GitHub download. It verifies the signature before replacing the previous APK. It does not connect to a phone.

- Use Python 3, Godot 4.8 beta 3 with the matching Android release template, and JDK 17 with `JAVA_HOME` set.
- Install Android SDK platform 36, platform-tools and build-tools 36.1.0. The script checks `ANDROID_HOME` or `ANDROID_SDK_ROOT`, then the project SDK in `build\tools\android`, then `%LOCALAPPDATA%\Android\Sdk`. It uses temporary editor settings.
- By default the script signs with `%APPDATA%\Godot\keystores\debug.keystore`. An Android update requires the same signing key as the installed app. To use a different key, set `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` in your environment.

### Windows

Run `build_windows.bat` in the project root. It finds Godot 4.8 beta 3 through `tools/godot_toolchain.py` (or the `GODOT` environment variable), imports the assets and exports the `Windows Desktop` preset. It needs the matching `4.8.beta3` export templates.

The Windows preset embeds the [Ruby Cocoon icon](../icon.png) at all six Windows sizes and sets the product name and file description to Ruby Cocoon. Keep resource modification enabled when editing the preset. Windows releases skip the engine banner and open directly to the title menu. The batch script checks the product name and description before packing the EXE.

## GitHub builds

A push to `main` or `master` with `[build]` in any of its commit messages runs one job on GitHub
(`.github/workflows/windows-build.yml`); other pushes are skipped. The job builds the full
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

