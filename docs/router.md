# Tokelang router profile (cheap-router / expensive-worker)

> **Status: experimental, off by default.** Our July 2026 batch tests found it cheaper than a
> single-model session at equal accuracy; those tests used the previous model generation and are
> being re-run before we publish numbers. Measure your own sessions with `/tokelang-stats`.

Two agents ship here:

- **`tokelang-router`** (Haiku, medium effort) — the cheap seat you talk to. Holds the full
  conversation, curates the minimal context, delegates real work to the worker, relays the result.
- **`tokelang-worker`** (Opus, high effort) — the expensive seat. Sees only a small fresh brief,
  does the reasoning/coding, returns a terse result. Cannot talk to the user.

The expensive model never sits in the main loop re-reading verbose history every turn — that's the
saving. Opus tokens ≈ 10–15× Haiku.

## Turn it ON

Per session:
```
claude --agent tokelang-router
```

Per project (default for every session in this repo) — add to `.claude/settings.json`:
```json
{ "agent": "tokelang-router" }
```

## Turn it OFF

Launch `claude` normally (no `--agent`), or remove the `"agent"` key from settings.json.


## Configure (`/tokelang-router`)

The `/tokelang-router` skill is the knob surface. It persists to `~/.claude/.tokelang-router.json`
and applies changes deterministically (`skills/tokelang-router/apply.sh`):

| Want | Command |
|---|---|
| See current config | `/tokelang-router status` |
| On / off | `/tokelang-router on` · `/tokelang-router off` |
| Router seat model | `/tokelang-router router-model sonnet` |
| Worker seat model | `/tokelang-router worker-model opus` |
| Worker effort | `/tokelang-router worker-effort max` |
| Cap worker spend | `/tokelang-router worker-max-turns 10` |
| Routing: fixed vs per-task | `/tokelang-router routing dynamic` (or `fixed`) |
| One-shot presets | `/tokelang-router preset max-savings\|balanced\|quality` |

Router-model changes apply **next session**; worker model/effort/max-turns/routing apply on the
**next spawn**. There is no context-window knob (the model fixes it at 200K) — `worker-max-turns` +
brief curation are the real cost levers.

**Routing modes:** `fixed` (default) = worker always on `worker-model`; a PreToolUse guard rejects any
worker spawn that tries to override the model. `dynamic` = router picks the worker model per task
(routine→sonnet, hard→opus, trivial→handled by the router itself) for bigger savings; its
mis-routing rate has not been measured yet.

**Known limit:** the router sometimes answers a task itself when it judges the task too easy for the
worker, even under `fixed`. It has been right when it did this, but it is not what `fixed` promises.
Prefix a message with `!worker` to force delegation.

**Per-turn override (no config):** start a message with `!worker` to force-delegate that turn, or
`!direct` to make the cheap router handle it itself — overrides the router's call for that one turn.

## When it helps / when it hurts

- **Helps:** long agentic sessions ("go build / fix / investigate X"). The longer the session, the
  more a plain-Opus session pays to re-read history every turn, and the more this saves.
- **Hurts:** short one-off tasks and highly interactive chat. Every worker spawn pays two fixed Opus
  taxes — the full CLAUDE.md + MEMORY.md reload, and the double-pass (router → worker → relay). On a
  short task those taxes can exceed the saving.

## Two worker modes (router picks per task)

- **Fresh spawn** (default) — independent / one-shot tasks. Max isolation; reloads project context
  each spawn.
- **Resume** (`SendMessage`) — iterative work where turn N builds on N-1. Keeps worker context so the
  router doesn't re-supply state; pays the CLAUDE.md tax once. Context regrows over a long thread.

## Files
- `tokelang-router.md`, `tokelang-worker.md` — the two agent definitions shipped with the plugin.
