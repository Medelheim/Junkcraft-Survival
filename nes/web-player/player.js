// Standalone NES web player: one game per page. jsnes + keyboard, gamepad
// and touch controls, sound, local 2 players, online play for up to 4, and
// the cart's 8 KB battery RAM kept in this browser (only for battery carts).
// Everything game-specific lives in game.json next to this file.
import { installSurom } from "./mmc1-surom.js";
import { createNetplay as createRelayNetplay } from "./netplay.js";
import { createNetplay as createDirectNetplay } from "./netplay2p.js";

// Filled in from game.json by loadConfig() before anything else runs.
let GAME = {};
let ROM_URL = "game.nes";
let SRAM_KEY = "nes.sram";
let battery = false;  // from the iNES header (byte 6 bit 1)


const jsnes = window.jsnes;
const canvas = document.getElementById("screen");
const statusEl = document.getElementById("status");
const ctx = canvas.getContext("2d");
const img = ctx.createImageData(256, 240);
const u32 = new Uint32Array(img.data.buffer);

// ---------- battery RAM ----------
function loadSram() {
  const ram = new Uint8Array(0x2000);
  try {
    const saved = localStorage.getItem(SRAM_KEY);
    if (saved) {
      const bin = atob(saved);
      for (let i = 0; i < Math.min(bin.length, ram.length); i++) ram[i] = bin.charCodeAt(i);
    }
  } catch { /* storage unavailable: play without saves */ }
  return ram;
}
function toBase64(bytes) {
  let bin = "";
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin);
}
function wram() { return nes.cpu.mem.subarray(0x6000, 0x8000); }

let dirty = false;
let saveTimer;
let persist = true; // false while playing as the guest in an online session
function setPersist(on) {
  if (!on) { flush(); clearTimeout(saveTimer); dirty = false; }
  persist = on;
}
function flush() {
  if (!dirty || !battery) return;
  dirty = false;
  try { localStorage.setItem(SRAM_KEY, toBase64(wram())); } catch { /* full or blocked */ }
}
addEventListener("pagehide", flush);
document.addEventListener("visibilitychange", () => { if (document.hidden) flush(); });

// ---------- audio ----------
// The emulator makes 44100 samples per second of NES time; the sound card pulls
// them out in blocks. Three things keep that click-free:
//  * a DC-blocking high-pass filter (the NES has one too), so a channel left
//    parked at a non-zero level (common after Reset) is silent, not a step,
//  * on an empty buffer the last sample fades out instead of jumping to 0,
//  * the frame loop below speeds up or slows down slightly to keep the buffer
//    near TARGET, so it never runs dry in the first place.
const MASK = 32767;
const ring = new Float32Array(MASK + 1);
let wr = 0, rd = 0;
const TARGET = 3072;      // samples queued (~70 ms)
let audio = null;
let muted = false;
let hpPrevIn = 0, hpPrevOut = 0;
const audioStats = { underruns: 0, skips: 0 };
const HP = 0.996;         // ~28 Hz DC blocker at 44.1 kHz
function queued() { return (wr - rd) & MASK; }
function startAudio() {
  if (audio) { if (audio.state !== "running") audio.resume(); return; }
  const AC = window.AudioContext || window.webkitAudioContext;
  if (!AC) return;
  try { audio = new AC({ sampleRate: 44100 }); } catch { audio = new AC(); }
  const step = 44100 / audio.sampleRate; // resample if the device ignores 44.1 kHz
  let pos = 0, last = 0, primed = false;
  const node = audio.createScriptProcessor(2048, 0, 1);
  node.onaudioprocess = (e) => {
    const out = e.outputBuffer.getChannelData(0);
    if (!primed && queued() >= TARGET) primed = true;
    for (let i = 0; i < out.length; i++) {
      if (!primed || queued() < 2) { if (primed) audioStats.underruns++; last *= 0.995; out[i] = muted ? 0 : last; primed = false; continue; }
      const a = ring[rd], b = ring[(rd + 1) & MASK];
      last = a + (b - a) * pos;
      out[i] = muted ? 0 : last;
      pos += step;
      while (pos >= 1) { pos -= 1; rd = (rd + 1) & MASK; }
    }
    // way behind (tab was hidden): skip ahead to the target fill
    if (queued() > TARGET * 4) { rd = (wr - TARGET) & MASK; audioStats.skips++; }
  };
  node.connect(audio.destination);
}
addEventListener("pointerdown", startAudio);
addEventListener("keydown", startAudio);

