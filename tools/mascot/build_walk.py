"""lo1234 muffin 'đang chờ' loop: walk walk walk, hop. 90 frames @30fps, facing right, in place.
usage (from repo root): python3 tools/mascot/build_walk.py web/public/lottie/cho.json mobile/assets/lottie/cho.json"""
import io, math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lottie import NVector, objects
from lottie.objects import easing
from lottie.objects.bezier import Bezier
from lottie.objects.shapes import LineCap, LineJoin
from lottie.parsers.svg import parse_svg_file
from lottie.exporters.core import export_lottie
import build_mascot as M

FPS, N = 30, 90
OX, OY = 15, 14              # viewBox -15 -14 150 150 -> comp 0..150
GROUND = 123.0
LIN = easing.Linear()

def C(x, y): return (x + OX, y + OY)
def ss(t): t = min(1, max(0, t)); return t * t * (3 - 2 * t)
def lerp(a, b, t): return a + (b - a) * t
def lerp2(p, q, t): return (lerp(p[0], q[0], t), lerp(p[1], q[1], t))
def rot(p, c, deg):
    a = math.radians(deg); x, y = p[0] - c[0], p[1] - c[1]
    return (c[0] + x * math.cos(a) - y * math.sin(a), c[1] + x * math.sin(a) + y * math.cos(a))

# ---------- timeline ----------
WALK_END, ANT, TAKE, APEX, LAND, SETTLE = 54, 60, 63, 70, 77, 86
CYCLE = 36  # frames per two steps -> 54 frames = 3 steps

def body_state(f):
    """lift, rotation (deg, + = clockwise), scale x/y about the cup bottom."""
    if f < WALK_END:
        ph = f / CYCLE * 2 * math.pi
        amp = ss(f / 6) * ss((WALK_END - f) / 6)
        lift = 2.2 * abs(math.sin(ph)) * amp
        return lift, 3 * amp + 1.2 * math.sin(ph) * amp, 1, 1
    if f < ANT:      # crouch
        t = ss((f - WALK_END) / (ANT - WALK_END)); return -3 * t, -2 * t, 1 + .06 * t, 1 - .08 * t
    if f < TAKE:     # stretch up
        t = ss((f - ANT) / (TAKE - ANT)); return lerp(-3, 8, t), lerp(-2, -7, t), lerp(1.06, .95, t), lerp(.92, 1.07, t)
    if f < APEX:
        t = math.sin((f - TAKE) / (APEX - TAKE) * math.pi / 2); return lerp(8, 18, t), -7, lerp(.95, 1, t), lerp(1.07, 1, t)
    if f < LAND:
        t = (f - APEX) / (LAND - APEX); return 18 * (1 - t * t), lerp(-7, -3, ss(t)), 1, lerp(1, 1.04, t)
    if f < SETTLE:   # squash and recover
        t = (f - LAND) / (SETTLE - LAND); k = math.sin(t * math.pi) * (1 - t)
        return -2.5 * k, -3 * (1 - ss(t)), 1 + .1 * k, 1 - .12 * k
    return 0, 0, 1, 1

def xform(p, f):
    lift, r, sx, sy = body_state(f)
    x, y = 60 + (p[0] - 60) * sx, 112 + (p[1] - 112) * sy   # scale about cup bottom
    x, y = rot((x, y), (60, 100), r)
    return (x, y - lift)

def air(f):  # 0 grounded .. 1 legs tucked
    if f < ANT or f >= LAND + 2: return 0
    if f < APEX: return ss((f - ANT) / (APEX - 2 - ANT))
    return 1 - ss((f - APEX) / (LAND + 2 - APEX))

HIPS = [(49, 109), (72, 108)]
SHOULDERS = [(29, 88.5), (91, 87.5)]
L1 = L2 = 7.6

def ik(h, foot, fwd=1):
    dx, dy = foot[0] - h[0], foot[1] - h[1]; d = math.hypot(dx, dy)
    d = min(d, L1 + L2 - 1e-3)
    a = math.atan2(dy, dx); b = math.acos((L1 * L1 + d * d - L2 * L2) / (2 * L1 * d))
    a2 = a - b * fwd  # knee towards facing direction (right)
    return (h[0] + L1 * math.cos(a2), h[1] + L1 * math.sin(a2))

