#!/bin/bash
# unfry: find the work you left running, move it off the performance cores,
# and put it back. Works with the bash 3.2 and awk that ship with macOS. Never
# kills, pauses or quits anything, never uses sudo, never touches the network.
set -u
export LC_ALL=C

HERE=$(cd "$(dirname "$0")" && pwd)
STATE_DIR="${UNFRY_STATE:-$HOME/.local/state/unfry}"
STATE="$STATE_DIR/eased.tsv"
TAB=$(printf '\t')
MIN_CPU=5
DRY=0
QUESTION=""
PS_WAIT="${UNFRY_PS_WAIT:-6}" # seconds
INCLUDE=""
ONLY=""

usage() {
  cat <<'USAGE'
Usage: unfry.sh
       unfry.sh status [--min CPU]
       unfry.sh boost  [--min CPU] [--include ID[,ID...]] [--dry-run]
       unfry.sh undo   [ID]
       unfry.sh demo

(none)  Run the whole pipeline here in the terminal, and ask before slowing anything.
status  Show which jobs are using the CPU and what boost would do. Changes nothing.
boost   Ease known background chores, plus any jobs you include by ID.
undo    Put back everything boost eased, or only one job.
demo    Start a harmless job that keeps one core busy for 5 minutes, to try this on.

--min CPU   Ignore jobs below this CPU% (default 5; 100 = one full core)
USAGE
}
die() { echo "unfry: $*" >&2; exit 1; }

# ps can hang for minutes while macOS security-checks a newly installed program.
# Give it a few seconds and one retry, so Unfry never hangs along with it.
list() { # output file, ps options
  local out="$1" pid i try; shift
  for try in 1 2; do
    ps "$@" > "$out" 2>/dev/null &
    pid=$!
    for i in $(seq 1 $((PS_WAIT * 5))); do
      kill -0 "$pid" 2>/dev/null || { wait "$pid"; return; }
      sleep 0.2
    done
    disown "$pid"; kill -9 "$pid" 2>/dev/null # our own ps, nobody else's process
  done
  return 1
}
# One finished pipeline stage. Each is printed when its work is done, never before.
stage() { # mark, name, what happened
  local color="" off=""
  if [ -t 1 ]; then
    off=$(printf '\033[0m'); printf '\r\033[K'
    case "$1" in ✔) color=$(printf '\033[32m');; ✘) color=$(printf '\033[31m');; *) color=$(printf '\033[33m');; esac
  fi
  printf '  %s%s %-7s%s %s\n' "$color" "$1" "$2" "$off" "$3"
}

# Runs a command, with a spinner if a person is watching in a terminal.
working() { # stage name, what it's doing, command...
  local name="$1" doing="$2" pid i=0; shift 2
  if [ ! -t 1 ]; then "$@"; return; fi
  "$@" & pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    i=$(((i + 1) % 4))
    printf '\r\033[K  %s %-7s %s' "$(printf '%s' '|/-\' | cut -c$((i + 1)))" "$name" "$doing"
    sleep 0.1
  done
  wait "$pid"
}
measure() { top -l 2 -s 2 -stats pid,cpu > "$TMP/top"; }

STUCK="macOS isn't answering questions about running programs right now. Nothing more was changed. Try again in a minute."

sample() {
  local uid; uid=$(id -u)
  list "$TMP/ps" -Ao pid=,ppid=,pgid=,uid=,pri=,rss=,tty=,etime=,lstart=,comm= || die "$STUCK"
  list "$TMP/args" -Ao pid=,args= || die "$STUCK"
  lsof -nP -a -u "$uid" -iTCP -sTCP:LISTEN -Fpn > "$TMP/listen" 2>/dev/null
  lsof -nP -a -u "$uid" -iTCP -sTCP:ESTABLISHED -Fpn > "$TMP/conn" 2>/dev/null
  pmset -g assertions > "$TMP/assert" 2>/dev/null
  [ "$cmd" != boost ] && stage ✔ SCAN "$(awk 'END {print NR}' "$TMP/ps") processes, $(grep -c '^n' "$TMP/listen") open ports"
  # top's first sample is an average since boot, so only the second one counts.
  working "$([ "$cmd" = boost ] && echo SLOW || echo SORT)" "measuring CPU for 2 seconds" measure || die "could not sample the CPU"
  FRONT=$(lsappinfo info -only pid "$(lsappinfo front 2>/dev/null)" 2>/dev/null |
    sed -n 's/.*pid"* *= *\([0-9][0-9]*\).*/\1/p' | head -1)

  : > "$TMP/jobs"; : > "$TMP/members"
  awk -v me="$uid" -v self="$$" -v front="${FRONT:-0}" -v min="$MIN_CPU" -v include="$INCLUDE" \
      -v count="$TMP/count" -v jobs="$TMP/jobs" -v members="$TMP/members" -f "$HERE/jobs.awk" \
      "$TMP/ps" "$TMP/args" "$TMP/assert" "$TMP/listen" "$TMP/conn" "$TMP/top" || die "could not sort the processes"
  sort -t "$TAB" -k3,3 -rn "$TMP/jobs" > "$TMP/sorted"
}

