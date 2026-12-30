#!/bin/sh
# Lets the user choose folders, with ski if it is installed, else with zenity.
# $1: title, $2: text of the button. Prints file:// addresses or paths.
if command -v ski >/dev/null; then
    ski --chooser --mode folder --multiple --title "$1" --accept "$2" --folder "$HOME"
    # 0 or 1 after a choice or a cancel, more after a crash.
    [ $? -le 1 ] && exit 0
fi
command -v zenity >/dev/null || exit 127
GDK_DEBUG=no-portals zenity --file-selection --directory --multiple --separator='
' --title="$1" --filename="$HOME/"
exit 0
