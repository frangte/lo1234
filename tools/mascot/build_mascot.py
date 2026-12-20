"""lo1234 muffin v3: rounded body, line face, stick limbs, 3/4 view facing right.
Usage: python3 mascot5.py OUT_DIR [OUT_DIR ...]"""
import sys, os
K = '#111'
S = f'stroke="{K}" stroke-linecap="round" stroke-linejoin="round" fill="none"'
CUP = 'M25 73 L95 73 C94 84 91 98 88 105 C86 110 81 112 60 112 C39 112 34 110 32 105 C29 98 26 84 25 73Z'
DOME = ('M24 74 C12 74 9 59 19 54 C15 41 29 31 40 37 C44 25 62 21 69 32 '
        'C79 23 97 30 94 44 C106 46 109 63 98 72 C92 78 78 79 60 79 C42 79 30 78 24 74Z')
HALO = ('<filter id="halo" x="-30%" y="-30%" width="160%" height="160%"><feMorphology in="SourceAlpha" operator="dilate" radius="1.4" result="d"/>'
        '<feFlood flood-color="#fff"/><feComposite in2="d" operator="in"/><feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>')
ARMS = dict(
    jump=('M29 88 L9 77', 'M91 87 L109 70'),
    up=('M29 88 L10 75', 'M91 87 L108 68'),
    down=('M29 89 L19 101', 'M91 89 L101 101'),
    hips=('M29 85 L19 92 L27 99', 'M91 85 L101 92 L93 99'),
    cheeks=('M30 88 L41 98', 'M90 88 L84 99'),
    wave=('M29 89 L19 101', 'M91 87 L109 70'),
    out=('M29 87 L10 83', 'M91 86 L111 80'),
)
LEGS = dict(
    back=('M49 109 L42 118.5 L33 122', 'M72 108 L67 119.5 L58 124'),
    tuck=('M48 109 L40 115 L47 121', 'M72 108 L80 114 L73 120.5'),
    stand=('M49 109 L47 123', 'M72 109 L74 123'),
    wide=('M48 109 L42 123', 'M73 109 L79 123'),
    kick=('M49 109 L48 123', 'M72 108 L80 114 L75 120'),
)
def stick(d, w=4.6):
    return (f'<path d="{d}" stroke="#fff" stroke-width="{w + 4.9}" stroke-linecap="round" stroke-linejoin="round" fill="none"/>'
            f'<path d="{d}" {S} stroke-width="{w}"/>')
def chip(x, y, r=0):
    return (f'<path d="M{x-3.4} {y} C{x-3.4} {y-2.6} {x+3.4} {y-3} {x+3.4} {y} C{x+3.4} {y+2.4} {x-3.4} {y+2.6} {x-3.4} {y}Z" '
            f'fill="{K}" transform="rotate({r} {x} {y})"/>')