machine() {
  local p e
  p=$(sysctl -n hw.perflevel0.logicalcpu 2>/dev/null)
  e=$(sysctl -n hw.perflevel1.logicalcpu 2>/dev/null)
  if [ -n "$e" ]; then e="$p performance cores, $e efficiency"
  else e="$(sysctl -n hw.ncpu) cores, none of them efficiency cores, so easing only lowers priority"; fi
  echo "UNFRY  $(sysctl -n machdep.cpu.brand_string 2>/dev/null), $e"
  echo
}

load() {
  local level
  awk '/^CPU usage/ {l=$0} END {print l}' "$TMP/top"
  level=$(notifyutil -g com.apple.system.thermalpressurelevel 2>/dev/null | awk '{print $NF}')
  case "$level" in
    0) level="none (macOS is not throttling)";; 1) level="moderate";; 2) level="heavy";;
    3|4) level="critical";; *) level="unknown";;
  esac
  echo "Thermal pressure: $level"
  [ -n "$FRONT" ] || echo "Front app: unknown, so boost will not run"
}

# Prints "id<tab>folder" for each job, from the folder its main process runs in.
folders() {
  local ids
  ids=$(awk -F '\t' '($1 == "ask" || $1 == "idle") && $9 ~ /^(server|listener|build|test|agent)$/ {printf "%s%s", s, $2; s=","}' "$TMP/sorted")
  [ -n "$ids" ] || return 0
  lsof -nP -a -p "$ids" -d cwd -Fpn 2>/dev/null | awk '
    /^p/ {p = substr($0, 2)}
    /^n/ {
      n = split(substr($0, 2), a, "/"); w = ""
      # The last two folder names, skipping long machine-made ones.
      for (i = n; i > 3 && i > n - 2; i--) if (length(a[i]) <= 30) w = a[i] (w == "" ? "" : "/" w)
      if (w != "") print p "\t" w
    }'
}

section() { # tier, title, most rows to show
  awk -F '\t' -v t="$1" -v title="$2" -v most="$3" '
    function ago(s) {
      if (s >= 86400) return int(s / 86400) "d " int(s % 86400 / 3600) "h"
      if (s >= 3600) return int(s / 3600) "h " int(s % 3600 / 60) "m"
      return int(s / 60) "m"
    }
    NR == FNR {where[$1] = $2; next}
    $1 == t && ++n > most {next}
    $1 == t {
      if (n == 1) print "\n" title
      printf "  %6.1f%%  %-34s %s%s%s [%s]\n", $3, $7 ($2 in where ? " in " where[$2] : ""), \
        "up " ago($5) ", ", $8, ($6 ? ", LOOKS FORGOTTEN" : ""), $2
    }
    END {if (n > most) print "  and " n - most " more"}' "$TMP/where" "$TMP/sorted"
}

snapshot() { list "$TMP/now" -Ao pid=,ppid=,pgid=,pri=,lstart= || die "$STUCK"; }

