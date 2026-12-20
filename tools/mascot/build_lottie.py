"""lo1234 muffin emotes as Lottie, v2: anticipation/overshoot, jelly dome, shadow,
per-mood acting and small colour accents. Shapes come from lottie_shapes.py (approved SVG set).

usage: python3 build_lottie2.py OUT_DIR [OUT_DIR ...]
"""
import io
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lottie import NVector, objects  # noqa: E402
from lottie.objects import easing  # noqa: E402
from lottie.parsers.svg import parse_svg_file  # noqa: E402
from lottie_shapes import ARMS, BODY, FACE, FEET, K, POSE, arm, eye, heart, zee  # noqa: E402

FPS, FRAMES = 30, 60
OX, OY = 12, 22  # headroom for effects
CW, CH = 120 + 2 * OX, 124 + OY + 6
OUTS = sys.argv[1:] or ['web/public/lottie', 'mobile/assets/lottie']

# accents (the body stays black/white)
PINK, RED, BLUE, YELLOW, WHITE = '#FF9EB8', '#FF4D6D', '#5BC0FF', '#FFD23F', '#fff'

EASE = easing.Sigmoid()
OUT_EASE = easing.EaseOut(0.6)

# ---------- extra shapes ----------
CUP = (f'<path d="M24 70 L96 70 L88 108 Q60 113 32 108 Z" fill="#fff" stroke="{K}" stroke-width="5" stroke-linejoin="round"/>'
       + ''.join(f'<path d="M{x} 75 L{60 + (x - 60) * 0.86:.1f} 106" stroke="{K}" stroke-width="3" stroke-linecap="round"/>' for x in (34, 86)))
DOME = BODY[BODY.index('<path d="M20 72'):]  # dome + chocolate chips
FLUSH = f'<path d="M27 73 L93 73 L86 106 Q60 110 34 106 Z" fill="{RED}"/>'
SHADOW = '<ellipse cx="60" cy="118" rx="27" ry="4" fill="#000"/>'
BLUSH_PINK = f'<ellipse cx="40" cy="96" rx="6" ry="3.6" fill="{PINK}"/><ellipse cx="80" cy="96" rx="6" ry="3.6" fill="{PINK}"/>'


def star(x, y, r, c=YELLOW):
    q = r * 0.28
    return (f'<path d="M{x} {y - r} Q{x + q} {y - q} {x + r} {y} Q{x + q} {y + q} {x} {y + r} '
            f'Q{x - q} {y + q} {x - r} {y} Q{x - q} {y - q} {x} {y - r}Z" fill="{c}" stroke="{K}" stroke-width="1.6" stroke-linejoin="round"/>')


def drop(x, y, s=1.0, c=BLUE):
    return (f'<path d="M{x} {y - 6 * s} Q{x + 5 * s} {y + 1 * s} {x} {y + 4 * s} Q{x - 5 * s} {y + 1 * s} {x} {y - 6 * s}Z" '
            f'fill="{c}" stroke="{K}" stroke-width="1.6" stroke-linejoin="round"/>')


def red_heart(x, y, s=1.0):
    return heart(x, y, s).replace(f'fill="{K}"', f'fill="{RED}" stroke="{K}" stroke-width="{1.6 / s:.2f}" stroke-linejoin="round"')


CLOUD = (f'<g transform="translate(60 0) scale(.85) translate(-60 -16)"><path d="M40 22 C34 22 32 14 39 12 C40 5 50 3 54 9 C58 2 70 3 71 11 C79 10 82 20 75 22 Z" '
         f'fill="#fff" stroke="{K}" stroke-width="3" stroke-linejoin="round"/></g>')
