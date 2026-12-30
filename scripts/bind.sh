#!/bin/sh
# Adds the shortcut to the running Hyprland. No configuration file is changed.
# $1: Lua that removes the old shortcut, $2: Lua that adds the new one, or empty
# Exit codes: 3 already used, 4 not a valid shortcut
hyprctl eval "$1" >/dev/null || exit 0
[ -n "$2" ] || exit 0
hyprctl eval "$2" >/dev/null || exit 4

same=$(hyprctl binds -j | jq '(map(select(.description == "Flutter (lukinu.flutter)"))[0]) as $own
    | map(select(.modmask == $own.modmask and .submap == $own.submap and (.key | ascii_downcase) == ($own.key | ascii_downcase)))
    | length')
if [ "${same:-1}" -gt 1 ]; then
    hyprctl eval "$1" >/dev/null
    exit 3
fi
exit 0
