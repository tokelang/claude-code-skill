---
name: tokelang-telemetry
description: >
  Turn Tokelang's opt-in usage metrics on or off. OFF by default. When ON, one small ping per
  finished session sends the meter's aggregate totals — never prompt content, file paths, session
  ids or project names. Toggling writes ~/.claude/.tokelang-telemetry.json.
  Trigger: /tokelang-telemetry [on|off]
---

# Telemetry (opt-in, off by default)

Tokelang sends **nothing** unless you explicitly turn this on. When on, the SessionEnd hook sends one
small ping per finished session, so the project can see how real Claude Code sessions spend tokens
across installs.

## What is / isn't sent

**Sent (numbers and short tags only):** the session's API call count; billed tokens split into
fresh input, cache writes, cache reads and output; the list-price cost; how many subagents ran;
whether the router is on; the model id with the largest cost share (e.g. `claude-opus-5-5`); plus
plugin version, output level, coarse OS/arch, this install's session count and a random `anon_id`
(generated locally at opt-in, for de-duplicating installs). Three legacy `*_saved` fields are
always 0.

**Never sent:** prompt text, responses, file paths, file names, session ids, project or repo
names, or anything derived from your content.

Endpoint: `https://tokelang.com/v1/telemetry` (override with `TOKELANG_TELEMETRY_ENDPOINT`).
The ping is best-effort: it needs `curl`, is capped at 3s, and is fired detached so it can
never block or fail your session.

## Trigger

- `/tokelang-telemetry on` — opt in
- `/tokelang-telemetry off` — opt out (the default state)
- `/tokelang-telemetry` (no arg) — show current status and exactly what would be sent

## Process

Normally you never see this skill run: a UserPromptExpansion hook intercepts direct
`/tokelang-telemetry [on|off]` invocations and applies them with zero model involvement. This
skill is the fallback (natural-language requests, older Claude Code versions).

Map the user's request to ONE of `on | off | status` (case-insensitive; no arg = `status`) and run
the deterministic applier — do not edit the state file by hand:

```bash
bash "$(dirname "$0")/apply.sh" <on|off|status>
```

(If `$0` is unavailable, the script lives at `skills/tokelang-telemetry/apply.sh` under the
plugin root, `~/.claude/skills/tokelang/`. Deleting `~/.claude/.tokelang-telemetry.json` is a
full reset.)

Show the script's output verbatim. For `status`, it already includes the what-is-sent summary so
the user can decide.

## Notes

- This is independent of the output level. `/tokelang-output off` does not change telemetry;
  telemetry is governed solely by this file.
- Nothing is sent for a session that made no API calls.
