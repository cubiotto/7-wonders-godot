# Milestone 3 plan — scoring

**Done when** all seven categories are exact, every one of the ten guilds is
covered by a test, and the full-game test ends each game with a scored
result and a winner.

Milestone 2 is finished: see [10-milestone-2-plan.md](10-milestone-2-plan.md).
This file follows the same rules — tick sessions off here, and when the code
departs from a contract below, change the contract in the same commit.

---

## Two things found while planning this

Both were found by checking the generated data against the PDF's own guild
and card appendix, which describes effects in **text** even though the card
faces print them as icons. Neither is a scoring bug yet, because there is no
scorer; both would become one.

- **O9 — the Craftsmens Guild is worth 2 VP, not 1.** The supplied dataset
  says 1. The PDF says *"2 Craftmans Guild: 2 victory points for each"*. It
  is the only guild with an asymmetric value, because grey cards are scarce.
  Every other guild value checks out.
- **O10 — the turn loop never pays the Age III commercial coins.** Haven,
  Lighthouse, Chamber of Commerce and Arena pay coins *when played*, against
  the city as it stands at that moment, and the Lighthouse counts itself.
  `TurnResolver._immediate_coins()` only handles `CoinEffect`.

O10 is the first session below, because the counting it needs is the same
counting the whole of scoring needs.

**Both were fixed in session G**, along with a third thing neither of them
saw — see below.

---

## What session G actually found

### A third card in O10's family, and a rule about *when*

O10 named the four Age III cards. But `coins_per_card` also carries the
**Vineyard** and the **Bazar**, which were equally unpaid, and those two are
`SELF_AND_NEIGHBOURS` rather than `SELF`. That turns out to decide the order
of operations inside a turn, because the rulebook says:

> Clarification: The brown cards built in the neighboring cities on the same
> turn as the Vineyard are counted.

So a seat's Vineyard counts cards its neighbours played *on this very turn*.
`TurnResolver.resolve()` therefore builds every seat before paying any seat —
two loops over the seats, not one. Folding the payment back into the build
loop compiles, passes almost everything, and makes the same position worth
different money depending on where you sit: with three seats it paid seat 0
nothing and seat 2 one coin for identical Vineyards. There is a test for
exactly that.

### The full-game test did not move, and that is not a mistake

The plan predicted the determinism signatures and the "is it a real game"
thresholds would shift, because more coins means more affordable cards. They
did not move at all: 163 structures, 32 stages, 5 wonders finished, before and
after.

Measured rather than assumed. The games *do* differ — seats finish holding 905
coins across the five table sizes instead of 866 — but not one of those 39
extra coins ever flipped a card from unaffordable to affordable. Seats in this
engine are much more often short of *resources* than of money, and the
conditional coins mostly arrive in Age III when there is little left to buy.

Two things follow. Nothing needed re-baselining. And the full-game test does
not really cover this feature — 13 conditional-coin cards get built across
those games and no assertion looks at any of them. The unit tests carry it
alone, which is fine, but do not read a green full-game run as evidence here.

---

## The seven categories

Scored **only at the end of Age III**, in the rulebook's own order. The
breakdown keeps them apart rather than summing as it goes, so a wrong total
can be traced to a category.

| # | Category | Rule | Where it comes from |
|---|---|---|---|
| 1 | Military | sum of conflict tokens; may be negative | `PlayerState.military_score()` — done |
| 2 | Treasury | 1 VP per **3** coins, remainder scores nothing | `coins / 3`, integer division |
| 3 | Wonders | VP printed on each built stage | `VictoryPointEffect` on built stages |
| 4 | Civilian | VP printed on the card | `VictoryPointEffect` on **blue** cards |
| 5 | Science | two formulas **added**; wildcards chosen to maximise | `ScienceEffect` |
| 6 | Commercial | conditional VP on Age III **yellow** cards | `PerCardScoreEffect`, `PerWonderStageScoreEffect` |
| 7 | Guilds | ten conditions | the same effects, on **purple** cards |

**Categories 6 and 7 share their effect classes.** What separates them is the
colour of the card the effect sits on, not the effect type. A scorer that
keys off the effect will put guild points in the commercial column and the
total will still be right — which is exactly the kind of bug a per-category
breakdown exists to catch.

---

## Build order

