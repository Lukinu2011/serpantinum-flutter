#!/bin/sh
# Installs the APK on a phone and opens the app.
# $1: project, $2: APK, $3: "built" when the APK was just made
# Exit codes: 10 no phone, 11 USB debugging not allowed yet, 12 adb missing,
# 13 the app on the phone is signed with another key, 20 build needed
command -v adb >/dev/null || exit 12

# The phone refuses an update signed with another key. Android tools have kept their
# debug key in more than one place: try the other ones on a copy of the APK.
# Never touches an APK signed with a real key, and never uninstalls anything.
try_other_keys() {
    sdk=$(sed -n 's/^sdk\.dir=//p' android/local.properties 2>/dev/null)
    signer=$(ls -d "${sdk:-$ANDROID_HOME}"/build-tools/*/apksigner 2>/dev/null | sort -V | tail -n 1)
    [ -n "$signer" ] || return 1
    "$signer" verify --print-certs "$1" 2>/dev/null | grep -q 'CN=Android Debug' || return 1

    folder=$(mktemp -d) || return 1
    trap 'rm -rf -- "$folder"' EXIT
    for key in "$ANDROID_USER_HOME/debug.keystore" "$HOME/.android/debug.keystore" "${XDG_CONFIG_HOME:-$HOME/.config}/.android/debug.keystore"; do
        [ -f "$key" ] || continue
        "$signer" sign --ks "$key" --ks-pass pass:android --ks-key-alias androiddebugkey --out "$folder/app.apk" "$1" 2>/dev/null || continue
        echo "Trying the debug key of $key"
        adb -s "$id" install -r "$folder/app.apk" 2>&1 && return 0
    done
    return 1
}
devices=$(adb devices | tail -n +2)

# A real phone first, then an emulator.
ready=$(printf '%s\n' "$devices" | awk '$2 == "device" { print $1 }')
id=$(printf '%s\n' "$ready" | grep -v '^emulator-' | head -n 1)
[ -n "$id" ] || id=$(printf '%s\n' "$ready" | head -n 1)
if [ -z "$id" ]; then
    printf '%s\n' "$devices" | grep -q unauthorized && exit 11
    exit 10
fi

cd "$1" || exit 1
if [ "$3" != built ]; then
    [ -f "$2" ] || exit 20
    # Any file newer than the APK, without generated files and other platforms.
    changed=$(find . \( -name '.?*' -o -path ./build -o -path ./linux -o -path ./windows -o -path ./macos \
        -o -path ./ios -o -path ./web -o -path ./test -o -path ./android/build -o -path ./android/app/build \) -prune \
        -o -type f -newer "$2" ! -name '*.md' ! -name '*.txt' ! -name '*.log' ! -name '*.iml' \
        ! -name local.properties ! -name 'GeneratedPluginRegistrant*' -print -quit)
    [ -z "$changed" ] || exit 20
fi

echo "DEVICE $(adb -s "$id" shell getprop ro.product.model </dev/null | tr -d '\r')"
if ! result=$(adb -s "$id" install -r "$2" 2>&1); then
    printf '%s\n' "$result"
    case "$result" in
        *INSTALL_FAILED_UPDATE_INCOMPATIBLE*) try_other_keys "$2" || exit 13 ;;
        *) exit 1 ;;
    esac
fi

package=$(sed -nE "s/^[[:space:]]*applicationId[[:space:]=]+[\"']([A-Za-z0-9_.]+)[\"'].*/\1/p" \
    android/app/build.gradle android/app/build.gradle.kts 2>/dev/null | head -n 1)
[ -z "$package" ] || adb -s "$id" shell monkey -p "$package" -c android.intent.category.LAUNCHER 1 </dev/null >/dev/null 2>&1
exit 0
