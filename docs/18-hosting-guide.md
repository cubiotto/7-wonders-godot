# Hosting the online game — the owner's guide

How to run the 7 Wonders server on your PC so friends can play from
anywhere (session ON7b). Written for you, step by step. Once it is set up,
each evening is one double-click.

## What the pieces are

- **The server** is this same game, started without a window. It runs
  every table and keeps every game in progress on disk
  (`%APPDATA%\Godot\app_userdata\7 Wonders\server\tables\`), so closing it
  loses nothing.
- **Tailscale Funnel** gives your PC a fixed internet address, like
  `https://your-pc.tail1234.ts.net`. Friends' games connect to that
  address, encrypted; Tailscale passes each connection to the server on
  your PC. Tailscale makes the connection outwards from your PC, so the
  router needs no settings, and your home's own address, which changes, is
  never used or shown.
- **The game has that address built in**, so a player presses *Play Online*
  and is connected — they never type an address.

## Why Tailscale (2026-09-26)

Two other ways were tried first and failed, and the reasons are worth
keeping:
- **playit.gg:** a plain TCP tunnel needs its paid plan. The free "game"
  presets (Terraria was tried) passed none of our game's connections: its
  counter stayed at 0.
- **Port forwarding on the FPT router:** the rule was set (TCP 7777 to
  192.168.100.208), the Windows firewall opened, the server running, yet
  nothing from outside reached the PC, while forwarding to the other PC
  (192.168.100.123) works. Why was not found. The home's address also
  changes on every router restart (42.118.96.159, then 1.55.47.37).

## Once: set up Tailscale Funnel

1. Download **Tailscale** for Windows from **tailscale.com/download**,
   install it, and sign in (a Google or Microsoft account works). Its icon
   appears by the clock.
2. Optional but worth it: the address will contain your PC's name. To
   choose a nicer one, open the Tailscale admin page
   (**login.tailscale.com/admin/machines**), click your PC → **Edit
   machine name**, for example `seven-wonders`.
3. With the server running, open **PowerShell** and run:
   ```powershell
   tailscale funnel --bg 7777
   ```
   The first time, it prints a **link to turn Funnel on** for your account:
   open it, allow it (it switches on HTTPS and Funnel), and run the
   command again.
4. It prints the public address, like
   `https://seven-wonders.tail1234.ts.net/`. **Send me that address.** I
   put it into the game as its built-in server and rebuild the game.

`--bg` keeps the Funnel on in the background, even after a restart; the
Tailscale program only has to be running. To check it: `tailscale funnel
status`. To switch it off: `tailscale funnel --https=443 off`.

## Once: the Windows firewall

The first time the server starts, Windows may ask whether to let it use
the network. Choose **Allow**. That is what lets your tablet reach the PC
directly on the home Wi-Fi. Tailscale itself does not need it: it hands
connections to the server from inside your PC.

## Each time you host

1. Make sure **Tailscale** is running (its icon by the clock).
2. Double-click **`tools\start_server.bat`** in the project folder. A black
   window opens and says `server: ready on port 7777`. Leave it open.
3. Play: on any device, *Play Online* → make a table and tell your friends
   its four-letter code, or join theirs.
4. To stop, close the black window. Games in progress are picked up the
   next time you start it, and players rejoin by themselves.

If the window says **"cannot listen on port 7777 ... is a server already
running?"**, one is: close the other black window first.

**Don't click inside the black window.** A click there starts Windows
selecting text, which pauses the program until you press **Esc** (the
title bar then begins with "Select"). While paused, the server answers no
one: games freeze and new players can't connect. If you clicked by
accident, press Esc.

## Testing on the home network

In the game's **Settings → Server**, type your PC's home address
(`192.168.100.208`, 2026-09-26). *Play Online* then goes there instead of
the built-in server. Empty the box to go back to the built-in one.

## What friends need

The game, built with the address in it. They choose a name the first
time, then *Play Online*. Nothing to set up and no address to type. A
player whose connection drops is taken back to their seat by the game
itself.

## Sending the game to friends (ON8)

Two files, both built on this PC into your **Builds** folder, one folder
per version, with that version's changelog beside them (ask me to build
after any change):

| For | File, in `D:\Godot\Godot Projects\Builds\<version>\` | Built by |
|---|---|---|
| Android phones and tablets | `7 Wonders <version>.apk` (~60 MB) | `bash tools/android.sh` |
| Windows PCs | `7 Wonders <version> (Windows).zip` (~70 MB) | `bash tools/windows.sh` |

The version is shown at the foot of the game's **Settings** screen, so
anyone can tell which build they have; `CHANGELOG.md` says what each
version changed. Send the files however you like — Zalo, Google Drive, a
USB stick. **Everyone's game must speak the server's language**: when an
update changes the online messages, send the new files; an old one is told
"update your game". Most updates don't, and old and new builds play
together.

Neither file comes from an app store or carries a publisher's signature,
so each system warns once. The warnings are expected; the message below
tells friends what to press. Phones: the app is a "debug" build, which
Android allows to be installed by hand.

A message you can send with the files:

> Here's the 7 Wonders game I host. To play:
>
> **Android:** open `7wonders.apk`. If asked, allow installing apps from
> this source (Zalo / Files / Chrome), then **Install**. If Play Protect
> warns about an unknown app, choose **Install anyway**.
>
> **Windows:** unzip `7 Wonders (Windows).zip` and run `7 Wonders.exe`.
> If Windows says it protected your PC, choose **More info → Run anyway**.
>
> The first time, choose your name. Then **Play Online**: make a table and
> send me its four-letter code, or join mine with my code. If your
> connection drops, the game takes you back to your seat by itself.
