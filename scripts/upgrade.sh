#!/bin/sh
# Updates Flutter with its own command.
# $1: "check" only looks for a new version, and prints "VERSION <number>" if there is one
# Exit code: 30 files of Flutter were changed, nothing is updated
command -v flutter >/dev/null || exit 127
# Inside a project, flutter upgrade would change its packages too.
cd / || exit 1

if [ "$1" = check ]; then
    found=$(flutter --no-color upgrade --verify-only) || exit 1
    printf '%s\n' "$found" | sed -n 's/^The latest version: \([^ ]*\).*/VERSION \1/p'
    exit 0
fi

# Flutter refuses to update when one of its files has changed. It writes its pubspec.lock files
# itself, so these are put back. Any other change is the user's: it is kept, and nothing is done.
sdk=$(dirname "$(dirname "$(readlink -f "$(command -v flutter)")")")
if [ -e "$sdk/.git" ] && [ -f "$sdk/packages/flutter_tools/pubspec.yaml" ]; then
    changes=$(git -C "$sdk" status --porcelain) || exit 1
    others=$(printf '%s\n' "$changes" | grep -vE '^( M (.*/)?pubspec\.lock)?$')
    if [ -n "$others" ]; then
        printf '%s\n' "$others"
        exit 30
    fi
    [ -z "$changes" ] || git -C "$sdk" checkout -q -- ':(glob)**/pubspec.lock' || exit 1
fi

# In its own session and with its messages in a file, the update goes on if the shell stops:
# half an update could leave Flutter broken.
log=$(mktemp) || exit 1
trap 'rm -f "$log"' EXIT
setsid flutter --no-color upgrade >"$log" 2>&1 &
job=$!
tail -n +1 -f --pid=$job "$log"
wait $job
