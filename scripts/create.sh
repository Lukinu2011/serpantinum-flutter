#!/bin/sh
# Makes the next version of an app in a new folder, app_<name>_v<number>:
# an empty Flutter project for Android and Linux, or a copy of a project.
# Runs in its own process group, so that Flutter stops with it.
# $1: location, $2: folder made there for the versions, or empty, $3: name, $4: lowest number
# $5: "new" and $6: organization, or $5: "copy" and $6: project
# Prints "FOLDER <path>". Exit code: 22 the location does not exist
[ "$5" = copy ] || command -v flutter >/dev/null || exit 127
[ "$5" != copy ] || [ -f "$6/pubspec.yaml" ] || exit 1
cd "$1" 2>/dev/null || exit 22
base=${PWD%/}
made=
if [ -n "$2" ]; then
    if [ ! -d "$base/$2" ]; then
        mkdir "$base/$2" || exit 1
        made=$base/$2
    fi
    base=$base/$2
fi

# One more than the highest number in the folder.
number=$4
for old in "$base/app_$3_"*; do
    version=${old#"$base/app_$3_"}
    version=${version#[vV]}
    version=${version%%.*}
    case $version in '' | *[!0-9]*) continue ;; esac
    version=$(printf '%s' "$version" | sed 's/^0*//')
    [ "${version:-0}" -lt "$number" ] || number=$((${version:-0} + 1))
done
dir=$base/app_$3_v$number
# From here the folder is the one made just below: nothing of the user is in it.
if ! mkdir "$dir"; then
    [ -z "$made" ] || rmdir "$made"
    exit 1
fi
echo "FOLDER $dir"

undo() {
    rm -rf -- "$dir"
    [ -z "$made" ] || rmdir "$made"
    exit 1
}
stop() {
    trap '' TERM HUP INT
    kill -TERM -- -$$
    wait
    undo
}
trap stop TERM HUP INT

# Everything but the build files, which Flutter makes again and which can be very large.
copy() {
    for item in "$1"/* "$1"/.[!.]* "$1"/..?*; do
        [ -e "$item" ] || [ -L "$item" ] || continue
        case ${item##*/} in build | .dart_tool) continue ;; esac
        cp -a --reflink=auto -- "$item" "$dir/" || return 1
    done
}

if [ "$5" = copy ]; then
    copy "$6" &
else
    # Without the packages: Flutter gets them at the first run, and no network is needed here.
    setpriv --pdeathsig TERM -- flutter create --no-pub --platforms=android,linux --project-name "$3" --org "$6" "$dir" &
fi
wait $! || undo
