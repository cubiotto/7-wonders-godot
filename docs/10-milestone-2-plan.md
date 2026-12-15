# Milestone 2 plan — the rules engine

**✅ Milestone 2 is complete.** `Tests/Core/full_game_test.gd` plays complete
three-age games headless at every table size from 3 to 7, with legal moves
only, and asserts what must hold however the game went: every turn resolves,
every card dealt is accounted for exactly once, no city holds a duplicate, no
treasury goes negative, and the same seed replays the same game exactly.

Signatures for everything built are in [09-core-api.md](09-core-api.md).

**Not in Milestone 2, by design:** scoring (Milestone 3), the AI (4), and the
free-build effects — Olympia A and Halicarnassus, backlog O7.

This file is the running plan. Tick items off here as they land; the contracts
below are the intended shape, not a promise — change them here when the code
changes, in the same commit.

---

## Build order

Each row is one session's work: build it, test it, commit it. The order is by
dependency, and each step only needs what is above it.

| # | Session | Builds | Status |
|---|---|---|---|
| A | Foundations | `SeededRng`, `WonderProgress`, `City` | ✅ **Done** — 1037 assertions, 6 mutations caught |
| B | The seat | `PlayerState`, `GameState` + `clone()` | ✅ **Done** — 1294 assertions, 13 mutations caught |
| C | Dealing | `DeckBuilder`, `GameEvent` | ✅ **Done** — 1426 assertions, 8 mutations caught |
| D | Legality | `MoveValidator` | ✅ **Done** — 1476 assertions, 9 mutations caught |
| E | The turn | `TurnResolver` | ✅ **Done** — 1544 assertions, 11 mutations caught |
| F | War, then a real game | `ConflictResolver`, full-game smoke test | ✅ **Done** — 1776 assertions, 8 mutations caught |

Scoring is Milestone 3 and is deliberately not here.

---

## Contracts

### A — Foundations ✅ done

Signatures as built are in [09-core-api.md](09-core-api.md). Three departures
from the shape planned here, all deliberate:

- `City.is_chained_to()` became **`has_chain_to()`** — it reads as a question
  about the city, which is what it is.
- `City.shields()` became **`card_shields()`**. Rhodes grants shields from
  wonder stages, so a bare `shields()` on `City` would be a trap: correct in
  isolation, wrong as a seat total. `PlayerState` adds the wonder's.
- No cache invalidation was needed. Cards are never removed from a city, so
  the derived values are maintained on `add()` instead.

`RandomNumberGenerator.state` round-trips correctly, but **assigning `seed`
resets `state`**, so `clone()` must set seed first. Verified, and recorded in
[02-godot-conventions.md](02-godot-conventions.md).

The test runner was hardened twice over during this session — see
[07-backlog.md](07-backlog.md). It no longer reports success while skipping
assertions, and no longer hangs when a suite fails to compile.

### B — The seat ✅ done

Signatures as built are in [09-core-api.md](09-core-api.md). What was decided
while building it:

- **Seats are numbered clockwise, so `left_of(seat)` is `seat + 1`.** The
  rulebook fixes this rather than leaving it to taste: Age I hands pass "to
  the left (clockwise)". The reverse convention still runs a game — hands just
  circulate the wrong way and every purchase pays the wrong neighbour — so it
  is asserted for every table size from 3 to 7.
- `GameState` is built through `create()` rather than `_init()`, because
  `clone()` needs a blank state it can fill itself.
- `GameState.create()` asserts a player count of 3 to 7.
- Two constants were read out of the PDF rather than assumed and are now in
  `Enums`: `STARTING_COINS = 3` and `GUILDS_ABOVE_PLAYER_COUNT = 2`. Both are
  written up in [04-game-rules-reference.md](04-game-rules-reference.md),
  which previously covered neither.

`clone()` on both classes is the highest-risk code in the milestone, so every
mutable field is asserted independent one at a time, in both directions.

### B — as planned

```gdscript
# Scripts/Core/player_state.gd
PlayerState
    _init(seat: int, wonder: WonderData)
    seat: int,  city: City,  wonder: WonderProgress
    coins: int,  spendable_coins: int
    hand: Array[CardData],  conflict_tokens: Array[int]
    all_effects() -> Array[CardEffect]        # city cards + built stages
    production_own() -> ProductionPool
    production_for_sale() -> ProductionPool
    trade_rates() -> TradeRates
    clone() -> PlayerState
```

`spendable_coins` is the whole coin-timing rule: this turn's budget, opened by
`TurnResolver` at the top of every turn and is the only figure `CostResolver`
may be given.

