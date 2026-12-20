"""Pseudo-3D muffin for Lottie: the cup and dome stay as outlines, while the face, pleats and
chocolate chips slide around a cylinder as the muffin turns; fixed light from the left shades
the right side; the cup's bottom shows when it jumps.
usage (repo root): python3 tools/mascot/build_dance3d.py web/public/lottie mobile/assets/lottie"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_dance as D
from build_dance import C, LIN, NVector, objects, easing, svg_layer, at, stroke, Bezier, TAU, ss, seg, lerp
M = D.M
SHADE = '#E4E4E4'

class Three(D.Dance):
    """Wraps a dance: limbs foreshorten with yaw (deg); the body nulls keep only the squash."""
    def __init__(self, base, yaw=None, tilt=None):
        self.base = base
        self.name, self.n, self.face, self.fx = base.name, base.n, base.face, base.fx
        for k in ('LAND', 'L', 'J0', 'J1'):
            if hasattr(base, k): setattr(self, k, getattr(base, k))
        self._yaw = yaw or getattr(base, 'yaw', None) or (lambda f: 0.0)
        self._tilt = tilt or (lambda f: min(1.0, max(0.0, (base.pose(f).lift - 2) / 12)))
    def yaw(self, f): return self._yaw(f)
    def tilt(self, f): return self._tilt(f)
    def pose(self, f):
        P = self.base.pose(f)
        sq = self.base.squash(f) if hasattr(self.base, 'squash') else P.sx
        P.nsx = sq
        P.sx = sq * math.cos(math.radians(self.yaw(f)))
        return P
    def legs(self, P, f): return self.base.legs(P, f)
    def arms(self, P, f): return self.base.arms(P, f)
    def mouth(self, f): return self.base.mouth(f)

def keyed_path(name, n, fn, width, color=(.067, .067, .067), white=False):
    lay = objects.ShapeLayer(); lay.name = name
    g = objects.Group(); path = objects.Path()
    pts = [tuple((round(x, 2), round(y, 2)) for x, y in fn(f % n)) for f in range(n + 1)]
    def mk(ps):
        b = Bezier()
        for p in ps: b.add_point(NVector(*C(*p)))
        return b
    sparse(path.shape, pts, mk)
    g.add_shape(path); g.add_shape(stroke(color, width))
    if white: g.add_shape(stroke((1, 1, 1), width + 4.9))
    lay.add_shape(g); return lay

def sparse(prop, vals, mk=lambda v: v):
    """Keyframes only where the value changes (keeps both ends of every change)."""
    n = len(vals)
    for f, v in enumerate(vals):
        if f in (0, n - 1) or vals[f - 1] != v or vals[f + 1] != v:
            prop.add_keyframe(f, mk(v), LIN)

def vis(c):  # fade a surface feature out as it turns to the side
    return max(0.0, min(1.0, (c - 0.05) * 4))

def build(d):
    n = d.n
    an = D.build(d)   # limbs, shadow, effects, nulls, face timing from the 2D build
    layers = list(an.layers)
    by = {l.name: l for l in layers}
    body2d = by['body']
    ii = body2d.parent_index
    inner = by['body-scale']
    yaw = [math.radians(d.yaw(f % n)) for f in range(n + 1)]
    new = []

    blinks = {}
    for f0 in (n // 3, n - 8):
        for df, v in ((1, 57.5), (2, 15), (3, 57.5)):
            blinks[f0 + df] = v

    def surf(name, svg, cx, cy, R, phi, extra_opacity=None, blink=False):
        """A feature on a cylinder of radius R at angle phi (deg, 0 = facing the viewer)."""
        lay = at(svg_layer(svg, name), cx, cy)
        ph = math.radians(phi)
        c0 = math.cos(ph) if math.cos(ph) > .2 else 1.0   # drawn as seen from the front
        x0 = 60 + R * math.sin(ph) if math.cos(ph) > .2 else cx
        pos, sc, op = [], [], []
        for f in range(0, n + 1):
            a = ph + yaw[f]
            pos.append((round(cx + (60 + R * math.sin(a)) - x0, 2), cy))
            sc.append((round(100 * max(.02, math.cos(a)) / c0, 1), blinks.get(f % n, 100) if blink else 100))
            o = 100 * vis(math.cos(a))
            if extra_opacity: o *= extra_opacity(f % n)
            op.append(round(o, 1))
        sparse(lay.transform.position, pos, lambda v: NVector(*C(*v)))
        sparse(lay.transform.scale, sc, lambda v: NVector(*v))
        sparse(lay.transform.opacity, op)
        lay.parent_index = ii
        return lay

    # face: one layer per variant, sliding around the cup
    face_names = [l.name for l in layers if l.name in ('eyes', 'mouth', 'face', 'shout')]
    for nm in face_names:
        old = by[nm]
        svg = {'eyes': D.EYES, 'mouth': D.SMILE + M.BLUSH, 'face': M.FACE[d.face if d.face != 'vui' else 'cuoi'], 'shout': D.EYES + D.O_MOUTH + M.BLUSH}[nm]
        mouth_ok = (lambda f: d.mouth(f) is None) if nm in ('mouth', 'face', 'eyes') else (lambda f: d.mouth(f) == 'o')
        if nm == 'eyes' and not any(d.mouth(f) == 'o' for f in range(n)):
            mouth_ok = None
        lay = surf(nm, svg, 66, 87.5 if nm == 'eyes' else 92, 33, 11,
                   (lambda ok: (lambda f: 1.0 if ok(f) else 0.0))(mouth_ok) if mouth_ok else None, blink=nm == 'eyes')
        if nm == 'eyes':  # keep the blinks
            for kf in old.transform.scale.keyframes or []:
                pass
        new.append(lay)
    # chips on the dome
    for j, (x, y, r) in enumerate(((48, 50, -20), (70, 43, 15), (84, 59, 0), (33, 60, 25), (60, 61, -5), (92, 49, 30), (26, 50, -10))):
        phi = math.degrees(math.asin(max(-1, min(1, (x - 60) / 46))))
        if j >= 5: phi += 180 if j == 5 else -180  # two on the back, they come round during the spin
        cx = x if j < 5 else 60
        new.append(surf(f'chip-{j}', M.chip(cx, y, r), cx, y, 46, phi))
    # pleats around the cup (4, 90° apart, two visible from the front like the 2D drawing)
    for k, phi in enumerate((-31, 49, 139, 229)):
        def pl(f, phi=phi):
            a = math.radians(phi) + yaw[f]
            return [(60 + 34 * math.sin(a), 80.5), (60 + 26.5 * math.sin(a), 109)]
        lay = keyed_path(f'pleat-{k}', n, pl, 2.6)
        sparse(lay.transform.opacity, [round(100 * vis(math.cos(math.radians(phi) + yaw[f])), 1) for f in range(n + 1)])
        lay.parent_index = ii
        new.append(lay)

    cup_fill = svg_layer(f'<path d="{M.CUP}" fill="#fff"/>', 'cup-fill')
    cup_shade = svg_layer(f'<path d="M95 73 C94 84 91 98 88 105 C86 110 83 111.5 78 112 C82 104 85 92 86.5 73 Z" fill="{SHADE}"/>', 'cup-shade')
    cup_line = svg_layer(f'<path d="{M.CUP}" fill="none" stroke="{M.K}" stroke-width="4.6" stroke-linejoin="round"/>', 'cup-line')
    dome_fill = svg_layer(f'<path d="{M.DOME}" fill="#fff"/>', 'dome-fill')
    dome_shade = svg_layer(f'<path d="M94 44 C106 46 109 63 98 72 C92 78 78 79 62 79 C76 74 90 70 95 60 C98 53 97 48 94 44 Z" fill="{SHADE}"/>', 'dome-shade')
    dome_line = svg_layer(f'<path d="{M.DOME}" fill="none" stroke="{M.K}" stroke-width="4.6" stroke-linejoin="round"/>', 'dome-line')
    bottom = svg_layer(f'<ellipse cx="60" cy="110.5" rx="24" ry="6" fill="{SHADE}" stroke="{M.K}" stroke-width="4.6"/>', 'cup-bottom')
    at(bottom, 60, 110.5)
    tl = [d.tilt(f % n) for f in range(n + 1)]
    sparse(bottom.transform.scale, [round(max(1, 100 * t), 1) for t in tl], lambda v: NVector(100, v))
    sparse(bottom.transform.opacity, [100 if t > .05 else 0 for t in tl])
    for l in (cup_fill, cup_shade, cup_line, dome_fill, dome_shade, dome_line, bottom):
        l.parent_index = ii
    # draw order (top first): effects, face, chips, dome line/shade/fill, pleats, cup line/shade/fill, bottom, limbs...
    faces = [l for l in new if l.name in face_names]
    chips = [l for l in new if l.name.startswith('chip')]
    pleats = [l for l in new if l.name.startswith('pleat')]
    fx = [l for l in layers if l.name in ('burst', 'dust', 'cloud') or l.name.startswith(('note', 'confetti', 'drop'))]
    rest = [l for l in layers if l not in fx and l.name not in face_names and l is not body2d]
    order = fx + faces + chips + [dome_line, dome_shade, dome_fill] + [cup_line] + pleats + [cup_shade, cup_fill, bottom] + rest
    # re-index, keeping parent links by object
    parent_of = {id(l): next((p for p in layers + order if p.index == l.parent_index), None) if l.parent_index else None for l in order}
    for l in (cup_fill, cup_shade, cup_line, dome_fill, dome_shade, dome_line, bottom, *new):
        parent_of[id(l)] = inner
    for i, l in enumerate(order):
        l.index = i + 1; l.in_point, l.out_point = 0, n
    for l in order:
        p = parent_of[id(l)]
        l.parent_index = p.index if p is not None else None
    an.layers = []
    for l in order: an.add_layer(l)
    return an

def sway(amp, period, phase=0.0):
    return lambda f: amp * math.sin(f / period * TAU + phase)

def all_dances():
    m, si, q, fl, la, w = D.Moonwalk(), D.Siuuu(), D.Quay(), D.Floss(), D.Lac(), D.Walk()
    return [
        Three(m, yaw=sway(8, 36)),
        Three(si),
        Three(q, yaw=lambda f: 14 * (-1 if (f // 12) % 2 == 0 else 1) * ss(min(1, (f % 12) / 4)) + 14 * (1 if (f // 12) % 2 == 0 else -1) * (1 - ss(min(1, (f % 12) / 4)))),
        Three(fl, yaw=sway(-22, 20)),
        Three(la, yaw=sway(32, 24)),
        Three(w),
        Three(D.Win()),
        Three(D.Lose()),
    ]

if __name__ == '__main__':
    outs = sys.argv[1:] or ['lottie3']
    for d in all_dances():
        an = build(d)
        for out in outs:
            os.makedirs(out, exist_ok=True)
            p = f'{out}/{d.name if d.name in ("cho", "win", "lose") else "dance-" + d.name}.json'
            D.export_lottie(an, p)
        print(d.name, d.n, os.path.getsize(p) // 1024, 'KB')
