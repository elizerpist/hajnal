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


    def test_source_drawable_inventory_is_preserved_once(self):
        from collections import Counter
        h=self.api();drawable={'path','ellipse','circle','rect','polygon','polyline','line','use'}
        def inventory(root,skip=()):
            result=Counter()
            def visit(node):
                if node.tag==h.SVG+'defs' or node.get('id') in skip:return
                # Exact nine derived tint copies are independently checked by
                # OcclusionCompositeTest; originals remain in decoration.
                if node.get('data-hybrid-composite')=='atop':return
                if node.tag.removeprefix(h.SVG) in drawable:
                    result[(node.tag,tuple(sorted(node.attrib.items())))]+=1
                for child in node:visit(child)
            visit(root);return result
        for m in h.load_maps():
            actual=sum((inventory(p) for p in m.planes.values()),Counter())
            if m.id=='alkony36':
                expected=inventory(m.original,('layer-road-edges','layer-road-material'))+inventory(m.planes['foreground'])
            else:
                expected=inventory(m.original)
                actual+=sum((inventory(c['svg']) for c in m.roads['commands']),Counter())
            self.assertEqual(expected,actual,m.id+' lost or duplicated original drawing primitives')


class OcclusionCompositeTest(unittest.TestCase):
    def test_atop_tints_existing_alpha_and_preserves_original_source_order(self):
        import sys
        from PIL import ImageChops
        sys.path.insert(0,str(ROOT/'scripts'))
        from walk_hybrid_tiles import Renderer
        opening='<svg xmlns="http://www.w3.org/2000/svg" width="64" height="48"><defs><radialGradient id="glow"><stop stop-color="#ffaf39" stop-opacity=".8"/><stop offset="1" stop-color="#ffaf39" stop-opacity="0"/></radialGradient></defs>'
        background='<rect width="64" height="48" fill="#234178" opacity=".61"/>'
        rails='<g><path d="M4.3 5.2L27.4 36.7" stroke="#48293c" stroke-width="3.1" opacity=".71"/><circle cx="20.2" cy="16.9" r="5.4" fill="#a48663" opacity=".93"/></g>'
        glow='<ellipse cx="25" cy="22" rx="25" ry="22" fill="url(#glow)" opacity=".59"/>'
        inner='<circle cx="21" cy="20" r="9.3" fill="#ffecaa" opacity=".27"/>'
        station='<rect x="38" y="5" width="15" height="35" fill="#715268"/>'
        def render(content):
            renderer=Renderer((opening+content+'</svg>').encode())
            try:return renderer.render(0,0,128,96,2)
            finally:renderer.close()
        tinted=render(rails+'<g data-hybrid-composite="atop">'+glow+'</g><g data-hybrid-composite="atop">'+inner+'</g>')
        self.assertEqual(tinted.getchannel('A').tobytes(),render(rails).getchannel('A').tobytes(),
                         'ATOP glow must never expand rail alpha into later station pixels')
        actual=render(background+glow+inner+station)
        actual.alpha_composite(tinted)
        expected=render(background+rails+glow+inner+station)
        # Cairo and Pillow quantize each operation to eight-bit premultiplied
        # channels. Compare that space, including alpha, without masking edges.
        difference=ImageChops.difference(actual.convert('RGBa'),expected.convert('RGBa'))
        self.assertLessEqual(max(high for low,high in difference.getextrema()),3)

    def test_source_adapter_keeps_glow_before_stations_and_exact_atop_derivatives(self):
        import sys
        sys.path.insert(0,str(ROOT/'scripts'))
        import walk_hybrid_sources as h
        m=h.load_maps()[1];original=h.legacy.index_svg(m.original)
        markers=[n for n in m.planes['foreground'] if n.get('data-hybrid-composite')]
        expected=[(key,index,glow) for key,indices in [('viaduct',(151,166)),('timber-crossing',(69,80))]
                  for index in indices for glow in (4,5)]
        self.assertEqual(len(markers),9)
        for marker,(key,index,glow) in zip(markers[:8],expected):
            lamp=original[key][index]
            self.assertEqual(marker.get('data-hybrid-source'),f'{key}:{index}:{glow}')
            self.assertEqual(marker.get('data-hybrid-composite'),'atop')
            self.assertEqual(marker.get('transform'),original[key].get('transform'))
            self.assertEqual(marker[0].attrib,lamp.attrib)
            self.assertEqual(h.ET.tostring(marker[0][0]),h.ET.tostring(lamp[glow]))
        purple=next(n for n in original['basalt-field'] if n.get('fill')=='url(#purple)')
        self.assertEqual(markers[-1].get('data-hybrid-source'),'basalt-field:purple')
        self.assertEqual(markers[-1].get('transform'),original['basalt-field'].get('transform'))
        self.assertEqual(h.ET.tostring(markers[-1][0]),h.ET.tostring(purple))
        for plane in m.planes.values():
            for marker in plane.iter():
                if marker.get('data-hybrid-composite'):self.assertIn(marker,markers)
        decoration=h.legacy.index_svg(m.planes['decoration'])
        for key,indices in [('viaduct',(151,166)),('timber-crossing',(69,80))]:
            retained=[n for n in decoration[key] if n.tag==h.SVG+'g' and len(n)==2]
            self.assertEqual(len(retained),2)
            for lamp,index in zip(retained,indices):
                self.assertEqual(lamp.attrib,original[key][index].attrib)
                self.assertEqual([n.attrib for n in lamp],[original[key][index][i].attrib for i in (4,5)])

    def test_composite_program_rejects_unknown_nested_and_root_opacity(self):
        import sys
        sys.path.insert(0,str(ROOT/'scripts'))
        from walk_hybrid_tiles import Renderer
        for attrs,body in [('', '<g data-hybrid-composite="multiply"/>'),
                           ('', '<g><g data-hybrid-composite="atop"/></g>'),
                           (' opacity=".5"', '<g data-hybrid-composite="atop"/>')]:
            with self.assertRaisesRegex(ValueError,'composite'):
                Renderer(('<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"'+attrs+'>'+body+'</svg>').encode())


