# 7 Wonders in Godot

A digital version of Antoine Bauza's board game **7 Wonders**, made in
[Godot 4](https://godotengine.org/) as a project for learning how games are
built.

I started this knowing nothing about game development. The goal was never
to ship a product; it was to learn how a real game is put together, from
the rules engine to the menus, sound, saving and online play, by building
one I already love to play.

> **This is a fan-made learning project.** 7 Wonders, its artwork and its
> rulebooks belong to Repos Production and their artists. Nothing here is
> for sale, and none of it is affiliated with or endorsed by them. If you
> enjoy the game, please buy the real thing.

## What it can do

- **The full base game, 2nd edition rules**: 3 to 7 players, all 80 cards,
  every wonder on both its Day and Night side, chains, trading with
  neighbours, military, science sets and every guild.
- **The Leaders expansion**: the leader draft, recruiting a leader each age,
  all 34 standard leaders and the two new wonders. Switch it on when you
  make a game.
- **Computer opponents** at three levels (Easy, Medium, Hard). The AI thinks
  by trying moves on a copy of the game and scoring the result.
- **Online tables**: play with friends over the internet on a server you run
  yourself, mixing people and AI seats, with a turn timer and the ability to
  drop out and rejoin.
- **Saving and continuing**: the game saves after every decision.
- **A tidy table**: card art front and centre, every effect one tap away,
  a points-so-far count, a built-in rules book, animations, music and sound.
- **Windows and Android** (tested on a Galaxy Tab tablet).

## Running it

1. Install **Godot 4.7.2** (the standard build, not the .NET one).
2. Clone this repository.
3. In Godot, choose *Import* and open `7-wonders/project.godot`.
4. Press **F5** to play.

The `7-wonders/` folder is the Godot project. Everything around it (docs,
tools) is support material.

### The artwork is not included

The card, wonder and leader art, the menu background and the official
rulebooks are not in this repository, because they are not mine to share.
The code, the game data and the free interface packs are all here, but the
game expects the card faces in `7-wonders/Assets/Cards/` and the boards in
`7-wonders/Assets/Wonders/`, so it will not look right, and some tests will
fail, until you supply your own images at those paths (see
`docs/06-asset-inventory.md` for the file names and sizes).

To play online you also need your own server: see
`docs/18-hosting-guide.md`, then put its address in the game's Settings.

## Running the tests

The rules are covered by about 5,500 automated checks that run without
opening a window:

```bash
godot --headless --path 7-wonders --script res://Tests/run_tests.gd
```

Replace `godot` with the path to your Godot executable (the `_console` one on
Windows, so you can see the output).

## How the project is organised

The most important idea in the project, and the one I learned the most from,
is keeping **the rules separate from the screen**:

```
Scenes/ + Scripts/UI/   what you see: cards, boards, buttons, animation
        |
Scripts/Game/           the bridge: runs a game and tells the screen what happened
        |
Scripts/Core/           the rules engine: pure GDScript, knows nothing about Godot's screen
```

Because `Core` never touches the screen, a whole game can be played and
tested in a fraction of a second, the AI can try thousands of moves on copies
of the game, and the online server can run the same rules the players see.

Other folders worth knowing:

| Folder | What is in it |
|---|---|
| `7-wonders/Data/` | Every card, wonder and leader as a Godot resource file: data, not code |
| `7-wonders/Tests/` | The automated tests |
| `7-wonders/Tools/` | Small editor scripts that generate the theme, sound list and card data |
| `docs/` | The project's notebook: the rules as implemented, the architecture, and a plan for each stage of the build |
| `tools/` | Shell scripts for building Windows and Android versions, running the server, and mutation testing |

## Things I learned along the way

A few lessons from building this, in case they help someone else starting out:

- **Write the rules first, without any graphics.** Getting a whole game to
  play itself in text made every later step easier.
- **Tests are only worth something if they can fail.** I regularly break the
  code on purpose (`tools/mutate.sh`) to check the tests notice. This found
  more real problems than anything else.
- **Put the game data in data files.** Cards are resource files, not `if`
  statements, so moving to the 2nd edition was mostly regenerating data.
- **Watch real people play.** Most of the screen design changed after
  playtests: cards too small, buttons in the wrong place, clicks lost online.
- **Keep notes.** The `docs/` folder records why each decision was made, which
  saved me many times when coming back to a part weeks later.

## Credits

- **7 Wonders** and **7 Wonders: Leaders** by Antoine Bauza, published by
  Repos Production. Card and board art belongs to them and their artists.
- Interface, icon and sound packs by [Kenney](https://kenney.nl/) (CC0).
- Music from [Pixabay](https://pixabay.com/).
- Body text in EB Garamond (SIL Open Font License).
- Built with [Godot Engine](https://godotengine.org/).
