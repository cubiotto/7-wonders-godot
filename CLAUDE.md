# 7 Wonders — Project Rules

Digital adaptation of Antoine Bauza's **7 Wonders** board game, built in Godot.
This file is the contract for how work happens here. Read it before touching anything.

---

## 1. Project snapshot

| | |
|---|---|
| **Engine** | Godot **4.7.2-stable** (`D:\Godot\Godot Engine\Godot_v4.7.2-stable_win64.exe`) |
| **Build** | Standard, **non-.NET** → **GDScript only. C# is not available.** |
| **Language** | GDScript, statically typed |
| **Renderer** | GL Compatibility, D3D12 on Windows |
| **Dimension** | 2D (`canvas_items` stretch, `expand` aspect) |
| **Git root** | `D:\Godot\Godot Projects\7 Wonders\` (repo root, *not* the Godot project) |
| **Godot project** | `7-wonders\` (this is `res://`) |
| **v1 scope** | Base game only — 3–7 players; single-player (1 human + 2–6 AI) and **online tables** (people and AI, on a server the owner hosts — docs/17) |
| **Wonder sides** | **Both A and B** from the start (decided 2026-09-21) |

**Explicitly out of scope:** Cities / Armada / Babel / Edifice expansions,
the 2-player "Free City" variant, accounts and matchmaking. Do not build
toward them. **Online play joined v1 on 2026-09-25** at the owner's decision
(it was out of scope until then): planned in `docs/17-online-play-plan.md`.
**The Leaders expansion joined on 2026-10-28** at the owner's request:
planned in `docs/19-leaders-plan.md` (sessions LD1–LD10). LD1 (the transcription, every rule question answered in `docs/04`) and LD2 (the 34 Standard leaders and both new wonders as data, `Data/Leaders/`; nothing in Core reads them yet) are done (2026-10-31), and so is LD3 (their 34 faces, `Assets/Cards/Leaders/`). LD4 is done (2026-10-31), as LD4a–d: leader state and 6 starting coins, `LeaderDeal`, `LeaderDraft`, `RecruitResolver`, and `AiArena` playing whole Leaders games headless . LD5 is done (2026-10-31), as LD5a–e: every Standard leader's effect and both new wonders work in Core (the leaders score line, `CostVariants`, `LeaderStages`). LD6 is done (2026-11-01), as LD6a–b: `LeaderAi` makes the AI's four leader decisions; with Leaders on, Hard still wins every strength game (margin +20.8 to +30.3, bar 15), and choosing leaders beats choosing them at random by about 1.6 points a seat (`leaders_strength_test`). LD7 is done (2026-11-01), as LD7a–c: `Match` plays Leaders games (`MatchLeaders`), saves replay them (`SavedGame.FORMAT` 4, `LeaderDecisions`), and online tables play them (`Protocol.VERSION` 4, `LeaderProtocol`, `LeaderCodec`, each seat seeing only its own leaders). LD8 runs as LD8a–c: LD8a is done (2026-11-01), the four leader questions asked by one `LeaderPromptView` and the new-game Leaders switch. LD8b is done too: recruited leaders as tiles on the boards and as art in the seat view, opening large; the score's Leaders column; Roma's words. LD8b2 is done: the rules book's Leaders page. LD8c is done: Leaders at online tables (`RemoteMatch` answers the leader questions, the online screen's switch), version 3.0.0. Next: the owner's screenshots of the new screens, then LD10, their playtest (LD9, Expert leaders, only if wanted).
Do not add speculative hooks "in case we need it later."

---

## 2. Golden rules

1. **Never assume a Godot API — verify it.** My training data may predate parts of
   4.7. Before using an unfamiliar class, method, or signal, confirm it against the
   installed engine (see §9). State plainly when something is unverified rather than
   writing code that looks confident and fails.
2. **The rules engine must not know that Godot exists.** Everything in
   `Scripts/Core/` extends `RefCounted` or `Resource` — never `Node`. No `get_node`,
   no `await`, no signals to scene objects, no `print`. This is what makes the game
   testable and deterministic. See §5.
3. **Never commit `.godot/`.** It is machine-specific cache. Always commit `*.uid`
   and `*.import` files.
4. **One concern per file, one file per concern.** If a script passes ~300 lines,
   it is doing too much — split it.
5. **Everything is data-driven.** Card and wonder behaviour lives in `.tres`
   resources, never hardcoded in `if card.name == "Marketplace"` chains.
6. **Finish what was asked, then stop.** No unrequested refactors, no drive-by
   "improvements" to unrelated files. Note them instead (§8).

