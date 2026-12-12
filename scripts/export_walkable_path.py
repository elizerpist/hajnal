#!/usr/bin/env python3
"""Reproducible, offline SVG → walk graph, cropped map tiles and original panda.

Geometry needs only Python. Raster export needs the installed rsvg-convert and
Pillow (in Termux: run this script through proot-distro login ubuntu -- python3).
The SVG is the only geometry/artwork source; generated JSON is shared by review,
hit testing, highlighting and walking. No runtime SVG work is required.
"""
import argparse
import bisect
import copy
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'docs/prototypes/tarsaspalya/36-alkony-eredeti-kilato.svg'
OUTPUT = ROOT / 'assets/walkable_path'
EVIDENCE = ROOT / 'evidence/walkable-path'
SVG_BLOB = 'fe3fd4443d720c975ae60051c86075f5ef184dac'
SVG = '{http://www.w3.org/2000/svg}'
ET.register_namespace('', SVG[1:-1])
ET.register_namespace('xlink', 'http://www.w3.org/1999/xlink')
NUMBER = r'[-+]?(?:\d*\.\d+|\d+)(?:[eE][-+]?\d+)?'
BRIDGE = 'holdsteg--viharkertesz'
SCALE, TILE, OVERLAP = 2, 256, 2
# Source-locked near parapets/rails: the only artwork painted above the actor.
FOREGROUND = {
    'deck-leghajokikoto--hegykapu': range(70, 82),
    'deck-kockavolgy--vampirkastely': range(122, 131),
    'deck-csillagvonat--obszervatorium--main': range(118, 127),
    'deck-holdsteg--viharkertesz--new-bank': range(62, 71),
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def validate_source_bytes(raw):
    blob = hashlib.sha1(b'blob ' + str(len(raw)).encode() + b'\0' + raw).hexdigest()
    require(blob == SVG_BLOB, f'wrong source blob: {blob}; expected {SVG_BLOB}')


def load_source():
    raw = SOURCE.read_bytes()
    validate_source_bytes(raw)
    return ET.fromstring(raw)


def index_svg(root):
    elements = {}
    for element in root.iter():
        key = element.get('id')
        if key:
            require(key not in elements, f'duplicate SVG ID: {key}')
            elements[key] = element
    return elements


def numbers(value):
    return [float(n) for n in re.findall(NUMBER, value)]


def point_pairs(value):
    values = numbers(value)
    require(len(values) % 2 == 0, 'unpaired coordinate')
    return [tuple(values[i:i + 2]) for i in range(0, len(values), 2)]


def flatten_cubics(path):
    tokens = re.findall(r'[A-Za-z]|' + NUMBER, path)
    require(tokens and tokens.pop(0) == 'M', 'road must start with M')
    start = (float(tokens.pop(0)), float(tokens.pop(0)))
    result = [start]
    while tokens:
        require(tokens.pop(0) == 'C', 'road supports explicit cubic C only')
        require(len(tokens) >= 6, 'incomplete cubic')
        values = [float(tokens.pop(0)) for _ in range(6)]
        control1, control2, end = [tuple(values[i:i + 2]) for i in (0, 2, 4)]
        # 512 samples/cubic keep deterministic arc-length error below .002 world.
        for i in range(1, 513):
            t, u = i / 512, 1 - i / 512
            result.append(tuple(u**3 * start[k] + 3*u*u*t*control1[k] +
                                3*u*t*t*control2[k] + t**3*end[k] for k in (0, 1)))
        start = end
    return result


def arc_lengths(points):
    distances = [0.0]
    for a, b in zip(points, points[1:]):
        distances.append(distances[-1] + math.dist(a, b))
    return distances


def at_distance(points, distances, distance):
    i = max(1, min(len(points) - 1, bisect.bisect_left(distances, distance)))
    span = distances[i] - distances[i - 1]
    fraction = (distance - distances[i - 1]) / span if span else 0
    return tuple(a + (b - a) * fraction for a, b in zip(points[i - 1], points[i]))


def nearest_distance(point, points, distances):
    candidates = []
    for i, (a, b) in enumerate(zip(points, points[1:])):
        dx, dy = b[0] - a[0], b[1] - a[1]
        fraction = max(0, min(1, ((point[0]-a[0])*dx + (point[1]-a[1])*dy) / (dx*dx + dy*dy)))
        nearest = (a[0] + fraction*dx, a[1] + fraction*dy)
        candidates.append((math.dist(point, nearest), distances[i] + fraction*(distances[i+1]-distances[i])))
    return min(candidates)


def castle_elevation(point):
    x, y = point
    radius = math.hypot((x-980-.32*(y-505))/115, (y-505)/117)
    t = max(0, min(1, (radius-.16)/.84))
    h = 1 - t*t*(3-2*t)
    return x + 3*h, y - 33*h


def rounded(point):
    return [round(n, 6) for n in point]


def tile_layout(width, height):
    tiles = []
    for row, y in enumerate(range(0, math.ceil(height), TILE)):
        for column, x in enumerate(range(0, math.ceil(width), TILE)):
            w, h = min(TILE, width-x), min(TILE, height-y)
            left, top = max(0, x-OVERLAP), max(0, y-OVERLAP)
            right, bottom = min(width, x+w+OVERLAP), min(height, y+h+OVERLAP)
            tiles.append({'asset': f'assets/walkable_path/tiles/{row}_{column}.png',
                          'dest': [x, y, w, h],
                          'source': [(x-left)*SCALE, (y-top)*SCALE, w*SCALE, h*SCALE],
                          'crop': [int(left*SCALE), int(top*SCALE), math.ceil(right*SCALE), math.ceil(bottom*SCALE)]})
    return tiles


def build_network(root):
    elements = index_svg(root)
    for key in ('network-contract', 'rts-view-contract', 'castle-elevation-contract',
                'numbered-road-review-contract', 'layer-step-cells', 'layer-junctions'):
        require(key in elements, f'missing metadata/layer: {key}')
    contract = json.loads(elements['network-contract'].text)
    view = json.loads(elements['rts-view-contract'].text)
    castle = json.loads(elements['castle-elevation-contract'].text)
    numbering = json.loads(elements['numbered-road-review-contract'].text)['routes']
    routes = contract['routes']
    require(len(routes) == 17 and len({r['id'] for r in routes}) == 17, 'route count must be 17 unique')
    require(contract['totalSteps'] == 170 and sum(r['steps'] for r in routes) == 170, 'step count must be 170')
    require(contract['mainSteps'] == 98 and sum(r['steps'] for r in routes if r['kind'] == 'main') == 98, 'main count must be 98')
    require(set(numbering.values()) == {r['id'] for r in routes}, 'numbered route mismatch')
    require(view['worldToViewSvgMatrix'] == [1, 0, -.078, .78, 108.42, 0], 'unexpected board projection')
    logical_nodes = {e.get('id')[5:]: (float(e.get('cx')), float(e.get('cy')))
                     for e in elements['layer-junctions']}
    require(len(logical_nodes) == 12, 'node count must be 12')
    cells = {e.get('id'): e for e in elements['layer-step-cells']}
    require(len(cells) == 170, 'missing step or wrong cell count: expected 170')
    projected_cells = {c['id']: c['points'] for c in castle['projectedStepCells']}
    require(len(projected_cells) == 12, 'castle projected cell count must be 12')
    require(castle['elevationModel'] == 'h=1-smoothstep(.16,1,hypot((x-980-.32*(y-505))/115,(y-505)/117)); localWorldToRender=[x+3*h,y-33*h]', 'unknown castle elevation')
    bridge = elements.get('deck-holdsteg--viharkertesz--new-bank')
    require(bridge is not None, 'missing bridge12 visible deck')
    decks = [p for p in bridge if p.get('fill') == '#af776b']
    require(len(decks) == 1, 'bridge12 top deck missing/ambiguous')
    outline = point_pairs(decks[0].get('d'))
    require(len(outline) == 108, 'bridge12 deck count changed')
    deck_centers = [tuple((a[k]+b[k])/2 for k in (0, 1))
                    for a, b in zip(outline[:54], reversed(outline[54:]))]

    def project(point, elevated=False):
        x, y = castle_elevation(point) if elevated else point
        return rounded((x-.078*y+108.42, .78*y))

    nodes = {key: project(point, key == 'vampirkastely') for key, point in logical_nodes.items()}
    segments, generated_routes, used_cells = [], [], set()
    for route in routes:
        rid, start, end, steps = (route[k] for k in ('id', 'from', 'to', 'steps'))
        require(start in nodes and end in nodes, f'missing route node: {rid}')
        require(isinstance(steps, int) and steps > 0 and route['stepLength'] == 32 and route['expectedArcLength'] == steps*32,
                f'inconsistent step count/length: {rid}')
        require('road-'+rid in elements, f'missing road: {rid}')
        points = flatten_cubics(elements['road-'+rid].get('d'))
        require(math.dist(points[0], logical_nodes[start]) < .001 and math.dist(points[-1], logical_nodes[end]) < .001,
                f'broken connection: {rid}')
        distances = arc_lengths(points)
        require(abs(distances[-1]-route['expectedArcLength']) < .2, f'wrong arc length: {rid}')
        elevated = rid in castle['routes']
        deck_distances = []
        if rid == BRIDGE:
            for center in deck_centers:
                error, distance = nearest_distance(center, points, distances)
                require(error < .005, 'bridge deck is disconnected from logical route')
                deck_distances.append(distance)
            require(all(a < b for a, b in zip(deck_distances, deck_distances[1:])), 'bridge deck direction broken')

        def visible(point, distance):
            if deck_distances and deck_distances[0] <= distance <= deck_distances[-1]:
                point = at_distance(deck_centers, deck_distances, distance)
            return project(point, elevated)

        boundaries = [at_distance(points, distances, distances[-1]*i/steps) for i in range(steps+1)]
        boundaries[0], boundaries[-1] = logical_nodes[start], logical_nodes[end]
        view_boundaries = [visible(p, distances[-1]*i/steps) for i, p in enumerate(boundaries)]
        view_boundaries[0], view_boundaries[-1] = nodes[start], nodes[end]
        for index in range(1, steps+1):
            sid = f'step-{rid}-{index:02d}'
            require(sid in cells, f'missing step: {sid}')
            require(cells[sid].get('data-road') == rid, f'step route mismatch: {sid}')
            used_cells.add(sid)
            begin, finish = distances[-1]*(index-1)/steps, distances[-1]*index/steps
            sample_count = math.ceil((finish-begin)/2)
            logical_samples = [at_distance(points, distances, begin+(finish-begin)*i/sample_count) for i in range(sample_count+1)]
            logical_samples[0], logical_samples[-1] = boundaries[index-1], boundaries[index]
            samples = [visible(p, begin+(finish-begin)*i/sample_count) for i, p in enumerate(logical_samples)]
            samples[0], samples[-1] = view_boundaries[index-1], view_boundaries[index]
            raw_polygon = point_pairs(cells[sid].get('points'))
            require(len(raw_polygon) == 4, f'invalid cell polygon: {sid}')
            polygon = [project(p) for p in projected_cells[sid]] if sid in projected_cells else [project(p, elevated) for p in raw_polygon]
            segments.append({'id': sid, 'route': rid, 'index': index,
                             'from': start if index == 1 else f'{rid}:{index-1}',
                             'to': end if index == steps else f'{rid}:{index}',
                             'polygon': polygon, 'samples': samples,
                             'logicalPolygon': [rounded(p) for p in raw_polygon],
                             'logicalSamples': [rounded(p) for p in logical_samples]})
        generated_routes.append({k: route[k] for k in ('id', 'from', 'to', 'steps')})
    require(used_cells == set(cells), 'unknown extra step cells')
    require(set(logical_nodes) == {r[k] for r in routes for k in ('from', 'to')}, 'isolated/missing node')
    seen, pending = set(), ['kilato']
    while pending:
        current = pending.pop()
        if current not in seen:
            seen.add(current)
            pending.extend(r['to'] if r['from'] == current else r['from'] for r in routes if current in (r['from'], r['to']))
    require(seen == set(nodes), 'broken graph connectivity')
    actor = elements['look36-panda-actor']
    require(actor.get('data-source-pin') == '64 112' and actor.get('transform') == 'translate(379.672 987.48) scale(0.1925)', 'panda size/pin changed')
    require(elements['layer-alkony-stations-3x3'].get('transform') == 'matrix(1 0 .1 1.282051 -108.42 0)', 'panda orthographic parent changed')
    width, height = float(root.get('width')), float(root.get('height'))
    return {'width': width, 'height': height, 'nodes': nodes,
            'logicalNodes': {k: rounded(p) for k, p in logical_nodes.items()},
            'routes': generated_routes, 'segments': segments,
            'panda': {'asset': 'assets/walkable_path/panda.png', 'width': 24.64, 'height': 24.64, 'foot': [12.32, 21.56]},
            'tiles': [{k: v for k, v in t.items() if k != 'crop'} for t in tile_layout(width, height)],
            'foreground': [item for item, _ in foreground_layers(root)],
            'background': '#101c58',
            'projectionCorrections': {'bridge12': {'source': bridge.get('id'), 'logicalCenters': [rounded(p) for p in deck_centers]},
                                      'castle': {'source': 'castle-elevation-contract', 'cells': sorted(projected_cells)}},
            'sourceVersions': {'svgBlob': SVG_BLOB, 'artworkCommit': '82dbdfe5239dbf79309af78184664704f7ae8641',
                               'appBaseline': '0fb3ecf3b54cee319e951c0d222a5c283d927562', 'networkRevision': contract['revision'],
                               'exporterVersion': 1}}


def foreground_layers(root):
    elements = index_svg(root)
    layers = []
    for key, indices in FOREGROUND.items():
        group = elements[key]
        paths = [group[i] for i in indices]
        points = [p for path in paths for p in point_pairs(path.get('d'))]
        points = [(x-.078*y+108.42, .78*y) for x, y in points]
        left, top = math.floor(min(p[0] for p in points))-3, math.floor(min(p[1] for p in points))-3
        right, bottom = math.ceil(max(p[0] for p in points))+3, math.ceil(max(p[1] for p in points))+3
        width, height = right-left, bottom-top
        layer = ET.Element(SVG+'svg', {'width': str(width), 'height': str(height), 'viewBox': f'{left} {top} {width} {height}'})
        projected = ET.SubElement(layer, SVG+'g', {'transform': elements['rts-world-view'].get('transform')})
        for path in paths:
            projected.append(copy.deepcopy(path))
        layers.append(({'asset': f'assets/walkable_path/foreground/{key}.png',
                        'dest': [left, top, width, height], 'source': [0, 0, width*SCALE, height*SCALE]}, layer))
    return layers


def clean_artwork(root):
    root = copy.deepcopy(root)
    elements = index_svg(root)
    for key, indices in FOREGROUND.items():
        group = elements[key]
        for index in reversed(indices):
            group.remove(group[index])
    for parent in root.iter():
        for child in list(parent):
            if child.get('id') in ('look36-panda-actor', 'layer-numbered-review'):
                parent.remove(child)
    return root


def rasterize(root, target, width, renderer):
    with tempfile.NamedTemporaryFile(suffix='.svg') as svg_file:
        ET.ElementTree(root).write(svg_file, encoding='utf-8', xml_declaration=True)
        svg_file.flush()
        subprocess.run([renderer, '-w', str(width), '-o', str(target), svg_file.name], check=True)


def export_assets(root, data, review=False):
    from PIL import Image, ImageDraw
    renderer = shutil.which('rsvg-convert') or '/data/data/com.termux/files/usr/bin/rsvg-convert'
    require(Path(renderer).exists(), 'rsvg-convert is required for offline export')
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / 'tiles').mkdir(exist_ok=True)
    (OUTPUT / 'foreground').mkdir(exist_ok=True)
    for item, layer in foreground_layers(root):
        rasterize(layer, ROOT / item['asset'], item['source'][2], renderer)
    with tempfile.TemporaryDirectory(prefix='hajnal-walk-export-') as temporary:
        full = Path(temporary) / 'map.png'
        rasterize(clean_artwork(root), full, round(data['width']*SCALE), renderer)
        with Image.open(full) as image:
            require(image.size == (2438, 2169), f'unexpected raster dimensions: {image.size}')
            for tile in tile_layout(data['width'], data['height']):
                image.crop(tile['crop']).save(ROOT / tile['asset'], optimize=True)
            if review:
                EVIDENCE.mkdir(parents=True, exist_ok=True)
                review_image = image.convert('RGBA')
                for item in data['foreground']:
                    with Image.open(ROOT / item['asset']) as foreground:
                        review_image.alpha_composite(foreground, (item['dest'][0]*SCALE, item['dest'][1]*SCALE))
                review_image = review_image.convert('RGB')
                draw = ImageDraw.Draw(review_image, 'RGBA')
                for segment in data['segments']:
                    draw.polygon([tuple(n*SCALE for n in p) for p in segment['polygon']], fill=(245,235,255,90), outline=(55,20,90,220))
                    draw.line([tuple(n*SCALE for n in p) for p in segment['samples']], fill=(255,250,230,245), width=2)
                review_image.save(EVIDENCE / 'source36-export-geometry.png', optimize=True)
                for label, box in [('bridge12', (240,860,380,970)), ('castle', (840,320,1120,480)), ('kilato', (340,940,550,1045))]:
                    review_image.crop(tuple(n*SCALE for n in box)).save(EVIDENCE / f'source36-{label}-geometry.png', optimize=True)
    elements = index_svg(root)
    sprite = ET.Element(SVG+'svg', {'width': '128', 'height': '128', 'viewBox': '0 0 128 128'})
    defs = ET.SubElement(sprite, SVG+'defs')
    defs.append(copy.deepcopy(elements['look36-contact']))
    origin = elements['look36-panda-sprite-origin']
    for child in origin:
        sprite.append(copy.deepcopy(child))
    rasterize(sprite, OUTPUT / 'panda.png', 256, renderer)
    require(not any(e.get('id') == 'look36-panda-actor' for e in clean_artwork(root).iter()), 'panda baked into map')


def write_network(data):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / 'network.json').write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':'))+'\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--network-only', action='store_true', help='validate and export geometry without raster tools')
    parser.add_argument('--review', action='store_true', help='also write editor geometry review PNG evidence')
    args = parser.parse_args()
    root = load_source()
    data = build_network(root)
    if not args.network_only:
        export_assets(root, data, args.review)
    write_network(data)
    print(f"Exported {len(data['nodes'])} nodes / {len(data['routes'])} routes / {len(data['segments'])} segments / {len(data['tiles'])} tiles")


if __name__ == '__main__':
    main()
