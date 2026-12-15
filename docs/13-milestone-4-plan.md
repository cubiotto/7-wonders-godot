# Milestone 4 plan — the AI

**Milestone 4 is complete** (session Q, 2026-09-22): a Hard seat wins 2.7 to
7.0 times its fair share against random at every table size, finishing 12.9 to
24.4 points clear, and the three levels order correctly. **Re-checked on the
2nd edition in migration session E5 (2026-09-24): every bar still passes**,
with an average margin of +22.4 — see docs/12, *E5*. **Then A1 (2026-09-24)
taught it its own wonder** — abilities valued, coins' flexibility fading to
the last turn — about two points a seat stronger against the old AI; see
*A1* below. The bar was:

**Done when** an AI seat plays a complete game without a single rejected
choice, deterministically for a given seed, and a **Hard** seat wins **at
least twice its fair share** of seeded games against the random chooser at
every table size (fair share = `1 / players`, so 66% at 3 players, 28% at 7)
— with Hard, Medium and Easy finishing in that order against each other.

Milestones 2 and 3 are finished — `Scripts/Core/` plays and scores whole
games. See [10-milestone-2-plan.md](10-milestone-2-plan.md) and
[11-milestone-3-plan.md](11-milestone-3-plan.md). This file follows the same
rules: tick sessions off here, and when the code departs from a contract
below, change the contract in the same commit.

Everything lands in `Scripts/Core/AI/`. The AI is a
Core citizen — `RefCounted`, no `Node`, no scene tree, no `print`, all
randomness through `SeededRng`. [03-architecture.md](03-architecture.md) says
why.

---

## What "reasonably sensible" has to mean

"Sensible" is not testable. Two things that are:

1. **It beats random, by a margin that cannot be luck.** The random chooser
   already exists — `full_game_test.gd::_pick()` — and it is the honest
   baseline, because it makes only legal moves and nothing else. One AI seat
   against random opponents, over a fixed set of seeds, at every table size.
2. **It never gets refused.** `TurnResolver.resolve()` returns `ok == false`
   if any seat submits something illegal. An AI that cannot always produce a
   legal choice is broken, and the full-game test already catches it.

The win-rate bar is the acceptance test for the whole milestone, and it
doubles as the regression guard for every later change to the evaluation: a
weight that makes the AI worse shows up as a number, not as an opinion.

**Report the margin, not just the pass.** A bar that is cleared by 2% and a
bar cleared by 40% are different states of the world, and only one of them
means the evaluation is doing real work.

---

## Three things to settle before any code

### 1. A candidate move cannot be tried through `TurnResolver`

`TurnResolver.resolve()` takes **every** seat's choice and applies them
together. That is correct for the rules — a simultaneous turn is all or
nothing — and useless for "what if I built this?", because the AI does not
know what anyone else is doing and must not find out (§2 below).

Three ways out, and the third is the one to take:

- **Invent choices for the other seats** and resolve a whole hypothetical
  turn. Wrong in a specific direction: whatever stand-in is picked (everyone
  discards, say) is a position no real turn produces, and neighbour-dependent
  effects — the Vineyard, the Bazar, every guild, conflict — are evaluated
  against it.
- **Add a public one-seat apply to `TurnResolver`.** It would sit right next
  to a method whose entire documented contract is that half-resolved turns do
  not exist. Too easy to call by accident from the Game layer later.
- **Apply the move to a clone inside the AI**, and keep it there. The AI owns
  a private helper that takes a cloned `GameState`, a seat and a `Move`, and
  moves that one seat forward: card out of hand, structure or stage built,
  coins moved by `Move.plan`. It is a hypothetical, not a turn, and nothing
  outside `Scripts/Core/AI/` can reach it.

The third is the shape [03-architecture.md](03-architecture.md) already
describes — clone, apply, evaluate — and it keeps the rules engine's own
invariant intact.

**It is deliberately an approximation.** A one-seat apply skips the coins a
neighbour would have paid this turn and skips what the neighbours build. Say
so where it is written, so nobody later reads it as a second turn loop that
drifted.

### 2. The AI may not read what a player could not see

