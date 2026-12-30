#!/bin/sh
# Prints the keyboard layout and variant of Hyprland, one per line.
for option in layout variant; do
    hyprctl getoption "input:kb_$option" -j
done | jq -r '.str // ""'