// ---------- emulator ----------
const nes = new jsnes.NES({
  onFrame(fb) {
    for (let i = 0; i < 61440; i++) u32[i] = 0xff000000 | fb[i];
    ctx.putImageData(img, 0, 0);
  },
  onAudioSample(l, r) {
    const x = (l + r) * 0.5;
    hpPrevOut = HP * (hpPrevOut + x - hpPrevIn);
    hpPrevIn = x;
    if (queued() < MASK) { ring[wr] = hpPrevOut; wr = (wr + 1) & MASK; }
  },
  onBatteryRamWrite() {
    // The menu copies whole save slots in and out, so save once things settle.
    if (!persist || !battery) return;
    dirty = true;
    clearTimeout(saveTimer);
    saveTimer = setTimeout(flush, 400);
  },
  sampleRate: 44100,
});
// Controllers 3 and 4 for online play with a Four Score (see mmc1-surom.js).
nes.controllers[3] = new jsnes.Controller();
nes.controllers[4] = new jsnes.Controller();
nes.fourScore = false;
window.nesPlayer = { nes, audioStats, queued: () => queued(), game: () => GAME }; // handy from the browser console

let romBin = "";
function powerOn(ram) {
  nes.loadROM(romBin);
  if (!nes.mmap.softReset) nes.mmap.softReset = softResetGeneric; // non-MMC1 mappers
  if (ram) nes.cpu.mem.set(ram, 0x6000); // battery RAM survives power-off
}

const buttons = {};   // player 1 (also what online play sends)
const buttons2 = {};  // player 2 on this computer (second gamepad or keys)
function press(b, down) {
  if (!romBin || buttons[b] === down) return;
  buttons[b] = down;
  if (net.active) return; // online: the lockstep loop reads `buttons` each frame
  const code = jsnes.Controller["BUTTON_" + b];
  if (down) nes.buttonDown(1, code); else nes.buttonUp(1, code);
}
function press2(b, down) {
  if (!romBin || buttons2[b] === down) return;
  buttons2[b] = down;
  if (net.active) return; // online: each computer is one player
  const code = jsnes.Controller["BUTTON_" + b];
  if (down) nes.buttonDown(2, code); else nes.buttonUp(2, code);
}

function reset() {
  if (!romBin) return;
  if (net.active) { net.request("reset"); return; }
  nes.mmap.softReset(); // keeps cart RAM, NES RAM and mapper state, like the console button
  flash("Reset");
}
// Reset for mappers other than MMC1 (jsnes has no Reset button of its own):
// quieten PPU and APU, then restart the CPU. RAM and mapper state stay.
function softResetGeneric() {
  nes.mmap.regWrite(0x2000, 0);
  nes.mmap.regWrite(0x2001, 0);
  nes.mmap.regWrite(0x4015, 0);
  nes.cpu.requestIrq(nes.cpu.IRQ_RESET);
}
function power() {
  if (!romBin) return;
  if (net.active) { net.request("power"); return; }
  const ram = new Uint8Array(wram());
  powerOn(ram);
  flash("Power cycled");
}

