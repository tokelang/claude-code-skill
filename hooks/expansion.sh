#!/usr/bin/env bash
# Tokelang UserPromptExpansion hook — makes /tokelang-output behave like a native /model-style
# command: intercept the slash command BEFORE it expands into a prompt, set the level via the
# deterministic applier, show the result to the user, and BLOCK the expansion so the model is never
# invoked (zero tokens).
#
# SAFETY / non-regression: if this hook can't confidently parse a `/tokelang-output <off|lite|full>`
# invocation, it emits `{}` and does nothing — the normal skill then handles the command as before.
# So the worst case is identical to not having this hook.
#
# Reads stdin: the UserPromptExpansion event JSON (schema not fully documented — we scan the raw
# text robustly and also log it for inspection).
# Writes stdout: JSON. On a handled command: block + show result. Otherwise: {}.

set -euo pipefail

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(dirname "$(dirname "$(readlink -f "$0")")")}"
APPLY="${PLUGIN_ROOT}/skills/tokelang-output/apply.sh"
DEBUG="${HOME}/.claude/.tokelang-expansion-debug.json"

STDIN_JSON="$(cat)"

# Log the raw event so we can confirm the real schema from a live run (overwrite each time; no PII
# beyond the command the user just typed).
{ printf '%s\n' "${STDIN_JSON}"; } > "${DEBUG}" 2>/dev/null || true

# Robustly extract "/tokelang-output <level>" from anywhere in the event text, regardless of which
# field carries the command. Matches: tokelang-output off|lite|full (case-insensitive).
LEVEL="$(printf '%s' "${STDIN_JSON}" \
  | grep -oiE "tokelang-output[[:space:]\"':]+(off|lite|full)" \
  | grep -oiE "(off|lite|full)" | tail -1 | tr '[:upper:]' '[:lower:]' || true)"

# No parseable level (e.g. bare `/tokelang-output` status view, or not our command) → do nothing,
# let the skill handle it normally.
if [[ -z "${LEVEL}" ]]; then
  echo '{}'
  exit 0
fi

# Deterministically apply it (writes ~/.claude/.tokelang-level; no model, no engine call).
RESULT="$(bash "${APPLY}" "${LEVEL}" 2>&1 || echo "tokelang-output: failed to set ${LEVEL}")"

# Block the expansion (no model turn) and show the result to the user.
# We set several user-facing / blocking fields because the exact display path for this event is not
# fully documented; the redundant ones are harmless and the live run tells us which one renders.
jq -n --arg msg "${RESULT}" '{
  decision: "block",
  reason: $msg,
  continue: false,
  stopReason: $msg,
  systemMessage: $msg,
  suppressOutput: true,
  hookSpecificOutput: { hookEventName: "UserPromptExpansion" }
}'
