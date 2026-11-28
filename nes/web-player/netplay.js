// Online play for up to four players: every browser runs the same
// emulator in lockstep, and a small relay server passes controller bytes along.
//
// How it works
//  * The host presses "Make a room" and gets a 4-letter code from the relay
//    (address in index.html: <meta name="nes-relay">, or ?relay=... in
//    the page address for testing). Friends type the code and get seats 2-4.
//  * The host presses Start: its 8 KB battery RAM goes to everyone and all
//    consoles power on from it at frame 0. From then on only controller bytes
//    travel. Player N is on controller N; with 3 or 4 players the console
//    gets a Four Score adapter so games can read pads 3 and 4.
//  * Lockstep: the input you press now is scheduled DELAY frames ahead and
//    sent to everyone. A frame only runs when every player's input for it is
//    known, so all consoles see the same inputs on the same frames.
//    Reset and Power travel the same way.
//  * If a player leaves mid-game, the relay tells everyone the last frame it
//    passed on for them; from the next frame their controller is idle on
//    every console alike. Someone who joins mid-game plays from the host's
//    next Restart. When the host leaves, the room closes.
//  * The host's save is the one that counts. The others never write their own
//    browser save while in a game and get it back when they leave.
//  * Every 2 seconds all consoles compare a checksum of NES RAM + cart RAM. If
//    they ever differ the panel says so, and the host can restart everyone.

const SEATS = 4;
const HASH_EVERY = 120;
const FRAME_MS = 1000 / 60.0988;
const BIT = { A: 0, B: 1, SELECT: 2, START: 3, UP: 4, DOWN: 5, LEFT: 6, RIGHT: 7 }; // jsnes button codes
const F_RESET = 0x100, F_POWER = 0x200;
// Frames of input per message. 2 halves the relay's message count (Cloudflare
// bills incoming WebSocket messages) for one extra frame of input delay.
const BATCH = 2;
const NAME_KEY = "nes.netname";
const CODE_LETTERS = "BCDFGHJKLMNPQRSTVWXZ";

