"""Hand-drawn replacements for the pinned Alkony source's embedded illustrations.

Every drawing uses a 100 × 100 local canvas, fitted to its original image bounds.
The paths describe objects (branches, masonry, water, fabric), never image pixels.
"""
import math
import xml.etree.ElementTree as ET

SVG = '{http://www.w3.org/2000/svg}'
# One Alkony palette for all replacement materials.
P = dict(ink='#30243f', shade='#4f3c62', stone='#856686', stoneLight='#bb91b0',
         violet='#66468e', plum='#754b74', wood='#81514c', woodLight='#c48464',
         gold='#daa367', light='#ffe0a2', sandstone='#b38d7d', leaf='#626247', leafDark='#39443d',
         leafLight='#aa9760', water='#152560', blue='#5374cf', pink='#c77e9c')


def element(tag, **attributes):
    return ET.Element(SVG + tag, {key.replace('_', '-'): str(value) for key, value in attributes.items()})


def add(parent, tag, **attributes):
    child = element(tag, **attributes)
    parent.append(child)
    return child


def path(parent, d, fill, **attributes):
    return add(parent, 'path', d=d, fill=fill, **attributes)


def ellipse(parent, cx, cy, rx, ry, fill, **attributes):
    return add(parent, 'ellipse', cx=cx, cy=cy, rx=rx, ry=ry, fill=fill, **attributes)


def line(parent, d, color=None, width=1, **attributes):
    return path(parent, d, 'none', stroke=color or P['gold'], stroke_width=width,
                stroke_linecap='round', stroke_linejoin='round', **attributes)


def polygon(parent, points, fill, **attributes):
    return add(parent, 'polygon', points=points, fill=fill, **attributes)


def group(parent, transform=None):
    return add(parent, 'g', **({'transform': transform} if transform else {}))


def gradients():
    defs = element('defs')
    schemes = {
        'water': [('0', '#213570'), ('0.48', '#172c70'), ('1', '#101e55')],
        'grass': [('0', '#8a8654'), ('.5', '#74794e'), ('1', '#596745')],
        'glass': [('0', '#968bc7'), ('.45', '#7770a7'), ('1', '#3b3e62')],
        'magic': [('0', '#522e9a'), ('.5', '#6ee0ff'), ('1', '#5038b2')],
        'fur': [('0', '#fff0d5'), ('.5', '#eac9d3'), ('1', '#ba94b6')],
        'dark-fur': [('0', '#6a4b70'), ('.55', '#45324f'), ('1', '#30243f')],
        'balloon': [('0', '#ffe1a0'), ('.45', '#dd9c93'), ('1', '#895375')],
    }
    for key, stops in schemes.items():
        gradient = add(defs, 'linearGradient', id='vector-' + key, x1='0', y1='0', x2='0', y2='1')
        for offset, color in stops:
            add(gradient, 'stop', offset=offset, stop_color=color)
    glow = add(defs, 'radialGradient', id='vector-water-glow', cx='.09', cy='.22', r='.45',
               gradientTransform='translate(0 .02) scale(1 .66)')
    for offset, color, opacity in [('0', '#ffcf80', '.96'), ('.13', '#f3a77c', '.85'),
                                    ('.35', '#bf7199', '.65'), ('.7', '#75588e', '.3'), ('1', '#30417f', '0')]:
        add(glow, 'stop', offset=offset, stop_color=color, stop_opacity=opacity)
    return list(defs)


def conifer(g, variant):
    bend = [0, -3, 5, -2][variant - 1]
    path(g, f'M47 100 L48 24 L{50+bend} 1 L54 96 Z', P['wood'])
    line(g, f'M49 97 Q51 52 {50+bend} 5', P['woodLight'], 1.1)
    rows = 10 if variant != 3 else 8
    for row in range(rows):
        y = 12 + row * (76 / rows)
        center = 50 + bend * (1 - y / 100)
        span = (7 + row * 4.1) * (1 if variant != 3 else .88)
        left = center - span * (1.05 if variant == 3 else 1)
        right = center + span * (.82 if variant == 3 else 1)
        droop = 10 + row * .75
        path(g, f'M{center:.2f} {y-8:.2f} Q{left+span*.43:.2f} {y+4:.2f} {left:.2f} {y+droop:.2f} '
                f'L{left+span*.21:.2f} {y+droop-1:.2f} L{left+span*.08:.2f} {y+droop+5:.2f} '
                f'Q{center:.2f} {y+8:.2f} {right:.2f} {y+droop+3:.2f} '
                f'L{right-span*.2:.2f} {y+droop-3:.2f} L{right+1:.2f} {y+droop-1:.2f} '
                f'Q{center+span*.42:.2f} {y+2:.2f} {center:.2f} {y-8:.2f} Z', P['leafDark'])
        path(g, f'M{center:.2f} {y-6:.2f} Q{left+span*.5:.2f} {y+4:.2f} {left+2:.2f} {y+droop-1:.2f} '
                f'Q{center-5:.2f} {y+8:.2f} {center:.2f} {y+1:.2f} '
                f'Q{center+span*.4:.2f} {y+7:.2f} {right-2:.2f} {y+droop:.2f} '
                f'Q{center+span*.3:.2f} {y+1:.2f} {center:.2f} {y-6:.2f} Z', P['leaf'])
        line(g, f'M{left+3:.2f} {y+droop-2:.2f} Q{center-7:.2f} {y+4:.2f} {center:.2f} {y-3:.2f}', P['leafLight'], .8)
        for side in (-1, 1):
            for twig in (0.28, .5, .73):
                x = center + side * span * twig
                line(g, f'M{x:.2f} {y+twig*8:.2f} l{side*span*.12:.2f} 5 m{-side*span*.12:.2f} -5 l{side*span*.06:.2f} -3', P['leafLight'], .45, opacity='.65')


