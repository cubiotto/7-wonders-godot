#!/usr/bin/env bash
# Mutation testing for this project (CLAUDE.md section 7.1).
#
#   bash tools/mutate.sh <list-file>
#
# Each line of the list is one mutation:
#
#   path/under/7-wonders|literal old text|literal new text
#
# Blank lines and lines starting with # are skipped. The old text is matched
# literally, not as a pattern, on the first line it appears on; "\n" and "\t"
# in the new text become a newline and a tab. For each mutation the file is
# changed, the whole suite runs, and the file is put back.
#
# Verdicts:
#   caught       the suite failed -- the tests noticed
#   SURVIVED     the suite passed -- a weak test, usually; fix the test
#   NO COMPILE   proves nothing about the tests; redo it as a wrong answer
#   NOT APPLIED  the old text was not found -- never read this as caught
#   NO RESULT    the judge printed no verdict (a crash or a hang) -- look
#
# Do not edit the files under test while it runs: each run changes one and
# restores it from a .orig copy. About a minute per mutation.

set -u
here="$(cd "$(dirname "$0")" && pwd)"
project="$here/../7-wonders"
godot="${GODOT:-D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe}"
list="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
# The suite by default; MUTATE_SCRIPT=<absolute path> runs another judge, such
# as the loopback probe (tools/net_probe.gd), which prints "PASS: 0 failed".
script="${MUTATE_SCRIPT:-res://Tests/run_tests.gd}"

cd "$project" || exit 1
while IFS='|' read -r file old new; do
	[ -z "$file" ] && continue
	case "$file" in \#*) continue ;; esac
	cp "$file" "$file.orig"
	# Through ENVIRON, not awk -v: -v reads backslashes as escapes.
	OLD="$old" NEW="$new" awk '
		BEGIN { old = ENVIRON["OLD"]; new = ENVIRON["NEW"]; gsub(/\\n/, "\n", new); gsub(/\\t/, "\t", new) }
		{ i = index($0, old); if (i && !done) { $0 = substr($0, 1, i - 1) new substr($0, i + length(old)); done = 1 } print }
	' "$file.orig" > "$file"
	if cmp -s "$file" "$file.orig"; then
		echo "NOT APPLIED  $file: $old"
		mv "$file.orig" "$file"
		continue
	fi
	result=$(timeout 600 "$godot" --headless --path . --script "$script" 2>&1 | grep -E "passed,|did not compile|^PASS:|^FAIL:" | tr '\n' ' ')
	mv "$file.orig" "$file"
	case "$result" in
		*"did not compile"*) verdict="NO COMPILE" ;;
		"") verdict="NO RESULT" ;;
		*" 0 failed"*) verdict="SURVIVED" ;;
		*) verdict="caught" ;;
	esac
	echo "$verdict  $file: $old  ->  $new  [$result]"
done < "$list"
left=$(find . -name '*.orig' | wc -l)
echo "done; $left .orig files left behind"
