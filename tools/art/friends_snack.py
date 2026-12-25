"""간식을 대접받는 마멋 친구 12종 → assets/images/friends/{,2.0x/,3.0x/}<id>_{e0..e5,d0..d2,h0,h1}.webp

friends_art 의 몸과 옷을 그대로 쓰고 자세·볼·입·쌀과자를 장면마다 새로 그린다.
프레임: e0 받아 들고 활짝, 1 입으로, 2 와삭(한 입 베어 문 쌀과자), 3·4 오물오물(볼이 번갈아 빵빵), 5 꿀꺽하고 행복(하트).
d0~2 친한 친구의 덩실 춤, h0·h1 단짝의 하트 선물.
우주인은 헬멧 안에 둥둥 뜬 쌀과자를 받아먹는다.

실행: python tools/art/friends_snack.py [id ...]   (먼저 cut_sheet.py)
확인 시트: build/friends_snack.png
"""
from __future__ import annotations

import math
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import friends_art as fa
import hello_frames as hf
from common import ROOT

FIRST = len(fa.FRAMES)
# base: 옷(날개·불빛 등)을 어느 기본 프레임으로 그릴지, puff: (왼볼, 오른볼) 부풀기 px, reach: 팔을 앞으로 접어 짧아 보이는 비율
SNACK = [
    dict(base=2, arm=2, wrist=0, eyes="happy", mouth="open", nod=0.4, lean=-2, puff=(0, 0), cake=0),
    dict(base=0, arm=60, wrist=14, reach=0.82, eyes="open", mouth="open", nod=-1.5, lean=3, puff=(0, 0), cake=0),
    dict(base=0, arm=64, wrist=14, reach=0.8, eyes="happy", mouth="chew", nod=-2.5, lean=5, puff=(6, 9), cake=1),
    dict(base=1, arm=18, wrist=16, eyes="happy", mouth="chew", nod=-0.6, lean=1, puff=(13, 5), cake=1),
    dict(base=0, arm=15, wrist=10, eyes="happy", mouth="munch", nod=1.2, lean=-3, puff=(4, 14), cake=1),
    dict(base=3, arm=14, wrist=-8, eyes="happy", mouth="open", nod=2.0, lean=-7, puff=(3, 4), cake=None),
    # 친한 친구의 덩실 춤: 왼쪽 → 가운데 → 오른쪽
    dict(base=3, arm=30, wrist=14, eyes="happy", mouth="open", nod=3.4, lean=-26, puff=(0, 0), cake=None),
    dict(base=0, arm=12, wrist=-4, eyes="happy", mouth="smile", nod=0, lean=0, puff=(3, 3), cake=None),
    dict(base=2, arm=-8, wrist=-22, eyes="happy", mouth="open", nod=-3.4, lean=24, puff=(0, 0), cake=None),
    # 단짝의 하트 선물
    dict(base=0, arm=-2, wrist=0, eyes="happy", mouth="smile", nod=0.6, lean=2, puff=(3, 4), cake=None, heart=54),
    dict(base=3, arm=16, wrist=-4, eyes="happy", mouth="open", nod=2.0, lean=-6, puff=(0, 0), cake=None, heart=62),
]
NAMES = ["e0", "e1", "e2", "e3", "e4", "e5", "d0", "d1", "d2", "h0", "h1"]
fa.FRAMES.extend({k: v for k, v in p.items() if k not in ("base", "puff", "cake", "reach", "heart")} for p in SNACK)

CAKE = (970, 274, 57)  # 손에 든 쌀과자: 가운데와 반지름


def cake_shape(x, y, r, bite, deg=0.0):
    """쌀과자 둘레. bite 면 왼쪽 위(입 쪽)를 베어 문 자국."""
    pts = fa.bumps(x, y, r, r * 0.94, 11, 0.05, 12, seed=7)
    if not bite:
        return fa.rot(pts, x, y, deg)
    bx, by, br = x - r * 0.62, y - r * 0.62, r * 0.66
    out = []
    ang = lambda p: math.atan2(p[1] - by, p[0] - bx)
    inside = [math.hypot(px - bx, py - by) < br for px, py in pts]
    n = len(pts)
    i0 = next(i for i in range(n) if not inside[i] and inside[i - 1])
    ring = [pts[(i0 + j) % n] for j in range(n) if not inside[(i0 + j) % n]]
    a0, a1 = ang(ring[-1]), ang(ring[0])
    while a1 > a0:
        a1 -= fa.TAU
    if a0 - a1 > math.pi * 1.3:
        a1 += fa.TAU
    for t in np.linspace(0, 1, 28)[1:-1]:  # 이빨 자국 셋
        a = a0 + (a1 - a0) * t
        rr = br * (1 - 0.13 * abs(math.sin(math.pi * 3 * t)))
        out.append((bx + rr * math.cos(a), by + rr * math.sin(a)))
    return fa.rot(ring + out, x, y, deg)


