#!/usr/bin/env python3
"""Direct-source controls and independent tile/road composition comparisons.

These are offline export controls, not Flutter screenshots or phone evidence.
The JSON sidecar records exact world rectangles and physical sampling densities.
Run after export: python3 scripts/walk_hybrid_evidence.py
"""
import argparse
import copy
import json
import math
from pathlib import Path
import xml.etree.ElementTree as ET
from PIL import Image,ImageChops,ImageStat
from walk_hybrid_sources import ROOT,load_maps,SVG
from walk_hybrid_tiles import Renderer

OUT=ROOT/'evidence/walkable-hybrid/source-controls'


def intersects(a,b):
    return a[0]<b[0]+b[2] and a[0]+a[2]>b[0] and a[1]<b[1]+b[3] and a[1]+a[3]>b[1]


def compose_raster(image,layer,density,rect):
    level=next(level for level in layer['levels'] if level['density']==density)
    ox,oy=round(rect[0]*density),round(rect[1]*density)
    for tile in level['tiles']:
        if tile.get('empty') or not intersects(tile['dest'],rect):continue
        with Image.open(ROOT/tile['asset']) as source:
            x,y,w,h=tile['source']
            core=source.crop((x,y,x+math.ceil(w),y+math.ceil(h))).convert('RGBA')
            image.alpha_composite(core,(tile['core'][0]-ox,tile['core'][1]-oy))


def compose_hybrid(entry,map_source,rect,density):
    width,height=math.ceil(rect[2]*density),math.ceil(rect[3]*density)
    result=Image.new('RGBA',(width,height))
    layers={layer['position']:layer for layer in entry['layers']}
    compose_raster(result,layers['base'],density,rect)
    roads=json.loads((ROOT/entry['roads']).read_text())
    for chunk in roads['chunks']:
        if not intersects(chunk['bounds'],rect):continue
        r=Renderer((ROOT/chunk['asset']).read_bytes())
        part=r.render(round(rect[0]*density),round(rect[1]*density),width,height,density);r.close()
        if chunk.get('clipBounds'):
            bx,by,bw,bh=chunk['bounds'];x=max(0,round((bx-rect[0])*density));y=max(0,round((by-rect[1])*density))
            ex=min(width,round((bx+bw-rect[0])*density));ey=min(height,round((by+bh-rect[1])*density))
            clipped=part.crop((x,y,ex,ey));result.alpha_composite(clipped,(x,y))
        else:result.alpha_composite(part)
    compose_raster(result,layers['decoration'],density,rect)
    compose_raster(result,layers['foreground'],density,rect)
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--sources-only',action='store_true');args=parser.parse_args()
    catalog=json.loads((ROOT/'assets/walkable_hybrid/catalog.json').read_text())
    maps=load_maps();OUT.mkdir(parents=True,exist_ok=True);records=[]
    for m,entry in zip(maps,catalog['maps']):
        canonical=copy.deepcopy(m.original)
        if m.id=='alkony36':
            for child in m.planes['foreground']:
                if child.tag!=SVG+'defs':canonical.append(copy.deepcopy(child))
        renderer=Renderer(ET.tostring(canonical))
        views=[('overview',[0,0,m.geometry['width'],m.geometry['height']],1)]
        # Same world crop at 4x camera / DPR 3 and 4: native detail, no upsampling.
        for name,node in [('windows','vampirkastely'),('rings','obszervatorium'),('road-forest','viharkertesz')]:
            x,y=m.geometry['nodes'][node]
            rect=[max(0,math.floor(x-45)),max(0,math.floor(y-75)),90,90]
            for density in (12,16):views.append((name,rect,density))
        for name,rect,density in views:
            width,height=math.ceil(rect[2]*density),math.ceil(rect[3]*density)
            image=renderer.render(round(rect[0]*density),round(rect[1]*density),width,height,density)
            stem=f'{m.id}-{name}-{density}x';target=OUT/(stem+'-source.png');image.save(target)
            record={'map':m.id,'view':name,'rect':rect,'density':density,'source':str(target.relative_to(ROOT))}
            if not args.sources_only and density in (1,16):
                hybrid=compose_hybrid(entry,m,rect,density);hybrid.save(OUT/(stem+'-hybrid.png'))
                difference=ImageChops.difference(image,hybrid).convert('RGB');stats=ImageStat.Stat(difference)
                record.update(maxChannelDifference=max(high for low,high in difference.getextrema()),meanChannelDifference=stats.mean)
                if difference.getbbox():difference.save(OUT/(stem+'-difference.png'))
            records.append(record);print(stem,flush=True)
        renderer.close()
    (OUT/'views.json').write_text(json.dumps({'catalogRevision':catalog['revision'],'kind':'offline source control, not app capture','views':records},ensure_ascii=False,indent=2)+'\n')

if __name__=='__main__':main()
