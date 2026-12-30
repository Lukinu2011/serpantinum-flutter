#!/bin/sh
# Deletes the build folder of the projects given and Flutter's build cache, and nothing else.
# Skips anything that is not a Flutter project, and links.
for dir; do
    [ -f "$dir/pubspec.yaml" ] && [ -f "$dir/lib/main.dart" ] || continue
    [ -d "$dir/build" ] && [ ! -L "$dir/build" ] || continue
    # The cache goes too: with it, Flutter skips steps whose results were in build.
    rm -rf -- "$dir/build" "$dir/.dart_tool/flutter_build"
done
exit 0
