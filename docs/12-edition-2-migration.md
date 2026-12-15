# Migrating to 7 Wonders 2nd edition (2020)

**Status: done (2026-09-24).** The owner asked to switch on 2026-09-24. **E1, the
source and diff, is done (2026-09-24)** — this file now holds its findings and
the full 2nd edition transcription. **E2 to E4 are done too (2026-09-24):
`Data/` and `Scripts/Core/` are the 2nd edition, and the suite is green
(3443).** **E6, the card art, is done too (2026-09-24): all 80 faces are 2nd
edition, at the real card's shape (3445).** **E5 is done: every AI strength bar
passes, nothing retuned** — but the AI ignored its own wonder (backlog A1,
fixed the same day: docs/13, *A1*).

The authority is now the 2nd edition rulebook,
`Game Design Document/7-wonders-2e-rules.pdf`, with its two companion sheets.
`7-wonders-rule.pdf` (1st edition) is kept as the record of why the current
data looks the way it does. [04-game-rules-reference.md](04-game-rules-reference.md)
is rewritten for the 2nd edition.

---

## Sessions

The first draft of this plan lettered its sessions M–P, which clash with
Milestone 4's. They are E1–E6.

| # | Session | Does | State |
|---|---|---|---|
| E1 | Source and diff | Transcribe every card and wonder side; diff against `Data/`; list the rule changes and whether Core can express them; count the wrong card faces. **No code, no data.** | **done 2026-09-24** |
| E2 | Data regeneration | Re-derive `Data/` through `Tools/build_card_resources.gd` **from the transcription below**, not from the 1st edition dataset. Re-pin `data_integrity_test.gd` from the rulebook's own lists (80 cards, 148 physical, 49/49/50) — not from the generated output. | **done 2026-09-24** — see *E2* |
| E3 | Fixture repair | Fix the test fixtures that named 1st edition costs. The full-game determinism numbers will move, and should. | **done 2026-09-24** — see *E3* |
| E4 | New rules | Olympia Day, Olympia Night, Babylon Night's separate seventh turn, the Decorators Guild. See *Rule changes*. | **done 2026-09-24** — see *E4* |
| E5 | AI strength | Re-check the Milestone 4 bars — win rate **and** points margin. Retune only if they fail. | **done 2026-09-24** — every bar passes, nothing retuned; found A1, see *E5* |
| E6 | Card art | Faces from the TTS sheets, placeholders where needed. The count that decides the route is under *Card art*. | **done 2026-09-24** — all 80 from the sheets, no placeholders; see *E6* |

---

## E1 — how the sources were read

| Source | Gives | How it was read |
|---|---|---|
| `7-wonders-2e-rules.pdf` (8 pp.) | All prose rules | `pdftotext -layout` |
| `7-wonders-2e-chain-list.pdf` ("List of cards and chains") | Every card: name, age, colour, **effect**, **player counts**, **chains** | Names and counts as text; effects and chains are icons, so page 2 was rendered with pdf.js to a 3231 px PNG and read visually |
| `7-wonders-2e-effects-description.pdf` | What each effect icon means | `pdftotext` |
| TTS mod (`Tabletop Simulator Files/`, git-ignored) | Card faces (costs), card and wonder effect text, one deck per player count | Card cells cut from the sheets with a throwaway Godot script; costs read visually; text and deck IDs parsed from the JSON |
| `Assets/Wonders/` (14 boards) | Wonder stage costs and effects, starting resources | Read at native 1000 px |

**The official sheets print no card costs.** The chain list shows effect,
name and player counts only (its own legend says so), and the rulebook has no
card appendix. So **every card cost below comes from the TTS card scans**,
which are photographs of the retail cards. That makes the TTS mod a primary
source for costs, not a cross-check — the one place this transcription rests
on it. Where it could be checked, it agrees with everything official:

- **Player counts, three ways.** The chain list's text, and the TTS deck each
  card sits in (one deck per player count), agree on all 80 cards.
- **Deck arithmetic.** Every age deals exactly `7 × players` at 3–7, Age III
  counted as non-guilds plus `players + 2` guilds; 148 physical cards, 49 / 49
  / 50, as the rulebook's contents list states.
- **Wonders, two ways.** The TTS mod carries each wonder's effects as text; all
  14 sides agree with the board art. (Its board images were never downloaded,
  so wonder **costs** rest on the board art alone.)

### The source really is 2nd edition

All three tells from the original plan, confirmed:

| Tell | Found |
|---|---|
| Olympia Day stage 2 | "construct the first Age card in each color for free" |
| Babylon Night | **2** stages |
| Age III | **30** distinct cards (was 28), 50 physical |

---

## E1 — the diff

