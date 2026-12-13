#!/usr/bin/env python3
"""Rebuild the two-map offline hybrid catalog from the pinned layered sources.

Ubuntu/proot: python3 scripts/export_walk_hybrid.py
--data-only prepares graph/projections/roads for focused domain tests.
--levels 1 is a measured export pilot; production requires 1,2,4,8,16.
"""
import argparse
import hashlib
import json
from pathlib import Path
import time
import xml.etree.ElementTree as ET
from walk_hybrid_sources import ROOT,load_maps,topology,legacy,BLOB37,CURVE_TOLERANCE

OUTPUT=ROOT/'assets/walkable_hybrid'
EVIDENCE=ROOT/'evidence/walkable-hybrid'
PREFIX='assets/walkable_hybrid'


def write_json(path,value):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(value,ensure_ascii=False,separators=(',',':'))+'\n')


def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-only',action='store_true')
    parser.add_argument('--levels',default='1,2,4,8,16')
    args=parser.parse_args();start=time.monotonic()
    maps=load_maps();OUTPUT.mkdir(parents=True,exist_ok=True);EVIDENCE.mkdir(parents=True,exist_ok=True)
    inputs=sorted((ROOT/'scripts').glob('*walk_hybrid*.py'))+[ROOT/'scripts/export_walkable_path.py',ROOT/'scripts/walk_vector_artwork.py']
    input_hashes={str(p.relative_to(ROOT)):digest(p) for p in inputs}
    revision=hashlib.sha256(json.dumps(input_hashes,sort_keys=True).encode()).hexdigest()[:16]
    catalog={'version':1,'revision':revision,'graph':PREFIX+'/graph.json','core':512,'gutter':2,
             'panda':{'asset':PREFIX+'/panda.webp','pixelWidth':512,'pixelHeight':512,'width':24.64,'height':24.64,'foot':[12.32,21.56]},'maps':[]}
    write_json(OUTPUT/'graph.json',topology(maps[0].geometry))
    catalog['graphSha256']=digest(OUTPUT/'graph.json')
    for m in maps:
        folder=OUTPUT/m.id;folder.mkdir(parents=True,exist_ok=True)
        write_json(folder/'geometry.json',m.geometry)
        chunks=[];roadfolder=folder/'roads';roadfolder.mkdir(exist_ok=True)
        for i,command in enumerate(m.roads['commands']):
            target=roadfolder/f'{i:03d}.svg'
            ET.ElementTree(command['svg']).write(target,encoding='utf-8',xml_declaration=True)
            chunks.append({'asset':f'{PREFIX}/{m.id}/roads/{i:03d}.svg','bounds':command['bounds'],'clipBounds':command.get('clipBounds',False),'sha256':digest(target)})
        for stale in roadfolder.glob('*.svg'):
            if int(stale.stem)>=len(chunks):stale.unlink()
        write_json(folder/'roads.json',{'version':1,'chunks':chunks})
        catalog['maps'].append({'id':m.id,'name':m.name,'preview':f'{PREFIX}/{m.id}/preview.webp',
                                'previewPixelWidth':160,'previewPixelHeight':160,
                                'geometry':f'{PREFIX}/{m.id}/geometry.json','roads':f'{PREFIX}/{m.id}/roads.json',
                                'geometrySha256':digest(folder/'geometry.json'),'roadsSha256':digest(folder/'roads.json'),
                                'width':m.geometry['width'],'height':m.geometry['height'],'layers':[]})
    if args.data_only:
        print('Graph, exact projections and vector road chunks exported. Tiles not requested.');return
    from walk_hybrid_tiles import Renderer,write_level
    from walk_hybrid_gutters import normalize_gutters
    import PIL
    import ctypes as C
    densities=[int(d) for d in args.levels.split(',')]
    if any(d not in (1,2,4,8,16) for d in densities):raise ValueError('unsupported density')
    panda=Renderer((ROOT/'assets/walkable_path/panda.svg').read_bytes())
    panda.render(0,0,512,512,4).save(OUTPUT/'panda.webp','WEBP',lossless=True,method=4,exact=True);panda.close()
    catalog['panda']['sha256']=digest(OUTPUT/'panda.webp')
    panda.cairo.cairo_version_string.restype=C.c_char_p
    renderer_versions={'librsvg':'.'.join(str(C.c_uint.in_dll(panda.rsvg,'rsvg_'+part+'_version').value) for part in ('major','minor','micro')),
                       'cairo':panda.cairo.cairo_version_string().decode(),'pillow':PIL.__version__}
    renderer_fingerprint=json.dumps(renderer_versions,sort_keys=True).encode()
    summaries=[]
    for m,entry in zip(maps,catalog['maps']):
        preview=Renderer(ET.tostring(m.original))
        x,y,w,h=m.thumbnail
        preview.render(round(x*160/w),round(y*160/h),160,160,160/w).save(OUTPUT/m.id/'preview.webp','WEBP',lossless=True,method=4,exact=True)
        preview.close()
        entry['previewSha256']=digest(OUTPUT/m.id/'preview.webp')
        for position,plane in m.planes.items():
            renderer=Renderer(ET.tostring(plane));layer={'id':position,'position':position,'levels':[]}
            for density in densities:
                before=time.monotonic();folder=OUTPUT/m.id/position/str(density)
                fingerprint=hashlib.sha256(ET.tostring(plane)+(ROOT/'scripts/walk_hybrid_tiles.py').read_bytes()+renderer_fingerprint+str(density).encode()).hexdigest()
                checkpoint=EVIDENCE/'export-checkpoints'/f'{m.id}-{position}-{density}.json'
                saved=json.loads(checkpoint.read_text()) if checkpoint.exists() else None
                if saved and saved['fingerprint']==fingerprint and all(t.get('empty') or ((ROOT/t['asset']).exists() and digest(ROOT/t['asset'])==t['sha256']) for t in saved['level']['tiles']):
                    level=saved['level']
                else:
                    level=write_level(renderer,folder,f'{PREFIX}/{m.id}/{position}/{density}',density)
                    saved=None
                gutter_fingerprint=digest(ROOT/'scripts/walk_hybrid_gutters.py')
                if not saved or saved.get('gutterFingerprint')!=gutter_fingerprint:
                    normalize_gutters(level,folder,f'{PREFIX}/{m.id}/{position}/{density}')
                    write_json(checkpoint,{'fingerprint':fingerprint,'gutterFingerprint':gutter_fingerprint,'level':level})
                layer['levels'].append(level)
                size=sum(t.get('bytes',0) for t in level['tiles']);count=sum(not t.get('empty',False) for t in level['tiles'])
                elapsed=time.monotonic()-before
                summaries.append({'map':m.id,'layer':position,'density':density,'bytes':size,'tiles':count,'empty':len(level['tiles'])-count,'seconds':round(elapsed,3)})
                print(f'{m.id} {position} {density}x: {count} tiles, {size/1048576:.2f} MiB, {elapsed:.1f}s',flush=True)
            renderer.close();entry['layers'].append(layer)
    write_json(OUTPUT/'catalog.json',catalog)
    renderer.cairo.cairo_version_string.restype=C.c_char_p
    audit={'sourceBlobs':{'alkony36':legacy.SVG_BLOB,'alkony37':BLOB37,'panda':'965042971152b4d03065751023a304b39cca776d'},
           'revision':revision,'inputSha256':input_hashes,'catalogSha256':digest(OUTPUT/'catalog.json'),'renderer':'librsvg via Cairo, installed Ubuntu shared libraries',
           'rendererVersion':renderer_versions['librsvg'],
           'cairoVersion':renderer_versions['cairo'],'pillowVersion':renderer_versions['pillow'],'curveToleranceWorld':CURVE_TOLERANCE,'maximumCurveErrorPxAt16':CURVE_TOLERANCE*16,
           'gutterProvenance':'Each core pixel unchanged; vertical gutters copied from neighboring authoritative cores, including corners. Cairo independent band replay RGB rounding is 1–3 levels; alpha unchanged.',
           'core':512,'gutter':2,'maximumRasterBlockPixels':[19504,516],
           'layers':summaries,'elapsedSeconds':round(time.monotonic()-start,3),'productionLevelsComplete':densities==[1,2,4,8,16]}
    write_json(EVIDENCE/'source-audit.json',audit)
    print(f'Catalog {revision}, total {sum(s["bytes"] for s in summaries)/1048576:.2f} MiB, elapsed {time.monotonic()-start:.1f}s',flush=True)

if __name__=='__main__':main()