---

## 3. Folder map — where things go

`7-wonders/` is `res://`. Put files where this table says, every time.

```
7-wonders/
├── Assets/              RAW IMPORTED MEDIA ONLY. Never put .gd or .tscn here.
│   ├── Cards/           Card art, already sorted by age (75 PNGs) — do not rename
│   ├── Wonders/         Wonder board art, day/night sides (14 PNGs)
│   ├── UI/              Buttons, panels, frames, 9-patch textures
│   ├── Icons/           Resource / science / military / coin icons
│   ├── Fonts/           .ttf, .otf
│   └── Audio/
│       ├── SFX/         Card flips, coin clinks, button clicks
│       └── Music/       Ambient / age tracks
│
├── Data/                GAME DATA as .tres Resources. No logic, only values.
│   ├── Cards/           One .tres per card, subfoldered by age
│   ├── Wonders/         One .tres per wonder board side
│   └── Tokens/          Conflict token definitions
│
├── Scenes/              .tscn ONLY
│   ├── Main/            Boot, main menu, settings, loading
│   ├── Game/            Table, player area, hand, discard pile
│   ├── UI/              HUD, dialogs, tooltips, score screen
│   └── Components/      Small reusable pieces (Card, WonderBoard, TokenRow)
│
├── Scripts/             .gd ONLY
│   ├── Autoload/        Singletons registered in Project Settings
│   ├── Core/            ★ PURE RULES ENGINE — no Node, no engine calls (§5)
│   ├── Game/            Scene controllers — the bridge between Core and Scenes
│   ├── UI/              View-layer scripts
│   ├── Resources/       class_name definitions for Data/ (CardData, WonderData…)
│   └── Utils/           Logger, seeded RNG, small helpers
│
├── Resources/           Engine-level resources: Themes, Materials, StyleBoxes
├── Animations/          AnimationLibrary .tres, tween configuration
├── Shaders/             .gdshader
├── Tests/               Automated tests (headless-runnable)
│   ├── Core/            Rules engine tests — the ones that actually matter
│   └── Helpers/         Fixtures, fake game states
├── Tools/               @tool editor scripts (e.g. card .tres generator)
└── addons/              Third-party plugins. ASK BEFORE ADDING ANY.
```

Outside the Godot project, at the repo root:

```
D:\Godot\Godot Projects\7 Wonders\
├── CLAUDE.md                  ← this file
├── MEMORY.md                  ← index of persistent notes
├── docs/                      ← knowledge base (read these, keep them current)
├── Logs/                      ← DEBUG LOGS. Git-ignored. Never inside res://
├── tools/                     ← dev scripts run from the shell, never shipped (mutate.sh)
└── Game Design Document/      ← source rulebook PDFs (read-only reference)
```

**Debug logs never go inside `7-wonders/`.** Anything under `res://` gets baked
into the exported game. Runtime logs write to `user://logs/`; anything I generate
while debugging goes in the repo-root `Logs/`.

---

## 4. Naming conventions

Follow the official GDScript style guide. No exceptions for consistency's sake.

| Thing | Convention | Example |
|---|---|---|
| Folders | `PascalCase` (matches existing `Assets/`) | `Scripts/Core/` |
| Script files | `snake_case.gd` | `conflict_resolver.gd` |
| Scene files | `snake_case.tscn` | `wonder_board.tscn` |
| Data resources | `snake_case.tres` | `lumber_yard.tres` |
| Classes (`class_name`) | `PascalCase` | `class_name ConflictResolver` |
| Nodes in a scene | `PascalCase` | `HandContainer` |
| Variables / functions | `snake_case` | `var shield_count`, `func resolve_age()` |
| Private members | leading `_` | `_internal_state`, `func _recalculate()` |
| Constants / enums | `SCREAMING_SNAKE_CASE` | `const MAX_PLAYERS := 7` |
| Enum type names | `PascalCase` | `enum CardColor { BROWN, GREY, ... }` |
| Signals | `snake_case`, past tense | `signal card_played`, `signal age_ended` |
| Booleans | ask a question | `is_built`, `has_chain`, `can_afford` |

Card and wonder IDs are `StringName` in `snake_case`: `&"lumber_yard"`,
`&"gizah_night"`. IDs are permanent — renaming one breaks saved data.

---

## 5. Architecture — the one rule that matters most

The game splits into three layers. Dependencies point **downward only**.

```
   Scenes/ + Scripts/UI/        ← Godot nodes, art, input, animation
            ↓  reads state, sends intents
   Scripts/Game/                ← controllers; own the Core instance,
            ↓                     translate Core events into visuals
   Scripts/Core/                ← PURE RULES ENGINE
                                  knows nothing above it
```

