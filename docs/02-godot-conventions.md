# Godot 4.7 conventions and knowledge

## Read this first: what is verified and what is not

**Verified in this environment:**

- Engine reports `4.7.2.stable.official.ed1daf0bf`
- Binaries: `D:\Godot\Godot Engine\Godot_v4.7.2-stable_win64.exe` (GUI) and
  `..._win64_console.exe` — use the console one for scripted runs, it prints to stdout
- Standard build, **not** .NET → GDScript only, C# unavailable
- Headless runs work against this project
- `project.godot`: GL Compatibility renderer, D3D12 on Windows, `canvas_items`
  stretch with `expand` aspect

**Not verified:** everything else below is general Godot 4 practice. It is
reliable, but that is not the same as having checked it against 4.7.2. Anything
version-sensitive gets checked before use, never assumed.

### How to check an API properly

```bash
"D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe" --headless --doctool <out_dir>
```

This dumps the engine's full class reference as XML. Grep it for the class,
method or signal in question. That is the installed engine describing itself —
the only authority that matters.

To check behaviour rather than existence, write a throwaway script and run it:

```bash
"D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Godot/Godot Projects/7 Wonders/7-wonders" --script res://Tools/scratch.gd
```

What is never acceptable: writing the call, shipping it, and finding out later.

---

## GDScript style

### Always statically type

```gdscript
var shields: int = 0
var card: CardData = null

func can_afford(card: CardData, city: City) -> bool:
    ...
```

Use `:=` where the type is unmistakable from the right-hand side
(`var total := 0`). Typed GDScript is meaningfully faster and, more importantly,
catches the class of mistake this project will actually make — passing a
`CardData` where a `CardView` node was expected.

### Script skeleton, in this order

```gdscript
class_name CardView
extends Control

signal card_selected(card: CardData)

enum State { IDLE, HOVERED, SELECTED }

const HOVER_LIFT := 24.0

@export var card_data: CardData
@onready var _art: TextureRect = %Art

var _state: State = State.IDLE

func _ready() -> void:
    ...
```

Order: `class_name` → `extends` → `signal` → `enum` → `const` → `@export` →
`@onready` → plain vars → built-in callbacks → public methods → `_private` methods.

---

## Node and scene rules

### Never address nodes by path string

```gdscript
# Breaks the moment anyone reorganises the scene
@onready var label = get_node("../../Panel/VBox/Label")

# Survives reorganisation
@onready var _label: Label = %CostLabel      # scene-unique name
@export var target_container: Control        # wired in the inspector
```

Mark a node unique with right-click → *Access as Unique Name*; it then answers
to `%Name` from anywhere in that scene.

### Signals up, calls down

A parent may call methods on its children. A child must never reach up into its
parent — it emits a signal and lets whoever cares connect. This is what keeps a
`CardView` reusable in the hand, the city, and the discard viewer.

```gdscript
# in CardView
card_selected.emit(card_data)

# in the parent
_card_view.card_selected.connect(_on_card_selected)
```

### Scene composition

Small scenes that slot into bigger ones. `CardView` knows how to draw one card
and nothing else. `HandView` arranges a row of them. `PlayerArea` owns a
`HandView`, a `CityView` and a `WonderBoardView`. Each is independently openable
and testable in the editor.

---

## Resources (`.tres`) — how card data works

A `Resource` is a plain data object Godot can save to disk and edit in the
inspector. This is how every card is defined.

```gdscript
# Scripts/Resources/card_data.gd
class_name CardData
extends Resource

@export var id: StringName
@export var title: String
@export var age: int = 1
@export var color: Enums.CardColor
@export var art: Texture2D
```

`class_name` registers it engine-wide, so `Data/Cards/age1/lumber_yard.tres` can
be created from the *Create Resource* dialog and edited with real dropdowns
instead of raw text.

Rules:

- `.tres` files hold **values only**. Logic lives in `Scripts/Core/`.
- An `@export`ed `Texture2D` beats a string path: renaming art keeps the link,
  and a broken reference surfaces at import rather than at runtime.
- Resources are shared by default. When mutable per-game state is needed,
  `duplicate()` it. Card *definitions* are immutable and must never be mutated.

---

## UID files — do not lose these

Godot 4.4 introduced stable UIDs. Each script and asset gets a sidecar
(`card_data.gd.uid`) and scenes reference assets by `uid://…` rather than by path.

**Commit every `.uid` and `.import` file.** Deleting them silently breaks
references across the project, and the damage surfaces much later. The
`.gitignore` at the repo root calls this out explicitly.

---

## UI for a card game

- Build with `Control` nodes and containers (`HBoxContainer`, `VBoxContainer`,
  `GridContainer`, `MarginContainer`). The project stretches to the window, so
  hand-placed pixel coordinates will break at other resolutions.
- Card art displays in a `TextureRect`, typically with
  `stretch_mode = STRETCH_KEEP_ASPECT_CENTERED`.
- Use `Sprite2D` only for free-floating world objects. A hand of cards is UI.
- Handle clicks with `_gui_input(event)` on the `Control`, not `_input`.
  `_input` fires for the whole window and will fight the UI.
- Put colours, fonts and panel styles in a `Theme` in `Resources/Themes/`, so
  restyling happens in one place.
- `mouse_filter` matters: a `Control` set to `IGNORE` passes clicks through,
  `STOP` swallows them. Most "my button does not work" bugs are this.

## Animation

Use `create_tween()`, not manual `_process` counters:

