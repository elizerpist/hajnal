#!/usr/bin/env python3
"""Authenticate and review a bounded pixel delta before applying any bytes."""
import argparse,hashlib,importlib.util,io,json,stat,sys,zipfile
from pathlib import Path,PurePosixPath
from PIL import Image
ROOT=Path(__file__).resolve().parents[2];EVIDENCE=ROOT/'evidence/walkable-hybrid'
EXPECTED_COMMIT='0d8ac917bd3ed284c452d6d1d35345947a12469f'
EXPECTED_RUN=49045599707
spec=importlib.util.spec_from_file_location('occlusion_patch',EVIDENCE/'patch-occlusion.py');patch=importlib.util.module_from_spec(spec);spec.loader.exec_module(patch)

def authenticate(metadata,zip_sha,receipt):
 assert metadata['digest']=='sha256:'+zip_sha,'ZIP digest does not match authenticated API'
 assert metadata['workflow_run']['head_sha']==receipt['producerCommit'],'producer commit mismatch'
 assert str(metadata['workflow_run']['id'])==str(receipt['producerRunId']),'producer run mismatch'
 assert metadata['workflow_run']['repository_id']==1304936195,'wrong repository'
 assert metadata['expired'] is False,'artifact expired'

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('zip',type=Path);parser.add_argument('--apply',action='store_true');args=parser.parse_args()
 metadata=json.loads((EVIDENCE/'occlusion-artifact-metadata.json').read_text())
 assert metadata['workflow_run']['head_sha']==EXPECTED_COMMIT and metadata['workflow_run']['id']==EXPECTED_RUN,'unexpected correction producer'
 with args.zip.open('rb') as stream:zip_sha=hashlib.file_digest(stream,'sha256').hexdigest()
 with zipfile.ZipFile(args.zip) as archive:
  names={i.filename:i for i in archive.infolist() if not i.is_dir()}
  assert len(names)==sum(not i.is_dir() for i in archive.infolist()),'duplicate ZIP path'
  for name,info in names.items():
   path=PurePosixPath(name);assert not path.is_absolute() and '..' not in path.parts,'unsafe ZIP path'
   assert not stat.S_ISLNK(info.external_attr>>16),'symlink in ZIP'
  catalog_raw=archive.read('assets/walkable_hybrid/catalog.json');catalog=json.loads(catalog_raw)
  audit_raw=archive.read('evidence/walkable-hybrid/source-audit.json');audit=json.loads(audit_raw)
  receipt_raw=archive.read('evidence/walkable-hybrid/occlusion-repair-receipt.json');receipt=json.loads(receipt_raw)
  authenticate(metadata,zip_sha,receipt)
  assert receipt['newCatalogSha256']==patch.sha(catalog_raw) and receipt['newAuditSha256']==patch.sha(audit_raw)
  assert receipt['inputSha256']==audit['inputSha256']==patch.inputs(),'current exporter input mismatch'
  revision=patch.sha(json.dumps(patch.inputs(),sort_keys=True).encode())[:16]
  assert receipt['revision']==catalog['revision']==audit['revision']==revision
  assert receipt['patchScriptSha256']==patch.sha((EVIDENCE/'patch-occlusion.py').read_bytes())
  assert receipt['rendererVersions']==patch.VERSIONS
  assert audit['occlusionDerivation']=={k:v for k,v in receipt.items() if k not in ('newCatalogSha256','newAuditSha256','revision','inputSha256')}
  prior_raw=(EVIDENCE/'occlusion-prior-catalog.json').read_bytes();prior=json.loads(prior_raw)
  assert patch.sha(prior_raw)==patch.PRIOR_CATALOG_SHA
  assert patch.sha((ROOT/'assets/walkable_hybrid/catalog.json').read_bytes())==patch.PRIOR_CATALOG_SHA,'runtime no longer equals verified prior catalog'
  assert patch.sha((EVIDENCE/'source-audit.json').read_bytes())==patch.PRIOR_AUDIT_SHA,'runtime prior audit changed'
  old_inventory=patch.inventory(prior,ROOT);new_inventory=patch.inventory(catalog,ROOT)
  for asset,digest in old_inventory.items():assert patch.sha((ROOT/asset).read_bytes())==digest,f'prior runtime file changed: {asset}'
  patch.verify_delta(prior,catalog,old_inventory,new_inventory,receipt['changedFiles'])
  required={'assets/walkable_hybrid/catalog.json','evidence/walkable-hybrid/source-audit.json','evidence/walkable-hybrid/occlusion-repair-receipt.json'}
  removed=[]
  for row in receipt['changedFiles']:
   asset=row['asset'];parts=PurePosixPath(asset).parts;plane=parts[3];density=int(parts[4]);name=parts[5]
   level=next(v for l in catalog['maps'][1]['layers'] if l['id']==plane for v in l['levels'] if v['density']==density)
   rr,cc=int(name[1:4]),int(name[6:9]);tile=level['tiles'][rr*level['columns']+cc];size=(tile['pixelWidth'],tile['pixelHeight'])
   if row['oldSha256']:
    oldpath='evidence/walkable-hybrid/occlusion-original-tiles/'+asset;required.add(oldpath)
    oldraw=archive.read(oldpath);assert patch.sha(oldraw)==row['oldSha256']
    with Image.open(io.BytesIO(oldraw)) as im:old=im.convert('RGBA')
   else:old=Image.new('RGBA',size)
   if row['newSha256']:
    required.add(asset);newraw=archive.read(asset);assert patch.sha(newraw)==row['newSha256'] and len(newraw)==tile['bytes']
    with Image.open(io.BytesIO(newraw)) as im:new=im.convert('RGBA')
   else:new=Image.new('RGBA',size);removed.append(asset)
   assert old.size==new.size==size
   origin=(tile['core'][0]-tile['source'][0],tile['core'][1]-tile['source'][1])
   patch.verify_pixel_scope(old,new,receipt['bounds'][plane],density,origin);old.close();new.close()
  # Exact files emitted by the pinned correction workflow; no prefix allowlist.
  extras=set(names)-required
  allowed_extra={'evidence/walkable-hybrid/'+name for name in (
      'occlusion-cloud-proof.log','occlusion-cloud-proof.json',
      'occlusion-cloud-original.png','occlusion-cloud-corrected.png','occlusion-cloud-difference.png',
      'occlusion-source-commit.txt','occlusion-cloud-export.log')}
  assert extras<=allowed_extra,f'unexpected artifact files: {extras}'
  stamp='evidence/walkable-hybrid/occlusion-source-commit.txt'
  assert archive.read(stamp).decode().strip()==receipt['producerCommit'],'online producer stamp mismatch'
  source_proof=json.loads(archive.read('evidence/walkable-hybrid/occlusion-cloud-proof.json'))
  assert source_proof['rendererVersions']==patch.VERSIONS
  assert source_proof['scriptSha256']==patch.sha((EVIDENCE/'prove-occlusion.py').read_bytes())
  assert len(source_proof['views'])==6
  assert all(v['solidStationOverlapPixels']==0 and v['premultipliedMax']<=3 for v in source_proof['views'])
  assert required<=set(names)
  report={'artifactId':metadata['id'],'run':metadata['workflow_run']['id'],'producerCommit':receipt['producerCommit'],
          'downloadedZipSha256':zip_sha,'revision':revision,'catalogSha256':patch.sha(catalog_raw),
          'changedFiles':len(receipt['changedFiles']),'removedFiles':removed,'unchangedFiles':receipt['unchangedFiles'],
          'currentInputsVerified':True,'changedPixelScopesVerified':True,'mode':'apply' if args.apply else 'verify-only'}
  print(json.dumps(report,indent=2),flush=True)
  if not args.apply:return
  # Every source, hash, path and changed-pixel scope is verified before writes.
  for name in sorted(required|extras):
   if name=='assets/walkable_hybrid/catalog.json':continue
   target=ROOT/name;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(archive.read(name))
  for asset in removed:(ROOT/asset).unlink()
  (ROOT/'assets/walkable_hybrid/catalog.json').write_bytes(catalog_raw)
  patch.write(EVIDENCE/'occlusion-artifact-receipt.json',report)

if __name__=='__main__':main()
