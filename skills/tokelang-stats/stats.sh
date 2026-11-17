#!/usr/bin/env bash
# Tokelang meter — where this session's tokens and money went.
#
# Reads the session transcript Claude Code already writes (plus its subagent transcripts), takes
# the usage the API reported for every request, and prices it at Anthropic list prices. Nothing is
# estimated from text and nothing leaves the machine.
#
# Usage: stats.sh [--json] [transcript.jsonl]
#   --json  print one line of totals instead of the table: calls, cost_usd, tokens, per-slice
#           tokens, subagent_runs and primary_model (the model with the largest cost share)
#   With no argument: $CLAUDE_SESSION_ID's transcript if set, else the most recently written one.
# Env:   TOKELANG_METER_HISTORY  lifetime file (default ~/.claude/.tokelang-meter-history.jsonl)

set -euo pipefail

CONFIG_DIR="${CLAUDE_CONFIG_DIR:-${HOME}/.claude}"
PROJECTS="${CONFIG_DIR}/projects"
HISTORY="${TOKELANG_METER_HISTORY:-${HOME}/.claude/.tokelang-meter-history.jsonl}"

command -v jq >/dev/null 2>&1 || { echo "tokelang meter needs jq (https://jqlang.org)."; exit 0; }

# ---- find the transcript ------------------------------------------------------------------
JSON=0
if [[ "${1:-}" == "--json" ]]; then JSON=1; shift; fi
T="${1:-}"
if [[ -z "${T}" && -n "${CLAUDE_SESSION_ID:-}" ]]; then
  T="$(ls "${PROJECTS}"/*/"${CLAUDE_SESSION_ID}.jsonl" 2>/dev/null | head -1 || true)"
fi
if [[ -z "${T}" ]]; then
  T="$(ls -t "${PROJECTS}"/*/*.jsonl 2>/dev/null | head -1 || true)"
fi
if [[ -z "${T}" || ! -f "${T}" ]]; then
  [[ "${JSON}" == 1 ]] && { echo "{}"; exit 0; }
  if [[ -n "${T}" ]]; then
    echo "Tokelang meter: no API usage recorded in this session yet."
  else
    echo "Tokelang meter: no session transcript found under ${PROJECTS}."
  fi
  exit 0