def water(g):
    add(g, 'rect', width=100, height=100, fill='url(#vector-water)')
    add(g, 'rect', width=100, height=100, fill='url(#vector-water-glow)')
    for i in range(75):
        y = 2 + i * 1.19 + math.sin(i * 1.7) * .4
        reach = max(3, 28 * (1 - y / 115))
        x = 10 + math.sin(i * 2.1) * 7
        length = reach * (.4 + .6 * abs(math.sin(i * .83)))
        line(g, f'M{max(0,x-length/2):.2f} {y:.2f} q{length/3:.2f} -.3 {length:.2f} 0',
             P['light'] if i < 21 else P['pink'], .035 + .035 * (i % 3), opacity=str(round(.25 * (1-y/110), 3)))
    for i in range(18):
        y = 20 + i * 4.5
        x = 38 + (i * 13.7) % 54
        line(g, f'M{x:.2f} {y:.2f} q5 -.3 10 0', '#6471a0', .12, opacity='.19')


def grass(g):
    add(g, 'rect', width=100, height=100, fill='url(#vector-grass)')
    # Broad soil washes replace the texture; the original fine-grass paths remain.
    for i in range(25):
        x, y = (i * 29.7) % 100, (i * 17.4) % 100
        path(g, f'M{x-9:.2f} {y:.2f} q8 -4 15 -1 t12 2 q-8 3 -16 1 Z',
             P['leafLight'] if i % 2 else P['leafDark'], opacity='.055')


def mountain(g, east=False):
    polygon(g, '1,91 15,68 28,54 41,29 52,4 65,25 74,46 86,62 99,91 73,98 32,99', P['stone'])
    for points, color in [
        ('1,91 41,29 34,66 18,87', P['plum']), ('18,87 52,4 47,43 34,66', P['gold']),
        ('52,4 65,25 58,33 55,22 47,43', P['light']), ('47,43 58,33 74,46 65,60', P['stoneLight']),
        ('52,4 61,52 73,98 65,60 58,33', P['violet']), ('34,66 47,43 40,76 29,97', '#bb7c9a'),
        ('61,52 86,62 99,91 79,86', P['shade']), ('40,76 61,52 57,93 29,97', P['stoneLight']),
        ('57,93 61,52 73,98', P['violet']), ('1,91 18,87 29,97', P['gold'])]:
        polygon(g, points, color)
    if not east:
        path(g, 'M8 92 Q24 82 40 92 T77 91 L91 96 L70 100 L20 100Z', P['leaf'], opacity='.8')
        small = group(g, 'translate(67 65) scale(.22 .3)');conifer(small, 1)


def rocks(g):
    for points, shade, top in [('5,71 16,37 38,24 54,50 49,83 22,94', P['stone'], '16,37 38,24 43,49 25,59'),
                               ('41,79 49,40 70,16 91,40 98,73 74,91', P['shade'], '49,40 70,16 78,43 64,63'),
                               ('3,88 10,69 29,63 43,80 36,98 15,100', P['plum'], '10,69 29,63 31,79 19,85')]:
        polygon(g, points, shade); polygon(g, top, P['stoneLight'])
    line(g, 'M16 37 L25 59 L22 84 M70 17 L64 63 L74 86', P['gold'], 1)


