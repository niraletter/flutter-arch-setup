# Flutter for Android on Arch Linux

A command-line setup for Arch Linux and Omarchy. Build with Flutter and test on a physical Android phone using USB debugging. Android Studio and an emulator are optional and were not installed.

## What was set up

| Component | Version and location | Source |
| --- | --- | --- |
| Flutter SDK, including Dart | Flutter 3.50.1 stable, Dart 3.14.0, `~/.local/share/mise/installs/flutter/3.50.1/` | `mise` downloaded the official 1.5 GB Linux x64 archive and verified its SHA-256 against Flutter's release manifest. |
| Android SDK Command-line Tools | 22.0, `~/Android/Sdk/cmdline-tools/latest/` | Official Google archive `commandlinetools-linux-15859902_latest.zip`, verified against Google's published SHA-256. |
| Android SDK Platform-Tools | 37.0.3, `~/Android/Sdk/platform-tools/` | Installed with `sdkmanager`. This supplies `adb`. |
| Android SDK Platform | API 36 (Android 16), revision 2, `~/Android/Sdk/platforms/android-36/` | Installed with `sdkmanager`. This is the compile SDK used by the Flutter 3.50.1 starter template. |
| Android SDK Build-Tools | 36.0.0, `~/Android/Sdk/build-tools/36.0.0/` | Installed with `sdkmanager`. |
| OpenJDK and USB permissions | Arch `jdk17-openjdk`, `android-udev`, and `adbusers` membership | Already present and reused. |

We also reused the existing `mise`, Git, curl, unzip, xz, and zip. Fish now uses `ANDROID_HOME` and the SDK's own `adb` and `sdkmanager`; stale paths pointing to a Flutter `latest` install and an emulator were removed. The SDKs are user-owned and live outside application repositories.

There is no separate Dart, system Gradle, second copy of `adb`, emulator, Android system image, NDK, or Android SDK CMake install. Flutter includes Dart, and the Android project uses its Gradle wrapper. Let the build request the exact NDK or CMake version if the project needs one.

## Reproduce the setup

### 1. Check prerequisites and install Flutter

Start with an up-to-date Arch or Omarchy install. Check whether `jdk17-openjdk`, `android-udev`, `git`, `curl`, `unzip`, `xz`, and `zip` are already installed. Install any missing packages with your distribution's package manager. On Omarchy, use `omarchy pkg add`. Install [mise](https://mise.jdx.dev/installing-mise.html) if it isn't available.

```sh
mise use --global --pin flutter@3.50.1
mise exec -- flutter --version
```

This gives your account a default Flutter version. Inside an app repo, a project pin can override it.

### 2. Install Google's Android command-line tools

Review and accept the terms on Google's [Command line tools only](https://developer.android.com/studio#command-tools) download page before downloading. The following Bash block reproduces the Linux x64 setup using the exact archive installed on this machine. Use it for a fresh SDK; if `~/Android/Sdk/cmdline-tools/latest` already exists, reuse or update that installation separately.

```bash
(
  set -euo pipefail
  sdk="$HOME/Android/Sdk"
  if [ -e "$sdk/cmdline-tools/latest" ]; then
    printf 'Command-line tools already exist at %s\n' "$sdk/cmdline-tools/latest"
    exit 1
  fi

  staging=$(mktemp -d)
  archive=commandlinetools-linux-15859902_latest.zip
  cd "$staging"
  curl --fail --location --output "$archive" \
    "https://dl.google.com/android/repository/$archive"
  printf '%s  %s\n' \
    '4e4c464f145a7512b57d088ac6c278c03c9eea610886b35a5e0804e74eedf583' \
    "$archive" | sha256sum --check
  unzip -q "$archive"
  mkdir -p "$sdk/cmdline-tools"
  mv -T cmdline-tools "$sdk/cmdline-tools/latest"
  rm -- "$archive"
  cd "$HOME"
  rmdir -- "$staging"

  export JAVA_HOME=/usr/lib/jvm/java-17-openjdk
  "$sdk/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$sdk" --install \
    'platform-tools' 'platforms;android-36' 'build-tools;36.0.0'
)
```