`GameState` holds every seat's hand. Nothing stops the AI reading
`state.seat_at(neighbour).hand`, and doing so is cheating — in 7 Wonders you
see the hand you were passed, never the hand your neighbour is holding now.

This is worth a test rather than a comment, and the test is cheap: build two
states that differ **only** in a neighbour's hand, ask for a choice in both,
assert the answer is identical. It fails the moment someone reads across the
table, and it costs two assertions.

A `PublicView` wrapper class would enforce it structurally, and is not worth
it at this size — one test and one rule in the class header are enough. If
the AI ever grows hand-tracking (inferring what is coming round from what it
has seen), revisit.

### 3. Scoring alone is a bad evaluation function

The obvious evaluation is `Scorer.score_seat()` on the hypothetical position.
It is available, it is exact, and on its own it produces a terrible player,
because **the whole first age scores almost nothing**. Brown and grey cards
are worth 0 VP. An AI that maximises current score never builds production,
then cannot afford anything in Age III.

So the evaluation is the real score **plus** terms for what the position is
worth later. Starting set, to be tuned against the win rate:

| Term | Why it is there | Rough weight |
|---|---|---|
| `Scorer.score_seat()` | the actual objective | 1.0 per VP |
| Production breadth | a resource you make is one you never buy; the 7th distinct type is worth less than the 2nd | 2.5 per unit, diminishing — see session O |
| Coins | flexibility, and 3 of them are 1 VP anyway | 0.15 on top of the scored point |
| Shields vs **both** neighbours | conflict is per-side; 1 shield that flips a loss to a win is worth 2–12 VP by age | situational |
| Science symbols | `n²` means the 3rd of a symbol is worth 5 and the 1st is worth 1 | ~~a weight~~ — dropped in N, `Scorer` already does it |
| Chains opened | a free Age II or III card is worth its whole cost | count of `chains_to` now reachable |
| Wonder stages left | unbuilt stages are locked-up value | ~~small~~ — dropped in N, see the contract |

**Weights are data, not literals scattered through the code.** One place,
one struct, so a difficulty level is a different set of numbers rather than a
different algorithm. That is also what makes tuning a measurement instead of
an argument.

---

## What the AI has to decide, beyond the obvious

The turn choice is not the only call. Three more exist in the engine today,
and an AI that ignores them is not playing the game:

| Decision | Where it comes from | Notes |
|---|---|---|
| Card + action | `MoveValidator.legal_moves()` | the main one |
| Spend Olympia A's waiver | already a `Move` in that same list | `uses_free_build` — no extra plumbing |
| Halicarnassus' dig | `TurnResult.pending_free_builds` | pick one of `options`, or `null` to decline |
| Babylon B's 7th card | `TurnResolver.resolve(..., extra_choices)` | sixth turn only |

Olympia A costs the AI nothing extra — session M put the waiver in the move
list as its own option, so a chooser that reads `legal_moves()` gets it free.
The other two need their own entry points.

---

## Difficulty — Easy, Medium, Hard

Decided 2026-09-22 by the project owner. **All three levels share one
evaluation and one set of weights. What changes is how often the seat fails
to take the move it judged best.**

| Level | Slip rate | Plays like |
|---|---|---|
| Easy | 35% of turns | somebody who is not paying full attention |
| Medium | 20% — was ~10%, measured too weak a difference in session Q | somebody who is |
| Hard | 0% | always takes its best move |

**Why a slip rate rather than a worse evaluation.** An AI made weak by
blinding its evaluation plays a *recognisably broken* game — it hoards blue
cards, never builds production, loses every war — and a player reads that as
a bug rather than as an easy opponent. A full-strength evaluation that
occasionally does something else builds a city that makes sense and misses
the obvious play now and then, which is what a weaker human actually looks
like.

**A slip picks uniformly among the seat's other legal moves**, not the
second-best. Second-best is nearly as strong as best, so a 35% rate of it
would barely register; a uniform pick is a real mistake, sometimes an
expensive one. Both the rates above and this choice are tuning knobs — Q
measures them, and the ordering assertion is what they have to satisfy.