| # | Session | Builds | Status |
|---|---|---|---|
| G | Counting, and coins owed | `ScopeCounter`; `TurnResolver` pays per-card and per-stage coins; fix O9 | **done** |
| H | The plain categories | `Scorer`, `ScoreBreakdown`: military, treasury, wonders, civilian | **done** |
| I | Science | both formulas, wildcards brute-forced | **done** |
| J | Commercial and guilds | all ten guilds, plus Olympia B's copied guild | **done** |
| K | Standings | tie-break on coins, shared wins, wired into the full-game test | **done** |
| L | Free builds | `FreeBuildEffect` — Halicarnassus digs through the discard pile | **done** |
| M | Free builds | `FreeBuildEffect` — Olympia A's from-hand waiver (O7) | **done** |

Sessions L and M are Milestone 2 leftovers rather than scoring tasks, and are
last by decision (2026-09-21). Scoring is self-contained and does not depend
on them. **With M done, Milestone 3 is complete**: every rule in the base game
is now implemented, and the next milestone is the AI.

**Correction (2026-09-22).** This paragraph used to claim that Halicarnassus
"does nothing at all in a real game — all four of its stages carry only
`FreeBuildEffect`". That was wrong twice over, and checking the data settled
it in one command. Each side has **three** stages, not four, and both carry
victory points as well: A is 3 VP / dig / 7 VP, and B is 2 VP + dig / 1 VP +
dig / dig. It was losing one ability, not everything.

---

## Contracts

### G — Counting, and the coins the turn loop owes — **built**

Signatures are in [09-core-api.md](09-core-api.md), which is the index to
read. What follows is only what the session settled.

`SELF` is the seat alone, `NEIGHBOURS` is its two neighbours and **not**
itself, `SELF_AND_NEIGHBOURS` is all three. Only the Builders Guild uses the
third, and only the Shipowners Guild uses the first among the guilds.

`TurnResolver._immediate_coins()` now pays `coins_per_card` and
`coins_per_stage` as well as `CoinEffect`. The card is already in the city by
then, which is what makes the Lighthouse count itself.

The three warnings this section carried, and how they turned out:

1. **Fix the generator, not the `.tres`.** Done — the override is in
   `Tools/build_card_resources.gd` with a comment quoting the PDF, and it
   overrides the source's effect *text* too, so nothing downstream displays
   "1 VP". Regenerating is idempotent: re-running the tool changed that one
   card and nothing else.
2. **Add a data-integrity assertion for it.** Done, and it pins the **scope**
   as well as the rate — a guild quietly switched to `SELF` would still score,
   just for the wrong city. Three neighbouring guilds are pinned alongside it
   so that 2 reads as the exception it is.
3. **Expect the full-game test to shift.** It did not. See "What session G
   actually found" above; this was worth measuring rather than assuming, in
   both directions.

**Mutation testing.** Nine mutations, every one confirmed applied by printing
the changed function before running, and all nine caught:

| Mutation | Caught by |
|---|---|
| `_immediate_coins` handles only `CoinEffect` (the pre-fix code) | 5 |
| payment folded back into the build loop | 2 |
| paying before building, so the Lighthouse misses itself | 3 |
| `NEIGHBOURS` includes the seat itself | 7 |
| left neighbour dropped | 12 |
| right neighbour dropped | 12 |
| coin rates read the `points_per_*` field | 5 |
| Craftsmens Guild data back to 1 VP | 1 |
| defeat-token count includes victories | 3 |

Two of those are worth keeping in mind for session J, because they are the
mistakes this code invites: reading the point rate where the coin rate belongs
(the Arena is the only card where the two differ — 3 coins, 1 point — so it is
the one that catches it), and a scope that reaches only one neighbour.

A note on method: one mutation run was reported as caught when it had never
executed at all — `grep -c` returned 0, exited non-zero, and short-circuited
the `&&` before the test command. A skipped run and a caught mutation look
identical if you only read the exit status. Check that the suite actually
ran.

### H — The plain categories — **built**

Signatures are in [09-core-api.md](09-core-api.md). Treasury truncates, and is
written out with `@warning_ignore("integer_division")` rather than left
implicit, so the next reader can tell "we wanted truncation" from "we forgot
to round". 5 coins is 1 point, not 2. `treasury_points()` is public because it
is the one category that is a formula rather than a lookup.

**Science, commercial and guilds return `Scorer.NOT_SCORED` until sessions I
and J**, and the suite asserts they are zero. Without that, either session
landing half-done would hide inside a total that still looks plausible.

