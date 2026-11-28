# Tokelang for Claude Code

See where your Claude Code tokens and money go, and cut the biggest slice.

[![License](https://img.shields.io/badge/license-Apache_2.0-blue.svg)](LICENSE)

## What it does

| Command | What you get |
|---|---|
| `/tokelang-stats` | A meter for this session: billed tokens per model (fresh input, cache writes, cache reads, output), cost at Anthropic list prices, which slice cost the most, what your subagents cost, and a lifetime total. |
| `/tokelang-output off\|lite\|full` | How concise Claude's replies are. `lite` (default) asks for answer-first replies with no filler; `full` asks for terse ones. |
| `/tokelang-router on` | Optional. A cheap router model holds the conversation and hands real work to an expensive worker in a fresh context. Off by default. See [docs/router.md](docs/router.md). |
| `/tokelang-telemetry on\|off` | Optional anonymous ping that an install is in use. Off by default. |

The commands run as local shell scripts with zero model turns, so checking the meter costs nothing.

Everything is plain shell and Markdown you can read in this repo. There is no binary, no network call (unless you turn telemetry on), and nothing rewrites your prompts, files or tool results.

## Install

In Claude Code 2.1.275 or later, in one step:

```
/plugin install tokelang --marketplace tokelang/claude-code-skill
```

Or from your shell:

```bash
claude plugin marketplace add tokelang/claude-code-skill
claude plugin install tokelang@tokelang
```

Needs `jq` on your PATH ([jqlang.org](https://jqlang.org)).

Without the plugin system: `npx @tokelang-lite/claude-code-skill` copies the same files to `~/.claude/skills/tokelang/`. Use one install method, not both, or every hook runs twice.

## The meter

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

Claude Code already records the usage the API reports for every request in your session transcript. The meter adds those up (each request once, subagents included) and prices them. Cache writes cost 1.25x the input price for the 5-minute cache and 2x for the 1-hour cache; cache reads cost 0.1x. Prices in the script are Anthropic's list prices as of November 2026; a model without a price on file is shown but not priced.

In most agentic sessions, the text you type is a few percent of the bill. Re-reading the cached context and the model's output are most of it. That is why this plugin measures first.

## The router

The router is the one feature here that changes how much a session costs, rather than measuring or nudging it. It is off by default and marked experimental:

- In our July 2026 batch tests it was cheaper than a single-model session at equal accuracy, but those tests used the previous model generation. We will publish numbers and the test harness once they are re-run on current models.
- With `routing: fixed` (the default) a hook rejects any attempt by the router to run the worker on a different model.
- The router sometimes answers a task itself when it judges the task too easy for the worker. Start a message with `!worker` to force delegation.

Details and settings: [docs/router.md](docs/router.md).

## Upgrading from 1.0.x

Version 1.0.x compressed subagent prompts and WebFetch/WebSearch results with a downloaded engine binary. We removed both in 1.1.0. In our own testing the compression changed a quoted string in a subagent brief, and the subagent built the wrong file. The measured saving was a small share of a session's cost, which did not justify that risk. The 1.0.x statusline savings counter went with them, since there is nothing left for it to count.

Upgrading from the npx install: run `npx @tokelang-lite/claude-code-skill` again. It replaces the folder and deletes the files 1.0.x left in `~/.claude`.

## Privacy

Everything runs on your machine. The meter reads transcripts Claude Code already keeps. The only network call is the opt-in telemetry ping; run `/tokelang-telemetry` to see exactly what it sends.

## Uninstall

```bash
claude plugin uninstall tokelang@tokelang      # marketplace install
rm -rf ~/.claude/skills/tokelang               # npx install
```

Local state: `~/.claude/.tokelang-level`, `.tokelang-router.json`, `.tokelang-telemetry.json` and `.tokelang-meter-history.jsonl`. Delete them for a full reset.

## License

Apache 2.0. See [LICENSE](LICENSE), [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md).
