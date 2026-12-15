# Asset inventory

Current as of 2026-09-24, after the 2nd edition card faces (migration session
E6). History of what was wrong and how it was fixed is in
[07-backlog.md](07-backlog.md) and [12-edition-2-migration.md](12-edition-2-migration.md).

## Card art — `7-wonders/Assets/Cards/`

**80 JPEGs, 300×465, 2nd edition (2020).** One per base-game card, exactly
matching `Data/Cards/`. Art only: every word is in the tap-to-open detail view.

| Folder | Cards | Contents |
|---|---|---|
| `Age_I/` | 27 | 10 brown · 3 grey · 4 blue · 4 yellow · 3 red · 3 green |
| `Age_II/` | 23 | 4 brown · 3 grey · 4 blue · 4 yellow · 4 red · 4 green |
| `Age_III/` | 30 | 5 blue · 5 yellow · 5 red · 5 green · 10 purple (guilds) |

Filenames are `UPPER_NAME.jpg`, and each card's `art` field in
`Data/source/base_cards.json` names its file. Loom, Glassworks and Press exist
in both Age I and Age II as different cards, so they appear in both folders
(ids `_1` / `_2`). Two names keep their 1st edition spelling so no path moved:
`CARAVANSARY.jpg` (Caravansery) and `TOWNHALL.jpg` (Town Hall).

**300×465 is the real card's shape** (65×100 mm, 20:31). The 1st edition set
was 300×420 (5:7); E6 changed `CardView.ASPECT` and `NATIVE_SIZE` to match
the new faces rather than crop or pad them (owner's choice, 2026-09-24).
`data_integrity_test` fails on any face of another size, and on two cards
sharing one file.

Cut from the Tabletop Simulator mod's card sheets — how, and the traps in its
layout, in [12-edition-2-migration.md](12-edition-2-migration.md) under *E6*.
The cells are ~376–403 px wide, so every face is scaled **down**, never up.
The mod is git-ignored and never committed; the faces are the only thing
taken from it.

**Before E6** the folder held 78 1st edition faces from
`github.com/kavispires/7wonderscardsearch` ([08-data-source.md](08-data-source.md)),
which had replaced 75 dark PDF rips on 2026-09-21. Both are in git history
only.


**Leaders expansion (LD3, 2026-10-31).** `Assets/Cards/Leaders/` holds the 34
Standard leaders' faces, 300×465 JPEGs cut from the mod's leader sheet the E6
way. How, in that folder's `README.txt`.

## Wonder art — `7-wonders/Assets/Wonders/`

14 WebP files, 7 cities × 2 sides, each 1000px wide and 480–485px tall —
about 2.07:1. Read from the file headers 2026-09-23.

| Asset name | City | Rulebook name |
|---|---|---|
| `Alexandria` | Alexandria | Lighthouse of Alexandria |
| `Babylon` | Babylon | Hanging Gardens of Babylon |
| `Ephesos` | Ephesus | Temple of Artemis in Ephesus |
| `Gizah` | Giza | Pyramids of Giza |
| `Halikarnassos` | Halicarnassus | Mausoleum of Halicarnassus |
| `Olympia` | Olympia | Statue of Zeus in Olympia |
| `Rhodos` | Rhodes | Colossus of Rhodes |

Filenames use Greek/German transliterations; the rulebook uses English.
`WonderData.id` follows the **asset** spelling (`gizah_a`) so art paths and ids
cannot drift apart; `city_name` carries the English form for display.

**Leaders expansion (2026-10-31).** Four more: `Roma` and `AbuSimbel`, both
sides, added by the owner. Abu Simbel is 1000×491. Roma came at 687×334 and
was scaled up to 1000 wide (Lanczos) so it draws the size of every other
board; it looks a little softer. Its originals are in the repo-root `Logs/`
only. Neither board is in `Match.WONDER_IDS`, so base games never draw them.

> **These files were broken until 2026-09-21.** All 14 were WebP data saved with
> a `.png` extension, so Godot's PNG importer rejected every one and the art had
> never loaded. They are now named `.webp` and all 14 import cleanly. If you add
> more art, check the real format with `file`, not the extension.

**Still unconfirmed:** that `_day_side` is side A and `_night_side` is side B.
The mapping is now baked into `Data/Wonders/*.tres`, so if it is backwards every
board is mislabelled. Worth one visual check — backlog N4.

## Generated data — `7-wonders/Data/`

| Path | Contents |
|---|---|
| `source/base_cards.json` | 80 authoring rows, human-readable |
| `source/base_wonders.json` | 14 sides, 41 stages |
| `Cards/age1..3/*.tres` | 80 `CardData` resources |
| `Wonders/*.tres` | 14 `WonderData` resources |

Regenerate with:

```bash
"D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Godot/Godot Projects/7 Wonders/7-wonders" --script res://Tools/build_card_resources.gd
```

Then validate:

```bash
"D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Godot/Godot Projects/7 Wonders/7-wonders" --script res://Tests/run_tests.gd
```

## UI art, icons and fonts — for session W

Downloaded by the owner, 2026-09-23; trimmed to what the game uses the same
day. Every pack keeps its licence file beside it; nothing is renamed.

| Folder | What | Files | Licence |
|---|---|---|---|
| `Assets/UI/kenney_ui-pack-rpg-expansion/PNG/` | buttons, panels, sliders | 87 PNG | CC0 (`license.txt`) |
| `Assets/UI/kenney_fantasy-ui-borders/PNG/` | ornamental frames and borders, in several variants | 280 PNG | CC0 (`License.txt`) |
| `Assets/Icons/kenney_board-game-icons/PNG/` | resources, cards, military, coins — at 64px and 128px | 510 PNG | CC0 (`License.txt`) |
| `Assets/Fonts/Cinzel/` | titles and headings — one variable font, every weight | 1 TTF | OFL (`OFL.txt`) |
| `Assets/Fonts/EB_Garamond/` | body text — variable regular and italic | 2 TTF | OFL (`OFL.txt`) |

**What was removed, and why.** The packs arrived with vector (SVG),
spritesheet and tilesheet copies, previews, samples and `.url` shortcuts, and
the fonts with a `static/` folder of 19 fixed-weight files. Godot imports
everything under `res://`, so each would have cost import time and repository
space for files the game never loads (docs/14, *Two Godot-specific traps*).
The variable fonts cover every weight the statics did. All of it can be
downloaded again if ever wanted. Board Game Icons was moved from `Assets/UI/`
to `Assets/Icons/`, where the folder map puts icons, and re-imported there.

### What the theme uses (session W)

`Resources/Themes/parchment_gold.tres` loads 18 of these files (15 textures, 3 fonts), and
nothing else; `theme_test` fails if the theme names a texture outside the
Kenney folders. Nothing was renamed, moved or edited — 9-patch margins and
the gold tint are set in the theme.

| Pack | Files |
|---|---|
| RPG Expansion | `panel_beigeLight`, `panel_beige`, `panelInset_beige`, `buttonLong_beige` (+`_pressed`), `buttonLong_brown` (+`_pressed`), `iconCross_brown`, `iconCheck_bronze`, `iconCircle_brown` |
| Fantasy UI Borders | `Default/Border/panel-border-027`, `Double/Border/panel-border-027` — the frame design picked by the owner |
| Board Game Icons | `Default (64px)/token` (coins), `shield`, `award` (the laurel on the token total) |
| Fonts | both EB Garamond files, Cinzel |