Read and answer the package license prompts. `platform-tools` is an unversioned package name, so a later install can give you a newer `adb`. Google now recommends `android sdk` for package management, and the command-line bundle still contains the `sdkmanager` that Flutter 3.50.1 calls for license checks.

### 3. Configure your shell and check the toolchain

For Fish, add the following to `~/.config/fish/config.fish`. If mise is activated already, keep that setup; the shim line below is how mise tools were exposed on this machine.

```fish
set -gx JAVA_HOME /usr/lib/jvm/java-17-openjdk
set -gx ANDROID_HOME "$HOME/Android/Sdk"
fish_add_path --path "$ANDROID_HOME/cmdline-tools/latest/bin" "$ANDROID_HOME/platform-tools"
fish_add_path --path "$HOME/.local/share/mise/shims"
```

For Bash, use this instead in `~/.bashrc`:

```bash
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk
export ANDROID_HOME="$HOME/Android/Sdk"
export PATH="$HOME/.local/share/mise/shims:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
```

Open a fresh terminal:

```sh
flutter --version
adb version
flutter doctor -v
```

If the Android toolchain reports unaccepted licenses, run `flutter doctor --android-licenses` and review the prompts. A missing emulator or a warning for a platform you aren't targeting, such as Flutter web, doesn't block a USB Android build.

### 4. Connect a phone and build

1. Enable Developer options and **USB debugging** on the phone.
2. Connect it with a data-capable USB cable. Unlock the phone and approve the computer's debugging prompt.
3. Run `adb devices -l`. The phone should be listed with status `device`. If it's `unauthorized`, check the prompt on the phone. For a Linux USB permissions error, check that `android-udev` is installed and `id -nG` includes `adbusers`; if group membership is changed, log out and back in before reconnecting.
4. Run `flutter devices` to find the Android device ID. From the app repo, run:

   ```sh
   flutter run -d DEVICE_ID
   ```

   Replace `DEVICE_ID` with your phone's ID. Press `r` in the running Flutter terminal for hot reload.

To check the build without a phone, run `flutter build apk --debug` from the app repo. A successful build produces `build/app/outputs/flutter-apk/app-debug.apk`.

## Project layout and team onboarding

Use one Git repository per app under `~/Projects/`. Keep the Android SDK shared on the machine and pin Flutter separately in each repo. Start both apps on the same version if that makes sense, then upgrade each when its own CI passes.

```text
~/Projects/
  first-app/
  second-app/
~/Android/Sdk/
~/.local/share/mise/installs/flutter/
```

Put this in the app repo's `mise.toml`:

```toml
[tools]
flutter = "3.50.1"
```

Commit `mise.toml`, `pubspec.lock`, and `android/gradle/wrapper/gradle-wrapper.properties`. Keep machine paths such as `android/local.properties`, generated build files, and signing keys out of Git. New teammates run `mise install` from the app repo after installing the platform prerequisites. CI should use the same pin and run `flutter analyze`, `flutter test`, and an Android build.

## Verification on the original machine

- `flutter --version` confirmed Flutter **3.50.1 stable** with Dart **3.14.0**.
- `flutter doctor -v` found the Android SDK, API 36, Build-Tools 36.0.0, and OpenJDK 17. It reported that some Android SDK licenses were still unaccepted after the package install.
- `adb` started successfully and listed no connected Android phone.
- A temporary Android-only Flutter app was generated and Gradle reached `assembleDebug`. The build was stopped on request before completion. A completed APK and an on-phone run were not verified.

## References

- [Flutter SDK archive](https://docs.flutter.dev/install/archive)
- [Android SDK command-line tools](https://developer.android.com/studio#command-tools)
- [Android SDK manager](https://developer.android.com/tools/sdkmanager)
- [Android's guide to testing on a hardware device](https://developer.android.com/studio/run/device)
- [ArchWiki: Android Debug Bridge](https://wiki.archlinux.org/title/Android_Debug_Bridge)
- [mise project setup](https://mise.jdx.dev/walkthrough.html)
