# Changelog

## 1.1.0 — unreleased

**Removed**
- Subagent-prompt compression (PreToolUse) and WebFetch/WebSearch result compression (PostToolUse).
  In our testing the compression changed a quoted string in a subagent brief and the subagent built
  the wrong file, for a small saving. The PreToolUse hook had also stopped firing when Claude Code
  renamed the `Task` tool to `Agent`.
- The downloaded engine binary. Nothing in the plugin needs it any more, so it installs only
  readable shell scripts and Markdown.
- The statusline savings counter and the Stop hook that fed it.

**Added**
- `/tokelang-stats` is now a session meter: billed tokens per model from the session transcript,
  cost at list prices, the share of each slice, subagent cost, and a lifetime total.
- SessionEnd hook that records each finished session's totals locally.
- Router guard: with `routing: fixed`, a PreToolUse hook rejects worker spawns that override the model.
- `.claude-plugin/marketplace.json`, so the repo installs with `claude plugin install tokelang@tokelang`.

**Changed**
- Router: relays every worker result in full, resumes the worker for follow-ups instead of
  respawning, and never overrides the worker model under fixed routing.
- Telemetry (still opt-in, off by default) sends the meter's aggregate totals once per finished
  session (schema 2): API calls, billed tokens per slice, list-price cost, subagent runs, router
  on/off and the most-used model id. Never content, paths, session ids or project names. Needs the
  server's schema-2 endpoint; an older server ignores the extra fields.
- The npx installer copies files only and replaces an older install in place.

## 1.0.1 — 2026-07-02

Zero-token slash commands, cost router, tool-result compression.