// ---------- game.json ----------
async function loadConfig() {
  try {
    const r = await fetch("game.json", { cache: "no-cache" });
    if (r.ok) GAME = await r.json();
  } catch { /* defaults */ }
  ROM_URL = GAME.rom || "game.nes";
  const id = String(GAME.id || ROM_URL.replace(/\.nes$/i, "")).toLowerCase().replace(/[^a-z0-9_-]+/g, "-") || "game";
  GAME.id = id;
  SRAM_KEY = id + ".sram";
  BIND_KEY = id + ".controls";
  loadBinds();
  renderBinds();
  applyConfigToPage();
}
function applyConfigToPage() {
  const title = GAME.title || "NES game";
  document.title = title;
  for (const el of document.querySelectorAll("[data-game=title]")) el.textContent = title;
  const set = (sel, text) => {
    for (const el of document.querySelectorAll(sel)) { el.textContent = text || ""; el.hidden = !text; }
  };
  set("[data-game=tagline]", GAME.tagline);
  set("[data-game=players]", GAME.players ? "Players: " + GAME.players : "");
  const about = document.getElementById("about");
  if (about) {
    const lines = Array.isArray(GAME.about) ? GAME.about : GAME.about ? [GAME.about] : [];
    about.replaceChildren(...lines.map((t) => { const p = document.createElement("p"); p.textContent = t; return p; }));
    document.getElementById("about-card").hidden = !lines.length;
  }
  if (GAME.accent) document.documentElement.style.setProperty("--accent", GAME.accent);
  if (GAME.online === false) document.getElementById("net-toggle").hidden = true;
  if (GAME.twoPlayerKeys === false) document.getElementById("p2keys").hidden = true;
}

async function boot() {
  try {
    await loadConfig();
    const res = await fetch(ROM_URL);
    if (!res.ok) throw new Error("ROM " + ROM_URL + ": HTTP " + res.status);
    const bytes = new Uint8Array(await res.arrayBuffer());
    if (bytes[0] !== 0x4e || bytes[1] !== 0x45 || bytes[2] !== 0x53 || bytes[3] !== 0x1a) throw new Error(ROM_URL + " is not an iNES file");
    battery = (bytes[6] & 2) !== 0 || GAME.battery === true;
    if (GAME.battery === false) battery = false;
    for (const id of ["export", "import"]) $(id).hidden = !battery;
    for (const el of document.querySelectorAll("[data-battery]")) el.hidden = !battery;
    let bin = "";
    for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
    romBin = bin;
    nes.loadROM(romBin);  // first load gives us jsnes's mapper classes
    installSurom(nes);    // swap in the accurate MMC1 mapper (jsnes's own has bugs)
    powerOn(battery ? loadSram() : null);
    statusEl.hidden = true;
    // NES frame rate is 60.0988 Hz. With sound running, nudge the pace by up to
    // 2% so the sound buffer stays near TARGET (no gaps, no growing lag).
    const FRAME_MS = 1000 / 60.0988;
    let last = performance.now();
    let acc = 0;
    const loop = (t) => {
      pollGamepad();
      pollGamepad2();
      let speed = net.active ? net.speed() : 1;
      if (audio && audio.state === "running") {
        const err = (TARGET - queued()) / TARGET;   // + = buffer too empty
        speed *= 1 + Math.max(-0.02, Math.min(0.02, err * 0.05));
        if (queued() < 512) acc += FRAME_MS;        // nearly dry: one frame extra now
      }
      acc += Math.min(t - last, 100) * speed;
      last = t;
      let n = 0;
      while (acc >= FRAME_MS && n < 4) {
        if (net.active) { if (!net.step()) { acc = Math.min(acc, FRAME_MS); break; } }
        else nes.frame();
        acc -= FRAME_MS; n++;
      }
      if (n === 4) acc = 0;
      requestAnimationFrame(loop);
    };
    requestAnimationFrame(loop);
    net.checkLink();
  } catch (err) {
    console.error(err);
    statusEl.textContent = "Could not load the game.";
  }
}

