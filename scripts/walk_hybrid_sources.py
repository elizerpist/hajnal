"""Pinned source adapters. Shared rendering lives in walk_hybrid_tiles."""
import copy
from dataclasses import dataclass
import hashlib
import json
import math
from pathlib import Path
import re
import xml.etree.ElementTree as ET
import export_walkable_path as legacy

ROOT=legacy.ROOT
SOURCE37=ROOT/'docs/prototypes/tarsaspalya/37-alkony-vektoros.svg'
BLOB37='f838721950722aa7b0bc9d5983ec4ff6245e8c79'
CURVE_TOLERANCE=0.0125  # <= .2 physical pixel at the highest exported density.
SVG=legacy.SVG
require=legacy.require

@dataclass
class MapSource:
    id: str
    name: str
    geometry: dict
    planes: dict
    roads: dict
    thumbnail: tuple
    original: object


def validate_blob(raw,expected):
    blob=hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest()
    require(blob==expected,f'wrong source blob: {blob}; expected {expected}')


def topology(geometry):
    return {'nodes':sorted(geometry['nodes']), 'routes':geometry['routes'],
            'segments':[{k:s[k] for k in ('id','route','index','from','to')} for s in geometry['segments']]}


def cubic_points(path,tolerance=CURVE_TOLERANCE):
    tokens=re.findall(r'[A-Za-z]|'+legacy.NUMBER,path)
    require(tokens and tokens.pop(0)=='M','curve must begin with M')
    point=(float(tokens.pop(0)),float(tokens.pop(0)))
    result=[point]
    def flatten(a,b,c,d,depth=0):
        chord2=sum((d[k]-a[k])**2 for k in (0,1))
        def distance_to_chord(p):
            t=max(0,min(1,sum((p[k]-a[k])*(d[k]-a[k]) for k in (0,1))/chord2)) if chord2 else 0
            return math.dist(p,tuple(a[k]+t*(d[k]-a[k]) for k in (0,1)))
        error=max(distance_to_chord(p) for p in (b,c))
        if error<=tolerance:
            result.append(d);return
        require(depth<24,'curve subdivision exhausted')
        def mid(x,y):return tuple((u+v)/2 for u,v in zip(x,y))
        ab,bc,cd=mid(a,b),mid(b,c),mid(c,d)
        abc,bcd=mid(ab,bc),mid(bc,cd);middle=mid(abc,bcd)
        flatten(a,ab,abc,middle,depth+1);flatten(middle,bcd,cd,d,depth+1)
    while tokens:
        require(tokens.pop(0)=='C','only explicit cubic curves accepted')
        require(len(tokens)>=6,'incomplete cubic')
        values=[float(tokens.pop(0)) for _ in range(6)]
        b,c,d=[tuple(values[i:i+2]) for i in (0,2,4)]
        flatten(point,b,c,d);point=d
    return result


def project37(p):return [round(p[0],6),round(p[1]*.76,6)]


def deck_edges(number,elements,road):
    deck={'12':('timber-crossing',10),'15':('viaduct',19)}.get(number)
    if deck is None:return None
    outline=legacy.point_pairs(elements[deck[0]][deck[1]].get('d'))
    half=len(outline)//2
    left=[[x*.64,y*.64] for x,y in outline[:half]]
    right=[[x*.64,y*.64] for x,y in reversed(outline[half:])]
    centers=[[(a[k]+b[k])/2 for k in (0,1)] for a,b in zip(left,right)]
    lengths=legacy.arc_lengths(road)
    positions=[]
    for center in centers:
        error,distance=legacy.nearest_distance(center,road,lengths)
        require(error<.025,f'bridge deck projection mismatch: {number}')
        positions.append(distance)
    require(all(a<b for a,b in zip(positions,positions[1:])),f'bridge deck direction mismatch: {number}')
    def edges(point):
        _,distance=legacy.nearest_distance(point,road,lengths)
        if positions[0]<=distance<=positions[-1]:
            return legacy.rounded(legacy.at_distance(left,positions,distance)),legacy.rounded(legacy.at_distance(right,positions,distance))
        return None
    return edges


