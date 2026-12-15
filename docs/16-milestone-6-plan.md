# Milestone 6 plan — Polish

**Status: planned 2026-09-24; PL1 to PL5 built, with PL2b, PL3b and PL3c.** Save/resume, settings,
animation and audio, in that order — the owner's choice. Milestone 5 is done
at desktop and tablet density; its phone work (X2–X4) is paused, see docs/14
*X*. This file follows the rules of 10–14: sessions are ticked off here, and
when code departs from a contract below, the contract changes in the same
commit.

---

## Decided with the owner, 2026-09-24

| | Decision |
|---|---|
| **Order** | Save/resume → settings → animation → audio |
| **Saving** | **Autosave, one game.** Saved after every decision you make; the menu offers *Continue* while a game is in progress; a new game replaces it, after a confirmation. |
| **Animation** | **Your moves, briefly.** Your card goes from hand to city, wonder or discard; coins you gain or pay tick; war tokens appear at an age's end; opponents' new cards simply appear, highlighted for a moment. A speed setting, including off. |
| **Audio** | **Free CC0 packs** — card, coin and interface sounds, and an ambient track (CC0 or CC-BY), downloaded by the owner as the theme's packs were. |

---

## Sessions

Lettered **PL1–PL6** (Polish): the single letters are taken by Milestones 4
and 5, and docs/12 already had to rename one clash.

| # | Session | Does | Done when |
|---|---|---|---|
| PL1 | Save format | `SavedGame` (`Scripts/Game/`): a game as its setup, its seed and your decisions, and a `restore()` that replays them into a `Match`. Pure — no files. | A round trip at every table size, through a dig and a seventh card, gives back the identical position; a save that no longer replays is refused, not resumed — **done 2026-09-24** |
| PL2 | Autosave, Continue | The file (`user://saves/current.json`), written after each of your decisions; *Continue* on the main menu; the new-game confirmation; an in-game menu button (*Settings*, *Main menu*) — there is none today, so quitting mid-game means closing the window | Quit at any point and continue into the same position; a damaged or out-of-date file gives a message, never a crash — **done 2026-09-24** |
| PL2b | Choosing whom to buy from | Asked for by the owner 2026-09-24. When a build or wonder stage needs resources bought: **one neighbour able to sell → a notice** saying whom you will pay and how much; **both able → a choice** of whom to buy from, each with its price. Today `CostResolver` picks one plan itself — the cheapest, the left neighbour on a tie (backlog O5) — so Core must first list every way to pay; the `Move` carries the one chosen; the save records it (`SavedGame.FORMAT` 2) | Every way to pay is offered and each gives the coins it says; a save replays the seller chosen — **done 2026-09-24** |
| PL3 | Settings | `Settings` (`Scripts/UI/`), static, stored in `user://settings.cfg`: music volume, sound volume, animation speed (off / normal / fast), fullscreen (desktop only). A settings screen from the main menu and the in-game menu, applied as it changes | Every setting survives a restart and takes effect at once — **done 2026-09-24** |
| PL3b | The city as tiles | Asked for by the owner 2026-09-25, from Board Game Arena. Under each full board, a **tile per card** — the effect band cut from its own face — grouped by colour; hovering one previews the card (PC), a tap opens it. What does not fit at a readable size folds behind **"+N ▸"**, which opens the whole city. Replaces the three summary lines | Every card of every full seat shows as a tile or behind the fold; hover and tap reach every one — **done 2026-09-25** |
| PL3c | Tiles on the board | Asked for by the owner 2026-09-25, after PL3b: tiles **cut tight to their effect**, BGA-style, and **laid on the board** — resources in a row above it, the rest over its art. The row under the board goes, so the board grows | Every card of every full seat shows as a tile or behind a fold, the badge and stage slots clear — **done 2026-09-25** |
| PL4 | Animation | Tweens (`create_tween()`, CLAUDE.md §6) driven by the turn's events: your card's flight, coins ticking, tokens at an age's end, opponents' new cards highlighted. A tap skips; never blocks input for long | Each animation runs at every speed and is skipped at *off*; the suite still plays whole games with no animation waiting — **done 2026-09-25** |
| PL5 | Audio | An `AudioBus` autoload holding the music player (it must outlive a scene change) and the sound calls, played into the Music and Sound buses PL3 made; sounds on the same events as PL4; volumes from `Settings` | Sounds on every named event, music across scene changes, both volumes live — **done 2026-09-25** |
| PL6 | The owner's check | Play a whole game, quit midway and continue, change every setting, listen | The owner's say-so |