Mechanical: `Data/` was dumped field by field (cost, chains, player counts,
and each effect's actual properties — not its prose) by a headless script,
the transcription written in the same format, and the two compared with
components sorted. **65 differences.** 60 of 78 cards and 17 of 42 wonder
stages are unchanged.

### Cards: 78 → 80

| | Card | Detail |
|---|---|---|
| **Removed** | Pawnshop (I, blue) | Replaced by the Well |
| | Strategists Guild | Replaced by the Decorators Guild |
| **Added** | Well (I, blue) | Free, 3 VP, 4+ 7+, **chains to Statue** |
| | Ludus (III, yellow) | Stone + Ore; 3 coins now and 1 VP at the end per **red** card in your City; 5+ 7+ |
| | Castrum (III, red) | 2 Clay + Wood + Papyrus; 3 shields; 4+ 7+ |
| | Decorators Guild | 2 Ore + Stone + Cloth; **7 VP if every stage of your Wonder is built** |
| **Cost** | Fortifications | 3 Ore + 1 Stone → 3 Ore + **1 Clay** |
| | Builders Guild | 2 Stone + 2 Clay + Glass → **3** Stone + 2 Clay + Glass |
| | Spies Guild | 3 Clay + Glass → **2** Clay + Glass |
| **VP** | Altar | 2 → **3** |
| | Temple | 3 → **4** |
| **Players** | Town Hall | 3+ 5+ 6+ → 3+ 6+ |
| | Arena | 3+ 5+ 7+ → 3+ 5+ |
| | Circus | 4+ 5+ 6+ → 4+ 6+ |
| | Arsenal | 3+ 4+ 7+ → 3+ 5+ |
| **Chains** | Altar → Temple → Pantheon | becomes **Altar → Pantheon**; the Temple chains nothing |
| | Theater → Statue → Gardens | becomes **Theater → Gardens** and **Well → Statue** |

The Theater is 3 VP in the 2nd edition. The diff did not report it as changed,
because **the current data already says 3 — and that is a 1st edition bug**:
the 1st edition face prints 2, and the Pawnshop, which the data gives 2,
prints 3. Backlog O14. The diff also flagged `chains_to` on Apothecary,
Workshop and Scriptorium, which each chain to two cards but list one; that is
a gap in the current data, not an edition change (O15).

### Wonders: 11 of 14 sides change

**Starting resources: Babylon is now Wood (was Clay), Olympia Clay (was
Wood).** The other five are unchanged. Giza Night and both Rhodes sides are
identical to the current data. Every other side changes its costs, and three
change their effects:

- **Babylon Night** has **2** stages, not 3: the seventh-card ability moves to
  stage 1 and the science symbol to stage 2; the 3 VP stage is gone.
- **Olympia Day** stage 2: the first card of each colour is free (replaces
  once-per-age free build).
- **Olympia Night** is new throughout: stage 1 the first card of each age
  free + 2 VP, stage 2 the last card of each age free + 3 VP, stage 3 5 VP.
  The raw-material discount and the copied guild are gone from the game.

Full stage-by-stage values under *Transcription — wonders*.

---

## E1 — rule changes, and whether Core can express them

| # | Change | 2nd edition wording | Core today |
|---|---|---|---|
| R1 | Olympia Day stage 2 | "you can construct the first Age card in each color for free" | **Cannot.** `FreeBuildEffect` is a once-per-age build from hand. This is a standing cost waiver, checked where chains are (`MoveValidator`), on `City.count_of_color(colour) == 0` examined *before* the card is added. New effect class. |
| R2 | Olympia Night stages 1 and 2 | "construct the first Age card in each Age for free" / "…the last Age card in each Age for free" | **Cannot.** A free build tied to a turn of the age (first, last) — `FreeBuildEffect` has no turn restriction. New effect shape. Turn 1 and turn 6, by the owner's ruling below. |
| R3 | Babylon Night's seventh card | "This card is considered a **new turn** and is played after all other players have played their last card." | **Cannot, as built.** `TurnResolver.resolve()` takes the seventh card up front in `extra_choices` and settles it inside the sixth turn. The 2nd edition makes it a turn of its own, after the sixth resolves: a fresh `begin_turn()` snapshot, so the coin-timing rule lets it spend sixth-turn income and buy from neighbours' sixth-turn builds. `Match` and the UI's two-card prompt follow. |
| R4 | Decorators Guild | "gain 7 victory points only if all stages of your Wonder are constructed" | **Cannot.** New scoring effect; `stage_count()` already exists, so "all" is well defined for 2-, 3- and 4-stage boards. |
| R5 | Ludus | 3 coins now, 1 VP at the end, per red card in your City | **Can.** `PerCardScoreEffect(RED, SELF, coins 3, points 1)`, the Lighthouse's shape. |
| R6 | Castrum | 3 shields | **Can.** `ShieldEffect`. |
| R7 | Strategists Guild, Olympia B's copy and discount | Removed | `PerDefeatTokenScoreEffect` and `CopyGuildEffect` lose their only users. Delete or keep is E4's call; nothing breaks either way. |
| R8 | Buying for a Wonder stage | "If your City does not produce the resources needed to construct a card **or Wonder stage**, check your neighbors' Cities." | Already done. Was a house ruling (docs/04, 2026-09-23); now the rulebook's own words. |
| R9 | Commercial cards count neighbours' same-turn builds | "Cards of this color that your neighbors constructed that same turn are counted too." | Already done (O10). |
| R10 | No buying from a building a neighbour built this turn | "You cannot buy resources from a Building your neighbor constructed that same turn." | Already done — `begin_turn()` snapshots every seat. |

Unchanged, checked against the new text: set-up, 3 starting coins, guilds
`players + 2`, pass directions, the sixth-turn discard for nothing, selling
for 3, the coin-timing rule, conflict tokens (−1 / +1 / +3 / +5), all seven
scoring categories, science `n²` plus 7 per set, the treasury tie-break and
the shared win, Halicarnassus' dig "at the end of the turn". Science stays
4 / 4 / 4; the Laboratory's cog (O11) and the Craftsmens Guild's 2 VP (O9)
are both correct in the 2nd edition as well.

### Owner's rulings (2026-09-24)

The three questions E1 raised, answered by the owner. Recorded in docs/04
under *Where the rulebook is silent*.

1. **Olympia Night, "the first Age card in each Age"** is the card chosen on
   the **first turn** of each age, from its opening hand, built without owning
   or buying resources. It applies only when the stage is already built at the
   age's start — so never in Age I in the base game, and at most twice.
   **The UI must tell the player, on that turn, that their card builds free**
   — a notice, since nothing else on screen would show it (E4, with the scene
   work in docs/14).
2. **Olympia Night, "the last Age card"** is the card **played** on the
   **sixth turn**, not the one discarded. Built in Age I before its sixth turn,
   the stage frees up to three cards.
   - **Both stages:** the free card may only be **built as a structure**. Selling
     it or spending it on a wonder stage **loses the effect for that age**. For
     E4 this means the waiver is offered only on `BUILD_STRUCTURE`, and is spent
     by the turn whatever the player does with it — nothing carries over.
3. **Babylon Night's extra turn and Halicarnassus:** as the words say. The dig
   happens at the end of the sixth turn; Babylon's card comes after it, so a
   sold seventh card is not in the pile for that dig.

---

## E1 — card art

`Assets/Cards/` holds 78 1st edition faces. Each face prints **one** player
count (its lowest copy, e.g. "3+") and prints its chains as **text** — which
decides what counts as wrong:

| | Faces | Cards |
|---|---|---|
| Wrong cost printed | 3 | Fortifications, Builders Guild, Spies Guild |
| Wrong VP printed | 3 | Altar (2→3), Theater (2→3), Temple (3→4) |
| Wrong chain printed | 6 | Altar, Theater, Statue, Temple, Gardens, Pantheon (4 overlap the rows above) |
| Wrong player count printed | 0 | The four changes all drop a *higher* copy; the lowest, which the face shows, is unchanged |
| **Wrong, de-duplicated** | **9** | |
| **New card, no art** | **4** | Well, Ludus, Castrum, Decorators Guild |
| Art for a removed card | 2 | Pawnshop, Strategists Guild |

**13 of 80 cards need a face that does not exist today.** The other 67 carry
correct information, in the 1st edition's visual style, beside 2nd edition
boards. That number is the owner's input to E6.

---

## E2 — data regeneration (2026-09-24)

**`Data/` is now the 2nd edition, and matches the transcription below field
for field.** The regenerated `.tres` files were dumped by the same headless
script E1 used and diffed against the transcription: 80 cards, 14 sides, 41
stages, **zero differences**.

How:

- `Data/source/base_cards.json` was rewritten by a throwaway converter from the
  E1 transcription — cost, player counts, chains (both directions), names —
  keeping each card's effect sentence unless its value changed. Two cards
  dropped, four added; Caravansary and Townhall renamed to the book's
  Caravansery and Town Hall (ids unchanged). The file is now in the 2nd
  edition's card order.
- `Data/source/base_wonders.json` edited by hand, stage by stage.
- `Tools/build_card_resources.gd`: the Ludus and Decorators Guild effects, the
  new wonder-stage keys, the Babylon Night seventh card worded for its own
  turn, four obsolete `DISPLAY_TEXT` entries removed (its guard fails on any
  unused one), and `ART_PENDING` — the four new cards, which carry no art
  until E6 and are the only cards allowed none. (E6 gave them faces and
  removed the list.)
- Three data-only effect classes (docs/09): `FirstOfColourFreeEffect`,
  `AgeTurnFreeBuildEffect`, `CompleteWonderScoreEffect`. No Core code reads
  them yet — E4.
- `pawnshop.tres` and `strategists_guild.tres` deleted.

`data_integrity_test.gd` is re-pinned from the rulebook's numbers: 80 cards,
27 / 23 / 30 per age, 49 / 49 / 50 physical, the swapped starting resources,
every changed cost, VP value, player count and chain, the new effects, and a
new structural check that both ends of every chain agree (it would have caught
O15). `deck_builder_test.gd`'s catalogue size, 78, is now 80. Both pass.

**Mutation-tested: 11 of 11 caught**, each by the pin it aimed at — a VP, a
cost, a player count, three chains, a starting resource, a shield count, the
Ludus' coins, Olympia Night's turn, and a copy change that breaks the deal
arithmetic. The `.tres` files were mutated directly, not the JSON. One trap
worth keeping: with the suite already red, `tools/mutate.sh`'s "any failure
= caught" means nothing, and **counting** failures is not enough either —
the Altar at 2 VP broke the new pin *and fixed* an old 1st edition fixture,
so the totals cancelled and it read SURVIVED. A mid-migration mutation counts
as caught only when a failure appears in a `data:` section that the
unmutated run lacks.

**The rest of the suite is red, knowingly: 76 failures**, every one of them a
test written against 1st edition data or rules. They are E3's and E4's
inventory, not regressions, and nothing in them was touched:

| Where | Failures | Session |
|---|---|---|
| Olympia A's once-per-age free build (`free_build_test`, its card-detail and chooser tests) | 38 | E4 — the ability no longer exists; those tests are replaced by R1's |
| Babylon's seventh card (`match` tests) | 5 | E4 — R3 |
| Olympia B's copied guild and the Strategists Guild (`guild_scorer_test`) | 5 | E4 — R7, effects no longer in the game |
| Fixtures naming 1st edition costs, VP, chains or cards: moves, turn, scorer, guild fixture, position value, chooser, card detail, the Halicarnassus dig prompt | 27 | E3 |
| `EXPECTED_CHECKS` tripwire (3406 run, 3355 pinned) | 1 | after E3/E4 |

`EXPECTED_CHECKS` is **not** bumped: runtime errors in those tests (the two
missing `.tres`, for one) skip assertions, so today's total is not a number
worth pinning. Set it when E3 and E4 bring the suite back to green.

---

## E3 — fixture repair (2026-09-24)

**Every test that failed only because it named 1st edition data now passes.**
Each was rewritten to keep what it tested, not re-pointed at whatever number
the new data gives:

| Test | Was | Now |
|---|---|---|
| `move_validator_test`, `turn_resolver_test` | Giza Day stage 1 = 2 Stone, topped up by a Quarry | 2 Wood, which Giza's Stone cannot pay and no neighbour sells — a Sawmill pays it from home |
| `scorer_test` | Altar 2 + Pantheon 7 + Palace 8 = 17 | Altar 3: 18 |
| `guild_scorer_test` fixture | the Pawnshop as the right neighbour's fourth blue card | the Well — same colour count, so all six guild values stand |
| `position_value_test`, `ai_player_test` | Olympia Day makes Wood; the Lumber Yard is "a second Wood" | Olympia Day makes Clay; the Clay Pool is the duplicate. Baseline unchanged at 3.95 |
| `position_value_test` chains | Altar → Temple → Pantheon, "a spent chain is not an open one" | Altar → Pantheon and Theater → Gardens: the Pantheon spends one chain while the other stays open, then the Gardens closes it |
| `card_detail_view_test` | the Temple, chained both ways | the Caravansery (from the Marketplace, to the Lighthouse); the Temple chains nothing now |
| `wonder_detail_view_test` | Babylon Night's seventh card on stage 2 | stage 1 |
| `match_test` / `game_controller_test` dig case | `[5, 2, 1]` | `[4, 3, 2]` — the old game no longer reaches a dig for the human; re-found by search (dig on turn 8). `[6, 3, 2]` still reaches one and stays |

**Mutation-tested: 5 of 5 caught, each in the section that was repaired** —
not merely by the data pins, which would catch them too. The Altar at 2 VP
fails the scorer; the Caravansery chained from the East Trading Post fails the
card detail; the Theater's chain removed fails the position value; Giza's
stage at 3 Wood fails the move validator; and Halicarnassus Night with no dig
on any stage fails all three dig tests. (A first try that removed only stage
1's dig survived, rightly: the case's human can still dig at stage 2.)

After E3 the suite reads **3368 passed, 49 failed**, and every one belongs to E4:

| Where | Failures | Why |
|---|---|---|
| Olympia A's once-per-age free build | 38 | the ability no longer exists (R1 replaces it) |
| Babylon's seventh card — `match_test`'s path and decision-point cases, the game screen's prompt | 5 | its cases were found by search for a 3-stage Babylon B; they are re-found when R3 changes how the card is played |
| Olympia B's copied guild; the Strategists Guild | 5 | effects no longer in the game (R7) |
| `EXPECTED_CHECKS` tripwire | 1 | pinned when the suite is green |

---

## E4 — the new rules, piece by piece

Four pieces, each committed once green and mutation-tested: **A** the
Decorators Guild and the dead 1st edition effects, **B** Olympia Day, **C**
Olympia Night, **D** Babylon Night's seventh card as its own turn.

**A — done.** `Scorer` pays `CompleteWonderScoreEffect` when the owner's
wonder `is_complete()` — the board's own stage count, so 2 on Rhodes Night and
4 on Giza Night. Deleted, on the owner's say-so: `CopyGuildEffect`,
`PerDefeatTokenScoreEffect`, `ScopeCounter.count_defeat_tokens`, the
copied-guild search in `Scorer` (so `score_seat()` is a plain sum again), and
their tests — the Strategists and copying sections of `guild_scorer_test`, the
defeat-token section of `scope_counter_test`, and `seat_snapshot_test`'s
copied-guild exemption. `guild_scorer_test` gains the Decorators Guild: 0
short of complete, 7 when complete, a neighbour's finished wonder not counted,
Rhodes Night complete at two and Giza Night not at three. **Five mutations,
all caught** (the wrong stage count, always true, a flat 5, the left
neighbour's wonder, the effect ignored). Suite: 44 failed — 38 in
`free_build_test` and the Olympia A tests around it (piece B), 5 Babylon (D),
the tripwire.

**B — done.** Olympia Day's first card of each colour is free, as a standing
waiver `MoveValidator` applies by itself after the duplicate and chain checks
(`waives()`), asking the city before the card goes in; coins are waived too.
There is never a reason to pay instead, so it is not a separate option, and
nothing is spent or tracked. `Move.uses_free_build` survives as information
the validator sets, for the UI's "Build for free" — `TurnResolver` re-checks
every move, so it cannot be claimed. The 1st edition's once-per-age machinery
is gone: `PlayerState.free_build_used_in_age`, `can_free_build()`,
`use_free_build()`, `MoveValidator.has_free_build()`, the `use_free_build`
argument to `check()`, `Move.Status.NO_FREE_BUILD`, the second "free" option
in `legal_moves()` and `Match.human_options()`, and `HandView`'s paid-versus-
free grouping. **Most of the 38 were not Olympia at all**: `free_build_test`'s
Halicarnassus sections had been failing on Halicarnassus Day's new stage 2
(Glass + Papyrus, not 3 Ore), which the E3 bucketing had filed under Olympia;
its fixture now stocks a Glassworks and a Press. The Olympia A sections are
replaced by a new suite, `olympia_waiver_test.gd`; the AI's "spends the
waiver" and "a hypothetical spends what the move spends" tests carried over
(the Pantheon is the city's first blue card), and the card-detail test now
asks for three actions with "Build for free" first. **Six mutations, all
caught.** Suite: 6 failed — the 5 Babylon, the tripwire.

**C — done.** Olympia Night frees whatever is built on the first turn of an
age (stage 1) and on the sixth (stage 2): `MoveValidator.waives_this_turn()`
reads `GameState.turn` and the stages already built, which is the owner's
ruling exactly — a stage 1 seen on turn 1 was built in an earlier age, so it
never applies in Age I, and a turn spent on a wonder stage or a sale simply
gives it up, with nothing stored. **The notice the owner asked for** is a new
modal, `NoticeView` (`Scenes/UI/notice.tscn`), opened by the game screen once
per turn on which `Match.free_build_notice()` has something to say, and
dismissed with OK. `olympia_waiver_test` covers turn 1 and turn 6 free and
the other four paid, stage 1 doing nothing for turn 6, a wonder stage and a
discard not waived, and a real turn; `notice_view_test` the view and the
match's words; `game_controller_test` the screen opening it once and not
again on a redraw (and its drivers now dismiss a notice like any other
screen). Suite: 6 failed — the 5 Babylon, the tripwire.

**D — done.** Babylon Night's seventh card is a turn of its own. On the sixth
turn `TurnResolver.resolve()` lets a seat that `can_play_seventh_card` keep its
leftover, so it is not in the pile for that turn's digs (the owner's ruling);
once the sixth turn and its digs are settled, `seventh_card_seat()` names the
holder, the caller calls `begin_turn()`, and `resolve_seventh()` plays the
card — sixth-turn income spendable, neighbours' sixth-turn builds for sale —
or, given `null`, discards it for nothing. Gone with the 1st edition rule:
`resolve()`'s `extra_choices`, `AiPlayer.choose_seventh_card()` (the extra
turn is an ordinary `choose()` on a one-card hand), and `Match`'s trick of
resolving the sixth turn on a copy to judge the offer. `Match`, `AiArena` and
`full_game_test` follow the same order — card, digs, extra turn, conflicts —
and the parity test holds. The seventh-card cases were re-found by search
(`[7, 2, 2]` in Age I, `[3, 7, 1]`, and `[6, 2, 2]` with all three actions
legal); the old FINISHING_CASE went with the rule it caught. `turn_resolver_test`
now proves the new turn directly: Babylon, broke at the start of the sixth,
sells there and on its extra turn buys the Clay its neighbour built on the
sixth — which the sixth turn's own budget refuses.

**E4 is complete. The suite is green: 3443 passed, 0 failed, and
`EXPECTED_CHECKS` is 3443** — pinned only now that no test skips assertions
on a 1st edition runtime error (the log holds only the long-standing
"viewport is null" noise from UI tests out of a tree).

---

## E5 — AI strength (2026-09-24)

**Every Milestone 4 bar passes on the 2nd edition, with more room than
before. Nothing was retuned** — E5's rule was to retune only on a failure.

Hard against random, the suite's own `ai_strength_test` (ten seeds per table
size, the AI seat moving chair with the seed):

