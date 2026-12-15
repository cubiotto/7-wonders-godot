#!/usr/bin/env bash
# Shared by the build scripts (2026-09-28): the game's version, read from
# the one place it is written (7-wonders/Scripts/Game/game_version.gd), and
# the folder a version's builds go to.
#
#   . "$(dirname "$0")/version.sh"     # sets $version, $version_code, $release_dir
#
# Builds go to D:\Godot\Godot Projects\Builds\<version>\ (the owner's folder,
# beside the repository, so nothing built is ever committed). $BUILDS moves
# it.

tools_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
version_file="$tools_dir/../7-wonders/Scripts/Game/game_version.gd"
version="$(sed -n 's/^const VERSION := "\([0-9]*\.[0-9]*\.[0-9]*\)"$/\1/p' "$version_file")"
if [ -z "$version" ]; then
	echo "no VERSION in $version_file" >&2
	exit 1
fi
IFS=. read -r major minor patch <<< "$version"
version_code=$((major * 10000 + minor * 100 + patch))
builds="${BUILDS:-$(cd "$tools_dir/../.." && pwd)/Builds}"
release_dir="$builds/$version"