One class per session, as ever: PL2 and PL4 may each need two.

---

## Contracts

### PL1 — `SavedGame` — **built 2026-09-24**

```gdscript
class_name SavedGame extends RefCounted           # Scripts/Game/
const FORMAT := 1                   # bumped whenever replay could diverge -- 2 since PL2b
var format, player_count, human_seat, levels: Array, seed_value
var decisions: Array[Dictionary]    # oldest first -- shapes below
var error: String                   # why the last restore() failed

static of(game: Match) -> SavedGame
static move_decision(move) / seventh_decision(card, move) / dig_decision(card) -> Dictionary
to_dict() -> Dictionary,  static from_dict(data) -> SavedGame   # null if not a save
restore() -> Match                  # null, with `error`, if it does not replay
```

`Match` gains `levels()` and `decisions()`, and **records each of the
human's decisions itself, the moment it is accepted** — a refused one never.
Nothing above it can forget to record, and PL2's autosave only has to write
`SavedGame.of(match)` out.

**A save is the seed plus the human's decisions, not a snapshot of the
table.** `Match` reproduces `AiArena` move for move, so replaying them
rebuilds the position exactly, AI moves included. A whole game is ~1.6 KB.

**Decisions are stored by card id, action name and free-build flag** —
*departed from the plan*, which said an index into `human_options()`. Not
needed: two copies of a card in one hand are one `CardData`, and playing
either gives the same game, so the id is exact. Actions go by name, so
reordering `Enums.ActionType` cannot turn a build into a sale.

```
move     {kind: "move", card: id, action: "BUILD_STRUCTURE", free: bool}
seventh  {kind: "seventh", card: id, action: name, or "" for left}
                                    # PL2b: both gain pay: [to left, to right] when they bought
dig      {kind: "dig", card: id, or "" for declined}
```

**A replay that no longer matches is refused.** Any change to the rules,
the data or the AI — A1 was one — can make the same seed play differently.
`restore()` checks every step: the phase, the card, that the move is still
on offer and legal, that the match accepts it; the first mismatch returns
null with the step in `error`. `FORMAT` turns an old file away unreplayed.
`from_dict()` accepts JSON's floats for whole numbers.

**One path is not reproducible, knowingly:** if the resolver ever refused a
*legal* human move after the AI seats had chosen, a slipping AI's generator
would have moved on without a decision to record. The validator and the
resolver agree, so it does not happen; if it ever did, `restore()` would
refuse that save rather than resume it wrongly.

Tests (`Tests/UI/saved_game_test.gd`): nine whole games — match_test's four
dig and seventh-card games and one at each table size — each fingerprinted
(every seat's coins, stages, tokens, city and hand; the discard pile, age,
turn and phase) at several points and rebuilt from its save at each: **36
positions, all exact**, and each whole game again through JSON. Refusals: a
card not in the hand, a decision of the wrong kind, another seed, an
impossible table, a flipped free-build flag, a dig for a card not in the
pile, a seventh card that is not the one waiting; and five kinds of data
that is not a save. **Mutations: 12 of 12 caught**, after one fix: "record a
refused move too" survived at first, because the refused-move test used a
move marked illegal, which `submit()` turns away before the line that
records. A forged move that claims to be legal now reaches it. 3520 checks.

### PL2 — the file and the menus — **built 2026-09-24**

```gdscript
SaveStore                            # Scripts/Game/, all static
    const DEFAULT_DIR := "user://saves",  FILE_NAME := "current.json"
    path(dir) -> String,  exists(dir) -> bool
    write(saved: SavedGame, dir) -> bool      # beside, then renamed over
    read(dir) -> SavedGame                    # null: none, damaged, other format
    delete(dir) -> void

GameController                       # gains:
    var save_dir := ""               # "" saves nothing -- the tests' default
    resume(game_in_progress: Match)  # before entering the tree
NewGameScreen.game_for(setup) -> GameController   # configured, saving for real
```

