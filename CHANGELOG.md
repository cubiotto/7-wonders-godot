# Changelog

What changed in each version of the game, newest first, written for
players. The version is set in `7-wonders/Scripts/Game/game_version.gd`
and shown at the foot of the game's Settings screen; builds are named for
it (`D:\Godot\Godot Projects\Builds\<version>\`).

Versions are MAJOR.MINOR.PATCH: PATCH for fixes, MINOR for anything new you
would notice, MAJOR for a change an older build cannot follow — a save or an
online game it could no longer read.

## 3.0.0 — 2026-11-01

### The Leaders expansion

- **Leaders**, switched on when you make a game, alone or online. Everyone
  starts with 6 coins. Before Age I you draft 4 leaders, keeping one and
  passing the rest on; at the start of each age you recruit one, paying its
  cost, build a wonder stage with it, or sell it for 3 coins.
- All 34 Standard leaders, each with its own effect, and the AI chooses and
  plays them too.
- Two new wonders, **Roma** and **Abu Simbel**, both sides, dealt only in a
  game with Leaders.
- Recruited leaders show on each board as tiles, and as cards in a city's
  own view; tap one to read it. The score has a Leaders line.
- The rules book has a *Leaders* page: how the expansion plays, and every
  leader with its cost and effect.
- A *Leaders* button in the top bar shows the leaders you still hold, any
  time between the questions.
- The leader choices are drawn larger, centred, and your pick is framed.

### The score screen

- *Play again* sits at the right, and keeps Leaders on if the game had them.

### Playing online

- Make a table with Leaders by switching it on beside *Create a table*.
- 3.0.0 cannot play at a 2.x server, nor 2.x at a 3.0.0 one: everyone at a
  table needs the new version.

## 2.2.0 — 2026-10-26

### The game

- *Play again* on the score screen: a new game at once, with the same
  number of players and AI level — new wonders, new cards.

### Playing online

- *Rematch* on the score screen: the same table plays again — same room,
  same people, same AI seats and timer, a new deal. It starts once everyone
  still at the table has tapped it; the score screen shows who is ready.
  If someone has left, an AI takes their seat.
- A 2.1.0 game can still play at a 2.2.0 table, but has no *Rematch*
  button: a rematch waits until that player leaves.

## 2.1.0 — 2026-10-26

### The game

- *Chains* at the top of the table: one tap opens every chain in the game,
  at any moment.
- When the game is over, *Look at the table* puts the score away so you can
  look over every city and board — tap one to open it, as during the game.
  *Scores* brings the score back.

### Playing online

- Beside each player's name: *Choosing* while they pick their card,
  *Picked* once they have.
- Changed your mind? After you pick, your card is framed in gold and you can
  pick again — any card, any way to play it — until the last player picks.
  The last pick is the one that plays.
- A 2.0.0 game can still play at a 2.1.0 server; it just does not show the
  marks or which card it picked.

## 2.0.0 — 2026-10-15

### The game

- Every player's points so far, beside a crown next to their coins and
  shields: what they would score if the game ended now. Open a player's
  board to see the points column by column.
- *Rules*, on the main menu and in the game's *Menu*: a short guide to
  playing, and every chain in the game — which card makes which free — as
  card art.
- Card art, city icons and boards now sit in a thin gilt frame instead of
  casting a shadow.

### Playing online

- The server sends every player's points with the table, so a device and
  the server must both be 2.0.0 to play together. A 1.0.0 game is told to
  update.

## 1.0.0 — 2026-09-28

The first version: the base game of *7 Wonders*, 2nd edition, for Windows
and Android.

### The game

- The whole base game, 2nd edition: 3 to 7 players, three ages, all 80
  cards and all 14 wonder sides, every rule — chains, trading with your
  neighbours, military conflicts, science sets, all ten guilds, and every
  wonder's special power (Babylon's seventh card, Halicarnassus building
  from the discard pile, Olympia's free builds).
- Final scoring in full, with each player's points by category.
- AI opponents at three levels — Easy, Medium and Hard.

### Playing alone

- A game against 2 to 6 AI players, at the size and level you choose.
- The game saves itself after every move: *Continue* on the main menu picks
  it up where you left off.

### Playing online

- *Play Online* connects to the game's server by itself — nothing to type.
- Make a table and share its four-letter code, or join a friend's.
- Fill empty seats with AI at any level, and choose a turn timer: 60 s,
  120 s or none. When time runs out, a card is sold for you.
- You choose your name the first time the game starts; other players see
  it at your table. Change it in Settings.
- If your connection drops, the game takes you back to your seat by itself,
  and an AI plays for you meanwhile. A game with no one connected waits,
  and survives the server restarting.
- PCs and Android phones and tablets play at the same table.

### Looks and sound

- Card and board art at full size, a parchment-and-gold look, and every
  card's full text one tap away.
- Your city's cards shown as small icons on your board, as on Board Game
  Arena.
- Short animations for your moves, sound effects and music, each with its
  own setting.
- Card art, city icons and boards cast a soft shadow.
- On phones, windows that would not fit the screen are drawn smaller to
  fit.

### Known issues

- On a phone, some windows are shrunk rather than laid out for the small
  screen, so their text is small.
- On touchscreens, the discard pile for Halicarnassus' free build scrolls
  only by its scrollbar, not by dragging.
