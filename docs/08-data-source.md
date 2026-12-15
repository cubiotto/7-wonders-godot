# Card and wonder data source

> **This describes the 1st edition data, which is being replaced.** The
> project is moving to the 2nd edition (2026-09-24). The dataset below has no
> 2nd edition; E2 regenerates `Data/` from the E1 transcription in
> [12-edition-2-migration.md](12-edition-2-migration.md), sourced from the
> official 2nd edition sheets (effects, player counts, chains), card scans
> from a Tabletop Simulator mod (costs), and the board art (wonders). The TTS
> files sit in `Game Design Document/Tabletop Simulator Files/`, git-ignored
> and never to be committed — the licensing note below applies to them in
> full. The E1 diff also found one more wrong value in this dataset: the
> Pawnshop and the Theater have each other's VP (backlog O14).

## Where it comes from

`https://github.com/kavispires/7wonderscardsearch` — a Cordova card-search app.
Two data files carry everything we need:

| File | Holds |
|---|---|
| `www/js/database/allcards.js` | 353 cards across all expansions; **78** are `game:"Base Game"` |
| `www/js/database/allwonders.js` | 64 wonder sides; **14** are `"expansion":"Base"` |
| `www/img/cards_sm/<code>.jpg` | Card art, 300×420 JPEG |

Working copies are pulled to the session scratchpad, not committed. The
generated `.tres` files in `Data/` are the artefact that gets versioned.

> **Licensing.** 7 Wonders is © Repos Production. The card text, values and art
> are their intellectual property, and this repository carries no license grant
> for them. Fine for a personal project that is not distributed; do not publish
> builds containing this art without sorting out rights.

## Verification performed

The dataset was not taken on trust. Checks run on 2026-09-21:

| Check | Result |
|---|---|
| Base-game card count | 78 — matches our 68 images plus the 10 known-missing |
| Age III purple cards | Exactly **10** — confirms the 7 extra guilds in our art are expansion content |
| Cards per age | I=27, II=23, III=28 |
| Red card ages and shields | Age I grants 1, II grants 2, III grants 3 — consistent, and matches the rulebook column layout |
| Wonder sides | 14, with Giza B = 4 stages and Rhodes B = 2 — matches `docs/04` read independently from the PDF |
| Board resources | Alexandria glass · Babylon clay · Ephesus papyrus · Giza stone · Halicarnassus textile · Olympia wood · Rhodes ore |

The wonder stage counts and board resources agreeing with a transcription made
separately from the rulebook PDF is the strongest signal that this dataset is
sound.

## Schema — `allcards.js`

```js
{
  code:    "ba01rm03",          // ba = base, 01 = age, rm = type, 03 = index
  value:   "Excavation",        // card name
  type:    "Raw Materials",
  color:   "brown",
  age:     "I",                 // I | II | III
  players: ["4+"],              // copy-count thresholds
  game:    "Base Game",
  cost:    ["1coin"],
  effect:  "Produces 1 stone or 1 brick.",
  chain:   "Caravansary",       // this card UNLOCKS that one  (optional)
  upgraded: "Marketplace"       // this card is unlocked BY that one (optional)
}
```

## Field mapping to our data model

| Dataset | Ours | Note |
|---|---|---|
| `value` | `title`, and `id` as snake_case | |
| `age` `"I"/"II"/"III"` | `age: int` 1/2/3 | |
| `color` | `Enums.CardColor` | direct |
| `cost:["free"]` | empty `CostData` | |
| `cost:["3coin"]` | `CostData.coins = 3` | |
| `cost:["stone","stone"]` | `ResourceAmount(STONE, 2)` | **repeated token = multiple** |
| `players:["3+","5+"]` | `copies_at_player_counts = [3, 5]` | exactly the threshold model in `docs/05` |
| `upgraded` | `chain_from` | |
| `chain` | `chains_to` | |
| `effect` | `Array[CardEffect]` | **prose — must be parsed** |

### Gotchas

