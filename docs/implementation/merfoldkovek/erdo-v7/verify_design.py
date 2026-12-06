"""V7 art, export and fixture verification. Run with Python 3 and Pillow."""
import hashlib
import json
from collections import deque
from pathlib import Path
from xml.etree import ElementTree

from PIL import Image, ImageChops

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
FOREST = REPO / "assets/artwork/milestones/forest"
DESIGN = json.loads((HERE / "allomasok.json").read_text())
REWARDS = json.loads((HERE / "jutalmak.json").read_text())["rewards"]
CASES = json.loads((HERE / "probak.json").read_text())
DIRS = [(0, -1), (1, 0), (0, 1), (-1, 0)]
MASKS = [3, 5, 6, 9, 10, 12, 7, 11, 13, 14]


def vector(path, width, height):
    root = ElementTree.parse(path).getroot()
    assert root.get("viewBox").split() == ["0", "0", str(width), str(height)], path
    assert all(n.tag.split("}")[-1] != "image" for n in root.iter()), path
    assert "data:image" not in path.read_text(), path
    ids = [n.get("id") for n in root.iter() if n.get("id")]
    assert len(set(ids)) == len(ids), path
    return root


def art():
    base = json.loads((FOREST / "catalog.json").read_text())
    sprites = {**base["sprites"], **DESIGN["sprites"]}
    for p in DESIGN["sprites"].values():
        vector(FOREST / p["file"], *p["viewBox"][2:])
    names = {s["id"] for s in DESIGN["stations"]}
    assert names == {f"{key}_{i}x{i}" for key in ["leghajokikoto", "viharkertesz"] for i in [1, 2, 3]}
    ports = 0
    for st in DESIGN["stations"]:
        name, size = st["id"], st["size"]
        side = size * 128
        ground = FOREST / st["ground"]
        vector(ground, side, side)
        master = REPO / "art-source/milestones" / name.rsplit("_", 1)[0] / (name + ".svg")
        vector(master, side, side)
        assert "actor" not in st and "panda" not in master.read_text().lower()
        assert all(obj["sprite"] in sprites for obj in st["props"] + st["shoreSlots"])
        if name.startswith("leghajo"):
            vessel = ["leghajo_postahajo", "leghajo_teherhajo", "leghajo_utasszallito"][size - 1]
            assert any(o["sprite"] == vessel for o in st["props"])
        with Image.open(FOREST / st["preview"]) as im:
            assert im.mode == "RGBA" and im.size == (side * 3, side * 3)
            assert all(im.getpixel((x, y))[3] == 0 for x in [0, im.width - 1] for y in [0, im.height - 1])
            expected = {"N": ([0, 0], [64, 0]), "E": ([size-1, 0], [side, 64]),
                        "S": ([size-1, size-1], [side-64, side]), "W": ([0, size-1], [0, side-64])}
            assert {g["side"] for g in st["gates"]} == set(expected)
            for gate in st["gates"]:
                direction = gate["side"]
                assert (gate["cell"], gate["point"]) == expected[direction]
                for offset in [-7, 0, 7]:
                    x, y = gate["point"]
                    x += offset * (direction in "NS")
                    y += offset * (direction in "EW")
                    rgb = im.getpixel(tuple(max(1, min(3 * side - 2, 3 * v)) for v in [x, y]))
                    assert max(abs(a - b) for a, b in zip(rgb, [243, 223, 178, 255])) <= 6, (name, direction, offset)
                ports += 1
    fen = next(s for s in base["stations"] if s["id"] == CASES["joint"]["station"])
    group = vector(FOREST / fen["ground"], 384, 384).find(".//*[@id='walkable-paths']")
    assert group is not None
    assert [int(n.get("stroke-width")) for n in group] == [24, 21, 18]
    assert len({n.get("d") for n in group}) == 1 and group[0].get("d").count("M") == 4
    with Image.open(FOREST / fen["preview"]) as im:
        for x, y in CASES["joint"]["insideTrail"]:
            assert im.getpixel((x*3, y*3))[:3] == tuple(CASES["joint"]["color"])
    return ports