def reeds(g):
    ellipse(g, 50, 93, 44, 6, P['plum'])
    for i in range(11):
        x, height = 13 + i * 7, 45 + (i * 17) % 48
        line(g, f'M50 96 Q{x} {105-height} {x+3} {98-height}', P['gold'] if i%2 else P['leafLight'], 1.5)
        path(g, f'M50 96 Q{x-5} {85-height*.5} {x-9} {77-height*.5} Q{x+4} {83-height*.5} 50 96', P['leaf'])
        if i%2:
            ellipse(g, x+3, 98-height, 1.7, 5.3, P['woodLight'], transform=f'rotate(12 {x+3} {98-height})')
    for x,y in [(17,91),(26,88),(73,88),(84,91),(65,95)]:
        ellipse(g,x,y,3,2,P['pink'])


def skiff(g):
    ellipse(g, 52, 89, 46, 8, P['ink'], opacity='.24')
    path(g, 'M5 46 Q46 69 96 10 Q99 52 77 78 Q41 105 13 76 Z', P['wood'], stroke=P['gold'], stroke_width=2)
    path(g, 'M7 45 Q46 66 95 11 Q93 44 73 60 Q42 80 14 64Z', P['ink'])
    line(g, 'M7 45 Q46 65 96 11 M13 73 Q47 93 86 48', P['woodLight'], 3)
    for d in ['M18 53 L26 75','M34 55 L48 75','M55 46 L72 62','M75 30 L87 45']:
        line(g,d,P['gold'],2)
    line(g, 'M5 46 Q0 73 6 91 Q17 99 23 75', P['gold'], 1.4)


def crystal(g, x, y, size):
    polygon(g, f'{x},{y} {x-size*.4},{y-size*.8} {x-size*.2},{y-size*1.5} {x+size*.3},{y-size*1.8} {x+size*.5},{y-size*.6}', '#925bdd')
    polygon(g, f'{x},{y} {x-size*.2},{y-size*1.5} {x+size*.3},{y-size*1.8} {x+size*.15},{y-size*.6}', '#dcb8f3')


def crate(g, x=0, y=0, size=100):
    box=group(g,f'translate({x} {y}) scale({size/100})')
    polygon(box,'8,37 65,24 94,42 89,86 32,99 8,78',P['wood'])
    polygon(box,'8,37 65,24 94,42 32,57',P['woodLight'])
    line(box,'M32 57 L32 97 M8 50 L32 69 L91 54 M8 69 L32 84 L90 70 M18 42 L18 84 M77 35 L74 88',P['gold'],2)
    path(box,'M35 42 Q24 5 38 7 Q54 8 50 38 M48 40 Q52 0 64 6 Q78 14 61 39',P['shade'],stroke=P['woodLight'],stroke_width=5)
    ellipse(box,54,60,8,11,P['gold']);ellipse(box,54,60,4,7,P['wood'])


def reels(g):
    for x,y,color in [(24,63,P['violet']),(68,49,P['gold']),(54,78,P['plum'])]:
        add(g,'rect',x=x-13,y=y-24,width=26,height=34,fill=color)
        ellipse(g,x,y-24,17,7,P['woodLight']);ellipse(g,x,y+10,17,7,P['gold'])
        ellipse(g,x,y-24,7,3,P['ink'])
        for dy in (-15,-10,-5,0): line(g,f'M{x-12} {y+dy} q12 5 24 0',P['stoneLight'],.8)


def loom(g):
    ellipse(g,50,94,46,5,P['ink'],opacity='.2')
    path(g,'M12 37 Q12 4 51 3 Q89 2 91 37Z',P['violet'],stroke=P['woodLight'],stroke_width=3)
    line(g,'M20 33 Q23 10 51 10 Q78 10 83 33',P['gold'],1.3)
    for x,y in [(26,24),(36,17),(65,16),(77,24)]: ellipse(g,x,y,1,1,P['light'])
    path(g,'M53 11 A7 7 0 1 0 58 22 A5 5 0 0 1 53 11',P['gold'])
    path(g,'M23 39 L76 39 L64 77 L22 81Z','url(#vector-magic)')
    for i in range(16):
        x=25+i*3
        line(g,f'M{x} 40 Q{x-5} 62 {x-7} 79', '#9ce7ff' if i%3==0 else '#a978df',.65,opacity='.8')
    for x in (11,86):
        add(g,'rect',x=x,y=33,width=6,height=60,fill=P['wood'])
        add(g,'rect',x=x-3,y=89,width=13,height=7,fill=P['gold'])
        ellipse(g,x+3,32,5,4,P['gold'])
    for y in (35,80):
        line(g,f'M7 {y} L91 {y}',P['woodLight'],5);line(g,f'M8 {y-1} L91 {y-1}',P['gold'],1)
    ellipse(g,81,69,13,16,P['wood'],stroke=P['gold'],stroke_width=2)
    ellipse(g,81,69,2,3,P['gold'])
    for a in range(0,360,45):
        angle=math.radians(a);line(g,f'M81 69 L{81+12*math.cos(angle):.2f} {69+15*math.sin(angle):.2f}',P['gold'],1)
    for x,y,c in [(27,89,P['blue']),(39,90,P['pink']),(49,88,P['violet'])]:
        ellipse(g,x,y,7,7,c);line(g,f'M{x-4} {y-4} q8 1 7 9',P['stoneLight'],.7)