| Table | Wins | × fair share (bar 2.0) | Points clear | Milestone 4 |
|---|---|---|---|---|
| 3p | 10/10 | 3.00 | +26.2 | 9/10, +22.7 |
| 4p | 10/10 | 4.00 | +29.7 | 10/10, +24.4 |
| 5p | 9/10 | 4.50 | +17.4 | 9/10, +17.8 |
| 6p | 10/10 | 6.00 | +18.0 | 10/10, +18.3 |
| 7p | 10/10 | 7.00 | +20.5 | 10/10, +12.9 |
| **Average margin** (bar 15.0) | | | **+22.4** | +19.2 |

The three levels, sixteen seeds, levels rotating between chairs:

| Table | Hard | Medium | Easy |
|---|---|---|---|
| 3p | 54.6 pts, 10 wins | 47.5, 3 | 41.1, 3 |
| 5p | 85.8 pts, 10 wins | 75.1, 6 | 62.4, 0 |

Ordered at both sizes, with gaps of 7–13 points; Medium stays at 20%. All 14
board sides turned up under the Hard seat in those 50 games (1–6 each), and
Hard won on every one of them but one Ephesos A game.

### What the bars cannot see: the AI ignores its own wonder

A second, throwaway measurement (200 games, 40 seeds × 3–7 players) counted
wonder stages:

