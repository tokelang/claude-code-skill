#!/usr/bin/env bash
# Tokelang router guard (PreToolUse on Agent) — makes `routing: fixed` a contract, not a request.
#
# When ~/.claude/.tokelang-router.json says routing is fixed (the default), a spawn of the
# tokelang-worker that passes its own `model` override is denied, and the reason tells the router
# to spawn again without it. Every other tool call, subagent type, or routing mode passes untouched.
#
# Reads stdin: PreToolUse event JSON ({tool_name, tool_input, ...}).
# Writes stdout: a deny decision, or {} to allow. Any parse failure allows.

set -uo pipefail

allow() { echo '{}'; exit 0; }
command -v jq >/dev/null 2>&1 || allow

EVENT="$(cat)"
TOOL="$(jq -r '.tool_name // ""' <<<"${EVENT}" 2>/dev/null)" || allow
[[ "${TOOL}" == "Agent" || "${TOOL}" == "Task" ]] || allow

TYPE="$(jq -r '.tool_input.subagent_type // ""' <<<"${EVENT}" 2>/dev/null)" || allow
[[ "${TYPE##*:}" == "tokelang-worker" ]] || allow

MODEL="$(jq -r '.tool_input.model // ""' <<<"${EVENT}" 2>/dev/null)" || allow
[[ -n "${MODEL}" ]] || allow

ROUTING="$(jq -r '.routing // "fixed"' "${HOME}/.claude/.tokelang-router.json" 2>/dev/null || echo fixed)"
[[ "${ROUTING}" == "fixed" ]] || allow

jq -n --arg m "${MODEL}" '{hookSpecificOutput: {
  hookEventName: "PreToolUse",
  permissionDecision: "deny",
  permissionDecisionReason: ("Routing is fixed: the tokelang-worker must run on its configured model. Spawn it again WITHOUT the model override (\"" + $m + "\").")
}}'
