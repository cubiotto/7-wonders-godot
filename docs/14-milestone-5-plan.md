# Milestone 5 plan — the UI

**Done when** a human can start a game from a menu, play all three ages
against AI opponents at any table size from 3 to 7, see what happened, and
read a final score — with the whole thing legible at desktop, tablet and
landscape-phone widths.

Milestone 4 is finished: `Scripts/Core/` plays, scores and ranks complete
games, and the AI beats the random chooser 2.7 to 7.0 times over. See
[13-milestone-4-plan.md](13-milestone-4-plan.md). Nothing in this milestone
changes a rule. If a rules bug turns up here, it is fixed in Core with a test,
not patched in a scene.

This file follows the same rules as the plans before it: tick sessions off
here, and when the code departs from a contract below, change the contract in
the same commit.

---

## Decisions taken with the project owner, 2026-09-22

| | |
|---|---|
| **Visual direction** | Faithful-ancient — parchment, stone, gold leaf |
| **Orientation** | **Landscape, locked**, on every device |
| **Form factors** | Desktop window, tablet, phone — one layout family, three densities |
| **Android** | Layout built mobile-ready **now**; SDK, export and device testing deferred to Milestone 5b |
| **Table at 3–4 players** | Every player's cards and wonder board shown in full |
| **Table at 5–7 players** | Compact strip per player; **tap** one to open its full board |

That last row said "hover" when it was decided. **Hover does not exist on a
touchscreen.** Every path to information must work by tap, and hover may only
ever be a desktop *shortcut* to something tap also reaches. A popup opened by
tap closes by tapping outside it or its close button — never by moving away.

---

## What exists, and what does not

Worth being exact, because the folder scaffold makes it look like more.

| | |
|---|---|
| `Scenes/`, `Scripts/UI/`, `Scripts/Game/` | sessions R–U: boot, menu, new game, the game screen, the table and every piece of it. Indexed in [15-ui-api.md](15-ui-api.md) |
| `Scripts/Autoload/` | `logger.gd` — built in session R |
| Card art | 75 images, sorted by age, already imported |
| Wonder art | 14 board sides, already imported |
| `Assets/UI/Background/` | one main-menu background (see below) |
| `Assets/UI/` otherwise, `Icons/`, `Fonts/`, `Audio/` | **empty** |
| Input actions | none defined beyond Godot's defaults |

So this milestone starts from nothing on screen, and the first thing it needs
is not a scene but the `Logger` the Game layer is supposed to log through.

### The main-menu background

`7wonders_main_menu_background.webp`, 1024×1017, is a **photograph of the
retail box**: it carries the box's black border, the Repos Production logo,
the ™ and the "ANTOINE BAUZA" strip along the bottom.

Two consequences, both solvable without editing the file:

- **It is square, and every target is landscape.** Scaled to cover a 16:9
  window it loses about a fifth of its height, and the title sits right at the
  top where the crop bites. Scaled to fit, it letterboxes.
- **The box furniture should not be on screen.** The border and the bottom
  strip read as a photo of a product rather than as a backdrop.

The fix is an `AtlasTexture` region rather than an image editor: point it at
the painted artwork only — inside the border, above the credit strip — and let
a `TextureRect` in `KEEP_ASPECT_COVERED` mode fill whatever window it is
given. Nothing is edited on disk and the original stays intact.

**The title is baked into the artwork. Settled in session R: the menu draws
its own, and the crop excludes the baked one.** It was not close. `COVER` on a
region taller than the window keeps a centred band and cuts the rest, so the
whole painting at 16:9 puts the title *sliced through the middle* on screen —
worse than either option. Keeping it whole needs a roughly 16:9 region around
the top of the painting, which loses the statue, the harbour and the
lighthouse. The measured region and the landmark rows are in
[15-ui-api.md](15-ui-api.md).

At 1024 wide the image is also soft when stretched across a 1920 window. Fine
for now; a higher-resolution or purpose-drawn background is a later want, not
a blocker.

---

## Where the art comes from

The owner approved free, licence-clean assets (2026-09-22). Pack names,
file counts and licences below were **read off the sites**, not recalled.

| Source | What for | Licence |
|---|---|---|
| Kenney — *UI Pack (RPG Expansion)*, 85 files | buttons, panels, sliders | **CC0** |
| Kenney — *Fantasy UI Borders*, 140 files | ornamental frames, the gold-leaf edging | **CC0** |
| Kenney — *Board Game Icons*, 250 files | resources, cards, military, coins | **CC0** |
| Google Fonts — **Cinzel** | titles and headings | OFL |
| Google Fonts — **EB Garamond** | body text, labels, numbers | OFL |

### game-icons.net needs attribution, and is therefore a fallback

Its own About page: *"provided under the terms of the Creative Commons 3.0 BY
license… you can use them freely as long as you credit the original author"*,
suggesting a line of the form *"Icons made by {author}. Available on
https://game-icons.net"*.

That is **not** CC0. It is per-author, so using twelve icons can mean twelve
names. Kenney's *Board Game Icons* is CC0, aimed at exactly this kind of game,
and 250 files deep — so it is the first stop, and game-icons.net is for gaps
only. If anything from there is used, it brings two obligations with it: an
`ATTRIBUTION.md` at the repo root listing each icon and author, and a credits
screen that shows them. Neither is hard; both are easy to forget until
release, which is when forgetting them matters.

### Fonts

**Cinzel** is Roman inscriptional capitals — the letterforms carved on
monuments, which is about as close to this game's subject as a typeface gets.
Variable weight, so one file covers headings and emphasis.

**EB Garamond** for body text. One caveat recorded now rather than discovered
later: it is a text serif, and small serif numerals on a phone are the classic
legibility failure. If session X finds coin counts or costs hard to read at
phone width, the fix is to swap body text to a humanist sans and keep Cinzel
for display. Not worth pre-empting; worth watching for.

### Two Godot-specific traps

- **Do not import a whole Kenney pack.** They ship PNG, vector and spritesheet
  copies of everything. Importing all of it bloats `.godot/` and the repo with
  files the game never loads. Take the PNG folder, leave the rest.
- **9-patch is set up in Godot, not in the file.** Kenney supplies plain PNGs;
  the stretch margins live on a `StyleBoxTexture` or `NinePatchRect` in the
  theme. Nothing needs pre-slicing.

**Keep each pack in its own folder** — `Assets/UI/kenney_ui-pack-rpg-expansion/`
and so on — with its licence file alongside. That keeps provenance obvious and
makes a later update a folder swap. **Do not rename the files**, the same rule
the card art already lives by.

[06-asset-inventory.md](06-asset-inventory.md) records what exists; it needs
updating when these land.

### One thing this does not fix

The card art and the rulebook PDF in this repo came from the retail game — see
[08-data-source.md](08-data-source.md). Licence-clean UI assets do not change
that. It is not a problem for a personal project built to learn on, and it is
the blocker if this ever goes further. Worth knowing which of the two
situations you are in before drawing a shop page.

---

## The layer boundary, concretely

[03-architecture.md](03-architecture.md) has the rule. What it means here:

```
   Scenes/ + Scripts/UI/     Control nodes, art, input, animation
            ↓  emits intents up, reads state down
   Scripts/Game/             GameController: owns the GameState,
            ↓                turns Core events into things that move
   Scripts/Core/             untouched by any of this
```

- **`Scripts/Game/` owns the one `GameState`.** It is not an autoload. A
  controller node holds it, and when that node goes away so does the game.
- **Core still never calls out.** `TurnResolver.resolve()` returns an event
  list; the controller walks it, logs each event and plays each one.
- **UI scripts never touch `GameState`.** They are handed what to draw and
  they emit what the player did. A card scene does not know what a `CardData`
  costs to *this* seat — it is told whether it is playable.
- **Signals up, calls down.** A card emits `card_chosen`; the hand connects to
  it; the controller decides what that means.

Why this matters more than usual here: the whole rules engine is tested to
2323 assertions precisely because nothing in it depends on a node existing.
Reaching into `GameState` from a scene script would put rules in a place no
test can reach.

---

## Three densities, one layout

Base viewport **1920×1080**, stretch `canvas_items`, aspect `expand` — all
three set in `project.godot`, the base size by the owner on 2026-09-23 (see
*editor-side jobs*).

`expand` means the viewport keeps its base size in one axis and grows in the
other, so a 4:3 tablet gets extra height and a 19.5:9 phone gets extra width.
Nothing has to be re-laid-out for that **provided** every screen is built from
containers anchored to edges rather than from hand-placed coordinates.

| Density | Width | What changes |
|---|---|---|
| Desktop | ≥ 1600 | everything on screen at once |
| Tablet | 1100–1600 | tighter spacing, smaller card thumbnails |
| Phone | < 1100 | own city and hand only; neighbours become strips |

**Those widths cannot be canvas pixels — found in session T.** Under
`canvas_items` + `expand` the canvas never gets narrower than the base width.
Measured headless with a 1920×1080 base, resizing a real window:

| Window | Canvas |
|---|---|
| 1920×1080 | 1920×1080 |
| 2400×1080 (20:9 phone) | **2400**×1080 |
| 1024×768 (4:3 tablet) | 1920×1440 |
| 960×540 | 1920×1080 |
| 800×360 | **2400**×1080 |

