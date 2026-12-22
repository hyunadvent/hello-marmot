"""징검다리 지도 그림: 구역마다 다른 땅·소품·징검다리 돌.

구역: meadow(풀밭) · sprout(새싹) · field(들판) · woods(숲 입구) · forest(큰 숲) · honey(꿀벌 언덕) · starry(별빛 언덕)
 - ground_*: 땅 한 장(너비 440, 화면에서는 가운데를 잘라 쓴다). 위 가장자리는 풀잎 모양이라 윗구역 위에 겹친다.
 - stone_*_{open,cleared,locked}: 구역마다 재료가 다른 디딤돌. pebble_*: 돌 사이 작은 디딤돌.
 - prop_*: 구역 소품. sky: 별빛 언덕 너머 밤하늘(지도 맨 위).

실행: python tools/art/map_art.py [이름 일부 ...]   (이름을 주면 그것만 다시 만든다)
결과: assets/images/map/{,2.0x/,3.0x/}*.webp, 확인 시트 tools/art/build/map_sheet.png
"""
from __future__ import annotations

import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

from common import BUILD, IMG
from game_v2 import noise, rrect_pts
from vec import Canvas, catmull, clover, ellipse_pts, grass_tuft

OL = (98, 64, 42)
ZONES = ("meadow", "sprout", "field", "woods", "forest", "honey", "starry")  # 씨앗이 순서에 묶여 있으니 새 구역은 뒤에 붙인다
GROUND_H = {"meadow": 500, "sprout": 380, "field": 380, "woods": 1050, "forest": 220, "honey": 1190, "starry": 1240}
DEEP = {"woods": "forest", "honey": "dusk"}  # 위로 갈수록 이 색으로 물든다
EDGE = 34  # 땅 그림 위쪽에서 풀잎 가장자리까지(화면에서 윗구역과 겹치는 높이)

# 구역 색: 어두운 땅, 밝은 땅, 잔디 획, 짙은 획
TONE = {
    "meadow": ((182, 201, 120), (216, 227, 158), (158, 184, 102), (138, 168, 88)),
    "sprout": ((190, 217, 128), (228, 239, 172), (156, 196, 98), (128, 176, 82)),
    "field": ((228, 196, 108), (248, 226, 152), (208, 168, 78), (186, 142, 60)),
    "woods": ((128, 164, 92), (166, 196, 118), (104, 142, 76), (88, 124, 66)),
    "forest": ((66, 108, 86), (102, 146, 106), (54, 92, 76), (46, 80, 68)),
    "honey": ((226, 190, 98), (246, 222, 142), (196, 164, 76), (168, 138, 60)),
    "starry": ((74, 88, 134), (108, 124, 168), (60, 74, 120), (52, 64, 108)),
    "dusk": ((196, 140, 132), (226, 174, 152), (166, 112, 118), (146, 96, 110)),  # 꿀벌 언덕 위쪽의 노을
}


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def save(img: Image.Image, name: str, h1: int, scales=(1, 2, 3), quality=90) -> None:
    for s in scales:
        d = IMG / "map" / ("" if s == 1 else f"{s}.0x")
        d.mkdir(parents=True, exist_ok=True)
        h = h1 * s
        r = img.resize((round(img.width * h / img.height), h), Image.LANCZOS)
        r.save(d / f"{name}.webp", "WEBP", quality=quality, method=6)


# ---------------------------------------------------------------- 땅


def flower(c: Canvas, x, y, r, col, eye=(246, 200, 84), n=5):
    for j in range(n):
        a = j * 2 * math.pi / n + 0.3
        c.ellipse(x + r * 0.68 * math.cos(a), y + r * 0.6 * math.sin(a), r * 0.52, r * 0.46, col, None)
    c.dot(x, y, r * 0.36, eye)


def leaf(c: Canvas, x, y, s, ang, col, vein=None):
    t = math.radians(ang)
    dx, dy = math.cos(t), math.sin(t)
    nx, ny = -dy, dx
    c.blob([(x - dx * s, y - dy * s), (x + nx * s * 0.45, y + ny * s * 0.45), (x + dx * s, y + dy * s), (x - nx * s * 0.45, y - ny * s * 0.45)], col, None, n=6)
    if vein:
        c.line([(x - dx * s * 1.2, y - dy * s * 1.2), (x + dx * s * 0.6, y + dy * s * 0.6)], vein, 0.5)


def hexa(x, y, r, squash=1.0, close=False):
    """꼭짓점이 위로 선 육각형(위아래로 눌러 땅에 누운 느낌)."""
    n = 7 if close else 6
    return [(x + r * math.sin(i * math.pi / 3), y - r * squash * math.cos(i * math.pi / 3)) for i in range(n)]


def sparkle(c: Canvas, x, y, r, col):
    """네 갈래 반짝이."""
    q = r * 0.24
    c.poly([(x, y - r), (x + q, y - q), (x + r * 0.8, y), (x + q, y + q), (x, y + r), (x - q, y + q), (x - r * 0.8, y), (x - q, y - q)], col, None)