# The rest of the pipeline up to the question, from what sample found.
card() {
  awk -F '\t' '
    function s(n) {return n == 1 ? "" : "s"}
    $1 == "ask" {ask++; cpu += $3; if (ask <= 3) row[ask] = $0}
    $1 == "ease" {chores++}
    $6 == 1 {old++}
    $1 == "protect" {n++; if (n <= 3) names = names (n > 1 ? ", " : "") $7}
    END {
      print "SORT\t" jobs + 0 " job" s(jobs) " of yours, " ask + 0 " busy, " chores + 0 " background chore" s(chores) ", " old + 0 " that look" (old == 1 ? "s" : "") " forgotten"
      print "GUARD\t" (n ? n " off limits: " names (n > 3 ? " and " n - 3 " more" : "") : "nothing busy needs protecting")
      print "ASK\t" (ask ? ask " job" s(ask) " could slow down, using " int(cpu + 0.5) "% CPU" : "nothing busy to ask about")
      for (i = 1; i <= 3 && i <= ask; i++) {
        split(row[i], f, "\t"); bar = ""
        for (b = 1; b <= 10; b++) bar = bar (f[3] >= b * 10 - 5 ? "█" : "░")
        printf "row\t%s %4d%%  %s\n", bar, f[3] + 0.5, f[7] (f[6] ? " (looks forgotten)" : "")
      }
      if (ask) print "question\t✔ SCAN " procs " processes → ✔ SORT " jobs + 0 " jobs → ✔ GUARD " n + 0 " off limits → ● ASK Slow these down? They keep running, just slower."
      if (ask > 3) print "row\tand " ask - 3 " more"
    }' procs="$(awk 'END {print NR}' "$TMP/ps")" jobs="$(cat "$TMP/count")" "$TMP/sorted" > "$TMP/card"
  local name text
  while IFS="$TAB" read -r name text; do
    case "$name" in
      row) echo "              $text";;
      question) QUESTION="$text";;
      ASK) stage ● ASK "$text";;
      *) stage ✔ "$name" "$text";;
    esac
  done < "$TMP/card"
}

status() {
  machine; sample; folders > "$TMP/where"
  card
  echo; echo "Details"
  load
  [ -z "$QUESTION" ] || echo "Question: $QUESTION"
  section ease    "Boost will slow these down:" 20
  section ask     "Your call. Boost leaves these alone unless you include their [ID]:" 12
  section idle    "Left running but idle, so not a source of heat:" 8
  section already "Already in the background:" 5
  section protect "Never touched:" 8
  snapshot
  awk 'NR == FNR {now[$1] = $5 " " $6 " " $7 " " $8 " " $9; next}
    {split($0, f, "\t"); if (now[f[1]] == f[2] && !(f[3] in seen)) {seen[f[3]] = 1; n++; ids = ids " [" f[3] "] " f[5]}}
    END {print "\nSlowed down by unfry right now: " (n ? n " job(s):" ids : "none")}' "$TMP/now" "$( [ -f "$STATE" ] && echo "$STATE" || echo /dev/null)"
}

ease_job() { # id, label. Counts what worked in DONE and what didn't in REFUSED.
  local pid pgid start pass
  DONE=0
  # Dev servers and builds keep starting children, so work from a fresh list
  # and look twice. A new process belongs to its nearest known ancestor's job.
  for pass in 1 2; do
    REFUSED=0
    snapshot
    awk -v id="$1" '
      NR == FNR {split($0, f, "\t"); job[f[2]] = f[1]; start[f[2]] = f[5]; next}
      {ppid[$1] = $2; pgid[$1] = $3; pri[$1] = $4; now[$1] = $5 " " $6 " " $7 " " $8 " " $9}
      END {
        # A reused pid has a different start time, and is somebody else.
        for (p in now) known[p] = ((p in job) && start[p] == now[p])
        for (p in now) if (pri[p] > 4) {
          q = p; for (n = 0; q > 1 && n < 64 && !known[q]; n++) q = ppid[q]
          if (q > 1 && known[q] && job[q] == id) print p "\t" now[p] "\t" pgid[p]
        }
      }' "$TMP/members" "$TMP/now" > "$TMP/todo"
    while IFS="$TAB" read -r pid start pgid; do
      if taskpolicy -b -p "$pid" 2>/dev/null; then
        printf '%s\t%s\t%s\t%s\t%s\n' "$pid" "$start" "$1" "$pgid" "$2" >> "$STATE"; DONE=$((DONE + 1))
      else REFUSED=$((REFUSED + 1)); fi
    done < "$TMP/todo"
  done
}

