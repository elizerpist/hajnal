#!/usr/bin/env python3
"""Bounded cloud pixel correction; never runs the full exporter.

Input is the authenticated cc394 artifact extracted with its repository paths.
Only full-width bands intersecting the declared glows are replayed, with exactly
original sample coordinates. Output is a small delta artifact, not a full copy.
"""
import argparse,copy,ctypes as C,hashlib,importlib.util,json,math,os,shutil,subprocess,sys,time,types
from pathlib import Path
import xml.etree.ElementTree as ET
from PIL import Image,ImageChops,ImageDraw
import PIL
ROOT=Path(__file__).resolve().parents[2];sys.path.insert(0,str(ROOT/'scripts'))
import walk_hybrid_sources as sources
from walk_hybrid_tiles import Renderer,tile_layout
from walk_hybrid_gutters import normalize_gutters
EVIDENCE=ROOT/'evidence/walkable-hybrid'
BASE_COMMIT='cc3948e3cbc5fa2382bfab43984b9ac7bd56772b'
PRIOR_CATALOG_SHA='5666a76304716fe90c59f76876e7a03d67e1c0d3e0ecc7d373d23cbc0b3c8d53'
PRIOR_AUDIT_SHA='b21025b36df30e61ef448fe5fdddc57feec86ca422142223ae9cc167b2cbb463'
VERSIONS={'librsvg':'2.58.0','cairo':'1.18.0','pillow':'10.2.0'}

def sha(raw):return hashlib.sha256(raw).hexdigest()
def encoded(value):return (json.dumps(value,ensure_ascii=False,separators=(',',':'))+'\n').encode()
def write(path,value):path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(encoded(value))
def inputs():
 paths=sorted((ROOT/'scripts').glob('*walk_hybrid*.py'))+[ROOT/'scripts/export_walkable_path.py',ROOT/'scripts/walk_vector_artwork.py']
 return {str(p.relative_to(ROOT)):sha(p.read_bytes()) for p in paths}
def inventory(catalog,base):
 result={catalog['graph']:catalog['graphSha256'],catalog['panda']['asset']:catalog['panda']['sha256']}
 for m in catalog['maps']:
  for key in ('geometry','roads','preview'):result[m[key]]=m[key+'Sha256']
  for chunk in json.loads((base/m['roads']).read_text())['chunks']:result[chunk['asset']]=chunk['sha256']
  for layer in m['layers']:
   for level in layer['levels']:
    for t in level['tiles']:
     if not t.get('empty'):result[t['asset']]=t['sha256']
 return result

def correction_bounds(m):
 result=[]
 for marker in m.planes['foreground']:
  if marker.get('data-hybrid-composite')!='atop':continue
  ref=marker.get('data-hybrid-source')
  if ref=='basalt-field:purple':result.append([203.52,547.2,192,138.24]);continue
  if not ref.endswith(':4'):continue
  import re
  x,y=map(float,re.fullmatch(r'translate\(([^ ]+) ([^)]+)\) rotate\(0\) scale\(0.74\)',marker[0].get('transform')).groups())
  radius=36.3*.74*.64;result.append([x*.64-radius,(y-6*.74)*.64-radius,2*radius,2*radius])
 assert len(result)==5
 return {'decoration':result[:4],'foreground':result}

def intersects(crop,bounds,density,pad=2):
 x,y,ex,ey=crop
 return any(x<(bx+bw)*density+pad and ex>bx*density-pad and y<(by+bh)*density+pad and ey>by*density-pad for bx,by,bw,bh in bounds)
def canonical(image):
 image=image.convert('RGBA');image.paste((0,0,0,0),mask=image.getchannel('A').point(lambda a:255 if a==0 else 0));return image

def verify_pixel_scope(old_image,new_image,bounds,density,origin):
 assert old_image.size==new_image.size,'pixel size changed'
 difference=ImageChops.difference(canonical(old_image),canonical(new_image))
 mask=Image.new('L',old_image.size,255);draw=ImageDraw.Draw(mask);ox,oy=origin
 for bx,by,bw,bh in bounds:
  draw.rectangle((math.floor(bx*density)-ox-2,math.floor(by*density)-oy-2,
                  math.ceil((bx+bw)*density)-ox+2,math.ceil((by+bh)*density)-oy+2),fill=0)
 for channel in difference.split():
  assert ImageChops.multiply(channel,mask).getbbox() is None,'pixel changed outside correction bounds'
 return mask.histogram()[255]

