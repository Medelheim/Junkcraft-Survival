// Usage: node test4p.cjs <web player folder> ws://127.0.0.1:8787 <screenshot folder>  (needs Playwright)
// 4-browser lockstep test for the Cartology online player.
// Pages are served from disk through Playwright routing (no web server).
const { chromium } = require("playwright");
const fs = require("fs");
const path = require("path");
const WEB = process.argv[2];
const RELAY = process.argv[3] || "ws://localhost:8787";
const OUT = process.argv[4] || ".";
const SITE = "http://localhost:8000/";
const types = { ".html": "text/html", ".js": "text/javascript", ".nes": "application/octet-stream", ".txt": "text/plain" };

const log = (...a) => console.log(new Date().toISOString().slice(11, 19), ...a);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function open(browser, name) {
  const ctx = await browser.newContext({ viewport: { width: 900, height: 1100 } });
  await ctx.route("**/*", (route) => {
    const u = new URL(route.request().url());
    if (u.host !== "localhost:8000") return route.abort();
    const f = path.join(WEB, u.pathname === "/" ? "index.html" : u.pathname.slice(1));
    if (!fs.existsSync(f)) return route.fulfill({ status: 404, body: "" });
    route.fulfill({ status: 200, body: fs.readFileSync(f), headers: { "content-type": types[path.extname(f)] || "application/octet-stream" } });
  });
  const page = await ctx.newPage();
  page.on("pageerror", (e) => log(name, "PAGE ERROR", e.message));
  page.on("console", (m) => { if (m.type() === "error" && !m.text().includes("Failed to load resource")) log(name, "console:", m.text()); });
  await page.goto(SITE + "?relay=" + encodeURIComponent(RELAY));
  await page.waitForFunction(() => window.cartology && document.getElementById("status").hidden);
  await page.click("#net-toggle");
  await page.fill("#net-name", name);
  page.label = name;
  return page;
}
const st = (p) => p.evaluate(() => { const S = window.cartology.net; return { seat: S.seat, running: S.running, f: S.f, e: S.epoch, desync: S.desync, act: S.act, four: S.four, delay: S.delay, room: S.room, msg: document.getElementById("net-msg").textContent, state: document.getElementById("net-state").textContent }; });
const hashesOf = (p) => p.evaluate(() => Object.fromEntries(window.cartology.net.hashes));

function compareHashes(all, label) {
  const common = Object.keys(all[0]).filter((f) => all.every((h) => h[f] !== undefined));
  let bad = 0;
  for (const f of common) if (!all.every((h) => h[f] === all[0][f])) bad++;
  log(label, "checksums compared at", common.length, "frames:", bad ? bad + " MISMATCH" : "all equal");
  if (!common.length || bad) process.exitCode = 1;
}

