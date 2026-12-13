"""Record actual local renderer versions, image hashes and RGBA comparisons.

Run from the repository root immediately after walk_hybrid_evidence.py in the
same Ubuntu environment. Reads existing controls only; never renders or edits
runtime assets. Cross-renderer differences require visual inspection.
"""
import ctypes as C
import ctypes.util
import hashlib
import json
from pathlib import Path
import PIL
from PIL import Image, ImageChops, ImageStat

root = Path.cwd()
folder = root / 'evidence/walkable-hybrid/source-controls'
views = json.loads((folder / 'views.json').read_text())
additional = json.loads((folder / 'additional-views.json').read_text())
occlusion = json.loads((folder / 'occlusion-views.json').read_text())
catalog = json.loads((root / 'assets/walkable_hybrid/catalog.json').read_text())
audit = json.loads((root / 'evidence/walkable-hybrid/source-audit.json').read_text())
assert views['catalogRevision'] == catalog['revision']
assert len(views['views']) == 14 and len(additional['views']) == 2 and len(occlusion['views']) == 2
assert occlusion['catalogRevision'] == catalog['revision']
sha = lambda path: hashlib.sha256(path.read_bytes()).hexdigest()
rsvg = C.CDLL(ctypes.util.find_library('rsvg-2'))
cairo = C.CDLL(ctypes.util.find_library('cairo'))
cairo.cairo_version_string.restype = C.c_char_p
versions = {
    'librsvg': '.'.join(str(C.c_uint.in_dll(rsvg, 'rsvg_' + part + '_version').value)
                       for part in ('major', 'minor', 'micro')),
    'cairo': cairo.cairo_version_string().decode(), 'pillow': PIL.__version__,
}
records = []
for view in views['views'] + additional['views'] + occlusion['views']:
    path = root / view['source']
    digest = sha(path)
    if 'sha256' in view:
        assert view['sha256'] == digest
    with Image.open(path) as opened:
        source = opened.convert('RGBA')
    row = {**view, 'sha256': digest, 'pixelSize': list(source.size)}
    hybrid_path = path.with_name(path.name.replace('-source.png', '-hybrid.png'))
    if 'maxChannelDifference' in view:
        with Image.open(hybrid_path) as opened:
            hybrid = opened.convert('RGBA')
        assert source.size == hybrid.size
        diff = ImageChops.difference(source, hybrid)
        channels = diff.split()
        maximum = channels[0]
        for channel in channels[1:]:
            maximum = ImageChops.lighter(maximum, channel)
        histogram = maximum.histogram()
        row.update(
            hybrid=str(hybrid_path.relative_to(root)), hybridSha256=sha(hybrid_path),
            meanRgbaDifference=ImageStat.Stat(diff).mean,
            maximumRgbaDifference=[bounds[1] for bounds in diff.getextrema()],
            changedRgbaPixels=sum(histogram[1:]),
            pixelsWithAnyChannelDifferenceAbove16=sum(histogram[17:]),
            pixels=source.width * source.height,
            sourceAlphaRange=list(source.getchannel('A').getextrema()),
            hybridAlphaRange=list(hybrid.getchannel('A').getextrema()),
        )
    records.append(row)
assert sum('hybrid' in row for row in records) == 9
result = {
    'kind': 'Offline direct SVG versus final tile plus original vector road composition; not Flutter or phone evidence',
    'catalogRevision': catalog['revision'],
    'catalogSha256': sha(root / 'assets/walkable_hybrid/catalog.json'),
    'sourceAuditSha256': sha(root / 'evidence/walkable-hybrid/source-audit.json'),
    'generatorSha256': sha(root / 'scripts/walk_hybrid_evidence.py'),
    'auditScriptSha256': sha(Path(__file__)),
    'occlusionRefreshScriptSha256': sha(root / 'evidence/walkable-hybrid/refresh-occlusion-controls.py'),
    'localRendererVersions': versions,
    'tileProducerVersions': {'librsvg': audit['rendererVersion'],
                             'cairo': audit['cairoVersion'],
                             'pillow': audit['pillowVersion']},
    'commands': ['python3 scripts/walk_hybrid_evidence.py (original unchanged sources)',
                 'python3 evidence/walkable-hybrid/refresh-occlusion-controls.py --sources',
                 'python3 evidence/walkable-hybrid/refresh-occlusion-controls.py --compose',
                 'python3 evidence/walkable-hybrid/audit-source-controls.py'],
    'method': 'Same world rectangle, density and pixel dimensions; no resize, alignment fitting or pixel masking. Straight RGBA absolute differences are reported separately for every channel. Metrics are observations, not an automatic acceptance threshold.',
    'limitation': 'Local librsvg/Cairo/Pillow versions differ from the online tile producer. Full SVG versus separately composited layers can also differ in integer alpha rounding. Inspect visible shapes and edges before attributing a difference to lost detail. The supplemental castle-window images retain their original separately recorded provenance.',
    'views': records,
}
(folder / 'comparison-audit.json').write_text(json.dumps(result, indent=2) + '\n')
print(json.dumps({'localRendererVersions': versions,
                  'sources': len(records), 'comparisons': 9}, indent=2))
