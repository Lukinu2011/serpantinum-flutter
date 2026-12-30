#!/bin/sh
# Opens the folder of the APKs in ski, else in the default file manager.
mkdir -p "$1" || exit 1
command -v ski >/dev/null && exec ski "$1"
exec xdg-open "$1"
