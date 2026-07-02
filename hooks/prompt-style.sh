#!/usr/bin/env bash
# Tokelang UserPromptSubmit hook — inject the output-style directive on EVERY prompt.
# Replaces the one-shot SessionStart injection: a single session-start nudge can scroll out of the
# context window or be forgotten over a long session (Caveman injects per-turn for exactly this
# reason). Re-injecting a tiny directive alongside each prompt keeps it reliably in force.
#
# The injected text is instructions ONLY — no "Tokelang is active", no level name, no off-switch
# reminder. Smaller = fewer tokens per turn.
#
# Reads stdin: the UserPromptSubmit event JSON (unused; consumed to avoid SIGPIPE).
# Writes stdout: { hookSpecificOutput: { additionalContext: "<directive>" } }, or {} when off.

set -euo pipefail

LEVEL_FILE="${HOME}/.claude/.tokelang-level"
LEVEL="lite"
[[ -f "${LEVEL_FILE}" ]] && LEVEL="$(tr -d '[:space:]' < "${LEVEL_FILE}" 2>/dev/null || echo lite)"
[[ -z "${LEVEL}" ]] && LEVEL="lite"
case "${LEVEL}" in 1|2) LEVEL="lite" ;; 3) LEVEL="full" ;; esac   # legacy numeric levels

cat >/dev/null 2>&1 || true   # consume the event JSON

case "${LEVEL}" in
  off)
    echo '{}'; exit 0 ;;
  full)
    STYLE="Be terse: fragments ok, drop articles where unambiguous, prefer bullets/key:value over prose. Keep code and quotes verbatim." ;;
  *)
    STYLE="Be concise: answer first, drop filler, hedges, and pleasantries." ;;
esac

jq -n --arg s "${STYLE}" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $s}}'