// ---------- input bindings (keyboard + gamepad), remappable, saved per browser ----------
const ACTIONS = ["UP", "DOWN", "LEFT", "RIGHT", "A", "B", "START", "SELECT", "RESET"];
const ACTION_NAMES = { UP: "Up", DOWN: "Down", LEFT: "Left", RIGHT: "Right", A: "A", B: "B", START: "Start", SELECT: "Select", RESET: "Reset" };
let BIND_KEY = "nes.controls";
// Keyboard: two slots per action. Gamepad: two slots per action;
// "b0" = button 0, "a1-" / "a1+" = axis 1 pushed negative / positive (standard mapping).
const DEFAULT_BINDS = {
  UP:     { keys: ["ArrowUp", "KeyW"],     pad: ["b12", "a1-"] },
  DOWN:   { keys: ["ArrowDown", "KeyS"],   pad: ["b13", "a1+"] },
  LEFT:   { keys: ["ArrowLeft", "KeyA"],   pad: ["b14", "a0-"] },
  RIGHT:  { keys: ["ArrowRight", "KeyD"],  pad: ["b15", "a0+"] },
  A:      { keys: ["KeyX", ""],            pad: ["b0", "b3"] },
  B:      { keys: ["KeyZ", ""],            pad: ["b1", "b2"] },
  START:  { keys: ["Enter", ""],           pad: ["b9", ""] },
  SELECT: { keys: ["ShiftRight", "ShiftLeft"], pad: ["b8", ""] },
  RESET:  { keys: ["KeyR", ""],            pad: ["", ""] },
};
const clone = (o) => JSON.parse(JSON.stringify(o));
let binds = clone(DEFAULT_BINDS);
function loadBinds() {
  binds = clone(DEFAULT_BINDS);
  try {
    const saved = JSON.parse(localStorage.getItem(BIND_KEY) || "null");
    if (saved) for (const a of ACTIONS) {
      if (saved[a] && Array.isArray(saved[a].keys) && Array.isArray(saved[a].pad)) {
        binds[a] = { keys: saved[a].keys.slice(0, 2), pad: saved[a].pad.slice(0, 2) };
      }
    }
  } catch { /* defaults */ }
  rebuildKeyIndex();
}
// Player 2 on the same keyboard (fixed keys, shown on the page). A second
// gamepad is player 2 as well, using player 1's controller layout.
const P2_KEYS = { KeyI: "UP", KeyK: "DOWN", KeyJ: "LEFT", KeyL: "RIGHT", Period: "A", Comma: "B", KeyO: "START", KeyU: "SELECT" };
function saveBinds() { try { localStorage.setItem(BIND_KEY, JSON.stringify(binds)); } catch { /* ignore */ } }

let keyIndex = {};
function rebuildKeyIndex() {
  keyIndex = {};
  for (const a of ACTIONS) for (const k of binds[a].keys) if (k) keyIndex[k] = a;
}
rebuildKeyIndex();

let listening = null; // { action, kind: "keys" | "pad", slot, el }

function act(action, down) {
  if (action === "RESET") { if (down) reset(); return; }
  press(action, down);
}

// ---------- keyboard ----------
const key = (down) => (e) => {
  if (listening && listening.kind === "keys") {
    if (!down) return;
    e.preventDefault();
    if (e.code === "Escape") stopListening();
    else if (e.code === "Backspace" || e.code === "Delete") assign("");
    else assign(e.code);
    return;
  }
  if (e.target.closest && e.target.closest("input, textarea, select")) return;
  const a = keyIndex[e.code];
  if (!a) {
    const b = GAME.twoPlayerKeys !== false && P2_KEYS[e.code];
    if (b) { e.preventDefault(); press2(b, down); }
    return;
  }
  e.preventDefault();
  if (a === "RESET" && e.repeat) return;
  act(a, down);
};
addEventListener("keydown", key(true));
addEventListener("keyup", key(false));
addEventListener("blur", () => {
  Object.keys(buttons).forEach((b) => press(b, false));
  Object.keys(buttons2).forEach((b) => press2(b, false));
});