export function createNetplay(api) {
  // api: { nes, getRomBin, wram, powerOn, loadSram, flush, setPersist, flash,
  //        setStatus, localButtons, restoreLocal, setFourScore }
  const $ = (id) => document.getElementById(id);
  const S = {
    ws: null,
    seat: -1,            // 0 = host
    room: "",
    roster: [],          // [{ s, name, rtt }]
    left: [],            // per seat: { e, f } from the relay when that seat left
    reason: "",          // why the connection is closing
    creating: false, tries: 0,
    running: false,
    epoch: 0,
    delay: 3,
    act: [],             // seats playing this game
    four: false,
    f: 0,                // next frame to run
    sentUpTo: 0,         // own input recorded for frames < sentUpTo
    out: [], outFirst: 0, // own input not sent yet (sent BATCH frames at a time)
    local: new Map(),
    remote: [], remoteMax: [], gone: [],
    pending: 0,          // reset/power flags for the next recorded input
    hashes: new Map(), theirHashes: new Map(),
    rtt: 0, rttSent: 0, lastMsg: 0, stallSince: 0,
    desync: false,
    timer: 0, tick: 0,
    waiting: null,       // host: seats that haven't said "ready" yet
    startSram: null,
    playedAsGuest: false,
  };
  for (let s = 0; s < SEATS; s++) { S.remote.push(new Map()); S.remoteMax.push(-1); S.gone.push(undefined); S.left.push(null); }

  // ---------- small helpers ----------
  function relayUrl() {
    let u = "";
    try { u = new URLSearchParams(location.search).get("relay") || ""; } catch { /* no search */ }
    if (!u) u = (document.querySelector('meta[name="nes-relay"]') || document.querySelector('meta[name="cartology-relay"]'))?.content || "";
    u = u.trim().replace(/\/+$/, "");
    if (u.startsWith("https://")) u = "wss://" + u.slice(8);
    else if (u.startsWith("http://")) u = "ws://" + u.slice(7);
    return u;
  }
  function romHash() {
    const bin = api.getRomBin();
    let h = 0x811c9dc5;
    for (let i = 0; i < bin.length; i++) { h ^= bin.charCodeAt(i); h = Math.imul(h, 0x01000193); }
    return (h >>> 0).toString(16);
  }
  function stateHash() {
    const m = api.nes.cpu.mem;
    let h = 0x811c9dc5;
    for (let i = 0; i < 0x800; i++) { h ^= m[i]; h = Math.imul(h, 0x01000193); }
    for (let i = 0x6000; i < 0x8000; i++) { h ^= m[i]; h = Math.imul(h, 0x01000193); }
    return h >>> 0;
  }
  const b64 = (bytes) => {
    let s = "";
    for (let i = 0; i < bytes.length; i++) s += String.fromCharCode(bytes[i]);
    return btoa(s);
  };
  const unb64 = (str) => {
    const s = atob(str);
    const out = new Uint8Array(s.length);
    for (let i = 0; i < s.length; i++) out[i] = s.charCodeAt(i);
    return out;
  };
  function cleanCode(text) {
    const c = String(text || "").toUpperCase().replace(/[^A-Z]/g, "");
    return c.length === 4 && [...c].every((ch) => CODE_LETTERS.includes(ch)) ? c : "";
  }
  function msg(text) { $("net-msg").textContent = text || ""; }
  function show(view) { for (const v of ["start", "room"]) $("net-" + v).hidden = v !== view; }
  function send(o) { if (S.ws && S.ws.readyState === 1) S.ws.send(JSON.stringify(o)); }
  // Playing in the current game (a seat can be re-taken by a newcomer, who waits for the next start).
  const inGame = (s) => S.act.includes(s) && S.gone[s] === undefined;
  const present = (s) => S.roster.some((r) => r.s === s);
  const nameOf = (s) => S.roster.find((r) => r.s === s)?.name || "Player " + (s + 1);
  const rttOf = (s) => (s === S.seat ? S.rtt : S.roster.find((r) => r.s === s)?.rtt || S.rtt);
  async function copy(text) {
    try { await navigator.clipboard.writeText(text); api.flash("Copied"); } catch { api.flash("Room code: " + text); }
  }

  // ---------- connection ----------
  function connect(path) {
    const base = relayUrl();
    if (!base) { msg("Online play isn't set up on this page yet: it has no server address."); return; }
    if (!window.WebSocket) { msg("This browser can't do online play."); return; }
    const name = ($("net-name").value || "").trim().slice(0, 12);
    try { localStorage.setItem(NAME_KEY, name); } catch { /* private mode */ }
    closeSocket();
    S.seat = -1; S.room = ""; S.roster = []; S.reason = "";
    S.left = S.left.map(() => null);
    show("room");
    $("net-roomcode").textContent = "····";
    $("net-roster").replaceChildren();
    $("net-state").textContent = "Connecting…";
    $("net-go").hidden = true;
    msg("");
    let ws;
    try { ws = new WebSocket(base + path + "?rom=" + romHash() + "&name=" + encodeURIComponent(name)); }
    catch { show("start"); msg("The online server address on this page is not valid."); return; }
    S.ws = ws;
    ws.onmessage = (e) => { if (ws === S.ws) { try { onMessage(JSON.parse(e.data)); } catch (err) { console.error(err); } } };
    ws.onclose = () => {
      if (ws !== S.ws) return;
      if (S.reason === "busy" && S.creating && S.tries++ < 3) { connect("/new"); return; }
      end(S.reason || (S.seat < 0 ? "Couldn't reach the online server. Try again in a moment." : "Lost the connection to the online server."));
    };
  }

  function closeSocket() {
    const ws = S.ws;
    S.ws = null;
    clearInterval(S.timer);
    if (!ws) return;
    try { if (ws.readyState === 1) ws.send(JSON.stringify({ t: "bye" })); } catch { /* closing */ }
    try { ws.close(1000, "bye"); } catch { /* closed */ }
  }

  function makeRoom() { S.creating = true; S.tries = 0; connect("/new"); }
  function joinRoom(text) {
    const code = cleanCode(text ?? $("net-code").value);
    if (!code) { msg("A room code is 4 letters, like KZBD."); return; }
    S.creating = false;
    connect("/join/" + code);
  }

  function onWelcome(o) {
    S.seat = o.s;
    S.room = o.room;
    $("net-roomcode").textContent = o.room;
    S.lastMsg = performance.now();
    S.tick = 0;
    S.timer = setInterval(() => {
      send({ t: "p", ts: performance.now() });
      if (++S.tick % 3 === 0 && S.rtt && Math.abs(S.rtt - S.rttSent) >= 3) { S.rttSent = S.rtt; send({ t: "rtt", ms: Math.round(S.rtt) }); }
      if (performance.now() - S.lastMsg > 8000) { S.reason = "The online server stopped answering."; closeAndEnd(); }
      else if (S.tick % 2 === 0) render();
    }, 1000);
    send({ t: "p", ts: performance.now() });
    api.flash(S.seat === 0 ? "Room " + o.room + " is open" : "Joined room " + o.room);
  }

  function closeAndEnd() { const r = S.reason; closeSocket(); end(r); }

  // ---------- game start ----------
  function hostStart() {
    if (S.seat !== 0 || !S.ws) return;
    const act = S.roster.map((r) => r.s).sort((a, b) => a - b);
    if (act.length < 2) { api.flash("Wait for a friend to join"); return; }
    // Slowest path between two players: player -> relay -> player.
    let worst = 0;
    for (const a of act) for (const b of act) if (a < b) worst = Math.max(worst, (rttOf(a) + rttOf(b)) / 2);
    S.epoch++;
    S.delay = Math.max(2, Math.min(12, Math.ceil(worst / FRAME_MS) + BATCH));
    S.act = act;
    S.four = act.some((s) => s >= 2);
    S.running = false;
    clearRemote();
    S.waiting = new Set(act.filter((s) => s !== 0));
    S.startSram = new Uint8Array(api.wram());
    send({ t: "start", e: S.epoch, d: S.delay, act, four: S.four, rom: romHash(), sram: b64(S.startSram) });
    $("net-state").textContent = "Starting…";
    maybeBegin();
  }

  function maybeBegin() {
    if (S.seat !== 0 || !S.waiting) return;
    for (const s of [...S.waiting]) if (!present(s)) S.waiting.delete(s);
    if (S.waiting.size) return;
    S.waiting = null;
    begin(S.epoch, S.delay, S.act, S.four, S.startSram);
  }

  function clearRemote() {
    for (let s = 0; s < SEATS; s++) { S.remote[s].clear(); S.remoteMax[s] = -1; }
    S.theirHashes.clear();
  }

  // Last frame a departed seat's input was passed on in this game (-1: none).
  function goneFrom(s) {
    const l = S.left[s];
    return l && l.e === S.epoch ? l.f : -1;
  }

  function begin(epoch, delay, act, four, sram) {
    S.epoch = epoch;
    S.delay = delay;
    S.act = act;
    S.four = four;
    S.f = 0;
    S.sentUpTo = delay;
    S.local.clear(); S.hashes.clear();
    S.out = [];
    for (let s = 0; s < SEATS; s++) S.gone[s] = act.includes(s) && s !== S.seat && !present(s) ? goneFrom(s) : undefined;
    // Remote inputs were cleared when this game was announced, and may already
    // hold other players' first frames.
    for (let i = 0; i < delay; i++) {
      S.local.set(i, 0);
      for (const s of act) if (s !== S.seat && !S.remote[s].has(i)) S.remote[s].set(i, 0);
    }
    for (const s of act) S.remoteMax[s] = Math.max(S.remoteMax[s], delay - 1);
    S.pending = 0;
    S.desync = false;
    S.stallSince = 0;
    if (S.seat !== 0 && !S.playedAsGuest) { api.flush(); api.setPersist(false); S.playedAsGuest = true; }
    api.setFourScore(four);
    api.powerOn(sram);
    releaseAll();
    S.running = true;
    api.flash("You are player " + (S.seat + 1));
    render();
  }

  function releaseAll() {
    for (let p = 1; p <= SEATS; p++) for (const k in BIT) api.nes.buttonUp(p, BIT[k]);
  }

  // ---------- messages from the relay ----------
  function onMessage(o) {
    S.lastMsg = performance.now();
    switch (o.t) {
      case "welcome": onWelcome(o); return;
      case "err": S.reason = o.m; return;
      case "closed": S.reason = "The host closed the room."; return;
      case "q": {
        const r = performance.now() - o.ts;
        S.rtt = S.rtt ? S.rtt * 0.8 + r * 0.2 : r;
        return;
      }
      case "roster": {
        const before = new Set(S.roster.map((r) => r.s));
        S.roster = o.list;
        for (const r of o.list) if (!before.has(r.s) && r.s !== S.seat && before.size) api.flash(r.name + " joined");
        render();
        return;
      }
      case "left": {
        S.left[o.s] = { e: o.e, f: o.f };
        S.roster = S.roster.filter((r) => r.s !== o.s);
        if (S.act.includes(o.s) && (S.running || S.waiting)) {
          S.gone[o.s] = goneFrom(o.s);
          api.flash(nameOf(o.s) + " left. Controller " + (o.s + 1) + " is idle now");
        }
        maybeBegin();
        render();
        return;
      }
      case "i": {
        if (o.e !== S.epoch || !S.running) {
          // Others are in a game we are not part of (we joined after it started).
          if (!S.running && !S.othersPlaying) { S.othersPlaying = true; render(); }
          if (o.e !== S.epoch) return;
        }
        if (!Array.isArray(o.v)) return;
        const m = S.remote[o.s];
        for (let k = 0; k < o.v.length; k++) m.set(o.f + k, o.v[k]);
        S.remoteMax[o.s] = Math.max(S.remoteMax[o.s], o.f + o.v.length - 1);
        return;
      }
      case "h": {
        if (o.e !== S.epoch) return;
        const mine = S.hashes.get(o.f);
        if (mine !== undefined) { if (mine !== o.h) flagDesync(); return; }
        const list = S.theirHashes.get(o.f) || [];
        list.push(o.h);
        S.theirHashes.set(o.f, list);
        return;
      }
      case "start": {
        if (S.seat === 0 || o.s !== 0) return;
        if (o.rom !== romHash()) { S.reason = "The host is playing a different game or build."; closeAndEnd(); return; }
        S.epoch = o.e;
        S.othersPlaying = false;
        clearRemote();
        if (!o.act.includes(S.seat)) { S.running = false; render(); return; }
        begin(o.e, o.d, o.act, o.four, unb64(o.sram));
        send({ t: "ready", e: o.e, to: 0 });
        return;
      }
      case "ready":
        if (S.seat === 0 && o.e === S.epoch && S.waiting) { S.waiting.delete(o.s); maybeBegin(); }
        return;
    }
  }

  function flagDesync() {
    if (S.desync) return;
    S.desync = true;
    render();
    api.flash("Out of sync");
  }

  // ---------- the frame loop calls this instead of nes.frame(); false = wait ----------
  function step() {
    if (!S.running) return false;
    while (S.sentUpTo <= S.f + S.delay) {
      const x = api.localButtons() | S.pending;
      S.pending = 0;
      S.local.set(S.sentUpTo, x);
      if (!S.out.length) S.outFirst = S.sentUpTo;
      S.out.push(x);
      S.sentUpTo++;
    }
    if (S.out.length >= BATCH) { send({ t: "i", e: S.epoch, f: S.outFirst, v: S.out }); S.out = []; }
    const pads = [0, 0, 0, 0];
    for (const s of S.act) {
      let x;
      if (s === S.seat) x = S.local.get(S.f);
      else if (S.gone[s] !== undefined && S.f > S.gone[s]) x = 0;
      else x = S.remote[s].get(S.f);
      if (x === undefined) {
        if (!S.stallSince) S.stallSince = performance.now();
        if (performance.now() - S.stallSince > 400) api.setStatus("Waiting for " + nameOf(s) + "…");
        return false;
      }
      pads[s] = x;
    }
    if (S.stallSince) { S.stallSince = 0; api.setStatus(null); }
    S.local.delete(S.f);
    for (const s of S.act) S.remote[s].delete(S.f);
    const flags = pads[0] | pads[1] | pads[2] | pads[3];
    if (flags & F_POWER) api.powerOn(new Uint8Array(api.wram()));
    else if (flags & F_RESET) api.nes.mmap.softReset();
    for (let p = 0; p < SEATS; p++) {
      for (const k in BIT) {
        const b = BIT[k];
        if (pads[p] & (1 << b)) api.nes.buttonDown(p + 1, b); else api.nes.buttonUp(p + 1, b);
      }
    }
    api.nes.frame();
    S.f++;
    if (S.f % HASH_EVERY === 0) {
      const h = stateHash();
      send({ t: "h", e: S.epoch, f: S.f, h });
      S.hashes.set(S.f, h);
      const theirs = S.theirHashes.get(S.f);
      if (theirs) { S.theirHashes.delete(S.f); if (theirs.some((x) => x !== h)) flagDesync(); }
      S.hashes.delete(S.f - HASH_EVERY * 10);
      S.theirHashes.delete(S.f - HASH_EVERY * 10);
      if (S.f % 600 === 0) render();
    }
    return true;
  }

  // Nudge our pace so nobody keeps waiting: slow down a little when we are
  // ahead of the slowest player, speed up a little when behind.
  function speed() {
    if (!S.running) return 1;
    let slowest = Infinity;
    for (const s of S.act) {
      if (s === S.seat || S.gone[s] !== undefined) continue;
      const lag = ((S.rtt + rttOf(s)) / 2) / FRAME_MS;
      slowest = Math.min(slowest, S.remoteMax[s] - S.delay + lag);
    }
    if (slowest === Infinity) return 1;
    const ahead = S.f - slowest;
    return 1 - Math.max(-0.04, Math.min(0.04, ahead * 0.01));
  }

  function request(kind) {
    S.pending |= kind === "power" ? F_POWER : F_RESET;
    api.flash(kind === "power" ? "Power cycled" : "Reset");
  }

  // ---------- panel ----------
  function render() {
    if (!S.ws || S.seat < 0) return;
    const ul = $("net-roster");
    const items = [];
    for (let s = 0; s < SEATS; s++) {
      const r = S.roster.find((x) => x.s === s);
      const li = document.createElement("li");
      const b = document.createElement("b");
      b.textContent = "P" + (s + 1);
      li.append(b);
      if (!r) {
        li.className = "empty";
        li.append(S.running && S.act.includes(s) ? "left" : "open seat");
      } else {
        li.append(r.name);
        if (s === S.seat) li.className = "me";
        const notes = [];
        if (s === 0) notes.push("host");
        if (s === S.seat) notes.push("you");
        const ms = s === S.seat ? S.rtt : r.rtt;
        if (ms) notes.push(Math.round(ms) + " ms");
        if (S.running && !inGame(s)) notes.push("in next game");
        const small = document.createElement("small");
        small.textContent = notes.join(" · ");
        li.append(small);
      }
      items.push(li);
    }
    ul.replaceChildren(...items);

    const waitingIn = S.roster.filter((r) => S.running && !inGame(r.s)).length;
    let state;
    if (S.running) {
      state = "You are player " + (S.seat + 1) + " on controller " + (S.seat + 1) + ". " + S.delay + " frames input delay" + (S.four ? ", Four Score on." : ".");
    } else if (S.seat === 0) {
      state = S.roster.length < 2 ? "Tell your friends the room code. Start when everyone is in." : S.roster.length + " players in the room. Press Start game when everyone is in.";
    } else {
      state = S.othersPlaying ? "A game is on. You'll be in when the host presses Restart." : "Waiting for the host to start the game.";
    }
    $("net-state").textContent = state;
    $("net-desync").hidden = !S.desync;
    const go = $("net-go");
    go.hidden = S.seat !== 0;
    go.disabled = S.roster.length < 2;
    go.textContent = !S.running ? "Start game" : waitingIn ? "Restart to let " + waitingIn + " in" : "Restart";
  }

  function end(reason) {
    const wasRunning = S.running;
    const hadRoom = !!S.ws || S.seat >= 0;
    closeSocket();
    S.running = false;
    S.waiting = null;
    S.seat = -1;
    S.roster = [];
    S.act = [];
    S.othersPlaying = false;
    api.setStatus(null);
    if (wasRunning || S.playedAsGuest) {
      api.setFourScore(false);
      releaseAll();
      api.restoreLocal();
    }
    if (S.playedAsGuest) {
      S.playedAsGuest = false;
      api.setPersist(true);
      api.powerOn(api.loadSram()); // back to this browser's own save
    }
    show("start");
    $("net-desync").hidden = true;
    msg(reason || "");
    if (reason && hadRoom) api.flash(reason.length < 40 ? reason : "Left the room");
  }

  try { $("net-name").value = localStorage.getItem(NAME_KEY) || ""; } catch { /* private mode */ }
  $("net-toggle").addEventListener("click", () => {
    const p = $("net");
    p.hidden = !p.hidden;
    if (!p.hidden) p.scrollIntoView({ block: "nearest", behavior: "smooth" });
  });
  $("net-hostbtn").addEventListener("click", makeRoom);
  $("net-joinbtn").addEventListener("click", () => joinRoom());
  $("net-code").addEventListener("keydown", (e) => { if (e.key === "Enter") joinRoom(); });
  $("net-copycode").addEventListener("click", () => { if (S.room) copy(S.room); });
  $("net-leave").addEventListener("click", () => { S.reason = "You left the room."; closeAndEnd(); });
  $("net-go").addEventListener("click", hostStart);
  addEventListener("pagehide", () => { if (S.ws) closeSocket(); });

  if (!relayUrl()) {
    $("net-start").replaceChildren(Object.assign(document.createElement("p"), {
      textContent: "Online play isn't switched on for this copy of the page yet (no server address).",
    }));
  }

  // Optional: open the page with #room=ABCD to land in the join box.
  function checkLink() {
    const m = location.hash.match(/#room=([A-Za-z]{4})/);
    if (!m) return;
    try { history.replaceState(null, "", location.href.split("#")[0]); } catch { /* sandboxed */ }
    $("net").hidden = false;
    $("net-code").value = m[1].toUpperCase();
    $("net").scrollIntoView({ block: "nearest" });
  }

  return {
    get active() { return S.running; },
    get connecting() { return !!S.ws && !S.running; },
    step, speed, request, checkLink,
    debug: S,
  };
}
