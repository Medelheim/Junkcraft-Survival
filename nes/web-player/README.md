# NES web player kit (standalone, one game per page)

A plain HTML5 + JavaScript NES player for one homebrew game. No build step, no
framework, no server code: put the folder on any static host (itch.io HTML5
zip, GitHub Pages, Netlify, your own site) and the game runs in the browser.

It is the Cartology multicart web player with the multicart menu taken out.
Same emulator, same sound fixes, same controls and online play.

## What you get

| File | What it does |
|---|---|
| `index.html` | The page: TV screen, console buttons, touch pad, controls, about card |
| `player.js` | Emulator loop, sound, keyboard / gamepad / touch input, battery save, full screen |
| `netplay2p.js` | Online 2 players, no server: the players swap an invite and a reply code (the default) |
| `netplay.js` | Optional: online rooms for up to 4, only used when a relay address is set |
| `mmc1-surom.js` | Accurate MMC1 mapper (jsnes's own one has bugs) + Four Score adapter |
| `jsnes.min.js` | jsnes 2.1.0 emulator core (Apache-2.0, see `jsnes-LICENSE.txt`) |
| `game.json` | **The only file you edit per game**: title, texts, options |
| `game.nes` | **Your ROM goes here** (not included in the kit) |
| `tools/make_player.py` | Makes a ready folder + itch.io zip from a .nes in one command |
| `relay/` | Optional server for 3-4 player online rooms (Cloudflare Worker or Node), shared by all games |

## Quick start for one game

1. Copy your ROM into this folder as `game.nes`.
2. Edit `game.json` (see below).
3. Test it: `python3 -m http.server 8000` in this folder, open http://localhost:8000
   (opening index.html straight from disk does not work: browsers block `fetch()` on file:// pages).
4. Zip the **files** (not the folder) and upload to itch.io as an HTML5 game,
   or upload the folder to any static host.

Or do steps 1-2 and the zip in one go:

```
python3 tools/make_player.py build/mygame.nes --out dist/mygame --zip \
    --title "MY GAME" --tagline "Maze stealth · Tosugi Corp 1984" --players "1-2" \
    --about "First paragraph." --about "Second paragraph." --accent "#c62a1e"
```

`dist/mygame/` is the hostable folder and `dist/mygame.zip` is the itch.io upload.
Several games at once: `python3 tools/make_player.py --batch games.json --out dist --zip`
(a JSON list of game.json objects, each with a `"src"` path to its .nes).

## game.json

```json
{
  "id": "my-game",
  "title": "MY GAME",
  "rom": "game.nes",
  "tagline": "Genre · Developer 1989",
  "players": "1-2",
  "about": ["First paragraph about the game.", "Second paragraph (optional)."],
  "accent": "#c62a1e",
  "online": true,
  "twoPlayerKeys": true
}
```

| Key | Default | Meaning |
|---|---|---|
| `id` | ROM file name | Short name, used for browser storage keys (`<id>.sram`, `<id>.controls`) and the .sav file name. **Keep it the same forever** or players lose their saves. |
| `title` | "NES game" | Page heading and browser tab |
| `rom` | `game.nes` | ROM file name next to index.html |
| `tagline` | none | Line under the title |
| `players` | none | Shown as "Players: ..." |
| `about` | none | One string or a list of paragraphs for the "About the game" card |
| `accent` | red | Colour of the Reset button |
| `online` | true | false hides "Play online" (use for 1-player games) |
| `twoPlayerKeys` | true | false hides and turns off the player 2 keyboard keys (use for 1-player games) |
| `battery` | from ROM header | Force battery save on (`true`) or off (`false`). Normally leave it out. |

The `<title>` and link-preview tags in index.html say "NES game" until
`make_player.py` fills them in (or you edit them by hand). The page fills in
the rest from game.json when it loads.

## What the player does

* **Controls**: arrows/WASD, X = A, Z = B, Enter = Start, Shift = Select, R = Reset.
  Remappable on desktop (saved per browser). USB/Bluetooth gamepads work.
  Phones and tablets get an on-screen pad; Full screen fills the phone screen.
* **Player 2 on the same computer**: a second gamepad, or keys I J K L (D-pad),
  `.` = A, `,` = B, O = Start, U = Select.
* **Reset** = the console's Reset button (CPU restarts, RAM kept).
  **Power** = power cycle (battery RAM kept).
* **Battery saves**: only if the ROM header has the battery bit (iNES byte 6,
  bit 1). The 8 KB at $6000-$7FFF is kept in localStorage under `<id>.sram`,
  and "Save file" / "Load save" move it to and from a .sav for Mesen or an
  Everdrive. Without the battery bit, those buttons are hidden and nothing is stored.
* **Online, 2 players (default, no server)**: "2 players online" -> the host
  presses "Host a game" and sends the invite (a link, or a code when the page
  runs inside an itch.io frame); the friend pastes it under "Join with a code"
  and sends back the reply code; the host pastes that and presses Connect.
  The browsers then talk directly (WebRTC, public STUN, no TURN, so a few
  strict office or mobile networks can't connect). Host = player 1, friend =
  player 2. Both consoles run in lockstep; Reset and Power are shared; a
  checksum every 2 s catches desyncs and the host can "Restart both".
  With a battery save, the host's save is used and the guest's is left alone.
* **Online, up to 4 (optional)**: only if you deploy the relay (see
  `relay/README.txt`) and put its address in index.html:
  `<meta name="nes-relay" content="wss://...">` (or `?relay=wss://...` in the
  page address to test). The page then uses 4-letter rooms for up to four
  players instead of the code swap, with a Four Score adapter for 3-4
  players. Leave the address empty and nothing changes.
* There is no "Download ROM" button on purpose.

## Mappers

jsnes 2.1.0 runs mappers 0, 1, 2, 3, 4, 5, 7, 9, 11, 34, 38, 66, 71, 79, 94,
118, 119, 140, 180, 240, 241. Mapper 1 (MMC1) is replaced by the accurate
version in `mmc1-surom.js`. Tested 2026-11-22 with NROM (16 and 32 KB) and
MMC1 (64 KB and 128 KB CHR-RAM, with and without battery).

## Notes for a Claude working on a game project

* Treat this folder as the game's web build. Per game, change only
  `game.json`, `game.nes`, and the `<title>`/description tags; leave the
  .js files alone so every game's player stays the same and fixes can be
  copied across.
* After each new ROM build, copy it in as `game.nes` (or rerun
  `make_player.py`) and rezip. The id must not change.
* To check it works headless: serve the folder, open it with Playwright,
  wait until `#status` is hidden, press Enter a few times, and screenshot `#tv`.
  `window.nesPlayer.nes` is the jsnes instance (`nes.cpu.mem` is CPU memory).
* The page needs nothing beyond these files (the Press Start 2P font comes
  from Google Fonts; without it the heading falls back to monospace).
