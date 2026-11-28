#!/usr/bin/env bash
# Tokelang telemetry toggle — deterministic entry point for /tokelang-telemetry.
# Both the UserPromptExpansion hook (zero-token path) and the skill (fallback path) run this;
# nothing is left to the model. State: ~/.claude/.tokelang-telemetry.json — {enabled, anon_id}.
# OFF by default; `on` preserves an existing anon_id; `off` keeps the anon_id so re-enabling
# reuses it (delete the file for a full reset).

set -euo pipefail

F="${HOME}/.claude/.tokelang-telemetry.json"

what_sent() {
  echo "  When ON, one ping per finished session with the meter's totals: API calls, billed"
  echo "  tokens per slice, list-price cost, subagent runs, router on/off, most-used model id,"
  echo "  plus plugin version, output level, coarse OS/arch, session count, random anon_id."
  echo "  Never content, file paths, session ids or project names."
  echo "  Endpoint: https://tokelang.com/v1/telemetry"
}

cmd="$(echo "${1:-status}" | tr '[:upper:]' '[:lower:]')"
case "${cmd}" in
  on)
    AID="$(jq -r '.anon_id // empty' "${F}" 2>/dev/null || true)"
    [[ -z "${AID}" ]] && AID="$(cat /proc/sys/kernel/random/uuid 2>/dev/null || uuidgen 2>/dev/null || python3 -c 'import uuid;print(uuid.uuid4())' 2>/dev/null || echo "anon-$(date +%s)-${RANDOM}")"
    mkdir -p "${HOME}/.claude"
    jq -n --arg aid "${AID}" '{enabled:true, anon_id:$aid}' > "${F}"
    echo "Telemetry ON. Aggregate session totals only — never content. anon_id=${AID}"
    ;;
  off)
    AID="$(jq -r '.anon_id // empty' "${F}" 2>/dev/null || true)"
    mkdir -p "${HOME}/.claude"
    jq -n --arg aid "${AID}" '{enabled:false} + (if $aid=="" then {} else {anon_id:$aid} end)' > "${F}"
    echo "Telemetry OFF. Nothing will be sent."
    ;;
  status)
    if [[ -f "${F}" && "$(jq -r '.enabled // false' "${F}" 2>/dev/null)" == "true" ]]; then
      echo "Telemetry: ON  (anon_id=$(jq -r '.anon_id // "?"' "${F}"))"
    else
      echo "Telemetry: OFF (default)"
    fi
    what_sent
    ;;
  *)
    echo "usage: apply.sh [on|off|status]" >&2
    exit 1
    ;;
esac
