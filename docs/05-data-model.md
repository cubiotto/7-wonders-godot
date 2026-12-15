# Data model

Cards and wonder boards are **Godot Resources** (`.tres`), not JSON. Chosen so
the project owner can click a card in the editor and change it with dropdowns
and spinboxes rather than hand-editing text, and so art links survive renames.

Trade-off accepted: `.tres` diffs are noisier in git than JSON would be.

Class definitions live in `Scripts/Resources/`. Instance files live in `Data/`.

---

## Enums

One shared file, `Scripts/Resources/enums.gd`, so every other script refers to
the same values.

```gdscript
class_name Enums
extends RefCounted

enum CardColor { BROWN, GREY, BLUE, YELLOW, RED, GREEN, PURPLE }

enum ResourceType { CLAY, ORE, STONE, WOOD, GLASS, PAPYRUS, TEXTILE }

enum ScienceSymbol { TABLET, COMPASS, GEAR }

enum WonderSide { A, B }

enum ActionType { BUILD_STRUCTURE, BUILD_WONDER_STAGE, DISCARD_FOR_COINS }

enum Neighbour { LEFT, RIGHT }
```

Raw materials are `CLAY, ORE, STONE, WOOD`; manufactured goods are
`GLASS, PAPYRUS, TEXTILE`. Several rules apply to one family only, so keep a
helper rather than re-listing them.

---

## Cost

```gdscript
class_name ResourceAmount
extends Resource

@export var type: Enums.ResourceType
@export var amount: int = 1
```

```gdscript
class_name CostData
extends Resource

## Paid to the BANK, not to a neighbour.
@export var coins: int = 0
@export var resources: Array[ResourceAmount] = []

func is_free() -> bool:
    return coins == 0 and resources.is_empty()
```

---

## Card

```gdscript
class_name CardData
extends Resource

@export_group("Identity")
@export var id: StringName                      ## permanent, snake_case
@export var title: String
@export var age: int = 1                        ## 1, 2 or 3
@export var color: Enums.CardColor
@export var art: Texture2D

@export_group("Cost")
@export var cost: CostData

@export_group("Chains")
## Cards that make THIS card free to build. Usually one — but Forum accepts
## either Trading Post, which is why it is an array.
@export var chain_from: Array[StringName] = []
## Cards this one unlocks. Kept for UI hinting ("this unlocks X").
@export var chains_to: Array[StringName] = []

@export_group("Deck building")
## Player counts at which one copy enters the deck.
## Duplicates mean multiple copies: [3, 5, 5] = 1 copy at 3p, 3 copies at 5p.
@export var copies_at_player_counts: Array[int] = []

@export_group("Effects")
@export var effects: Array[CardEffect] = []
```

`id` is permanent. Renaming one invalidates saved games and chain references.

### Why `copies_at_player_counts` looks like that

The rulebook's card list uses a `3+ 4+ 5+` notation meaning "one copy is added
when the player count reaches this number". A flat array of thresholds models it
directly, and the deck builder just counts entries `<= player_count`.

---

## Effects

Effects are polymorphic `Resource` subclasses. Godot's inspector lets you pick
which subclass to attach, so a card's behaviour is composed in the editor rather
than hardcoded.

```gdscript
class_name CardEffect
extends Resource

## Base class. Subclasses are interpreted by Scripts/Core/, never by themselves.
```

The set v1 needs:

| Subclass | Models |
|---|---|
| `ProduceEffect` | Resource production — see below |
| `ShieldEffect` | `shields: int` |
| `ScienceEffect` | `symbol: ScienceSymbol`, or wildcard |
| `VictoryPointEffect` | Flat `points: int` |
| `CoinEffect` | Immediate coins from the bank on build |
| `TradeDiscountEffect` | `neighbour`, `family`, price → 1 coin |
| `PerCardScoreEffect` | VP and/or coins per card of a colour, in a chosen scope |
| `PerWonderStageScoreEffect` | VP per built wonder stage, in a chosen scope |
| `FreeBuildEffect` | Halicarnassus discard-dig |
| `PlaySeventhCardEffect` | Babylon B stage 1 |
| `FirstOfColourFreeEffect` | Olympia A stage 2 — the first card of each colour is free |
| `AgeTurnFreeBuildEffect` | Olympia B stages 1 and 2 — the first / sixth turn's card is free |
| `CompleteWonderScoreEffect` | Decorators Guild — 7 VP for a complete wonder |

`ProduceEffect` has to cover five shapes the rulebook actually uses:

```gdscript
class_name ProduceEffect
extends CardEffect

enum Mode {
    FIXED,        ## always produces `resources`
    CHOICE,       ## one of `resources` per turn, player picks
    ALL,          ## every entry in `resources`, every turn
}

@export var mode: Mode = Mode.FIXED
@export var resources: Array[ResourceAmount] = []
## Board/wonder production that neighbours may not buy (Alexandria).
@export var sellable: bool = true
```

Scope for the scoring effects:

```gdscript
enum Scope { SELF, NEIGHBOURS, SELF_AND_NEIGHBOURS }
```