```gdscript
# Scripts/Core/game_state.gd
GameState
    _init(wonders: Array[WonderData], rng: SeededRng)
    seats: Array[PlayerState],  age: int,  turn: int
    discard_pile: Array[CardData]
    player_count() -> int
    pass_direction() -> Enums.Neighbour       # I left, II right, III left
    neighbour_of(seat: int, side: Enums.Neighbour) -> int
    clone() -> GameState
```

`clone()` deep-copies everything mutable and **shares** `CardData` /
`WonderData`, which are immutable. Getting this wrong corrupts every game at
once. Test it directly: clone, mutate the clone, assert the original is
untouched.

### C — Dealing ✅ done

Signatures as built are in [09-core-api.md](09-core-api.md). Notes:

- `DeckBuilder` splits loading from building. `load_all_cards()` is the only
  file access; `build_age()` takes a catalogue, so tests can hand it one.
- **Guild subset rule implemented** — backlog O4 closed. Guilds are shuffled
  and drawn *before* the deck is shuffled, so the generator is consumed in a
  fixed order and the result stays reproducible.
- Dealing a deck into hands is deliberately **not** here. It belongs with the
  turn loop, which is session E.
- `GameEvent` covers the kinds the rules produce today. Session E may add
  more; it is a record, so extending it is cheap.

The headline test is the one that matters: for every age and every player
count from 3 to 7, the deck totals exactly `7 x players`, and every
non-guild card appears exactly as many times as its thresholds say.

### C — as planned

```gdscript
# Scripts/Core/deck_builder.gd
DeckBuilder
    static build_age(age: int, player_count: int, rng: SeededRng) -> Array[CardData]
```

- Expand each card by `copies_for(player_count)`.
- **Age III only:** add exactly `player_count + 2` guilds drawn at random from
  the 10 (backlog O4). Purple cards carry no `copies_at_player_counts`.
- Result must be `7 × player_count` for every age and count — the data
  integrity suite already asserts the data supports this.
- **Sort by `id` before shuffling.** Directory listing order is not guaranteed
  stable, and an unsorted input makes the seed meaningless.

```gdscript
# Scripts/Core/game_event.gd
GameEvent
    enum Kind { CARD_BUILT, WONDER_STAGE_BUILT, CARD_DISCARDED,
                COINS_PAID, COINS_GAINED, CONFLICT_RESOLVED, AGE_ENDED, ... }
    kind, seat: int, card: CardData, amount: int, other_seat: int
    describe() -> String
```

Core returns these; it never logs and never emits signals.

### D — Legality ✅ done

Signatures as built are in [09-core-api.md](09-core-api.md). Notes:

- `MoveValidator` is an object, not a static call. It builds the pools, the
  rates and a `CostResolver` once in its constructor: **one per seat per
  turn**, not one per card.
- An illegal move is returned with its `CostPlan` attached rather than
  dropped, so "cannot afford, needs 5" is distinguishable from "already
  built". `Move` got its own file for that.
- `DISCARD_FOR_COINS` is always 3 coins here. The rulebook's no-coin discard
  is the sixth turn's *leftover* card, which nobody chooses — session E.
- Within `BUILD_STRUCTURE`, duplicate is checked **before** chain. A chain
  waives the cost, never the legality.

A ninth mutation exposed a third hole in the runner, worse than the two
before it. A *runtime* error skips the assertion it lands in and carries on,
so the run still ended "0 failed" while quietly making one check fewer. The
compile gate cannot see it, because the script compiled. `EXPECTED_CHECKS`
in `Tests/run_tests.gd` now asserts the total, and catches it.

### D — as planned

```gdscript
# Scripts/Core/move_validator.gd
Move            card: CardData, action: Enums.ActionType, plan: CostPlan
MoveValidator
    static legal_moves(state: GameState, seat: int) -> Array[Move]
    static check(state: GameState, seat: int, card, action) -> Move
```

Per action:

- `BUILD_STRUCTURE` — reject a duplicate name first. Then `is_chained_to()`;
  if chained the plan is `CostPlan.no_cost()` and `CostResolver` is skipped.
  Otherwise resolve the cost.
- `BUILD_WONDER_STAGE` — reject if complete, else resolve `next_stage().cost`.
- `DISCARD_FOR_COINS` — always legal, always +3 coins, **except the 6th turn's
  leftover card, which earns nothing.**

If no build is affordable, discarding is forced. This function is also the
AI's move list, so it must be cheap: build the three pools and one
`CostResolver` per seat per turn, not per card.

