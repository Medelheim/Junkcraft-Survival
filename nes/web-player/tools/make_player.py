#!/usr/bin/env python3
"""Make a ready-to-host web player folder (and itch.io zip) for one NES game.

    python3 tools/make_player.py path/to/game.nes --title "Duck Mage" --out dist/duckmage
        [--id duckmage] [--tagline "..."] [--players "1-2"] [--about "line" --about "line"]
        [--accent "#c62a1e"] [--online yes|no] [--p2keys yes|no] [--relay wss://...] [--zip]

Or describe several games in a JSON list (same keys as game.json plus "src")
and build them all:

    python3 tools/make_player.py --batch games.json --out dist --zip

The player files are copied from this kit's folder (the one above tools/).
The ROM is copied in as game.nes, game.json is written next to it, and the
page title / link-preview tags in index.html are filled in.
"""
import argparse, html, json, os, re, shutil, sys, zipfile

KIT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLAYER_FILES = ["index.html", "player.js", "netplay.js", "netplay2p.js", "mmc1-surom.js", "jsnes.min.js", "jsnes-LICENSE.txt"]
JSNES_MAPPERS = {0, 1, 2, 3, 4, 5, 7, 9, 11, 34, 38, 66, 71, 79, 94, 118, 119, 140, 180, 240, 241}


def rom_info(path):
    b = open(path, "rb").read()
    if b[:4] != b"NES\x1a":
        sys.exit(f"{path}: not an iNES file")
    mapper = (b[6] >> 4) | (b[7] & 0xF0)
    return dict(prg_kb=b[4] * 16, chr_kb=b[5] * 8, mapper=mapper, battery=bool(b[6] & 2), size=len(b))


def slug(text):
    return re.sub(r"[^a-z0-9_-]+", "-", text.lower()).strip("-") or "game"


def build(game, out, make_zip=False, relay=""):
    src = game.pop("src")
    info = rom_info(src)
    if info["mapper"] not in JSNES_MAPPERS:
        print(f"  warning: mapper {info['mapper']} is not one jsnes supports; the page will not run it")
    game.setdefault("id", slug(game.get("title", os.path.splitext(os.path.basename(src))[0])))
    game["rom"] = "game.nes"
    os.makedirs(out, exist_ok=True)
    for f in PLAYER_FILES:
        shutil.copy2(os.path.join(KIT, f), os.path.join(out, f))
    shutil.copy2(src, os.path.join(out, "game.nes"))
    with open(os.path.join(out, "game.json"), "w") as fh:
        json.dump(game, fh, indent=2, ensure_ascii=False)
        fh.write("\n")

    # Static tags for the browser tab and link previews (game.json fills the rest at run time).
    page = open(os.path.join(out, "index.html"), encoding="utf-8").read()
    title = html.escape(game.get("title", "NES game"))
    desc = html.escape(game.get("tagline") or "A homebrew NES game. Play it in your browser.")
    page = page.replace("<title>NES game</title>", f"<title>{title}</title>", 1)
    page = page.replace('<meta property="og:title" content="NES game">', f'<meta property="og:title" content="{title}">', 1)
    page = re.sub(r'(<meta (?:name="description"|property="og:description") content=")[^"]*(">)',
                  lambda m: m.group(1) + desc + m.group(2), page)
    if relay:
        page = page.replace('<meta name="nes-relay" content="">', f'<meta name="nes-relay" content="{html.escape(relay)}">', 1)
    open(os.path.join(out, "index.html"), "w", encoding="utf-8").write(page)

    print(f"{out}: {game.get('title')}  mapper {info['mapper']}, {info['prg_kb']} KB PRG, "
          f"{info['chr_kb']} KB CHR{', battery save' if info['battery'] else ''}")
    if make_zip:
        z = out.rstrip("/") + ".zip"
        with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED) as zf:
            for f in sorted(os.listdir(out)):  # files at the zip's root, the way itch.io wants them
                zf.write(os.path.join(out, f), f)
        print(f"  -> {z}")


def yesno(v):
    return None if v is None else v.lower() in ("y", "yes", "1", "true", "on")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("rom", nargs="?")
    ap.add_argument("--batch")
    ap.add_argument("--out", required=True)
    ap.add_argument("--title"); ap.add_argument("--id"); ap.add_argument("--tagline")
    ap.add_argument("--players"); ap.add_argument("--about", action="append")
    ap.add_argument("--accent"); ap.add_argument("--online"); ap.add_argument("--p2keys")
    ap.add_argument("--relay", default="")
    ap.add_argument("--zip", action="store_true")
    a = ap.parse_args()
    if a.batch:
        base = os.path.dirname(os.path.abspath(a.batch))
        for g in json.load(open(a.batch)):
            g["src"] = os.path.join(base, g["src"])
            build(g, os.path.join(a.out, g.get("id") or slug(g["title"])), a.zip, a.relay)
        return
    if not a.rom:
        ap.error("give a .nes file or --batch")
    g = {"src": a.rom}
    for k in ("title", "id", "tagline", "players", "accent"):
        if getattr(a, k):
            g[k] = getattr(a, k)
    if a.about:
        g["about"] = a.about
    if yesno(a.online) is not None:
        g["online"] = yesno(a.online)
    if yesno(a.p2keys) is not None:
        g["twoPlayerKeys"] = yesno(a.p2keys)
    build(g, a.out, a.zip, a.relay)


if __name__ == "__main__":
    main()
