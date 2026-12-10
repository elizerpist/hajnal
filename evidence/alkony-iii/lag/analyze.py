"""Summarize synthetic, shareable operation traces; nested times are not additive."""
from pathlib import Path
import json, math, statistics
root = Path(__file__).parent

def stats(values):
    values = sorted(v for v in values if v is not None)
    return {'n': len(values), 'median_ms': statistics.median(values)/1000 if values else None,
            'p95_ms': values[math.ceil(.95*len(values))-1]/1000 if values else None}

def metrics(sample):
    rows = sample['report']['events']
    def last(stage): return next((r for r in reversed(rows) if r['stage']==stage), {})
    def elapsed(a,b):
        x,y=last(a).get('us'),last(b).get('us')
        return None if x is None or y is None else y-x
    def total(stage,field): return sum(r.get(field,0) for r in rows if r['stage']==stage)
    draw=last('draw_submitted').get('draw_us'); start=last('pointer_up').get('us')
    ready=last('ground_ready'); snapshot=last('frame_capture'); board=last('board_prepare')
    result={'tap_draw': None if draw is None or start is None else draw-start,
      'queue':elapsed('queued','execution_begin'), 'transaction':elapsed('transaction_begin','transaction_end'),
      'transaction_wait':elapsed('transaction_begin','transaction_enter'),
      'read_snapshot':elapsed('command_read_begin','command_read_end'),
      'targets':elapsed('target_validation_begin','target_validation_end'),
      'candidates':elapsed('candidates_begin','candidates_end'),
      'reach_cpu':elapsed('reachability_compute_begin','reachability_compute_end'),
      'station_write':elapsed('station_write_begin','station_write_end'),
      'reach_writes':elapsed('reachability_writes_begin','reachability_writes_end'),
      'revision_write':elapsed('revision_write_begin','revision_write_end'),
      'commit_tail':elapsed('transaction_body_end','transaction_end'),
      'state_publish':elapsed('state_publish_begin','published'),
      'scene_sum':total('scene_prepare','duration_us'), 'coast_sum':total('coast_prepare','duration_us'),
      'surface_sum':total('retained_counts','surface_us'), 'retained_sum':total('retained_counts','duration_us'),
      'svg_wait':ready.get('wait_us',0 if last('asset_readiness').get('ready') else None),
      'templates':last('templates_ready').get('duration_us'), 'paint_final':last('paint_counts').get('paint_us'),
      'frame_to_board':None if not snapshot or not board else board['us']-board['duration_us']-snapshot['us']}
    applied=last('published') or last('applied')
    frame=next((r for r in rows if r['stage']=='frame_begin' and applied and r['us']>=applied['us'] and
      r.get('worldRevision')==applied.get('worldRevision') and r.get('cameraRevision')==applied.get('cameraRevision')),None)
    result['next_frame']=None if not frame else frame['us']-applied['us']
    return result

output={'time_unit':'milliseconds in summaries, microseconds in raw traces',
 'environment':'Ubuntu proot ARM64 Flutter3.41.4 debug software raster; SQLite NativeDatabase.memory; no ADB/physical display',
 'caution':'Operation stages nest/overlap: do not add them. UI/raster engine timings are unpaired synthetic WidgetTest samples, not phone performance.',
 'station':{},'camera_ui':{},'coverage':{}}
for label,file in [('before',root/'before/raw.json'),('final',root/'raw.json')]:
    samples=json.loads(file.read_text())['samples']
    output[label+'_capture']={'operations':len(samples),
      'dropped':sum(s['report']['dropped'] for s in samples),
      'detail_dropped':sum(s['report']['operationDetailsDropped'] for s in samples)}
    for roads in [8,50]:
        warm=[s for s in samples if s['roads']==roads and s['action']=='deploy_station' and s['repetition']>0]
        computed=[metrics(s) for s in warm]
        output['station'][f'{label}/{roads}']={k:stats([m[k] for m in computed]) for k in computed[0]}
        cold=next(s for s in samples if s['roads']==roads and s['action']=='deploy_station' and s['repetition']==0)
        output['station'][f'{label}/{roads}/cold']={k:stats([v]) for k,v in metrics(cold).items()}
    if label=='final':
        for s in samples:
            if s['action']!='deploy_station':
                output['camera_ui'][f"{s['roads']}/{s['theme']}/{s['zoom']}/{s['action']}"]={
                  'n':1,'same_coverage':s['sameCoverage'],**{k:stats([v]) for k,v in metrics(s).items()}}
