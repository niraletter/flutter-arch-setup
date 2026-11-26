#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./setup.sh --accept-android-licenses

Installs Flutter and the Android command-line SDK on Arch Linux or Omarchy
(x86_64). Run as your regular user from a terminal. The script calls sudo
once if system packages or USB group membership need changes.

By passing --accept-android-licenses, you authorize acceptance of Google's
Android SDK licenses: https://developer.android.com/studio#command-tools
EOF
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
esac
if [[ $# != 1 || $1 != --accept-android-licenses ]]; then
  usage >&2
  exit 2
fi
if (( EUID == 0 )) || [[ $(uname -m) != x86_64 ]] || ! command -v pacman >/dev/null; then
  printf 'Run this as a regular user on an x86_64 Arch Linux or Omarchy system.\n' >&2
  exit 1
fi

flutter_version=3.50.1
android_platform=android-36
build_tools_version=36.0.0
command_line_archive=commandlinetools-linux-15859902_latest.zip
command_line_sha256=4e4c464f145a7512b57d088ac6c278c03c9eea610886b35a5e0804e74eedf583

export ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}"
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk
unset ANDROID_SDK_ROOT
if [[ $ANDROID_HOME != /* ]]; then
  printf 'ANDROID_HOME must be an absolute path: %s\n' "$ANDROID_HOME" >&2
  exit 1
fi
mise_shims="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/shims"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
env_dir="$config_home/flutter-android"

mkdir -p -- "$ANDROID_HOME"
exec 9>"$ANDROID_HOME/.flutter-android-setup.lock"
flock 9

account=$(id -un)
system_packages=()
for package in jdk17-openjdk android-udev git curl unzip xz zip; do
  if ! pacman -Q -- "$package" >/dev/null 2>&1; then
    system_packages+=("$package")
  fi
done
if ! command -v mise >/dev/null; then
  system_packages+=(mise)
fi

if (( ${#system_packages[@]} )) || [[ " $(id -nG "$account") " != *" adbusers "* ]]; then
  printf 'Installing system prerequisites and configuring USB permissions.\n'
  sudo -- /usr/bin/bash -c '
    set -euo pipefail
    account=$1
    shift
    if (( $# )); then
      if [[ -x /usr/bin/omarchy-pkg-add ]]; then
        /usr/bin/omarchy-pkg-add "$@"
      else
        /usr/bin/pacman -S --needed --noconfirm -- "$@"
      fi
    fi
    if [[ " $(/usr/bin/id -nG "$account") " != *" adbusers "* ]]; then
      /usr/bin/usermod -aG adbusers -- "$account"
    fi
  ' flutter-android-system "$account" "${system_packages[@]}"
fi

printf 'Installing Flutter %s stable via mise.\n' "$flutter_version"
mise --cd "$HOME" --yes use --global --pin "flutter@$flutter_version"

sdkmanager="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
staging=$(mktemp -d "$ANDROID_HOME/.setup.XXXXXX")
trap 'rm -rf -- "$staging"; flock -u 9' EXIT
if [[ ! -x $sdkmanager ]]; then
  printf 'Downloading Android SDK command-line tools.\n'
  curl --fail --location --retry 2 --silent --show-error --output "$staging/$command_line_archive" \
    "https://dl.google.com/android/repository/$command_line_archive"
  printf '%s  %s\n' "$command_line_sha256" "$staging/$command_line_archive" | sha256sum --check
  unzip -q "$staging/$command_line_archive" -d "$staging"
  mkdir -p -- "$ANDROID_HOME/cmdline-tools"
  mv -T -- "$staging/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
  rm -- "$staging/$command_line_archive"
fi

run_sdkmanager() (
  # The SDK manager closes stdin when done. Its exit status, rather than the
  # resulting SIGPIPE from yes, determines whether the command succeeded.
  set +o pipefail
  if ! yes | "$sdkmanager" --sdk_root="$ANDROID_HOME" "$@" >"$staging/sdkmanager.log" 2>&1; then
    cat "$staging/sdkmanager.log" >&2
    exit 1
  fi
)

printf 'Accepting Android SDK licenses and installing SDK packages.\n'
run_sdkmanager --licenses
run_sdkmanager --install 'platform-tools' "platforms;$android_platform" "build-tools;$build_tools_version"
"$ANDROID_HOME/platform-tools/adb" version
test -f "$ANDROID_HOME/platforms/$android_platform/android.jar"
test -x "$ANDROID_HOME/build-tools/$build_tools_version/aapt2"

printf 'Configuring shell environments.\n'
mkdir -p -- "$env_dir" "$config_home/fish/conf.d" "${ZDOTDIR:-$HOME}" "$HOME/Projects"
{
  printf '# Managed by flutter-android-arch-setup.\n'
  printf "export ANDROID_HOME='%s'\n" "${ANDROID_HOME//\'/\'\\\'\'}"
  printf "export JAVA_HOME='%s'\n" "$JAVA_HOME"
  printf "_flutter_mise_shims='%s'\n" "${mise_shims//\'/\'\\\'\'}"
  cat <<'EOF'
for _flutter_bin in "$ANDROID_HOME/cmdline-tools/latest/bin" "$ANDROID_HOME/platform-tools" "$_flutter_mise_shims"; do
  case ":$PATH:" in
    *":$_flutter_bin:"*) ;;
    *) export PATH="$_flutter_bin:$PATH" ;;
  esac
done
unset _flutter_bin _flutter_mise_shims
EOF
} > "$env_dir/env.sh"

shell_hook='[ ! -r "${XDG_CONFIG_HOME:-$HOME/.config}/flutter-android/env.sh" ] || . "${XDG_CONFIG_HOME:-$HOME/.config}/flutter-android/env.sh"'
for rc_file in "$HOME/.bashrc" "${ZDOTDIR:-$HOME}/.zshenv"; do
  if ! grep -Fxq -- "$shell_hook" "$rc_file" 2>/dev/null; then
    printf '\n# Flutter and Android SDK\n%s\n' "$shell_hook" >> "$rc_file"
  fi
done

fish_sdk=${ANDROID_HOME//\\/\\\\}
fish_shims=${mise_shims//\\/\\\\}
{
  printf '# Managed by flutter-android-arch-setup.\n'
  printf "set -gx ANDROID_HOME '%s'\n" "${fish_sdk//\'/\\\'}"
  printf "set -gx JAVA_HOME '%s'\n" "$JAVA_HOME"
  printf "fish_add_path --path '%s' \"\$ANDROID_HOME/platform-tools\" \"\$ANDROID_HOME/cmdline-tools/latest/bin\"\n" "${fish_shims//\'/\\\'}"
} > "$config_home/fish/conf.d/flutter-android.fish"

mise --cd "$HOME" exec -- flutter --no-color doctor -v | tee "$staging/doctor.log"
if ! grep -qF '[✓] Android toolchain' "$staging/doctor.log"; then
  printf '\nFlutter doctor did not validate the Android toolchain. See the output above.\n' >&2
  exit 1
fi
if [[ " $(id -nG) " != *" adbusers "* ]]; then
  printf '\nLog out and back in to activate adbusers membership, then reconnect the phone.\n'
fi
printf '\nOpen a new shell to use Flutter and adb. SDK: %s\n' "$ANDROID_HOME"