That one enum covers most guilds: Workers counts brown cards in *neighbours*,
Magistrates counts blue in *neighbours*, Craftsmens counts grey in *neighbours*,
while the Age III commercial cards count colours in *self*.

---

## Wonder

```gdscript
class_name WonderStage
extends Resource

@export var cost: CostData
@export var effects: Array[CardEffect] = []
```

```gdscript
class_name WonderData
extends Resource

@export var id: StringName                      ## e.g. &"gizah_a"
@export var city_name: String                   ## e.g. "Pyramids of Giza"
@export var side: Enums.WonderSide
@export var art: Texture2D
@export var starting_resource: Enums.ResourceType
@export var stages: Array[WonderStage] = []     ## length 2, 3 or 4
```

`stages` length is **not** a constant — Rhodes B has 2, Giza B has 4. Anything
that assumes 3 is a bug.

Two fields came with the Leaders expansion (LD2): `produces_resource` (false
for Roma, which produces nothing) and `board_effects` (what the board does
before any stage is built: Roma's leader costs). Every base board leaves both
at their defaults.

---

## Leader (Leaders expansion)

```gdscript
class_name LeaderData
extends Resource

enum Deck { STANDARD, EXPERT, CITIES }

@export var id: StringName          ## e.g. &"pericles"
@export var title: String
@export var deck: Deck
@export var art: Texture2D          ## cut in LD3
@export var cost: int               ## printed, coins only
@export var cost_by_age: bool       ## "A" on the card: 1 / 2 / 3 coins by age
@export var effects: Array[CardEffect] = []
```

A leader is **not** a `CardData`: it has no age, no colour, no chains and no
player counts, and its cost is coins only. Keeping it apart means no code that
loops over card colours or ages can count a leader by mistake (ruling L1,
docs/04: leaders are not coloured cards). Effects reuse the `CardEffect`
classes where the base game has one, and add twelve where it has not
(docs/09).

---

## ID conventions

| Thing | Pattern | Example |
|---|---|---|
| Card | `snake_case` of the title | `&"lumber_yard"`, `&"east_trading_post"` |
| Card duplicated across ages | suffix the age | `&"loom_1"`, `&"loom_2"` |
| Wonder | `asset_name_side` | `&"gizah_a"`, `&"rhodos_b"`, `&"abusimbel_a"` |
| Leader | `snake_case` of the name | `&"pericles"`, `&"nebuchadnezzar"` |

Loom, Glassworks and Press exist in both Age I and Age II as genuinely different
cards. They **must** get distinct ids, or the deck builder and the
no-duplicate-structures rule will both misbehave.

---

## File layout

```
Data/
├── Cards/
│   ├── age1/lumber_yard.tres
│   ├── age2/sawmill.tres
│   └── age3/workers_guild.tres
├── Wonders/
│   ├── gizah_a.tres
│   ├── gizah_b.tres
│   └── roma_a.tres          (Leaders; not in Match.WONDER_IDS)
├── Leaders/
│   └── pericles.tres        (never read by DeckBuilder)
└── Tokens/
```

Leaders and their two wonders are generated by
`Tools/build_leader_resources.gd` from `Data/source/leaders.json`. That file
holds **explicit effect records**, not sentences to parse. Edit the JSON and
re-run the tool. `Tests/Core/leader_data_test.gd` checks every field against
the docs/19 transcription.

## Authoring

`Tools/build_card_resources.gd` generates every `.tres` from the JSON in
`Data/source/`. It runs headless and reports errors rather than writing bad
data. Effects for the 53 regular cards are parsed from their (uniform) effect
sentences; the 25 irregular ones — yellow, purple, and the special wonder
stages — are written out explicitly in the script.

Edit `Data/source/*.json` and re-run the generator rather than hand-editing
`.tres`. Small one-off tweaks in the inspector are fine, but the next
regeneration overwrites them.

## Validation

`Tests/Core/data_integrity_test.gd`, run by `Tests/run_tests.gd`. The strongest
check: for every player count 3–7 and every age, the deck must total exactly
`7 × players`. That single assertion validates all 80 cards' player-count
thresholds at once. Since E2 (2026-09-24) it also pins the 2nd edition's own
totals — 27 / 23 / 30 cards, 49 / 49 / 50 physical — every value that changed
from the 1st edition, and that both ends of every chain agree.

It also checks id uniqueness, that every chain target exists and is an earlier
age, that every card has art and at least one effect, the guild count, the 2/3/4
stage counts, and a handful of known rulebook values (Pantheon 7 VP, Circus 3
shields, Giza starts on Stone, and so on).

Data bugs are quiet and they poison everything downstream. This test is cheap
insurance.

## Who reads this data

`Scripts/Core/` only. Nothing in `Scenes/` or `Scripts/UI/` should load a
`.tres` from `Data/` directly — it gets the card it needs handed to it.

Two consumers exist so far, and both treat these resources as **immutable**:
they are shared by every game and by every hypothetical position the AI tries,
so mutating one would corrupt all of them at once.

| Reads | For |
|---|---|
| `ProductionPool` | `ProduceEffect` — what a city can put on the table |
| `TradeRates` | `TradeDiscountEffect` — what that city pays its neighbours |
