"""Build lo1234 muffin emotes as Lottie animations (one JSON per mood).

Each mood is split into layers (feet, arms, body, eyes, mouth, extra) so parts can move on
their own. Shapes are the same as the approved SVG set (mascot2.py), drawn in a 120x124 box.
"""
import io
import json
import os
import sys

from lottie import objects, NVector
from lottie.parsers.svg import parse_svg_file

from lottie.objects import easing

K = '#111'
W = 5
FPS = 30
FRAMES = 60  # 2 s loop


# ---------- shapes (same as mascot2.py) ----------
ARMS = dict(
    down=('M25 84 L15 94', 'M95 84 L105 94'),
    wave=('M25 84 L15 94', 'M95 82 L106 68'),
    up=('M25 82 L14 68', 'M95 82 L106 68'),
    hips=('M25 80 L15 88 L24 96', 'M95 80 L105 88 L96 96'),
    cheeks=('M25 86 L30 96', 'M95 86 L90 96'),
)
POSE = dict(vui='wave', cuoi='up', buon='down', ngacnhien='cheeks', yeu='up', ngu='down', gian='hips', nhay='wave')


def arm(d):
    return f'<path d="{d}" stroke="{K}" stroke-width="7" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'


FEET = (f'<ellipse cx="47" cy="115" rx="7" ry="4" fill="{K}"/><ellipse cx="73" cy="115" rx="7" ry="4" fill="{K}"/>'
        f'<path d="M47 109 V113 M73 109 V113" stroke="{K}" stroke-width="5" stroke-linecap="round"/>')
PLEATS = ''.join(f'<path d="M{x} 75 L{60 + (x - 60) * 0.86:.1f} 106" stroke="{K}" stroke-width="3" stroke-linecap="round"/>' for x in (34, 86))
BODY = (f'<path d="M24 70 L96 70 L88 108 Q60 113 32 108 Z" fill="#fff" stroke="{K}" stroke-width="{W}" stroke-linejoin="round"/>'
        + PLEATS +
        f'<path d="M20 72 C8 70 10 54 22 54 C18 40 32 32 42 38 C46 24 64 22 70 34 C80 24 98 32 94 46 C106 48 106 66 98 70 C96 76 90 74 86 74 L34 74 C28 76 22 76 20 72 Z" fill="#fff" stroke="{K}" stroke-width="{W}" stroke-linejoin="round"/>'
        f'<ellipse cx="50" cy="50" rx="3.4" ry="2.6" fill="{K}" transform="rotate(-20 50 50)"/>'
        f'<ellipse cx="72" cy="44" rx="3.4" ry="2.6" fill="{K}" transform="rotate(15 72 44)"/>'
        f'<ellipse cx="84" cy="60" rx="3.4" ry="2.6" fill="{K}"/>'
        f'<ellipse cx="34" cy="60" rx="3.4" ry="2.6" fill="{K}" transform="rotate(25 34 60)"/>'
        f'<ellipse cx="62" cy="62" rx="3" ry="2.3" fill="{K}"/>')


def eye(x, y):
    return f'<ellipse cx="{x}" cy="{y}" rx="4" ry="5" fill="{K}"/><circle cx="{x + 1.3}" cy="{y - 1.8}" r="1.5" fill="#fff"/>'


BLUSH = ''.join(f'<path d="M{x} 97 l3 -4" stroke="{K}" stroke-width="2" stroke-linecap="round"/>' for x in (38, 42, 76, 80))
CAT = f'<path d="M54 95 Q57 99 60 95 Q63 99 66 95" stroke="{K}" stroke-width="3" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'


def arc(x, y, up=True):
    a, b = (2, 5) if up else (-2, -5)
    return f'<path d="M{x - 5} {y + a} Q{x} {y - b} {x + 5} {y + a}" stroke="{K}" stroke-width="3.5" fill="none" stroke-linecap="round"/>'


def heart(x, y, s=1.0):
    return (f'<path d="M{x} {y + 4 * s} C{x - 8 * s} {y - 2 * s} {x - 4 * s} {y - 8 * s} {x} {y - 3 * s} '
            f'C{x + 4 * s} {y - 8 * s} {x + 8 * s} {y - 2 * s} {x} {y + 4 * s}Z" fill="{K}"/>')


def zee(x, y, s):  # a drawn "z" (no fonts in Lottie)
    return f'<path d="M{x} {y} h{s} l{-s} {s} h{s}" stroke="{K}" stroke-width="{2.4 * s / 8:.2f}" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'


# mood -> (eyes, mouth/face rest, eye centre y)
FACE = dict(
    vui=(eye(49, 88) + eye(71, 88), BLUSH + CAT, 88),
    cuoi=(arc(49, 89) + arc(71, 89), BLUSH + f'<path d="M52 94 Q60 106 68 94 Z" fill="{K}" stroke="{K}" stroke-width="2" stroke-linejoin="round"/>', 89),
    buon=(eye(49, 89) + eye(71, 89), f'<path d="M43 82 L53 79" stroke="{K}" stroke-width="3" stroke-linecap="round"/><path d="M77 82 L67 79" stroke="{K}" stroke-width="3" stroke-linecap="round"/><path d="M55 101 Q60 97 65 101" stroke="{K}" stroke-width="3" fill="none" stroke-linecap="round"/>', 89),
    ngacnhien=(eye(49, 87) + eye(71, 87), BLUSH + f'<ellipse cx="60" cy="99" rx="4" ry="5" fill="#fff" stroke="{K}" stroke-width="3"/>', 87),
    yeu=(heart(49, 88) + heart(71, 88), BLUSH + CAT, 88),
    ngu=(arc(49, 88, False) + arc(71, 88, False), BLUSH + f'<ellipse cx="60" cy="99" rx="2.6" ry="2" fill="{K}"/>', 88),
    gian=(eye(49, 90) + eye(71, 90), f'<path d="M42 81 L54 86" stroke="{K}" stroke-width="3.5" stroke-linecap="round"/><path d="M78 81 L66 86" stroke="{K}" stroke-width="3.5" stroke-linecap="round"/><path d="M54 102 Q60 97 66 102" stroke="{K}" stroke-width="3" fill="none" stroke-linecap="round"/>', 90),
    nhay=(eye(49, 88) + arc(71, 89), BLUSH + f'<path d="M53 95 Q60 103 67 95" stroke="{K}" stroke-width="3" fill="none" stroke-linecap="round"/>', 88),
)
TEAR = f'<path d="M45 95 Q42 101 45 104 Q48 101 45 95Z" fill="#fff" stroke="{K}" stroke-width="2"/>'
EXTRA = dict(
    ngu=zee(92, 16, 9) + zee(104, 6, 6),
    gian=f'<path d="M100 16 l7 7 m0 -7 l-7 7" stroke="{K}" stroke-width="3" stroke-linecap="round"/>',
    yeu=heart(100, 20, 0.8),
    ngacnhien=f'<path d="M103 10 v10 M103 25 v1" stroke="{K}" stroke-width="4" stroke-linecap="round"/>',
    buon=TEAR,
)

