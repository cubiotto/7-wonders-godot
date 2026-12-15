# UI API index

Everything above Core: `Scripts/Autoload/`, `Scripts/Game/`, `Scripts/UI/`
and `Scenes/`. Signatures and contracts only — read this instead of opening
the source to recall a name.

[09-core-api.md](09-core-api.md) is the same thing for the rules engine, and
stays that way. The split is deliberate: 09 is 700 lines already, and a Core
question should not have to scroll past scene layout to get answered.

Milestone 5 is planned in [14-milestone-5-plan.md](14-milestone-5-plan.md).
Built so far: **sessions R to W** — a whole game is playable from the
menu; since V2 the cards and boards are drawn as art with every word one
tap away; since V3 a board opens its whole seat, large, and since V4 that
seat is a page that scrolls. Since W one theme dresses all of it; see
*The theme — session W*, at the end.

---

## `Logger` — `Scripts/Autoload/logger.gd`

```gdscript
enum Level { DEBUG, INFO, WARN, ERROR }

const LOG_DIR := "user://logs"
const SESSIONS_KEPT := 10
const SESSION_PREFIX := "7-wonders_"

static debug(message: String) -> void
static info(message: String) -> void
static warn(message: String) -> void
static error(message: String) -> void
static write(level: Level, message: String) -> void

static open_session(dir := LOG_DIR) -> bool
static close_session() -> void
static is_open() -> bool
static session_path() -> String        # "" when no session is open
static log_dir() -> String

static set_min_level(level: Level) -> void
static min_level() -> Level
static set_echo(enabled: bool) -> void  # also print to Godot's output
static is_echoing() -> bool

static level_name(level: Level) -> String            # "?" out of range
static format_entry(level, message, stamp) -> String
static prune(dir: String, keep: int) -> int          # returns files deleted
```

One file per session in `user://logs/`, named
`7-wonders_YYYY-MM-DD_HH-MM-SS.log`, oldest pruned to `SESSIONS_KEPT`. A line
is `[14:03:11] INFO   message` — the date is in the file name, so the line
carries only the time. Every entry is flushed as it is written, so a crash
keeps everything before it.

**Core does not call it.** `Scripts/Core/` returns an event list and the Game
layer logs it. `Tests/UI/logger_test.gd` enforces this by scanning Core's
source with comments stripped, because Core is allowed to *mention* the Logger
in a doc comment and `game_event.gd` correctly does.

### Four things about it that are not free choices

**It has no `class_name`.** A global class and an autoload of the same name is
a parse error — `Class "Logger" hides an autoload singleton`. The autoload
name is the one the game wants, so the `class_name` goes.

**Every member is static.** This is what makes it testable; see the next
section.

**Scripts reach it by `preload`, not by the autoload name:**

```gdscript
const Log := preload("res://Scripts/Autoload/logger.gd")
...
Log.info("main menu: ready")
```

Both forms work in a running game. Only this one compiles under `--script`.
It also means no script's *compilation* depends on an editor setting being
right: if the autoload were renamed or disabled, `Logger.info()` everywhere
would fail to parse, while the `preload` form binds to a path the test
runner's compile gate already checks.

**The autoload is registered as `LoggerGlobal`, not `Logger`** (the owner,
2026-09-23): Godot 4.7.2 has a built-in class named `Logger`, and the editor
refuses an autoload that shadows one. Since nothing names the autoload, the
name changes nothing but the entry in `project.godot`.

The autoload registration still earns its place — `_ready()` opens the session
at launch and `_exit_tree()` closes it — but nothing is broken without it,
because `write()` opens a session lazily if none is open.

**Pruning is by prefix, not by extension.** Godot puts its own `godot.log` in
`user://logs/` too. A prune that went by `.log` alone would let a file we did
not write take a slot from a session we did, and would delete any foreign log
sorting before ours.

---

## Testing code that is not Core

Suites live in `Tests/UI/`, are registered in `Tests/run_tests.gd` exactly
like Core suites, and use the same `t.check` / `t.section`. Three things about
the `--script` runner constrain how UI code can be tested, all verified
against 4.7.2 rather than assumed:

**Autoloads load, but their names do not exist.** The autoload node *is*
created under `root`. The autoload's *identifier* is not registered for the
script that `--script` starts, because that script is compiled first:
`Logger.info()` in a suite fails with `Identifier not found: Logger`. A script
`load()`ed later during the run *can* resolve it — so Game-layer scripts could
use the global name; they use `preload` anyway, for the reason above.

**`_ready()` does not run, and neither does `add_child()` make it.** During
`_initialize()` the SceneTree's own root window has not entered the tree yet
(`root.is_inside_tree()` is `false`), and readiness is not propagated until the
first iteration. To exercise a scene's `_ready()`:

```gdscript
var menu: Node = MENU_SCENE.instantiate()
menu.notification(Node.NOTIFICATION_READY)   # runs _ready, resolves @onready
```

**`is_node_ready()` stays false after that**, so it is the wrong guard for
"are my `@onready` references assigned yet". That flag is set by the tree when
it propagates readiness, not by the notification. A component that needs to
survive being filled before it is ready guards on the reference instead:

```gdscript
func _refresh() -> void:
    if _title == null:
        return
```

**A signal emitted by hand bypasses the control that would have blocked it.**
`button.pressed.emit()` fires even when the button is `disabled`, because
`disabled` stops *input* from reaching `pressed`. A test that presses that way
cannot tell a live button from a dead one; assert on `disabled` itself.