**Levels are per seat, not per table.** A five-player game can hold two Easy
and two Hard. This costs nothing to build, because the level lives on the
`AiPlayer` instance rather than anywhere global, and the setup screen can
still offer a single "set all" control later.

**Difficulty is never information.** No level reads more of the state than
§2 allows, and no level gets coins, discounts or a peek at a hand. The only
difference between Easy and Hard is how often Easy throws a turn away.

### The one trap here: whose generator

A slip needs randomness, and randomness in this engine has exactly one rule —
it comes from `SeededRng`, never from `randi()`. But it must **not** come
from `GameState.rng`, which is the generator that deals the cards. Drawing
from it would mean the AI's thinking changed what everybody was dealt, and
the same seed would stop reproducing the same game the moment a difficulty
changed.

So each `AiPlayer` owns its own `SeededRng`, derived from the game seed and
the seat index. `full_game_test.gd` already does exactly this for its random
chooser — `SeededRng.new(seed * 31 + 7)`, with the comment "choices are drawn
from their own generator, so that what the players decide cannot change what
they were dealt". Same reasoning, same fix.

Determinism survives intact: a seed plus a set of difficulty levels replays
one identical game.

---

## Build order

| # | Session | Builds | Status |
|---|---|---|---|
| N | Evaluation | `PositionValue`: weights as data, and the terms above, scored against a `GameState` + seat | **done** |
| O | Choosing | `AiPlayer.choose()`: legal moves, one-seat apply on a clone, best value, deterministic tie-break | **done** |
| P | Difficulty and the other decisions | the three levels and their slip rates, the dig, Babylon B's seventh card | **done** |
| Q | Proving it | AI-vs-random and level-vs-level over seeded games at every table size; the bars in the header | **done** |

One class per session, as always. N before O because an evaluator can be
tested on hand-built positions with no search at all, and a search is
untestable while the thing it maximises is still moving.

Q is last and is not optional: until it runs, "sensible" is an assertion
about the AI made by the person who wrote it.

---

## Contracts

Intended shapes. Fill in properly as each is built, and move the signatures
into [09-core-api.md](09-core-api.md) in the same change.

### N — `PositionValue` — **built**

```gdscript
AiWeights                            # RefCounted, data only
    victory_point: float = 1.0
    coin: float = 0.15
    production: float = 1.2
    shield: float = 0.6
    chain: float = 0.8
    static default() -> AiWeights

PositionValue                        # all static
    const REPEAT_UNIT_VALUE := 0.35
    const CHOICE_UNIT_VALUE := 1.0
    static of(state: GameState, seat: int, weights: AiWeights) -> float
```

A float, not an int: the terms are weighted sums and rounding them early
throws away exactly the distinctions the search needs.

**Higher is better, always**, including for military — a defeat token is
negative and the evaluation does not clamp, the same way `ScoreBreakdown`
does not.

**Two terms from the table above were dropped, both to avoid counting
something twice.**

- **Science.** `Scorer` already values symbols exactly — the `n²` curve and
  the set bonus both — so a science term would count the same third compass
  in two places. The table listed it as "already in `ScienceScorer`", and on
  building it that turned out to mean "not a weight at all".
- **Wonder stages left.** Every candidate move faces the same unbuilt stages,
  so the term cancels out of every comparison the search makes; and when a
  move *does* build one, `Scorer` counts the points and the other terms count
  whatever the stage granted. Worse, rewarding stages *left* would have
  taught the AI to avoid building them — the opposite of the intent.

`AiWeights` is `RefCounted` rather than a `Resource`. A `.tres` would let the
weights be tuned in the editor, which sounds useful and is not yet: nothing
tunes them but session Q, which is code. Revisit if a human ever wants to
drag the sliders.

**Tests: 30 assertions, and nearly all of them are exact numbers.** The
fixture is one fixed table — seat 0 is Olympia A, which makes Wood and
nothing else — so the untouched baseline is computable by hand at 2.65, and
every term is asserted as a delta from it. "The value went up" would pass
just as happily with two terms swapped; `BASELINE + 0.42` would not.

**Mutations: nine, all caught.**

