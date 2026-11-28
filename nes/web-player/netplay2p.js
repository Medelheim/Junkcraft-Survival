// Online two-player without a server (copy-paste pairing), used when no relay is set: two browsers run the same emulator in lockstep.
//
// How it works
//  * Pairing is a copy-paste exchange of WebRTC connection codes (no server of
//    our own): the host makes an invite link, the guest opens it and sends back
//    a reply code, the host pastes that in. Public STUN servers help the two
//    browsers find each other through home routers. There is no TURN relay, so
//    a few strict networks (some offices, some mobile carriers) cannot connect.
//  * Once connected, the host sends its 8 KB battery RAM and both sides power
//    on from it at frame 0. From then on only controller bytes cross the wire.
//  * Lockstep: the input you press now is scheduled DELAY frames ahead and sent
//    to the other side. A frame only runs when both players' inputs for it are
//    known, so both emulators see exactly the same inputs on the same frames
//    and stay identical. Reset and Power travel the same way.
//  * The host is player 1 and its save is the one that counts. The guest is
//    player 2, never writes its own browser save while connected, and gets its
//    own save back when the session ends.
//  * Every 2 seconds both sides compare a checksum of NES RAM + cart RAM. If
//    they ever differ, the panel says so and the host can restart both.

const STUN = [{ urls: ["stun:stun.l.google.com:19302", "stun:stun.cloudflare.com:3478"] }];
const HASH_EVERY = 120;
const BIT = { A: 0, B: 1, SELECT: 2, START: 3, UP: 4, DOWN: 5, LEFT: 6, RIGHT: 7 }; // jsnes button codes
const F_RESET = 0x100, F_POWER = 0x200;

