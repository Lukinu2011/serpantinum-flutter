#!/bin/sh
# Lists the Flutter projects placed directly inside each folder given.
# Prints one path per line, or "?folder" for a folder that does not exist.
# Prints "!flutter" first if Flutter is not installed.
command -v flutter >/dev/null || echo '!flutter'
for root; do
    [ -d "$root" ] || printf '?%s\n' "$root"
    for dir in "$root"/*/; do
        dir=${dir%/}
        [ -f "$dir/lib/main.dart" ] || continue
        grep -qsE '^[[:space:]]+sdk:[[:space:]]*flutter' "$dir/pubspec.yaml" || continue
        printf '%s\n' "$dir"
    done
done
exit 0