def ground(zone: str) -> Image.Image:
    W, H = 440, GROUND_H[zone]
    lo, hi, st, st2 = TONE[zone]
    seed = 40 + ZONES.index(zone) * 9
    rnd = random.Random(seed)
    c = Canvas(W, H, 2, 2)
    n = noise(W * 2, H * 2, 200, seed) * 0.7 + noise(W * 2, H * 2, 56, seed + 1) * 0.3
    n = (n - n.min()) / (n.max() - n.min())
    arr = np.zeros((H * 2, W * 2, 4), np.uint8)
    arr[..., 3] = 255
    depth = np.zeros((H * 2, 1))
    deep = TONE[DEEP.get(zone, "forest")]
    if zone in DEEP:  # 위로 갈수록 다음 구역에 어울리는 색으로
        depth = np.clip(np.linspace(1.0, -0.35, H * 2), 0, 1)[:, None] * 0.62
    for i in range(3):
        v = lo[i] + (hi[i] - lo[i]) * n
        if zone in DEEP:
            v = v + (deep[0][i] + (deep[1][i] - deep[0][i]) * n - v) * depth
        arr[..., i] = v
    c.img.paste(Image.fromarray(arr).resize(c.img.size, Image.BICUBIC))

    def at(y):  # 깊이에 따라 획 색도 어둡게
        return float(np.clip(1.0 - 1.35 * y / H, 0, 1)) * 0.62 if zone in DEEP else 0.0

    # 빛 얼룩 / 나무 그늘
    soft = Image.new("RGBA", c.img.size, (*hi, 0))
    sd = ImageDraw.Draw(soft)
    for _ in range(int(H / 11)):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H)
        rx = rnd.uniform(16, 40)
        light = rnd.random() < (0.3 if zone in ("woods", "forest") else 0.55)
        if zone == "starry":
            col = (*mix(hi, (196, 206, 255), 0.4), 70) if light else (*mix(lo, (34, 38, 88), 0.3), 80)
        else:
            col = (*mix(hi, (255, 250, 200), 0.35), 95 if zone != "forest" else 55) if light else (*mix(lo, (110, 84, 40) if zone == "honey" else (40, 70, 40), 0.22), 80)
        sd.ellipse([*c.P(x - rx, y - rx * 0.42), *c.P(x + rx, y + rx * 0.42)], fill=col)
    c.img.alpha_composite(soft.filter(ImageFilter.GaussianBlur(5 * c.k)))

    if zone == "sprout":  # 갈아 놓은 텃밭 이랑
        for (x0, y0, w0, rows) in ((-20, 70, 150, 3), (306, 190, 160, 3), (-30, 268, 150, 3)):
            for r in range(rows):
                y = y0 + r * 21
                pts = [(x0 + w0 * t, y + 2.2 * math.sin(t * 9 + r)) for t in np.linspace(0, 1, 12)]
                c.line([(x, yy + 3) for x, yy in pts], (152, 116, 76), 13, smooth=True)
                c.line(pts, (186, 146, 100), 12, smooth=True)
                c.line([(x, yy - 3) for x, yy in pts], (206, 168, 120), 3, smooth=True)
                for t in np.linspace(0.08, 0.92, 7):
                    x = x0 + w0 * t + rnd.uniform(-2, 2)
                    s = rnd.uniform(3.6, 5.0)
                    c.line([(x, y), (x, y - s)], (92, 150, 62), 1.1)
                    leaf(c, x - s * 0.6, y - s * 1.2, s * 0.72, 25, (126, 188, 86))
                    leaf(c, x + s * 0.6, y - s * 1.3, s * 0.72, -25, (150, 206, 102))
    if zone == "field":  # 바람결 무늬
        for _ in range(26):
            x, y = rnd.uniform(-20, W), rnd.uniform(0, H)
            L = rnd.uniform(40, 90)
            c.line([(x + L * t, y - 5 * math.sin(t * math.pi) + t * 4) for t in np.linspace(0, 1, 9)], mix(hi, (255, 248, 206), 0.5), 1.3, smooth=True)

    # 잔디·짚 획
    dens = {"meadow": 1.0, "sprout": 0.8, "field": 1.9, "woods": 0.85, "forest": 0.8, "honey": 0.95, "starry": 0.8}[zone]
    for _ in range(int(H * dens)):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H)
        s = rnd.uniform(2.8, 5.0) * (1.25 if zone == "field" else 1)
        col = mix(st if rnd.random() < 0.7 else st2, deep[2], at(y))
        c.line([(x - s * 0.5, y - s), (x, y)], col, 0.65)
        c.line([(x + s * 0.5, y - s * 1.1), (x, y)], col, 0.65)
        if zone == "field":
            c.line([(x + 0.3, y - s * 1.4), (x, y)], col, 0.65)
    # 구역 무늬
    for _ in range(int(H * {"meadow": 0.13, "sprout": 0.10, "field": 0.10, "woods": 0.20, "forest": 0.16, "honey": 0.11, "starry": 0.13}[zone])):
        x, y = rnd.uniform(0, W), rnd.uniform(EDGE + 8, H)
        k = rnd.random()
        if zone == "meadow":
            if k < 0.55:
                flower(c, x, y, rnd.uniform(2.6, 3.8), (255, 253, 242))
            else:
                for j in range(3):
                    a = j * 2.09 + x
                    c.ellipse(x + 1.9 * math.cos(a), y + 1.9 * math.sin(a), 1.8, 1.8, st2, None)
        elif zone == "sprout":
            s = rnd.uniform(3, 4.6)
            c.line([(x, y), (x, y - s)], (104, 160, 70), 0.9)
            leaf(c, x - s * 0.6, y - s * 1.2, s * 0.7, 25, (138, 194, 92))
            leaf(c, x + s * 0.6, y - s * 1.3, s * 0.7, -25, (156, 208, 106))
        elif zone == "field":
            flower(c, x, y, rnd.uniform(2.8, 4), rnd.choice([(236, 122, 88), (255, 250, 236), (250, 168, 84)]), (120, 78, 48))
        elif zone == "woods":
            leaf(c, x, y, rnd.uniform(2.8, 4.4), rnd.uniform(0, 360), mix(rnd.choice([(214, 150, 78), (196, 124, 66), (222, 184, 96)]), (60, 90, 70), at(y) * 0.6), (150, 100, 60))
        elif zone == "honey":
            if k < 0.62:
                flower(c, x, y, rnd.uniform(2.6, 3.8), rnd.choice([(255, 246, 214), (255, 214, 92), (250, 176, 96)]), (150, 92, 44))
            else:  # 땅에 비치는 벌집 무늬
                s = rnd.uniform(4.6, 6.2)
                for j in range(rnd.choice((2, 3, 3))):
                    a = math.radians(30 + 60 * j)
                    ox, oy = (0, 0) if j == 0 else (s * 1.73 * math.cos(a), s * 1.73 * 0.62 * math.sin(a))
                    c.line(hexa(x + ox, y + oy, s, 0.62, close=True), mix(st, deep[2], at(y)), 0.9)
        elif zone == "starry":
            if k < 0.45:
                sparkle(c, x, y, rnd.uniform(2.0, 3.6), (236, 238, 255))
            elif k < 0.75:
                flower(c, x, y, rnd.uniform(2.4, 3.4), rnd.choice([(190, 186, 240), (168, 206, 240), (228, 196, 236)]), (255, 240, 170))
            else:
                c.dot(x, y, rnd.uniform(0.6, 1.1), (255, 246, 190))
        else:
            if k < 0.5:
                leaf(c, x, y, rnd.uniform(2.6, 4), rnd.uniform(0, 360), rnd.choice([(84, 128, 92), (122, 160, 104), (70, 112, 90)]))
            else:
                c.dot(x, y, rnd.uniform(0.7, 1.3), (190, 222, 150))
    if zone == "forest":  # 비스듬한 햇살
        ray = Image.new("RGBA", c.img.size, (232, 244, 178, 0))
        rd = ImageDraw.Draw(ray)
        for x, w0 in ((60, 34), (170, 52), (300, 30), (370, 46)):
            rd.polygon([c.P(x + 60, -5), c.P(x + 60 + w0, -5), c.P(x + w0 * 1.5 - 40, H), c.P(x - 40, H)], fill=(232, 244, 178, 44))
        c.img.alpha_composite(ray.filter(ImageFilter.GaussianBlur(5 * c.k)))

    # 위 가장자리: 둥근 언덕 + 풀잎. 그 위로는 옅은 그림자만 남긴다.
    ph = seed
    ey = lambda x: EDGE - 4 + 5 * math.sin(x / 46 + ph) + 3 * math.sin(x / 19 + ph * 2)
    m = Canvas(W, H, 2, 2)
    m.poly([(0, H), *[(x, ey(x)) for x in range(0, W + 1, 2)], (W, H)], (255, 255, 255), None)
    x = -2.0
    tips = []
    while x < W + 4:
        h0 = rnd.uniform(6, 13) * (1.35 if zone == "field" else 1)
        ln = rnd.uniform(-4, 4)
        w0 = rnd.uniform(1.8, 2.8)
        y = ey(x)
        blade = [(x - w0, y + 5), (x - w0 * 0.6 + ln * 0.4, y - h0 * 0.5), (x + ln, y - h0), (x + w0 * 0.6 + ln * 0.4, y - h0 * 0.5), (x + w0, y + 5)]
        m.poly(blade, (255, 255, 255), None)
        tips.append((x, y, h0, ln, blade))
        x += rnd.uniform(2.4, 4.6)
    for (x, y, h0, ln, blade) in tips:
        base = mix(mix(lo, hi, rnd.uniform(0.35, 1.0)), deep[1], at(0) * 0.9)
        c.poly(blade, base, None)
        c.line([(x + 0.3, y + 4), (x + ln * 0.9, y - h0 * 0.85)], mix(st, deep[2], at(0)), 0.6)
    alpha = np.asarray(m.img.getchannel("A")).astype(float) / 255
    sh = ndimage.gaussian_filter(np.roll(alpha, -int(4 * c.k), 0), 4 * c.k) * 0.32
    sh[int((EDGE + 30) * c.k):] = 0
    px = np.asarray(c.img).astype(float)
    a = alpha + sh * (1 - alpha)
    rgb = (px[..., :3] * alpha[..., None] + np.array([62, 72, 40]) * (sh * (1 - alpha))[..., None]) / np.maximum(a, 1e-4)[..., None]
    c.img = Image.fromarray(np.dstack([rgb, a * 255]).clip(0, 255).astype(np.uint8))
    return c.result()


# ---------------------------------------------------------------- 디딤돌

SW, SH = 100, 78


def top_shape(seed: int, cx=50, cy=33, rx=41, ry=23.5, rough=1.0):
    r = random.Random(seed)
    hs = [(k, r.uniform(0.012, 0.032) * rough, r.uniform(0, 6.28)) for k in (2, 3, 4, 5)]
    out = []
    for i in range(120):
        a = 2 * math.pi * i / 120
        q = 1 + sum(m * math.sin(k * a + p) for k, m, p in hs)
        # 납작한 돌답게 모서리를 조금 네모지게
        ca, sa = math.cos(a), math.sin(a)
        sq = 0.86
        out.append((cx + rx * q * math.copysign(abs(ca) ** sq, ca), cy + ry * q * math.copysign(abs(sa) ** sq, sa)))
    return out


def hex_top(cx=50, cy=33, rx=43, ry=25.5):
    """모서리가 둥근 납작 육각형 윗면(벌집 돌)."""
    out = []
    for i in range(120):
        a = 2 * math.pi * i / 120
        q = math.cos(math.pi / 6) / math.cos(a % (math.pi / 3) - math.pi / 6)
        q = 0.28 + 0.72 * q if q < 0.985 else 0.28 + 0.72 * 0.985
        out.append((cx + rx * q * math.cos(a), cy + ry * q * math.sin(a)))
    return out


def pmask(c: Canvas, pts) -> np.ndarray:
    im = Image.new("L", c.img.size, 0)
    ImageDraw.Draw(im).polygon([c.P(x, y) for x, y in pts], fill=255)
    return np.asarray(im).astype(float) / 255


def put(c: Canvas, rgb: np.ndarray, a: np.ndarray) -> None:
    lay = np.dstack([np.broadcast_to(rgb, (*a.shape, 3)), a * 255]).clip(0, 255).astype(np.uint8)
    c.img.alpha_composite(Image.fromarray(lay))
    c.d = ImageDraw.Draw(c.img)


STONE = {  # 윗면 밝음·어두움, 옆면 밝음·어두움
    "meadow": ((246, 238, 220), (216, 204, 182), (186, 170, 146), (142, 124, 102)),
    "sprout": ((240, 244, 222), (204, 214, 180), (172, 180, 142), (126, 134, 98)),
    "field": ((255, 232, 184), (236, 196, 134), (212, 162, 100), (164, 114, 66)),
    "woods": ((250, 222, 172), (224, 180, 122), (160, 112, 74), (108, 72, 46)),
    "forest": ((214, 226, 206), (164, 184, 164), (126, 146, 132), (80, 100, 92)),
    "honey": ((255, 238, 178), (246, 206, 112), (222, 158, 62), (168, 106, 40)),
    "starry": ((240, 240, 255), (196, 198, 234), (150, 150, 204), (96, 98, 158)),
}


