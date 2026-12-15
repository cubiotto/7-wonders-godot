#!/usr/bin/env bash
# Build the game for Android, and install it on a connected device (ON7a).
#
#   bash tools/android.sh [device]
#
# Exports the "Android" preset headless as a debug APK named for the game's
# version -- D:\Godot\Godot Projects\Builds\<version>\7 Wonders <version>.apk
# (tools/version.sh) -- stamped with that version, so Android knows a newer
# build from an older one. Then installs it over adb on `device` (an adb
# serial, e.g. 192.168.100.254:33903) and starts it; with no device, on adb's
# only connected one; with none connected, it only builds.
#
# The tablet is reached by wireless debugging: on this PC the Samsung tablet's
# USB debugging interface loads Windows' generic driver, which adb cannot use.
# Pair once (Developer options > Wireless debugging > Pair device with
# pairing code), then `adb connect <ip:port>` each session; the ports change
# whenever wireless debugging is turned off and on. `adb mdns services` lists
# both ports while the pairing box is open.
#
# Nothing is built inside the Godot project: anything under res:// is packed
# into the game.

set -eu
here="$(cd "$(dirname "$0")" && pwd)"
. "$here/version.sh"
project="$here/../7-wonders"
godot="${GODOT:-D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe}"
adb="${ADB:-$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe}"
out="$release_dir"
apk="$out/7 Wonders $version.apk"
package="com.sevenwonders.game"
device=()
[ $# -ge 1 ] && device=(-s "$1")

# The version Android reads is the preset's, in the git-ignored
# export_presets.cfg; it is written from game_version.gd before each build.
sed -i "s/^version\/code=.*/version\/code=$version_code/; s/^version\/name=.*/version\/name=\"$version\"/" \
	"$project/export_presets.cfg"

mkdir -p "$out"
echo "exporting version $version to $apk"
"$godot" --headless --path "$project" --export-debug "Android" "$apk" > "$out/export-android.log" 2>&1 || {
	grep -iE "error" "$out/export-android.log" | grep -v viewport
	echo "export failed; the whole log is $out/export-android.log"
	exit 1
}
rm -f "$apk.idsig"
# The export restarts adb's server, which forgets a wireless device; an
# ip:port serial is connected again first (found 2026-09-26).
if [[ $# -ge 1 && "$1" == *:* ]]; then
	"$adb" connect "$1" > /dev/null || true
fi
if [ $# -eq 0 ] && ! "$adb" devices | grep -q "device$"; then
	echo "built; no device connected, so nothing was installed"
	exit 0
fi
echo "installing"
"$adb" "${device[@]}" install -r "$apk" | tail -1
"$adb" "${device[@]}" shell monkey -p "$package" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
echo "started; the game's log: \"$adb\" ${device[*]} logcat -s godot:*"
