"""Bounded source-order/alpha proof; writes evidence only, never runtime assets."""
import argparse,copy,ctypes as C,hashlib,json,sys,time
import PIL
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2];sys.path.insert(0,str(ROOT/'scripts'))
import walk_hybrid_sources as h
from walk_hybrid_tiles import Renderer,tile_layout
from PIL import Image,ImageChops
parser=argparse.ArgumentParser();parser.add_argument('--full-purple',action='store_true');args=parser.parse_args()
m=h.load_maps()[1];es=h.legacy.index_svg(m.original)
solid=h.document_like(m.original);reference=h.document_like(m.original);behind=h.document_like(m.original);stations=h.document_like(m.original)
boxes=[]
for key,start in [('viaduct',147),('timber-crossing',65)]:
 g=es[key];r=h.ET.SubElement(reference,g.tag,g.attrib);s=h.ET.SubElement(solid,g.tag,g.attrib);b=h.ET.SubElement(behind,g.tag,g.attrib)
 for index,child in list(enumerate(g))[start:]:
  r.append(copy.deepcopy(child));c=copy.deepcopy(child)
  if len(c)==7:
   lamp=h.ET.SubElement(b,c.tag,c.attrib)
   for i in (4,5):lamp.append(copy.deepcopy(c[i]))
   for i in (5,4):c.remove(c[i])
   import re
   tx,ty=map(float,re.search(r'translate\(([^ ]+) ([^)]+)\)',child.get('transform')).groups())
   x,y=tx*.64,(ty-6*.74)*.64;radius=36.3*.74*.64
   boxes.append({'lamp':f'{key}:{index}','rect':[x-radius,y-radius,2*radius,2*radius]})
  s.append(c)
after=False
for child in m.original:
 if child.get('id')=='tracks':after=True;continue
 if after and child.get('id')!='atmosphere':
  for root in (reference,behind,stations):root.append(copy.deepcopy(child))
field=h.legacy.index_svg(stations)['basalt-field']
field.remove(next(n for n in field if n.get('fill')=='url(#purple)'))
boxes.append({'lamp':'basalt-field:purple','rect':[203.52,547.2,192,138.24]})
front=copy.deepcopy(m.planes['foreground']);front.remove(h.legacy.index_svg(front)['atmosphere'])
renderers={name:Renderer(h.ET.tostring(root)) for name,root in [('solid',solid),('stations',stations),('reference',reference),('behind',behind),('front',front)]}
results=[]
try:
 for name,rect,density in [('whole',[0,0,640,1459.2],1)]+[(box['lamp'],box['rect'] if box['lamp']!='basalt-field:purple' or args.full_purple else [280,540,80,30],16) for box in boxes]:
  import math
  x,y,w,hh=rect;args=(math.floor(x*density),math.floor(y*density),math.ceil(w*density),math.ceil(hh*density),density)
  ims={k:r.render(*args) for k,r in renderers.items()}
  overlap=ImageChops.multiply(ims['solid'].getchannel('A').point(lambda a:255 if a else 0),ims['stations'].getchannel('A').point(lambda a:255 if a else 0))
  actual=ims['behind'].copy();actual.alpha_composite(ims['front'])
  diff=ImageChops.difference(actual.convert('RGBa'),ims['reference'].convert('RGBa'))
  result={'view':name,'rect':rect,'density':density,'solidStationOverlapPixels':sum(n for v,n in enumerate(overlap.histogram()) if v),
          'premultipliedMax':max(hi for lo,hi in diff.getextrema()),'diffExtrema':diff.getextrema(),'overlapBounds':overlap.getbbox(), 'overlapMax':overlap.getextrema()[1]}
  for channel in range(4):
   high=diff.getextrema()[channel][1]
   mask=diff.getchannel(channel).point(lambda v:255 if v==high else 0)
   box=mask.getbbox()
   if high and box:
    px,py=box[:2];result.setdefault('maxPixelExamples',[]).append({'channel':channel,'world':[(args[0]+px)/density,(args[1]+py)/density],'actual':actual.getpixel((px,py)),'expected':ims['reference'].getpixel((px,py)),'F':ims['front'].getpixel((px,py)),'B':ims['behind'].getpixel((px,py))})
  print(json.dumps(result),flush=True);results.append(result)
  if name=='timber-crossing:80':
   for suffix,im in [('original',ims['reference']),('corrected',actual),('difference',diff.convert('RGBA'))]:im.save(ROOT/f'evidence/walkable-hybrid/occlusion-{suffix}.png')
finally:
 for renderer in renderers.values():renderer.close()
counts=[]
for density in (1,2,4,8,16):
 tiles=list(tile_layout(640,1459.2,density));affected=[]
 for tile in tiles:
  x,y,ex,ey=tile['_crop']
  if any(x<(bx+bw)*density+2 and ex>bx*density-2 and y<(by+bh)*density+2 and ey>by*density-2 for bx,by,bw,bh in [b['rect'] for b in boxes]):affected.append(tile)
 counts.append({'density':density,'tileCountPerPlane':len(affected),'rows':sorted({t['row'] for t in affected}),'rowColumn':[[t['row'],t['column']] for t in affected]})
sample=next(iter(renderers.values()));sample.cairo.cairo_version_string.restype=C.c_char_p
versions={'librsvg':'.'.join(str(C.c_uint.in_dll(sample.rsvg,'rsvg_'+part+'_version').value) for part in ('major','minor','micro')),'cairo':sample.cairo.cairo_version_string().decode(),'pillow':PIL.__version__}
report={'rendererVersions':versions,'scriptSha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'sourceContexts':'root/tracks/bridge/lamp have no opacity/style/filter/mask/clip','views':results,'glowBounds':boxes,'affected':counts}
(ROOT/'evidence/walkable-hybrid/occlusion-proof.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(counts),flush=True)
assert all(v['solidStationOverlapPixels']==0 for v in results),'solid rails overlap later stations: requires further split'
assert max(v['premultipliedMax'] for v in results)<=3,'source order exceeds 8-bit stage rounding bound'
