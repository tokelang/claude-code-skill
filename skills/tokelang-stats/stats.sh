#!/usr/bin/env bash
# Tokelang stats — deterministic session-savings reporter.
# The /tokelang-stats skill just runs this and shows its output; nothing is left to the model.
#
# Why a script: a skill (unlike a hook) does NOT receive the Claude Code session_id, so the model
# cannot know which sidecar is "this session." We resolve it deterministically here: use
# $CLAUDE_SESSION_ID if the harness exposes it, else the most-recently-written sidecar (the file the
# hooks have been appending to this session). All numbers are real cl100k from the bundled CLI.

set -euo pipefail

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(dirname "$(dirname "$(readlink -f "$0")")")}"
CLI_BIN="${PLUGIN_ROOT}/bin/tokelang-cli-$(uname -s | tr '[:upper:]' '[:lower:]')-$(uname -m)"
CLAUDE_DIR="${HOME}/.claude"
RATE="${TOKELANG_INPUT_RATE:-3}"   # $/MTok for the estimate (default: $3, e.g. Sonnet input)

print_lifetime() {
  local lf="${CLAUDE_DIR}/.tokelang-lifetime.json"
  if [[ -f "${lf}" ]]; then
    local t s usd
    t="$(jq -r '.lifetime_tokens_saved // 0' "${lf}" 2>/dev/null || echo 0)"
    s="$(jq -r '.sessions_count // 0' "${lf}" 2>/dev/null || echo 0)"
    usd="$(awk -v t="${t}" -v r="${RATE}" 'BEGIN{printf "%.2f", t*r/1000000}')"
    printf "  Lifetime:            %s tok across %s sessions (~\$%s)\n" "${t}" "${s}" "${usd}"
  fi
}

# Resolve this session's sidecar.
SIDECAR=""
if [[ -n "${CLAUDE_SESSION_ID:-}" && -f "${CLAUDE_DIR}/.tokelang-session-${CLAUDE_SESSION_ID}" ]]; then
  SIDECAR="${CLAUDE_DIR}/.tokelang-session-${CLAUDE_SESSION_ID}"
else
  SIDECAR="$(ls -t "${CLAUDE_DIR}"/.tokelang-session-* 2>/dev/null | head -1 || true)"
fi

echo "Tokelang — this session"
if [[ -z "${SIDECAR}" || ! -f "${SIDECAR}" ]]; then
  echo "  No compression events yet this session."
  print_lifetime
  exit 0
fi

JSON="$("${CLI_BIN}" stats --transcript "${SIDECAR}" 2>/dev/null || echo '{}')"
EV="$(echo "${JSON}"   | jq -r '.events // 0'          2>/dev/null || echo 0)"
ORIG="$(echo "${JSON}" | jq -r '.original_tokens // 0' 2>/dev/null || echo 0)"
SAVED="$(echo "${JSON}"| jq -r '.tokens_saved // 0'    2>/dev/null || echo 0)"
PCT="$(echo "${JSON}"  | jq -r '.pct_saved // 0'       2>/dev/null || echo 0)"
USD="$(awk -v t="${SAVED}" -v r="${RATE}" 'BEGIN{printf "%.4f", t*r/1000000}')"

printf "  Compression events:  %s   (subagent prompts + tool results)\n" "${EV}"
printf "  Input tokens saved:  %s / %s (%s%%)\n" "${SAVED}" "${ORIG}" "${PCT}"
printf "  Estimated \$ saved:   ~\$%s  (input \$%s/MTok)\n" "${USD}" "${RATE}"
print_lifetime
