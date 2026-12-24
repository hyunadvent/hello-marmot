"""도장 전용 가구 그림: 보석 나비 액자 · 황금 벚꽃 나무 · 초콜릿 분수 · 별빛 왕실 침대와 그 움직임 프레임.

황금 테두리·보석·진주·벨벳을 쓰고, 어딘가에 황금 발자국 문장을 새긴다(도장으로만 살 수 있다는 표시).
가구(정지 그림)는 <자리>_4, 상점 카드에 쓰는 완성 그림은 <자리>_4_card로 저장하고, 움직이는 부분은 프레임마다 새로 그린다.
화면에서 겹치는 자리와 빠르기는 lib/screens/burrow_effects.dart가 정한다.
 - butter_<a|b|c>_0~7 보석 나비의 날갯짓, jewel_dust 나비가 흘리는 빛 가루
 - canopy_0~23 바람에 일렁이는 벚꽃 가지와 등불, petal_0~7 빙글 떨어지는 꽃잎, rose_glow 분홍 빛
 - choco_0~11 3단 황금 분수를 흘러내리는 초콜릿
 - drape_0~23 벨벳 커튼과 술 장식, royal_glow 보랏빛

실행: python tools/art/royal_art.py [이름 일부 ...]
결과: assets/images/burrow/{,2.0x/,3.0x/}*.webp, 확인 시트 tools/art/build/royal_sheet.png
"""
from __future__ import annotations

import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from burrow_art import curve, save, soft
from common import BUILD, IMG
from game_v2 import rrect_pts
from map_art import OL, glow, mix, shadow, sparkle
from moving_art import star
from vec import Canvas, catmull, ellipse_pts

TAU = 2 * math.pi
G, GL, GW, GD = (246, 194, 84), (255, 230, 146), (255, 250, 220), (200, 128, 48)  # 황금: 본색·밝은 면·빛·그늘
GOLD = [(0, GL), (0.3, G), (0.72, (232, 164, 62)), (1, GD)]
IVORY = (255, 250, 238)


# ---------------------------------------------------------------- 고급 재료


