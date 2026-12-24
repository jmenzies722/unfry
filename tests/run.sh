#!/bin/bash
# Runs unfry.sh against a made-up Mac, so no real process is ever touched.
set -u
cd "$(dirname "$0")/.." || exit 1
UNFRY=skills/unfry/scripts/unfry.sh
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
export W PATH="$PWD/tests/fakes:$PATH" UNFRY_STATE="$W/state"
pass=0; fail=0
ok()   { pass=$((pass + 1)); echo "ok   $1"; }
bad()  { fail=$((fail + 1)); echo "FAIL $1"; echo "$OUT" | sed 's/^/     /'; echo "     last run: $LAST"; }
has()  { case "$OUT" in *"$2"*) ok "$1";; *) bad "$1 (missing: $2)";; esac; }
hasnt(){ case "$OUT" in *"$2"*) bad "$1 (found: $2)";; *) ok "$1";; esac; }
calls(){ OUT=$(cat "$W/calls" 2>/dev/null); }
reset(){ rm -rf "$W/state" "$W/calls" "$W/deny" "$W/reused" "$W/nofront" "$W/kids" "$W/hang"; }
run()  { OUT=$(bash "$UNFRY" "$@" 2>&1); CODE=$?; LAST="$* exited $CODE: $OUT"; }
code() { if [ "$CODE" = "$2" ]; then ok "$1"; else bad "$1 (exit $CODE, wanted $2)"; fi; }

line() { OUT=$(echo "$ALL" | grep -F "[$1]"); }
group() { OUT=$(echo "$ALL" | sed -n "/^$1/,/^\$/p"); }

reset; run status; echo "$OUT"; echo; ALL=$OUT
has "scan counts processes" "SCAN    34 processes, 3 open ports"; has "sort counts jobs" "2 background chores"
has "guard names what is safe" "off limits: Google Chrome"; has "ask totals the CPU" "could slow down, using"
group "Boost will"; has "sync app is slowed" "[200]"; has "app path with spaces is slowed" "[201]"
hasnt "another user's chore is not" "[210]"; hasnt "chore keeping the Mac awake is not" "[211]"
hasnt "chores inside a simulator are not" "Simulator"
group "Your call"
has "server and its children are one job" "54.0%  npm run dev server on :3000"
has "build and its compiler are one job" "92.0%  cargo build"
has "simulator is one job, aged by its device" "26.0%  iOS Simulator                      up 2h 30m"
has "agent session leaves out the server it started" "9.0%  claude session"
has "server started by an agent is its own job" "7.0%  npm run start server"
has "editor with vite in a file name is just an editor" "6.0%  vim"
has "unknown app is asked about" "Notes Plus"; hasnt "quiet app is hidden" "Quiet"
hasnt "command line secrets are never printed" "SECRET"
line 850; has "demo job is recognised" "99.0%  Unfry demo job"
line 301; has "folder is shown" "in shop/web"; has "client is noticed" "something is connected to it"; hasnt "used server is not forgotten" "FORGOTTEN"
line 310; hasnt "new server is not forgotten" "FORGOTTEN"
line 320; has "long build looks forgotten" "FORGOTTEN"
line 700; has "old simulator looks forgotten" "FORGOTTEN"
line 800; hasnt "agent session is never called forgotten" "FORGOTTEN"
group "Left running"; has "idle server is listed apart" "node server on :54361 in api"
line 330; has "outgoing connection is not a client" "nothing is connected to it, LOOKS FORGOTTEN"
line 340; has "idle test run is listed" "vitest tests"
group "Never touched"
has "front app with its helper" "100.0%  Google Chrome"; has "app in a call with its helper" "59.0%  zoom.us"
has "audio by 'Created for PID'" "Music Thing"; has "macOS app" "Finder"; has "another user" "OneDrive"
calls; hasnt "status changes nothing" "-"

reset; run boost --dry-run; has "dry run names the target" "Would slow down: Dropbox"; calls; hasnt "dry run changes nothing" "-"

reset; run boost; code "boost succeeds" 0; has "boost adds up what it moved" "2 jobs moved"
calls; [ "$OUT" = "-b -p 200
-b -p 201" ] && ok "boost touches only the chores" || bad "boost touches only the chores"
reset; run boost; has "verify checks every process" "confirms 2 of 2"; has "verify measures again" "40% -> 40% CPU  Dropbox [200]"
run status; has "status shows what is slowed" "right now: 2 job(s):"
run undo; code "undo succeeds" 0; has "undo names jobs" "Dropbox [200]"
calls; has "undo uses -B" "-B -p 200"; run undo; has "second undo is a no-op" "Nothing to undo"

reset; run boost --min 1000 --include 301; calls
[ "$(echo "$OUT" | sort)" = "-b -p 301
-b -p 302
-b -p 303" ] && ok "a job is slowed as a whole" || bad "a job is slowed as a whole"
touch "$W/kids"; run undo 301; calls; has "a child started later is restored too" "-B -p 304"
reset; run boost --min 1000 --include 303; calls; has "any pid of a job selects the job" "-b -p 301"
reset; touch "$W/kids"; run boost --min 1000 --include 301; calls; has "a new child is slowed with its job" "-b -p 304"

reset; run boost --min 1000 --include 700; calls; has "simulator is slowed" "-b -p 701"; hasnt "a process already in the background is left out" "-p 703"
reset; run boost --min 1000 --include 800,802; run undo 800; calls; has "undo one job" "-B -p 801"; hasnt "keeps the other slowed" "-B -p 803"
run status; has "the other is still recorded" "[802]"; run undo; calls; has "then undo the rest" "-B -p 803"
run undo 5; run boost --include 200; run undo 999; code "undo of an unknown job says so" 1

reset; run boost --min 1000 --include 100,400,500,210,424242; calls; hasnt "protected jobs are refused even if asked" "-b"
run boost --min 1000 --include 100; has "and it says why" "Left alone: Google Chrome (the app in front)"
run boost --min 1000 --include 424242; has "unknown ID is reported" "No such job: 424242"
reset; run boost --min 95; code "nothing to slow is not an error" 0; has "and says so" "nothing was moved"

reset; run boost; echo 200 > "$W/reused"; : > "$W/calls"; run undo; calls
hasnt "undo skips a reused pid" "-p 200"; has "undo still restores the other" "-B -p 201"
reset; run boost; echo 200 > "$W/deny"; run undo; code "failed undo is reported" 1
rm "$W/deny"; run undo; has "failed undo can be retried" "Dropbox [200]"
reset; echo 200 > "$W/deny"; run boost; code "refused boost is reported" 1; run undo; hasnt "refused process is not recorded" "Dropbox"
reset; touch "$W/nofront"; run boost; code "unknown front app stops boost" 1; calls; hasnt "and changes nothing" "-"
reset; mkdir -p "$W/state/eased.tsv"; run boost; code "unwritable record stops boost" 1; calls; hasnt "and changes nothing (record)" "-"
run demo; has "demo never starts twice" "already running"
reset; touch "$W/hang"; SECONDS=0; UNFRY_PS_WAIT=1 run boost; code "stuck ps stops boost" 1; has "and says to try again" "Try again in a minute"
[ "$SECONDS" -lt 8 ] && ok "and does not hang" || bad "and does not hang"
reset; run boost --include '1;ls'; code "bad ID is refused" 1; run undo '3;ls'; code "bad undo ID is refused" 1
run boost --min abc; code "bad --min is refused" 1; run nope; code "unknown command is refused" 1
run status --min; code "missing value is refused" 1

echo; echo "$pass passed, $fail failed"; [ "$fail" = 0 ]