def stone(zone: str, state: str) -> Image.Image:
    c = Canvas(SW, SH, 6, 2)
    k = c.k
    hh, ww = c.img.height, c.img.width
    yy, xx = np.mgrid[0:hh, 0:ww] / k
    t1, t2, s1, s2 = (np.array(v, float) for v in STONE[zone])
    zi = ZONES.index(zone)
    stump = zone == "woods"
    pts = hex_top() if zone == "honey" else top_shape(70 + zi * 5, rough=0.8 if stump else 1.25)
    th = 17 if stump else 14
    # 땅에 닿은 그림자
    sh = (((xx - 51) / 47) ** 2 + ((yy - 57) / 15) ** 2 < 1).astype(float)
    put(c, np.array([48, 58, 34.0]), ndimage.gaussian_filter(sh, 2.6 * k) * 0.42)
    top = pmask(c, pts)
    body = top.copy()
    for d in np.linspace(0, th, 24):
        f = d / th
        if stump:  # 뿌리 쪽으로 벌어진다
            q = 1 + 0.10 * f * f
            p2 = [(50 + (x - 50) * (q + 0.035 * f * f * math.sin(math.atan2(y - 33, x - 50) * 9)), y + d) for x, y in pts]
        else:
            q = 1 + 0.025 * math.sin(f * math.pi) - 0.04 * f * f
            p2 = [(50 + (x - 50) * q, y + d) for x, y in pts]
        body = np.maximum(body, pmask(c, p2))
    line = 1.7 * k
    out = np.clip(line + 0.5 - ndimage.distance_transform_edt(body < 0.5), 0, 1)
    put(c, np.array(OL, float), np.maximum(out, body))
    # 옆면: 위가 밝고 아래·오른쪽이 어둡다
    f = np.clip((yy - 40) / 30 + (xx - 50) / 190, 0, 1)[..., None]
    side = s1 + (s2 - s1) * f
    nz = noise(ww, hh, 9 * k, 5 + zi)[..., None]
    side = side + (nz - 0.5) * 26
    if stump:  # 나무껍질 결
        ang = xx + 1.2 * np.sin(yy * 0.35 + xx * 0.4)
        side = side - (np.sin(ang * 1.75) > 0.62)[..., None] * 26 + (np.sin(ang * 1.75 + 0.9) > 0.86)[..., None] * 16
    elif zone == "field":  # 사암 지층 줄
        lay = np.sin((yy + 0.010 * (xx - 50) ** 2) * 1.25)
        side = side - (lay > 0.72)[..., None] * 20
    put(c, side, body)
    # 윗면
    dist = ndimage.distance_transform_edt(top > 0.5) / k
    g = np.clip(((xx - 50) / 46 * 0.45 + (yy - 33) / 26 * 0.75) * 0.5 + 0.5, 0, 1)[..., None]
    face = t1 + (t2 - t1) * g + (noise(ww, hh, 14 * k, 30 + zi)[..., None] - 0.5) * 16
    rim = np.clip(1 - dist / 3.4, 0, 1)[..., None]
    upper = np.clip((36 - yy) / 14, 0, 1)[..., None]
    if stump:
        q = np.sqrt(((xx - 48) / 41) ** 2 + ((yy - 33.5) / 23.5) ** 2) + 0.018 * np.sin(np.arctan2(yy - 33, xx - 48) * 5)
        ring = np.clip((np.sin(q * 34) - 0.45) / 0.4, 0, 1) * (q < 0.9) * np.clip(q * 2.2 - 0.25, 0.12, 1)
        face = face - ring[..., None] * np.array([24, 34, 40])
        bark = (dist < 3.0)[..., None]
        face = np.where(bark, s1 + (1 - g) * 26, face)
        face = np.where(((dist >= 3.0) & (dist < 4.0))[..., None], np.array([196, 146, 94.0]), face)
    else:
        face = face + (255 - face) * rim * upper * 0.75 - rim * (1 - upper) * 14
    put(c, face, top)
    # 윗면 아래쪽 모서리 선
    low = np.clip(1.15 - np.abs(ndimage.distance_transform_edt(top < 0.5) / k - 0.3) / 0.7, 0, 1) * (yy > 33) * body * (top < 0.5)
    put(c, s2 * 0.82, low * 0.75)
    r = random.Random(zi * 3 + 1)
    if zone == "honey":  # 숫자 자리를 비우고 둘레에 벌집 칸
        s = 6.4
        for row in range(-3, 4):
            for col in range(-5, 6):
                x, y = 50 + (col + (row % 2) / 2) * s * 1.732, 33 + row * s * 1.5 * 0.6
                q = math.hypot((x - 50) / 43, (y - 33) / 25.5)
                if 0.5 < q < 0.79:
                    c.poly(hexa(x, y, s * 0.82, 0.6), (240, 180, 70) if r.random() < 0.6 else (250, 206, 108), (214, 150, 56), 0.7)
                    c.line([(x - 2.6, y - 1.0), (x - 0.4, y - 2.2)], (255, 240, 184), 0.7)
        c.line(catmull([(24, 18.5), (34, 13.5), (47, 12)], closed=False), (255, 255, 240), 2.0)
        c.dot(53, 12.1, 1.0, (255, 255, 240))
    elif not stump:
        dark = tuple(int(v) for v in t2 * 0.86)
        for _ in range(11):  # 알갱이
            a, q = r.uniform(0, 6.28), r.uniform(0.62, 0.86)
            c.ellipse(50 + 40 * q * math.cos(a), 33 + 22 * q * math.sin(a), r.uniform(0.7, 1.5), r.uniform(0.5, 0.9), dark, None)
        # 잔금과 밝은 반대쪽
        for p in ([(15, 28), (20, 31), (21, 35), (25, 37)], [(81, 41), (77, 43), (75, 47)]):
            c.line([(x + 0.5, y + 0.8) for x, y in p], tuple(int(v) for v in t1), 0.8)
            c.line(p, dark, 0.9)
        # 반짝 윤기
        c.line(catmull([(25, 19.5), (34, 15.5), (46, 14)], closed=False), (255, 255, 250), 2.0)
        c.dot(52, 14.1, 1.0, (255, 255, 250))
    if zone == "starry":  # 윗면에 박힌 별가루
        for x, y, q in ((20, 34, 3.2), (78, 28, 3.6), (70, 47, 2.6), (32, 47, 2.2)):
            sparkle(c, x, y, q, (255, 246, 196))
    if zone == "honey":  # 모서리를 타고 흐르는 꿀
        for x0, x1, drops in ((16, 44, ((21, 9), (29, 15), (37, 7))), (66, 86, ((71, 11), (79, 6)))):
            up = lambda x: 33 + 25 * min(0.866, (1 - abs(x - 50) / 43) * 1.732) * 0.93
            pp = []
            for x in np.linspace(x0, x1, 30):
                d = max([h * math.exp(-(((x - dx) / 2.7) ** 4)) for dx, h in drops])
                pp.append((x, up(x) + 1.5 + d))
            inner = [(x, up(x) - 3.2 + 0.8 * math.sin(x)) for x in np.linspace(x1, x0, 12)]
            c.poly(pp + inner, (250, 178, 52), (182, 108, 34), 0.9)
            for dx, h in drops:
                c.line([(dx - 0.9, up(dx) + 0.5), (dx - 0.9, up(dx) + h * 0.62)], (255, 232, 150), 1.0)
    if zone == "forest":  # 이끼 덮개
        for x0, x1, drop in ((7, 36, 13), (66, 93, 11)):
            pp = []
            for t in np.linspace(0, 1, 14):
                x = x0 + (x1 - x0) * t
                pp.append((x, 33 + 22 * math.sqrt(max(0, 1 - ((x - 50) / 43) ** 2)) + drop * (0.55 + 0.45 * math.sin(t * 15)) * math.sin(t * math.pi)))
            inner = [(x1 - (x1 - x0) * t, 33 + 14 * math.sqrt(max(0, 1 - ((x1 - (x1 - x0) * t - 50) / 46) ** 2)) - 3 * math.sin(t * 9)) for t in np.linspace(0, 1, 10)]
            mm = pmask(c, catmull(pp + inner, n=6)) * body
            put(c, np.array([92, 146, 82.0]) + (nz - 0.5) * 60 - np.clip((yy - 48) / 16, 0, 1)[..., None] * 26, mm)
            hl = mm * (ndimage.shift(mm, 1.5 * k, order=0) < 0.5)
            put(c, np.array([158, 204, 118.0]), hl * 0.9)

    # 둘레 장식
    def tuft(x, y, s, lean, n=3):
        cols = {"meadow": None, "sprout": None, "field": (224, 178, 84), "woods": None, "forest": None, "honey": None, "starry": (92, 112, 160)}
        grass_tuft(c, x, y, s, lean, 0.9, n=n)

    if zone in ("meadow", "sprout"):
        tuft(12, 60, 12, -14, 5); tuft(88, 61, 11, 14, 5)
    if zone == "field":
        for x, y, s, ln in ((10, 61, 24, -7), (15, 63, 19, 2), (90, 62, 21, 7)):
            wheat(c, x, y, s, ln)
    if zone == "woods":
        tuft(10, 66, 10, -14); tuft(91, 66, 11, 12, 5)
    if zone == "forest":
        fern(c, 13, 65, 14, -1); fern(c, 88, 65, 13, 1)
    if zone == "honey":
        tuft(10, 63, 10, -14); tuft(90, 63, 11, 12, 5)
    if zone == "starry":
        crystal(c, 11, 66, 17, -14, (168, 206, 246)); crystal(c, 17, 67, 11, 10, (196, 184, 246)); crystal(c, 90, 67, 14, 12, (196, 184, 246))
    if state == "cleared":
        if zone == "meadow":
            for x, y, q in ((19, 60, 5.6), (80, 63, 4.8), (12, 54, 4.2)):
                bloom(c, x, y, q, (255, 252, 242), (246, 200, 84))
        elif zone == "sprout":
            sprout(c, 17, 61, 18); sprout(c, 84, 63, 13)
        elif zone == "field":
            bloom(c, 82, 62, 5.8, (240, 124, 92), (104, 62, 44)); bloom(c, 22, 64, 4.8, (255, 246, 222), (232, 168, 72))
        elif zone == "woods":
            shroom(c, 86, 64, 13); shroom(c, 78, 66, 8.5); clover(c, 15, 60, 6, 15, False, 1.0)
        elif zone == "honey":
            bloom(c, 17, 62, 6.2, (255, 216, 84), (134, 78, 40)); bloom(c, 25, 66, 4.6, (255, 248, 224), (232, 160, 60)); bee(c, 84, 58, 7.5)
        elif zone == "starry":
            starbloom(c, 24, 63, 6.6); starbloom(c, 80, 64, 5.4); sparkle(c, 15, 45, 3.2, (255, 250, 206))
        else:
            shroom(c, 15, 65, 14, (126, 214, 206), (222, 255, 244)); shroom(c, 23, 67, 9, (126, 214, 206), (222, 255, 244)); clover(c, 86, 60, 7.5, 15, False, 1.0)
    img = c.result()
    if state == "locked":  # 색을 죽이고 구역의 그늘색을 섞는다
        a = np.asarray(img).astype(float)
        gray = a[..., :3].mean(-1, keepdims=True)
        shade = np.array(mix(TONE[zone][0], (120, 120, 116), 0.55), float) * 0.86
        a[..., :3] = (a[..., :3] * 0.64 + gray * 0.36) * 0.74 + shade * 0.24
        img = Image.fromarray(a.clip(0, 255).astype(np.uint8))
    return img