So in canvas units every device is "desktop", and a phone is the *widest* of
all. The table is only meaningful in physical size — density-independent
pixels, the Android convention — where a landscape phone is roughly 700–900dp
across and a tablet 1000–1300. That has to be measured from the device (screen
DPI or physical size), which is session X's work.

Until then `TableView` is *told* its density rather than working it out, and
defaults to desktop. Nothing reads canvas width to decide a layout, and
nothing should.

**Rules that apply from the first scene, not from the responsive pass:**

- Containers only. No `position` set by hand on anything that is not inside a
  container that owns it.
- Every tappable thing is at least **48×48** at the smallest density. A card
  in hand is bigger than that; a close button on a popup is the one that gets
  forgotten.
- No hover-only information, ever. See above.
- Text scales with density; it does not shrink below legibility. If something
  does not fit at phone width, it is cut or moved behind a tap, not made 9px.

The responsive pass in session X verifies and tunes this. It is not where the
work happens — if it becomes rework, these rules were not followed.

---

## The table problem, and the agreed answer

At seven players there are seven cities of up to about twenty cards, seven
wonder boards, seven coin piles and seven military records. That does not fit,
and pretending otherwise is the single easiest way to make this game unusable.

The owner's answer, which the plan follows:

**Three or four players — show everything.** Cards fanned by colour in the way
the physical game lays them out, wonder board under each city. There is room.

**Five to seven — compact strips.** One row per player: city name, wonder, coin
count, shields, science symbols, card counts by colour. Tap opens that
player's full board in a popup over the table; tap outside or the close button
dismisses it.

**Your own city is always full**, at every table size, and your two immediate
neighbours are always at least partly visible, because those are the two
players you trade with and fight. A distant player at a 7-seat table can be a
strip; the seat on your left cannot.

### An assumption made in session T — confirmed by the owner, 2026-09-24

Three lines in this file disagree about neighbours:

1. *Decisions* table: "Table at 5–7 players — compact strip per player".
2. The paragraph above: "the seat on your left cannot" be a strip.
3. *Three densities*: "Phone — neighbours become strips".

(1) and (2) cannot both hold at five to seven players, and (2) and (3) cannot
both hold on a phone. Session T built the reading that satisfies the most of
them, and favours (2) because it is the most specific and gives its reason:

| | 3–4 players | 5–7 players |
|---|---|---|
| Your seat | full | full |
| Your neighbours | full | **full** |
| Everyone else | full | strip |
| Every opponent, phone | strip | strip |

That breaks (1) for the two neighbours and nothing else. If (1) was meant
literally, it is a one-line change: `TableView.mode_for()` is the whole
policy, and `table_view_test.gd` states it as a truth table over every
relation, table size and density.

---

## Screens

| Screen | Holds |
|---|---|
| Boot | loads, then routes to the menu |
| Main menu | the background, title, New Game, Quit |
| New game | player count 3–7, a difficulty per AI seat, seed (optional) |
| Table | the game: hand, own city, wonder, neighbours, age and turn |
| Prompts | Halicarnassus' dig, Babylon B's seventh card, Olympia's waiver |
| Age end | conflict results, tokens won and lost |
| Score | the seven columns per seat, ranked, winner |

The prompts row is not optional decoration. Three abilities in the base game
ask the player a question outside the normal one-card-a-turn flow, and Core
already models all three — an interface that cannot ask them cannot play the
game the engine implements.

---

## Build order

| # | Session | Builds | Status |
|---|---|---|---|
| R | Ground | `Logger` autoload, boot scene, main menu with the background | ✅ |
| S | Pieces | `card.tscn`, `wonder_board.tscn`, `token_row.tscn` — grey-box, default theme | ✅ |
| T | Seats | player area (full and compact), and the table layout that switches between them | ✅ |
| U | The loop | `GameController`: a complete, ugly, playable game against AI | ✅ |
| V | The awkward three | dig, seventh card, waiver prompts; age-end and score screens | ✅ |
| V2 | Art first | cards and wonder boards drawn as art at a readable size, every word behind a tap — asked for after the first playtest | ✅ |
| V3 | The seat view | a board opens its seat over 80% of the screen, city included; a summary under each board; refusals say what is short | ✅ |
| V4 | The seat view scrolls | the board at its file's own size, the effects zone under it, the city stacks under that | ✅ |
| W | Dress it | the parchment-and-gold theme, applied everywhere at once | built — awaiting the owner's setting and screenshots |
| X | Densities | phone and tablet verified and tuned; touch targets audited | X1 done; **X2–X4 paused by the owner 2026-09-24** — see *X* |

**U is the important one and it comes in the middle on purpose.** A playable
ugly game proves the flow before any effort goes into making it look right,
and it is the first point at which a rules bug in the presentation layer can
show itself. Building all the screens first and wiring them last is how you
discover in week three that the turn flow needed a different shape.

**W is deliberately one session, late.** Godot themes are swappable: if
sessions S–V use theme *types* rather than per-node colours, the entire look
changes from one resource. That is the whole reason to grey-box first.

---

## Contracts

Filled in properly as each is built, and moved into
[09-core-api.md](09-core-api.md) — or a UI equivalent, if that file starts
groaning — in the same change.

### R — ground ✅

Built as specified. The full API, the scene trees, the background crop and the
three Godot facts that shaped them are in [15-ui-api.md](15-ui-api.md) — this
milestone's counterpart to `09`, which stays about Core. In short:

- `Logger` is all `static` and has no `class_name`, and scripts reach it with
  `const Log := preload(...)` rather than by the autoload name. Both are
  forced: a `class_name` matching an autoload is a parse error, and a
  `--script` run never gets autoload *names* as identifiers, so the suite
  could not otherwise touch it.
- The boot scene exists because 4.7 has no minimum-window-size setting, and it
  defers the scene change because doing it straight from `_ready()` prints an
  engine error on every launch.
- The menu draws its own title. See above.

Tests are in `Tests/UI/` — same runner, same shape as `Tests/Core/`.
2437 assertions in total, 114 of them new.

### S — pieces ✅

Built as specified. `CardView`, `WonderBoardView` and `TokenRowView` live in
`Scenes/Components/`, with full signatures in [15-ui-api.md](15-ui-api.md).
The card is told which `CardData` it shows, whether it is playable and why not
if not; it emits `card_chosen`; it computes nothing.

Three things worth carrying forward:

- **Unplayable is not unpickable.** A card that cannot be *built* can still be
  discarded for three coins and usually buried under the wonder, so the button
  is never disabled. The tests guard this harder than anything else here.
- **A wonder has 2, 3 or 4 stages.** Rhodes B has two, Giza B has four. Every
  counting assertion runs against all three, because three-stage is right
  eleven times out of fourteen and wrong where it matters.
- **All three redraw by replacing.** Each is redrawn many times a game, and
  appending instead of clearing is the defect they share.

Two test-side facts, both now in `15`: `is_node_ready()` stays false after a
hand-sent `NOTIFICATION_READY`, so it is the wrong guard for "are my
`@onready` references assigned"; and `button.pressed.emit()` fires even on a
disabled button, so it cannot prove a button is live.

2552 assertions, 115 new. Ten mutations, all caught — one of which survived
and exposed a `clampi` that the loop bounds had already made unreachable, now
removed.

### T — seats ✅

Built: `SeatSnapshot` in `Scripts/Game/`, and `PlayerAreaView`,
`PlayerStripView`, `SeatPopup` and `TableView` with their scenes. Signatures
in [15-ui-api.md](15-ui-api.md).

- **The UI is handed `SeatSnapshot`s, never Core state.** The snapshot is the
  Game layer's copy of a seat, and it takes every number from the Core call
  that owns it — including who sits on which side, which the table walks
  rather than works out.
- **The popup the plan asked for is here too.** A compact strip that could not
  be opened would be a dead end, so tap-to-open, tap-outside and Close to
  dismiss, and `ui_cancel`, are all built and tested.
- **Neighbours are full at five to seven.** An assumption; see *The table
  problem* above.
- **Density is told, not measured**, because canvas width cannot tell a phone
  from a desktop. See *Three densities*.

For U: `TableView.show_table(SeatSnapshot.of_all(state), human_seat)` after
every resolved turn is the whole contract. It redraws without closing an open
popup.

One fix has no automated guard: the compact strip's width, which only a real
layout pass can see. Backlog T1.

2747 assertions, 195 new. Eleven mutations, all caught.

### U — the loop

The turn, in the order Core requires it:

1. `GameState.begin_turn()` — before any choosing, or the coin-timing rule
   breaks.
2. Human picks; AI seats call `AiPlayer.choose()`.
3. Babylon B's seventh card, if the human has it, on the sixth turn.
4. `TurnResolver.resolve()`.
5. Walk `result.events`: log each, animate each.
6. Settle any `pending_free_builds` — Halicarnassus' dig.
7. Advance turn; at the sixth, `ConflictResolver.resolve_age()` and the age
   screen.
8. After Age III, `Standings.of()` and the score screen.

Steps 1 and 6 are the two a naive implementation gets wrong: the first because
it looks like setup and is actually a rule, the second because the turn *looks*
finished.

