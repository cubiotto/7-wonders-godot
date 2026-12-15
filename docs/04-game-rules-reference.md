# Base game rules — canonical reference (2nd edition)

> **This file is the 2nd edition (2020), and the 2nd edition is the target**
> (owner's decision, 2026-09-24), and since migration sessions E2–E4
> (2026-09-24) `Data/` and `Scripts/Core/` implement it. Where the two editions
> differ, this file says so; [12-edition-2-migration.md](12-edition-2-migration.md)
> lists every change and how it was built.

Transcribed from `Game Design Document/7-wonders-2e-rules.pdf` (8 pages, text
extracted with `pdftotext -layout`), its *Description of Effects* sheet
(`7-wonders-2e-effects-description.pdf`) and its *List of cards and chains*
(`7-wonders-2e-chain-list.pdf`). **The PDFs win any disagreement with this
file.** If they differ, this file is wrong — fix it. The 1st edition rulebook,
`7-wonders-rule.pdf`, is kept as history and is no longer an authority.

A human-readable mirror of this content lives in the shared Claude Doc used for
review. That mirror is not canonical. When this file changes, update it too.

> **On the card numbers.** The official sheets give every card's effect,
> player counts and chains, but **no card costs** — those were read from card
> scans. The full card and wonder transcription, with how each value was
> sourced and checked, is in [12-edition-2-migration.md](12-edition-2-migration.md).
> This file holds the prose rules.

**Naming.** The 2nd edition calls the grey textile **Cloth**, the wonder sides
**Day** and **Night** (the code keeps A and B: Day = A, Night = B), and spells
Caravansery, Theater. User-facing text should follow the new book.

---

## Set-up

- Each player takes one Wonder board, at random or by choice, and picks a side,
  **Day or Night**. Sides may be mixed; the book recommends Day for first games.
- **Each player begins with 3 coins** ("Take 3 Coins (worth 1)").
- Conflict tokens and the remaining coins form the reserve.

For each age deck, keep only the cards whose minimum player count is **less
than or equal to** the number of players ("In a 5-player game, keep all cards
with 3+, 4+, and 5+"). Age III additionally keeps **only some of the Purple
cards**, drawn at random and kept face down: **the player count plus two**
("In a 5-player game, you will randomly draw 7 Purple cards").

| Players | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|
| Guilds kept | 5 | 6 | 7 | 8 | 9 |

There are 10 guilds. Getting the count wrong is silent — the deck is simply
the wrong size — so the data test asserts the resulting total.

---

## Game shape

Three ages. Each age deals every player 7 cards and runs **6 turns**. On each
turn all players play one card **simultaneously**, then pass the rest.

| | Age I | Age II | Age III |
|---|---|---|---|
| Cards dealt per player | 7 | 7 | 7 |
| Turns | 6 | 6 | 6 |
| Hand passes | left | right | left |
| Physical cards in the box | 49 | 49 | 50 |
| Victory token value | +1 | +3 | +5 |

148 Age cards in all; 80 distinct. Age III holds the guilds and no brown or
grey cards.

**Sixth turn.** Each player receives a hand of 2, plays one, and discards the
other face down. "The discarded card does not give you any Coins."

---

## A turn

Three stages, in order: **choose** a card (face down), **play** it (everyone
at once), **pass** the rest. Playing is exactly one of:

1. **Construct the Building** — pay its cost, place it in your City.
2. **Construct a stage of your Wonder** — pay the cost printed on the **board**,
   not the card. The card goes under the board as a marker and "has no other
   use besides activating the effect of this stage".
3. **Sell the card** — discard it face down and take **3 coins**.

Constraints:

- **Never two identical Buildings**: "no two cards in your City can have the
  same name".
- Wonder stages are built **left to right**, each once.
- Constructing the Wonder is **optional**, and **not tied to ages** — stage 1
  may wait until Age III.

(The 1st edition book spelled out that a player who can afford nothing must
sell. The 2nd edition does not say it; it follows anyway, since selling is the
one action that is always legal.)

---

## Construction costs

| Cost type | Meaning |
|---|---|
| None | Cost zone empty — free |
| Coin | "Certain cards cost 1 Coin", paid to the **reserve** when built |
| Resource | Produced by your City, or bought from a neighbour |
| Chain | Owning the card with the same chain symbol makes this one free |

**Resources are never spent.** "Resources used for constructing are never lost
and can be used on every turn of the entire game." Each resource symbol can be
used once per turn. Building is a *check* against production, not a deduction.

**Chains start in Age II** and may skip an age: the book's own example is the
Theater in Age I making the Gardens free in Age III. A card with a chain can
still be built by paying its cost. Some cards open two chains (two symbols).
A chain ignores the cost, never the no-duplicates rule.

### Resources

- **Common (brown):** Clay, Stone, Ore, Wood
- **Rare (grey):** Glass, Cloth, Papyrus

"You produce one resource per resource symbol shown in your City: starting
resource on your Wonder board, Grey, Brown, and Yellow cards, and certain
Wonder stages." A card showing two resources with a slash produces **one** of
them, chosen each turn.

---

## Commerce

If your City lacks a resource needed "to construct a card **or Wonder stage**",
buy it from a **neighbour** — the players directly left and right. **2 coins**
per resource, paid **to that neighbour**. They keep the card and can still use
the resource.

Purchasable: the neighbour's **starting resource**, **brown** cards, **grey**
cards. **Not** purchasable: resources from their **yellow** cards or their
**Wonder stages**.

Binding clarifications from the book:

- "Each resource symbol can only be bought once per turn by the same player."
- "Resources must be used on the same turn as they were bought."
- A choice card (one of two) may be bought as either resource, "regardless of
  what your neighbor has chosen".
- "You cannot buy resources from a Building your neighbor constructed that
  same turn."
- "You can never prevent a player from buying your resources."
- "Both of your neighbors can buy the same resource from your City."
- Some yellow cards cut the price to 1 coin (Trading Posts for common
  resources from one side, Marketplace for rare ones from both).

### The coin-timing rule

"To buy resources, you must spend the required Coins at the beginning of your
turn. You cannot use Coins you receive from other players during the same
turn."

### Coins from yellow cards

Cards that pay per card of a colour count the right cities at the moment they
enter play, and for the Vineyard and Bazar "cards of this color that your
neighbors constructed that same turn are counted too".

---

## Military conflict

At the end of each age, after the sixth turn. Military strength is every
shield on your cards and your Wonder. Compare with **each neighbour
separately**:

- **Higher** → the Victory token of the current age (+1 / +3 / +5)
- **Lower** → a Defeat token, **−1** in every age
- **Equal** → nothing

Book example (end of Age II): your strength 4, left neighbour 5, right 2 → a
Defeat on the left and a +3 Victory on the right. The total may be negative.

---

## Scoring

At the end of Age III, after the last conflicts. The score pad's categories:

| # | Category | Rule |
|---|---|---|
| 1 | Wonder | VP on each constructed stage |
| 2 | Treasure | 1 VP per complete set of **3 coins** |
| 3 | Military | Sum of all tokens; may be negative |
| 4 | Blue | VP on the cards |
| 5 | Yellow | VP from the yellow cards' effects |
| 6 | Green | Science, below |
| 7 | Purple | VP from the guilds' effects |

**Tie-break:** "the player with the most Treasure wins. If there is still a
tie, all tied players share the victory."

### Science

Count the symbols on green cards and on Wonder stages. Two methods, **added
together**:

- **Identical symbols** score count squared: 1 / 4 / 9 / 16 / 25 / 36.
- **Each set of three different symbols** scores **7**.

Book example: 3 / 2 / 1 → `9 + 4 + 1 + 7 = 21`.

Four green cards carry each symbol. A "choice of 1 science symbol" (Babylon,
the Scientists Guild) is chosen at the end of the game; the engine brute-forces
the best choice.

---

## Card effects worth stating

From the *Description of Effects* sheet; values per card are in docs/12.

- **Yellow per-card cards** (Lighthouse, Haven, Chamber of Commerce, Ludus):
  coins now for each card of the colour **in your City**, and the same count
  again as VP at the end.
- **Arena:** 3 coins now per Wonder stage you have built, and 1 VP per stage at
  the end.
- **Guilds** read neighbours' Cities (Workers, Craftsmens, Magistrates,
  Traders, Spies, Philosophers), yours and theirs (Builders: every Wonder
  stage in the three Cities), or yours alone (Shipowners: brown, grey and
  purple cards, "including this one"). The **Decorators Guild** gives 7 VP
  "only if all stages of your Wonder are constructed". The **Scientists
  Guild** is a science symbol of your choice.

---

## Wonder boards

Two sides, Day and Night; both balanced, mixable. Stage costs are in docs/12.

### Day

Stage 1 = 3 VP and stage 3 = 7 VP on every board; stage 2 carries the effect.

| Wonder | Starting resource | Stage 2 |
|---|---|---|
| Colossus of Rhodes | Ore | 2 shields |
| Lighthouse of Alexandria | Glass | one common resource of your choice each turn |
| Temple of Artemis in Ephesus | Papyrus | 9 coins, once, immediately |
| Hanging Gardens of Babylon | **Wood** | one science symbol of your choice |
| Statue of Zeus in Olympia | **Clay** | "you can construct the first Age card in each color for free" |
| Mausoleum of Halicarnassus | Cloth | take the discard pile, choose one card, construct it free |
| Pyramids of Giza | Stone | 5 VP |

### Night

| Wonder | Stages | Effects |
|---|---|---|
| Colossus of Rhodes | **2** | 1: 1 shield + 3 coins + 3 VP · 2: 1 shield + 4 coins + 4 VP |
| Lighthouse of Alexandria | 3 | 1: common resource of choice · 2: rare resource of choice · 3: 7 VP |
| Temple of Artemis in Ephesus | 3 | 4 coins + 2 VP · 4 coins + 3 VP · 4 coins + 5 VP |
| Hanging Gardens of Babylon | **2** | 1: play the seventh card (below) · 2: science symbol of choice |
| Statue of Zeus in Olympia | 3 | 1: "construct the first Age card in each Age for free" + 2 VP · 2: "…the last Age card in each Age for free" + 3 VP · 3: 5 VP |
| Mausoleum of Halicarnassus | 3 | dig + 2 VP · dig + 1 VP · dig |
| Pyramids of Giza | **4** | 3 / 5 / 5 / 7 VP |

Resources from Wonder stages cannot be bought by neighbours (see Commerce).

### Engine implications

- **Stage count varies** — 2, 3 or 4 (Babylon and Rhodes Night 2, Giza Night 4).
  Never a constant.
- **Babylon Night's seventh card is its own turn.** "You can play the card that
  is normally discarded at the end of each Age, following the normal rules.
  This card is considered a new turn and is played after all other players
  have played their last card." Being a new turn, it gets a new start-of-turn
  budget, and may buy from what neighbours built on the sixth. "Following the
  normal rules" includes selling it for 3 coins. **This differs from the 1st
  edition**, which played it alongside the sixth card; the engine follows
  the 2nd since E4 (docs/12, R3).
- **Halicarnassus' dig** happens "at the end of the turn when this symbol
  enters play", from "all the Age cards in the discard". Cards discarded on
  that same turn — as on the sixth — are therefore in the pile.
- **Olympia Day's free first card of a colour** is a standing cost waiver, not
  an extra action: it applies whenever you construct a card of a colour your
  City does not yet hold, in any age.
- **Olympia Night's first / last card of each age** — the card built on the
  first and on the sixth turn; see the owner's rulings below.
- **Science choices** (Babylon, Scientists Guild) are resolved during final
  scoring, to the player's best advantage.

---

## Where the rulebook is silent

Everything above is transcribed. The decisions below are this project's
rulings, binding on the code but not rules of the game. **Both earlier rulings
are now settled by the 2nd edition's own text**; they are kept for the record.

| Question | Ruling | Decided |
|---|---|---|
| Babylon's seventh card: may it be **sold for 3 coins**, not only built? | **Yes — any of the three actions.** First ruled for the 1st edition, whose book said only "play your 7th age card instead of discarding it". The 2nd edition now says "following the normal rules", which includes selling. | 2026-09-21, project owner; text-backed 2026-09-24 |
| May a player **buy resources for a Wonder stage**? | **Yes — same rules, prices and discounts.** The 1st edition never said so outright. The 2nd edition does: "…the resources needed to construct a card **or Wonder stage**". | 2026-09-23, project owner; text-backed 2026-09-24 |

The sixth turn's leftover normally earns **nothing**, so Babylon turns a
worthless card into at least 3 coins. An AI will use that.

| Question | Ruling | Decided |
|---|---|---|
| Olympia Night stage 1: which card is "the first Age card in each Age"? | **The card chosen on the first turn of each age**, from the age's opening hand. It is built without owning or buying any resource. It applies only if the stage is already built when that age begins, so a stage built during Age I frees at most two cards (the first of Ages II and III); in the base game it can never apply in Age I. The player is told on that turn that the card is free. | 2026-09-24, project owner |
| Olympia Night stage 2: which card is "the last Age card in each Age"? | **The card played on the sixth turn** — not the one discarded. Built without owning or buying any resource. A stage built during Age I, before its sixth turn, frees up to three cards: the last of each age. | 2026-09-24, project owner |
| Olympia Night, both stages: what may the free card be used for? | **Only to construct a Building.** Not a Wonder stage. A player who builds a Wonder stage or sells on that turn instead **loses the effect for that age**. | 2026-09-24, project owner |
| Babylon Night's extra card and a Halicarnassus neighbour's dig in the same age | **As the words say.** The dig resolves at the end of the sixth turn and Babylon's extra turn comes after it, so a card Babylon sells there is not in the pile for that dig. | 2026-09-24, project owner |

---

## Leaders expansion (2nd edition)

> Joined the project 2026-10-28; nothing is built yet. Transcribed in LD1
> (2026-10-31) from `Game Design Document/7 Wonders - Leaders 2nd Edition.pdf`
> (read by screenshot: it has no text layer) and the *Description of New
> Effects* sheet (`7le-ru02-effects-description.pdf`, Russian, with a machine
> translation beside it; the Russian decides). **The PDFs win.** Every
> leader's cost and effect, and both new wonders' stages, are tabled in
> [19-leaders-plan.md](19-leaders-plan.md).

### What changes

- **Each player starts with 6 coins**, not 3. Coins worth 6 join the reserve.
- **Leaders** are a new card type, with their own back. They are never in an
  Age deck. **A leader's cost is always paid in coins.** A cost marked "A"
  depends on the age: 1 coin in Age I, 2 in Age II, 3 in Age III.
- 55 leaders: 34 Standard, 15 Expert, 6 Cities. The Cities ones need the
  Cities expansion. The rulebook suggests Standard only for the first games.
- Two new wonders, **Roma** and **Abu Simbel**, used only with Leaders.

### Selection, before Age I

1. Deal **4 leaders** to each player, secretly and at random. The rest go
   back in the box.
2. Everyone at once chooses 1 leader and puts it face down in front of them.
3. Everyone passes the rest **to the right**.
4. Repeat until each player keeps a last single card. Everyone now holds 4.

### Recruitment, at the start of each age

Everyone at once chooses 1 of their leaders, then either:
- **recruits it**: pays its cost in coins to the reserve and places it face
  up beside the wonder board, where its effect applies from then on;
- **builds a wonder stage** with it, by the normal rules; or
- **sells it** for 3 coins.

The others stay face down for later recruitments. **In Age III** each player
has 2 left: they play 1, and the other goes back in the box. **Roma Night's
owner keeps the unchosen one.**

### Scoring

The base rules, plus **a line for the points leaders give**. Science still
scores each kind's count squared, and leaders can push a count past the base
game's highest (up to 9, worth 81).

### Roma and Abu Simbel

| Side | Starts with | Stage 1 | Stage 2 | Stage 3 |
|---|---|---|---|---|
| Roma Day | No resource; **you recruit every leader free** | Wood, Ore, Clay: 4 VP | Stone ×2, Clay, Cloth: 6 VP | — |
| Roma Night | No resource; **your leaders cost you 2 less, your neighbours' cost them 1 less** | Wood, Clay: 5 coins + draw 4 leaders from the box | Stone, Clay, Glass: recruit an extra leader (paying) + 3 VP | Stone ×2, Papyrus: recruit an extra leader + 3 VP |
| Abu Simbel Day | Papyrus | Stone, Clay: 3 VP | Wood, Ore: 5 VP | Stone ×2, Glass, Cloth: bury a leader |
| Abu Simbel Night | Papyrus | Clay ×2, Cloth: bury a leader | Wood ×2, Glass: bury a leader | — |

**Burying** a leader: choose one you have recruited and turn it face down on
the board. Its effect ends. At game end it scores **twice its cost**. An "A"
leader scores 6.

### Rulings (owner, 2026-10-31)

| Question | Ruling |
|---|---|
| Roma Night stages 2 and 3 | **Both** an extra leader (paying its cost) and 3 VP, as the board shows |
| A bury stage with no recruited leader | **Not allowed.** The stage can be built only by burying one |
| A discount larger than a leader's cost | The cost is **0**. It never pays you |
| Which cost a buried leader scores | **The printed cost**, not what was paid |

### Rulings from LD1 (owner, 2026-10-31)

All four were asked as open questions in LD1, and all four proposals were
accepted.

| # | Question | Ruling |
|---|---|---|
| L1 | Do leaders count as cards of a colour? The rulebook suggests putting Hannibal and Caesar with your red cards, and Ptolemy, Euclid and Pythagoras with your green, "to make things easier". Does Pericles (2 VP per red card) then count Caesar? | **No.** Leaders are white; the note is only about a tidy table. Their shields and science symbols count, but not as a coloured card for Pericles, Hypatia, Plato, Justinian, the Expert majority leaders, guilds or Olympia Day |
| L2 | Is the recruitment phase a **turn** for "once per turn" effects? For example, Bilkis buying a resource when a leader is used to build a wonder stage there | **Yes**, a turn of its own. Neighbours can be bought from there, with the usual coin timing |
| L3 | A wonder stage built with a leader during recruitment: do its effects happen then? Halicarnassus' dig, Ephesos' coins | **Yes, at once**, as with any stage. Olympia Night's "first Age card of each age" stays the first **Age** turn's card, since a leader is not an Age card |
| L4 | Solomon (the dig) recruited at the start of Age I | The pile is still **empty, so nothing happens**. If Halicarnassus digs on the same turn, it goes first, then Solomon |

### Ruling from LD4c (owner, 2026-10-31)

| # | Question | Ruling |
|---|---|---|
| L5 | Where does a leader go when it is **sold**, or **spent on a wonder stage**? The rulebook says only that Age III's unchosen leader goes "back in the box". It matters for one thing: Roma Night's stage 1 draws 4 leaders "from the box" | **It leaves play, and is not in the box.** A sold Age card goes to the discard pile, not back into the deck; a leader spent on a stage sits under the board. Only the leaders never dealt, and Age III's unchosen ones, are in the box to be drawn |