| | Hard | Random seats |
|---|---|---|
| Stages raised a game | **0.76** | 1.32 |
| Wonder completed | 15 of 200 | |
| Olympia Day's free-card stage (stage 2) reached | **0 of 17** | |
| Babylon Night's seventh-card stage (stage 1) reached | **0 of 13** | |
| Olympia Night's first free stage reached | 3 of 8 | |

`PositionValue` counts score, coins, production, shields and chains. A stage
whose reward is an ability is worth nothing to it, while selling the card is
worth ~1.45, so Hard never builds one. Two of the four new rules E4 built
therefore never happen for an AI seat, and the Decorators Guild is near
worthless to it. **Not a regression** — the 1st edition AI raised about one
stage a seat-game too (session O) — and it does not fail a bar, because every
bar is against random play. It became backlog **A1**, a tuning session of its
own, and was fixed the same day — see docs/13, *A1*.

---

## E6 — card art (2026-09-24)

**All 80 cards now carry their 2nd edition face, cut from the TTS mod's card
sheets.** No placeholders were needed. `ART_PENDING` is gone from the tool and
from `data_integrity_test`: every card must have art, and the suite now also
fails on a face that is not 300×465 or on two cards sharing one file.

### The mapping, done mechanically

A throwaway headless script (in the session scratchpad, not kept) walked
`Workshop/2620130114.json` for every object with a `CardID` and a
`CustomDeck`, and wrote one row per card: nickname, deck, cell, sheet file,
sheet size, and the deck object holding it.