def photos():
    hashes = set()
    for rec in REWARDS:
        for path, digest in [("source", "sourceSHA256"), ("fullArt", "fullSHA256"), ("card", "cardSHA256")]:
            if path in rec:
                actual = hashlib.sha256((REPO / rec[path]).read_bytes()).hexdigest()
                assert actual == rec[digest], rec[path]
        with Image.open(REPO / rec["fullArt"]) as im, Image.open(REPO / rec["card"]) as card:
            assert im.mode == "RGB" and im.size == (1080, 2412) and card.mode == "RGB" and card.size == (512, 512)
            for box in [(0, 0, 1080, 1), (0, 2411, 1080, 2412), (0, 0, 1, 2412), (1079, 0, 1080, 2412)]:
                assert any(hi - lo > 15 for lo, hi in im.crop(box).getextrema()), rec["key"]
            x, y, w, h = rec["crop"]
            small = im.crop((x, y, x+w, y+h)).resize((16,16), Image.Resampling.LANCZOS)
            other = card.resize((16,16), Image.Resampling.LANCZOS)
            assert max(hi for _, hi in ImageChops.difference(small,other).getextrema()) <= 5, rec["key"]
        assert rec["fullSHA256"] not in hashes
        hashes.add(rec["fullSHA256"])
    assert len(hashes) == 7
    for key in ["leghajokikoto", "viharkertesz"]:
        assert [r["key"] for r in REWARDS if r["stationKey"] == key] == CASES["cards"][key]


def fixture():
    # An independent bounded geometric check of the design coordinates. The Dart
    # probe beside this file exercises the actual product implementation.
    root, castle = tuple(CASES["root"]["at"]), tuple(CASES["station"]["at"])
    size = CASES["station"]["size"]
    cells = {(castle[0]+x, castle[1]+y) for x in range(size) for y in range(size)}
    grid = {p: 0 for p in cells}
    for x, y, mask in [(0,0,1),(size-1,0,2),(size-1,size-1,4),(0,size-1,8)]:
        grid[castle[0]+x, castle[1]+y] |= mask
    grid[root] = 2
    grid.update({tuple(t["at"]): t["mask"] for t in CASES["roads"]})

    def neighbors(p):
        for s, (dx,dy) in enumerate(DIRS):
            yield s, (p[0]+dx, p[1]+dy)

    def visit(g):
        seen, todo = {root}, [root]
        for p in todo:
            for s, q in neighbors(p):
                if q in seen or q not in g:
                    continue
                if (p in cells and q in cells) or (g[p] & (1<<s) and g[q] & (1<<((s+2)%4))):
                    seen.add(q)
                    todo.append(q)
        return seen

    def options(g):
        active = visit(g)
        candidates = {q for p in active for s,q in neighbors(p)
                      if g[p] & (1<<s) and q not in g and all(0<=v<CASES["board"] for v in q)}
        result = {}
        for q in candidates:
            rotations = [v for v in MASKS if all(p not in g or bool(v&(1<<s)) == bool(g[p]&(1<<((s+2)%4)))
                                                 for s,p in neighbors(q))]
            if rotations:
                result[q] = rotations
        return result

    start = tuple(CASES["onlyFreeFrontier"])
    opts = options(grid)
    assert set(opts) == {start} and sorted(opts[start]) == CASES["allowedMasks"]
    states = deque([(grid,0)])
    best = None
    while states:
        g, depth = states.popleft()
        if visit(g) & cells:
            best = depth
            break
        if depth < CASES["shortestConnection"]:
            for q, masks in options(g).items():
                states.extend(({**g,q:m},depth+1) for m in masks)
    assert best == CASES["shortestConnection"]
    for i, t in enumerate(CASES["oneConnection"],1):
        p, m = tuple(t["at"]), t["mask"]
        assert m in options(grid)[p]
        grid[p]=m
        assert bool(visit(grid) & cells) == (i == best)
    return best


if __name__ == "__main__":
    print(f"OK: 6 térkép, {art()} kapu, egybefüggő Fényszövő-X.")
    photos()
    print("OK: 7 telefonkép és 7 kártya, szegélyek, kivágások és SHA-256.")
    print(f"OK: egyetlen nyitott mező, két kanyar és egy T, a legrövidebb bekötés {fixture()} lapka.")