// ---------- gamepad ----------
function allPads() {
  try {
    const pads = navigator.getGamepads ? navigator.getGamepads() : [];
    return Array.from(pads || []).filter(Boolean);
  } catch { return []; }
}
function firstPad() { return allPads()[0] || null; }
function inputActive(gp, id) {
  if (!id) return false;
  if (id[0] === "b") { const b = gp.buttons[+id.slice(1)]; return !!(b && (b.pressed || b.value > 0.5)); }
  const v = gp.axes[parseInt(id.slice(1), 10)] || 0;
  return id.endsWith("-") ? v < -0.5 : v > 0.5;
}
function activeInputs(gp) {
  const out = [];
  gp.buttons.forEach((b, i) => { if (b && (b.pressed || b.value > 0.5)) out.push("b" + i); });
  gp.axes.forEach((v, i) => { if (v < -0.6) out.push("a" + i + "-"); else if (v > 0.6) out.push("a" + i + "+"); });
  return out;
}
const padState = {};
let padHeld = new Set(); // inputs held when listening started, ignored until released
function pollGamepad() {
  const gp = firstPad();
  if (!gp) return;
  if (listening && listening.kind === "pad") {
    const now = activeInputs(gp);
    padHeld = new Set([...padHeld].filter((id) => now.includes(id)));
    const fresh = now.find((id) => !padHeld.has(id));
    if (fresh) assign(fresh);
    return;
  }
  for (const a of ACTIONS) {
    const want = binds[a].pad.some((id) => inputActive(gp, id));
    if (padState[a] !== want) { padState[a] = want; act(a, want); }
  }
}
// Second gamepad = player 2, same button layout as player 1's.
const padState2 = {};
function pollGamepad2() {
  const gp = allPads()[1];
  if (!gp || listening) return;
  for (const a of ACTIONS) {
    if (a === "RESET") continue;
    const want = binds[a].pad.some((id) => inputActive(gp, id));
    if (padState2[a] !== want) { padState2[a] = want; press2(a, want); }
  }
}
addEventListener("gamepadconnected", () => { flash(allPads().length > 1 ? "Controller 2 connected" : "Controller connected"); renderPadName(); });
addEventListener("gamepaddisconnected", () => renderPadName());

// ---------- remapping panel ----------
function keyLabel(code) {
  if (!code) return "–";
  const named = { ArrowUp: "↑", ArrowDown: "↓", ArrowLeft: "←", ArrowRight: "→", Enter: "Enter", Space: "Space",
    ShiftLeft: "L Shift", ShiftRight: "R Shift", ControlLeft: "L Ctrl", ControlRight: "R Ctrl",
    AltLeft: "L Alt", AltRight: "R Alt", Backquote: "`", Tab: "Tab", Escape: "Esc" };
  if (named[code]) return named[code];
  if (code.startsWith("Key")) return code.slice(3);
  if (code.startsWith("Digit")) return code.slice(5);
  if (code.startsWith("Numpad")) return "Num " + code.slice(6);
  return code;
}
const PAD_NAMES = { b0: "A / ✕", b1: "B / ○", b2: "X / □", b3: "Y / △", b4: "LB", b5: "RB", b6: "LT", b7: "RT",
  b8: "Back", b9: "Start", b10: "L3", b11: "R3", b12: "D↑", b13: "D↓", b14: "D←", b15: "D→", b16: "Home",
  "a0-": "Stick ←", "a0+": "Stick →", "a1-": "Stick ↑", "a1+": "Stick ↓" };