(async () => {
  const browser = await chromium.launch({ args: ["--disable-features=LocalNetworkAccessChecks,PrivateNetworkAccessChecks,BlockInsecurePrivateNetworkRequests", "--proxy-bypass-list=<-loopback>"] });
  const pages = [];
  for (const n of ["Thomas", "Anna", "Bo", "Cleo"]) pages.push(await open(browser, n));
  const [p1, p2, p3, p4] = pages;

  await p1.click("#net-hostbtn");
  await p1.waitForFunction(() => window.cartology.net.room);
  const code = (await st(p1)).room;
  log("room code", code);
  for (const p of [p2, p3, p4]) { await p.fill("#net-code", code.toLowerCase()); await p.click("#net-joinbtn"); }
  await p1.waitForFunction(() => window.cartology.net.roster.length === 4);
  await sleep(3500); // let ping reports arrive
  await p1.screenshot({ path: path.join(OUT, "lobby.png"), clip: { x: 0, y: 0, width: 900, height: 1100 } });
  log("roster", JSON.stringify(await p1.evaluate(() => window.cartology.net.roster)));
  // A fifth player is refused.
  const p5 = await open(browser, "Dan");
  await p5.fill("#net-code", code); await p5.click("#net-joinbtn");
  await p5.waitForFunction(() => document.getElementById("net-msg").textContent);
  log("5th player:", (await st(p5)).msg);

  await p1.click("#net-go");
  await Promise.all(pages.map((p) => p.waitForFunction(() => window.cartology.net.running && window.cartology.net.f > 200, null, { timeout: 20000 })));
  log("started", JSON.stringify(await Promise.all(pages.map(st)).then((a) => a.map((s) => ({ seat: s.seat, f: s.f, delay: s.delay, four: s.four })))));

  // Each player holds a different button; every console must see it on the right pad.
  await p3.bringToFront();
  await p3.keyboard.down("ArrowLeft");   // P3 holds Left
  await p4.keyboard.down("x");           // P4 holds A
  await p1.keyboard.down("ArrowDown");   // P1 moves the menu cursor
  await sleep(800);
  const pads = await Promise.all(pages.map((p) => p.evaluate(() => [1, 2, 3, 4].map((c) => window.cartology.nes.controllers[c].state.slice(0, 8).map((x) => x & 1).join("")))));
  log("pads seen (A B Sel St U D L R) per browser:", JSON.stringify(pads));
  if (!pads.every((x) => JSON.stringify(x) === JSON.stringify(pads[0]))) { log("PAD MISMATCH"); process.exitCode = 1; }
  await p3.keyboard.up("ArrowLeft"); await p4.keyboard.up("x"); await p1.keyboard.up("ArrowDown");

  // Pick Dulldozer from the shelf and start it (P1 drives the menu).
  for (let i = 0; i < 10; i++) { await p1.keyboard.down("ArrowUp"); await sleep(120); await p1.keyboard.up("ArrowUp"); await sleep(120); }
  await sleep(500);
  for (const p of pages) await p.evaluate(() => {}); // flush
  await sleep(4000);
  compareHashes(await Promise.all(pages.map(hashesOf)), "after menu inputs:");

  // Player 4 drops out mid-game; the others carry on.
  await p4.click("#net-leave");
  await sleep(4000);
  const after = await Promise.all([p1, p2, p3].map(st));
  log("after P4 left:", JSON.stringify(after.map((s) => ({ seat: s.seat, f: s.f, running: s.running, desync: s.desync }))));
  log("P4 after leaving:", JSON.stringify(await st(p4)));
  compareHashes(await Promise.all([p1, p2, p3].map(hashesOf)), "3 left playing:");

  // Someone new takes the free seat; the host restarts to let them in.
  await p5.fill("#net-code", code); await p5.click("#net-joinbtn");
  await p1.waitForFunction(() => window.cartology.net.roster.length === 4);
  await sleep(1500);
  log("host button:", await p1.textContent("#net-go"), "| newcomer:", (await st(p5)).state);
  await p1.click("#net-go");
  const four = [p1, p2, p3, p5];
  await Promise.all(four.map((p) => p.waitForFunction(() => window.cartology.net.running && window.cartology.net.f > 400, null, { timeout: 20000 })));
  await sleep(3000);
  compareHashes(await Promise.all(four.map(hashesOf)), "after restart with newcomer:");
  log("speeds/frames:", JSON.stringify(await Promise.all(four.map(st)).then((a) => a.map((s) => [s.seat, s.f, s.e]))));
  await p1.screenshot({ path: path.join(OUT, "playing.png"), clip: { x: 0, y: 0, width: 900, height: 1100 } });

  // Start Dulldozer (7 down from Pieman) and check it sees the Four Score and pads 3 + 4.
  const tap = async (p, k) => { await p.keyboard.down(k); await sleep(200); await p.keyboard.up(k); await sleep(250); };
  await sleep(1000);
  await tap(p1, "z"); await sleep(1500); // skip the intro (B is harmless on the shelf)
  for (let i = 0; i < 7; i++) await tap(p1, "ArrowDown");
  await sleep(500);
  await p1.screenshot({ path: path.join(OUT, "menu-dulldozer.png"), clip: { x: 0, y: 0, width: 900, height: 760 } });
  await tap(p1, "Enter");
  await sleep(4000);
  await p3.keyboard.down("ArrowRight"); await p5.keyboard.down("x");
  await sleep(600);
  const zp = await Promise.all(four.map((p) => p.evaluate(() => { const m = window.cartology.nes.cpu.mem; return { pads: [...m.slice(8, 12)].map((x) => x.toString(16)), four_score: m[0x14] }; })));
  log("Dulldozer RAM per browser (pad 1-4, four_score):", JSON.stringify(zp));
  await p3.keyboard.up("ArrowRight"); await p5.keyboard.up("x");
  await p1.screenshot({ path: path.join(OUT, "dulldozer.png"), clip: { x: 0, y: 0, width: 900, height: 760 } });

  // Reset from player 3 goes to every console.
  await p3.click("#reset");
  await sleep(2000);
  compareHashes(await Promise.all(four.map(hashesOf)), "after P3 pressed Reset:");

  // Host leaves: the room closes for everyone.
  await p1.click("#net-leave");
  await sleep(1500);
  log("guests after host left:", JSON.stringify(await Promise.all([p2, p3, p5].map(st)).then((a) => a.map((s) => ({ seat: s.seat, running: s.running, msg: s.msg })))));
  await browser.close();
})().catch((e) => { console.error(e); process.exit(1); });
