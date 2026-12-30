#!/bin/sh
# Runs a project inside the plugin's own Wayland socket.
# $1: project, $2: socket
cd "$1" || exit 1
command -v flutter >/dev/null || exit 127

# CMake refuses a cache made before the project was moved or renamed.
cache=build/linux/x64/debug
if [ -f "$cache/CMakeCache.txt" ] && ! grep -qxF "CMAKE_HOME_DIRECTORY:INTERNAL=$PWD/linux" "$cache/CMakeCache.txt"; then
    rm -rf "$cache"
fi

# Without this folder CMake fails, and Flutter only makes it again without its cache.
[ -d build/native_assets/linux ] || rm -rf .dart_tool/flutter_build

unset DISPLAY
export WAYLAND_DISPLAY="$2" GDK_BACKEND=wayland
# The embedded compositor does not receive GPU buffers.
export LIBGL_ALWAYS_SOFTWARE=1
exec flutter run -d linux
