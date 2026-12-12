#!/usr/bin/env python3
"""Reproducible offline export of the pinned SVG to a walk graph and native vectors.

Only Python's standard library is required. The original source stays immutable;
hand-drawn replacements are fitted to the original embedded illustration bounds.
"""
import argparse
import bisect
import copy
import hashlib
import json
import math
from pathlib import Path
import re
import xml.etree.ElementTree as ET

if __package__:
    from . import walk_vector_artwork as artwork
else:
    import walk_vector_artwork as artwork

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'docs/prototypes/tarsaspalya/36-alkony-eredeti-kilato.svg'
OUTPUT = ROOT / 'assets/walkable_path'
SVG_BLOB = 'fe3fd4443d720c975ae60051c86075f5ef184dac'
SVG = '{http://www.w3.org/2000/svg}'
ET.register_namespace('', SVG[1:-1])
ET.register_namespace('xlink', 'http://www.w3.org/1999/xlink')
NUMBER = r'[-+]?(?:\d*\.\d+|\d+)(?:[eE][-+]?\d+)?'
BRIDGE = 'holdsteg--viharkertesz'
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
            'panda': {'width': 24.64, 'height': 24.64, 'foot': [12.32, 21.56]},
            'vectors': {name: f'assets/walkable_path/{name}.svg' for name in ('map', 'foreground', 'panda')},
            'background': '#101c58',
            'projectionCorrections': {'bridge12': {'source': bridge.get('id'), 'logicalCenters': [rounded(p) for p in deck_centers]},
                                      'castle': {'source': 'castle-elevation-contract', 'cells': sorted(projected_cells)}},
            'sourceVersions': {'svgBlob': SVG_BLOB, 'artworkCommit': '82dbdfe5239dbf79309af78184664704f7ae8641',
                               'appBaseline': '0fb3ecf3b54cee319e951c0d222a5c283d927562', 'networkRevision': contract['revision'],
                               'exporterVersion': 2}}


def svg_document(width, height):
    return ET.Element(SVG+'svg', {'width': str(width), 'height': str(height),
                                 'viewBox': f'0 0 {width} {height}'})


def foreground_layer(root):
    elements = index_svg(root)
    layer = svg_document(root.get('width'), root.get('height'))
    for key, indices in FOREGROUND.items():
        projected = ET.SubElement(layer, SVG+'g', {'transform': elements['rts-world-view'].get('transform')})
        for index in indices:
            projected.append(copy.deepcopy(elements[key][index]))
    return layer


def referenced_ids(element):
    references = set()
    for node in element.iter():
        for key, value in node.attrib.items():
            if key.rsplit('}', 1)[-1] == 'href':
                require(value.startswith('#'), f'external SVG reference: {value[:80]}')
                references.add(value[1:])
            for reference in re.findall(r'url\(\s*[\'"]?([^\'")\s]+)[\'"]?\s*\)', value):
                require(reference.startswith('#'), f'external SVG reference: {reference[:80]}')
                references.add(reference[1:])
    return references


def prune_definitions(root):
    defs = root.find(SVG+'defs')
    if defs is None:
        return
    elements = index_svg(root)
    owners = {node.get('id'): child for child in defs for node in child.iter() if node.get('id')}
    references = set()
    for child in root:
        if child is not defs:
            references.update(referenced_ids(child))
    retained, pending = set(), list(references)
    while pending:
        key = pending.pop()
        require(key in elements, f'unresolved SVG reference: {key}')
        owner = owners.get(key)
        if owner is not None and owner not in retained:
            retained.add(owner)
            pending.extend(referenced_ids(owner))
    for child in list(defs):
        if child not in retained:
            defs.remove(child)
    if not len(defs):
        root.remove(defs)


def sanitize_artwork(root):
    # One hidden image definition (Hegykapu) is referenced by the visible scene.
    source_images = {e.get('id'): copy.deepcopy(e) for e in root.iter() if e.tag == SVG+'image'}
    for parent in list(root.iter()):
        for child in list(parent):
            tag = child.tag.rsplit('}', 1)[-1]
            if (child.get('display') == 'none' or child.get('visibility') == 'hidden' or
                    tag in ('metadata', 'title', 'desc', 'text', 'filter') or
                    child.get('id') == 'layer-numbered-review'):
                parent.remove(child)
    for parent in list(root.iter()):
        for index, child in enumerate(list(parent)):
            if child.tag == SVG+'image':
                parent.remove(child)
                parent.insert(index, artwork.replace_image(child))
        parent.attrib.pop('filter', None)
    defs = root.find(SVG+'defs')
    if defs is None:
        defs = ET.Element(SVG+'defs')
        root.insert(0, defs)
    existing = index_svg(root)
    for key in sorted(referenced_ids(root)):
        if key not in existing and key in source_images:
            defs.append(artwork.replace_image(source_images[key]))
    defs.extend(artwork.gradients())
    for key in ('role', 'aria-labelledby'):
        root.attrib.pop(key, None)
    prune_definitions(root)
    audit_svg(root)
    return root


def audit_svg(root):
    allowed = {'svg', 'defs', 'g', 'path', 'ellipse', 'circle', 'rect', 'polygon',
               'polyline', 'line', 'linearGradient', 'radialGradient', 'stop', 'clipPath', 'use'}
    elements = index_svg(root)
    for element in root.iter():
        tag = element.tag.rsplit('}', 1)[-1]
        require(element.tag == SVG+tag and tag in allowed, f'unsupported/non-vector SVG element: {tag}')
        for key, value in element.attrib.items():
            require(key.rsplit('}', 1)[-1] != 'filter' and 'filter:' not in value.replace(' ', '').lower(),
                    'SVG filter is forbidden')
            require(not re.search(r'data:|https?:|file:|\.png(?:$|[?#])|\.jpe?g(?:$|[?#])|\.webp(?:$|[?#])', value, re.I),
                    f'raster/external SVG attribute: {key}')
    for key in referenced_ids(root):
        require(key in elements, f'unresolved SVG reference: {key}')


def clean_artwork(root):
    root = copy.deepcopy(root)
    elements = index_svg(root)
    for key, indices in FOREGROUND.items():
        group = elements[key]
        for index in reversed(indices):
            group.remove(group[index])
    for parent in root.iter():
        for child in list(parent):
            if child.get('id') == 'look36-panda-actor':
                parent.remove(child)
    return sanitize_artwork(root)


def build_artwork(root):
    elements = index_svg(root)
    panda = svg_document(128, 128)
    defs = ET.SubElement(panda, SVG+'defs')
    defs.append(copy.deepcopy(elements['look36-contact']))
    for child in elements['look36-panda-sprite-origin']:
        panda.append(copy.deepcopy(child))
    layers = {'map': clean_artwork(root), 'foreground': foreground_layer(root),
              'panda': sanitize_artwork(panda)}
    for layer in layers.values():
        audit_svg(layer)
    return layers


def export_assets(root):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for name, layer in build_artwork(root).items():
        ET.ElementTree(layer).write(OUTPUT / f'{name}.svg', encoding='utf-8', xml_declaration=True)


def write_network(data):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / 'network.json').write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':'))+'\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--network-only', action='store_true', help='validate and export only the unchanged graph')
    args = parser.parse_args()
    root = load_source()
    data = build_network(root)
    if not args.network_only:
        export_assets(root)
    write_network(data)
    print(f"Exported {len(data['nodes'])} nodes / {len(data['routes'])} routes / {len(data['segments'])} segments / 3 SVG layers")


if __name__ == '__main__':
    main()