### E — The turn ✅ done

Signatures as built are in [09-core-api.md](09-core-api.md). Three
departures from the plan, all deliberate:

- **`resolve()` returns a `TurnResult`, not an event list.** A turn either
  resolves or is rejected with reasons and *nothing applied*. Making that a
  return value rather than an assertion means the rejection path is
  testable, and it is: one illegal choice among three legal ones rejects the
  whole turn and leaves the other two unapplied.
- **`coins_at_turn_start` became `spendable_coins`, and `pay()` lowers it.**
  The old name stopped being true the moment a seat paid twice in one turn,
  which is exactly what Babylon B stage 2 does. Modelling it as *this turn's
  budget* — opened by `begin_turn()`, lowered by every payment, never raised
  by income — makes the coin-timing rule one field instead of a special
  case, and Babylon B needs no special handling at all.
- Choices are **re-validated inside `resolve()`** against the live state,
  and the freshly computed plans are the ones applied. The caller's `Move`
  objects are treated as a request, not as a decision.

**Not done, and deliberately so:** `FreeBuildEffect` — Olympia A's free
build and Halicarnassus' discard-dig. Both need a *second* choice from one
player at the end of a turn, which is a different shape from Babylon B's
seventh card. Recorded as backlog O7.

### E — as planned

```gdscript
# Scripts/Core/turn_resolver.gd
TurnResolver
    static resolve(state: GameState, choices: Dictionary) -> Array[GameEvent]
```

Order is not negotiable (backlog O6):

1. Open every seat's `spendable_coins` budget via `begin_turn()`.
2. Validate every choice against that snapshot.
3. Apply the builds, accumulating coin transfers without paying them.
4. Apply every transfer at once.
5. Apply immediate bank income (`CoinEffect`).
6. Pass hands in `pass_direction()`.

Paying seat by seat during step 3 silently breaks the coin-timing rule: a
player would be able to spend money that arrived this turn.

Two special cases live here:

- **6th turn** — hand of 2, play one, discard the other for **no coins**.
- **Babylon B stage 2** — that player plays both 6th-turn cards. The loop
  cannot assume one card per player per turn. May be built on the 6th turn and
  used the same turn.

### F — War, then a real game ✅ done

`ConflictResolver` is two comparisons per seat, not one per pair. A seat can
take a defeat on one side and a victory on the other in the same age, which
is the rulebook's own worked example and is tested as such.

The full-game driver deals from `DeckBuilder`, picks a legal move at random
for every seat, resolves the turn, and fights the war at the end of each
age. Two details that matter:

- Moves are drawn from a **separate generator** from the one that deals, so
  what the players decide cannot perturb what they were dealt.
- Wonder boards are shuffled from all 14 sides, one side per city, so the B
  sides turn up as readily as the A sides — and with them Rhodes' two
  stages, Giza's four, and Babylon's seventh card.

Card conservation is the assertion that earns its keep: every card dealt
must end in a city, under a wonder board as a stage marker, or in the
discard pile, exactly once. A card lost in the turn loop shows up nowhere
else. Two mutations that delete a card confirm it bites.

There is also a check that the game is a *real* game — that structures were
built, stages raised, resources bought from neighbours and conflicts
resolved. Without it, a run where everybody discarded everything would
satisfy every other invariant and prove nothing.

### F — as planned

```gdscript
# Scripts/Core/conflict_resolver.gd
ConflictResolver
    static resolve_age(state: GameState, age: int) -> Array[GameEvent]
```

After the 6th turn of each age, every seat compares shields against each
neighbour **separately**: more → `+1 / +3 / +5` by age, fewer → `−1` always,
equal → nothing. Totals may go negative.

Then the milestone test: play full games headless for every player count, with
moves chosen by a seeded random pick from `legal_moves()`, and assert no
illegal state and correct deck totals throughout. Same seed, same game.

---

## Rules that bite, collected

Kept here so they are not rediscovered one bug at a time. Authority is
[04-game-rules-reference.md](04-game-rules-reference.md), and the PDF beats
that.

- Resources are **never consumed**. Building checks production, it does not
  deduct.
- Selling does **not** deprive the seller, and a player can **never refuse**.
- Bought resources last for **that turn only**.
- Coins must be held at the **start** of the turn.
- A chain ignores **cost, not legality** — still no duplicate structures.
- Wonder stages are **not tied to ages**; stage counts vary (2, 3 or 4).
- Board production is **not card production** — guild scoring depends on it.
- Age III has **no brown or grey cards**.