PUFF = f'<circle cx="0" cy="0" r="5" fill="#fff" stroke="{K}" stroke-width="2.2"/><circle cx="6" cy="-3" r="4" fill="#fff" stroke="{K}" stroke-width="2.2"/>'
BUBBLE = f'<circle cx="67" cy="98" r="6" fill="#DFF3FF" stroke="{K}" stroke-width="1.8"/><circle cx="65" cy="96" r="1.6" fill="#fff"/>'
VEIN = f'<path d="M100 16 l7 7 m0 -7 l-7 7" stroke="{RED}" stroke-width="3.5" stroke-linecap="round"/>'
BANG = f'<path d="M103 10 v10 M103 25 v1" stroke="{K}" stroke-width="4" stroke-linecap="round"/>'
WAVE_LINES = f'<path d="M110 60 q4 4 0 8 M115 57 q6 7 0 14" stroke="{K}" stroke-width="2.2" fill="none" stroke-linecap="round"/>'


def burst(cx, cy, r1, r2, n=8):
    import math
    d = ''
    for i in range(n):
        a = math.pi * 2 * i / n - math.pi / 2
        d += f'M{cx + r1 * math.cos(a):.1f} {cy + r1 * math.sin(a):.1f} L{cx + r2 * math.cos(a):.1f} {cy + r2 * math.sin(a):.1f} '
    return f'<path d="{d}" stroke="{K}" stroke-width="2.6" stroke-linecap="round"/>'


# ---------- lottie plumbing ----------
def shape_layer(svg_inner, name):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {CW} {CH}" width="{CW}" height="{CH}"><g transform="translate({OX},{OY + 2})">{svg_inner}</g></svg>'
    an = parse_svg_file(io.StringIO(svg))
    layer = objects.ShapeLayer()
    layer.name = name
    for lyr in an.layers:
        layer.shapes.extend(lyr.shapes)
    return layer


def pivot(layer, x, y):
    layer.transform.anchor_point.value = NVector(x + OX, y + 2 + OY)
    layer.transform.position.value = NVector(x + OX, y + 2 + OY)


def keys(prop, pts, ease=EASE):
    pts = sorted(pts, key=lambda p: p[0])
    for f, v in pts:
        prop.add_keyframe(f, NVector(*v) if isinstance(v, (tuple, list)) else v, ease)


def loop(pts, period, until=FRAMES):
    out, t = [], 0
    while t < until:
        out += [(t + o, v) for o, v in pts if t + o <= until]
        t += period
    return out


def P(x, y):  # position in our coordinates
    return (x + OX, y + 2 + OY)


class Rig:
    def __init__(self, mood):
        self.mood = mood
        self.layers = []  # top first

    def add(self, layer, parent=True):
        layer.in_point, layer.out_point = 0, FRAMES
        self.layers.append((layer, parent))
        return layer

    def fx(self, svg, name, px, py, parent=True, pos=None, scale=None, op=None, rot=None):
        lyr = shape_layer(svg, name)
        pivot(lyr, px, py)
        t = lyr.transform
        if pos:
            keys(t.position, [(f, P(*v)) for f, v in pos])
        if scale:
            keys(t.scale, scale)
        if op:
            keys(t.opacity, op)
        if rot:
            keys(t.rotation, rot)
        return self.add(lyr, parent)


def hop(per, h, big=False):
    """Anticipation → stretch up → apex → squash landing → settle, as fractions of `per`."""
    sq = (107, 92) if big else (105, 94)
    st = (94, 108) if big else (96, 105)
    land = (108, 91) if big else (105, 94)
    scale = [(0, (100, 100)), (per * .18, sq), (per * .38, st), (per * .55, (99, 101)), (per * .75, land), (per * .88, (98, 102)), (per, (100, 100))]
    pos = [(0, 0), (per * .18, 0), (per * .38, -h * .8), (per * .55, -h), (per * .75, 0), (per, 0)]
    return scale, pos