| Mutation | Caught by |
|---|---|
| production has no diminishing returns | 2 |
| the conflict projection ignores the age | 2 |
| only one neighbour is fought | 4 |
| a chain already spent still counts | 2 |
| the coin weight replaced by its own literal value | 3 |
| production read `for_sale` instead of `for_own_use` | 2 |
| the score term reads one column instead of the total | 12+ |
| the evaluation peeks at a neighbour's hand | 1 |
| choice producers are not counted | 2 |

The `for_sale` mutation is the one worth remembering: it is caught only
because a test uses the **Caravansery**, a yellow card whose production its
neighbours may not buy. With a brown card in that test the two pools agree
and the mutation survives silently.

The peeking mutation is caught by exactly one assertion, and that is the
right number — it is a single rule with a single statement. It fires.

### O — `AiPlayer`

```gdscript
AiPlayer
    _init(p_weights: AiWeights)
    choose(state: GameState, seat: int) -> Move
```

Difficulty arrives in P, not here. O builds the seat that always takes its
best move — which is Hard — and P adds the slip that makes the other two.

**`TurnResolver.immediate_coins()` became public.** The AI has to know what a
build pays before deciding to make it, and duplicating that logic would let
the two drift. Safe to expose: it asks a question and changes nothing. What
stays private is the *applying* of a turn.

### The thing session O actually found

**The first working version discarded almost everything.** Three AI seats
across a whole game built 7 structures and raised 0 wonder stages, where the
random chooser builds around 33 a game. Every invariant held; it simply
played a nonsense game.

The cause was arithmetic, and it is worth writing down because the same trap
is waiting for every future weight. **Discarding a card is worth about 1.45**
— three coins, which is a treasury point plus the coin weight three times —
while the production weight of 1.2 made a brown card worth 1.2. Selling
therefore beat building, on every brown card, every turn. The seats never
built production, so they could never afford anything else, so they sold that
too. This is precisely the failure the plan predicted in "scoring alone is a
bad evaluation function", arriving through a door nobody was watching: the
term existed, it was just too small to matter.

Fixed by measurement rather than by taste. A sweep over three games at five
weights:

| `production` | structures built | wonder stages | cards discarded |
|---|---|---|---|
| 1.2 | 27 | 0 | 135 |
| 1.8 | 130 | 9 | 23 |
| 2.5 | 136 | 11 | 15 |
| 3.5 | 134 | 12 | 16 |
| 5.0 | 135 | 16 | 11 |

There is a cliff between 1.2 and 1.8 and a plateau above it. **2.5 sits in
the middle of the plateau**, not at its edge, which is the point: the exact
value does not matter much, and a number chosen at the cliff edge would.
Session Q tunes properly, against win rate rather than against structure
count.

Two things follow for later sessions. Any weight can be *too small to
function* rather than merely imprecise, and no unit test would have caught
this — every one of them passed while the AI sold its whole hand. It took
playing a game and looking at the result.

### Testing notes

**30 assertions**, and the one that matters most is that three AI seats play
a complete game with zero refusals, ending with every card accounted for and
a city worth more than 20 structures. The last clause is there because an AI
that discarded everything would satisfy all the others — which is exactly
what happened, and exactly how it was found.

`_play_out()` is asserted **directly**, reaching past the underscore, rather
than only through `choose()`. It has to be: the evaluation cannot see all of
what it does — a spent Olympia waiver is worth nothing to `PositionValue`
today — so that part of the hypothetical is invisible from outside and would
sit wrong indefinitely. The invariant is faithfulness, not value: a position
the AI reasons about must be one the rules could have produced.

**Mutations: eight, all caught** — but one only after the test above was
written.

| Mutation | Caught by |
|---|---|
| ties go to the later move (`>=`) | 2 |
| the move is never played out | 4 |
| candidates are tried on the real state, not a clone | 8+ |
| the hypothetical never pays for the move | 2 |
| a build's own coins are not credited | 2 |
| the hypothetical does not spend Olympia's waiver | 1, after strengthening |
| the buyer pays itself instead of its neighbour | 2 |
| no search at all — the first legal move wins | 4 |

