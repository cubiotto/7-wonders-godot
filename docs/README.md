# Knowledge base

Read these before working. Keep them current — a decision that changes here
changes the code, and a stale doc is worse than no doc.

**Start with `09` and `17`.** They are the two written for working sessions:
`09` replaces reading the source, `17` says what to build next. The rest are
reference — open the one the task needs. `CLAUDE.md` §12 has the reading order.

| File | What it holds |
|---|---|
| [09-core-api.md](09-core-api.md) | **Every Core / Resources type, signatures only.** Read instead of the source |
| [19-leaders-plan.md](19-leaders-plan.md) | **Leaders expansion build order** (LD1–LD10) — the current plan, not started |
| [17-online-play-plan.md](17-online-play-plan.md) | Online play build order (ON1–ON8) — **complete** |
| [16-milestone-6-plan.md](16-milestone-6-plan.md) | Polish — save/resume, settings, animation, audio — **built**; PL6, the owner's check, open |
| [15-ui-api.md](15-ui-api.md) | Everything above Core, signatures only — the UI's `09` |
| [14-milestone-5-plan.md](14-milestone-5-plan.md) | UI — **done at desktop and tablet**; phone work paused (*X*); the layout rules and the screens |
| [13-milestone-4-plan.md](13-milestone-4-plan.md) | AI — **complete**; kept for the contracts, the weights and how they were measured |
| [11-milestone-3-plan.md](11-milestone-3-plan.md) | Scoring — **complete**; kept for the contracts and the decisions behind them |
| [10-milestone-2-plan.md](10-milestone-2-plan.md) | Rules engine — **complete**; kept for the contracts and what departed from them |
| [01-project-overview.md](01-project-overview.md) | What we are building, scope, milestones |
| [02-godot-conventions.md](02-godot-conventions.md) | Godot 4.7 patterns, gotchas, how to verify an API |
| [03-architecture.md](03-architecture.md) | The three layers, why Core is pure, how the AI plugs in |
| [04-game-rules-reference.md](04-game-rules-reference.md) | **Canonical** base-game ruleset, verified against the PDF |
| [05-data-model.md](05-data-model.md) | CardData / WonderData resource shapes |
| [06-asset-inventory.md](06-asset-inventory.md) | What art exists, what is missing, what is mislabelled |
| [07-backlog.md](07-backlog.md) | Out-of-scope findings parked for later |
| [08-data-source.md](08-data-source.md) | Where card/wonder data comes from, its schema, and how it maps to ours |

Numbering keeps going rather than files being renamed; links break silently.

## Sources of truth, in order

1. `Game Design Document/7-wonders-rule.pdf` — the printed rulebook. Wins every
   disagreement.
2. `docs/04-game-rules-reference.md` — this repo's canonical transcription of it.
   If it contradicts the PDF, the doc is wrong; fix the doc.
3. The shared review doc — a human-readable mirror of 04, used for review and
   comments: <https://claude.ai/code/artifact/fbfe12ad-9af8-4297-828e-9c42703ecef6>
   It is **not** canonical. When 04 changes, update it too.
