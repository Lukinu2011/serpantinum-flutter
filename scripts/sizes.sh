#!/bin/sh
# Prints the size in KiB and the path of each project that has a build folder.
for dir; do
    [ -d "$dir/build" ] && printf '%s\t%s\n' "$(du -sk "$dir/build" | cut -f1)" "$dir"
done
exit 0