def dome(g, x, y, width, height):
    s=group(g,f'translate({x} {y}) scale({width/100} {height/100})')
    path(s,'M4 45 Q5 1 50 1 Q95 1 96 45 L96 90 Q50 106 4 90Z','url(#vector-glass)',stroke=P['woodLight'],stroke_width=2)
    path(s,'M8 44 Q13 14 40 8 Q20 29 22 62 L22 88 L11 87Z',P['stoneLight'],opacity='.35')
    for x1 in (18,34,50,66,82):
        line(s,f'M{x1} 94 L{x1} 44 Q{x1} 20 50 1',P['gold'],1.1)
    line(s,'M4 45 Q50 55 96 45 M4 68 Q50 79 96 68 M3 91 Q50 108 97 91',P['woodLight'],2)


def greenhouse(g):
    ellipse(g,50,96,47,4,P['ink'],opacity='.2')
    dome(g,30,3,66,91);dome(g,3,40,58,55)
    line(g,'M63 1 L63 7 M58 5 L68 5',P['gold'],2)
    path(g,'M43 96 L43 74 Q50 64 57 74 L57 95Z',P['wood'])
    line(g,'M46 96 L46 76 Q50 71 54 76 L54 96',P['gold'],1)
    for i in range(17):
        x=5+(i*29)%87;y=67+(i*13)%28
        ellipse(g,x,y,4,2,P['leafDark']);ellipse(g,x+2,y-3,3,2,P['leaf'])
        ellipse(g,x,y-5,1.6,1.8,P['pink'] if i%2 else P['gold'])
    for x,y in [(84,33),(88,39),(85,45),(91,49),(87,55),(92,60),(88,64)]:
        ellipse(g,x,y,3.8,4,P['violet']);ellipse(g,x-1,y-1,1.5,2,P['stoneLight'])


def portal(g):
    ellipse(g,50,95,46,4,P['ink'],opacity='.25')
    path(g,'M26 94 L26 45 Q27 17 51 15 Q78 16 79 45 L79 91Z','url(#vector-magic)',stroke='#83c8fa',stroke_width=2)
    for d in ['M37 92 Q30 71 49 61 T54 28','M59 93 Q81 70 60 59 T63 25','M44 76 Q73 74 66 48 Q60 34 48 43 Q31 52 54 58']:
        line(g,d,'#9aeaff',1.3)
    path(g,'M4 97 L5 38 Q7 4 51 3 Q94 5 96 38 L96 94 L76 98 L76 43 Q75 25 52 25 Q28 26 26 45 L26 96Z',P['stone'],stroke=P['shade'],stroke_width=2)
    for d in ['M5 38 L29 40','M7 57 L25 58','M6 76 L25 77','M76 40 L95 38','M78 59 L96 57','M77 78 L96 76','M26 11 L36 29','M76 11 L66 28','M42 4 L44 25','M61 4 L59 25']:
        line(g,d,P['gold'],1.6)
    polygon(g,'51,8 61,21 51,34 42,21',P['gold']);polygon(g,'51,13 56,21 51,28 47,21',P['pink'])
    line(g,'M10 34 Q17 10 42 9 M81 85 L89 85',P['stoneLight'],2)


def mountain_gate(g):
    ellipse(g,50,95,46,5,P['ink'],opacity='.2')
    path(g,'M12 95 L13 41 Q15 9 50 7 Q85 9 88 41 L88 95 L68 95 L68 43 Q67 27 50 27 Q33 27 32 43 L32 95Z',
         P['sandstone'],stroke=P['woodLight'],stroke_width=2)
    path(g,'M16 40 Q18 14 50 12 Q81 14 84 40 L75 40 Q71 23 50 22 Q29 23 25 40Z',P['gold'])
    for d in ['M14 42 L33 43','M13 59 L32 59','M13 77 L32 77','M68 43 L87 42','M68 59 L88 59','M68 77 L88 77','M29 17 L37 29','M70 17 L62 29','M50 10 L50 25']:
        line(g,d,P['wood'],1.2)
    for x in (11,77):
        add(g,'rect',x=x,y=64,width=14,height=28,fill=P['sandstone'])
        polygon(g,f'{x-3},62 {x+7},51 {x+17},62',P['gold'])
        path(g,f'M{x+3} 68 L{x+11} 68 L{x+11} 89 L{x+7} 85 L{x+3} 91Z',P['violet'],stroke=P['gold'],stroke_width=.6)
        line(g,f'M{x+7} 73 v8 m-2 -5 l2 2 l2 -2',P['gold'],.65)
        add(g,'rect',x=x-2,y=62,width=18,height=5,fill=P['gold'])
    for x,y,size in [(10,94,8),(87,94,8),(27,96,6)]:
        r=group(g,f'translate({x-8} {y-10}) scale({size/50})');rocks(r)


