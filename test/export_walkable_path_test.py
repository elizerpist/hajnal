"""Offline exporter contract; run with python -m unittest discover -s test -p '*_test.py'."""
import copy
import importlib.util
import hashlib
import json
import math
from pathlib import Path
import xml.etree.ElementTree as ET
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'scripts/export_walkable_path.py'


class ExportWalkablePathTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if SCRIPT.exists():
            spec = importlib.util.spec_from_file_location('scripts.export_walkable_path', SCRIPT)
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

    def test_exact_numeric_geometry_is_unchanged_from_raster_baseline(self):
        data = self.exporter.build_network(self.root)
        geometry = {key: data[key] for key in ('width', 'height', 'nodes', 'logicalNodes',
                                              'routes', 'segments', 'projectionCorrections')}
        digest = hashlib.sha256(json.dumps(geometry, sort_keys=True, separators=(',', ':')).encode()).hexdigest()
        self.assertEqual(digest, '84dcf7aa0c032f49fe9f6b32a1145b33555bd0deaf02e94888f9fa837788f5dc')

    def test_runtime_contract_has_only_three_vector_assets(self):
        data = self.exporter.build_network(self.root)
        self.assertEqual(data.get('vectors'), {name: f'assets/walkable_path/{name}.svg'
                                              for name in ('map', 'foreground', 'panda')})
        self.assertNotIn('tiles', data)
        self.assertNotIn('foreground', data)
        self.assertEqual(data['panda'], {'width': 24.64, 'height': 24.64, 'foot': [12.32, 21.56]})
        self.assertFalse(list((ROOT / 'assets/walkable_path').rglob('*.png')))

    def test_vector_layers_keep_source_rails_and_exclude_actor_and_editor_layers(self):
        self.assertTrue(hasattr(self.exporter, 'build_artwork'), 'Exporter must build native vector layers')
        artwork = self.exporter.build_artwork(self.root)
        self.assertEqual(set(artwork), {'map', 'foreground', 'panda'})
        cleaned = self.exporter.index_svg(artwork['map'])
        self.assertNotIn('look36-panda-actor', cleaned)
        self.assertNotIn('layer-numbered-review', cleaned)
        self.assertEqual(len(cleaned['deck-holdsteg--viharkertesz--new-bank']), 62)
        expected = [ET.tostring(self.find(key)[i]) for key, indices in self.exporter.FOREGROUND.items() for i in indices]
        actual = [ET.tostring(path) for group in artwork['foreground'] if group.tag.endswith('}g') for path in group]
        self.assertEqual(actual, expected)
        for name, svg in artwork.items():
            self.exporter.audit_svg(svg)
            self.assertEqual(svg.get('viewBox'), '0 0 128 128' if name == 'panda' else '0 0 1219 1084.2')
            self.assertFalse(any(e.get('display') == 'none' for e in svg.iter()))
            self.assertFalse(any(e.tag.endswith('}text') for e in svg.iter()))

    def test_replacements_preserve_every_visible_bitmap_placement(self):
        self.assertTrue(hasattr(self.exporter, 'build_artwork'), 'Exporter must build native vector layers')
        layers = self.exporter.build_artwork(self.root)
        original = self.exporter.index_svg(self.root)
        replacements = {e.get('data-vector-replacement'): e for layer in layers.values()
                        for e in layer.iter() if e.get('data-vector-replacement')}
        self.assertEqual(len(replacements), 30)
        self.assertIn('review-donor-hegykapu', replacements)
        self.assertFalse(any(key.startswith('review-donor-') and key != 'review-donor-hegykapu'
                             for key in replacements))
        for key, replacement in replacements.items():
            donor = original[key]
            self.assertEqual(replacement[0].get('transform'),
                             f"translate({donor.get('x', '0')} {donor.get('y', '0')}) "
                             f"scale({float(donor.get('width'))/100:.9f} {float(donor.get('height'))/100:.9f})")
        # Original native paths, gradients, clipping and semantic object placements stay intact.
        self.assertGreater(sum(e.tag.endswith('}path') for e in layers['map'].iter()), 8000)
        for key in ('layer-road-surface', 'alk35-kockavolgy', 'alk35-vampirkastely'):
            self.assertIn(key, self.exporter.index_svg(layers['map']))

    def test_unmapped_visible_bitmap_fails_closed(self):
        self.assertTrue(hasattr(self.exporter, 'build_artwork'), 'Exporter must build native vector layers')
        self.root.append(ET.fromstring('<image xmlns="http://www.w3.org/2000/svg" id="unmapped" width="10" height="10"/>'))
        with self.assertRaisesRegex(ValueError, 'no native vector replacement'):
            self.exporter.build_artwork(self.root)

    def test_vector_export_is_deterministic_and_checked_assets_match(self):
        self.assertTrue(hasattr(self.exporter, 'build_artwork'), 'Exporter must build native vector layers')
        one = self.exporter.build_artwork(self.root)
        two = self.exporter.build_artwork(copy.deepcopy(self.root))
        for name, svg in one.items():
            raw = ET.tostring(svg, encoding='utf-8', xml_declaration=True)
            self.assertEqual(raw, ET.tostring(two[name], encoding='utf-8', xml_declaration=True))
            self.assertEqual(raw, (ROOT / f'assets/walkable_path/{name}.svg').read_bytes())

    def test_svg_audit_rejects_raster_filters_external_and_missing_references(self):
        self.assertTrue(hasattr(self.exporter, 'audit_svg'), 'A fail-closed vector audit is required')
        prefix = '<svg xmlns="http://www.w3.org/2000/svg">'
        for fragment in ('<image href="data:image/png;base64,AAAA"/>', '<filter id="blur"/>',
                         '<foreignObject/>', '<pattern id="tiles"/>', '<use href="https://example.com/art.svg#x"/>',
                         '<use href="other.svg#shape"/>', '<path fill="url(#missing)"/>',
                         '<use href="#missing"/>', '<path style="filter: url(#blur)"/>'):
            with self.subTest(fragment=fragment):
                with self.assertRaises(ValueError):
                    self.exporter.audit_svg(ET.fromstring(prefix + fragment + '</svg>'))
        valid = ET.fromstring(prefix + '<defs><path id="shape" d="M0 0L1 1"/></defs><use href="#shape"/></svg>')
        self.exporter.audit_svg(valid)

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