**`Scripts/Core/` rules:**
- Extends `RefCounted` or `Resource`. **Never `Node`.**
- No `get_node`, `$`, `await`, `get_tree`, `print`, or `Input`.
- Fully deterministic: same seed + same inputs → identical game, always.
- All randomness goes through the seeded RNG in `Scripts/Utils/`.
  Never call `randi()` or `randf()` directly.
- Communicates outward by **returning** events/results, not by mutating the UI.
- Must be runnable and fully testable headless, with no scene tree.

Why this matters: 7 Wonders has fiddly interacting rules — chains, commerce
discounts, guild scoring that reads neighbours' cities, science `n²` sets. If the
rules live tangled in UI nodes, they cannot be tested and the AI cannot simulate
moves ahead. Keeping Core pure is what makes both possible.

**The AI is a Core citizen.** It plans by simulating cloned game states. It never
reads the scene tree.

---

## 6. Godot-specific rules

- **Static typing is mandatory.** `var x: int = 0`, `func f(a: CardData) -> bool:`.
  Use `:=` when the type is obvious from the right-hand side. Untyped GDScript is
  slower and hides real bugs at exactly the places this project will have them.
- **Never reference nodes by path strings.** Use `@export var target: Node` or
  scene-unique names (`%HandContainer`). `get_node("../../Panel/VBox")` breaks the
  moment anyone reorganises a scene.
- **`@onready` for node references**, assigned at the top of the script.
- **Signals up, calls down.** A child emits; a parent connects. A child must not
  reach up into its parent.
- **UI uses `Control` nodes and containers**, not manual pixel positioning. The
  project stretches to the window; hand-placed coordinates will break.
- **Animate with `create_tween()`**, not `_process` counters.
- **`preload` for known-at-compile-time**, `load` for dynamic. Watch for cyclic
  `preload` between scripts — it fails at parse time with a confusing error.
- **Autoloads are for genuinely global state only** (Logger, Settings, SceneRouter,
  AudioBus). The game state is *not* an autoload; it is owned by the game controller.
- Card art is displayed via `TextureRect` inside Control containers, not `Sprite2D`.

---

## 7. Testing

- Every `Scripts/Core/` file gets tests in `Tests/Core/`.
- Tests must run headless:
  ```bash
  "D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Godot/Godot Projects/7 Wonders/7-wonders" --script res://Tests/run_tests.gd
  ```
- Minimum coverage before any rules feature is called "done". ✅ done, ⬜ not:
  ✅ chain (free) construction · ✅ commerce cost with and without discounts ·
  ✅ conflict resolution · ✅ science `n²` + sets-of-3 scoring · ✅ every guild ·
  ✅ wonder stage ordering · ✅ the 6th-turn two-card case ·
  ✅ coins paid on build, per card and per wonder stage.
- **Report test results honestly.** If tests fail, say so and show the output.
  Never describe something as working because it compiles.
- **Bump `EXPECTED_CHECKS`** in `Tests/run_tests.gd` whenever the number of
  assertions changes. It is a tripwire, not bookkeeping — see §7.1.

### 7.1 Mutation testing — required, not optional

A green suite proves nothing until it has been shown it can go red. Before
calling any rules feature done, **break it on purpose, several ways, and
check the suite notices.** This is the single practice that has found the
most real problems in this project, and every one of them was invisible to a
passing test run:

- three separate defects in the test runner itself — it could report
  "0 failed" while silently skipping assertions, it could hang forever, and
  it could skip a single assertion after a runtime error
- two tests that could not fail at all: one whose scenario never forced the
  behaviour it claimed to test, and one that asserted on hands that were
  already empty
- several genuine coverage gaps, including a whole neighbour side never
  being exercised

Two traps in the method itself, both of which have already caught me out:

1. **Check the mutation actually applied.** An edit that silently matched
   nothing looks exactly like a caught mutation: the suite stays green. Diff
   the file, or print the mutated function, before believing the result.
2. **A mutation that fails to compile proves nothing.** It shows the compile
   gate works, not that the tests bite. Redo it as a change that compiles and
   returns a *wrong answer*.

**Use `tools/mutate.sh <list>`** (repo root, so it never ships with the
game). Each list line is `path/under/7-wonders|literal old|literal new`; it
changes the file, runs the whole suite, restores the file, and prints
caught / SURVIVED / NO COMPILE / NOT APPLIED — the last two being the traps
above, reported rather than mistaken for a catch. About a minute a
mutation; run it in the background and edit nothing it touches meanwhile.

