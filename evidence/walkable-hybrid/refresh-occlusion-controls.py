"""Reuse unchanged direct-source controls; render only the new rail/station crop."""
import argparse,ctypes as C,hashlib,json,math,sys
from pathlib import Path
import xml.etree.ElementTree as ET
import PIL
from PIL import Image,ImageChops,ImageStat
ROOT=Path(__file__).resolve().parents[2];sys.path.insert(0,str(ROOT/'scripts'))
from walk_hybrid_sources import load_maps,BLOB37
from walk_hybrid_tiles import Renderer
from walk_hybrid_evidence import compose_hybrid
OUT=ROOT/'evidence/walkable-hybrid/source-controls'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
parser=argparse.ArgumentParser();parser.add_argument('--sources',action='store_true');parser.add_argument('--compose',action='store_true');args=parser.parse_args()
prior=ROOT/'evidence/walkable-hybrid/occlusion-prior-comparison-audit.json'
if not prior.exists():prior.write_bytes((OUT/'comparison-audit.json').read_bytes())
for view in json.loads(prior.read_text())['views']:assert sha(ROOT/view['source'])==view['sha256'],'existing direct source changed'
m=load_maps()[1]
if args.sources:
 renderer=Renderer(ET.tostring(m.original));renderer.cairo.cairo_version_string.restype=C.c_char_p
 versions={'librsvg':'.'.join(str(C.c_uint.in_dll(renderer.rsvg,'rsvg_'+part+'_version').value) for part in ('major','minor','micro')),'cairo':renderer.cairo.cairo_version_string().decode(),'pillow':PIL.__version__}
 views=[];rect=[178,1090,90,90]
 try:
  for density in (12,16):
   image=renderer.render(rect[0]*density,rect[1]*density,90*density,90*density,density)
   target=OUT/f'alkony37-rail-lamp-station-{density}x-source.png';image.save(target);image.close()
   views.append({'map':'alkony37','view':'rail-lamp-station','rect':rect,'density':density,'source':str(target.relative_to(ROOT)),'sha256':sha(target)})
   print(target.name,flush=True)
 finally:renderer.close()
 record={'kind':'Direct original source control of repaired glow/rail/station ordering; not a runtime pixel producer',
         'sourceBlob':BLOB37,'rendererVersions':versions,'generatorSha256':sha(Path(__file__)),
         'command':'python3 evidence/walkable-hybrid/refresh-occlusion-controls.py --sources','views':views}
 (OUT/'occlusion-views.json').write_text(json.dumps(record,indent=2)+'\n')
if args.compose:
 catalog=json.loads((ROOT/'assets/walkable_hybrid/catalog.json').read_text());entry=catalog['maps'][1]
 views=json.loads((OUT/'views.json').read_text());extra=json.loads((OUT/'occlusion-views.json').read_text())
 for view in views['views']+extra['views']:
  if view['map']!='alkony37' or view['view'] not in ('overview','road-forest','rail-lamp-station') or view['density'] not in (1,16):continue
  with Image.open(ROOT/view['source']) as im:source=im.convert('RGBA')
  hybrid=compose_hybrid(entry,m,view['rect'],view['density'])
  target=ROOT/view['source'];hybrid.save(target.with_name(target.name.replace('-source.png','-hybrid.png')))
  difference=ImageChops.difference(source,hybrid);difference.convert('RGB').save(target.with_name(target.name.replace('-source.png','-difference.png')))
  view.update(maxChannelDifference=max(high for low,high in difference.getextrema()),meanChannelDifference=ImageStat.Stat(difference.convert('RGB')).mean)
  print(json.dumps({'view':view['view'],'density':view['density'],'maxRgba':[high for low,high in difference.getextrema()]}),flush=True)
 views['catalogRevision']=catalog['revision'];views['occlusionRefreshScriptSha256']=sha(Path(__file__))
 (OUT/'views.json').write_text(json.dumps(views,ensure_ascii=False,indent=2)+'\n')
 extra['catalogRevision']=catalog['revision'];(OUT/'occlusion-views.json').write_text(json.dumps(extra,indent=2)+'\n')
