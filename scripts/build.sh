#!/bin/sh
# Builds the release APK and copies it to a folder next to the project.
# Runs in its own process group, so that Gradle stops with it.
# $1: project, $2: folder of the APKs, $3: name of the APK
trap 'trap - TERM; kill -TERM -- -$$' TERM HUP INT
cd "$1" || exit 1
command -v flutter >/dev/null || exit 127

setpriv --pdeathsig TERM -- flutter build apk --release &
wait $! || exit 1

# Copied under another name first: the old APK stays whole if this fails.
mkdir -p "$2" && cp build/app/outputs/flutter-apk/app-release.apk "$2/.$3.tmp" && mv -f "$2/.$3.tmp" "$2/$3"