> ### ⚠ The source is not always right
>
> **The dataset has at least one wrong value, and regenerating blindly would
> reintroduce it.** Its Craftsmens Guild reads *"Grants 1 VP per grey card of
> neighboring cities"*. The PDF's own guild appendix — which spells the
> effects out in text, even though the card faces print them as icons — says
> *"2 Craftmans Guild: 2 victory points for each"*. The real card is **2 VP**.
> It is the only guild with an asymmetric value, because grey cards are
> scarce. See backlog O9.
>
> Two consequences:
>
> - **Corrections belong in `Tools/build_card_resources.gd`, never in the
>   generated `.tres`.** A hand-edit to a `.tres` is erased by the next
>   regeneration, and nothing warns you.
> - Where the generator deliberately disagrees with the source, it must say
>   so in a comment naming the PDF as the reason, so the divergence reads as
>   a decision rather than a bug.
>
> The rest of the guild values were checked against that same appendix and
> all ten of the others match. Nothing else in the dataset has been audited
> line by line — costs, chains and player counts were cross-checked
> structurally (see *Verification performed*), not value by value against
> the PDF, because the PDF prints those as icons.

**`brick` means Clay.** The dataset calls the red-brown raw material `brick`;
the rulebook calls it Clay. Map `brick → ResourceType.CLAY` and keep the
rulebook's name in all user-facing text.

**The effect sentences are rewritten for display, after parsing.** Until
session V2 no player read `CardEffect.description`, and as supplied it said
"brick", "gray" and "cog", and got several rules wrong in words while the
parsed effects were right — Babylon B's *"Play must play the last card of
each age"*, the Arena's *"per built Wonders"*. `DISPLAY_TEXT` in the
generator maps each source sentence to one worded from the PDF's card
descriptions (pp. 11–12). It runs **after** the effects are built, so unlike
`SOURCE_EFFECT_CORRECTIONS`, which rewrites a sentence *before* it is parsed,
it cannot change what a card does. Two guards fail the run: a key that
matched no sentence, and a description still holding a source word the
player must not read (`DISPLAY_BANNED_WORDS`). Introduced 2026-09-23; the
regenerated `Data/` differed from the previous one in `description =` lines
only.

**Forum's `upgraded` is `"Trading Post"`** — a generic placeholder, because Forum
chains from *either* East or West Trading Post. `chain_from` is a single value,
so Forum needs special handling: either widen `chain_from` to an array, or
hard-code the pair. Widening is cleaner and costs nothing.

**`effect` is prose, not structured.** Strings like `"Grants 2 military shields."`
and `"Produces 1 stone or 1 brick."` have to be parsed into the typed effect
objects from `docs/05`. The phrasing is highly regular within a colour, so a
per-colour parser plus a hand-written table for the 10 guilds is the practical
route. Every parse result needs eyeballing — a silently mis-parsed guild is
exactly the bug class that shows up only in final scoring.

## Schema — `allwonders.js`

```js
{
  "code": 90011503,
  "name": "Alexandria",
  "fullname": "The Lighthouse of Alexandria",
  "expansion": "Base",
  "side": "A",                  // A | B
  "resource": "glass",          // board's starting resource
  "stages": 3,                  // 2, 3 or 4
  "price1": ["stone","stone"],  "stage1": "Grants 3 VP.",
  "price2": ["ore","ore"],      "stage2": "The player gains a resource ...",
  "price3": ["glass","glass"],  "stage3": "Grants 7 VP.",
  "price4": null,               "stage4": null
}
```

Maps onto `WonderData` directly: `resource → starting_resource`,
`priceN/stageN → stages[N-1]`, `stages` → array length. Same prose-effect
problem as cards, but only 14 sides — hand-writing those effects is reasonable
and safer than parsing.

## Name differences from our art filenames

Ten filenames differ from the dataset's names. None are missing art; they are
spelling or disambiguation differences only.

| Our filename | Dataset `value` | Note |
|---|---|---|
| `Age_I/THEATRE` | Theater | US/UK spelling |
| `Age_II/CARAVANSERY` | Caravansary | spelling |
| `Age_III/FORTIFICATION` | Fortifications | plural |
| `Age_III/TOWN_HALL` | TownHall | spacing |
| `Age_I/LOOM` | Loom (Age I) | dataset disambiguates by age |
| `Age_II/LOOM` | Loom (Age II) | same card name, different card |
| `Age_I/GLASSWORKS` | Glassworks (Age I) | " |
| `Age_II/GLASSWORKS` | Glassworks (Age II) | " |
| `Age_I/PRESS` | Press (Age I) | " |
| `Age_II/PRESS` | Press (Age II) | " |

Our ids resolve this with an age suffix: `loom_1`, `loom_2`. See `docs/05`.
