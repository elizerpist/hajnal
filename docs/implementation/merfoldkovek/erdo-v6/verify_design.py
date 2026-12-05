"""Verify the committed forest V6 art and reward exports with Python and Pillow."""
import hashlib
import json
from pathlib import Path
from xml.etree import ElementTree

from PIL import Image, ImageChops, ImageStat

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
FOREST = REPO / "assets/artwork/milestones/forest"
DESIGN = json.loads((HERE / "allomasok.json").read_text())
BUNDLE = json.loads((HERE / "jutalmak.json").read_text())
CATALOG = json.loads((FOREST / "catalog.json").read_text())
STATION_KEYS = ("lookout", "garden_cinema", "holdsteg", "fenyszovo", "vampirkastely")
VAMPIRE_KEYS = ("vampir_tukor", "vampir_hajnal", "vampir_bastya")
LANCZOS = Image.Resampling.LANCZOS


def vector(path, view_box):
    root = ElementTree.parse(path).getroot()
    assert [float(value) for value in root.get("viewBox").split()] == view_box, path
    assert all(node.tag.split("}")[-1] != "image" for node in root.iter()), path
    assert not any("data:image" in str(node.attrib) for node in root.iter()), path
    ids = [node.get("id") for node in root.iter() if node.get("id")]
    assert len(set(ids)) == len(ids), path
    return ids


def verify_station(station, sprites):
    name, size = station["id"], station["size"]
    side = 128 * size
    root = name.startswith("lookout_")
    ground = FOREST / station["ground"]
    ids = vector(ground, [0, 0, side, side])
    assert bool(station.get("actor")) == root, name
    if root:
        assert (REPO / station["actor"]["asset"]).name == "panda.svg"
        assert (REPO / station["actor"]["asset"]).is_file()
    assert "panda" not in ground.read_text().lower(), name
    for part in station["props"] + station["shoreSlots"]:
        assert part["sprite"] in sprites and part["scale"] > 0, (name, part)
    if name.startswith("fenyszovo_"):
        assert ids.index("snow-in-sheltered-ground") < ids.index("walkable-paths")
    last = size - 1
    midpoints = {
        "N": ((64, 0), (0, 0), (1, 0)),
        "E": ((side, 64), (last, 0), (0, 1)),
        "S": ((side - 64, side), (last, last), (1, 0)),
        "W": ((0, side - 64), (0, last), (0, 1)),
    }
    gates = {gate["side"]: gate for gate in station["gates"]}
    assert len(gates) == len(station["gates"]) and set(gates) == ({"E"} if root else set("NESW")), name
    with Image.open(FOREST / station["preview"]) as image:
        assert image.mode == "RGBA" and image.size == (3 * side, 3 * side), name
        edge = image.width - 1
        assert all(image.getpixel((x, y))[3] == 0 for x in (0, edge) for y in (0, edge)), name
        for direction, (point, cell, tangent) in midpoints.items():
            gate = gates.get(direction)
            if gate:
                assert gate["point"] == list(point) and gate["cell"] == list(cell), (name, direction)
                expected_surface = "timber" if name.startswith("holdsteg_") and direction == "E" else "earth"
                assert gate["surface"] == expected_surface
            for offset in (-7, 0, 7):
                xy = tuple(max(1, min(edge - 1, 3 * (q + offset * t))) for q, t in zip(point, tangent))
                actual = image.getpixel(xy)
                if gate is None:
                    assert actual[3] == 0, (name, direction, xy)
                else:
                    rgb = (185, 148, 102) if gate["surface"] == "timber" else (243, 223, 178)
                    assert actual[3] >= 250 and max(abs(a - b) for a, b in zip(actual, rgb)) <= 6, (name, direction, xy, actual)
        if name.startswith("fenyszovo_"):
            small = image.resize((150, 150), LANCZOS)
            colors = list(small.convert("RGBA").getcolors(150 * 150))
            opaque = sum(count for count, (_, _, _, alpha) in colors if alpha >= 250)
            snow = sum(count for count, (r, g, b, a) in colors if a >= 250 and b >= r and g > 204 and r > 195)
            assert snow / opaque > 0.01, (name, snow, opaque)
    return len(gates)


def check_stations():
    drawings = {s["id"]: s for s in DESIGN["stations"]}
    assert set(drawings) == {key + "_3x3" for key in STATION_KEYS} | {"vampirkastely_1x1", "vampirkastely_2x2"}
    assert DESIGN["unitsPerCell"] == CATALOG["unitsPerCell"] == 128
    assert DESIGN["slotPortWidth"] == CATALOG["slotPortWidth"] == 24
    assert len(DESIGN["sprites"]) == 8
    for item in DESIGN["sprites"].values():
        vector(FOREST / item["file"], item["viewBox"])
    sprites = set(CATALOG["sprites"]) | set(DESIGN["sprites"])
    small_stations = {s["id"]: s for s in CATALOG["stations"]}
    replacements = DESIGN["snowReplacements"]
    assert {s["id"] for s in replacements} == {"fenyszovo_1x1", "fenyszovo_2x2"}
    for item in replacements:
        previous = small_stations[item["id"]]
        assert all(previous[k] == item[k] for k in ("ground", "preview"))
        drawings[item["id"]] = previous
    assert sum(verify_station(station, sprites) for station in drawings.values()) == 33
    cinema = drawings["garden_cinema_3x3"]
    surface = cinema["screenSurface"]
    sprite = DESIGN["sprites"][surface["sprite"]]
    mounting = next(p for p in cinema["props"] if p["sprite"] == surface["sprite"])
    assert [mounting["x"], mounting["y"]] == surface["worldPin"] and mounting["scale"] == surface["scale"]
    assert (REPO / surface["contentAsset"]).is_file()
    quad = surface["quadLocal"]
    assert len(quad) == 4 and len(set(map(tuple, quad))) == 4
    for index, (x, y) in enumerate(quad):
        assert 0 < x < sprite["viewBox"][2] and 0 < y < sprite["viewBox"][3]
        bx, by = quad[(index + 1) % 4]
        cx, cy = quad[(index + 2) % 4]
        assert (bx - x) * (cy - by) - (by - y) * (cx - bx) > 0


