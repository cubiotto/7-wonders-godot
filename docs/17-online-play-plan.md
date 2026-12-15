# Online play plan

**Status: planned 2026-09-25; ON1, ON7a and ON2 built 2026-09-25, ON3 and ON4 2026-09-26.** Online play joins v1 at the
owner's decision (2026-09-25) — until then CLAUDE.md §1 had it out of scope.
This file follows the rules of 10–16: sessions are ticked off here, and when
code departs from a contract below, the contract changes in the same commit.

---

## Decided with the owner, 2026-09-25

| | Decision |
|---|---|
| **Scale** | 10–30 players at once — a few tables — on one server |
| **Where it runs** | **The owner's own PC**, not a rented server. The server is this same game started in a server mode, with no window |
| **Reaching it** | **A free tunnel** -- playit.gg was planned; **Tailscale Funnel since 2026-09-26** (ON7b), after playit.gg's free tunnels and port forwarding failed: a small program on the owner's PC gives a fixed address friends connect to, whatever the internet provider does — no router settings |
| **Who plays together** | PC and Android at one table. **Android tablets first**; phones wait for the paused phone layout (docs/14, *X*) |
| **Empty seats** | The host chooses, seat by seat: open for a person, or an AI **at a difficulty the host picks** |
| **Turn timer** | Chosen when the table is created — **60 s, 120 s, or no limit** — and fixed for the game |
| **Timer runs out** | **A card of theirs is sold** for 3 coins |
| **A player drops** | **The AI plays their seat until they rejoin**, then hands it back |
| **Changing a pick** (at ON1) | **Allowed until the turn resolves**, as on Board Game Arena: the last pick counts |
| **The stand-in's dice after a restart** (at ON1) | **Not saved.** A restored game's stand-in starts afresh; replay is exact regardless, since its moves are in the save |

## Settled here, the owner may overrule

| | Proposal | Why |
|---|---|---|
| **Which card a timeout sells** | The **leftmost** in their hand as shown | Predictable: a player can see which card goes. Recorded as a decision, so replays need no chance |
| **Timeouts in the prompts** | Babylon Night's seventh card: sold, like any pick. The Halicarnassus dig: declined | The same rule as a pick, and a dig is optional |
| **The AI standing in** | Plays at **Medium** | A dropped player comes back to a fair position, neither thrown away nor played better than they would |
| **Rejoining** | Room code and name, **plus a key the game keeps on the device** | A name alone would let anyone who knows it take the seat |
| **Messages** | Plain text over WebSocket, unencrypted | The game sends picks and names, never passwords. Encryption can come later without changing the game |

---

## How it fits together

```
 Friend's PC / tablet            the owner's PC
 ┌───────────────────┐          ┌───────────────────────────────┐
 │ the game (client) │◄──ws────►│ playit.gg ─► the game, server │
 │ draws, asks, sends│  internet│              mode, no window  │
 └───────────────────┘          │   runs Core: Match per table  │
                                └───────────────────────────────┘
```

**The server is the referee.** Every table's `Match` runs on the server, with
the rules engine unchanged. A device sends "I pick this card this way" and
gets back what its seat may see. It never runs the rules for real.
Three things follow:

- **The seed never leaves the server.** A seed rebuilds every hand, so
  sending it would reveal everyone's cards.
- **Each seat is sent only its own view** — its hand, its options, everyone's
  city, coins and tokens — never another hand, and never the discard pile
  except to the Halicarnassus seat that is digging it (the pile is face down).
- **Everything received is checked.** A message that is too long, badly
  formed, out of turn, or not a legal move is refused. It never reaches the
  engine, and the sender is told why. The server reads no files a message
  names and runs nothing a message says.

**Why WebSocket, and why our own messages rather than Godot's RPCs.**
WebSocket is a connection type that gets through home routers, phone
networks and the tunnel, and works on Windows and Android alike. Godot's
built-in *RPCs* (calling a function on another machine) need both sides to
have identical scene trees at identical node paths. That is fragile here, and
it can't be tested without a network. Plain messages — a `Dictionary` turned
into JSON text — can be built, read and checked in the headless suite like
any Core value. Verified on 4.7.2 (`--doctool`, 2026-09-25): `TCPServer`
accepts connections, `WebSocketPeer.accept_stream()` turns each into a
WebSocket, `connect_to_url()` and `send_text()` do the client's side. No
addon is needed.

