// Cartology online relay for Node 18+ (no packages to install).
//
//   node relay.js                       listens on port 8787
//   PORT=9000 node relay.js             another port
//   ALLOWED_ORIGINS=https://html-classic.itch.zone,http://localhost:8000 node relay.js
//                                       only pages from these sites may connect
//                                       (an entry starting with "." matches any
//                                       subdomain, e.g. ".itch.zone")
//
// Browsers connect with  ws(s)://<host>/new?rom=<build>&name=<name>  to make a
// room, or  ws(s)://<host>/join/ABCD?rom=<build>&name=<name>  to join one.
// GET / answers "Cartology relay OK" (handy as a health check).
// Behind a host that gives you https (Render, Fly, a Cloudflare tunnel...),
// the page uses wss://; on your own network plain ws:// works.

import http from "node:http";
import crypto from "node:crypto";
import { Room, newRoomCode, cleanCode, MAX_MESSAGE } from "../room.js";

const PORT = Number(process.env.PORT) || 8787;
// Testing only: hold every message this many ms (fakes a far-away server).
const LAG_MS = Number(process.env.LAG_MS) || 0;
const ALLOWED = (process.env.ALLOWED_ORIGINS || "").split(",").map((s) => s.trim()).filter(Boolean);
const rooms = new Map(); // code -> Room

function originOk(origin) {
  if (!ALLOWED.length) return true;
  if (!origin) return false;
  let host;
  try { host = new URL(origin).hostname; } catch { return false; }
  return ALLOWED.some((a) => (a.startsWith(".") ? host.endsWith(a) || host === a.slice(1) : origin === a));
}

const server = http.createServer((req, res) => {
  res.writeHead(200, { "content-type": "text/plain", "access-control-allow-origin": "*" });
  res.end("Cartology relay OK. Rooms open: " + rooms.size + "\n");
});

server.on("upgrade", (req, socket) => {
  const url = new URL(req.url, "http://x");
  const key = req.headers["sec-websocket-key"];
  if (!key || (req.headers.upgrade || "").toLowerCase() !== "websocket" || !originOk(req.headers.origin)) {
    socket.end("HTTP/1.1 403 Forbidden\r\n\r\n");
    return;
  }
  const accept = crypto.createHash("sha1").update(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").digest("base64");
  socket.write("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: " + accept + "\r\n\r\n");
  socket.setNoDelay(true);
  const conn = wrap(socket);

  const rom = url.searchParams.get("rom");
  const name = url.searchParams.get("name");
  let room, seat = -1;
  if (url.pathname === "/new") {
    let code;
    do code = newRoomCode(); while (rooms.has(code));
    room = new Room(code);
    rooms.set(code, room);
    seat = room.join(conn, { create: true, rom, name });
  } else {
    const m = url.pathname.match(/^\/join\/([A-Za-z]+)$/);
    const code = m && cleanCode(m[1]);
    room = code && rooms.get(code);
    if (!room) {
      conn.send(JSON.stringify({ t: "err", m: "There's no room with that code. Check the letters, or ask the host for a new one." }));
      conn.close(4000, "no room");
      return;
    }
    seat = room.join(conn, { create: false, rom, name });
  }
  if (seat < 0) { if (room.empty) rooms.delete(room.code); return; }
  conn.onmessage = LAG_MS ? (text) => setTimeout(() => room.message(seat, text), LAG_MS) : (text) => room.message(seat, text);
  conn.onclose = () => setTimeout(() => {
    room.leave(seat);
    if (room.empty || room.closed) rooms.delete(room.code);
  }, LAG_MS);
});

// ---- a small WebSocket server connection (RFC 6455, text frames only) ----
function wrap(socket) {
  let buf = Buffer.alloc(0);
  let parts = [];
  let closed = false;
  const conn = {
    onmessage: null,
    onclose: null,
    send(text) {
      if (closed) return;
      const data = Buffer.from(text, "utf8");
      socket.write(Buffer.concat([header(0x1, data.length), data]));
    },
    close(code = 1000, reason = "") {
      if (closed) return;
      const r = Buffer.from(reason, "utf8").subarray(0, 120);
      const body = Buffer.concat([Buffer.from([code >> 8, code & 255]), r]);
      try { socket.write(Buffer.concat([header(0x8, body.length), body])); } catch { /* gone */ }
      finish();
      setTimeout(() => socket.destroy(), 500);
    },
  };
  function finish() {
    if (closed) return;
    closed = true;
    if (conn.onclose) conn.onclose();
  }
  socket.on("data", (chunk) => {
    buf = Buffer.concat([buf, chunk]);
    for (;;) {
      if (buf.length < 2) return;
      const fin = buf[0] & 0x80, op = buf[0] & 0x0f, masked = buf[1] & 0x80;
      let len = buf[1] & 0x7f, at = 2;
      if (len === 126) { if (buf.length < 4) return; len = buf.readUInt16BE(2); at = 4; }
      else if (len === 127) { if (buf.length < 10) return; len = Number(buf.readBigUInt64BE(2)); at = 10; }
      if (len > MAX_MESSAGE * 2) { socket.destroy(); finish(); return; }
      if (!masked) { socket.destroy(); finish(); return; } // browsers always mask
      if (buf.length < at + 4 + len) return;
      const mask = buf.subarray(at, at + 4);
      const data = Buffer.from(buf.subarray(at + 4, at + 4 + len));
      for (let i = 0; i < data.length; i++) data[i] ^= mask[i & 3];
      buf = buf.subarray(at + 4 + len);
      if (op === 0x8) { conn.close(1000, ""); return; }
      if (op === 0x9) { socket.write(Buffer.concat([header(0xa, data.length), data])); continue; }
      if (op === 0xa) continue;
      if (op === 0x1 || op === 0x0 || op === 0x2) {
        parts.push(data);
        if (!fin) continue;
        const text = Buffer.concat(parts).toString("utf8");
        const binary = op === 0x2;
        parts = [];
        if (!binary && conn.onmessage) conn.onmessage(text);
      }
    }
  });
  socket.on("close", finish);
  socket.on("error", () => { socket.destroy(); finish(); });
  return conn;
}

function header(op, len) {
  if (len < 126) return Buffer.from([0x80 | op, len]);
  if (len < 65536) { const h = Buffer.alloc(4); h[0] = 0x80 | op; h[1] = 126; h.writeUInt16BE(len, 2); return h; }
  const h = Buffer.alloc(10); h[0] = 0x80 | op; h[1] = 127; h.writeBigUInt64BE(BigInt(len), 2); return h;
}

server.listen(PORT, () => console.log("Cartology relay listening on port " + PORT));
