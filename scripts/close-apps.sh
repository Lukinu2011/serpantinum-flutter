#!/bin/sh
# Closes the apps started by this plugin. They are recognized by the plugin's
# socket in their environment and by their place in a Flutter build folder.
# $1: only this socket, or empty for all of them
# $2: "wait" to look again for an app that was still starting
find_apps() {
    grep -lsz "^WAYLAND_DISPLAY=${1:-serp-flutter-}" /proc/[0-9]*/environ 2>/dev/null | cut -d/ -f3 | while read -r pid; do
        case "$(readlink "/proc/$pid/exe")" in
            */build/linux/*/bundle/*) echo "$pid" ;;
        esac
    done
}

close_apps() {
    pids=$(find_apps "$1")
    [ -n "$pids" ] || return 0
    kill $pids 2>/dev/null
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        sleep 0.2
        pids=$(find_apps "$1")
        [ -n "$pids" ] || return 0
    done
    kill -9 $pids 2>/dev/null
}

close_apps "$1"
if [ "$2" = wait ]; then
    sleep 1
    close_apps "$1"
    sleep 3
    close_apps "$1"
fi
exit 0
