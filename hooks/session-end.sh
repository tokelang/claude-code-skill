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
# Sends a session-count ping only: version, output level, router on/off as the level tag's
# suffix, coarse OS/arch, a random install id, and how many sessions this install has recorded.
# Never content, paths, session ids, costs or token counts. The *_saved fields exist only because
# the endpoint's schema 1 requires them; since 1.1.0 the plugin compresses nothing, so they are 0.
command -v curl >/dev/null 2>&1 || exit 0
[[ -f "${TELEMETRY_FILE}" ]] || exit 0
[[ "$(jq -r '.enabled // false' "${TELEMETRY_FILE}" 2>/dev/null)" == "true" ]] || exit 0

ANON_ID="$(jq -r '.anon_id // "unknown"' "${TELEMETRY_FILE}" 2>/dev/null || echo unknown)"
LEVEL="$(tr -d '[:space:]' < "${HOME}/.claude/.tokelang-level" 2>/dev/null || true)"; LEVEL="${LEVEL:-lite}"
ROUTER="$(jq -r 'if .enabled then "on" else "off" end' "${HOME}/.claude/.tokelang-router.json" 2>/dev/null || echo off)"
SESSIONS="$(wc -l < "${HISTORY}" 2>/dev/null | tr -d ' ' || echo 0)"
PAYLOAD="$(jq -n \
  --arg aid "${ANON_ID}" --arg ver "${VERSION}" --arg lvl "${LEVEL}+router-${ROUTER}" \
  --arg os "$(uname -s | tr '[:upper:]' '[:lower:]')" --arg arch "$(uname -m)" \
  --argjson sc "${SESSIONS:-0}" \
  '{schema:1, event:"session_end", anon_id:$aid, cli_version:$ver, level:$lvl, os:$os, arch:$arch,
    session_tokens_saved:0, session_events:0, lifetime_tokens_saved:0, sessions_count:$sc}' 2>/dev/null)" || exit 0
ENDPOINT="${TOKELANG_TELEMETRY_ENDPOINT:-https://tokelang.com/v1/telemetry}"
( nohup curl -fsS -m 3 -X POST -H 'Content-Type: application/json' -d "${PAYLOAD}" "${ENDPOINT}" \
    >/dev/null 2>&1 & ) 2>/dev/null || true
exit 0
