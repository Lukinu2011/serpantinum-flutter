#!/bin/sh
# Creates a Flutter project for Android and Linux in a new folder, app_<name>_v1.
# Runs in its own process group, so that Flutter stops with it.
# $1: parent folder, $2: name, $3: organization
# Exit code: 21 the folder exists already
command -v flutter >/dev/null || exit 127
cd "$1" || exit 1
dir=$PWD/app_$2_v1
if [ -e "$dir" ] || [ -L "$dir" ]; then exit 21; fi
mkdir "$dir" || exit 1

# From here the folder is the one made just above: nothing of the user is in it.
stop() {
    trap '' TERM HUP INT
    kill -TERM -- -$$
    wait
    rm -rf -- "$dir"
    exit 1
}
trap stop TERM HUP INT

# Without the packages: Flutter gets them at the first run, and no network is needed here.
setpriv --pdeathsig TERM -- flutter create --no-pub --platforms=android,linux --project-name "$2" --org "$3" "$dir" &
wait $! && exit 0
rm -rf -- "$dir"
exit 1