**A slider out of a tree does not emit `value_changed`** (verified on 4.7.2,
PL3). Setting `HSlider.value` changes the value and nothing else — the
handler never runs. A `CheckButton`'s `button_pressed` *does* emit
`toggled`, and `OptionButton.select()` never emits `item_selected`, in a tree
or out. So a test moves a slider by setting the value and then emitting
`value_changed` itself (`settings_test`'s `_drag()`), and a real-tree probe
checks that a real drag gets there.

**Out of a tree, `fit_child_in_rect()` does not take** (verified on 4.7.2,
PL3b): a container can hide and show its children headless, but where it puts
them stays at zero until a tree lays it out. So a container's placement is a
pure static function the tests check — `CardStack.card_rects()`,
`CityTiles.slot_rects()` — and a real-tree probe checks it is applied.

**A headless window never goes fullscreen.** The headless display server
keeps no window: `root.mode` reads back what was set only until the next
frame, and after that it reports *minimized* (1) whatever mode is set. So
fullscreen is checked on a `Window.new()` for the mode set, and by eye for
the screen itself.

**`Settings` is on a scratch file for the whole run.** `run_tests.gd`
removes `user://test_scratch/settings.cfg` and points `Settings.use_file()`
at it before the first suite, so a run starts from the defaults and never
reads or writes the player's `user://settings.cfg`. A test that needs the
defaults again calls `UiFixtures.fresh_settings()`, which refuses — returns
null, touching nothing — if `Settings` is somehow on the real file.

**A headless launch is worth doing anyway.** Two real defects in session R
were invisible to a green suite and obvious on the first run:

```bash
godot --headless --path <project> --quit-after 30 res://Scenes/Main/boot.tscn
```

then read the newest file in `user://logs/`.

### Measuring a real tree

Sizes exist only once a tree has laid out a frame, so layout is measured by a
throwaway probe rather than by the suite (backlog T1). Verified 2026-09-23:

- **`--script` takes an absolute path**, so a probe needs no file in
  `res://`. Keep it in the repo-root `Logs/`, which is git-ignored. It still
  sees every `class_name` in the project, test helpers included.
- **The headless window starts at 64×64**, and under `expand` that is a
  1920×1920 canvas — every height measured is wrong, and nothing warns. A size
  assigned in `_initialize()` does not survive to the first frame: assign
  `root.size` in the first `_process()`, then measure a few frames later.
- Override `_process(delta) -> bool` on the `SceneTree` script to step through
  set-ups a frame at a time, and `quit()` at the end, or the run hangs.
- **Real input is `root.push_input(event)`** — a mouse button press and
  release at a `position`, or an `InputEventKey` — and goes through the same
  routing a player's tap does: mouse filters, which control is on top,
  `_input` before `_gui_input`. That is how V2 checked the stacked cards and
  the popups; a hand-emitted `pressed` proves none of it.
- **Touch goes through `Input.parse_input_event()`**, not `push_input()`:
  that is where Godot turns a touch into mouse events
  (`emulate_mouse_from_touch`, on by default), as on a device. A finger tap
  works that way headless. **A finger drag cannot be judged headless** —
  `DisplayServer.is_touchscreen_available()` is false there — so touch
  scrolling waits for a device (session X).
- **A node on a scrolling page may be out of view**, and a click at its
  position then lands on nothing. Bring it in first with
  `ScrollContainer.ensure_control_visible()` and wait a frame — V4's probe
  reported two false failures until it did.
- **A probe that `await`s frames must own what it awaits on.** Calling a
  coroutine from `_process` returns at its first `await`; freeing the scene
  on the next line leaves it to resume on freed nodes, and 4.7.2 segfaults
  (exit 139) rather than erroring. Let the coroutine free the scene itself.

`Logs/2026-09-23_art-probe.gd` is the worked example: it lays `game.tscn` out
at each table size and prints the drawn size of every piece of art.

---

## `Boot` — `Scenes/Main/boot.tscn`, `Scripts/UI/boot.gd`

```gdscript
const MIN_WINDOW_SIZE := Vector2i(960, 540)
```

A bare `Control` with no children. It sets the window minimum size, fits the
UI to the screen (`ScreenFit`, below — handhelds and the PC simulation only),
puts the saved settings in force (`Settings`, *Settings — session PL3*: the
volumes, and fullscreen on a desktop — after the fit, so a simulated handheld
keeps its window), logs, and routes to the menu.

It exists because **4.7 has no project setting for a minimum window size**.
`display/window/size/` carries the viewport size, the mode and the resize
flags and nothing else; `Window.min_size` is runtime only. So something has to
assign it before the player can drag anything.

The scene change is deferred:

```gdscript
get_tree().change_scene_to_packed.call_deferred(MAIN_MENU)
```

Not a style preference. Calling it directly from `_ready()` makes the tree drop
the current scene while it is still adding this node, and 4.7.2 prints
`Parent node is busy adding/removing children` on every launch. The switch
happens either way, which is why only a real run catches it.

## `ScreenFit` — `Scripts/UI/screen_fit.gd` (session X1)

```gdscript
extends RefCounted                     # all static
const MM_PER_PX := 0.15                # one canvas pixel on a handheld's glass
const TABLET_MIN_WIDTH := 1100.0       # canvas widths where density changes
const DESKTOP_MIN_WIDTH := 1600.0
const SIMULATION_MAX_WINDOW := Vector2i(1600, 900)
class Screen: size: Vector2i, dpi: float

static parse_screen(args: PackedStringArray) -> Screen   # "--screen=WxH@DPI", else null
static canvas_width_for(screen: Screen) -> float         # width in mm / MM_PER_PX
static scale_for(window_size, base_size, canvas_width) -> float   # never below 1
static density_for(canvas_width: float) -> TableView.Density
static simulation_window(screen, limit: Vector2i) -> Vector2i
static apply(window: Window, canvas_width: float) -> void          # sets content_scale_factor
```

**On a handheld the UI is scaled by physical size**, so one canvas pixel is
`MM_PER_PX` on the glass, and **the canvas width is then the density**:
~1016 on a 6″ phone, ~1445 on a 10″ tablet. A desktop is never scaled — its
canvas never drops below 1920 — so a PC is always desktop density.

**Simulate a device on the PC** with a user argument after `--`:

```bash
godot --path 7-wonders res://Scenes/Main/boot.tscn -- --screen=2400x1080@400
```

The window opens in the screen's shape and gets that screen's canvas. It
checks layout, not legibility — a monitor is not a phone. A malformed
argument is ignored, so a typo runs as a desktop.

Measured on 4.7.2 (docs/14, *X1*): the canvas is the window's size, divided
by the stretch fitting the 1920×1080 base into it, divided by
`content_scale_factor`. `Boot` connects `apply` — static, bound to the window
and width — to `size_changed`, because the boot scene is freed a frame later
and the window outlives it; a static Callable still fires then. Headless
Godot reports 96 dpi and a 0×0 screen, so nothing may depend on those.

---

## `MainMenu` — `Scenes/Main/main_menu.tscn`, `Scripts/UI/main_menu.gd`

```
MainMenu (Control, full rect)
├── Background  (TextureRect, full rect, AtlasTexture, KEEP_ASPECT_COVERED)
├── Margins     (MarginContainer, 96/64)
    └── Columns (HBoxContainer)
        ├── Menu (PanelContainer, SHRINK_CENTER vertically)
        │   └── Items (VBoxContainer)
        │       ├── Title          (Label, %Title)
        │       ├── ContinueButton (Button, %ContinueButton, min 320x56) -- only while a save exists
        │       ├── NewGameButton  (Button, %NewGameButton, min 320x56)
        │       ├── OnlineButton   (Button, %OnlineButton, min 320x56) -- ON5, "Play Online"
        │       ├── SettingsButton (Button, %SettingsButton, min 320x56) -- PL3
        │       ├── QuitButton     (Button, %QuitButton, min 320x56)
        │       ├── Message        (Label, %Message) -- "could not be continued", once
        │       └── Confirm        (VBox, %Confirm) -- ConfirmText, %ConfirmNewGame, %KeepGame
        └── Spacer (Control, EXPAND_FILL)
└── Settings    (SettingsView, %Settings) -- PL3, over everything
```

```gdscript
var save_dir := SaveStore.DEFAULT_DIR   # the tests point it at a scratch folder
```

New Game goes to the new-game screen (session U) — straight there, or,
while a save exists, after the inline question in `%Confirm` (PL2).
*Continue* reads and restores the save and hands the `Match` to a
`GameController` by the same hand-made scene change the new-game screen uses;
a save that will not restore is removed and `%Message` says so. Exactly one
button is primary: *Continue* when shown, else New Game. Quit calls
`get_tree().quit()`. A test presses none that changes scene: they go through
`get_tree()`, which a node outside a tree does not have — *Continue* is
checked in a real tree instead (docs/16, *PL2*).

Grey-box, and enforced as such: `Tests/UI/main_menu_test.gd` reads the scene
file and fails if it contains `theme_override_colors/`,
`theme_override_fonts/` or `theme_override_styles/`, so session W can still
change the whole look from one theme resource. `theme_override_constants/` is
exempt — a MarginContainer's margins and a VBoxContainer's separation are
layout, and there is no other way to set them. The same test fails on
`position = Vector2(`, which keeps the layout in containers. Since W,
`theme_test` makes the same check, and more, for every scene and script.

### The background crop

The source is a **photograph of the retail box**: black border, gold-leaf
title, Repos Production logo, an `ANTOINE BAUZA` strip. None of it is edited —
an `AtlasTexture` region picks out the painting:

```gdscript
region = Rect2(34, 311, 960, 542)
filter_clip = true
```

`filter_clip` matters: without it, sampling at the region's edge can bleed in
the border pixels just outside it.

Measured off the image, not estimated, and re-checked against the image by the
test suite so replacing the artwork fails loudly:

| Landmark | Row |
|---|---|
| Last row of the title's `7` descender | **310** |
| First row of the Repos Production logo | **868** |
| Painting's left / right edge | x **34** / **994** |

That leaves a clean band of 557 rows, and 16:9 of the 960-wide painting is
540 — about 17 rows of slack in total. The region is near enough exactly 16:9
because it has to be.

**The menu draws its own title; the baked one is cropped out.** This was left
open in the plan, to decide with it on screen. It is not close. `COVER` on a
region taller than the window's aspect keeps 540 rows centred and cuts the
rest, so the whole painting at 16:9 shows the title **sliced through the
middle** — worse than no title. Keeping it whole needs a ~16:9 region around
the top of the painting, which throws away the statue, the harbour and the
lighthouse. Drawing our own also survives translation and can animate.

The region is checked at four window shapes — 1920×1080, 1280×960, 2400×1080
and 960×540 — because a narrow tall window crops *less* vertically and is
where the title creeps back in. A single desktop-shaped check would not have
caught the mutation that proved it.

---

## Components — `Scenes/Components/`

Grey-box pieces, built in session S and redrawn as art in V2. Each is *told*
what to show and never works anything out; each survives being filled before
it is ready; and each redraws by replacing, because all of them are redrawn
repeatedly during a game and appending is the defect they share.

**Since V2 the art is the information.** The card images are the printed
faces — cost down the top-left edge beside the card it chains from, the
effect along the top band, the name up the lower-left edge — and the boards
print the city, the resource and each stage's slot. So faces carry no words;
every word is in a large view one tap away (`CardDetailView`,
`WonderDetailView`, shown by `DetailPopup`); and sizes come from the space a
piece is given, with 48px the only fixed number.

### `CardView` — `card.tscn`, `Scripts/UI/card_view.gd`

```gdscript
extends Button

signal card_chosen(card: CardData)

const ASPECT := 20.0 / 31.0        # the printed 300x465, the real card (E6)
const TOUCH_FLOOR := 48.0
const MIN_SIZE := Vector2(48, 74.4) # the floor across, at the card's shape
const NATIVE_SIZE := Vector2(300, 465) # the file's size: never drawn larger (V4)
const DIM_COLOR := &"dim"         # the theme colour it dims by (W; was DIM, a literal)
const RESOURCE_NAMES   # indexed by Enums.ResourceType

show_card(card: CardData) -> void
set_playable(playable: bool, reason := Move.Status.LEGAL) -> void
set_picked(picked: bool) -> void,  is_picked() -> bool   # PickedArtButton: the card picked this turn (2026-10-25)
card() -> CardData
is_playable() -> bool
reason() -> Move.Status
static reason_text(status: Move.Status) -> String   # "" when legal
static cost_text(cost: CostData) -> String          # "Free", "1 coin, 3 Stone"
static resource_name(type: Enums.ResourceType) -> String
dim_color() -> Color                # the theme's ArtButton/dim
```

**Art and nothing else.** One full-rect `TextureRect` (`%Art`,
`EXPAND_IGNORE_SIZE`, `KEEP_ASPECT_CENTERED`, `mouse_filter = IGNORE`); the
name, cost and why-not labels of sessions S–V are gone, and the tests fail
if a `Label` comes back. Its size is its parent's business — a `CardStack`,
or a fixed size in the dig prompt's scrolling row.

**Unplayable is not unpickable, and the button is never disabled.** Every card
in hand can be discarded for three coins and most can go under the wonder, so
"cannot be built" is information, not a veto. Disabling it would put those
moves out of reach. This is the rule the class exists to protect and the one
the tests guard hardest. An unplayable card is **dimmed** instead —
`modulate` on the art, not the button, and darkened rather than faded, so it
still reads as a card over a grey-box button.

It does not compute affordability. `MoveValidator` already did, with the
seat's production pools, trade rates and coins; a second opinion here would be
a second set of rules to keep in step.

`RESOURCE_NAMES` is checked against `Enums.ResourceType` entry by entry,
because that enum's order is load-bearing in Core — several
`PackedInt32Array` buffers are indexed by it — and a table that drifted would
mislabel every cost on screen without failing anywhere else.

### `CardStack` — `Scripts/UI/card_stack.gd`

```gdscript
extends Container
@export var vertical := false
@export var visible_fraction := 1.0   # of each card but the last, along the axis
@export var gap := 8.0
@export var centered := true
@export var grow_to_width := false    # vertical: ask for the height the width needs (V4)
static step_for(card_length, fraction, spacing) -> float     # never under 48
static card_rects(count, space: Vector2, vertical, fraction, spacing, centered) -> Array[Rect2]
```

Cards at their printed shape (20:31), as large as the space allows, in a row (the hand: fraction 1,
gap 8) or an overlapping stack (a city colour: fraction 0.25, gap 0). Every
card shows at least 48px of itself along the axis, so each can be tapped on
its own; in a cramped stack the cards shrink before the bands do. Later
children lie on top, and each starts below the band of the one before, so a
tap on a band reaches its own card — checked with real pointer events.

**Never past the art's own size (V4).** However much room there is, a card
is at most `CardView.NATIVE_SIZE`, 300×465 — larger, the art goes soft; the
owner chose sharp at the file's size over filling the space. **On a page
that scrolls, a stack can grow to its width**: `grow_to_width` makes its
minimum height the one that lets its cards be as wide as the column (to
that cap), re-asked on `NOTIFICATION_RESIZED`; its minimum *width* stays
the floor, so the column can still narrow. The seat view's city uses it.

**The arithmetic is `card_rects()`, pure and static**, so it is tested
without a tree; sorting is one `fit_child_in_rect()` per child. Its minimum
size is the smallest legal layout: one `CardView.MIN_SIZE` card plus a 48px
step per further card. Verified on 4.7.2 before relying on it: **a
Container's script `_get_minimum_size()` is honoured** — unlike a Button's,
which is ignored (see `PlayerStripView`) — and `fit_child_in_rect()` in
`NOTIFICATION_SORT_CHILDREN` places the children.

### `CardDetailView` — `card_detail.tscn`, `Scripts/UI/card_detail_view.gd`

```gdscript
extends HBoxContainer
signal move_chosen(move: Move)
const ART_SIZE := Vector2(360, 558)       # 1.2x the printed card
const ACTION_MIN_SIZE := Vector2(160, 56)
show_card(card: CardData, moves: Array[Move] = [], trade: TradeChoices = null) -> void   # none: information only
card() -> CardData,  moves() -> Array[Move]
const SHORT_NOTE                          # what "short" means, under the actions
static action_label(move) -> String       # "Build (pay 2)", "Wonder stage: short of 1 Papyrus"
static shortfall_text(amounts) -> String  # "1 Stone, 2 Papyrus"
static names_a_shortfall(moves) -> bool
static effect_lines(card) -> PackedStringArray   # distinct descriptions, in order
static chain_text(chain_from) -> String   # "Free if you have built Altar"
static leads_text(chains_to) -> String    # "Makes free later: Pantheon"
```

One card, large: the art, `%Title`, `%Cost` ("Cost: 1 coin"), `%Chain` and
`%Leads` (hidden when empty), `%Effects` (a label per sentence), and
`%Actions` — a button per move, refused ones disabled with their reason —
shown only when it is handed moves. One scene for both uses, in the detail
popup and inside the seventh-card prompt. `action_label()` and
`ACTION_MIN_SIZE` moved here from `HandView`, with the action row.

Its buttons are cleared with `remove_child()` + `queue_free()`: an action's
press can redraw the view while that button is still emitting.

**A refusal says what is short (V3)** when Core can name it —
`CostPlan.shortfall`, docs/09 — and then `%Note` under the actions says what
"short" means: nobody in reach makes enough, so coins cannot help. Otherwise
the generic reason stays. Asked for after the owner's playtest, where
"Not enough resources" hid that no neighbour made Papyrus.

### `WonderBoardView` — `wonder_board.tscn`, `Scripts/UI/wonder_board_view.gd`

```gdscript
extends VBoxContainer

signal wonder_chosen(wonder: WonderData)
const BUILT_ICON := &"stage_built"   # theme icons (W; were the marks "[x]" and "[ ]")
const UNBUILT_ICON := &"stage_open"
const DEFAULT_RATIO := 1000.0 / 482.0
const MIN_SIZE := Vector2(100, 48)

show_wonder(wonder: WonderData, built_count: int) -> void
wonder() -> WonderData
built_count() -> int
static side_text(side: Enums.WonderSide) -> String
static stage_icon(built: bool) -> StringName
static stage_text(built: bool) -> String   # "Built" / "Not built", the tooltip
static ratio_of(wonder) -> float          # the art's own width / height
stage_marker(stage) -> Control            # PL4: 1-based; null past either end
overlay() -> MarginContainer              # PL3c: over the art, badge and stage slots clear, takes no taps
static overlay_margins(art_size) -> Array[int]   # [left, top, right, bottom]: OVERLAY_LEFT 19% (right of the badge), OVERLAY_TOP 9% (under the name plate), OVERLAY_RIGHT 2%, OVERLAY_BOTTOM 26%
```

```
WonderBoard (VBoxContainer, EXPAND_FILL both ways)
├── Frame  (AspectRatioContainer %Frame, STRETCH_FIT, ratio from the art)
│   └── Tap (Button %Tap, min 100x48)
│       └── Art (TextureRect %Art, full rect, IGNORE)
└── Stages (HBoxContainer %Stages — one ThemeIcon per stage, since W)
```

The art fills its slot at its own shape (the files are 1000 × 480–485) and
the whole board is one tap target; a tap on an empty board asks for nothing.
The name, the side and "Produces" moved to `WonderDetailView`. **The markers
sit in a row under the art, not over the printed slots**: the slots are not
spread alike — Rhodes B's two take the left two-thirds, Giza B's four the
whole width, three-stage boards even thirds — so a marker over its slot would
need a position table per board. Checked on the art, 2026-09-23.

Takes a `WonderData` and a plain count, not a `WonderProgress` — the count is
all it needs, and taking the number keeps live Core state out of a scene
script's hands.

**Stage count is 2, 3 or 4 and is never assumed.** Rhodes B has two, Giza B
has four, the other eleven have three — so anything hard-coded to three is
right most of the time and wrong exactly where it matters. The markers are
built from `stage_count()` at display time, and every counting assertion in
the tests runs against all three boards.

A `built_count` past either end is harmless: the row is always exactly
`stage_count()` long, so the worst it can do is mark every stage or none. A
`clampi` was written here and then removed — the loop bounds already made it
unreachable, which a mutation showed by surviving.

### `WonderDetailView` — `wonder_detail.tscn`, `Scripts/UI/wonder_detail_view.gd`

```gdscript
extends VBoxContainer
const STAGE_COLUMNS := 4                  # stage, cost, effect, built
const EFFECT_WIDTH := 640.0
show_wonder(wonder, built_count) -> void,  wonder(),  built_count()
static title_text(wonder) -> String       # "The Pyramids of Giza, side B"
static produces_text(wonder) -> String    # "The board produces 1 Stone each turn."
static stage_row(wonder, index, built_count) -> PackedStringArray
```

The board large, its name and side, what it produces, and a `GridContainer`
row per stage — built from `stage_count()`, tested on two-, three- and
four-stage boards. Information only. `WonderData.city_name` is the wonder's
full name, so that is what the title shows. **A column since V4**, for the
seat view's scrolling page: `%Art` at its file's own size and centred
(`EXPAND_KEEP_SIZE`, `STRETCH_KEEP_CENTERED`, `SHRINK_CENTER` — 1000×483,
100%), never stretched to the row, which the owner chose for sharpness; then
`%Effects`, a `PanelContainer` zone holding the title, what the board makes
and the stage table. (V3 had it as a row, the art filling what the words
left.)

### `DetailPopup` — `Scenes/UI/detail_popup.tscn`, `Scripts/UI/detail_popup.gd`

```gdscript
extends Control
signal move_chosen(move: Move)
signal closed
open_card(card: CardData, moves: Array[Move] = [], trade: TradeChoices = null) -> void
close() -> void                   # idempotent; one signal
is_open() -> bool
card() -> CardData                # null unless open
```

The large view of **a card** over the table (`%Card`, a `CardDetailView`).
Closes exactly as `SeatPopup` does — tap outside, Close, `ui_cancel`, never
the pointer moving away — and closing plays nothing, which is how a player
backs out of a card. **An action closes the popup, then passes the move
on**, so no popup is left over the table the move redraws. In V2 it showed a
board too; since V3 a board opens the seat view instead.

It is the table's last child, after the seat view, so a card opened from
inside the seat view draws on top, and a tap outside closes only it.
**`ui_cancel` reaches it first too, verified with real key events**: `_input`
runs from the last node backwards, and it marks the event handled, so Escape
over two popups closes the top one and a second Escape the other.

### `TokenRowView` — `token_row.tscn`, `Scripts/UI/token_row_view.gd`

```gdscript
extends HBoxContainer

show_tokens(tokens: Array[int]) -> void
tokens() -> Array[int]          # a copy
total() -> int                  # may be negative
# %Total is an IconCount beside a laurel since W; its tooltip "Conflict tokens: +3"
static token_text(value: int) -> String   # "+3", "-1", "0"
```

Conflict tokens are plain ints on `PlayerState.conflict_tokens` — +1, +3 or +5
by age, -1 for a defeat — so there is nothing to look up and no token resource
to load. `Data/Tokens/` is empty on purpose.

**Totals are shown signed.** A seat that lost every fight is at -6, and an
unsigned defeat reads as a win.

It copies the array in and out. `PlayerState.conflict_tokens` is live and the
AI clones positions, so holding the caller's array would let the row change
under itself.

---

## Seats and the table — session T

### `SeatSnapshot` — `Scripts/Game/seat_snapshot.gd`

```gdscript
extends RefCounted

seat, left_seat, right_seat: int
wonder: WonderData,  stages_built: int,  coins: int,  shields: int
conflict_tokens: Array[int]
structures: Array[CardData]            # build order
color_counts: PackedInt32Array         # by Enums.CardColor
science: PackedInt32Array              # by Enums.ScienceSymbol, fixed only
science_wildcards: int
production: PackedInt32Array           # by Enums.ResourceType, every turn (V3)
production_choices: Array[PackedInt32Array]   # each either-or producer's options
player_name: String                    # online: the player's name, "Easy AI" for an AI; "" in single-player (ON5)
score: ScoreBreakdown                  # Scorer.score_seat(): the points if the game ended now; null if made by hand

static of(state: GameState, seat: int) -> SeatSnapshot
static of_all(state: GameState) -> Array[SeatSnapshot]    # seat order
city_name() -> String
display_name() -> String               # player_name, else the city
name_and_city() -> String              # "Lan (The Colossus of Rhodes)" online, the city alone offline
points() -> int                        # score.total(), 0 without a score
card_count() -> int
structures_of(color: Enums.CardColor) -> Array[CardData]
```

**The Game layer's copy of one seat — the only thing a scene script is
handed.** `GameState` and `PlayerState` are live and the AI rolls them
forward, so the bridge copies a seat out and the UI never holds Core state.
Every array is copied both ways; only the immutable `CardData` and
`WonderData` are shared.

**It reads Core and decides nothing.** Shields come from
`PlayerState.shields()`, colour counts from `City.count_of_color()`, and the
neighbours from `GameState.left_of()` / `right_of()` — never re-derived. The
direction is the one that matters: seating is clockwise, so a left neighbour
is the next seat *up*, and getting that backwards would put the player you
trade with on the wrong side of the screen while every count still looked
right.

**Science is counted here and cross-checked against the scorer.** The
snapshot counts symbols from `PlayerState.all_effects()` — the wonder grants
them too — and the tests feed those counts to `ScienceScorer.score()` and
demand `Scorer`'s own science column back, for every seat of ten finished
games. Seats that copied a guild are left out: the copy is chosen at scoring
time, so a copied Scientists Guild is a symbol the seat never holds in play.

**Production is Core's own pool, copied (V3).** `production` and
`production_choices` come from `PlayerState.production_own()` — the board's
resource, brown and grey cards, and the yellow cards and wonder stages only
the owner may use — so the summary under a board is exactly what the cost
resolver will let that seat build with. Checked against the pool for every
seat of two finished games.

**Points so far are Core's scorer, run now (2026-10-11).** Asked for by the
owner: every seat's points shown while the game is played. `score` is
`Scorer.score_seat()` on the live state — the same scorer the score screen
uses, so at the end of Age III it *is* the final score, and before that it
is the scorer's answer for the position: war counts the tokens taken so far,
treasury the coins now, a symbol of choice the best way. Nothing is
re-derived. Checked column by column against the scorer for every seat of
ten finished games, and to be a copy like the rest. All of it is public — a
city, its coins and tokens are on the table — so `SeatView` sends every
seat's, and `Protocol.VERSION` went to 3 for it.

### `DisplayNames` — `Scripts/UI/display_names.gd`

```gdscript
const COLOR_NAMES     # by Enums.CardColor
const SCIENCE_NAMES   # by Enums.ScienceSymbol
const WILDCARD_NAME := "Any"
static color_name(color) -> String      # "?" out of range
static science_name(symbol) -> String
static count_text(count, singular, plural) -> String   # "1 coin", "0 coins"
static card_title(id: StringName) -> String   # "altar" -> "Altar"; an unknown id as itself
static effect_lines(effects: Array[CardEffect]) -> PackedStringArray   # distinct, in order
static points_words(points) -> String   # "23 points if the game ended now" -- a crown's tooltip
static score_columns_text(score) -> String   # "Military 3, Treasury 2, ...", the score screen's columns
```

Resource names are still on `CardView`, which had them first.
`card_title()` reads every card once, on first use, through
`DeckBuilder.load_all_cards()`. `effect_lines()` exists because a card or
stage with several effects stores the whole sentence on each — Rhodes B's
stages carry theirs three times — and the large views show each once. The
sentences themselves are worded for the player by the card generator; see
docs/08.

### `PlayerAreaView` — `Scenes/Game/player_area.tscn`

```gdscript
extends PanelContainer
signal seat_opened(seat: int)          # the board was tapped
signal card_opened(card: CardData)     # a tile was tapped (PL3b)
signal fold_opened(seat: int, from: Control, by_hover: bool)   # its "+N ▸"
show_seat(snapshot: SeatSnapshot, caption := "") -> void
snapshot() -> SeatSnapshot
caption() -> String
tiles() -> CityTiles                   # the row over the board's art (PL3c)
resources() -> CityTiles               # %Resources: brown and grey, above the board
tile_for(card) -> Control              # in whichever row holds it; null if not built here
const TABLE_TILE_HEIGHT := 36.0        # both rows' tallest tile
static production_text(production, choices) -> String   # "Wood 2, Stone 1, Clay/Ore 1"
static caption_line(caption, snapshot) -> String   # online: the caption, then the city (the heading being the name)
static show_points(counter: IconCount, snapshot) -> void   # the crown and its total, here, on a strip and in the seat view
```

One seat on the table: header (city, coins, shields, and the points so far beside a crown), then `%Resources` —
the brown and grey cards as `CityTiles`, one row, 36px — then the
`WonderBoardView` as large as the slot allows, **with every other card's tile
laid over its art** (a `CityTiles` this script makes and puts on the board's
`overlay()`, right of its resource badge and above its stage slots). Board Game
Arena's layout, the owner's choice (PL3c). Nothing is under the board any
more, so the board took that height back. **Since PL3b the three summary
lines are gone** (`%Colours`, `%Production`, `%Science`): the tiles show each
card, and the totals moved to the seat view. A tap on the board — anywhere
between tiles too — sends `seat_opened`, the same signal a strip sends.

Production is per turn because resources are never stockpiled in 7 Wonders —
each producer makes its resource again every turn. Either-or producers read
by what they offer, like ones counted together: "Clay/Ore 2". The words are
made here and shown by `SeatPopup`.

### `CityView` — `Scripts/UI/city_view.gd`

```gdscript
extends HBoxContainer
signal card_opened(card: CardData)
const CITY_BAND := 0.25
@export var grow_to_width := false          # passed to every stack (V4)
show_city(snapshot: SeatSnapshot) -> void    # null clears
snapshot() -> SeatSnapshot
static stack_title(count) -> String          # "3 cards"
```

A seat's city as one **stack of card art** per colour in enum order — brown
and grey first, as the physical game is laid out, because production is what
a neighbour looks at before buying. Each stack is a vertical `CardStack`
(column `Brown`, child `Stack`), cards overlapping so only each one's top
quarter shows — where the name and effect are printed, about
116px of the 465, measured on the Academy and the Decorators Guild (E6) — headed by its count.
Empty colours get no stack; the stacks share the width equally. Every card
opens large on a tap, and none is dimmed or disabled — a built card is not a
refusal. Built in V2 inside `PlayerAreaView`, moved out whole in V3 for the
seat view. It has no `@onready` references, so it is used by `new()` or as a
plain node with the script — no scene of its own.

### `PlayerStripView` — `Scenes/Game/player_strip.tscn`

```gdscript
extends Button
signal seat_opened(seat: int)
const MIN_HEIGHT := 56.0
show_seat(snapshot: SeatSnapshot, caption := "") -> void
seat() -> int
static stages_text(built, total) -> String          # "Wonder 1/2"
static science_text(counts, wildcards) -> String    # every symbol, even at 0
static colors_text(counts) -> String                # held colours only
```

One seat in two lines, its points so far beside a crown after the shields. A tap emits the seat and nothing more; the table
decides what opening means. It is never disabled.

**It sets its own `custom_minimum_size` from its content**, and this is the
one fix in session T that no suite guards (see *Headless tests cannot see
layout*, below). A Button is not a Container, so the rows anchored inside it
never count towards its minimum size. Laying out a real seven-player table
showed the strip reporting 8px across, being squeezed to 632px while its text
needed up to 905, and drawing over both neighbours. Overriding
`_get_minimum_size()` does **not** fix it — on a Button, 4.7.2 ignores a
script's override — so `_refresh()` copies the content's width into
`custom_minimum_size`. The city name and the colour counts may be cut short
with an ellipsis; everything else is kept. The full detail is a tap away,
which is the plan's rule for whatever does not fit.

`CardView` and the board's `%Tap` have the same Button-over-anchored-content
shape, and since V2 each holds only art, which needs no room of its own:
their sizes come from the container they sit in, with an explicit floor.

### `SeatPopup` — `Scenes/UI/seat_popup.tscn`

```gdscript
extends Control
signal closed
signal card_opened(card: CardData)                      # a card in its city
const SCREEN_SHARE := 0.8
open(snapshot: SeatSnapshot, caption := "") -> void   # replaces if already open
close() -> void                                       # idempotent; one signal
is_open() -> bool
seat() -> int                                         # -1 before any open
snapshot() -> SeatSnapshot
static title_text(snapshot, caption) -> String        # "Left neighbour: The Pyramids of Giza"
static score_text(score) -> String                     # "Points if the game ended now: 23 (Military 3, ...)"; "" without
```

```
SeatPopup (Control, full rect, STOP)
└── Panel (PanelContainer %Panel, anchors 0.1–0.9 both ways, STOP)
    └── Rows
        ├── Header: %Title, %Coins, %Shields, %Points (the crown), %Tokens (TokenRowView), %Close
        └── %Scroll (ScrollContainer, up and down only)
            └── %Page
                ├── %Wonder (WonderDetailView — the board at file size, then the effects zone)
                ├── Totals: %Score (the points by column), %Production ("Makes each turn: …"), %Science — moved here from the table in PL3b
                └── %City   (CityView, grow_to_width — the stacks)
```

**A page that scrolls (V4)**, asked for by the owner: under a fixed header,
the board at its file's own size, the effects zone under it, and the city
under that, its stacks as tall as their width needs — so every card is
drawn at 300×465, its file's size, and every band shows its 116px. A
different seat, or one reopened, starts at the top; a refresh while open
(a turn resolving) keeps the place. The mouse wheel and the scrollbar scroll
it, checked in a real tree; **a finger drag could not be judged** — headless
Godot reports no touchscreen — and is on session X's device list.

**The seat view (V3).** Opened by a tap on any wonder board and on any
compact strip — one way to look at any seat — over about 80% of the screen:
anchors, not pixels, so it is 80% of whatever the table is (1510×826 at
1920×1080, the table being the screen less the status line). It holds what
the table leaves out: the board at size with its stages, the tokens, the
city. A card in the city opens the card view over it.

Closes on a tap outside the panel, the Close button (120×56), or
`ui_cancel`. Never on the pointer moving away. **"Outside" is mouse filters,
not geometry:** the full-screen root STOPs and the panel STOPs — so a tap
reaches the root only if it missed the panel. It
closes on the *press*, not the release: the strip that opened it fires on
release, so a popup that closed on release would shut on the very tap that
opened it.

**The wheel is not a tap (V4).** To Godot a wheel turn is a mouse-button
press, and a page scrolled to its end passes it on up; both popups close only
when `is_tap()` says so. Found by the owner: scrolling past the end closed
the seat view.

### `TableView` — `Scenes/Game/table.tscn`

```gdscript
extends Control
enum Mode { FULL, COMPACT }
enum Density { DESKTOP, TABLET, PHONE }
enum Relation { OWN, LEFT, RIGHT, DISTANT }
const FULL_TABLE_MAX_PLAYERS := 4

show_table(seats: Array[SeatSnapshot], own_seat: int) -> void
show_decisions(states: Dictionary) -> void   # seat -> DecisionMark.State, kept through redraws (2026-10-25)
decision_of(seat) -> DecisionMark.State      # as drawn; NONE off the table
hand() -> HandView
detail() -> DetailPopup
set_trade(trade: TradeChoices) -> void   # PL2b: whom the hand's moves pay, for the card view
fold() -> CityFoldView                    # PL3b: a seat's whole city, from its "+N ▸"
seat_view() -> SeatPopup
set_density(density: Density) -> void
density() -> Density
own_seat() -> int
mode_of(seat: int) -> Mode

static opponents_in_order(seats, own_seat) -> Array[int]   # left neighbour first
static relation_of(seat: int, own: SeatSnapshot) -> Relation
static mode_for(relation, player_count, density) -> Mode   # the whole policy
static caption_for(relation) -> String
```

Your seat in full along the bottom; the others across the top, left to right
as they sit — left neighbour at the left edge, right neighbour at the right,
the far side between. The order walks `left_seat` links, so it is Core's.
Consecutive compact seats share a column, so at five to seven the distant
players stack up between two full neighbours. A redraw replaces everything;
an open popup stays open and is refreshed with its seat's new snapshot.

**`mode_for()` is the policy** — your own seat always full; at phone density
every opponent a strip; otherwise both neighbours full, and distant seats full
at three or four players and strips at five to seven. It is an assumption
about two lines in docs/14 that disagree; the owner confirmed it 2026-09-24.

**Density is an input.** The table is told, by `GameController`, which reads
it from its viewport's width through `ScreenFit.density_for()` — at start
and whenever the window is resized. That reading means something only
because `ScreenFit` scales handhelds by physical size (X1); before that,
canvas width could not tell a phone from a desktop (docs/14, *Three
densities*).

**It is where the taps land.** A card tapped in the hand opens in
`detail()` with its moves, and an action there goes back through
`HandView.choose()`. A board tapped anywhere, or a strip, opens that seat in
`seat_view()`; a card tapped in the seat view's city opens in `detail()`
with none, over it (V3). Signals up: the area, strip and seat view emit, the
table opens.

**The screen is shared, not packed (V2).** The opponents' row and the bottom
row each take half the height; along the bottom your seat takes one part and
the hand two (`size_flags_stretch_ratio = 2`). Before V2 every piece sat at
its minimum size and most of the screen was empty; now each fills its share
and draws its art to fit. Measured at 1920×1080 in docs/14, *V2*.

### Test helpers — `Tests/Helpers/`

```gdscript
UiReady                      # readies a subtree children-first, each node once
    make_ready(node: Node) -> void
UiFixtures
    static fresh_state(count: int) -> GameState                 # start of game
    static finished_state(count: int, seed: int) -> GameState   # random seats
```

**Composite scenes need `UiReady`, not one notification.** A hand-sent
`NOTIFICATION_READY` reaches only the node it is sent to, so the board and
tokens inside a PlayerAreaView would stay un-readied and draw nothing.
`UiReady` walks children first, the tree's own order, and readies each node
exactly once however often it is called — so after `show_table()` adds seats,
calling it again readies only the new ones, and no `_ready()` runs twice and
trips over a connection it already made.

**A node drawn inside another node's `_ready()` is missed by that walk.**
`UiReady` visits children before parents, so when a seat readied by the walk
draws its city in its own `_ready()`, those new cards are added after the
walk went by them and are not readied — a press on one does nothing. Call
`make_ready()` again; it readies only what is new. Same for anything drawn
after the first readying (a hand's cards after `show_options()`). A real tree
readies nodes as they are added, so this is the harness only.

**Headless tests cannot see layout.** A Label outside a tree measures 0×0, so
no `--script` test can assert that anything fits — a test written to guard the
strip fix above failed its own precondition ("the rows can be measured here,
0px") and was removed rather than left to pass vacuously. The defect was found,
and the fix verified, by running a scene headless in a *real* tree:
`godot --headless --path <project> <scene>.tscn`, the scene's script awaiting
two `process_frame`s before measuring. Nothing in the suite guards it yet —
see backlog item T1.

---

## The game — session U

### `Match` — `Scripts/Game/match.gd`

```gdscript
extends RefCounted
enum Phase { AWAITING_MOVE, AWAITING_SEVENTH, AWAITING_DIG, FINISHED }
enum Proxy { TIMEOUT, STAND_IN }             # ON1: how act_for() decides for a seat
const LAST_AGE := 3
const THE_HUMAN := -1                        # ON1: the seat argument's default -- the only human
const STAND_IN_LEVEL := AiPlayer.Difficulty.MEDIUM

static create(count, human_seat, levels: Array, seed_value) -> Match   # null if not allowed
static create_table(count, human_seats: Array, levels, seed_value) -> Match   # ON1; null: none, repeated, off the table
static wonders_for(count, seed_value) -> Array[WonderData]            # the arena's draw
const WONDER_IDS: Array[String]       # ON2: every board side; the only ids ViewCodec looks up

phase() -> Phase,  player_count(),  seed_value(),  age(),  turn()
human_seat() -> int                 # the only human seat; -1 on a table of several
human_seats() -> Array[int]         # ON1: lowest first
waiting_on() -> Array[int]          # ON1: human seats owing a decision now, lowest first
pick_of(seat := THE_HUMAN) -> Move     # the seat's pick this turn, still changeable; null before one, after the turn, and for another seat
levels() -> Array                   # every seat's difficulty, as created
decisions() -> Array[Dictionary]    # every human seat's accepted decisions -- see SavedGame (PL1, ON1)
snapshots() -> Array[SeatSnapshot]
hand_of(seat) -> Array[CardData]    # ON2: a copy of any hand -- SeatView decides who sees it
human_options(seat := THE_HUMAN) -> Array[Move]      # every card x every action, legal or not
ways_to_pay(move: Move, seat := THE_HUMAN) -> Array[Move] # PL2b: every way to pay for one option, most to the left first
free_build_notice(seat := THE_HUMAN) -> String       # Olympia Night's free turn, in words; "" otherwise
seventh_card() -> CardData          # while AWAITING_SEVENTH
seventh_seat() -> int               # ON1: its human seat while AWAITING_SEVENTH, else -1
seventh_options() -> Array[Move]    # while AWAITING_SEVENTH -- see session V
pending_dig() -> PendingFreeBuild   # while AWAITING_DIG; .seat is whose
standings() -> Standings            # once FINISHED, else null
state() -> GameState                # tests and diagnostics only; never mutate

submit(move: Move, seat := THE_HUMAN) -> TurnReport
complete_seventh(move: Move, seat := THE_HUMAN) -> TurnReport    # null leaves the card
complete_dig(card: CardData, seat := THE_HUMAN) -> TurnReport    # null declines
act_for(seat, how: Proxy) -> TurnReport       # ON1: the decision the seat owes, made for it

# Leaders expansion (LD7a). Phase gains AWAITING_DRAFT, AWAITING_RECRUIT,
# AWAITING_EXTRA_RECRUIT, AWAITING_BURIAL, at the end of the enum.
static create_table(count, human_seats, levels, seed_value, leaders_on = false) -> Match
static wonders_for(count, seed_value, leaders_on = false)   # + LEADERS_WONDER_IDS when on
const LEADERS_WONDER_IDS: Array[String]       # roma_a/b, abusimbel_a/b
leaders_on() -> bool
draft_hand(seat := THE_HUMAN) -> Array[LeaderData]       # while AWAITING_DRAFT
recruit_options(seat := THE_HUMAN) -> Array[LeaderMove]  # while AWAITING_RECRUIT; every leader x action
extra_recruit_options(seat := THE_HUMAN) -> Array[LeaderMove]  # while that seat owes Roma's extra recruit; each hand leader as a recruit (LD8a)
draft_pick(leader, seat := THE_HUMAN) -> TurnReport      # the last human pick resolves the round
recruit(move: LeaderMove, seat := THE_HUMAN) -> TurnReport   # the last resolves the turn
complete_extra_recruit(leader, seat := THE_HUMAN) -> TurnReport   # Roma Night; null declines
complete_burial(leader, seat := THE_HUMAN) -> TurnReport  # Abu Simbel; required
```

**Leaders (LD7a).** A Leaders game starts in the draft. Each round, the
humans pick in any order and may change their pick. The last pick resolves
the round, and every AI seat chooses then (`LeaderAi`). After the fourth
round Age I is dealt.

- **The recruitment turn.** Each age starts with one. Turn 1's budget opens
  for it and again for the turn itself, as the arena plays it. Only a seat
  holding a leader is waited on, and a recruitment no human holds a leader
  for is played at once.
- **One queue after any turn.** Every dig, then Roma's extra recruits, then
  Abu Simbel's burials, in the arena's order. An AI's is settled at once; a
  human's stops the loop in its phase. Solomon recruited as an extra recruit
  digs at once, ahead of the rest.
- **Helper.** The leader parts (the `LeaderAi`s, the picks, the options) are
  in `MatchLeaders`. Each seat's `LeaderAi` shares its `AiPlayer`'s
  generator, as the arena's does.
- **`act_for`** covers the four new decisions. The timer keeps or sells the
  leftmost leader, declines the extra recruit, and buries the leftmost
  recruited leader. The stand-in asks the seat's Medium `LeaderAi`.
- **The decisions** are recorded with `SavedGame`'s new `draft_decision`,
  `recruit_decision`, `extra_recruit_decision` and `burial_decision`.
  Replaying them is LD7b.
- **`leaders_match_test`** holds a Leaders `Match` to
  `AiArena.play(..., true)` move for move:
  - one human at every table size;
  - every seat human;
  - games searched until a human has really taken an extra recruit and
    buried a leader;
  - the stand-in for every seat.

**Several human seats (session ON1).** Every call a human makes takes the
seat last. Left out, it means `THE_HUMAN`, the only human seat -- so
single-player code reads exactly as it did. **On a table of several humans a
call without a seat is refused**: no options, no ways to pay, the move
rejected. A forgotten argument can never show one player another's hand. An
AI seat, or a seat off the table, is refused the same way.

- **Picks are collected.** `submit(move, seat)` before the last human pick
  only sets the pick aside: the report is `ok` with no events, and
  `waiting_on()` loses that seat. A seat may pick again until the turn
  resolves, and the last pick counts (the owner's decision, 2026-09-25,
  as Board Game Arena does). The last pick resolves the turn, and every AI
  seat chooses then. Nothing changes the position while picks are
  collected, so the order they arrive in cannot matter, and the tests
  make them in reverse seat order to prove it. **Online the re-pick was
  never reachable until 2026-10-25**: `SavedGame.play()`, which every pick
  from the network goes through, refused a move from a seat not in
  `waiting_on()` -- "seat 0 owes no move". It now takes one from any
  person's seat while a move is awaited, and `Match.submit()` replaces the
  earlier pick. A save holds only the pick that was played, so replay is
  unchanged. See *Who has picked, and changing a pick*.
- **A pick is checked on arrival**: `MoveValidator.check()` against the
  seat's own hand, coins and chosen payment. One seat's bad move is
  refused alone, and never gets as far as the resolver, where it would
  reject everyone's picks. (Until ON1 a move that only *claimed* to be
  legal was turned down by the resolver instead. Nothing was changed
  either way, and single-player behaves the same.)
- **The seventh card and the dig belong to their seat.** `waiting_on()` is
  that one seat, and `complete_seventh` or `complete_dig` from any other
  seat, or with no seat on a table of several, is refused.
- **`act_for(seat, how)`** makes the decision the seat owes through the
  call the seat would have made, so it is checked and recorded like its
  own. `TIMEOUT` sells the leftmost card in the hand (`hand[0]`, the order
  `HandView` draws), sells the seventh card, and declines a dig.
  `STAND_IN` asks the seat's own `AiPlayer` at Medium. That AI's generator
  is `seed * 1000 + seat`, the one the arena gives the seat, so a game
  where every human is stood in for *is* the arena's. Refused when the
  seat owes nothing.
- **The stand-in's generator is not saved.** A restored game's stand-in
  starts afresh, so its later Medium slips fall differently from the ones
  an unbroken game would have had. Replay is unaffected, because what it
  did is in the decisions. Left that way by the owner's choice,
  2026-09-25.

`submit()` took a second argument for the seventh card until session V; it
is now asked for in a phase of its own. See *The prompts — session V*.

**The turn loop from docs/14, turned inside out.** `AiArena` plays a game
in one call; a person has to be asked, so the loop is a state machine that
stops wherever the human owes a decision. It is a `RefCounted`, not a node,
so everything in it plays headless.

**`begin_turn()` runs when a turn *starts*,** before the human is asked,
because the human's options are read off the budget it opens.

**`human_options()` order is a contract:** hand order, each card's **build
first**, then wonder stage and discard. `HandView` groups by it. A build an
Olympia waiver pays for is the same single build, flagged `uses_free_build`
and labelled "Build for free" (E4).

**A refused move changes nothing** — the resolver is all or nothing — and
the human is asked again.

**It is the arena, move for move.** Same board draw, same deal from
`GameState.rng`, same per-seat generator (`seed * 1000 + seat`) for each AI.
`match_test` drives the human seat with an AI and demands `AiArena.play()`'s
result exactly — coins, every city, tokens, scores, the discard pile — for
every seat as the human at every table size, plus four games found by search
in which the human really digs and really plays Babylon B's seventh card.
That comparison covers the turn order in one go. Two things it needed to be
able to fail:

- **Parity must count the awkward paths, not infer them.** The first version
  checked that the human had *sat at* Halicarnassus and Babylon B. A mutation
  that silently declined every human dig still passed: sitting there is not
  being offered a dig. It now counts real offers.
- **The human must be driven at Medium, not Hard.** Babylon B's second stage
  scores nothing, so a Hard seat all but never builds it and never reaches
  the seventh card — 400 seeds searched, none. Medium slips, and the slip
  builds it. Driving at Medium means the driver must also draw on the arena's
  generator for that seat, or the two games part at the first slip.

**`match_table_test` holds a table to the same oracle (ON1).** It plays every
table size with every seat human, two seeds each, plus the four path games,
each seat driven by the AI the arena would seat there. The picks are made in
reverse seat order. It then plays them again through `act_for(STAND_IN)`,
this time at tables that mix humans and AI. A human dig and a human seventh
card are counted, as above. Both files compare with
`AiArena.difference(expected, actual)` (`Tests/Helpers/ai_arena.gd`): ""
when every seat's coins, stages, tokens, city and score and the discard
pile agree, otherwise the first difference.

### `SavedGame` — `Scripts/Game/saved_game.gd` (session PL1)

```gdscript
extends RefCounted
const FORMAT := 4                            # 4 since LD7b: "leaders", and the leader decisions
const NO_LEADERS_FORMAT := 3                 # still read, as a game without Leaders
const ONE_HUMAN_FORMAT := 2                  # still read: one human_seat, decisions without a seat
var format, player_count, human_seats: Array[int], levels: Array, seed_value
var decisions: Array[Dictionary],  error: String
var leaders_on: bool                         # LD7b

static of(game: Match) -> SavedGame
static move_decision(seat, move) / seventh_decision(seat, card, move) / dig_decision(seat, card) -> Dictionary
to_dict() -> Dictionary                      # always FORMAT
static from_dict(data: Variant) -> SavedGame # null if not a save; format 2 read as 3
restore() -> Match                           # null, reason in `error`, if it does not replay
static apply(game: Match, decision) -> String   # ON2: plays one decision, or says why not -- replay and network alike
static play(game: Match, decision) -> TurnReport  # ON3: the same, handing back the step's report and events
```

A game as its table, seed and the humans' decisions. `restore()` replays
them into a fresh `Match` (`create_table`), checking every step, and refuses
a save that no longer fits the game it replays into. `Match` records the
decisions itself as each is accepted. Contract, shapes and why: docs/16,
*PL1*.

**Format 3 (ON1).** `human_seat` became `human_seats`, and every decision
carries a `"seat"`. The replay checks that seat too: a move for a seat that
owes none, a dig or seventh card for a seat that isn't holding it, or a
decision naming no seat is refused. **A turn's moves are recorded when it
resolves, in seat order**, whatever order the picks came in, so one game
always saves the same way. A pick in a turn that hasn't resolved isn't
saved, and its seat is asked again after a restore. **A format 2 save is
still read**: its `human_seat` becomes the list, and that seat goes on
every decision. Single-player replays exactly as before, so no old save
is lost. `format` says which format was read, and `to_dict()` always
writes 3. Format 1 is still refused.

**Format 4 (LD7b).**
- **The flag.** A save carries `"leaders"`, true or false. A format 4 save
  without it, or with anything else there, is refused.
- **Format 3** is read as a game without Leaders, which every format 3 game
  was.
- **The leader decisions** (draft, recruit, extra recruit, burial) are
  shaped and replayed by `LeaderDecisions` (`Scripts/Game/leader_decisions.gd`).
  `SavedGame.play()` hands it any decision of those kinds, so a save and a
  pick over the network are checked by one path, as for cards.
- **A leader is stored by id**, and an action by name. A stage built with a
  leader carries `pay`, which must match the cheapest way. Choosing the
  seller for a leader's stage would widen this (LD8).
- **`leaders_save_test`** rebuilds every step of searched Leaders games from
  their JSON. In those games a human drafts, recruits, takes Roma's extra
  recruit and buries.

### `LeaderDecisions` — `Scripts/Game/leader_decisions.gd` (LD7b)

```gdscript
const KIND_DRAFT, KIND_RECRUIT, KIND_EXTRA_RECRUIT, KIND_BURIAL, KINDS
static draft(seat, leader) / recruit(seat, move: LeaderMove) / extra_recruit(seat, leader_or_null)
       / burial(seat, leader) -> Dictionary
static play(game: Match, decision, seat) -> TurnReport   # refused, with why, if it does not fit
```

### `SaveStore` — `Scripts/Game/save_store.gd` (session PL2)

```gdscript
extends RefCounted                   # all static
const DEFAULT_DIR := "user://saves",  FILE_NAME := "current.json",  TEMP_SUFFIX := ".tmp"
path(dir := DEFAULT_DIR) -> String
exists(dir := DEFAULT_DIR) -> bool
write(saved: SavedGame, dir := DEFAULT_DIR) -> bool   # beside the old one, renamed over it
read(dir := DEFAULT_DIR) -> SavedGame                 # null: none, damaged, or another format
delete(dir := DEFAULT_DIR) -> void
```

The one saved game. Every function takes the folder, so the tests use
scratch folders under `user://test_scratch/` and never touch the player's.
`read()` accepts formats 2 and 3, as `from_dict()` does.
`read()` parses with `JSON.parse()`, not `parse_string()`, so a damaged file
is an error code rather than an engine error on every launch. Why, and the
rename verified on Windows: docs/16, *PL2*.

### `TurnReport`, `MatchSetup` — `Scripts/Game/`

```gdscript
TurnReport
    ok: bool,  errors: Array[String],  events: Array[GameEvent]
    age_ended: int                   # 0, or the age this step closed
    is_finished: bool,  is_awaiting_dig: bool
    static rejected(reasons) -> TurnReport

MatchSetup
    player_count := 4,  human_seat := 0,  difficulty := MEDIUM
    seed_value := -1                 # -1: picked when the game starts
    levels() -> Array                # one difficulty for every seat, for now
    resolved_seed() -> int           # picks with randi(), in the Game layer
    create() -> Match
```

### `GameController` — `Scenes/Game/game.tscn`, `Scripts/Game/game_controller.gd`

```gdscript
extends Control
configure(setup: MatchSetup) -> void    # before entering the tree
signal replaced(next: GameController)  # 2026-10-26: *Play again*, or a rematch begun online, hands over to a new screen
const PLAY_AGAIN := "Play again",  REMATCH := "Rematch"
resume(game_in_progress: Match) -> void # instead: carries on a restored game (PL2)
var save_dir := ""                      # "" saves nothing; the menu and new-game screen set SaveStore.DEFAULT_DIR
game() -> Match
static status_text(age, turn) -> String                   # "Age II, turn 3 of 6"
```

Holds one `Match` and nothing of its own: draws the table, listens to the
hand and the prompts, submits, logs every event and the seed, redraws, and
decides which screen goes on top. Since PL3 the top-right *Menu* button
(was *Main menu*) opens `GameMenuView` — *Settings*, *Main menu* — and the
`SettingsView` is the game's last child, over everything. Not an autoload. From session V it asks the
human every question the rules ask; in U it answered the dig and the seventh
card itself, and the ranked result was a plain list — see *The prompts*.

**The top bar (2026-10-26)**, beside the status line: *Scores*, *Chains*,
*Menu*. **Chains** opens the rules book straight on its Chains page, from
any moment of the game — the owner asked for "a quick access to Chain
information"; the same page is under *Menu* → *Rules* too. **Scores** is for
looking at the finished table ("let players review the board after the
game is finish"): the score screen's *Look at the table* puts the score
away, every board still opens its seat view — with its points the final
score — and *Scores* brings the score back. It shows only once the game is
over, while neither the score nor an age's end is up
(`_show_scores_button()`, on every redraw, so a finished game reopened offers
it too).

### `HandView` — `Scenes/Game/hand.tscn`, `Scripts/UI/hand_view.gd`

```gdscript
extends VBoxContainer
signal move_chosen(move: Move)
signal card_opened(card: CardData, moves: Array[Move])   # a card was tapped
show_options(options: Array[Move], pick: Move = null) -> void   # empty: nothing to pick; pick: framed, and may change
pick() -> Move                               # the pick shown, or null
options() -> Array[Move]
selected_card() -> CardData                  # the card last tapped
selected_moves() -> Array[Move]
select(index: int) -> void                   # what a card tap does: emits card_opened
choose(move: Move) -> void                   # emits move_chosen, if the move was offered
static group_by_card(options) -> Array       # one group per card HELD
static build_standing(group) -> Move
static prompt_text(has_cards, pick) -> String   # "Your pick: Altar, Build -- tap a card to change it"
static picked_group(groups, pick) -> int    # the first group holding the pick's card; -1
static same_moves(a, b) -> bool              # same decisions and standings, in order; 2026-11-29
```

**The same hand again changes nothing** (2026-11-29, the owner's report of
clicks that did not take): online, every other seat's pick redraws the
screen, and `RemoteMatch.human_options()` decodes fresh `Move` objects each
time. Rebuilt, the hand dropped the moves a card open large still held, so
`choose()` ignored its buttons, and a tap landing mid-rebuild was lost.
`show_options()` now returns at once when `same_moves()` says the options
and the pick are the same (`SavedGame.move_decision()` and `status`).

Two taps, card then action, never one: every card can at least be
discarded, so one tap cannot know what was meant, and a mis-tap on a phone
could not be taken back. **Since V2 the second tap is in the large view**:
the row is art only, in a `CardStack` (`%Cards`), and a tap asks for the
card to be opened with its moves; the table opens `DetailPopup`, and the
action pressed there comes back through `choose()`, which refuses any move
this hand did not offer — so a stale popup cannot play a card no longer held.
`move_chosen` is unchanged, so `GameController` did not change at all. One
card on screen per card *held* — two copies of one card are one `CardData`
and still two cards. `action_label()` and `ACTION_MIN_SIZE` moved to
`CardDetailView`.

It lives in the table, beside your own seat (`TableView.hand()`), because the
table is the screen: own seat and hand side by side need about 1460px of the
1920 with a full seven-card hand, where stacked they would not fit in 1080.

**It clears with `queue_free()`, unlike every other component,** and this is
the one real defect U found. Pressing an action makes the controller redraw
the hand while that button's `pressed` is still being emitted, and Godot will
not free an object mid-emission: *"Attempted to free a locked object
(calling or emitting)"*. Headless tests never hit it — they emit signals by
hand — so it only showed when a whole game was played in a real tree.
Selecting a card also redraws only the action row, so the tapped card is
never replaced from under its own signal.

`queue_free()` does work in a `--script` run: it queues on the SceneTree,
which exists there, and frees at the end of the frame. The other components
free outright only because nothing frees them mid-signal.

### The new-game screen — `Scenes/Main/new_game.tscn`, `Scripts/UI/new_game_screen.gd`

Players (3–7) and one difficulty for every opponent; `setup()` returns the
`MatchSetup`, and `game_for(setup)` the `GameController` it starts —
configured, and saving to the real save (PL2). **Since PL3 it opens on the
last game's choices** (`Settings.players`, `Settings.difficulty`; four
against Medium until a game has been started), and `game_for()` remembers
them — there, not on *Start*, so a test can check it.
Start configures that screen *before* it enters the tree, so it changes scene by hand —
add to root, set `current_scene`, free itself — deferred, as boot's is. Back
and the result screen's Main menu `load()` the menu by path rather than
preloading it: the menu preloads this screen, and preloading back would be a
cycle.

docs/14 also asks for a difficulty per seat and an optional seed. `Match`
supports both already; only this screen would change.

**A Leaders switch** (LD8a): *Play the expansion*, `%Leaders`, sets
`MatchSetup.leaders`, which `create()` hands to `Match.create_table()`. It is
remembered as the other choices are (`Settings.leaders`, `[new_game] leaders`,
off until a game is started with it).

### Checked in a real tree

Menu → New Game → seven players → Start → eighteen turns through the hand's
real buttons → result, headless in a real tree, with no engine errors. At
1920×1080 the seven-player table's bottom row — own seat and a hand of six —
needs 1302px across; the whole screen fits.

---

## The prompts — session V

Every question the rules ask a player outside the normal turn, and the two
screens that close an age and the game. All four are **modal**: they cover
the table (root `mouse_filter = STOP`, so nothing under them can be touched),
and none is dismissed by a tap outside it — each is a question the game is
waiting on, and a stray tap must not answer it. That is the difference from
`SeatPopup`, which only shows information and so does close on a tap outside.

What goes on top, and when, is `GameController`'s whole remaining job:

| Screen | Opens | Because |
|---|---|---|
| Seventh card | the moment the sixth turn's first card is chosen | the resolver takes both at once |
| Dig | once the turn that earned it has resolved | cards discarded that very turn are on offer |
| Age end | after the sixth turn resolves | over a table already holding the next hand |
| Score | when Age III's end is dismissed | |

**Olympia's waivers need no prompt.** They are not questions asked outside the
turn: they pay for the build the player is already choosing, automatically, so
the build is simply labelled "Build for free" (E4; in the 1st edition it was a
separate action, session U).

### Babylon Night's seventh card, in `Match`

**Since E4 (2026-09-24) it is a turn of its own**, as the 2nd edition says:
played after every seat's sixth card and after the sixth turn's digs.
`submit()` on a sixth turn resolves it like any other; the Babylon seat keeps
its leftover. Then `Match` calls `GameState.begin_turn()` for the extra turn
and either lets the AI seat `choose()` and `TurnResolver.resolve_seventh()`
it, or stops in `AWAITING_SEVENTH` for the human. `seventh_options()` is
judged by a validator on that very position -- the sixth turn's income
spendable, the neighbours' sixth-turn builds for sale -- so there is nothing
to second-guess. `complete_seventh()` refuses an illegal move and keeps
waiting; `null` leaves the card, discarded for nothing. The age ends after it.

(In the 1st edition the card was taken *with* the sixth turn, and V had to
resolve the turn on a copy to judge the offer; that trap, and the
FINISHING_CASE game found to catch it, went with the rule.)

**Tested against its turn.** For every first card the human could play at a
decision point, every offer is taken in a fresh replay: a legal offer must be
played, a refused one refused with the loop still waiting. Cases are found by
search (`[7, 2, 2]`, Age I; `[6, 2, 2]`, all three actions legal).

### `TurnReport`

```gdscript
is_awaiting_seventh: bool     # new in V; the others as in U
```

### `SeventhPromptView` — `Scenes/UI/seventh_prompt.tscn`

```gdscript
extends Control
signal seventh_chosen(move: Move)    # null = leave the card
open(options: Array[Move], trade: TradeChoices = null) -> void,  close(),  is_open(),  options()
```

Shows the one card large through a `CardDetailView` (`%Detail`) with its
actions, so a refused action looks and explains itself exactly as it does in
the hand — and, since the card face has no words, so the player can read
what the card is before deciding. Until V2 it borrowed a `HandView`. "Leave it" is
offered because the stage says the player *may* play the card; its button
says "discarded, no coins", because selling it would pay three and a neutral
label would hide that.

### `DigPromptView` — `Scenes/UI/dig_prompt.tscn`

```gdscript
extends Control
signal dig_chosen(card: CardData)    # null = take nothing
open(options: Array[CardData]) -> void,  close(),  is_open()
options() -> Array[CardData],  selected_card() -> CardData,  select(index)
const CARD_SIZE := Vector2(240, 372),  FACE_GAP := 24   # 2026-11-01, was 140x217
static prompt_for(card) -> String    # "Build Temple for free? Grants 3 VP at the end of the game."
```

The cards on offer — `PendingFreeBuild.options`, already filtered by Core —
in a horizontally scrolling row, because the pile can be long. A scrolling
row cannot size cards from its space — the space is as long as the pile — so
they take `CARD_SIZE`, card-shaped, inside the row's height. The face has no words, so
the prompt line names the picked card *and says what it does*. A card, then
Build: one mis-tap must not spend the stage. Take nothing is always there.
Build's handler refuses on its own when nothing is picked, as well as being
disabled, because a hand-emitted press gets past `disabled`.

### `LeaderPromptView` — `Scenes/UI/leader_prompt.tscn` (LD8a)

```gdscript
extends Control
signal leader_chosen(leader: LeaderData)   # DRAFT, EXTRA (null = nobody), BURIAL
signal recruit_chosen(move: LeaderMove)    # RECRUIT
signal table_requested                     # *Look at the table*, 2026-11-02
enum Mode { DRAFT, RECRUIT, EXTRA, BURIAL, LOOK }   # LOOK: 2026-11-01
open(mode, leaders: Array[LeaderData], options: Array[LeaderMove] = []) -> void
close(),  show_again(),  view_table_button() -> Button
is_open(),  mode(),  leaders(),  selected_leader(),  select(index)
buttons() -> Array[Button],  moves_for(leader) -> Array[LeaderMove]
const CARD_SIZE := Vector2(240, 372),  FACE_GAP := 24   # 2026-11-01, was 140x217
static title_for(mode) -> String,  effect_text(leader) -> String,  action_label(move) -> String
static option_keys(options: Array[LeaderMove]) -> Array   # options as plain values; 2026-11-29
```

The Leaders expansion's four questions in one prompt, built like
`DigPromptView`: the leaders as art in a scrolling row, a tap selects one,
its effect in words on the prompt line, and the buttons under it. RECRUIT
reads its leaders from `options` (`Match.recruit_options()`); one leader
alone is selected already. Its buttons are one per action — *Recruit (n
coins)*, *Wonder stage*, *Sell for 3 coins* — and one `Match` refuses is
shown disabled with `CardView.reason_text()` after " -- ", as the hand shows
a card it cannot build. EXTRA reads its leaders from
`Match.extra_recruit_options()` the same way, so a leader the seat cannot pay
for is refused on its button, with why; and it always offers *Recruit nobody*
(the extra recruit may be declined; docs/19). Like Build in the dig prompt, Keep, Bury
and Recruit refuse on their own when nothing is selected.

**Larger, centred, framed** (2026-11-01, after the owner's screenshot): the
faces are 240×372, 80% of their 300×465, centred in the row, `FACE_GAP` apart
inside a `%Room` margin — a face's gilt frame (`CardView.VARIATION`) is drawn
outside it, so it needs the room or the scroll clips it — and the selected
one wears the hand's picked frame (`CardView.PICKED_VARIATION`).

**LOOK** (2026-11-01, the owner's ask): only a look, with one *Close* button
that shuts it, and no signal. `GameController` holds a second instance,
`%LeaderHand`, behind `%LeaderPrompt`, opened by the top bar's
`%LeadersButton` — *Leaders (n)*, shown while the human seat holds leaders
not yet played (`leader_hand_of()`) and the game is not over. A question
the rules ask puts the look away (`_show_leaders_button()`, on every
redraw); it is never the question prompt, which `_show_leader_prompt()`
closes whenever nothing is asked.

**Look at the table** (2026-11-02, the owner's ask): every question (not
LOOK) has *Look at the table* at the left of its buttons (`%ViewTable`, in a
`Footer` row beside `%Buttons`, so `buttons()` still holds only the answers).
It closes the prompt and emits `table_requested`; `GameController` sets
`_leader_prompt_away`, so `_show_leader_prompt()` keeps it closed on every
redraw, and shows the top bar's `%LeaderChoiceButton`, *Back to leaders*,
which calls `show_again()` — the same question, the same leader selected.
The boards open their seat views meanwhile, and *Leaders (n)* works. The
flag clears when the question is no longer this seat's (answered, or online
the timer answered it).

**A redraw keeps the question as it is** (2026-11-29, the owner's report):
online, another seat's draft pick redraws the screen, which opened the prompt
afresh, dropping the leader being read and rebuilding the buttons under a
tap. `open()` on the question already open, with equal `option_keys()` (and
the same leaders, for DRAFT and BURIAL), now does nothing; a changed one
still holding the selected leader keeps it selected.

`GameController` opens it from `_refresh()` whenever the phase is a leader
phase and `waiting_on()` holds the human seat, and closes it otherwise: the
draft hand (`draft_hand()`), the recruit options, Roma's extra recruit
options, and Abu Simbel's burial from the seat's recruited
leaders. The status line says *Choosing leaders -- n to go*, *-- recruiting
leaders*, *-- Roma recruits* or *-- Abu Simbel buries*.

### Leaders on the table (LD8b)

```gdscript
# LeaderTile -- Scripts/UI/leader_tile.gd, a Button built in code
signal leader_chosen(leader: LeaderData)
const CUT := Rect2(45, 30, 210, 82)
show_leader(leader),  leader(),  art() -> TextureRect
static aspect() -> float,  tile_texture(leader) -> AtlasTexture,  tooltip_for(leader) -> String

# PlayerAreaView          signal leader_opened(leader);  leader_tiles() -> Array[LeaderTile]
# SeatPopup               signal leader_opened(leader);  leader_faces() -> Array[Button]
#                         const LEADER_SIZE := Vector2(200, 310);  static buried_text(count) -> String
# CardDetailView          show_leader(leader),  leader(),  static leader_cost_text(leader) -> String
# DetailPopup             open_leader(leader),  leader()
# ScoreView               open(standings, seats, human, with_leaders := false)
#                         static titles(with_leaders := false),  row_values(score, with_leaders := false)
#                         const LEADERS_TITLE := "Leaders"
```

- **A recruited leader is a tile**, as a built card is (`CardTile`). Every
  leader prints its effect in the same place, icons centred on the pale strip
  under its name, so one cut, `LeaderTile.CUT`, serves all 34 (checked on a
  sheet of their strips; `Logs/leader_strips.png`, not committed). No
  measuring tool, unlike the cards'.
- **On the board** they sit in a row of their own under the name, as tall as
  the city's tiles, in the order recruited, hidden while the seat has none:
  a game without Leaders looks exactly as before. *Settled in LD8b*: a row
  of its own rather than inside the heading, where four leaders would crowd
  out the name on a neighbour's narrower board.
- **In the seat view** they are art, `LEADER_SIZE`, in a flowing row above the
  city, and a line says how many lie buried under Abu Simbel -- never which,
  since a buried leader is face down (`SeatSnapshot.buried_count`).
- **A tap opens the large view** from either: `leader_opened` goes up to
  `TableView`, which opens the detail popup on the leader --
  `CardDetailView.show_leader()`: its face, name, cost and words, no actions,
  since a leader is chosen in the prompt and never here.
- **The score screen** gains the Leaders column before the total when the
  game has Leaders (`GameController` passes `Match.leaders_on()`); the seat
  view's points line names leader points when there are any
  (`DisplayNames.score_columns_text()`).
- **`WonderDetailView.produces_text()`** says nothing about a resource for a
  board that produces none, and adds the board's own effects in words: Roma.

### `AgeEndView` — `Scenes/UI/age_end.tscn`

```gdscript
extends Control
signal dismissed
const COLUMN_TITLES      # City, Against left, Against right, Tokens
open(age, events: Array[GameEvent], seats: Array[SeatSnapshot], human) -> void
static conflicts_of(events) -> Array[GameEvent]
static token_between(conflicts, seat, other) -> Variant    # null: no such fight
static outcome_text(token) -> String                       # "Won +3", "Lost -1", "Draw"
```

One row per seat, its result against the left and against the right, and
the tokens it now holds: each seat fights both neighbours separately, so a
seat can lose on one side and win on the other in the same age. Takes a whole
turn's events and keeps only `CONFLICT_RESOLVED`. A missing result shows "?"
rather than posing as a draw.

### `NoticeView` — `Scenes/UI/notice.tscn`

```gdscript
extends Control
signal dismissed
open(heading: String, text: String) -> void     # safe before ready
close(),  is_open() -> bool,  text() -> String
```

A message read before choosing, dismissed with OK; modal like the prompts.
The game screen opens it once per turn on which `Match.free_build_notice()`
says something — Olympia Night's first and sixth turns, which the owner
asked to be told because the free build is lost if the card is not built
(E4). It sits under the age-end screen, so an age that ends into a free
first turn shows the war first and the notice after it.

### `ScoreView` — `Scenes/UI/score.tscn`

```gdscript
extends Control
signal menu_requested
signal table_requested               # *Look at the table* pressed: the score has closed (2026-10-26)
signal again_requested               # *Play again* or *Rematch* pressed (2026-10-26)
const COLUMN_TITLES      # place, City, the seven columns, Total
open(standings: Standings, seats: Array[SeatSnapshot], human) -> void
close() -> void                      # *Look at the table* (2026-10-26); the game screen's *Scores* opens it again
static headline(standings, seats, human) -> String   # "You win!", "... wins", shared
static row_values(score: ScoreBreakdown) -> Array[int]
static choices_text(standings, seats, human) -> String   # %Choices: what each seat's science symbols of choice counted as
static symbol_count_text(count, symbol) -> String       # "a Gear", "2 Compasses"
const REMATCH_ASKED := "Asked for a rematch"
offer_again(label, waiting := false) -> void,  again_button() -> Button   # "Play again" / "Rematch"; "" hides (2026-10-26)
show_rematch(text) -> void                             # the line under it; "" hides
static rematch_text(seats, own) -> String              # "Ready for a rematch: you. Waiting for Lan. An AI takes Kai's seat."
```

The seven columns in the rulebook's order — military, treasury, wonders,
civilian, science, commercial, guilds (docs/04) — which is also
`ScoreBreakdown`'s. Nothing is added up here: totals are
`ScoreBreakdown.total()`, winners are `Standings.winners`, which already
applies the coins tie-break and reports a shared win rather than inventing a
third rule. Winners are starred. Replaces U's plain result list.

**The science symbols of choice are named** (asked for by the owner
2026-09-25, who took the missing choice for a bug): the Scientists Guild and
Babylon's stage are counted the best way at scoring, by search (docs/09),
and `%Choices` under the table says how — "Your symbol of choice counted as
a Gear." — from `ScoreBreakdown.science_choices`, one line a seat that had
any. No popup: it could only ever let a player pick worse.

### Checked in a real tree

Three whole games headless, every prompt answered through its own buttons —
the human at Halicarnassus (a dig), at Babylon B twice (the seventh card) —
each played to the score screen with no engine errors. At 1920×1080 the
largest panel is the score's, 1023×351; the dig prompt with its scrolling row
is 960×343.

---

## Whom to buy from — session PL2b

Asked for by the owner 2026-09-24. When a move buys resources: **one way to
pay** (one seller, or one split) → a line under its button in the card view,
"You will pay 2 coins to The Pyramids of Giza (left)."; **two or more** (both
neighbours sell) → the button's line says a choice follows, and pressing it
opens `TradePromptView`. The Core side — `CostResolver.every_plan()`,
`MoveValidator.ways_to_pay()`, a submitted plan honoured — is in docs/09.

### `TradeChoices` — `Scripts/UI/trade_choices.gd`

```gdscript
extends RefCounted
const CHOICE_NOTICE                    # the line when a choice follows
_init(game: Match)                     # one per game screen; reads the live Match
ways(move) -> Array[Move]              # Match.ways_to_pay()
has_choice(move) -> bool               # two ways or more
notice(move) -> String                 # the line under the button, or ""
payees_text(plan) -> String            # "2 coins to X (left) and 1 coin to Y (right)"
way_text(way) -> String                # a line per neighbour, "..., for 1 Wood", and the bank's
side_name(side) -> String              # "The Colossus of Rhodes (right)"
```

Neighbours are named by `SeatSnapshot.city_name()`, as on their boards. It
is in `Scripts/UI/` because it words things with `CardView` and
`DisplayNames`; the Game layer may not reach up to them.

### `TradePromptView` — `Scenes/UI/trade_prompt.tscn`

```gdscript
extends Control
signal way_chosen(move: Move)
signal cancelled                       # Back: nothing is played
const WAY_MIN_SIZE := Vector2(560, 64)
open(ways: Array[Move], trade: TradeChoices) -> void,  close(),  is_open(),  ways()
static body_text(move) -> String       # "For Marketplace, both neighbours sell ..."
```

Modal, like the other prompts: a button per way (`%Ways`), most to the left
first, and *Back*. It is a child of the game screen after the seventh-card
prompt, so it opens over it.

**The flow is the controller's.** `GameController` asks `TradeChoices` when
the hand's `move_chosen` or the seventh prompt's `seventh_chosen` arrives:
with a choice it opens the prompt and plays nothing; the way chosen is
submitted, or plays the seventh card, whichever is waiting. The seventh
prompt stays open under it, so *Back* returns to it. The card view needs the
same `TradeChoices` for its lines: the controller hands it to the table
(`set_trade()`), which passes it into `DetailPopup.open_card()`, and to the
seventh prompt's `open()`.

**Test drivers must answer it.** A test that plays games through the screen
by pressing actions now meets the prompt; `game_controller_test` presses the
way that pays as the driver's own plan does, so a game found by search stays
that game. And the card view's `%Actions` now holds labels between the
buttons — anything walking it must skip what is not a `Button`.

## Settings — session PL3

The contract and the owner's four answers are in docs/16, *PL3*.

### `Settings` — `Scripts/UI/settings.gd`

```gdscript
extends RefCounted                     # not an autoload, not a node
const DEFAULT_PATH := "user://settings.cfg"
const MUSIC_BUS := &"Music",  SOUND_BUS := &"Sound"
enum AnimationSpeed { OFF, NORMAL, FAST }
const DEFAULT_MUSIC_VOLUME := 0.6,  DEFAULT_SOUND_VOLUME := 0.8
const DEFAULT_ANIMATION_SPEED := NORMAL,  DEFAULT_PLAYERS := 4,  DEFAULT_DIFFICULTY := MEDIUM

var music_volume, sound_volume: float  # 0 to 1
var animation_speed: AnimationSpeed    # stored now, used from PL4
var fullscreen: bool
var players: int, difficulty: AiPlayer.Difficulty   # the new-game screen's last choices
var player_name: String                # chosen at first launch (NameScreen); "" until then
var online_address: String             # the online screen's last server address (ON5)

static current() -> Settings           # loaded from file() once, then kept
static use_file(path) / file() -> String   # the test runner's scratch file; forgets current()
static load_from(path) -> Settings     # never null; a default for anything missing or bad
save_to(path) -> bool,  save() -> bool # save() writes file()
apply_audio() -> void                  # both volumes onto their buses; a missing bus is skipped
apply_window(window) -> void           # MODE_FULLSCREEN (borderless) or MODE_WINDOWED
static offers_fullscreen() -> bool     # not on a handheld, a PC simulating one, or the editor's Game view
```

```
[audio]     music=0.6  sound=0.8
[display]   animation_speed="NORMAL"  fullscreen=false
[new_game]  players=4  opponents="MEDIUM"
[online]    address=""
[player]    name=""
```

- **One value at a time.** Each is read on its own and checked — type, range,
  `nan` (which `ConfigFile` reads as a float), a name the enum has — and a bad
  one falls back to its own default without touching the rest. A volume may
  be written as a whole number, `0` or `1`; a player count may not be text.
- **Enums by name**, as `SavedGame` stores actions: reordering one cannot
  change a setting.
- **Where each is applied:** boot applies them all at launch; the settings
  screen applies each as it changes. Written after every change, so there
  is nothing to lose by closing, or by the game being closed.
- **`get_value()` is asked only for a key the file has.** Called with a
  `null` default, 4.7.2 treats it as no default and prints an engine error
  for a missing key.

### The buses — `res://default_bus_layout.tres`, `Tools/build_bus_layout.gd`

Two buses, **Music** and **Sound**, both sending to Master. A bus is a
channel sounds play into, with its own volume; PL5's players will play into
them, and the sliders already set their volume. The file is at the project's
root because `audio/buses/default_bus_layout` points there by default —
anywhere else would mean changing `project.godot`. Built by the tool, from
`Settings`'s bus names: **edit the tool, not the `.tres`**. The engine loads
it at every start, `--script` runs included.

### `SettingsView` — `Scenes/UI/settings.tscn`, `Scripts/UI/settings_view.gd`

```gdscript
extends Control
signal closed
const SHOWS_ANIMATION_SPEED := true    # false in PL3, before there were animations
open() -> void,  close() -> void,  is_open() -> bool
```

```
Settings (Panel, Scrim, modal) → Center → Panel (ModalPanel, min 640) → Rows
├── Title ("Settings", Heading)
├── NameRow    — "Your name", %PlayerName (LineEdit, max 20): saved as typed while it is a name (ON5)
├── ServerRow  — "Server", %Server (LineEdit): Play Online's server; empty = the built-in one (ON7b)
├── MusicRow   — "Music",  %Music (HSlider 0–100, step 1, min 320x48), %MusicValue ("60%")
├── SoundRow   — "Sounds", %Sound, %SoundValue
├── %AnimationRow — "Animations", %Animation (OptionButton: Off / Normal / Fast; id = speed) -- shown since PL4
├── %Fullscreen (CheckButton "Full screen", min height 48) -- hidden where not offered
└── %Close (PrimaryButton)
```

Edits `Settings.current()`. `open()` shows the values without signalling
(`set_value_no_signal`, `set_pressed_no_signal`), so opening the screen
writes nothing. Fullscreen is applied only in a tree — out of one there is no
window. The theme styles none of `HSlider`, `CheckButton` or `OptionButton`,
so they draw Godot's own look; the new-game screen's option buttons already
did.

### `GameMenuView` — `Scenes/UI/game_menu.tscn`, `Scripts/UI/game_menu_view.gd`

```gdscript
extends Control
signal settings_requested,  rules_requested,  main_menu_requested
open(),  close(),  is_open()
```

```
GameMenu (Control, full rect, MOUSE_FILTER_STOP, draws nothing)
└── Margins (top 64, right 16, IGNORE) → %Panel (ModalPanel, top right)
    └── Items — %Resume "Back to the game", %SettingsButton, %RulesButton, %MainMenuButton (280x56)
```

The small menu under the game's *Menu* button. **Not modal, unlike the
prompts: a tap anywhere outside it closes it**, as a menu does — the root
covers the screen and catches it in `_gui_input`; taps on the panel are the
panel's. It dims nothing. Each button closes it first. The controller wires
it: *Menu* opens it, *Settings* opens the `SettingsView`, *Main menu* goes
back, saving nothing first (the game was saved after the last decision).

## The rules book — 2026-10-11

Asked for by the owner: "a button to show manual book about 7 wonders and
chained construction". Their choices: a short guide plus the chain list (not
a page per wonder), reached from *Rules* in the game's *Menu* and on the main
menu — nothing new on the table.

### `ChainList` — `Scripts/UI/chain_list.gd`

```gdscript
extends RefCounted
class Link: var from: CardData,  var to: Array[CardData]
static links(cards: Array[CardData]) -> Array[Link]   # opening cards by age then name; their targets likewise
static all() -> Array[Link]                           # links(DeckBuilder.load_all_cards())
static from_age(every, age) -> Array[Link]
static link_text(link) -> String                      # "Apothecary: Dispensary, Stables"
static comes_before(a: CardData, b: CardData) -> bool # age, then title
```

**Read from the cards, never typed in**, so the book cannot disagree with the
game: from `chain_from`, the field the engine reads (`chains_to` is hinting
only; `data_integrity_test` checks they mirror). One link per opening card,
however many it opens — the Apothecary opens two — and a card two cards open
is in both links: either Trading Post makes the Forum free. Tested against
the data both ways (every chain listed once, nothing invented), forwards in
age only, and against the rulebook's own example, the Theater to the Gardens.

### `RulesGuide` — `Scripts/UI/rules_guide.gd`

```gdscript
const SECTIONS: Array          # [heading, body] pairs; bullets are "- " lines
const CHAINS_INTRO: String     # the Chains page's opening words
static heading(i), body(i) -> String,  section_count() -> int
```

The base game in eight short sections — the goal, a turn, paying, buying from
neighbours, war, scoring, science, the colours — **written for this game, not
copied from the rulebook**, from what `docs/04` states. If they disagree the
rulebook wins and both are fixed. The scoring section explains the crown.

### `RulesBookView` — `Scenes/UI/rules_book.tscn`, `Scripts/UI/rules_book_view.gd`

```gdscript
extends Panel
signal closed
enum Page { GUIDE, CHAINS, LEADERS }
const CHAIN_CARD_SIZE          # 120 wide, the card's 20:31; a leader's face on the Leaders page too
const LEADER_WORDS_WIDTH := 300.0
static leaders_by_name() -> Array[LeaderData]   # every Standard leader, by name (LD8b2)
const CURRENT_TAB := &"PrimaryButton"   # the page button of the page on show
open(page := Page.GUIDE),  close(),  is_open(),  page() -> Page
show_page(page) -> void        # at the top
page_node() -> VBoxContainer   # the page on show
```

```
RulesBook (Panel, Scrim, full rect, STOP)
└── %Panel (ModalPanel, anchors 0.1–0.9, STOP) → Rows
    ├── Header: "Rules" (Heading), %GuideTab "How to play", %ChainsTab "Chains",
    │   %LeadersTab "Leaders" (LD8b2), %Close (120x56)
    └── %Scroll (up and down only) → %Page
        ├── the guide: per section a ColumnHeader label and a wrapping label
        ├── the chains: CHAINS_INTRO, then "From Age I", "From Age II", each an
            HFlowContainer of links — an InsetPanel of the opening card, the
            `chain` arrow (ThemeIcon), and every card it opens, art and name
        └── the leaders (LD8b2): `RulesGuide.LEADERS_SECTIONS`, then "Every
            leader": an HFlowContainer of InsetPanels, each a leader's face and
            beside it its name, cost (`CardDetailView.leader_cost_text()`) and words
```

Each page is made the first time it is shown and kept. It closes as the seat
view does — Close, a tap outside the panel (never the wheel:
`SeatPopup.is_tap()`), `ui_cancel` — and asks or changes nothing. In the game
it sits just under the settings, over the table and every prompt; the main
menu has one too. Two theme icons came with it and the points: `points` (a
crown; the laurel was already the tokens' total) and `chain` (an arrow), in
`Tools/build_theme.gd`.

## Who has picked, and changing a pick — 2026-10-25

Asked for by the owner: "display when a player is finish picking their
choices and allow players to change choices". Both are for a table of two or
more people. Alone against the AI the turn plays the moment you pick, so
there is never anyone to wait for and nothing left to change, and neither
shows.

**Who has picked.** `DecisionMark` (`Scripts/UI/decision_mark.gd`, an
`IconCount`) sits after the name on every board (`PlayerAreaView`) and strip
(`PlayerStripView`): an hourglass and "Choosing", or the check and "Picked".

```gdscript
enum State { NONE, CHOOSING, PICKED }
show_state(state) -> void,  state() -> State     # NONE hides it
static states_for(player_count, humans, waiting_on, phase) -> Dictionary   # seat -> State; the whole policy
```

`states_for()` reads only `waiting_on()`, which the server already sent in
every view and which every pick already re-sent to everyone: a person owed a
move is CHOOSING, one not owed is PICKED. While a dig or a seventh card is
decided, only that seat is CHOOSING -- the others are not "picked", they
are waiting. NONE for AI seats (they decide when the turn plays, so never
hold the table up), with fewer than two people, and once the game is over.
The game screen hands the table the states on every redraw
(`TableView.show_decisions()`); the table keeps them and puts them back on
each board it draws again.

**Changing a pick.** `Match.pick_of(seat)` is the seat's pick so far, and
`SeatView.pick` carries it to that seat alone -- never to another, who sees
only that it has picked. The hand stays up after a pick: the picked card
takes `PickedArtButton` (the gilt frame, 5px and all bright gold; a
variation of `ArtButton`, so it keeps the dim), the prompt reads "Your pick:
Altar, Build -- tap a card to change it", and any card can be picked again.

**The pick on its way.** `RemoteMatch.submit()` remembers what it sent, so
the hand, the mark and "waiting for N players" change at the tap rather than
a round trip later (`waiting_on()` leaves this seat out meanwhile). The
server's word takes over when its view holds that pick, when the turn moves
on, and in the first view after a rejoin -- a pick sent as the connection
dropped may never have arrived. A view sent for someone else's pick, made
before this one arrived, leaves it showing. A refusal clears it.

**No protocol change.** The view gained a `pick` field, a list of none or
one option. A 2.0.0 device ignores a field it does not know, and a view
without one reads as no pick, so 2.0.0 devices and this server play
together, and `Protocol.VERSION` stays 3. A 2.0.0 device can even change
its pick now, by tapping another card; it just does not show which it
picked.

Tested in `Tests/UI/pick_change_test.gd`: a pick replaced and the last one
played, both locally and through the server over `LoopbackNet`; the view's
pick private to its seat and through the codec; each way the pick on its
way ends; the framed card and the prompt; every mark state; the table
keeping marks through a redraw; the game screen online and alone.

## A quick rematch — 2026-10-26

Asked for by the owner: "a quick re-match with the same room
settings/properties after a game ends". Their choices: **everyone taps
Rematch** and the new game starts when all still at the table have; a seat
whose player **left goes to a Medium AI**; and alone, **Play again**.

**On the server**, a finished table plays again in place: same room code,
seats, people, AI levels and timer, new seed. `Table.ask_rematch(client)`
marks the seat (`info_for()` sends each seat's `rematch`); `can_rematch()`
is true once every connected person has asked -- people who left do not
hold it up; `rematch(seed, now)` turns each seat whose person is gone into a
Medium AI, its name and device key let go (no one can rejoin into it), then
starts `Match.create_table()` afresh and clears the asks. `Lobby` routes
`TableProtocol.TYPE_REMATCH` and sends everyone the table, then the new
game's first views. It also starts the rematch when the one person not
asking leaves instead -- they were all the others waited for.

**On the device**, the score screen's `%Again` reads *Rematch* (online) or
*Play again* (alone). Online it sends `RemoteMatch.ask_rematch()`, then
waits greyed out ("Asked for a rematch"); `%Rematch` under the table says
who is ready, who is waited for, and whose seat an AI takes
(`ScoreView.rematch_text()`), redrawn on every table message. When a view of
a game not over arrives after one that was (`_was_over`), the rematch has
begun: the screen hands the same `RemoteMatch` to a fresh game screen
(`replaced`), and `Settings.online_table` is set again for a rejoin after a
restart. Alone, *Play again* starts a new `MatchSetup` -- the same table
size, seat, AI level and Leaders switch (the last from 2026-11-01; it used to
be dropped), a new seed -- saving where the last game did. The score's buttons
read *Look at the table*, *Main menu*, then *Play again* or *Rematch* at the
right (2026-11-01, the owner's ask).

**Versions.** The request is new, and each seat in a table message gained
`rematch`. A 2.1 device ignores it and reads none as not asked, so it plays
on at a 2.2 server, but it has no *Rematch* button: a rematch waits for it
until it leaves. `Protocol.VERSION` stays 3.

Tested in `Tests/UI/rematch_test.gd`, and held by 18 mutations.

## The city as tiles — session PL3b

Asked for by the owner 2026-09-25, from Board Game Arena. Decisions and the
measurements in docs/16, *PL3b*.

### `CardTile` — `Scripts/UI/card_tile.gd`

```gdscript
extends Button                         # ArtButton; built in code, no scene
signal card_chosen(card: CardData)
const BAND := Rect2(0, 31, 300, 79)    # the effect band of a 300x465 face
const CUT_HEIGHT := 78.0               # every cut this tall (three up to 84), icons centred in it
const REGIONS_PATH := "res://Data/Cards/tile_regions.tres"   # each card's cut (PL3c)
show_card(card) -> void,  card() -> CardData
static region_of(card) -> Rect2,  aspect_of(card) -> float,  aspect() -> float   # its measured cut; BAND if unmeasured
static tile_texture(card) -> AtlasTexture   # that part of the face, not a copy
static preview_lines(card) -> PackedStringArray   # name, effect lines, "Cost: …"
const PREVIEW_ART_SIZE := Vector2(120, 186),  PREVIEW_TEXT_WIDTH := 240.0   # the hover preview, small
```

A built card as the band of its own face where every 2nd edition card
prints its effect and its chain symbols — no new art, checked on a sheet of
all 80. **Hover previews** — `_make_custom_tooltip()` returns the whole card
beside its words, name as a `Heading` — **and a tap opens**: `card_chosen`.
`tooltip_text` is the card's title only so that a tooltip happens at all.
**Every line of the preview is given its width**: a wrapping label in a
tooltip is first laid out 1px wide, a letter a line, and 4.7.2 sized the
window to that — 528×1290 for the Barracks, measured by a real hover. Given
the width it is 388×202. The owner also asked for it smaller (was 60%).

### `CityTiles` — `Scripts/UI/city_tiles.gd`

```gdscript
extends Container                      # MOUSE_FILTER_IGNORE: taps between tiles pass through
signal card_opened(card: CardData)
signal fold_opened(from: Control, by_hover: bool)   # its "+N ▸": hovered, or pressed
const MAX_HEIGHT := 48.0,  MIN_HEIGHT := 32.0,  GAP := 4.0,  FOLD_ASPECT := 1.5
const RESOURCE_COLOURS, OTHER_COLOURS  # brown+grey; the rest
@export var max_height := MAX_HEIGHT,  colours: Array[int] = []   # [] holds every colour
show_cards(cards: Array[CardData]) -> void   # this row's colours, sorted; all shown until laid out
cards(), tiles() -> Array[CardTile], shown_count(), is_folded(), fold_button(), fold_label()
tile_for(card) -> Control              # its tile, or the fold hiding it
static in_colour_order(cards, only := []) -> Array[CardData]   # Enums.CardColor order, build order within
static aspects_of(cards) -> PackedFloat32Array,  width_at(aspect, height) -> float   # floored: the one measure
static flow(widths, height, width) -> Array[Rect2]   # left to right, a new row when the next does not fit
static fits(rects, space) -> bool
static fit(aspects, space, top := MAX_HEIGHT) -> Array   # [height, shown]
static slot_rects(aspects, shown, height, width) -> Array[Rect2]   # the shown tiles, then the fold
static fold_text(hidden) -> String     # "+5 ▸"
```

**`fit()` is the policy**: the tallest whole-pixel height from `top` down to
`MIN_HEIGHT` at which every tile flows in; failing that, the floor with as
many as fit beside the fold. **Since PL3c each tile is as wide as its cut**
(`CardTile.aspect_of()`), so rows *flow* rather than divide evenly. The fold
is a plain button with its words in a `Caption` label inside it: a button's
own text asks for 42px, and a slot at the floor is 32.

**One width for everything.** `width_at()` floors, and the fit, the layout and
the fold's panel all use it; in PL3b a fit that counted 182.27px tiles while
the layout drew 182 would have folded a panel sized for four across.

### `CityFoldView` — `Scenes/UI/city_fold.tscn`, `Scripts/UI/city_fold_view.gd`

```gdscript
extends Control                        # full rect, STOP, draws nothing
signal card_opened(card: CardData)
const TILE_HEIGHT := 48.0,  WIDTH := 640.0,  HOVER_SLACK := 12.0,  EDGE := 8.0
open(snapshot, from: Control, by_hover := false),  close(),  is_open(),  tiles() -> CityTiles
is_near(point) -> bool                 # in the panel, or within HOVER_SLACK of the button
static size_for(aspects) -> Vector2    # every tile at 48, flowed across WIDTH -- never folds
static place_beside(anchor, panel_size, screen) -> Vector2   # below the button, else above; kept on screen
```

A whole city's tiles at full size, **beside the fold button** so the
pointer can travel into it. Opened by a hover, it closes when the pointer
leaves both; any press outside the panel closes it (a press on the button
is not outside). A child of `TableView` before `%Detail`, so a tile in it
opens its card on top. A table redraw closes it: its button is replaced.

## Animation — session PL4

Decisions in docs/16, *PL4*. Two classes and a layer.

### `AnimationPlan` — `Scripts/UI/animation_plan.gd`

```gdscript
extends RefCounted                     # pure: no nodes, no positions
enum Kind { FLY_TO_TILE, FLY_TO_STAGE, FLY_TO_COINS, TICK_COINS, GLOW_CARD, GLOW_STAGE }
const FLIGHT := 0.5,  TICK := 0.5,  GLOW := 1.0,  ROW_STAGGER := 0.15,  FAST_SHARE := 0.5
class Step: kind, seat, card, stage (1-based), delay, duration, from_value, to_value; describe()
static steps(events, own_seat, coins_before, coins_after, speed) -> Array[Step]   # [] at OFF
static row_delays(rows, speed) -> Array[float]    # the age-end rows
static scaled(seconds, speed) -> float            # 0 at OFF, half at FAST
static length_of(plan) -> float
```

**What**, never **where**: your build flies to its tile, your stage to its
marker, your sale to your coins (and the coins tick as it lands); an
opponent's build or stage glows; a sale by anyone else leaves no mark. The
coins tick from the snapshots either side of the turn, not the events — a
turn moves coins in several, and the count is what ticks.

### `TableAnimator` — `%Animator` in `game.tscn`, `Scripts/UI/table_animator.gd`

```gdscript
extends Control                        # full rect, MOUSE_FILTER_IGNORE
const GLOW_COLOR := &"glow",  GLOW_TYPE := &"ArtButton",  LAND := 0.15
capture(table: TableView) -> void      # before the redraw: hand rects, your coins; finishes what plays
play(plan, table) -> void              # returns at once; waits a frame for the new tiles' layout
reveal(rows: Array, speed) -> void     # AgeEndView.result_rows(), one after another
finish() -> void                       # everything to where the table has it, at once
is_playing() -> bool,  coins_before() -> int
static landing(card_size, target: Rect2) -> Rect2   # its own shape, as tall as the target, centred
static coin_change_text(change) -> String            # "+3", "−2" (a true minus), "" -- floats up from your coins
```

A child of the game screen after `Margins` and before every prompt: over
the table, under anything that asks a question. **A picture over the table,
never a second copy of it**: the table is redrawn first and is the truth; a
flying card is a `TextureRect` on this layer, a tile waiting for it is only
transparent, a coin count counts up to what the snapshot already set, and
`finish()` — on any press, touch or key, which still goes on to do what it
was aimed at — lands everything there. A card that did not come from the
hand (a dig, a seventh card) glows on arrival instead of flying. The glow is
a theme colour, `glow` on `ArtButton`, beside `dim`. **Out of a tree nothing
is made** — a `Tween` needs one — which is how the suite's game screens play.

`GameController._handle()` captures before `_refresh()` and plays after it
(`_animate()`), and reveals the age-end rows when an age ends.

**Where things are**, asked of the table after the redraw:

```gdscript
TableView.own_snapshot(), hand_card_rects() -> Dictionary      # card id -> global Rect2
TableView.tile_for(seat, card) -> Control   # the tile; the fold hiding it; a strip seat's strip; null
TableView.stage_marker(seat, stage) -> Control,  coins_of(seat) -> IconCount   # null for a strip
HandView.card_rects(),  CityTiles.tile_for(card),  WonderBoardView.stage_marker(stage)
PlayerAreaView.coins(), board(),  AgeEndView.result_rows() -> Array   # per seat: its 3 result cells
```

## Audio — session PL5

Decisions in docs/16, *PL5*. An autoload, a data resource, a pure planner.

### `AudioBus` — autoload, `Scripts/Autoload/audio_bus.gd`

```gdscript
extends Node                           # no class_name; registered as AudioBus (the owner, 2026-09-25)
const SOUND_SET := preload("res://Resources/Audio/sound_set.tres")
const SOUND_VOICES := 6
static is_active() -> bool             # false in the suite: nothing is heard
static play(cue: StringName, delay := 0.0, volume_db := 0.0) -> bool   # one of the cue's sounds, at random; false if nothing played
static play_cues(cues: Array[SoundPlan.Cue]) -> void
static play_music(stream),  stop_music()   # looping, on the Music bus
static play_sound(stream, volume_db := 0.0)   # the next free voice, the oldest if none
static click_on_press(node: Node) -> void   # joined to the tree's node_added: every button clicks
```

**Why an autoload**: the music has to outlive a scene change, and an
autoload is the one node that does (CLAUDE.md §6 names it). It starts the
music in `_ready()`, loops it (the file is imported not looping), and joins
every `BaseButton` entering the tree to the click — no screen has to
remember. Reached by `preload()` as `Audio` (the game controller) or by its
path (the probe), never by its autoload name, which a `--script` run does not
register; and its calls do nothing until its `_ready()` has run, which is
never inside the suite. It logs "audio: ready" at launch. On leaving the
tree it stops the music and lets go of it.

### `SoundSet` — `Scripts/Resources/sound_set.gd`, `Resources/Audio/sound_set.tres`

```gdscript
extends Resource                       # generated by Tools/build_sound_set.gd -- edit the tool
cues: Dictionary                       # cue -> Array[AudioStream]
music: AudioStream
streams(cue) -> Array,  pick(cue, rng) -> AudioStream   # null for a cue it lacks
```

| Cue | Files (all CC0 Kenney, licence beside them) |
|---|---|
| `card_slide` | Casino `card-slide-1..8` |
| `card_place` | Casino `card-place-1..4` |
| `stage` | RPG `doorClose_1..4` |
| `sell` | Casino `card-shove-1..4` |
| `coins` | RPG `handleCoins`, `handleCoins2` |
| `age_end` | RPG `drawKnife1..3` |
| `click` | UI `click1..3` |
| music | the owner's Pixabay track, free for commercial use |

### `SoundPlan` — `Scripts/UI/sound_plan.gd`

```gdscript
extends RefCounted                     # pure
const CARD_SLIDE, CARD_PLACE, STAGE, SELL, COINS, AGE_END, CLICK,  CUES: Array[StringName]
const OTHERS_VOLUME_DB := -8.0
class Cue: sound, delay, volume_db;  describe()
static cues(events, own_seat, coins_changed: bool, speed) -> Array[Cue]
```

**In time with the animation**: your card slides as it leaves and is placed
(or the stage thuds) as it lands, `AnimationPlan.FLIGHT` later at your
speed; a sale shoves at once and its coins clink on landing; the others'
building is one quieter card a turn; an age's end draws a sword. **At *Off*
sound still plays** — only the landing, at once: sound is not animation.
`GameController._animate()` plays a turn's cues beside its animation.

**Headless, every sound played is reported leaked at exit** — "ObjectDB
instances were leaked", "resources still in use" — Ogg or MP3, even from a
bare `AudioStreamPlayer` stopped and freed (verified 2026-09-25). The dummy
audio driver never releases what it played. It is not the game's leak; a
headless launch now ends with those two lines.

## Online: what a seat sees, and the messages — session ON2

The server holds the `Match`. A device gets only its seat's view, as JSON
text, and sends back one decision at a time. Three classes, all pure: text
or data in, values out, no sockets. The sockets come in ON4.

### `SeatView` — `Scripts/Game/seat_view.gd`

```gdscript
extends RefCounted
var seat, player_count, age, turn: int,  humans, waiting_on: Array[int],  phase: Match.Phase
var seats: Array[SeatSnapshot]          # every board, public
var hand: Array[CardData]               # its own only
var options: Array[Move],  ways: Array  # while it owes a move; ways[i] = every way to pay options[i]
var notice: String
var pick: Move                          # its own pick this turn, while it may change it; never another seat's (2026-10-25)
var seventh_card: CardData,  seventh_options: Array[Move],  seventh_ways: Array   # only its own
var dig: Array[CardData]                # only while it is the one digging
var standings: Standings                # once FINISHED

static of(game: Match, for_seat) -> SeatView
static events_for(for_seat, events: Array[GameEvent]) -> Array[GameEvent]   # face-down cards blanked
```

**What a seat may know, and nothing else.**
- Everything on the table: every board, its stages, coins, tokens and
  city, which seats are people, and who still owes a decision.
- Of its own: its hand, its options and every way to pay each one, the
  Olympia notice, its seventh card, and its dig.
- Never another hand, never the discard pile (except a digging seat's own
  options), and never the seed, which would rebuild every hand. The seed
  is not even a field, so nothing downstream can leak it by accident.
- `Match.seventh_options()` and `pending_dig()` answer anyone who asks, so
  the seat check is here.

**Face down is face down.** The 2nd edition rulebook (*Overview of an Age*,
checked in the PDF) plays three cards face down: a card sold, the sixth
turn's leftover, and the card put under a board for a wonder stage.
`events_for()` blanks the card, to null, in any other seat's event of
those kinds. The seat itself still sees its own. Card built events stay
public.

**Leaders (LD7c).**
- **New fields**, all the seat's own: `leaders_on`, `leader_hand`,
  `draft_hand` (while drafting), `recruit_options` (while recruiting: every
  leader × action, refused ones with why), `extra_recruit_options` (LD8c:
  while it owes Roma's extra recruit, each hand leader priced, so a device can
  refuse one it cannot pay for without the game), `owes_extra_recruit`,
  `owes_burial` and `buried`. `LeaderCodec` carries the options as
  `"extra_options"`.
- **Public:** each board's recruited `leaders` and its `buried_count`, on
  `SeatSnapshot`. Buried leaders are face down, so others see the count only.
- **Face-down leader events:** `events_for()` blanks the leader in another
  seat's LEADER_SOLD, LEADER_RETURNED and WONDER_STAGE_BUILT. These events
  carry no card, which the card rule passed through untouched.
- **`Match`** gains `leader_hand_of(seat)` and `buried_of(seat)`, which
  answer anyone, as `hand_of` does. `SeatView` is the check.
- **`leaders_view_test`** searches every seat's text after every decision of
  three 7-seat Leaders games (49,758 searches) for any leader it must not
  see, and checks the text round trip.

### `ViewCodec` — `Scripts/Game/view_codec.gd`

**Leaders (LD7c)** go through `LeaderCodec` (`Scripts/Game/leader_codec.gd`):
- **The view** gains a `leaders` object, only when Leaders is on.
- **A snapshot** gains `leaders` and `buried_count`, a score `leaders`, and
  an event `leader`.
- **Lookup:** a leader is looked up by id among the Standard leaders only.
  A board id may also be one of `Match.LEADERS_WONDER_IDS`.
- **Older servers:** a view from a server before LD7c has none of these
  fields and reads as before.

```gdscript
extends RefCounted                      # all static
static var error: String                # why the last read failed
static view_to_dict(view: SeatView) -> Dictionary
static view_from_dict(data: Variant) -> SeatView      # null, reason in error
static events_to_list(events) -> Array
static events_from_list(list: Variant) -> Variant     # Array[GameEvent], or null
```

**The device gets real objects back**: `SeatSnapshot`s, `Move`s with their
`CostPlan`s (purchases and shortfall included), and `Standings`. So the
screens built for single-player can draw a network game unchanged (ON5).

**Nothing named in the data is loaded.** A card id is looked up in
`DeckBuilder`'s catalogue, and a board id only among `Match.WONDER_IDS`;
neither is ever used to build a path. Enums travel by name. A missing
field, a wrong type, an unknown id or an unknown name makes the whole view
unreadable. The test uses a path that *does* exist
(`../Wonders/gizah_a`: a real board by another spelling), so "refused" can't
be confused with "tried to load and failed".

### `Protocol` — `Scripts/Game/protocol.gd`

```gdscript
extends RefCounted                      # all static
const VERSION := 1,  MAX_PICK_BYTES := 1024,  MAX_VIEW_BYTES := 262144,  MAX_ID_LENGTH := 64
const TYPE_MOVE, TYPE_SEVENTH, TYPE_DIG, TYPE_VIEW, TYPE_REFUSED
class Received: reason, type, decision: Dictionary, view: SeatView,
    events: Array[GameEvent], age_ended: int, seconds_left: int (ON3), table: Dictionary (ON3),
    refusal: String;  is_ok()

# the device
static move_message(move, view) / seventh_message(card, move, view) / dig_message(card, view) -> String   # ON4: + the view answered
static read_server(text) -> Received    # a view, a table, a closing or a refusal, or why it cannot be read
# the server
static read_pick(text, seat) -> Received  # a decision for SavedGame.apply(), seat written in
static view_message(view, events, age_ended := 0, seconds_left := -1) -> String   # events filtered by events_for()
static parse(text, max_bytes) -> Received   # ON3: the envelope alone -- size, JSON, object, version, type
static refusal_message(reason) -> String
```

**A pick is a save's decision.** It has the same fields as `SavedGame`'s
decisions, with `v` and `type` in place of `kind`, and **no seat**: the
server knows who sent it, and `read_pick()` writes that seat in. So
`SavedGame.apply()` is the single path both a replay and a network pick
take, with every check in one place. Its refusal reasons were reworded to
neutral ones ("no dig is waiting") so they read right on a player's
screen.

**Every pick names the age and turn of the view it answers (ON4).** The
loopback probe found why this matters. A pick can cross a turn in flight:
the device sends it, another seat's pick resolves the turn first, and the
pick arrives on the *next* turn. It was only refused because the old card
was no longer in the new hand, and with the duplicates of a 7-player deck
it could one day have been played on a turn it was never meant for. Now
`read_pick()` requires `age` and `turn`, and `SavedGame.play()` refuses a
pick for an earlier turn with "that pick was for an earlier turn". A
save's decisions carry no age or turn and are unaffected. A device
should pick once per decision (age, turn, phase), not again on every
fresh view of the same turn that someone else's pick brings.

**The checks, in order.**
1. Size, before anything is parsed.
2. JSON, an object, this version (otherwise "update the game").
3. A known pick type, with exactly its fields: a `seat` or anything else
   extra is refused.
4. Each field of the right type: a card id is lowercase, digits and `_`,
   64 characters at most, and empty only for declining a dig; an action is
   one of the names; `pay` is two whole, non-negative numbers.
5. Then `SavedGame.apply()` checks it against the game.

Every refusal carries its reason.

**Tested by playing through it** (`protocol_test`). Every decision of seven
games makes the whole round trip:
1. The seat's view goes out as text.
2. It is read back as the device would read it.
3. The move is chosen from the options in *that* view.
4. The move is sent as text, then read and applied.

Driven by the arena's AI, each game is still `AiArena`'s, through digs,
seventh cards and 165 purchases. `seat_view_test` searched the text of
every seat's message, after every decision of seven games (2959 messages),
for every card that seat must not see: 51,135 searches, none found.

**Leaders (LD7c2).**
- **`VERSION` 4:** a 2.x device is told to update.
- **Four new picks**, built and checked by `LeaderProtocol`
  (`Scripts/Game/leader_protocol.gd`), with exactly these fields: `draft`
  (`leader`), `recruit` (`leader`, `action` by `LeaderMove.Action` name,
  optional `pay`), `extra_recruit` (`leader`, "" declines) and `burial`
  (`leader`).
- **A leader id** is checked like a card id. `read_pick()` turns a leader
  pick into a `LeaderDecisions` decision, so `SavedGame.play()` checks it
  against the game.
- **Order of checks:** "this pick is for an earlier turn" now runs before a
  leader decision is handed over.
- **The lobby** routes the four leader types to the table as picks. Until
  `leaders_lobby_test` played a game it routed them to the table-request
  reader, which refused them all.

## Online: tables and the lobby — session ON3

The server's game logic, still without sockets. The time comes in with
every call, and every call returns the messages to send, as
`{"to": client, "text": json}`. So whole evenings of tables, timeouts
included, play in the suite in no time.

### `Lobby` — `Scripts/Game/lobby.gd`

```gdscript
extends RefCounted
_init(rng: SeededRng)                   # room codes and each game's seed come from it
receive(client: int, text, now: float) -> Array[Dictionary]   # a message arrived
tick(now: float) -> Array[Dictionary]                         # the clock moved on
disconnected(client: int, now: float) -> Array[Dictionary]    # the same as leaving
table(code) -> Table,  table_count() -> int                   # tests and diagnostics
```

A client is whatever number ON4's connection layer gives a connection.
Picks go to the sender's started table. Everything else is read by
`TableProtocol` and routed:
- **create:** not while already at a table.
- **join:** by code, into the first open seat. Refused if the name is
  taken or the table has started.
- **seat** and **start:** the host only.
- **leave:** see *Leaving* below.

The host leaving before the start closes the table, and everyone else is
told why. A table with nobody left at it is dropped.

### `Table` — `Scripts/Game/table.gd`

```gdscript
extends RefCounted
enum Kind { OPEN, HUMAN, AI }
var code, player_count, timer             # timer in seconds; 0 = no limit
static create(code, host, host_name, players, timer, seats: Array) -> Table   # host at seat 0
host(), is_started(), game() -> Match, seat_of(client), clients(), has_open_seat(), has_name(name)
info_for(seat) -> Dictionary              # for TableProtocol.table_message()
join(client, name) / set_seat(client, seat, choice) / start(client, seed, now) -> String   # why not, or ""
pick(client, text, now) / tick(now) / leave(client, now) -> Array[Dictionary]
ask_rematch(client) -> String,  can_rematch() -> bool,  rematch(seed, now)   # 2026-10-26: a finished table plays again
table_messages(),  view_messages(reports, now),  seconds_left(seat, now) -> int
```

**The timer.** There is one deadline per turn, shared by every seat that
hasn't picked, set when the turn begins. A pick doesn't move it. A dig or
a seventh card gets a full timer of its own. When time runs out, `tick()`
makes each owed decision with `Match.act_for(TIMEOUT)`. Each view carries
`seconds_left`: -1 with no limit, or when that seat owes nothing.

**Leaders (LD7c2).**
- **The flag:** `create(..., p_leaders)` and `var leaders`. The game starts
  and rematches with it, a restored table takes it from its save, and
  `info_for()` reports it.
- **The deadline key** includes `Match.decision_count()`. The four draft
  rounds share one age, turn and phase, and without it the second round
  would inherit the first one's spent minute.
- **On a timeout** each new decision follows the rule in docs/19, through
  `Match.act_for(TIMEOUT)`.

**Leaving mid-game.** The seat is marked `away` and the Medium stand-in
plays it straight away, whenever it's owed. Otherwise a table with no time
limit would freeze. Rejoining is ON6.

### `TableProtocol` — `Scripts/Game/table_protocol.gd`

```gdscript
extends RefCounted                      # all static
const TYPE_CREATE, TYPE_JOIN, TYPE_SEAT, TYPE_START, TYPE_LEAVE, TYPE_REMATCH, TYPE_TABLE, TYPE_CLOSED, OPEN
const TIMERS := [0, 60, 120],  MAX_NAME_LENGTH := 20,  CODE_LETTERS := "BCDFGHJKLMNPQRSTVWXZ",  CODE_LENGTH := 4
create_message(name, players, timer, seats, key = "", leaders = false) / join_message(code, name) / seat_message(seat, as) / rematch_message()
    / start_message() / leave_message() -> String
read_request(text) -> Protocol.Received        # the request in decision, the name trimmed
table_message(info) / closed_message(reason) -> String
read_table(d, received) -> String              # used by Protocol.read_server(); why not, or ""
name_problem(value) -> String,  is_code(value),  is_seat_choice(value) -> bool
```

The same envelope and rule as `Protocol`: exactly the fields a type has,
each checked, and every refusal with its reason. The limits:
- **Names:** 1 to 20 characters once trimmed, no control characters,
  unique at a table ignoring case. Accents are fine.
- **Room codes:** four consonants. With no vowels no code spells a word,
  and there's no O or I to confuse with 0 or 1.

## Online: the connection — session ON4

WebSocket over TCP, with no addon. `TCPServer` (its `is_connection_available`
and `stop` come from its parent, `SocketServer`), `WebSocketPeer.accept_stream()`
and `connect_to_url()` were verified against 4.7.2's `--doctool` output.

### `NetServer` — `Scripts/Game/net_server.gd`

```gdscript
extends RefCounted
const MAX_CLIENTS := 64,  INBOUND_BYTES := 4096,  OUTBOUND_BYTES := 1 << 20
const MAX_QUEUED_PACKETS := 64,  HANDSHAKE_SECONDS := 5.0
_init(lobby: Lobby)
listen(port, bind_address := "*") -> Error       # port 0: the system picks; see port()
port(), is_listening(), client_count(), stop()
poll(now: float) -> void                         # accept, read, reply, and the lobby's tick
```

Each connection gets a client number, and `Lobby` does the rest. The
connection layer holds its own line:
- A message over `INBOUND_BYTES` closes its connection. The WebSocket
  won't buffer it; the probe saw close code 1009.
- A binary message is refused: "messages are text".
- `RateLimit` answers every message.
- A connection that hasn't finished its handshake within 5 s is dropped.
- Past `MAX_CLIENTS`, a new connection is turned away.

### `RateLimit` — `Scripts/Game/rate_limit.gd`

```gdscript
extends RefCounted
enum Verdict { PASS, SLOW_DOWN, CUT_OFF },  const MAX_STRIKES := 20
_init(capacity := 20.0, per_second := 10.0, now := 0.0)
check(now) -> Verdict        # the strikes: 20 refusals in a row allowed, the 21st cuts off
allow(now) -> bool           # the bucket alone
```

A bucket of 20 tokens, refilling at 10 a second. A message that passes
clears the strikes, so a player who bursts now and then over an evening is
never cut off for it. That reset was a mutation the probe couldn't see,
which is why the strike rule lives here, where the suite tests it exactly.

### `NetClient` — `Scripts/Game/net_client.gd`

```gdscript
extends RefCounted
const INBOUND_BYTES := 1 << 19          # holds Protocol.MAX_VIEW_BYTES with room
connect_to(url) -> Error,  is_open(),  is_closed(),  close()
send(text) -> bool,  send_binary(bytes) -> bool   # binary: the probe's junk only
poll() -> Array[Protocol.Received]      # every message since the last poll, read
```

### `ServerMain` — `Scripts/Game/server_main.gd`, and server mode in `Boot`

```gdscript
extends Node
const SERVER_ARG := "--server",  PORT_ARG_PREFIX := "--port=",  DEFAULT_PORT := 7777,  POLLS_PER_SECOND := 30
static wants_server(args) -> bool
static port_from(args) -> int           # DEFAULT_PORT without one; -1 if not a port
```

`godot --headless --path 7-wonders -- --server [--port=N]`. `Boot` sees
`--server` first: it stops the music and switches to a `ServerMain` with
`change_scene_to_node()`, with no window setup and no settings. The server
caps itself at 30 frames a second, so an idle server doesn't spin a CPU
core. The Lobby's seed comes from `randi()`, in the Game layer.

### The loopback probe — `tools/net_probe.gd`

```bash
godot --headless --path 7-wonders --script "<repo>/tools/net_probe.gd" [-- --connect=PORT]
```

A real server and five real clients over 127.0.0.1, in one process, or
against a server already started with `-- --connect=PORT`.
- **The game:** three clients make a table, join it by its code, and play
  a whole game with a Medium AI in the fourth seat.
- **The junk,** in stages that each wait for the answer to the last:
  1. Four bad messages, each refused with its reason.
  2. A burst, told to slow down.
  3. A flood, cut off.
  4. A 10 KB message, which closes only its own connection.
- **In-process only:** a dropped client's table is removed, and a silent
  TCP connection is dropped after 5 s.

The players pause at turn 2 until the junk is through, so the game is
shown to carry on *after* it. The probe prints a line per check and exits
0 on a pass.

**`tools/mutate.sh` can judge by the probe:**
`MUTATE_SCRIPT=<absolute path to net_probe.gd> bash tools/mutate.sh list`.
A new verdict, NO RESULT, marks a judge that printed nothing (a crash or a
hang), so it is never mistaken for "caught".

## Online: the screens — session ON5

### `RemoteMatch` — `Scripts/Game/remote_match.gd`

```gdscript
extends Match
signal updated(report: TurnReport),  refused(reason: String),  table_changed(table: Dictionary),  closed(reason: String)
static joined(client: NetClient, view: SeatView, table: Dictionary, seconds_left: int, now: float) -> RemoteMatch
poll(now) -> void,  leave() -> void,  is_closed() -> bool
code() -> String,  table_info() -> Dictionary,  seconds_left(now) -> int,  waiting_for() -> int
pick_of(seat := THE_HUMAN) -> Move      # the pick just sent until the view has it, then the view's (2026-10-25)
static is_same_pick(a: Move, b: Move) -> bool   # same card, same action; payment not compared
static seat_label(seat: Dictionary) -> String   # a table message's seat: the name, "Easy AI", or "" when open
ask_rematch() -> bool                  # 2026-10-26: once the game is over; the new game comes as its first view
# Leaders (LD8c): leaders_on(), draft_hand(), recruit_options(), extra_recruit_options(),
# leader_hand_of(seat), buried_of(seat) -- this seat's own, from the view, empty for another;
# draft_pick(), recruit(), complete_extra_recruit(), complete_burial() -- sent by LeaderProtocol
# and every Match question the screen asks, answered from the latest view
```

**A game played on the server, seen from one seat, as a `Match`.** Every
question `GameController`, `TradeChoices` and the prompts ask is answered
from the server's latest `SeatView`, so the single-player screens draw a
network game unchanged. The local rules engine is never touched: `state()`
is null and `seed_value()` -1.
- **`submit()`**, `complete_seventh()` and `complete_dig()` send the pick
  and return `ok` at once, with no events.
- **The leader picks** (LD8c) are sent the same way. Until the server moves
  on, this seat is left out of `waiting_on()`, so the prompt does not ask the
  same question again while the answer travels: the pick remembers which
  question it answered (phase, age, turn and the sizes of the draft hand, the
  leader hand and the recruited leaders), and a later view of that same
  question -- sent because another seat picked -- still counts as answered. A
  refusal forgets it, and the question is asked again.
- **The result** comes when the next view arrives, as `updated(report)`: a
  `TurnReport` built from the view message (events, `age_ended`, and a
  prompt flag set only when the game has *just* come to it). So the screen
  handles a network step exactly as a local one, and a second view of the
  same dig doesn't re-open it.
- **`waiting_for()`** is how many others the table waits on once this seat
  has decided, and 0 while it still owes something.
- **`seconds_left(now)`** counts down from the view's `seconds_left`.

It extends `Match` so the screens need no new type. A `Match` question the
screen starts asking later must be answered here too, or it would read a
null state; `online_game_test` plays a whole game through the screen to
catch that.

### `GameController` online

```gdscript
join_online(remote: RemoteMatch) -> void        # instead of configure() / resume()
static online_status(seconds_left, waiting_for, is_closed) -> String   # " -- 0:42 left", " -- waiting for 2 players"
static sentence(text) -> String                 # a server reason, capitalised
```

With a `RemoteMatch`, `_process` polls it each frame and keeps the status
line's countdown current. `updated` goes straight to the same `_handle()`
a local step's report takes. A refusal opens a *Not played* notice; a
closed table or lost connection opens a *Disconnected* notice, with the
status line saying so. *Main menu* leaves the table, and the stand-in
plays the seat from then on. Nothing is saved: the server keeps the game.

**A card left open when the turn moves on is closed.** Online, the turn
can move on while a card's large view or the choice of whom to pay is
open: the timer played the seat, or a view came late. What they offer is
then a card no longer held. When a view brings a new (age, turn, phase),
`_close_what_the_turn_left_behind()` closes both. Another player's pick
on the same turn leaves them open. The decision shown is recorded when
the screen opens; without that, the first update always closed the view,
which the test caught. Locally the turn only moves on your own tap, so
this never runs.

### `OnlineScreen` — `Scenes/Main/online.tscn`, `Scripts/UI/online_screen.gd`

**A Leaders switch** (LD8c), `%Leaders`, beside *Create a table*: on, the
table is asked for with Leaders (`TableProtocol.create_message(..., leaders)`).
It starts as `Settings.leaders`, the last game made alone. The lobby line ends
"With Leaders" for such a table.

```gdscript
extends Control
enum Stage { CONNECT, CONNECTING, CHOOSE, LOBBY }
var started: RemoteMatch          # the game handed over, for the tests
var last_sent: String             # the last message sent, for the log and the tests
take(received, now) -> bool       # one server message; true when it started the game and handed over
stage() -> Stage
```

The main menu's *Play Online* button opens it. Three boxes, one at a time:
- **Connect:** the server's address, and "Playing as <name> -- change it in Settings".
  The address is remembered in `Settings.online_address`; the name is
  `Settings.player_name`, chosen on `NameScreen`. It gives up after 8 s with a
  hint about the address.
- **Choose:** make a table (players 3–7; 60 s, 120 s or no limit) or join
  by code. The code field turns what's typed into capitals.
- **Lobby:** the code to tell friends and a row per seat. Yours is marked,
  and people appear by name. The host gets a choice on every seat that
  isn't a person (Open, Easy AI, Medium AI, Hard AI) and *Start*, which
  stays disabled while a seat is open.

The first view hands the connection to a `RemoteMatch` and the game
screen, by the same hand-made scene change the new-game screen uses.
Everything from the server comes through `take()`, so `online_game_test`
drives the screen without a socket.

### `NameScreen` — `Scenes/Main/name_screen.tscn`, `Scripts/UI/name_screen.gd`

```gdscript
extends Control
static needs_name(settings) -> bool   # no name saved, or one a table would refuse
accept() -> bool                      # saves the trimmed name and opens the main menu; false, saying why, if not a name
```

**Asked at first launch, before the main menu** (the owner's decision,
2026-09-26): `Boot` opens it instead of the menu while
`needs_name(Settings.current())`. `%PlayerName` (max 20), `%Message`, and
`%Continue`, disabled until the box holds a name. A name is checked by
`TableProtocol.name_problem()`, the server's own rule, so a name accepted
here is never refused at a table. Changed later in `SettingsView`.

**Online, seats go by name.** `RemoteMatch` writes each seat's
`player_name` from the table message (`seat_label()`) whenever a view or a
table change arrives. A board's heading is then `display_name()`, the city
after it in the caption (`PlayerAreaView.caption_line()`), and the strips
and seat view show `name_and_city()`. Single-player snapshots have no
name, so everything reads as before. Tested in `player_name_test` and
`online_game_test`.

### `LoopbackNet` — `Tests/Helpers/loopback_net.gd`

Clients wired straight to a `Lobby`, with no socket. What a client sends
goes to `Lobby.receive()` at once, and every reply lands, already read, in
the inbox of the client it's for. With it, `online_game_test` plays a
whole online game through the real game screen. The host presses buttons
as on the PC or tablet, a friend plays from their own `RemoteMatch`, and
an AI fills the third seat: three age ends, then the score, with "waiting
for 1 player" shown after the host picks.

### The screens probe — `tools/online_probe.gd`

The online screens over real sockets, in a real tree, which the suite
can't run: the screen's own frame loop, its connecting, and its hand-over.
1. A server starts on 127.0.0.1.
2. The online screen is used as a player would: address and name typed,
   *Connect*, *Create a table*.
3. A second client joins by the code.
4. The host sets the last seat to an AI in the lobby and presses *Start*.
5. The game screen takes over and the host plays a whole game through it
   to the score, pressing cards and actions, while the guest picks from
   its own views.

Settings go to a scratch file, never the player's. Three lessons from
making it pass, each a rule for anyone driving these screens:
- **Pick once per decision**, keyed by (age, turn, phase). A yes/no "have
  I picked" flag never clears when your pick is the last one in.
- **Answer the payment prompt whenever it's open.** It finishes a tap
  already made.
- **Never press a card queued for deletion.** A redrawn hand's old cards
  linger to the end of the frame.

### On the tablet

The Android preset now asks for **INTERNET**
(`permissions/internet=true` in `export_presets.cfg`), without which the
tablet can't reach the server. Rebuild with `tools/android.sh`.

## Online: dropping out and coming back — session ON6

A player's connection can drop at any time: a Wi-Fi blink, the tablet
sending the game to the background, the server restarting. ON6 makes each
of those a pause, not the end.

### The device key

```gdscript
# Settings
device_key() -> String                 # made once (16 random bytes, hex), saved in [player] key=
var online_table: String               # the last table's code, filled into the join box; cleared at the game's end
# TableProtocol
const KEY_LENGTH := 32
create_message(name, players, timer, seats, key := "") / join_message(code, name, key := "")
static is_key(value) -> bool           # 32 of 0-9 a-f
```

Each device makes a random key once and sends it with create and join. The
server keeps it with the seat and never sends it anywhere. A join to a
started table whose key is a seat's takes that seat back, whatever name is
typed; without the key, a started table turns you away. A key is optional
in the protocol: a seat joined without one simply cannot be rejoined.

### `Table` and `Lobby` (ON6 additions)

```gdscript
# Table
static create(code, host, host_name, players, timer, seats, host_key := "") -> Table
join(client, name, key := "") -> String            # "this device already has a seat" before the start
seat_for_key(key) -> int,  client_at(seat) -> int,  is_finished() -> bool
empty_since() -> float                             # when the last person left a started game; -1 while anyone is there
decision_count() -> int                            # the save changes when this does
rejoin(client, seat, now) -> Array[Dictionary]     # the table, and everyone's views
to_dict() -> Dictionary                            # seats, names, keys, levels, and the game as a SavedGame
static restored(code, timer, kinds, names, levels, keys, game, now) -> Table   # every person away
# Lobby
const ABANDONED_SECONDS := 3600.0
var store: TableStore                               # null keeps nothing
restore(tables: Array[Table]) -> void
```

- **Rejoining.** The seat's stand-in stops; everyone is told the seat is
  back and the rejoiner gets their view. If the server still thinks the
  seat's old connection is open, that connection is told "you rejoined
  this table from another connection" and forgotten.
- **Nobody connected, the game waits.** No stand-in plays and no timer
  runs while a started table has nobody connected. Otherwise a table of one
  person and AIs would play itself to the end the moment that person's
  Wi-Fi blinked, and so would every table after a restart. When someone
  rejoins, the clock starts afresh.
- **Kept for an hour.** A started game nobody is connected to is dropped
  after `ABANDONED_SECONDS`. A finished game nobody is at is dropped at
  once, as before.

### `Match.decision_count()`

The number of decisions recorded, without copying them: the lobby asks it
after every message to see whether a table's file needs writing.

### `TableStore` — `Scripts/Game/table_store.gd`

```gdscript
extends RefCounted
const DEFAULT_DIR := "user://server/tables",  EXTENSION := ".json",  BAD_SUFFIX := ".bad"
_init(dir := DEFAULT_DIR)
path(code) -> String,  write(table) -> bool,  delete(code) -> void
read_all(now) -> Array[Table]            # every table rebuilt; problems lists what was set aside
from_dict(data, now) -> Table            # null with the reason in `error`
var problems: Array[String],  var error: String
```

One file per started table, about 2 KB, written after each of its
decisions (beside and renamed over, as `SaveStore`), removed when the game
ends or the table is dropped. Every field is checked on reading, and the
game must replay. **A file that doesn't read is renamed `.bad`**, so it is
reported once and never stops the server starting. A pick in a turn that
hadn't resolved isn't saved, so after a restart that seat is asked again.

`ServerMain` reads the folder at start, logs each table restored and each
file set aside, and hands the store to the lobby.

### `Reconnector` — `Scripts/Game/reconnector.gd`

```gdscript
extends RefCounted
const RETRY_SECONDS := 2.0,  GIVE_UP_SECONDS := 60.0
_init(connect: Callable, code, name, key)   # connect() returns a NetClient already connecting
start(now),  done(),  is_trying() -> bool,  has_given_up(now) -> bool
poll(now) -> NetClient                      # once open and the join sent; null while trying
```

### `RemoteMatch` (ON6 additions)

```gdscript
rejoin_with(connect: Callable, name, key) -> void   # without it, a lost connection closes the game
is_reconnecting() -> bool
```

When the connection closes by itself (not by `leave()`), the game tries
again every 2 s with a join carrying the code, name and key. A pick
meanwhile is refused ("not connected to the server"). The first view on the
new connection ends it. It gives up with `closed` after a minute, or at once
if the server refuses the rejoin ("there is no table KPRT").

`OnlineScreen` hands the game a way to reconnect (`connection_to(url)`) as
it starts, sends the key with every create and join, and fills the join
box with the last table. `GameController.online_status()` takes
`is_reconnecting` and then says only " -- reconnecting...".

### Versions

`Protocol.VERSION` is 2. **A refusal's shape never changes**, so a device
reads the server's refusal whatever its version. A message of another
version is refused saying which side needs updating
(`Protocol.version_problem(theirs, on_device)`): the server tells an old
device "your game is older than the server's ... update your game"; a
device reading a newer server says "update this game".

### The rejoin probe — `tools/rejoin_probe.gd`

Over real sockets on 127.0.0.1: a host (a reconnecting `RemoteMatch`) and a
guest start a table with an AI. The host's connection is cut mid-game and
its game reconnects by itself; then the server stops and a new one starts
on the same port from the tables folder, the host's game finds it, the
guest rejoins with its key, and they play to the score. Tables go to a
scratch folder.

## Online: the built-in server — session ON7b

### `ServerAddress` — `Scripts/Game/server_address.gd`

```gdscript
extends RefCounted                     # all static; loads nothing
const BUILT_IN := ""                   # the owner's Tailscale Funnel address, once it exists (wss://...)
static var built_in := BUILT_IN        # tests stand in their own
static chosen(override) -> String      # Settings' Server if set, else the built-in one; "" for neither
static url_for(typed) -> String        # "192.168.1.5" -> "ws://192.168.1.5:7777"; "wss://h" or "https://h/" -> "wss://h:443"; "" if not an address
```

**Players never type an address** (the owner's choice, 2026-09-26).
`OnlineScreen` connects to `chosen(Settings.online_address)` as it opens.
The connect box shows only when that fails or there's no server at all,
and an address typed there is remembered as the override, unless it is
the built-in one. **Settings → Server** (`%Server` in `settings.tscn`) sets
or clears the override, saved as typed while it is an address or empty.

**Why a class of its own.** It started in `OnlineScreen`, which preloads
the game scene, which holds the settings screen. Once the settings screen
read the address from `OnlineScreen`, that made a preload loop, and
`game_controller.gd` stopped loading. Keeping the address in a class that
preloads nothing breaks it.

### The Windows build — `tools/windows.sh` (ON8)

Exports the "Windows Desktop" preset (release, x86-64, the game packed
into the exe) to `Builds/<version>/Windows/7 Wonders.exe` and zips it for
friends. The preset is in the git-ignored `export_presets.cfg`, added by
hand 2026-09-27 with `application/modify_resources=false` (no rcedit).

### The server launcher — `tools/start_server.bat`

Double-clicked, it runs the server in a window of its own, from wherever
the repository is (`%~dp0..\7-wonders`). Closing the window stops the
server; games in progress are kept (ON6). It waits for a key after the
server stops, so an error stays readable. The owner's guide is
`docs/18-hosting-guide.md`.

## The game's version — 2026-09-28

### `GameVersion` — `Scripts/Game/game_version.gd`

```gdscript
extends RefCounted                     # all static
const VERSION := "1.0.0"               # MAJOR.MINOR.PATCH, each under 100
const RELEASED := "2026-09-28"
static text() -> String                # "Version 1.0.0 (2026-09-28)"
static code() -> int                   # Android's number: 1.2.3 -> 10203
```

**The one place the version is written.** The settings screen shows
`text()` at its foot (`%Version`, a `Caption` label above *Close*). The
build scripts read `VERSION` from this file (`tools/version.sh`): the
Android preset's `version/code` and `version/name` are written from it
before each export, and both builds are named for it and go to
`D:\Godot\Godot Projects\Builds\<version>\`. `CHANGELOG.md`, at the
repository root, has an entry per version; `version_test` fails when its
newest entry isn't this version. Separate from `Protocol.VERSION`, which
counts changes to the online messages only.

**To release a version:** raise `VERSION` and `RELEASED`, add its entry at
the top of `CHANGELOG.md`, run the suite, then `bash tools/android.sh` and
`bash tools/windows.sh`, and copy `CHANGELOG.md` into the release folder.

## Art first — session V2, checked in a real tree

Two throwaway probes in the repo-root `Logs/` (git-ignored), run the way
*Measuring a real tree* describes:

- **`2026-09-23_art-probe.gd`** lays `game.tscn` out at three, four, five and
  seven players, on turn 1 and with finished cities, and prints the drawn
  size of every piece of art, the smallest band any city stack shows, any
  stack that overflows its slot, and the large views' panels. The numbers,
  before and after, are in docs/14, *V2*.
- **`2026-09-23_v2-play-probe.gd`** pushes real pointer and key events into
  the viewport — `Viewport.push_input()` — for what only routing can show,
  then plays whole games through the new taps: each move a card tapped and
  the matching action pressed in the large view, the dig and the seventh card
  through their prompts. Four games, 72 moves, two digs and a seventh card,
  each to the score screen, no engine errors. Routing: a click on a card's
  band in a stack opens that card and not the one over it; a click outside
  the large view closes it and plays nothing; Escape over the seat popup and
  a card closes the card, and a second Escape the seat.

---

## The theme — session W

The contract, the audit and the reasoning are in docs/14, *W — dress it*.
What exists:

| | |
|---|---|
| `Resources/Themes/parchment_gold.tres` | the one theme: fonts, style boxes, icons, all sub-resources of this file |
| `Tools/build_theme.gd` | builds it: `godot --headless --path <project> --script res://Tools/build_theme.gd`. **Edit the tool, not the `.tres`** — the next run overwrites it. Each run also re-rolls the sub-resource ids, so the `.tres` diff is noisy; the tool's diff is the one to read |
| `gui/theme/custom` | the project setting that applies it everywhere — set by the owner in the editor |

**Scenes choose a look by name, never by style.** A node's
`theme_type_variation` names one of the theme's variations; nothing sets a
colour, font, size, style box or icon on a node. `Tests/UI/theme_test.gd`
reads every scene and every UI and Game script for overrides, and checks that
every variation named exists as a variation of that node's own type.

| Variation | Base | Where |
|---|---|---|
| `Heading`, `TitleDisplay`, `SeatName`, `Caption`, `ColumnHeader`, `TableLabel` | Label | panel titles; the menu title; seat names; captions, notes and stack counts; grid headers and stage names (set in code); text on the table |
| `ModalPanel`, `InsetPanel` | PanelContainer | menus and popups; the wonder's effects zone. Plain `PanelContainer` is a seat |
| `PrimaryButton`, `CloseButton`, `ArtButton`, `SeatStrip` | Button | the forward action; Close with its cross; card art and the board's `%Tap`, which draw nothing behind the art; the compact strips |
| `TableBackdrop`, `Scrim` | Panel | the roots of `game` and `new_game`; the roots of the six popups and prompts |

**Roots became `Panel`s.** `game.tscn`, `new_game.tscn` and the six popup
scenes had a bare `Control` root, which draws nothing, so the table showed
the window's grey and a popup did not dim what it covered. A `Panel` is a
`Control`, so the scripts (`extends Control`) and every test were unchanged.

### `LayeredStyleBox` — `Scripts/UI/layered_style_box.gd`

```gdscript
@tool
extends StyleBox
@export var layers: Array[StyleBox]          # drawn in order, first at the back
@export var insets: PackedFloat32Array       # per layer, from the edge; missing is 0
inset_of(index: int) -> float
```

A `PanelContainer` draws one style box; parchment plus a gold frame is two.
Content margins are the box's own. Its drawing is tested with spy layers: a
headless run draws no pixels but does call every `_draw()`.

### `ThemeIcon` — `Scripts/UI/theme_icon.gd`

```gdscript
extends TextureRect
const THEME_TYPE := &"GameIcons"
var icon_name: StringName                    # coin, shield, laurel, stage_built, stage_open
_init(name_in_theme := &"")
```

Texture, tint (the colour of the same name, if any) and size (`icon_size`)
all from the theme, re-read on `NOTIFICATION_THEME_CHANGED`. A name the
theme lacks draws nothing — not Godot's placeholder. Ignores the mouse.

### `IconCount` — `Scripts/UI/icon_count.gd`

```gdscript
extends HBoxContainer
@export var icon_name: StringName
show_value(value: String, words: String) -> void   # words: the tooltip, "3 coins"
value() -> String,  words() -> String,  icon() -> ThemeIcon
```

Where S–V4 wrote "3 coins": the coin, then "3". Builds its children in
`_init`, so a scene needs only the node and `icon_name`, and it can be filled
before it is ready. Used for coins and shields in `PlayerAreaView`,
`PlayerStripView` and `SeatPopup`, and the token total in `TokenRowView`.

### What headless tests cannot see about themes — verified on 4.7.2

- **A `theme_type_variation` does not resolve out of a live tree.** Not from
  the project theme, not from a parent's `theme`: an out-of-tree `Label` with
  variation `Heading` reports size 18, the same label in a real tree 26. A
  node's *own* `theme` does resolve its variation. So the suite checks
  variations by name and base, and a real-tree probe checks what they draw
  (below).
- **An explicit type does resolve** — `get_theme_icon(name, &"GameIcons")`
  — which is why `ThemeIcon` names its type, and why the suite can check the
  icons on real scenes.
- **`NOTIFICATION_THEME_CHANGED` is not sent out of a tree** when `theme` is
  set; a tree sends it as a node enters. Tests send it by hand, as they do
  `NOTIFICATION_READY`. `CardView` and `ThemeIcon` redraw on it, so a card
  dimmed or an icon made before its theme reached it is right on arrival.
- **`--script` runs do load `gui/theme/custom`**, so once the setting is made
  the suite sees the theme as the game does. Until then `theme_test` fails
  three checks and says why.
- **To check the setting before it is made**, a file `7-wonders/override.cfg`
  holding `[gui]` / `theme/custom="res://Resources/Themes/parchment_gold.tres"`
  overrides project settings at startup without touching `project.godot`.
  Used in session W for the verification runs, and deleted after each.

### Checked in a real tree

`Logs/2026-09-23_theme-probe.gd` (git-ignored) walks every visible `Control`
naming a variation — the menu, the new-game screen, the game at four and
seven players with the seat view and a card's large view open, the age end
and the dig prompt — and compares each theme item the variation defines with
what the node resolves. All fourteen variations seen on screen, none wrong,
no engine errors. The art probe was re-run too; its numbers are in docs/14.
