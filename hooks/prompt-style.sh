#!/usr/bin/env bash
# Tokelang UserPromptSubmit hook — re-inject a TINY style reminder tag on every prompt.
# The full style definition is shipped once by session-start.sh (and refreshed on compaction). This
# hook only re-sends a ~3-token tag each turn so the model doesn't forget the style, without paying
# the full-text cost per turn. The tag matches the one the SessionStart definition told the model to
# expect. off → inject nothing.
#
# Reads stdin: UserPromptSubmit event JSON (unused; consumed to avoid SIGPIPE).
# Writes stdout: { hookSpecificOutput: { additionalContext: "<tag>" } }, or {} when off.

set -euo pipefail

LEVEL_FILE="${HOME}/.claude/.tokelang-level"
LEVEL="lite"
[[ -f "${LEVEL_FILE}" ]] && LEVEL="$(tr -d '[:space:]' < "${LEVEL_FILE}" 2>/dev/null || echo lite)"
[[ -z "${LEVEL}" ]] && LEVEL="lite"
case "${LEVEL}" in 1|2) LEVEL="lite" ;; 3) LEVEL="full" ;; esac   # legacy numeric levels

cat >/dev/null 2>&1 || true   # consume the event JSON

case "${LEVEL}" in
  off)  echo '{}'; exit 0 ;;
  full) TAG="[style: terse]" ;;
  *)    TAG="[style: concise]" ;;
esac

jq -n --arg s "${TAG}" '{hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: $s}}'