**Built ✅ — as `Match`, a pure state machine, plus a thin `GameController`.**
The loop above lives in `Scripts/Game/match.gd`, a `RefCounted` that stops
wherever the human owes a decision, so all of it plays headless. With an AI in
the human seat it reproduces `AiArena.play()` move for move, which is the test
that proves the order above. The controller only draws, listens, submits and
logs. Also built, because U could not be played without them: a hand
(`HandView`, card then action), and a grey-box new-game screen reached from
the menu. Signatures in [15-ui-api.md](15-ui-api.md).

Left for session V, and answered legally meanwhile, with a log line each:
the human's dig declined, Babylon B's seventh card not played, and the age
end and score as a log line and a list. **All done in V** — see below.

Also left: **one difficulty per AI seat** and **an optional seed** on the
new-game screen. `Match` and `MatchSetup` take both already.

One defect only a real tree showed: pressing an action freed that button
while it was still emitting. Fixed in `HandView`; see `15`.

2880 assertions, 133 new. Ten mutations, all caught — after two fixes to the
tests themselves (see `15`, *It is the arena, move for move*).

### V — the awkward three ✅

Built: the seventh-card prompt, the dig prompt, the age-end screen and the
score screen, and the controller now asks every question the rules ask.
Signatures and reasons in [15-ui-api.md](15-ui-api.md), *The prompts*.

- **Olympia A's waiver was never a prompt.** It is a way of paying for the
  build already being chosen, so it has been an action in the hand since U.
- **The seventh card is asked before the turn resolves, and judged where the
  resolver judges it.** The resolver checks it only after every first card is
  paid for, and drops it silently if it no longer fits, so options read off
  the start of the turn could offer a build that vanishes. `Match` resolves
  the turn on a copy to get the exact answer, with no change to Core, and a
  test holds every offer to what the resolver then does — in a position found
  by search where the naive answer is wrong.
- **Every screen is modal.** None closes on a tap outside, because each is a
  question the game is waiting on. Only the seat popup, which shows
  information, does.

2996 assertions, 116 new. Eight mutations, all caught. Three whole games
played in a real tree, every prompt answered through its own buttons; every
panel fits 1920×1080.

With V, **the milestone's "done when" is met at desktop size**: a human starts
a game from the menu, plays all three ages against AI at any table size, sees
what happened at each age's end, and reads a final score. What was left was
the look (W) and the other two densities (X) — and then the owner played it,
which added V2.

### V2 — art first ✅

**Asked for by the owner after the first playtest, 2026-09-23.** The game
plays normally at desktop size. What does not work is *seeing* it: the wonder
boards and the cards are hard to make out, and the words on them wrap. The
ask: hide the words, show them when the player taps, and spend the room on
bigger art.

It comes before W on purpose. W themes what is on screen, and theming labels
that are about to leave the card faces would be work thrown away.

#### Measured before starting

Real tree, 1920×1080, at three, four, five and seven players, on turn 1 and
again with finished cities. The probe is `Logs/2026-09-23_art-probe.gd` and
its output `Logs/2026-09-23_art-probe.log` (git-ignored, this machine only);
how it runs is in [15-ui-api.md](15-ui-api.md), *Measuring a real tree*.

| | On screen | Native | Share |
|---|---|---|---|
| Card in hand, name and cost one line each | 107×150 | 300×420 | 36% |
| — name or cost wraps to two lines | 89×124 | | 30% |
| — both wrap, or the why-not line shows | 69×97 | | 23% |
| Wonder board — own and every opponent's, at every table size | 245×119 | ≈1000×482 | 25% |
| A card in a city | not drawn — a list of names | | — |

What the numbers say:

- **The screen is not full; the pieces are stuck at their minimum sizes.**
  Each opponent column is 621px wide from four players up (938px at three)
  and 541–706px tall, and its board sits in the corner of it at 245 wide. The
  hand's panel is 1391–1526px wide and 315–480px tall, and its seven 150×220
  buttons use about 1100×220 of that. Nothing in `CardView`, `WonderBoardView`
  or `PlayerAreaView` is allowed to grow.
- **The words take the card's height.** The button is 150×220 at every table
  size; the name, cost and why-not labels are stacked inside it, autowrap at
  134px, and the art gets what is left.

#### The principle: the art is the information

The card images are the printed card faces — cost down the top-left edge with
the card it chains from beside it, the effect along the top band, the name up
the lower-left edge and the cards it leads to up the lower-right (corrected
in V2; an earlier draft put both along the foot). The wonder boards print the city, the
resource the board produces, and each stage's cost and effect in slots along
the bottom edge. Checked by eye on 2026-09-23 against the Temple and Gizah B.
Drawn big enough they already say what the labels say, the way the physical
game does. So:

- **Faces carry no words.** A card is its art. A wonder board is its art and
  its stage markers.
- **Every word is one tap away**, in a large view of the thing tapped.
- **Sizes come from the space, not from constants.** A card keeps 5:7 and a
  board about 2.07:1 at whatever size its slot gives it; fixed minimums stay
  only as the 48×48 touch floor. That is also what lets session X scale the
  densities instead of rebuilding them.

#### The shape — agreed with the owner, 2026-09-23

The owner decided the direction: words off the faces, shown on a tap, and the
room spent on art. The table below was walked through with them at the start
of V2 and agreed, with one question settled and one line dropped:

- **A tap on a city card opens that one card**, as the table says. The walk
  through raised that at seven colours a stack is ~85px wide, so a card's
  printed band would be ~28px — under the 48px floor — and offered "a tap on
  a stack opens the whole colour" instead. The owner kept single-card taps.
  So the floor is kept the other way: every card in a stack shows at least
  48px of itself, however small it is drawn, and the stack grows instead.
- **No hover tooltip.** Not asked for, and hover may never be the only path.

| | |
|---|---|
| Tap a card **in hand** | It opens large over the table: the art at native size or a little more, its name, its cost in words, what it does, and the actions — Build, Wonder stage, Discard, refused ones greyed with the reason, worded as `HandView.action_label()` words them now. Tap outside or Close backs out without playing. Playing is still tap card → tap action; the details come free on the way |
| Tap a card **in a city** — anyone's | The same large view, information only. Tap outside, Close or `ui_cancel` dismisses |
| Tap a **wonder board** | A large view of it: the art large, city and side, what it produces, each stage's cost and effect, built or not. Information only, dismissed the same way |
| A card that **cannot be built** | Dimmed on its face and still never disabled — unplayable is not unpickable (session S) |
| The **city** | Card art in a stack per colour, each card overlapping the one before so only its top band shows — where the effect is printed, and how the physical game is laid out. Each colour's count stays visible |
| Seat header, strips, status line, age end, score | Stay text: short lines, and not what the owner asked about |
| Hover | May add a desktop tooltip; is never the only path to anything |

#### A data problem this uncovers

`CardEffect.description` has never been shown to a player —
[09](09-core-api.md) calls it "display and debugging" — and the large views
will be the first thing that does. It is the upstream dataset's sentence as
supplied, and some of it is wrong or garbled:

| Where | Says | What the rule is (verify against the PDF before writing it) |
|---|---|---|
| Babylon B, stage 2 | "Play must play the last card of each age." | the player *may* play the seventh card of each age instead of discarding it — [04](04-game-rules-reference.md) |
| Arena | "Grants 3 coins and 1 VP per built Wonders." | 3 coins, and at the end 1 VP, per wonder stage built |
| Builders Guild | "Grants 1 VP per build Wonder by you and neighboring cities." | 1 VP per wonder stage built by you and both neighbours |
| every clay card | "brick", "bricks" | Clay — the rulebook's word, and the one `CardView.RESOURCE_NAMES` uses |
| Shipowners Guild | "gray" | "grey", as everywhere else in the project |

That list is what a read-through found, not an audit. List all ~75 distinct
sentences — from `7-wonders/`, `grep -h "description = "
Data/Cards/*/*.tres Data/Wonders/*.tres | sort | uniq -c` — and read every
one. The owner can check rules text where
they cannot check Godot, so show them the final list.

Also: a card or stage with several effects stores the **same full sentence on
each** — Rhodes B's stages carry theirs three times. The large views show each
distinct sentence once.

**Fix it in `Tools/build_card_resources.gd` as display-only corrections
applied after the effects are built** — not through
`SOURCE_EFFECT_CORRECTIONS`, which rewrites the sentence *before* parsing and
can therefore change what a brown, grey, blue, red or green card does.
Regenerate, then diff `Data/`: nothing but `description =` lines may change.
Its own `data:` commit, ahead of the UI work.

#### Piece by piece

- **`CardView`** — art only, filling its slot at 5:7, dimmed when it cannot be
  built. `cost_text()`, `reason_text()` and `resource_name()` stay; the large
  view uses them.
- **A card detail view** (new) — the large card. One scene for both uses: the
  action row appears only when it is handed moves. It sits above the table
  like `SeatPopup`, not inside the hand's row.
- **`HandView`** — the row becomes art only and its action buttons move to the
  large view. Keep `move_chosen`, `options()`, `select()`, `selected_card()`
  and `group_by_card()` if at all possible: `GameController`,
  `SeventhPromptView` and their tests drive the hand through them.
