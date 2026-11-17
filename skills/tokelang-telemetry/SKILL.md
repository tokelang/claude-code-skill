---
name: tokelang-telemetry
description: >
  Turn Tokelang's opt-in usage ping on or off. OFF by default. When ON, one small ping per
  finished session says that an install is in use — never prompt content, file paths, session ids,
  costs or token counts. Toggling writes ~/.claude/.tokelang-telemetry.json.
  Trigger: /tokelang-telemetry [on|off]
---

# Telemetry (opt-in, off by default)

Tokelang sends **nothing** unless you explicitly turn this on. When on, the SessionEnd hook sends one
small ping per finished session, so the project can count how many installs are actually used.

## What is / isn't sent

**Sent:** schema version, plugin version, output level and whether the router is on, coarse
OS/arch, how many sessions this install has recorded, and a random `anon_id` (generated locally
at opt-in, for de-duplicating installs). Three `*_saved` fields are always 0; they remain only
because the endpoint's schema requires them.

**Never sent:** prompt text, responses, file paths, file names, session ids, repo info, costs,
token counts, or anything derived from your content.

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
