CARTOLOGY RELAY  (online play for up to 4, 2026-11-20)
=====================================================

One relay serves every game: the multicart and all standalone players.
Rooms are tied to the exact ROM, so players of different games never mix.

A tiny server that lets up to four Cartology web players find each other
with a 4-letter room code and passes their controller bytes along. It never
runs the game and never sees the ROM. Nothing to store, no accounts.

Files
  room.js              the rules (seats, codes, passing messages on), shared by both
  cloudflare/          Cloudflare Worker version (recommended, free plan)
  node/relay.js        plain Node version (any server or PC with Node 18+)

OPTION A: Cloudflare Workers (recommended, nothing to keep running)
  1. Make a free Cloudflare account (dash.cloudflare.com).
  2. Install Node.js (nodejs.org, LTS) on your computer.
  3. In a terminal, in this folder's "cloudflare" subfolder:
         npx wrangler login        (opens the browser, say Allow)
         npx wrangler deploy
     It prints an address like https://cartology-relay.YOURNAME.workers.dev
  4. Open that address in a browser: it should say "Cartology relay OK".
  5. In the web player's index.html set
         <meta name="nes-relay" content="wss://cartology-relay.YOURNAME.workers.dev">
     (the Cartology multicart player calls this tag "cartology-relay")
     (wss:// instead of https://), zip, upload to itch.io as before.
  Optional: only let your itch.io page connect: in wrangler.toml set
         ALLOWED_ORIGINS = ".itch.zone,.itch.io"
     and deploy again. (Test once after; if the page can't connect, empty it.)

  Free plan cost: Cloudflare counts every 20 incoming WebSocket messages as
  one request, 100,000 requests a day free. The player sends one message per
  2 frames, so that is roughly 4-5 hours of 4-player play a day (about 9 h
  with 2 players) before the relay refuses for the rest of the day (resets
  00:00 UTC). The $5/month Workers Paid plan removes that worry
  (1 million requests a month included). Pricing as stated on
  developers.cloudflare.com/durable-objects/platform/pricing on 2026-11-20.

OPTION B: Node, on any machine with a public address
         node node/relay.js            (port 8787; PORT=9000 for another)
  Browsers need wss:// (https) when the page is on https (itch.io is), so put
  it behind something that gives https: a host like Render or Fly.io, or a
  Cloudflare Tunnel from a home PC (cloudflared tunnel --url http://localhost:8787).
  ALLOWED_ORIGINS works here too as an environment variable.

Testing on one computer
         node node/relay.js
  then serve the web player folder (python3 -m http.server 8000) and open
  http://localhost:8000/?relay=ws://localhost:8787 in up to four windows.
  LAG_MS=60 node node/relay.js  holds every message 60 ms (fake distance).

How it works (for the curious)
  /new?rom=..&name=..        makes a room, you are P1 (host)
  /join/ABCD?rom=..&name=..  joins; refused if full, unknown code, or a
                             different Cartology build than the host
  Messages are small JSON. The relay passes each player's messages to the
  others in one fixed order, and when a player drops it tells everyone the
  last input frame it passed on for them, so every console idles that
  controller from the same frame. Host leaves = room closes.