- **`WonderBoardView`** — art filling its slot, markers under it. The name and
  "Produces" line move to a wonder detail view (new). The stage slots are
  printed along the board's bottom edge, so a built marker *could* sit over
  its own slot, as the physical game tucks a card under it — only if all 14
  boards space their slots evenly. Look before designing for it.
- **`PlayerAreaView`** — the city as stacks, the board allowed to grow, and
  every card and the board opening their large views.
- **`DigPromptView`, `SeventhPromptView`** — get the art-only card for free.
  Check that each still says what is being chosen: the dig prompt names the
  picked card already; the seventh prompt's one card must still show its
  details.
- **`TableView`, `GameController`** — wire the new views. Signals up: a card
  or a board asks, the table opens.

#### What must survive

Everything S to V pinned: a card is never disabled; a wonder has 2, 3 or 4
stages; every view redraws by replacing; question screens — dig, seventh,
age end, score — never close on a tap outside, and information views do;
everything tappable is at least 48×48; nothing is hover-only; a node redrawn
from inside its own signal is removed and `queue_free()`d, never freed
(the `HandView` defect in [15](15-ui-api.md)).

#### Godot to verify first (CLAUDE.md §9)

None of these is used in the project yet: `AspectRatioContainer`, the likely
way to hold 5:7 and 2.07:1 while filling a slot; a negative `separation`, or a
small custom `Container`, for the overlapping stacks — the containers-only
rule rules out hand-placed positions; `modulate` for the dimmed card.

#### Tests

These suites assert words on the faces today, and move with the contract
rather than being deleted: `card_view_test`, `wonder_board_view_test`,
`player_area_view_test`, `hand_view_test`, `game_controller_test`,
`dig_prompt_view_test`, `seventh_prompt_view_test`. What they checked on a
face is checked in the large view instead. Mutation-test as ever; bump
`EXPECTED_CHECKS`.