def L(d, w=3.2): return f'<path d="{d}" {S} stroke-width="{w}"/>'
BLUSH = ''.join(L(f'M{x} 99 q1.3 -1.1 2.1 -3', 1.8) for x in (49, 52.2, 78, 80.6))
# face pieces, 3/4 view: near eye x56, far eye x76, mouth centre ~66
FACE = dict(
    vui=L('M56 84.5 V90.5', 3.4) + L('M76 85 V90', 3.1) + L('M59.5 94.5 Q66.5 102 72.5 94.5', 3) + BLUSH,
    cuoi=L('M52 89 L56 85 L60 89') + L('M72.5 89 L76 85.5 L79.5 89', 3) + L('M58 93.5 Q66 99 74 93.5 Q66 106 58 93.5Z', 3) + BLUSH,
    buon=L('M52 82 L59 80.5', 2.6) + L('M73.5 80.5 L79 82', 2.4) + L('M56 86 V91', 3.2) + L('M76 86.5 V90.5', 3)
         + L('M61 100 Q66 95.5 71 100', 3)
         + f'<path d="M54 94.5 Q51.5 99 53 101 Q54.6 102.4 56.2 101 Q57.2 99 54 94.5Z" fill="#fff" stroke="{K}" stroke-width="1.9" stroke-linejoin="round"/>',
    ngacnhien=L('M52 79 L59 77.5', 2.6) + L('M73.5 77.5 L79 79', 2.4) + L('M56 83 V91', 3.4) + L('M76 83.5 V90.5', 3.1)
              + f'<ellipse cx="66" cy="98" rx="3.2" ry="4" fill="none" stroke="{K}" stroke-width="2.8"/>' + BLUSH,
    yeu=L('M52.5 86.5 Q52.5 84 55 84.6 L56 85.6 L57 84.6 Q59.5 84 59.5 86.5 Q59.5 88.5 56 91 Q52.5 88.5 52.5 86.5Z', 2.6)
        + L('M73.5 86.8 Q73.5 84.6 75.6 85.1 L76.4 86 L77.2 85.1 Q79.3 84.6 79.3 86.8 Q79.3 88.6 76.4 90.8 Q73.5 88.6 73.5 86.8Z', 2.4)
        + L('M59.5 94.5 Q66.5 102 72.5 94.5', 3) + BLUSH,
    ngu=L('M52.5 88 Q56 90.5 59.5 88', 3) + L('M73 88 Q76 90.2 79 88', 2.8) + L('M63.5 97.5 Q66 98.8 68.5 97.5', 2.8) + BLUSH,
    gian=L('M51 80.5 L59.5 84', 3) + L('M80 81 L72.5 84.5', 2.8) + L('M56 86 V91.5', 3.4) + L('M76 86.5 V91', 3.1)
         + L('M59.5 99 L63 96.5 L66.5 99 L70 96.5 L73.5 99', 2.8),
    nhay=L('M56 84.5 V90.5', 3.4) + L('M72.5 85 L77 87.5 L72.5 90', 3) + L('M59.5 94.5 Q66.5 102 72.5 94.5', 3) + BLUSH,
)
EXTRA = dict(
    cuoi=L('M10 40 L4 36 M13 30 L9 23 M106 22 L110 15 M112 32 L119 29', 2.8),
    buon=L('M90 4 Q86 -2 92 -4 Q94 -10 101 -7 Q106 -11 109 -5 Q115 -4 112 2 Z', 2.6)
         + L('M95 8 L94 12 M103 8 L102 12', 2.4),
    ngacnhien=L('M108 4 V15', 4.5) + f'<circle cx="108" cy="21" r="2.4" fill="{K}"/>' ,
    yeu=f'<path d="M104 18 C97 13 99 6 104 10 C109 6 111 13 104 18Z" fill="{K}" stroke="{K}" stroke-width="1.5" stroke-linejoin="round"/>'
        + L('M114 4 Q114 2 116 2.6 L116.6 3.2 L117.2 2.6 Q119.2 2 119.2 4 Q119.2 5.6 116.6 7.4 Q114 5.6 114 4Z', 2),
    ngu=L('M96 14 H104 L96 22 H104', 3) + L('M108 2 H114 L108 8 H114', 2.6),
    gian=L('M104 6 Q107 10 104 14 M114 6 Q111 10 114 14 M105 5 Q109 8 113 5 M105 15 Q109 12 113 15', 2.8),
    nhay=L('M110 34 V44 M105 39 H115', 2.6),
)
# pose: arms, legs, rotation, lift, ground marks
POSE = dict(
    vui=('jump', 'back', -7, 10, 'M62 121 L64 127 M73 120 L76 125.5 M51 122 L52 128'),
    cuoi=('up', 'tuck', -4, 12, 'M48 124 L47 129.5 M60 124 V130 M72 124 L73 129.5'),
    buon=('down', 'stand', 4, 0, ''),
    ngacnhien=('out', 'stand', -3, 5, 'M44 126 L42 131 M76 126 L78 131'),
    yeu=('up', 'kick', 5, 0, ''),
    ngu=('down', 'stand', -4, 0, ''),
    gian=('hips', 'wide', 0, 0, ''),
    nhay=('wave', 'kick', 3, 0, ''),
)
def build(mood):
    arms, legs, rot, lift, marks = POSE[mood]
    pleats = L('M42 81 Q42.5 96 43.5 109.5', 2.6) + L('M86 80.5 Q85.2 95 82.5 108.5', 2.6)
    chips = chip(48, 50, -20) + chip(70, 43, 15) + chip(84, 59) + chip(33, 60, 25) + chip(60, 61, -5)
    body = (''.join(stick(d) for d in LEGS[legs]) + ''.join(stick(d) for d in ARMS[arms])
            + f'<path d="{CUP}" fill="#fff" stroke="{K}" stroke-width="4.6" stroke-linejoin="round"/>' + pleats
            + f'<path d="{DOME}" fill="#fff" stroke="{K}" stroke-width="4.6" stroke-linejoin="round"/>' + chips + FACE[mood])
    sh = 18 - lift * 0.4
    ground = f'<ellipse cx="60" cy="131" rx="{sh:.1f}" ry="2.6" fill="#888" opacity=".35"/>'
    if marks: ground += f'<path d="{marks}" stroke="#999" stroke-width="2.6" stroke-linecap="round" fill="none"/>'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-15 -14 150 150">{ground}'
            f'<g transform="translate(0 {-lift}) rotate({rot} 60 100)">{body}</g>'
            f'{halo(EXTRA.get(mood, ""))}{EXTRA.get(mood, "")}</svg>')
import re
def halo(svg):
    """White outline copy drawn under the effect so it reads on dark backgrounds (no SVG filters: flutter_svg ignores them)."""
    if not svg: return ''
    h = svg.replace(K, '#fff')
    h = re.sub(r'stroke-width="([\d.]+)"', lambda m: f'stroke-width="{float(m.group(1)) + 3.4:.1f}"', h)
    h = h.replace('<circle ', '<circle stroke="#fff" stroke-width="3.4" ')
    return h
MOODS = ['vui', 'cuoi', 'buon', 'ngacnhien', 'yeu', 'ngu', 'gian', 'nhay']
if __name__ == '__main__':
    for out in sys.argv[1:] or ['m5']:
        os.makedirs(out, exist_ok=True)
        for k in MOODS:
            open(f'{out}/{k}.svg', 'w').write(build(k))
