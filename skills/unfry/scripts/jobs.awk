# Turns a list of processes into a list of jobs, and decides what may be done
# with each one. Reads the snapshot files unfry.sh writes, in this order:
#   ps       pid ppid pgid uid pri rss tty etime lstart(5 fields) command
#   args     pid full command line (matched against, never printed)
#   assert   pmset -g assertions
#   listen   lsof -Fpn, listening TCP sockets
#   conn     lsof -Fpn, established TCP connections
#   top      two samples of pid and CPU%
# Writes three files:
#   count    how many jobs the user's processes came down to
#   jobs     tier id cpu mb age forgotten label reason kind   (tab separated)
#   members  id pid pgid pri lstart

function bundle(c) {
  # Homebrew's Python ships as a .app but isn't one.
  if (c ~ /Python\.framework/) return ""
  return match(c, /\.app\//) ? substr(c, 1, RSTART + 3) : ""
}
function base(c) { sub(/.*\//, "", c); return c }
function seconds(e,   a, n, d) {
  d = 0
  if (split(e, a, "-") == 2) { d = a[1]; e = a[2] }
  n = split(e, a, ":")
  return d * 86400 + (n == 3 ? a[1] * 3600 + a[2] * 60 + a[3] : a[1] * 60 + a[2])
}
function word(s, re) { return match(" " s " ", "[ /](" re ")(\\.[cm]?js|\\.py)?[ ]") }
# The tool a command line runs, without any of its arguments.
function tool(s, re,   t) {
  s = " " s " "
  match(s, "[ /](" re ")(\\.[cm]?js|\\.py)?[ ]")
  t = substr(s, RSTART + 1, RLENGTH - 2)
  sub(/\.[cm]?js$|\.py$/, "", t)
  return t
}
function classify(p,   c, a, b) {
  c = comm[p]; a = args[p]; b = base(c)
  if (c ~ /CoreSimulator|\/Simulator\.app\// || b == "launchd_sim") { kind[p] = "sim"; return }
  if (c ~ /\/(OrbStack|Docker)\.app\//) { kind[p] = "containers"; return }
  if (c !~ /^\/Applications\// && b ~ /^(claude|codex|gemini|opencode|aider|cursor-agent)$/) {
    kind[p] = "agent"; name[p] = b; return
  }
  if (bundle(c) != "") return
  if (a ~ /^\/bin\/bash .*\/unfry-demo$/) kind[p] = "demo"
  else if (word(a, BUILD))       { kind[p] = "build";  name[p] = tool(a, BUILD) }
  else if (word(a, TEST))   { kind[p] = "test";   name[p] = tool(a, TEST) }
  else if (word(a, SERVER)) { kind[p] = "server"; name[p] = tool(a, SERVER) }
  else if ((p in ports) && b ~ /^(node|bun|deno|python[0-9.]*|Python|ruby|php|java)$/) {
    kind[p] = "listener"; name[p] = b
  }
}
function isshell(c) { return base(c) ~ /^-?(zsh|bash|sh|fish|login|tmux|screen)$/ }
# Which job a process belongs to: the nearest build, test or server it is part
# of, else the agent session, app or terminal command that started it.
function jobof(p,   q, n, dev, top, term) {
  dev = 0; top = 0; term = (tty[p] !~ /^[?-]/)
  for (q = p + 0; q > 1 && n < 64; q = ppid[q] + 0) {
    n++
    if (kind[q] == "sim" || kind[q] == "containers") return kind[q]
    if (kind[q] ~ /^(build|test|server|demo)$/) dev = q
    else if (kind[q] == "listener") { if (!dev && !top) top = q }
    else if (kind[q] == "agent") return dev ? dev : q
    else if (bundle(comm[q]) != "") return dev ? dev : (term && top) ? top : bundle(comm[q])
    if (term && tty[q] !~ /^[?-]/ && !isshell(comm[q])) top = q
  }
  return dev ? dev : top ? top : p
}

BEGIN {
  BUILD = "(vite|next|astro|nuxt|remix|turbo|webpack|cargo|swift|go|docker|npm run|pnpm|pnpm run|yarn|yarn run|bun run) build" \
    "|xcodebuild|swift-build|swift-frontend|gradle|gradlew|mvn|cargo (run|check|clippy)|make|gmake|ninja|bazel|tsc|esbuild|rollup|cmake --build"
  TEST = "vitest|jest|pytest|playwright test|cypress|mocha|rspec|swift test|cargo test|go test|(npm|pnpm|yarn|bun)( run)? test"
  SERVER = "vite|next dev|next-server|webpack serve|webpack-dev-server|nodemon|expo start|react-native start|metro" \
    "|astro dev|nuxt dev|remix dev|ng serve|nest start|tsx watch|storybook dev|storybook|live-server|http-server" \
    "|wrangler dev|vercel dev|turbo( run)? dev|rails s|rails server|puma|flask run|uvicorn|gunicorn|hypercorn" \
    "|manage\\.py runserver|(-m )?http\\.server|php -S|hugo server|jekyll serve|(npm|pnpm|yarn|bun)( run)? (dev|start|serve)"
  CHORE = "(/(photoanalysisd|mediaanalysisd|mdworker_shared|mdworker)$" \
    "|/(Dropbox|OneDrive|Google Drive|Box|Box Sync|MEGAsync|pCloud Drive|Nextcloud|Creative Cloud)\\.app/" \
    "|/(Adobe Desktop Service|CCXProcess|CCLibrary|Core Sync|AdobeIPCBroker)" \
    "|/(GoogleUpdater|GoogleSoftwareUpdate|Microsoft AutoUpdate|Microsoft Update Assistant|Sparkle|Autoupdate)(\\.app|$))"
  OLD = 2 * 3600       # a server or simulator this old may have been forgotten
  OLDBUILD = 3600      # so may a build or test run
}

FILENAME ~ /\/ps$/ {
  p = $1; ppid[p] = $2; pgid[p] = $3; uid[p] = $4; pri[p] = $5; rss[p] = $6; tty[p] = $7
  age[p] = seconds($8); start[p] = $9 " " $10 " " $11 " " $12 " " $13
  c = $0; for (i = 1; i <= 13; i++) sub(/^ *[^ ]+/, "", c)
  sub(/^ +/, "", c); sub(/ +$/, "", c); comm[p] = c
  next
}
FILENAME ~ /\/args$/ { p = $1; sub(/^ *[0-9]+ +/, ""); args[p] = $0; next }
FILENAME ~ /\/assert$/ {
  if ($1 == "pid" && /(NoIdleSleep|NoDisplaySleep|PreventUserIdle|PreventSystemSleep)/) {
    split($2, a, "("); live[a[1]] = 1
  }
  if (match($0, /Created for PID: [0-9]+/)) live[substr($0, RSTART + 17, RLENGTH - 17)] = 1
  next
}
FILENAME ~ /\/listen$/ {
  if (/^p/) sock = substr($0, 2)
  else if (/^n/) {
    port = $0; sub(/.*:/, "", port)
    if (!(sock in ports)) ports[sock] = port
    owned[sock, port] = 1
  }
  next
}
FILENAME ~ /\/conn$/ {
  if (/^p/) sock = substr($0, 2)
  else if (/^n/) {
    port = $0; sub(/->.*/, "", port); sub(/.*:/, "", port)
    if ((sock, port) in owned) clients[sock]++
  }
  next
}
$1 == "PID" { round++; next }
round == 2 && $1 ~ /^[0-9]+$/ { cpu[$1] = $2 + 0 }

END {
  for (p in comm) if (uid[p] == me) classify(p)
  for (p in comm) if (uid[p] == me && p + 0 > 1) {
    j = jobof(p); job[p] = j
    if (!(j in id) || p + 0 < id[j]) id[j] = p + 0
    if (j ~ /^[0-9]+$/) id[j] = j
    total[j] += cpu[p]; mem[j] += rss[p]
    if (age[p] > oldest[j]) oldest[j] = age[p]
    if (pri[p] > 4) awake[j]++
    if (p in clients) used[j] += clients[p]
    if ((p in ports) && !(j in port1)) port1[j] = ports[p]
    if ((p in live)) busy[j] = 1
    if (comm[p] ~ CHORE) chore[j] = 1
    if (kind[p] == "sim" && base(comm[p]) == "launchd_sim") simroot = p + 0
  }
  # Simulator services outlive the simulated device, so take its age instead.
  if (simroot && ("sim" in id)) { id["sim"] = simroot; oldest["sim"] = age[simroot] }

  n = split(include, inc, ",")
  for (i = 1; i <= n; i++) if (inc[i] != "") {
    if (inc[i] in job) picked[job[inc[i]]] = 1
    else print "missing\t" inc[i] "\t0\t0\t0\t0\t\tnot running, or belongs to macOS or another user" > jobs
  }

  for (p = self + 0; p > 1 && hops++ < 64; p = ppid[p] + 0) if (p in job) mine[job[p]] = 1

  for (j in id) found++
  print found + 0 > count

  for (j in id) {
    r = id[j]; k = (j == "sim" || j == "containers") ? j : (j ~ /^[0-9]+$/) ? kind[j] : "app"
    c = comm[r]; old = 0
    if (k == "sim")             { label = "iOS Simulator"; old = oldest[j] >= OLD }
    else if (k == "containers") label = "Containers (" (c ~ /OrbStack/ ? "OrbStack" : "Docker") ")"
    else if (k == "agent")      label = name[j] " session"
    else if (k == "demo")       label = "Unfry demo job"
    else if (k == "server" || k == "listener") {
      label = name[j] " server" (j in port1 ? " on :" port1[j] : "")
      # Without a port there is no telling whether anyone is using it.
      old = oldest[j] >= OLD && (j in port1) && !used[j]
    }
    else if (k == "build") { label = name[j]; if (label !~ /build/) label = label " build"; old = oldest[j] >= OLDBUILD }
    else if (k == "test")  { label = name[j]; if (label !~ /(^| )test/) label = label " tests"; old = oldest[j] >= OLDBUILD }
    else if (k == "app")   { label = base(j); sub(/\.app$/, "", label) }
    else label = base(c)

    dev = (k != "app" && k != "")
    # A simulator runs its own copies of macOS chores. Those are not chores.
    if (dev) delete chore[j]
    if (j in mine)                       { t = "protect"; why = "running this command" }
    else if (front in job && job[front] == j) { t = "protect"; why = "the app in front" }
    else if (j in busy)                  { t = "protect"; why = "in a call, playing media or keeping the Mac awake" }
    else if (!awake[j])                  { t = "already"; why = "already in the background band" }
    else if (j in chore)                 { t = "ease"; why = "background chore" }
    else if (!dev && tty[r] ~ /^[?-]/ && (c ~ /^\/(System|usr\/(bin|sbin|libexec)|bin|sbin|Library\/(Apple|Developer))\// || c ~ /^com\.apple\./)) {
      t = "protect"; why = "part of macOS"
    }
    else {
      t = "ask"
      if (k == "sim") why = "a booted simulator"
      else if (k == "containers") why = "slows every container"
      else if (k == "agent") why = "may be working on something"
      else if (k == "demo") why = "safe to slow, ends by itself"
      else if ((k == "server" || k == "listener") && used[j]) why = "something is connected to it"
      else if ((k == "server" || k == "listener") && (j in port1)) why = "nothing is connected to it"
      else if (dev) why = "still running"
      else if (tty[r] !~ /^[?-]/) why = "running in a terminal"
      else why = "not in front"
    }
    if (t == "ask" && total[j] < min && !(j in picked)) {
      # Idle work makes no heat. Mention old developer jobs, skip the rest.
      if (dev && oldest[j] >= OLD) t = "idle"; else continue
    } else if (total[j] < min && !(j in picked)) continue
    if (j in picked) t = (t == "ask" || t == "ease") ? "picked" : t "-picked"
    printf "%s\t%d\t%.1f\t%d\t%d\t%d\t%s\t%s\t%s\n", t, r, total[j], mem[j] / 1024, oldest[j], old, label, why, k > jobs
    for (p in job) if (job[p] == j) print r "\t" p "\t" pgid[p] "\t" pri[p] "\t" start[p] > members
  }

  for (p in comm) if (uid[p] != me && cpu[p] >= min && p + 0 > 1)
    printf "protect\t%d\t%.1f\t%d\t%d\t0\t%s\tbelongs to macOS or another user\n", p, cpu[p], rss[p] / 1024, age[p], base(comm[p]) > jobs
}