**One project, two modes.** The server is this project started with
`-- --server` (the same user-argument route as X1's `--screen`), headless. The
owner plays by opening the game normally and joining their own table, like
everyone else. Single-player stays exactly as it is.

**Testing it.** The pure parts — the game for many people, the seat view,
the messages, the tables and their timers — run in the suite like every
other class, with the clock passed in so no test waits. The sockets
themselves are checked by a real-tree probe: a server and three clients in
one process over the loopback address, playing a whole game. The suite never
opens a port.

---

## Sessions

Lettered **ON1–ON8** (online). **Order changed 2026-09-25** at the owner's
request: the first real test is **one player on the owner's PC and one on the
owner's tablet** (a Galaxy Tab S10 FE 5G, Android 16), over the home Wi-Fi, with an
AI in the third seat — there is no second PC. So the Android half of ON7
comes forward as **ON7a, right after ON1**, and the order is ON1, ON7a,
ON2–ON5, ON6, ON7b, ON8.

| # | Session | Does | Done when |
|---|---|---|---|
| ON1 ✅ | A game for many people | `Match` today has one human seat. It learns **any set of human seats**: each human's pick is collected; the turn resolves once every seat's pick is in; the seventh-card and dig prompts are asked of their own seat. A pick can be made **on a seat's behalf** — the timeout's sale, the stand-in AI's move. `SavedGame` records every seat's decisions (`FORMAT` 3; format-2 saves still load) | With every seat human and driven by the AI, the game is `AiArena`'s move for move at every table size, as `match_test` demands today; single-player unchanged |
| ON2 ✅ | The seat view and the messages | `SeatView` (pure): what one seat may know, from the `Match`. `Protocol` (pure): every message's shape, JSON both ways, a version number, and checks on everything received | No message to a seat holds another seat's hand, the seed, or the discard pile (searched for in the JSON text itself); every malformed message is refused with a reason |
| ON3 ✅ | Tables and the lobby | `Lobby` and `Table` (Game layer, no sockets): create a table (players 3–7, timer, each seat open or AI with its difficulty) with a room code; join, leave, start; the turn timer and its sale, against a clock passed in; messages in, messages out | A whole game played through the lobby by message alone, in the suite, including timeouts at 60 s, a table with no limit, and a start refused while a seat is open |
| ON4 ✅ | The connection | `NetServer` (`TCPServer` + `WebSocketPeer`) and `NetClient`; the `--server` mode; limits on message size and rate | The loopback probe: a server and three clients play a whole game; a client that sends junk is refused and the table plays on |
| ON5 ✅ | The screens | *Play online* on the main menu: server address and your name; create or join by code; the lobby (seats, AI and difficulty, timer, *Start*); the game screen driven over the network, with the timer shown and "waiting for 2 players" | **A game between the owner's PC and tablet**, from the menu to the score screen, over the home Wi-Fi (the PC's local address, no tunnel) |
| ON6 ✅ | Drops and restarts | A dropped seat is played by the AI at Medium until its player rejoins with code, name and device key; the server saves each table (seed and every decision, as `SavedGame`) and resumes it after a restart; a client and server of different versions are told to update | Pull a client's connection mid-turn, rejoin, carry on; stop the server mid-game, start it, carry on |
| ON7a ✅ | Android build (brought forward) | The Android export preset, built headless (`--export-debug`), installed on the tablet over wireless debugging (`tools/android.sh`); the single-player game as it stands on the real screen: layout, touch, finger scrolling (V4 left it for a device) | The game running on the owner's Galaxy Tab S10 FE, and whatever the device shows recorded |
| ON7b ✅ | Hosting | A double-click launcher for the server; the owner's step-by-step hosting guide (docs/18); **the server's public address built into the game, so *Play Online* connects by itself** (reached through Tailscale Funnel: playit.gg's free tunnels and port forwarding failed) (the owner's choice, 2026-09-26), overridable in Settings | The owner's server reached from outside the house, with no address typed |
| ON8 ✅ | The owner's check | A real game with friends over the internet, PC and tablet at one table | The owner's say-so |

One class per session, as ever: ON1 and ON5 may each need two.

### ON1 — built (2026-09-25)

`Match` and `SavedGame` both changed, as the plan said they might. The
contract is in docs/15, *Match* and *SavedGame*. In short:

- `Match.create_table(count, human_seats, levels, seed)`. Every human-facing
  call takes an optional seat last, defaulting to `THE_HUMAN`, the only
  human seat. A call without a seat is refused on a table of several.
  `waiting_on()` says who still owes a decision. `act_for(seat, TIMEOUT or
  STAND_IN)` makes that decision for the seat. `create(count, human_seat,
  ...)` and every single-player call are unchanged.
- The stand-in AI for a seat uses the generator the arena gives that seat
  (`seed * 1000 + seat`), so a table whose humans are all stood in for is
  the arena game. `match_table_test` checks this at mixed tables.
- A pick is checked on arrival, so a bad pick never reaches the resolver,
  where it would undo the other seats' picks.
- `SavedGame.FORMAT` 3: `human_seats`, and a seat on every decision. A
  turn's moves are recorded when it resolves, in seat order. **A pick in an
  unresolved turn isn't saved.** For ON6 that means a server restart asks
  that seat again. Format 2 saves are read and replay unchanged.

**Done-when met:** every table size, every seat human, each driven by the
arena's AI with picks in reverse seat order, matches `AiArena` exactly. So
do the four path games, which include a human dig and a human seventh card.
Single-player's `match_test` and `saved_game_test` pass as before.

**27 mutations, 26 caught.** The one survivor removes the seat check from
`ways_to_pay()` during the seventh card. It changes nothing a game can
observe: by the seventh-card turn every other hand is empty, so another
seat's validator already offers no way to pay. The check stays, so the rule
is written down rather than relying on the hands happening to be empty.
4010 checks.

### ON8 — done (2026-09-27)

**For friends on a PC: a Windows build.** `tools/windows.sh` exports the
new "Windows Desktop" preset headless (release, x86-64) as one
self-contained `7 Wonders.exe` -- the game's files packed inside
(`binary_format/embed_pck`) -- and zips it (~70 MB). The preset was added
by hand to the git-ignored `export_presets.cfg`, with resource editing off
(`application/modify_resources=false`: no rcedit tool is set up, and the
icon and version text can wait). **Checked:** the built exe, run as a
server (`-- --server --port=7791`), restored the owner's saved tables and
answered a connection.

**For friends on Android:** the same debug APK as the tablet's
(`tools/android.sh`), installed by hand.

**The owner's guide** (`docs/18-hosting-guide.md`) has a new section,
*Sending the game to friends*: which files, that everyone needs the
server's build, the one-time warnings each system shows for a file from
outside a store, and a message to send with them.

**Done-when: met (2026-09-27).** The owner played two games online with
friends, over the internet: "it worked perfectly". **The online play plan
is complete.** (It asked for the owner's say-so, after a real game with friends over the
internet, PC and tablet at one table.)

### ON7b — done (2026-09-27)

**The owner's choice (2026-09-26): players never type an address.** The
game carries the server's public address (`ServerAddress.BUILT_IN`), and
*Play Online* connects to it as it opens, straight to "make a table or
join one". Of the three ways offered -- built in, found on the home Wi-Fi,
or both -- the owner chose built in: it works from anywhere, home
included. If it ever changes, everyone needs a new build.
- **Settings → Server** overrides it, for testing against the PC on the
  home network; empty means the built-in server. An address typed on the
  connect box (shown only when connecting fails, or there is no server) is
  remembered the same way.
- **`tools/start_server.bat`**, double-clicked, starts the server in a
  window of its own; closing the window stops it, and games in progress
  are kept. It stays open after an error so the reason can be read; a busy
  port now says "is a server already running?".
- **The owner's guide**, `docs/18-hosting-guide.md`.