def mine(g):
    rocks(g)
    polygon(g,'10,57 56,35 94,57 83,68 42,48 16,67',P['woodLight'])
    polygon(g,'19,61 44,46 83,66 83,93 21,96',P['wood'])
    path(g,'M30 94 L30 70 L47 58 L66 70 L66 94Z',P['ink'])
    path(g,'M42 93 L42 75 Q50 61 58 75 L58 94Z',P['gold'])
    line(g,'M24 96 L24 64 L47 49 L75 66 L75 94 M22 65 L78 66',P['woodLight'],4)
    for x,y,s in [(8,79,9),(16,69,8),(80,90,7),(89,85,11),(12,90,9)]:crystal(g,x,y,s)
    line(g,'M32 99 L44 87 M64 99 L57 87',P['gold'],2)


def cart(g):
    for x in (27,75):ellipse(g,x,85,10,12,P['ink'],stroke=P['woodLight'],stroke_width=3)
    polygon(g,'4,37 89,27 97,64 18,78',P['wood'],stroke=P['gold'],stroke_width=2)
    line(g,'M8 45 L92 36 M13 62 L95 51 M29 37 L35 73 M70 30 L76 68',P['woodLight'],2)
    for x,y,s in [(22,40,13),(43,38,19),(59,34,16),(76,34,12)]:crystal(g,x,y,s)
    line(g,'M13 78 L91 65',P['gold'],3)


def castle(g):
    polygon(g,'2,97 11,76 31,70 40,49 71,56 95,83 100,97 72,100 31,99',P['shade'])
    polygon(g,'2,97 21,84 32,92 51,76 70,99',P['stone'])
    for x,y,w,h in [(15,49,13,40),(31,28,15,54),(66,41,14,47),(79,50,13,40),(48,12,17,73)]:
        add(g,'rect',x=x,y=y,width=w,height=h,fill=P['stone'],stroke=P['shade'],stroke_width=1)
        polygon(g,f'{x-3},{y+1} {x+w/2},{max(0,y-18)} {x+w+3},{y+1}',P['violet'],stroke=P['plum'],stroke_width=1)
        line(g,f'M{x-2} {y} L{x+w/2} {max(0,y-18)}',P['gold'],.8)
        for wy in range(y+8,y+h-5,12):
            path(g,f'M{x+w*.35} {wy+6} L{x+w*.35} {wy} Q{x+w*.5} {wy-4} {x+w*.65} {wy} L{x+w*.65} {wy+6}Z',P['gold'])
    polygon(g,'26,65 50,51 77,67 77,92 27,93',P['plum'])
    polygon(g,'24,65 50,47 79,65 74,69 50,55 29,70',P['violet'])
    path(g,'M44 95 L44 78 Q53 64 62 78 L62 94Z',P['wood'],stroke=P['gold'],stroke_width=2)
    path(g,'M49 94 L49 79 Q53 72 57 79 L57 94Z',P['light'])
    for x in (36,69):
        add(g,'rect',x=x,y=73,width=3,height=10,fill=P['gold'])
    line(g,'M49 94 L43 100 M61 94 L69 100',P['gold'],1.3)


def gatehouse(g):
    polygon(g,'12,94 12,39 47,22 84,41 84,94',P['stone'])
    polygon(g,'8,40 47,8 90,40 81,46 47,18 16,47',P['violet'],stroke=P['gold'],stroke_width=2)
    path(g,'M25 94 L25 63 Q48 28 71 63 L71 94Z',P['ink'],stroke=P['woodLight'],stroke_width=4)
    for x in range(29,72,8):line(g,f'M{x} 93 L{x} 59',P['gold'],1.2)
    line(g,'M24 76 L72 76 M24 88 L72 88',P['woodLight'],2)
    for x in (13,80):
        add(g,'rect',x=x-6,y=61,width=12,height=36,fill=P['plum'])
        path(g,f'M{x-4} 77 L{x-4} 66 L{x+4} 66 L{x+4} 77Z',P['light'])
    path(g,'M65 36 Q88 32 91 49 T86 71 Q71 64 73 49Z',P['plum'])
    for x,y in [(73,42),(84,42),(87,53),(79,56),(86,64)]:ellipse(g,x,y,4,2,P['pink'])


