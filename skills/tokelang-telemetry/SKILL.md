---
name: tokelang-telemetry
description: >
  Turn Tokelang's opt-in usage metrics on or off. OFF by default. When ON, only AGGREGATE
  token-savings counts are sent (per session) — never prompt content, file paths, or session
  ids. Toggling writes ~/.claude/.tokelang-telemetry.json. Trigger: /tokelang-telemetry [on|off]
---

# Telemetry (opt-in, off by default)

Tokelang sends **nothing** unless you explicitly turn this on. When on, the Stop hook sends one
small aggregate ping per session so the project can see real-world savings in the aggregate.

## What is / isn't sent

**Sent (aggregate only):** schema version, CLI version, level, coarse OS/arch, this session's
`tokens_saved` + event count, and lifetime `tokens_saved` + session count, plus a random
`anon_id` (generated locally at opt-in, for de-duplicating installs).

**Never sent:** prompt text, responses, file paths, file names, session ids, repo info, or
anything derived from your content. The session sidecar the ping is built from only ever stores
`surface,orig_tokens,comp_tokens,timestamp` per event — there is no content in it to leak.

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

- This is independent of the output-compression level. Turning the skill off (`/tokelang-output off`) does not
  change telemetry; telemetry is governed solely by this file.
- No metrics are sent for sessions with zero compression events (the Stop hook exits early when
  there is no sidecar).