**How the server is reached: Tailscale Funnel, after two failures.**
- **playit.gg** (the plan's choice): a plain TCP tunnel needs its paid
  plan. The free Terraria preset tunnel (`carolyn-moved.tun.ply.gg:51127`
  → 127.0.0.1:7777) passed nothing: playit.gg's own counter stayed at 0
  from inside the house and from the tablet on mobile data. Probably the
  free game presets pass only that game's traffic; not confirmed.
- **Port forwarding** on the FPT router: TCP 7777 (and 27777) to
  192.168.100.208 set and enabled, an explicit firewall rule for 7777, the
  server confirmed listening; canyouseeme.org still timed out and nothing
  reached the server, though the same router forwards to 192.168.100.123
  for the owner's other game server. Not found why. The home's address
  also changed on a router restart (42.118.96.159, then 1.55.47.37).
- **Tailscale Funnel** (the owner's choice): free, a fixed
  `https://<pc>.<tailnet>.ts.net` address, connections made outwards from
  the PC, so the router doesn't matter. It serves only **TLS**, so the game
  now connects to encrypted addresses: `ServerAddress.url_for()` reads
  `wss://host` and `https://host/` (as Tailscale shows it) as
  `wss://host:443`. Funnel takes the TLS and hands the server a plain
  WebSocket, so the server did not change. Checked: this Godot build opens
  a `wss://` connection with its default certificates (a public echo
  server, 0.5 s).

**Tested:** `hosting_test` (which server, connecting by itself, the connect
box without a server, the Settings field, encrypted addresses); 9 + 5
mutations, all caught. `tools/online_probe.gd` now connects by itself in
a real tree instead of typing the address. 4379 checks.

**Done-when: met (2026-09-27).** The Funnel is
`https://your-pc.your-tailnet.ts.net` (→ 127.0.0.1:7777), built in as
`ServerAddress.BUILT_IN = "wss://your-pc.your-tailnet.ts.net"`. The owner's
tablet, on mobile data with nothing typed, connected by itself and
reached the lobby. The test runner blanks `ServerAddress.built_in` before
any suite, so no test can reach the real server (`hosting_test` checks).

**For friends (ON8):** a Windows build of the game, made in ON8. Before it, only the
Android build exists; friends on a PC need one.

### ON6 — done (2026-09-26)

**What it does.** Three ways a game used to end early now pause it
instead. Contracts in docs/15, *Online: dropping out and coming back*.
- **A dropped connection rejoins by itself.** The game on the device
  tries again every 2 s for a minute (`Reconnector`), and the status line
  says "reconnecting...". The server gives the seat back to the device
  whose key it holds, and the stand-in stops. After the app was closed,
  *Play Online* fills the join box with the last table: *Join* takes the
  seat back.
- **A restarted server picks its games up.** Every started table is kept
  in `user://server/tables/` after each decision (`TableStore`) and read
  back when the server starts, each waiting for its players.
- **Different versions say so.** The protocol is version 2 (the device
  key). A device and server of different versions are each told which one
  needs updating.

**Settled here; the owner confirmed the key, one seat per device and the
stand-in's pick (2026-09-26), and may overrule the rest:**
- **The device key alone takes a seat back**, whatever name is typed:
  32 random hex digits each device makes once and keeps in its settings.
  The name is the seat's and stays. The plan said "code, name and key";
  requiring the name too would lock out a player who renamed themselves in
  Settings, and adds no safety, since the key is what cannot be guessed.
- **With nobody connected, a game waits**: no stand-in, no timer. Without
  this, a table of one person and AIs would play itself to the end the
  moment that person's Wi-Fi blinked, and every table would after a
  restart. The clock starts afresh when someone comes back.
- **A game nobody comes back to is dropped after an hour**, and its file
  with it.
- **One seat per device.** Two copies of the game on one PC share a
  settings file and so a key: the second is refused a seat at the same
  table before the start, and takes over the first's seat after it. So one
  table needs one device per person, as the owner's PC + tablet test has.
- **A new connection from the same device takes over** from its old one,
  which is told why. A tablet's dead connection can linger on the server
  for a while; this lets the device back in at once.
- **A pick the stand-in made stands.** A player who comes back mid-turn
  may find the stand-in already picked for that turn (it plays an away
  seat at once). That pick is kept, as any pick is until the turn
  resolves; from the next turn the seat is the player's again.
- **Reconnecting gives up after a minute**, then shows *Disconnected*. The
  seat is still the player's: *Play Online* → *Join* takes it back.

**Tested in the suite, no port opened:** `rejoin_test` (the lobby by
message: rejoining, the key, takeover, waiting, dropping, restart from
disk, bad files, versions) and `reconnect_test` (the device: the key, the
`Reconnector`, a drop rejoined, a restarted server rejoined and played to
the end, giving up, the online screen). 4360 checks.

**Checked over real sockets:** `tools/rejoin_probe.gd` cuts the host's
connection mid-game, then stops the server and starts a new one on the
same port; both players get back and finish. The loopback and screens
probes still pass.

**Mutation testing: 47 mutations, all caught in the end.** Four survived
the first run, each a check the tests lacked: that restored seats show as
away, that an abandoned table's file is removed, that leaving stops a
reconnect in progress, and that a finished game forgets the remembered
table. Each was added and the four then caught.

**Done-when: met (2026-09-26).** The owner ran these on the PC and the tablet, and "everything worked":
1. Mid-game, turn the tablet's Wi-Fi off for ten seconds and on again, or
   send the game to the background and come back. The tablet should say
   "reconnecting..." and carry on.
2. Mid-game, close the server window and start it again. Both devices
   should reconnect by themselves within a few seconds and carry on.
3. Both devices must be rebuilt: an old build now gets "update your game".

### ON5 — done (2026-09-26)

**Built while the owner slept, on their go-ahead.** Three classes: `RemoteMatch`
(a `Match` answered from the server's views), `OnlineScreen` (connect,
choose, lobby), and the online path in `GameController`. Also *Play Online*
on the main menu, the address and name in `Settings`, the INTERNET
permission in the Android preset, and `LoopbackNet` for the tests.
Contracts in docs/15, *Online: the screens*.

**Settled here, confirmed by the owner (2026-09-26):**
- **A new table** has every seat but the host's open; the host fills
  empty ones with AI from the lobby.
- **A refused pick** is shown as a *Not played* notice. A lost connection
  or closed table shows a *Disconnected* notice, and *Menu* goes back.
- **Leaving a game** by *Main menu* hands the seat to the stand-in, the AI.

**The owner's decisions after the first report (2026-09-26):**
- Port **7777** by default; **20 messages at once, then 10 a second** (ON4).
- **Players go by name, and must choose one.** `NameScreen` asks at first
  launch, before the main menu, and there is no way past it without a
  name; it is kept in `Settings.player_name`, changed in the settings
  screen, and is what *Play Online* sends. `NameScreen.needs_name()` also
  asks again if the saved name is one a table would refuse.
- **Online, a board's heading is the player's name**, the city smaller
  after it (the caption line, and "Lan (Rhodes)" in strips and the seat
  view); AI seats are "Easy AI", "Medium AI", "Hard AI" (`RemoteMatch.seat_label`).
  Single-player is unchanged: seats go by their city.
- The owner tests the timer forwarding themselves; the 64-connection
  limit is tested later.

**Tested in the suite, no port opened:** `online_game_test` plays a whole
game at an online table through the real game screen (host pressing
buttons, a friend on their own `RemoteMatch`, an AI). It also checks the
lobby screen driven by messages, `RemoteMatch` against the server, the
status line, and the address parsing.

**Checked over real sockets:** `tools/online_probe.gd` uses the online
screen as a player would (connect, create, the guest joins, an AI seat
set, *Start*), then plays a whole game through the game screen to the
score. The loopback probe, `tools/net_probe.gd`, still passes.

**Found and fixed:** online, the turn can move on while a card's large
view is open (the timer played the seat), leaving a card no longer held
on offer. The screen now closes it when a view brings a new decision.
Its first version closed the view on *every* first update, which the new
test caught before it shipped.

**Mutation testing: 19 mutations, all caught.** Two list lines didn't
apply: one named a line that doesn't exist, one spanned two lines. The
second was redone as a single line and caught; the first is dropped.

**Done-when: met (2026-09-26).** The owner played a game between their PC
and their tablet over home Wi-Fi, from the menu to the score screen:
"everything worked as intended". How it was set up:
1. Start the server on the PC:
   `godot --headless --path 7-wonders -- --server`. Windows asks once
   whether to allow it on the network: allow *private* networks.
2. Rebuild and install on the tablet (`tools/android.sh`), for the
   INTERNET permission.
3. On both devices, *Play Online* with address `192.168.100.208` (the
   PC's address on the home network, 2026-09-26).

**Found in that test:**
- **Clicks landed above the pointer on the PC**, so the name box could not
  be clicked. The game was running in the editor's embedded *Game* view,
  and the likely cause is `boot.gd` giving the window a 960×540 minimum
  larger than that view.
  The minimum and the fullscreen choice are now skipped when
  `OS.has_feature("embedded_in_editor")`. The owner confirmed the fix in
  the editor the same day. Running the game outside the editor
  was never affected.
- **The dig's discard pile does not scroll by finger on the tablet** — only
  its scrollbar moves it. Backlog T2.

**Names: 20 mutations, all caught in the end.** Three survived the first
run: nothing checked that the name is drawn on the board or the strip,
or that a table message alone renames the seats. Those checks were added
(`player_name_test`, `online_game_test`) and the three then caught.

### ON4 — built (2026-09-26)

**Four classes and a probe:** `NetServer`, `NetClient`, `RateLimit` and
`ServerMain` (server mode, reached from `Boot` on `-- --server`), plus
`tools/net_probe.gd`. Contracts in docs/15, *Online: the connection*.

**Settled here, for the owner to overrule:**
- **Default port 7777**, changeable with `--port=N`.
- **Rate limit:** 20 messages at once, then 10 a second; 20 refusals in a
  row cut the connection.
- **Size limits:** a device's message at most 4 KB at the connection, 1
  KB in the protocol.
- **Up to 64 connections**, and a 5 s handshake limit.

**Found by the probe, and fixed:** a pick could cross a turn in flight
and land on a later turn, which with 7-player duplicates could one day be
*played*. Every pick now names the age and turn of the view it answers,
and a pick for an earlier turn is refused (docs/15, *Protocol*). The same
run showed a device must pick once per decision, not again on each fresh
view of the same turn. ON5's screens will do the same.

**Done-when met.** The loopback probe passes in-process and against the
game started with `-- --server --port=7778`:
- A whole game over real sockets: 54 picks, none refused, standings to
  all three players.
- The junk is each refused with its reason; a burst is told to slow down;
  a flood is cut off; a 10 KB message closes only its own connection.
- A dropped client's table is removed; a silent connection is dropped
  after 5 s.
- The table plays on after all of it.

**Mutation testing: 13 mutations, all caught in the end.**
- Seven on `NetServer` were judged by the probe (`mutate.sh` now takes
  `MUTATE_SCRIPT`). One survived: the strike count was never cleared, so
  a well-behaved player would have been cut off by the evening's total.
  The strike rule moved into the pure `RateLimit`, where the suite tests
  it, and that mutation and two more are caught there.
- Two more cover the stale-turn guard, and both are caught.

**Not covered by any test:**
- The `MAX_CLIENTS` turn-away, which would need 65 connections.
- The server forwarding the lobby's timer, since the probe's table has
  no limit. The timer itself is `lobby_test`'s.

### ON3 — built (2026-09-26)

**Three classes:** `Lobby` (every table, and who sits where), `Table` (one
table's seats, timer and game), and `TableProtocol` (the table messages).
`SavedGame.play()` hands back a step's report so a table can pass its
events on. `Protocol` gained `seconds_left` in views and reads the table
messages too. Contracts in docs/15, *Online: tables and the lobby*.

**Settled in this session, announced to the owner before building:**
- **Seats:** the host sits at seat 0 and sets every other seat to open,
  Easy, Medium or Hard. Joiners take the first open seat.
- **Names:** 1 to 20 characters, unique at a table ignoring case.
- **The timer:** one deadline per turn, shared by everyone who hasn't
  picked. A dig or seventh card gets its own.
- **Someone who leaves or drops mid-game** is played by the Medium
  stand-in at once, so a table with no limit can't freeze. This is part
  of ON6 brought forward; rejoining stays in ON6.
- **Room codes:** four consonants.
- **The host leaving before the start** closes the table.

**Done-when met (`lobby_test`):**
- A whole game played through the lobby by message alone: three clients
  and an AI, 55 picks, each chosen from that client's own last view, none
  refused, every player sent the standings.
- At 60 s: nothing happens at 59.9 s. A pick at 30 s leaves the others 30
  s. At 60 s the two who hadn't picked sold their leftmost card, and the
  one who had kept their pick. Then the timer alone finished the game
  over 17 more turns.
- With no limit, nothing moves after a million seconds.
- The start is refused while a seat is open, and refused to anyone but
  the host.
- `table_protocol_test` refuses 22 malformed requests, each with its
  reason, and reads 1000 tables back with 1000 different codes.

**Mutation testing: 26 mutations, all caught in the end.**
- **Tightened before the run:** "a seat that has picked is shown no
  countdown" had no check, so one was added. The room-code test went from
  40 tables to 1000: with 160,000 codes, forty could never show that a
  code already in use is refused, and the thousand catch it.
- **The one survivor was a weak test:** a guest changing a seat was
  "refused" because the test read that client's *latest* refusal, which
  was still the previous one. Each send now clears the client's old
  refusals, a running total keeps the whole-game "none refused" check
  honest, and the check also confirms the seat didn't change.

### ON2 — built (2026-09-25)

**Three classes, not two:** `SeatView` (what a seat may know), `ViewCodec`
(a view as data and back, into real objects), and `Protocol` (the message
text and its checks). Putting the conversion inside `Protocol` would have
taken it well past the size guide. The contracts are in docs/15, *Online:
what a seat sees*. Also added:
- `Match.hand_of(seat)` and `Match.WONDER_IDS`.
- `SavedGame.apply()`, the existing replay step made public, so a network
  pick and a save share one checking path.

**Decided from the rulebook, not by choice:** a card sold, the sixth-turn
leftover and a wonder-stage card are face down (2nd edition, *Overview of
an Age*). So another seat's events carry no card for them.

**Done-when met:**
- Every seat's message after every decision of seven games (2959
  messages) was searched for the seed and for every card that seat must
  not see (51,135 ids). None was found.
- 28 malformed picks and 5 unreadable server messages are each refused
  with a reason.
- A game played entirely through the message text is `AiArena`'s, move for
  move.

**Mutation testing: 20 mutations, all caught in the end.**
- The first run gave 16 caught, 2 survivors and 1 edit that didn't apply
  (a space where the file has a tab). The unapplied one was redone and
  caught.
- One survivor was a redundant guard in `SeatView.of()`, since `Match`
  already offers an AI seat nothing. The guard was removed.
- The other showed the board-id test couldn't tell "refused" from "tried to
  load and failed": its path pointed at a card, which loads as the wrong
  kind of resource. It now uses `../Wonders/gizah_a`, a real board by
  another spelling, and the mutation is caught.

### ON7a — built (2026-09-25)

**The game runs on the owner's tablet.** In detail:

- **The tablet:** a Galaxy Tab S10 FE 5G (SM-X526B), Android 16, 10.9″,
  2304×1440, about 249 dpi, reporting a density of 280.
- **What the game measured:** at 280 dpi, `ScreenFit` gives a canvas 1393
  wide, which is *TABLET* density.
- **Graphics:** Godot runs its GL Compatibility renderer through ANGLE on
  Vulkan (Xclipse 540).
- **Checked from the PC by screenshot:** the main menu, the new-game
  screen and the table all draw correctly, and the music starts. Touch,
  finger scrolling in the seat view, and a whole game are the owner's to
  try.

**How it's built:** `bash tools/android.sh [device]` exports the
"Android" preset headless (`--export-debug`), installs it over adb and
starts it. The APK is about 60 MB and goes to the system temp folder,
never inside `res://`.

**Settings it needed**, both set by the owner in the editor:
- `rendering/textures/vram_compression/import_etc2_astc=true`. Godot
  refuses an Android export without it. All 973 images import lossless,
  so no image changed.
- `display/window/handheld/orientation=4` (sensor landscape: landscape
  either way up, verified against `DisplayServer.ScreenOrientation`).

**The preset:** app name *7 Wonders*, package `com.sevenwonders.game`,
version 0.1, arm64 only. `export_presets.cfg` stays git-ignored (it holds
no passwords; Godot keeps those in `.godot/`), so a fresh clone must
recreate it.

**Three things found along the way:**
- **USB debugging doesn't reach this tablet.** Windows gave its debugging
  interface the generic driver, which adb can't use. Wireless debugging
  works: pair once with the code, then `adb connect`. `adb mdns services`
  lists the pairing port when only the code is to hand. Samsung's own USB
  driver would be the other fix.
- **The SDK differs from Godot's list and doesn't matter.** It has
  build-tools 36.0.0 rather than 35.0.1, and no Command-line Tools. The
  export and signing didn't need either.
- **The debug keystore was made by Godot itself**, under
  `%APPDATA%\Godot\keystores\`.

**Editor-side work the owner will be asked for** (CLAUDE.md §8), when its
session comes, not before:

- **ON7a:** installing Godot's export templates.
- **ON7a:** OpenJDK 17 and the Android SDK (platform-tools, build-tools 35.0.1, platform 35 — Godot 4.7's documented set), set in Editor Settings.
- **ON7a:** creating the Android export preset in the editor, and developer mode with USB debugging on the tablet.
- **ON7b:** installing playit.gg on the PC.

**Still open from Milestone 6:** PL6, the owner's check, which can happen
alongside ON1–ON3, since those touch nothing the owner plays.