- **One file, `user://saves/current.json`**, written after every accepted
  decision and when a game starts, removed when it ends. Written beside the
  old one and renamed over it — **verified first on 4.7.2 on Windows**: the
  rename replaces an existing file and leaves no temporary behind.
- **A game screen saves nothing unless told where.** The tests build game
  screens by the dozen; a default of the real folder would let a test run
  overwrite the player's game. The new-game screen and *Continue* set it.
- **The menu:** *Continue* heads it while a save exists, as the one primary
  button. *New Game* then asks first — inline in the menu's own panel — and
  replaces the save only once the new game starts, so backing out of the
  new-game screen still leaves *Continue*. A save that cannot continue
  (damaged, or from a build it no longer replays under) is removed and the
  menu says so once: it never could be continued.
- **The in-game button** is *Main menu*, top right, 160×48. Nothing asks
  first: the game was saved after the last decision. PL3 turns it into a menu
  with *Settings* in it.
- **A resumed game opens on the question it was waiting on** — a dig or a
  seventh card. Not saved, as planned: which popup was open, or an age's end
  not yet dismissed.

Checked in a real tree too, against a scratch save: *Continue* resumed a game
at its third decision, Age I turn 4, with the hand offered again; *Main menu*
went back and left the save in place.

Tests (`Tests/UI/save_flow_test.gd`): the file (write, read back, replace,
no temporary left, a damaged file refused, remove); the screen saving at the
start and after a move, and removing the save when a whole game ends; a game
resumed at the decision it was left at; one saved on a dig opening on the
dig; the menu with and without a save, the question, and a damaged save.
All in scratch folders. **Mutations: 12 of 12 caught** — the rename, the
empty-folder guard, removing the save at a game's end, resuming, the
resumed dig, the folder's default, *Continue*'s visibility, the menu's
check, removing a damaged save, the primary look, *Keep*, and the new-game
screen saving for real. That last one could not be caught at first — nothing
in a test can press *Start* — so building the game moved into `game_for()`,
which a test can call. 3555 checks.

### PL2b — choosing whom to buy from — **built 2026-09-24**

The rulebook lets a buyer choose whom to buy from, and even split one card's
purchases between both neighbours; until now the engine chose for the
player. Settled with the owner 2026-09-24:

| | Decision |
|---|---|
| **One seller** | **A line in the card view beside the button** — "You will pay 2 coins to The Pyramids of Giza (left)." — shown before you press it; no extra click |
| **Split purchases** | **Every way to pay is offered**, split ones included, each with who gets how many coins |
| **The AI's seller** | **Unchanged** — it keeps buying the cheapest way (O5 stays open), so its strength needs no re-measuring |

```gdscript
CostResolver.every_plan(cost) -> Array[CostPlan]   # Core; the search is PaymentFrontier
CostPlan.same_payment(other) -> bool
Move.Status.PAYMENT_NOT_OFFERED
MoveValidator.check(card, action, paying = null),  ways_to_pay(card, action) -> Array[Move]
Match.ways_to_pay(move) -> Array[Move]
SavedGame.FORMAT := 2                 # a move that bought records pay: [to left, to right]
TradeChoices (Scripts/UI/)            # the words, and whether to ask
TradePromptView (Scenes/UI/trade_prompt.tscn)
```

- **A way to pay is a split of coins.** Buying moves only coins — the
  resources are used, not handed over — so two ways that pay each neighbour
  alike are one way. A way is offered unless another pays **no more to
  either neighbour and less to one**; what is left runs from "most from the
  left" to "most from the right", every split between. Only ways this
  turn's coins cover. Two Wood that both neighbours sell at 2 are three
  ways: 4 to the left, 2 and 2, 4 to the right.
- **The engine's own choice did not change.** `resolve()` still pays the
  cheapest, the left on a tie, and it is always among the ways offered. The
  AI never asks for more, so it plays exactly as before — the suite's
  arena-parity games are unchanged.