When a mutation survives, the usual cause is a weak test, not a redundant
one. Fix the test.

---

## 8. How we work together

- **Explain game-dev concepts in plain language.** The project owner is new to game
  development. Name the concept, say what it does, say why it was chosen here — no
  unexplained jargon, no assumed Godot knowledge.
- **Ask before:** adding an addon or dependency · changing `project.godot` ·
  restructuring folders · renaming or moving existing art in `Assets/` ·
  deleting anything · any git operation beyond `add`/`commit` on request.
- **Never** push, force-push, or add a remote unless explicitly told to.
- **Never run the Godot editor GUI** without asking. Headless commands are fine.
- **Editor-side setup is available on request.** The owner has offered to make
  changes that really want the editor — registering autoloads (Project
  Settings → Globals) and defining actions (Input Map). Ask when one is
  needed; do not silently hand-edit `project.godot` instead. None is
  outstanding: the logger autoload is registered, as `LoggerGlobal`, and the
  sound one as `AudioBus` (2026-09-25) — see
  §12. No input actions are needed — the game is pointer-and-touch.
- **Out-of-scope problems get recorded, not fixed.** Add them to
  `docs/07-backlog.md` and carry on with the actual task.
- **Update the docs in the same change.** If a decision changes, the doc changes
  with it — a stale knowledge base is worse than none.
- **Flag rule ambiguities rather than guessing.** The rulebook is the authority:
  `Game Design Document/7-wonders-2e-rules.pdf` (2nd edition), with its
  *Description of Effects* and *List of cards and chains* sheets beside it.
  Its verified content is summarised in `docs/04-game-rules-reference.md`. If
  the two disagree, the PDF wins — fix the doc. `7-wonders-rule.pdf` is the
  1st edition, kept as history only.
- **Mirror rulebook work into the shared review doc.** The owner cannot audit
  Godot decisions but *can* audit the game rules. When `docs/04` changes, update
  the Claude Doc mirror so they have something checkable.
- **Diff, don't trust.** When deriving data from the assets or the PDF, verify it
  mechanically against the rulebook's own lists. That check is what found the ten
  missing cards and the mislabelled folders.

---

## 9. Verifying a Godot API

Do this instead of guessing. The installed engine is the authority.

```bash
# Dump the full 4.7.2 class reference to the scratch folder, then grep it
"D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe" --headless --doctool <out_dir>
```

Then search the generated XML for the class or method in question. Also valid:
run a throwaway script headless and check the result. What is *not* valid is
writing the code and hoping.

---

## 10. Git conventions

- Repo root is the git root. Commit the Godot project, the docs, and the GDD PDFs.
- Conventional commits:
  `feat:` · `fix:` · `refactor:` · `test:` · `docs:` · `chore:` · `art:` · `data:`
- Subject in imperative mood, ≤ 72 chars: `feat(core): add conflict resolution`
- Commit logical units. Do not mix a rules change with an art import.
- Commit **only when asked**.
- End commit messages with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  ```

---

## 11. Logging

Use the `Logger` autoload (`Scripts/Autoload/logger.gd`), never bare `print()`.

- Levels: `DEBUG` · `INFO` · `WARN` · `ERROR`
- Runtime output → `user://logs/` (rotated per session)
- Debugging output I generate → repo-root `Logs/` (git-ignored)
- The Core engine does not log. It **returns** an event list; the Game layer logs it.
  This keeps Core pure and makes a full game replayable from its event log.

---

## 12. Starting a session