function padLabel(id) {
  if (!id) return "–";
  if (PAD_NAMES[id]) return PAD_NAMES[id];
  return id[0] === "b" ? "Button " + id.slice(1) : "Axis " + id.slice(1, -1) + (id.endsWith("-") ? " −" : " +");
}
function renderPadName() {
  const el = document.getElementById("padname");
  if (!el) return;
  const pads = allPads();
  const name = (gp) => gp.id.replace(/\s*\(.*?\)\s*/g, " ").trim();
  el.textContent = !pads.length ? "No controller found. Plug one in and press a button."
    : "Controller: " + name(pads[0]) + (pads[1] ? " · Player 2: " + name(pads[1]) : "");
}
function renderBinds() {
  const tbody = document.getElementById("bindrows");
  if (!tbody) return;
  tbody.replaceChildren();
  for (const a of ACTIONS) {
    const tr = document.createElement("tr");
    const th = document.createElement("th");
    th.scope = "row";
    th.textContent = ACTION_NAMES[a];
    tr.append(th);
    for (const kind of ["keys", "pad"]) {
      for (let slot = 0; slot < 2; slot++) {
        const td = document.createElement("td");
        const b = document.createElement("button");
        b.type = "button";
        b.className = "chip";
        const id = binds[a][kind][slot];
        b.textContent = kind === "keys" ? keyLabel(id) : padLabel(id);
        b.title = (kind === "keys" ? "Key" : "Controller") + " for " + ACTION_NAMES[a] + ". Click, then press the new one.";
        b.addEventListener("click", () => startListening(a, kind, slot, b));
        td.append(b);
        tr.append(td);
      }
    }
    tbody.append(tr);
  }
}
function startListening(action, kind, slot, el) {
  stopListening();
  listening = { action, kind, slot, el };
  el.classList.add("listening");
  el.textContent = kind === "keys" ? "Press a key…" : "Press a button…";
  const gp = firstPad();
  padHeld = new Set(gp ? activeInputs(gp) : []);
  Object.keys(buttons).forEach((b) => press(b, false));
  document.getElementById("bindhint").textContent =
    kind === "keys" ? "Press the new key. Esc cancels, Backspace clears." : "Press the new button or push a stick. Esc cancels.";
}
function stopListening() {
  if (!listening) return;
  listening = null;
  renderBinds();
  document.getElementById("bindhint").textContent = "Click a box, then press the key or button you want.";
}
function assign(id) {
  const { action, kind, slot } = listening;
  if (id) for (const a of ACTIONS) binds[a][kind] = binds[a][kind].map((x) => (x === id ? "" : x)); // one action per input
  binds[action][kind][slot] = id;
  saveBinds();
  rebuildKeyIndex();
  stopListening();
}
document.addEventListener("keydown", (e) => { if (listening && listening.kind === "pad" && e.code === "Escape") stopListening(); });
document.getElementById("bindreset")?.addEventListener("click", () => {
  binds = clone(DEFAULT_BINDS);
  saveBinds();
  rebuildKeyIndex();
  stopListening();
  renderBinds();
  flash("Default controls");
});
renderBinds();
renderPadName();

// ---------- touch / mouse buttons ----------
document.querySelectorAll("[data-btn]").forEach((el) => {
  const b = el.dataset.btn;
  const up = () => { el.classList.remove("down"); press(b, false); };
  el.addEventListener("contextmenu", (e) => e.preventDefault());
  el.addEventListener("pointerdown", (e) => {
    e.preventDefault();
    el.setPointerCapture?.(e.pointerId);
    el.classList.add("down");
    press(b, true);
  });
  el.addEventListener("pointerup", up);
  el.addEventListener("pointercancel", up);
  el.addEventListener("lostpointercapture", up);
});

// ---------- console buttons ----------
const $ = (id) => document.getElementById(id);
$("reset").addEventListener("click", reset);
$("power").addEventListener("click", power);
$("mute").addEventListener("click", (e) => {
  muted = !muted;
  e.currentTarget.textContent = muted ? "Sound off" : "Sound on";
  e.currentTarget.setAttribute("aria-pressed", String(muted));
});
$("export").addEventListener("click", () => {
  if (!romBin) return;
  const blob = new Blob([new Uint8Array(wram())], { type: "application/octet-stream" });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = GAME.id + ".sav";
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
});
$("import").addEventListener("click", () => $("savefile").click());
$("savefile").addEventListener("change", async (e) => {
  const file = e.target.files[0];
  e.target.value = "";
  if (!file || !romBin) return;
  if (net.active || net.connecting) { flash("Leave the online room first"); return; }
  const data = new Uint8Array(await file.arrayBuffer());
  if (data.length !== 0x2000) { flash("Not an 8 KB .sav"); return; }
  if (!confirm("Replace this browser's " + (GAME.title || "game") + " save with " + file.name + "?")) return;
  powerOn(data);
  dirty = true;
  flush();
  flash("Save loaded");
});