def station_shelter(g):
    polygon(g,'6,85 65,76 95,85 36,99',P['wood'])
    for x,y in [(14,36),(83,32),(35,46)]:
        add(g,'rect',x=x,y=y,width=4,height=44,fill=P['woodLight'])
        ellipse(g,x+2,y,4,2,P['gold'])
    path(g,'M2 36 Q10 12 35 13 L76 9 Q92 10 98 30 L40 45Z',P['plum'],stroke=P['woodLight'],stroke_width=2)
    for x in (17,30,44,58,72,85):line(g,f'M{x} 14 l11 20',P['gold'],.8)
    polygon(g,'14,50 30,46 32,74 15,76',P['wood'])
    for x in (17,24):add(g,'rect',x=x,y=53,width=4,height=12,fill=P['light'])
    line(g,'M47 64 L78 60 L78 65 L47 69 M50 69 L50 81 M75 65 L75 78',P['woodLight'],3)
    ellipse(g,88,49,3,6,P['light']);line(g,'M88 34 L88 43',P['gold'],1)
    for x in range(9,94,9):line(g,f'M{x} 32 l1 -5',P['gold'],.8)


def train(g):
    polygon(g,'3,88 88,69 99,76 16,99',P['wood'])
    line(g,'M3 90 L89 70 M15 97 L98 77',P['gold'],1.2)
    for x,y in [(24,80),(38,77),(51,74),(68,70),(84,67)]:
        ellipse(g,x,y,6,9,P['ink'],stroke=P['woodLight'],stroke_width=1.6)
        line(g,f'M{x-4} {y+5} L{x+4} {y-5} M{x-5} {y-2} L{x+5} {y+2}',P['gold'],.8)
    path(g,'M9 67 L11 48 Q13 33 26 34 L50 31 L57 63 L20 77Z',P['wood'],stroke=P['woodLight'],stroke_width=2)
    ellipse(g,17,53,10,14,P['gold']);ellipse(g,17,53,7,11,P['wood'])
    line(g,'M17 43 L17 63 M11 53 L23 53',P['gold'],1)
    path(g,'M27 37 L26 17 L36 15 L37 35Z',P['woodLight']);ellipse(g,31,16,8,3,P['gold'])
    path(g,'M45 34 L45 24 Q50 14 56 24 L56 61 L44 64Z',P['wood'])
    add(g,'rect',x=47,y=27,width=6,height=12,fill=P['gold'])
    polygon(g,'60,29 89,22 92,59 62,67',P['wood'],stroke=P['gold'],stroke_width=1)
    path(g,'M58 29 Q59 16 73 14 L88 12 Q97 13 97 25Z',P['plum'],stroke=P['woodLight'],stroke_width=1.8)
    for x,y in [(65,33),(74,31),(83,29)]:
        add(g,'rect',x=x,y=y,width=5,height=11,fill=P['light']);line(g,f'M{x+2.5} {y} v11',P['wood'],.6)
    line(g,'M59 49 L92 41 M25 63 L56 57 M33 79 L83 68',P['gold'],2)
    path(g,'M7 71 L4 87 L26 81Z',P['woodLight'])
    for x in (8,13,18):line(g,f'M{x} 84 l4 -13',P['gold'],1)


def observatory(g):
    polygon(g,'12,44 28,40 68,40 83,61 76,84 50,99 23,87 8,64',P['shade'])
    for points,c in [('12,44 34,44 23,87 8,64',P['stone']),('34,44 61,43 44,78 23,87',P['wood']),('61,43 83,61 76,84 50,99 44,78',P['ink'])]:polygon(g,points,c)
    path(g,'M51 40 L72 40 L73 64 Q62 86 51 64Z',P['wood'],stroke=P['gold'],stroke_width=1.5)
    for x in range(54,73,4):line(g,f'M{x} 46 L{x} 68',P['gold'],.8)
    line(g,'M51 55 L73 55 M53 65 L72 65',P['gold'],1)
    polygon(g,'13,43 45,33 84,42 58,55 19,51',P['woodLight'])
    path(g,'M24 39 L25 17 Q43 -4 61 17 L61 39Z',P['wood'],stroke=P['gold'],stroke_width=2)
    path(g,'M31 38 L31 19 Q43 6 55 19 L55 38Z','url(#vector-glass)')
    line(g,'M43 8 L43 39 M28 25 L57 25',P['gold'],1)
    path(g,'M19 18 Q43 -5 67 19 L61 22 Q43 4 25 23Z',P['woodLight'])
    scope=group(g,'rotate(24 58 30)')
    add(scope,'rect',x=40,y=26,width=47,height=8,fill=P['woodLight'],stroke=P['gold'],stroke_width=1)
    ellipse(scope,87,30,4,6,P['gold']);ellipse(scope,88,30,2,4,P['blue'])
    line(g,'M55 34 L47 48 M55 34 L64 46',P['gold'],2)
    for x,y in [(19,52),(35,50),(66,46)]:line(g,f'M{x} {y} v8',P['wood'],2)