The waiver mutation **survived** the first time and is the useful one. Not
redundant code: a position with the card built and the waiver still in hand
is not a position the rules can produce, and the day the evaluation learns to
value an unspent waiver, an AI that never spent one in its hypotheticals
would count the same ability twice. The fix was a test, per CLAUDE.md §7.1,
not a deletion.

- Reads `MoveValidator.new(state, seat).legal_moves()` and nothing else about
  what is legal. The AI does not re-derive the rules.
- Evaluates each candidate on a clone, keeps the best.
- **Ties break on move order, not on a coin flip.** `legal_moves()` is
  already stable (hand order, then action order), so the same position gives
  the same answer on every machine. The only randomness in the class is the
  difficulty slip, and that draws from the seat's own `SeededRng`.
- Never returns `null`. `legal_moves()` is never empty — discarding is always
  legal — so a null return means a bug, not a position.

### P — difficulty, the dig and the seventh card — **built**

```gdscript
AiPlayer
    enum Difficulty { EASY, MEDIUM, HARD }
    const SLIP_PERCENT_BY_DIFFICULTY := [35, 10, 0]   # indexed by Difficulty
    _init(p_weights: AiWeights, p_difficulty := Difficulty.HARD,
          p_rng: SeededRng = null)
    choose_free_build(state: GameState, seat: int,
                      pending: PendingFreeBuild) -> CardData   # null = decline
    choose_seventh_card(state: GameState, seat: int,
                        primary: Move) -> Move                 # null = none
```

A const array indexed by an enum, the same shape as
`ConflictResolver.VICTORY_TOKEN_BY_AGE`. The rates are tuning data, not
rules, and Q is what says whether they are right.

`p_rng` is the seat's **own** generator, never `state.rng` — see the trap
above. Hard draws from it zero times, so a table of Hard seats is fully
deterministic without the generator mattering at all, which is why it
defaults to null.

**Three departures from the contract as planned, all forced by the code:**

- **Percentages, not fractions.** `SLIP_RATE_BY_DIFFICULTY := [0.35, 0.10,
  0.0]` needed a float draw, and `SeededRng` has `randi_range()` and no
  `randf()`. Adding one to the engine's single generator for this would have
  been a wider change than the feature needs, so the rates are integers and
  the draw is `randi_range(1, 100) <= percent`.
- **`choose_seventh_card()` takes the primary move.** Babylon B's seventh card
  is not a free choice of card: it is whatever the two-card hand has left over
  once the first card is played, so the only decision is what to *do* with it.
  It is evaluated against a position where the primary has been played out and
  nothing else has — which is exactly what the turn loop re-checks it against.
  A pleasant consequence: with the primary played, the hand holds only the
  spare, so `legal_moves()` on that position already **is** the seventh card's
  option list, waiver variant included.
- **`choose_free_build()` never declines deliberately.** Nothing in
  `PositionValue` can be lowered by a free card — points, production and
  chains only go up, and a card cannot reduce shields — so taking the best
  option is always at least as good as passing, and a decline branch would
  have been unreachable code. Declining stays reachable **through a slip**,
  since not bothering to dig is exactly what a careless player does; null is
  in the hat alongside the other cards.

**The dig reuses `TurnResolver.complete_free_build()` on a clone** rather than
writing the rules of a dig down a second time. The card moves rather than
copies and pays its own coins because that method already says so.

**Slips apply to all three decisions.** An Easy seat that plays carelessly all
game but digs perfectly out of the discard pile is incoherent.

**Mutations: six, all caught.**

| Mutation | Caught by |
|---|---|
| the levels swapped, and Hard made fallible | 4 |
| the slip draws on the deal's generator | 2 |
| a careless player never declines the dig | 1 |
| the seventh card is chosen before the primary is played | 2 |
| the dig takes the first option instead of the best | 1 |
| a slip decides nothing and returns the best anyway | 4 |

**One measurement mistake worth recording**, because it looked exactly like a
bug in the feature. The first slip-rate count compared only the *card* each
choice landed on, so a slip from building a card to selling the same card read
as no slip at all, and Medium measured 4 slips in 200 instead of about 20. The
rates were right; the ruler was wrong. A slip is a different **move**, and a
move is a card and an action.

