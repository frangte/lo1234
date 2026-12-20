"""lo1234 muffin dances for the landing hero (Lottie). Each is a seamless loop, in place, facing right.
usage (repo root): python3 tools/mascot/build_dance.py web/public/lottie mobile/assets/lottie   -> OUT_DIR/dance-<name>.json"""
import io, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lottie import NVector, objects
from lottie.objects import easing
from lottie.objects.bezier import Bezier
from lottie.objects.shapes import LineCap, LineJoin
from lottie.parsers.svg import parse_svg_file
from lottie.exporters.core import export_lottie
try:
    import build_mascot as M
except ImportError:
    import mascot5 as M

FPS = 30
OX, OY = 15, 14          # body coords -> comp coords (comp 150x150 = viewBox -15 -14 150 150)
GROUND = 123.0
HIPS = [(49, 109), (72, 108)]
SHOULDERS = [(29, 88.5), (91, 87.5)]
L1 = L2 = 7.6
LIN = easing.Linear()
TAU = 2 * math.pi

def C(x, y): return (x + OX, y + OY)
def ss(t): t = min(1, max(0, t)); return t * t * (3 - 2 * t)
def lerp(a, b, t): return a + (b - a) * t
def lerp2(p, q, t): return (lerp(p[0], q[0], t), lerp(p[1], q[1], t))
def add(p, v): return (p[0] + v[0], p[1] + v[1])
def rot(p, c, deg):
    a = math.radians(deg); x, y = p[0] - c[0], p[1] - c[1]
    return (c[0] + x * math.cos(a) - y * math.sin(a), c[1] + x * math.sin(a) + y * math.cos(a))
def seg(t, a, b): return min(1, max(0, (t - a) / (b - a)))

class Pose:
    """Body transform: dx, lift (up = +), rotation (deg, + clockwise), scale about the cup bottom."""
    def __init__(self, dx=0., lift=0., r=0., sx=1., sy=1.):
        self.dx, self.lift, self.r, self.sx, self.sy = dx, lift, r, sx, sy
    def xf(self, p):
        x, y = 60 + (p[0] - 60) * self.sx, 112 + (p[1] - 112) * self.sy
        x, y = rot((x, y), (60, 100), self.r)
        return (x + self.dx, y - self.lift)

def ik(h, foot, face=1):
    dx, dy = foot[0] - h[0], foot[1] - h[1]; d = max(1e-3, min(math.hypot(dx, dy), L1 + L2 - 1e-3))
    a = math.atan2(dy, dx); b = math.acos(max(-1, min(1, (L1 * L1 + d * d - L2 * L2) / (2 * L1 * d))))
    a2 = a - b * face
    return (h[0] + L1 * math.cos(a2), h[1] + L1 * math.sin(a2))

def planted(P, i, foot):
    """Leg with the foot at a world point (IK, knee towards the facing side)."""
    h = P.xf(HIPS[i]); foot = (foot[0], min(foot[1], GROUND))
    return [h, ik(h, foot, 1 if P.sx >= 0 else -1), foot]

def tucked(P, i, knee=(-7, 9.5), foot=(-16, 13)):
    """Leg bent in the body frame (in the air)."""
    return [P.xf(HIPS[i]), P.xf(add(HIPS[i], knee)), P.xf(add(HIPS[i], foot))]

def arm(P, i, hand, elbow=None):
    """Arm in the body frame: hand (and elbow) as offsets from the shoulder."""
    s = SHOULDERS[i]
    e = elbow if elbow is not None else (hand[0] / 2, hand[1] / 2)
    return [P.xf(s), P.xf(add(s, e)), P.xf(add(s, hand))]

def mix(a, b, t): return [lerp2(p, q, t) for p, q in zip(a, b)]

HANG = [(-9, 12), (9, 12)]

# ---------------- dances ----------------
class Dance:
    n = 60; face = 'vui'; fx = ()
    def pose(self, f): return Pose()
    def legs(self, P, f): return [planted(P, i, (HIPS[i][0] + 1, GROUND)) for i in (0, 1)]
    def arms(self, P, f): return [arm(P, i, HANG[i]) for i in (0, 1)]
    def mouth(self, f): return None   # override face per frame: None = default