**Where the work is right now:** Milestones 2 and 3 are both complete.
`Scripts/Core/` plays whole three-age games headless at 3–7 players, scores
them and ranks them, and **every rule in the base game is implemented**:
sessions **G** (`ScopeCounter`, the conditional coins the turn loop owed, the
Craftsmens Guild data fix), **H** (`Scorer`, `ScoreBreakdown`), **I**
(`ScienceScorer`, plus the Laboratory data fix, O11), **J** (commercial, all
ten guilds, Olympia B's copied guild), **K** (`Standings`, and the full-game
test now scores every game), **L** (Halicarnassus' dig through the discard
pile) and **M** (Olympia A's once-per-age free build). 2190 assertions.

**The project is moving to the 2nd edition (2020)** — the owner asked on
2026-09-24. The 2nd edition rulebook (§8) is now the authority and `docs/04`
is rewritten for it. The migration runs as sessions **E1–E6** in
`docs/12-edition-2-migration.md`; **all six are done — the migration is
complete.**
**E1 (source and diff) is done**: 80 cards (was 78), 11 of 14 wonder sides
changed, four rules Core cannot yet express (Olympia Day and Night, Babylon
Night's seventh card as its own turn, the Decorators Guild), three rules
questions the owner has ruled on (`docs/04`, one detail still open), and 13
card faces that do not exist yet. The full
card and wonder transcription is in `docs/12`. **E2 is done**: `Data/` is
regenerated from it, matches it field for field, and `data_integrity_test`
is re-pinned from the rulebook's numbers. **E3 is done**: every test that
failed only because it named 1st edition data is repaired, keeping what it
tested. **E4 is done**: the Decorators Guild, Olympia Day's first card of each
colour and Olympia Night's first and sixth turns free (with the notice the
owner asked for), and Babylon Night's seventh card as a turn of its own; the
1st edition-only effects are deleted. **E6 is done**: all 80 cards carry
their 2nd edition face, cut from the TTS mod's sheets — **300×465, the real
card's shape**, so `CardView.ASPECT` is now 20:31 (was 5:7, 300×420; the
owner chose the true shape over cropping or padding). `ART_PENDING` is gone;
`data_integrity_test` fails on a card without art, a face of another size,
or two cards sharing one. The TTS files are git-ignored and never committed.
**The engine and the art are 2nd edition and the suite is green.** **E5 is
done**: every Milestone 4 bar
passes on the 2nd edition, with room (Hard's average margin +22.4 against a
bar of 15, was +19.2), so nothing was retuned. But the bars are all against
random play, and they hide that **the AI ignores its own wonder** — an
ability stage is worth 0 to `PositionValue`, so Hard raises 0.76 stages a
game (random seats 1.32) and never reaches Olympia Day's or Babylon Night's
new ability. **Fixed in session A1** (`docs/13`, *A1*): wonder abilities are
valued (`free_build`, `extra_turn`, counted from the calendar so using one
never lowers the value), and a coin's flexibility fades to nothing on the
last turn. Babylon Night's seventh card now happens in 11 of 13 games, and
Hard is about two points a seat stronger against the old AI — measured head
to head, because against random every setting looked the same. **3461
checks, `EXPECTED_CHECKS` 3461.**

**Nothing is in flight.** The next milestone is **4, the AI** in
`Scripts/Core/AI/` — a Core citizen that plans by cloning positions, never by
reading the scene tree. It is planned in `docs/13-milestone-4-plan.md`, which
holds the build order (sessions N–Q), the contracts, and three things settled
before any code: a candidate move is applied to a clone inside the AI rather
than through `TurnResolver`, the AI may not read a neighbour's hand, and
`Scorer` alone is a bad evaluation function. **Easy, Medium and Hard are one
evaluation with a per-turn slip rate** (~35% / ~10% / 0), set per seat rather
than per table — decided by the owner 2026-09-22. **Milestone 4 is complete**
(sessions N–Q): a Hard seat wins 2.7 to 7.0 times its fair share against
random at every table size, finishing 12.9 to 24.4 points clear, and the
three levels order correctly. 2323 assertions. **Medium ended up at 20%, not
the ~10% the brief suggested** — at 10% it was indistinguishable from Hard and
beat it at one table size.

Two things from Milestone 4 worth carrying. A weight can be *too small to
function* rather than merely imprecise: production at 1.2 lost to discarding
(worth ~1.45), so the AI sold its whole hand and built 7 structures a game,
while every unit test passed. And **a win rate is a weak instrument** — that
same regression still beat the random chooser 2.7 to 5.6 times over, because
wins saturate against a weak baseline. The margin in points is what moved,
and it is now a bar in its own right.

**Milestone 5, the UI, is under way**, planned in `docs/14-milestone-5-plan.md`
(sessions R–X). **R to V are done, and the milestone's "done when" is met at
desktop size**: a whole game from the menu, at any table size, with every
question the rules ask put to the player — Babylon B's seventh card, the
Halicarnassus dig — an age-end screen and a score screen. `Match`, a pure
turn-loop state machine, reproduces `AiArena` move for move.

