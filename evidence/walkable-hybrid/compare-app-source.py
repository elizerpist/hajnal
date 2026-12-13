"""H08 evidence adapter; production/exporter sources remain read-only.

H08-E01: actual affine camera/native crop metadata (asserted, no fitting).
H08-E02: original 14 details plus two explicit rail/lamp/station details; six cold comparisons stay separate.
H08-E03: nine direct-source camera views per map, below measured HUD bounds.
H08-E04: pinned-source provenance, unmasked differences and existing memory checks.
One owner for source rendering: shared Renderer + load_maps, cached once per map.
Verification: camera-mapping contract probes, syntax/format; final capture by root.
"""
import copy
import ctypes as C
import hashlib
import json
import math
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

from PIL import Image, ImageChops, ImageStat
import PIL

ROOT = Path(__file__).resolve().parents[2]
MAPS = ('alkony36', 'alkony37')
CAMERA_VIEWS = {'overview', 'fractional073', 'fractional137', 'lod-ready'} | {
    f'lod-{scale}-moving' for scale in (.95, .99, 1.01, 1.05, 1.1)
}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def camera_mapping(row, crop):
    """Map an integer native screen crop directly to Renderer arguments."""
    camera = row['camera']
    scale, x, y = (camera[key] for key in ('scale', 'x', 'y'))
    assert all(math.isfinite(value) for value in (scale, x, y)) and scale > 0
    expected = [scale, 0, 0, 0, 0, scale, 0, 0, 0, 0, scale, 0, x, y, 0, 1]
    matrix = camera['matrix']
    assert len(matrix) == 16 and all(
        math.isclose(a, b, rel_tol=0, abs_tol=1e-9)
        for a, b in zip(matrix, expected)
    ), 'Camera must be scalar translation/zoom, without rotation/shear'
    dpr = row['dpr']
    assert math.isfinite(dpr) and dpr > 0
    native = row['nativeSize']
    assert native == [math.ceil(value * dpr) for value in row['viewportLogical']]
    assert len(crop) == 4 and all(math.isfinite(v) and v == int(v) for v in crop)
    left, top, width, height = (int(value) for value in crop)
    assert left >= 0 and top >= 0 and width > 0 and height > 0
    assert left + width <= native[0] and top + height <= native[1]
    density = scale * dpr
    # Keep fractional camera offsets; rounding here would fit a different view.
    offset_x, offset_y = left - x * dpr, top - y * dpr
    world = [offset_x / density, offset_y / density, width / density, height / density]
    return (offset_x, offset_y, width, height, density), world


def compare(source, app, row, source_path, app_path, folder, **metadata):
    assert source.size == app.size, (source_path, app_path)
    source, app = source.convert('RGBA'), app.convert('RGBA')
    backdrop = Image.new('RGBA', source.size, (16, 28, 88, 255))
    backdrop.alpha_composite(source)
    diff = ImageChops.difference(backdrop, app)
    rgb = diff.convert('RGB')
    target = folder / (Path(row['image']).stem + '-source-difference.png')
    rgb.save(target)
    return {
        'map': row['context']['map'], 'category': row['comparisonCategory'],
        'pixelSize': source.size, 'source': str(source_path.relative_to(ROOT)),
        'app': str(app_path.relative_to(ROOT)), 'fullCapture': row['image'],
        'sourceSha256': digest(source_path), 'appSha256': digest(app_path),
        'camera': row['camera'], 'dpr': row['dpr'],
        'viewportLogical': row['viewportLogical'], 'nativeSize': row['nativeSize'],
        'hudBoundsLogical': row['hudBoundsLogical'],
        'hudExclusionPhysical': row['hudExclusionPhysical'],
        'difference': str(target.relative_to(ROOT)),
        'meanRgbDifference': ImageStat.Stat(rgb).mean,
        'maximumRgbDifference': max(value[1] for value in rgb.getextrema()),
        'pixelsRgbDifferenceAbove16': sum(1 for pixel in rgb.getdata() if max(pixel) > 16),
        'pixels': source.width * source.height,
        'sourceAlphaRange': source.getchannel('A').getextrema(),
        'compositedAlphaDifferenceRange': diff.getchannel('A').getextrema(),
        **metadata,
    }