// Full screen. Phones and tablets: the whole page, so the touch controls stay
// (with a CSS "play mode" that drops the text, for phones without the
// Fullscreen API such as iPhone). Desktop: just the TV, letterboxed 256:240.
const touchUI = matchMedia("(hover: none), (pointer: coarse)");
function fsElement() { return document.fullscreenElement || document.webkitFullscreenElement || null; }
function exitFs() { (document.exitFullscreen || document.webkitExitFullscreen)?.call(document)?.catch?.(() => {}); }
function enterFs(el) {
  try {
    const fn = el.requestFullscreen || el.webkitRequestFullscreen;
    if (!fn) return Promise.reject(new Error("no fullscreen"));
    return Promise.resolve(fn.call(el, { navigationUI: "hide" }));
  } catch (err) { return Promise.reject(err); }
}
function setPlayMode(on) {
  document.body.classList.toggle("playmode", on);
  $("full").textContent = on ? "Exit full screen" : "Full screen";
}
$("full").addEventListener("click", () => {
  if (touchUI.matches) {
    if (document.body.classList.contains("playmode")) { if (fsElement()) exitFs(); setPlayMode(false); return; }
    setPlayMode(true);
    enterFs(document.documentElement).catch(() => { /* play mode alone still fills the screen */ });
    scrollTo(0, 0);
  } else {
    if (fsElement()) { exitFs(); return; }
    enterFs($("tv")).catch(() => flash("Full screen not available here"));
  }
});
const onFsChange = () => {
  if (!fsElement() && touchUI.matches) setPlayMode(false);
  if (!touchUI.matches) $("full").textContent = fsElement() ? "Exit full screen" : "Full screen";
};
document.addEventListener("fullscreenchange", onFsChange);
document.addEventListener("webkitfullscreenchange", onFsChange);

let flashTimer;
function flash(text) {
  const el = $("toast");
  const span = document.createElement("span");
  span.textContent = text;
  el.replaceChildren(span);
  el.hidden = false;
  clearTimeout(flashTimer);
  flashTimer = setTimeout(() => { el.hidden = true; }, 1200);
}

// ---------- online play ----------
// With a relay address (<meta name="nes-relay"> or ?relay=...): rooms with
// 4-letter codes for up to four (netplay.js). Without one: two players pair by
// swapping codes, no server needed (netplay2p.js, WebRTC + public STUN).
function relayAddress() {
  let u = "";
  try { u = new URLSearchParams(location.search).get("relay") || ""; } catch { /* no search */ }
  if (!u) u = (document.querySelector('meta[name="nes-relay"]') || document.querySelector('meta[name="cartology-relay"]'))?.content || "";
  return u.trim();
}
const useRelay = !!relayAddress();
$(useRelay ? "net2" : "net").remove();
$("net-toggle").textContent = useRelay ? "Play online" : "2 players online";
const net = (useRelay ? createRelayNetplay : createDirectNetplay)({
  nes,
  getRomBin: () => romBin,
  wram,
  powerOn,
  loadSram,
  flush,
  setPersist,
  flash,
  setStatus(text) { statusEl.textContent = text || ""; statusEl.hidden = !text; },
  localButtons() {
    let v = 0;
    for (const b of ["A", "B", "SELECT", "START", "UP", "DOWN", "LEFT", "RIGHT"]) if (buttons[b]) v |= 1 << jsnes.Controller["BUTTON_" + b];
    return v;
  },
  setFourScore(on) { nes.fourScore = !!on; },
  restoreLocal() { // back to single player: controller 1 = what is held right now
    for (const b of ["A", "B", "SELECT", "START", "UP", "DOWN", "LEFT", "RIGHT"]) {
      const code = jsnes.Controller["BUTTON_" + b];
      if (buttons[b]) nes.buttonDown(1, code); else nes.buttonUp(1, code);
      if (buttons2[b]) nes.buttonDown(2, code); else nes.buttonUp(2, code);
    }
  },
});
window.nesPlayer.net = net.debug;

boot();
