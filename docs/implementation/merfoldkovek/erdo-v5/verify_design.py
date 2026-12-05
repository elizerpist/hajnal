"""Verify the V5 illustrations, reference graph and viewport measurements.

Run from the repository root with Python 3.10+ and Pillow. Use --screens DIR to
measure the two original 920 × 2048 phone captures as well.
"""
import argparse
import hashlib
import json
import math
from collections import deque
from pathlib import Path
from statistics import median
from xml.etree import ElementTree

from PIL import Image, ImageChops

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
FOREST = REPO / "assets/artwork/milestones/forest"
REWARDS = FOREST.parent / "rewards"
ART = json.loads((HERE / "allomasok.json").read_text())
CASES = json.loads((HERE / "probak.json").read_text())
DIRECTIONS = [(0, -1), (1, 0), (0, 1), (-1, 0)]
RESAMPLE = Image.Resampling.LANCZOS


def check_vector(path, view_box):
    root = ElementTree.parse(path).getroot()
    assert [int(n) for n in root.attrib["viewBox"].split()] == view_box, path
    assert not any(el.tag.endswith("image") for el in root.iter()), path


def check_station(station, sprite_ids):
    size = station["size"]
    side = ART["unitsPerCell"] * size
    check_vector(FOREST / station["ground"], [0, 0, side, side])
    assert all(p["sprite"] in sprite_ids for p in station["props"] + station["shoreSlots"])
    is_lookout = station["id"].startswith("lookout")
    assert ("actor" in station) == is_lookout
    if is_lookout:
        actor = REPO / station["actor"]["asset"]
        assert actor.is_file() and actor.name == "panda.svg"

    gates = {gate["side"]: gate for gate in station["gates"]}
    assert set(gates) == ({"E"} if is_lookout else set("NESW"))
    # World point, cell owning the gate, and tangent for the three pixel samples.
    midpoints = {
        "N": ((64, 0), (0, 0), (1, 0)),
        "E": ((side, 64), (size - 1, 0), (0, 1)),
        "S": ((side - 64, side), (size - 1, size - 1), (1, 0)),
        "W": ((0, side - 64), (0, size - 1), (0, 1)),
    }
    with Image.open(FOREST / station["preview"]) as preview:
        assert preview.mode == "RGBA" and preview.size == (side * 3, side * 3)
        for x in (0, preview.width - 1):
            for y in (0, preview.height - 1):
                assert preview.getpixel((x, y))[3] == 0
        for direction, (point, cell, tangent) in midpoints.items():
            gate = gates.get(direction)
            if gate:
                assert gate["point"] == list(point) and gate["cell"] == list(cell)
            for offset in (-7, 0, 7):
                sample = tuple(
                    max(1, min(side * 3 - 2, 3 * (coord + offset * step)))
                    for coord, step in zip(point, tangent)
                )
                red, green, blue, alpha = preview.getpixel(sample)
                context = (station["id"], direction, offset)
                if gate:
                    assert alpha >= 250, context
                    assert max(abs(red - 243), abs(green - 223), abs(blue - 178)) <= 6, context
                else:
                    assert alpha == 0, context
    return len(gates)


def check_art():
    assert set(ART["stationCards"]) == {"lookout", "fenyszovo"}
    for spec in ART["stationCards"].values():
        assert (REPO / spec["fullArt"]).is_file() and (REPO / spec["card"]).is_file()
    base = json.loads((FOREST / "catalog.json").read_text())
    sprites = set(base["sprites"]) | set(ART["sprites"])
    for spec in ART["sprites"].values():
        check_vector(FOREST / spec["file"], spec["viewBox"])
    assert {s["id"] for s in ART["stations"]} == {
        "lookout_1x1", "lookout_2x2", "fenyszovo_1x1", "fenyszovo_2x2"
    }
    ports = sum(check_station(station, sprites) for station in ART["stations"])
    assert ports == 10
    for key, spec in CASES["rewards"].items():
        with Image.open(REWARDS / f"{key}.png") as photo, Image.open(REWARDS / f"{key}_card.png") as card:
            assert photo.mode == "RGB" and list(photo.size) == spec["size"]
            assert card.size == (512, 512) and card.mode == "RGB"
            x, y, width, height = spec["crop"]
            small = photo.crop((x, y, x + width, y + height)).resize((16, 16), RESAMPLE)
            difference = ImageChops.difference(small, card.resize((16, 16), RESAMPLE))
            assert max(high for _, high in difference.getextrema()) <= 4, key
    return ports