class OcclusionPatchGateTest(unittest.TestCase):
    @staticmethod
    def patch_module():
        import importlib.util
        spec=importlib.util.spec_from_file_location('occlusion_patch',ROOT/'evidence/walkable-hybrid/patch-occlusion.py')
        module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);return module

    def test_pixel_scope_rejects_outside_rgba_changes_but_ignores_hidden_rgb(self):
        from PIL import Image
        p=self.patch_module();old=Image.new('RGBA',(30,30));new=old.copy()
        new.putpixel((12,12),(90,40,30,180))
        p.verify_pixel_scope(old,new,[[10,10,5,5]],1,(0,0))
        new.putpixel((25,25),(90,40,30,0))
        p.verify_pixel_scope(old,new,[[10,10,5,5]],1,(0,0))
        for pixel in ((90,40,30,1),(0,0,0,255)):
            new.putpixel((25,25),pixel)
            with self.assertRaisesRegex(AssertionError,'outside'):p.verify_pixel_scope(old,new,[[10,10,5,5]],1,(0,0))

    def test_pixel_derivation_rejects_broken_hash_geometry_or_scope(self):
        import copy
        p=self.patch_module();before=json.loads((ROOT/'evidence/walkable-hybrid/occlusion-prior-catalog.json').read_text())
        def changed():
            after=copy.deepcopy(before);after['revision']='new'
            level=after['maps'][1]['layers'][2]['levels'][-1]
            tile=level['tiles'][17*level['columns']+9]
            asset=tile['asset'];old=tile['sha256'];tile['sha256']='changed';tile['bytes']+=1
            return after,tile,asset,old,[{'asset':asset,'oldSha256':old,'newSha256':'changed'}]
        after,tile,asset,old,rows=changed();p.verify_delta(before,after,{asset:old},{asset:'changed'},rows)
        rows[0]['oldSha256']='wrong'
        with self.assertRaisesRegex(AssertionError,'provenance'):p.verify_delta(before,after,{asset:old},{asset:'changed'},rows)
        after,tile,asset,old,rows=changed();tile['source'][2]-=.001
        with self.assertRaisesRegex(AssertionError,'geometry'):p.verify_delta(before,after,{asset:old},{asset:'changed'},rows)
        after,tile,asset,old,rows=changed();after['maps'][0]['name']='changed'
        with self.assertRaisesRegex(AssertionError,'metadata'):p.verify_delta(before,after,{asset:old},{asset:'changed'},rows)

    def test_import_authentication_rejects_wrong_digest_producer_and_run(self):
        import copy,importlib.util
        spec=importlib.util.spec_from_file_location('occlusion_import',ROOT/'evidence/walkable-hybrid/import-occlusion.py')
        module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
        metadata={'digest':'sha256:zip','expired':False,'workflow_run':{'head_sha':'commit','id':123,'repository_id':1304936195}}
        receipt={'producerCommit':'commit','producerRunId':'123'}
        module.authenticate(metadata,'zip',receipt)
        for mutate in (lambda m:m.update(digest='sha256:wrong'),
                       lambda m:m['workflow_run'].update(head_sha='wrong'),
                       lambda m:m['workflow_run'].update(id=456),
                       lambda m:m['workflow_run'].update(repository_id=1)):
            bad=copy.deepcopy(metadata);mutate(bad)
            with self.assertRaises(AssertionError):module.authenticate(bad,'zip',receipt)

    def test_source_atop_identity_is_exact_before_pixel_quantization(self):
        from fractions import Fraction as F
        for f in map(F,(0,.25,.5,.75,1)):
            for g in map(F,(0,.25,.5,.75,1)):
                for b in map(F,(0,.25,.5,.75,1)):
                    foreground=f*F(2,7);glow=g*F(5,7);background=b*F(1,7)
                    original=glow+(1-g)*(foreground+(1-f)*background)
                    moved=glow*f+foreground*(1-g)+(1-f)*(glow+(1-g)*background)
                    self.assertEqual(original,moved)
                    self.assertEqual(g*f+f*(1-g),f)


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




