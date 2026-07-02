---
name: tokelang-output
description: >
  The Tokelang output-compression dial. `/tokelang-output off|lite|full` sets how aggressively the
  skill shrinks what flows through the model: WebFetch/WebSearch tool results, subagent briefs, and
  the model's own verbosity — each guarded by a semantic validator that refuses any fold that would
  drop meaning. Default is `lite`. `/tokelang-output` with no argument shows the current level. Apache 2.0.
---

# /tokelang-output — the output-compression dial

When invoked, translate the user's request into **exactly one** call to the applier script, run it,
and show its output verbatim (it prints the resulting state). Do **not** edit any settings files
yourself — the script does it deterministically.

Applier: `bash "${CLAUDE_PLUGIN_ROOT}/skills/tokelang-output/apply.sh" <arg>`

## Map the request → argument

| User says (examples) | Run |
|---|---|
| "status", "show level", no args | `apply.sh` (no argument) |
| "off", "disable", "turn it off", "stop compressing" | `apply.sh off` |
| "lite", "gentle", "turn it down", "default" | `apply.sh lite` |
| "full", "aggressive", "max", "compress harder" | `apply.sh full` |

Valid levels: `off lite full`. Anything else → the script prints usage; relay it.

## What each level does

| Surface (all automatic) | off | lite (default) | full |
|---|---|---|---|
| WebFetch / WebSearch results | — | compressed (conservative) | compressed (deeper) |
| Output style nudge | — | "be concise" | terse / fragments OK |
| Subagent briefs (Task prompts) | — | compressed | compressed |

Read/Edit/Bash/Grep tool results are **never** touched (code, logs, and data are correctness-critical).
The skill does **not** compress the prompts you type — Claude Code's hooks can't rewrite user input.

## How it persists (why it's a dotfile, not settings.json)

The level lives in `~/.claude/.tokelang-level` (a one-word file), **not** in `~/.claude/settings.json`.
Claude Code validates settings.json against a schema and rejects unknown keys like `tokelang.level`,
so the dial writes its own file instead. The hooks read the same file. Takes effect on the hooks' next
fire — no restart needed.

## Why compress

Compressed context saves tokens **and** helps the model reason: Hakim 2026
([arXiv:2604.00025](https://arxiv.org/abs/2604.00025)) found brevity constraints improve accuracy by
up to 26 points. The verbose English around a request is a parsing tax; stripping it helps.

## Validator — nothing important gets dropped

Every fold passes a semantic validator before it replaces the original: content-recall floor plus hard
zones that are never rewritten — negations (`not`, `never`, `only`), numbers/thresholds, code blocks,
URLs, file paths, regex, quoted strings, contract vocabulary (`shall`, `must`). If a candidate fails,
the **original passes through unchanged**.

## Related commands

| Command | What it does |
|---|---|
| `/tokelang-stats` | Session savings: tokens saved, % reduction, ~$ |
| `/tokelang-router …` | Optional cheap-router / expensive-worker cost routing (off by default) |
| `/tokelang-telemetry on\|off` | Opt-in aggregate metrics (off by default; never content) |

Uninstall: `rm -rf ~/.claude/skills/tokelang`. Engine runs locally; no telemetry unless you opt in.