def cake(lay, x, y, r, bite, deg=0.0):
    lay.shape(cake_shape(x, y, r, bite, deg), (255, 240, 204), lw=8, dep=18, hdep=7, sh=0.82, hi=0.6)
    rnd = np.random.default_rng(5)
    for _ in range(26):
        a, d = rnd.uniform(0, fa.TAU), r * 0.74 * math.sqrt(rnd.uniform(0, 1))
        px, py = d * math.cos(a), d * math.sin(a)
        if bite and math.hypot(px + r * 0.62, py + r * 0.62) < r * 0.8:
            continue
        (qx, qy), = fa.rot([(x + px, y + py)], x, y, deg)
        lay.dot(qx, qy + 1.5, 5, (226, 188, 128), 3.4, math.degrees(a), 0.8)
        lay.dot(qx, qy, 4.6, (255, 250, 232), 3, math.degrees(a))


def puffed(img, left, right):
    """볼을 부풀린다. 오른볼은 얼굴 바깥선까지 함께 밀려 나온다."""
    if not (left or right):
        return img
    x, y = fa.XX.copy(), fa.YY.copy()
    for cx, cy, sx, sy, d, way in ((806, 262, 58, 46, right, 1), (560, 268, 74, 52, left, -1)):
        g = np.exp(-(((fa.XX - cx) / sx) ** 2 + ((fa.YY - cy) / sy) ** 2))
        x -= way * d * 1.5 * g
        y -= d * 0.5 * g * np.sign(fa.YY - cy) * np.minimum(1, abs(fa.YY - cy) / 20)
    return fa.warp(img, x, y)


def mouth_layers(rig):
    out = {}
    for kind in ("chew", "munch"):
        ink = hf.Ink()
        if kind == "chew":  # 꾹 다문 입 ω
            ink.line([(664, 262), (674, 276), (690, 278), (704, 268), (710, 250)], 5.5)
            ink.line([(710, 250), (717, 267), (729, 272), (739, 262)], 5.5)
        else:  # 옆으로 우물
            ink.fill(fa.E(700, 276, 19, 13), (150, 74, 62))
            ink.line(fa.E(700, 276, 19, 13, n=16) + [(719, 276)], 5)
            ink.fill([(696, 262), (716, 261), (715, 273), (706, 276), (697, 273)], (255, 252, 244))
        out[kind] = fa.Body.big(hf.over(ink.layer(), rig.philtrum))
    return out


_L = None


def _init():
    global _L
    b = fa.Body()
    L = b.layers()
    eyes = {k: L["eye"](k) for k in ("open", "blink", "happy")}
    mouths = {k: L["mouth"](k) for k in ("smile", "open")} | mouth_layers(b.rig)
    L["eye"], L["mouth"] = eyes.__getitem__, mouths.__getitem__
    _L = L


def crumbs(lay, spots):
    for x, y, r in spots:
        lay.shape(fa.E(x, y, r, r * 0.8, 20, 20), (255, 236, 194), lw=4, dep=4, hdep=1, sh=0.85)


