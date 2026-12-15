# Leaders expansion plan

**Status: planned 2026-10-28. LD1–LD3 done 2026-10-31 (rules in docs/04; leader data in Data/Leaders/; faces in Assets/Cards/Leaders/). LD4 (LD4a–d, a whole Leaders game plays headless) and LD5 (LD5a–e, every Standard leader's effect and both new wonders) are done. LD6 (the AI chooses its leaders, measured) is done. LD7 runs as LD7a–c; LD7a (`Match` plays Leaders) and LD7b (saves) are done. LD7 (saves and online) is done. LD8 (the screens) runs as LD8a–c; LD8a–c are done: the leader questions on the game screen, leaders on the table and the score, the rules book's Leaders page, and online (version 3.0.0). Next is the owner's screenshots, then LD10.** Leaders joins the game at the
owner's request (2026-10-28). Until then CLAUDE.md §1 had every expansion out
of scope. Cities, Armada, Babel and Edifice stay out.
This file follows the rules of 10–17. Sessions are ticked off here, and when
code departs from a contract below, the contract changes in the same commit.

**The rulebook is in** (2026-10-28):
`Game Design Document/7 Wonders - Leaders 2nd Edition.pdf`, 4 pages. *What
Leaders adds* below is read from it. The PDF wins wherever this file
disagrees with it (CLAUDE.md §8).

**The effects sheet is in** (2026-10-31), as a machine translation:
`7le-ru02-effects-description.ru.en.pdf` (Russian to English, by
onlinedoctranslator). It has a text layer, so `pdftotext -enc UTF-8` reads it.
It describes each **effect symbol**, not each leader by name. Which leader
carries which symbol (and its cost) is read from the card faces, in LD1.
Where the English wording is unclear, the Russian original decides.

**Reading the PDF.** It was made with Microsoft Print to PDF, so it has no
text: `pdftotext` returns nothing. Pages 1–3 are drawn as shapes and page 4 is
one picture. Read it by opening it in the built-in browser and taking
screenshots.

---

## What we already have (checked 2026-10-28)

The owner's Tabletop Simulator mod (`Game Design Document/Tabletop Simulator
Files/`, Workshop 2620130114, the same mod E6 cut the base cards from)
carries Leaders:

| | In the mod | Cached on disk? |
|---|---|---|
| **Leaders Cards** | 34 cards, one sheet (`CustomDeck` 28): Ramses, Maecenas, Bilkis, Nero, Xenophon, Vitruvius, Archimedes, Leonidas, Hammurabi, Imhotep, Amytis, Phidias, Hypatia, Pericles, Varro, Praxiteles, Nebuchadnezzar, Hiram, Justinian, Plato, Alexander, Aristotle, Midas, Solomon, Croesus, Sappho, Zenobia, Nefertiti, Cleopatra, Hannibal, Caesar, Euclid, Pythagoras, Ptolemy | **Yes.** Face sheet 3986×4352, 10×7 grid, so each face is about 399×622. That is the 20:31 shape `CardView.ASPECT` already uses, so it scales down to 300×465 with no crop. The back is cached too |
| **Leaders Cards - Expert** | 15 more on the same sheet: Nitocris, Telesilla, Berenice, Hatshepsut, Tomyris, Aganice, Enheduanna, Cynisca, Agrippina, Gorgo, Makeda, Phryne, Eurypyle, Cornelia, Theano | Yes (same sheet) |
| **Leaders Cards - Cities** | 6 more: Arsinoe, Octavia, Caligula, Diocletian, Aspasia, Darius. Several refer to Cities rules | Yes (same sheet) |
| **Roma wonder board** ("Colosseum Of Roma") | Both sides, as a tile | Not in the mod's cache, but **the owner added both sides to `Assets/Wonders/`** (2026-10-31), at 687×334. **Scaled up to 1000 wide**, the width of every other board (see *To decide with the owner*) |
| **Abu Simbel wonder board** ("The Great Temple of Ramesses II in Abu Simbel") | Both sides, as a tile. The rulebook lists it as part of Leaders | **The owner added both sides to `Assets/Wonders/`**, 1000×491 |
| **Card texts** | Each leader carries a one-line description, e.g. Ramses: "you may construct all Purple cards for free" | In the mod's JSON |
| **Rulebooks** | 11 PDFs linked in the mod | **No.** None is cached, and which expansion each one is cannot be told from the JSON |

**So the rulebook, the effects sheet and all the art are here.** Nothing more
is needed from the owner before LD1.

The mod's descriptions are a second source to diff against, not the
authority. They were written by whoever made the mod.

---

## What Leaders adds (from the 2nd edition rulebook)

**Contents.**
- 2 wonder boards, **Roma and Abu Simbel**, used only with this expansion.
- 55 leaders in 3 decks: **Standard (34), Expert (15), Cities (6 bonus)**.
  The Cities leaders are only for games with both Leaders and Cities.
- 18 coins worth 6.
- A score pad.
- 3 *Description of New Effects* sheets.

No guild is listed: the 1st edition's Courtesans' Guild is gone.

**Leader cards.** Each is a unique leader, with its own back, unlike the age
cards. **A leader's cost is always paid in coins.** Some leaders' cost depends
on the age: **1 coin in Age I, 2 in Age II, 3 in Age III**.

**Setup.** As the base game, except each player starts with **6 coins**
(not 3).

**Gameplay.** As the base game, with two new phases.

**A. Selection phase, once, before Age I.**
1. Deal **4 leaders** to each player, at random and in secret. The rest go
   back in the box.
2. Everyone at once chooses 1 leader in secret and puts it face down in front
   of them.
3. Everyone passes the rest of their hand **to the neighbour on their right**.
4. Repeat until each player receives and keeps a single last card. Everyone
   now holds **4 leaders**.

The rulebook suggests Standard leaders only for the first few games, then
shuffling the Expert ones in.

**B. Recruitment phase, at the start of each age.** Everyone at once chooses
1 of their leaders, face down, then plays it one of three ways:
- **Recruit it**: pay its cost in coins to the reserve and place it face up
  beside your wonder board. Its effect applies from then on.
- **Build a wonder stage** with it, by the normal rules.
- **Sell it** for **3 coins**, by the normal rules.

Leaders not chosen stay face down for the next recruitment.

**In Age III each player has 2 leaders left.** They choose 1 to play
normally, and the other goes back in the box. **Except Roma's Night side**:
its owner keeps every leader in front of them, the unchosen one included.

**End of the game.** Score by the base rules, plus **a new line for the
points your leaders give**.

**Science.** With leaders you can hold more identical science symbols than in
the base game. Each kind still scores its count squared, up to 9 (81 points).
`ScienceScorer` already squares any count. LD5 adds a test above the base
game's highest count.

---

## The leaders (LD1, read 2026-10-31)

**How this was read:**
- Every face was cut from the mod's sheet (`CustomDeck` 28, 10×7, slot =
  `CardID % 100`) and read at full size: name, cost (top left) and effect
  symbol.
- The name printed on each face matches the mod's name for that slot, all 55.
- Each effect symbol was then matched to the effects sheet. Each leader with
  no entry there uses a base-game symbol.
- The mod's description was diffed against the face.
- Deck counts match the rulebook: **34 Standard, 15 Expert, 6 Cities**.

**Cost "A"** means the cost depends on the age: 1 coin in Age I, 2 in Age II,
3 in Age III. Only Expert and Cities leaders have it. Every Standard leader
has a printed number. A small crown in the art's corner marks the Expert
leaders, and a dagger marks the Cities ones.

**Kinds** (what Core must express, LD5):
- **now**: an effect the base game already has (VP, coins, shields, a science
  symbol, Halicarnassus' dig).
- **end**: scored at game end.
- **standing**: a rule change from recruitment on.
- **trigger**: something happens each time an event occurs.
- **once**: happens once, when recruited.

### Standard (34)

| Slot | Leader | Cost | Effect | Kind |
|---|---|---|---|---|
| 0 | Ptolemy | 5 | Science symbol: tablet | now |
| 1 | Bilkis | 4 | Once per turn, buy any one resource from the bank for 1 coin | standing |
| 2 | Nebuchadnezzar | 4 | 1 VP per blue card in your city | end |
| 4 | Hannibal | 2 | 1 shield | now |
| 5 | Justinian | 3 | 3 VP per set of blue + red + green Age cards | end |
| 10 | Cleopatra | 4 | 5 VP | now |
| 11 | Aristotle | 3 | 3 VP more per set of 3 different science symbols | end |
| 14 | Imhotep | 3 | Pay 1 fewer resource (your choice) for each wonder stage | standing |
| 15 | Ramses | 5 | Build every purple card for free | standing |
| 16 | Plato | 4 | 7 VP per set of all 7 colours of Age card (brown, grey, blue, yellow, red, green, purple) | end |
| 17 | Phidias | 3 | 1 VP per brown card | end |
| 18 | Pythagoras | 5 | Science symbol: gear | now |
| 21 | Varro | 3 | 1 VP per yellow card | end |
| 23 | Midas | 3 | 1 VP per 3 coins in your treasury | end |
| 28 | Hammurabi | 2 | Pay 1 fewer resource (your choice) for blue cards | standing |
| 32 | Amytis | 4 | 2 VP per wonder stage built | end |
| 34 | Solomon | 3 | At the end of the turn it is recruited, take the discard pile, choose one card, build it free (Halicarnassus' dig) | now |
| 35 | Vitruvius | 1 | 2 coins each time you build a card free through a chain | trigger |
| 37 | Euclid | 5 | Science symbol: compass | now |
| 38 | Hypatia | 4 | 1 VP per green card | end |
| 39 | Xenophon | 2 | 2 coins each time you build a yellow card | trigger |
| 41 | Alexander | 3 | 1 VP more per military victory token | end |
| 43 | Nero | 1 | 2 coins each time you take a military victory token | trigger |
| 44 | Nefertiti | 3 | 4 VP | now |
| 45 | Leonidas | 2 | Pay 1 fewer resource (your choice) for red cards | standing |
| 46 | Maecenas | 1 | Recruit every later leader free | standing |
| 47 | Praxiteles | 3 | 2 VP per grey card | end |
| 48 | Caesar | 5 | 2 shields | now |
| 49 | Croesus | 1 | 6 coins | now |
| 50 | Sappho | 1 | 2 VP | now |
| 51 | Zenobia | 2 | 3 VP | now |
| 52 | Pericles | 6 | 2 VP per red card | end |
| 53 | Archimedes | 4 | Pay 1 fewer resource (your choice) for green cards | standing |
| 54 | Hiram | 3 | 2 VP per purple card | end |

### Expert (15): LD9, only if the owner wants them

| Slot | Leader | Cost | Effect | Kind |
|---|---|---|---|---|
| 3 | Aganice | A | At game end, change 1 science symbol (in your city or on a leader) to any other | end |
| 6 | Agrippina | 1 | 7 VP if she is your only face-up leader | end |
| 8 | Theano | A | 5 VP if you have more green cards than each neighbour, counted separately | end |
| 9 | Nitocris | A | Take a military victory token of the current age | once |
| 19 | Enheduanna | 4 | 1 more science symbol, of the kind you have most of (your choice on a tie) | end |
| 20 | Gorgo | 5 | For each pair of identical victory tokens, VP equal to the token's value (1, 3 or 5) | end |
| 22 | Makeda | A | 5 VP if you have more coins than each neighbour, counted separately | end |
| 25 | Cornelia | A | 5 VP if more yellow cards than each neighbour | end |
| 26 | Hatshepsut | 2 | Once per turn and per neighbour, 1 coin from the bank after buying a resource from them | trigger |
| 27 | Berenice | 2 | Once per turn, when you take coins from the bank, take 1 more | trigger |
| 29 | Phryne | A | 5 VP if more blue cards than each neighbour | end |
| 31 | Eurypyle | A | 5 VP if more red cards than each neighbour | end |
| 36 | Tomyris | 4 | Each defeat token you take in a conflict goes to the neighbour who beat you | standing |
| 40 | Telesilla | 3 | Discard all your defeat tokens; every other player discards 1 victory token of their choice | once |
| 42 | Cynisca | A | 6 VP if you have no defeat tokens | end |

### Cities (6): out of scope

Arsinoe (slot 7, A), Octavia (12, 1), Darius (13, 4), Diocletian (24, 2),
Aspasia (30, 3), Caligula (33, 3). They need the Cities expansion's black cards
and diplomacy tokens. Recorded only so the deck counts can be checked.

### The diff

- **Faces against the effects sheet: no mismatch.** Every effect symbol on a
  Standard or Expert face is on the sheet, with the same numbers. The per-colour
  VPs are brown 1, grey 2, blue 1, yellow 1, red 2, green 1, purple 2. The two
  sets are 3 and 7. **11 Standard leaders carry a base-game symbol instead**,
  so the sheet does not list them: Ptolemy, Pythagoras, Euclid, Hannibal,
  Caesar, Cleopatra, Nefertiti, Sappho, Zenobia, Croesus and Solomon.
- **Faces against the mod's descriptions: one mismatch.** Aspasia's face shows
  **2 VP** besides the diplomacy token; the mod leaves the 2 VP out. Aspasia
  is a Cities leader, so it changes nothing here.
- **The mod's descriptions are written per leader**, so they are the readable
  text. Where one differs in wording from the effects sheet, the face and the
  sheet win.

### What Core cannot do yet (for LD4 and LD5)

- **Leaders as a card type**: white, never in an age deck, cost in coins only,
  and a cost that can depend on the age.
- **The selection draft and the recruitment turn**, including Age III's "play
  1 of 2" and Roma Night's exception.
- **Standing rules**:
  - one fewer resource for a colour, or for wonder stages;
  - free purple cards;
  - free leaders;
  - buying a resource from the bank;
  - Roma's discounts, for yourself and for your neighbours.
- **Triggers**: coins on a yellow build, on a chain build, and on a victory
  token.
- **End-game scoring**: per wonder stage, per victory token, extra per
  science set, per 3 coins, and sets of colours. Plus the leaders line on the
  score.
- **Wonder effects**:
  - Roma Night's draw of 4 leaders, and its extra recruit;
  - Abu Simbel's bury, and its points.
- **Already in Core**: VP, coins, shields, science symbols and the dig. A
  leader carrying one of these needs only data.

---

## The two new wonders (read 2026-10-31)

Sources:
- the stage costs and rewards are read from the board art in
  `Assets/Wonders/`, enlarged;
- the effects are from the effects sheet's *Wonders* section and from the
  owner's notes (2026-10-31).

**Roma produces no resource on either side.** Both sides of Abu Simbel
produce Papyrus.

| Side | Starts with | Stage 1 | Stage 2 | Stage 3 |
|---|---|---|---|---|
| **Roma Day** | No resource. **You recruit every leader for free** | Wood, Ore, Clay: **4 VP** | Stone ×2, Clay, Cloth: **6 VP** | — |
| **Roma Night** | No resource. **Your leaders cost you 2 coins less; your neighbours' cost them 1 less** | Wood, Clay: **take 5 coins, draw 4 leaders** from the box into your leader hand | Stone, Clay, Glass: **recruit an extra leader** (paying its cost) **and 3 VP** | Stone ×2, Papyrus: **recruit an extra leader and 3 VP** |
| **Abu Simbel Day** | Papyrus | Stone, Clay: **3 VP** | Wood, Ore: **5 VP** | Stone ×2, Glass, Cloth: **bury a leader** |
| **Abu Simbel Night** | Papyrus | Clay ×2, Cloth: **bury a leader** | Wood ×2, Glass: **bury a leader** | — |

**Burying a leader** (both sides of Abu Simbel): choose one of your recruited
leaders and turn it face down on the board's space. Its effect stops for good.
At game end it scores **twice its cost**. A leader whose cost depends on the
age (1/2/3 coins) scores **6**.

**Roma Night's extra leaders.** In Age III its owner keeps every leader,
including the one not chosen (rulebook, *Recruitment in Age III*).

**Answered by the owner, 2026-10-31.** LD1 moves these into `docs/04` and its
Claude Doc mirror, with the rest of the transcription.
1. **Roma Night stages 2 and 3 give both**: an extra leader (paying its
   cost) **and 3 VP**.
2. **A bury stage needs a recruited leader to bury.** Abu Simbel exists only
   with Leaders, and its bury stages work only by burying. So Core must refuse
   a bury stage while the seat has no recruited leader, and the AI and the
   screens must not offer it.
3. **A leader's cost never goes below 0.** A discount larger than the cost
   makes it free; it never pays you.
4. **Burying scores twice the printed cost**, not what was paid after Roma's
   discounts. A leader whose cost depends on the age scores 6.

---

## To decide with the owner

| | Question | Proposal |
|---|---|---|
| **Which leaders** | The 34 base leaders only, or the 15 Expert ones too? | **The 34 first.** Expert can come later as data plus a few effects, once the engine knows leaders. The 6 Cities leaders stay out: they need Cities |
| **Roma and Abu Simbel** | In the game? | **Yes, both sides of each**, as with every other wonder (the 2026-09-21 decision) |
| **Effects sheets** | Added 2026-10-31: the Russian original (`7le-ru02-effects-description.pdf`) and its machine translation (`.ru.en.pdf`) | **Settled.** The Russian original decides when the translation is unclear |
| **Roma art** | 687×334, where the other boards are 1000 wide | **Settled 2026-10-31, at the owner's request:** both sides were scaled up to 1000×486 and 1000×488 (Lanczos, lossy WebP at 0.95), so Roma is drawn the same size as every other board. Scaling adds no detail, so Roma looks a little softer. The 687-wide originals are kept in `Logs/roma_original/` (git-ignored). A sharper source can still replace them |
| **How it is chosen** | An option on the new-game screen and when making an online table, off by default? | Yes. A save and a table record it |
| **The AI** | Must it play leaders well, or only legally at first? | **Well enough to pass the Milestone 4 bars with Leaders on**, measured the same way, head to head as well as against random |
| **Rule questions** | Any the 2nd edition rulebook leaves open | Asked in LD1 and recorded in `docs/04`, as in E1 |

---

## Sessions

Lettered **LD1–LD10**. One class per session, as ever. LD5 is the biggest and
may need splitting by effect kind once LD1 has counted the effects.

| # | Session | Does | Done when |
|---|---|---|---|
| LD1 ✅ | Source and diff | Rulebook read by screenshot (no text layer). Every leader and the Roma board are transcribed into this file, and diffed against the mod's descriptions and names. Leaders rules go into `docs/04` and its Claude Doc mirror. The rule questions are put to the owner. Effects Core cannot express yet are listed | Every leader the owner keeps is transcribed and matches the rulebook's list; the rules section of this file is replaced by verified rules; the owner has answered or parked each question |
| LD2 ✅ | Data shapes | `LeaderData` (or `CardData` with a leader colour, whichever `docs/05` fits better), the new effect kinds as data, Roma and Abu Simbel, A and B, as `WonderData`; one `.tres` per leader in `Data/Leaders/`, generated, never hand-typed | `data_integrity_test` checks every leader against LD1's transcription field for field, from the rulebook's numbers |
| LD3 ✅ | Art | Leader faces cut from sheet 28 into `Assets/Cards/Leaders/` at 300×465 (each leader's slot is in `Data/source/leaders.json`). Roma and Abu Simbel are already in `Assets/Wonders/`. Tile cuts for leaders moved to LD8 | Every leader has its own face of the right size and no two share one; `leader_data_test` fails on a leader without art |
| LD4 ✅ | The game's shape | Core learns a game with Leaders: the leaders option on `GameState`, starting coins, the leader draft before Age I, the recruit turn at each age's start (recruit, sell, or build a stage), leaders' coin cost. `TurnResolver` and the turn calendar learn the new turns. A game without Leaders plays exactly as now | Whole games play headless with Leaders on, at 3–7 players, with every leader recruited as a no-effect card; every Leaders-off test is unchanged |
| LD5 ✅ | Leader effects | Each effect kind, with a test for each leader: scoring at game end (`Scorer` gains its column), discounts and free builds (`CostResolver`), coins on events, shields and science, and rule changes. Roma's and Abu Simbel's stages | Every leader's effect tested, plus the interactions LD1 flags (for example, a free build against a chain); mutation run per CLAUDE.md §7.1 |
| LD6 ✅ | The AI | `PositionValue` values a leader in hand and in play; the AI drafts and recruits. Weights tuned the Milestone 4 way, by margin in points, not win rate | Hard passes the Milestone 4 bars with Leaders on, and beats the Leaders-off AI playing a Leaders game, head to head |
| LD7 ✅ | Saves and online | `SavedGame.FORMAT` 4 (the option, the draft and recruit decisions; format 3 still loads). `SeatView` hides every other seat's leader hand. `Protocol.VERSION` up one; the table records the option; the timeout rule for a draft or recruit turn | Leaders games rebuilt exactly from their saves; no message to a seat holds another seat's leaders (searched for in the JSON, as ON2) |
| LD8 ✅ | The screens (LD8a–c) | Tiles for recruited leaders, if they show as tiles (moved from LD3); the leader draft screen; the recruit turn (three choices, as a pick); recruited leaders shown on the board and in the seat view; the leaders option on the new-game and online-table screens; Leaders in the rules book; the leaders column on the score screen. Animation and sound reuse PL4 and PL5 | A whole game with Leaders from the menu to the score screen at desktop and tablet size; screenshots of each new screen to the owner |
| LD9 | Expert leaders | Only if the owner wants them: the 15 Expert leaders as data and art, plus any effects LD5 did not cover | As LD2, LD3 and LD5 for them |
| LD10 | The owner's check | A whole game alone and one online, with Leaders on | The owner's say-so |

### LD2 — built (2026-10-31)

The contract is in docs/05 (*Leader*) and docs/09 (`LeaderData`, the new
effects). In short:

- **`LeaderData` is its own class**, not a `CardData` with a new colour. A
  leader has no age, colour, chains or player counts, and ruling L1 says it is
  not a coloured card. Keeping it apart means no loop over card colours can
  count one by mistake. It lives in `Data/Leaders/`, which `DeckBuilder`
  never reads.
- **Only the 34 Standard leaders** are data. Expert waits for LD9.
- **Twelve new effect classes**, data only: no Core code reads them until LD4
  and LD5. Nineteen of the 34 leaders need only effects the base game already
  has.
- **`WonderData` gains `produces_resource`** (false for Roma) and
  **`board_effects`** (Roma's leader costs). Core reads neither yet. Roma and
  Abu Simbel sit in `Data/Wonders/` but not in `Match.WONDER_IDS`, so no base
  game draws them.
- **A second generator**, `Tools/build_leader_resources.gd`, reads explicit
  effect records from `Data/source/leaders.json`. The base generator (650
  lines) parses sentences; leader records cannot be mis-parsed.
- **`leader_data_test`** pins every leader's cost and rendered effects, and
  every Roma and Abu Simbel stage, typed from this file's tables. The 34 costs
  sum to 107, a second check on the cost column.
- **7 mutations, 7 caught**: a leader's cost, coins and colour, Roma Night's neighbour discount and its no-resource flag, Abu Simbel's Papyrus, and `printed_cost` ignoring the age.
- `data_integrity_test` now expects 18 wonder sides in 9 cities.
  `wonder_detail_view_test` walks every wonder file, so it covers the new
  four too. **For LD8:** that view still says Roma "produces 1 Clay", and it
  shows no board effects.

### LD3 — built (2026-10-31)

- **34 faces** in `Assets/Cards/Leaders/`, named `UPPER_NAME.jpg`. Each is
  cut from its slot on sheet 28 the E6 way: 4 px trim, centred crop to
  300:465, Lanczos down from about 390 px wide. All 34 printed names were read
  off the cut faces and match their files. How is in the folder's
  `README.txt`.
- `leaders.json` names each face (`"art"`), and the generator loads it.
- **`leader_data_test` fails** on a leader without art, a face not 300×465, a
  face that is not that leader's own file, or two leaders sharing one.
  **2 mutations, 2 caught**: Caesar given Pericles' face, and Hiram an Age
  card's.
- **Tile cuts moved to LD8.** `Tools/build_tile_regions.gd` finds a card's
  icons inside its coloured band. A leader has no coloured band (its effect
  sits on a pale strip under the name), and whether a recruited leader shows
  as a tile at all is a screen decision. Measuring them now would be
  guessing.

### LD4 — the contract, split in four (planned 2026-10-31)

LD4 touches the state, a new draft, a new kind of turn and the game's
calendar. That is four classes' worth, so it runs as **LD4a–LD4d**, one class
each, in this order. Leader *effects* stay LD5: here a recruited leader does
nothing but sit in the city.

**Settled here, before code:**
- **A leader move is its own type, not a `Move`.** `Move.card` is a
  `CardData`, and every validator, resolver and AI weight reads it as an Age
  card. A `LeaderMove` (leader + action) keeps the base turn untouched, which
  is what "a game without Leaders plays exactly as now" needs.
- **The recruitment turn has its own resolver**, with the same two rules as
  `TurnResolver`: all or nothing, and every payer pays before any receiver
  receives (ruling L2 makes it a turn of its own). A wonder stage built with
  a leader goes through the same `CostResolver` as one built with a card,
  and its effects happen at once (ruling L3).
- **The options are off by default.** `GameState.create()` gains a
  `leaders_on` flag, default false, so every existing caller and test is
  unchanged.
- **Leaders are dealt from the Standard catalogue, sorted by id before the
  shuffle**, as `DeckBuilder` does: an unsorted catalogue makes a seed
  meaningless.

| # | Class | Does | Done when |
|---|---|---|---|
| LD4a ✅ | State | `PlayerState` gains `leader_hand` (face down), `leaders` (recruited). `GameState` gains `leaders_on`, the box of undealt leaders, and starts every seat at **6 coins** when on. `clone()` copies all of it. `LeaderDeal`: 4 leaders a seat from the sorted, shuffled Standard catalogue; the rest stay in the box | A clone shares no leader list with its source (one deliberate breakage per new field); a seed deals the same leaders every time; Leaders off, every existing test unchanged |
| LD4b ✅ | `LeaderDraft` | The selection phase: each round every seat keeps one leader of the hand in front of it and passes the rest **to the right**, until each holds 4. Picks are simultaneous and all-or-nothing | 4 rounds leave every seat 4 leaders and nothing in transit, the passing goes right at every table size, and an illegal pick rejects the round |
| LD4c ✅ | `LeaderMove`, `RecruitResolver` | A recruitment turn: each seat plays one leader from its hand, recruiting it (paying its printed cost for the age, in coins, never below 0), building its next wonder stage with it (paying the stage as usual), or selling it for 3 coins. In Age III the leader not played goes back in the box. New events: drafted, recruited | Coin timing holds (a sale's coins cannot pay a recruit the same turn); a recruit the seat cannot afford is refused; Age III ends with no leader in any hand |
| LD4d ✅ | The calendar | The test arena plays a whole Leaders game: deal, draft, then a recruitment turn before each age's first turn. A stand-in chooser (the first legal pick and move) plays the leaders: real AI is LD6, and `Match` learns Leaders in LD7 | Whole games play headless with Leaders on at 3–7 players, every leader a no-effect card; with Leaders off, the arena plays every seed exactly as before |

**LD4a — built (2026-10-31).**
- `PlayerState` has `draft_hand`, `leader_hand` and `leaders`.
- `GameState` has `leaders_on` and `leader_box`. `create(..., p_leaders_on)`
  starts every seat at `Enums.LEADERS_STARTING_COINS` (6).
- `LeaderDeal` deals 4 to each `draft_hand` from the sorted, shuffled Standard
  catalogue, and puts the rest in the box.
- `leader_state_test`: Leaders off by default; 6 coins when on; a clone
  aliasing no leader list; every leader dealt or boxed exactly once at 3–7
  players; a seed means one deal.
- **10 mutations, 10 caught.** One first survived: the Standard-only filter,
  since no Expert data exists. It became `standard_of()`, now tested on a
  stand-in Expert leader.
- 4979 checks.

**LD4b — built (2026-10-31).**
- `LeaderDraft.resolve_round(state, picks)`: each pick goes face down into
  `leader_hand`, then every `draft_hand` moves to `right_of(seat)`.
  `rounds_left()` counts 4, 3, 2, 1; `is_done()` follows.
- All or nothing, like a turn. Refused: a pick not in that seat's hand, a
  missing seat, a seat not at the table, a fifth round, or a game without
  Leaders. No events: the picks are secret.
- `leader_draft_test`: a whole draft at 3–7 players leaves 4 leaders a seat
  with nothing in transit, and the box untouched. After a round, each seat's
  leftovers sit with its right neighbour. Every refusal leaves the state
  untouched.
- **8 mutations, 8 caught**, after three test fixes:
  - A draft that never ends made the test hang instead of fail; its loop is
    now bounded.
  - The no-Leaders refusal only ever saw empty hands; it now sees hands that
    hold leaders.
  - The fifth-round refusal is now checked by its reason.
- 5018 checks.

**LD4c — built (2026-10-31).**
- **`LeaderMove`**: a leader plus RECRUIT, BUILD_WONDER_STAGE or SELL, with
  a coin cost (recruit) or a `CostPlan` (stage).
- **`RecruitResolver`**: `check()`, `legal_moves()`, `resolve()`, and
  `recruit_cost()` (printed for the age, never below 0; LD5 adds Roma and
  Maecenas there).
  - A stage is costed by the new `MoveValidator.check_stage()`, the same path
    a card takes.
  - It pays through `TurnResolver`'s `record_cost`, `settle`, `pay_income`
    and `offer_free_builds`, made public for this. They behave as before.
- **`GameEvent`** gains a `leader` field and LEADER_RECRUITED / SOLD /
  RETURNED. A stage built with a leader is a WONDER_STAGE_BUILT with no card.
  **For LD7 and LD8:** the screens and `SeatView` read that event's card and
  must allow for none.
- **A sold or spent leader leaves play**, not to the box: ruling L5, accepted by
  the owner 2026-10-31 (docs/04).
- **`recruit_test`**:
  - a recruit pays the printed cost;
  - a sale pays 3;
  - a stage built with a leader pays its 4 coins at once (Ephesos Night);
  - no stage on a finished wonder;
  - coin timing: a seat cannot recruit with coins arriving that turn, and a
    refused turn moves nothing;
  - Age III boxes the unplayed leader;
  - an "A" cost is the age;
  - every refusal is tested.
- **15 mutations, 15 caught.** 5052 checks.

**LD4d — built (2026-10-31). LD4 is complete.**
- **`AiArena.play(count, seed, levels, leaders_on = false)`** plays the
  calendar: deal and draft before Age I, then a recruitment turn before each
  age's first turn, with Halicarnassus' digs settled after it as after any
  turn.
  - Every seat, AI or not, plays its leaders at random from its own
    generator: the AI learns them in LD6.
  - Leaders off, the arena is unchanged. `match_test` and every strength test
    still hold `Match` and the AI to it.
- **`leaders_game_test`**:
  - two seeds at each of 3–7 players finish a whole game, with no leader left
    in any hand;
  - at most three recruited a seat;
  - the box ends with the undealt leaders plus each seat's unplayed Age III
    one (sold and spent leaders leave play, L5);
  - every game scores;
  - AI seats finish one too;
  - a seed plays one game, and not the game it plays without Leaders.
- **2 mutations, 2 caught** (the draft and the recruitment turn skipped).
  5107 checks.
- **Not yet, as planned:** leader effects (LD5); `Match`, saves and online
  (LD7); the AI choosing leaders (LD6).

### LD5 — the contract, split in four (planned 2026-10-31)

Grouped by where each effect lands in Core, one part each:

| # | Part | Leaders and boards | Done when |
|---|---|---|---|
| LD5a ✅ | Base effects count | `PlayerState.all_effects()` includes recruited leaders, so their science symbols and shields count (Ptolemy, Pythagoras, Euclid, Hannibal, Caesar). Croesus' coins arrive on recruiting. Solomon digs at the end of the recruitment turn, after any Halicarnassus dig (L4). `ScoreBreakdown.leaders`: the points leaders score — flat VP (Cleopatra, Nefertiti, Sappho, Zenobia), per card (the seven colour scorers, L1: never counting a leader) and per stage (Amytis) | Each named leader tested in a scored position; a game without Leaders scores exactly as before |
| LD5b ✅ | End-game scoring | Alexander (per victory token), Aristotle (per science set), Midas (per 3 coins), Justinian and Plato (colour sets) | Each tested, sets counted from Age cards only (L1) |
| LD5c ✅ | Costs and triggers | Archimedes, Leonidas, Hammurabi, Imhotep (one resource fewer), Ramses (free purple), Bilkis (a resource from the bank), Maecenas and Roma's costs (`recruit_cost`), and the coin triggers: Xenophon, Vitruvius, Nero | Each tested, with the LD1 interactions: a discount against a chain, Ramses against a chain, Maecenas against Roma, and a cost never below 0 |
| LD5d ✅ | Roma | Roma produces nothing (`produces_resource`); its board effects; Night's draw of 4, its extra recruits, and its keeping Age III's unchosen leader | Each stage tested; whole Leaders games with Roma in play |
| LD5e ✅ | Abu Simbel | The bury (refused with no leader to bury, a choice settled after the turn) and its points (twice the printed cost, 6 for an "A") | Each stage tested; whole Leaders games with both boards in play |

Leaders keep their own score line: `ScoreBreakdown.leaders`, the rulebook's
new row. The screens and `ViewCodec` learn it in LD7 and LD8. Until then a
Leaders game cannot reach them.

**LD5a — built (2026-10-31).**
- **`PlayerState.leader_effects()`**, which `all_effects()` and `shields()`
  now include. Science symbols and shields from leaders count like any
  card's.
- **`ScoreBreakdown.leaders`**, added to `total()`, from
  `Scorer._leader_points()`: flat VP, per card and per stage.
  `ScopeCounter` counts the city's Age cards only, so a leader is never a
  coloured card (L1).
- **`RecruitResolver`**:
  - a recruit pays its `CoinEffect` from the bank at once (Croesus);
  - a digging leader (Solomon) is offered the pile after any Halicarnassus
    dig (L4), using the now-public `TurnResolver.buildable_from()`.
- **`leader_effects_test`**:
  - Ptolemy, Pythagoras and Euclid make a set with a card's tablet;
  - Caesar and Hannibal win conflicts;
  - four flat-VP leaders on the leaders line;
  - Pericles counts red cards, never Caesar, never a neighbour's;
  - Amytis counts own stages;
  - Croesus' 6 coins;
  - Solomon: nothing on Age I's empty pile, and offered the pile after
    Halicarnassus.
- **Two LD4c checks** used Croesus as a plain 1-coin leader. He now pays out,
  so they use Nero.
- **9 mutations, 9 caught.** 5130 checks.

**LD5b — built (2026-10-31).**
- **On the leaders line**, in `Scorer._leader_points()`:
  - Alexander: per victory token, a defeat counts none;
  - Midas: per 3 coins, beside the usual treasury line;
  - Justinian and Plato: per complete set of colours, the scarcest colour
    deciding, Age cards only (L1).
- **Aristotle** makes a set worth 10, which can move the best use of a
  symbol of choice. `ScienceScorer.best_wildcards()` and `score_fixed()` take
  the set's value (default 7, so base scoring is unchanged). The science line
  keeps 7 a set and his 3 go on the leaders line.
  - The test position: 4 tablets, 1 compass, 1 choice. Alone the tablet is
    best (26). With Aristotle the gear is (25 + 3 = 28).
- **`leader_scoring_test`**: each leader; L1 (Caesar completes no set).
- **8 mutations, 8 caught.** One first survived: a set counted by its last
  colour, not its scarcest. The test now has a position where they differ.
- 5145 checks.

**LD5c — built (2026-10-31).**
- **`CostVariants`**, new, used by `MoveValidator` (which would otherwise have
  passed 300 lines):
  - A discount (Archimedes, Leonidas, Hammurabi, Imhotep) turns a cost into
    one variant per resource that could go.
  - Bilkis adds variants with one resource fewer and 1 coin more to the bank.
  - Each variant is costed the usual way, and `better()` keeps the payable
    and cheapest.
  - With no such leader the only variant is the cost itself: base games pay
    as before, and the whole suite agreed before any leader test was added.
  - PL2b's ways to pay cover every variant.
- **Ramses** frees purple cards after the duplicate and chain checks.
  `Move.by_chain` marks a chain's free build.
- **`recruit_cost()`** reads `LeaderCostEffect`s, from the seat's leaders and
  board and its neighbours': Maecenas and Roma Day free, Roma Night 2 own and
  1 for each neighbour, never below 0.
- **Coin triggers:**
  - Xenophon and Vitruvius in `TurnResolver.immediate_coins()`, so the AI
    sees them too;
  - Nero in `ConflictResolver.resolve_age()`, per victory token.
- **`leader_costs_test`**: each leader. The LD1 interactions:
  - a chain still frees a card, and says so;
  - Ramses is not a chain;
  - Bilkis only once a turn, and paid for;
  - Maecenas only for his own seat;
  - a cost never below 0.
- **16 mutations, 16 caught**, after two test fixes:
  - a test where the cheaper of two payable ways must win;
  - a Nero seat that loses.
- 5179 checks.

**LD5d — built (2026-10-31): Roma.** LD5d was split: Abu Simbel's burial
became **LD5e**. Like Roma Night's extra recruit, it is a choice made in the
middle of a turn, and the two did not fit one session.
- **No resource.** `ProductionPool.NO_RESOURCE` for a board that produces
  nothing; `PlayerState` passes it when `produces_resource` is false.
- **Roma Night keeps Age III's unplayed leader.** No existing effect said
  so, so a new `KeepLeadersEffect` sits on its board. The data and
  `leader_data_test` gained it.
- **`LeaderStages`**, called by every resolver that builds a stage:
  - stage 1 draws 4 leaders from the box at once, on the game's seed;
  - stages 2 and 3 owe an extra recruit, reported in
    `TurnResult.pending_recruits` and settled by
    `complete_extra_recruit()`, as a dig is.
- **Settled here, the owner may overrule:** the extra recruit may be
  declined, as the dig may. It is paid from the stage's turn budget, so
  coins arriving that turn cannot pay for it.
- **The arena** draws Roma's two sides in a Leaders game (Abu Simbel joins
  in LD5e) and settles the extra recruits at random.
  - `leaders_game_test` now allows for Roma Night's kept and drawn leaders.
  - It checks no leader is ever in two places, and that some game really
    builds a Roma Night stage.
- **`roma_test`**:
  - no resource, for itself or for sale;
  - stage 1's draw and 5 coins, built with a card and with a leader, on the
    seed;
  - stage 2's recruit at Roma Night's discount, plus its 3 VP;
  - a recruit refused from another's hand or beyond the budget;
  - declining;
  - no recruit owed with an empty hand;
  - Night keeps Age III's leader, Day does not.
- **12 mutations, 12 caught.** 5209 checks.

**LD5e — built (2026-10-31): Abu Simbel. LD5 is complete:** every Standard
leader's effect and both new wonders work in Core.
- **`PlayerState.buried`**: leaders face down under the board, never also in
  `leaders`, so their effects end. Cloned with the rest.
- **`MoveValidator.check_stage()`** refuses a bury stage while the seat has
  no recruited leader. The new `Move.Status.NO_LEADER_TO_BURY` has its words
  in `CardView.reason_text()`.
- **`LeaderStages`**:
  - reports a bury stage in `TurnResult.pending_burials`;
  - `complete_burial()` settles it, required, from the recruited leaders
    only.
- **`Scorer`** scores each buried leader on the wonders line: twice its
  printed cost, or 6 for an "A" leader (the board's own effect, ruling 4).
- **The arena** draws all four new sides in a Leaders game and buries at
  random.
  - `leaders_game_test` no longer trusts two seeds to cover the new boards.
  - It searches up to 40 seven-player games for a built Roma Night stage
    and a burial. It fails if either never happens.
- **`abu_simbel_test`**:
  - refused with no leader, or one only in hand;
  - legal with one recruited;
  - Day's points stages need none;
  - the burial is owed, required, and only of a recruited leader;
  - the buried leader's effect ends;
  - 2 × 6 on the wonders line for Pericles, 6 for an "A" leader.
- **9 mutations, 9 caught.** One first survived: the arena skipping burials owed
  on an Age turn. `leaders_game_test` now checks that every built bury stage
  has its leader under it. 5241 checks.
- **For LD7 and LD8:** `Match`, saves and the screens must settle
  `pending_recruits` and `pending_burials`, as they do digs.

### LD6 — the AI, in two parts (planned 2026-10-31)

| # | Part | Does | Done when |
|---|---|---|---|
| LD6a | `LeaderAi` | The four Leaders decisions (draft pick, recruitment move, Roma's extra recruit, Abu Simbel's burial), each made as `AiPlayer` makes a move: every option on a clone, valued by `PositionValue`, the best kept, slips by difficulty. One new term: a recruited leader worth a standing rule or a trigger rather than points, fading over the game (`AiWeights.standing_leader`) | Each decision tested in a position with one right answer; the state untouched; an Easy seat's slips replay from its seed |
| LD6b | Strength | The arena's AI seats use `LeaderAi`. Measured the Milestone 4 way, by margin in points as well as wins: Hard against random with Leaders on; and Hard choosing its leaders against Hard choosing them at random, head to head. `standing_leader` tuned on that, not guessed | The Milestone 4 bars hold with Leaders on, and choosing leaders beats random leaders head to head |

**LD6a — built (2026-10-31).**
- **`LeaderAi`** (`Scripts/Core/AI/`): `choose_draft_pick`,
  `choose_recruit`, `choose_extra_recruit` (null declines) and
  `choose_burial`.
  - The draft values a leader as if recruited now, paying its Age I cost.
  - The recruitment move plays each legal move on a clone: recruit and pay,
    build the stage and pay (through the now-public `AiPlayer.pay_for`), or
    sell.
- **`PositionValue`** gains the standing-leader term, at
  `standing_leader` 6.0 for now: a first guess, to be tuned by measurement in
  LD6b. Leaders that score points, symbols or shields need no term, since
  they reach `Scorer` already.
- **`leader_ai_test`**:
  - the term is worth most of 6 in Age I, nothing on the last turn, and
    goes through its weight;
  - 5 VP for 4 coins beats 2 VP for 1, and a discount beats 2 VP;
  - Cleopatra is recruited, not sold, and no leader is recruited unpaid;
  - an affordable extra recruit is taken, and declined with no budget;
  - Pericles with no red cards is buried rather than Cleopatra;
  - choosing changes nothing;
  - an Easy seat slips, and replays from its seed.
- **9 mutations, 9 caught**, after three test fixes: the draft and the
  recruit had positions where the dearer leader won regardless of cost, and
  nothing made declining the extra recruit the best choice. Nefertiti against
  Cleopatra, and a last-turn Archimedes, now decide on the price. 5259 checks.

**LD6b — built (2026-11-01). LD6 is complete.**
- **The arena's AI seats choose their leaders with `LeaderAi`**: the draft,
  the recruitment move, the extra recruit and the burial. A seat listed in
  `random_leader_seats` plays its cards as itself and its leaders at random:
  that is the head-to-head baseline.
- **Hard against random, Leaders on** (`leaders_strength_test`, the
  Milestone 4 seeds and bars):
  - 10 of 10 wins at every table size from 3 to 7;
  - margin +20.8 to +30.3 points on the best opponent, against a bar of 15
    (the base game's is +22.4).
- **Choosing leaders against choosing them at random, head to head** (every
  seat Hard, half of them choosing leaders at random):
  - over 300 games, +1.6 to +1.8 points a seat at every `standing_leader`
    from 0 to 6, about three standard errors, so real;
  - the weight barely moved it: 3.0 was the best (+1.8) but within noise of
    the rest, so it is set to 3.0;
  - at 0 the AI recruited no more often than random play (1.28 a seat
    against 1.32): it sold point leaders for coins;
  - at 3.0 it recruits 1.81 a seat. Its leaders score line can sit below
    random's even while its total is higher, since many of its recruits are
    discounts and coin leaders, whose worth never appears on that line.
- **The test's bar** is +0 over 100 games (it measures +1.5). It is a
  tripwire for a leader AI that has stopped helping, not a figure to chase.
- **3 mutations, 3 caught**, after one test fix. With the leader AI switched
  off, both groups chose at random, and the gap still came out above 0 on
  noise. The test now also requires the choosing seats to recruit at least
  0.3 leaders a seat more often (they do 1.81 against 1.29), which noise
  cannot fake. 5274 checks.
- **Two `leader_ai_test` checks were pinned to the first guess of 6.0** and
  now use a cheaper discount (Hammurabi), the point being unchanged.
- **Worth knowing:** leaders are a small share of a game's points. Choosing
  them well is worth about two points a seat, and the cards decide most
  games. A stronger leader AI would need look-ahead across the recruitment
  turns, which no part of the AI does yet.

### LD7 — saves and online, in three parts (planned 2026-11-01)

| # | Part | Does | Done when |
|---|---|---|---|
| LD7a | `Match` plays Leaders | `create_table(..., leaders_on)`. New phases: the draft, the recruitment turn, Roma's extra recruit and Abu Simbel's burial. AI seats choose with `LeaderAi`, sharing their seat's generator as the arena's do. The settling after a turn becomes one queue in the arena's order (digs, extra recruits, burials), each an AI's at once or a human's to wait for. `act_for()` covers the new decisions. The leader parts live in a helper, `MatchLeaders`, so `Match` (already over 300 lines) does not grow by them | With every human seat driven as the arena drives it, a Leaders `Match` is `AiArena.play(..., true)` move for move at every table size, including games where a human really drafts, recruits, takes Roma's extra recruit and buries; a game without Leaders is unchanged |
| LD7b | Saves | `SavedGame.FORMAT` 4: the Leaders flag and the four new decisions; format 3 still read | Leaders games rebuilt exactly from their saves, at every step |
| LD7c | Online | `SeatView` hides every other seat's draft and leader hands. `ViewCodec` carries leaders, buried leaders and the leaders line. `Protocol.VERSION` up one, with the new messages. A table records the option. The timer's rule for the new decisions: the leftmost leader kept, sold, or buried; an extra recruit declined | No message to a seat holds another seat's leader hand (searched for in the JSON); a whole Leaders game played by message alone |

**Settled here, the owner may overrule:** on a timeout the draft keeps the
leftmost leader, a recruitment turn sells the leftmost, Roma's extra recruit
is declined, and Abu Simbel buries the leftmost recruited leader. It is the
same rule as a card (the leftmost, sold), and the one choice that cannot be
declined takes the leftmost.

**LD7a — built (2026-11-01).** `Match` plays Leaders games; the contract is in
docs/15, *Match*.
- **The leader parts** are in `MatchLeaders`. The phases and the after-turn
  queue are in `Match`, which is now 804 lines: backlog L1 proposes the split.
- **`leaders_match_test`** holds a Leaders `Match` to the arena move for
  move:
  - one human at every table size;
  - every seat human;
  - searched games in which a human really takes an extra recruit and buries
    a leader;
  - every seat stood in for.
  - It also checks refusals, the timer's choices, and that the draft is
    recorded.
- **11 mutations: 10 caught, 1 equivalent.** Four first survived and were
  fixed:
  - nothing read the recorded draft;
  - no game empties a human's leader hand before a recruitment;
  - the timer's burial and the stand-in's extra recruit were never reached.

  The equivalent one queues an extra recruit's Solomon dig last instead of
  first. That changes the order only against another seat's burial, which
  touches a different seat and a different generator, so no game can tell
  them apart.
- 5309 checks.

**LD7b — built (2026-11-01).** Saves replay Leaders games. The contract is in
docs/15, *SavedGame* and *LeaderDecisions*.
- **`SavedGame.FORMAT` 4**: the Leaders flag. Format 3 is read as a game
  without Leaders.
- **The four leader decisions** are shaped and replayed by the new
  `LeaderDecisions`, so `SavedGame` stays under 300 lines.
- **`leaders_save_test`** rebuilds every position of searched Leaders games
  from their JSON. Each kind is saved and replayed, and bad leader decisions
  are refused.
- **9 mutations: 6 caught, 3 equivalent.** Each equivalent one removes a
  guard that a later check repeats, so the outcome cannot change; the guards
  stay because they give the clearer reason:
  - the flag's true-or-false check (a bad value fails at the typed
    assignment);
  - "not a Leaders game" (no leader phase happens without Leaders);
  - the burial's seat (`Match.complete_burial()` checks it).
- 5327 checks.

**LD7c is split** like the rest: **LD7c1** is what a seat sees and its text;
**LD7c2** is the messages, the protocol version and the table option.

**LD7c1 — built (2026-11-01).** The contract is in docs/15, *SeatView* and
*ViewCodec*.
- **`SeatView`** carries the seat's own leader fields.
- **`SeatSnapshot`** carries every board's recruited leaders and its buried
  count.
- **`events_for()`** hides a leader sold, returned or tucked under a board.
  Those events carry no card, so the card rule had passed them through: a
  leak found before any message was sent.
- **`LeaderCodec`** gives all of it a text form.
- **`leaders_view_test`**:
  - 49,758 searches of every seat's text over three 7-seat Leaders games,
    none found;
  - 288 face-down leader events hidden;
  - every leader field through text and back;
  - an unknown or path-like leader id refused.
- **8 mutations, 8 caught**, after one fix: a buried count is now checked on a
  position that has one.
- 5341 checks.

**LD7c2 — built (2026-11-01). LD7 is complete.** The contract is in docs/15,
*Protocol* and *Table*.
- **`Protocol.VERSION` 4** and the four leader picks (`LeaderProtocol`).
- **The table** has a Leaders option. Every draft round gets a fresh
  deadline, since the rounds share one age, turn and phase.
- **`leaders_lobby_test`**:
  - a whole Leaders game through the lobby, every message read as a device
    reads it and every pick chosen from its view;
  - the same game again with nobody picking, played to the end by the timer;
  - every leader pick checked as a message.
- **It found a real bug.** The lobby routed only move, seventh-card and dig
  messages to a table, and refused every leader pick as "not a table
  request".
- **8 mutations, 8 caught.** 5358 checks.
- **Not here:** `RemoteMatch`, the device's side of an online game, learns
  leaders with the screens in LD8. `GameVersion` is still 2.2.0; LD8 bumps
  it, because protocol 4 turns away every 2.x device.

### LD8 — the screens, in three parts (planned 2026-11-01)

Done by Claude alone, overnight, at the owner's word ("you have full auto
decision now"). Every choice below marked **Settled here** is the owner's to
overrule in the morning.

- **LD8a** — the questions. One `LeaderPromptView` asks all four: the draft,
  the recruit turn, Roma Night's extra recruit and Abu Simbel's burial. The
  game screen opens it whenever the human seat is waited on in a leader phase.
  The new-game screen's Leaders switch, remembered in `Settings`.
- **LD8b** — what is on the table. Recruited leaders on each board and in the
  seat view; the leaders column on the score screen; Roma's and Abu Simbel's
  words in the wonder view; a Leaders page in the rules book.
- **LD8c** — online. `RemoteMatch` learns the leader questions from its view
  and answers them with `LeaderProtocol`; the online table screen gets the
  Leaders option; `GameVersion` 3.0.0, since protocol 4 turns away 2.x.

**LD8a — built (2026-11-01).** The contract is in docs/15, *LeaderPromptView*.
- **One prompt, four modes**, built like the dig prompt: leaders as art in a
  row, a tap selects, the effect in words, buttons below.
  - **Settled here:** the recruit turn shows each action of the selected
    leader as its own button — *Recruit (n coins)*, *Wonder stage*, *Sell for
    3 coins* — and a refused one stays, disabled, with why, as in the hand.
  - **Settled here:** the draft and burial ask for a tap and then *Keep* or
    *Bury*, never a single tap, as the dig does: one mis-tap must not decide.
- **`leaders_screen_test`**:
  - the prompt in every mode, by its buttons;
  - a whole 4-seat Leaders game played by pressing the game screen's buttons,
    from the draft to the end;
  - two seeded games that seat the human at Roma Night and Abu Simbel Night
    and build every stage they can, so the extra recruit and the burial are
    asked and answered through the prompt;
  - the new-game switch. `settings_test` covers its default and round trip.
- **It found a real gap.** Roma's extra-recruit button stayed live for a
  leader the seat could not pay for: `Match` refused the press and the prompt
  just reopened. Now `Match.extra_recruit_options()` checks each hand leader
  as a recruit, and the button shows the cost or, refused, why.
- **19 mutations: 18 caught, 1 equivalent here.** One survivor showed the
  game test only ever declined Roma's extra recruit. The Roma game now sells
  on recruit turns to save coins, then recruits, and checks the leader it
  chose is in its city. The equivalent one drops "is the human waited on"
  from opening the prompt: playing alone, the AI answers at once, so the
  human always is. Online it is not, and LD8c's tests cover it. 5387 checks.

**LD8b — built (2026-11-01).** The contract is in docs/15, *Leaders on the table*.
- **A recruited leader is a tile** of its effect, cut from its own face as a
  card's is. One cut serves all 34: every leader prints its icons centred on
  the same strip.
  - **Settled here:** on the board the tiles sit in a row of their own under
    the name, hidden while the seat has none. Inside the heading, four
    leaders would crowd out the name on a neighbour's narrower board.
  - In the seat view they are art, with a line saying how many lie buried
    under Abu Simbel (never which: a buried leader is face down).
  - A tap on either opens the leader large: face, name, cost, words.
- **The score screen's Leaders column**, before the total, in a Leaders game.
- **Roma's words**: the wonder view no longer says Roma produces Clay, and
  says what each Roma board does.
- **`leaders_table_test`**, and the whole Leaders game in
  `leaders_screen_test` now checks the score's column and opens a leader
  from the finished table.
- **16 mutations, 16 caught.** 5426 checks.
- **Moved to LD8b2:** the rules book's Leaders page.

**LD8b2 — built (2026-11-01).** The rules book's third page, *Leaders*: the
expansion in five short sections (`RulesGuide.LEADERS_SECTIONS`, from
docs/04), then every Standard leader by name with its face, cost and words,
read from its data as the chains are. 7 mutations: 6 caught, 1 equivalent
(sorting by name: the leaders already load in id order, which is name
order). One survivor showed nothing checked that the page hides again; it
does now. 5435 checks.

**LD8c — built (2026-11-01). LD8 is complete** but for the owner's
screenshots. The contract is in docs/15, *RemoteMatch* and *OnlineScreen*.
- **`RemoteMatch` answers the leader questions** from its view and sends the
  four picks with `LeaderProtocol`. Until the server moves on, the seat is
  left out of `waiting_on()`, so the prompt does not ask the same question
  twice while its answer travels; a refusal asks it again.
- **The game screen reads only the `Match` surface**: the draft count from
  `draft_hand()`, the burial's choices from the seat's snapshot. It read
  `state()`, which online is null.
- **`SeatView.extra_recruit_options`**: Roma's extra recruit, priced by the
  server, so a device refuses a leader it cannot pay for, as alone.
- **The online screen's Leaders switch**, beside *Create a table*; the lobby
  says "With Leaders".
- **Version 3.0.0** (`GameVersion`, `CHANGELOG.md`): protocol 4 turns away
  every 2.x device. Not built yet: the owner builds with `tools/windows.sh`
  and `tools/android.sh`.
- **`leaders_online_test`**: the remote match asked and answered from its
  view, another seat's leaders unknown, a refused pick asked again; a whole
  3-seat Leaders game through the host's screen while a friend plays from
  their view; the online screen's switch. `leaders_view_test` now checks the
  extra-recruit options through text and back (seed 105, which reaches one).
- **14 mutations, 14 caught**, after the online test was strengthened: five survived at first (a refused pick never asked again, another seat's leader hand, a recruit sent while drafting, the extra options on a recruit turn, and the prompt opening while the host was not waited on -- the last the one LD8a left to this session). 5458 checks.
- **`RemoteMatch` is 477 lines**: backlog L2.

**Order.** LD1 first, because every other session needs its answers. LD2 and
LD3 can run in either order. LD4 before LD5. LD6 and LD7 need LD5. LD8 can start
on its layout during LD6, but it is finished last.

---

## Risks

- **The rules change the turn calendar again.** Babylon Night's seventh card
  showed the turn loop must not assume one card per player per turn. The draft
  and the recruit turns are more of the same: settle them in `TurnResolver`'s
  terms before writing screens.
- **Rule-changing leaders are where bugs hide.** A free build, a discount and a
  chain on the same card, or a leader that changes how neighbours trade: LD1
  should list these pairs, and LD5 test each.
- **The AI can look fine and be wrong.** Milestone 4's lesson: a weight too
  small to work still passed every unit test. Judge LD6 by margin in points,
  head to head.
- **Save and protocol versions.** A version-2.x client must be told to
  update, not fed Leaders messages it cannot read.