def build(mood):
    r = Rig(mood)
    pose = POSE[mood]
    eyes_svg, rest_svg, eye_y = FACE[mood]
    if mood == 'yeu':
        eyes_svg = red_heart(49, 88) + red_heart(71, 88)

    # ----- whole-body timeline: (scale pts, y-offset pts, rotation pts) -----
    sc, dy, rot = [(0, (100, 100)), (FRAMES, (100, 100))], [(0, 0), (FRAMES, 0)], None
    if mood in ('vui', 'nhay'):
        s1, p1 = hop(30, 6)
        sc, dy = loop(s1, 30), loop(p1, 30)
        rot = [(0, 0), (15, -4), (45, 4), (60, 0)]
    elif mood == 'cuoi':
        s1, p1 = hop(15, 4, big=True)
        sc, dy = loop(s1, 15), loop(p1, 15)
        rot = loop([(0, -3), (7.5, 3), (15, -3)], 15)
    elif mood == 'yeu':
        s1, p1 = hop(30, 3)
        sc, dy = loop(s1, 30), loop(p1, 30)
        rot = [(0, -6), (30, 6), (60, -6)]
    elif mood == 'ngacnhien':
        sc = [(0, (100, 100)), (6, (110, 88)), (12, (90, 112)), (18, (100, 100)), (24, (110, 89)), (30, (97, 103)), (36, (100, 100)), (60, (100, 100))]
        dy = [(0, 0), (6, 0), (12, -14), (18, -16), (24, 0), (60, 0)]
        rot = [(0, 0), (12, -5), (24, 0), (60, 0)]
    elif mood == 'buon':
        sc = [(0, (100, 100)), (30, (103, 95)), (60, (100, 100))]
        dy = [(0, 0), (30, 1.5), (60, 0)]
        rot = [(0, 0), (30, -2), (60, 0)]
    elif mood == 'ngu':
        sc = [(0, (100, 100)), (30, (104, 97)), (60, (100, 100))]
        rot = [(0, -3), (30, 3), (60, -3)]
    elif mood == 'gian':
        shake = [(0, 0)] + [(i, 2.5 if i % 4 == 2 else -2.5) for i in range(2, 24, 2)] + [(24, 0), (60, 0)]
        sc = [(0, (100, 100)), (24, (100, 100)), (30, (108, 90)), (36, (98, 103)), (42, (100, 100)), (60, (100, 100))]
        dy = [(0, 0), (24, 0), (27, -5), (30, 0), (60, 0)]

    rig = objects.NullLayer()
    rig.name = 'rig'
    pivot(rig, 60, 112)
    keys(rig.transform.scale, sc)
    if mood == 'gian':
        keys(rig.transform.position, [(f, P(60 + x, 112)) for f, x in shake[:-2]] + [(f, P(60, 112 + y)) for f, y in dy if f >= 24])
    else:
        keys(rig.transform.position, [(f, P(60, 112 + y)) for f, y in dy])
    if rot:
        keys(rig.transform.rotation, rot)

    # ----- effects in front -----
    if mood in ('vui', 'nhay'):
        r.fx(star(16, 40, 7), 'sparkle-1', 16, 40, parent=False, scale=loop([(0, (0, 0)), (6, (110, 110)), (12, (0, 0))], 30), rot=[(0, 0), (60, 180)])
        r.fx(star(106, 30, 5), 'sparkle-2', 106, 30, parent=False, scale=loop([(0, (0, 0)), (15, (0, 0)), (21, (110, 110)), (27, (0, 0))], 30), rot=[(0, 0), (60, -180)])
    if mood == 'nhay':
        r.fx(star(86, 80, 5), 'wink-star', 86, 80, scale=loop([(0, (30, 30)), (5, (120, 120)), (10, (80, 80)), (20, (30, 30))], 20), rot=[(0, 0), (60, 120)])
    if pose == 'wave':
        r.fx(WAVE_LINES, 'wave-lines', 112, 64, op=loop([(0, 0), (6, 100), (12, 0), (15, 0)], 15))
    if mood == 'cuoi':
        import math
        cols = [RED, YELLOW, BLUE, PINK, YELLOW, RED, BLUE]
        for i, c in enumerate(cols):
            a = -math.pi / 2 + (i - 3) * 0.42
            ex, ey = 60 + 60 * math.cos(a), 26 + 38 * math.sin(a)
            off = (i % 2) * 30
            piece = f'<rect x="57" y="27" width="6" height="4" rx="1" fill="{c}" stroke="{K}" stroke-width="1"/>'
            r.fx(piece, f'confetti-{i}', 60, 29, parent=False,
                 pos=[(off, (60, 29)), (off + 14, (ex, ey)), (off + 29, (ex, ey + 12))],
                 op=[(0, 0)] + ([(off, 0)] if off else []) + [(off + 1, 100), (off + 22, 100), (off + 29, 0), (60, 0)],
                 rot=[(off, 0), (off + 29, 360 if i % 2 else -360)])
    if mood == 'yeu':
        for i, (x, d) in enumerate(((100, 0), (24, 20), (92, 40))):
            r.fx(red_heart(x, 30, 0.8), f'heart-{i}', x, 30, parent=False,
                 pos=[(0, (x, 34)), (d, (x, 34)), (d + 19, (x + 3, 18)), (d + 20, (x, 34)), (60, (x, 34))] if d else [(0, (x, 34)), (19, (x + 3, 18)), (20, (x, 34)), (60, (x, 34))],
                 scale=[(d, (30, 30)), (d + 6, (115, 115)), (d + 19, (90, 90))],
                 op=[(0, 0), (d, 0), (d + 3, 100), (d + 15, 100), (d + 19, 0), (60, 0)] if d else [(0, 0), (3, 100), (15, 100), (19, 0), (60, 0)])
    if mood == 'ngu':
        r.fx(zee(92, 18, 8), 'z-1', 96, 22, parent=False, pos=[(0, (94, 26)), (40, (102, 6))], op=[(0, 0), (8, 100), (32, 100), (40, 0), (60, 0)], scale=[(0, (60, 60)), (40, (120, 120))])
        r.fx(zee(100, 10, 6), 'z-2', 103, 13, parent=False, pos=[(20, (94, 26)), (60, (104, 4))], op=[(0, 0), (20, 0), (28, 100), (52, 100), (60, 0)], scale=[(20, (60, 60)), (60, (120, 120))])
        r.fx(BUBBLE, 'nose-bubble', 64, 98, scale=[(0, (10, 10)), (40, (170, 170)), (44, (200, 200)), (45, (0, 0)), (60, (10, 10))], op=[(0, 100), (44, 100), (45, 0), (52, 0), (53, 100), (60, 100)])
    if mood == 'buon':
        r.fx(CLOUD, 'rain-cloud', 60, 0, parent=False, pos=[(0, (57, 0)), (30, (63, -2)), (60, (57, 0))])
        for i, (x, d) in enumerate(((46, 0), (58, 10), (68, 20))):
            r.fx(drop(x, 8, .55), f'rain-{i}', x, 8, parent=False,
                 pos=loop([(0, (x, 8)), (14, (x, 20)), (15, (x, 8))], 20) if not d else [(0, (x, 8)), (d, (x, 8))] + [(d + f, v) for f, v in loop([(0, (x, 8)), (14, (x, 20)), (15, (x, 8))], 20, FRAMES - d)],
                 op=loop([(0, 0), (2, 100), (12, 100), (14, 0), (20, 0)], 20))
        r.fx(drop(45, 98, .8), 'tear', 45, 98, pos=[(0, (45, 96)), (28, (45, 110)), (29, (45, 96)), (60, (45, 96))],
             op=[(0, 0), (6, 100), (24, 100), (28, 0), (60, 0)], scale=[(0, (40, 40)), (10, (100, 100)), (60, (100, 100))])
    if mood == 'ngacnhien':
        r.fx(burst(60, 52, 40, 50), 'burst', 60, 52, parent=False, scale=[(0, (60, 60)), (10, (60, 60)), (16, (110, 110)), (24, (125, 125))], op=[(0, 0), (10, 0), (12, 100), (22, 100), (26, 0), (60, 0)])
        r.fx(BANG, 'bang', 103, 26, scale=[(0, (0, 0)), (10, (0, 0)), (15, (140, 140)), (20, (100, 100)), (60, (100, 100))], rot=[(10, -25), (20, 0)])
        r.fx(drop(96, 48, .7), 'sweat', 96, 48, pos=[(0, (96, 46)), (24, (96, 46)), (50, (99, 62))], op=[(0, 0), (24, 0), (28, 100), (46, 100), (52, 0), (60, 0)])
    if mood == 'gian':
        r.fx(VEIN, 'vein', 103.5, 21.5, scale=loop([(0, (100, 100)), (5, (140, 140)), (10, (100, 100))], 10))
        for i, (x, d, dx) in enumerate(((20, 0, -8), (100, 20, 8))):
            r.fx(PUFF, f'steam-{i}', 0, 0, parent=False,
                 pos=[(0, (x, 40)), (d, (x, 40)), (d + 25, (x + dx, 14)), (d + 26, (x, 40)), (60, (x, 40))],
                 scale=[(d, (40, 40)), (d + 25, (140, 140))], op=[(0, 0), (d, 0), (d + 4, 100), (d + 18, 100), (d + 25, 0), (60, 0)])

    # ----- face -----
    eyes = shape_layer(eyes_svg, 'eyes')
    pivot(eyes, 60, eye_y)
    es = eyes.transform.scale
    if mood in ('vui', 'buon', 'gian'):
        keys(es, [(0, (100, 100)), (40, (100, 100)), (43, (110, 8)), (46, (100, 100)), (60, (100, 100))])
    elif mood == 'ngacnhien':
        keys(es, [(0, (100, 100)), (6, (80, 60)), (14, (135, 135)), (30, (115, 115)), (46, (115, 115)), (49, (120, 10)), (52, (115, 115)), (60, (100, 100))])
    elif mood == 'yeu':
        keys(es, loop([(0, (100, 100)), (5, (130, 130)), (10, (95, 95)), (15, (100, 100))], 15))
    elif mood == 'cuoi':
        keys(es, loop([(0, (100, 100)), (4, (108, 85)), (7.5, (100, 100))], 7.5))
    elif mood == 'nhay':
        keys(es, [(0, (100, 100)), (8, (104, 90)), (16, (100, 100)), (60, (100, 100))])
    r.add(eyes)
    face = shape_layer(rest_svg, 'face')
    pivot(face, 60, 98)
    if mood == 'cuoi':
        keys(face.transform.scale, loop([(0, (100, 100)), (4, (106, 120)), (7.5, (100, 100))], 7.5))
    elif mood == 'ngacnhien':
        keys(face.transform.scale, [(0, (100, 70)), (14, (110, 130)), (30, (100, 110)), (60, (100, 100))])
    elif mood == 'gian':
        keys(face.transform.scale, loop([(0, (100, 100)), (3, (104, 96)), (6, (100, 100))], 6, 24) + [(60, (100, 100))])
    r.add(face)
    if mood in ('vui', 'cuoi', 'ngacnhien', 'yeu', 'ngu', 'nhay'):
        blush = shape_layer(BLUSH_PINK, 'blush')
        pivot(blush, 60, 96)
        keys(blush.transform.opacity, [(0, 70), (30, 100), (60, 70)])
        if mood in ('yeu', 'cuoi'):
            keys(blush.transform.scale, loop([(0, (100, 100)), (7.5, (125, 115)), (15, (100, 100))], 15))
        r.add(blush)
    if mood == 'gian':
        flush = shape_layer(FLUSH, 'flush')
        pivot(flush, 60, 90)
        keys(flush.transform.opacity, [(0, 0), (12, 45), (24, 55), (40, 30), (60, 0)])
        r.add(flush)

    # ----- body: dome wobbles a beat after the cup (jelly) -----
    dome = shape_layer(DOME, 'dome')
    pivot(dome, 60, 72)
    if mood in ('vui', 'nhay', 'yeu'):
        keys(dome.transform.scale, loop([(0, (100, 100)), (9, (100, 100)), (13, (103, 96)), (25, (104, 95)), (28, (97, 104)), (30, (100, 100))], 30))
        keys(dome.transform.rotation, loop([(0, 0), (12, 3), (24, -2), (30, 0)], 30))
    elif mood == 'cuoi':
        keys(dome.transform.rotation, loop([(0, 3), (7.5, -3), (15, 3)], 15))
        keys(dome.transform.scale, loop([(0, (100, 100)), (5, (104, 95)), (10, (97, 104)), (15, (100, 100))], 15))
    elif mood == 'ngacnhien':
        keys(dome.transform.scale, [(0, (100, 100)), (8, (104, 94)), (14, (94, 110)), (20, (100, 100)), (26, (108, 90)), (32, (97, 104)), (38, (100, 100)), (60, (100, 100))])
    elif mood == 'gian':
        keys(dome.transform.rotation, [(0, 0)] + [(i, 3 if i % 4 == 2 else -3) for i in range(3, 25, 2)] + [(26, 0), (60, 0)])
    elif mood in ('buon', 'ngu'):
        keys(dome.transform.rotation, [(0, 0), (30, -3 if mood == 'buon' else 3), (60, 0)])
    r.add(dome)
    r.add(shape_layer(CUP, 'cup'))

    # ----- limbs -----
    al, ar = shape_layer(arm(ARMS[pose][0]), 'arm-l'), shape_layer(arm(ARMS[pose][1]), 'arm-r')
    pivot(al, 25, 84)
    pivot(ar, 95, 84)
    L, R = al.transform.rotation, ar.transform.rotation
    if pose == 'wave':
        keys(R, loop([(0, 0), (5, -32), (10, 8), (15, 0)], 15))
        keys(L, [(0, 0), (30, 8), (60, 0)])
    elif pose == 'up':
        sp = 7.5 if mood == 'cuoi' else 15
        keys(L, loop([(0, 0), (sp / 2, 18), (sp, 0)], sp))
        keys(R, loop([(0, 0), (sp / 2, -18), (sp, 0)], sp))
    elif pose == 'down':
        keys(L, [(0, 0), (30, -8), (60, 0)])
        keys(R, [(0, 0), (30, 8), (60, 0)])
    elif pose == 'cheeks':
        keys(L, [(0, 0), (6, -16), (14, 4), (20, 0), (60, 0)])
        keys(R, [(0, 0), (6, 16), (14, -4), (20, 0), (60, 0)])
    elif pose == 'hips':
        keys(L, [(0, 0), (27, 0), (30, -8), (36, 0), (60, 0)])
        keys(R, [(0, 0), (27, 0), (30, 8), (36, 0), (60, 0)])
    r.add(al)
    r.add(ar)
    r.add(shape_layer(FEET, 'feet'))

    # ----- ground shadow (not on the rig: shrinks when the body is up) -----
    shadow = shape_layer(SHADOW, 'shadow')
    pivot(shadow, 60, 118)
    keys(shadow.transform.opacity, [(0, 12), (60, 12)])
    sh = [(f, (100 + y * 3, 100 + y * 3)) for f, y in dy] if mood != 'gian' else [(0, (100, 100)), (60, (100, 100))]
    keys(shadow.transform.scale, sh)
    r.add(shadow, parent=False)

    # ----- assemble -----
    an = objects.Animation(FRAMES, FPS)
    an.width, an.height, an.name = CW, CH, f'lo1234-{mood}'
    an.layers = []
    order = [lyr for lyr, _ in r.layers] + [rig]
    for i, lyr in enumerate(order, start=1):
        lyr.index = i
        lyr.in_point, lyr.out_point = 0, FRAMES
    for lyr, par in r.layers:
        if par:
            lyr.parent_index = rig.index
    an.layers = order
    return an


if __name__ == '__main__':
    for out in OUTS:
        os.makedirs(out, exist_ok=True)
    for mood in POSE:
        txt = json.dumps(build(mood).to_dict(), separators=(',', ':'))
        for out in OUTS:
            open(f'{out}/{mood}.json', 'w').write(txt)
        print(f'{mood}: {len(txt) / 1024:.1f} KB')