def bloom(c, x, y, r, col, eye):
    for j in range(6):
        a = j * math.pi / 3 + 0.2
        c.ellipse(x + r * 0.62 * math.cos(a), y + r * 0.56 * math.sin(a), r * 0.5, r * 0.46, OL, None)
    for j in range(6):
        a = j * math.pi / 3 + 0.2
        c.ellipse(x + r * 0.6 * math.cos(a), y + r * 0.54 * math.sin(a), r * 0.38, r * 0.34, col, None)
    c.dot(x, y, r * 0.34, eye)


def sprout(c, x, y, s):
    c.line(catmull([(x, y), (x - s * 0.04, y - s * 0.3), (x + s * 0.05, y - s * 0.58)], closed=False), (84, 134, 58), s * 0.09)
    for sg, col in ((-1, (158, 208, 108)), (1, (134, 192, 92))):
        bx, by = x + s * 0.05, y - s * 0.55
        c.blob([(bx, by), (bx + sg * s * 0.25, by - s * 0.36), (bx + sg * s * 0.56, by - s * 0.34), (bx + sg * s * 0.36, by - s * 0.02)], col, (72, 116, 50), max(0.8, s * 0.05), n=8)
        c.line([(bx + sg * s * 0.1, by - s * 0.08), (bx + sg * s * 0.38, by - s * 0.24)], (196, 230, 146), s * 0.035)


def wheat(c, x, y, s, lean=0.0):
    t = math.radians(lean)
    tx, ty = x + math.sin(t) * s, y - math.cos(t) * s
    c.line([(x, y), (tx, ty)], (178, 130, 58), max(1.0, s * 0.05))
    for j in range(5):
        q = 0.52 + j * 0.105
        for sg in (-1, 1):
            px, py = x + (tx - x) * q + sg * s * 0.055, y + (ty - y) * q
            c.ellipse(px, py, s * 0.052, s * 0.095, (250, 212, 112), (164, 112, 50), max(0.55, s * 0.022), angle=sg * 22 + lean)
    c.ellipse(tx, ty - s * 0.05, s * 0.05, s * 0.1, (252, 220, 126), (164, 112, 50), max(0.55, s * 0.022), angle=lean)


def fern(c, x, y, s, side):
    """부챗살로 휘어 늘어진 잎 다섯 장(잎맥만 넣어 작게 봐도 또렷하다)."""
    lw = max(0.8, s * 0.045)
    for ang, q, col in ((-66, 0.86, (92, 150, 84)), (66, 0.86, (92, 150, 84)), (-36, 0.98, (114, 174, 94)), (36, 0.96, (114, 174, 94)), (2, 1.0, (146, 202, 110))):
        a = math.radians(ang + side * 5)
        L = s * q
        sp = [(x + math.sin(a) * L * t, y - math.cos(a) * L * t + math.sin(abs(a)) * L * 0.45 * t * t) for t in np.linspace(0, 1, 12)]
        w = [s * 0.125 * math.sin(math.pi * min(1, 0.12 + t * 0.88)) ** 0.8 for t in np.linspace(0, 1, 12)]
        nx, ny = math.cos(a), math.sin(a)
        c.poly([(px - nx * v, py - ny * v) for (px, py), v in zip(sp, w)] + [(px + nx * v, py + ny * v) for (px, py), v in zip(sp[::-1], w[::-1])], col, (48, 94, 62), lw)
        vein = mix(col, (226, 244, 170), 0.45)
        c.line(sp[1:10], vein, lw * 0.6)
        for n in (3, 5, 7):
            (px, py), v = sp[n], w[n] * 0.7
            up = (sp[n + 1][0] - px, sp[n + 1][1] - py)
            for sg in (-1, 1):
                c.line([(px, py), (px + sg * nx * v + up[0], py + sg * ny * v + up[1])], vein, lw * 0.45)


def shroom(c, x, y, s, cap=(224, 122, 84), dot=(255, 236, 206)):
    c.poly(rrect_pts(x - s * 0.15, y - s * 0.55, x + s * 0.15, y, s * 0.1), (252, 240, 216), OL, max(0.8, s * 0.07))
    c.blob([(x - s * 0.46, y - s * 0.46), (x - s * 0.34, y - s * 0.82), (x, y - s), (x + s * 0.34, y - s * 0.82), (x + s * 0.46, y - s * 0.46), (x, y - s * 0.38)], cap, OL, max(0.9, s * 0.08), n=8)
    c.dot(x - s * 0.17, y - s * 0.72, s * 0.085, dot)
    c.dot(x + s * 0.15, y - s * 0.62, s * 0.065, dot)


def bee(c, x, y, s, flip=1):
    """통통한 꿀벌. s는 몸 반너비."""
    lw = max(0.7, s * 0.13)
    for dx, dy, a in ((0.25, -0.95, 24), (-0.35, -0.98, -14)):
        c.ellipse(x + flip * dx * s, y + dy * s, s * 0.36, s * 0.6, (236, 246, 252), (112, 124, 140), lw * 0.8, angle=flip * a)
    c.poly([(x - flip * s * 0.9, y - s * 0.16), (x - flip * s * 1.3, y + s * 0.04), (x - flip * s * 0.9, y + s * 0.22)], OL, None)
    c.ellipse(x, y, s, s * 0.7, (255, 206, 72), OL, lw)
    for q, h in ((-0.42, 0.56), (0.02, 0.62)):
        c.line([(x + flip * q * s, y - h * s), (x + flip * (q + 0.06) * s, y + h * s)], (92, 62, 46), s * 0.26)
    c.line([(x - s * 0.3, y - s * 0.46), (x + s * 0.3, y - s * 0.48)], (255, 236, 160), s * 0.1)
    c.dot(x + flip * s * 0.58, y - s * 0.08, s * 0.12, (62, 42, 34))
    c.dot(x + flip * s * 0.62, y + s * 0.2, s * 0.13, (246, 150, 120))
    c.line(catmull([(x + flip * s * 0.6, y - s * 0.52), (x + flip * s * 0.8, y - s * 0.9), (x + flip * s * 1.02, y - s * 0.94)], closed=False), OL, lw)


def crystal(c, x, y, s, lean, col):
    """바닥에서 솟은 뾰족한 수정. s는 높이."""
    t = math.radians(lean)
    f = lambda u, v: (x + u * s * math.cos(t) + v * s * math.sin(t), y + u * s * math.sin(t) - v * s * math.cos(t))
    lw = max(0.8, s * 0.06)
    li, dk = mix(col, (255, 255, 255), 0.6), mix(col, (70, 70, 140), 0.32)
    c.poly([f(-0.2, 0), f(-0.24, 0.66), f(-0.02, 1), f(0.24, 0.62), f(0.2, 0)], col, (72, 74, 128), lw)
    c.poly([f(-0.15, 0.03), f(-0.18, 0.65), f(-0.03, 0.92), f(-0.02, 0.56), f(-0.02, 0.03)], li, None)
    c.poly([f(0.08, 0.03), f(0.09, 0.56), f(0.0, 0.92), f(0.18, 0.6), f(0.15, 0.03)], dk, None)
    c.line([f(-0.11, 0.2), f(-0.12, 0.56)], (255, 255, 255), lw * 0.8)


def starbloom(c, x, y, r, col=(255, 236, 142)):
    """다섯 갈래 별 모양 꽃."""
    p = []
    for i in range(10):
        a, q = -math.pi / 2 + i * math.pi / 5, r if i % 2 == 0 else r * 0.52
        p.append((x + q * math.cos(a), y + q * 0.94 * math.sin(a)))
    c.poly(catmull(p, n=5), col, (128, 98, 92), max(0.8, r * 0.15))
    c.poly(catmull([(x + (a - x) * 0.55, y - r * 0.06 + (b - y) * 0.55) for a, b in p], n=5), (255, 250, 214), None)
    c.dot(x, y, r * 0.17, (240, 170, 92))