def geometry37(root,source36):
    es=legacy.index_svg(root);old=legacy.index_svg(source36)
    contract=json.loads(es['network-contract'].text)
    numbering=json.loads(old['numbered-road-review-contract'].text)['routes']
    baseline=legacy.build_network(source36)
    expected={r['id']:r for r in baseline['routes']}
    require(contract['worldToViewSvgMatrix']==[1,0,0,.76,0,0],'37 projection mismatch')
    require(contract['viewBox']==[0,0,640,1459.2],'37 viewBox mismatch')
    require(len(contract['routes'])==17,'37 route count mismatch')
    nodes={k:project37(v['pawnStop']) for k,v in contract['stationLayout'].items()}
    require(set(nodes)==set(baseline['nodes']),'37 station mapping mismatch')
    cells={e.get('id'):e for e in es['layer-step-cells']}
    require(len(cells)==170,'37 step count mismatch')
    segments=[];seen=set();used=set()
    for route in sorted(contract['routes'],key=lambda route:route['id']):
        number=route['id'];rid=numbering.get(number)
        require(rid==route['name'] and rid not in seen,f'route mapping mismatch: {number}')
        seen.add(rid);ref=expected[rid]
        require(all(route[k]==ref[k] for k in ('from','to','steps')),f'route direction/count mismatch: {number}')
        require(route['twoWay'] and route['expectedArcLength']==route['steps']*32,f'route length mismatch: {number}')
        require(len(route['ends'])==route['steps']+1,f'route boundary count mismatch: {number}')
        road=cubic_points(es['road-'+number].get('d'))
        require(abs(legacy.arc_lengths(road)[-1]-route['steps']*32)<.2,f'road length mismatch: {number}')
        require(math.dist(project37(road[0]),nodes[route['from']])<.0001 and
                math.dist(project37(road[-1]),nodes[route['to']])<.0001,f'road direction mismatch: {number}')
        projected=legacy.point_pairs(es['projected-'+number].get('d'))
        logical_controls=legacy.point_pairs(es['road-'+number].get('d'))
        require(len(projected)==len(logical_controls) and all(math.dist(a,project37(b))<.0001 for a,b in zip(projected,logical_controls)),f'projected road mismatch: {number}')
        bridge=deck_edges(number,es,[project37(p) for p in road])
        route_segments=[]
        for i in range(1,route['steps']+1):
            cid=f'step-{number}-{i:02d}';require(cid in cells,f'missing step: {cid}')
            cell=cells[cid];used.add(cid)
            require(cell.get('data-road')==number,f'step route mismatch: {cid}')
            logical=cubic_points(cell.get('d'))
            require(math.dist(logical[0],route['ends'][i-1])<.0001 and math.dist(logical[-1],route['ends'][i])<.0001,f'step boundary mismatch: {cid}')
            samples=[project37(p) for p in logical]
            samples[0]=project37(route['ends'][i-1]);samples[-1]=project37(route['ends'][i])
            if i==1:samples[0]=nodes[route['from']]
            if i==route['steps']:samples[-1]=nodes[route['to']]
            route_segments.append({'id':f'step-{rid}-{i:02d}','route':rid,'index':i,
                                  'from':route['from'] if i==1 else f'{rid}:{i-1}',
                                  'to':route['to'] if i==route['steps'] else f'{rid}:{i}',
                                  'samples':samples})
        # Shared endpoint tangents make adjoining ribbons meet without a crack.
        for n,s in enumerate(route_segments):
            points=s['samples'];left=[];right=[]
            width=float(es['painted-road-'+number][1].get('stroke-width'))*.64
            for i,p in enumerate(points):
                before=points[i-1] if i else (route_segments[n-1]['samples'][-2] if n else points[0])
                after=points[i+1] if i+1<len(points) else (route_segments[n+1]['samples'][1] if n+1<len(route_segments) else points[-1])
                dx,dy=after[0]-before[0],after[1]-before[1];length=math.hypot(dx,dy)
                edge=bridge(p) if bridge else None
                if edge:
                    # Align the deck's source sides with the route's left/right normal.
                    if (edge[0][0]-p[0])*(-dy)+(edge[0][1]-p[1])*dx<0:edge=edge[::-1]
                    left.append(edge[0]);right.append(edge[1]);continue
                normal=(-dy/length*width/2,dx/length*width/2)
                left.append([round(p[k]+normal[k],6) for k in (0,1)])
                right.append([round(p[k]-normal[k],6) for k in (0,1)])
            s['polygon']=left+right[::-1]
        segments.extend(route_segments)
    require(used==set(cells),'unknown extra steps')
    result={'width':640,'height':1459.2,'nodes':nodes,'routes':baseline['routes'],'segments':segments,
            'panda':baseline['panda'],'background':'#101c58'}
    require(topology(result)==topology(baseline),'37 shared topology mismatch')
    return result