def main():
    # Reuse the official offline renderer; no exporter invocation or asset writes.
    sys.path.insert(0, str(ROOT / 'scripts'))
    from walk_hybrid_sources import load_maps, SVG, legacy, SOURCE37, BLOB37
    from walk_hybrid_tiles import Renderer

    folder = ROOT / 'evidence/walkable-hybrid/app-captures'
    report = json.loads((folder / 'capture-report.json').read_text())
    catalog = json.loads((ROOT / 'assets/walkable_hybrid/catalog.json').read_text())
    assert report['catalogRevision'] == catalog['revision']
    panda = catalog['panda']
    renderers, provenance = {}, {}
    comparisons, cold_comparisons, camera_comparisons = [], [], []
    try:
        for m in load_maps():
            canonical = copy.deepcopy(m.original)
            if m.id == 'alkony36':
                # Identical source assembly to the shared offline evidence tool.
                for child in m.planes['foreground']:
                    if child.tag != SVG + 'defs':
                        canonical.append(copy.deepcopy(child))
            svg = ET.tostring(canonical)
            renderers[m.id] = renderer = Renderer(svg)
            raw_path = legacy.SOURCE if m.id == 'alkony36' else SOURCE37
            renderer.cairo.cairo_version_string.restype = C.c_char_p
            provenance[m.id] = {
                'rawSource': str(raw_path.relative_to(ROOT)),
                'rawSourceSha256': digest(raw_path),
                'rawSourceGitBlob': legacy.SVG_BLOB if m.id == 'alkony36' else BLOB37,
                'preparedStaticSvgSha256': hashlib.sha256(svg).hexdigest(),
                'preparation': 'load_maps original, actors removed; 36 original foreground appended as in walk_hybrid_evidence.py',
                'preparationSha256': {
                    name: digest(ROOT / 'scripts' / name) for name in (
                        'walk_hybrid_sources.py', 'export_walkable_path.py',
                        'walk_vector_artwork.py', 'walk_hybrid_tiles.py',
                    )
                },
                'rendererVersions': {
                    'librsvg': '.'.join(str(C.c_uint.in_dll(renderer.rsvg, 'rsvg_' + key + '_version').value)
                                        for key in ('major', 'minor', 'micro')),
                    'cairo': renderer.cairo.cairo_version_string().decode(),
                    'pillow': PIL.__version__,
                },
            }

        for row in report['records']:
            app_path = ROOT / row['image']
            with Image.open(app_path) as actual:
                camera_mapping(row, row['captureCropPhysical'])
                assert actual.size == tuple(int(v) for v in row['captureCropPhysical'][2:])
                category = row.get('comparisonCategory')
                if category in ('native-closeup', 'cold-native'):
                    control = row['sourceControl']
                    assert control['map'] == row['context']['map']
                    args, world = camera_mapping(row, row['captureCropPhysical'])
                    assert math.isclose(args[-1], control['density'], abs_tol=1e-9)
                    assert all(math.isclose(a, b, abs_tol=1e-8) for a, b in zip(world, control['rect']))
                    source_path = ROOT / control['source']
                    manifest = ROOT / 'evidence/walkable-hybrid/source-controls' / (
                        {'castle-windows': 'additional-views.json', 'rail-lamp-station': 'occlusion-views.json'}.get(control['view'], 'views.json')
                    )
                    if 'sha256' in control:
                        assert digest(source_path) == control['sha256']
                    with Image.open(source_path) as source:
                        result = compare(source, actual, row, source_path, app_path, folder,
                                         view=control['view'], density=control['density'],
                                         worldRect=world, physicalCrop=row['captureCropPhysical'],
                                         sourceKind='Existing direct-source control, not a regenerated tile or screenshot',
                                         sourceControlManifest={'path': str(manifest.relative_to(ROOT)), 'sha256': digest(manifest)})
                    (comparisons if category == 'native-closeup' else cold_comparisons).append(result)
                elif category == 'camera':
                    assert row['balance'] == 0 and not row['moving']
                    assert row['captureCropPhysical'] == [0, 0, *row['nativeSize']]
                    crop = row['comparisonCropPhysical']
                    hud_bottom = math.ceil((row['hudBoundsLogical'][1] + row['hudBoundsLogical'][3]) * row['dpr'])
                    assert row['hudExclusionPhysical'] == [0, 0, row['nativeSize'][0], hud_bottom]
                    assert crop == [0, hud_bottom, row['nativeSize'][0], row['nativeSize'][1] - hud_bottom]
                    args, world = camera_mapping(row, crop)
                    source = renderers[row['context']['map']].render(*args)
                    source_path = folder / (app_path.stem + '-direct-source.png')
                    source.save(source_path)
                    left, top, width, height = (int(value) for value in crop)
                    app = actual.crop((left, top, left + width, top + height))
                    crop_path = folder / (app_path.stem + '-map-crop.png')
                    app.save(crop_path)
                    px, py = row['pose']
                    camera_comparisons.append(compare(
                        source, app, row, source_path, crop_path, folder,
                        view=row['comparisonView'], density=args[-1], worldRect=world,
                        physicalCrop=crop,
                        expectedDynamicDifference={
                            'description': 'Only the single common panda sprite including its shadow is absent from the static source; pixels remain unmasked',
                            'worldFoot': row['pose'], 'bob': row['pandaBob'],
                            'worldSpriteRect': [px - panda['foot'][0], py - panda['foot'][1] - row['pandaBob'], panda['width'], panda['height']],
                            'maskApplied': False,
                        },
                    ))

        expected_details = {(m, view, density) for m in MAPS
                            for view in ('windows', 'rings', 'road-forest') for density in (12, 16)} | {
                                ('alkony37', 'castle-windows', density) for density in (12, 16)}
        new_details = {('alkony37', 'rail-lamp-station', density) for density in (12, 16)}
        assert len(expected_details) == 14 and len(new_details) == 2
        assert len(comparisons) == 16
        assert {(r['map'], r['view'], r['density']) for r in comparisons} == expected_details | new_details
        assert len(cold_comparisons) == 6
        for m in MAPS:
            cold = [r for r in cold_comparisons if r['map'] == m]
            assert len(cold) == 3 and sorted(r['view'] for r in cold) == ['rings', 'windows', 'windows']
            assert all(r['density'] == 16 for r in cold)
            camera = [r for r in camera_comparisons if r['map'] == m]
            assert len(camera) == len(CAMERA_VIEWS) and {r['view'] for r in camera} == CAMERA_VIEWS
        normal_and_menu = []
        for m in MAPS:
            for state in ('01-initial', '02-open-menu'):
                rows = [r for r in report['records'] if Path(r['image']).stem == f'{m}-{state}']
                assert len(rows) == 1 and rows[0]['context']['map'] == m
                assert rows[0]['viewportLogical'] == [412, 892] and rows[0]['dpr'] == 1
                normal_and_menu.append({'map': m, 'state': state, 'image': rows[0]['image']})

        memory = [
            {'image': row['image'], 'map': row['context']['map'],
             **{key: row['counters'][key] for key in ('active_bytes', 'peak_bytes', 'reserved_bytes', 'cache_budget', 'queue_length')}}
            for row in report['records'] if Path(row['image']).stem.startswith('memory-switch-')
        ]
        assert len(memory) == 4
        assert all(row['active_bytes'] <= row['cache_budget'] and row['reserved_bytes'] == row['queue_length'] == 0 for row in memory)
        summary = {
            'kind': 'Source SVG versus actual Flutter software screenshot, same actual camera and native pixels; not a phone benchmark',
            'catalogRevision': report['catalogRevision'], 'sourceProvenance': provenance,
            'comparisonMethod': 'No resize, alignment fitting or pixel masking. Integer screenshot crop below measured HUD for camera views; direct original-source render at actual scale/DPR and fractional translation. Source alpha composited over WaterVisual.walkableWater #101c58. RGB and alpha differences remain unmasked, including known dynamic panda/shadow; no whole-image pixel-equality or automatic sharpness claim. Visual inspection is required; engine antialias and sampling may differ.',
            'comparisons': comparisons, 'coldComparisons': cold_comparisons,
            'coldComparisonLimitation': 'Undrained cold frames are transient quality evidence, separately compared and never counted among the 16 ready native-detail controls (14 original plus two explicit rail/lamp/station).',
            'cameraComparisons': camera_comparisons, 'normalAndMenuCaptures': normal_and_menu,
            'memoryAfterRepeatedSwitchAndPressure': memory,
            'qualityAtFinalCapture': {key: value for key, value in report['records'][-1]['counters'].items() if 'incomplete' in key or 'undersampled' in key},
            'qualityDurationLimitation': 'Software capture includes PNG encoding/file I/O while a frame remains displayed. Durations are harness wall time, not physical decode or input-to-present latency.',
        }
        (folder / 'source-comparison.json').write_text(json.dumps(summary, indent=2) + '\n')
        print(json.dumps(summary, indent=2))
    finally:
        for renderer in renderers.values():
            renderer.close()


if __name__ == '__main__':
    main()
