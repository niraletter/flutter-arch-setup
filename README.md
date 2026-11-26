# Flutter for Android on Arch Linux

A command-line setup for Arch Linux and Omarchy. Build with Flutter and test on a physical Android phone using USB debugging. Android Studio and an emulator are optional and were not installed.

## Automated setup

On an up-to-date Arch Linux or Omarchy x86_64 machine with `sudo` configured, clone this repo and run the installer as your regular user from a terminal. Review [Google's Android SDK license terms](https://developer.android.com/studio#command-tools) first. The flag below authorizes the installer to accept them.

```sh
git clone https://github.com/niraletter/flutter-android-arch-setup.git
cd flutter-android-arch-setup
./setup.sh --accept-android-licenses
```

The installer downloads and verifies the SDKs, installs missing prerequisites, accepts the SDK licenses, and runs `flutter doctor -v`. It uses a single `sudo` invocation for system packages and `adbusers` membership, and skips `sudo` when both are already in place. The SDKs are installed as your user. Reruns reuse the Flutter and Android command-line SDK installations and check for any missing Android packages.

Run the installer from any shell. Open a fresh terminal afterward for Bash, Zsh, or Fish to pick up its configuration. For another POSIX-compatible shell, source `${XDG_CONFIG_HOME:-$HOME/.config}/flutter-android/env.sh` in your shell's startup file. From any shell, including those that cannot source POSIX syntax, you can run the tools through Bash using the generated environment file:

```sh
env BASH_ENV="$HOME/.config/flutter-android/env.sh" bash -c 'exec "$@"' flutter-android flutter doctor -v
```

Replace `flutter doctor -v` with `adb devices -l` or another command as needed. If you set `XDG_CONFIG_HOME`, use that location instead of `$HOME/.config` in the example.

If the installer added you to `adbusers`, log out and back in before connecting your phone. A Flutter web or desktop warning from `flutter doctor` doesn't block Android builds.

## What was set up

| Component | Version and location | Source |
| --- | --- | --- |
| Flutter SDK, including Dart | Flutter 3.50.1 stable, Dart 3.14.0, `~/.local/share/mise/installs/flutter/3.50.1/` | `mise` downloaded the official 1.5 GB Linux x64 archive and verified its SHA-256 against Flutter's release manifest. |
| Android SDK Command-line Tools | 22.0, `~/Android/Sdk/cmdline-tools/latest/` | Official Google archive `commandlinetools-linux-15859902_latest.zip`, verified against Google's published SHA-256. |
| Android SDK Platform-Tools | 37.0.3, `~/Android/Sdk/platform-tools/` | Installed with `sdkmanager`. This supplies `adb`. |
| Android SDK Platform | API 36 (Android 16), revision 2, `~/Android/Sdk/platforms/android-36/` | Installed with `sdkmanager`. This is the compile SDK used by the Flutter 3.50.1 starter template. |
| Android SDK Build-Tools | 36.0.0, `~/Android/Sdk/build-tools/36.0.0/` | Installed with `sdkmanager`. |
| OpenJDK and USB permissions | Arch `jdk17-openjdk`, `android-udev`, and `adbusers` membership | Already present and reused. |

The original setup reused the existing `mise`, Git, curl, unzip, xz, and zip. The installer uses `ANDROID_HOME` (default `~/Android/Sdk`) and puts the SDK's own `adb` and `sdkmanager` on `PATH`. Dart and Flutter are exposed through mise so each app can select its own Flutter version. The SDKs live outside application repositories.

There is no separate Dart, system Gradle, second copy of `adb`, emulator, Android system image, NDK, or Android SDK CMake install. Flutter includes Dart, and the Android project uses its Gradle wrapper. Let the build request the exact NDK or CMake version if the project needs one.

`platform-tools` is an unversioned package name, so a future install can give you a newer `adb`. Google now recommends `android sdk` for package management. The command-line bundle also contains the `sdkmanager` that Flutter 3.50.1 calls for license checks.

## Connect a phone and build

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
- The original manual setup left some SDK licenses unaccepted. After running the installer with `--accept-android-licenses`, `flutter doctor -v` passed the Android toolchain check and confirmed all Android SDK licenses were accepted.
- `adb` started successfully and listed no connected Android phone.
- A temporary Android-only Flutter app was generated and Gradle reached `assembleDebug`. The build was stopped on request before completion. A completed APK and an on-phone run were not verified.

## References

- [Flutter SDK archive](https://docs.flutter.dev/install/archive)
- [Android SDK command-line tools](https://developer.android.com/studio#command-tools)
- [Android SDK manager](https://developer.android.com/tools/sdkmanager)
- [Android's guide to testing on a hardware device](https://developer.android.com/studio/run/device)
- [ArchWiki: Android Debug Bridge](https://wiki.archlinux.org/title/Android_Debug_Bridge)
- [mise project setup](https://mise.jdx.dev/walkthrough.html)
