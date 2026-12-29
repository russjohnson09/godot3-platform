# Android emulator testing

Build the APK, boot an emulator, install, and screenshot - all from the
command line. Verified on Windows (Git Bash); Linux/macOS paths differ
only in the SDK location.

## Prerequisites

- Android SDK with `emulator`, `platform-tools` (adb), and at least one
  system image + AVD. The dev machine uses the SDK default
  `%LOCALAPPDATA%\Android\Sdk` with a `Medium_Phone_API_36.0` AVD
  (x86_64 image) - create AVDs in [Android
  Studio](https://developer.android.com/studio) or with
  `avdmanager`/`sdkmanager`.
- Godot's Android export settings configured once in the editor:
  `export/android/android_sdk_path` and `debug_keystore*` in
  `editor_settings-3.tres`. The preset signs the APK
  (`package/signed=true`) so a working debug keystore is required.
- `adb` on PATH. Note `godot` (editor) is used for the export, not
  `godot-3` FRT templates.

## Build

```
godot --no-window --path godot --export-debug "Android" \
    builds/android/godot3-platform.apk
```

The preset ships `armeabi-v7a` + `arm64-v8a` only - on an x86_64
emulator image the APK installs and runs anyway via the image's ARM
translation layer (verified on `android-36` `google_apis_playstore`).
If a future image lacks translation, enable `architectures/x86_64` in
`export_presets.cfg` for a local test build, then revert.

## Boot

```
"$ANDROID_SDK/emulator/emulator" -avd Medium_Phone_API_36.0 \
    -no-snapshot-save -gpu auto &
adb wait-for-device
# poll until: adb shell getprop sys.boot_completed -> 1
```

Boot takes ~1 min. `adb devices` shows `emulator-5554 device` when up.

## Install + launch

```
adb install -r builds/android/godot3-platform.apk
adb shell monkey -p com.example.godot3platform \
    -c android.intent.category.LAUNCHER 1
```

The package name is the preset's `package/unique_name`. First frames
are slow under translation - wait ~15s before screenshotting; a
black frame just means the app is still starting. Watch startup with
`adb logcat -d | grep Godot` (`OnGodotMainLoopStarted` = running).

## Screenshot + input

```
adb exec-out screencap -p > shot.png   # PNG on stdout, no pull needed
adb shell input tap <x> <y>            # raw touch, drives TouchScreenButton
adb shell input swipe <x1> <y1> <x2> <y2>
```

`exec-out` keeps the PNG binary-clean on Windows (`screencap -p` over
`adb shell` corrupts output). Screen is 2400x1080 landscape; the preset
forces `screen/orientation=0` (landscape) with `immersive_mode=true`.

## Kill

```
adb emu kill        # or close the emulator window
```