| Count | |
|---|---|
| Card objects in the mod | 317 (all expansions included) |
| In the base decks (`Age I/II/III Cards - 3+`…`7+`, `Guild Cards`) | **148** — 49 / 49 / 50, the rulebook's number |
| Distinct names there, matched to the 80 ids by name and age | **80 ↔ 80**, none unmapped, none left over |
| Copies picked | one per card, the **lowest player-count copy** — 80 cells, **no cell used twice** |
| Printed name read off each cut face against its id | **80 of 80 agree** |

Excluded by construction: the promo guilds (`Guild Cards - Promo`: Architects,
Engineers, Gamers, Mourners, Shadow), Leaders, Cities, Armada, Edifice and
the Islands.

**Traps in the mod's layout**, worth knowing before anyone re-cuts:

- **`CardID` is not always deck key × 100 + cell.** In the Age I decks it is
  `16037` (deck "160") while the card's only `CustomDeck` key is `1`. The last
  two digits are still the cell. Use the card's own `CustomDeck` entry — each
  card carries exactly one — not the key the `CardID` implies.
- **The downloaded sheet is not named after the `FaceURL`.** TTS rewrote the
  host when it cached the images (`cloud-3.steamusercontent.com` →
  `steamusercontent-a.akamaihd.net`), so stripping non-alphanumerics from the
  URL matches nothing. Match on the part after `/ugc/`.
