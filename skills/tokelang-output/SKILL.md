---
name: tokelang-output
description: >
  The Tokelang output-style dial. `/tokelang-output off|lite|full` sets how concise Claude's replies
  are, by adding a short style instruction at session start and a few-token reminder each turn.
  Default is `lite`. `/tokelang-output` with no argument shows the current level. Apache 2.0.
---

# /tokelang-output — the output-style dial

When invoked, translate the user's request into **exactly one** call to the applier script, run it,
and show its output verbatim. Do **not** edit any settings files yourself.

Applier: `bash "${CLAUDE_PLUGIN_ROOT}/skills/tokelang-output/apply.sh" <arg>`

## Map the request → argument

| User says (examples) | Run |
|---|---|
| "status", "show level", no args | `apply.sh` (no argument) |
| "off", "disable", "turn it off" | `apply.sh off` |
| "lite", "gentle", "default" | `apply.sh lite` |
| "full", "terse", "max" | `apply.sh full` |

Valid levels: `off lite full`. Anything else → the script prints usage; relay it.

## What each level does

| Level | Instruction added |
|---|---|
| off | none |
| lite (default) | answer first; cut filler, hedging and pleasantries |
| full | terse: fragments allowed, bullets and key:value preferred |

At every level, code, commands, numbers and quotes are kept verbatim. The full instruction is added
once per session (and again after compaction); each turn then carries only a tag of a few tokens.

What this does **not** do: it does not rewrite your prompts, tool results or files, and it does not
change thinking. It asks the model to write less. Check the effect with `/tokelang-stats`, which shows
the output share of the bill.

## Where the level lives

`~/.claude/.tokelang-level`, a one-word file. Not `~/.claude/settings.json`: Claude Code validates that
file and rejects unknown keys. Takes effect on the next turn.

## Related commands

| Command | What it does |
|---|---|
| `/tokelang-stats` | Where this session's tokens and money went |
| `/tokelang-router …` | Optional cheap-router / expensive-worker setup (off by default) |
| `/tokelang-telemetry on\|off` | Opt-in session-count ping (off by default; never content) |