def draw(name, k):
    p = SNACK[k]
    s = fa.Suit(2 if name == "sleepy" else p["base"])  # 잠꾸러기도 간식 앞에서는 깨어 있다
    fa.FRIENDS[name](s)
    s.k = FIRST + k
    if name == "straw" and k:
        s.top = fa.Lay()  # 먹는 동안에는 풀잎을 뺀다
    space = name == "astronaut"
    if space and k < 6:
        fa.FRAMES[s.k] = dict(fa.FRAMES[s.k], arm=(2, 10, 16, 10, 16, 14)[k], wrist=0)
    if p["cake"] is not None:
        c = fa.Lay()
        if space and k:
            x, y, r = ((778, 292, 40), (756, 300, 40), (786, 318, 38), (790, 296, 38))[k - 1]
            cake(s.neck, x, y, r, p["cake"], (0, -30, -45, -15)[k - 1])
        else:
            x, y, r = CAKE
            cake(c, x, y, r, p["cake"], p["arm"] + p["wrist"] - 35)
            # 손가락이 과자 앞에 온다
            finger = _L["arm"][..., 3:] / 255
            s.sleeve.a = fa.over(s.sleeve.a, c.a * (1 - finger))
    if h := p.get("heart"):
        x, y = 954, 262
        g = fa.Lay()
        g.shape(fa.heart_pts(x, y, h, 10), (246, 104, 118), lw=9, dep=20, hdep=8, sh=0.76, hi=0.6)
        g.dot(x - h * 0.42, y - h * 0.36, h * 0.2, fa.WHITE, h * 0.13, -30, 0.9)
        s.sleeve.a = fa.over(s.sleeve.a, g.a * (1 - _L["arm"][..., 3:] / 255))
        if k == 10:
            fa.twinkle(s.top, 868, 60, 24)
            fa.twinkle(s.top, 1000, 96, 18)
    if k in (2, 3, 4):
        spots = {2: ((640, 330, 7), (668, 372, 9), (744, 348, 7), (618, 372, 5)), 3: ((654, 398, 7), (712, 410, 6)), 4: ((676, 408, 6),)}[k]
        crumbs(s.top, spots)
    if k == 5:
        for x, y, r, d in ((900, 60, 34, 14), (972, 132, 22, -10), (862, -20, 20, 4)):
            s.top.shape(fa.heart_pts(x, y, r, d), (246, 112, 122), lw=8, dep=12, hdep=5, sh=0.78)
            s.top.dot(x - r * 0.4, y - r * 0.35, r * 0.2, fa.WHITE, r * 0.14, -30, 0.9)
    L = dict(_L)
    k2 = p.get("reach", 1)
    if k2 != 1 and not space:
        (px, py) = hf.ARM_PIVOT
        short = lambda a: fa.warp(a, px + (fa.XX - px) / k2, py + (fa.YY - py) / k2)
        L["arm"], s.sleeve.a = short(_L["arm"]), short(s.sleeve.a)
    L["face"] = puffed(_L["face"], *p["puff"])
    return fa.dress(None, s, L)


def _bake(item):
    name, k = item
    im = draw(name, k)
    for sub, m in (("", 1), ("2.0x", 2), ("3.0x", 3)):
        p = Image.fromarray(np.clip(im + 0.5, 0, 255).astype(np.uint8), "RGBA")
        a = np.stack([np.array(ch.resize((fa.OUT_W * m, fa.OUT_H * m), Image.LANCZOS), np.float32) for ch in p.split()], -1)
        a[..., :3] = np.minimum(a[..., :3], a[..., 3:])
        hf.unpremul(a).save(fa.OUT / sub / f"{name}_{NAMES[k]}.webp", quality=92, alpha_quality=96, method=6)
    return name, k


def sheet(names):
    names = [n for n in names if all((fa.OUT / "2.0x" / f"{n}_{f}.webp").exists() for f in NAMES)]
    w, h = fa.OUT_W * 2, fa.OUT_H * 2
    im = Image.new("RGBA", (len(SNACK) * w, h * max(1, len(names))), (255, 248, 234, 255))
    for i, n in enumerate(names):
        for k in range(len(SNACK)):
            t = Image.open(fa.OUT / "2.0x" / f"{n}_{NAMES[k]}.webp").convert("RGBA")
            im.alpha_composite(t, (k * w, i * h))
    im.convert("RGB").save(ROOT / "build" / "friends_snack.png")


def main(*args):
    names = [a for a in args if a in fa.FRIENDS] or list(fa.FRIENDS)
    ks = [int(a) for a in args if a.isdigit()] or range(len(SNACK))
    with Pool(min(4, len(names) * len(ks)), _init) as pool:
        for n, k in pool.imap_unordered(_bake, [(n, k) for n in names for k in ks]):
            print(n, k, flush=True)
    sheet(names)


if __name__ == "__main__":
    main(*sys.argv[1:])