- **What is paid is always Core's own plan.** A submitted move's plan only
  says whom the player chose: the validator pays the matching way it
  computed itself, and refuses a plan that matches none
  (`PAYMENT_NOT_OFFERED`), so a stale or forged plan cannot move coins.
- **The save records whom was paid** — `pay: [to left, to right]` on a move
  or a seventh card that bought something — and replays that way. A format 1
  save is turned away: it does not say. (Any game saved under PL2 is lost
  once; the menu says so.)
- **Babylon's seventh card asks too**, over its prompt; *Back* returns to it.
- **Asked for once, not per resource.** The prompt lists whole ways ("2 coins
  to Giza (left), for 1 Wood / 2 coins to Rhodes (right), for 1 Stone"), not
  a question per resource, which would ask two or three times for one card.

Tests: `cost_resolver_test` pins the ways for hand-built tables — both
sellers, one, a forced split, a discount, own and neighbours' either-or
cards, a way beaten by another, the coins limit; `move_validator_test` the
honoured, refused and ignored plans; `trade_choice_test` three whole games
(3, 5 and 7 players) with the human always paying the way most to the
**right** — the opposite of the engine's tie-break, so a choice not honoured
shows — auditing every way at every turn (a choice came up 70 times, 22 with
a split among the ways), each way played out and paying exactly what it
says, the saves replaying through JSON, the words, the card view, the
prompt, and the game screen asking or not, from the hand and over the
seventh card. **Mutations: 26 of 26 caught**, after one fix: the search
pricing every unit at 2 survived at first. A way's coins are re-priced at the
end, so no price shown was wrong, but the search prunes on prices, and no
test had a discount that changes which way wins: own Glass-or-Stone card,
both needed, the left selling both with one discounted. At a flat price the
two ways tie and either may be kept. Now tried with the discount on each, so
whichever the tie keeps, one fails. 3640 checks.

### PL3 — `Settings` — **built 2026-09-24**

Static, not an autoload: values are read when needed and applied where they
live — volume on the audio buses, fullscreen on the window. Missing or bad
values fall back to defaults. No editor job, and `project.godot` unchanged.
Settled with the owner 2026-09-24:

| | Decision |
|---|---|
| **The buses** | **Made now**, so the sliders act on something: Music and Sound in `res://default_bus_layout.tres`, generated by `Tools/build_bus_layout.gd` |
| **Animation speed** | **Stored, but hidden** on the screen until PL4 — a control that changes nothing looks broken |
| **New-game choices** | **Remembered** — players and opponents, from the last game started (the open question below, closed) |
| **Fullscreen** | **Borderless** (`Window.MODE_FULLSCREEN`), not exclusive: the monitor's resolution never changes and switching away is instant |

```gdscript
Settings                              # Scripts/UI/, RefCounted
    static current() -> Settings      # user://settings.cfg, loaded once
    static use_file(path), file()     # the test runner's scratch file
    static load_from(path) -> Settings,  save_to(path) / save() -> bool
    music_volume, sound_volume, animation_speed, fullscreen, players, difficulty
    apply_audio(),  apply_window(window),  static offers_fullscreen()
SettingsView (Scenes/UI/settings.tscn)       # applied and written per change
GameMenuView (Scenes/UI/game_menu.tscn)      # Settings, Main menu; a tap outside closes
```

- **"Static", as built:** the entry points are static and there is no
  autoload; the values are a small object `current()` hands out, so a test
  can build one without touching the file.
- **The test runner points `Settings` at a scratch file before any suite
  runs** — the one place a test could otherwise reach the player's file,
  since the game reads `current()` from boot, the menu and the new-game
  screen alike. Passing a path down each of them, as PL2 does with
  `save_dir`, would be three hosts to forget, and PL4 and PL5 will read the
  settings deeper still. The first check in `settings_test` fails if the
  redirect did not happen.
- **Every change is applied and written as it is made** — no *Apply*, and
  nothing lost if the window is closed with the screen open.
- **One bad value costs only itself:** type, range and `nan` are checked per
  value, and enums are stored by name.
- **The game's *Menu*** (was *Main menu*) opens a small menu under it:
  *Back to the game*, *Settings*, *Main menu*. Unlike the prompts a tap
  outside closes it, as menus do.
- **Where the new-game choices are remembered:** in `game_for()`, not on
  *Start*, so a test can check it — the lesson of PL2.
- **Defaults:** music 60%, sounds 80%, animation normal, windowed, four
  players against Medium.

Tests (`Tests/UI/settings_test.gd`): the suite on scratch; the defaults; two
round trips of every value, each away from the default and from the other;
bad values one at a time (over and under range, text, `nan`, a name the enum
lacks, a count as text, a flag as a number, a file that is not settings) with
a good value beside them kept; `current()` kept and forgotten; the buses
existing, sending to Master, taking each volume; borderless fullscreen and
back; the screen opening without writing, and each control applying and
writing at once; the game menu's three buttons and a tap outside; the game's
*Menu* → menu → settings; the main menu's *Settings*; the new-game screen
opening on remembered choices and remembering them.
**Mutations: 28 of 28 caught**, after one fix and one redo. Survived at
first: dropping `is_finite()` from the volume check — rightly, because it
did nothing: every comparison with `nan` is false, so the range check alone
turns away `nan` and `inf`. Removed, not tested harder. One did not apply
(a typo in the list) and was redone. Two were left out on purpose:
switching off the runner's redirect and making `use_file()` ignore its path
would each point the suite at the player's own file.
3739 checks.

**Checked in a real tree** (`Logs/2026-09-24_settings-tree-probe.gd`, on a
scratch file): *Settings* on the menu opens by a real click; a real click a
quarter along the music slider sets 24% on the slider, the setting, the
Music bus and the file; a click ticks and unticks fullscreen, saved each
time; *Close* closes. In a five-player game *Menu* opens the menu under the
button (1568, 64, 336×256), a tap on the table closes it and plays nothing,
and its *Settings* covers the screen. A headless launch through boot applies
the settings and logs them. **What headless cannot show is the window going
fullscreen:** the headless display server keeps no window and reports
*minimized* whatever mode is set — that one waits for the owner's eye.

### PL3b — the city as tiles — **built 2026-09-25**

Asked for by the owner 2026-09-25, from Board Game Arena's table, where each
built card sits on the board as a small tile of its effect. Settled with the
owner the same day:

| | Decision |
|---|---|
| **When** | **Before PL4**, whose card flights then land on the new tile |
| **Where** | **Under the board, by colour** in `Enums.CardColor` order, not over the art: the board keeps its size (V2's choice) |
| **Space** | **The tiles take the three summary lines' place** and size from the room, down to a readable floor (~32px tall) |
| **Too many** | **Folded**: the tiles that still do not fit hide behind **"+N ▸"** at the end of the last row; hovering it (PC) or tapping it (touch) opens a panel with the whole city's tiles, closed by moving away or a tap outside |
| **A tile** | **Hover previews** the whole card with its effect in words (PC); **a tap opens** the large card view. Hover is never the only path (2026-09-22) |
| **Strips** | **Unchanged** at 5–7 players: counts, and a tap opens the seat |

**The tile is cut from the card's own face** — `Rect2(0, 31, 300, 79)` of the
300×465 art, the band under the name where every 2nd edition card prints its
effect and its chain symbols. No new art; checked on a sheet of all 80.

**The totals move, not vanish.** "Makes each turn" and "Science" were asked
for in V3; the tiles show each card's part but not the totals, which include
the board's own resource. They move to the seat view, one tap away.

**The tiles' room is fixed, not the rest of the height** — *departed from
the first build.* Sizing the board from its width and giving the tiles the
rest looked right at four players, where the board is width-limited, but at
three the opponents' boards are 938px-wide slots, height-limited: sized
from width a board grew to 905×439 and pushed your seat off the screen. The
real-tree probe caught it. Now the board keeps V3's rule, and the tiles get
two rows at the floor (`CityTiles.TABLE_ROOM`, 68px), a little less than the
three lines they replaced — so boards are V3's size or slightly larger.

Measured in a real tree (`Logs/2026-09-25_tiles-tree-probe.gd`), finished
cities of the random-play fixture: at 1920×1080 every seat's tiles fit their
68px, a 9-card city at 4 players shows 7 and "+2 ▸"; boards 589–629 wide as
before. **At tablet width (canvas 1445) a seat has room for about six
tiles**, so a city folds from mid-game. Real pointer input: a click on a
tile opens its card; a hover on the fold opens the panel under the button,
touching it; the pointer can move in; a tile there opens its card on top;
moving away closes it; a click opens it too and a click outside closes it.

```gdscript
CardTile     (Scripts/UI/)   BAND, ASPECT, show_card(), band_of(), preview_lines(); hover = _make_custom_tooltip
CityTiles    (Scripts/UI/)   fit(), slot_rects(), tile_width(), in_colour_order(), TABLE_ROOM; signals card_opened, fold_opened(from, by_hover)
CityFoldView (Scenes/UI/city_fold.tscn)   open(snapshot, from, by_hover), size_for(), place_beside(), is_near()
PlayerAreaView  %Tiles replaces %Summary; card_opened, fold_opened;  SeatPopup  %Production, %Science
TableView    fold() -> CityFoldView
```

Tests (`Tests/UI/city_tiles_test.gd`): the tile's band and its tap, every
face holding the band, the preview's picture and words, colour order, the
fit pinned in exact cases and checked as a property over 130 (fits, largest,
folds only at the floor), the slot rects, the fold's words and signals, the
fold panel's size, placing and closing, the table's wiring, and the totals in
the seat view. **Mutations: 30 of 30 caught**, two tests tightened first
(an exactly-fitting width, and a point just beside the button). 3815 checks.

### PL3c — tiles on the board — **built 2026-09-25**

Asked for by the owner the morning after PL3b, from Board Game Arena again:
"if they are only 1 symbol you should crop it to its icon and display on the
wonder board". Settled the same morning:

| | Decision |
|---|---|
| **The cut** | **The effect only**, tight around its icons; the chain symbols at the band's right are left out (the preview still shows the whole card) |
| **Where** | **BGA's layout**: brown and grey in a row above the board; every other colour in rows over the art, **right of** the board's own resource badge (first below it — moved, see below), above its stage slots |

**Each cut is measured from the art**, once, by `Tools/build_tile_regions.gd`,
into `Data/Cards/tile_regions.tres` (`TileRegions`, card id → `Rect2`). Per
row of a card's band the background is the row's **median** colour — the
icons cover less than half a row, and the median follows the band's shading,
which a sample from the left edge did not (the blue cards came out 190px wide);
a column is effect where 3 pixels differ from it by more than 0.30; 12px of
the card's darker border and everything right of x 250 (the chains) are left
out; the cut keeps the band's full height, so every icon is at one scale.
Tuned by eye on a sheet of all 80. A test measures six cards again and fails
if the file disagrees — rerun the tool when art changes.

**Tiles differ in width**, so `CityTiles` flows them into rows; the fit,
the floor and the fold are as in PL3b. Both rows are drawn at most 36px tall,
about BGA's size. The board's overlay (`WonderBoardView.overlay()`) keeps 22%
of the art clear at the top and 26% at the bottom, and takes no taps: a tap
between tiles opens the seat as before.

Measured in a real tree: boards grew where they were height-limited — at 3
players 695×337 (was 629×305), at tablet width 419×203 (was 353×171); the
same at 4–7, where the width limits them. Every tile inside its row, the board
row on the art and below the badge, at every table size and at tablet width.
The animation probe passes unchanged: flights land on the tiles.

Tests: `city_tiles_test` rewritten for cuts and flow — the cut is the file's,
narrow for one icon and long for four; every card has a full-height cut inside
its band; six measured afresh; flow, fit and fold pinned, and a property over
real cards; the overlay's margins; the two rows in `player_area_view_test`;
a resource card found by the table. **Mutations: 25 of 25 caught**, and the
two fallback lines again after `TileRegions` was made UI-free (2 of 2).

**Centred, and beside the badge** (the owner's playtest, 2026-09-25: "cropping
icon is horrible"). Two faults, both measured:

* **Icons low, some clipped at the bottom.** The faces were cut from scanned
  sheets, so each sits a few pixels higher or lower — its colour band starts
  anywhere from row 13 to 26 — and the fixed `BAND` (rows 31–110) cut the
  lowest icons off (Altar and Tavern reach rows 110–111, past its last, 109). Now
  each card's band is read down its left edge, where no icon is, less 10 rows
  for the name banner and 4 for the Greek key; the icons' rows are found as
  their columns were; the cut is `CardTile.CUT_HEIGHT` (78) tall, 6px wider
  than the icons each side and never narrower than tall — one icon is a
  square — with the icons in its middle both ways. Five cards are moved up
  to 2 source pixels off centre (under 1 on screen) to stay in their band;
  three (Bazar, Vineyard, Builders Guild), whose effects fill their band, get
  all of it, up to 84 tall, rather than lose their arrows' tips.
* **Tiles under the badge.** At 22% down, the first row of tiles touched or
  covered the badge, which hangs to about 23%. The overlay now starts **right
  of the badge** (19% across) and under the name plate (9% down), still 26%
  clear at the bottom — drawn on all 14 boards and checked by eye. The sky,
  where most boards have the least, is where the first row goes.

Tests: every cut is at least square and `CUT_HEIGHT` tall (86 at most),
above the picture; seven cards whose icons sit highest and lowest are
centred to a pixel, measured afresh; eight cards measured afresh match the
file; the margins pinned. **Mutations:
10 of 10 caught**, three only after the sample of cards measured afresh gained a narrow icon (Library) and a tall effect (Builders Guild) — none of the six had either.
3894 checks.

### PL4 — animation — **built 2026-09-25**

Settled with the owner 2026-09-25, before PL3b was asked for, and amended
for it:

| | Decision |
|---|---|
| **Your build** | **Onto your board**: the card flies from your hand and lands on its new tile (PL3b); a wonder stage lands on the stage's marker |
| **Your discard** | **To your coins**: the card flies to your coin count and fades as the count ticks up |
| **Opponents' new cards** | **Their new tile glows** for a moment; a strip glows at 5–7 players. (Chosen as "a small card on their board" — the tiles now show the card itself) |
| **Speeds** | *Normal* ~0.5 s a flight, *Fast* ~0.25 s — to be confirmed on screen |

**As built.** Two classes, as planned (docs/15, *Animation*):
`AnimationPlan` works out *what* a turn animates and *when*, from its events
and your coins either side of it — pure, so the suite checks every plan a
game would play; `TableAnimator`, a layer over the table and under every
prompt, finds *where* after the redraw and plays it. A picture over the
table, never a copy of it: the table is redrawn first; a flying card is its
art on the layer; the tile it goes to waits transparent; the coin count counts
up to what the snapshot set. **Any press, touch or key finishes everything at
once and still does what it was aimed at** — the layer ignores the pointer.
A card not from the hand (a dig, a seventh card) glows on arrival. The glow is
the theme's (`glow` on `ArtButton`). At an age's end the result rows appear
one by one; the sixth turn's flight plays under that screen. The settings
screen shows the speed now (`SHOWS_ANIMATION_SPEED`).

**Checked in a real tree** (`Logs/2026-09-25_animation-probe.gd`): at
*Normal* your card flies, its tile waits, two opponents' tiles glow, all over
in 1.16s (planned 1.15); at *Fast* in 0.67s; at *Off* nothing is made. A sale
flies to your coins, which read 3 as it leaves, 5 mid-way, 6 at the end. A
click finishes it all at once and the same click opens a hand card under it.
The age-end rows start hidden and all appear.

Tests (`Tests/UI/animation_test.gd`): *Off* plans nothing; each of your moves
and the opponents' flies or glows as decided and a sale by another leaves no
mark; the coins tick from the snapshots, after a sale's flight; *Fast* halves
every length; the rows' delays; a real turn from a `Match`; the landing
shape; every table lookup, a strip's, a folded card's, a real hand's; nothing
made out of a tree at the default speed; the glow in the theme. **Mutations:
25 of 26 caught** after three tests were tightened — a length where the
delay matters, a stage past the first, and **a real hand rather than a
finished game's empty one** (the trap CLAUDE.md §7.1 names). The one left is
equivalent: widening the stage lookup's upper bound only swaps a quiet null
for the same null with an engine error. 3865 checks.

**After the owner's answers, 2026-09-25.** Speeds and the age-end screen
kept as they are. Added: **the coin change floats up** ("+3", "−2") from your
coin count as it ticks (`TableAnimator.coin_change_text()`; mutations 2 of 2
caught). Fixed alongside: **the hover preview** filled the screen's height —
a real hover measured 528×1290, a wrapping label first laid out 1px wide; now
every line is given its width, 388×202, and the card is shown at 40% as the
owner asked (2 of 2 caught). And **the science symbols of choice are named on
the score screen** — the owner took the missing choice for a bug; the engine
always counted them the best way, and now `ScienceScorer.best_wildcards()`
reports the split, `ScoreBreakdown.science_choices` keeps it, and `ScoreView`
says it (9 of 9 caught).

Animations play **from the turn's events and the positions on screen**, and
the table's redraw from snapshots stays the truth: an animation is drawn
over the table and removed, never a second copy of the state. With speed
*off* nothing is created, which is also how the test suite runs.

### PL5 — audio — **built 2026-09-25**

**Needs from the owner before PL5:** the audio downloads (packs picked and
their licences checked together before the session), and **registering the
`AudioBus` autoload** in Project Settings → Globals — the one editor job in
this milestone. The music player needs a node that survives scene changes,
which is what an autoload is for (CLAUDE.md §6 names AudioBus as one).
**Both done**: Kenney Casino, RPG and UI Audio (CC0, licences beside them) and
a Pixabay track (free for commercial use — the owner, 2026-09-25); the
autoload registered by the owner the same day.

```gdscript
AudioBus  (autoload, Scripts/Autoload/)   play(cue, delay, volume_db), play_cues(), play_music(), click_on_press()
SoundSet  (Scripts/Resources/, Resources/Audio/sound_set.tres, Tools/build_sound_set.gd)   cue -> sounds, music
SoundPlan (Scripts/UI/)   cues(events, own_seat, coins_changed, speed) -> Array[Cue]   # pure
```

- **What is heard**: your card sliding out and placed as it lands (a wonder
  stage thuds instead), a sale's shove and its coins, coins that change,
  the others' building once a turn and quieter, a sword at an age's end,
  a click on every button, and the music from the first screen on, looping,
  never restarted by a scene change. Which file is which is in docs/15,
  *Audio*; each cue picks among a few so repeats do not grate.
- **In time with the animations**, at the player's speed; at *Off* sound
  still plays, only the landing, at once.
- **Volumes are PL3's** — the Music and Sound buses — so the sliders already
  work on real sound.
- **Every button clicks** by one hook in the autoload (`node_added`), not by
  each screen.

Checked in a real tree (`Logs/2026-09-25_audio-probe.gd`), on the registered
autoload: running; the music playing on the Music bus, looping, and playing
on through a scene change; a button clicking on the Sound bus; a cue 0.3s
away silent then heard; your build sliding at once and placed as it lands.
A headless launch logs "audio: ready, 7 cues". Headless, every sound played is
reported leaked at exit — the dummy audio driver's, not the game's (docs/15).

Tests (`Tests/UI/audio_test.gd`): every cue has sounds and there is the
owner's music; a cue picks among its own; every sound from a CC0 pack with its
licence beside it; each of your moves heard in time at *Normal*, *Fast* and
*Off*; the others once and quieter; the sword; a real turn; the autoload
registered on its script, silent in the suite and harmless there; a button
joined to the click once, anything else left alone. **Mutations: 11 of 12
caught.** The one left removes `play()`'s guard for a missing autoload: the
call then fails on a null, and a typed function that fails returns its
type's default -- `false`, what the guard returns. Nothing observable changes
but an engine error line, so it is equivalent, as PL4's stage bound was.
3924 checks.

---

## Open questions

- Should a finished game's score screen be reachable again from the menu?
  Not planned: the save is deleted when the game ends.
- ~~Keep the new-game screen's last choices (players, opponents) between
  games?~~ **Yes** — the owner, PL3; built.
