# Project overview

## What we are building

A digital, single-machine adaptation of **7 Wonders** (Antoine Bauza, Repos
Production) in Godot 4.7.2. One human plays against 2–6 AI opponents.

## Scope

**In scope for v1**
- Base game only: the Age I / II / III decks and the 7 Wonder boards
- **Both wonder sides, A and B** — all 14 board sides
- 3–7 players: 1 human + 2–6 AI
- Full scoring: military, treasury, wonders, civilian, science, commerce, guilds
- Local play, one machine, no networking

### Decisions taken 2026-09-21

| Decision | Consequence |
|---|---|
| Card data comes from a **supplied dataset** rather than reading the art | Done. `github.com/kavispires/7wonderscardsearch`; see [08-data-source.md](08-data-source.md) |
| ~~The 10 art-less cards get placeholder art~~ | **Superseded** — real art was found in the same repo, so no placeholders were needed |
| **All 78 card images replaced** from that repo | Uniform 300×420 set. Originals kept in `_art_pdf_backup/` |
| **Both wonder sides in v1** | The turn loop must support Babylon B from the start — see below |
| Card folders **renamed** to `Age_I` / `Age_II` / `Age_III` | Numeric prefixes dropped; filenames map 1:1 to `CardData.id` |
| Card data authored as **JSON, generated to `.tres`** | `Data/source/*.json` is the editable source; re-run the generator rather than hand-editing `.tres` |

Supporting both wonder sides is the decision with the largest architectural
reach. Babylon B stage 2 lets that player play their 7th card instead of
discarding it, which means **the turn loop cannot assume one card per player per
turn**. Build that in from the start rather than retrofitting it.

**Out of scope for v1 — do not build toward these**
- Cities, Armada, Babel, Wonder Pack expansions (Leaders joined 2026-10-28,
  planned in [19-leaders-plan.md](19-leaders-plan.md))
- Online or hotseat multiplayer
- The 2-player "Free City" expert variant

The expansions are excluded deliberately, not accidentally. Seven expansion
guild images sit in `Assets/Cards/Age_III/` (files `11`–`17`); the deck builder
must never reference them. See [06-asset-inventory.md](06-asset-inventory.md).

## Milestones

| # | Milestone | Done when |
|---|---|---|
| 0 | Project rules + knowledge base | ✅ **Done** — rules set, 9 docs, folder scaffold, git initialised |
| 1 | Card + wonder data | ✅ **Done** — 78 cards + 14 board sides as `.tres`, 821 validation checks passing |
| 2 | Rules engine | ✅ **Done** — full 3-age games play headless at 3–7 players, 1776 assertions |
| 3 | Scoring | ✅ **Done** — all 7 categories exact, every guild tested, games ranked; 2190 assertions |
| 4 | AI | ✅ **Done** — Hard wins 2.7–7.0× its fair share against random at every table size; three difficulties, measured in order |
| 5 | UI | Table, hand, city, wonder, conflict and score screens — landscape, three densities |
| 5b | Android | SDK and export templates, on-device testing, packaging |
| 6 | Polish | Save/resume, settings, animation, audio — planned in [16-milestone-6-plan.md](16-milestone-6-plan.md) |

**Milestones 2 and 3 are complete.** `Scripts/Core/` plays, scores and ranks
a whole game with nothing above it — no scene tree, no art, no window — and
every rule in the base game is implemented, down to Halicarnassus' dig
through the discard pile and Olympia A's once-per-age free build. See
[10-milestone-2-plan.md](10-milestone-2-plan.md) and
[11-milestone-3-plan.md](11-milestone-3-plan.md) for what was built and where
it departed from the plans.

**Milestone 4 is complete.** The AI in `Scripts/Core/AI/` plans by cloning
positions and evaluating them, never by reading the scene tree, and it was
held to a measurable bar rather than to an opinion: a Hard seat wins 2.7 to
7.0 times its fair share against random opponents at every table size,
finishing 12.9 to 24.4 points clear. **Three difficulties, set per opponent**
— Easy, Medium and Hard share one evaluation and differ only in how often the
seat fails to take its best move, so an easy opponent plays a city that makes
sense and misses the obvious play rather than looking broken. See
[13-milestone-4-plan.md](13-milestone-4-plan.md).

**Milestone 5 is next:** the UI, planned in
[14-milestone-5-plan.md](14-milestone-5-plan.md). `Scenes/` is still empty
scaffolding and there is no `Logger` yet. Decided with the owner 2026-09-22:
**faithful-ancient** look (parchment, stone, gold leaf), **landscape locked**
on every device, and one layout family at three densities — desktop, tablet
and landscape phone. **Android is built for but not shipped in this
milestone**: the layout is mobile-ready from the first scene, while the SDK,
export templates and on-device testing are Milestone 5b. At 3–4 players every
city is shown in full; at 5–7 each player becomes a compact strip that opens
in full on **tap** — never hover, which does not exist on a touchscreen.

## Who this is for

The project owner is new to game development. Explain concepts in plain language:
name the thing, say what it does, say why it was chosen here.