**The colour filter cannot be tested with the shipped data.** Every card in
the game that prints flat victory points is blue, so `_civilian_points()`
would give identical answers with the colour test removed — and a mutation
proved exactly that, surviving until the test built a synthetic yellow card
printing 5 VP. Session J adds the yellow and purple cards that make the
distinction load-bearing; the assertion is there waiting for them.

**Mutation testing.** Eight mutations, all caught:

| Mutation | Caught by |
|---|---|
| treasury rounds up instead of truncating | 8 |
| civilian drops the colour filter | 1 (the synthetic card, and nothing else) |
| wonders column reads the city's cards | 7 |
| wonders counts every stage, built or not | 7 |
| military takes the absolute value | 2 |
| `total()` omits civilian | 2 |
| `total()` omits guilds | 1 |
| `score_seat` always reads seat 0 | 4 |

Two of those were caught by a single assertion each, which is thin. The
`total()` one prompted a test that fills all seven columns with distinct
powers of two, so dropping *any* column now fails — the guilds and commercial
columns have no other coverage until session J.

### I — Science — **built**

Signatures are in [09-core-api.md](09-core-api.md). Both formulas apply and
are **added**. Wildcards are assigned at scoring time by search, because no
heuristic works: 1/1/0 wants the set (10 beats 5) and 4/0/0 wants the pile
(25 beats 17). The rulebook's worked examples are tests — 3/2/1 scores 21,
3/2/2 scores 31.

`score()` enumerates *splits* of the wildcards rather than all `3^n`
orderings, on the reasoning that only the totals matter. That is a small
departure from this plan's "do not be clever", so the suite settles it rather
than arguing: `_naive_best()` assigns each wildcard separately with no
shortcuts, and the two are compared across all 256 positions up to 3 of each
symbol and 3 wildcards. A deliberate off-by-one in the split loop produces 41
mismatches, so the check has teeth.

**A data bug found here — O11, the Laboratory.** The supplied dataset says
"Grants 1 tablet." Its card face shows a **cog**. Three things agree the
dataset is wrong: the art, the science chain (Workshop cog → Laboratory →
Observatory cog, and 7 Wonders chains science cards of the same symbol), and
the totals — as supplied the game held 5 tablets, 4 compasses and 3 cogs
instead of the 4/4/4 the base game ships. All twelve green cards were checked
against their art; the Laboratory is the only one wrong. Corrected in the
generator through a new `SOURCE_EFFECT_CORRECTIONS` table, which replaces the
effect *sentence* before parsing so the card's `description` comes out right
too. `data_integrity_test.gd` now asserts the 4/4/4 split, which is the check
that would have caught it.

**A coverage gap found by mutation.** Babylon A stage 2 and Babylon B stage 3
each grant a wildcard symbol, and they are the only wonder stages in the game
that grant one. The first test table had no Babylon, so a mutation changing
`player.all_effects()` to `player.city.card_effects()` — dropping wonder
stages entirely — **survived a full green run**. Fixed with a Babylon table;
the same mutation now fails three assertions. Worth remembering for session J:
Olympia B's copied guild has the same shape, one wonder that nothing else
resembles.

**Where the Scientists Guild scores.** It is purple, but it grants a symbol,
and a symbol only ever scores through the science formulas — so it feeds the
science column and contributes nothing to the guilds column. Session J must
not add it again.

**Mutation testing.** Eight mutations, all caught (I6 only after the gap above
was closed):

| Mutation | Caught by |
|---|---|
| better of the two formulas instead of their sum | 11 |
| set bonus 7 → 5 | 11 |
| greedy wildcards — always grow the biggest pile | 7, incl. 109 cross-check mismatches |
| split loop off by one | 3, incl. 41 cross-check mismatches |
| the wildcard flag ignored | 2 |
| science reads the city only, not the wonder | 3 — **survived until a Babylon was at the table** |
| Laboratory data reverted to a tablet | 6 |
| science column left unwired | 7 |

### J — Commercial and guilds

The ten guilds, all already in the data as effects:

| Guild | Effect |
|---|---|
| Workers | 1 VP per brown, neighbours |
| Craftsmens | **2** VP per grey, neighbours (O9) |
| Traders | 1 VP per yellow, neighbours |
| Philosophers | 1 VP per green, neighbours |
| Spies | 1 VP per red, neighbours |
| Magistrates | 1 VP per blue, neighbours |
| Shipowners | 1 VP per brown, grey **and** purple, self |
| Builders | 1 VP per wonder stage, self and both neighbours |
| Strategists | 1 VP per defeat token, neighbours |
| Scientists | a wildcard science symbol |