def leg(i, f):
    h = xform(HIPS[i], f)
    # walk: treadmill foot offset, legs half a cycle apart
    if f < WALK_END:
        amp = ss(f / 6) * ss((WALK_END - f) / 6)
        p = (f / CYCLE + i * .5) % 1
        if p < .5:  x, lift = lerp(7, -7, p / .5), 0
        else:       q = (p - .5) / .5; x, lift = lerp(-7, 7, ss(q)), 5.5 * math.sin(q * math.pi)
        foot = (HIPS[i][0] + 1 + x * amp, GROUND - lift * amp)
    else:
        foot = (HIPS[i][0] + 1, GROUND)
    foot = (foot[0], min(foot[1], GROUND))
    knee = ik(h, foot)
    a = air(f)
    if a:
        tk = xform((HIPS[i][0] - 7, HIPS[i][1] + 9.5), f); tf = xform((HIPS[i][0] - 16, HIPS[i][1] + 13), f)
        knee, foot = lerp2(knee, tk, a), lerp2(foot, tf, a)
    return [h, knee, foot]

def arm(i, f):
    s = xform(SHOULDERS[i], f)
    _, r, _, _ = body_state(f)
    hang = [(-9, 12), (9, 12)][i]
    up = [(-20, -11), (18, -17)][i]
    v = hang
    if f < WALK_END:
        amp = ss(f / 6) * ss((WALK_END - f) / 6)
        sw = 28 * math.sin(f / CYCLE * 2 * math.pi + (math.pi if i == 0 else 0)) * amp
        v = rot(v, (0, 0), sw)
    t = 0
    if f >= WALK_END:
        if f < ANT: t = -.25 * ss((f - WALK_END) / (ANT - WALK_END))   # wind back
        elif f < APEX: t = lerp(-.25, 1, ss((f - ANT) / (APEX - ANT)))
        elif f < SETTLE: t = 1 - ss((f - APEX - 4) / (SETTLE - APEX - 4))
    if t >= 0: v = lerp2(v, up, t)
    else: v = rot(v, (0, 0), 30 * t * (1 if i == 0 else -1))
    v = rot(v, (0, 0), r)
    return [s, (s[0] + v[0], s[1] + v[1])]

# ---------- lottie ----------
def bez(pts):
    b = Bezier()
    for p in pts: b.add_point(NVector(*C(*p)))
    return b

def stroke(color, w):
    s = objects.Stroke(NVector(*color), w); s.line_cap = LineCap.Round; s.line_join = LineJoin.Round; return s

def limb_layer(name, fn):
    lay = objects.ShapeLayer(); lay.name = name
    g = objects.Group(); path = objects.Path()
    for f in range(N + 1): path.shape.add_keyframe(f, bez(fn(f % N)), LIN)
    g.add_shape(path); g.add_shape(stroke((.067, .067, .067), 4.6)); g.add_shape(stroke((1, 1, 1), 9.5))
    lay.add_shape(g); return lay

def svg_layer(inner, name):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 150 150" width="150" height="150"><g transform="translate({OX} {OY})">{inner}</g></svg>'
    an = parse_svg_file(io.StringIO(svg))
    lay = objects.ShapeLayer(); lay.name = name
    for l in an.layers: lay.shapes.extend(l.shapes)
    return lay

def body_svg():
    pleats = M.L('M42 81 Q42.5 96 43.5 109.5', 2.6) + M.L('M86 80.5 Q85.2 95 82.5 108.5', 2.6)
    chips = M.chip(48, 50, -20) + M.chip(70, 43, 15) + M.chip(84, 59) + M.chip(33, 60, 25) + M.chip(60, 61, -5)
    return (f'<path d="{M.CUP}" fill="#fff" stroke="{M.K}" stroke-width="4.6" stroke-linejoin="round"/>' + pleats
            + f'<path d="{M.DOME}" fill="#fff" stroke="{M.K}" stroke-width="4.6" stroke-linejoin="round"/>' + chips)