def pebble(zone: str) -> Image.Image:
    c = Canvas(24, 17, 6, 2)
    t1, t2, s1, s2 = STONE[zone]
    c.ellipse(12, 11, 11, 5.2, (60, 68, 40, 60), None)
    c.blob([(2, 8.5), (6, 3.5), (13, 2.6), (20, 4.6), (22, 9), (18, 13.2), (10, 14), (4, 12.4)], s1, OL, 1.2, n=8)
    c.blob([(3.2, 7.6), (7, 4), (13, 3.3), (19, 5), (20.8, 8), (17, 10.6), (10, 11.2), (5, 10)], mix(t1, t2, 0.35), None, n=8)
    if zone == "woods":
        c.arc(12, 7.2, 5, 2.2, 0, 360, (200, 150, 98), 0.6)
        c.arc(12, 7.2, 2, 0.9, 0, 360, (200, 150, 98), 0.6)
    else:
        c.line(catmull([(6.4, 6), (9.5, 4.7), (13, 4.4)], closed=False), (255, 255, 248), 1.0)
    if zone == "forest":
        c.blob([(3, 9), (6, 7.6), (10, 10.6), (8, 13), (4.6, 12)], (112, 166, 92), None, n=8)
    if zone == "honey":
        c.poly(hexa(13, 7.6, 3.6, 0.62), (242, 184, 76), (208, 146, 56), 0.6)
    if zone == "starry":
        sparkle(c, 15, 7.6, 2.4, (255, 244, 188))
    return c.result()


# ---------------------------------------------------------------- 소품


