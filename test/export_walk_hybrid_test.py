"""Offline hybrid source, topology, geometry and bounded raster contracts."""
import copy
import importlib
import json
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]

class HybridExportTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        import sys
        sys.path.insert(0,str(ROOT/'scripts'))
        cls.module = importlib.util.find_spec('walk_hybrid_sources')

    def api(self):
        self.assertIsNotNone(self.module, 'two pinned source adapters must exist')
        return importlib.import_module('walk_hybrid_sources')

    def test_exact_baseline_and_common_topology(self):
        h=self.api(); a,b=h.load_maps()
        original=json.loads((ROOT/'assets/walkable_path/network.json').read_text())
        for field in ('nodes','segments','width','height'):
            self.assertEqual(a.geometry[field],original[field],field)
        self.assertEqual(h.topology(a.geometry),h.topology(b.geometry))
        self.assertEqual(len(b.geometry['segments']),170)
        self.assertEqual(b.geometry['width'],640)
        self.assertEqual(b.geometry['height'],1459.2)
        self.assertAlmostEqual(b.geometry['nodes']['kilato'][1],1384.96,places=4)

    def test_source_pins_and_bad_mapping_fail_closed(self):
        h=self.api();raw=h.SOURCE37.read_bytes()
        with self.assertRaisesRegex(ValueError,'blob'):h.validate_blob(raw+b' ',h.BLOB37)
        root=ET.fromstring(raw); es=h.legacy.index_svg(root)
        contract=json.loads(es['network-contract'].text)
        contract['routes'][0]['name']=contract['routes'][1]['name']
        es['network-contract'].text=json.dumps(contract)
        with self.assertRaisesRegex(ValueError,'mapping'):h.geometry37(root,h.legacy.load_source())
        root=ET.fromstring(raw);es=h.legacy.index_svg(root)
        es['layer-step-cells'].remove(es['step-12-02'])
        with self.assertRaisesRegex(ValueError,'step'):h.geometry37(root,h.legacy.load_source())

    def test_route_order_is_not_identity_and_projected_controls_are_checked(self):
        h=self.api();root=ET.fromstring(h.SOURCE37.read_bytes());es=h.legacy.index_svg(root)
        contract=json.loads(es['network-contract'].text);contract['routes'].reverse()
        es['network-contract'].text=json.dumps(contract)
        self.assertEqual(len(h.geometry37(root,h.legacy.load_source())['segments']),170)
        curve=es['projected-01'];curve.set('d',curve.get('d').replace('327.12373','347.12373'))
        with self.assertRaisesRegex(ValueError,'projected'):h.geometry37(root,h.legacy.load_source())

    def test_curves_keep_endpoints_and_shared_ribbon_boundaries(self):
        h=self.api();_,b=h.load_maps()
        byroute={}
        for s in b.geometry['segments']:byroute.setdefault(s['route'],[]).append(s)
        for segments in byroute.values():
            for a,b in zip(segments,segments[1:]):
                self.assertEqual(a['samples'][-1],b['samples'][0])
                self.assertEqual(a['polygon'][len(a['polygon'])//2-1],b['polygon'][0])
                self.assertEqual(a['polygon'][len(a['polygon'])//2],b['polygon'][-1])
        self.assertLessEqual(h.CURVE_TOLERANCE*16,.25)

    def test_adaptive_sampler_bounds_collinear_backtracking_curves(self):
        h=self.api();points=h.cubic_points('M 0 0 C 100 0 -100 0 10 0')
        self.assertGreater(len(points),2)
        self.assertGreater(max(p[0] for p in points),20)
        self.assertLess(min(p[0] for p in points),-20)

    def test_bridge_ribbons_follow_actual_deck_width(self):
        import math
        h=self.api();_,m=h.load_maps()
        for route,width in [('holdsteg--viharkertesz',11.52),('gerinci-tisztas--vampirkastely',16.64)]:
            widths=[]
            for s in m.geometry['segments']:
                if s['route']==route:
                    p=s['polygon'];n=len(p)//2
                    widths.extend(math.dist(a,b) for a,b in zip(p[:n],reversed(p[n:])))
            self.assertAlmostEqual(max(widths),width,delta=.03)

    def test_static_planes_have_no_roads_or_actor(self):
        h=self.api()
        for m in h.load_maps():
            self.assertEqual(set(m.planes),{'base','decoration','foreground'})
            for plane in m.planes.values():
                h.legacy.audit_svg(plane)
                ids=h.legacy.index_svg(plane)
                self.assertFalse(set(ids)&{'actor','panda','look36-panda-actor','layer-road-edges','layer-road-material','roads','path-shadows'})
                self.assertFalse(any(i.startswith('painted-road-') for i in ids))
            self.assertTrue(m.roads['commands'])
            for command in m.roads['commands']:h.legacy.audit_svg(command['svg'])
            if m.id=='alkony37':
                self.assertIn('atmosphere',h.legacy.index_svg(m.planes['foreground']))
                self.assertNotIn('atmosphere',h.legacy.index_svg(m.planes['decoration']))


class TileWriterTest(unittest.TestCase):
    def test_adjacent_gutters_match_direct_render_and_fractional_height(self):
        import sys
        sys.path.insert(0,str(ROOT/'scripts'))
        self.assertIsNotNone(importlib.util.find_spec('walk_hybrid_tiles'),'shared bounded renderer must exist')
        from walk_hybrid_tiles import Renderer,tile_layout
        svg=b'<svg xmlns="http://www.w3.org/2000/svg" width="90" height="50.2"><defs><linearGradient id="g"><stop stop-color="red"/><stop offset="1" stop-color="blue"/></linearGradient></defs><rect x=".4" y=".6" width="89" height="49.3" fill="url(#g)" opacity=".61"/></svg>'
        renderer=Renderer(svg)
        whole=renderer.render(0,0,180,101,2)
        left=renderer.render(0,0,66,101,2)
        right=renderer.render(62,0,66,101,2)
        self.assertEqual(left.crop((62,0,66,101)).tobytes(),right.crop((0,0,4,101)).tobytes())
        self.assertEqual(whole.crop((62,0,128,101)).tobytes(),right.tobytes())
        tiles=list(tile_layout(90,50.2,2,core=64))
        self.assertEqual(tiles[-1]['dest'][1]+tiles[-1]['dest'][3],50.2)
        self.assertEqual(tiles[-1]['pixelHeight'],39)
        renderer.close()

class TileDeterminismTest(unittest.TestCase):
    def test_lossless_export_is_byte_deterministic_and_omits_empty_files(self):
        import sys,tempfile
        sys.path.insert(0,str(ROOT/'scripts'))
        from walk_hybrid_tiles import Renderer,write_level
        with tempfile.TemporaryDirectory() as directory:
            folder=Path(directory)
            renderer=Renderer(b'<svg xmlns="http://www.w3.org/2000/svg" width="130" height="70"><circle cx="15" cy="15" r="8" fill="#d5b9ff" opacity=".4"/></svg>')
            first=write_level(renderer,folder,'test',1,core=64)
            second=write_level(renderer,folder,'test',1,core=64)
            self.assertEqual(first,second)
            self.assertEqual(sum(bool(t.get('empty')) for t in first['tiles']),5)
            self.assertEqual(len(list(folder.glob('*.webp'))),1)
            parallel1=write_level(renderer,folder/'parallel','test/parallel',4,core=64)
            parallel2=write_level(renderer,folder/'parallel','test/parallel',4,core=64)
            self.assertEqual(parallel1,parallel2)
            renderer.close()


class GutterOwnershipTest(unittest.TestCase):
    def test_vertical_gutters_use_neighbor_core_without_changing_any_core(self):
        import sys,tempfile
        from PIL import Image
        sys.path.insert(0,str(ROOT/'scripts'))
        from walk_hybrid_tiles import tile_layout
        from walk_hybrid_gutters import normalize_gutters
        with tempfile.TemporaryDirectory() as directory:
            folder=Path(directory);tiles=list(tile_layout(20,25,1,core=10))
            cores={}
            for t in tiles:
                t.pop('_crop');name=f"r{t['row']:03d}-c{t['column']:03d}.webp"
                im=Image.new('RGBA',(t['pixelWidth'],t['pixelHeight']),(30+t['row'],80,110,128))
                im.save(folder/name,'WEBP',lossless=True,exact=True)
                t['asset']='test/'+name
                x,y=t['source'][:2];w,h=t['core'][2:]
                cores[t['row'],t['column']]=im.crop((x,y,x+w,y+h)).tobytes()
            level={'rows':3,'columns':2,'tiles':tiles}
            normalize_gutters(level,folder,'test')
            for t in tiles:
                im=Image.open(folder/Path(t['asset']).name);x,y=t['source'][:2];w,h=t['core'][2:]
                self.assertEqual(im.crop((x,y,x+w,y+h)).tobytes(),cores[t['row'],t['column']])
                if t['row']<2:
                    u=tiles[(t['row']+1)*2+t['column']];below=Image.open(folder/Path(u['asset']).name)
                    self.assertEqual(im.crop((0,im.height-4,im.width,im.height)).tobytes(),below.crop((0,0,below.width,4)).tobytes())
            first=copy.deepcopy(level);normalize_gutters(level,folder,'test')
            self.assertEqual(first,level)


    def test_real_art_core_hashes_and_vertical_seam(self):
        import sys,tempfile,hashlib
        from PIL import Image
        sys.path.insert(0,str(ROOT/'scripts'))
        from walk_hybrid_sources import load_maps
        from walk_hybrid_tiles import Renderer,tile_layout
        from walk_hybrid_gutters import normalize_gutters
        renderer=Renderer(ET.tostring(load_maps()[0].planes['base']))
        with tempfile.TemporaryDirectory() as directory:
            folder=Path(directory);tiles=list(tile_layout(64,256,4));hashes=[]
            for t in tiles:
                x,y,ex,ey=t.pop('_crop');im=renderer.render(x,y,ex-x,ey-y,4)
                name=f"r{t['row']:03d}-c{t['column']:03d}.webp"
                im.save(folder/name,'WEBP',lossless=True,method=4,exact=True);t['asset']='test/'+name
                sy=int(t['source'][1]);hashes.append(hashlib.sha256(im.crop((0,sy,256,sy+512)).tobytes()).hexdigest())
            level={'rows':2,'columns':1,'tiles':tiles};normalize_gutters(level,folder,'test')
            images=[Image.open(folder/Path(t['asset']).name).convert('RGBA') for t in tiles]
            for t,im,before in zip(tiles,images,hashes):
                sy=int(t['source'][1]);self.assertEqual(hashlib.sha256(im.crop((0,sy,256,sy+512)).tobytes()).hexdigest(),before)
            self.assertEqual(images[0].crop((0,510,256,514)).tobytes(),images[1].crop((0,0,256,4)).tobytes())
        renderer.close()


class BundleManifestTest(unittest.TestCase):
    def test_complete_manifest_and_lossless_adjacent_gutters(self):
        import hashlib
        from PIL import Image,ImageChops
        path=ROOT/'assets/walkable_hybrid/catalog.json'
        self.assertTrue(path.exists(),'full hybrid catalog must be generated')
        catalog=json.loads(path.read_text())
        self.assertEqual([m['id'] for m in catalog['maps']],['alkony36','alkony37'])
        self.assertEqual(hashlib.sha256((ROOT/catalog['graph']).read_bytes()).hexdigest(),catalog['graphSha256'])
        with Image.open(ROOT/catalog['panda']['asset']) as panda:
            self.assertEqual(panda.size,(catalog['panda']['pixelWidth'],catalog['panda']['pixelHeight']))
            self.assertEqual(panda.size,(512,512))
        for m in catalog['maps']:
            for field in ('geometry','roads','preview'):
                self.assertEqual(hashlib.sha256((ROOT/m[field]).read_bytes()).hexdigest(),m[field+'Sha256'])
            with Image.open(ROOT/m['preview']) as preview:self.assertEqual(preview.size,(m['previewPixelWidth'],m['previewPixelHeight']))
            for layer in m['layers']:
                self.assertEqual([l['density'] for l in layer['levels']],[1,2,4,8,16])
                for level in layer['levels']:
                    tiles=level['tiles'];self.assertEqual(len(tiles),level['rows']*level['columns'])
                    if level['density']==16:
                        expected=(19504,17348) if m['id']=='alkony36' else (10240,23348)
                        self.assertEqual((tiles[-1]['core'][0]+tiles[-1]['core'][2],tiles[-1]['core'][1]+tiles[-1]['core'][3]),expected)
                    for tile in tiles:
                        if tile.get('empty'):
                            self.assertNotIn('asset',tile);continue
                        f=ROOT/tile['asset'];self.assertEqual(hashlib.sha256(f.read_bytes()).hexdigest(),tile['sha256'])
                    # A seam crossing a render-band boundary and a column boundary.
                    for row,col in [(0,0),(max(0,level['rows']//2-1),max(0,level['columns']//2-1))]:
                        t=tiles[row*level['columns']+col]
                        if t.get('empty'):continue
                        with Image.open(ROOT/t['asset']) as a:
                            for dr,dc in [(0,1),(1,0)]:
                                if row+dr>=level['rows'] or col+dc>=level['columns']:continue
                                u=tiles[(row+dr)*level['columns']+col+dc]
                                if u.get('empty'):continue
                                with Image.open(ROOT/u['asset']) as b:
                                    if dc:
                                        aa=a.crop((a.width-4,0,a.width,a.height));bb=b.crop((0,0,4,b.height))
                                    else:
                                        aa=a.crop((0,a.height-4,a.width,a.height));bb=b.crop((0,0,b.width,4))
                                    self.assertEqual(aa.tobytes(),bb.tobytes(),f'{m["id"]}/{layer["id"]}/{level["density"]}/{row}/{col}')

if __name__=='__main__':unittest.main()