**Olympia B stage 3 copies a neighbour's guild**, chosen at the end of the
game. Because the copied guild may be the Scientists Guild, the choice
changes the science score too — so it cannot be scored in isolation. Try
each candidate guild, score the whole seat with it, keep the best.

### J — built

All ten guilds have a test, which closes the last ⬜ in CLAUDE.md §7.

**One function serves both columns.** `_colour_score(state, seat, colour)`
sums the conditional effects on every card of one colour, and the colour is
the *only* thing separating commercial from guilds — the two carry the same
effect classes at the same rates over the same scopes. Two functions keyed off
effect type would file guild points under commercial and still total
correctly.

**The copy is scored by whole-seat search**, as planned, and the no-copy case
is included: a seat can own the stage while both neighbours hold no guild. A
copy is *borrowed, not owned* — the card never enters the city, so it does not
count towards the Shipowners Guild's purple cards.

**The shared neighbour fixture gives every colour a different count**
(brown 3, grey 1, blue 4, yellow 1, red 5, green 6) so that no two of the six
neighbour-scope guilds can score the same value. With four colours at 2 apiece
— the obvious fixture — a guild pointed at the wrong colour passes. The
fixture's own counts are asserted before anything is built on them.

**Mutation testing.** Nine mutations. Eight caught at once; one survived:

| Mutation | Caught by |
|---|---|
| commercial reads purple (columns crossed) | 12 |
| conditional points read the coin rate | 13 |
| the copy chosen by the guilds column, not the total | 3 |
| a seat may copy its own guilds | 5 |
| the Strategists' defeat-token branch removed | 1 |
| the copied guild's effect dropped | 5 |
| `_can_copy_a_guild` reads the city, not the built stages | 5 |
| **the copied guild credited to commercial as well** | **0 — survived** |

The survivor is the interesting one. Crediting a copied guild to *both*
columns leaves the guilds column correct and inflates the total, and no copy
test looked at `commercial`. One assertion closed it. The lesson generalises:
every test here checks the column it is about, and a double-count is invisible
to all of them unless something checks the column it should *not* have
touched.

### K — Standings

```gdscript
# Scripts/Core/standings.gd
Standings
    ranked: Array[ScoreBreakdown]    # best first
    winners: Array[int]              # more than one if a tie survives
```

Highest total wins. **Tie-break is most coins in the treasury**, and a tie on
coins is explicitly *not* broken any further — report a shared win rather
than inventing a third rule.

Then the full-game test scores every game it plays and asserts the obvious
invariants: the breakdown sums to the total, treasury matches `coins / 3`,
military matches the tokens, and nothing is negative except military.

### K — built

`Standings.of(state)` takes the **state**, not a list of breakdowns, because
the tie-break reads coins and coins are not a scoring category. That
distinction is the trap in this rule: 8 coins and 6 coins both score 2
treasury points, so comparing the score column would call that a draw when
the richer seat should win. There is a test for exactly that.

The full-game test now scores all five games. It asserts no expected totals —
there is no independent way to compute the right score for a random position
short of writing a second scorer, and two implementations of the same
misunderstanding agree with each other. It checks internal consistency
instead: each column against the thing it derives from, and the total against
its own columns. That earns its keep — scoring treasury from `spendable_coins`
(the turn budget) instead of `coins` fails 23 assertions there and none
anywhere else.

Those games produced **12 seats with negative military and 0 shared wins**, so
the shared-win path is carried entirely by the unit tests.

**Mutation testing.** Seven mutations, six caught, one survived:

| Mutation | Caught by |
|---|---|
| ranked worst-first | 17 |
| tie broken on treasury *points* instead of coins | 4 |
| a tie on coins broken by seat anyway, so no shared win | 5 |
| winners compare totals only, ignoring the coin tie-break | 3 |
| `total()` drops the guilds column | 10 |
| treasury scored from `spendable_coins` | 23 |
| **the seat fall-through removed from the comparator** | **0 — survived** |

**The survivor is not a weak test; it is unreachable.** The comparator ends
`return a.seat < b.seat` so that seats level on total *and* coins have a
specified order rather than one left to `sort_custom()`, which Godot documents
as **not stable**. Deleting that line changes nothing, because Godot's sort
falls back to insertion sort on small arrays and is stable in practice — I
measured every size from 3 to 12, with full ties and partial ties, and nothing
moved. At 3–7 seats no input can distinguish the two versions.