def foliage(c: Canvas, balls, col, light, dark, line=(62, 92, 50), lw=1.6, seed=1):
    """둥근 잎 뭉치: 뭉치 전체에 한 겹 외곽선, 왼쪽 위가 밝고 아래가 어둡다."""
    for x, y, r in balls:
        c.dot(x, y, r + lw, line)
    size = c.img.size
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    lay = Image.new("RGBA", size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    for x, y, r in balls:
        d.ellipse([*c.P(x - r, y - r), *c.P(x + r, y + r)], fill=255)
    for x, y, r in balls:  # 뭉치마다 그늘 → 본색 → 빛
        for dx, dy, q, cc in ((0, 0, 1.0, dark), (-0.06, -0.13, 0.92, col), (-0.20, -0.30, 0.60, mix(col, light, 0.55)), (-0.28, -0.42, 0.34, light)):
            X, Y, R = x + dx * r, y + dy * r, r * q
            ld.ellipse([*c.P(X - R, Y - R), *c.P(X + R, Y + R)], fill=cc)
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    out.paste(lay, (0, 0), m)
    c.img.alpha_composite(out)
    c.d = ImageDraw.Draw(c.img)
    rnd = random.Random(seed)
    for x, y, r in balls:  # 잎 결
        for _ in range(max(2, int(r / 4))):
            a, q = rnd.uniform(-2.6, 0.8), rnd.uniform(0.35, 0.8)
            px, py, s = x + r * q * math.cos(a), y + r * q * math.sin(a), max(1.4, r * 0.13)
            c.line(catmull([(px - s, py), (px, py + s * 0.7), (px + s, py)], closed=False), mix(dark, line, 0.35), max(0.6, lw * 0.45))


def shadow(c, x, y, rx, ry, a=70):
    s = Image.new("RGBA", c.img.size, (44, 56, 34, 0))
    ImageDraw.Draw(s).ellipse([*c.P(x - rx, y - ry), *c.P(x + rx, y + ry)], fill=(44, 56, 34, a))
    c.img.alpha_composite(s.filter(ImageFilter.GaussianBlur(ry * 0.35 * c.k)))
    c.d = ImageDraw.Draw(c.img)


def trunk(c, x, y0, y1, w0, w1, col=(168, 118, 78), dark=(124, 82, 54), lw=1.6):
    p = [(x - w0, y0), (x - w0 * 0.95, (y0 + y1) / 2), (x - w1, y1 - 3), (x - w1 * 1.7, y1), (x - w1 * 0.3, y1 - 1), (x + w1 * 0.4, y1 + 1), (x + w1 * 1.7, y1), (x + w1, y1 - 3), (x + w0 * 0.95, (y0 + y1) / 2), (x + w0, y0)]
    c.poly(catmull(p, n=6), col, OL, lw)
    c.poly([(x + w0 * 0.25, y0), (x + w0 * 0.85, y0), (x + w1 * 0.85, y1 - 3), (x + w1 * 0.3, y1 - 3)], dark, None)
    for q, d in ((-0.5, 0.2), (-0.1, 0.45), (-0.55, 0.62)):
        yy = y0 + (y1 - y0) * d
        c.line([(x + w0 * q, yy), (x + w0 * q * 1.1, yy + (y1 - y0) * 0.17)], dark, lw * 0.6)


GR = ((134, 180, 88), (186, 218, 124), (98, 144, 70))
DG = ((84, 136, 92), (132, 180, 112), (56, 100, 78))


def p_tree():
    c = Canvas(100, 122, 5, 3)
    shadow(c, 50, 114, 32, 6)
    trunk(c, 50, 70, 114, 7, 9)
    foliage(c, [(27, 62, 19), (73, 62, 19), (50, 68, 20), (32, 38, 21), (68, 38, 21), (50, 25, 21), (50, 46, 23)], *GR, seed=2)
    return c.result()


def p_pine():
    c = Canvas(76, 122, 5, 3)
    shadow(c, 38, 114, 24, 5)
    trunk(c, 38, 92, 114, 5.5, 7)
    for y0, y1, w, t in ((58, 100, 34, 0), (32, 72, 27, 1), (7, 46, 20, 2)):
        n = 5
        base = [(38 + w - 2 * w * i / n, y1 + (4 if i % 2 else -2) - 3 * abs(i / n - 0.5) * 2) for i in range(n + 1)]
        c.poly(catmull([(38, y0), (38 + w * 0.45, y0 + (y1 - y0) * 0.55), *base, (38 - w * 0.45, y0 + (y1 - y0) * 0.55)], n=8), (96, 150, 86), (54, 86, 52), 1.7)
        c.poly(catmull([(37, y0 + 5), (38 - w * 0.05, y0 + (y1 - y0) * 0.6), (38 - w * 0.45, y1 - 8), (38 - w * 0.72, y1 - 7), (38 - w * 0.36, y0 + (y1 - y0) * 0.55)], n=8), (142, 190, 108), None)
        for i in range(3):
            x = 38 - w * 0.1 + i * w * 0.28
            c.line(catmull([(x - 3, y1 - 13 - i), (x, y1 - 10 - i), (x + 3, y1 - 13 - i)], closed=False), (62, 104, 62), 1.0)
    return c.result()


def p_bush():
    c = Canvas(64, 44, 5, 3)
    shadow(c, 32, 39, 28, 4)
    foliage(c, [(14, 29, 11), (50, 29, 11), (32, 31, 11), (24, 19, 12), (41, 19, 12)], *GR, lw=1.4, seed=4)
    for x, y in ((20, 24), (34, 17), (46, 27), (30, 32)):
        c.ellipse(x, y, 2.3, 2.3, (226, 92, 78), OL, 0.7)
        c.dot(x - 0.6, y - 0.7, 0.6, (255, 214, 200))
    return c.result()


def p_log():
    c = Canvas(76, 42, 5, 3)
    shadow(c, 38, 36, 34, 5)
    c.poly([(16, 11), (62, 9), (68, 14), (69, 29), (63, 34), (16, 36)], (164, 114, 74), OL, 1.6)
    c.poly([(18, 28), (68, 26), (62, 33), (18, 35)], (124, 82, 54), None)
    for y, x0, x1 in ((17, 30, 48), (22, 40, 60), (29, 32, 50)):
        c.line([(x0, y), (x1, y - 0.6)], (120, 78, 50), 0.9)
    c.ellipse(16, 23.5, 9.5, 12.8, (236, 198, 142), OL, 1.6)
    for q in (0.66, 0.36):
        c.arc(16, 23.5, 9.5 * q, 12.8 * q, 0, 360, (196, 146, 94), 0.9)
    c.blob([(28, 11), (40, 6), (56, 7), (61, 11), (54, 14), (46, 12), (38, 16), (32, 13)], (126, 178, 88), (74, 116, 56), 1.1, n=8)
    shroom(c, 52, 9.5, 9)
    grass_tuft(c, 66, 38, 9, 10, 0.9)
    return c.result()


def p_fern():
    c = Canvas(48, 40, 5, 3)
    shadow(c, 24, 36, 16, 3)
    fern(c, 18, 33, 20, -1); fern(c, 30, 34, 25, 1)
    return c.result()


def p_glowshroom():
    c = Canvas(48, 46, 5, 3)
    g = Image.new("RGBA", c.img.size, (150, 240, 220, 0))
    ImageDraw.Draw(g).ellipse([*c.P(6, 4), *c.P(42, 40)], fill=(150, 240, 220, 110))
    c.img.alpha_composite(g.filter(ImageFilter.GaussianBlur(5 * c.k)))
    c.d = ImageDraw.Draw(c.img)
    for x, y, s in ((33, 41, 19), (13, 41, 15), (23, 42, 29)):
        shroom(c, x, y, s, (116, 206, 200), (224, 255, 246))
    grass_tuft(c, 38, 43, 8, 12, 0.8); grass_tuft(c, 8, 43, 7, -12, 0.8)
    return c.result()


def p_bigtree():
    """화면 옆에서 잘려 보이는 아름드리나무."""
    c = Canvas(156, 210, 4, 3)
    shadow(c, 78, 200, 52, 8, 90)
    trunk(c, 78, 96, 200, 21, 25, (142, 104, 78), (100, 72, 58), 2.0)
    for p in ([(62, 130), (60, 150), (63, 172)], [(74, 120), (71, 142), (73, 160)], [(86, 138), (88, 160), (85, 182)]):
        c.line(catmull(p, closed=False), (92, 64, 50), 1.6)
    c.ellipse(72, 158, 7.5, 10.5, (66, 44, 38), OL, 1.8)
    foliage(c, [(29, 96, 25), (127, 96, 25), (57, 104, 25), (101, 104, 25), (31, 60, 27), (125, 60, 27), (57, 34, 28), (100, 34, 28), (78, 72, 32)], *DG, line=(40, 72, 56), lw=2.0, seed=7)
    grass_tuft(c, 47, 203, 13, -12, 1.2, n=5); grass_tuft(c, 110, 203, 12, 12, 1.2, n=5)
    return c.result()


def p_seedbed():
    c = Canvas(84, 40, 5, 3)
    shadow(c, 42, 34, 39, 5)
    c.blob([(5, 31), (12, 20), (30, 16), (54, 16), (72, 20), (79, 31), (66, 36), (18, 36)], (164, 120, 78), OL, 1.5, n=8)
    c.blob([(13, 23), (30, 19), (54, 19), (71, 23), (54, 24), (30, 24)], (190, 148, 102), None, n=8)
    for x, y in ((22, 31), (47, 32), (62, 29), (36, 30)):
        c.ellipse(x, y, 1.7, 1.0, (126, 88, 56), None)
    for x, s in ((21, 17), (42, 21), (63, 16)):
        sprout(c, x, 24, s)
    return c.result()


def p_can():
    c = Canvas(56, 46, 5, 3)
    shadow(c, 29, 41, 22, 4)
    B, BL, BD = (126, 186, 196), (178, 220, 224), (92, 150, 164)
    c.arc(39, 20, 11.5, 12, -100, 95, OL, 4.6); c.arc(39, 20, 11.5, 12, -100, 95, BD, 2.0)
    c.poly([(17, 34), (3, 17), (7, 14), (20, 24)], B, OL, 1.5)
    c.blob([(1, 18), (4, 11), (10, 10), (7, 16)], BL, OL, 1.3, n=6)
    c.poly(rrect_pts(16, 15, 40, 41, 4), B, OL, 1.6)
    c.poly(rrect_pts(33, 17, 38.6, 39.4, 2.5), BD, None)
    c.poly(rrect_pts(19, 19, 22.4, 35, 1.6), BL, None)
    c.ellipse(28, 15.5, 12, 3.6, BD, OL, 1.5)
    clover(c, 28.5, 29, 4.4, 10, False, 0.7)
    return c.result()


def p_wheat():
    c = Canvas(56, 66, 5, 3)
    shadow(c, 28, 62, 20, 3.5)
    for x, s, l in ((14, 44, -13), (42, 45, 13), (21, 52, -6), (36, 52, 7), (28, 54, 0), (10, 34, -22), (46, 34, 22)):
        wheat(c, 28 + (x - 28) * 0.55, 62, s, l)
    grass_tuft(c, 22, 63, 9, -10, 0.8); grass_tuft(c, 35, 63, 8, 10, 0.8)
    return c.result()


def p_hay():
    c = Canvas(74, 58, 5, 3)
    shadow(c, 38, 52, 32, 5)
    c.poly(rrect_pts(24, 8, 70, 52, 20), (232, 188, 98), OL, 1.7)
    for y in (18, 27, 36, 44):
        c.line(catmull([(44, y), (56, y + 1), (67, y - 1)], closed=False), (200, 150, 70), 1.0)
    c.line(catmull([(52, 8.6), (57, 28), (52, 51)], closed=False), (176, 112, 66), 2.2)
    c.ellipse(27, 30, 22, 22, (248, 212, 126), OL, 1.7)
    sp = [(27 + (2 + a * 0.98) * math.cos(a * 1.15), 30 + (2 + a * 0.98) * math.sin(a * 1.15)) for a in np.linspace(0, 17, 90)]
    c.line(sp, (208, 158, 76), 1.3)
    c.arc(27, 30, 19, 19, 200, 262, (255, 236, 176), 1.8)
    for x, y, a in ((8, 53, -30), (62, 53, 24), (46, 54, 10)):
        c.line([(x, y), (x + 7 * math.cos(math.radians(a)), y - 4)], (214, 164, 80), 1.2)
    return c.result()


def p_poppy():
    c = Canvas(44, 46, 5, 3)
    for x0, x, y, r in ((20, 12, 17, 7.5), (24, 32, 13, 8.5), (22, 23, 27, 6)):
        c.line(catmull([(x0, 44), ((x0 + x) / 2 + 1, 33), (x, y)], closed=False), (98, 146, 66), 1.4)
        c.blob([(x - r, y - 1), (x - r * 0.6, y - r * 0.85), (x, y - r * 0.6), (x + r * 0.6, y - r * 0.85), (x + r, y - 1), (x + r * 0.5, y + r * 0.62), (x - r * 0.5, y + r * 0.62)], (238, 116, 84), OL, 1.2, n=8)
        c.blob([(x - r * 0.6, y - 1), (x - r * 0.4, y - r * 0.55), (x + 0.5, y - r * 0.2), (x - r * 0.1, y + r * 0.2)], (252, 158, 116), None, n=6)
        c.dot(x, y + 0.6, r * 0.26, (86, 52, 44))
    grass_tuft(c, 20, 45, 11, -8, 0.9, n=5)
    return c.result()


def p_fence():
    c = Canvas(92, 44, 5, 3)
    shadow(c, 46, 40, 42, 3)
    W1, W2, D = (222, 178, 124), (240, 206, 156), (178, 130, 84)
    for y in (18, 29):
        c.poly(rrect_pts(3, y, 89, y + 5.4, 2), W1, OL, 1.4)
        c.line([(7, y + 1.7), (85, y + 1.7)], W2, 1.0)
    for x in (13, 46, 79):
        c.poly([(x - 5, 41), (x - 5, 12), (x, 6), (x + 5, 12), (x + 5, 41)], W1, OL, 1.5)
        c.line([(x - 2.6, 13), (x - 2.6, 38)], W2, 1.3)
        c.dot(x + 1, 20.7, 0.9, D); c.dot(x + 1, 31.7, 0.9, D)
    for x, s, l in ((8, 9, -12), (30, 8, 0), (62, 9, 8), (86, 9, 14)):
        grass_tuft(c, x, 43, s, l, 0.9)
    bloom(c, 35, 38, 4, (255, 252, 242), (246, 200, 84)); bloom(c, 66, 39, 3.4, (255, 226, 140), (226, 150, 64))
    return c.result()


def p_burrow():
    """마멋 굴 입구."""
    c = Canvas(76, 48, 5, 3)
    shadow(c, 38, 42, 34, 5)
    c.blob([(4, 41), (12, 22), (28, 9), (48, 9), (64, 22), (72, 41), (38, 45)], (176, 130, 86), OL, 1.7, n=8)
    c.blob([(8, 27), (20, 11), (38, 4), (57, 11), (68, 27), (61, 25), (55, 18), (47, 20), (38, 13), (29, 20), (21, 18), (15, 26)], (150, 196, 94), (88, 130, 58), 1.4, n=8)
    c.line(catmull([(21, 13), (31, 8.6), (42, 7.6)], closed=False), (196, 226, 136), 1.7)
    c.blob([(23, 42), (24, 30), (38, 22), (52, 30), (53, 42), (38, 44)], (92, 62, 44), OL, 1.6, n=8)
    c.blob([(28, 42), (29, 33), (38, 28), (47, 33), (48, 42), (38, 43.4)], (62, 42, 34), None, n=8)
    for x, y in ((13, 36), (60, 33), (64, 39), (17, 31)):
        c.ellipse(x, y, 1.9, 1.3, (140, 98, 62), None)
    grass_tuft(c, 8, 44, 10, -14, 0.9, n=5); grass_tuft(c, 67, 44, 10, 12, 0.9, n=5)
    return c.result()


def glow(c, x, y, rx, ry, col, a=110, blur=5):
    g = Image.new("RGBA", c.img.size, (*col, 0))
    ImageDraw.Draw(g).ellipse([*c.P(x - rx, y - ry), *c.P(x + rx, y + ry)], fill=(*col, a))
    c.img.alpha_composite(g.filter(ImageFilter.GaussianBlur(blur * c.k)))
    c.d = ImageDraw.Draw(c.img)


def p_beehive():
    """짚으로 엮은 벌통과 나무 받침, 둘레를 나는 벌."""
    c = Canvas(88, 92, 5, 3)
    shadow(c, 44, 85, 32, 5)
    W1, W2 = (206, 156, 102), (164, 114, 72)
    for x in (25, 63):
        c.poly([(x - 4, 72), (x + 4, 72), (x + 5, 86), (x - 5, 86)], W2, OL, 1.5)
    c.poly(rrect_pts(12, 67, 76, 75, 3), W1, OL, 1.6)
    c.line([(16, 69.6), (72, 69.6)], (232, 190, 138), 1.2)
    for x0, x1, y0, y1 in ((17, 71, 54, 68), (18.5, 69.5, 42, 56), (23, 65, 30, 44), (30, 58, 19, 32), (38, 50, 11, 21)):
        c.poly(rrect_pts(x0, y0, x1, y1, 6.6), (242, 194, 96), OL, 1.6)
        c.poly(rrect_pts(x0 + (x1 - x0) * 0.66, y0 + 1.6, x1 - 1.4, y1 - 1.6, 5), (222, 164, 70), None)
        c.line([(x0 + 6, y0 + 3.6), (x0 + (x1 - x0) * 0.48, y0 + 3.2)], (255, 228, 152), 1.8)
        n = int((x1 - x0) / 8)
        for i in range(1, n + 1):  # 짚 엮은 자국
            x = x0 + (x1 - x0) * i / (n + 1)
            c.line([(x - 1.4, y0 + 5), (x + 1.4, y1 - 3)], (196, 138, 58), 0.9)
    c.ellipse(43, 58, 7.6, 7.2, (92, 60, 42), OL, 1.6)
    c.ellipse(43, 59.6, 5.2, 4.8, (60, 40, 32), None)
    c.poly([(30, 67), (31, 71), (34, 77.5), (36.6, 72), (40, 70), (42, 73), (44.6, 70), (46, 67)], (252, 184, 58), (182, 108, 34), 1.0)
    bee(c, 76, 30, 7); bee(c, 12, 42, 5.6, -1)
    grass_tuft(c, 14, 88, 10, -12, 0.9, n=5); grass_tuft(c, 73, 88, 10, 12, 0.9, n=5)
    return c.result()


def p_sunflower():
    c = Canvas(60, 92, 5, 3)
    shadow(c, 30, 88, 18, 3)
    for x0, x, y, r in ((33, 45, 40, 10.5), (28, 23, 22, 14.5)):
        c.line(catmull([(x0, 89), ((x0 + x) / 2 + 1.6, (89 + y) / 2), (x, y)], closed=False), (70, 110, 50), 3.8)
        c.line(catmull([(x0, 89), ((x0 + x) / 2 + 1.6, (89 + y) / 2), (x, y)], closed=False), (124, 172, 78), 2.2)
    for x, y, sg in ((29, 64, -1), (34, 70, 1), (28, 52, -1)):
        c.blob([(x, y), (x + sg * 7, y - 8), (x + sg * 17, y - 6), (x + sg * 11, y + 2)], (142, 190, 90), (72, 112, 50), 1.2, n=8)
        c.line([(x + sg * 2, y - 1), (x + sg * 12, y - 5)], (192, 224, 130), 0.9)
    for x, y, r in ((45, 40, 10.5), (23, 22, 14.5)):
        for ring, q, col in ((0, 1.0, (246, 178, 52)), (1, 0.9, (255, 212, 80))):
            for i in range(12):
                a = (i + ring * 0.5) * math.pi / 6
                px, py = x + r * 0.7 * q * math.cos(a), y + r * 0.7 * q * math.sin(a)
                c.ellipse(px, py, r * 0.36, r * 0.19, col, (190, 122, 40), 0.9, angle=math.degrees(a))
        c.dot(x, y, r * 0.5, OL); c.dot(x, y, r * 0.44, (142, 90, 52)); c.dot(x - r * 0.06, y - r * 0.08, r * 0.3, (176, 118, 68))
        for i in range(7):
            a = i * 2.4
            c.dot(x + r * 0.05 * i * math.cos(a), y + r * 0.05 * i * math.sin(a), r * 0.05, (102, 62, 40))
    grass_tuft(c, 21, 90, 10, -10, 0.9, n=5); grass_tuft(c, 41, 90, 9, 12, 0.9)
    return c.result()


def p_honeypot():
    c = Canvas(62, 54, 5, 3)
    shadow(c, 31, 49, 25, 4)
    c.line([(43, 13), (55, 3)], OL, 4.6); c.line([(43, 13), (55, 3)], (214, 164, 108), 2.4)
    c.blob([(12, 20), (7, 33), (13, 47), (31, 50), (49, 47), (55, 33), (50, 20)], (232, 166, 92), OL, 1.7, n=10)
    c.blob([(43, 22), (49, 33), (44, 45), (34, 48), (48, 45), (53, 33), (49, 22)], (200, 130, 68), None, n=8)
    c.blob([(14, 24), (11, 33), (14, 40), (16, 33), (18, 24)], (252, 206, 142), None, n=8)
    c.poly(rrect_pts(8, 12, 54, 21, 4.4), (244, 190, 118), OL, 1.6)
    d = [(9, 13), (13, 10), (31, 8), (49, 10), (53, 13), (52, 19), (48, 20), (46, 29), (42, 29), (40, 20), (32, 19), (29, 24), (25, 24), (23, 19), (19, 20), (17, 33), (13, 33), (11, 19)]
    c.poly(catmull(d, n=6), (252, 186, 60), (182, 108, 34), 1.2)
    c.line(catmull([(15, 13.4), (24, 11.6), (36, 11.4)], closed=False), (255, 238, 166), 1.8)
    c.line([(14.6, 23), (14.6, 29)], (255, 238, 166), 1.2)
    c.poly(hexa(31, 37, 7.4), (255, 240, 200), OL, 1.2)
    c.poly(hexa(31, 37, 4.4), (250, 190, 74), None)
    bee(c, 53, 14, 5.4, -1)
    grass_tuft(c, 7, 51, 8, -12, 0.8); grass_tuft(c, 55, 51, 8, 12, 0.8)
    return c.result()


def p_lavender():
    """벌이 좋아하는 라벤더 덤불."""
    c = Canvas(66, 54, 5, 3)
    shadow(c, 33, 49, 26, 4)
    for i, (x, y, l) in enumerate(((10, 23, -26), (56, 23, 26), (18, 14, -16), (48, 14, 16), (26, 10, -8), (41, 10, 8), (33, 7, 0))):
        x0 = 33 + (x - 33) * 0.28
        c.line(catmull([(x0, 48), ((x0 + x) / 2 + (33 - x) * 0.06, 32), (x, y + 6)], closed=False), (112, 146, 84), 1.5)
        for j in range(5):
            q = j / 4
            px, py = x + math.sin(math.radians(l)) * (6 - 15 * q) * -1, y + 9 - 13 * q
            w = 3.6 - 1.7 * q
            c.ellipse(px, py, w + 0.9, 2.7, (98, 78, 140), None)
        for j in range(5):
            q = j / 4
            px, py = x + math.sin(math.radians(l)) * (6 - 15 * q) * -1, y + 9 - 13 * q
            w = 3.6 - 1.7 * q
            c.ellipse(px, py, w, 1.9, (178, 150, 224) if j % 2 else (160, 130, 212), None)
            c.dot(px - w * 0.4, py - 0.5, 0.7, (222, 204, 248))
    for x, s, l in ((22, 17, -16), (44, 17, 16), (33, 19, 0), (14, 12, -24), (52, 12, 24)):
        grass_tuft(c, x, 50, s, l, 1.0, n=5)
    return c.result()


def p_crystal():
    c = Canvas(78, 72, 5, 3)
    shadow(c, 39, 65, 32, 5)
    glow(c, 39, 38, 26, 26, (176, 196, 255), 120, 6)
    A, B, P = (160, 204, 246), (190, 178, 246), (240, 184, 226)
    crystal(c, 28, 62, 40, -20, B); crystal(c, 51, 62, 38, 18, A); crystal(c, 40, 64, 56, 2, A)
    crystal(c, 19, 65, 22, -28, P); crystal(c, 60, 66, 24, 26, B); crystal(c, 31, 67, 20, -8, P); crystal(c, 49, 68, 17, 8, P)
    c.blob([(8, 66), (16, 61), (30, 64), (44, 65), (58, 63), (70, 66), (60, 70), (20, 70)], (118, 124, 176), (72, 74, 128), 1.4, n=8)
    c.line(catmull([(17, 64), (26, 65.4), (36, 66)], closed=False), (166, 172, 216), 1.2)
    sparkle(c, 66, 22, 5, (255, 250, 214)); sparkle(c, 12, 32, 3.8, (255, 250, 214))
    return c.result()


def p_starflower():
    c = Canvas(58, 58, 5, 3)
    shadow(c, 29, 54, 19, 3)
    for x, y, r in ((17, 21, 12), (38, 14, 13), (43, 33, 9)):
        glow(c, x, y, r * 0.75, r * 0.7, (255, 240, 160), 150, 2)
    for x0, x, y, r in ((26, 17, 22, 8.4), (30, 38, 15, 9.6), (32, 44, 34, 6.6)):
        c.line(catmull([(x0, 55), ((x0 + x) / 2 + 1, (55 + y) / 2), (x, y)], closed=False), (62, 92, 110), 2.6)
        c.line(catmull([(x0, 55), ((x0 + x) / 2 + 1, (55 + y) / 2), (x, y)], closed=False), (118, 164, 158), 1.3)
        starbloom(c, x, y, r)
    for x, y, sg in ((26, 44, -1), (31, 42, 1)):
        c.blob([(x, y), (x + sg * 6, y - 7), (x + sg * 14, y - 5), (x + sg * 9, y + 2)], (116, 166, 160), (58, 88, 108), 1.1, n=8)
    for x, s, l in ((21, 11, -14), (36, 11, 14), (29, 9, 0)):
        for q in (-1, 0, 1):
            t = math.radians(l + q * 20)
            c.line([(x, 56), (x + math.sin(t) * s, 56 - math.cos(t) * s)], (84, 122, 140), 1.5)
    return c.result()


def p_lantern():
    """나무 기둥에 걸린 등불."""
    c = Canvas(56, 104, 5, 3)
    shadow(c, 20, 98, 16, 4)
    glow(c, 38, 44, 12, 15, (255, 224, 130), 170, 3)
    c.poly([(15, 12), (22, 12), (23.4, 98), (13.6, 98)], (176, 126, 88), OL, 1.7)
    c.poly([(19.4, 14), (21, 14), (22, 96), (19.6, 96)], (134, 92, 66), None)
    c.poly(rrect_pts(9, 15, 45, 21, 2.4), (196, 146, 100), OL, 1.6)
    c.line([(13, 17), (41, 17)], (228, 184, 134), 1.1)
    c.poly([(16, 12), (18.5, 6), (21, 12)], (196, 146, 100), OL, 1.4)
    c.line([(22, 34), (33, 21)], OL, 3.4); c.line([(22, 34), (33, 21)], (176, 126, 88), 1.7)
    c.line([(38, 21), (38, 29)], OL, 1.5)
    c.poly([(30, 33), (38, 27), (46, 33)], (104, 96, 140), OL, 1.5)
    c.poly(rrect_pts(30.5, 33, 45.5, 53, 3), (255, 226, 128), OL, 1.6)
    c.poly(rrect_pts(33.4, 36, 42.6, 51, 3), (255, 246, 196), None)
    c.blob([(38, 39), (41, 45), (38, 49.6), (35, 45)], (250, 168, 70), None, n=8)
    c.line([(38, 33), (38, 37)], (160, 116, 70), 0.9)
    c.poly(rrect_pts(29, 52, 47, 56.4, 1.8), (104, 96, 140), OL, 1.4)
    for x, s, l in ((10, 11, -14), (27, 11, 14), (17, 8, 0)):
        for q in (-1, 0, 1):
            t = math.radians(l + q * 22)
            c.line([(x, 100), (x + math.sin(t) * s, 100 - math.cos(t) * s)], (84, 122, 140), 1.7)
    return c.result()


def p_nightpine():
    """달빛을 받은 푸른 전나무."""
    c = Canvas(76, 122, 5, 3)
    shadow(c, 38, 114, 24, 5, 90)
    trunk(c, 38, 92, 114, 5.5, 7, (132, 104, 104), (98, 76, 88))
    for y0, y1, w in ((58, 100, 34), (32, 72, 27), (7, 46, 20)):
        base = [(38 + w - 2 * w * i / 5, y1 + (4 if i % 2 else -2) - 3 * abs(i / 5 - 0.5) * 2) for i in range(6)]
        c.poly(catmull([(38, y0), (38 + w * 0.45, y0 + (y1 - y0) * 0.55), *base, (38 - w * 0.45, y0 + (y1 - y0) * 0.55)], n=8), (82, 126, 144), (44, 60, 98), 1.7)
        c.poly(catmull([(37, y0 + 5), (38 - w * 0.05, y0 + (y1 - y0) * 0.6), (38 - w * 0.45, y1 - 8), (38 - w * 0.72, y1 - 7), (38 - w * 0.36, y0 + (y1 - y0) * 0.55)], n=8), (134, 180, 190), None)
        for i in range(3):
            x = 38 - w * 0.1 + i * w * 0.28
            c.line(catmull([(x - 3, y1 - 13 - i), (x, y1 - 10 - i), (x + 3, y1 - 13 - i)], closed=False), (54, 84, 114), 1.0)
    for x, y in ((29, 88), (49, 84), (38, 60), (30, 40), (46, 40)):
        glow(c, x, y, 3.4, 3.4, (255, 238, 150), 150, 1.4)
        c.dot(x, y, 1.6, (255, 242, 170))
    return c.result()


def sky() -> Image.Image:
    """별빛 언덕 너머의 밤하늘. 아래쪽은 언덕에 가려진다."""
    W, H = 440, SKY_H
    c = Canvas(W, H, 3, 2)
    t = np.linspace(0, 1, c.img.height)[:, None, None]
    top, bot = np.array([48, 56, 112.0]), np.array([138, 126, 184.0])
    arr = np.broadcast_to(top + (bot - top) * t ** 1.2, (c.img.height, c.img.width, 3))
    c.img.paste(Image.fromarray(arr.astype(np.uint8)))
    c.d = ImageDraw.Draw(c.img)
    rnd = random.Random(12)
    for _ in range(90):
        c.dot(rnd.uniform(0, W), rnd.uniform(0, H), rnd.uniform(0.4, 1.0), rnd.choice([(255, 250, 214), (214, 222, 255), (255, 255, 255)]))
    for x, y, r in ((74, 26, 4.6), (150, 58, 3.6), (206, 18, 4.2), (262, 50, 3.4), (384, 66, 4.4), (112, 84, 3)):
        glow(c, x, y, r, r, (220, 226, 255), 120, 2)
        sparkle(c, x, y, r, (255, 252, 226))
    glow(c, 322, 44, 40, 40, (255, 242, 190), 120, 9)
    c.dot(322, 44, 25.5, (222, 196, 142)); c.dot(322, 44, 24, (255, 240, 190))
    for x, y, r in ((312, 36, 4.4), (331, 54, 5.4), (330, 32, 2.6), (315, 56, 2.8)):
        c.dot(x, y, r, (240, 216, 156))
    c.arc(322, 44, 20, 20, 190, 262, (255, 252, 226), 2.0)
    for y0, amp, col, ph in ((104, 9, (104, 108, 166), 0.6), (118, 7, (88, 98, 150), 2.4)):  # 먼 언덕
        c.poly([(0, H), *[(x, y0 + amp * math.sin(x / 58 + ph) + 3 * math.sin(x / 23 + ph)) for x in range(0, W + 1, 4)], (W, H)], col, None)
    return c.result()


SKY_H = 150
PROPS = {  # 이름: (함수, 1x 높이)
    "tree": (p_tree, 122), "pine": (p_pine, 122), "bush": (p_bush, 44), "log": (p_log, 42), "fern": (p_fern, 40),
    "glowshroom": (p_glowshroom, 46), "bigtree": (p_bigtree, 210), "seedbed": (p_seedbed, 40), "can": (p_can, 46),
    "wheat": (p_wheat, 66), "hay": (p_hay, 58), "poppy": (p_poppy, 46), "fence": (p_fence, 44), "burrow": (p_burrow, 48),
    "beehive": (p_beehive, 92), "sunflower": (p_sunflower, 92), "honeypot": (p_honeypot, 54), "lavender": (p_lavender, 54),
    "crystal": (p_crystal, 72), "starflower": (p_starflower, 58), "lantern": (p_lantern, 104), "nightpine": (p_nightpine, 122),
}


def job(name: str) -> str:
    kind, _, rest = name.partition("_")
    if kind == "ground":  # 부드러운 땅이라 2배까지만(메모리 절약)
        save(ground(rest), name, GROUND_H[rest], (1, 2), 82)
    elif kind == "stone":
        save(stone(*rest.split("_")), name, SH)
    elif kind == "pebble":
        save(pebble(rest), name, 17)
    elif kind == "prop":
        save(PROPS[rest][0](), name, PROPS[rest][1])
    else:
        save(sky(), name, SKY_H, (1, 2, 3), 88)
    return name


def names() -> list[str]:
    return (
        [f"ground_{z}" for z in ZONES]
        + [f"stone_{z}_{s}" for z in ZONES for s in ("open", "cleared", "locked")]
        + [f"pebble_{z}" for z in ZONES]
        + [f"prop_{p}" for p in PROPS]
        + ["sky"]
    )


def sheet() -> None:
    W = Image.new("RGBA", (1500, 1910), (206, 218, 146, 255))
    op = lambda n: Image.open(IMG / "map" / "2.0x" / f"{n}.webp").convert("RGBA")
    for i, z in enumerate(ZONES):
        g = op(f"ground_{z}").crop((0, 0, 640, 320)).resize((640, 320))
        W.alpha_composite(g, (0, i * 165)) if i == 0 else W.alpha_composite(g.crop((0, 0, 640, 170)), (0, i * 165))
        for j, s in enumerate(("open", "cleared", "locked")):
            W.alpha_composite(op(f"stone_{z}_{s}"), (10 + j * 205, i * 165 + 6))
        W.alpha_composite(op(f"pebble_{z}"), (620, i * 165 + 80))
    x, y, rh = 700, 10, 0
    for p in PROPS:
        im = op(f"prop_{p}")
        if x + im.width > 1490:
            x, y, rh = 700, y + rh + 8, 0
        W.alpha_composite(im, (x, y))
        x, rh = x + im.width + 8, max(rh, im.height)
    W.alpha_composite(op("sky").resize((660, 225)), (0, 1160))
    for i, z in enumerate(ZONES):
        g = op(f"ground_{z}")
        W.alpha_composite(g.resize((g.width // 5, g.height // 5)), (i * 200, 1400))
    W.convert("RGB").save(BUILD / "map_sheet.png")


def main(*picks: str) -> None:
    todo = [n for n in names() if not picks or any(p in n for p in picks)]
    with ProcessPoolExecutor(6) as ex:
        for n in ex.map(job, todo):
            pass
    sheet()
    print(f"지도 그림 {len(todo)}장 완료")


if __name__ == "__main__":
    main(*sys.argv[1:])