def assert_level_layout(test,level,width,height,core=512,gutter=2):
    import math
    from walk_hybrid_tiles import tile_layout
    test.assertEqual(level['columns'],math.ceil(math.ceil(width*level['density'])/core))
    test.assertEqual(level['rows'],math.ceil(math.ceil(height*level['density'])/core))
    expected=list(tile_layout(width,height,level['density'],core,gutter))
    test.assertEqual(len(level['tiles']),len(expected))
    for actual,wanted in zip(level['tiles'],expected):
        wanted.pop('_crop')
        test.assertEqual({key:actual[key] for key in wanted},wanted,
                         f"grid {level['density']}x row {wanted['row']} col {wanted['column']}")


def assert_level_seams(test,level,load,label,gutter=2):
    # One decoded tile plus one row of four-pixel bottom strips and one right
    # strip. Empty tiles participate too. Hidden RGB under alpha zero is not
    # visible data; all other RGBA values must match exactly.
    def edge(image,box,origin):
        result=image.crop(box).convert('RGBA')
        zero_alpha=result.getchannel('A').point(lambda alpha:255 if alpha==0 else 0)
        result.paste((0,0,0,0),mask=zero_alpha);zero_alpha.close()
        return (origin[0]+box[0],origin[1]+box[1],result)
    def compare(a,b,direction):
        ax,ay,ai=a;bx,by,bi=b
        x,y=max(ax,bx),max(ay,by)
        ex,ey=min(ax+ai.width,bx+bi.width),min(ay+ai.height,by+bi.height)
        test.assertGreater(ex,x);test.assertGreater(ey,y)
        with ai.crop((x-ax,y-ay,ex-ax,ey-ay)) as aa, bi.crop((x-bx,y-by,ex-bx,ey-by)) as bb:
            test.assertTrue(aa.tobytes()==bb.tobytes(),f'{label} {direction} seam at {x},{y}')
    above=[None]*level['columns'];right=None;counts={'horizontal':0,'vertical':0}
    try:
        for tile in level['tiles']:
            row,col=tile['row'],tile['column']
            if col==0 and right is not None:right[2].close();right=None
            image=load(tile)
            try:
                origin=(tile['core'][0]-tile['source'][0],tile['core'][1]-tile['source'][1])
                width,height=image.size;overlap=2*gutter
                if col:
                    left=edge(image,(0,0,min(overlap,width),height),origin)
                    try:compare(right,left,'horizontal')
                    finally:left[2].close()
                    counts['horizontal']+=1
                if row:
                    top=edge(image,(0,0,width,min(overlap,height)),origin)
                    try:compare(above[col],top,'vertical')
                    finally:top[2].close()
                    counts['vertical']+=1
                if right is not None:right[2].close()
                if above[col] is not None:above[col][2].close()
                right=edge(image,(max(0,width-overlap),0,width,height),origin)
                above[col]=edge(image,(0,max(0,height-overlap),width,height),origin)
            finally:image.close()
    finally:
        if right is not None:right[2].close()
        for bottom in above:
            if bottom is not None:bottom[2].close()
    test.assertEqual(counts,{'horizontal':level['rows']*(level['columns']-1),
                             'vertical':(level['rows']-1)*level['columns']})
    return counts





def assert_source_audit(test,catalog,audit,inputs,blobs,catalog_sha,summaries):
    import hashlib,math
    revision=hashlib.sha256(json.dumps(inputs,sort_keys=True).encode()).hexdigest()[:16]
    test.assertEqual(catalog['revision'],revision)
    test.assertEqual(audit['revision'],revision)
    test.assertEqual(audit['inputSha256'],inputs)
    test.assertEqual(audit['sourceBlobs'],blobs)
    test.assertEqual(audit['catalogSha256'],catalog_sha)
    test.assertIs(audit['productionLevelsComplete'],True)
    for key in ('core','gutter'):test.assertEqual(audit[key],catalog[key])
    for key in ('rendererVersion','cairoVersion','pillowVersion'):
        test.assertRegex(audit[key],r'^\d+\.\d+\.\d+$')
    test.assertEqual([{k:v for k,v in row.items() if k!='seconds'} for row in audit['layers']],summaries)
    for row in audit['layers']:
        test.assertTrue(math.isfinite(row['seconds']) and row['seconds']>=0)
    test.assertTrue(math.isfinite(audit['elapsedSeconds']))
    test.assertGreaterEqual(audit['elapsedSeconds']+.05,sum(row['seconds'] for row in audit['layers']))