def reachable(roads, root, root_size, station):
    """Traverse the fixture's roads and the four linked gates of its one reward station."""
    if root is None:
        return set()
    seen = set()
    queue = deque()

    def visit(node):
        if node not in seen:
            seen.add(node)
            queue.append(node)

    x, y = station["anchor"]
    size = station["size"]
    # Each external neighbor needs a road port facing back toward the station.
    neighbors = {(x, y - 1): 4, (x + size, y): 8, (x + size - 1, y + size): 1, (x - 1, y + size - 1): 2}
    first = (root[0] + root_size, root[1])
    if roads.get(first, 0) & 8:
        visit(first)
    while queue:
        node = queue.popleft()
        if node == "station":
            for cell, port in neighbors.items():
                if roads.get(cell, 0) & port:
                    visit(cell)
            continue
        mask = roads[node]
        if mask & neighbors.get(node, 0):
            visit("station")
        for direction, (dx, dy) in enumerate(DIRECTIONS):
            cell = (node[0] + dx, node[1] + dy)
            opposite_port = 1 << ((direction + 2) % 4)
            if mask & (1 << direction) and roads.get(cell, 0) & opposite_port:
                visit(cell)
    return seen


def check_rules():
    data = CASES["network"]
    width, height = CASES["world"]
    for size, expected in enumerate(data["validStartCounts"], start=1):
        choices = [
            (x, y) for y in range(height - size + 1) for x in range(width - size + 1)
            if x + size < width
        ]
        assert len(choices) == expected

    line = data["line"]
    root = data["legacyRoot"]
    station = data["station"]
    for count in range(len(line) + 1):
        roads = {(x, y): mask for x, y, mask in line[:count]}
        assert ("station" in reachable(roads, root, 1, station)) == (count == data["thirdTileReach"])
    roads = {(x, y): mask for x, y, mask in line + [data["stationFarGateRoad"]]}
    before = reachable(roads, root, 1, station)
    assert set(roads) <= before and not reachable(roads, None, 1, station)
    target = tuple(data["delete"])
    removed_mask = roads.pop(target)
    after = reachable(roads, root, 1, station)
    assert "station" not in after
    assert set(roads) - after == set(map(tuple, data["survivingDisconnected"]))
    roads[target] = removed_mask
    assert reachable(roads, root, 1, station) == before