- **Copies are not identical**: each prints its own player count in the
  corner ("3+", "4+"…). The lowest copy is the one the old faces showed too.
- Sheets differ in size (3762–4030 px wide), so cells run 376–403 px wide and
  585–622 tall, and 4096 / 7 is not a whole number — cell edges are rounded.

### The cut

Every cell is larger than 300×420 in both directions, and sharp: a scan of
the retail card, not an upscale. The cells are tight crops of the card —
measured, no sheet border or neighbouring card shows; the only artefact is
the white of the rounded corners. So each face is: **a 4 px trim all round**
(which also covers the sub-pixel rounding of the cell edges), a **centred
crop to 300:465**, and a Lanczos scale **down** to 300×465. JPEG, quality 0.92.

**The card changed shape.** The 1st edition faces were 300×420 (5:7, 0.714);
the 2nd edition scans are the real card's 65×100 mm (0.645). Asked, the owner
chose to keep the real shape over cropping the bottom 10% (which loses the
player count) or padding the sides. So E6 also changed the UI's card
constants, and the tests that pin them, to **20:31 = 300×465**:

| | Was | Now |
|---|---|---|
| `CardView.ASPECT` | 5 / 7 | 20 / 31 |
| `CardView.NATIVE_SIZE` | 300×420 | 300×465 |
| `CardView.MIN_SIZE` (and `card.tscn`) | 48×67.2 | 48×74.4 |
| `CardDetailView.ART_SIZE` (and `card_detail.tscn`) | 360×504 | 360×558, still 1.2× |
| `DigPromptView.CARD_SIZE` | 160×224 | 140×217, inside the same 224 row |
| City stack band, `CITY_BAND` 0.25 | 105 of 420 px | 116 of 465 px — now the name and effect; the 2nd edition prints the cost below the band, down the left edge |

Cards keep their widths, so rows and columns lay out as before; each card is
about 10% taller.

