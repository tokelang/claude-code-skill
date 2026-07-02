#!/usr/bin/env bash
# Tokelang output-compression dial applier.
# Single deterministic entry point for the /tokelang-output skill. The model maps the user's
# request to ONE of: (no arg | off | lite | full) and runs this script — it does the file write
# so nothing is left to the model editing settings by hand.
#
# Source of truth: ~/.claude/.tokelang-level  (a plain one-word file: off | lite | full)
# NOTE: we deliberately do NOT write to ~/.claude/settings.json — Claude Code validates that file's
# schema and rejects unknown keys like "tokelang.level". A dedicated dotfile has no such constraint.
# The hooks (session-start / pre-tool-use / post-tool-use / stop) read this same file.

set -euo pipefail

LEVEL_FILE="${HOME}/.claude/.tokelang-level"
VALID="off lite full"

die() { echo "error: $*" >&2; exit 1; }

read_level() {
  local l="lite"
  [[ -f "${LEVEL_FILE}" ]] && l="$(tr -d '[:space:]' < "${LEVEL_FILE}" 2>/dev/null || echo lite)"
  [[ -z "${l}" ]] && l="lite"
  case "${l}" in 1|2) l="lite" ;; 3) l="full" ;; esac   # legacy numeric levels
  echo "${l}"
}

show() {
  local l; l="$(read_level)"
  echo "tokelang-output: ${l}"
  if [[ "${l}" == "off" ]]; then
    echo "  (inert — no compression, no style nudge)"
  else
    local depth style
    if [[ "${l}" == "full" ]]; then depth="default (deeper)"; style="terse"; else depth="context_file (conservative)"; style="concise"; fi
    echo "  WebFetch/WebSearch results : compressed [${depth}]"
    echo "  Subagent (Task) briefs     : compressed"
    echo "  Output style               : ${style}"
  fi
  echo "  file: ${LEVEL_FILE}"
}

cmd="${1:-}"
if [[ -z "${cmd}" ]]; then
  show
  exit 0
fi

cmd="$(echo "${cmd}" | tr '[:upper:]' '[:lower:]')"
case "${cmd}" in 1|2) cmd="lite" ;; 3) cmd="full" ;; esac

ok=""
for v in ${VALID}; do [[ "${cmd}" == "${v}" ]] && ok=1; done
[[ "${ok}" == "1" ]] || die "level must be: off | lite | full"

mkdir -p "$(dirname "${LEVEL_FILE}")"
printf '%s\n' "${cmd}" > "${LEVEL_FILE}"
echo "set tokelang-output = ${cmd}."
show