```gdscript
func lift() -> void:
    var tween := create_tween()
    tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
    tween.tween_property(self, "position:y", position.y - HOVER_LIFT, 0.15)
    await tween.finished
```

Tweens clean themselves up and can be awaited. For anything hand-authored or
multi-track, use an `AnimationPlayer` with libraries stored in `Animations/`.

**Never `await` inside `Scripts/Core/`.** The rules engine resolves instantly;
the UI is what takes time to show the result.

## Autoloads

Register in *Project Settings → Autoload*. Reserve them for genuinely global,
single-instance concerns:

| Autoload | Purpose |
|---|---|
| `Logger` | Levelled logging to `user://logs/` |
| `Settings` | Persisted user preferences |
| `SceneRouter` | Scene transitions |
| `AudioBus` | Sound playback |

**The game state is not an autoload.** It is owned by the game controller and
passed explicitly. A global mutable game state makes the AI's
simulate-and-compare impossible, and it is the most common architectural mistake
in hobby card games.

---

## Gotchas worth knowing up front

- **Cyclic `preload`** between two scripts fails at parse time with a confusing
  error. Break the cycle with `load()` at runtime, or a shared third script.
- **`@onready` runs after `_init` but before `_ready`.** An `@onready` var is
  `null` inside `_init`.
- **`queue_free()` is deferred.** The node still exists for the rest of the
  frame. Check `is_instance_valid()` before touching something you freed.
- **Integer division.** `5 / 2 == 2` when both operands are ints. Coin-to-VP
  scoring is `coins / 3` with truncation, which happens to be exactly the rule —
  but be deliberate about it rather than lucky.
- **`Array` is untyped unless declared.** Prefer `Array[CardData]`, which
  enforces element type at runtime.
- **Dictionary order** is insertion order and is stable — but do not rely on it
  for anything the AI depends on. Sort explicitly.
- **`randi()` uses a global RNG.** Never call it in `Core`; use the injected
  seeded `RandomNumberGenerator` (see [03-architecture.md](03-architecture.md)).

### Checked against 4.7.2, not assumed

Each of these behaves the opposite way to the obvious guess, and each cost real
time before being verified with a throwaway headless script.

- **`PackedInt32Array` assignment shares, it does not copy.** `var b := a`
  followed by `b[0] = 9` changes `a` too. The packed arrays are often described
  as value types; in GDScript they are not. **Call `.duplicate()`** before
  mutating a copy. `CostResolver`'s search recurses on requirement vectors and
  would silently corrupt them without this.
- **Packed arrays cannot be dictionary keys by value.** Two arrays holding the
  same numbers are different keys, so a lookup always misses. Memo caches key
  on a string built from the array instead.
- **Do not name a method `free`, `new`, `set` or `get`.** They exist on
  `Object`, and redefining one is a *parse* error — "the function signature
  doesn't match the parent". The whole class then fails to compile, which in
  GDScript does not stop the program: calls into it return `null` and execution
  carries on. A `static func free()` on `CostPlan` broke the class this way and
  the test suite reported "0 failed" because every affected assertion was
  skipped rather than run. A *runtime* error does the same to the single
  assertion it lands in. `Tests/run_tests.gd` now loads every script up front
  so a compile error is a loud failure.
- **`RandomNumberGenerator`: assigning `seed` resets `state`.** To restore a
  generator mid-stream, set `seed` **first**, then `state`. The other order
  silently rewinds it to the beginning of the sequence, which looks like
  working determinism right up until a clone diverges. `randi_range(from, to)`
  includes both ends.
- **`load()` cannot tell you a script is broken.** A script that failed to
  parse is still cached and still returns non-null, as a `GDScript` with no
  class attached. **`can_instantiate()` is the reliable check** — false for a
  broken script, true for a good one. `CACHE_MODE_IGNORE` does not help.
- **`as` binds more loosely than `==`.** `x == [3, 7] as Array[int]` parses as
  `(x == [3, 7]) as Array[int]` — a cast of a bool, which is a *parse* error
  that takes the whole file down. This has bitten this project twice. Compare
  the elements, or parenthesise. The same trap applies to `as` beside any
  other operator.
- **A new `class_name` is invisible until the project is reimported.** Add a
  script with `class_name Foo` and the next `--script` run fails with
  `Identifier "Foo" not declared`, because the global class cache has not been
  rebuilt. Run `--import` first, every time a new `class_name` appears:
  ```bash
  godot --headless --path <project> --import
  ```
- **An unhandled script error inside `_initialize()` hangs a `SceneTree`
  script.** Execution abandons the function, so `quit()` is never reached and
  the process runs until something kills it. Anything driven from
  `_initialize()` should be reached through data (a list of paths) and checked
  before use, rather than referenced by `class_name` — a reference to a class
  that failed to parse is itself a parse error in the referring file, which
  takes the runner down with it.

## Art import

Card PNGs are UI images, not pixel art:

- **Filter:** on — they get scaled
- **Mipmaps:** on if cards ever render below native size
- **Compression:** `Lossless` while iterating. Only consider VRAM compression if
  memory becomes a real problem; it visibly degrades small card text.

Import settings live in the `.import` sidecar beside each asset and are
committed. Change them in the editor's *Import* dock, never by hand.

## Running headless

```bash
"D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Godot/Godot Projects/7 Wonders/7-wonders" --script res://Tests/run_tests.gd
```

```bash
"D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Godot/Godot Projects/7 Wonders/7-wonders" --import
```

A `--script` run needs the script to extend `SceneTree` or `MainLoop`. This is
what makes the pure `Core` layer testable without ever opening the editor.