class ManifestGateRegressionTest(unittest.TestCase):
    def test_all_seams_include_sparse_and_empty_neighbors(self):
        import sys
        from PIL import Image
        sys.path.insert(0,str(ROOT/'scripts'))
        from walk_hybrid_tiles import tile_layout
        self.assertTrue('assert_level_seams' in globals(),'bounded all-seam validator must exist')
        tiles=list(tile_layout(24,24,1,core=8))
        level={'rows':3,'columns':3,'tiles':tiles}
        calls=[]
        def load(tile):
            calls.append((tile['row'],tile['column']))
            color=(90,30,70,0) if (tile['row']+tile['column'])%2 else (0,0,0,0)
            return Image.new('RGBA',(tile['pixelWidth'],tile['pixelHeight']),color)
        counts=assert_level_seams(self,level,load,'transparent')
        self.assertEqual(counts,{'horizontal':6,'vertical':6})
        self.assertEqual(len(calls),9,'one decode per tile')
        small=list(tile_layout(17,17,1,core=8))
        self.assertEqual(assert_level_seams(self,{'rows':3,'columns':3,'tiles':small},load,'short last core'),counts)
        for bad_pixel,label in [((0,5),'horizontal'),((5,0),'vertical')]:
            def corrupt(tile):
                image=load(tile)
                if (tile['row'],tile['column'])==(2,2):image.putpixel(bad_pixel,(80,40,120,128))
                return image
            with self.assertRaisesRegex(AssertionError,label):
                assert_level_seams(self,level,corrupt,'sparse foreground')

    def test_layout_gate_rejects_duplicate_cells_and_missing_gutters(self):
        import sys
        sys.path.insert(0,str(ROOT/'scripts'))
        from walk_hybrid_tiles import tile_layout
        self.assertTrue('assert_level_layout' in globals(),'complete grid validator must exist')
        tiles=list(tile_layout(30,25.2,2,core=16))
        for tile in tiles:tile.pop('_crop')
        level={'density':2,'rows':4,'columns':4,'tiles':tiles}
        assert_level_layout(self,level,30,25.2,core=16,gutter=2)
        for field,value in [('row',0),('source',[0,0,16,16]),('pixelWidth',16),('core',[0,0,16,16])]:
            damaged=copy.deepcopy(level);damaged['tiles'][5][field]=value
            with self.assertRaises(AssertionError):
                assert_level_layout(self,damaged,30,25.2,core=16,gutter=2)



    def test_source_audit_rejects_stale_inputs_revision_and_totals(self):
        import hashlib
        self.assertTrue('assert_source_audit' in globals(),'source audit validator must exist')
        inputs={'script.py':'a'*64};blobs={'source':'b'*40}
        revision=hashlib.sha256(json.dumps(inputs,sort_keys=True).encode()).hexdigest()[:16]
        summary={'map':'test','layer':'base','density':16,'bytes':100,'tiles':1,'empty':2}
        catalog={'revision':revision,'core':512,'gutter':2}
        audit={'revision':revision,'inputSha256':inputs,'sourceBlobs':blobs,'catalogSha256':'c'*64,
               'rendererVersion':'2.60.0','cairoVersion':'1.18.4','pillowVersion':'11.3.0',
               'productionLevelsComplete':True,'core':512,'gutter':2,
               'layers':[dict(summary,seconds=1.2)],'elapsedSeconds':2}
        assert_source_audit(self,catalog,audit,inputs,blobs,'c'*64,[summary])
        for field,value in [('revision','old'),('inputSha256',{}),('catalogSha256','old'),
                            ('productionLevelsComplete',False),('rendererVersion',''),
                            ('layers',[dict(summary,bytes=99,seconds=1.2)])]:
            with self.subTest(field=field),self.assertRaises(AssertionError):
                assert_source_audit(self,catalog,dict(audit,**{field:value}),inputs,blobs,'c'*64,[summary])



class EvidenceCompositionTest(unittest.TestCase):
    def test_opaque_webp_core_composes_as_rgba_with_negative_crop_offset(self):
        import sys,tempfile
        from unittest.mock import patch
        from PIL import Image
        sys.path.insert(0,str(ROOT/'scripts'))
        import walk_hybrid_evidence as evidence
        with tempfile.TemporaryDirectory() as directory:
            folder=Path(directory);source=Image.new('RGB',(10,10),(40,80,120))
            source.putpixel((5,5),(100,140,180));source.save(folder/'tile.webp','WEBP',lossless=True)
            with Image.open(folder/'tile.webp') as encoded:self.assertEqual(encoded.mode,'RGB')
            tile={'asset':'tile.webp','source':[2,2,6,6],'core':[10,20,6,6],'dest':[10,20,6,6]}
            layer={'levels':[{'density':1,'tiles':[tile]}]}
            image=Image.new('RGBA',(3,3))
            try:
                with patch.object(evidence,'ROOT',folder):evidence.compose_raster(image,layer,1,[12,22,3,3])
            except ValueError as error:self.fail(f'opaque WebP must compose into RGBA: {error}')
            expected=source.crop((4,4,7,7)).convert('RGBA')
            self.assertEqual(image.tobytes(),expected.tobytes())