def document_like(root):
    result=ET.Element(SVG+'svg',dict(root.attrib))
    defs=root.find(SVG+'defs')
    if defs is not None:result.append(copy.deepcopy(defs))
    return result


def remove_hidden(root):
    for parent in list(root.iter()):
        for child in list(parent):
            if child.tag in (SVG+'metadata',SVG+'title',SVG+'desc') or child.get('id')=='actor' or 'display:none' in child.get('style','').replace(' ','') or child.get('display')=='none':
                parent.remove(child)
    return root


def split_at(root,target):
    """Split the original tree at one group, preserving ancestor attributes."""
    before=document_like(root);after=document_like(root);found=False
    def split(node):
        nonlocal found
        if node is target:
            found=True;return None,None
        a=ET.Element(node.tag,dict(node.attrib));b=ET.Element(node.tag,dict(node.attrib))
        if not len(node):
            return (None,copy.deepcopy(node)) if found else (copy.deepcopy(node),None)
        for child in node:
            aa,bb=split(child)
            if aa is not None:a.append(aa)
            if bb is not None:b.append(bb)
        return (a if len(a) else None,b if len(b) else None)
    for child in root:
        if child.tag==SVG+'defs':continue
        a,b=split(child)
        if a is not None:before.append(a)
        if b is not None:after.append(b)
    require(found,'split target missing')
    return before,after


def road_svg(root,element,transform,clip=None):
    result=document_like(root)
    g=ET.SubElement(result,SVG+'g',{'transform':transform})
    if clip:g.set('clip-path',clip)
    g.append(copy.deepcopy(element));legacy.prune_definitions(result)
    return result


def bounds_for_path(path,transform,pad=0):
    points=legacy.point_pairs(path)
    a,b,c,d,e,f=transform
    points=[(a*x+c*y+e,b*x+d*y+f) for x,y in points]
    xs,ys=zip(*points)
    return [min(xs)-pad,min(ys)-pad,max(xs)-min(xs)+2*pad,max(ys)-min(ys)+2*pad]


def adapter36(source):
    geometry=legacy.build_network(source)
    baseline=json.loads((ROOT/'assets/walkable_path/network.json').read_text())
    require(geometry==baseline,'v137 numeric baseline changed')
    geometry.pop('vectors')  # The hybrid catalog alone owns runtime asset references.
    artwork=legacy.build_artwork(source);root=artwork['map'];es=legacy.index_svg(root)
    target=es['layer-road-surface'];base,decoration=split_at(root,target)
    # Wear is above the vector surface but below the later original decorations.
    wear=ET.Element(SVG+'g',{'transform':es['rts-world-view'].get('transform'),'clip-path':target.get('clip-path')})
    wear.append(copy.deepcopy(es['layer-road-wear']));decoration.insert(1,wear)
    commands=[];transform=[1,0,-.078,.78,108.42,0]
    source_paths=[]
    for group in ('layer-road-edges','layer-road-material'):
        for path in es[group]:
            source_paths.append((path,[(sub,bounds_for_path(sub,transform)) for sub in re.findall(r'M[^M]+',path.get('d'))]))
    # Keep overlapping subpaths in ONE original fill operation; separate painting
    # would apply semi-transparent road shadows twice at every junction.
    for y in range(0,math.ceil(geometry['height']),256):
        for x in range(0,math.ceil(geometry['width']),256):
            bounds=[x,y,min(256,geometry['width']-x),min(256,geometry['height']-y)]
            group=ET.Element(SVG+'g')
            for path,parts in source_paths:
                selected=[d for d,b in parts if b[0]<x+bounds[2] and b[0]+b[2]>x and b[1]<y+bounds[3] and b[1]+b[3]>y]
                if selected:
                    p=copy.deepcopy(path);p.set('d',' '.join(selected));group.append(p)
            if len(group):
                commands.append({'svg':road_svg(root,group,es['rts-world-view'].get('transform'),target.get('clip-path')),
                                 'bounds':bounds,'clipBounds':True})
    return MapSource('alkony36','Klasszikus',geometry,{'base':base,'decoration':decoration,'foreground':artwork['foreground']},
                     {'commands':commands},(255,773,90,90),root)