The line stays. The alternative is depending on an implementation detail the
engine explicitly declines to promise. The test that covers it was rewritten
to say plainly that it cannot fail today and why, because the version I wrote
first — "five runs give the same order" — was vacuous: repeating one input
through a deterministic sort proves nothing about stability.

A process note: one mutation in this session was reported green when `sed` had
silently failed on a line-continuation backslash and never applied it. Caught
by grepping the file afterwards. That is the second time this project has hit
trap #1 in §7.1 from a different direction — check the mutation applied, every
time, whatever the tooling.

---

## Rules that bite, collected

Authority is [04-game-rules-reference.md](04-game-rules-reference.md), and
the PDF beats that.

- Scoring happens **once**, at the end of Age III. Nothing is scored as it
  goes.
- Treasury remainder scores **nothing**. 8 coins is 2 points.
- Military totals **may be negative**, and that is the only category that
  can be.
- Both science formulas apply and are **added together**.
- Wildcards and the copied guild are chosen **at scoring time, to
  maximise** — never when the card was played.
- A tie on points *and* coins is a **shared win**.
- Board production is **not** card production; guilds count cards. The PDF is
  explicit: "Ressources produced by boards are NOT considered as cards
  (Vineyard, Bazar, Guilds, ...)".
- The Shipowners Guild counts itself — it is a purple card in its own city.
  So does the Lighthouse: "1 coin per yellow card in the player's city, itself
  included".
- Cards played **on the same turn** by a neighbour count for the Vineyard and
  the Bazar. Every seat builds before any seat is paid.
- Coin rates and point rates on the same card are **separate numbers**. The
  Arena pays 3 coins and scores 1 point per wonder stage.

---

## L — Free builds

### Halicarnassus — built

`TurnResolver.resolve()` now reports `pending_free_builds`, and
`complete_free_build()` settles them. Signatures in
[09-core-api.md](09-core-api.md).

**A turn can now finish without being closed.** Every other choice in this
engine is submitted before the turn resolves; this one cannot be. The rulebook
is precise about why:

> Clarification: this special ability takes place at the end of the turn in
> which this stage is built. If players discard cards this turn (as in the
> case of the 6th turn of an age), the player can also choose from among them.

The list of cards to pick from does not exist until the turn's discards have
happened, so a choice submitted up front would be made blind — and on the
sixth turn it would miss exactly the cards the clarification exists to
include. Hence two phases. Core still never calls back out: it reports the
pending choice and returns.

Moving the offer one step earlier, above `_discard_leftovers()`, compiles,
resolves, and returns a perfectly plausible list. It just quietly omits the
leftovers. That mutation fails three assertions.

Other decisions worth recording:

- **The cost is waived; the no-duplicates rule is not.** A free build is still
  a construction, so a card the seat already owns is not offered and is
  refused if submitted.
- **Two copies of one card collapse to one option**, since picking between
  them is not a choice. Taking one removes a single copy, so the other stays
  available to a later dig.
- **A card dug out pays its own coins.** It has been built, so a Tavern from
  the pile pays its 5. The cost is free; the effects are not suppressed.
- **Declining is legal** — the rulebook says the player *may* build one — so
  `complete_free_build(state, seat, null)` succeeds and changes nothing.
- The card **moves** from pile to city, so the game's card count is unchanged
  and the full-game conservation check still holds.

**Mutation testing.** Eight mutations, all caught:

| Mutation | Caught by |
|---|---|
| the offer is made before the sixth-turn leftovers are discarded | 3 |
| duplicates in the pile are not collapsed | 1 |
| cards the seat already owns are offered | 1 |
| the card is copied rather than moved | 1 |
| the duplicate rule is not enforced on completion | 2 |
| a card dug out pays no coins | 1 |
| a card not in the pile is accepted | 3 |
| the source filter inverted (HAND, not DISCARD_PILE) | 6 |

A process note, and the third time this project has hit trap #1 in
CLAUDE.md §7.1 from a new direction: two `sed` mutations here failed silently
because `^\t` did not match a literal tab in the shell used. One left the call
duplicated, the other corrupted the file into a compile failure — which, per
trap #2, proves only that the compile gate works. Both were caught by printing
the changed region before believing the run. Editing the file directly is more
reliable than `sed` for anything anchored on indentation.

### Olympia A — built (session M)