export function createNetplay(api) {
  // api: { nes, getRomBin, wram, powerOn, loadSram, flash, setPersist, localButtons, setStatus }
  const $ = (id) => document.getElementById(id);
  const S = {
    role: null,          // "host" | "guest" while a session exists
    pc: null, dc: null,
    running: false,      // lockstep active
    epoch: 0,
    delay: 3,
    f: 0,                // next frame to run
    sentUpTo: 0,         // local input recorded for frames < sentUpTo
    local: new Map(), remote: new Map(),
    remoteMax: -1,
    pending: 0,          // reset/power flags for the next recorded input
    hashes: new Map(), remoteHashes: new Map(),
    rtt: 0, lastMsg: 0, stallSince: 0,
    desync: false,
    pingTimer: 0,
  };

  // ---------- small helpers ----------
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
  const b64u = (bytes) => {
    let s = "";
    for (let i = 0; i < bytes.length; i++) s += String.fromCharCode(bytes[i]);
    return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  };
  const unb64u = (str) => {
    const s = atob(str.replace(/-/g, "+").replace(/_/g, "/"));
    const out = new Uint8Array(s.length);
    for (let i = 0; i < s.length; i++) out[i] = s.charCodeAt(i);
    return out;
  };
  async function pipe(bytes, stream) {
    return new Uint8Array(await new Response(new Blob([bytes]).stream().pipeThrough(stream)).arrayBuffer());
  }
  // A code is "CART1" + kind letter + "z"/"j" (deflated or plain JSON) + base64url.
  async function pack(kind, obj) {
    let bytes = new TextEncoder().encode(JSON.stringify(obj));
    let fmt = "j";
    if (typeof CompressionStream === "function") {
      try { bytes = await pipe(bytes, new CompressionStream("deflate-raw")); fmt = "z"; } catch { /* plain */ }
    }
    return "CART1" + kind + fmt + b64u(bytes);
  }
  async function unpack(kind, text) {
    text = (text || "").trim();
    const hashAt = text.indexOf("#join=");
    if (hashAt >= 0) text = text.slice(hashAt + 6);
    text = decodeURIComponent(text).replace(/\s+/g, "");
    if (!text.startsWith("CART1")) throw new Error("That doesn't look like an invite or reply code.");
    if (text[5] !== kind) throw new Error(kind === "I" ? "That is a reply code. The host pastes that one; you need the invite." : "That is an invite code. Paste the reply code your friend sent back.");
    let bytes = unb64u(text.slice(7));
    if (text[6] === "z") bytes = await pipe(bytes, new DecompressionStream("deflate-raw"));
    return JSON.parse(new TextDecoder().decode(bytes));
  }
  function gatherDone(pc) {
    // Wait for all connection candidates (or 3 s, some browsers never say "complete").
    return new Promise((res) => {
      if (pc.iceGatheringState === "complete") return res();
      const t = setTimeout(res, 3000);
      pc.addEventListener("icegatheringstatechange", () => {
        if (pc.iceGatheringState === "complete") { clearTimeout(t); res(); }
      });
    });
  }
  async function copy(text, el) {
    try { await navigator.clipboard.writeText(text); api.flash("Copied"); return; } catch { /* fallback */ }
    el.focus(); el.select();
    try { document.execCommand("copy"); api.flash("Copied"); } catch { api.flash("Select the text and copy it"); }
  }
  function msg(text) { $("net2-msg").textContent = text || ""; }
  function show(view) {
    for (const v of ["start", "host", "join", "live"]) $("net2-" + v).hidden = v !== view;
  }
  function send(o) { if (S.dc && S.dc.readyState === "open") S.dc.send(JSON.stringify(o)); }

  // ---------- connection ----------
  function newPc() {
    const pc = new RTCPeerConnection({ iceServers: STUN });
    pc.addEventListener("connectionstatechange", () => {
      if (pc !== S.pc) return;
      if (pc.connectionState === "failed") end("Connection lost.");
    });
    return pc;
  }
  function wire(dc) {
    S.dc = dc;
    dc.addEventListener("open", onOpen);
    dc.addEventListener("message", (e) => onMessage(JSON.parse(e.data)));
    dc.addEventListener("close", () => { if (dc === S.dc) end("Your partner left."); });
  }

  async function host() {
    end();
    if (!window.RTCPeerConnection) { msg("This browser can't do online play."); return; }
    S.role = "host";
    show("host");
    $("net2-invite").value = "Making invite…";
    $("net2-reply-in").value = "";
    msg("");
    const pc = S.pc = newPc();
    wire(pc.createDataChannel("cartology", { ordered: true }));
    await pc.setLocalDescription(await pc.createOffer());
    await gatherDone(pc);
    if (pc !== S.pc) return;
    const code = await pack("I", { sdp: pc.localDescription.sdp, rom: romHash() });
    // Inside a frame (itch.io, an artifact) the page's own address isn't the one
    // people share, so hand out the code alone and the guest uses "Join with a code".
    const framed = (() => { try { return window.top !== window; } catch { return true; } })();
    const base = api.noLinks || framed ? "" : location.href.split("#")[0];
    const asLink = base.startsWith("http");
    $("net2-invite").value = asLink ? base + "#join=" + code : code;
    $("net2-invite-what").textContent = asLink ? "invite link" : "invite code";
    msg("Keep this page open while your friend joins.");
  }

  async function hostConnect() {
    if (S.role !== "host" || !S.pc) return;
    try {
      const o = await unpack("R", $("net2-reply-in").value);
      await S.pc.setRemoteDescription({ type: "answer", sdp: o.sdp });
      msg("Connecting…");
    } catch (err) { msg(err.message || "Could not read that reply code."); }
  }

  function join(prefill) {
    end();
    S.role = "guest";
    show("join");
    $("net2-invite-in").value = prefill || "";
    $("net2-reply").value = "";
    $("net2-reply-step").hidden = true;
    msg("");
    if (prefill) makeReply();
  }

  async function makeReply() {
    if (S.role !== "guest") return;
    if (!window.RTCPeerConnection) { msg("This browser can't do online play."); return; }
    let o;
    try { o = await unpack("I", $("net2-invite-in").value); } catch (err) { msg(err.message || "Could not read that invite."); return; }
    if (o.rom !== romHash()) { msg("Your friend is playing a different game or build. Both of you need the same version of this page."); return; }
    if (S.pc) S.pc.close();
    const pc = S.pc = newPc();
    pc.addEventListener("datachannel", (e) => wire(e.channel));
    try {
      await pc.setRemoteDescription({ type: "offer", sdp: o.sdp });
      await pc.setLocalDescription(await pc.createAnswer());
    } catch { msg("That invite is broken or too old. Ask for a new one."); return; }
    $("net2-reply").value = "Making reply…";
    $("net2-reply-step").hidden = false;
    await gatherDone(pc);
    if (pc !== S.pc) return;
    $("net2-reply").value = await pack("R", { sdp: pc.localDescription.sdp });
    msg("Send the reply code to the host. The game starts when they paste it.");
  }

  // ---------- session ----------
  function onOpen() {
    show("live");
    msg("");
    $("net2-restart").hidden = S.role !== "host";
    S.lastMsg = performance.now();
    S.pingTimer = setInterval(() => {
      send({ t: "p", ts: performance.now() });
      if (performance.now() - S.lastMsg > 8000) end("Your partner stopped answering.");
      render();
    }, 1000);
    if (S.role === "host") measureThenStart();
    else { api.flush(); api.setPersist(false); $("net2-state").textContent = "Connected. Waiting for the host…"; }
  }

  async function measureThenStart() {
    $("net2-state").textContent = "Connected. Measuring ping…";
    const rtts = [];
    for (let i = 0; i < 5 && S.dc && S.dc.readyState === "open"; i++) {
      const t0 = performance.now();
      const got = await new Promise((res) => {
        S.onPong = (ts) => res(ts === t0);
        send({ t: "p", ts: t0 });
        setTimeout(() => res(false), 1000);
      });
      if (got) rtts.push(performance.now() - t0);
    }
    S.onPong = null;
    rtts.sort((a, b) => a - b);
    S.rtt = rtts.length ? rtts[Math.floor(rtts.length / 2)] : 100;
    // one-way time in frames, plus one frame of slack
    S.delay = Math.max(2, Math.min(10, Math.ceil(S.rtt / 2 / 16.64) + 1));
    hostStart();
  }

  function hostStart() {
    if (S.role !== "host") return;
    S.epoch++;
    S.running = false; // pause until the guest has restarted too
    clearRemote();
    const sram = new Uint8Array(api.wram());
    S.waitingReady = true;
    send({ t: "start", e: S.epoch, d: S.delay, rom: romHash(), sram: b64u(sram) });
    S.startSram = sram;
    $("net2-state").textContent = "Starting…";
  }

  function clearRemote() {
    S.remote.clear(); S.remoteHashes.clear(); S.remoteMax = -1;
  }

  function begin(epoch, delay, sram) {
    S.epoch = epoch;
    S.delay = delay;
    S.f = 0;
    S.sentUpTo = delay;
    S.local.clear(); S.hashes.clear();
    // S.remote was cleared by clearRemote() when this epoch was announced, and
    // may already hold the partner's first inputs.
    for (let i = 0; i < delay; i++) { S.local.set(i, 0); if (!S.remote.has(i)) S.remote.set(i, 0); }
    S.remoteMax = Math.max(S.remoteMax, delay - 1);
    S.pending = 0;
    S.desync = false;
    S.stallSince = 0;
    api.powerOn(sram);
    for (const k in BIT) { api.nes.buttonUp(1, BIT[k]); api.nes.buttonUp(2, BIT[k]); }
    S.running = true;
    api.flash(S.role === "host" ? "2P on: you are player 1" : "2P on: you are player 2");
    render();
  }

  function onMessage(o) {
    S.lastMsg = performance.now();
    switch (o.t) {
      case "i":
        if (o.e !== S.epoch) return;
        S.remote.set(o.f, o.v);
        if (o.f > S.remoteMax) S.remoteMax = o.f;
        return;
      case "h": {
        if (o.e !== S.epoch) return;
        const mine = S.hashes.get(o.f);
        if (mine === undefined) S.remoteHashes.set(o.f, o.h);
        else { S.hashes.delete(o.f); if (mine !== o.h) flagDesync(); }
        return;
      }
      case "p": send({ t: "q", ts: o.ts }); return;
      case "q":
        if (S.onPong) S.onPong(o.ts);
        else S.rtt = S.rtt ? S.rtt * 0.8 + (performance.now() - o.ts) * 0.2 : performance.now() - o.ts;
        return;
      case "start":
        if (S.role !== "guest") return;
        if (o.rom !== romHash()) { end("The host is playing a different game or build."); return; }
        clearRemote();
        begin(o.e, o.d, unb64u(o.sram));
        send({ t: "ready", e: o.e });
        return;
      case "ready":
        if (S.role !== "host" || o.e !== S.epoch || !S.waitingReady) return;
        S.waitingReady = false;
        begin(S.epoch, S.delay, S.startSram);
        return;
      case "bye":
        end("Your partner left.");
        return;
    }
  }

  function flagDesync() {
    if (S.desync) return;
    S.desync = true;
    render();
    api.flash("Out of sync");
  }

  // Called by the frame loop instead of nes.frame(). Returns false to wait.
  function step() {
    if (!S.running) return false;
    while (S.sentUpTo <= S.f + S.delay) {
      const v = api.localButtons() | S.pending;
      S.pending = 0;
      S.local.set(S.sentUpTo, v);
      send({ t: "i", e: S.epoch, f: S.sentUpTo, v });
      S.sentUpTo++;
    }
    const r = S.remote.get(S.f);
    if (r === undefined) {
      if (!S.stallSince) S.stallSince = performance.now();
      if (performance.now() - S.stallSince > 400) api.setStatus("Waiting for your partner…");
      return false;
    }
    if (S.stallSince) { S.stallSince = 0; api.setStatus(null); }
    const l = S.local.get(S.f);
    S.local.delete(S.f); S.remote.delete(S.f);
    const p1 = S.role === "host" ? l : r;
    const p2 = S.role === "host" ? r : l;
    const flags = p1 | p2;
    if (flags & F_POWER) api.powerOn(new Uint8Array(api.wram()));
    else if (flags & F_RESET) api.nes.mmap.softReset();
    for (const k in BIT) {
      const b = BIT[k];
      if (p1 & (1 << b)) api.nes.buttonDown(1, b); else api.nes.buttonUp(1, b);
      if (p2 & (1 << b)) api.nes.buttonDown(2, b); else api.nes.buttonUp(2, b);
    }
    api.nes.frame();
    S.f++;
    if (S.f % HASH_EVERY === 0) {
      const h = stateHash();
      send({ t: "h", e: S.epoch, f: S.f, h });
      const theirs = S.remoteHashes.get(S.f);
      if (theirs === undefined) S.hashes.set(S.f, h);
      else { S.remoteHashes.delete(S.f); if (theirs !== h) flagDesync(); }
      if (S.f % 600 === 0) render();
    }
    return true;
  }

  // Nudge our pace so neither side keeps waiting for the other.
  function speed() {
    if (!S.running) return 1;
    const theirFrame = S.remoteMax - S.delay + (S.rtt / 2) / 16.64;
    const ahead = S.f - theirFrame; // + = we are ahead, slow down a little
    return 1 - Math.max(-0.04, Math.min(0.04, ahead * 0.01));
  }

  function request(kind) {
    S.pending |= kind === "power" ? F_POWER : F_RESET;
    api.flash(kind === "power" ? "Power cycled" : "Reset");
  }

  function render() {
    if (!S.running) return;
    const who = S.role === "host" ? "You are player 1 (host, your save is used)" : "You are player 2 (the host's save is used)";
    const ping = S.rtt ? Math.round(S.rtt) + " ms ping" : "";
    $("net2-state").textContent = who + ". " + [ping, S.delay + " frames input delay"].filter(Boolean).join(", ") + ".";
    $("net2-desync").hidden = !S.desync;
  }

  function end(reason) {
    const wasRunning = S.running;
    const wasGuest = S.role === "guest";
    const hadSession = !!S.pc;
    S.running = false;
    S.waitingReady = false;
    clearInterval(S.pingTimer);
    const pc = S.pc, dc = S.dc;
    S.pc = null; S.dc = null; S.role = null;
    if (dc && dc.readyState === "open") { try { dc.send(JSON.stringify({ t: "bye" })); } catch { /* closing */ } }
    try { dc && dc.close(); } catch { /* closed */ }
    try { pc && pc.close(); } catch { /* closed */ }
    api.setStatus(null);
    if (wasRunning) {
      for (const k in BIT) api.nes.buttonUp(2, BIT[k]);
      api.restoreLocal();
    }
    if (wasGuest) {
      api.setPersist(true);
      if (wasRunning) api.powerOn(api.loadSram()); // back to this browser's own save
    }
    if (hadSession) {
      show("start");
      $("net2-desync").hidden = true;
      msg(reason || "");
      if (reason) api.flash(reason);
    }
  }

  // ---------- panel ----------
  $("net-toggle").addEventListener("click", () => {
    const p = $("net2");
    p.hidden = !p.hidden;
    if (!p.hidden) p.scrollIntoView({ block: "nearest", behavior: "smooth" });
  });
  $("net2-hostbtn").addEventListener("click", host);
  $("net2-joinbtn").addEventListener("click", () => join(""));
  $("net2-copyinvite").addEventListener("click", () => copy($("net2-invite").value, $("net2-invite")));
  $("net2-connect").addEventListener("click", hostConnect);
  $("net2-makereply").addEventListener("click", makeReply);
  $("net2-copyreply").addEventListener("click", () => copy($("net2-reply").value, $("net2-reply")));
  $("net2-leave").addEventListener("click", () => end("You left the session."));
  $("net2-restart").addEventListener("click", () => { if (S.running && S.role === "host") hostStart(); });
  for (const id of ["net2-cancel1", "net2-cancel2"]) $(id).addEventListener("click", () => { end(); show("start"); msg(""); });
  addEventListener("pagehide", () => end());

  // Some pages (for example a Claude artifact frame) switch WebRTC off for everyone.
  if (!window.RTCPeerConnection) {
    $("net2-start").replaceChildren(Object.assign(document.createElement("p"), {
      textContent: "Online play can't run on this page: it switches off the browser feature it needs (WebRTC). " +
        "Use the game's own page instead (the version hosted on its own website); it works in Chrome, Firefox, Safari, Edge and Brave.",
    }));
  }

  function checkLink() {
    const m = location.hash.match(/#join=(.+)$/);
    if (!m) return;
    try { history.replaceState(null, "", location.href.split("#")[0]); } catch { /* sandboxed */ }
    $("net2").hidden = false;
    join(m[1]);
    $("net2").scrollIntoView({ block: "nearest" });
  }

  addEventListener("hashchange", () => { if (api.getRomBin()) checkLink(); });

  return {
    get active() { return S.running; },
    get connecting() { return !!S.pc && !S.running; },
    step, speed, request, checkLink,
    debug: S,
  };
}
