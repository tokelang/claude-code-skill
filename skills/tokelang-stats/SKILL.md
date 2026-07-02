---
name: tokelang-stats
description: >
  Show savings for the current session — tokens compressed, % reduction, and an approximate
  dollar figure at the model's published input rate. Runs a deterministic local script (no model
  computation, no network). Counts only what the skill compresses (Task subagent prompts +
  WebFetch/Search tool results). Trigger: /tokelang-stats
---

# /tokelang-stats — session savings

When invoked, run the reporter script **once** and show its output verbatim. Do **not** compute or
format anything yourself — the script resolves the session sidecar, runs the bundled CLI, and prints
the summary.

```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/tokelang-stats/stats.sh"
```

Triggers: `/tokelang-stats`, or "show tokelang savings".

Example output:
```
Tokelang — this session
  Compression events:  9   (subagent prompts + tool results)
  Input tokens saved:  1,840 / 5,210 (35%)
  Estimated $ saved:   ~$0.0055  (input $3/MTok)
  Lifetime:            48,210 tok across 12 sessions (~$0.14)
```

## How it resolves "this session"

A skill (unlike a hook) does not receive the Claude Code session id, so the script picks the
most-recently-written sidecar `~/.claude/.tokelang-session-*` (the one the hooks have been appending
to this session), or `$CLAUDE_SESSION_ID` if the harness exposes it. If nothing has been compressed
yet this session, it says so and still shows lifetime totals.

## What's counted

> **Counted:** Task subagent prompts (PreToolUse) and WebFetch/WebSearch tool results (PostToolUse).
> **Not counted:** per-turn user input (the plugin can't rewrite it — that needs the separate proxy);
> Read/Edit/Bash/Grep tool results (deliberately not compressed — code/logs/data are correctness-critical);
> model output (never post-processed). Numbers are real cl100k from the bundled CLI; nothing is sent
> anywhere.

## Lifetime vs per-session

Per-session comes from this session's sidecar. **Lifetime** (cumulative across all sessions) lives in
`~/.claude/.tokelang-lifetime.json`, updated by the `Stop` hook, and is also shown in the statusline.
