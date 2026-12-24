---
name: unfry
description: Cool down a hot, loud or sluggish Mac by finding the dev servers, builds, simulators, containers and agent sessions left running, and slowing them down without quitting anything. Fully reversible. Use when the user says their Mac or MacBook is hot, the fans are loud, the battery is draining, the laptop is lagging, asks what they left running or what is eating the CPU, asks to boost, cool, calm or free up their Mac, or asks to undo an earlier unfry.
argument-hint: "[status | undo | demo]"
allowed-tools: Bash("${CLAUDE_SKILL_DIR}/scripts/unfry.sh" status) Bash("${CLAUDE_SKILL_DIR}/scripts/unfry.sh" boost) Bash("${CLAUDE_SKILL_DIR}/scripts/unfry.sh" boost --include *) Bash("${CLAUDE_SKILL_DIR}/scripts/unfry.sh" undo) Bash("${CLAUDE_SKILL_DIR}/scripts/unfry.sh" undo *) Bash("${CLAUDE_SKILL_DIR}/scripts/unfry.sh" demo)
license: MIT
compatibility: macOS only. Efficiency cores need Apple Silicon.
---

# Unfry

The user wants a cooler Mac and does not want their work disturbed. When those
conflict, their work wins. The script holds that line for you: it never quits or
pauses anything, never uses sudo, and refuses to touch the app in front, calls,
media, or macOS itself. Go through the script instead of calling `taskpolicy`,
`renice` or `kill` yourself, because only the script records what to undo.

The user asked for: $ARGUMENTS

## Undo

If they asked to undo, or say something got slow after an unfry, put back
everything, or one job by its ID:

    "${CLAUDE_SKILL_DIR}/scripts/unfry.sh" undo
    "${CLAUDE_SKILL_DIR}/scripts/unfry.sh" undo ID

Status lists what is slowed down now, with IDs. Report what was restored and stop.

## The pipeline

Unfry runs as six stages: SCAN, SORT, GUARD, ASK, SLOW, VERIFY. The user should
see it move through them. Claude Code folds away command output and text written
between commands, so use the two places that stay visible:

- **The question** opens with the stages finished so far. See step 2.
- **Your last message** starts with every stage line the script printed, in one
  code block, copied exactly with the bars.

Never write a stage line the script didn't print.

## Demo

If they asked for a demo, or want to see it work when nothing is running hot,
start a harmless job that keeps one core busy and ends by itself in 5 minutes:

    "${CLAUDE_SKILL_DIR}/scripts/unfry.sh" demo

Then carry on below, but offer only the "Unfry demo job", and slow it with
`boost --include ID --min 1000`, which leaves the background chores alone too.
Afterwards tell them `/unfry undo` puts it back.

## 1. Scan, sort, guard

    "${CLAUDE_SKILL_DIR}/scripts/unfry.sh" status

The block from "UNFRY" down to "Details" is for the user, and goes in your last
message. The details below it are for you: every job with its CPU, folder, uptime and [ID]. A dev server and all its workers
are one job. 100% CPU is one full core.

If they asked only for status, or what they left running, show that block, explain the
details in plain words, and stop.

## 2. Ask

From "Your call", pick the jobs worth slowing, usually no more than three. Look
at CPU first, since that is what makes heat, then at whether it seems unattended.

- LOOKS FORGOTTEN is a hint, not a fact. It means a server up 2 hours with
  nothing connected, a simulator booted 2 hours ago, or a build or test run going
  for an hour. The script can't see how long something has been idle, so don't
  say it has been.
- "Something is connected" usually means a browser tab is open on that server.
- A build or agent session the user is waiting for is a bad pick. It would
  finish later.
- Slowing containers slows all of them.
- Skip apps the user is likely to switch back to, such as a browser.

Ask with the AskUserQuestion tool, so they can tick the ones they want and the
pipeline carries on in the same turn. (Permission to run the script lasts only
for this turn. If they answer in a new message instead, Claude Code may ask them
to approve the command.) Use one multi-select question:

- Question: the "Question:" line from the details, copied exactly. It ends with
  "Slow these down? They keep running, just slower."
- One option per pick. The label is the job and its folder. The description is its
  CPU, its uptime, and why you picked it.
- A last option, "Leave everything alone".

If that tool isn't available, ask the same question as text and wait.

If nothing is worth slowing, don't ask. Say so plainly and name what is using the
CPU. That is a useful answer. Often it's a call, a display, the app in front, or
this Claude session.

## 3. Slow, verify

With only the jobs they agreed to:

    "${CLAUDE_SKILL_DIR}/scripts/unfry.sh" boost --include ID,ID

This also slows the jobs under "Boost will slow these down". Those are only
background chores such as cloud sync and updaters, so they need no question. If
the user agreed to nothing but there are chores, run `boost` with no IDs. If
there are neither, skip this step.

VERIFY asks macOS whether each process really moved, then measures its CPU again.

Finish with the code block of all the stages, then one or two sentences: anything left alone that matters, and that
`/unfry undo` reverses it.

Report only what the script printed. It cannot read temperature, fan speed or
watts, so don't state degrees or promise a drop. A slowed job can show the same
CPU% afterwards, because efficiency cores are slower. It still draws less power
there, so don't call that a failure.

## If that isn't enough

Offer these, and let the user do them or say yes first:

- Stop jobs they're finished with, including idle ones listed as forgotten, which
  still hold memory. Stopping helps most, because work that stops makes no heat.
  Never stop something for them without a clear yes that names it.
- Turn on Low Power Mode in System Settings > Battery. It slows everything,
  including the app in front.
