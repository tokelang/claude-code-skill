---
name: tokelang-stats
description: >
  Show where this Claude Code session's tokens and money went: billed tokens per model (fresh input,
  cache writes, cache reads, output), cost at Anthropic list prices, the share of each slice, subagent
  share, and a lifetime total. Reads the usage the API already reported in the session transcript; no
  model computation, no network. Trigger: /tokelang-stats
---

# /tokelang-stats — the session meter

When invoked, run the meter **once** and show its output verbatim. Do **not** compute or reformat
anything yourself.

```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/tokelang-stats/stats.sh"
```

Normally this never reaches you: a UserPromptExpansion hook runs the script for `/tokelang-stats` with
zero model turns. This skill is the fallback.

Example output:
```
Tokelang meter — this session
  Billed usage the API reported, priced at Anthropic list prices. On a subscription this is
  what the usage would cost on the API, not what you pay.

  model                calls  fresh in  cache write  cache read   output      cost
  claude-opus-5           33        62        73.3k       2.68M    20.3k     $2.58
  claude-sonnet-5         29      1.2k       130.4k       1.89M    21.4k     $0.97
  total                   62                                                 $3.55

  Where the money went: cache reads 48% · cache writes 31% · output 20% · fresh input 0%
  Subagents: 1 run, $0.72 of the total
  Biggest slice is re-reading context. Shorter sessions (/clear between tasks) or delegating big reads to a subagent cut it.
```

## Where the numbers come from

Claude Code writes every API response's `usage` into the session transcript
(`~/.claude/projects/<project>/<session>.jsonl`, subagents under `<session>/subagents/`). The meter sums
those, counting each request once, and prices them: cache writes at 1.25x (5-minute) or 2x (1-hour) the
input price, cache reads at 0.1x. Models without a list price on file are shown but not priced.

"This session" is the transcript for `$CLAUDE_SESSION_ID` when the hook supplies it, otherwise the most
recently written transcript. Lifetime totals come from finished sessions, recorded locally by the
SessionEnd hook in `~/.claude/.tokelang-meter-history.jsonl`. Nothing is sent anywhere.