def adapter37(source,source36):
    geometry=geometry37(source,source36);root=remove_hidden(copy.deepcopy(source))
    root.set('width','640');root.set('height','1459.2')
    reference=copy.deepcopy(root)
    es=legacy.index_svg(root);target=es['roads'];foreground=document_like(root)
    # Keep external lamp glows at their source position, before later stations.
    # Their tint on already-painted near rails is derived with SOURCE_ATOP:
    # G over F over B == (G atop F) over G over B, retaining F's alpha.
    for key,start,count,lamps in [('viaduct',147,169,(151,166)),('timber-crossing',65,83,(69,80))]:
        group=es[key];require(len(group)==count,f'{key} rail source changed')
        for ancestor in (root,es['tracks'],group):
            require(not any(k in ancestor.attrib for k in ('opacity','style','filter','mask','clip-path')),
                    f'{key} composite ancestor context changed')
        near=ET.SubElement(foreground,SVG+'g',{'transform':group.get('transform')})
        for index,child in list(enumerate(group))[start:]:
            if index not in lamps:
                near.append(copy.deepcopy(child));group.remove(child);continue
            require(set(child.attrib)=={'transform'} and len(child)==7,f'{key} lamp context changed')
            original=list(child)
            solid=ET.SubElement(near,child.tag,child.attrib)
            for i,item in enumerate(original):
                if i not in (4,5):solid.append(copy.deepcopy(item));child.remove(item);continue
                require(item.tag==SVG+'ellipse' and item.get('fill')==('url(#aura)' if i==4 else 'url(#sun)'),
                        f'{key} lamp glow changed')
                tint=ET.SubElement(foreground,SVG+'g',{'transform':group.get('transform'),
                     'data-hybrid-composite':'atop','data-hybrid-source':f'{key}:{index}:{i}'})
                ET.SubElement(tint,child.tag,child.attrib).append(copy.deepcopy(item))
                near=ET.SubElement(foreground,SVG+'g',{'transform':group.get('transform')})
                solid=ET.SubElement(near,child.tag,child.attrib)
    # Kockavölgy's later violet halo crosses the middle of the viaduct. Keep
    # its original in decoration and derive only its tint on near-rail alpha.
    field=es['basalt-field']
    require(field.get('transform')=='scale(0.64)','violet halo transform changed')
    violet=[n for n in field if n.get('fill')=='url(#purple)']
    require(len(violet)==1 and violet[0].attrib=={'cx':'468','cy':'963','rx':'150','ry':'108',
            'fill':'url(#purple)','opacity':'0.14'},'violet halo source changed')
    tint=ET.SubElement(foreground,SVG+'g',{'transform':field.get('transform'),
         'data-hybrid-composite':'atop','data-hybrid-source':'basalt-field:purple'})
    tint.append(copy.deepcopy(violet[0]))
    # In the source the atmosphere follows the actor: keep that occlusion.
    atmosphere=es['atmosphere'];root.remove(atmosphere);foreground.append(atmosphere)
    shadows=es['path-shadows'];es['tracks'].remove(shadows)
    base,decoration=split_at(root,target)
    for plane in (base,decoration,foreground):legacy.prune_definitions(plane)
    commands=[]
    require(len(shadows)==51,'37 road-edge group changed')
    # The source calls these shadows, but the third stroke is the solid road edge.
    # Preserve all shadow/edge passes before all material passes, including joins.
    for i in range(17):
        group=ET.Element(SVG+'g')
        for path in list(shadows)[i*3:i*3+3]:group.append(copy.deepcopy(path))
        commands.append({'svg':road_svg(root,group,'scale(.64)'),
                         'bounds':bounds_for_path(group[0].get('d'),[.64,0,0,.64,0,0],7.68)})
    for child in target:
        number=child.get('id').removeprefix('painted-road-')
        pad=max(float(p.get('stroke-width','0')) for p in child)*.64/2
        commands.append({'svg':road_svg(root,child,'scale(.64)'),
                         'bounds':bounds_for_path(child[0].get('d'),[.64,0,0,.64,0,0],pad),'routeNumber':number})
    return MapSource('alkony37','Hegyvidék',geometry,{'base':base,'decoration':decoration,'foreground':foreground},
                     {'commands':commands},(180,990,150,150),reference)


def load_maps():
    source36=legacy.load_source();raw=SOURCE37.read_bytes();validate_blob(raw,BLOB37)
    validate_blob((ROOT/'assets/walkable_path/panda.svg').read_bytes(),'965042971152b4d03065751023a304b39cca776d')
    return adapter36(source36),adapter37(ET.fromstring(raw),source36)