def check_examples():
    cases = json.loads((HERE / "probak.json").read_text())
    board = cases["worldSize"]
    sizes = cases["stationSizes"]
    assert board == 14 and sizes == [1, 2, 3]
    root_counts = [
        sum(1 for y in range(board - size + 1) for x in range(board - size + 1) if x + size < board)
        for size in sizes
    ]
    assert root_counts == cases["rootAnchorCountsOnEmptyWorld"]
    route = cases["forestRoute"]
    roads = [tuple(item["cell"]) for item in route["placeInOrder"]]
    rx, ry = route["root"]["anchor"]
    assert [item["mask"] for item in route["placeInOrder"]] == [10, 10, 10]
    assert roads == [(rx + distance, ry) for distance in (1, 2, 3)]
    assert tuple(route["cutAndRestore"]) == roads[1]
    for (x, y), size in zip(route["anchorsBySize"], sizes, strict=True):
        assert 0 <= x and 0 <= y and x + size <= board and y + size <= board
        west_neighbour = x - 1, y + size - 1
        assert west_neighbour == roads[-1]
        assert all(not (x <= c < x + size and y <= r < y + size) for c, r in roads)
        # Every route must cross all three columns separating the two islands.
        assert x - (rx + 1) == len(roads) == 3
    assert route["earnedBefore"] == [] and tuple(route["earnedAfter"]) == VAMPIRE_KEYS
    assert route["shownAfterOpeningOnlyArchiveItem2"] == [VAMPIRE_KEYS[1]]
    zoom = cases["zoom"]
    assert zoom["levels"] == [1, 1.5, 2] and zoom["calibrationSideDp"] == 380
    assert zoom["baselineWorldWidthInCalibration"] == 7
    for name in ("zoom-terv.webp", "vezerlok-es-galeria.webp"):
        with Image.open(HERE / name) as sheet:
            assert sheet.size == (1320, 1070), name


def check_rewards():
    assert DESIGN["stationKey"] == BUNDLE["stationKey"] == "vampirkastely"
    assert (HERE / DESIGN["rewardBundle"]).resolve() == (HERE / "jutalmak.json").resolve()
    assert BUNDLE["grant"] == "all_on_first_connection" and BUNDLE["coverKey"] == VAMPIRE_KEYS[0]
    assert tuple(item["key"] for item in BUNDLE["rewards"]) == VAMPIRE_KEYS
    for item in BUNDLE["rewards"]:
        for name, digest in (("source", "sourceSHA256"), ("fullArt", "fullSHA256"), ("card", "cardSHA256")):
            path = REPO / item[name]
            assert hashlib.sha256(path.read_bytes()).hexdigest() == item[digest], path
        with Image.open(REPO / item["source"]) as original:
            assert list(original.size) == item["sourceSize"] == [841, 1870]
        with Image.open(REPO / item["fullArt"]) as photo, Image.open(REPO / item["card"]) as card:
            assert list(photo.size) == item["size"] == [1080, 2412] and photo.mode == "RGB"
            assert card.size == (512, 512) and card.mode == "RGB"
            w, h = photo.size
            for edge in ((0, 0, w, 1), (0, h - 1, w, h), (0, 0, 1, h), (w - 1, 0, w, h)):
                assert max(ImageStat.Stat(photo.crop(edge)).stddev) > 3, (item["key"], edge)
            x, y, width, height = item["crop"]
            assert 0 <= x < x + width <= w and 0 <= y < y + height <= h and width == height
            expected = photo.crop((x, y, x + width, y + height)).resize((64, 64), LANCZOS)
            actual = card.resize((64, 64), LANCZOS)
            delta = ImageStat.Stat(ImageChops.difference(expected, actual)).mean
            assert max(delta) < 3, (item["key"], delta)


if __name__ == "__main__":
    check_stations()
    check_rewards()
    check_examples()
    print("OK: 9 állomásrajz, 33 képpontmintákkal vizsgált kapu, 8 kellék, 3 havas méret, 1 mozivászon.")
    print("OK: 3 eredeti fotó, 3 teljes képernyős export, 3 négyzetes kártya, 9 ellenőrzőösszeg.")
    print("OK: három méretű tesztpálya, három kameraállás és mindkét UI-tervlap.")