def grad(c, pts, stops, line=OL, lw=1.5, horiz=False):
    """여러 색이 이어지는 면(황금·벨벳·보석)."""
    q = np.array([c.P(x, y) for x, y in pts])
    x0, y0 = np.floor(q.min(0)).astype(int); x1, y1 = np.ceil(q.max(0)).astype(int) + 1
    n = max(2, (x1 - x0) if horiz else (y1 - y0))
    t = np.linspace(0, 1, n)
    col = np.stack([np.interp(t, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], -1)
    arr = np.broadcast_to(col[None, :, :] if horiz else col[:, None, :], (y1 - y0, x1 - x0, 3)).astype(np.uint8)
    m = Image.new("L", (x1 - x0, y1 - y0), 0)
    ImageDraw.Draw(m).polygon([(float(a - x0), float(b - y0)) for a, b in q], fill=255)
    c.img.paste(Image.fromarray(arr.copy()), (int(x0), int(y0)), m)
    c.d = ImageDraw.Draw(c.img)
    if line is not None:
        c.poly(pts, None, line, lw)


def gold(c, pts, line=OL, lw=1.5, horiz=False):
    grad(c, pts, GOLD, line, lw, horiz)


def gem(c, x, y, r, col, set_=True, sq=1.0):
    """금테를 두른 보석: 위가 밝고 깎인 면이 빛난다."""
    if set_:
        c.ellipse(x, y, r * 1.5, r * 1.5 * sq, OL, None); gold(c, ellipse_pts(x, y, r * 1.5 - 0.5, r * 1.5 * sq - 0.5), None)
    grad(c, ellipse_pts(x, y, r, r * sq, n=24), [(0, mix(col, (255, 255, 255), 0.45)), (0.5, col), (1, mix(col, (40, 16, 60), 0.42))], mix(col, (40, 16, 60), 0.6), max(0.4, r * 0.16))
    c.poly([(x - r * 0.5, y - r * 0.5 * sq), (x + r * 0.42, y - r * 0.56 * sq), (x + r * 0.2, y - r * 0.05 * sq), (x - r * 0.3, y)], mix(col, (255, 255, 255), 0.62), None)
    c.dot(x - r * 0.3, y - r * 0.36 * sq, r * 0.2, (255, 255, 255))


def pearl(c, x, y, r):
    c.dot(x, y, r, (150, 112, 120)); c.dot(x, y, r * 0.8, (250, 238, 240)); c.dot(x + r * 0.16, y + r * 0.2, r * 0.42, (240, 214, 226)); c.dot(x - r * 0.26, y - r * 0.28, r * 0.3, (255, 255, 255))


def paw(c, x, y, s, col, line=None):
    """마멋 발자국 문장."""
    pts = [(0, 0.34, 0.5, 0.4)] + [(dx, dy, 0.2, 0.26) for dx, dy in ((-0.62, -0.12), (-0.24, -0.5), (0.24, -0.5), (0.62, -0.12))]
    if line:
        for dx, dy, rx, ry in pts:
            c.ellipse(x + dx * s, y + dy * s, rx * s + 0.7, ry * s + 0.7, line, None)
    for dx, dy, rx, ry in pts:
        c.ellipse(x + dx * s, y + dy * s, rx * s, ry * s, col, None)


def medal(c, x, y, r, col=(116, 62, 140)):
    """발자국을 새긴 황금 문장."""
    c.dot(x, y, r, OL); gold(c, ellipse_pts(x, y, r - 0.9, r - 0.9), None)
    c.dot(x, y, r * 0.7, mix(GD, OL, 0.3)); c.dot(x, y, r * 0.62, col)
    paw(c, x, y, r * 0.44, GL)
    c.arc(x, y, r * 0.8, r * 0.8, 200, 260, GW, max(0.6, r * 0.1))


def scroll(c, x, y, s, sx=1, sy=1, w=1.7):
    """소용돌이 금장식."""
    p = [(x + sx * s * (0.1 + 0.075 * a) * math.cos(a) * 1.05, y + sy * s * (0.1 + 0.075 * a) * math.sin(a)) for a in np.linspace(0.2, 7.6, 40)]
    c.line(p, OL, w + 1.5); c.line(p, G, w); c.line(p[14:30], GL, w * 0.45)


def crown(c, x, y, s):
    """진주와 보석을 단 왕관(밑면 가운데 x, y)."""
    p = [(x - s, y), (x - s * 1.12, y - s * 0.86), (x - s * 0.52, y - s * 0.44), (x, y - s * 1.2), (x + s * 0.52, y - s * 0.44), (x + s * 1.12, y - s * 0.86), (x + s, y)]
    gold(c, p, OL, max(1.0, s * 0.14))
    c.line([(x - s * 0.8, y - s * 0.62), (x - s * 0.74, y - s * 0.2)], GW, s * 0.1)
    gold(c, rrect_pts(x - s * 1.04, y - s * 0.16, x + s * 1.04, y + s * 0.18, s * 0.12), OL, max(0.9, s * 0.12))
    for dx, dy in ((-1.12, -0.9), (0, -1.26), (1.12, -0.9)):
        pearl(c, x + dx * s, y + dy * s, s * 0.2)
    gem(c, x, y - s * 0.44, s * 0.2, (232, 70, 104), False)


# ---------------------------------------------------------------- 보석 나비 액자 (80×92)


def _petals(c, x, y, r, col=IVORY, eye=G):
    for j in range(5):
        a = j * TAU / 5 - math.pi / 2
        c.ellipse(x + r * 0.62 * math.cos(a), y + r * 0.62 * math.sin(a), r * 0.52, r * 0.52, (150, 104, 120), None)
    for j in range(5):
        a = j * TAU / 5 - math.pi / 2
        c.ellipse(x + r * 0.62 * math.cos(a), y + r * 0.62 * math.sin(a), r * 0.42, r * 0.42, col, None)
    c.dot(x, y, r * 0.34, GD); c.dot(x, y, r * 0.24, eye)


def frame_4():
    """황금 조각 액자. 벨벳 판 위의 금가지에 진주 꽃이 피었다. 나비는 butter_*로 날아다닌다."""
    c = Canvas(80, 92, 6, 3)
    soft(c, [(9, 20), (74, 20), (74, 92), (9, 92)], (60, 34, 30), 70, 1.6)
    for sx in (-1, 1):  # 네 모서리와 옆의 금장식
        scroll(c, 40 + sx * 29, 17, 9, sx, 1); scroll(c, 40 + sx * 30, 83, 8, sx, -1)
        for yy in (42, 62):
            gold(c, catmull([(40 + sx * 32, yy - 6), (40 + sx * 38, yy), (40 + sx * 32, yy + 6)], n=8), OL, 1.2)
    arch = lambda g: [(8 - g, 88 + g), (8 - g, 36)] + [(40 - (32 + g) * math.cos(a), 36 - (22 + g) * math.sin(a)) for a in np.linspace(0, math.pi, 40)] + [(72 + g, 36), (72 + g, 88 + g)]
    gold(c, arch(0), OL, 1.9)
    c.poly(arch(-2.6), None, GW, 0.9); c.poly(arch(-4.4), None, GD, 1.4)
    for i in range(13):  # 구슬 띠
        a = math.pi * (i + 0.5) / 13
        c.dot(40 - 29.4 * math.cos(a), 36 - 19.6 * math.sin(a), 1.0, GW)
    grad(c, arch(-6.6), [(0, (34, 74, 104)), (0.5, (38, 98, 120)), (1, (66, 60, 120))], OL, 1.4)
    glow(c, 40, 50, 20, 22, (120, 214, 214), 90, 6)
    rnd = random.Random(5)
    for _ in range(34):  # 벨벳에 뿌린 금가루
        a, r = rnd.uniform(0, TAU), rnd.uniform(4, 22)
        c.dot(40 + r * math.cos(a), 52 + r * 1.2 * math.sin(a), rnd.uniform(0.25, 0.6), GL)
    for pts in (((18, 78), (28, 70), (38, 58), (47, 44), (58, 34)), ((33, 64), (28, 52), (22, 44)), ((42, 52), (54, 54), (60, 60)), ((26, 72), (40, 74), (54, 76))):
        p = curve(*pts); c.line(p, (70, 40, 50), 2.6); c.line(p, G, 1.6); c.line(p[2:-6], GL, 0.6)
    for x, y, a in ((25, 63, 200), (36, 48, 230), (52, 46, 20), (47, 63, 60), (34, 77, 100), (57, 40, 80), (20, 52, 170)):
        t = math.radians(a); dx, dy = math.cos(t) * 3.4, math.sin(t) * 3.4
        c.blob([(x - dx, y - dy), (x - dy * 0.42, y + dx * 0.42), (x + dx, y + dy), (x + dy * 0.42, y - dx * 0.42)], (130, 220, 190), (30, 74, 84), 0.7, n=6)
    for x, y, r, col in ((58, 33, 5.4, IVORY), (22, 43, 4.8, (255, 206, 220)), (61, 61, 5.2, (255, 206, 220)), (39, 57, 4.4, IVORY), (55, 76, 4.2, IVORY), (19, 77, 4.0, (255, 224, 190))):
        _petals(c, x, y, r, col)
    soft(c, [(16, 34), (26, 22), (32, 20), (20, 76), (15, 76)], (255, 255, 255), 46, 0.8)  # 유리 광택
    c.poly(arch(-6.6), None, OL, 1.2)
    for x, y, col in ((8, 62, (232, 70, 104)), (72, 62, (232, 70, 104)), (8, 42, (96, 150, 240)), (72, 42, (96, 150, 240))):
        gem(c, x, y, 2.1, col)
    medal(c, 40, 86, 6.6, (36, 90, 112))
    crown(c, 40, 13.6, 7.6)
    return c.result()


WING = {  # 윗날개, 아랫날개, 점무늬
    "a": ((74, 148, 246), (120, 214, 250), (255, 240, 170)),
    "b": ((240, 86, 134), (255, 164, 120), (255, 244, 200)),
    "c": ((150, 100, 236), (236, 140, 240), (190, 250, 240)),
}


def butter(kind, k):
    """보석 나비(40×36) 여덟 장. 날개를 활짝 폈다 등 뒤로 모으고, 몸이 그만큼 오르내린다. 오른쪽을 보고 난다."""
    c = Canvas(40, 36, 9, 3)
    top, low, spot = WING[kind]
    ph = int(k) * TAU / 8
    op = 0.6 + 0.4 * math.cos(ph)  # 1 활짝 ~ 0.2 모음
    lift = 5.0 * (1 - op)
    lag = 1.3 * math.sin(ph)
    tilt = math.radians(20)
    cx, cy = 20, 19 - 1.6 * math.sin(ph)
    R = lambda u, v: (cx + u * math.cos(tilt) - v * math.sin(tilt), cy + u * math.sin(tilt) + v * math.cos(tilt))
    glow(c, cx, cy, 12 * op + 3, 10, mix(top, (255, 255, 255), 0.4), 80, 2.6)
    for s in (-1, 1):
        o = op * (1.0 if s > 0 else 0.92)
        W = lambda x, y: R(s * x * o, y - lift * (x / 16) + lag * (x / 16) ** 2)
        lower = [W(*p) for p in ((1, 1.4), (7, 1.6), (11.6, 5.4), (11, 10.4), (7.4, 11.6), (5.6, 15.4), (4.0, 11.4), (1.6, 7))]
        upper = [W(*p) for p in ((1, 0.6), (3.4, -6.6), (9, -12.6), (15.6, -13.6), (17, -9.4), (14.4, -3), (9, 1.4), (4, 2))]
        for pts, col in ((lower, low), (upper, top)):
            P = catmull(pts, n=10)
            grad(c, P, [(0, mix(col, (255, 255, 255), 0.5)), (0.55, col), (1, mix(col, (50, 20, 90), 0.4))], OL, 1.5)
            c.poly(P, None, G, 0.55)
        for a, b, w in (((1.4, 0), (12.6, -10.4), 0.8), ((1.4, 0.2), (13, -4.6), 0.7), ((1.4, 2), (9.4, 8.6), 0.7), ((1.4, 2), (5.8, 11.6), 0.6)):  # 금줄 맥
            c.line([W(*a), W(*b)], GL, w)
        for x, y, r in ((14.2, -10.6, 1.25), (12.8, -6.6, 1.0), (9.6, -10.2, 0.9), (9, 7.6, 1.2), (5.6, 10.6, 0.8)):
            px, py = W(x, y); c.ellipse(px, py, max(0.35, r * o), r, spot, None)
        a, b = W(5, -8), W(9.4, -11.6)
        c.line([a, b], (255, 255, 255), 0.9)
    c.poly(catmull([R(-1.4, -3), R(0, -5), R(1.4, -3), R(1.1, 5), R(0, 9), R(-1.1, 5)], n=8), (104, 62, 48), OL, 1.0)
    for i in range(3):
        c.line([R(-0.8, i * 2.4 - 0.4), R(0.8, i * 2.4 - 0.4)], G, 0.8)
    c.dot(*R(0, -4.8), 1.9, OL); c.dot(*R(0, -4.8), 1.2, (150, 96, 70))
    for s in (-1, 1):
        q = curve(R(s * 0.5, -6), R(s * 1.6, -9.4), R(s * 4.0, -11.4), n=8); c.line(q, OL, 0.8); c.dot(*q[-1], 0.9, G)
    return c.result()


def jewel_dust():
    c = Canvas(16, 16, 10, 3)
    glow(c, 8, 8, 4, 4, (150, 236, 255), 150, 1.6)
    c.poly([(8, 3.6), (11.2, 8), (8, 12.4), (4.8, 8)], (190, 246, 255), (70, 130, 190), 0.8)
    c.poly([(8, 4.6), (10.2, 8), (8, 8)], (255, 255, 255), None)
    return c.result()


# ---------------------------------------------------------------- 황금 벚꽃 나무 (94×106)

TREE = [  # 꽃송이 뭉치: x, y, 반지름, 흔들림 때, 앞뒤(0 뒤)
    (20, 42, 13, 0.0, 0), (74, 40, 13, 0.55, 0), (47, 22, 16, 0.3, 0), (31, 25, 13, 0.15, 0), (64, 24, 13, 0.42, 0),
    (15, 51, 9, 0.05, 1), (80, 50, 9.4, 0.6, 1), (30, 43, 12, 0.12, 1), (64, 42, 12.4, 0.5, 1), (47, 35, 13, 0.3, 1), (47, 15, 10, 0.33, 1),
]


def plant_4():
    """금빛 줄기의 분재. 꽃가지와 등불은 canopy_*, 꽃잎은 petal_*."""
    c = Canvas(94, 106, 6, 3)
    shadow(c, 47, 101, 28, 4.4)
    rnd = random.Random(3)
    for _ in range(15):  # 바닥에 떨어진 꽃잎
        x = 47 + rnd.choice((-1, 1)) * rnd.uniform(18, 40); y = rnd.uniform(98, 104)
        c.ellipse(x, y, 2.0, 1.0, (206, 116, 146), None, angle=rnd.uniform(-20, 20)); c.ellipse(x, y - 0.2, 1.5, 0.7, (255, 196, 212), None)
    # 줄기: 굽이치는 황금 분재
    def limb(pts, w0, w1):
        m = curve(*pts, n=14); n = len(m); L, R = [], []
        for i, (x, y) in enumerate(m):
            a, b = m[max(0, i - 1)], m[min(n - 1, i + 1)]
            d = math.hypot(b[0] - a[0], b[1] - a[1]) or 1
            nx, ny = -(b[1] - a[1]) / d, (b[0] - a[0]) / d
            w = w0 + (w1 - w0) * (i / (n - 1)) ** 0.8
            L.append((x + nx * w, y + ny * w)); R.append((x - nx * w, y - ny * w))
        grad(c, L + R[::-1], [(0, GW), (0.3, GL), (0.7, G), (1, (226, 156, 58))], OL, 1.5, True)
        c.line(L[3:-4], GW, 0.8); c.line([(x * 0.6 + a * 0.4, y * 0.6 + b * 0.4) for (x, y), (a, b) in zip(R[4:-6], L[4:-6])], GD, 0.8)
    limb([(44, 60), (36, 50), (24, 44)], 2.4, 1.1); limb([(47, 56), (58, 49), (70, 44)], 2.4, 1.1)
    limb([(48, 86), (41, 74), (50, 63), (45, 50), (47, 30)], 5.4, 1.8)
    for x, y in ((44.6, 77), (47.4, 66)):
        c.arc(x, y, 1.9, 1.5, 0, 360, GD, 0.8)
    # 백자 화분: 금테, 금꽃 덩굴, 발자국 문장
    grad(c, catmull([(24, 81), (25.6, 92), (33, 101), (61, 101), (68.4, 92), (70, 81)], closed=False, n=10), [(0, (232, 236, 252)), (0.28, (255, 255, 255)), (0.7, (244, 244, 254)), (1, (186, 192, 226))], OL, 1.8, True)
    for s in (-1, 1):
        p = curve((47 + s * 9, 93), (47 + s * 13, 88.6), (47 + s * 17, 91), (47 + s * 19, 87)); c.line(p, G, 1.0)
        for q in (6, 20, 36):
            x, y = p[min(q, len(p) - 1)]; c.ellipse(x, y, 1.5, 0.9, (116, 150, 226), None, angle=s * 40)
    gold(c, rrect_pts(34, 99, 60, 103.4, 1.6), OL, 1.3)
    gold(c, rrect_pts(20, 76, 74, 84, 3), OL, 1.7); c.line([(24, 78.2), (70, 78.2)], GW, 1.0)
    for i in range(7):
        pearl(c, 26 + i * 7, 81.2, 1.25)
    c.ellipse(47, 76.4, 23, 2.8, OL, None); c.ellipse(47, 76.6, 21.4, 2.0, (118, 178, 110), None)
    for x in (31, 38, 56, 63):
        c.ellipse(x, 76, 3.4, 1.8, (150, 206, 128), None)
    c.poly([(44, 77.4), (43.6, 71), (52, 71), (53.4, 77.4)], None, None)
    medal(c, 47, 92, 6.2, (214, 92, 132))
    return c.result()


def _blossom(c, x, y, r, col, rot):
    for j in range(5):
        a = rot + j * TAU / 5
        c.ellipse(x + r * 0.58 * math.cos(a), y + r * 0.58 * math.sin(a), r * 0.5, r * 0.5, col, None)
    c.dot(x, y, r * 0.3, (232, 96, 134))
    for j in range(5):
        a = rot + (j + 0.5) * TAU / 5
        c.dot(x + r * 0.42 * math.cos(a), y + r * 0.42 * math.sin(a), r * 0.1, GL)


def canopy(k, N=24):
    """꽃가지(94×106) 스물네 장: 뭉치마다 다른 박자로 일렁이고 등불과 수정이 흔들린다."""
    c = Canvas(94, 106, 5, 3)
    ph = k / N
    S = lambda o, n=1: math.sin(TAU * (ph * n + o))
    glow(c, 47, 36, 36, 26, (255, 170, 200), 90, 8)
    move = lambda x, y, o: (x + 1.9 * S(o + x / 200) * (1.35 - y / 80), y + 0.9 * S(o + 0.25))
    pos = [(*move(x, y, o), r * (1 + 0.018 * S(o + 0.4)), z) for x, y, r, o, z in TREE]
    for x, y, r, z in pos:  # 한 덩어리로 보이는 외곽선
        c.dot(x, y, r + 1.5, (150, 66, 98))
    PAL = [((238, 134, 168), (250, 166, 192)), ((250, 172, 198), (255, 206, 220))]
    for z in (0, 1):
        for i, (x, y, r, zz) in enumerate(pos):
            if zz != z:
                continue
            if z:
                c.dot(x, y + 0.9, r + 0.7, (226, 120, 156))
            c.dot(x, y, r, PAL[z][0]); c.dot(x - r * 0.12, y - r * 0.16, r * 0.82, PAL[z][1])
            if z:
                c.dot(x - r * 0.24, y - r * 0.32, r * 0.5, (255, 226, 234))
    rnd = random.Random(17)
    for i, (x, y, r, z) in enumerate(pos):  # 꽃송이
        for j in range(9 if z else 10):
            a, d = rnd.uniform(0, TAU), r * math.sqrt(rnd.uniform(0.05, 0.84))
            col = rnd.choice([(255, 250, 250), (255, 232, 240), (255, 214, 228)])
            br = rnd.uniform(1.9, 3.0) * (1.0 if z else 0.86)
            bx, by = x + d * math.cos(a), y + d * math.sin(a)
            c.dot(bx, by + 0.4, br * 1.12, (228, 128, 162))
            _blossom(c, bx, by, br, col, rnd.uniform(0, 1.2) + 0.12 * S(rnd.uniform(0, 1)))
    for x, y, o in ((24, 36, 0.1), (62, 18, 0.5), (74, 46, 0.8), (40, 44, 0.35), (36, 14, 0.65)):  # 금빛 잎
        x, y = move(x, y, 0.3)
        a = o * 9 + 0.12 * S(o); dx, dy = math.cos(a) * 2.6, math.sin(a) * 2.6
        c.blob([(x - dx, y - dy), (x - dy * 0.5, y + dx * 0.5), (x + dx, y + dy), (x + dy * 0.5, y - dx * 0.5)], G, OL, 0.8, n=6); c.line([(x - dx * 0.5, y - dy * 0.5), (x + dx * 0.6, y + dy * 0.6)], GW, 0.5)
    for x0, y0, L, o, kind in ((12, 58, 3, 0.0, "lamp"), (83, 57, 5, 0.5, "lamp"), (28, 53, 6, 0.2, "drop"), (67, 53, 7, 0.65, "drop")):  # 매달린 등불과 수정
        x, y = move(x0, y0, o)
        a = 0.2 * S(o + 0.15)
        ex, ey = x + L * math.sin(a), y + L * math.cos(a)
        c.line([(x, y - 2), (ex, ey)], GD, 0.8)
        if kind == "lamp":
            b = 0.5 + 0.5 * S(o + 0.3, 2)
            glow(c, ex, ey + 5, 6 + 2 * b, 6 + 2 * b, (255, 214, 110), int(120 + 80 * b), 2.4)
            T = lambda u, v: (ex + u * math.cos(a) + v * math.sin(a), ey - u * math.sin(a) + v * math.cos(a))
            c.poly([T(-3, 1.6), T(3, 1.6), T(3.8, 5), T(2.8, 9), T(-2.8, 9), T(-3.8, 5)], mix((255, 196, 92), (255, 246, 190), b), OL, 1.1)
            c.poly([T(-1.3, 7.6), T(-1.5, 5), T(0, 2.8), T(1.5, 5), T(1.3, 7.6)], (255, 255, 236), None)
            for v0, v1 in ((0.4, 2.0), (8.6, 10.2)):
                gold(c, [T(-3.4, v0), T(3.4, v0), T(3.4, v1), T(-3.4, v1)], OL, 0.9)
            c.line([T(0, 10.4), T(0, 13)], (232, 70, 104), 1.1)
        else:
            c.poly([(ex, ey - 0.6), (ex + 1.9, ey + 3.4), (ex, ey + 6.6), (ex - 1.9, ey + 3.4)], (188, 232, 255), (92, 130, 190), 0.8); c.poly([(ex, ey), (ex + 1.1, ey + 3.4), (ex, ey + 3.4)], (255, 255, 255), None)
    return c.result()


def petal(k):
    """빙글 돌며 떨어지는 꽃잎(14×14) 여덟 장: 앞면, 옆으로 누움, 뒷면이 차례로 보인다."""
    c = Canvas(14, 14, 12, 3)
    ph = k * TAU / 8
    w = math.cos(ph)
    rot = 0.6 + 0.5 * math.sin(ph)
    front = w >= 0
    q = max(0.16, abs(w))
    base = [(0, 4.6), (-3.0, 1.4), (-3.3, -2.2), (-1.3, -4.4), (0, -3.2), (1.3, -4.4), (3.3, -2.2), (3.0, 1.4)]
    f = lambda x, y: (7 + x * q * math.cos(rot) - y * math.sin(rot), 7 + x * q * math.sin(rot) + y * math.cos(rot))
    col = (255, 206, 222) if front else (246, 160, 188)
    c.poly(catmull([f(*p) for p in base], n=8), col, (190, 84, 122), 0.9)
    c.line([f(0, 3.4), f(0, -1.4)], (255, 240, 246) if front else (226, 122, 158), 0.7)
    c.line([f(-1.6, 0.6), f(-1.7, -2)], (255, 246, 250), 0.6)
    return c.result()


def _glow(col):
    n = 240
    y, x = np.mgrid[:n, :n]
    r = np.clip(np.hypot(x - n / 2 + 0.5, y - n / 2 + 0.5) / (n / 2), 0, 1)
    a = np.zeros((n, n, 4), np.uint8)
    a[..., :3] = col
    a[..., 3] = (255 * (0.6 * (1 - r) ** 2 + 0.4 * np.exp(-(r * 3.4) ** 2) * (1 - r))).astype(np.uint8)
    return Image.fromarray(a)


def rose_glow():
    return _glow((255, 176, 206))


def royal_glow():
    return _glow((206, 170, 255))


# ---------------------------------------------------------------- 초콜릿 분수 (104×134)

CH, CHL, CHD = (130, 74, 46), (206, 142, 98), (84, 42, 28)


def _strawberry(c, x, y, s, dip=False):
    c.blob([(x - s, y - s * 0.5), (x - s * 0.5, y - s * 0.95), (x + s * 0.5, y - s * 0.95), (x + s, y - s * 0.5), (x + s * 0.55, y + s * 0.6), (x, y + s * 1.1), (x - s * 0.55, y + s * 0.6)], (240, 78, 88), OL, max(0.8, s * 0.22), n=8)
    if dip:
        c.blob([(x - s * 0.9, y), (x - s * 0.3, y + s * 0.16), (x + s * 0.3, y - s * 0.06), (x + s * 0.9, y), (x + s * 0.5, y + s * 0.62), (x, y + s * 1.04), (x - s * 0.5, y + s * 0.62)], CH, None, n=8)
    for dx, dy in ((-0.4, -0.2), (0.3, -0.3), (0, 0.24)):
        c.dot(x + dx * s, y + dy * s, s * 0.11, (255, 230, 160))
    c.line([(x - s * 0.6, y - s * 0.45), (x - s * 0.5, y)], (255, 190, 186), s * 0.18)
    for a in (-140, -90, -40):
        t = math.radians(a); c.line([(x, y - s * 0.8), (x + s * 0.62 * math.cos(t), y - s * 0.86 + s * 0.42 * math.sin(t))], (96, 160, 78), s * 0.3)


def counter_4():
    """대리석 상판과 금장식 수납장. 분수는 choco_*."""
    c = Canvas(104, 134, 6, 3)
    shadow(c, 52, 129, 48, 5)
    for s in (-1, 1):  # 금빛 사자발
        x = 52 + s * 36
        gold(c, catmull([(x - 4, 118), (x - 5.6, 127), (x - 3, 131), (x + 3, 131), (x + 5.6, 127), (x + 4, 118)], n=8), OL, 1.5)
    body = catmull([(10, 86), (7.6, 98), (10, 110), (14, 124), (90, 124), (94, 110), (96.4, 98), (94, 86)], closed=False, n=8)
    grad(c, body, [(0, (222, 206, 214)), (0.1, IVORY), (0.78, IVORY), (1, (206, 184, 190))], OL, 1.8, True)
    c.line([(12.4, 91), (91.6, 91)], GD, 1.6); c.line([(12.4, 90.6), (91.6, 90.6)], GL, 0.8)
    gold(c, rrect_pts(13, 118, 91, 123.6, 1.6), OL, 1.2); c.line([(16, 119.6), (88, 119.6)], GW, 0.8)
    for x0, x1 in ((14.6, 38), (66, 89.4)):  # 양쪽 문
        gold(c, rrect_pts(x0, 94.4, x1, 115.4, 3), OL, 1.2)
        grad(c, rrect_pts(x0 + 2, 96.4, x1 - 2, 113.4, 2), [(0, (255, 214, 214)), (1, (244, 170, 180))], mix(GD, OL, 0.4), 0.9)
        m = (x0 + x1) / 2
        for sg in (-1, 1):
            c.line(curve((m, 111), (m + sg * 5, 109.6), (m + sg * 7.2, 105.4), n=8), G, 1.1); c.ellipse(m + sg * 6, 108, 1.9, 1.1, (120, 186, 140), None, angle=-sg * 50)
        _petals(c, m, 103.6, 5.0)
    medal(c, 52, 105, 9.4, (124, 62, 50))
    for sg in (-1, 1):
        scroll(c, 52 + sg * 12.4, 114.4, 3.6, sg, -1, 1.0)
        gem(c, 52 + sg * 16.6, 96 - 0.4, 1.5, (232, 70, 104))
    # 대리석 상판
    grad(c, rrect_pts(3, 78, 101, 87.4, 3), [(0, (255, 255, 255)), (0.6, (244, 240, 246)), (1, (206, 200, 214))], OL, 1.8)
    for p in (((12, 85), (20, 82), (26, 84), (34, 80)), ((70, 80), (77, 84), (86, 82), (95, 85))):
        c.line(curve(*p), (206, 198, 214), 0.7)
    c.line([(6, 80), (98, 80)], (255, 255, 255), 1.3)
    c.line([(4.6, 87), (99.4, 87)], GD, 1.4)
    # 금 접시: 왼쪽 딸기 탑, 오른쪽 마시멜로와 쿠키
    for x in (15, 89):
        gold(c, [(x - 1.4, 71), (x + 1.4, 71), (x + 4, 78.6), (x - 4, 78.6)], OL, 1.2)
        gold(c, catmull([(x - 12, 68), (x - 7, 72.4), (x + 7, 72.4), (x + 12, 68)], n=8), OL, 1.4)
    for x, y, d in ((8.6, 63.6, 0), (15, 64, 1), (21.4, 63.6, 0), (11.8, 56.4, 1), (18.2, 56.4, 0), (15, 49.6, 0)):
        _strawberry(c, x, y, 3.9, d)
    for x, y, col in ((82, 65.6, (255, 255, 255)), (88.8, 65.6, (255, 206, 216)), (95.6, 65.6, (255, 255, 255)), (85.4, 60.2, (255, 206, 216)), (92.2, 60.2, (255, 255, 255))):
        c.poly(rrect_pts(x - 3.2, y - 2.6, x + 3.2, y + 2.6, 1.6), col, OL, 1.1); c.line([(x - 1.8, y - 1.2), (x + 0.8, y - 1.2)], (255, 255, 255), 0.7)
    c.line([(88.8, 58), (91.6, 43)], OL, 1.9); c.line([(88.8, 58), (91.6, 43)], GL, 0.8)  # 꼬치
    c.poly(rrect_pts(86.4, 49.6, 93.6, 55, 1.8), CH, OL, 1.1); c.line([(88, 51.2), (91, 51.2)], CHL, 0.8)
    _strawberry(c, 91.2, 44.6, 3.6, True)
    return c.result()


def choco(k, N=12):
    """3단 분수(76×84) 열두 장: 꼭대기에서 솟은 초콜릿이 단마다 얇은 막으로 흘러내리고 물결이 번진다."""
    c = Canvas(76, 84, 7, 3)
    ph = k / N
    X = 38
    S = lambda o, n=1: math.sin(TAU * (ph * n + o))
    tiers = [(66, 30, 7.0), (43, 20, 4.6), (24, 12, 3.0)]  # 접시 높이, 반너비, 납작한 정도
    # 받침과 기둥
    gold(c, catmull([(X - 9, 71), (X - 11, 77), (X - 17, 81), (X + 17, 81), (X + 11, 77), (X + 9, 71)], n=8), OL, 1.5)
    c.line([(X - 13, 79), (X + 9, 79)], GW, 0.9)

    def bowl(y, rx, ry):
        d = ry * 1.75
        gold(c, [(X + rx * math.cos(a), y + (d if math.sin(a) > 0 else ry) * math.sin(a)) for a in np.linspace(0, TAU, 60)], OL, 1.5)
        for i in range(-3, 4):  # 접시 밑의 골
            x = X + i * rx * 0.24
            c.line([(x, y + ry * 0.9), (X + i * rx * 0.14, y + d * 0.92)], GD, 0.7)
        c.ellipse(X, y, rx - 1.4, ry - 0.9, CHD, None); c.ellipse(X, y + 0.4, rx - 2.4, ry - 1.5, CH, None)

    def ripples(y, rx, ry, r0):
        for i in range(3):
            q = (ph + i / 3) % 1
            r = r0 + (rx - 3 - r0) * q
            c.arc(X, y + 0.4, r, ry * r / rx, 15, 165, mix(CHL, CH, 0.2 + 0.8 * q), 0.9)

    def pool(y, rx, ry):
        """접시 가득 찬 초콜릿. 금테가 둘레에 남는다."""
        c.ellipse(X, y, rx - 1.7, ry - 0.8, CHD, None); c.ellipse(X, y + 0.2, rx - 2.4, ry - 1.3, (150, 88, 56), None)

    def streams(y0, rx0, ry0, y1, spread, seed, us):
        """접시 가장자리를 넘어 아래 접시로 떨어지는 줄기들. 사이로 금빛 기둥과 접시가 보인다."""
        rnd = random.Random(seed)
        for u, w in sorted(us, key=lambda q: -abs(q[0])):
            o = rnd.random()
            xa, ya = X + rx0 * u, y0 + ry0 * math.sqrt(max(0, 1 - u * u)) * 0.72
            xb, yb = X + rx0 * u * spread, y1 + 2.2 * math.sqrt(max(0, 1 - u * u))
            L, R = [], []
            for v in np.linspace(0, 1, 22):
                x = xa + (xb - xa) * v ** 0.6; y = ya + (yb - ya) * v
                r = w * (1.25 - 0.62 * min(1, v * 3.2) + 0.34 * max(0, v - 0.75) * 4) * (1 + 0.16 * math.sin(v * 13 - TAU * (ph + o)))
                L.append((x - r, y)); R.append((x + r, y))
            P = [(L[0][0] - 0.6, ya - 0.9), *L, *R[::-1], (R[0][0] + 0.6, ya - 0.9)]
            c.poly(P, CH, (66, 32, 24), 1.0)
            c.poly([(x * 0.45 + a * 0.55, y) for (x, y), (a, _) in zip(L, R)] + [(a - 0.5, y) for a, y in R[::-1]], (104, 56, 36), None)
            c.line([(x + r_ * 0.55, y) for (x, y), r_ in zip(L[1:-3], [w * 0.6] * 18)], (178, 112, 74), 0.8)
            for j in range(2):  # 줄기를 타고 내려가는 빛
                q = (ph + o + j / 2) % 1
                i = int(q * 17) + 1
                seg = [(l[0] * 0.62 + r[0] * 0.38, l[1]) for l, r in zip(L[i:i + 4], R[i:i + 4])]
                c.line(seg, (252, 214, 180), 1.1)
            q = (ph * 2 + o) % 1  # 떨어진 자리의 물결
            c.ellipse(xb, yb + 0.6, w * (1.5 + 1.1 * q), 0.9 + 0.5 * q, mix(CHL, (150, 88, 56), q), None); c.ellipse(xb, yb + 0.5, w * 1.2, 0.8, CH, None)

    bowl(*tiers[0]); pool(*tiers[0]); ripples(*tiers[0], 13)
    y1, r1, e1 = tiers[1]; y2, r2, e2 = tiers[2]
    column = lambda ya, yb, w: (gold(c, [(X - w, ya), (X + w, ya), (X + w * 1.4, yb), (X - w * 1.4, yb)], OL, 1.3, True), c.line([(X - w * 0.5, ya + 2), (X - w * 0.7, yb - 1)], GW, 0.9))
    column(46, 66, 4.6); bowl(y1, r1, e1); pool(y1, r1, e1); ripples(y1, r1, e1, 7)
    streams(y1, r1 - 0.8, e1, 65.4, 0.93, 3, [(-0.97, 1.5), (-0.68, 2.2), (-0.3, 1.8), (0.1, 2.4), (0.5, 1.9), (0.84, 2.1), (0.99, 1.2)])
    column(27, 44, 3.2); bowl(y2, r2, e2); pool(y2, r2, e2)
    streams(y2, r2 - 0.7, e2, 43.6, 0.95, 5, [(-0.92, 1.4), (-0.38, 1.9), (0.22, 1.6), (0.8, 1.8)])
    # 꼭대기에서 퐁퐁 솟는 초콜릿
    h = 8.6 + 1.5 * S(0, 2)
    w = 4.4 - 0.5 * S(0, 2)
    c.blob([(X - w - 2.2, y2 + 0.6), (X - w, y2 - h * 0.5), (X - w * 0.6, y2 - h * 0.94), (X, y2 - h * 1.06), (X + w * 0.6, y2 - h * 0.94), (X + w, y2 - h * 0.5), (X + w + 2.2, y2 + 0.6), (X, y2 + 1.8)], CH, (66, 32, 24), 1.2, n=8)
    c.line(curve((X - w * 0.62, y2 - h * 0.3), (X - w * 0.5, y2 - h * 0.72), (X - w * 0.1, y2 - h * 0.9), n=8), (248, 204, 168), 1.4)
    c.arc(X, y2 - h * 0.2, w * 0.7, 1.6, 20, 160, CHL, 0.8)
    for o, d in ((0.0, -1), (0.36, 1), (0.7, -0.5)):  # 튀어 오른 방울
        q = (ph + o) % 1
        if q < 0.6:
            v = q / 0.6
            x, y = X + d * (2 + 8 * v), y2 - h - 6.5 * math.sin(v * math.pi) + 7 * v * v
            c.ellipse(x, y, 1.5, 1.7, (66, 32, 24), None); c.ellipse(x, y, 0.9, 1.1, CH, None); c.dot(x - 0.3, y - 0.4, 0.3, (248, 204, 168))
    # 앞 접시 테두리의 금빛과 보석
    y0, r0, e0 = tiers[0]
    c.arc(X, y0 + 0.4, r0 - 0.7, e0 - 0.1, 12, 168, GW, 0.9)
    for i in range(-3, 4):
        x = X + i * 7.6
        gem(c, x, y0 + (e0 + 2.2) * math.sqrt(1 - (x - X) ** 2 / (r0 * r0)) * 0.98, 1.15, [(232, 70, 104), (96, 150, 240), (80, 200, 150)][abs(i) % 3])
    return c.result()


# ---------------------------------------------------------------- 별빛 왕실 침대 (150×168)

VE, VEL, VED = (122, 74, 176), (178, 128, 226), (74, 40, 122)  # 보라 벨벳
PANEL = [(17, 122), (17, 38), (133, 38), (133, 122)]  # 밤하늘이 비치는 안쪽


def bed_4():
    """왕관을 얹은 캐노피 침대. 안쪽 천에 밤하늘이 비친다. 커튼은 drape_*."""
    c = Canvas(150, 168, 5, 3)
    shadow(c, 75, 161, 70, 5.6)
    # 밤하늘 천
    grad(c, PANEL, [(0, (36, 34, 92)), (0.45, (76, 60, 146)), (0.8, (164, 108, 190)), (1, (246, 170, 196))], OL, 1.5)
    for x, y, rx, ry in ((44, 82, 20, 6), (70, 70, 24, 7), (98, 58, 22, 6)):
        glow(c, x, y, rx, ry, (210, 190, 255), 90, 5)
    rnd = random.Random(9)
    for _ in range(70):
        c.dot(rnd.uniform(20, 130), rnd.uniform(48, 104), rnd.uniform(0.3, 0.95), rnd.choice([(255, 255, 255), (255, 240, 190), (214, 220, 255)]))
    glow(c, 98, 70, 12, 12, (255, 236, 170), 130, 4)
    a = np.linspace(0.75, 5.5, 40)
    c.poly([(98 + 9 * math.cos(t), 70 + 9 * math.sin(t)) for t in a] + [(101.6 + 6.8 * math.cos(t), 69 + 6.8 * math.sin(t)) for t in np.linspace(5.15, 1.1, 40)], (255, 228, 138), (170, 116, 70), 1.0)
    c.arc(98, 70, 7.2, 7.2, 150, 225, (255, 250, 214), 1.2)
    # 등받이: 단추를 박은 벨벳과 금테
    back = [(17, 126), (17, 104)] + [(17 + 116 * i / 48, 104 - 9.5 * abs(math.sin(math.pi * 3 * i / 48)) - 5 * math.sin(math.pi * i / 48)) for i in range(49)] + [(133, 126)]
    gold(c, back, OL, 1.6)
    inner = [(75 + (x - 75) * 0.955, y + 2.8) for x, y in back]
    grad(c, inner, [(0, (255, 214, 224)), (1, (232, 146, 178))], mix(GD, OL, 0.4), 1.0)
    for j, y in enumerate((105, 112, 119)):
        for x in range(28 + (j % 2) * 9, 126, 18):
            for dx in (-9, 9):
                c.line([(x, y), (x + dx, y + 7)], (214, 122, 156), 0.7)
    for j, y in enumerate((105, 112)):
        for x in range(28 + (j % 2) * 9, 126, 18):
            pearl(c, x, y, 1.3)
    # 기둥: 비틀어 깎은 황금
    for x in (10, 140):
        grad(c, rrect_pts(x - 4, 34, x + 4, 156, 2), [(0, GL), (0.3, GW), (0.55, G), (1, GD)], OL, 1.7, True)
        for y in np.arange(46, 128, 6.4):
            c.line(curve((x - 3.2, y + 3), (x, y + 1.6), (x + 3.2, y - 1.6), n=6), GD, 1.1)
        for y in (42, 130):
            gold(c, rrect_pts(x - 5.4, y - 2.4, x + 5.4, y + 2.4, 1.6), OL, 1.2)
        gem(c, x, 87, 2.4, (232, 70, 104))
    # 매트리스와 베개
    grad(c, rrect_pts(13, 118, 137, 140, 6), [(0, (255, 255, 255)), (0.6, (250, 244, 250)), (1, (214, 200, 224))], OL, 1.7)
    for x, y, col, li in ((33, 111, (255, 250, 240), (255, 255, 255)), (45, 115, (255, 214, 226), (255, 238, 244))):
        p = catmull([(x - 14, y - 6), (x, y - 9), (x + 14, y - 6), (x + 15, y + 5), (x, y + 8), (x - 15, y + 5)], n=8)
        c.poly(p, col, OL, 1.5); c.line(curve((x - 10, y - 4), (x, y - 6.2), (x + 9, y - 4.4)), li, 1.8)
        for sx in (-1, 1):
            c.dot(x + sx * 14.6, y + 5, 1.6, OL); c.dot(x + sx * 14.6, y + 5, 1.0, G)
    paw(c, 46, 115.4, 4.4, (240, 150, 178))
    # 이불: 별을 수놓은 벨벳과 금술
    q = [(58, 114), (72, 109), (96, 108), (120, 110), (136, 116), (138, 134), (138, 143)] + [(138 - i * 8.2, 143 + (2.6 if i % 2 else -0.6)) for i in range(1, 10)] + [(60, 136), (57, 124)]
    P = catmull(q, n=8)
    grad(c, P, [(0, VEL), (0.35, VE), (1, VED)], OL, 1.7)
    c.line(curve((62, 116), (76, 112), (98, 111), (120, 113), (133, 118)), (222, 188, 250), 3.2)
    c.line(curve((66, 142.4), (90, 141.8), (112, 142), (136, 141)), OL, 2.8); c.line(curve((66, 142.4), (90, 141.8), (112, 142), (136, 141)), G, 1.5)
    for x, y, r in ((72, 125, 3.6), (88, 119, 2.6), (102, 128, 4.0), (118, 121, 2.8), (128, 131, 3.2), (84, 134, 2.4)):
        star(c, x, y, r, GL, (150, 96, 60), 0.7, x)
    # 침대 틀: 금테 두른 상아 판, 보석, 발자국 문장
    grad(c, rrect_pts(6, 140, 144, 156, 4), GOLD, OL, 1.8)
    c.line([(10, 142.2), (140, 142.2)], GW, 1.0)
    grad(c, rrect_pts(12, 144.6, 138, 153, 3), [(0, (255, 255, 255)), (1, (238, 222, 232))], mix(GD, OL, 0.4), 1.0)
    for s in (-1, 1):
        p = curve((75 + s * 12, 149), (75 + s * 20, 146.4), (75 + s * 28, 151), (75 + s * 36, 147), (75 + s * 44, 150), (75 + s * 54, 148.4)); c.line(p, G, 1.4)
        for i in (12, 28, 44, 60):
            x, y = p[min(i, len(p) - 1)]; c.ellipse(x, y - 1.6, 1.6, 1.0, GD, None, angle=s * 30)
        gem(c, 75 + s * 24, 148.8, 2.0, (96, 150, 240)); gem(c, 75 + s * 41, 148.8, 2.0, (80, 200, 150))
        x = 75 + s * 61
        gold(c, catmull([(x - 5, 153), (x - 6.6, 160), (x - 3, 165), (x + 3, 165), (x + 6.6, 160), (x + 5, 153)], n=8), OL, 1.6)
    medal(c, 75, 148.6, 9.0, VE)
    # 지붕: 벨벳 돔과 금 갈비, 왕관
    dome = [(12, 34)] + [(75 - 63 * math.cos(t), 34 - 22 * math.sin(t) ** 0.8) for t in np.linspace(0.04, math.pi - 0.04, 50)] + [(138, 34)]
    grad(c, dome, [(0, (196, 146, 240)), (0.4, VE), (1, VED)], OL, 1.7)
    for u in (-0.66, -0.34, 0, 0.34, 0.66):
        p = [(75 + u * 63 * math.cos(v), 34 - 21.4 * math.sin(v) ** 0.8 * math.sqrt(1 - u * u * 0.6)) for v in np.linspace(0.02, math.pi / 2, 14)]
        p = [(75 + 63 * u * (1 - 0.94 * w ** 1.6), 34 - 22 * w) for w in np.linspace(0, 1, 14)]
        c.line(p, OL, 2.4); c.line(p, G, 1.2)
    c.line(curve((22, 27), (34, 18.4), (50, 14.2)), (232, 206, 255), 2.0)
    gold(c, rrect_pts(3, 31, 147, 40, 3), OL, 1.8); c.line([(7, 33.2), (143, 33.2)], GW, 1.2)
    for i in range(15):
        x = 11 + i * 128 / 14
        gem(c, x, 36.2, 1.35, [(232, 70, 104), (96, 150, 240), (80, 200, 150)][i % 3], False) if i % 2 else pearl(c, x, 36.2, 1.4)
    for s in (-1, 1):
        x = 75 + s * 66
        gold(c, catmull([(x - 3.4, 31), (x - 4.4, 26), (x, 18), (x + 4.4, 26), (x + 3.4, 31)], n=8), OL, 1.3); pearl(c, x, 17, 1.9)
    crown(c, 75, 13.4, 9.0)
    return c.result()


def drape(k, N=24):
    """커튼·물결 천·술(150×168) 스물네 장. 위에서 아래로 바람이 지나간다."""
    c = Canvas(150, 168, 4, 3)
    ph = k / N
    S = lambda o, n=1: math.sin(TAU * (ph * n + o))
    for s in (-1, 1):
        X = lambda x: 75 + s * x  # 가운데에서 바깥으로
        o = 0.0 if s < 0 else 0.4
        # 바깥 가장자리는 기둥에 붙고, 안쪽 가장자리가 묶인 곳까지 휘어 들어갔다 아래로 퍼진다.
        def edge(q):  # q: 0 바깥 ~ 1 안쪽
            pts = []
            for i in range(29):
                v = i / 28
                y = 40 + 94 * v
                if v < 0.58:
                    t = v / 0.58
                    w = 31 * (1 - t) ** 1.0 + 31 * 0.36 * math.sin(t * math.pi) * (1 - t) + 6.4
                    sway = 1.3 * math.sin(TAU * (ph - t * 0.6 + o)) * math.sin(t * math.pi)
                else:
                    t = (v - 0.58) / 0.42
                    w = 6.4 + 10.5 * t ** 0.75
                    sway = 2.4 * t * math.sin(TAU * (ph - 0.5 - t * 0.4 + o))
                pts.append((X(61.5 - (w + sway) * q), y))
            return pts
        E = [edge(q) for q in (0, 0.2, 0.42, 0.62, 0.82, 1)]
        hem = [(x + (0 if i in (0, 5) else 0), y + (1.6 if i % 2 else -0.4) + 0.5 * S(o + i * 0.2)) for i, (x, y) in enumerate(e[-1] for e in E)]
        outline = E[0] + catmull(hem, closed=False, n=6) + E[-1][::-1]
        c.poly(outline, VE, None)
        for i, col in enumerate((VED, VE, VEL, VE, VEL)):  # 주름마다 밝고 어둡다
            c.poly(E[i] + E[i + 1][::-1], mix(col, VE, 0.25), None)
        for i in (1, 3, 4):
            c.line(E[i][1:-1], VED, 0.8)
        c.line([(x * 0.5 + a * 0.5, y) for (x, y), (a, _) in zip(E[2][1:14], E[3][1:14])], (216, 182, 248), 1.2)
        c.line([(x * 0.5 + a * 0.5, y) for (x, y), (a, _) in zip(E[4][18:28], E[5][18:28])], (216, 182, 248), 1.1)
        inner = E[-1]
        c.line(inner, OL, 3.2); c.line(inner, G, 1.8); c.line(inner[2:-2], GL, 0.6)  # 안쪽 금단
        c.line(catmull(hem, closed=False, n=6), OL, 3.0); c.line(catmull(hem, closed=False, n=6), G, 1.6)
        c.line(E[0], OL, 1.2)
        # 묶은 금끈과 술
        ty = 40 + 94 * 0.58
        gold(c, rrect_pts(min(X(63), X(53.4)), ty - 2.6, max(X(63), X(53.4)), ty + 2.6, 1.8), OL, 1.3); gem(c, X(58), ty, 1.6, (232, 70, 104))
        a = 0.24 * S(o + 0.1)
        x0, y0 = X(54), ty + 2
        T = lambda u, v: (x0 + u * math.cos(a) + v * math.sin(a), y0 - u * math.sin(a) + v * math.cos(a))
        c.line([T(0, 0), T(0, 5)], GD, 1.2)
        c.poly([T(-1.7, 6), T(1.7, 6), T(2.8, 14), T(-2.8, 14)], G, OL, 1.1)
        for u in (-1.2, 0, 1.2):
            c.line([T(u * 0.7, 7.6), T(u * 1.3, 13)], GD, 0.6)
        c.dot(*T(0, 5.2), 2.1, OL); c.dot(*T(0, 5.2), 1.3, GL)
    # 처마의 물결 천: 다섯 폭
    n, x0, x1 = 6, 12, 138
    w = (x1 - x0) / n
    for i in range(n):
        a, b = x0 + i * w, x0 + (i + 1) * w
        d = 10.6 + 0.9 * S(i * 0.17) + (1.4 if i in (0, n - 1) else 0)
        sx = 1.0 * S(i * 0.17 + 0.2)
        pts = [(a, 39.6)] + [(a + w * t + sx * math.sin(t * math.pi), 41 + d * math.sin(t * math.pi) ** 0.72) for t in np.linspace(0, 1, 20)] + [(b, 39.6)]
        grad(c, pts, [(0, VED), (0.4, VE), (1, VEL)], OL, 1.1)
        for r in (0.45, 0.72):
            c.line([(a + w * t + sx * r * math.sin(t * math.pi), 41 + d * r * math.sin(t * math.pi) ** 0.8) for t in np.linspace(0.12, 0.88, 12)], mix(VED, VE, 0.4), 0.7)
        rim = pts[1:-1]
        c.line(rim, OL, 2.6); c.line(rim, G, 1.4)
        for t in np.linspace(0.14, 0.86, 6):  # 가장자리 금술
            x, y = a + w * t + sx * math.sin(t * math.pi), 41 + d * math.sin(t * math.pi) ** 0.72
            c.line([(x, y + 0.8), (x + 0.5 * S(i * 0.17 + t), y + 3.2)], G, 0.8)
    for i in range(1, n):  # 폭 사이의 술 방울
        x = x0 + i * w + 0.7 * S(i * 0.17 + 0.3)
        c.line([(x0 + i * w, 41), (x, 47)], GD, 1.0); gem(c, x, 48.4, 1.7, (232, 70, 104) if i % 2 else (96, 150, 240))
    c.line([(12, 40.4), (138, 40.4)], OL, 1.4)
    return c.result()


# ---------------------------------------------------------------- 만들기

H1 = {"frame_4": 92, "plant_4": 106, "counter_4": 134, "bed_4": 168}
FX = {
    **{f"butter_{s}_{k}": 36 for s in "abc" for k in range(8)}, "jewel_dust": 16,
    **{f"canopy_{k}": 106 for k in range(24)}, **{f"petal_{k}": 14 for k in range(8)}, "rose_glow": 80,
    **{f"choco_{k}": 84 for k in range(12)},
    **{f"drape_{k}": 168 for k in range(24)}, "royal_glow": 80,
}
# 상점 카드: 가구 위에 움직이는 부분의 한 장면을 겹친 완성 그림(그림, 가운데 x, y, 너비)
CARD = {
    "frame_4": [("butter_a_0", 30, 46, 27), ("butter_b_7", 52, 63, 21), ("butter_c_1", 55, 40, 19)],
    "plant_4": [("canopy_0", 47, 53, 94), ("petal_1", 14, 82, 9), ("petal_4", 80, 88, 9), ("petal_0", 86, 74, 8)],
    "counter_4": [("choco_0", 52, 40, 76)],
    "bed_4": [("drape_0", 75, 84, 150)],
}


def _new(name):
    if name in H1 or name in ("jewel_dust", "rose_glow", "royal_glow"):
        return globals()[name]()
    kind, *rest = name.split("_")
    return butter(*rest) if kind == "butter" else globals()[kind](int(rest[0]))


def job(name: str) -> str:
    if name.endswith("_card"):
        base = name[:-5]
        im = _new(base); k = im.height / H1[base]
        for n, x, y, w in CARD[base]:
            f = _new(n); f = f.resize((round(w * k), round(w * k * f.height / f.width)), Image.LANCZOS)
            lay = Image.new("RGBA", im.size, (0, 0, 0, 0)); lay.paste(f, (round(x * k - f.width / 2), round(y * k - f.height / 2)))
            im.alpha_composite(lay)
        save(im, name, H1[base])
    else:
        save(_new(name), name, H1.get(name) or FX[name], quality=90)
    return name


ALL = [*H1, *(f"{n}_card" for n in H1), *FX]


def sheet() -> None:
    op = lambda n: Image.open(IMG / "burrow" / "3.0x" / f"{n}.webp").convert("RGBA")
    W = Image.new("RGBA", (2000, 3400), (188, 150, 112, 255))
    x, y, rh = 10, 10, 0
    for n in ALL:
        im = op(n)
        if n.startswith("drape"):
            im = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
        if x + im.width > 1990 or n in ("frame_4_card", "butter_a_0", "canopy_0", "choco_0", "drape_0"):
            x, y, rh = 10, y + rh + 8, 0
        W.alpha_composite(im, (x, y)); x += im.width + 8; rh = max(rh, im.height)
    W.crop((0, 0, 2000, min(3400, y + rh + 10))).convert("RGB").save(BUILD / "royal_sheet.png")


def main(*picks: str) -> None:
    todo = [n for n in ALL if not picks or any(p in n for p in picks)]
    BUILD.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(5) as ex:
        list(ex.map(job, todo))
    sheet()
    print(f"도장 가구 그림 {len(todo)}장 완료")


if __name__ == "__main__":
    main(*sys.argv[1:])