Layout still has no automated guard (backlog T1, the owner's call), and this
session is nothing but layout. So: run the probe again afterwards and record
the new numbers here beside the old, and play whole games in a real tree
through the new taps.

#### Built ✅

In the order below, grey-box and desktop only. Signatures in
[15-ui-api.md](15-ui-api.md); the new pieces are `CardStack` (the 5:7 layout,
rows and stacks), `CardDetailView`, `WonderDetailView` and `DetailPopup`
(the large views).

**The effect texts** went first, as their own `data:` commit: `DISPLAY_TEXT`
in the generator rewords every sentence the player reads, from the PDF's own
card descriptions, after parsing — the regenerated `Data/` differed in
`description =` lines only, 76 out and 76 in. The read-through found more
than the five listed above: "cog" for Gear, "(once)" and "per Brown card
owned by you" phrasing, Caravansery and Forum not saying neighbours cannot
buy them, the Haven, Lighthouse, Chamber of Commerce and Arena not saying
when the coins come and when the points do. See [08](08-data-source.md).

**Measured after**, same probe, same seeds, 1920×1080:

| | Before | After |
|---|---|---|
| Card in hand, seven held | 69–107 × 97–150 (23–36%) | 172×241 (57%) |
| — five held, four held | same | 243 and 306 wide (81%, 102%), by the same fit |
| Your wonder board | 245×119 (25%) | 406×196 (41%) |
| Opponents' boards | 245×119 (25%) | 371–436 × 180–210 (37–44%) |
| A card in a city | not drawn — a list of names | 48×67 to 150×210 (16–50%) |
| Smallest band a stack shows | — | 48px, at every table size |
| Card, tapped | — | 360×504 (120%) |
| Board, tapped | — | 899×434 (90%) |

Every table from three to seven players fits, no stack overflows its slot,
and both large views fit 1080 tall.

**The first layout was wrong, and only the probe showed it.** With the hand
free to grow it took 1611–1721px of the bottom row and left your own seat
155–265px — your board at 10–17%, worse than before V2, and your city at the
48px floor — while every test passed. Your seat now takes one part of the
row and the hand two, which puts your seat at an opponent column's width.

**Markers stay under the board.** The plan's idea of tucking each built
marker under its printed slot needed the slots spread alike on all 14 boards.
They are not — Rhodes B's two take the left two-thirds, Giza B's four the
whole width, the rest even thirds — so it would need a position table per
board.

Also found: the source spells Ephesus' wonder *Arthemis* (backlog V2), and
the suite prints ten `Parameter "viewport" is null` engine errors that were
there before V2 (backlog V1).
And docs/04 lists Babylon B's sale of the seventh card as a ruling where
the PDF states it outright (backlog V3) — no code is affected.

3173 assertions, 177 new — the suites that asserted words on the faces were
moved to the large views rather than deleted. 31 mutations, all caught, each
checked to have applied and to compile. Four whole
games played in a real tree through the new taps, and the three things only
real input can show checked with real pointer and key events; see
[15](15-ui-api.md), *Art first*.

#### Order — each step committable on its own

1. The effect texts (`data:`).
2. `CardView` art only, the card detail view, and the hand through it.
3. The city as stacks, its cards opening the detail view.
4. `WonderBoardView` art first, and the wonder detail view.
5. Probe again, real-tree games, [15](15-ui-api.md), tick it here.

Not in V2: the theme, fonts and icons (W); tablet and phone (X); animation;
a difficulty per seat and the seed field.

### V3 — the seat view ✅

**Asked for by the owner after trying V2, 2026-09-23.** Tap-to-view stays.
Three asks, and one question that turned out to be about a message:

1. The wonder's popup should use the screen — about 80% of it — so it can
   say more. The card's popup is right as it is.
2. *"Can a player buy from neighbours to build a wonder stage?"* **Yes**, by
   the same commerce rules as a card, and the engine does: across 39 games a
   stage that needed buying was offered and built all 80 times, and the
   owner's own playtest (seed 967791) bought one. What stopped them later
   was Ephesus A's stage 3, 2 Papyrus: their board made one, and neither neighbour sold any —
   found by replaying that game from its log. The rule was right; **the
   message was not good enough**: "Wonder stage: Not enough resources" does
   not say what is missing.
3. The city stacks move into that large view; under each board on the table,
   a summary instead.

#### Decided with the owner, 2026-09-23

| | |
|---|---|
| Tap a **board**, anywhere | Opens the **seat view**: that seat, large, over about 80% of the screen |
| Tap a **strip** (5–7 players) | Opens the same seat view — one way to look at any seat |
| The seat view holds | the board at full size, each stage's cost, effect and whether it is built, what the board produces, coins, shields, conflict tokens, and the city as V2's card stacks; a card in it opens the card view on top |
| Under each board on the table | cards per colour, **production per turn** (resources are never stockpiled — each card makes its resource again every turn), and science symbols |
| Conflict tokens | not in the table summary; in the seat view |
| A refused stage or card | says what is short — "short of 1 Papyrus" in the owner's game, whose own board made the other — from Core, not worked out by the screen |

#### Piece by piece

- **Core: `CostPlan.shortfall`.** On a `RESOURCES_SHORT` plan, the units of
  each resource the cost wants beyond everything the city and both
  neighbours could supply of that resource alone — every choice card
  counted towards it. Where each resource is reachable alone but not all
  together (two needs competing for one either-or card), it is empty and the
  message stays as it is: the engine never claims a shortfall it cannot
  show. Tested in `cost_resolver_test`, mutation-tested like any rule.
- **`SeatSnapshot`** copies the seat's own-use production out of Core, as it
  does everything else.
- **`PlayerAreaView`** on the table: header, the board given the room the
  city had, and the summary. A board tap asks for the seat view.
- **`CityView`** (new): V2's stacks, moved out of `PlayerAreaView` whole, so
  the seat view reuses them rather than copying them.
- **`SeatPopup`** becomes the seat view: 80% of the screen from anchors
  rather than a fixed size, holding `WonderDetailView` and a `CityView`.
  The board's large view in `DetailPopup` goes; `DetailPopup` is cards only
  again. Everything `SeatPopup` promised survives — tap outside, Close,
  `ui_cancel`, refreshed in place when a turn resolves.
- **`CardDetailView.action_label()`** words the shortfall.

Grey-box and desktop only, as V2.

#### Built ✅

As above, piece by piece; signatures in [15-ui-api.md](15-ui-api.md) and, for
`CostPlan.shortfall`, [09](09-core-api.md). `SeatPopup` became the seat view
rather than a third popup being added beside it, so nothing was deleted;
`DetailPopup` lost its board and is cards only again.

Measured at 1920×1080, same probe and seeds:

| | V2 | V3 |
|---|---|---|
| Opponents' boards on the table | 37–44% | 62–72% (621–718 wide) |
| Your board on the table | 41% | 63% (625×302) |
| Card in hand, seven held | 57% | 57% — unchanged |
| The seat view | — | 1510×826, about 79%×77% of the screen |
| — its board | 90% (board popup) | 702×339 (70%), beside the stage table |
| — its city | 16–50% on the table | 52–90%, no band under 54px, nothing overflowing |

"About 80%" is 80% of the table, which is the screen less the status line;
it comes from anchors, so it is 80% at any window size.

**The owner's playtest, replayed.** The game log keeps the seed and every
move, so the game in which a wonder stage "could not be bought" was replayed
move for move from it. The refusal was right — Ephesus A's stage 3 wants 2
Papyrus, the board made 1, neither neighbour sold any — and the message was
the problem. It now reads "Wonder stage: short of 1 Papyrus", with a line
saying that short means nobody in reach makes it. That replay also corrected
this plan's first draft, which said the owner's city made no Papyrus: the
board's own printed resource is Papyrus.

Real tree: four whole games through the taps, and real pointer and key
events for the band in a stack, a tap outside the seat view, a tap outside
the card view over it, and Escape over both — all as intended, no engine
errors. 3207 assertions, 34 new. 20 mutations: 19 caught at once; one survived
— an either-or card counted as the sum of its options rather than its best
one — and the test that catches it was added, since no printed card lists a
resource twice but the rule is "one option per card".

### V4 — the seat view scrolls ✅

**Asked for by the owner after trying V3, 2026-09-23.** The seat view is
bigger, and should become a scrolling page so it can hold more, top to
bottom:

1. **The board, a full row wide** — larger than on the table.
2. **An effects zone under it** — what the board produces and each stage's
   cost, effect and whether it is built.
3. **The city's card stacks under that.**

Things to settle while building, none of which changes the ask:

- **The art is 1000px wide; a full row is about 1470.** Drawn wider than its
  file, it goes soft. Show it at full width anyway and let the owner judge,
  or stop at the file's own width and centre it — decide with it on screen.
- **Scrolling by touch.** `ScrollContainer` scrolls on the mouse wheel;
  dragging to scroll on a touchscreen is to be verified against 4.7.2
  (CLAUDE.md §9) before it is relied on, and a drag must not count as a tap
  on a card. Session X tests it on a device.
- **The city gets as much height as it wants** once the page scrolls, so its
  cards can be drawn larger than V3's 52–90%, and every band's touch floor
  still holds.
- Everything V3 promised stays: tap outside, Close and `ui_cancel` close it;
  a card opens the card view on top; it refreshes in place when a turn
  resolves.

#### Built ✅

**The owner settled the sharpness question at the start:** not a full row,
the image's own full size. So the board is drawn at its file's size, 1000×483,
centred (`WonderDetailView` a column again, the effects in a `PanelContainer`
zone under it), and the same rule now caps every card at its file's 300×420
(`CardView.NATIVE_SIZE`), since a scrolling page would otherwise let them
grow past it. `CardStack.grow_to_width` lets the city's stacks take the height
their width needs; the header stays fixed above the scrolling page.

Measured at 1920×1080, same probe and seeds:

| In the seat view | V3 | V4 |
|---|---|---|
| The board | 702×339 (70%) | 1000×483 (100%) |
| City cards | 52–90% | 300×420 (100%), every one |
| Smallest band | 54px | 105px — the printed band, whole |

Real tree: everything V3 checked still holds; the mouse wheel scrolls the page;
a finger tap opens a card. **A finger drag could not be judged** — headless
Godot reports no touchscreen — so touch scrolling, and that a drag starting
on a card does not open it, are for session X on a device. Two probe checks
failed at first because the cards they clicked were scrolled out of view;
bringing them in fixed the probe, not the game.

**Found by the owner, fixed the same session: scrolling past the end closed
the seat view.** A mouse-wheel turn is a button press to Godot, and a page
scrolled to its end passes it up to the popup, whose tap-outside rule took
it for a tap. Both popups now close only on a real press
(`SeatPopup.is_tap()`); a real-tree check turns the wheel 40 times past the
end and the view stays open.

3231 assertions, 24 new. 13 mutations, all caught in the end: one survived at
first (nothing checked that the city passes `grow_to_width` to its stacks)
and got its test.

### W — dress it (built; the owner sets the theme and checks it by eye)

**One `Theme` resource changes the whole look**: parchment panels, gold-leaf
frames, Cinzel headings, EB Garamond for body text and numbers. W changes the
look, not the layout — V2–V4's containers, art sizes and taps stay as they
are. Card and wonder art stay art only. Desktop density only; X does the rest.

#### Audit — what S–V4 set on a node directly (2026-09-23)

Every `.tscn` under `Scenes/` and every script under `Scripts/UI/` and
`Scripts/Game/`, searched for overrides, `modulate`, `Color(`, fonts,
`label_settings` and code-built styles.

| Found | Where | Blocks the theme? | W does |
|---|---|---|---|
| `theme_override_colors/`, `_fonts/`, `_font_sizes/`, `_styles/`, `_icons/` | **nowhere** | — | guard it everywhere (only `main_menu_test` guards it today, for one file) |
| `theme_override_constants/` — separations, margins | 18 scenes, ~60 lines | no — layout, and exempt by S's rule | leave as is |
| `add_theme_*_override()`, `label_settings`, `StyleBox*.new()` | **nowhere** | — | guard it |
| `CardView.DIM`, a literal `Color`, set as the art's `modulate` | `card_view.gd:46, 136` | yes — the one colour the theme cannot reach | the colour moves into the theme (`ArtButton/colors/dim`); the dimming stays |
| Nodes that would pick up a themed *button* look under card art | `card.tscn` (`Card`), `wonder_board.tscn` (`%Tap`) | yes — a parchment button would draw behind and around the art | an `ArtButton` variation with no background |
| Labels sitting on the table, not on a panel | `game.tscn` `%Status`, `hand.tscn` `Prompt` | yes — ink on the dark table cannot be read | a `TableLabel` variation |
| Labels built in code | age end and score cells, card effects, city stack titles, stage and token marks | no — they inherit | headers get a variation name in code (a name, not a style) |
| Nothing draws the table or dims under a popup | the roots of `game`, `new_game` and the six popups are bare `Control`s, which draw nothing | yes — the window's grey clear colour shows | root type `Control` → `Panel` (still a `Control`, same script, no new node) with `TableBackdrop` or `Scrim` |
| Words standing in for icons | coins, shields, stage marks `[ ]`/`[x]`, token total, Close | no — but W was asked to replace them | see *Icons* |

So S–V4 kept to their rule: nothing but the dim colour stops one resource from
changing everything. The work is the theme itself, four node-type or variation
changes the audit found, and the icons.

#### Where it lives, and how it is set

| | |
|---|---|
| The theme | `Resources/Themes/parchment_gold.tres` — fonts, styleboxes and icons as sub-resources of that one file |
| How it is built | `Tools/build_theme.gd`, run headless like the card generator: every value in readable GDScript, saved with `ResourceSaver`. Hand-writing ~40 sub-resources is where typos hide. (Edit the tool, not the `.tres` — or the next run overwrites the edit) |
| Set at the root | **The project setting `gui/theme/custom`** (agreed with the owner, 2026-09-23), which reaches every Control and every popup window in every scene at once. The file must exist first: W builds it, then the owner points the setting at it in the editor (Project Settings → GUI → Theme → Custom — a `project.godot` change, so theirs to make) |
| New scripts | `LayeredStyleBox` (`Scripts/UI/`, extends `StyleBox`) — draws parchment, then a gold frame inset over it, as one stylebox; `IconCount` (`Scripts/UI/`) — an icon from the theme and a number |

**Why a layered stylebox.** A `PanelContainer` draws one stylebox. The
parchment (RPG pack) and the gold frame (Fantasy UI Borders) are two
textures, and the frames are white one-colour line art meant to be tinted. So
one script stylebox draws both — verified on 4.7.2: a script `StyleBox`'s
`_draw()` is called by a `PanelContainer` in a real tree and its content
margins count towards the minimum size.

#### Colours — theme colours, never literals in scenes or scripts

| Token | Value | For |
|---|---|---|
| ink | `#2B1D12` | body text on parchment |
| ink muted | `#5C4631` | captions, disabled text |
| bronze | `#7A4E1D` | headings on parchment |
| gold | `#D4A849` | the frames, the tint on the white Kenney line art |
| gold bright | `#E9C46A` | hover and focus outlines |
| table | `#2A1F17` | the table behind everything |
| cream | `#F1E6CC` | text on the table and on dark buttons |
| scrim | `#000000` at 45% | under a popup or prompt |
| dim | `#737373` (V2's 0.45) | an unplayable card — unchanged |

#### Fonts

Variable fonts, so a weight is a `FontVariation` over the one file
(`variation_opentype`, keyed by the tag number for `wght` — checked on 4.7.2).

| Use | Font | Size |
|---|---|---|
| Body, labels, numbers, table cells — the theme default | EB Garamond 450 | **18** |
| Buttons | EB Garamond 600 | 18 |
| Captions, notes ("short means…"), city stack titles | EB Garamond Italic 400 | 16 |
| Seat names on the table and strips | Cinzel 600 | 18 |
| Column headers (age end, score) and each stage's name in the stage table | Cinzel 600 | 15 |
| Panel titles — new game, age end, score, seventh card, seat view, card and wonder detail | Cinzel 600 | 26 |
| The menu's "7 WONDERS" | Cinzel 700 | 72 |

**18, close to Godot's 16 — the owner's choice, 2026-09-23.** 22 was
proposed, because Garamond's lowercase is small for its size (about 0.4 of
the size against 0.54 for Godot's default sans), so 22 would read as large as
today's 16. The owner preferred to stay near today's text size; 18 is a touch
larger on the page than now and a touch smaller to the eye. Text-driven sizes
(strip widths, header heights) barely move. The V2 probe is re-run to prove
nothing overflows at three to seven players, and the owner judges legibility
from screenshots.

#### Theme types and variations

`base` is what the variation extends. Variation names are set in scenes as
`theme_type_variation` (a name, not a style — the guard allows it).

| Type or variation | Base | Looks like | Used by |
|---|---|---|---|
| `Label` | — | Garamond 18, ink | every label not listed below |
| `Heading` | Label | Cinzel 26, bronze | the panel titles in *Fonts* |
| `TitleDisplay` | Label | Cinzel 72, bronze, thin gold outline | the menu's `%Title` |
| `SeatName` | Label | Cinzel 18, ink | `PlayerArea` `Name`, `PlayerStrip` `Name` |
| `Caption` | Label | Garamond Italic 16, ink muted | `PlayerArea` `Caption`, card detail `%Note`, city stack titles |
| `ColumnHeader` | Label | Cinzel 15, bronze | the header rows of the age end, score and stage grids (set in code) |
| `TableLabel` | Label | Garamond 18, cream | `%Status`, the hand's `Prompt` |
| `PanelContainer` | — | parchment + gold frame, **Default** set (48px, 1px lines) | `PlayerArea` |
| `ModalPanel` | PanelContainer | parchment + gold frame, **Double** set (96px, 2px lines) | the menu panel, new game, the six popups' `Panel` |
| `InsetPanel` | PanelContainer | recessed parchment, no frame | the wonder detail's `%Effects` zone |
| `Button` | — | beige parchment button; pressed sprite on press; gold outline on focus; faded when disabled | every text button, and card-detail actions |
| `PrimaryButton` | Button | brown button, cream text | New Game, Start, Continue, Build it |
| `CloseButton` | Button | as `Button`, with a theme icon `×` beside the word | both Close buttons |
| `ArtButton` | Button | **no background in any state**; gold outline on hover (desktop extra, carries nothing); holds `dim` | `CardView`, the board's `%Tap` |
| `SeatStrip` | Button | darker parchment panel; lighter on hover and press | `PlayerStripView` |
| `OptionButton`, `PopupMenu` | — | as `Button`; the list on parchment | new game's two pickers — verified: a custom theme's `Button` styles reach an `OptionButton` the theme does not define, and a root theme reaches its `PopupMenu` |
| `VScrollBar`, `HScrollBar` | — | bronze grabber on a recessed track (flat colours: the pack's bar sprites come in three loose pieces, which one stylebox cannot use) | seat view, dig prompt |
| `TableBackdrop` | Panel | flat table colour | roots of `game` and `new_game`, now `Panel` |
| `Scrim` | Panel | 45% black | roots of the six popups and prompts, now `Panel` — so a question dims the table it sits over |
| `TooltipPanel`, `TooltipLabel` | — | parchment, ink | the icon counts' word tooltips (a desktop extra; the number is always on screen) |

#### Kenney textures — 9-patch margins set in the theme, files untouched

| Stylebox | Texture | Texture margins | Content margins |
|---|---|---|---|
| parchment (all panels) | `kenney_ui-pack-rpg-expansion/PNG/panel_beigeLight.png` 100×100 | 12 | — |
| gold frame, `PanelContainer` | `kenney_fantasy-ui-borders/PNG/Default/Border/panel-border-0NN.png` 48×48, gold | 16, inset 4 | 16 |
| gold frame, `ModalPanel` | `…/Double/Border/panel-border-0NN.png` 96×96, gold | 32, inset 6 | 28 |
| `InsetPanel` | `panelInset_beige.png` 93×94 | 12 | 16 |
| `Button` normal / hover / pressed / disabled | `buttonLong_beige.png`, same, `buttonLong_beige_pressed.png`, same faded — 190×49 | 12 l/r, 10 top, 14 bottom (the bevel) | 16 / 8 |
| `PrimaryButton` | `buttonLong_brown.png`, `…_brown_pressed.png` | as above | as above |
| `SeatStrip` | `panel_beige.png` 100×100 | 12 | as the strip's own margins today |
| `CloseButton` icon | `iconCross_brown.png` | — | — |

`0NN` is the frame design: **027**, the stepped "Greek key" corner, picked
from a preview of eight and agreed by the owner (2026-09-23). The frames
are one-colour line art; the theme tints them with `modulate_color`.

**Panel padding is new, and moves content in.** Godot's default
`PanelContainer` has no content margin, so today's panels hold their content
edge to edge; a frame needs 16–28px clear of it. At `PlayerArea` that takes
about 32px off the board's width on the table (V3: 625px). Checked by the
probe with the font sizes.

#### Icons — only where Kenney has the thing itself

| Word today | Becomes | Icon | Where |
|---|---|---|---|
| "3 coins" | ◯ 3 | `kenney_board-game-icons/…/token.png` (a disc), tinted ink | `PlayerArea` header, `PlayerStrip`, seat view header |
| "2 shields" | ⛨ 2 | `…/shield.png`, tinted ink | the same three |
| conflict total "+3" | laurel +3 | `…/award.png` (a laurel wreath — the game's victory tokens show one) | `TokenRowView` `Total` |
| stage marks `[ ]` / `[x]` | ○ / ✓ | RPG `iconCircle_brown.png` / `iconCheck_bronze.png` | `WonderBoardView` markers |
| "Close" | × Close | RPG `iconCross_brown.png` | both Close buttons — the word stays |

`IconCount` is an `HBoxContainer` of the icon and a `Label` with the number;
its icon and tint come from the theme (`GameIcons` type), its tooltip is the
old words ("3 coins"). The seat view's wonder stage table keeps "Built" and
"—" in words: it is the view that explains.

**Left as words — Kenney has no icon for them**: the seven resources (it has
wood and iron only, and nothing for Stone, Clay, Glass, Loom, Papyrus), the
three science symbols (no compass, gear or tablet), and the seven score
columns. These are the gaps game-icons.net would fill, **with the owner's OK
only** (attribution, `ATTRIBUTION.md`, a credits screen). Not in W unless
asked.

#### Not in W

Layout, art sizes, taps — unchanged. Animation (Milestone 6). Tablet and phone
(X). Dividers (the Fantasy pack has them; adding one is a layout change).
Audio.

#### Tests

- **The guard, everywhere.** Every `.tscn` under `Scenes/`: no
  `theme_override_colors|fonts|font_sizes|styles|icons/`, no `label_settings`,
  no `modulate`. Every script under `Scripts/UI/` and `Scripts/Game/`: no
  `add_theme_*_override` except constants, no `Color(` literal, no font
  loaded by path. Generalises `main_menu_test`'s one-file check, which stays,
  into a suite of its own (`theme_test`).
- **Every variation a scene or script names exists** in the theme, as a
  variation of the right base — a misspelt name silently falls back to the
  base look, which is exactly the failure nobody sees in a green run.
- **The theme is what it says**: default font Garamond, `Heading` Cinzel,
  `PanelContainer` and `ModalPanel` a `LayeredStyleBox` with the gold frame,
  every texture under `Assets/UI/` or `Assets/Icons/`, `ArtButton` drawing
  nothing in any state.
- **It is applied**: the project setting names the file (or each root
  carries it), and a readied scene's label resolves the theme's font.
- **`IconCount`** shows the number and the words, icon from the theme; stage
  marks still count 2, 3 and 4 stages; the card's dim colour comes from the
  theme.
- The moved tests: `count_text` assertions on headers move to `IconCount`.
- Mutation-tested with `tools/mutate.sh`; `EXPECTED_CHECKS` bumped.

**Layout still has no automated guard** (backlog T1): the V2 probe is re-run
at three to seven players afterwards and its numbers recorded here.
**Headless Godot draws nothing**, so the look itself is judged by eye: the
owner, who works as QA, screenshots every screen asked for after each change,
bugs included.

#### Godot verified before writing this (CLAUDE.md §9)

Against the 4.7.2 `--doctool` dump and a throwaway real-tree script: `StyleBox._draw`
is a virtual, called for a `PanelContainer`, content margins honoured;
`StyleBoxTexture` has `modulate_color`, `texture_margin_*`, `axis_stretch_*`,
`draw_center`; `Button` has a theme `icon` item (so `CloseButton` needs no
per-node texture); `Label` has `outline_size` / `font_outline_color`;
`FontVariation.variation_opentype` takes the `wght` tag as an integer key;
theme lookup walks `OptionButton → Button` in a custom theme before the
default theme, and a root's theme reaches an `OptionButton`'s `PopupMenu`.
Checked at build time, in a scratch project: a theme holding a script style
box loads from `gui/theme/custom` both in the running game and in a
`--script` run.

#### Built

As the contract says, with three things learned on the way. Signatures and
the test notes are in [15-ui-api.md](15-ui-api.md), *The theme — session W*.

- **Out of a live tree, a variation does not resolve**, not even from the
  project theme — an out-of-tree `Heading` label reports size 18, the same
  label in a real tree 26. The suite could not check on nodes what each
  variation draws, so it checks every name and its base from the files, pins
  the nodes the audit found, and a real-tree probe
  (`Logs/2026-09-23_theme-probe.gd`) compares every themed node on screen
  with the theme: fourteen variations seen, none wrong.
- **The wonder detail's stage table has no header row**, so its stage names
  ("Stage 1") are what carry `ColumnHeader`.
- **A scratch check can mislead.** The first draft of the suite put the theme
  on a wrapper node, on the strength of a check that turned out to pass only
  because that scratch project had the theme set project-wide. The suite
  showed it: every wiring check failed.

**Measured**, the V2 art probe at 1920×1080, same seeds, theme on:

| | V4 | W |
|---|---|---|
| Card in hand, seven held | 172×241 (57%) | unchanged |
| Card's large view | 796×568 panel, art 360×504 | 852×624 panel, art unchanged |
| Seat view | 1510×826, board 1000×483, city cards 300×420, band 105 | 1510×825, all unchanged |
| Opponents' boards, 3 players | 713–718 × 346 (71–72%) | 629–633 × 305 (63%) |
| Opponents' boards, 4–7 players | 621–622 × 299–301 (62%) | 589–590 × 283–286 (59%) |
| Your board | 625×302 (63%) | 593×286 (59%) |

Everything fits and nothing overflows at three to seven players. The boards
on the table are what paid for the frames: each seat panel's 16px of padding
all round, and a summary 6px taller in Garamond. At three players they lose
more because there the board is limited by height, not width. If the owner's
screenshots say the boards got too small, the seat padding (16) is the one
number to trade back.

**Tests**: `theme_test` (the guard, the variations, the audit's nodes, fonts,
panels, art buttons, sources, icons, the layered box's drawing, the setting,
real scenes' icons) and `icon_count_test` are new; eleven suites moved with
the contract. 3355 assertions, 124 new. **Until the owner sets
`gui/theme/custom`, the suite reports three failures, each saying what to
set, and the count tripwire a fourth (3352 run).**

**37 mutations, all caught**, each checked by `tools/mutate.sh` to have
applied and compiled: eight on the theme file itself (a size, both frames,
the scrim, `ArtButton`'s background, the table text colour, a tint, the
heading font), eight on scenes (a misspelt variation, a right name on the
wrong node, an override, the wrong icon) and twenty-one on scripts (both
theme-change redraws, the icon's tint, blank and size, `IconCount`, the
layered box's inset and order, stage icons and words, header variations,
and a colour override added to a script). Four gaps were closed *before*
the run, because a mutation would plainly have survived: nothing pinned
which variation the audit's nodes carry, nothing checked the header cells
or stack titles, nothing checked the strip's and token row's icons, and
nothing watched the layered box draw.

**The mutation run bent CLAUDE.md §7.1, with the owner's agreement.** A
full-suite run takes about six minutes here, so 37 mutations meant close to
four hours. The first eight ran against the whole suite; the other 29 ran
against a throwaway copy of the runner (`Logs/2026-09-23_ui-runner.gd`,
with `Logs/2026-09-23_mutate-ui.sh`) that keeps the compile gate for every
script and drops the Core suites: 32 seconds a run. Sound here because Core
cannot reach the UI (docs/03), so no mutation above Core can change a Core
result. The whole suite then ran once on the final state.

**Found in passing — backlog V1 traced**: the `Parameter "viewport" is null`
lines, now 40 in a run, all come from `scroll_container.cpp:519` — a
`ScrollContainer` readied outside a tree: the seat view's scrolling page
(V4), in every table, seat-view and game-screen suite that readies one.
Harmless, and now explained.
---

### X — densities (X1 built; X2–X4 paused 2026-09-24)

#### Decided with the owner, 2026-09-24

- **Tested on the PC, by simulation.** No Android export yet (that stays in
  its later milestone). A launch option makes the window stand in for a
  given phone or tablet; the owner judges it by eye. What only a device can
  show is listed under *Waits for a device*.
- **On a phone every opponent is a strip**, neighbours included — the
  assumption session T built (*The table problem*) is confirmed.
- **The test runner may gain layout checks** (backlog T1), mutation-tested
  like any other change to it.

#### The problem, in millimetres

A landscape phone is about 150 mm across. Stretched over it, the 1920-wide
canvas makes one canvas pixel ~0.06 mm: the 48 px touch floor is **3 mm**
(a fingertip needs 7–9) and 18 px body text is **1 mm** tall. On a 24″
monitor the same pixel is ~0.28 mm. Nothing about the layout is wrong; the
whole of it is simply drawn too small on a small screen.

#### The rule: scale by physical size, then read the canvas

On a **handheld** (`OS.has_feature("mobile")`, or the simulation), the root
window's `content_scale_factor` is set so that one canvas pixel is
**`MM_PER_PX` = 0.15 mm** — 18 px text ≈ 2.7 mm, the 48 px floor ≈ 7 mm. The
canvas then comes out about as wide as the screen is in millimetres over
0.15: a 150 mm phone ≈ 1000 px, a 217 mm (10″) tablet ≈ 1450. **Those are the
bands this plan set on day one** — phone < 1100, tablet 1100–1600, desktop ≥
1600 — which could not work in raw canvas pixels (*Three densities*) and do
once the scale is physical.

So density stops being *told* and becomes **read from the viewport's
width**, by one static function, by whichever screen needs it. No global, no
autoload. **A desktop never scales:** Windows reports DPI unreliably, a
desktop window's canvas never drops below 1920 wide, and so a PC is always
desktop density unless the simulation says otherwise. `MM_PER_PX` is one
constant, tuned by eye in X4.

#### Build order — each committable on its own

| # | Does | Done when |
|---|---|---|
| X1 | **Measure.** `ScreenFit` (`Scripts/UI/`): a pure static `plan(screen_px, dpi, handheld) -> scale` and `density_for(canvas_width) -> Density`, plus the simulation option (`-- --screen=WxH@DPI`, a user argument) read in `boot.gd`, which applies the scale. `GameController` sets the table's density from its viewport, and again when the window is resized. | Headless tests for both functions at every band edge; a probe shows a simulated phone's canvas at ~1000 px |
| X2 | **Guard layout** (T1). After the unit suites, the runner lays out `game.tscn` for real, at a desktop, tablet and phone canvas and 3–7 players, and checks that nothing leaves the screen and every tappable control is at least 48×48. | Mutation-tested: an overflow and a 40 px button each turn it red, and so does X1's survivor — `GameController` forced to desktop density |
| X3 | **Fit.** Fix what X2 finds. Known risks, from sizes already on record: the card view's 852×624 panel and the seat view's 1510×825 cannot fit a ~1000×450 phone canvas; the score and new-game screens are unmeasured. Popups become as large as fits, scrolling when the content is taller. | X2 green at every size and table |
| X4 | **Look.** The owner runs the simulation at phone and tablet size and sends screenshots; `MM_PER_PX` and the body font are settled by eye. docs/14 *Fonts* flagged EB Garamond's numerals as the likely casualty at phone size. | The owner's say-so |

#### Godot to verify first (CLAUDE.md §9)

The methods exist in 4.7.2 — `DisplayServer.screen_get_dpi()`,
`screen_get_size()`, `screen_get_scale()`, `Window.content_scale_factor`,
`ScrollContainer.scroll_deadzone`, the `emulate_touch_from_mouse` setting —
but this build's class reference carries **no descriptions**, so what they
return is checked by running them, not read:

- what `content_scale_factor` does to the canvas under `canvas_items` +
  `expand` (the arithmetic X1 rests on);
- what `screen_get_dpi()` reports headless and on this PC, so the
  simulation never depends on it;
- that `OS.get_cmdline_user_args()` sees `-- --screen=…` in an editor run and
  an exported one alike.

#### Waits for a device (the Android milestone)

Touch drag-scrolling in the seat view; a drag that starts on a card not
opening it (V4); real DPI readings against the simulation's; and whether
7 mm is the right touch size in a real hand.

#### X1 — built (2026-09-24)

`ScreenFit` (`Scripts/UI/`, docs/15), applied by `Boot`; `GameController`
reads the table's density from its viewport at start and on every resize.

**Verified on 4.7.2 first**, by probe: `content_scale_factor` divides the
canvas exactly — a 2400×1080 window is 2400×1080 at 1.0, **1000×450 at 2.4**,
2000×900 at 1.2, and a 2048×1536 one is 1280×960 at 1.5 (the base fitted by
its height). Headless Godot reports **96 dpi and a 0×0 screen**, so the
simulation never reads them. A static function bound to a window's
`size_changed` keeps firing after the node that connected it is freed.

**Measured in a real tree**, the game screen laid out under each:

| Simulated screen | Window | Scale | Canvas | Density |
|---|---|---|---|---|
| none — a desktop | 1920×1080 | 1.00 | 1920×1080 | desktop |
| 10″ tablet, `2560x1600@300` | 1440×900 | 1.33 | 1445×903 | tablet |
| 6″ phone, `2400x1080@400` | 1600×720 | 2.36 | 1016×457 | phone |

First sight of X3: desktop and tablet fit; on the phone the bottom row —
your seat and the hand — runs ~14 px below a 457-tall canvas.

26 assertions (plus two compile checks): parsing, including six malformed
arguments refused; the canvas a phone and a tablet get; the scale, pinned
to the probe's numbers; every density band edge; the simulation window;
`apply()` on a real `Window`. **Mutations: 6 of 7 caught.** The survivor was
predicted: `GameController` forced to desktop density passes, because
nothing in the suite has a viewport to read. It is X2's first job — its
done-when now says so.

#### Paused, 2026-09-24

**The owner paused X after X1**: tablet and phone simulation work, the
phone is too small, and fixing it can wait — Milestone 6 comes first. What
is left, for whoever picks X up again:

- **X2** — the runner's real-layout checks (backlog T1, owner-approved). Its
  first target is X1's surviving mutation: nothing in the suite sees the
  density `GameController` picks.
- **X3** — the phone layout; the table runs ~14 px off a 1016×457 canvas.
- **X4** — `MM_PER_PX` and the body font, by eye, once "too small" is pinned
  down (text and buttons, or crowded boards — see below).

Until then a real phone would get the scaled UI and a slightly clipped
table; a tablet fits. Nothing ships to a device before the Android milestone.

#### X3, first step — popups fit a phone (2026-09-27)

**Resumed at the owner's request, in a hurry**: on their Galaxy S25 Ultra
(3120×1440 at 505 dpi; under `ScreenFit` a 1046×483 canvas) a card could
not be built. The card view is 852×678, so its Close and Discard buttons
were drawn off the screen. Reproduced by a real-tree probe at that size
(`Logs/2026-09-27_phone-probe.gd`).

**The fix: every centred popup shrinks, whole, to fit** (`FitPanel`,
`Scripts/UI/fit_panel.gd`, the script of the `Panel` in eleven scenes:
the card view, the prompts, notice, age end, score, settings, and the
name, new-game and online screens). It scales the full-screen
`CenterContainer` holding the panel, measured against the screen, with the
pivot set so the panel's centre lands on the screen's. Two traps met on
the way: **a container resets its children's `scale`** each time it lays
them out, so the panel itself cannot be scaled; and **a `CenterContainer`
grows to hold a panel larger than the screen**, so its own size is not the
screen's. On the S25 the card view is drawn at 0.68 (about 582×463), every
button on screen, 38 canvas px tall (~5.7 mm). A tap pushed at Discard's
drawn centre sold the card: Godot maps input through the scale. The table
itself already fits at 1046×483 (the "14 px off" was at 1016×457).

**Then the seat view (the owner, same morning: "make the wonder board view
smaller").** It drew the board at its file's own size, 1000×485: wider
than the phone, pushing the panel to 1068 on a 1046 screen, with a 204-tall
page to scroll. On a phone `SeatPopup` now gives `WonderDetailView` a
limit (`set_limits()`: the panel's width less 64, and 42% of the screen's
height) and a 360-wide effect column; the board keeps its shape
(`art_size()`). On the S25: panel 810 wide, board 420×203, whole in the
page's first view. A desktop and a tablet are unchanged. 4392 checks.

**Then the whole seat view smaller (2026-09-28, the owner: "everything in
the page is too big ... I can accept smaller").** On a phone the panel
covers the same 80% of the popup's area as the scene's anchors, but is laid
out `1 / PHONE_SCALE` larger and drawn at `PHONE_SCALE` = 0.65 (`scale`
holds: the panel sits in a plain control, not a container). Measured
against the popup's own area, not the screen: it lives in the table area,
16×64 in from the corner. Size is set before position, since the panel
grows from its centre. On the S25: 810×328 on screen, laid out 1247×505;
Close taps where it is drawn. The board limit is now in the panel's own
units.

**And depth, on every device (2026-09-28, the owner: the art felt like
"just a plain image").** `ArtButton` -- cards, city tiles, wonder boards --
now draws a soft shadow behind the art (black 75%, size 10, offset 3,6;
`Tools/build_theme.gd`), no centre, no margin, so no layout moves.
`theme_test` holds it. Clear under the boards and the tiles; faint under
the hand's cards, on the dark table. 4398 checks.

**The shadow is gone, for a gilt frame (2026-10-12).** The owner: "revert
the Shadow idea, it is horrible ... use some nice borderline to make it has
some depths". Each `ArtButton` state now draws a frame wholly outside the art
(`_frame()` in `Tools/build_theme.gd`): 3px, the outer 2px a gold band and
the inner 1px dark ink, the box's own fill showing between band and art --
two tones, which is where the depth comes from. Hover brightens the gold, an
unplayable card's frame is bronze, focus still draws nothing. Content
margins are pinned to 0 -- left unset, a `StyleBoxFlat` counts its border as
padding (4px a side here, checked in 4.7.2) and would push the art in -- so
no layout moves. It hugs the art because every art button is the art's own
shape: cards are laid out by `CardStack` at 20:31, boards sit in an
`AspectRatioContainer`, tiles stretch to fill. `theme_test` holds the frame;
five mutations of the theme tool, each rebuilt into the theme, were caught.

**Not done, and still X2–X4:** the runner's real-layout checks (X2), a
phone layout proper rather than shrunk popups (X3), and sizes by eye (X4).
The seat view and city fold size themselves and were not touched.

#### The owner's first look, 2026-09-24

A full desktop game's worth of screenshots (menu, new game, hand, seat
views, card view, the seventh-card and free-build prompts, both age ends,
the score) and a run of both simulations. Findings:

- **Tablet and phone simulation work.** The phone is **"too small"** in the
  owner's words — the input X3 and X4 start from. Not yet known whether
  that means the text and buttons (X4: raise `MM_PER_PX`) or the boards
  and cards being crowded into a 1016×457 canvas (X3: the phone layout).
- E6 checked on screen: the hand and the card view show the 2nd edition
  faces at 20:31; the card view's 360×558 art fits under its Close row.
  The seat view's city had only one card in every shot, so **how stacked
  cards overlap at the new shape is still unseen.**
- The prompts all work on screen: Babylon Night's seventh card (the owner's
  own seat), Olympia Night's free-build notice, and the refusals ("short of
  2 Stone") with their explanation line.
- Two text nits, both backlog: the status line's "--" (V4) and "Arthemis"
  (V2, known).
- Worth X3's attention: the hand sits centred in its row, with a band of
  empty space above the cards that a phone cannot spare.

---

## Editor-side jobs — needed from the owner

Per CLAUDE.md §8 these want the editor, and the owner has offered. None are
urgent until session R.

1. ✅ **Register the logger autoload** — Project Settings → Globals, path
   `res://Scripts/Autoload/logger.gd`, **name `LoggerGlobal`**. Done by the
   owner 2026-09-23. It cannot be named `Logger`: Godot 4.7.2 has a built-in
   class of that name, and an autoload may not shadow one — this plan said
   `Logger` and was wrong. Nothing names the autoload, so nothing else
   changes; the session log now opens at launch.
2. ✅ **Set the base viewport size** — Display → Window → Size:
   `viewport_width 1920`, `viewport_height 1080`. Done by the owner
   2026-09-23, before the first playtest.
3. ✅ **Set the main scene** to `res://Scenes/Main/boot.tscn` — Application →
   Run. Done.

**The minimum window size has left this list.** It was written down as an
editor job and is not one: 4.7 has no such project setting —
`display/window/size/` carries the viewport size, the mode and the resize
flags and nothing else — and `Window.min_size` is runtime only. `boot.gd`
assigns it, at 960×540.

Nothing breaks while job 1 is outstanding. No script names the `Logger`
autoload, deliberately — see [15-ui-api.md](15-ui-api.md) — so the suite is
green either way, and the session file simply opens on the first log call
instead of at launch.

### Downloads — needed before session W ✅

**Done by the owner, 2026-09-23**, then trimmed to the PNG folders, licences
and variable fonts; what is where is in [06-asset-inventory.md](06-asset-inventory.md).
The list as it was asked for:

Extract each pack and copy **only its PNG folder** into the project:

| Download | Put it in |
|---|---|
| kenney.nl → *UI Pack (RPG Expansion)* | `Assets/UI/kenney_ui-pack-rpg-expansion/` |
| kenney.nl → *Fantasy UI Borders* | `Assets/UI/kenney_fantasy-ui-borders/` |
| kenney.nl → *Board Game Icons* | `Assets/Icons/kenney_board-game-icons/` |
| fonts.google.com → *Cinzel*, *EB Garamond* | `Assets/Fonts/` |

Keep each pack's licence file with it. Do not rename anything. Kenney also
offers an all-in-one bundle; the three packs above are enough and much
smaller.

Nothing before session W is blocked on these — S through V are grey-box on
purpose — so they can arrive whenever is convenient.

No input actions are needed yet. The game is pointer-and-touch; Godot's
built-in `ui_cancel` covers Escape, and the Android back button maps to it
when Milestone 5b arrives.

---

## Open questions

- ~~**Does the menu use the artwork's own gold title, or draw its own?**~~
  Settled in session R: **its own**, and not as a close call — see *The
  main-menu background* above.
- ~~**What does a card *look* like in hand?**~~ Session S put the name, cost
  and why-not line on the face, and the first playtest showed the cost of
  that. **Answered by the owner 2026-09-23: art only, words on a tap** — at
  every width, not only a phone's. Session V2.
- **How much animation?** A card sliding into a city is worth it. Sixteen
  simultaneous coin transfers at a 7-player table are not. The event list
  makes either possible; nothing has decided which yet.
- **Sound.** `Assets/Audio/` is empty and no decision has been taken. Not in
  this milestone.
