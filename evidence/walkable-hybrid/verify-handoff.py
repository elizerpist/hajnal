import hashlib,json,re,sys,zipfile,subprocess
from pathlib import Path
sys.path.insert(0,str(Path.cwd()))
from scripts.signing_certificate import certificate
sha=sys.argv[1]
assert re.fullmatch('[0-9a-f]{40}',sha)
run_id=int(sys.argv[2])
assert subprocess.check_output(['git','rev-parse','HEAD'],text=True).strip()==sha
folder=Path('/storage/emulated/0/Download/fluvi')
base=folder/f'hajnal_S0_HUMAN_{sha[:12]}'
apk=base.with_suffix('.apk')
artifact=json.loads(Path(str(base)+'-artifact.json').read_text())
run=json.loads(Path(str(base)+'-run.json').read_text())
jobs=json.loads(Path(str(base)+'-jobs.json').read_text())['jobs']
release=json.loads(Path(str(base)+'-release.json').read_text())
assert artifact['commit']==run['head_sha']==sha
assert int(artifact['run'])==run['id']==run_id
assert artifact['entrypoint']=='lib/main.dart' and artifact['candidateOnly'] is True
assert int(artifact['attempt'])==run['run_attempt']==1
assert run['event']=='workflow_dispatch' and run['status']=='completed' and run['conclusion']=='success'
steps={s['name']:s for j in jobs for s in j['steps']}
verify=steps['Verify final source and schema once before the build']
build=steps['Build signed HUMAN APK']
assert verify['conclusion']==build['conclusion']=='success'
assert verify['completed_at'] <= build['started_at']
assert all(j['conclusion']=='success' for j in jobs)
assert release['draft'] is True and release['target_commitish']==sha
assert release['tag_name']=='hajnal-s0-'+sha[:12]
with apk.open('rb') as f:
 digest=hashlib.file_digest(f,'sha256').hexdigest()
assert digest==artifact['sha256']
asset=next(a for a in release['assets'] if a['name']==apk.name)
assert asset['size']==apk.stat().st_size
if asset.get('digest') is not None:
 assert asset['digest']=='sha256:'+digest
signature=Path(str(base)+'-signature.txt').read_text()
assert 'Verifies' in signature
signer=certificate(signature,Path('scripts/hajnal_signer.sha256').read_text().strip())
assert signer==artifact['signingCertificateSha256']
badging=Path(str(base)+'-badging.txt').read_text()
package=re.search(r"^package: name='([^']+)' versionCode='([0-9]+)' versionName='([^']+)'",badging,re.M)
assert package and package[1]==artifact['package']=='hu.elizerpist.hajnal'
assert int(package[2])==artifact['versionCode']==138
manifest=Path(str(base)+'-manifest.txt').read_text()
assert 'hu.elizerpist.hajnal.BUILD_COMMIT' in manifest and sha in manifest
checklist=Path('docs/implementation/bejarhato-osveny/HIBRID_TERV_ES_ATVETEL.md').read_text().splitlines()
for requirement in ('H01','H02','H03','H04','H05','H06','H07','H08','H09'):
 row=next(line for line in checklist if line.startswith('| '+requirement+' |'))
 assert row.endswith('| DONE |'), row
catalog=json.loads(Path('assets/walkable_hybrid/catalog.json').read_text())
assert [m['id'] for m in catalog['maps']]==['alkony36','alkony37']
assert all([l['density'] for l in layer['levels']]==[1,2,4,8,16] for m in catalog['maps'] for layer in m['layers'])
source_paths={str(p) for p in Path('assets/walkable_hybrid').rglob('*') if p.is_file()}
combined=hashlib.sha256();total=0
with zipfile.ZipFile(apk) as z:
 prefix='assets/flutter_assets/'
 names={n[len(prefix):] for n in z.namelist() if n.startswith(prefix+'assets/walkable_hybrid/') and not n.endswith('/')}
 assert names==source_paths, 'Wrong runtime resource inventory'
 assert not any(n.startswith(prefix+'assets/walkable_path/') for n in z.namelist())
 for name in sorted(names):
  data=z.read(prefix+name);source=Path(name).read_bytes()
  assert data==source,name
  total+=len(data);combined.update(name.encode()+b'\0'+hashlib.sha256(data).digest())
vectors={'files':len(source_paths),'bytes':total,'inventorySha256':combined.hexdigest(),'catalogRevision':catalog['revision'],'catalogSha256':hashlib.sha256(Path('assets/walkable_hybrid/catalog.json').read_bytes()).hexdigest()}
result={'commit':sha,'run':run_id,'versionCode':138,'package':package[1],'sha256':digest,
 'bytes':apk.stat().st_size,'signer':signer,'entrypoint':artifact['entrypoint'],
 'runtimeAssetsMatchSource':vectors,'fullVerifyBeforeSigning':True,
 'H01-H09':'DONE','H10':'DONE','physicalPhoneAcceptance':'PENDING, USER ONLY'}
Path(str(base)+'-verified.json').write_text(json.dumps(result,indent=2)+'\n')
journal=f'https://github.com/elizerpist/hajnal/blob/{sha}/docs/implementation/merfoldkovek/TERKEP_TELJESITMENY_ES_ILLESZTES_NAPLO.md'
evidence=f'https://github.com/elizerpist/hajnal/blob/{sha}/evidence/walkable-hybrid/README.md'
text=f'''# Hajnal Ösvény – hibrid 36/37 HUMAN v138

H01–H09 a pusholt checklistben DONE; a kiadási H10 ezen az exact-SHA APK-n DONE.

- APK: {apk.name} ({apk.stat().st_size} bájt), ténylegesen letöltve a GitHub exact-SHA privát draftból.
- Build/source SHA: {sha}
- APK SHA-256: {digest}
- Csomag: {package[1]}; versionCode: 138 (>137); versionName: {package[3]}.
- Aláírás: helyi apksigner Verifies; signer SHA-256: {signer}.
- Normál lib/main.dart HUMAN profile, attempt 1; teljes kötelező forrás/sémaellenőrzés sikeres az aláírt build előtt.
- Beágyazott Android BUILD_COMMIT és hivatalos artifact/run/draft metaadat egyezik.
- A két pálya teljes hibrid runtime-készletének minden APK-bájtja azonos a forráscommittal; a régi vektoros runtime-könyvtár nincs csomagolva. 1/2/4/8/16 LOD, közös panda és gráf. A forráskódon és artifacton ellenőrzött csomagméret-változás: {apk.stat().st_size-257948435:+d} bájt a v137-hez képest.

[HUMAN futás]({run['html_url']}) · [Journal]({journal}) · [Közeli appképek, audit és telefonos mérőút]({evidence})

A privát draft browser_download_url nem publikus letöltési link. Az APK az itt mellette lévő, már letöltött helyi fájl.

Fizikai telepítést, telefonos UI-tesztet vagy teljesítménymérést az agent nem végzett. Telefonos elfogadás: PENDING, USER ONLY. A régi térkép, v19 adatbázis és személyes mentés érintetlen. Átadás után nincs új mérési/tesztkör.
'''
Path(str(base)+'-verification.md').write_text(text)
print(json.dumps(result,indent=2))