boost() {
  local tier id cpu mb age old label why kind jobs=0 failed=0
  sample
  # If we can't see what the person is using, we can't promise not to slow it.
  [ -n "$FRONT" ] || die "can't tell which app is in front, so nothing was changed"
  if [ "$DRY" = 0 ]; then
    # Without a record there is no undo, so don't start unless we can write one.
    { mkdir -p "$STATE_DIR" && : >> "$STATE"; } 2>/dev/null || die "can't write $STATE, so nothing was changed"
  fi
  while IFS="$TAB" read -r tier id cpu mb age old label why kind; do
    case "$tier" in
      protect-picked) echo "Left alone: $label ($why)"; continue;;
      already-picked) echo "Nothing to do: $label ($why)"; continue;;
      missing) echo "No such job: $id ($why)"; continue;;
      ease|picked) ;;
      *) continue;;
    esac
    if [ "$DRY" = 1 ]; then echo "Would slow down: $label (${cpu}% CPU) [$id]"; continue; fi
    ease_job "$id" "$label"
    [ "$REFUSED" = 0 ] || { echo "macOS refused $REFUSED process(es) of $label"; failed=1; }
    [ "$DONE" = 0 ] && continue
    printf '%s\t%s\t%s\n' "$id" "$cpu" "$label" >> "$TMP/moved"
    jobs=$((jobs + 1))
  done < "$TMP/sorted"
  if [ "$DRY" = 1 ]; then echo "Dry run: nothing was changed."; return 0; fi
  if [ "$jobs" = 0 ]; then
    stage – SLOW "nothing was moved"
  else
    stage ✔ SLOW "$jobs job$([ "$jobs" = 1 ] || echo s) moved to the slow lane, still running"
    verify || failed=1
  fi
  return "$failed"
}

# Checks with macOS that the move really happened, and measures the CPU again.
verify() {
  local good all mark=✔
  working VERIFY "measuring CPU for 2 seconds" measure || die "could not sample the CPU"
  snapshot
  awk -F '\t' '
    FILENAME ~ /\/now$/ {split($0, a, " "); pri[a[1]] = a[4]; now[a[1]] = a[5] " " a[6] " " a[7] " " a[8] " " a[9]; next}
    FILENAME ~ /\/top$/ {split($0, a, " "); if (a[1] == "PID") round++; else if (round == 2) cpu[a[1]] = a[2]; next}
    FILENAME ~ /\/moved$/ {n++; id[n] = $1; was[n] = $2; name[n] = $3; mine[$1] = 1; next}
    ($3 in mine) && now[$1] == $2 && !($1 in seen) {seen[$1] = 1; all++; if (pri[$1] <= 4) good++; after[$3] += cpu[$1]}
    END {
      print good + 0 "\t" all + 0
      for (i = 1; i <= n; i++) printf "              %4d%% -> %d%% CPU  %s [%s]\n", was[i] + 0.5, after[id[i]] + 0.5, name[i], id[i]
    }' "$TMP/now" "$TMP/top" "$TMP/moved" "$STATE" > "$TMP/verified"
  IFS="$TAB" read -r good all < "$TMP/verified"
  [ "$good" = "$all" ] || mark=✘
  stage "$mark" VERIFY "macOS confirms $good of $all processes are in the slow lane"
  tail -n +2 "$TMP/verified"
  echo; echo "Undo any time: /unfry undo, or: unfry.sh undo"
  [ "$good" = "$all" ]
}

undo() {
  local pid start id pgid label kind back=0 failed=0
  [ -s "$STATE" ] || { echo "Nothing to undo."; return 0; }
  snapshot
  # Children started since boost inherited the slowdown, so restore those too.
  # A reused pid has a different start time, and is not ours to change.
  awk -v only="$ONLY" '
    NR == FNR {ppid[$1] = $2; pgid[$1] = $3; pri[$1] = $4; now[$1] = $5 " " $6 " " $7 " " $8 " " $9; next}
    {split($0, f, "\t"); if (now[f[1]] != f[2]) next
     if (only != "" && f[3] != only) {other[f[1]] = 1; next}
     ours[f[1]] = f[3]; group[f[4]] = f[3]; line[f[1]] = $0}
    END {
      for (p in ours) print line[p] "\trecorded"
      for (p in ppid) if (!(p in ours) && !(p in other) && pri[p] <= 4) {
        q = p; for (n = 0; q > 1 && n < 64 && !(q in ours) && !(q in other); n++) q = ppid[q]
        if (q in other) continue
        if (q in ours) print p "\t" now[p] "\t" ours[q] "\t" pgid[p] "\t-\tchild"
        else if (pgid[p] in group) print p "\t" now[p] "\t" group[pgid[p]] "\t" pgid[p] "\t-\tchild"
      }
    }' "$TMP/now" "$STATE" > "$TMP/todo"
  if [ -n "$ONLY" ]; then
    grep -q "recorded$" "$TMP/todo" || { echo "Nothing to undo for [$ONLY]."; return 1; }
    awk -F '\t' -v only="$ONLY" '$3 != only' "$STATE" > "$TMP/keep"
  else : > "$TMP/keep"; fi
  : > "$TMP/labels"
  while IFS="$TAB" read -r pid start id pgid label kind; do
    if taskpolicy -B -p "$pid" 2>/dev/null; then
      back=$((back + 1)); [ "$kind" = child ] || echo "$label [$id]" >> "$TMP/labels"
    elif [ "$kind" = recorded ]; then
      echo "Could not restore: $label, pid $pid"; failed=$((failed + 1))
      printf '%s\t%s\t%s\t%s\t%s\n' "$pid" "$start" "$id" "$pgid" "$label" >> "$TMP/keep"
    fi
  done < "$TMP/todo"
  sort -u "$TMP/labels" > "$TMP/restored"
  cat "$TMP/keep" > "$STATE"
  [ "$back" = 0 ] || stage ✔ UNDO "$(awk 'END {print NR (NR == 1 ? " job" : " jobs")}' "$TMP/restored") back to normal speed"
  sed 's/^/              /' "$TMP/restored"
  if [ "$back" = 0 ] && [ "$failed" = 0 ]; then echo "Nothing to undo. Those jobs have already ended."; fi
  [ "$failed" = 0 ]
}