fi
SUB_DIR="${T%.jsonl}/subagents"
FILES=("${T}")
shopt -s nullglob
for f in "${SUB_DIR}"/*.jsonl; do FILES+=("${f}"); done
shopt -u nullglob

# ---- price table: $ per million tokens, Anthropic list prices as of 2026-11 ----------------
# Cache writes: 5-minute 1.25x input, 1-hour 2x input. Cache reads: 0.1x input.
PRICES='{
  "claude-fable-5-2":[8,40], "claude-mythos-5-2":[8,40],
  "claude-fable-5-1":[10,50], "claude-mythos-5-1":[10,50], "claude-fable-5":[10,50],
  "claude-opus-5-5":[4,20], "claude-opus-5":[5,25], "claude-opus-4-8":[5,25],
  "claude-opus-4-7":[5,25], "claude-opus-4-6":[5,25],
  "claude-sonnet-5-5":[2,10], "claude-sonnet-5":[2,10], "claude-sonnet-4-6":[3,15],
  "claude-haiku-5-5":[0.1,0.5], "claude-haiku-4-5":[1,5]
}'

# ---- one row per API request, de-duplicated by message id ----------------------------------
# A response with several content blocks is written as several transcript lines sharing one
# message id and one usage object, so counting lines would multiply the bill.
ROWS="$(jq -R -c --argjson prices "${PRICES}" '
  fromjson? | select(.type == "assistant" and (.message.usage? != null)) |
  .message as $m | ($m.usage) as $u |
  ($m.model // "unknown" | sub("\\[.*\\]$"; "") | sub("-[0-9]{8}$"; "")) as $model |
  ($u.cache_creation // {}) as $cc |
  (($cc.ephemeral_5m_input_tokens // null) == null and ($cc.ephemeral_1h_input_tokens // null) == null) as $nosplit |
  {
    id: ($m.id // .uuid),
    model: $model,
    side: (.isSidechain // false),
    fresh: ($u.input_tokens // 0),
    w5: (if $nosplit then ($u.cache_creation_input_tokens // 0) else ($cc.ephemeral_5m_input_tokens // 0) end),
    w1: (if $nosplit then 0 else ($cc.ephemeral_1h_input_tokens // 0) end),
    read: ($u.cache_read_input_tokens // 0),
    out: ($u.output_tokens // 0),
    price: ($prices[$model] // null)
  } | select((.fresh + .w5 + .w1 + .read + .out) > 0)
' "${FILES[@]}" | jq -s -c 'unique_by(.id)')"

if [[ "${JSON}" == 1 ]]; then
  jq -c --argjson nsub "$(( ${#FILES[@]} - 1 ))" 'map(. + {cost: (if .price == null then 0 else
      ((.fresh + 1.25 * .w5 + 2 * .w1 + 0.1 * .read) * .price[0] + .out * .price[1]) / 1000000 end)})
    | {calls: length, cost_usd: ((map(.cost) | add // 0) * 10000 | round / 10000),
       tokens: (map(.fresh + .w5 + .w1 + .read + .out) | add // 0),
       input_tokens: (map(.fresh) | add // 0), cache_write_tokens: (map(.w5 + .w1) | add // 0),
       cache_read_tokens: (map(.read) | add // 0), output_tokens: (map(.out) | add // 0),
       subagent_runs: $nsub,
       primary_model: (if length == 0 then "" else
         (group_by(.model) | map({m: .[0].model, c: (map(.cost) | add)}) | max_by(.c) | .m) end)}' <<<"${ROWS}"
  exit 0
fi

REPORT="$(jq -r --arg t "${T}" --argjson nsub "$(( ${#FILES[@]} - 1 ))" '
  def h: if . >= 1000000 then "\((. / 10000 | round) / 100)M"
         elif . >= 1000 then "\((. / 100 | round) / 10)k" else "\(.)" end;
  def usd: "$" + ((. * 100 | round) / 100 | tostring | if test("\\.") then (if test("\\.[0-9]$") then . + "0" else . end) else . + ".00" end);
  def pad(n): tostring | if length >= n then . else . + (" " * (n - length)) end;
  def lpad(n): tostring | if length >= n then . else (" " * (n - length)) + . end;
  def cost: if .price == null then null else
      ((.fresh + 1.25 * .w5 + 2 * .w1 + 0.1 * .read) * .price[0] + .out * .price[1]) / 1000000 end;
  def parts: if .price == null then null else {
      fresh: (.fresh * .price[0]), write: ((1.25 * .w5 + 2 * .w1) * .price[0]),
      read: (0.1 * .read * .price[0]), out: (.out * .price[1]) } end;

  map(. + {cost: cost, parts: parts}) as $rows |
  ($rows | group_by(.model) | map({
      model: .[0].model, calls: length,
      fresh: (map(.fresh) | add), write: (map(.w5 + .w1) | add), read: (map(.read) | add),
      out: (map(.out) | add), priced: (.[0].price != null),
      cost: (map(.cost // 0) | add) }) | sort_by(-.cost)) as $models |
  ($rows | map(select(.parts != null) | .parts) |
      {fresh: (map(.fresh) | add // 0), write: (map(.write) | add // 0),
       read: (map(.read) | add // 0), out: (map(.out) | add // 0)}) as $p |
  (($p.fresh + $p.write + $p.read + $p.out) / 1000000) as $total |
  ($rows | map(select(.side) | .cost // 0) | add // 0) as $subcost |
  def pct(x): if $total > 0 then ((x / 1000000) / $total * 100 | round | tostring) + "%" else "-" end;

  if ($rows | length) == 0 then "Tokelang meter: no API usage recorded in this session yet." else
  ([ "Tokelang meter — this session",
     "  Billed usage the API reported, priced at Anthropic list prices. On a subscription this is",
     "  what the usage would cost on the API, not what you pay.",
     "",
     "  \("model" | pad(20)) \("calls" | lpad(5)) \("fresh in" | lpad(9)) \("cache write" | lpad(12)) \("cache read" | lpad(11)) \("output" | lpad(8)) \("cost" | lpad(9))" ]
   + ($models | map("  \(.model | pad(20)) \(.calls | lpad(5)) \(.fresh | h | lpad(9)) \(.write | h | lpad(12)) \(.read | h | lpad(11)) \(.out | h | lpad(8)) \((if .priced then (.cost | usd) else "n/a" end) | lpad(9))"))
   + [ "  \("total" | pad(20)) \($rows | length | lpad(5)) \("" | lpad(9)) \("" | lpad(12)) \("" | lpad(11)) \("" | lpad(8)) \($total | usd | lpad(9))",
       "",
       "  Where the money went: cache reads \(pct($p.read)) · cache writes \(pct($p.write)) · output \(pct($p.out)) · fresh input \(pct($p.fresh))" ]
   + (if $nsub > 0 then ["  Subagents: \($nsub) \(if $nsub == 1 then "run" else "runs" end), \($subcost | usd) of the total"] else [] end)
   + (if ($models | any(.priced | not)) then ["  n/a = no list price on file for that model; its tokens are shown but not priced."] else [] end)
   + [ (if $total == 0 then null
        elif $p.read >= $p.write and $p.read >= $p.out then
          "  Biggest slice is re-reading context. Shorter sessions (/clear between tasks) or delegating big reads to a subagent cut it."
        elif $p.write >= $p.out then
          "  Biggest slice is writing new context to the cache: large files, logs and tool output entering the conversation."
        else
          "  Biggest slice is output. /tokelang-output full asks for terser replies; thinking tokens count as output too."
        end) ]
  ) | map(select(. != null)) | join("\n") end
' <<<"${ROWS}")"

echo "${REPORT}"

# ---- lifetime, from sessions recorded by the SessionEnd hook --------------------------------
if [[ -f "${HISTORY}" ]]; then
  jq -s -r 'map(select(.cost_usd != null)) |
    if length == 0 then empty else
    "\n  Lifetime (finished sessions): \(length) \(if length == 1 then "session" else "sessions" end), $\(map(.cost_usd) | add * 100 | round / 100) at list prices" end' \
    "${HISTORY}" 2>/dev/null || true
fi
