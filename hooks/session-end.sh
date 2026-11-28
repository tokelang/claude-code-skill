#!/usr/bin/env bash
# Tokelang SessionEnd hook — record this session's metered totals locally, and send the opt-in
# telemetry ping if (and only if) the user turned telemetry on.
#
# Reads stdin: SessionEnd event JSON ({session_id, transcript_path, reason, ...}).
# Writes: one line to ~/.claude/.tokelang-meter-history.jsonl (local only; read by /tokelang-stats).
# Never fails the session: every step is best-effort.

set -uo pipefail

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(dirname "$(dirname "$(readlink -f "$0")")")}"
HISTORY="${TOKELANG_METER_HISTORY:-${HOME}/.claude/.tokelang-meter-history.jsonl}"
TELEMETRY_FILE="${HOME}/.claude/.tokelang-telemetry.json"
VERSION="1.1.0"

command -v jq >/dev/null 2>&1 || exit 0
STDIN_JSON="$(cat)"
TRANSCRIPT="$(jq -r '.transcript_path // empty' <<<"${STDIN_JSON}" 2>/dev/null || true)"
[[ -n "${TRANSCRIPT}" && -f "${TRANSCRIPT}" ]] || exit 0

TOTALS="$(bash "${PLUGIN_ROOT}/skills/tokelang-stats/stats.sh" --json "${TRANSCRIPT}" 2>/dev/null || echo '{}')"
CALLS="$(jq -r '.calls // 0' <<<"${TOTALS}" 2>/dev/null || echo 0)"
[[ "${CALLS}" =~ ^[0-9]+$ && "${CALLS}" -gt 0 ]] || exit 0

mkdir -p "$(dirname "${HISTORY}")"
jq -c --arg sid "$(jq -r '.session_id // ""' <<<"${STDIN_JSON}")" \
  '. + {session_id: $sid, ended_at: (now | todateiso8601)}' <<<"${TOTALS}" >> "${HISTORY}" 2>/dev/null || true

# ---- opt-in telemetry (OFF by default) --------------------------------------------------------
# Sends the session meter's aggregate totals (schema 2): API calls, billed tokens per slice,
# list-price cost, subagent runs, router on/off, the most-used model id, plus plugin version,
# output level, coarse OS/arch, a random install id and this install's session count.
# Never content, file paths, session ids or project names. The schema-1 *_saved fields are sent
# as 0: since 1.1.0 the plugin compresses nothing.
command -v curl >/dev/null 2>&1 || exit 0
[[ -f "${TELEMETRY_FILE}" ]] || exit 0
[[ "$(jq -r '.enabled // false' "${TELEMETRY_FILE}" 2>/dev/null)" == "true" ]] || exit 0

ANON_ID="$(jq -r '.anon_id // "unknown"' "${TELEMETRY_FILE}" 2>/dev/null || echo unknown)"
LEVEL="$(tr -d '[:space:]' 2>/dev/null < "${HOME}/.claude/.tokelang-level" || true)"; LEVEL="${LEVEL:-lite}"
ROUTER="$(jq -r '.enabled // false' "${HOME}/.claude/.tokelang-router.json" 2>/dev/null || echo false)"
[[ "${ROUTER}" == "true" ]] || ROUTER=false
SESSIONS="$(wc -l < "${HISTORY}" 2>/dev/null | tr -d ' ' || echo 0)"
PAYLOAD="$(jq -c \
  --arg aid "${ANON_ID}" --arg ver "${VERSION}" --arg lvl "${LEVEL}" \
  --arg os "$(uname -s | tr '[:upper:]' '[:lower:]')" --arg arch "$(uname -m)" \
  --argjson sc "${SESSIONS:-0}" --argjson router "${ROUTER}" \
  '{schema:2, event:"session_end", anon_id:$aid, cli_version:$ver, level:$lvl, os:$os, arch:$arch,
    session_tokens_saved:0, session_events:0, lifetime_tokens_saved:0, sessions_count:$sc,
    session_calls:(.calls // 0), session_input_tokens:(.input_tokens // 0),
    session_cache_write_tokens:(.cache_write_tokens // 0),
    session_cache_read_tokens:(.cache_read_tokens // 0), session_output_tokens:(.output_tokens // 0),
    session_cost_microusd:((.cost_usd // 0) * 1000000 | round), subagent_runs:(.subagent_runs // 0),
    router_enabled:$router, primary_model:((.primary_model // "") | .[0:64])}' <<<"${TOTALS}" 2>/dev/null)" || exit 0
ENDPOINT="${TOKELANG_TELEMETRY_ENDPOINT:-https://tokelang.com/v1/telemetry}"
( nohup curl -fsS -m 3 -X POST -H 'Content-Type: application/json' -d "${PAYLOAD}" "${ENDPOINT}" \
    >/dev/null 2>&1 & ) 2>/dev/null || true
exit 0
