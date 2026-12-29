"""Export the same signed, ARM64 Ruby Cocoon APK locally and in GitHub Actions."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from godot_toolchain import ROOT, default_godot, dist_dir, editor_binary, engine_version, template_path


def android_sdk():
    configured = os.getenv("ANDROID_HOME") or os.getenv("ANDROID_SDK_ROOT")
    if configured:
        return Path(configured).resolve()
    local = ROOT / "build/tools/android"
    if local.is_dir():
        return local
    return Path(os.environ.get("LOCALAPPDATA", Path.home())) / "Android/Sdk"


def signing_environment():
    env = os.environ.copy()
    # Local phone builds and the GitHub release use the same Godot debug key.
    if not env.get("GODOT_ANDROID_KEYSTORE_RELEASE_PATH"):
        if not env.get("APPDATA"):
            raise SystemExit("Set GODOT_ANDROID_KEYSTORE_RELEASE_PATH to the Android signing keystore.")
        env["GODOT_ANDROID_KEYSTORE_RELEASE_PATH"] = str(Path(env["APPDATA"]) / "Godot/keystores/debug.keystore")
    if not Path(env["GODOT_ANDROID_KEYSTORE_RELEASE_PATH"]).is_file():
        raise SystemExit("Signing keystore not found. Set GODOT_ANDROID_KEYSTORE_RELEASE_PATH.")
    env.setdefault("GODOT_ANDROID_KEYSTORE_RELEASE_USER", "androiddebugkey")
    env.setdefault("GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD", "android")
    return env


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--skip-import", action="store_true", help="Reuse assets already imported by CI.")
    args = parser.parse_args()
    target = dist_dir() / "android/RubyCocoon-android.apk"
    target.parent.mkdir(exist_ok=True)
    for entry in target.parent.iterdir():
        if entry != target or not entry.is_file():
            raise SystemExit(f"Move {entry} out of the Android build folder and try again.")

    source = editor_binary(default_godot())
    version = engine_version(source)
    if version.templates != "4.8.beta3":
        raise SystemExit(f"Expected Godot 4.8 beta 3, found {version.full}. Check GODOT.")
    template = template_path(source, "android_release.apk")
    sdk = android_sdk()
    signer = sdk / "build-tools/36.1.0/lib/apksigner.jar"
    if not signer.is_file() or not (sdk / "platforms/android-36/android.jar").is_file():
        raise SystemExit(f"Install Android SDK platform 36 and build-tools 36.1.0 in {sdk} or set ANDROID_HOME.")
    jdk = Path(os.environ.get("JAVA_HOME", ""))
    java = jdk / "bin" / ("java.exe" if os.name == "nt" else "java")
    if not java.is_file():
        raise SystemExit("Set JAVA_HOME to the JDK 17 installation directory.")
    env = signing_environment()

    # A saved SDK path can override ANDROID_HOME. Use an isolated editor so we
    # never rewrite personal settings, project presets or an existing keystore.
    print(f"Using Godot {version.full} and Android SDK {sdk}", flush=True)
    with tempfile.TemporaryDirectory(prefix="apk-", dir=ROOT / "build") as tmp:
        work = Path(tmp)
        editor = work / source.name
        shutil.copy2(source, editor)
        console = source.with_name(source.stem + "_console.exe")
        if os.name == "nt" and console.is_file():
            editor = work / console.name
            shutil.copy2(console, editor)
        (work / "_sc_").touch()
        data = work / "editor_data"
        templates = data / "export_templates" / version.templates
        templates.mkdir(parents=True)
        shutil.copy2(template, templates / template.name)
        (data / f"editor_settings-{version.minor}.tres").write_text(
            '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
            f'export/android/android_sdk_path = {json.dumps(sdk.as_posix())}\n'
            f'export/android/java_sdk_path = {json.dumps(jdk.as_posix())}\n', encoding="utf-8")
        godot = [editor, "--headless", "--path", ROOT]
        if not args.skip_import:
            print("Importing assets...", flush=True)
            subprocess.run([*godot, "--import"], check=True)
        apk = work / target.name
        print("Exporting and verifying the Android release...", flush=True)
        subprocess.run([*godot, "--export-release", "Android", apk], check=True, env=env)
        subprocess.run([java, "-jar", signer, "verify", "--verbose", apk], check=True)
        # Leave any previous good APK intact until the new signature has passed.
        apk.replace(target)
    print(f"Android build ready: {target}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"Android build failed: {error}") from error