def armillary(g):
    polygon(g,'21,91 68,88 86,96 66,100 18,98',P['stone'])
    polygon(g,'30,76 66,74 72,93 25,94',P['shade'])
    path(g,'M43 55 L42 78 Q52 86 63 77 L60 55Z',P['gold'])
    ellipse(g,51,43,32,30,P['water'],stroke=P['gold'],stroke_width=2)
    ellipse(g,51,43,36,13,'none',stroke=P['gold'],stroke_width=2,transform='rotate(-25 51 43)')
    ellipse(g,51,43,12,34,'none',stroke=P['gold'],stroke_width=2,transform='rotate(23 51 43)')
    line(g,'M28 66 L77 20 M51 7 L51 3',P['gold'],2)
    for x,y in [(40,30),(62,41),(46,53),(55,23)]:ellipse(g,x,y,1,1,P['light'])
    line(g,'M23 81 L71 81 M23 89 L72 89',P['gold'],1)


def waypost(g):
    path(g,'M44 99 L43 10 L54 2 L58 96Z',P['wood'],stroke=P['gold'],stroke_width=1)
    polygon(g,'17,21 73,12 94,23 76,36 17,42',P['woodLight'])
    polygon(g,'5,48 24,36 72,39 73,57 24,64',P['gold'])
    line(g,'M29 26 L71 22 M30 49 L60 48 M49 11 L50 94',P['wood'],1)
    for x,y in [(44,26),(52,48)]:ellipse(g,x,y,1.4,1.4,P['ink'])
    for x,y in [(26,87),(38,91),(69,93),(60,83)]:ellipse(g,x,y,7,3,P['leaf'])


def hangar(g):
    path(g,'M5 94 L5 53 Q8 17 50 17 Q94 17 95 53 L95 93Z',P['wood'],stroke=P['gold'],stroke_width=2)
    path(g,'M14 93 L14 55 Q16 29 50 29 Q83 29 86 55 L86 93Z',P['ink'])
    path(g,'M22 94 L22 56 Q24 38 50 38 Q75 38 78 56 L78 94Z',P['wood'],stroke=P['woodLight'],stroke_width=2)
    path(g,'M5 53 Q8 17 50 17 Q94 17 95 53 L86 53 Q80 28 50 28 Q20 28 14 53Z',P['plum'],stroke=P['gold'],stroke_width=1.7)
    for x in range(15,91,12):line(g,f'M{x} {40-15*math.sin(x/100*math.pi):.2f} l4 10',P['gold'],1)
    for x in (10,87):
        add(g,'rect',x=x,y=54,width=5,height=38,fill=P['woodLight'])
        path(g,f'M{x-3} 78 L{x-3} 65 Q{x+2} 57 {x+7} 65 L{x+7} 78Z',P['gold'])
        line(g,f'M{x+2} 62 L{x+2} 78',P['wood'],1)
    add(g,'rect',x=48,y=5,width=7,height=14,fill=P['woodLight']);ellipse(g,51.5,5,7,3,P['gold'])
    line(g,'M17 94 L83 94 M24 55 L76 55 M50 40 L50 93',P['gold'],1.3)
    ellipse(g,51,52,4,2,P['light']);line(g,'M51 39 L51 50',P['gold'],1)
    # The small hull stored inside the open arched shed is part of the source silhouette.
    ellipse(g,51,73,21,8,P['woodLight']);line(g,'M32 73 L70 73',P['gold'],1)


def airship(g):
    path(g,'M76 23 L95 14 Q92 29 98 35 L83 44 L96 55 L91 68 L75 56Z',P['plum'],stroke=P['gold'],stroke_width=1.2)
    ellipse(g,45,34,43,26,'url(#vector-balloon)',stroke=P['gold'],stroke_width=1)
    for x in (19,36,55,72):
        line(g,f'M{x} 13 Q{x-9} 34 {x} 55',P['woodLight'],1)
    line(g,'M3 34 Q45 44 87 34 M4 30 Q45 21 86 30',P['gold'],1)
    for x,y in [(17,55),(35,59),(58,58),(73,53)]:line(g,f'M{x} {y} L{x-1} 76',P['wood'],1.2)
    path(g,'M17 74 Q43 82 75 69 L70 91 Q43 106 21 89Z',P['wood'],stroke=P['gold'],stroke_width=1.5)
    path(g,'M19 76 Q43 84 74 72 L72 79 Q43 92 20 83Z',P['woodLight'])
    for x in (25,35,45,55,65):
        path(g,f'M{x} 87 L{x} 80 Q{x+3} 76 {x+6} 79 L{x+6} 86Z',P['light'])
    line(g,'M21 91 Q43 102 70 88',P['gold'],1)
    for x,y in [(14,65),(77,63)]:
        line(g,f'M{x} {y-7} L{x} {y}',P['gold'],1);ellipse(g,x,y+3,2,4,P['light'])


