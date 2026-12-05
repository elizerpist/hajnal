"""Verify the shipped vector/raster art contract. Run with Python 3 and Pillow."""
import json
from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image, ImageChops

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
ROOT = REPO / "assets/artwork/milestones/forest"
CAT = json.loads((ROOT / "catalog.json").read_text())
DIRECTIONS = ("N", "E", "S", "W")
GROUPS = {"straight": 10, "curve": 9, "tee": 14}
SVG = "{http://www.w3.org/2000/svg}"


def svg_dims(path):
    root = ET.parse(path).getroot()
    assert root.tag == SVG + "svg", path
    assert not list(root.iter(SVG + "image")), path
    assert not list(root.iter(SVG + "foreignObject")), path
    assert next(root.iter(SVG + "path"), None) is not None, path
    return tuple(map(int, root.attrib["viewBox"].split()))


def rotate_mask(mask, turns):
    for _ in range(turns):
        mask = ((mask << 1) & 15) | (mask >> 3)
    return mask


def road_pixels(image):
    pixels = image.load()
    s = image.width
    probes = [(s // 2, 1), (s - 2, s // 2), (s // 2, s - 2), (1, s // 2)]
    result = 0
    for bit, (x, y) in enumerate(probes):
        r, g, b, alpha = pixels[x, y]
        if alpha > 247 and max(abs(r - 243), abs(g - 223), abs(b - 178)) <= 6:
            result |= 1 << bit
    return result


def preview_path(entry):
    return ROOT / entry["preview"]


def verify_scene(entry, size, *, original=True):
    assert svg_dims(ROOT / entry["ground"]) == (0, 0, size, size)
    if original:
        assert svg_dims(HERE / "vektoros-mintak" / (entry["id"] + ".svg")) == (0, 0, size, size)
    for pin in entry["props"] + entry["shoreSlots"]:
        assert pin["sprite"] in CAT["sprites"]
        assert pin["scale"] > 0
        assert all(0 <= pin[axis] <= size for axis in ("x", "y"))
    with Image.open(preview_path(entry)) as image:
        assert image.mode == "RGBA" and image.size == (size * 3, size * 3)
        assert image.getchannel("A").getextrema() == (0, 255)


def verify_tiles():
    assert len({e["id"] for e in CAT["tiles"]}) == 9
    for kind, base in GROUPS.items():
        entries = [e for e in CAT["tiles"] if e["type"] == kind]
        assert len(entries) == 3
        for e in entries:
            assert e["zeroMask"] == base
            verify_scene(e, 128)
            with Image.open(preview_path(e)) as img:
                for turn in range(4):
                    rotated = img.rotate(-90 * turn)
                    assert road_pixels(rotated) == rotate_mask(base, turn), (e["id"], turn)


def verify_stations():
    assert {s["id"] for s in CAT["stations"]} == {
        f"{name}_{size}x{size}" for name in ("holdsteg", "lookout", "fenyszovo") for size in (1, 2)
    }
    allowed = {"reeds", "spruce", "rod", "shelter"}
    for e in CAT["stations"]:
        size = e["size"]
        side = 128 * size
        dock = e["id"].startswith("holdsteg_")
        verify_scene(e, side, original=dock)
        if dock:
            assert {p["sprite"] for p in e["props"]} <= allowed
        corners = [(0, 0), (size - 1, 0), (size - 1, size - 1), (0, size - 1)]
        points = [(64, 0), (side, 64), (side - 64, side), (0, side - 64)]
        gates = list(zip(DIRECTIONS, corners, points, strict=True))
        if e["id"].startswith("lookout_"):
            gates = [gates[1]]
        assert len(e["gates"]) == len(gates)
        with Image.open(preview_path(e)) as img:
            px = img.load()
            for g, (label, corner, point) in zip(e["gates"], gates, strict=True):
                assert g["side"] == label and tuple(g["cell"]) == corner and tuple(g["point"]) == point
                for offset in (-7, 0, 7):
                    x = point[0] + (offset if label in ("N", "S") else 0)
                    y = point[1] + (offset if label in ("E", "W") else 0)
                    assert px[min(3 * side - 2, max(1, x * 3)), min(3 * side - 2, max(1, y * 3))][3] > 242
    for prop in CAT["sprites"].values():
        assert list(svg_dims(ROOT / prop["file"])) == prop["viewBox"]


def verify_cards():
    all_cards = CAT["stationCards"]
    assert set(all_cards) == {"lookout", "garden_cinema", "holdsteg", "fenyszovo"}
    for item in all_cards.values():
        assert (REPO / item["fullArt"]).is_file()
        with Image.open(REPO / item["card"]) as im:
            assert im.format == "PNG" and im.width == im.height and im.width >= 384
    item = all_cards["holdsteg"]
    with Image.open(REPO / item["fullArt"]) as im, Image.open(REPO / item["card"]) as card:
        assert im.format == "PNG" and im.size == (1080, 2412)
        # Compare downsampled colors. Rendering libraries differ slightly in their Lanczos kernels.
        crop = im.crop((0, 755, 1080, 1835)).convert("RGB").resize((16, 16), Image.Resampling.LANCZOS)
        small = card.convert("RGB").resize((16, 16), Image.Resampling.LANCZOS)
        assert max(hi for _, hi in ImageChops.difference(crop, small).getextrema()) <= 4


if __name__ == "__main__":
    verify_tiles()
    verify_stations()
    verify_cards()
    print("OK: 9 terrain variants, 36 rotations, 6 station drawings, 18 gates and 4 station cards.")