The PDF, transcribed verbatim:

> The Statue of Zeus in Olympia — the player can, once per Age, build a
> structure of their choice for free. Clarification: the player can place the
> card used as a construction marker above the Wonder board and replace it
> underneath when this ability has been used.

**Both readings of this ability were right, for different editions**
(2026-09-22). The owner's version — "the first card in each colour is free" —
is the 2nd edition (2020) ability; the bundled PDF is the 1st edition
rulebook. **The project stays on the 1st edition** (backlog O13), so the
wording above is the rule. The 2nd edition migration is scoped but deferred:
[12-edition-2-migration.md](12-edition-2-migration.md).

**It is a standing cost waiver, not a second phase.** That is the whole
design, and it is the opposite of Halicarnassus from the same effect class.
The rulebook gives Olympia A no timing at all, and the options do not depend
on anything that happens later in the turn — so there is nothing to wait for.
The waiver is declared on the `Move` that spends it (`uses_free_build`),
`MoveValidator` hands it out, and `PlayerState` remembers it was spent.
Signatures in [09-core-api.md](09-core-api.md).

Decisions worth recording:

- **Per-age state is held as the age it was spent in**, not as a flag.
  Advancing the age is the caller's job, so a flag would need a reset hook
  the caller could forget; an integer compared against `GameState.age`
  recharges by itself. The rulebook tracks the same thing physically, by
  sliding the stage's marker card out from under the board and back again.
- **It is spent when the build is applied, not when it is validated.** A turn
  refused for any seat's bad choice therefore costs nobody their waiver, and
  a seat that builds twice in one turn — Babylon B — cannot spend it twice,
  because the second card is re-checked against the state the first one left.
- **The cost is waived; nothing else is.** A structure the city already holds
  is refused with the waiver exactly as without it, and the waiver buys a
  *structure*: never a wonder stage, whose card is only a marker, and never a
  discard, which has no cost to waive.
- **A card built free still pays its own coins.** Same rule as a card dug out
  of the pile: it has been built, so the Arena pays for the stages under it.
- **`legal_moves()` lists it only where it changes something.** Spending it
  on a card that is free anyway is legal but strictly wasteful, and an option
  that is never worth taking is noise in front of an AI.
- **It is read off the effect, not off the wonder.** `Source.HAND` plus
  `once_per_age`, so Halicarnassus' `Source.DISCARD_PILE` digs grant nothing
  from hand. A from-hand effect that does *not* recharge each age is not
  something the base game contains and is not implemented: it grants nothing
  rather than being quietly treated as Olympia's.

**Mutation testing.** Twelve mutations, all caught:

| Mutation | Caught by |
|---|---|
| the waiver is never spent | 4 |
| the spend is recorded against a fixed age | 3 |
| the source filter inverted (DISCARD_PILE, not HAND) | 20 |
| `once_per_age` is not required | 1 |
| the waiver is checked before the duplicate rule | 3 |
| the waiver pays for any action, stages included | 5 |
| the resolver drops the flag when re-validating | 12+ |
| the waiver is offered on cards that are free anyway | 3 |
| the waiver is spent at validation instead of at apply | 1 |
| `PlayerState.clone()` drops the per-age state | 1 |
| the free move carries the real cost, not `no_cost()` | 2 |
| `can_free_build()` never consults the spend | 5 |

Two of those started out as survivors or near-misses, and both were real
coverage gaps rather than redundant code:

- **`once_per_age` could not fail**, because no card or stage in the base game
  carries a from-hand free build that is not once-per-age. The condition was
  therefore unfalsifiable against real data. Fixed by building a stand-in
  `CardData` in the test that carries one — which also pins the more useful
  fact that the waiver keys off the effect rather than the wonder's name.
- **The free move carrying its real cost was nearly invisible**, because the
  only card being free-built in a resolved turn was one the seat could not
  afford, and an unaffordable `CostPlan` bills nothing anyway. A seat spending
  the waiver on a card it *could* have paid for — the interesting case, since
  that is where the ability saves money — was not covered at all. Now it is.

**Also corrected in session L:** [04-game-rules-reference.md](04-game-rules-reference.md)
grouped Olympia A with Halicarnassus under "resolve at the end of the turn the
stage is built". The PDF attaches that clarification to **Halicarnassus only**.
That timing claim was not transcribed from the rulebook, and the shape session
M built confirms why it mattered: Olympia A needs no end-of-turn step at all.