class Moonwalk(Dance):
    """Slide one foot back flat while the other rides forward on its toes."""
    name, n = 'moonwalk', 72
    def pose(self, f):
        return Pose(lift=.8 * abs(math.sin(f / 18 * math.pi)), r=-3 + .8 * math.sin(f / 36 * TAU), sy=1 - .01 * math.sin(f / 9 * math.pi))
    def legs(self, P, f):
        k, t = (f // 18) % 2, (f % 18) / 18
        out = [None, None]
        for i in (0, 1):
            hx = P.xf(HIPS[i])[0]
            if i == k:   # sliding back, flat
                out[i] = planted(P, i, (hx + lerp(6, -8, t), GROUND))
            else:        # toe, gliding forward
                out[i] = planted(P, i, (hx + lerp(-8, 6, ss(t)), GROUND - 3 - 1.5 * math.sin(t * math.pi)))
        return out
    def arms(self, P, f):
        w = math.sin(f / 36 * TAU)
        return [arm(P, 0, (-7 + 3 * w, 13)), arm(P, 1, (8 + 3 * w, 13))]

class Siuuu(Dance):
    """Run up, jump with a full spin, land wide, arms down and out, shout."""
    name, n, fx = 'siuuu', 90, ('burst',)
    J0, J1, L, H, E = 24, 46, 52, 78, 90
    def pose(self, f):
        if f < 18:  # run-up steps in place
            return Pose(lift=2 * abs(math.sin(f / 9 * math.pi)), r=4)
        if f < self.J0:
            t = ss(seg(f, 18, self.J0)); return Pose(lift=-3 * t, r=lerp(4, 0, t), sx=1 + .05 * t, sy=1 - .08 * t)
        if f < self.J1:
            u = seg(f, self.J0, self.J1)
            return Pose(lift=22 * math.sin(u * math.pi), r=-4 * math.sin(u * math.pi), sx=math.cos(u * TAU) * (1 if u < .02 or u > .98 else 1), sy=1 + .05 * math.sin(u * math.pi))
        if f < self.L:
            t = seg(f, self.J1, self.L); k = math.sin(t * math.pi)
            return Pose(lift=-4 * k, r=lerp(0, -7, ss(t)), sx=1 + .1 * k, sy=1 - .12 * k)
        if f < self.H:   # the pose: chest out, slight shake
            return Pose(lift=.6 * math.sin(f * 2.3), r=-7, sy=1 + .015 * math.sin(f * 1.7))
        t = ss(seg(f, self.H, self.E)); return Pose(r=lerp(-7, 0, t))
    def squash(self, f):
        if self.J0 <= f < self.J1:
            return 1 + .05 * math.sin(seg(f, self.J0, self.J1) * math.pi)
        return self.pose(f).sx
    def yaw(self, f):  # full turn in the air
        return 360 * ss(seg(f, self.J0, self.J1)) if self.J0 <= f < self.J1 else 0.0
    def legs(self, P, f):
        stand = [planted(P, i, (HIPS[i][0] + 1, GROUND)) for i in (0, 1)]
        wide = [planted(P, 0, (HIPS[0][0] - 7, GROUND)), planted(P, 1, (HIPS[1][0] + 8, GROUND))]
        if f < 18:
            out = []
            for i in (0, 1):
                p = (f / 18 + i * .5) % 1
                lift = 5 * math.sin(p * TAU) if p < .5 else 0
                out.append(planted(P, i, (HIPS[i][0] + 1 - 5 * math.cos(p * TAU), GROUND - max(0, lift))))
            return out
        if f < self.J0: return stand
        if f < self.J1:
            u = seg(f, self.J0, self.J1); a = ss(min(1, u * 4)) * ss(min(1, (1 - u) * 4))
            t = [tucked(P, i) for i in (0, 1)]
            return [mix(stand[i], t[i], a) for i in (0, 1)]
        if f < self.H: return wide
        t = ss(seg(f, self.H, self.E)); return [mix(wide[i], stand[i], t) for i in (0, 1)]
    def arms(self, P, f):
        hang = [arm(P, i, HANG[i]) for i in (0, 1)]
        up = [arm(P, 0, (-18, -12)), arm(P, 1, (17, -15))]
        siu = [arm(P, 0, (-18, 9)), arm(P, 1, (18, 8))]
        if f < 18:
            w = 25 * math.sin(f / 18 * TAU)
            return [arm(P, 0, rot(HANG[0], (0, 0), w)), arm(P, 1, rot(HANG[1], (0, 0), w))]
        if f < self.J0: return hang
        if f < self.J1: return [mix(hang[i], up[i], ss(seg(f, self.J0, self.J0 + 6))) for i in (0, 1)]
        if f < self.L: return [mix(up[i], siu[i], ss(seg(f, self.J1, self.L))) for i in (0, 1)]
        if f < self.H: return siu
        return [mix(siu[i], hang[i], ss(seg(f, self.H, self.E))) for i in (0, 1)]
    def mouth(self, f):
        return 'o' if self.L - 2 <= f < self.H else None

class Quay(Dance):
    """Bounce on every beat and pump one arm up, then the other."""
    name, n, face, fx = 'quay', 48, 'cuoi', ('notes',)
    def pose(self, f):
        b, t = f // 12, (f % 12) / 12
        dip = (1 - math.cos(t * TAU)) / 2
        side = -1 if b % 2 == 0 else 1
        r = side * 5 * ss(min(1, t * 3)) + (-side) * 5 * (1 - ss(min(1, t * 3)))
        return Pose(lift=-2.6 * dip + 1.2, r=r, sx=1 + .03 * dip, sy=1 - .05 * dip)
    def arms(self, P, f):
        b, t = f // 12, (f % 12) / 12
        up, down = [(-15, -18), (16, -18)], [(-12, 10), (12, 10)]
        e = ss(min(1, t * 3.5))
        if b % 2 == 0:   # right arm up
            r = lerp2(down[1], up[1], e); l = lerp2(up[0], down[0], e)
        else:
            l = lerp2(down[0], up[0], e); r = lerp2(up[1], down[1], e)
        if b == 0:  # loop start: left was up on the last beat
            pass
        return [arm(P, 0, l), arm(P, 1, r)]

class Floss(Dance):
    """Hips one way, both straight arms the other, fast."""
    name, n, fx = 'floss', 60, ()
    face = 'cuoi'
    def pose(self, f):
        s = math.sin(f / 20 * TAU)
        return Pose(dx=3.2 * s, r=-5 * s, lift=.8 * abs(math.cos(f / 20 * TAU)))
    def legs(self, P, f):
        return [planted(P, 0, (HIPS[0][0] - 3, GROUND)), planted(P, 1, (HIPS[1][0] + 4, GROUND))]
    def arms(self, P, f):
        s = math.sin(f / 20 * TAU)
        a = math.radians(-58 * s)
        v = (18 * math.sin(a), 18 * math.cos(a))
        return [arm(P, 0, (v[0] - 2, v[1])), arm(P, 1, (v[0] + 2, v[1]))]

class Lac(Dance):
    """Twist: feet pivot, body swings, bent arms pumping."""
    name, n, fx = 'lac', 48, ('notes',)
    def pose(self, f):
        s = math.sin(f / 24 * TAU)
        return Pose(dx=1.5 * s, r=9 * s, lift=1.6 * abs(math.sin(f / 12 * math.pi)) - .8, sx=1 + .03 * math.cos(f / 12 * TAU))
    def legs(self, P, f):
        s = math.sin(f / 24 * TAU)
        return [planted(P, 0, (HIPS[0][0] - 1 + 3 * s, GROUND)), planted(P, 1, (HIPS[1][0] + 2 + 3 * s, GROUND))]
    def arms(self, P, f):
        s = math.sin(f / 12 * TAU)
        return [arm(P, 0, (-15, -5 - 5 * s), elbow=(-13, 7)), arm(P, 1, (15, -5 + 5 * s), elbow=(13, 7))]

class Win(Dance):
    """Two happy hops with both arms up, confetti."""
    name, n, face, fx = 'win', 60, 'cuoi', ('confetti',)
    def pose(self, f):
        u = (f % 30) / 30
        lift = 16 * math.sin(u * math.pi) ** 1.3
        squash = math.exp(-((u - 0) * 12) ** 2) + math.exp(-((u - 1) * 12) ** 2)
        return Pose(lift=lift, r=-4 * math.sin(u * math.pi), sx=1 + .06 * squash, sy=1 - .08 * squash)
    def legs(self, P, f):
        a = min(1, P.lift / 6)
        return [mix(planted(P, i, (HIPS[i][0] + 1, GROUND)), tucked(P, i, (-5, 9), (-11, 13)), a) for i in (0, 1)]
    def arms(self, P, f):
        w = 10 * math.sin(f / 15 * TAU)
        return [arm(P, 0, rot((-17, -14), (0, 0), w)), arm(P, 1, rot((17, -16), (0, 0), -w))]

class Lose(Dance):
    """Slumped, arms hanging, sighing under a rain cloud."""
    name, n, face, fx = 'lose', 72, 'buon', ('rain',)
    def pose(self, f):
        s = math.sin(f / 72 * TAU)
        return Pose(lift=-1.2 - 1.2 * s, r=5 + 1.5 * s, sx=1 + .015 * s, sy=.97 - .02 * s)
    def arms(self, P, f):
        s = math.sin(f / 36 * TAU)
        return [arm(P, 0, (-5 + 1.5 * s, 15)), arm(P, 1, (6 + 1.5 * s, 15))]

class Walk(Dance):
    """Walk, walk, walk, hop (the 'waiting for a match' loop)."""
    name, n, fx = 'cho', 90, ('dust',)
    def __init__(self):
        import build_walk as bw
        self.bw = bw; self.LAND = bw.LAND
    def pose(self, f):
        lift, r, sx, sy = self.bw.body_state(f)
        return Pose(lift=lift, r=r, sx=sx, sy=sy)
    def legs(self, P, f): return [self.bw.leg(0, f), self.bw.leg(1, f)]
    def arms(self, P, f):
        out = []
        for i in (0, 1):
            s0, h = self.bw.arm(i, f)
            out.append([s0, lerp2(s0, h, .5), h])
        return out

DANCES = [Moonwalk(), Siuuu(), Quay(), Floss(), Lac()]

# ---------------- lottie ----------------
def bez(pts):
    b = Bezier()
    for p in pts: b.add_point(NVector(*C(*p)))
    return b

def stroke(color, w):
    s = objects.Stroke(NVector(*color), w); s.line_cap = LineCap.Round; s.line_join = LineJoin.Round; return s

def limb_layer(name, n, fn):
    lay = objects.ShapeLayer(); lay.name = name
    g = objects.Group(); path = objects.Path()
    for f in range(n + 1): path.shape.add_keyframe(f, bez(fn(f % n)), LIN)
    g.add_shape(path); g.add_shape(stroke((.067, .067, .067), 4.6)); g.add_shape(stroke((1, 1, 1), 9.5))
    lay.add_shape(g); return lay

def svg_layer(inner, name):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 150 150" width="150" height="150"><g transform="translate({OX} {OY})">{inner}</g></svg>'
    an = parse_svg_file(io.StringIO(svg))
    lay = objects.ShapeLayer(); lay.name = name
    for l in an.layers: lay.shapes.extend(l.shapes)
    return lay

def at(layer, x, y):
    layer.transform.anchor_point.value = NVector(*C(x, y)); layer.transform.position.value = NVector(*C(x, y)); return layer

def body_svg():
    pleats = M.L('M42 81 Q42.5 96 43.5 109.5', 2.6) + M.L('M86 80.5 Q85.2 95 82.5 108.5', 2.6)
    chips = M.chip(48, 50, -20) + M.chip(70, 43, 15) + M.chip(84, 59) + M.chip(33, 60, 25) + M.chip(60, 61, -5)
    return (f'<path d="{M.CUP}" fill="#fff" stroke="{M.K}" stroke-width="4.6" stroke-linejoin="round"/>' + pleats
            + f'<path d="{M.DOME}" fill="#fff" stroke="{M.K}" stroke-width="4.6" stroke-linejoin="round"/>' + chips)

EYES = M.L('M56 84.5 V90.5', 3.4) + M.L('M76 85 V90', 3.1)
SMILE = M.L('M59.5 94.5 Q66.5 102 72.5 94.5', 3)
O_MOUTH = f'<ellipse cx="66" cy="98" rx="3.6" ry="4.6" fill="{M.K}"/>'
NOTE = (f'<ellipse cx="0" cy="7" rx="3.4" ry="2.5" fill="{M.K}" transform="rotate(-20 0 7)"/>'
        f'<path d="M3 6 V-6 Q8 -4 8 1" stroke="{M.K}" stroke-width="2.2" fill="none" stroke-linecap="round" stroke-linejoin="round"/>')
BURST = ''.join(M.L(f'M{60 + 44 * math.cos(a):.1f} {70 + 44 * math.sin(a):.1f} L{60 + 54 * math.cos(a):.1f} {70 + 54 * math.sin(a):.1f}', 3)
                for a in [math.radians(d) for d in (-150, -120, -90, -60, -30, 200, -20 + 360)])

def toggle(layer, n, on):
    """Opacity 100 on frames where on(f) else 0. Constant layers stay static."""
    vals = [100 if on(f % n) else 0 for f in range(n + 1)]
    if len(set(vals)) == 1:
        layer.transform.opacity.value = vals[0]
        return layer
    for f, v in enumerate(vals):
        if f == 0 or v != vals[f - 1] or f == n:
            layer.transform.opacity.add_keyframe(f, v, easing.Jump())
    return layer

def build(d):
    n = d.n
    an = objects.Animation(n, FPS); an.width = an.height = 150; an.name = f'lo1234-{d.name}'
    outer = objects.NullLayer(); outer.name = 'body-rot'
    inner = objects.NullLayer(); inner.name = 'body-scale'
    outer.transform.anchor_point.value = NVector(*C(60, 100))
    inner.transform.anchor_point.value = NVector(*C(60, 112))
    for f in range(n + 1):
        P = d.pose(f % n)
        outer.transform.position.add_keyframe(f, NVector(*C(60 + P.dx, 100 - P.lift)), LIN)
        outer.transform.rotation.add_keyframe(f, P.r, LIN)
        inner.transform.position.add_keyframe(f, NVector(*C(60, 112)), LIN)
        inner.transform.scale.add_keyframe(f, NVector(getattr(P, 'nsx', P.sx) * 100, P.sy * 100), LIN)
    body = svg_layer(body_svg(), 'body')
    face_layers = []
    if d.face != 'vui':  # a fixed face from the mascot set (cuoi, buon, ...)
        face_layers.append(toggle(svg_layer(M.FACE[d.face], 'face'), n, lambda f: d.mouth(f) is None))
    else:
        eyes = at(svg_layer(EYES, 'eyes'), 66, 87.5)
        for f0 in (n // 3, n - 8):
            for df, s in ((0, 100), (2, 15), (4, 100)):
                eyes.transform.scale.add_keyframe(f0 + df, NVector(100, s), LIN)
        face_layers += [eyes, toggle(svg_layer(SMILE + M.BLUSH, 'mouth'), n, lambda f: d.mouth(f) is None)]
    if any(d.mouth(f) == 'o' for f in range(n)):
        face_layers.append(toggle(svg_layer(M.L('M56 84.5 V90.5', 3.4) + M.L('M76 85 V90', 3.1) + O_MOUTH + M.BLUSH, 'shout'), n, lambda f: d.mouth(f) == 'o'))
        if d.face == 'cuoi':
            pass
    if d.face == 'vui' and any(d.mouth(f) == 'o' for f in range(n)):
        face_layers[0] = toggle(face_layers[0], n, lambda f: d.mouth(f) is None)  # hide blinking eyes while shouting
    shadow = objects.ShapeLayer(); shadow.name = 'shadow'
    g = objects.Group(); g.add_shape(objects.Ellipse(NVector(*C(60, 127)), NVector(34, 5))); g.add_shape(objects.Fill(NVector(.53, .53, .53)))
    shadow.add_shape(g); at(shadow, 60, 127); shadow.transform.opacity.value = 35
    for f in range(0, n + 1, 2):
        k = 100 - max(0, d.pose(f % n).lift) * 2.4
        shadow.transform.scale.add_keyframe(f, NVector(k, k), LIN)
    fx = []
    if 'notes' in d.fx:
        for j, (x0, delay) in enumerate(((100, 0), (18, n // 2))):
            note = at(svg_layer(f'<g transform="translate({x0} 40)">{NOTE}</g>', f'note-{j}'), x0, 40)
            for k in range(0, n + 1, 2):
                u = ((k - delay) % n) / n
                note.transform.position.add_keyframe(k, NVector(*C(x0 + 4 * math.sin(u * TAU * 2), 46 - 34 * u)), LIN)
                note.transform.opacity.add_keyframe(k, 100 * math.sin(u * math.pi) ** .6, LIN)
            fx.append(note)
    if 'burst' in d.fx:
        b = at(svg_layer(BURST, 'burst'), 60, 70)
        L0 = d.L - 2
        for f, o, s in ((0, 0, 70), (L0, 0, 70), (L0 + 3, 100, 100), (L0 + 10, 100, 112), (L0 + 18, 0, 125), (n, 0, 125)):
            b.transform.opacity.add_keyframe(f, o, LIN); b.transform.scale.add_keyframe(f, NVector(s, s), LIN)
        fx.append(b)
    if 'confetti' in d.fx:
        R = __import__('random').Random(5)
        shapes = ['<rect x="-2.5" y="-1.5" width="5" height="3" rx=".8"/>', '<path d="M-3 2 L0 -3 L3 2 Z"/>', '<circle cx="0" cy="0" r="2"/>']
        grays = ['#111', '#555', '#888', '#bbb']
        for j in range(14):
            sh = shapes[j % 3].replace('/>', f' fill="{grays[j % 4]}"/>')
            piece = at(svg_layer(f'<g transform="translate(60 16)">{sh}</g>', f'confetti-{j}'), 60, 16)
            ang = math.radians(-90 + R.uniform(-75, 75)); sp = R.uniform(32, 52); spin = R.uniform(-540, 540)
            delay = R.randint(0, 6)
            for k in range(0, n + 1, 2):
                u = max(0.0, (k - delay) / (n - delay))
                x = 60 + math.cos(ang) * sp * u * 1.8
                y = 16 + math.sin(ang) * sp * u * 1.4 + 110 * u * u
                piece.transform.position.add_keyframe(k, NVector(*C(x, y)), LIN)
                piece.transform.rotation.add_keyframe(k, spin * u, LIN)
                piece.transform.opacity.add_keyframe(k, 0 if k < delay else 100 * (1 - max(0, u - .7) / .3), LIN)
            fx.append(piece)
    if 'rain' in d.fx:
        CLOUD = ('<path d="M-22 8 Q-28 8 -28 2 Q-28 -5 -20 -5 Q-18 -14 -8 -13 Q-2 -20 7 -16 Q14 -19 18 -11 Q27 -11 27 -2 Q28 8 19 8 Z" '
                 'fill="#fff" stroke="#111" stroke-width="3" stroke-linejoin="round"/>')
        cloud = at(svg_layer(f'<g transform="translate(66 6)">{CLOUD}</g>', 'cloud'), 66, 6)
        for k in range(0, n + 1, 6):
            cloud.transform.position.add_keyframe(k, NVector(*C(66 + 2.5 * math.sin(k / n * TAU), 6)), LIN)
        fx.append(cloud)
        for j, (x0, delay) in enumerate(((58, 0), (68, n // 3), (76, 2 * n // 3), (63, n // 6))):
            drop = at(svg_layer(f'<path d="M{x0} 16 L{x0 - .8} 21" stroke="#888" stroke-width="2.4" stroke-linecap="round" fill="none"/>', f'drop-{j}'), x0, 16)
            for k in range(0, n + 1, 2):
                u = ((k - delay) % (n // 2)) / (n // 2)
                drop.transform.position.add_keyframe(k, NVector(*C(x0 - u * 2, 16 + u * 14)), LIN)
                drop.transform.opacity.add_keyframe(k, 100 * min(1, (1 - u) * 3), LIN)
            fx.append(drop)
    if 'dust' in d.fx:
        dust = at(svg_layer('<path d="M38 122 L31 118 M82 122 L89 118 M42 126 L34 126 M78 126 L86 126" stroke="#999" stroke-width="2.4" stroke-linecap="round" fill="none"/>', 'dust'), 60, 124)
        for f, o, sc in ((0, 0, 60), (d.LAND, 0, 60), (d.LAND + 2, 100, 90), (d.LAND + 9, 0, 125), (n, 0, 125)):
            dust.transform.opacity.add_keyframe(f, o, LIN); dust.transform.scale.add_keyframe(f, NVector(sc, sc), LIN)
        fx.append(dust)
    limbs = [limb_layer('arm-r', n, lambda f: d.arms(d.pose(f), f)[1]), limb_layer('arm-l', n, lambda f: d.arms(d.pose(f), f)[0]),
             limb_layer('leg-r', n, lambda f: d.legs(d.pose(f), f)[1]), limb_layer('leg-l', n, lambda f: d.legs(d.pose(f), f)[0])]
    layers = fx + face_layers + [body] + limbs + [shadow, inner, outer]
    for i, l in enumerate(layers):
        l.index = i + 1; l.in_point, l.out_point = 0, n
    oi, ii = layers.index(outer) + 1, layers.index(inner) + 1
    inner.parent_index = oi
    for l in face_layers + [body]: l.parent_index = ii
    for l in layers: an.add_layer(l)
    return an

if __name__ == '__main__':
    outs = sys.argv[1:] or ['lottie3']
    for d in DANCES:
        an = build(d)
        for out in outs:
            os.makedirs(out, exist_ok=True)
            p = f'{out}/dance-{d.name}.json'; export_lottie(an, p)
        print(d.name, d.n, os.path.getsize(p) // 1024, 'KB')