**V2 is done** (2026-09-23), added after the owner's first playtest: the
cards and boards were too small to read because the words on them took the
room. Now faces are art only, sized from their space — a card in hand at 57%
of native with seven held (was 23–36%), your board at 41% (was 25%), the city
as overlapping stacks of card art — and every word is one tap away in a large
view. The effect texts were reworded for the player first, in their own
`data:` commit. Numbers and findings in `docs/14`, *V2 — art first*.
**V3 is done** too, asked for after the owner tried V2: a tap on any board
(or strip) opens the **seat view**, about 80% of the screen, holding the
board, its stages, the tokens and the city stacks; the table keeps each
board large with a summary under it (cards per colour, production per turn,
science). A refusal now says what is short ("short of 1 Papyrus") from a new
`CostPlan.shortfall` in Core — found by replaying the owner's playtest from
its log, which the game keeps in `user://logs/` with the seed and every move.
**V4 is done**, asked for after V3: the seat view is a scrolling page —
the board at its file's own size (the owner chose sharp over a full row),
the effects zone under it, the city under that, every card at its file's
own size, 300×465 since E6 (`docs/14`, *V4*). Finger-drag scrolling could not be judged headless and
waits for a device in X. **W is built** (2026-09-23), the parchment-and-gold
theme: one resource, `Resources/Themes/parchment_gold.tres`, generated by
`Tools/build_theme.gd` (edit the tool, not the `.tres`), frame design 027,
body text EB Garamond 18 (the owner's choice, close to Godot's 16). Scenes
pick a look only by `theme_type_variation`; `theme_test` fails on any
override in a scene or script and on any variation name the theme lacks.
**It waits on the owner**: pointing `gui/theme/custom` at the file in the
editor (until then the suite reports three failures that say so) and
screenshots of every screen. Two traps, in `docs/15`: out of a live tree a
variation does not resolve and `NOTIFICATION_THEME_CHANGED` is not sent, so
what variations draw is checked by a real-tree probe, not the suite.
Then **X**, the tablet and phone densities, planned in `docs/14` as X1–X4
(decided with the owner 2026-09-24: tested by PC simulation, not a device;
every opponent a strip on a phone; the runner may gain layout checks, T1).
**X1 is built**: `ScreenFit` scales a handheld's UI by physical size (one
canvas pixel = 0.15 mm), so the canvas width *is* the density — ~1016 on a
phone, ~1445 on a tablet, never under 1920 on a PC. **Simulate a device** with
`-- --screen=2400x1080@400` after the scene path. **X2–X4 are paused by the
owner** (2026-09-24): the tablet fits, the phone is "too small" and can wait.
What is left is listed in `docs/14`, *X — Paused*. **Next is Milestone 6,
*Polish*, planned in `docs/16-milestone-6-plan.md`** (sessions PL1–PL6,
decided with the owner 2026-09-24): save/resume first — autosave, one game,
a save being the seed plus your decisions, replayed and checked step by step
— then settings, then animation (your moves, briefly), then audio (CC0
packs). **PL1 is built**: `SavedGame` (`Scripts/Game/`), with `Match`
recording each of your accepted decisions itself — 36 positions across nine
whole games rebuilt exactly from their saves, a whole game ~1.6 KB. **PL2 is
built**: `SaveStore` (`user://saves/current.json`, written beside and renamed
over), the game saving itself after every decision, *Continue* on the menu,
the new-game question, and a *Main menu* button in the game. A game screen
saves nothing unless told where, so no test can touch a real save. **PL2b is
built** (asked for by the owner): choosing whom to buy from — one seller, a
line under the button; both, a prompt with every way to pay, splits
included (`CostResolver.every_plan()`); the chosen way is what is paid and
what the save replays (`SavedGame.FORMAT` 2). The AI still pays the
cheapest, so its games did not change. **PL3 is built**: `Settings`
(`Scripts/UI/`, not an autoload) in `user://settings.cfg` — music and
sound volumes on real Music and Sound buses (`default_bus_layout.tres`,
built by `Tools/build_bus_layout.gd`), animation speed (stored, hidden until
PL4), borderless fullscreen on a desktop, and the new-game screen's last
choices; a bad value falls back to its own default. Applied at boot and as
each changes, from the main menu's *Settings* or the game's *Menu* (now a
small menu: *Settings*, *Main menu*). **The test runner points `Settings`
at a scratch file before any suite**, so no run touches the player's.
**PL3b is built** (asked for by the owner, from Board Game Arena): under each
full board the city is a row of **tiles**, each the effect band cut from the
card's own face (`CardTile.BAND`), by colour; hover previews the card, a tap
opens it; what does not fit at 32px folds behind "+N ▸", which opens the
whole city (`CityFoldView`). The tiles have a fixed two-row room, so boards
keep their V3 size; the production and science totals moved to the seat view.
**PL4 is built**: `AnimationPlan` (pure — what a turn's events animate, and
when) and `TableAnimator` (the layer over the table that plays it): your
card flies from the hand to its new tile, its wonder stage or your coins,
the coins tick, opponents' new tiles (or strips) glow, and the age-end rows
appear one by one. A picture over the table, never a copy of it; any tap or
key finishes it at once and still does what it was aimed at; *Off* makes
nothing, and neither does anything out of a tree, so no test waits.
After the owner's answers (2026-09-25): your coin change floats up ("+3");
the hover preview is small and no longer fills the screen's height (a wrapping
label in a tooltip must be given its width); the score screen names what each
science symbol of choice counted as (`ScienceScorer.best_wildcards()`,
`ScoreBreakdown.science_choices`) — the engine always picked the best, it just
never said. **PL3c is built**: tiles cut tight to their icons, as Board Game
Arena's, each card's cut measured from its art by `Tools/build_tile_regions.gd`
into `Data/Cards/tile_regions.tres`; brown and grey in a row above the board,
the rest over its art (`WonderBoardView.overlay()`), 36px, badge and stage
slots clear; the row under the board is gone, so boards grew. After the
owner's playtest each cut is **centred on its icons** (each face's own band,
read down its left edge — the scans sit up to 13px apart) and the tiles sit
**right of the badge**, not under it.
**PL5 is built**: the `AudioBus` autoload (registered by the owner) plays a
looping Pixabay track from the first screen on, through every scene change,
and the Kenney CC0 sounds `SoundPlan` (pure) plans for each turn — your card
sliding and landing, a stage's thud, a sale's coins, the others' building
once and quieter, a sword at an age's end — in time with PL4's animations,
and a click on every button (one `node_added` hook). Which file plays for
what is `Resources/Audio/sound_set.tres`, built by `Tools/build_sound_set.gd`.
Headless, every played sound is reported leaked at exit: the dummy driver's.
**Next is PL6**, the owner's check: a whole game, quit and continue, every
setting, listen — the owner's, alongside what follows. **Then online play**,
planned 2026-09-25 in `docs/17-online-play-plan.md` (sessions ON1–ON8): the
owner's PC hosts, reached through a playit.gg tunnel; the server runs every
table's `Match` and sends each seat only what it may see; PC and Android
tablets at one table; AI seats at a chosen difficulty; a 60 s / 120 s / no
limit timer whose timeout sells a card; a dropped seat played by the AI
until its player rejoins. **ON1 is built**: `Match` for any set of human seats (`create_table`, a seat on every call, `act_for()` for the timeout and the stand-in), `SavedGame` format 3. **ON7a is built**, brought forward at the owner's request: the game runs on their Galaxy Tab S10 FE (Android 16), built and installed by `tools/android.sh` over wireless debugging (docs/17). **ON2 is built**: `SeatView`, `ViewCodec`, `Protocol` -- what a seat may know, and the messages (docs/15, *Online*). **ON3 is built**: `Lobby`, `Table`, `TableProtocol` -- tables made, joined by room code and played by message alone, with the turn timer (docs/15, *Online: tables*). **ON4 is built**: `NetServer`, `NetClient`, `RateLimit`, the `-- --server` mode, and the loopback probe `tools/net_probe.gd` (docs/15, *Online: the connection*). **ON5 is done**: *Play Online*, `OnlineScreen`, `RemoteMatch` (a `Match` answered from the server's views), and the game screen online (docs/15, *Online: the screens*); a name chosen at first launch (`NameScreen`), by which players go at online tables. The owner played a whole game between their PC and tablet on 2026-09-26. **ON6 is done** (the owner's PC + tablet check, 2026-09-26): a dropped device rejoins by itself with its device key, a game with nobody connected waits, the server keeps every started table on disk and picks it up after a restart (`TableStore`, `Reconnector`; docs/15, *Online: dropping out and coming back*). **ON7b is done** (2026-09-27; reached through Tailscale Funnel after playit.gg's free tunnels and port forwarding both failed): the game carries the server's address, so *Play Online* connects by itself (`ServerAddress`), a double-click launcher (`tools/start_server.bat`) and the owner's hosting guide (`docs/18-hosting-guide.md`). **ON8 is done** (the owner played two games online with friends, 2026-09-27) -- **the online play plan is complete**: a Windows build for friends on a PC (`tools/windows.sh`, one self-contained exe, zipped) beside the Android APK, and a section of the guide on sending them.
Everything above Core is indexed in `docs/15-ui-api.md`, the UI's
counterpart to `09`. **Version 3.0.0** (2026-11-01, Leaders, built for Windows and Android, rebuilt 2026-11-02 with the leader-hand view and the Play again fixes; 2.2.0 2026-10-26; 2.1.0 the same day, 2.0.0 2026-10-15, 1.0.0 2026-09-28): `GameVersion` holds it, Settings shows it, `CHANGELOG.md` records each version, and the build scripts name their output for it in `D:GodotGodot ProjectsBuilds<version>`. **Points so far and the rules book** (2026-10-11, the owner's ask; released as 2.0.0, Windows built, Android not yet): every seat's `Scorer` total beside a crown, by column in the seat view, sent online (`Protocol.VERSION` 3); *Rules* on the main menu and in the game's *Menu* — a short guide and every chain as card art, read from the cards (`ChainList`; docs/15, *The rules book*). The drop shadow on card art, tiles and boards is replaced by a gilt frame (2026-10-12; docs/14, *The shadow is gone*). **Who has picked, and changing a pick** (2026-10-25, in 2.1.0): a "Choosing" / "Picked" mark on every person's board at a table of two or more people (`DecisionMark`), your pick framed in the hand and changeable until the last pick; the server now accepts a changed pick (`SavedGame.play()` used to refuse it); no protocol change (docs/15, *Who has picked*). **Chains in one tap and the finished table** (2026-10-26): a *Chains* button in the game's top bar opens the rules book on its Chains page; the score's *Look at the table* puts it away to look at the boards, and *Scores* brings it back (docs/15, *The top bar*). **A quick rematch** (2.2.0): online everyone taps *Rematch* on the score screen and the same table plays again once all still there have, a leaver's seat going to a Medium AI; alone, *Play again* (docs/15, *A quick rematch*). **5479 checks, `EXPECTED_CHECKS` 5479.**
Decided with the owner 2026-09-22: faithful-ancient look, **landscape
locked**, one layout family at three densities (desktop, tablet, landscape
phone), Android built-for but exported in a later milestone, and at 5+
players distant seats become compact strips that open on **tap** — hover does
not exist on a touchscreen and may never be the only path to anything.

**Scripts reach the Logger by `preload`, not by its autoload name** — a
`--script` run never registers autoload names, so `Logger.info()` would not
compile in the test suite. See `docs/15`.

No editor-side job is outstanding. The logger autoload is registered as
**`LoggerGlobal`**, not `Logger`: Godot 4.7.2 has a built-in `Logger` class
and an autoload cannot shadow it (found 2026-09-23). The sound autoload is
**`AudioBus`** (`Scripts/Autoload/audio_bus.gd`, registered 2026-09-25).
The main scene and the 1920×1080 base viewport are set. There is no
minimum-window-size project setting in 4.7, so `boot.gd` sets it in code. No
input actions are needed — the game is pointer-and-touch.

Context is finite and this project has fourteen docs. Do not read them all.
The order below is designed so that most tasks need the first three items
only.

1. **This file** — always loaded.
2. **`docs/09-core-api.md`** — every type in `Scripts/Core/` and
   `Scripts/Resources/`, signatures only. **Read this instead of opening the
   source files** to recall a field name or a constructor. For anything above
   Core — `Scripts/Game/`, `Scripts/UI/`, `Scenes/`, and how UI code is tested
   — the same job is done by **`docs/15-ui-api.md`**.
3. **`docs/19-leaders-plan.md`** — what is built, what is next, and the
   intended contract for each remaining session. (`11`, `13`, `14`, `16` and `17` are
   the finished milestones; open them only for a decision made there —
   `14` also holds the paused phone work.)
4. **Only then** the one doc the task actually needs:
   rules question → `04` · data shapes → `05` · Godot API → `02` ·
   why Core is pure → `03` · art → `06` · known issues → `07` ·
   where card data came from and where it is wrong → `08` · running the
   online server (the owner's guide) → `18`.

**Working rules that follow from this:**

- **One class per session.** Build it, test it, commit it, stop. Half-finished
  work across three classes costs a re-read of all three next time.
- **Do not re-read a file already in this conversation.** If it was edited, the
  edit succeeded — the tool errors when it does not.
- **Grep test output, never dump it.** `| grep -E "FAIL|passed,"` is enough.
  A full run is 900+ lines of section headers.
- **`--check-only` before a full run** when the change was large. A parse error
  costs one cheap command instead of a whole test cycle.
- **Update `docs/09` in the same change** as any new or changed public member.
  It is only worth reading if it is trustworthy.

**What belongs in memory, and what does not.** Memory is loaded on *every*
session whether relevant or not, so it is a fixed cost — keep it to things no
file in this repo can tell you: machine quirks and how the owner wants to work.
Project state, API shapes, decisions and rules belong in `docs/`, which is
version-controlled, reviewable, and read only when needed.