def panda(g):
    # Rear-facing seated panda: the original transparent margins and foot pin remain.
    ellipse(g,51,94,42,5,P['ink'],opacity='.14')
    ellipse(g,22,82,13,17,'url(#vector-dark-fur)',transform='rotate(-12 22 82)')
    ellipse(g,84,82,12,17,'url(#vector-dark-fur)',transform='rotate(12 84 82)')
    path(g,'M23 77 Q21 52 38 44 Q53 39 68 45 Q84 53 83 78 L75 90 L33 90Z','url(#vector-dark-fur)')
    path(g,'M26 78 Q34 69 52 70 Q73 69 80 79 Q88 95 70 99 L36 99 Q19 94 26 78Z','url(#vector-fur)')
    ellipse(g,30,12,12,12,'url(#vector-dark-fur)',transform='rotate(-17 30 12)')
    ellipse(g,75,12,12,12,'url(#vector-dark-fur)',transform='rotate(17 75 12)')
    path(g,'M22 33 Q22 9 50 8 Q76 7 81 31 Q88 48 72 56 Q50 65 31 54 Q18 48 22 33Z','url(#vector-fur)')
    path(g,'M27 29 Q28 17 40 13', 'none',stroke=P['light'],stroke_width=2,opacity='.6')
    ellipse(g,57,94,11,8,'url(#vector-fur)')
    for d in ['M30 61 Q34 65 33 68','M68 57 q4 3 4 7','M39 79 q5 -2 9 -1','M64 83 q5 1 8 4']:
        line(g,d,P['stoneLight'],.65,opacity='.35')


# Source-image ID → intentional vector illustration. All placements stay in the SVG.
DRAWINGS = {
    'alk35-prop-indigo_reflection': water,
    'grass-world-texture': grass,
    'alk35-prop-lookout_ridge_west': mountain,
    'alk35-prop-lookout_ridge_east': lambda g: mountain(g, east=True),
    'alk35-prop-shore_granite': rocks,
    'alk35-prop-holdsteg_skiff': skiff,
    'alk35-prop-reeds': reeds,
    'alk35-prop-fenyszovo_high_loom': loom,
    'alk35-prop-fenyszovo_reels': reels,
    'alk35-prop-vihar_orkanhaz': greenhouse,
    'alk35-prop-kocka_erctaro': mine,
    'alk35-prop-kocka_atjarokapu': portal,
    'alk35-prop-kocka_csille': cart,
    'alk35-prop-vampir_citadel': castle,
    'alk35-prop-vampir_gatehouse': gatehouse,
    'alk35-prop-csillagvonat_annex_detail_v4': station_shelter,
    'alk35-prop-csillagvonat_hero_detail_v4': train,
    'alk35-prop-forditott_obszervatorium_hero_detail_v4': observatory,
    'alk35-prop-forditott_obszervatorium_annex_detail_v4': armillary,
    'alk35-prop-waypost': waypost,
    'review-donor-hegykapu': mountain_gate,
    'dock34-hangar': hangar,
    'dock34-shipping-cargo': crate,
    'dock34-hangar-cargo': crate,
    'dock34-alkony-airship': airship,
    'look36-panda-bitmap': panda,
    **{f'south-conifer-{i}': (lambda g, variant=i: conifer(g, variant)) for i in range(1, 5)},
}


def replace_image(image):
    key = image.get('id')
    if key not in DRAWINGS:
        raise ValueError(f'no native vector replacement for visible image: {key}')
    attributes = {k: v for k, v in image.attrib.items()
                  if k not in ('x', 'y', 'width', 'height', 'filter', 'preserveAspectRatio') and not k.endswith('href')}
    attributes['data-vector-replacement'] = key
    replacement = ET.Element(SVG + 'g', attributes)
    local = group(replacement, f"translate({image.get('x', '0')} {image.get('y', '0')}) "
                  f"scale({float(image.get('width'))/100:.9f} {float(image.get('height'))/100:.9f})")
    DRAWINGS[key](local)
    replacement.tail = image.tail
    return replacement