def check_camera():
    camera = CASES["camera"]
    pitch = camera["compactRect"][2] / 7
    focus_x, focus_y = camera["focusWorld"]
    world_width, world_height = CASES["world"]
    corners = camera["perspectiveQuad"]
    far = corners[1][0] - corners[0][0]
    near = corners[2][0] - corners[3][0]
    perspective = far / near - 1
    vertical = corners[2][1] * (1 + perspective) - corners[0][1]

    def flat(x, y):
        return x, y

    def tilted(x, y):
        denominator = 1 + perspective * y
        return 0.5 + far * (x - 0.5) / denominator, (corners[0][1] + vertical * y) / denominator

    def untilted(x, y):
        local_y = (corners[0][1] - y) / (y * perspective - vertical)
        return 0.5 + (x - 0.5) * (1 + perspective * local_y) / far, local_y

    for project, invert in ((flat, flat), (tilted, untilted)):
        center = project(0.5, 0.5)
        for y in range(world_height + 1):
            for x in range(world_width + 1):
                local = (0.5 + (x - focus_x) / 7, 0.5 + (y - focus_y) / 7)
                assert math.dist(invert(*project(*local)), local) < 1e-8
        for width, height, dpr in camera["layoutCases"]:
            side = min(width, height) - 32
            assert side > 0
            compact = (16 + side * center[0], 148 + side * center[1])
            fullscreen = (width / 2, height * 0.425)

            def screen(x, y, origin):
                u, v = project(0.5 + (x - focus_x) / 7, 0.5 + (y - focus_y) / 7)
                return origin[0] + side * (u - center[0]), origin[1] + side * (v - center[1])

            for y in range(world_height):
                for x in range(world_width):
                    for dx, dy in ((1, 0), (0, 1)):
                        old = math.dist(screen(x, y, compact), screen(x + dx, y + dy, compact))
                        new = math.dist(screen(x, y, fullscreen), screen(x + dx, y + dy, fullscreen))
                        assert abs(old - new) * dpr < 1e-6

    def full_cells(origin, start, extent, world_extent):
        return sum(
            start - 1e-7 <= origin + i * pitch and origin + (i + 1) * pitch <= start + extent + 1e-7
            for i in range(world_extent)
        )

    for mode in ("compact", "fullscreen"):
        x, y, width, height = camera[mode + "Rect"]
        anchor = camera["fullFocusScreen"] if mode == "fullscreen" else (x + width / 2, y + height / 2)
        columns = full_cells(anchor[0] - pitch * focus_x, x, width, world_width)
        rows = full_cells(anchor[1] - pitch * focus_y, y, height, world_height)
        assert [columns, rows] == camera[mode + "VisibleFull"]
    return pitch


def check_edges(directory):
    for case in CASES["edgeSamples"]:
        width, height = case["viewport"]
        with Image.open(REWARDS / (case["reward"] + ".png")) as photo:
            assert photo.mode == "RGB" and list(photo.size) == case["nativeSize"]
            iw, ih = photo.size
            for box in ((0, 0, iw, 1), (0, ih - 1, iw, ih), (0, 0, 1, ih), (iw - 1, 0, iw, ih)):
                assert min(channel[0] for channel in photo.crop(box).getextrema()) < 128
        contain = min(width / iw, height / ih)
        left = (width - contain * iw) / 2
        top = (height - contain * ih) / 2
        assert (top > left) == (case["side"] == "horizontal")
        print(f'{case["reward"]} contain (bal/felső): {left:.4f}, {top:.4f} px')
        cover = max(width / iw, height / ih)
        assert cover * iw >= width - 1e-8 and cover * ih >= height - 1e-8
        if directory is None:
            continue
        filename = directory / case["screenshot"]
        assert hashlib.sha256(filename.read_bytes()).hexdigest() == case["sha256"]
        with Image.open(filename) as capture:
            assert capture.size == (width, height)
            image = capture.convert("RGB")
            if case["side"] == "horizontal":
                boxes = [(0, 0, width, 1), (0, height - 1, width, height)]
            else:
                boxes = [(0, 0, 1, height), (width - 1, 0, width, height)]
            for box, expected in zip(boxes, case["lightFractions"]):
                edge = image.crop(box)
                values = [min(edge.getpixel((x, y))) for y in range(edge.height) for x in range(edge.width)]
                fraction = sum(value >= 235 for value in values) / len(values)
                assert median(values) >= 235 and abs(fraction - expected) <= 0.002


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--screens", type=Path)
    args = parser.parse_args()
    ports = check_art()
    check_rules()
    pitch = check_camera()
    check_edges(args.screens)
    print(
        f"OK: 4 állomásrajz, {ports} kapu, 2 teljes kép és kártya, törlés/újrakötés, "
        f"6 képernyő 2 vetületben; pitch={pitch:.4f} dp."
    )