Do the free build and the seventh card slip too? **Yes** — they are turns
like any other, and an Easy seat that plays carelessly all game but digs
perfectly out of the discard pile is incoherent. Same rate, same generator.

### Q — proving it — **built**

`Tests/Core/ai_strength_test.gd`, driven by `Tests/Helpers/ai_arena.gd`,
which is the only place a whole game is played from for these measurements —
a driver that differs between two measurements measures the driver. It plays
88 games and takes about nine seconds, where the rest of the suite is
milliseconds. That is the price of measuring a player rather than a function.

**Measured, with Hard against random opponents over ten seeded games per
table size, the AI seat moving chair with the seed:**

| Table | Wins | × fair share | Points clear of the best opponent |
|---|---|---|---|
| 3p | 9/10 | 2.70 | +22.7 |
| 4p | 10/10 | 4.00 | +24.4 |
| 5p | 9/10 | 4.50 | +17.8 |
| 6p | 10/10 | 6.00 | +18.3 |
| 7p | 10/10 | 7.00 | +12.9 |

**And the three levels, sixteen seeds, levels rotating between chairs:**

| Table | Hard | Medium | Easy |
|---|---|---|---|
| 3p | 51.7 pts, 10 wins | 47.7, 4 | 41.6, 2 |
| 5p | 84.2 pts, 8 wins | 75.3, 5 | 67.0, 3 |

#### Medium moved from 10% to 20%

The ordering bar **failed on first measurement**: at 4 players Medium beat
Hard, 65.3 points a game to 62.7, over 30 seeds. Not noise in the test — a
10% slip rate simply does not cost enough to make a different opponent.

A sweep of slip rate against strength, 80 games per row:

| Slip % | Wins | Margin |
|---|---|---|
| 0 | 79/80 | +19.7 |
| 10 | 77/80 | +16.1 |
| 20 | 66/80 | +12.9 |
| 35 | 45/80 | +6.0 |
| 50 | 48/80 | +3.3 |
| 65 | 36/80 | −1.9 |

0 and 10 are 3.6 points apart, which is inside game-to-game variance. 0, 20
and 35 are spaced about seven points each, and that separates cleanly at
every table size. **So Medium is 20%, not the 10% the owner's brief
suggested** — the brief said "roughly", and roughly 10% turned out not to be
a difficulty. Worth flagging if they want the levels closer together; the
rates are one const array away.

#### The win bar alone was not enough

The mutation that matters most: setting the production weight back to 1.2 —
the exact regression session O found, where the AI sells its whole hand —
**still wins** 2.70 to 5.60 times its fair share. The random chooser is a
weak enough baseline that even a bad player beats it, and wins saturate.

What collapses is the margin: 19.2 points a game becomes 9.3. So there is a
second bar, `MIN_AVERAGE_MARGIN`, on points rather than wins, averaged over
every table size. Without it this suite would have passed the worst
regression the project has had.

**Mutations: three, all caught.**

| Mutation | Caught by |
|---|---|
| production weight back to 1.2 (the session O regression) | the margin bar — and nothing else here |
| Hard made as careless as Easy | 4, including both ordering bars |
| the search keeps the worst move instead of the best | every win bar and the margin bar |

---

### A1 — the AI and its own wonder (2026-09-24)

Found in migration session E5: every bar above passed on the 2nd edition,
but Hard raised **0.76 wonder stages a game against random seats' 1.32**, and
reached Olympia Day's free-card stage in 0 of 17 games and Babylon Night's
seventh-card stage in 0 of 13 (200 games, 40 seeds × 3–7 players). Two of the
new rules never happened for an AI seat.

**Two causes, found by a probe** that logged every Hard decision where a
stage was legal (100 games):

| | Age I | Age II | Age III |
|---|---|---|---|
| Decisions with a stage legal | 55 of 600 | 282 of 600 | 351 of 600 |
| Stages built | 7 | 34 | 29 |
| Cards sold | 70 | 56 | 111 |

1. **An ability was worth nothing.** `PositionValue` counted score, coins,
   production, shields and chains; a stage that grants a free build or an
   extra turn scored 0, and selling the card scored ~1.45.
