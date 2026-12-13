#!/usr/bin/env python3
"""Derive exact world extents from the authenticated export without rendering.

Run from this repository: python3 evidence/walkable-hybrid/repair_metadata.py
The original catalog/audit are preserved as immutable provenance. Repeating the
command verifies the same files and emits identical derived metadata.
"""
import copy
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts'))
from walk_hybrid_sources import load_maps
from walk_hybrid_tiles import tile_layout

OUT=ROOT/'evidence/walkable-hybrid'
COMMIT='cc3948e3cbc5fa2382bfab43984b9ac7bd56772b'
CATALOG_SHA='724f75ee26f3c4f3786f5dc07f38e92e8cb078854a1e33d826a5f7c45912200a'
AUDIT_SHA='acfc99a539361a24ba8845cebbe5ef5a77e7922550b355ad0c10f4e939be2a4c'
ARTIFACT_SHA='d10bb2bfb6e57cb758360de748035ed60f5bf3bd8b3a32a1df0049eb9f223d98'
INPUT_CHANGES={
 'scripts/walk_hybrid_tiles.py':('30db0cfbb9cf8a5c1894acda61b0f8fada65fae0a1b2e5ff201fbfa79b0b2804','7a9043366e24c557f68bf77c066d14ae2ac6b61d59c201abe3a26a519e88dff9'),
 'scripts/walk_hybrid_evidence.py':('e2f61fce76e0bae93c7013ec603b68b216cb4c95596190e4f2f40044b00b21dd','dd5af1b10e6f5415fe2657ba068aa8c5b88a05cd2ffb83c5416a44a98b96e6a7'),
}


def sha(raw):return hashlib.sha256(raw).hexdigest()
def encoded(value):return (json.dumps(value,ensure_ascii=False,separators=(',',':'))+'\n').encode()
def native32(value):return struct.unpack('f',struct.pack('f',value))[0]


def verify_original(catalog_raw,audit_raw):
    assert sha(catalog_raw)==CATALOG_SHA,'unverified original catalog'
    assert sha(audit_raw)==AUDIT_SHA,'unverified original source audit'
    audit=json.loads(audit_raw)
    assert audit['rendererVersion']=='2.58.0' and audit['productionLevelsComplete'] is True
    assert audit['catalogSha256']==CATALOG_SHA


def verify_inputs(original,current):
    assert set(original)==set(current),'generator input set changed'
    changed={key:(original[key],current[key]) for key in current if original[key]!=current[key]}
    assert changed==INPUT_CHANGES,'unreviewed generator change; cannot reuse raster bytes'


def band_calls(records,rows,density):
    result=[]
    for row in range(rows):
        boxes=[tile['_crop'] for tile in records if tile['row']==row]
        x,y=min(b[0] for b in boxes),min(b[1] for b in boxes)
        result.append((x,y,max(b[2] for b in boxes)-x,max(b[3] for b in boxes)-y,density))
    return result


def normalize_layout(catalog):
    result=copy.deepcopy(catalog)
    proof={'levelsVerified':0,'pixelRecordsVerified':0,'bandRenderCallsVerified':0,'changedRecords':0,'changedNumericFields':0}
    for m in result['maps']:
        for layer in m['layers']:
            for level in layer['levels']:
                density=level['density']
                before=list(tile_layout(native32(m['width']),native32(m['height']),density))
                after=list(tile_layout(m['width'],m['height'],density))
                assert len(before)==len(after)==len(level['tiles'])
                assert band_calls(before,level['rows'],density)==band_calls(after,level['rows'],density),'render call changed'
                proof['bandRenderCallsVerified']+=level['rows'];proof['levelsVerified']+=1
                for tile,old,new in zip(level['tiles'],before,after):
                    assert old['_crop']==new['_crop'],'sample coordinates changed'
                    old.pop('_crop');new.pop('_crop')
                    assert {key:tile[key] for key in old}==old,'original pixel geometry or layout changed'
                    for key in ('row','column','core','pixelWidth','pixelHeight'):
                        assert old[key]==new[key],key+' changed'
                    changed=[key for key in new if old[key]!=new[key]]
                    if changed:
                        assert changed==['source','dest'] and tile['row']==level['rows']-1,'unexpected metadata correction'
                        assert old['source'][:3]==new['source'][:3] and old['dest'][:3]==new['dest'][:3]
                        proof['changedRecords']+=1;proof['changedNumericFields']+=2
                    tile.update(new);proof['pixelRecordsVerified']+=1
                last=level['tiles'][-1]
                assert last['dest'][0]+last['dest'][2]==m['width']
                assert last['dest'][1]+last['dest'][3]==m['height']
    return result,proof


def inventory(catalog):
    files={catalog['graph']:catalog['graphSha256'],catalog['panda']['asset']:catalog['panda']['sha256']}
    for m in catalog['maps']:
        for key in ('geometry','roads','preview'):files[m[key]]=m[key+'Sha256']
        for chunk in json.loads((ROOT/m['roads']).read_text())['chunks']:files[chunk['asset']]=chunk['sha256']
        for layer in m['layers']:
            for level in layer['levels']:
                for tile in level['tiles']:
                    if not tile.get('empty'):files[tile['asset']]=tile['sha256']
    return files