class LogicalExtentRepairTest(unittest.TestCase):
    def test_authored_extent_does_not_change_native_recording_viewport(self):
        import ctypes as C,struct,sys
        from unittest.mock import patch
        sys.path.insert(0,str(ROOT/'scripts'))
        import walk_hybrid_tiles as tiles
        original_bind=tiles.bind;seen={}
        def native32(value):return struct.unpack('f',struct.pack('f',value))[0]
        def bind(lib,name,result,args):
            function=original_bind(lib,name,result,args)
            if name=='rsvg_handle_get_intrinsic_size_in_pixels':
                def quantized(handle,w,h):
                    ok=function(handle,w,h)
                    for pointer in (w,h):
                        value=C.cast(pointer,C.POINTER(C.c_double));value[0]=native32(value[0])
                    return ok
                setattr(lib,name,quantized)
            elif name in ('cairo_recording_surface_create','rsvg_handle_render_document'):
                def captured(*values):
                    pointer=values[1 if name=='cairo_recording_surface_create' else 2]
                    rect=C.cast(pointer,C.POINTER(tiles.Rect)).contents
                    seen[name]=(rect.width,rect.height)
                    return function(*values)
                setattr(lib,name,captured)
            return function
        with patch.object(tiles,'bind',bind):
            renderer=tiles.Renderer(b'<svg xmlns="http://www.w3.org/2000/svg" width="123.4" height="56.7"><rect width="123.4" height="56.7" fill="red"/></svg>')
        try:
            self.assertEqual((renderer.width,renderer.height),(123.4,56.7),'tile layout must use authored extent')
            self.assertEqual(seen,{'cairo_recording_surface_create':(native32(123.4),native32(56.7)),
                                  'rsvg_handle_render_document':(native32(123.4),native32(56.7))})
            last=list(tiles.tile_layout(renderer.width,renderer.height,16))[-1]
            self.assertEqual(last['dest'][1]+last['dest'][3],56.7)
        finally:renderer.close()

    def repair_module(self):
        import importlib.util
        path=ROOT/'evidence/walkable-hybrid/repair_metadata.py'
        self.assertTrue(path.exists(),'reproducible metadata-only repair must exist')
        spec=importlib.util.spec_from_file_location('hybrid_metadata_repair',path)
        module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);return module

    def test_metadata_repair_rejects_pixel_geometry_and_original_provenance_changes(self):
        import struct,sys
        sys.path.insert(0,str(ROOT/'scripts'))
        from walk_hybrid_tiles import tile_layout
        repair=self.repair_module();height=40.2
        old_height=struct.unpack('f',struct.pack('f',height))[0]
        records=list(tile_layout(30,old_height,16))
        for tile in records:tile.pop('_crop')
        catalog={'maps':[{'id':'test','width':30,'height':height,'layers':[{'id':'base','levels':[
            {'density':16,'rows':2,'columns':1,'tiles':records}]}]}]}
        normalized,proof=repair.normalize_layout(catalog)
        last=normalized['maps'][0]['layers'][0]['levels'][0]['tiles'][-1]
        self.assertEqual(last['dest'][1]+last['dest'][3],height)
        self.assertEqual(proof['changedRecords'],1)
        self.assertEqual(proof['pixelRecordsVerified'],2)
        broken=copy.deepcopy(catalog)
        broken['maps'][0]['layers'][0]['levels'][0]['tiles'][0]['core'][2]-=1
        with self.assertRaises(AssertionError):repair.normalize_layout(broken)
        with self.assertRaises(AssertionError):repair.verify_original(b'altered catalog',b'altered audit')
        original={key:pair[0] for key,pair in repair.INPUT_CHANGES.items()}
        current={key:pair[1] for key,pair in repair.INPUT_CHANGES.items()}
        repair.verify_inputs(original,current)
        damaged=dict(current);damaged['scripts/walk_hybrid_tiles.py']='unexpected'
        with self.assertRaises(AssertionError):repair.verify_inputs(original,damaged)