2. **Coins were over-valued late.** When Hard sold a card with a stage
   legal, the stage lost by about a point — mostly a 3-point stage paying 4
   coins for its resources, at 1/3 point plus the 0.15 flexibility weight a
   coin. Flexibility is worth nothing on the last turn, but the weight never
   changed.

**Fixes**, each measured on its own:

- Two new weights, `free_build` 1.5 and `extra_turn` 2.5, times the payouts an
  ability will still make — **counted from the calendar, never from the
  city**, so using an ability never lowers the value (see docs/09).
- The coin weight fades in step with the turns left, from full on the first
  turn to nothing on the last. No new weight: a knob tested at 0, 0.25, 0.5
  and 1.0 was removed once 0 won.

**Measured head to head**, which is the instrument that matters here —
against random every setting finished within half a point, because wins
*and* margin saturate against a weak baseline. All-Hard tables, half the
seats on each version, chairs alternating, 200 games, run twice with the
sides swapped and averaged (a control of the old AI against itself showed
the seating alone is worth +0.6 points to one side):

| Change | Points a seat vs the old AI | Wins, new : old |
|---|---|---|
| abilities, `free_build` 1.5 / `extra_turn` 2.5 (kept) | +0.24 | 205 : 196 |
| abilities, 2.5 / 2.5 | +0.09 | 203 : 198 |
| abilities, 4.0 / 4.0 | −0.16 | 196 : 205 |
| coins fade to 0 | **+2.4** | 230 : 170 |
| coins fade to 0, **fresh seeds** | **+2.0** | 228 : 173 |
| coins fade to 0.25 | +2.0 | 221 : 179 |
| coins fade to 0.5 | +0.07 | 190 : 210 |

Valuing abilities is about neutral for strength; what it changes is
behaviour. The coin fade is the strength: about two points a seat, held on
seeds it was never tuned on. The 0.5 row is the odd one out — four to five
times the run-to-run noise from its neighbours — and is reported rather than
explained.

**After both**, against random (200 games): Hard raises 1.26 stages a game
(was 0.76), and reaches Babylon Night's seventh card in 11 of 13 games (was
0), Olympia Night's first free stage in 7 of 8 (3), Halicarnassus Night's dig
in 10 of 16 (3), Halicarnassus Day's in 4 of 8 (0) and Olympia Day's free
colours in 6 of 17 (0). It still raises a few *fewer* stages than the random
seats, which build one whenever it is legal; that is not a strength measure,
so `ai_strength_test` reports stages as a note, not a bar. The bars: average
margin +22.2 (bar 15), Hard 3.0–7.0 × its fair share, and the levels ordered
— Hard 57.0 / Medium 48.2 / Easy 44.9 points at 3 players, 89.1 / 77.1 / 66.1
at 5.

Tests: exact values for the coin fade and for every ability's payout count
by age and turn, the new weights in the all-weights-zero test, and a chooser
test in which Babylon Night raises its first stage rather than sell an
unaffordable card. **Mutations: 9 of 9 caught** -- each weight off, the fade
removed and off by a turn, and each ability's count broken in turn.

---

## Open questions

- **Is one ply enough for Hard?** Probably, for base-game 7 Wonders against
  random opponents, and it is what Q measures. If it is not, the next step is
  one ply plus a guess at what the neighbours will do — not a deeper tree,
  which runs into the simultaneity problem from every direction at once. A
  search depth would then become a second thing that separates the levels;
  until Q says otherwise, the slip rate is the only one.
- **How expensive is a clone?** Roughly 20 legal moves × 7 seats × 18 turns ≈
  2,500 `GameState.clone()` calls a game, plus a `Scorer` pass each. Fine
  headless; unmeasured with a UI waiting on it. Measure in session O rather
  than optimising first — `PlayerState`-only cloning is the obvious fallback
  if it bites.
- **Does the AI need to model being passed a hand?** A real player reasons
  about what they are handing their neighbour, and about what is missing from
  a hand coming back round. Out of scope for v1, and the place it would go is
  the evaluation, not the search.