def verify_delta(before,after,old_inventory,new_inventory,changed):
 a,b=copy.deepcopy(before),copy.deepcopy(after);b['revision']=a['revision'];bounds=correction_bounds(sources.load_maps()[1])
 allowed={row['asset']:row for row in changed}
 assert len(allowed)==len(changed),'duplicate changed file'
 for ma,mb in zip(a['maps'],b['maps']):
  for la,lb in zip(ma['layers'],mb['layers']):
   for va,vb in zip(la['levels'],lb['levels']):
    for ta,tb in zip(va['tiles'],vb['tiles']):
     # Runtime geometry and grid cannot change in a pixel-only correction.
     for key in ('row','column','core','pixelWidth','pixelHeight','source','dest'):assert ta[key]==tb[key],f'pixel geometry changed: {key}'
     asset=f"assets/walkable_hybrid/{ma['id']}/{la['id']}/{va['density']}/r{ta['row']:03d}-c{ta['column']:03d}.webp"
     if ta!=tb:
      assert ma['id']=='alkony37' and la['id'] in ('decoration','foreground'),'unapproved plane changed'
      assert asset in allowed,'unrecorded tile change'
      boxes=bounds[la['id']]
      x,y=ta['core'][:2];sx,sy=ta['source'][:2]
      assert intersects([x-sx,y-sy,x-sx+ta['pixelWidth'],y-sy+ta['pixelHeight']],boxes,va['density']), 'changed tile outside bounds'
      tb.clear();tb.update(ta)
 assert a==b,'non-tile metadata changed'
 actual={asset for asset in old_inventory.keys()|new_inventory.keys() if old_inventory.get(asset)!=new_inventory.get(asset)}
 assert actual==set(allowed),'changed inventory mismatch'
 for asset,row in allowed.items():
  assert (row['oldSha256'],row['newSha256'])==(old_inventory.get(asset),new_inventory.get(asset)),'broken changed file provenance'

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--artifact',type=Path);parser.add_argument('--plan',action='store_true');args=parser.parse_args()
 start=time.monotonic();maps=sources.load_maps();bounds=correction_bounds(maps[1]);plan=[]
 for plane,boxes in bounds.items():
  for density in (1,2,4,8,16):
   tiles=list(tile_layout(640,1459.2,density));selected=[t for t in tiles if intersects(t['_crop'],boxes,density)]
   plan.append({'plane':plane,'density':density,'tiles':len(selected),'rows':sorted({t['row'] for t in selected})})
 print(json.dumps({'bounds':bounds,'plan':plan}),flush=True)
 if args.plan:return
 assert args.artifact is not None,'--artifact is required for cloud correction'
 assert os.environ.get('GITHUB_ACTIONS')=='true','runtime pixels require the pinned cloud producer'
 base=args.artifact.resolve();out=ROOT/'occlusion-output';out.mkdir(exist_ok=True);work=ROOT/'occlusion-work'
 prior_catalog_raw=(EVIDENCE/'occlusion-prior-catalog.json').read_bytes();prior_audit_raw=(EVIDENCE/'occlusion-prior-source-audit.json').read_bytes()
 assert sha(prior_catalog_raw)==PRIOR_CATALOG_SHA and sha(prior_audit_raw)==PRIOR_AUDIT_SHA,'prior normalized provenance changed'
 prior=json.loads(prior_catalog_raw);prior_audit=json.loads(prior_audit_raw)
 spec=importlib.util.spec_from_file_location('repair_metadata',EVIDENCE/'repair_metadata.py');repair=importlib.util.module_from_spec(spec);spec.loader.exec_module(repair)
 original_catalog_raw=(base/'assets/walkable_hybrid/catalog.json').read_bytes();original_audit_raw=(base/'evidence/walkable-hybrid/source-audit.json').read_bytes()
 repair.verify_original(original_catalog_raw,original_audit_raw)
 original=json.loads(original_catalog_raw);original_audit=json.loads(original_audit_raw)
 normalized,layout_proof=repair.normalize_layout(original);normalized['revision']=prior['revision'];assert normalized==prior
 repair.verify_inputs(original_audit['inputSha256'],prior_audit['inputSha256'])
 old_inventory=inventory(prior,base)
 for asset,digest in old_inventory.items():assert sha((base/asset).read_bytes())==digest,f'unverified original file {asset}'
 assert {str(p.relative_to(base)) for p in (base/'assets/walkable_hybrid').rglob('*') if p.is_file()}==set(old_inventory)|{'assets/walkable_hybrid/catalog.json'}
 old_module=types.ModuleType('old_sources');old_module.__file__=str(ROOT/'scripts/walk_hybrid_sources.py');sys.modules[old_module.__name__]=old_module
 old_code=subprocess.check_output(['git','show',f'{BASE_COMMIT}:scripts/walk_hybrid_sources.py'],cwd=ROOT)
 assert sha(old_code)==prior_audit['inputSha256']['scripts/walk_hybrid_sources.py'];exec(compile(old_code,old_module.__file__,'exec'),old_module.__dict__)
 old_maps=old_module.load_maps()
 for old,new in zip(old_maps,maps):
  assert old.geometry==new.geometry and ET.tostring(old.original)==ET.tostring(new.original)
  for plane in new.planes:
   if new.id!='alkony37' or plane=='base':assert ET.tostring(old.planes[plane])==ET.tostring(new.planes[plane]),'unmodified source plane changed'
 catalog=copy.deepcopy(prior);new_inputs=inputs();revision=sha(json.dumps(new_inputs,sort_keys=True).encode())[:16];catalog['revision']=revision
 audit=copy.deepcopy(prior_audit);audit.update(revision=revision,inputSha256=new_inputs)
 proof={'verifiedOriginalFiles':len(old_inventory),'layoutRecords':layout_proof['pixelRecordsVerified'],'renderedBands':0,'oldCoreBytesVerified':0,'outsideBoundsPixelsVerified':0,'levels':[]}
 for plane,boxes in bounds.items():
  old_renderer=Renderer(ET.tostring(old_maps[1].planes[plane]));renderer=Renderer(ET.tostring(maps[1].planes[plane]))
  renderer.cairo.cairo_version_string.restype=C.c_char_p
  versions={'librsvg':'.'.join(str(C.c_uint.in_dll(renderer.rsvg,'rsvg_'+part+'_version').value) for part in ('major','minor','micro')),'cairo':renderer.cairo.cairo_version_string().decode(),'pillow':PIL.__version__}
  assert versions==VERSIONS,f'changed pixel producer versions: {versions}'
  try:
   layer=next(l for l in catalog['maps'][1]['layers'] if l['id']==plane)
   for level in layer['levels']:
    began=time.monotonic();density=level['density'];layouts=list(tile_layout(640,1459.2,density))
    for tile in level['tiles']:
     if not tile.get('empty'):
      target=work/tile['asset'];target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(base/tile['asset'],target)
    rows=next(p['rows'] for p in plan if p['plane']==plane and p['density']==density)
    for row in rows:
     block=[t for t in layouts if t['row']==row];sy=block[0]['_crop'][1];ey=block[0]['_crop'][3]
     width=block[-1]['_crop'][2];args_render=(0,sy,width,ey-sy,density)
     old_image=canonical(old_renderer.render(*args_render));new_image=canonical(renderer.render(*args_render))
     # Same whole-band origin as the original exporter; compare every core,
     # avoiding normalized gutters whose authoritative source is another row.
     for layout in block:
      tile=level['tiles'][row*level['columns']+layout['column']];x,y,w,hh=tile['core'];box=(x,y-sy,x+w,y-sy+hh)
      old_core=old_image.crop(box)
      if tile.get('empty'):stored=Image.new('RGBA',(w,hh))
      else:
       with Image.open(base/tile['asset']) as image:stored=canonical(image).crop((tile['source'][0],tile['source'][1],tile['source'][0]+w,tile['source'][1]+hh))
      assert old_core.tobytes()==stored.tobytes(),f'original band does not reproduce original core {plane}/{density}/{row}/{tile["column"]}'
      proof['oldCoreBytesVerified']+=w*hh*4
     proof['outsideBoundsPixelsVerified']+=verify_pixel_scope(old_image,new_image,boxes,density,(0,sy))
     for layout in block:
      if not intersects(layout['_crop'],boxes,density):continue
      tile=level['tiles'][row*level['columns']+layout['column']];x,y,ex,ey=layout['_crop'];image=new_image.crop((x,y-sy,ex,ey-sy))
      asset=f'assets/walkable_hybrid/alkony37/{plane}/{density}/r{row:03d}-c{tile["column"]:03d}.webp';target=work/asset
      if image.getchannel('A').getbbox() is None:
       target.unlink(missing_ok=True)
       for key in ('asset','sha256','bytes'):tile.pop(key,None)
       tile['empty']=True
      else:
       target.parent.mkdir(parents=True,exist_ok=True);image.save(target,'WEBP',lossless=True,method=4,exact=True)
       raw=target.read_bytes();tile.pop('empty',None);tile.update(asset=asset,sha256=sha(raw),bytes=len(raw))
     old_image.close();new_image.close();proof['renderedBands']+=1
     print(f'{plane} {density}x row {row}: original core + outside bounds exact',flush=True)
    prefix=f'assets/walkable_hybrid/alkony37/{plane}/{density}';normalize_gutters(level,work/prefix,prefix)
    elapsed=round(time.monotonic()-began,3);proof['levels'].append({'plane':plane,'density':density,'rows':rows,'seconds':elapsed})
    summary=next(s for s in audit['layers'] if s['map']=='alkony37' and s['layer']==plane and s['density']==density)
    summary.update(bytes=sum(t.get('bytes',0) for t in level['tiles']),tiles=sum(not t.get('empty') for t in level['tiles']),empty=sum(bool(t.get('empty')) for t in level['tiles']),seconds=round(summary['seconds']+elapsed,3))
  finally:old_renderer.close();renderer.close()
 new_inventory=inventory(catalog,base);changed=[]
 for asset in sorted(old_inventory.keys()|new_inventory.keys()):
  if old_inventory.get(asset)!=new_inventory.get(asset):
   changed.append({'asset':asset,'oldSha256':old_inventory.get(asset),'newSha256':new_inventory.get(asset)})
   if asset in new_inventory:
    target=out/asset;target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(work/asset,target)
   if asset in old_inventory:
    target=out/'evidence/walkable-hybrid/occlusion-original-tiles'/asset
    target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(base/asset,target)
 verify_delta(prior,catalog,old_inventory,new_inventory,changed)
 catalog_raw=encoded(catalog);audit['catalogSha256']=sha(catalog_raw)
 elapsed=round(time.monotonic()-start,3);audit['elapsedSeconds']=round(prior_audit['elapsedSeconds']+elapsed,3)
 derivation={'version':1,'method':'source-ordered external glows plus alpha-preserving SOURCE_ATOP near-rail tint',
   'priorCatalogSha256':PRIOR_CATALOG_SHA,'priorAuditSha256':PRIOR_AUDIT_SHA,'priorRevision':prior['revision'],
   'producerCommit':os.environ['GITHUB_SHA'],'producerRunId':os.environ['GITHUB_RUN_ID'],'rendererVersions':VERSIONS,
   'patchScriptSha256':sha(Path(__file__).read_bytes()),'bounds':bounds,'proof':proof,'elapsedSeconds':elapsed,
   'changedFiles':changed,'unchangedFiles':sum(old_inventory.get(k)==v for k,v in new_inventory.items()),
   'unchangedInventorySha256':sha(encoded({k:v for k,v in sorted(new_inventory.items()) if old_inventory.get(k)==v}))}
 audit['occlusionDerivation']=derivation
 write(out/'assets/walkable_hybrid/catalog.json',catalog);write(out/'evidence/walkable-hybrid/source-audit.json',audit)
 receipt=dict(derivation,newCatalogSha256=sha(catalog_raw),newAuditSha256=sha(encoded(audit)),revision=revision,inputSha256=new_inputs)
 write(out/'evidence/walkable-hybrid/occlusion-repair-receipt.json',receipt)
 print(json.dumps({'revision':revision,'changedFiles':len(changed),'unchangedFiles':derivation['unchangedFiles'],'elapsedSeconds':elapsed,'proof':proof}),flush=True)

if __name__=='__main__':main()
