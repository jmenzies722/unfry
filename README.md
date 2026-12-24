# Unfry

**Your Mac is fried. Unfry it.**

A Claude Code skill that finds the simulators, builds and dev servers you forgot
about, and slows them down. Nothing gets closed, and `/unfry undo` puts
everything back.

[![Animated demo: a laptop so hot it fries an egg, then Unfry scans, sorts, guards, asks, slows and verifies](docs/demo.webp)](https://jmenzies722.github.io/unfry/unfry.mp4)

This preview is sped up. [Watch the full video with sound](https://jmenzies722.github.io/unfry/unfry.mp4)
(36 seconds), or see [the website](https://jmenzies722.github.io/unfry/).

What it prints when you run it:

```
UNFRY  Apple M1 Pro, 8 performance cores, 2 efficiency

  ✔ SCAN    1332 processes, 33 open ports
  ✔ SORT    637 jobs of yours, 4 busy, 0 background chores, 1 that looks forgotten
  ✔ GUARD   9 off limits: Claude, WindowServer, avconferenced and 6 more
  ● ASK     4 jobs could slow down, using 195% CPU
              ██████████  101%  claude session
              ████████░░   76%  Unfry demo job
              █░░░░░░░░░   12%  Side project
              and 1 more

  ✔ SLOW    1 job moved to the slow lane, still running
  ✔ VERIFY  macOS confirms 1 of 1 processes are in the slow lane
                74% -> 18% CPU  Unfry demo job [23430]

Undo any time: /unfry undo, or: unfry.sh undo
```

A real run on a busy M1 Pro, slowing only the built-in demo job. One app name is
changed.

## Install

Copy the skill, which gives you the short `/unfry` command:

```
git clone https://github.com/jmenzies722/unfry
mkdir -p ~/.claude/skills && cp -R unfry/skills/unfry ~/.claude/skills/
```

Or install it as a plugin, where the command is `/unfry:unfry`:

```
/plugin marketplace add jmenzies722/unfry
/plugin install unfry@unfry
```

Either way you can just say "my Mac is hot" or "what did I leave running?".

## Use

| Type | What happens |
| --- | --- |
| `/unfry` | Slows background chores, then asks about anything else that's heavy |
| `/unfry status` | Shows what is running and changes nothing |
| `/unfry undo` | Puts back everything, or one job if you name it |
| `/unfry demo` | Starts a harmless busy job for 5 minutes, so you can watch it work |

## How it works

Think of your Mac as having two lanes. The performance cores are fast and run
hot. The efficiency cores are slower and use much less power.

1. **Scan.** Lists every running process and open port.
2. **Sort.** Measures the CPU and groups processes into jobs. A dev server and
   its twelve workers become one line. Flags what looks forgotten.
3. **Guard.** Locks out the app in front, calls, media and macOS.
4. **Ask.** Claude shows the heavy jobs and you pick which can slow down.
5. **Slow.** macOS moves those jobs to the slow lane. They keep running, and the
   app you're using keeps the fast one. The script writes down what it moved, so
   undo can move it back.
6. **Verify.** Asks macOS whether every process really moved, and measures again.

Each stage prints its line when that work is done. None of it is decoration. In
Claude Code you see the first stages in the question and all of them at the end.
In a terminal you see them live.

Claude does the explaining and asking. The script makes every change, and its
safety rules hold whatever Claude asks for.

| Group | What's in it | What happens |
| --- | --- | --- |
| Chores | Cloud sync, photo analysis, updaters, Adobe helpers | Slowed |
| Your call | Dev servers, builds, tests, simulators, containers, agent sessions, other apps | Slowed only if you say yes |
| Never touched | The app in front, calls, media, anything keeping the Mac awake, macOS itself | Refused, even if asked |

"Looks forgotten" is a hint. It means a server up for 2 hours with nothing
connected, a simulator booted for 2 hours, or a build or test run going for an
hour.

It never quits, kills or pauses a process, never uses `sudo`, and never uses the
network. It keeps one small file, `~/.local/state/unfry/eased.tsv`, so it
knows what to undo. Command lines are read to recognise tools, but never shown,
because they can hold secrets.

The lane change uses `taskpolicy`, a tool that ships with macOS.

## What it can't do

- **It won't make your app faster by itself.** It is a brake on background work.
- **It doesn't report temperature.** macOS needs admin rights for that, and this
  skill doesn't ask for them.
- **Slowed work takes longer.** That is the trade. If you go back to something
  you slowed, run `/unfry undo`.
- **Intel Macs have no efficiency cores**, so there it only lowers priority.
- If the heat comes from the app you're using, only that app can fix it.

## In a terminal, without Claude

This runs the same six stages live, with its own question:

```
~/.claude/skills/unfry/scripts/unfry.sh
```

Add `status`, `undo` or `demo` for just that part, or `help` for the rest.

## Contributing

Run `tests/run.sh`. It uses a made-up Mac, so it never touches your real
processes. The most useful contributions are tools to recognise and safe chores
to slow, at the top of `skills/unfry/scripts/jobs.awk`.

MIT licensed.
