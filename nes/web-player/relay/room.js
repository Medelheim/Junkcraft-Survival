// Cartology online relay: one room = up to 4 browsers playing the same cart.
//
// The relay never runs the game and never sees the ROM. It only:
//   * hands out seats (player 1-4) in a room with a short code,
//   * passes each browser's messages (controller bytes, start, checksums) to
//     the others in the room, in one fixed order for everybody,
//   * when a player drops out, tells the others the last input frame it
//     passed on for them, so every browser idles that controller from the
//     same frame and the games stay identical.
// The host (player 1, who made the room) owns it: when the host leaves, the
// room closes.
//
// This file is shared by the Node relay (node/relay.js) and the Cloudflare
// Worker (cloudflare/src/worker.js). A "conn" is anything with send(text)
// and close(code, reason).

export const SEATS = 4;
export const MAX_MESSAGE = 32 * 1024; // the start message carries 8 KB of save RAM
// Consonants without look-alikes, so codes are easy to read out and never spell words.
export const CODE_LETTERS = "BCDFGHJKLMNPQRSTVWXZ";
export const CODE_LENGTH = 4;

export function newRoomCode() {
  let c = "";
  for (let i = 0; i < CODE_LENGTH; i++) c += CODE_LETTERS[Math.floor(Math.random() * CODE_LETTERS.length)];
  return c;
}

export function cleanCode(text) {
  const c = String(text || "").toUpperCase().replace(/[^A-Z]/g, "");
  if (c.length !== CODE_LENGTH) return null;
  for (const ch of c) if (!CODE_LETTERS.includes(ch)) return null;
  return c;
}

function cleanName(text, seat) {
  const n = String(text || "").replace(/[^\p{L}\p{N} _.\-!?']/gu, "").trim().slice(0, 12);
  return n || "Player " + (seat + 1);
}

export class Room {
  constructor(code) {
    this.code = code;
    this.rom = null;         // build hash set by the host; everybody must match
    this.seats = new Array(SEATS).fill(null); // { conn, name, rtt, e, f }
    this.closed = false;
  }

  get empty() { return this.seats.every((s) => !s); }

  // A browser arrives. `create` is true for the host making the room.
  join(conn, { create, rom, name }) {
    const fail = (m) => { conn.send(JSON.stringify({ t: "err", m })); conn.close(4000, "refused"); return -1; };
    if (this.closed) return fail("That room has closed.");
    if (create) {
      if (!this.empty) return fail("busy"); // code clash: the client asks for a new one
      this.rom = String(rom || "").slice(0, 32);
    } else {
      if (this.empty) return fail("There's no room with that code. Check the letters, or ask the host for a new one.");
      if (String(rom || "") !== this.rom) return fail("You and the host are on different Cartology builds. Both of you need the same version of the page.");
    }
    const seat = this.seats.indexOf(null);
    if (seat < 0) return fail("That room is full (4 players).");
    this.seats[seat] = { conn, name: cleanName(name, seat), rtt: 0, e: -1, f: -1 };
    conn.send(JSON.stringify({ t: "welcome", room: this.code, s: seat }));
    this.roster();
    return seat;
  }

  // A text message from the browser in `seat`.
  message(seat, text) {
    const me = this.seats[seat];
    if (!me || this.closed) return;
    if (typeof text !== "string" || text.length > MAX_MESSAGE) return;
    let o;
    try { o = JSON.parse(text); } catch { return; }
    if (!o || typeof o !== "object") return;
    switch (o.t) {
      case "p": // ping to the relay itself
        me.conn.send(JSON.stringify({ t: "q", ts: o.ts }));
        return;
      case "rtt": // the browser's round trip to the relay; others use it to pick the input delay
        me.rtt = Math.max(0, Math.min(5000, Number(o.ms) || 0));
        this.roster();
        return;
      case "name":
        me.name = cleanName(o.name, seat);
        this.roster();
        return;
      case "i": { // controller bytes: { e: epoch, f: first frame, v: [values] }
        const n = Array.isArray(o.v) ? o.v.length : 0;
        if (Number.isInteger(o.e) && Number.isInteger(o.f) && n > 0) {
          if (o.e !== me.e) { me.e = o.e; me.f = -1; }
          me.f = Math.max(me.f, o.f + n - 1);
        }
        break;
      }
      case "start":
      case "kick":
        if (seat !== 0) return; // only the host starts games
        break;
      case "bye":
        this.leave(seat);
        return;
    }
    o.s = seat;
    const out = JSON.stringify(o);
    for (let i = 0; i < SEATS; i++) {
      const other = this.seats[i];
      if (other && i !== seat && (o.to === undefined || o.to === i)) other.conn.send(out);
    }
  }

  // A browser left or its connection dropped.
  leave(seat) {
    const me = this.seats[seat];
    if (!me) return;
    this.seats[seat] = null;
    try { me.conn.close(1000, "bye"); } catch { /* already closed */ }
    if (seat === 0) {
      // The host's save is the one that counts, so the room ends with the host.
      this.closed = true;
      for (let i = 1; i < SEATS; i++) {
        const other = this.seats[i];
        if (!other) continue;
        this.seats[i] = null;
        try { other.conn.send(JSON.stringify({ t: "closed" })); other.conn.close(1000, "host left"); } catch { /* gone */ }
      }
      return;
    }
    const msg = JSON.stringify({ t: "left", s: seat, e: me.e, f: me.f });
    for (const other of this.seats) if (other) other.conn.send(msg);
    this.roster();
  }

  roster() {
    const list = [];
    this.seats.forEach((s, i) => { if (s) list.push({ s: i, name: s.name, rtt: Math.round(s.rtt) }); });
    const msg = JSON.stringify({ t: "roster", room: this.code, list });
    for (const s of this.seats) if (s) s.conn.send(msg);
  }
}