coverage=json.loads((root/'ci-control-coverage.json').read_text())['samples']
for roads in [8,50]:
    for zoom in [1.0,2.0]:
        for theme in ['classic','dusk']:
            for same in [True,False]:
                group=[s for s in coverage if s['roads']==roads and s['zoom']==zoom and s['theme']==theme and s['sameCoverage']==same]
                computed=[metrics(s) for s in group]
                output['coverage'][f'{roads}/{theme}/{zoom}/same={same}']={k:stats([m[k] for m in computed]) for k in ['scene_sum','retained_sum','coast_sum','surface_sum']}
(root/'summary.json').write_text(json.dumps(output,indent=2))
lines=['# Alkony III – megosztható helyi mérés','',output['environment'], '',
 'A két állomáskontroll ugyanarról a 42-es revízióról, azonos 10/type készlettel, serial=8 és seed=466 értékkel indul; 8/50 út, azonos 4 állomás. A 3×3 Fényszövő célja mindkét esetben (8,3), kamera 0,5×, 196 látható cella. Külön 1 hideg + 10 meleg lerakás mindkét táblán. A before és final között nincs megtartott lagoptimalizálás; az eltérések nem gyorsulási bizonyítékok.', '',
 'A 16 kamerás exportot a tényleges Térképnapló → 20 mp indítás → Bezárás → egy zoom/pan → leállítás → egyetlen másoló gomb útvonal állította elő (8/50 út × Régi/Alkony × 1×/2× × zoom/pan). Esetenként n=1: formátum- és adatfolyam-igazolás, nem kamera-sebességállítás. Emellett 160, kameramátrixot mozgató származtatott kontroll: minden kombinációban n=10 változatlan és n=10 megváltozott látható cellakészlet. Kameragyorsulás: **INCONCLUSIVE**.', '',
 'A szakaszok egymásba ágyazottak, ezért ne add össze őket. Az export surface/retained/coast ideje műveleten belüli összeg; egy későbbi cache-találat nem fedi el az előző költséget. A UI/raster unpaired fejlécben n=0/1 szintetikus WidgetTest frame-minta is lehet: nem telefonos frame-idő.', '',
 '| Kontroll | n | Tranzakció medián / p95 ms | Candidate CPU medián / p95 ms | Surface összeg medián / p95 ms | Tap→draw medián / p95 ms |',
 '|---|---:|---|---|---|---|']
for key,data in output['station'].items():
    if key.endswith('/cold'): continue
    def cell(k):
        v=data[k];return f"{v['median_ms']:.3f} / {v['p95_ms']:.3f}"
    lines.append(f"| {key} | {data['transaction']['n']} | {cell('transaction')} | {cell('candidates')} | {cell('surface_sum')} | {cell('tap_draw')} |")
lines+=['', 'Egyetlen gyorsítási próba: zárt kontúron az első él belső/külső előjelének újrahasználata. A 33 geometriai oracle-esetből 14-ben összesen 772 normál megváltozott; ezért a próba **elutasítva és visszavonva**. A végső DuskSurface kód a grafikai commit változatlan kódja.', '',
 '- [Összesített teljes JSON](summary.json)', '- [Végső 38 UI-művelet teljes nyers trace](raw.json)', '- [Próba előtti 38 UI-művelet](before/raw.json)',
 '- [160 változatlan/megváltozott lefedettség kontroll](ci-control-coverage.json)',
 '- [Pure surface előtte: n=10/10](surface-before.json)', '- [Elutasított próba: n=10/10](surface-rejected-trial.json)', '- [Visszaállított végső surface kontroll](surface-final.json)',
 '- [Teljes normál/UV/koordináta ellenpéldák](surface-parity-rejected-trial.json)', '- [Visszavont patch](rejected-surface.patch)', '- [Végső paritás-eltérések: üres](surface-parity-final.json)',
 '- [Candidate CPU kontroll előtte](candidate-before.json)', '- [Candidate CPU kontroll végső](candidate-final.json)',
 '', 'Telefon: Alkony / Extended / 3D / teljes képernyő. Térképnapló → 20 mp mérés indítása → Bezárás → egy 3×3 Fényszövő lerakás → napló → leállítás → Másolás a vágólapra. Külön új ablakban csak zoomolj, másikban csak léptess; 1×/2×, Régi/Alkony azonos kiindulásról. A meglévő mentést nem állítjuk vissza; a tesztben használt SQLite-reset kizárólag memóriabeli szintetikus fixture.', '']
for roads in [8,50]:
    for theme in ['classic','dusk']:
        lines.append(' · '.join(f'[{roads}/{theme}/{z}/{action}]({roads}-{theme}-{z}-{action}.txt)' for z in [1.0,2.0] for action in ['pan','zoom']))
(root/'README.md').write_text('\n'.join(lines)+'\n')
print('summarized',len(coverage),'coverage controls;', output['final_capture'])