# The whole pipeline in a terminal, with live stages and its own question.
go() {
  local answer n ids="" count
  { [ -t 0 ] && [ -t 1 ]; } || die "run this in a terminal, or use status and boost"
  machine; sample; card
  awk -F '\t' '$1 == "ask"' "$TMP/sorted" | head -9 > "$TMP/choices"
  count=$(awk 'END {print NR}' "$TMP/choices")
  if [ "$count" -gt 0 ]; then
    echo
    awk -F '\t' '{printf "      %d  %4d%%  %s%s\n", NR, $3 + 0.5, $7, ($6 ? " (looks forgotten)" : "")}' "$TMP/choices"
    echo
    printf '    Slow these down? They keep running, just slower.\n    Numbers like 1,3, or a for all, or enter for none: '
    read -r answer || answer=""
    case "$answer" in
      a|A|all) ids=$(cut -f2 "$TMP/choices" | tr '\n' ',');;
      ''|n|N|no|none) ;;
      *[!0-9,\ ]*) die "that wasn't a list of numbers, so nothing was changed";;
      *) for n in $(echo "$answer" | tr ',' ' '); do
           ids="$ids,$(awk -F '\t' -v n="$n" 'NR == n {print $2}' "$TMP/choices")"
         done;;
    esac
    echo
  fi
  if [ -z "$(echo "$ids" | tr -d ,)" ] && ! grep -q '^ease' "$TMP/sorted"; then
    stage – SLOW "nothing was moved"; return 0
  fi
  INCLUDE="$ids"; cmd=boost
  boost
}

demo() {
  # If ps is stuck, a second demo job does no harm.
  if list "$TMP/args" -Ao args= && grep -q '^/bin/bash .*/unfry-demo *$' "$TMP/args"; then echo "The demo job is already running."; return 0; fi
  nohup /bin/bash "$HERE/unfry-demo" > /dev/null 2>&1 < /dev/null &
  echo "Started a demo job that keeps one core busy. It ends by itself in 5 minutes."
}

cmd="${1:-go}"; [ $# -gt 0 ] && shift
while [ $# -gt 0 ]; do
  case "$1" in
    --min) [ $# -ge 2 ] || die "--min needs a number"; MIN_CPU="$2"; shift 2;;
    --include) [ $# -ge 2 ] || die "--include needs a job ID"; INCLUDE="$INCLUDE,$2"; shift 2;;
    --dry-run) DRY=1; shift;;
    [0-9]*) [ "$cmd" = undo ] || die "unknown option: $1"; ONLY="$1"; shift;;
    *) usage >&2; die "unknown option: $1";;
  esac
done
case "$MIN_CPU" in ''|.|*[!0-9.]*|*.*.*) die "--min needs a number";; esac
case "$INCLUDE$ONLY" in *[!0-9,]*) die "job IDs are numbers, separated by commas";; esac
case "$cmd" in help|-h|--help) usage; exit 0;; go|status|boost|undo|demo) ;; *) usage >&2; die "unknown command: $cmd";; esac
[ "$(uname -s)" = Darwin ] || die "this only works on macOS"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/unfry.XXXXXX") || die "could not make a temp folder"
trap 'rm -rf "$TMP"' EXIT
"$cmd"
