#!/usr/bin/env bash
# Forces crashes in the exported launcher and counts crash files and crash windows. Only a yes may leave a
# file: none before an answer, after a no, or for a restricted account. Usage: check_crash_linux.sh
# <launcher>. crash_reporter must be beside it. Nobody presses Send, so no report is sent.
set -uo pipefail
exe="$(realpath "$1")"
work="$(mktemp -d)"
export HOME="$work" XDG_DATA_HOME="$work/data" DISPLAY=:97
mkdir -p "$XDG_DATA_HOME"
cd "$work" || exit 1
Xvfb :97 -screen 0 1280x800x24 > /dev/null 2>&1 &
screen=$!
trap 'pkill -f "[c]rash_reporter --crash-dir"; kill "$screen"; rm -rf "$work"' EXIT
sleep 2

bad=0
start() { "$exe" > out.txt 2>&1 & p=$!; sleep 12; kill -0 "$p" || { cat out.txt; echo "::error::the launcher ended by itself"; exit 1; }; }
stop() { kill "$p"; wait "$p"; }
crash() { start; kill -SEGV "$p"; wait "$p"; sleep 5; }
state() {
  local dumps windows result=right
  dumps="$(find "$XDG_DATA_HOME" -name '*.dmp' | wc -l)"
  windows="$(pgrep -fc '[c]rash_reporter --crash-dir')"
  if [ "$dumps" != "$2" ] || [ "$windows" != "$3" ]; then result=WRONG; bad=1; fi
  echo "$result: $1. Crash files $dumps (expected $2), crash windows $windows (expected $3)"
}

crash; state "no answer, after the crash" 0 0
start; state "no answer, next start" 0 0; stop
data="$(find "$XDG_DATA_HOME" -type d -name BlaziumLauncher | head -1)"
mkdir "$data/crash-reports" || exit 1 # The saved yes, see scripts/crash_choice.gd.
crash; state "yes, after the crash" 1 0
start; state "yes, next start" 1 1; stop
pkill -f '[c]rash_reporter --crash-dir'
mkdir "$data/crash-reports-restricted" # A student account without a confirmation of age.
start; state "yes, but restricted account, next start" 0 0; stop
crash; state "yes, but restricted account, after the crash" 0 0
rmdir "$data/crash-reports-restricted" "$data/crash-reports"
start; state "back to no, next start" 0 0; stop
crash; state "back to no, after the crash" 0 0
exit "$bad"