def build():
    an = objects.Animation(N, FPS); an.width = an.height = 150; an.name = 'lo1234-cho'
    # body rig: outer null = lift + rotation about (60,100); inner null = squash about (60,112)
    outer = objects.NullLayer(); outer.name = 'body-rot'
    inner = objects.NullLayer(); inner.name = 'body-squash'
    outer.transform.anchor_point.value = NVector(*C(60, 100))
    inner.transform.anchor_point.value = NVector(*C(60, 112))
    for f in range(N + 1):
        lift, r, sx, sy = body_state(f % N)
        outer.transform.position.add_keyframe(f, NVector(*C(60, 100 - lift)), LIN)
        outer.transform.rotation.add_keyframe(f, r, LIN)
        inner.transform.position.add_keyframe(f, NVector(*C(60, 112)), LIN)
        inner.transform.scale.add_keyframe(f, NVector(sx * 100, sy * 100), LIN)
    body = svg_layer(body_svg(), 'body'); face = svg_layer(M.L('M56 84.5 V90.5', 3.4) + M.L('M76 85 V90', 3.1), 'eyes')
    mouth = svg_layer(M.L('M59.5 94.5 Q66.5 102 72.5 94.5', 3) + M.BLUSH, 'mouth')
    # blink twice: squash the face vertically around the eyes
    face.transform.anchor_point.value = NVector(*C(66, 87.5)); face.transform.position.value = NVector(*C(66, 87.5))
    for f0 in (20, 80):
        for df, s in ((0, 100), (2, 15), (4, 100)):
            face.transform.scale.add_keyframe(f0 + df, NVector(100, s), LIN)
    shadow = objects.ShapeLayer(); shadow.name = 'shadow'
    g = objects.Group(); e = objects.Ellipse(NVector(*C(60, 127)), NVector(34, 5))
    g.add_shape(e); g.add_shape(objects.Fill(NVector(.53, .53, .53))); shadow.add_shape(g)
    shadow.transform.anchor_point.value = NVector(*C(60, 127)); shadow.transform.position.value = NVector(*C(60, 127))
    shadow.transform.opacity.value = 35
    for f in range(0, N + 1, 2):
        lift = max(0, body_state(f % N)[0]); k = 100 - lift * 2.6
        shadow.transform.scale.add_keyframe(f, NVector(k, k), LIN)
    # landing dust
    dust = svg_layer('<path d="M38 122 L31 118 M82 122 L89 118 M42 126 L34 126 M78 126 L86 126" stroke="#999" stroke-width="2.4" stroke-linecap="round" fill="none"/>', 'dust')
    dust.transform.anchor_point.value = NVector(*C(60, 124)); dust.transform.position.value = NVector(*C(60, 124))
    for f, o, s in ((0, 0, 60), (LAND, 0, 60), (LAND + 2, 100, 90), (LAND + 9, 0, 125), (N, 0, 125)):
        dust.transform.opacity.add_keyframe(f, o, LIN); dust.transform.scale.add_keyframe(f, NVector(s, s), LIN)
    layers = [face, mouth, body, limb_layer('arm-r', lambda f: arm(1, f)), limb_layer('arm-l', lambda f: arm(0, f)),
              limb_layer('leg-r', lambda f: leg(1, f)), limb_layer('leg-l', lambda f: leg(0, f)), dust, shadow, inner, outer]
    for i, l in enumerate(layers):
        l.index = i + 1; l.in_point, l.out_point = 0, N
    outer_i, inner_i = layers.index(outer) + 1, layers.index(inner) + 1
    inner.parent_index = outer_i; body.parent_index = inner_i; face.parent_index = inner_i; mouth.parent_index = inner_i
    for l in layers: an.add_layer(l)
    return an

if __name__ == '__main__':
    an = build()
    for out in sys.argv[1:] or ['lottie/cho.json']:
        os.makedirs(os.path.dirname(out) or '.', exist_ok=True)
        export_lottie(an, out)
        print(out, os.path.getsize(out) // 1024, 'KB')
