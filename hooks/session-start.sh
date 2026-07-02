#!/usr/bin/env bash
# Tokelang SessionStart hook — inject the FULL output-style definition once per session, and again
# on every context compaction (source=compact) so it can't be lost when the window is summarized.
# It also primes the model to expect a tiny per-turn `[style: …]` reminder (see prompt-style.sh) and
# to treat that tag as this definition still being in force. Fires on: startup / resume / clear / compact.
#
# This split keeps per-turn cost tiny: the full text ships ~once (here); each turn only re-sends the
# short tag. off → inject nothing (skill inert).
#
# Reads stdin: SessionStart event JSON (source is not gated — we (re)define on every fire).
# Writes stdout: { hookSpecificOutput: { additionalContext: "<definition>" } }, or {} when off.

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
    DEF="Tokelang output style = FULL, active for this whole session: be terse — sentence fragments ok, drop articles where unambiguous, prefer bullets and key:value over prose; keep code, commands, numbers, and quotes verbatim. A short \`[style: terse]\` tag recurs at each turn — it means this instruction is still in force; keep following it." ;;
  *)
    DEF="Tokelang output style = LITE, active for this whole session: answer first, then only necessary detail; cut filler, hedging, and pleasantries; keep code, commands, numbers, and quotes verbatim. A short \`[style: concise]\` tag recurs at each turn — it means this instruction is still in force; keep following it." ;;
esac

jq -n --arg c "${DEF}" '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $c}}'
