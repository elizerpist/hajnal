"""Offline exporter contract; run with python -m unittest discover -s test -p '*_test.py'."""
import copy
import importlib.util
import hashlib
import json
import math
from pathlib import Path
import struct
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'scripts/export_walkable_path.py'


class ExportWalkablePathTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if SCRIPT.exists():
            spec = importlib.util.spec_from_file_location('export_walkable_path', SCRIPT)
            cls.exporter = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(cls.exporter)

    def setUp(self):
        self.assertTrue(SCRIPT.exists(), 'Offline SVG exporter must exist')
        self.root = self.exporter.load_source()

    def find(self, key):
        return next(e for e in self.root.iter() if e.get('id') == key)

    def test_exact_source_and_graph(self):
        data = self.exporter.build_network(self.root)
        self.assertEqual((len(data['nodes']), len(data['routes']), len(data['segments'])), (12, 17, 170))
        self.assertEqual(sum(r['steps'] for r in data['routes'][:10]), 98)
        self.assertEqual(data['sourceVersions']['svgBlob'], 'fe3fd4443d720c975ae60051c86075f5ef184dac')
        self.assertEqual(data, self.exporter.build_network(copy.deepcopy(self.root)))
        self.assertEqual(data, json.loads((ROOT / 'assets/walkable_path/network.json').read_text()))
        points = dict(data['nodes'])
        for segment in data['segments']:
            self.assertGreater(len(segment['samples']), 3)
            for key, sample in [('from', segment['samples'][0]), ('to', segment['samples'][-1])]:
                point = points.setdefault(segment[key], sample)
                self.assertEqual(point, sample, segment['id'])

    def test_walk_samples_follow_curves_inside_the_same_hit_polygon(self):
        data = self.exporter.build_network(self.root)
        for segment in data['segments']:
            polygon = segment['polygon']
            for x, y in segment['samples'][1:-1]:
                inside = False
                for a, b in zip(polygon, polygon[1:] + polygon[:1]):
                    if (a[1] > y) != (b[1] > y) and x < (b[0]-a[0])*(y-a[1])/(b[1]-a[1])+a[0]:
                        inside = not inside
                self.assertTrue(inside, segment['id'])
        samples = data['segments'][0]['samples']
        start, end = samples[0], samples[-1]
        dx, dy = end[0] - start[0], end[1] - start[1]
        curve_bend = max(abs(dx*(p[1]-start[1])-dy*(p[0]-start[0])) / math.dist(start, end) for p in samples)
        self.assertGreater(curve_bend, .15)

    def test_projection_and_original_actor_pin(self):
        data = self.exporter.build_network(self.root)
        self.assertEqual(data['logicalNodes']['kilato'], [370.0, 1266.0])
        self.assertEqual(data['nodes']['kilato'], [379.672, 987.48])
        self.assertAlmostEqual(data['nodes']['vampirkastely'][1], 380.5993152, places=4)
        self.assertEqual(data['panda']['foot'], [12.32, 21.56])
        self.assertEqual((data['panda']['width'], data['panda']['height']), (24.64, 24.64))
        bridge = data['projectionCorrections']['bridge12']
        self.assertEqual(bridge['source'], 'deck-holdsteg--viharkertesz--new-bank')
        self.assertEqual(len(bridge['logicalCenters']), 54)
        self.assertEqual(len(data['projectionCorrections']['castle']['cells']), 12)
        self.assertFalse(any('terminal' in r['id'] for r in data['routes']))

    def test_static_map_excludes_actor_editor_labels_and_near_rails(self):
        data = self.exporter.build_network(self.root)
        cleaned = self.exporter.index_svg(self.exporter.clean_artwork(self.root))
        self.assertNotIn('look36-panda-actor', cleaned)
        self.assertNotIn('layer-numbered-review', cleaned)
        self.assertEqual(len(data['foreground']), 4)
        self.assertEqual(len(cleaned['deck-holdsteg--viharkertesz--new-bank']), 62)
        self.assertEqual(len(data['tiles']), 25)
        self.assertEqual(data['tiles'][6]['source'][:2], [4, 4])
        self.assertEqual(data['tiles'][6]['dest'], [256, 256, 256, 256])

    def test_runtime_assets_are_small_and_crop_rectangles_stay_inside(self):
        data = self.exporter.build_network(self.root)
        total_decoded = 0
        for item in data['tiles'] + data['foreground']:
            raw = (ROOT / item['asset']).read_bytes()
            self.assertEqual(raw[:8], b'\x89PNG\r\n\x1a\n')
            width, height = struct.unpack('>II', raw[16:24])
            total_decoded += width * height * 4
            self.assertLessEqual(max(width, height), 520)
            x, y, w, h = item['source']
            self.assertLessEqual(x + w, width)
            self.assertLessEqual(y + h, height)
            self.assertEqual(w, item['dest'][2] * 2)
            self.assertEqual(h, item['dest'][3] * 2)
        self.assertLessEqual(total_decoded, 24 * 1024 * 1024)
        total_area = sum(t['dest'][2] * t['dest'][3] for t in data['tiles'])
        self.assertAlmostEqual(total_area, data['width'] * data['height'])
        raw = (ROOT / data['panda']['asset']).read_bytes()
        self.assertEqual(struct.unpack('>II', raw[16:24]), (256, 256))

    def test_checked_raster_files_match_the_reproducible_export_receipt(self):
        receipt = json.loads((ROOT / 'evidence/walkable-path/source36-export-verification.json').read_text())
        self.assertEqual(len(receipt['files']), 31)
        for name, metadata in receipt['files'].items():
            raw = (ROOT / name).read_bytes()
            self.assertEqual(hashlib.sha256(raw).hexdigest(), metadata['sha256'], name)
            self.assertEqual(len(raw), metadata['bytes'])

    def test_missing_route_fails_closed(self):
        self.find('layer-roads').remove(self.find('road-kilato--kertmozi'))
        with self.assertRaisesRegex(ValueError, 'missing road'):
            self.exporter.build_network(self.root)

    def test_duplicate_id_fails_closed(self):
        self.root.append(copy.deepcopy(self.find('node-kilato')))
        with self.assertRaisesRegex(ValueError, 'duplicate SVG ID'):
            self.exporter.build_network(self.root)

    def test_missing_node_fails_closed(self):
        self.find('layer-junctions').remove(self.find('node-kilato'))
        with self.assertRaisesRegex(ValueError, 'node count'):
            self.exporter.build_network(self.root)

    def test_missing_step_fails_closed(self):
        self.find('layer-step-cells').remove(self.find('step-kilato--kertmozi-01'))
        with self.assertRaisesRegex(ValueError, 'missing step'):
            self.exporter.build_network(self.root)

    def test_broken_endpoint_fails_closed(self):
        self.find('road-kilato--kertmozi').set('d', self.find('road-kilato--kertmozi').get('d').replace('M370.000', 'M375.000'))
        with self.assertRaisesRegex(ValueError, 'broken connection'):
            self.exporter.build_network(self.root)

    def test_wrong_count_fails_closed(self):
        node = self.find('network-contract')
        node.text = node.text.replace('"totalSteps":170', '"totalSteps":169')
        with self.assertRaisesRegex(ValueError, 'count'):
            self.exporter.build_network(self.root)

    def test_wrong_source_hash_fails_closed(self):
        with self.assertRaisesRegex(ValueError, 'source blob'):
            self.exporter.validate_source_bytes(b'<svg/>')


if __name__ == '__main__':
    unittest.main()
