#!/usr/bin/env bash
# Tokelang UserPromptExpansion hook — makes the deterministic tokelang commands behave like native
# /model-style commands: intercept the slash command BEFORE it expands into a prompt, run the
# matching deterministic script, show the result to the user, and BLOCK the expansion so the model
# is never invoked (zero tokens).
#
# Event schema (verified live on Claude Code 2.1.198):
#   { "hook_event_name": "UserPromptExpansion", "expansion_type": "slash_command",
#     "command_name": "tokelang:tokelang-output",   <- ALWAYS plugin-namespaced, even when the
#     "command_args": "full",                          user types the flat /tokelang-output form
#     "command_source": "plugin",
#     "prompt": "/tokelang:tokelang-output full", "session_id": "...", ... }
#
# This hook is registered WITHOUT a matcher and dispatches on command_name itself: hooks.json
# matchers are full-string anchored against the NAMESPACED name (a bare "tokelang-output" matcher
# never fires), and in-script dispatch stays correct under every matcher semantic.
#
# Handled zero-token: tokelang-output (set/status), tokelang-stats, tokelang-router
# (status/on/off/enable/disable/set/preset), tokelang-telemetry (on/off/status).
#
# SAFETY / non-regression: on any parse failure, unknown args, missing script, or script error,
# emit `{}` and do nothing — the normal skill then handles the command as before. The worst case
# is identical to not having this hook.

set -euo pipefail

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(dirname "$(dirname "$(readlink -f "$0")")")}"
DEBUG="${HOME}/.claude/.tokelang-expansion-debug.json"

STDIN_JSON="$(cat)"

# Log the raw event (overwrite each time) — this is how an install is validated: if this file is
# absent after running a /tokelang-* command, the hook is not firing.
{ printf '%s\n' "${STDIN_JSON}"; } > "${DEBUG}" 2>/dev/null || true

passthrough() { echo '{}'; exit 0; }

command -v jq >/dev/null 2>&1 || passthrough

NAME="$(jq -r '.command_name // ""' <<<"${STDIN_JSON}" 2>/dev/null || true)"
ARGS="$(jq -r '.command_args // ""' <<<"${STDIN_JSON}" 2>/dev/null || true)"
SID="$(jq -r '.session_id // ""' <<<"${STDIN_JSON}" 2>/dev/null || true)"
TP="$(jq -r '.transcript_path // ""' <<<"${STDIN_JSON}" 2>/dev/null || true)"
BASE="${NAME##*:}"   # strip the plugin namespace: tokelang:tokelang-output -> tokelang-output

# Block the expansion (no model turn) and show the result to the user.
# `reason` is what the TUI renders on a blocked expansion (verified 2.1.198: without it the user
# sees a bare "Blocked by hook"); systemMessage is kept as insurance for other display paths.
block() {
  jq -n --arg msg "$1" '{
    decision: "block",
    reason: $msg,
    systemMessage: $msg,
    suppressOutput: true,
    hookSpecificOutput: { hookEventName: "UserPromptExpansion" }
  }'
  exit 0
}

run_or_passthrough() {
  # $@ = script + args. Blocks with the script output on success; passes through on any failure.
  local out
  [[ -f "$1" ]] || passthrough
  if out="$(bash "$@" 2>&1)"; then block "${out}"; else passthrough; fi
}

case "${BASE}" in
  tokelang-output)
    LEVEL="$(awk '{print tolower($1)}' <<<"${ARGS}")"
    case "${LEVEL}" in
      "" | off | lite | full | 1 | 2 | 3)
        # bare = status view; otherwise set the level. Both fully deterministic.
        run_or_passthrough "${PLUGIN_ROOT}/skills/tokelang-output/apply.sh" ${LEVEL:+"${LEVEL}"}
        ;;
      *)
        passthrough   # unrecognized args (e.g. a free-text question) -> let the skill handle it
        ;;
    esac
    ;;
  tokelang-stats)
    CLAUDE_SESSION_ID="${SID}" run_or_passthrough "${PLUGIN_ROOT}/skills/tokelang-stats/stats.sh" ${TP:+"${TP}"}
    ;;
  tokelang-router)
    read -r -a RA <<<"${ARGS}" || true
    SUB="$(echo "${RA[0]:-status}" | tr '[:upper:]' '[:lower:]')"
    case "${SUB}" in
      status | on | off | enable | disable | set | preset)
        # apply.sh validates keys/values itself; on any error it exits nonzero -> passthrough
        run_or_passthrough "${PLUGIN_ROOT}/skills/tokelang-router/apply.sh" "${SUB}" "${RA[@]:1}"
        ;;
      *)
        passthrough   # free-text request -> let the skill map it to a subcommand
        ;;
    esac
    ;;
  tokelang-telemetry)
    SUB="$(awk '{print tolower($1)}' <<<"${ARGS}")"
    case "${SUB}" in
      "" | on | off | status)
        run_or_passthrough "${PLUGIN_ROOT}/skills/tokelang-telemetry/apply.sh" ${SUB:+"${SUB}"}
        ;;
      *)
        passthrough
        ;;
    esac
    ;;
  *)
    passthrough
    ;;
esac

passthrough
