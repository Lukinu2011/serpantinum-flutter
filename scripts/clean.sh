#!/bin/sh
# Deletes the build folder of the projects given, and nothing else.
# Skips anything that is not a Flutter project, and links.
for dir; do
    [ -f "$dir/pubspec.yaml" ] && [ -f "$dir/lib/main.dart" ] || continue
    [ -d "$dir/build" ] && [ ! -L "$dir/build" ] || continue
    rm -rf -- "$dir/build"
done
exit 0
