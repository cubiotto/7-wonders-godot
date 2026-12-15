#!/usr/bin/env bash
# Exports the "Windows Desktop" preset headless as one self-contained
# "7 Wonders.exe" (the game's files packed inside it) and zips it, ready to
# send to friends (ON8). Named for the game's version (tools/version.sh):
#
#   D:\Godot\Godot Projects\Builds\<version>\7 Wonders <version> (Windows).zip
#   D:\Godot\Godot Projects\Builds\<version>\Windows\7 Wonders.exe
#
#   bash tools/windows.sh
#
# The preset lives in 7-wonders/export_presets.cfg, which is git-ignored; it
# was added 2026-09-27. The exe carries no version text of its own yet:
# that needs the rcedit tool, which is not set up.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
. "$here/version.sh"
project="$here/../7-wonders"
godot="${GODOT:-D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe}"
out="$release_dir"
exe="$out/Windows/7 Wonders.exe"
zip="$out/7 Wonders $version (Windows).zip"

mkdir -p "$out/Windows"
rm -f "$exe" "$zip"
echo "exporting version $version to $exe"
"$godot" --headless --path "$project" --export-release "Windows Desktop" "$exe" > "$out/export-windows.log" 2>&1 || {
	grep -iE "error" "$out/export-windows.log" | grep -v viewport
	echo "export failed; the whole log is $out/export-windows.log"
	exit 1
}
[ -f "$exe" ] || { echo "no exe was written; see $out/export-windows.log"; exit 1; }
echo "zipping to $zip"
powershell.exe -NoProfile -Command "Compress-Archive -LiteralPath '$(cygpath -w "$exe")' -DestinationPath '$(cygpath -w "$zip")' -Force"
ls -la "$exe" "$zip"
