# Architecture

## The three layers

Dependencies point **downward only**. Nothing lower ever reaches upward.

```
  Scenes/  +  Scripts/UI/          view layer
      Godot nodes, art, input, animation
                  │
                  │  sends intents ("play this card as a wonder stage")
                  │  reads state to draw it
                  ▼
  Scripts/Game/                     controller layer
      owns the Core instance, turns Core events into visuals,
      drives animation, decides when the AI thinks
                  │
                  │  calls plain methods, gets plain data back
                  ▼
  Scripts/Core/                     rules engine  ← knows nothing above it
      game state, legal moves, resolution, scoring, AI
```

## Why `Core` is pure

Everything in `Scripts/Core/` extends `RefCounted` or `Resource` — **never
`Node`** — and never calls `get_node`, `$`, `await`, `get_tree`, `print`,
`Input`, or anything else from the engine's scene side.

Three concrete payoffs:

1. **It can be tested.** A full game runs headless in milliseconds with no
   window, no scene tree, no art. That is the only practical way to be confident
   about guild scoring and commerce pricing.
2. **The AI can simulate.** The AI plans by cloning the game state and trying
   moves. If the state were made of nodes, cloning it would mean cloning the
   scene tree — slow, and full of side effects.
3. **Bugs stay findable.** When scoring is wrong, there is exactly one place it
   can be wrong.

The discipline costs a little ceremony at the boundary. It is worth it — 7
Wonders has more interacting rules than it looks like it does.

## Determinism

Same seed plus same inputs must always produce an identical game.

- All randomness goes through one seeded `RandomNumberGenerator`, created by the
  controller and handed to `Core` at construction.
- **Never call `randi()` or `randf()` inside `Core`.** They use a global RNG,
  which destroys reproducibility.
- Never iterate an unordered collection where the order affects outcome. Sort
  explicitly.

Determinism is what makes a bug report reducible to a seed, and what lets the AI
evaluate a position without the evaluation itself changing the game.

## Core returns events; it does not announce them

`Core` never emits signals to the scene and never logs. A resolution returns a
list of plain event records describing what happened. The controller consumes
that list: it animates each event, and hands it to the `Logger`.

```gdscript
# Scripts/Game/game_controller.gd — sketch
var events: Array[GameEvent] = _engine.resolve_turn(choices)
for event in events:
    Logger.info(event.describe())
    await _presenter.play(event)
```

Two things fall out of this for free:

- A whole game is replayable from its event log.
- The AI can resolve a hypothetical turn and simply discard the events.

## Simultaneous turns

All players choose at the same time, then everything resolves at once. The
engine models this as two distinct phases, and the split is not optional:

1. **Collect** — every player (human and AI) submits a choice: a card plus one
   of `BUILD_STRUCTURE`, `BUILD_WONDER_STAGE`, `DISCARD_FOR_COINS`.
2. **Resolve** — the engine validates all choices, applies them, moves coins
   between neighbours, and returns the event list.

Nothing may observe another player's pending choice during phase 1. In
particular the AI must not be handed the human's choice; it plans from public
information plus what it can infer from the hand it is passing on.

## Where the AI lives

`Scripts/Core/AI/`. It is a Core citizen: it reads a `GameState`, clones it,
tries candidate moves, scores the results, and returns a choice. It never
touches the scene tree.

Because `Core` is pure and deterministic, "try this move and see" is just:

```gdscript
var hypothetical := state.clone()
hypothetical.apply(candidate_move)
var value := _evaluate(hypothetical, seat)
```

Difficulty levels become search depth and evaluation quality, not cheating.

## Sketch of the Core types

Names will shift as this is built; the shape should not.

| Type | Responsibility |
|---|---|
| `GameState` | Everything about a game in progress. Cloneable. |
| `PlayerState` | One seat: city, wonder, coins, tokens, hand |
| `City` | Built structures, derived production, shields, symbols |
| `WonderProgress` | Which stages are built, what they granted |
| `TurnResolver` | Validates and applies a full round of simultaneous choices |
| `CostResolver` | Can this seat afford this cost, and by which purchase plan? **Built.** |
| `ConflictResolver` | End-of-age shield comparison, token assignment |
| `Scorer` | The seven scoring categories, end of game |
| `DeckBuilder` | Builds age decks for a player count, from a seed |
| `GameEvent` | One thing that happened, for logging and animation |

### `CostResolver` — built, and how it works

"Can I afford this?" is the hardest small problem in the game. A seat may cover
a cost from its own production, and buy the remainder from either neighbour, at
prices that per-resource discounts can change, while some of the cards on all
three boards produce *a choice* of resource rather than a fixed one.

That is a small combinatorial search, not a subtraction. Five classes, all in
`Scripts/Core/`:

| Class | Holds |
|---|---|
| `ProductionPool` | What one city can put on the table this turn |
| `TradeRates` | What one player pays per unit, per neighbour |
| `CostResolver` | The search |
| `CostPlan` | The answer: affordable or not, and who gets paid |
| `ResourcePurchase` | One line of a trade, for the log and the animation |

**Two pools per city, not one.** `ProductionPool.for_own_use()` and
`for_sale()` differ: yellow commercial cards and the Alexandria wonder stages
produce resources their owner may use but a neighbour may not buy. Selling
never deprives the seller, so the buyer and the seller each build their own
pool from the same cards and neither one's use blocks the other's.

**The algorithm.** Own fixed production is subtracted first — it is free and
locked to one resource type, so spending it can never be worse than holding it
back. What remains is a depth-first search over every "one of these" producer
on all three boards, memoised on `(producer index, remaining requirement)`.
At the leaf, whatever is still missing is bought from fixed neighbour
production, cheaper side first — correct there because each remaining unit is
independent once no choices are left.

Three things the search has to get right, each of which a simpler
implementation gets wrong, and each of which has a test:

- **Joint assignment.** Two choice cards may each be able to cover a
  requirement alone while only one pairing covers both.
- **Lookahead.** Committing a free choice card to the cheaper resource can
  force an expensive purchase later. Only comparing totals finds this.
- **Neither side is special.** The cheaper neighbour wins, and which one that
  is depends on the buyer's discounts.

**What it deliberately does not do:** chains, Olympia A's free build,
Halicarnassus' discard-dig, and legality checks such as duplicate structures or
wonder stage order. Those callers skip the resolver entirely. It only ever
answers about money. The coin-timing rule also lives with the caller: the
treasury handed in must be the one from the *start* of the turn.

The test suite is mutation-checked — each of the three behaviours above was
verified to fail when the corresponding logic is deliberately broken. A green
suite that cannot go red is not evidence.

## What goes where

| Question | Layer |
|---|---|
| Is this move legal? | `Core` |
| How much does this cost, and who gets paid? | `Core` |
| Who won the conflict? | `Core` |
| What is the final score? | `Core` |
| Which card should the AI play? | `Core` |
| When does the card animation start? | `Game` |
| What does a card look like? | `UI` |
| Which sound plays on a coin transfer? | `Game` → `AudioBus` |

If a question can be answered without knowing anything about pixels, it belongs
in `Core`.
