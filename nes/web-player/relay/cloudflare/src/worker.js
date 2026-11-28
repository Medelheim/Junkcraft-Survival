// Cartology online relay on Cloudflare Workers + Durable Objects.
// Same rules as the Node relay (both use ../../room.js); each room lives in
// its own Durable Object, named by its 4-letter code.
//   wss://<worker>/new?rom=..&name=..        make a room (you are player 1)
//   wss://<worker>/join/ABCD?rom=..&name=..  join a room
import { Room, newRoomCode, cleanCode } from "../../room.js";

function originOk(origin, env) {
  const allowed = String(env.ALLOWED_ORIGINS || "").split(",").map((s) => s.trim()).filter(Boolean);
  if (!allowed.length) return true;
  if (!origin) return false;
  let host;
  try { host = new URL(origin).hostname; } catch { return false; }
  return allowed.some((a) => (a.startsWith(".") ? host.endsWith(a) || host === a.slice(1) : origin === a));
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.headers.get("Upgrade") !== "websocket") {
      return new Response("Cartology relay OK\n", { headers: { "content-type": "text/plain" } });
    }
    if (!originOk(request.headers.get("Origin"), env)) return new Response("Forbidden", { status: 403 });
    let code, create = false;
    if (url.pathname === "/new") { code = newRoomCode(); create = true; }
    else {
      const m = url.pathname.match(/^\/join\/([A-Za-z]+)$/);
      code = m && cleanCode(m[1]);
      if (!code) code = "ZZZZZ"; // never a real room: the object answers "no room"
    }
    const fwd = new URL(request.url);
    fwd.searchParams.set("code", code);
    fwd.searchParams.set("create", create ? "1" : "0");
    const stub = env.ROOMS.get(env.ROOMS.idFromName(code));
    return stub.fetch(new Request(fwd, request));
  },
};

// One room. Sockets are accepted without hibernation: a room only lives while
// people are in it, and the game sends input every frame anyway.
export class RoomObject {
  constructor(state) {
    this.state = state;
    this.room = null;
  }

  async fetch(request) {
    const url = new URL(request.url);
    const code = url.searchParams.get("code");
    const create = url.searchParams.get("create") === "1";
    if (!this.room || this.room.closed || this.room.empty) this.room = new Room(code);
    const room = this.room;

    const pair = new WebSocketPair();
    const ws = pair[1];
    ws.accept();
    const conn = {
      send(text) { try { ws.send(text); } catch { /* closed */ } },
      close(c, r) { try { ws.close(c, r); } catch { /* closed */ } },
    };
    const seat = room.join(conn, { create, rom: url.searchParams.get("rom"), name: url.searchParams.get("name") });
    if (seat >= 0) {
      ws.addEventListener("message", (e) => room.message(seat, typeof e.data === "string" ? e.data : ""));
      const gone = () => room.leave(seat);
      ws.addEventListener("close", gone);
      ws.addEventListener("error", gone);
    }
    return new Response(null, { status: 101, webSocket: pair[0] });
  }
}