def main():
    catalog_path=ROOT/'assets/walkable_hybrid/catalog.json';audit_path=OUT/'source-audit.json'
    original_catalog=OUT/'export-original-catalog.json';original_audit=OUT/'export-original-source-audit.json'
    catalog_raw=original_catalog.read_bytes() if original_catalog.exists() else catalog_path.read_bytes()
    audit_raw=original_audit.read_bytes() if original_audit.exists() else audit_path.read_bytes()
    verify_original(catalog_raw,audit_raw)
    old_catalog=json.loads(catalog_raw);old_audit=json.loads(audit_raw)
    metadata=json.loads((OUT/'export-artifact-metadata.json').read_text())
    receipt=json.loads((OUT/'export-artifact-receipt.json').read_text())
    assert metadata['id']==receipt['artifactId']==16644231492
    assert metadata['workflow_run']['id']==receipt['run']==49025229102
    assert metadata['workflow_run']['head_sha']==receipt['sourceCommit']==COMMIT
    assert metadata['digest']=='sha256:'+ARTIFACT_SHA and receipt['downloadedZipSha256']==ARTIFACT_SHA
    inputs=sorted((ROOT/'scripts').glob('*walk_hybrid*.py'))+[ROOT/'scripts/export_walkable_path.py',ROOT/'scripts/walk_vector_artwork.py']
    current_inputs={str(p.relative_to(ROOT)):sha(p.read_bytes()) for p in inputs}
    verify_inputs(old_audit['inputSha256'],current_inputs)
    catalog,proof=normalize_layout(old_catalog)
    assert proof['pixelRecordsVerified']==9072 and proof['levelsVerified']==30 and proof['changedRecords']==351
    files=inventory(old_catalog)
    assert inventory(catalog)==files and len(files)==5692
    actual={str(p.relative_to(ROOT)) for p in catalog_path.parent.rglob('*') if p.is_file() and p!=catalog_path}
    assert actual==set(files),'runtime file inventory changed'
    for name,digest in files.items():assert sha((ROOT/name).read_bytes())==digest,name+' raster or vector bytes changed'
    revision=sha(json.dumps(current_inputs,sort_keys=True).encode())[:16];catalog['revision']=revision
    new_catalog_raw=encoded(catalog)
    derivation={'version':1,'method':'authored world extent; native Cairo viewport and raster calls unchanged',
                'originalProducerCommit':COMMIT,'originalArtifactSha256':ARTIFACT_SHA,
                'originalCatalogSha256':CATALOG_SHA,'originalAuditSha256':AUDIT_SHA,
                'originalRevision':old_catalog['revision'],'repairScriptSha256':sha(Path(__file__).read_bytes()),
                'proof':proof,'unchangedNonCatalogRuntimeFiles':len(files),
                'unchangedInventorySha256':sha(encoded(dict(sorted(files.items()))))}
    audit=copy.deepcopy(old_audit)
    audit.update(revision=revision,inputSha256=current_inputs,catalogSha256=sha(new_catalog_raw),metadataDerivation=derivation)
    new_audit_raw=encoded(audit)
    assert catalog_path.read_bytes() in (catalog_raw,new_catalog_raw),'current catalog is neither original nor exact derived catalog'
    assert audit_path.read_bytes() in (audit_raw,new_audit_raw),'current audit is neither original nor exact derived audit'
    # Check every checkpoint before publishing. Retain the true native producer
    # versions; only metadata and the current renderer-source fingerprint change.
    old_tile_code=subprocess.check_output(['git','show',COMMIT+':scripts/walk_hybrid_tiles.py'],cwd=ROOT)
    assert sha(old_tile_code)==INPUT_CHANGES['scripts/walk_hybrid_tiles.py'][0]
    new_tile_code=(ROOT/'scripts/walk_hybrid_tiles.py').read_bytes()
    versions={'librsvg':audit['rendererVersion'],'cairo':audit['cairoVersion'],'pillow':audit['pillowVersion']}
    version_bytes=json.dumps(versions,sort_keys=True).encode();checkpoints=[]
    for source,old_map,new_map in zip(load_maps(),old_catalog['maps'],catalog['maps']):
        for old_layer,new_layer in zip(old_map['layers'],new_map['layers']):
            plane=ET.tostring(source.planes[new_layer['id']])
            for old_level,new_level in zip(old_layer['levels'],new_layer['levels']):
                density=new_level['density'];target=OUT/'export-checkpoints'/f"{source.id}-{new_layer['id']}-{density}.json"
                saved=json.loads(target.read_text())
                old_fingerprint=sha(plane+old_tile_code+version_bytes+str(density).encode())
                new_fingerprint=sha(plane+new_tile_code+version_bytes+str(density).encode())
                assert saved['fingerprint'] in (old_fingerprint,new_fingerprint),str(target)+' fingerprint changed'
                assert saved['level'] in (old_level,new_level),str(target)+' metadata changed'
                assert saved['gutterFingerprint']==current_inputs['scripts/walk_hybrid_gutters.py']
                saved.update(fingerprint=new_fingerprint,level=new_level);checkpoints.append((target,encoded(saved)))
    # No renderer is instantiated, no tile is rewritten, and no catalog is
    # published until all original hashes, sample boxes and checkpoints pass.
    original_catalog.write_bytes(catalog_raw);original_audit.write_bytes(audit_raw)
    for target,raw in checkpoints:target.write_bytes(raw)
    catalog_path.write_bytes(new_catalog_raw);audit_path.write_bytes(new_audit_raw)
    derived_receipt=dict(derivation,newRevision=revision,newCatalogSha256=sha(new_catalog_raw),newAuditSha256=sha(new_audit_raw),
                         command='python3 evidence/walkable-hybrid/repair_metadata.py',
                         tileProducerSeconds=old_audit['elapsedSeconds'],tileProducerVersions=versions,
                         checkpointsUpdated=len(checkpoints),allNonCatalogRuntimeBytesUnchanged=True)
    (OUT/'metadata-repair-receipt.json').write_bytes(encoded(derived_receipt))
    print(json.dumps(derived_receipt,indent=2),flush=True)

if __name__=='__main__':main()