class BundleManifestTest(unittest.TestCase):
    def test_complete_manifest_and_lossless_adjacent_gutters(self):
        import hashlib,io,sys
        from PIL import Image
        sys.path.insert(0,str(ROOT/'scripts'))
        from walk_hybrid_sources import load_maps,topology,legacy,BLOB37,CURVE_TOLERANCE
        path=ROOT/'assets/walkable_hybrid/catalog.json'
        self.assertTrue(path.exists(),'full hybrid catalog must be generated')
        catalog=json.loads(path.read_text());sources=load_maps()
        audit=json.loads((ROOT/'evidence/walkable-hybrid/source-audit.json').read_text())
        self.assertEqual(catalog['version'],1);self.assertEqual(catalog['core'],512);self.assertEqual(catalog['gutter'],2)
        self.assertEqual([m['id'] for m in catalog['maps']],[m.id for m in sources])
        declared={path}
        def checked_file(asset,sha):
            target=ROOT/asset
            self.assertTrue(target.is_relative_to(ROOT/'assets/walkable_hybrid'),asset)
            raw=target.read_bytes();self.assertEqual(hashlib.sha256(raw).hexdigest(),sha,asset)
            declared.add(target);return raw
        def decode_lossless(asset,sha,expected_size,expected_bytes=None):
            raw=checked_file(asset,sha)
            if expected_bytes is not None:self.assertEqual(len(raw),expected_bytes,asset+' bytes')
            self.assertEqual(raw[:4],b'RIFF');self.assertEqual(raw[8:12],b'WEBP')
            chunks=[];cursor=12
            self.assertEqual(int.from_bytes(raw[4:8],'little')+8,len(raw))
            while cursor<len(raw):
                self.assertLessEqual(cursor+8,len(raw))
                kind=raw[cursor:cursor+4];size=int.from_bytes(raw[cursor+4:cursor+8],'little')
                chunks.append(kind);cursor+=8+size+(size%2)
            self.assertEqual(cursor,len(raw));self.assertIn(b'VP8L',chunks,asset+' must be lossless')
            self.assertNotIn(b'VP8 ',chunks);self.assertNotIn(b'ANIM',chunks)
            with Image.open(io.BytesIO(raw)) as encoded:
                self.assertEqual(encoded.size,expected_size,asset)
                image=encoded.convert('RGBA')
            self.assertIsNotNone(image.getchannel('A').getbbox(),asset+' wholly transparent files must be omitted')
            return image
        graph=json.loads(checked_file(catalog['graph'],catalog['graphSha256']))
        self.assertEqual(graph,topology(sources[0].geometry))
        self.assertEqual(len(graph['nodes']),12);self.assertEqual(len(graph['routes']),17)
        self.assertEqual(len(graph['segments']),170)
        self.assertEqual(len({s[k] for s in graph['segments'] for k in ('from','to')}),165)
        panda=catalog['panda']
        self.assertEqual((panda['pixelWidth'],panda['pixelHeight']),(512,512))
        self.assertEqual((panda['width'],panda['height'],panda['foot']),(24.64,24.64,[12.32,21.56]))
        decode_lossless(panda['asset'],panda['sha256'],(512,512)).close()
        summaries=[];seam_totals={'horizontal':0,'vertical':0}
        for m,source in zip(catalog['maps'],sources):
            self.assertEqual(m['name'],source.name)
            geometry=json.loads(checked_file(m['geometry'],m['geometrySha256']))
            self.assertEqual(geometry,source.geometry,m['id']+' generated projection changed')
            self.assertEqual((m['width'],m['height']),(geometry['width'],geometry['height']))
            self.assertEqual(topology(geometry),graph)
            roads=json.loads(checked_file(m['roads'],m['roadsSha256']))
            self.assertEqual(roads['version'],1)
            self.assertEqual(len(roads['chunks']),len(source.roads['commands']))
            for chunk,command in zip(roads['chunks'],source.roads['commands']):
                raw=checked_file(chunk['asset'],chunk['sha256'])
                self.assertEqual(ET.tostring(ET.fromstring(raw)),ET.tostring(command['svg']))
                self.assertEqual(chunk['bounds'],command['bounds'])
                self.assertEqual(chunk['clipBounds'],command.get('clipBounds',False))
            self.assertEqual((m['previewPixelWidth'],m['previewPixelHeight']),(160,160))
            decode_lossless(m['preview'],m['previewSha256'],(160,160)).close()
            self.assertEqual([(layer['id'],layer['position']) for layer in m['layers']],
                             [(p,p) for p in ('base','decoration','foreground')])
            for layer in m['layers']:
                self.assertEqual([l['density'] for l in layer['levels']],[1,2,4,8,16])
                for level in layer['levels']:
                    assert_level_layout(self,level,m['width'],m['height'],catalog['core'],catalog['gutter'])
                    tiles=level['tiles']
                    if level['density']==16:
                        expected=(19504,17348) if m['id']=='alkony36' else (10240,23348)
                        self.assertEqual((tiles[-1]['core'][0]+tiles[-1]['core'][2],tiles[-1]['core'][1]+tiles[-1]['core'][3]),expected)
                    def load(tile):
                        size=(tile['pixelWidth'],tile['pixelHeight'])
                        if tile.get('empty'):
                            self.assertIs(tile['empty'],True)
                            for key in ('asset','sha256','bytes'):self.assertNotIn(key,tile)
                            return Image.new('RGBA',size)
                        self.assertNotIn('empty',tile)
                        wanted=f"assets/walkable_hybrid/{m['id']}/{layer['id']}/{level['density']}/r{tile['row']:03d}-c{tile['column']:03d}.webp"
                        self.assertEqual(tile['asset'],wanted)
                        return decode_lossless(tile['asset'],tile['sha256'],size,tile['bytes'])
                    counts=assert_level_seams(self,level,load,f"{m['id']}/{layer['id']}/{level['density']}",catalog['gutter'])
                    for key in seam_totals:seam_totals[key]+=counts[key]
                    summaries.append({'map':m['id'],'layer':layer['id'],'density':level['density'],
                                      'bytes':sum(t.get('bytes',0) for t in tiles),
                                      'tiles':sum(not t.get('empty',False) for t in tiles),
                                      'empty':sum(bool(t.get('empty')) for t in tiles)})
        self.assertEqual({p for p in path.parent.rglob('*') if p.is_file()},declared,'unlisted or missing bundled file')
        inputs=sorted((ROOT/'scripts').glob('*walk_hybrid*.py'))+[ROOT/'scripts/export_walkable_path.py',ROOT/'scripts/walk_vector_artwork.py']
        hashes={str(p.relative_to(ROOT)):hashlib.sha256(p.read_bytes()).hexdigest() for p in inputs}
        blobs={'alkony36':legacy.SVG_BLOB,'alkony37':BLOB37,'panda':'965042971152b4d03065751023a304b39cca776d'}
        assert_source_audit(self,catalog,audit,hashes,blobs,hashlib.sha256(path.read_bytes()).hexdigest(),summaries)
        if 'metadataDerivation' in audit:
            repair=LogicalExtentRepairTest.repair_module(self)
            original_catalog_raw=(ROOT/'evidence/walkable-hybrid/export-original-catalog.json').read_bytes()
            original_audit_raw=(ROOT/'evidence/walkable-hybrid/export-original-source-audit.json').read_bytes()
            repair.verify_original(original_catalog_raw,original_audit_raw)
            original_catalog=json.loads(original_catalog_raw);original_audit=json.loads(original_audit_raw)
            # The first receipt is immutable history. A later pixel correction
            # must prove that complete earlier derivation, then its own delta.
            if 'occlusionDerivation' in audit:
                prior_catalog_raw=(ROOT/'evidence/walkable-hybrid/occlusion-prior-catalog.json').read_bytes()
                prior_audit_raw=(ROOT/'evidence/walkable-hybrid/occlusion-prior-source-audit.json').read_bytes()
            else:prior_catalog_raw=path.read_bytes();prior_audit_raw=(ROOT/'evidence/walkable-hybrid/source-audit.json').read_bytes()
            prior_catalog=json.loads(prior_catalog_raw);prior_audit=json.loads(prior_audit_raw)
            repair.verify_inputs(original_audit['inputSha256'],prior_audit['inputSha256'])
            expected_catalog,proof=repair.normalize_layout(original_catalog)
            expected_catalog['revision']=prior_catalog['revision'];self.assertEqual(expected_catalog,prior_catalog)
            receipt=json.loads((ROOT/'evidence/walkable-hybrid/metadata-repair-receipt.json').read_text())
            derivation=prior_audit['metadataDerivation']
            self.assertEqual(proof,derivation['proof']);self.assertEqual(proof,receipt['proof'])
            self.assertEqual(derivation['repairScriptSha256'],hashlib.sha256((ROOT/'evidence/walkable-hybrid/repair_metadata.py').read_bytes()).hexdigest())
            self.assertEqual(receipt['newCatalogSha256'],hashlib.sha256(prior_catalog_raw).hexdigest())
            self.assertEqual(receipt['newAuditSha256'],hashlib.sha256(prior_audit_raw).hexdigest())
            expected_audit=dict(original_audit,revision=prior_catalog['revision'],inputSha256=prior_audit['inputSha256'],
                                catalogSha256=receipt['newCatalogSha256'],metadataDerivation=derivation)
            self.assertEqual(prior_audit,expected_audit,'original pixel producer facts changed')
            self.assertEqual(repair.inventory(original_catalog),repair.inventory(prior_catalog))
            if 'occlusionDerivation' in audit:
                patch=OcclusionPatchGateTest.patch_module()
                self.assertEqual(patch.sha(prior_catalog_raw),patch.PRIOR_CATALOG_SHA)
                self.assertEqual(patch.sha(prior_audit_raw),patch.PRIOR_AUDIT_SHA)
                change=audit['occlusionDerivation'];receipt=json.loads((ROOT/'evidence/walkable-hybrid/occlusion-repair-receipt.json').read_text())
                self.assertEqual(change,{k:v for k,v in receipt.items() if k not in ('newCatalogSha256','newAuditSha256','revision','inputSha256')})
                self.assertEqual(receipt['newCatalogSha256'],patch.sha(path.read_bytes()))
                self.assertEqual(receipt['newAuditSha256'],patch.sha((ROOT/'evidence/walkable-hybrid/source-audit.json').read_bytes()))
                self.assertEqual(receipt['revision'],catalog['revision']);self.assertEqual(receipt['inputSha256'],hashes)
                self.assertEqual(change['patchScriptSha256'],patch.sha((ROOT/'evidence/walkable-hybrid/patch-occlusion.py').read_bytes()))
                self.assertEqual(change['rendererVersions'],patch.VERSIONS)
                metadata=json.loads((ROOT/'evidence/walkable-hybrid/occlusion-artifact-metadata.json').read_text())
                imported=json.loads((ROOT/'evidence/walkable-hybrid/occlusion-artifact-receipt.json').read_text())
                self.assertEqual(metadata['workflow_run']['head_sha'],change['producerCommit'])
                self.assertEqual(str(metadata['workflow_run']['id']),str(change['producerRunId']))
                self.assertEqual(metadata['digest'],'sha256:'+imported['downloadedZipSha256'])
                self.assertEqual(metadata['id'],imported['artifactId'])
                self.assertEqual(imported['catalogSha256'],patch.sha(path.read_bytes()))
                self.assertEqual(imported['revision'],catalog['revision'])
                self.assertIs(imported['currentInputsVerified'],True);self.assertIs(imported['changedPixelScopesVerified'],True)
                self.assertEqual(change['bounds'],patch.correction_bounds(sources[1]))
                old_inventory=repair.inventory(prior_catalog);new_inventory=repair.inventory(catalog)
                patch.verify_delta(prior_catalog,catalog,old_inventory,new_inventory,change['changedFiles'])
                unchanged={k:v for k,v in sorted(new_inventory.items()) if old_inventory.get(k)==v}
                self.assertEqual(change['unchangedFiles'],len(unchanged))
                self.assertEqual(change['unchangedInventorySha256'],patch.sha(patch.encoded(unchanged)))
                self.assertEqual(change['proof']['verifiedOriginalFiles'],len(old_inventory))
                self.assertEqual(change['proof']['layoutRecords'],9072)
                self.assertEqual(change['proof']['renderedBands'],sum(len(x['rows']) for x in change['proof']['levels']))
                self.assertEqual(len(change['proof']['levels']),10)
                self.assertGreater(change['proof']['outsideBoundsPixelsVerified'],0)
                self.assertGreater(change['proof']['oldCoreBytesVerified'],0)
                import copy
                expected=copy.deepcopy(prior_audit)
                expected.update(revision=catalog['revision'],inputSha256=hashes,catalogSha256=patch.sha(path.read_bytes()),
                                elapsedSeconds=round(prior_audit['elapsedSeconds']+change['elapsedSeconds'],3),occlusionDerivation=change)
                for summary in expected['layers']:
                    current=next(x for x in summaries if (x['map'],x['layer'],x['density'])==(summary['map'],summary['layer'],summary['density']))
                    for key in ('bytes','tiles','empty'):summary[key]=current[key]
                    if summary['map']=='alkony37' and summary['layer'] in ('decoration','foreground'):
                        level=next(x for x in change['proof']['levels'] if (x['plane'],x['density'])==(summary['layer'],summary['density']))
                        summary['seconds']=round(summary['seconds']+level['seconds'],3)
                self.assertEqual(audit,expected,'unexplained producer facts changed')
                for row in change['changedFiles']:
                    asset=row['asset'];parts=Path(asset).parts;plane=parts[3];density=int(parts[4]);name=parts[5]
                    level=next(x for l in catalog['maps'][1]['layers'] if l['id']==plane for x in l['levels'] if x['density']==density)
                    rr,cc=int(name[1:4]),int(name[6:9]);tile=level['tiles'][rr*level['columns']+cc]
                    size=(tile['pixelWidth'],tile['pixelHeight'])
                    if row['oldSha256']:
                        oldraw=(ROOT/'evidence/walkable-hybrid/occlusion-original-tiles'/asset).read_bytes()
                        self.assertEqual(patch.sha(oldraw),row['oldSha256'])
                        with Image.open(io.BytesIO(oldraw)) as im:old=im.convert('RGBA')
                    else:old=Image.new('RGBA',size)
                    if row['newSha256']:
                        with Image.open(ROOT/asset) as im:new=im.convert('RGBA')
                    else:new=Image.new('RGBA',size)
                    origin=(tile['core'][0]-tile['source'][0],tile['core'][1]-tile['source'][1])
                    patch.verify_pixel_scope(old,new,change['bounds'][plane],density,origin)
                    old.close();new.close()
        self.assertEqual(len(summaries),30)
        self.assertEqual(audit['curveToleranceWorld'],CURVE_TOLERANCE)
        self.assertEqual(audit['maximumCurveErrorPxAt16'],CURVE_TOLERANCE*16)
        self.assertLessEqual(audit['maximumCurveErrorPxAt16'],.25)
        self.assertEqual(audit['maximumRasterBlockPixels'],[19504,516])
        print(f"Verified {len(declared)} files, {len(summaries)} levels, "
              f"{seam_totals['horizontal']} horizontal + {seam_totals['vertical']} vertical RGBA seams",flush=True)

if __name__=='__main__':unittest.main()