Files keep the `UPPER_NAME.jpg` scheme (owner's choice): 76 overwritten in
place, 4 new (`Age_I/WELL.jpg`, `Age_III/LUDUS.jpg`, `CASTRUM.jpg`,
`DECORATORS_GUILD.jpg`). Deleted with the owner's agreement: `PAWNSHOP.jpg`
and `STRATEGISTS_GUILD.jpg` (no longer in the game), `manifest.csv`, its
`.import` and the seven `manifest.*.translation` files. `README.txt` is
rewritten. A contact sheet of all 80 is in the repo-root `Logs/e6/`
(git-ignored — it is retail art, and is not published anywhere).

### Tested

The suite is green: **3445 checks** (`EXPECTED_CHECKS` 3445; the two new
ones are the face size and the shared-face pin).

**Mutation-tested: 7 of 7 caught.** The suite side through
`tools/mutate.sh` — a card's art removed, pointed at another card's face,
pointed at an image of the wrong size, and `NATIVE_SIZE`, `ASPECT` and
`ART_SIZE` each put back to the 1st edition value. The tool side by hand, as
`mutate.sh` does not run the tool: a card's `art` in `base_cards.json`
pointed at a missing file makes `build_card_resources.gd` report
`missing art` and exit 1 — though it still writes every `.tres`, so the
suite's "has art" check is the layer that catches a card left in `Data/`
without a face. "Put a card back in `ART_PENDING`" no longer applies —
there is no such list.

---

## Transcription — cards

2nd edition names. `id` is the id E2 should use: unchanged cards keep theirs,
so nothing that names them breaks. Costs from the card faces (see above);
everything else from the chain list. Cloth is the 2nd edition's name for
Textile. "Chains to" is complete, both directions.

| Age | Colour | id | Name | Cost | Chains from | Chains to | Players | Effect |
|---|---|---|---|---|---|---|---|---|
| I | brown | lumber_yard | Lumber Yard | — | | | 3 4 | Wood |
| I | brown | stone_pit | Stone Pit | — | | | 3 5 | Stone |
| I | brown | clay_pool | Clay Pool | — | | | 3 5 | Clay |
| I | brown | ore_vein | Ore Vein | — | | | 3 4 | Ore |
| I | brown | tree_farm | Tree Farm | 1 coin | | | 6 | Wood or Clay |
| I | brown | excavation | Excavation | 1 coin | | | 4 | Stone or Clay |
| I | brown | clay_pit | Clay Pit | 1 coin | | | 3 | Ore or Clay |
| I | brown | timber_yard | Timber Yard | 1 coin | | | 3 | Wood or Stone |
| I | brown | forest_cave | Forest Cave | 1 coin | | | 5 | Wood or Ore |
| I | brown | mine | Mine | 1 coin | | | 6 | Stone or Ore |
| I | grey | glassworks_1 | Glassworks | — | | | 3 6 | Glass |
| I | grey | press_1 | Press | — | | | 3 6 | Papyrus |
| I | grey | loom_1 | Loom | — | | | 3 6 | Cloth |
| I | blue | well | Well | — | | statue | 4 7 | 3 VP |
| I | blue | baths | Baths | Stone | | aqueduct | 3 7 | 3 VP |
| I | blue | altar | Altar | — | | pantheon | 3 5 | 3 VP |
| I | blue | theater | Theater | — | | gardens | 3 6 | 3 VP |
| I | yellow | tavern | Tavern | — | | | 4 5 7 | 5 coins |
| I | yellow | marketplace | Marketplace | — | | caravansary | 3 6 | Glass, Papyrus, Cloth at 1 coin from both neighbours |
| I | yellow | west_trading_post | West Trading Post | — | | forum | 3 7 | Raw materials at 1 coin from the left neighbour |
| I | yellow | east_trading_post | East Trading Post | — | | forum | 3 7 | Raw materials at 1 coin from the right neighbour |
| I | red | stockade | Stockade | Wood | | | 3 7 | 1 shield |
| I | red | barracks | Barracks | Ore | | | 3 5 | 1 shield |
| I | red | guard_tower | Guard Tower | Clay | | | 3 4 | 1 shield |
| I | green | apothecary | Apothecary | Cloth | | stables, dispensary | 3 5 | Compass |
| I | green | workshop | Workshop | Glass | | archery_range, laboratory | 3 7 | Gear |
| I | green | scriptorium | Scriptorium | Papyrus | | courthouse, library | 3 4 | Tablet |
| II | brown | sawmill | Sawmill | 1 coin | | | 3 4 | 2 Wood |
| II | brown | quarry | Quarry | 1 coin | | | 3 4 | 2 Stone |
| II | brown | brickyard | Brickyard | 1 coin | | | 3 4 | 2 Clay |
| II | brown | foundry | Foundry | 1 coin | | | 3 4 | 2 Ore |
| II | grey | glassworks_2 | Glassworks | — | | | 3 5 | Glass |
| II | grey | press_2 | Press | — | | | 3 5 | Papyrus |
| II | grey | loom_2 | Loom | — | | | 3 5 | Cloth |
| II | blue | statue | Statue | 2 Ore, Wood | well | | 3 7 | 4 VP |
| II | blue | aqueduct | Aqueduct | 3 Stone | baths | | 3 7 | 5 VP |
| II | blue | temple | Temple | Wood, Clay, Glass | | | 3 6 | 4 VP |
| II | blue | courthouse | Courthouse | 2 Clay, Cloth | scriptorium | | 3 5 | 4 VP |
| II | yellow | caravansary | Caravansery | 2 Wood | marketplace | lighthouse | 3 5 6 | Wood, Stone, Ore or Clay each turn; not sellable |
| II | yellow | forum | Forum | 2 Clay | east_trading_post, west_trading_post | haven | 3 6 7 | Glass, Papyrus or Cloth each turn; not sellable |
| II | yellow | vineyard | Vineyard | — | | | 3 6 | 1 coin per brown card, yours and neighbours' |
| II | yellow | bazar | Bazar | — | | | 4 7 | 2 coins per grey card, yours and neighbours' |
| II | red | stables | Stables | Wood, Ore, Clay | apothecary | | 3 5 | 2 shields |
| II | red | archery_range | Archery Range | 2 Wood, Ore | workshop | | 3 6 | 2 shields |
| II | red | walls | Walls | 3 Stone | | fortifications | 3 7 | 2 shields |
| II | red | training_ground | Training Ground | 2 Ore, Wood | | circus | 4 6 7 | 2 shields |
| II | green | dispensary | Dispensary | 2 Ore, Glass | apothecary | arena, lodge | 3 4 | Compass |
| II | green | laboratory | Laboratory | 2 Clay, Papyrus | workshop | siege_workshop, observatory | 3 5 | Gear |
| II | green | library | Library | 2 Stone, Cloth | scriptorium | senate, university | 3 6 | Tablet |
| II | green | school | School | Wood, Papyrus | | academy, study | 3 7 | Tablet |
| III | blue | pantheon | Pantheon | 2 Clay, Ore, Glass, Papyrus, Cloth | altar | | 3 6 | 7 VP |
| III | blue | gardens | Gardens | 2 Clay, Wood | theater | | 3 4 | 5 VP |
| III | blue | townhall | Town Hall | 2 Stone, Ore, Glass | | | 3 6 | 6 VP |
| III | blue | palace | Palace | one of each of the seven | | | 3 7 | 8 VP |
| III | blue | senate | Senate | 2 Wood, Stone, Ore | library | | 3 5 | 6 VP |
| III | yellow | lighthouse | Lighthouse | Stone, Glass | caravansary | | 3 6 | 1 coin + 1 VP per yellow card, yours |
| III | yellow | haven | Haven | Wood, Ore, Cloth | forum | | 3 4 | 1 coin + 1 VP per brown card, yours |
| III | yellow | chamber_of_commerce | Chamber of Commerce | 2 Clay, Papyrus | | | 4 6 | 2 coins + 2 VP per grey card, yours |
| III | yellow | ludus | Ludus | Stone, Ore | | | 5 7 | 3 coins + 1 VP per red card, yours |
| III | yellow | arena | Arena | 2 Stone, Ore | dispensary | | 3 5 | 3 coins + 1 VP per wonder stage built |
| III | red | castrum | Castrum | 2 Clay, Wood, Papyrus | | | 4 7 | 3 shields |
| III | red | fortifications | Fortifications | 3 Ore, Clay | walls | | 3 7 | 3 shields |
| III | red | circus | Circus | 3 Stone, Ore | training_ground | | 4 6 | 3 shields |
| III | red | arsenal | Arsenal | 2 Wood, Ore, Cloth | | | 3 5 | 3 shields |
| III | red | siege_workshop | Siege Workshop | 3 Clay, Wood | laboratory | | 3 5 | 3 shields |
| III | green | lodge | Lodge | 2 Clay, Papyrus, Cloth | dispensary | | 3 6 | Compass |
| III | green | academy | Academy | 3 Stone, Glass | school | | 3 7 | Compass |
| III | green | observatory | Observatory | 2 Ore, Glass, Cloth | laboratory | | 3 7 | Gear |
| III | green | study | Study | Wood, Papyrus, Cloth | school | | 3 5 | Gear |
| III | green | university | University | 2 Wood, Glass, Papyrus | library | | 3 4 | Tablet |
| III | purple | workers_guild | Workers Guild | 2 Ore, Clay, Stone, Wood | | | — | 1 VP per brown card, neighbours' |
| III | purple | craftsmens_guild | Craftsmens Guild | 2 Ore, 2 Stone | | | — | 2 VP per grey card, neighbours' |
| III | purple | magistrates_guild | Magistrates Guild | 3 Wood, Stone, Cloth | | | — | 1 VP per blue card, neighbours' |
| III | purple | traders_guild | Traders Guild | Glass, Papyrus, Cloth | | | — | 1 VP per yellow card, neighbours' |
| III | purple | builders_guild | Builders Guild | 3 Stone, 2 Clay, Glass | | | — | 1 VP per wonder stage, yours and neighbours' |
| III | purple | spies_guild | Spies Guild | 2 Clay, Glass | | | — | 1 VP per red card, neighbours' |
| III | purple | philosophers_guild | Philosophers Guild | 3 Clay, Papyrus, Cloth | | | — | 1 VP per green card, neighbours' |
| III | purple | decorators_guild | Decorators Guild | 2 Ore, Stone, Cloth | | | — | 7 VP if all your wonder stages are built |
| III | purple | scientists_guild | Scientists Guild | 2 Wood, 2 Ore, Papyrus | | | — | 1 science symbol of your choice |
| III | purple | shipowners_guild | Shipowners Guild | 3 Wood, Glass, Papyrus | | | — | 1 VP per brown, grey and purple card, yours |

Guilds carry no player count: `players + 2` are drawn at random (docs/04).

## Transcription — wonders

Read from the boards in `Assets/Wonders/`, which are 2nd edition; effects
agree with the TTS mod's text for every side. Day = side A, Night = side B,
so E2 can keep the ids.

| id | Start | Stage 1 | Stage 2 | Stage 3 | Stage 4 |
|---|---|---|---|---|---|
| alexandria_a | Glass | 2 Stone → 3 VP | 2 Ore → Wood, Stone, Ore or Clay each turn | Papyrus, Cloth → 7 VP | |
| alexandria_b | Glass | 2 Clay → Wood, Stone, Ore or Clay each turn | 3 Ore → Glass, Papyrus or Cloth each turn | 4 Wood → 7 VP | |
| babylon_a | **Wood** | 2 Clay → 3 VP | 2 Ore, Cloth → science symbol of choice | 4 Wood → 7 VP | |
| babylon_b | **Wood** | 2 Stone → play the seventh card (R3) | 3 Clay, Glass → science symbol of choice | — | |
| ephesos_a | Papyrus | 2 Clay → 3 VP | 2 Wood → 9 coins | 2 Ore, Glass → 7 VP | |
| ephesos_b | Papyrus | 2 Stone → 4 coins + 2 VP | 2 Wood → 4 coins + 3 VP | 2 Ore, Cloth → 4 coins + 5 VP | |
| gizah_a | Stone | 2 Wood → 3 VP | 2 Clay, Cloth → 5 VP | 4 Stone → 7 VP | |
| gizah_b | Stone | 2 Wood → 3 VP | 3 Stone → 5 VP | 3 Clay → 5 VP | 4 Stone, Papyrus → 7 VP |
| halikarnassos_a | Cloth | 2 Ore → 3 VP | Glass, Papyrus → build one card from the discard free | 3 Stone → 7 VP | |
| halikarnassos_b | Cloth | 2 Clay → dig + 2 VP | Glass, Papyrus → dig + 1 VP | 3 Wood → dig | |
| olympia_a | **Clay** | 2 Stone → 3 VP | 2 Wood → first card of each colour free (R1) | 3 Clay → 7 VP | |
| olympia_b | **Clay** | 2 Ore → first card of each age free + 2 VP (R2) | 3 Clay → last card of each age free + 3 VP (R2) | Glass, Papyrus, Cloth → 5 VP | |
| rhodos_a | Ore | 2 Wood → 3 VP | 3 Clay → 2 shields | 4 Ore → 7 VP | |
| rhodos_b | Ore | 3 Stone → 1 shield + 3 coins + 3 VP | 4 Ore → 1 shield + 4 coins + 4 VP | — | |

Stage totals: 41 (was 42). Stage counts: Babylon Night and Rhodes Night 2,
Giza Night 4, the rest 3.

---

## What is safe, and what is not — updated by E1

**Safe — verified unchanged:** the turn loop and pass direction; commerce,
trade discounts, the coin-timing rule and the same-turn rules; conflicts and
token values; all scoring formulas, including science and every surviving
guild; Halicarnassus' dig (only its costs moved).

**Not safe — E2 to E4:**

- Every `.tres` under `Data/Cards/` and `Data/Wonders/` — regenerate from the
  transcription above, not from the 1st edition dataset (which has no 2nd
  edition, and carries O14).
- `data_integrity_test.gd`'s pinned values: **80** cards, 27 / 23 / 30 per age,
  148 physical. The 4 / 4 / 4 science split survives.
- `TurnResolver.can_play_seventh_card()` and the seventh-card flow — the
  ability moves to Babylon Night's **stage 1** and becomes its own turn (R3).
- Any test fixture that names a specific cost (`free_build_test.gd`,
  `turn_resolver_test.gd`, and whatever else E3 finds). Olympia A's
  once-per-age waiver (O7) and its tests are replaced, not adapted.
- Card ids: `pawnshop` and `strategists_guild` disappear; `well`, `ludus`,
  `castrum`, `decorators_guild` appear. There is no save format yet
  (Milestone 6), so no saved data breaks.

**Guard against the failure mode named in the first draft:** re-pin the
integrity test from the rulebook's numbers, deliberately, and only then
regenerate. A tripwire re-baselined until it goes green proves nothing.
