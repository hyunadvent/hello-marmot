"""마멋 굴 꾸미기 그림: 땅속 바탕, 굴 테두리, 벽·바닥 네 가지, 가구 24가지, 배 숫자 없는 마멋 움직임.

방 좌표는 390×480(1x). 가구는 저마다 1x 크기의 캔버스에 그리고, 놓는 자리는 lib/services/burrow.dart가 정한다.
 - dirt: 땅속 바탕 한 장, grass_edge: 맨 위 풀밭과 땅의 경계
 - rim: 굴 테두리(가운데는 뚫려 있고 안쪽 가장자리에 옅은 그늘), wall_0~3 · floor_0~3
 - <자리>_<1~3>: 가구
 - m_<덩치>_<프레임>: fed_frames와 같은 원본에서 숫자만 뺀 움직임

실행: python tools/art/burrow_art.py [이름 일부 ...]
결과: assets/images/burrow/{,2.0x/,3.0x/}*.webp, 확인 시트 tools/art/build/burrow_sheet.png
"""
from __future__ import annotations

import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from common import BUILD, IMG
from fed_frames import FRAMES, _cells, _place, _shape
from game_v2 import noise, rrect_pts
from map_art import (OL, RB, acorn, bee, bloom, crystal, flake, flower, foliage, glow, grass_tuft, hexa, leaf, mix, put, shadow,
                     shroom, sparkle, sprout, starbloom)
from tint_sizes import TINT, tint
from vec import Canvas, catmull, clover, ellipse_pts, rice_cracker

RW, RH = 390, 480
LINE_Y = 318  # 벽과 바닥이 만나는 높이
VP = (195, 60)  # 바닥 원근의 소실점
FRAME_H = 112  # 마멋 프레임 정사각 한 변(1x)

W1, W2, W3 = (214, 166, 112), (238, 200, 148), (168, 120, 76)  # 나무 본색·밝은 면·그늘
D1, D2, D3 = (164, 114, 74), (194, 142, 96), (124, 82, 54)  # 짙은 나무
CR, CR2 = (255, 246, 226), (238, 220, 188)


def save(img: Image.Image, name: str, h1: int, scales=(1, 2, 3), quality=90) -> None:
    for s in scales:
        d = IMG / "burrow" / ("" if s == 1 else f"{s}.0x")
        d.mkdir(parents=True, exist_ok=True)
        h = h1 * s
        img.resize((round(img.width * h / img.height), h), Image.LANCZOS).save(d / f"{name}.webp", "WEBP", quality=quality, method=6)


def curve(*pts, n=16):
    return catmull(list(pts), closed=False, n=n)


def soft(c: Canvas, pts, col, a, blur):
    """번진 얼룩(그늘·빛)."""
    lay = Image.new("RGBA", c.img.size, (*col, 0))
    ImageDraw.Draw(lay).polygon([c.P(x, y) for x, y in pts], fill=(*col, a))
    c.img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(blur * c.k)))
    c.d = ImageDraw.Draw(c.img)


def plank(c, x0, y0, x1, y1, r=2.4, col=W1, lw=1.6, grain=True):
    """나무 널 하나: 윗면이 밝고 아래가 어둡다."""
    c.poly(rrect_pts(x0, y0, x1, y1, r), col, OL, lw)
    h = y1 - y0
    c.poly(rrect_pts(x0 + lw * 0.8, y1 - h * 0.3, x1 - lw * 0.8, y1 - lw * 0.6, min(r, h * 0.12)), mix(col, D3, 0.35), None)
    c.line([(x0 + r + 1, y0 + max(1.8, h * 0.2)), (x1 - r - 1, y0 + max(1.8, h * 0.2))], mix(col, (255, 238, 204), 0.6), max(0.9, h * 0.1))
    if grain and x1 - x0 > 24:
        for q in (0.3, 0.66):
            x = x0 + (x1 - x0) * q
            c.line([(x, y0 + h * 0.52), (x + (x1 - x0) * 0.14, y0 + h * 0.5)], mix(col, D3, 0.5), 0.8)


def heart(c, x, y, s, col, line=OL, lw=1.0):
    p = []
    for i in range(48):
        u = 2 * math.pi * i / 48
        p.append((x + s * math.sin(u) ** 3, y - s * (13 * math.cos(u) - 5 * math.cos(2 * u) - 2 * math.cos(3 * u) - math.cos(4 * u)) / 16))
    c.poly(p, col, line, lw)
    c.ellipse(x - s * 0.42, y - s * 0.34, s * 0.17, s * 0.12, mix(col, (255, 255, 255), 0.7), None)


# ---------------------------------------------------------------- 굴 모양


def cave(grow=0.0, n=40):
    """굴 안쪽 윤곽: 위는 둥근 천장, 아래는 모서리만 둥글다. 손으로 판 듯 조금 울퉁불퉁."""
    x0, y0, x1, y1 = 15 - grow, 19 - grow, 375 + grow, 465 + grow
    rt, rb = 138 + grow, 46 + grow
    p = []
    for cx, cy, r, a0 in ((x1 - rt, y0 + rt, rt, -90), (x1 - rb, y1 - rb, rb, 0), (x0 + rb, y1 - rb, rb, 90), (x0 + rt, y0 + rt, rt, 180)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            p.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    out = []
    for i, (x, y) in enumerate(p):  # 긴 변도 잘게 나눈다
        x2, y2 = p[(i + 1) % len(p)]
        m = max(1, int(math.hypot(x2 - x, y2 - y) / 5))
        out += [(x + (x2 - x) * k / m, y + (y2 - y) * k / m) for k in range(m)]
    w = lambda x, y: 1.5 * math.sin(x / 17 + y / 23) + 1.0 * math.sin(x / 7.3 - y / 11)
    return [(x + w(x, y) * (x - 195) / 195, y + w(y, x) * (y - 240) / 240) for x, y in out]


def clip(c: Canvas, y0: float, y1: float) -> None:
    """굴 안쪽(+테두리 밑으로 4)과 세로 구간만 남긴다."""
    m = Image.new("L", c.img.size, 0)
    ImageDraw.Draw(m).polygon([c.P(x, y) for x, y in cave(4)], fill=255)
    a = np.array(m)
    a[: int(y0 * c.k)] = 0
    a[int(y1 * c.k):] = 0
    a = np.minimum(a, np.asarray(c.img.getchannel("A")))
    c.img.putalpha(Image.fromarray(a))


def fill_noise(c: Canvas, lo, hi, seed, scale=60):
    h, w = c.img.height // 2, c.img.width // 2
    n = noise(w, h, scale * c.k / 2, seed)
    n = (n - n.min()) / (n.max() - n.min())
    arr = np.zeros((h, w, 4), np.uint8)
    arr[..., 3] = 255
    for i in range(3):
        arr[..., i] = lo[i] + (hi[i] - lo[i]) * n
    c.img.paste(Image.fromarray(arr).resize(c.img.size, Image.BICUBIC))
    c.d = ImageDraw.Draw(c.img)


def stone_dot(c, x, y, r, rnd, col=(168, 146, 126)):
    p = [(x + r * rnd.uniform(0.84, 1.12) * math.cos(a), y + r * 0.72 * rnd.uniform(0.86, 1.12) * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 8)[:-1]]
    c.blob(p, col, (112, 82, 60), max(0.9, r * 0.16), n=8)
    c.arc(x - r * 0.1, y - r * 0.08, r * 0.6, r * 0.4, 195, 265, mix(col, (255, 250, 236), 0.6), max(0.8, r * 0.16))


def dirt() -> Image.Image:
    W, H = 440, 960
    c = Canvas(W, H, 2, 2)
    fill_noise(c, (152, 108, 74), (182, 136, 96), 11, 80)
    rnd = random.Random(5)
    for i in range(7):  # 흙 켜
        y = 70 + i * 130 + rnd.uniform(-20, 20)
        c.line([(x, y + 7 * math.sin(x / 60 + i * 2)) for x in range(-5, W + 6, 8)], (142, 100, 68), 2.2)
    for _ in range(420):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H)
        c.ellipse(x, y, rnd.uniform(1, 2.6), rnd.uniform(0.7, 1.7), rnd.choice([(138, 96, 64), (198, 154, 112), (146, 102, 70)]), None)
    for _ in range(46):
        stone_dot(c, rnd.uniform(0, W), rnd.uniform(20, H), rnd.uniform(4, 9.5), rnd, rnd.choice([(174, 152, 130), (186, 160, 132), (160, 136, 118)]))
    for x, y, a in ((60, 700, 30), (372, 770, -24), (52, 905, 14), (388, 640, 40)):  # 묻어 둔 도토리
        acorn(c, x, y, 9, a)
    return c.result()


def grass_edge() -> Image.Image:
    """풀밭 끝: 위는 잔디, 아래로 풀잎과 뿌리가 늘어진다. 위쪽은 풀밭 그림과 이어지게 투명하다."""
    W, H = 440, 46
    c = Canvas(W, H, 4, 2)
    rnd = random.Random(9)
    ey = lambda x: 20 + 3 * math.sin(x / 31) + 2 * math.sin(x / 13 + 1)
    for x in range(12, W, 34):
        L = rnd.uniform(8, 17)
        c.line(curve((x, ey(x)), (x + rnd.uniform(-4, 4), ey(x) + L * 0.6), (x + rnd.uniform(-7, 7), ey(x) + L)), (132, 92, 62), 1.8)
    top = [(x, 8 + 2.4 * math.sin(x / 23 + 2)) for x in range(-4, W + 5, 4)]
    edge = [(x, ey(x) + (3.2 if (x // 8) % 2 else -1.8)) for x in range(W + 4, -5, -8)]
    c.poly(top + catmull(edge, closed=False, n=6), (150, 190, 92), (96, 132, 62), 1.7)
    c.line([(x, y + 3.4) for x, y in top], (190, 218, 126), 2.6)
    x = 0.0
    while x < W:
        grass_tuft(c, x, 13, rnd.uniform(9, 14), rnd.uniform(-12, 12), 0.9, n=3)
        x += rnd.uniform(8, 17)
    for x in (38, 118, 226, 301, 396):
        bloom(c, x, 13, 4.2, rnd.choice([(255, 252, 242), (255, 226, 140), (250, 190, 200)]), (246, 200, 84))
    return c.result()


def rim() -> Image.Image:
    c = Canvas(RW, RH, 3, 3)
    c.poly(cave(12), (138, 96, 66), OL, 1.8)
    c.line(cave(9) + cave(9)[:1], (176, 130, 92), 2.6)
    rnd = random.Random(3)
    ring = cave(6)
    for i in range(0, len(ring), 9):  # 테두리에 박힌 돌
        x, y = ring[i]
        if rnd.random() < 0.8:
            stone_dot(c, x + rnd.uniform(-1, 1), y + rnd.uniform(-1, 1), rnd.uniform(3, 5.4), rnd, rnd.choice([(178, 154, 130), (194, 166, 136), (164, 138, 118)]))
    # 안쪽을 뚫고, 안쪽 가장자리에 그늘을 드리운다
    m = Image.new("L", c.img.size, 0)
    ImageDraw.Draw(m).polygon([c.P(x, y) for x, y in cave(0)], fill=255)
    inside = np.asarray(m).astype(float) / 255
    a = np.array(c.img)
    a[..., 3] = (a[..., 3] * (1 - inside)).astype(np.uint8)
    c.img = Image.fromarray(a)
    small = m.resize((RW, RH), Image.BILINEAR).filter(ImageFilter.GaussianBlur(9)).resize(c.img.size, Image.BICUBIC)
    sh = inside * np.clip(1 - np.asarray(small).astype(float) / 255, 0, 1) * 0.95
    put(c, np.array([70, 40, 26.0]), sh)
    q = cave(0)
    c.line(q + q[:1], OL, 2.0)
    for x, y, L in ((88, 38, 20), (112, 26, 13), (292, 32, 22), (268, 22, 12), (330, 62, 14)):  # 천장으로 삐져나온 뿌리
        for w, col in ((3.0, OL), (1.5, (190, 144, 100))):
            c.line(curve((x, y - 4), (x + 2, y + L * 0.5), (x - 2, y + L)), col, w)
            c.line(curve((x + 1.4, y + L * 0.35), (x + 6, y + L * 0.6)), col, w * 0.8)
    return c.result()


# ---------------------------------------------------------------- 벽·바닥


def wall(k: int) -> Image.Image:
    c = Canvas(RW, RH, 3, 2)
    rnd = random.Random(20 + k)
    B = LINE_Y
    if k == 0:  # 파낸 흙벽
        fill_noise(c, (126, 86, 60), (152, 108, 76), 31, 60)
        for _ in range(120):
            x, y = rnd.uniform(0, RW), rnd.uniform(0, B)
            c.arc(x, y, rnd.uniform(5, 9), rnd.uniform(3, 5), 200, 330, (112, 76, 54), 1.1)
        for _ in range(90):
            c.ellipse(rnd.uniform(0, RW), rnd.uniform(0, B), rnd.uniform(0.8, 1.8), rnd.uniform(0.6, 1.2), (172, 128, 92), None)
        for x, y, r in ((52, 214, 7), (352, 250, 8), (240, 90, 5), (150, 262, 6), (330, 128, 5)):
            stone_dot(c, x, y, r, rnd, (158, 128, 104))
    elif k == 1:  # 꽃무늬 벽지 + 허리 널
        fill_noise(c, (253, 236, 208), (255, 245, 226), 32, 90)
        for i, x in enumerate(range(3, RW, 32)):
            c.poly([(x, 0), (x + 16, 0), (x + 16, B), (x, B)], (251, 226, 196) if i % 2 else (250, 230, 202), None)
            c.line([(x, 0), (x, B)], (240, 208, 176), 0.8); c.line([(x + 16, 0), (x + 16, B)], (240, 208, 176), 0.8)
        for j, y in enumerate(range(34, 270, 34)):
            for i in range(-1, 13):
                x = 27 + i * 32 + (16 if j % 2 else 0)
                c.line(curve((x, y + 8), (x - 0.8, y + 4), (x, y)), (146, 182, 104), 1.2)
                leaf(c, x - 3, y + 5.6, 3, 30, (166, 200, 116)); leaf(c, x + 3, y + 4.6, 3, -30, (166, 200, 116))
                flower(c, x, y - 1.5, 4.2, (244, 148, 140) if (i + j) % 2 else (250, 194, 104), (255, 246, 214))
        _wainscot(c, 262, W1, W2)
    elif k == 2:  # 통나무 벽
        c.img.paste((*D3, 255), (0, 0, *c.img.size)); c.d = ImageDraw.Draw(c.img)
        for i, y in enumerate(range(-6, B, 33)):
            col = (206, 158, 106) if i % 2 else (196, 148, 98)
            c.poly(rrect_pts(-20, y, RW + 20, y + 33, 10), col, OL, 1.8)
            c.poly([(-20, y + 22), (RW + 20, y + 22), (RW + 20, y + 31), (-20, y + 31)], mix(col, D3, 0.36), None)
            c.line([(-20, y + 6), (RW + 20, y + 6)], (236, 198, 148), 3.4)
            for _ in range(7):
                x, L = rnd.uniform(0, RW), rnd.uniform(24, 60)
                yy = y + rnd.uniform(11, 26)
                c.line(curve((x, yy), (x + L / 2, yy - 1.2), (x + L, yy)), mix(col, D3, 0.5), 0.9)
            for _ in range(2):
                x = rnd.uniform(20, RW - 20)
                c.ellipse(x, y + 16, 5.4, 3.8, (172, 122, 78), (126, 84, 54), 1.0); c.ellipse(x, y + 16, 2.4, 1.6, (126, 84, 54), None)
    else:  # 별밤 벽지
        t = np.linspace(0, 1, c.img.height)[:, None, None] * RH / B
        arr = np.array([64, 74, 134.0]) + (np.array([134, 128, 188.0]) - np.array([64, 74, 134.0])) * np.clip(t, 0, 1)
        c.img.paste(Image.fromarray(np.broadcast_to(arr, (c.img.height, c.img.width, 3)).astype(np.uint8)))
        c.d = ImageDraw.Draw(c.img)
        for _ in range(150):
            c.dot(rnd.uniform(0, RW), rnd.uniform(0, 270), rnd.uniform(0.5, 1.2), (214, 214, 250))
        for j, y in enumerate(range(48, 268, 40)):
            for i in range(-1, 9):
                x = 30 + i * 48 + (24 if j % 2 else 0) + rnd.uniform(-4, 4)
                yy = y + rnd.uniform(-4, 4)
                if (i + j) % 3:
                    sparkle(c, x, yy, rnd.uniform(3.6, 5.8), (255, 240, 176))
                else:
                    q = [(x + 6 * math.cos(a), yy + 6 * math.sin(a)) for a in np.linspace(0.9, 5.4, 20)] + [(x + 2.6 + 4.6 * math.cos(a), yy - 0.2 + 4.6 * math.sin(a)) for a in np.linspace(5.0, 1.3, 20)]
                    c.poly(q, (255, 228, 146), None)
        _wainscot(c, 262, (142, 130, 186), (178, 166, 214), (92, 82, 140))
    if k:  # 천장 쪽은 조금 어둡게
        soft(c, [(0, -20), (RW, -20), (RW, 40), (0, 40)], (70, 44, 40), 60, 22)
    clip(c, 0, B + 1)
    return c.result()


def _wainscot(c, y, col, light, dark=W3):
    """허리 아래 세로 널과 띠."""
    c.poly([(0, y), (RW, y), (RW, LINE_Y), (0, LINE_Y)], col, None)
    for x in range(-9, RW + 20, 26):
        c.line([(x, y), (x, LINE_Y)], dark, 1.3)
        c.line([(x + 3, y + 10), (x + 3, LINE_Y - 9)], light, 1.6)
    for y0, h in ((y - 3, 8), (LINE_Y - 8, 9)):
        c.poly([(-5, y0), (RW + 5, y0), (RW + 5, y0 + h), (-5, y0 + h)], mix(col, light, 0.4), OL, 1.4)
        c.line([(0, y0 + 2.4), (RW, y0 + 2.4)], mix(light, (255, 255, 255), 0.4), 1.2)


def fx(x, y):
    """바닥 맨 앞(y=RH) 가로 좌표를 원근에 맞춰 옮긴다."""
    t = (y - VP[1]) / (RH - VP[1])
    return VP[0] + (x - VP[0]) * t


def rows(n):
    """멀수록 촘촘한 가로줄 높이."""
    return [LINE_Y + (RH - LINE_Y) * (i / n) ** 1.35 for i in range(n + 1)]


def floor(k: int) -> Image.Image:
    c = Canvas(RW, RH, 3, 2)
    rnd = random.Random(50 + k)
    T = LINE_Y
    if k == 0:  # 다진 흙
        fill_noise(c, (172, 126, 88), (198, 152, 110), 41, 50)
        for _ in range(120):
            x, y = rnd.uniform(0, RW), rnd.uniform(T, RH)
            c.ellipse(x, y, rnd.uniform(1.2, 3), rnd.uniform(0.6, 1.3), rnd.choice([(156, 112, 78), (216, 174, 132)]), None)
        for _ in range(12):
            stone_dot(c, rnd.uniform(20, 370), rnd.uniform(T + 14, RH - 20), rnd.uniform(2.4, 4.4), rnd, (190, 160, 132))
    elif k == 1:  # 나무 마루
        ys = rows(6)
        for j in range(6):
            y0, y1 = ys[j], ys[j + 1]
            xs = [-160 + (j % 2) * 62 + i * 124 for i in range(-3, 10)]
            for i in range(len(xs) - 1):
                col = rnd.choice([(226, 178, 122), (216, 166, 110), (234, 188, 134), (222, 172, 118)])
                q = [(fx(xs[i], y0), y0), (fx(xs[i + 1], y0), y0), (fx(xs[i + 1], y1), y1), (fx(xs[i], y1), y1)]
                c.poly(q, col, (150, 104, 66), 1.3)
                c.line([(q[0][0] + 3, y0 + 2.4), (q[1][0] - 3, y0 + 2.4)], mix(col, (255, 240, 206), 0.6), 1.4)
                for _ in range(2):
                    a, b = rnd.uniform(0.1, 0.5), rnd.uniform(0.35, 0.8)
                    x, y = q[3][0] + (q[2][0] - q[3][0]) * a, y0 + (y1 - y0) * b
                    c.line(curve((x, y), (x + 14, y - 0.8), (x + 28, y)), mix(col, D3, 0.35), 0.9)
                c.dot(q[0][0] + 5, (y0 + y1) / 2, 0.9, (150, 104, 66)); c.dot(q[1][0] - 5, (y0 + y1) / 2, 0.9, (150, 104, 66))
    elif k == 2:  # 체크 타일
        ys = rows(6)
        for j in range(6):
            y0, y1 = ys[j], ys[j + 1]
            for i in range(-8, 16):
                x0, x1 = i * 58 - 37, (i + 1) * 58 - 37
                col = (255, 244, 222) if (i + j) % 2 else (168, 208, 176)
                q = [(fx(x0, y0), y0), (fx(x1, y0), y0), (fx(x1, y1), y1), (fx(x0, y1), y1)]
                c.poly(q, col, (178, 160, 128), 1.2)
                c.line([(q[0][0] + 4, y0 + 3), (q[0][0] + (q[1][0] - q[0][0]) * 0.5, y0 + 3)], mix(col, (255, 255, 255), 0.75), 1.6)
                if (i + j) % 2 == 0:
                    mx, my = sum(p[0] for p in q) / 4, (y0 + y1) / 2 + 0.5
                    s = (y1 - y0) * 0.17
                    for a in range(4):
                        c.ellipse(mx + 1.25 * s * math.cos(a * math.pi / 2 + 0.78), my + 0.8 * s * math.sin(a * math.pi / 2 + 0.78), s, s * 0.62, (140, 186, 150), None)
    else:  # 꽃잔디
        fill_noise(c, (150, 194, 98), (190, 222, 130), 43, 60)
        for _ in range(420):
            x, y = rnd.uniform(0, RW), rnd.uniform(T, RH)
            s = 3 + 3.4 * (y - T) / (RH - T)
            col = rnd.choice([(126, 172, 80), (136, 184, 88), (204, 232, 148)])
            c.line([(x - s * 0.5, y - s), (x, y)], col, 0.9); c.line([(x + s * 0.5, y - s * 1.1), (x, y)], col, 0.9)
        for _ in range(46):
            x, y = rnd.uniform(10, RW - 10), rnd.uniform(T + 12, RH - 8)
            s = 2.6 + 2.6 * (y - T) / (RH - T)
            flower(c, x, y, s, rnd.choice([(255, 253, 244), (252, 196, 204), (255, 226, 130), (206, 190, 246)]), (246, 190, 84))
        x = 4.0
        while x < RW:
            grass_tuft(c, x, T + 9, rnd.uniform(10, 15), rnd.uniform(-10, 10), 0.9, n=3)
            x += rnd.uniform(7, 14)
    soft(c, [(0, T - 6), (RW, T - 6), (RW, T + 10), (0, T + 10)], (80, 50, 34), 90, 5)
    if k != 3:
        c.line([(0, T + 0.6), (RW, T + 0.6)], OL, 1.6)
    clip(c, T - (12 if k == 3 else 0), RH)
    return c.result()


# ---------------------------------------------------------------- 침대 (150×104)


def bed_1():
    """지푸라기 둥지."""
    c = Canvas(150, 104, 5, 3)
    shadow(c, 75, 94, 66, 7)
    rnd = random.Random(1)
    G = [(240, 202, 116), (250, 220, 142), (222, 176, 88), (232, 190, 102)]
    c.blob([(8, 78), (16, 58), (44, 48), (75, 46), (106, 48), (134, 58), (142, 78), (128, 94), (75, 98), (22, 94)], (206, 158, 78), OL, 1.8, n=10)
    c.blob([(24, 66), (46, 56), (75, 54), (104, 56), (126, 66), (104, 76), (75, 78), (46, 76)], (172, 124, 66), (140, 96, 52), 1.2, n=10)
    c.blob([(32, 66), (75, 58), (118, 66), (102, 74), (75, 76), (48, 74)], (255, 236, 196), (206, 166, 110), 1.2, n=10)  # 폭신한 솜
    for x, y, r in ((52, 66, 9), (72, 64, 10), (94, 66, 9)):
        c.ellipse(x, y, r, r * 0.5, (255, 246, 222), None)
    for i in range(120):  # 뒤쪽 테에 얹힌 짚
        a = rnd.uniform(0.0, 1.0) * math.pi
        q = rnd.uniform(0.94, 1.1)
        x, y = 75 - 60 * q * math.cos(a), 66 - 15 * q * math.sin(a)
        t = rnd.uniform(-0.4, 0.4) + (75 - x) / 110
        L = rnd.uniform(6, 11)
        c.line([(x - L * math.cos(t), y - L * 0.5 * math.sin(t)), (x + L * math.cos(t), y + L * 0.5 * math.sin(t))], rnd.choice(G + [(200, 150, 74)]), rnd.uniform(1.2, 2.0))
    for i in range(170):  # 엮인 짚
        a = rnd.uniform(0.02, 0.98) * math.pi
        q = rnd.uniform(0.86, 1.12)
        x, y = 75 - 58 * q * math.cos(a), 72 + 20 * q * math.sin(a) + rnd.uniform(-4, 3)
        t = rnd.uniform(-0.5, 0.5) + (x - 75) / 90
        L = rnd.uniform(7, 14)
        c.line([(x - L * math.cos(t), y - L * 0.5 * math.sin(t)), (x + L * math.cos(t), y + L * 0.5 * math.sin(t))], rnd.choice(G), rnd.uniform(1.2, 2.0))
    for i in range(34):
        a = rnd.uniform(0.05, 0.95) * math.pi
        x, y = 75 - 60 * math.cos(a), 76 + 18 * math.sin(a)
        t = rnd.uniform(-0.6, 0.6)
        c.line([(x - 8 * math.cos(t), y - 4 * math.sin(t)), (x + 8 * math.cos(t), y + 4 * math.sin(t))], (188, 138, 66), 0.9)
    for x, y, a in ((14, 62, -50), (136, 60, 48), (30, 54, -40), (120, 53, 40)):
        t = math.radians(a - 90)
        c.line([(x, y), (x + 11 * math.cos(t), y + 11 * math.sin(t))], (214, 166, 84), 1.6)
    leaf(c, 36, 88, 7, 20, (150, 192, 98), (96, 140, 64)); leaf(c, 112, 90, 7, -16, (150, 192, 98), (96, 140, 64))
    bloom(c, 122, 84, 5.4, (255, 252, 242), (246, 200, 84))
    return c.result()


def bed_2():
    """통나무 침대와 조각 이불."""
    c = Canvas(150, 104, 5, 3)
    shadow(c, 75, 96, 68, 6)
    for x0, y0 in ((8, 22), (128, 48)):  # 머리판·발판 기둥
        c.poly(rrect_pts(x0, y0, x0 + 14, 98, 5), D1, OL, 1.7)
        c.line([(x0 + 4, y0 + 8), (x0 + 4, 92)], D2, 2.0)
        c.ellipse(x0 + 7, y0 + 2, 8, 4.4, W2, OL, 1.5); c.ellipse(x0 + 7, y0 + 2, 4, 2, (206, 158, 104), None)
    c.poly(rrect_pts(18, 30, 30, 74, 4), W1, OL, 1.6)
    c.poly(rrect_pts(19, 70, 131, 90, 6), W1, OL, 1.7)  # 옆 통나무
    c.poly([(21, 82), (129, 82), (129, 88), (21, 88)], W3, None)
    c.line([(26, 74.4), (122, 74.4)], W2, 2.2)
    c.poly(rrect_pts(22, 54, 130, 74, 8), CR, OL, 1.6)  # 매트
    c.blob([(24, 56), (28, 42), (44, 38), (56, 44), (57, 56), (42, 61)], (255, 255, 250), OL, 1.6, n=10)  # 베개
    c.arc(40, 50, 10, 7, 200, 280, (226, 214, 196), 1.4)
    q = [(54, 50), (76, 43), (104, 45), (128, 52), (133, 66), (131, 84), (118, 81), (104, 85), (90, 81), (76, 85), (62, 80), (54, 76)]
    c.poly(catmull(q, n=8), (244, 146, 128), OL, 1.7)
    m = Image.new("L", c.img.size, 0)
    ImageDraw.Draw(m).polygon([c.P(x, y) for x, y in [(75 + (x - 92) * 0.965 + 17, 65 + (y - 65) * 0.94) for x, y in catmull(q, n=8)]], fill=255)
    L = Canvas(150, 104, 5, 3)
    PAL = [(244, 146, 128), (255, 226, 158), (160, 206, 168), (255, 246, 226), (150, 192, 226)]
    for i in range(7):
        for j in range(4):
            x, y = 50 + i * 13, 42 + j * 12 + 1.6 * math.sin(i)
            col = PAL[(i * 2 + j * 3) % 5]
            L.poly([(x, y), (x + 13, y + 0.6), (x + 13, y + 12.6), (x, y + 12)], col, mix(col, OL, 0.3), 0.8)
            if (i + j) % 2:
                heart(L, x + 6.5, y + 6.4, 2.7, mix(col, (200, 90, 90), 0.4), None)
            else:
                L.dot(x + 6.5, y + 6, 1.5, mix(col, (255, 255, 255), 0.6))
    out = Image.new("RGBA", c.img.size, (0, 0, 0, 0)); out.paste(L.img, (0, 0), m)
    c.img.alpha_composite(out); c.d = ImageDraw.Draw(c.img)
    c.line(curve((56, 54), (76, 47.4), (104, 49.4), (126, 56)), (255, 250, 236), 4.4)
    c.poly(rrect_pts(128, 48, 142, 98, 5), D1, OL, 1.7); c.line([(132, 58), (132, 92)], D2, 2.0)
    c.ellipse(135, 50, 8, 4.4, W2, OL, 1.5); c.ellipse(135, 50, 4, 2, (206, 158, 104), None)
    return c.result()


def bed_3():
    """달이 걸린 구름 침대."""
    c = Canvas(150, 104, 5, 3)
    shadow(c, 75, 97, 60, 5, 60)
    glow(c, 28, 30, 15, 15, (255, 236, 160), 130, 4)
    a = np.linspace(0.75, 5.5, 40)
    moon = [(28 + 20 * math.cos(t), 30 + 20 * math.sin(t)) for t in a] + [(36 + 15 * math.cos(t), 28 + 15 * math.sin(t)) for t in np.linspace(5.15, 1.1, 40)]
    c.poly(moon, (255, 222, 122), (190, 140, 66), 1.7)
    c.arc(28, 30, 16, 16, 150, 230, (255, 244, 196), 2.4)
    CLO = ((236, 244, 255), (255, 255, 255), (196, 214, 242))
    foliage(c, [(22, 76, 16), (128, 76, 16), (46, 82, 15), (104, 82, 15), (75, 84, 15), (38, 62, 15), (112, 62, 15), (62, 60, 14), (90, 60, 14)], *CLO, line=(128, 154, 200), lw=1.7, marks=False)
    c.blob([(28, 62), (50, 54), (75, 52), (100, 54), (122, 62), (100, 69), (75, 71), (50, 69)], (255, 255, 255), (170, 192, 228), 1.2, n=10)
    c.blob([(32, 58), (38, 47), (54, 46), (64, 53), (56, 62), (40, 63)], (255, 236, 244), (176, 140, 176), 1.5, n=10)  # 베개
    q = [(66, 57), (84, 50), (106, 52), (122, 60), (127, 74), (112, 72), (99, 78), (86, 73), (73, 77), (65, 68)]
    c.poly(catmull(q, n=8), (190, 178, 240), (112, 100, 168), 1.7)
    c.line(curve((68, 60), (85, 54), (105, 56), (120, 63)), (232, 226, 255), 3.8)
    for x, y, r in ((78, 67, 3.6), (94, 63, 4.2), (110, 66, 3.6), (100, 71, 2.6), (86, 61, 2.4)):
        sparkle(c, x, y, r, (255, 240, 170))
    for x, y in ((40, 88), (108, 88)):
        c.ellipse(x, y, 4, 2.4, (252, 190, 200), None)
    for x in (62, 86):  # 잠든 구름 얼굴
        c.arc(x, 84, 4, 3, 20, 160, (112, 132, 178), 1.5)
    c.arc(74, 87, 3, 2.4, 20, 160, (112, 132, 178), 1.3)
    sparkle(c, 10, 52, 4, (255, 240, 170)); sparkle(c, 62, 24, 5, (255, 240, 170)); sparkle(c, 138, 42, 5, (255, 240, 170))
    return c.result()


# ---------------------------------------------------------------- 식탁 (120×96)


def cup(c, x, y, s, col, steam=True):
    c.arc(x + s * 0.95, y - s * 0.55, s * 0.42, s * 0.36, -90, 90, OL, s * 0.34); c.arc(x + s * 0.95, y - s * 0.55, s * 0.42, s * 0.36, -90, 90, col, s * 0.14)
    c.poly(catmull([(x - s, y - s * 1.1), (x - s * 0.86, y - s * 0.3), (x - s * 0.5, y), (x + s * 0.5, y), (x + s * 0.86, y - s * 0.3), (x + s, y - s * 1.1)], n=6), col, OL, 1.3)
    c.ellipse(x, y - s * 1.1, s, s * 0.3, (196, 128, 74), OL, 1.2)
    c.line([(x - s * 0.62, y - s * 0.7), (x - s * 0.5, y - s * 0.3)], (255, 255, 255), 1.3)
    if steam:
        for d in (-0.35, 0.35):
            c.line(curve((x + d * s, y - s * 1.7), (x + d * s + 1.6, y - s * 2.1), (x + d * s - 1.2, y - s * 2.6), (x + d * s + 0.6, y - s * 3)), (255, 255, 255, 190), 1.4)


def table_1():
    """그루터기 식탁과 도토리 접시."""
    c = Canvas(120, 96, 5, 3)
    shadow(c, 60, 88, 44, 6)
    c.poly(catmull([(22, 46), (24, 70), (14, 86), (30, 86), (42, 90), (60, 88), (78, 90), (92, 86), (106, 86), (96, 70), (98, 46)], n=8), D1, OL, 1.8)
    for x, y0, y1 in ((32, 56, 80), (42, 60, 84), (56, 58, 84), (70, 60, 84), (82, 56, 80), (90, 58, 76)):
        c.line(curve((x, y0), (x + 1.4, (y0 + y1) / 2), (x - 0.6, y1)), D3, 1.6)
    c.poly(catmull([(80, 54), (84, 72), (80, 86), (92, 82), (94, 68), (95, 52)], n=8), D3, None)
    c.ellipse(60, 44, 41, 14.5, (238, 202, 148), OL, 1.8)
    for q in (0.8, 0.58, 0.34):
        c.arc(60, 44, 41 * q, 14.5 * q, 0, 360, (204, 156, 102), 1.1)
    c.arc(60, 44, 37, 12, 190, 262, (255, 232, 190), 1.8)
    c.ellipse(60, 41, 22, 6.6, (250, 250, 240), OL, 1.5); c.ellipse(60, 40.4, 16, 4.2, (226, 232, 214), None)
    for x, y, a in ((50, 35, -14), (69, 35, 14), (60, 30, 2)):
        acorn(c, x, y, 7.6, a)
    shroom(c, 18, 90, 13); shroom(c, 27, 92, 9, (250, 196, 96))
    grass_tuft(c, 100, 92, 10, 10, 0.9, n=5)
    return c.result()


def table_2():
    """찻주전자와 잔이 놓인 둥근 찻상."""
    c = Canvas(120, 96, 5, 3)
    shadow(c, 60, 90, 40, 5)
    for x, s in ((34, -1), (86, 1)):
        c.poly(catmull([(x - 4, 54), (x + s * 3 - 4, 70), (x + s * 7 - 5, 90), (x + s * 7 + 4, 90), (x + s * 3 + 4, 70), (x + 4, 54)], n=6), W1, OL, 1.6)
    c.poly(rrect_pts(54, 56, 66, 88, 4), W3, OL, 1.5)
    # 식탁보
    p = [(18, 48)] + [(18 + 84 * i / 12, 66 + (4 if i % 2 else -1) - 2 * math.sin(math.pi * i / 12) + 4 * math.sin(math.pi * i / 12)) for i in range(13)] + [(102, 48)]
    c.poly(catmull(p, n=6), (255, 250, 240), OL, 1.7)
    for i in range(1, 12):
        x = 18 + 84 * i / 12
        c.line([(x, 57), (x, 64)], (248, 170, 176) if i % 2 else (232, 218, 200), 1.8 if i % 2 else 1)
    c.ellipse(60, 47, 43, 13, (255, 252, 246), OL, 1.7)
    c.arc(60, 47, 36, 10, 0, 360, (248, 170, 176), 1.5)
    # 주전자
    P, PL, PD = (142, 192, 220), (206, 232, 244), (104, 152, 190)
    c.arc(38, 33, 9, 8.6, 90, 270, OL, 4.2); c.arc(38, 33, 9, 8.6, 90, 270, P, 1.9)
    c.poly(catmull([(62, 38), (72, 33), (75, 25), (79, 26), (77, 38), (64, 44)], n=6), P, OL, 1.4)
    c.ellipse(51, 34, 16, 13, P, OL, 1.7)
    c.poly(ellipse_pts(57, 38, 9, 7.6), PD, None); c.ellipse(49, 33, 11.6, 9.6, P, None)
    c.ellipse(45, 28.6, 5, 3, PL, None, angle=-28)
    c.ellipse(51, 22.6, 8.6, 2.8, PL, OL, 1.4); c.ellipse(51, 18.6, 2.6, 2.4, (250, 190, 200), OL, 1.2)
    flower(c, 51, 36, 5, (255, 250, 244), (250, 196, 96))
    cup(c, 85, 50, 7, (255, 236, 226))
    c.ellipse(66, 52, 8, 3, (255, 250, 240), OL, 1.2)
    for x, y in ((63, 50.4), (69, 50.6), (66, 48)):
        c.ellipse(x, y, 3.4, 2, (246, 208, 142), OL, 1.0)
    return c.result()


def table_3():
    """쌀과자 잔칫상: 쌀과자 탑과 딸기 케이크, 깃발."""
    c = Canvas(120, 96, 5, 3)
    shadow(c, 60, 91, 50, 5)
    for x in (18, 102):
        c.poly(rrect_pts(x - 5, 56, x + 5, 91, 3), D1, OL, 1.6); c.line([(x - 1.6, 62), (x - 1.6, 88)], D2, 1.8)
    p = [(8, 50)] + [(8 + 104 * i / 8, 72 + (0 if i % 2 else -9)) for i in range(9)] + [(112, 50)]
    c.poly(p, (246, 132, 122), OL, 1.7)
    for i in range(8):
        x = 8 + 104 * (i + 0.5) / 8
        c.line([(x - 5, 63), (x + 5, 63)], (255, 240, 220), 1.6)
        heart(c, x, 57, 2.6, (255, 240, 220), None)
    c.poly(rrect_pts(5, 45, 115, 53, 3.6), W2, OL, 1.7); c.line([(10, 47.4), (110, 47.4)], (255, 234, 196), 1.4)
    # 쌀과자 탑
    c.ellipse(34, 45, 20, 3.6, (250, 250, 242), OL, 1.4)
    for i, (dx, w) in enumerate(((0, 14), (-1, 13.4), (1, 12.8), (0, 12.2), (-0.6, 11.4))):
        y = 41.4 - i * 5
        c.poly(rrect_pts(34 + dx - w, y - 2.6, 34 + dx + w, y + 2.6, 2.6), (240, 206, 142), OL, 1.3)
        c.line([(34 + dx - w + 3, y - 1), (34 + dx + w - 5, y - 1)], (255, 238, 196), 1.2)
    rice_cracker(c, 34, 11, 9, width=1.4)
    # 딸기 케이크
    c.ellipse(79, 45, 21, 3.6, (250, 250, 242), OL, 1.4)
    c.poly(rrect_pts(63, 27, 95, 44, 3), (255, 228, 176), OL, 1.6)
    c.poly([(64, 35), (94, 35), (94, 38), (64, 38)], (246, 150, 158), None)
    d = [(62, 26), (66, 21), (79, 19.6), (92, 21), (96, 26), (95, 31), (91, 30), (88, 34), (84, 30), (79, 33), (74, 30), (70, 34), (66, 30), (63, 31)]
    c.poly(catmull(d, n=6), (255, 252, 246), OL, 1.4)
    for x, y in ((69, 20), (89, 20), (79, 17.6)):
        c.blob([(x - 4, y - 2.4), (x, y - 4), (x + 4, y - 2.4), (x + 1.8, y + 3), (x, y + 4), (x - 1.8, y + 3)], (236, 84, 82), OL, 1.1, n=6)
        c.poly([(x - 3, y - 3.4), (x, y - 2), (x + 3, y - 3.4), (x, y - 5.4)], (126, 184, 88), None)
        c.dot(x - 1.4, y - 0.4, 0.5, (255, 230, 180)); c.dot(x + 1.4, y + 0.6, 0.5, (255, 230, 180))
    c.line([(79, 13), (79, 5)], (142, 190, 226), 1.8); glow(c, 79, 2.6, 3, 3, (255, 226, 120), 190, 1.4)
    c.blob([(79, 0.6), (80.8, 3.4), (79, 5.4), (77.2, 3.4)], (255, 190, 80), None, n=6)
    cup(c, 106, 45, 5.4, (190, 222, 170), False)
    return c.result()


# ---------------------------------------------------------------- 깔개 (214×68)


def _mat(c, pts_fn, cols):
    for q, col, ln in cols:
        c.poly(pts_fn(q), col, ln, 1.5 if ln else 0)


def rug_1():
    """커다란 나뭇잎 깔개."""
    c = Canvas(214, 68, 5, 2)
    shadow(c, 107, 40, 96, 22, 60)
    p = [(8, 36), (30, 18), (68, 8), (112, 6), (156, 12), (186, 24), (198, 34), (184, 46), (152, 57), (110, 62), (66, 59), (30, 50)]
    c.poly(catmull([(x, y + 2.6) for x, y in p], n=8), (92, 134, 66), OL, 1.7)
    c.poly(catmull(p, n=8), (156, 198, 102), OL, 1.6)
    c.poly(catmull([(20, 34), (46, 18), (90, 10), (140, 13), (184, 30), (140, 30), (90, 31)], n=8), (178, 214, 120), None)
    c.line(curve((8, 36), (60, 34), (120, 33.6), (197, 34)), (108, 152, 72), 2.6)
    c.line(curve((197, 34), (204, 32), (210, 27)), OL, 4.4); c.line(curve((197, 34), (204, 32), (210, 27)), (132, 176, 86), 2.2)
    for i in range(6):
        x = 36 + i * 26
        for s, y in ((-1, 14), (1, 54)):
            yy = y + (abs(i - 2.6) * 2.2) * -s * -1
            yy = 34 + (yy - 34) * (0.62 if i in (0, 5) else 0.9)
            c.line(curve((x, 34.4), (x + 6, 34 + (yy - 34) * 0.55), (x + 14, yy)), (118, 164, 78), 1.6)
    for x, y in ((60, 48), (134, 20)):  # 이슬
        c.ellipse(x, y, 4.6, 2.6, (226, 244, 220), (126, 170, 96), 0.9); c.ellipse(x - 1.4, y - 0.7, 1.4, 0.8, (255, 255, 255), None)
    return c.result()


def _oval(c, q):
    return ellipse_pts(107, 34, 96 * q, 27 * q, n=96)


def rug_2():
    """코바늘로 뜬 줄무늬 둥근 깔개."""
    c = Canvas(214, 68, 5, 2)
    shadow(c, 107, 40, 98, 25, 60)
    for i in range(44):  # 술
        a = 2 * math.pi * i / 44
        x, y = 107 + 98 * math.cos(a), 34 + 28 * math.sin(a)
        c.line([(x, y), (x + 5.6 * math.cos(a), y + 3 * math.sin(a) + 1)], OL, 3.4)
        c.line([(x, y), (x + 5.2 * math.cos(a), y + 2.8 * math.sin(a) + 1)], (255, 240, 212), 1.8)
    c.poly([(x, y + 2.4) for x, y in _oval(c, 1.03)], (170, 104, 88), OL, 1.6)
    PAL = [(238, 134, 116), (255, 238, 206), (250, 196, 110), (255, 238, 206), (150, 196, 158), (255, 238, 206), (238, 134, 116)]
    for i, col in enumerate(PAL):
        q = 1.03 - i * 0.145
        c.poly(_oval(c, q), col, OL if i == 0 else mix(col, OL, 0.3), 1.5 if i == 0 else 0.9)
        n = int(64 * q)
        for j in range(n):  # 뜨개 코
            a = 2 * math.pi * (j + 0.5 * (i % 2)) / n
            r = q - 0.07
            x, y = 107 + 96 * r * math.cos(a), 34 + 27 * r * math.sin(a)
            c.line([(x - 1.6, y - 0.8), (x + 1.6, y + 0.8)], mix(col, OL, 0.24), 0.9)
    return c.result()


def rug_3():
    """무지개 깔개: 반달 무지개와 구름 술."""
    c = Canvas(214, 68, 5, 2)
    shadow(c, 107, 44, 98, 20, 60)
    half = lambda q, dy=0.0: [(107 + 98 * q * math.cos(a), 56 - 48 * q * math.sin(a) + dy) for a in np.linspace(0, math.pi, 60)]
    c.poly(half(1.0, 3), (150, 110, 150), OL, 1.7)
    for i, col in enumerate(RB):
        q = 1.0 - i * 0.13
        c.poly(half(q), mix(col, (255, 255, 255), 0.12), OL if i == 0 else mix(col, OL, 0.25), 1.6 if i == 0 else 0.9)
        for a in np.linspace(0.05, math.pi - 0.05, int(46 * q)):
            r = q - 0.065
            x, y = 107 + 98 * r * math.cos(a), 56 - 48 * r * math.sin(a)
            c.line([(x, y - 1), (x, y + 1)], mix(col, (255, 255, 255), 0.6), 0.9)
    q = 1.0 - len(RB) * 0.13
    c.poly(half(q), (255, 252, 244), mix(RB[-1], OL, 0.25), 0.9)
    foliage(c, [(x, 59, r) for x, r in ((16, 6), (28, 7), (40, 6.4), (174, 6.4), (186, 7), (198, 6))], (240, 247, 255), (255, 255, 255), (206, 222, 244), line=(130, 156, 200), lw=1.4, marks=False)
    c.line([(46, 57), (168, 57)], OL, 1.6)
    return c.result()


# ---------------------------------------------------------------- 조명 (천장에서 내려옴, 96×112)


def rope(c, x, y0, y1, w=2.6):
    c.line([(x, y0), (x, y1)], OL, w); c.line([(x, y0), (x, y1)], (214, 176, 122), w * 0.45)


def lamp_1():
    """천장에 매단 등불."""
    c = Canvas(96, 112, 5, 3)
    rope(c, 48, 0, 34)
    glow(c, 48, 68, 28, 28, (255, 226, 130), 140, 6.5)
    M, ML = (120, 104, 128), (170, 154, 176)
    c.arc(48, 42, 9, 9, 180, 360, OL, 4); c.arc(48, 42, 9, 9, 180, 360, ML, 1.7)
    c.poly(catmull([(28, 52), (36, 43), (48, 38), (60, 43), (68, 52)], closed=False, n=8), M, OL, 1.7)
    c.poly(rrect_pts(25, 50, 71, 56, 2.6), ML, OL, 1.6)
    c.poly(catmull([(31, 56), (28, 70), (32, 84), (64, 84), (68, 70), (65, 56)], n=8), (255, 232, 146), OL, 1.8)
    c.ellipse(48, 72, 13, 12, (255, 248, 206), None)
    c.blob([(48, 58), (54, 68), (52, 78), (44, 78), (42, 68)], (252, 170, 72), None, n=8); c.blob([(48, 66), (51, 73), (48, 78), (45, 73)], (255, 240, 170), None, n=8)
    for x in (39, 57):
        c.line([(x, 57), (x, 83)], (150, 118, 90), 1.3)
    c.line([(33, 62), (32.4, 74)], (255, 255, 246), 2.0)
    c.poly(rrect_pts(27, 83, 69, 90, 2.6), M, OL, 1.6); c.line([(31, 85.4), (65, 85.4)], ML, 1.4)
    c.poly(rrect_pts(36, 90, 60, 94, 2), ML, OL, 1.4)
    return c.result()


def lamp_2():
    """빛나는 버섯 등과 덩굴."""
    c = Canvas(96, 112, 5, 3)
    glow(c, 48, 60, 30, 26, (170, 244, 214), 130, 6)
    c.line(curve((48, -2), (45, 12), (50, 24), (48, 36)), OL, 4.4); c.line(curve((48, -2), (45, 12), (50, 24), (48, 36)), (130, 176, 88), 2.2)
    for x, y, a in ((42, 9, 200), (54, 16, -20), (43, 25, 205)):
        leaf(c, x, y, 6, a, (150, 200, 100), (92, 140, 62))
    for x, y, s in ((20, 92, 0), (76, 84, 1)):  # 작은 버섯 둘
        c.line(curve((48, 40), (48 + (x - 48) * 0.7, 48), (x, y - 26)), OL, 3.4); c.line(curve((48, 40), (48 + (x - 48) * 0.7, 48), (x, y - 26)), (130, 176, 88), 1.6)
        c.poly(rrect_pts(x - 4, y - 15, x + 4, y - 3, 3.6), (255, 250, 222), OL, 1.4)
        c.blob([(x - 13, y - 13), (x - 9, y - 24), (x, y - 28), (x + 9, y - 24), (x + 13, y - 13), (x, y - 10)], (252, 176, 120) if s else (180, 164, 236), OL, 1.6, n=8)
        c.dot(x - 4, y - 19, 2.2, (255, 246, 220)); c.dot(x + 5, y - 17, 1.7, (255, 246, 220))
    c.poly(rrect_pts(40, 58, 56, 84, 7), (255, 252, 226), OL, 1.7); c.ellipse(48, 72, 5.4, 8, (255, 255, 246), None)
    c.blob([(18, 60), (24, 42), (48, 33), (72, 42), (78, 60), (62, 64), (48, 65), (34, 64)], (112, 210, 190), OL, 1.8, n=10)
    c.blob([(25, 52), (34, 41), (50, 37), (44, 44), (34, 49)], (178, 240, 222), None, n=8)
    for x, y, r in ((40, 49, 4.4), (58, 46, 3.8), (66, 55, 2.8), (30, 56, 2.8), (50, 58, 2.6)):
        c.ellipse(x, y, r, r * 0.8, (240, 255, 244), None)
    for x, y in ((8, 66), (88, 52), (62, 100), (30, 102)):
        sparkle(c, x, y, 3.8, (232, 255, 226))
    return c.result()


def lamp_3():
    """달과 별이 매달린 모빌."""
    c = Canvas(96, 112, 5, 3)
    rope(c, 48, 0, 22)
    glow(c, 48, 62, 26, 26, (255, 238, 160), 100, 7)
    c.line(curve((10, 34), (28, 23), (48, 21), (68, 23), (86, 34)), OL, 5); c.line(curve((10, 34), (28, 23), (48, 21), (68, 23), (86, 34)), W1, 2.6)
    c.dot(48, 21, 4.4, OL); c.dot(48, 21, 3, (250, 200, 100))
    for x, y0, y1 in ((12, 33, 56), (30, 25, 76), (48, 23, 46), (66, 25, 80), (84, 33, 54)):
        c.line([(x, y0), (x, y1)], (150, 118, 90), 1.1)
    starbloom(c, 12, 62, 9, (255, 206, 214)); starbloom(c, 84, 60, 9, (176, 214, 250))
    starbloom(c, 30, 84, 10.6, (255, 230, 120)); starbloom(c, 66, 88, 10.6, (200, 186, 246))
    a = np.linspace(0.8, 5.5, 40)
    c.poly([(47 + 15 * math.cos(t), 60 + 15 * math.sin(t)) for t in a] + [(53 + 11 * math.cos(t), 58.4 + 11 * math.sin(t)) for t in np.linspace(5.2, 1.1, 40)], (255, 226, 126), (176, 126, 64), 1.6)
    c.arc(47, 60, 11.8, 11.8, 140, 225, (255, 248, 204), 2.0)
    c.arc(38.6, 62, 2.2, 1.6, 20, 160, (150, 104, 60), 1.1)
    for x, y in ((48, 96), (20, 44), (76, 44), (4, 84), (92, 86)):
        sparkle(c, x, y, 3.4, (255, 250, 214))
    return c.result()


def lamp_4():
    """반딧불 유리등: 뚜껑이 살짝 열린 유리병. 날아다니는 반딧불이는 fly_*로 따로 그려 화면에서 움직인다."""
    c = Canvas(96, 112, 5, 3)
    rope(c, 48, 0, 24)
    glow(c, 48, 72, 30, 28, (255, 240, 140), 120, 7)
    c.arc(48, 49, 21.5, 27, 180, 360, OL, 4.2); c.arc(48, 49, 21.5, 27, 180, 360, (232, 192, 120), 1.9)  # 철사 손잡이
    body = catmull([(28, 48), (24, 58), (23, 76), (26, 94), (34, 101), (48, 102), (62, 101), (70, 94), (73, 76), (72, 58), (68, 48)], n=10)
    c.poly(body, (226, 244, 226, 178), None)
    glow(c, 48, 82, 17, 14, (255, 236, 120), 210, 5)
    # 병 바닥의 이끼와 꽃
    c.blob([(27, 92), (34, 87), (42, 90), (50, 85), (58, 89), (69, 91), (66, 98), (48, 101), (31, 98)], (150, 196, 98), OL, 1.4, n=8)
    c.blob([(33, 92), (42, 93), (50, 89), (58, 92), (52, 95), (38, 96)], (184, 220, 128), None, n=8)
    leaf(c, 60, 89, 8, -70, (170, 212, 112), (92, 140, 62)); leaf(c, 57, 90, 6, -120, (150, 200, 100), (92, 140, 62))
    c.line(curve((38, 91), (36, 84), (38, 77)), OL, 2.6); c.line(curve((38, 91), (36, 84), (38, 77)), (130, 176, 88), 1.2)
    starbloom(c, 38, 75, 6.2, (255, 206, 214))
    for x, y, r in ((55, 70, 2.6), (46, 62, 2.1), (62, 79, 1.9)):  # 병 속에 남은 빛
        glow(c, x, y, r * 2.6, r * 2.6, (255, 246, 150), 220, 2); c.dot(x, y, r * 0.72, (255, 255, 226))
    c.poly(body, None, OL, 2.0)
    c.line(curve((30, 58), (28.6, 72), (30.6, 88)), (255, 255, 255, 215), 2.8); c.line(curve((66.6, 60), (67.4, 68), (67, 74)), (255, 255, 255, 170), 1.8)
    # 목의 리본과 비스듬히 열린 코르크
    c.poly(rrect_pts(28, 42, 68, 50, 3), (236, 250, 240, 230), OL, 1.7)
    c.poly(rrect_pts(27, 47, 69, 53, 2.6), (244, 150, 132), OL, 1.6); c.line([(31, 49), (64, 49)], (255, 202, 188), 1.3)
    for s in (-1, 1):
        c.blob([(48, 50), (48 + s * 7, 45), (48 + s * 12, 48), (48 + s * 11, 55), (48 + s * 5, 54)], (244, 150, 132), OL, 1.5, n=8)
    c.ellipse(48, 50.4, 3.2, 3.4, (255, 202, 188), OL, 1.4)
    k = math.radians(-14)
    q = [(48 + (x - 48) * math.cos(k) - (y - 38) * math.sin(k), 38 + (x - 48) * math.sin(k) + (y - 38) * math.cos(k)) for x, y in rrect_pts(33, 30, 63, 39, 3)]
    c.poly(q, (222, 172, 114), OL, 1.7)
    for x, y in ((41, 36.4), (49, 34.6), (55, 32.6)):
        c.dot(x, y, 1.0, (180, 128, 80))
    return c.result()


def fly(k: int) -> Image.Image:
    """반딧불이(오른쪽을 봄). 날개를 올림(0)·펼침(1)·내림(2) 세 장."""
    c = Canvas(28, 28, 8, 3)
    glow(c, 9.5, 17, 6, 5.4, (255, 240, 120), 235, 2)
    up = (-1, -0.36, 0.86)[k]  # 날개 끝 높이
    def wing(x, l, a):
        tip = (x - 5.2 + abs(up), 13 + l * up)
        c.blob([(x, 13.6), (x + 1.2, 13 + (tip[1] - 13) * 0.55), (tip[0] + 1.8, tip[1] - 0.8), (tip[0] - 1.6, tip[1] + 0.8), (x - 4.6, 13 + (tip[1] - 13) * 0.42)], (238, 250, 255, a), OL, 0.9, n=8)

    wing(16.4, 8.6, 255)  # 먼 날개는 몸 뒤
    c.blob([(4.6, 17.4), (7, 13.6), (12, 13), (13.4, 16.6), (11.6, 20), (7, 20.4)], (255, 244, 130), OL, 1.1, n=10)  # 빛나는 꽁무니
    c.ellipse(8.4, 16, 2.0, 1.4, (255, 255, 224), None)
    c.blob([(11.6, 13.4), (16, 11.8), (18.4, 14.6), (16.6, 18.4), (12.2, 19.2)], (150, 104, 76), OL, 1.1, n=10)
    wing(13.8, 9.6, 255)  # 가까운 날개는 몸 앞
    c.ellipse(20, 14.6, 4.0, 3.9, (116, 78, 62), OL, 1.1)
    c.dot(21.4, 13.9, 1.15, (255, 255, 255)); c.dot(21.7, 14.1, 0.7, (40, 26, 20))
    c.ellipse(20.2, 16.4, 1.0, 0.6, (244, 158, 138), None)
    c.line(curve((20.6, 11), (21.6, 8.4), (24, 7.6), n=6), OL, 0.9); c.line(curve((22, 11.4), (23.8, 9.8), (25.8, 10), n=6), OL, 0.9)
    return c.result()


def fly_glow() -> Image.Image:
    """둥글게 번지는 빛. 크기와 세기는 화면에서 바꾼다."""
    n = 240
    y, x = np.mgrid[:n, :n]
    r = np.clip(np.hypot(x - n / 2 + 0.5, y - n / 2 + 0.5) / (n / 2), 0, 1)
    a = np.zeros((n, n, 4), np.uint8)
    a[..., :3] = (255, 238, 130)
    a[..., 3] = (255 * (0.55 * (1 - r) ** 2 + 0.45 * np.exp(-(r * 3.4) ** 2) * (1 - r))).astype(np.uint8)
    return Image.fromarray(a)


# ---------------------------------------------------------------- 창문 (104×104)


def _pane(draw_view, frame_col=W1, light=W2) -> Image.Image:
    c = Canvas(104, 104, 5, 3)
    V = Canvas(104, 104, 5, 3)
    draw_view(V)
    m = Image.new("L", c.img.size, 0)
    ImageDraw.Draw(m).ellipse([*c.P(14, 12), *c.P(90, 88)], fill=255)
    c.ellipse(52, 50, 47, 47, frame_col, OL, 2.0)
    c.arc(52, 50, 42.6, 42.6, 150, 300, light, 3.0); c.arc(52, 50, 42.6, 42.6, -20, 100, mix(frame_col, D3, 0.4), 3.0)
    for i in range(8):
        a = i * math.pi / 4 + 0.39
        c.line([(52 + 38.6 * math.cos(a), 50 + 38.6 * math.sin(a)), (52 + 45.6 * math.cos(a), 50 + 45.6 * math.sin(a))], mix(frame_col, OL, 0.55), 1.2)
    out = Image.new("RGBA", c.img.size, (0, 0, 0, 0)); out.paste(V.img, (0, 0), m)
    c.img.alpha_composite(out); c.d = ImageDraw.Draw(c.img)
    c.arc(52, 50, 38, 38, 0, 360, OL, 1.8)
    for a, b in (((52, 12), (52, 88)), ((14, 50), (90, 50))):
        c.line([a, b], OL, 5.6); c.line([a, b], frame_col, 2.8)
    c.line([(24, 30), (34, 20)], (255, 255, 255, 170), 3.0); c.line([(27, 37), (44, 20)], (255, 255, 255, 120), 1.6)
    return c, frame_col


def _sill(c, col=W1):
    plank(c, 6, 88, 98, 97, 3, col)


def _sky(V, top, bot):
    t = np.linspace(0, 1, V.img.height)[:, None, None]
    arr = np.array(top, float) + (np.array(bot, float) - np.array(top, float)) * t
    V.img.paste(Image.fromarray(np.broadcast_to(arr, (V.img.height, V.img.width, 3)).astype(np.uint8)))
    V.d = ImageDraw.Draw(V.img)


CL = ((244, 249, 255), (255, 255, 255), (214, 228, 246))


def window_1():
    """낮의 풀밭이 보이는 둥근 창."""
    def view(V):
        _sky(V, (142, 206, 244), (232, 246, 250))
        V.dot(74, 28, 8.4, (255, 226, 120)); V.dot(74, 28, 6.4, (255, 242, 176))
        foliage(V, [(26, 32, 5.4), (34, 29, 7), (42, 32, 5.4)], *CL, line=(164, 194, 226), lw=1.0, marks=False)
        V.poly([(0, 104)] + [(x, 62 + 5 * math.sin(x / 13)) for x in range(0, 105, 3)] + [(104, 104)], (168, 208, 116), (120, 164, 80), 1.2)
        V.poly([(0, 104)] + [(x, 74 + 4 * math.sin(x / 17 + 2)) for x in range(0, 105, 3)] + [(104, 104)], (142, 190, 92), (104, 150, 68), 1.2)
        foliage(V, [(30, 56, 6), (37, 53, 7), (43, 57, 6)], (120, 172, 84), (170, 210, 116), (90, 136, 66), lw=1.1, marks=False)
        for x, y in ((62, 76), (72, 80), (34, 80)):
            flower(V, x, y, 3.4, (255, 252, 244))
    c, col = _pane(view)
    _sill(c)
    c.poly([(20, 76), (34, 76), (32, 89), (22, 89)], (222, 132, 92), OL, 1.4)
    bloom(c, 22, 70, 5, (250, 146, 146), (255, 236, 170)); bloom(c, 32, 71, 5, (255, 224, 128), (240, 160, 80)); bloom(c, 27, 64, 5.4, (255, 250, 244), (246, 200, 84))
    return c.result()


def window_2():
    """눈 내리는 밤이 보이는 창과 털실 커튼."""
    def view(V):
        _sky(V, (64, 86, 146), (156, 176, 222))
        V.dot(70, 30, 8, (255, 244, 200)); V.dot(73.4, 28, 6.6, (88, 108, 166))
        V.poly([(0, 104)] + [(x, 66 + 5 * math.sin(x / 15 + 1)) for x in range(0, 105, 3)] + [(104, 104)], (236, 244, 255), (170, 190, 226), 1.2)
        for x, s in ((30, 1.0), (72, 0.8)):
            for j in range(3):
                y = 66 - j * 8 * s
                V.poly([(x, y - 13 * s), (x + (10 - j * 2.4) * s, y), (x - (10 - j * 2.4) * s, y)], (98, 146, 150), (58, 92, 112), 1.0)
                V.line([(x - (6 - j * 1.6) * s, y - 4 * s), (x, y - 11 * s)], (240, 248, 255), 1.6)
        rnd = random.Random(4)
        for _ in range(26):
            V.dot(rnd.uniform(14, 90), rnd.uniform(14, 86), rnd.uniform(0.8, 1.9), (255, 255, 255))
        flake(V, 48, 32, 4.4, (240, 248, 255)); flake(V, 26, 44, 3.4, (240, 248, 255)); flake(V, 80, 54, 3.6, (240, 248, 255))
    c, col = _pane(view, (196, 144, 106), (232, 188, 146))
    _sill(c, (196, 144, 106))
    c.blob([(8, 90), (22, 84), (40, 87), (58, 84.6), (80, 87), (96, 88), (92, 92), (12, 92)], (255, 255, 255), (170, 190, 226), 1.2, n=8)
    for s in (-1, 1):  # 커튼
        X = lambda v: 52 + s * v
        q = [(X(4), 4), (X(26), 4), (X(48), 7), (X(50), 40), (X(47), 74), (X(37), 76), (X(36), 52), (X(26), 26)]
        c.poly(catmull(q, n=8), (232, 110, 104), OL, 1.7)
        c.line(curve((X(38), 10), (X(43), 36), (X(42), 70)), (196, 76, 80), 1.6); c.line(curve((X(24), 9), (X(38), 26), (X(41), 48)), (252, 160, 146), 1.8)
        c.poly(rrect_pts(min(X(34), X(50)), 52, max(X(34), X(50)), 57, 2), (255, 232, 176), OL, 1.2)
    c.line([(2, 4), (102, 4)], OL, 5); c.line([(3, 4), (101, 4)], W2, 2.4)
    return c.result()


def window_3():
    """무지개 색유리 창."""
    def view(V):
        _sky(V, (196, 228, 250), (255, 246, 224))
        for i, col in enumerate(RB):
            V.ellipse(52, 74, 46 - i * 6, 46 - i * 6, mix(col, (255, 255, 255), 0.14), (120, 90, 110), 1.3)
        V.ellipse(52, 74, 46 - len(RB) * 6, 46 - len(RB) * 6, (255, 250, 232), (120, 90, 110), 1.3)
        for i in range(9):
            a = math.pi * (1 + i / 8)
            V.line([(52 + 9 * math.cos(a), 74 + 9 * math.sin(a)), (52 + 70 * math.cos(a), 74 + 70 * math.sin(a))], (120, 90, 110), 1.1)
        V.poly([(0, 72), (104, 72), (104, 104), (0, 104)], (176, 220, 160), (120, 90, 110), 1.4)
        for i in range(8):
            V.line([(8 + i * 13, 72), (2 + i * 14.6, 96)], (120, 90, 110), 1.1)
    c = Canvas(104, 104, 5, 3)
    d, _ = _pane(view, (214, 178, 226), (244, 224, 250))
    c.img.alpha_composite(d.img); c.d = ImageDraw.Draw(c.img)
    _sill(c, (214, 178, 226))
    for i in range(8):
        a = i * math.pi / 4
        x, y = 52 + 42.4 * math.cos(a), 50 + 42.4 * math.sin(a)
        c.dot(x, y, 3.6, OL); c.dot(x, y, 2.6, RB[i % len(RB)]); c.dot(x - 0.8, y - 0.9, 0.8, (255, 255, 255))
    sparkle(c, 88, 16, 6, (255, 250, 214)); sparkle(c, 14, 24, 4.4, (255, 250, 214))
    return c.result()


# ---------------------------------------------------------------- 선반 (112×92)


def bracket(c, x, y, s, h=14, col=D1):
    c.poly(catmull([(x, y), (x, y + h), (x + s * 3, y + h * 0.86), (x + s * 12, y + 2), (x + s * 12, y)], n=6), col, OL, 1.4)


def jar(c, x, y, w, h, body, lid=W1):
    c.poly(rrect_pts(x - w, y - h, x + w, y, 4), body, OL, 1.5)
    c.line([(x - w + 3, y - h + 5), (x - w + 3, y - 5)], (255, 255, 255), 1.8)
    c.poly(rrect_pts(x - w - 0.6, y - h - 4, x + w + 0.6, y - h + 1.6, 1.8), lid, OL, 1.4)


def shelf_1():
    """도토리와 버섯을 올린 나무 선반."""
    c = Canvas(112, 92, 5, 3)
    for y, x0, x1 in ((40, 8, 104), (78, 8, 104)):
        h = 14 if y < 60 else 7
        bracket(c, 20, y + 5, 1, h); bracket(c, 92, y + 5, -1, h)
        plank(c, x0, y, x1, y + 7, 2.4)
    jar(c, 26, 40, 11, 22, (232, 242, 236))
    for x, y in ((21, 35), (31, 35), (26, 28), (20, 26), (32, 27)):
        acorn(c, x, y, 4.6, (x - 26) * 3)
    c.line([(18, 22), (18, 34)], (255, 255, 255), 1.6)
    for x, y, a in ((50, 32, -16), (62, 33, 12), (56, 25, 0)):
        acorn(c, x, y, 7, a)
    shroom(c, 86, 40, 20); shroom(c, 97, 40, 12, (250, 196, 96))
    c.poly(catmull([(16, 58), (14, 70), (18, 78), (40, 78), (44, 70), (42, 58)], n=6), (226, 176, 116), OL, 1.6)  # 바구니
    for y in (63, 68, 73):
        c.line([(17, y), (41, y)], (178, 126, 78), 1.0)
    for x in (22, 29, 36):
        c.line([(x, 60), (x, 76)], (178, 126, 78), 1.0)
    for x, y, col in ((21, 56, (232, 92, 84)), (30, 54, (240, 116, 92)), (38, 56, (232, 92, 84))):
        c.ellipse(x, y, 5, 4.8, col, OL, 1.2); c.dot(x - 1.4, y - 1.6, 1, (255, 220, 206))
    c.poly(rrect_pts(14, 57, 44, 62, 2), W2, OL, 1.4)
    rice_cracker(c, 62, 69, 9.4, width=1.4); rice_cracker(c, 77, 70, 8.4, width=1.4)
    c.poly([(90, 66), (100, 66), (98.6, 78), (91.4, 78)], (222, 132, 92), OL, 1.4); sprout(c, 95, 67, 14)
    return c.result()


def shelf_2():
    """그림책 선반."""
    c = Canvas(112, 92, 5, 3)
    c.poly(rrect_pts(6, 6, 106, 86, 5), D1, OL, 1.8)
    c.poly(rrect_pts(12, 12, 100, 80, 3), (112, 74, 52), OL, 1.4)
    c.line([(10, 8.8), (102, 8.8)], D2, 2)
    PAL = [(232, 110, 104), (250, 200, 104), (134, 184, 150), (128, 172, 214), (190, 160, 222), (250, 232, 200), (240, 150, 110)]
    rnd = random.Random(8)

    def book(x, base, w, h, col, lean=0.0):
        t = math.radians(lean)
        f = lambda u, v: (x + u * math.cos(t) + v * math.sin(t), base + u * math.sin(t) - v * math.cos(t))
        c.poly([f(0, 0), f(0, h), f(w, h), f(w, 0)], col, OL, 1.3)
        for v in (h * 0.2, h * 0.8):
            c.line([f(1.2, v), f(w - 1.2, v)], mix(col, (255, 250, 230), 0.65), 1.3)
        if w > 7:
            c.dot(*f(w / 2, h / 2), 1.7, mix(col, (255, 250, 230), 0.75))
    for base, seq in ((43, 7), (77, 5)):
        x = 15.0
        for i in range(seq):
            w, h = rnd.uniform(6, 9.6), rnd.uniform(19, 26)
            book(x, base, w, h, PAL[(i * 2 + (base > 50) * 3) % 7]); x += w + 0.4
        book(x + 2.4, base, 7, 23, PAL[(seq + 3) % 7], 14 if base < 50 else -0)
    plank(c, 11, 43, 101, 49, 1.6, D2, 1.4, False)
    # 위 칸 끝: 별 장식, 아래 칸 끝: 곰 인형 대신 작은 화분과 안경
    starbloom(c, 90, 34, 8.4)
    c.poly([(80, 64), (96, 64), (93.6, 77), (82.4, 77)], (142, 192, 220), OL, 1.4); c.line([(82, 67), (94, 67)], (206, 232, 244), 1.6)
    foliage(c, [(82, 60, 4.6), (94, 60, 4.6), (88, 56, 6)], (134, 188, 100), (186, 222, 132), (98, 148, 76), lw=1.2, marks=False)
    c.poly(rrect_pts(9, 77, 103, 86, 3), D2, OL, 1.6)
    return c.result()


def shelf_3():
    """꿀단지와 과일청이 줄지은 찬장."""
    c = Canvas(112, 92, 5, 3)
    c.poly(catmull([(6, 14), (30, 10), (56, 2), (82, 10), (106, 14)], closed=False, n=8) + [(106, 20), (6, 20)], W2, OL, 1.7)
    heart(c, 56, 12, 4.4, (240, 120, 110))
    c.poly(rrect_pts(8, 18, 104, 88, 4), W1, OL, 1.8)
    c.poly(rrect_pts(14, 23, 98, 82, 3), (178, 128, 84), OL, 1.3)
    for i in range(9):
        c.line([(14 + i * 10.4, 24), (14 + i * 10.4, 81)], (162, 114, 74), 1.0)

    def pot(x, y, s):
        c.blob([(x - s * 0.8, y - s * 1.5), (x - s * 1.1, y - s * 0.7), (x - s * 0.8, y), (x + s * 0.8, y), (x + s * 1.1, y - s * 0.7), (x + s * 0.8, y - s * 1.5)], (236, 172, 98), OL, 1.5, n=8)
        c.poly(catmull([(x - s, y - s * 1.7), (x - s * 0.5, y - s * 2), (x + s * 0.5, y - s * 2), (x + s, y - s * 1.7), (x + s * 0.8, y - s * 1.3), (x + s * 0.4, y - s * 0.8), (x, y - s * 1.3), (x - s * 0.4, y - s * 1.0), (x - s * 0.8, y - s * 1.3)], n=6), (255, 192, 66), (182, 108, 34), 1.2)
        c.poly(hexa(x, y - s * 0.55, s * 0.4), (255, 240, 200), OL, 0.9)
        c.line([(x - s * 0.6, y - s * 1.66), (x + s * 0.2, y - s * 1.76)], (255, 240, 176), 1.3)
    plank(c, 12, 50, 100, 56, 1.6, W2, 1.4, False)
    pot(28, 50, 10); pot(54, 50, 11.4)
    jar(c, 80, 50, 9, 17, (250, 150, 140), (255, 246, 226)); heart(c, 80, 42, 3.4, (255, 246, 226), None)
    jar(c, 24, 82, 8, 16, (190, 214, 120), (250, 200, 110)); jar(c, 43, 82, 8, 16, (178, 150, 224), (250, 200, 110)); jar(c, 62, 82, 8, 16, (255, 206, 110), (250, 200, 110))
    for x, col in ((24, (244, 252, 220)), (43, (236, 226, 255)), (62, (255, 246, 214))):
        c.dot(x, 74, 2.8, col)
    pot(85, 82, 9)
    c.poly(rrect_pts(5, 82, 107, 90, 3), W2, OL, 1.7); c.line([(9, 84.4), (103, 84.4)], (255, 234, 196), 1.4)
    bee(c, 98, 27, 5.6, -1)
    return c.result()


# ---------------------------------------------------------------- 벽 장식 (70×74)


def _nail(c, x, y, l, r, y2):
    c.line([(l, y2), (x, y), (r, y2)], (140, 104, 76), 1.4); c.dot(x, y, 2.2, OL); c.dot(x - 0.4, y - 0.5, 1.2, (222, 206, 190))


def frame_1():
    """네잎클로버를 눌러 말린 액자."""
    c = Canvas(70, 74, 5, 3)
    _nail(c, 35, 5, 18, 52, 16)
    c.poly(rrect_pts(7, 15, 63, 70, 4), W1, OL, 1.8); c.line([(11, 18), (59, 18)], W2, 2.2); c.line([(11, 67), (59, 67)], W3, 2)
    c.poly(rrect_pts(13, 21, 57, 64, 2), (255, 250, 234), OL, 1.4)
    clover(c, 35, 40, 11.5, 8, True, 1.2)
    for x, y in ((18, 26), (52, 26), (18, 59), (52, 59)):
        c.dot(x, y, 1.3, (244, 190, 120))
    return c.result()


def frame_2():
    """마멋 가족사진."""
    c = Canvas(70, 74, 5, 3)
    _nail(c, 35, 5, 18, 52, 14)
    G, GL = (240, 190, 96), (255, 230, 162)
    c.ellipse(35, 42, 32, 30, G, OL, 1.8); c.arc(35, 42, 28.6, 26.6, 150, 290, GL, 2.4)
    for i in range(16):
        a = i * math.pi / 8
        c.dot(35 + 28.4 * math.cos(a), 42 + 26.4 * math.sin(a), 1.3, (206, 146, 64))
    V = Canvas(70, 74, 5, 3)
    _sky(V, (176, 220, 246), (240, 248, 236))
    V.poly([(0, 74), (0, 56), (35, 50), (70, 56), (70, 74)], (160, 204, 112), (112, 156, 74), 1.2)
    for s, x, y, w in (("large", 45, 21, 27), ("medium", 24, 24, 23), ("small", 35, 38, 16)):
        im = Image.open(IMG / "marmot" / "3.0x" / f"{s}_{'victory' if s == 'small' else 'idle'}.png").convert("RGBA")
        im = im.crop(im.getbbox())
        V.paste(im, x - w / 2, y, w)
    m = Image.new("L", c.img.size, 0); ImageDraw.Draw(m).ellipse([*c.P(11, 20), *c.P(59, 64)], fill=255)
    out = Image.new("RGBA", c.img.size, (0, 0, 0, 0)); out.paste(V.img, (0, 0), m)
    c.img.alpha_composite(out); c.d = ImageDraw.Draw(c.img)
    c.arc(35, 42, 24, 22, 0, 360, OL, 1.7)
    heart(c, 35, 13.4, 5, (240, 110, 104))
    return c.result()


def frame_3():
    """새가 나오는 뻐꾸기시계."""
    c = Canvas(70, 74, 5, 3)
    for x, y in ((27, 71), (43, 67)):
        c.line([(x, 56), (x, y - 5)], (150, 118, 90), 1.2)
        c.blob([(x - 2.6, y - 4), (x, y - 7), (x + 2.6, y - 4), (x + 2, y + 1), (x, y + 3), (x - 2, y + 1)], (150, 104, 66), OL, 1.1, n=6)
    c.poly([(14, 26), (56, 26), (56, 58), (14, 58)], W1, OL, 1.7)
    c.poly([(47, 27), (55, 27), (55, 57), (47, 57)], W3, None)
    c.poly([(35, 3), (65, 28), (58, 32), (35, 13), (12, 32), (5, 28)], (226, 112, 96), OL, 1.7)
    c.line([(11, 27), (35, 7.4)], (255, 176, 150), 1.8)
    c.poly(rrect_pts(28, 15, 42, 28, 5), (104, 68, 48), OL, 1.4)
    c.ellipse(35, 23, 5.6, 4.8, (255, 218, 104), OL, 1.2); c.dot(36.8, 21.8, 0.9, (50, 34, 28)); c.poly([(39.4, 22.4), (44, 24), (39.4, 25.4)], (240, 140, 70), OL, 0.8)
    c.ellipse(35, 43, 11.6, 11.6, (255, 250, 236), OL, 1.5)
    for i in range(12):
        a = i * math.pi / 6
        c.dot(35 + 8.8 * math.cos(a), 43 + 8.8 * math.sin(a), 0.9 if i % 3 else 1.3, (150, 104, 70))
    c.line([(35, 43), (35, 36.4)], OL, 1.6); c.line([(35, 43), (40, 45.6)], (226, 112, 96), 1.6); c.dot(35, 43, 1.5, OL)
    leaf(c, 16, 58, 6, 150, (142, 190, 92), (92, 138, 62)); leaf(c, 54, 58, 6, 30, (142, 190, 92), (92, 138, 62)); leaf(c, 24, 59, 5, 170, (166, 208, 110), (92, 138, 62)); leaf(c, 46, 59, 5, 10, (166, 208, 110), (92, 138, 62))
    return c.result()


# ---------------------------------------------------------------- 화분 (66×92)


def pot(c, y, col, light, w=17, h=22):
    shadow(c, 33, y + h, w + 3, 3.4)
    c.poly([(33 - w, y + 3), (33 + w, y + 3), (33 + w * 0.74, y + h), (33 - w * 0.74, y + h)], col, OL, 1.6)
    c.poly([(33 + w * 0.4, y + 5), (33 + w * 0.86, y + 5), (33 + w * 0.66, y + h - 1.4), (33 + w * 0.34, y + h - 1.4)], mix(col, D3, 0.3), None)
    c.line([(33 - w * 0.66, y + 10), (33 - w * 0.54, y + h - 5)], light, 2.0)
    c.poly(rrect_pts(33 - w - 2.4, y - 2, 33 + w + 2.4, y + 5, 2.4), mix(col, light, 0.35), OL, 1.6)


def plant_1():
    """새싹 화분."""
    c = Canvas(66, 92, 5, 3)
    pot(c, 66, (226, 138, 98), (255, 196, 160))
    c.ellipse(33, 65, 16, 2.8, (124, 84, 58), None)
    sprout(c, 33, 66, 46); sprout(c, 23, 66, 22); sprout(c, 44, 66, 20)
    heart(c, 33, 80, 3.6, (255, 236, 214), None)
    return c.result()


def plant_2():
    """해바라기 화분."""
    c = Canvas(66, 92, 5, 3)
    pot(c, 68, (136, 186, 216), (214, 236, 248), 16, 20)
    for x0, x, y, r in ((37, 47, 38, 11), (30, 23, 22, 15.6)):
        for w, col in ((4, (70, 110, 50)), (2.2, (124, 172, 78))):
            c.line(curve((x0, 67), ((x0 + x) / 2 + 1.6, (67 + y) / 2), (x, y)), col, w)
    for x, y, sg in ((31, 56, -1), (37, 60, 1)):
        c.blob([(x, y), (x + sg * 7, y - 8), (x + sg * 17, y - 6), (x + sg * 11, y + 2)], (142, 190, 90), (72, 112, 50), 1.2, n=8)
        c.line([(x + sg * 2, y - 1), (x + sg * 12, y - 5)], (192, 224, 130), 0.9)
    for x, y, r in ((47, 38, 11), (23, 22, 15.6)):
        for ring, q, col in ((0, 1.0, (246, 178, 52)), (1, 0.9, (255, 212, 80))):
            for i in range(12):
                a = (i + ring * 0.5) * math.pi / 6
                c.ellipse(x + r * 0.7 * q * math.cos(a), y + r * 0.7 * q * math.sin(a), r * 0.36, r * 0.19, col, (190, 122, 40), 0.9, angle=math.degrees(a))
        c.dot(x, y, r * 0.5, OL); c.dot(x, y, r * 0.44, (156, 102, 60))
        for s in (-1, 1):  # 웃는 얼굴
            c.dot(x + s * r * 0.17, y - r * 0.06, r * 0.07, (56, 34, 26))
        c.arc(x, y + r * 0.04, r * 0.16, r * 0.14, 20, 160, (56, 34, 26), 0.9)
    c.ellipse(33, 67.4, 15, 2.2, (124, 84, 58), None)
    flower(c, 33, 80, 4.4, (255, 252, 244))
    return c.result()


def plant_3():
    """반짝이는 수정 화분."""
    c = Canvas(66, 92, 5, 3)
    glow(c, 33, 40, 19, 26, (190, 206, 255), 140, 4.6)
    A, B, P = (160, 204, 246), (190, 178, 246), (240, 184, 226)
    crystal(c, 22, 68, 40, -16, B); crystal(c, 45, 68, 38, 16, A); crystal(c, 33, 69, 58, 0, A)
    crystal(c, 17, 69, 22, -26, P); crystal(c, 50, 69, 22, 26, P); crystal(c, 28, 70, 22, -6, P); crystal(c, 40, 70, 18, 8, B)
    pot(c, 68, (150, 140, 200), (214, 206, 246), 17, 20)
    starbloom(c, 33, 81.4, 5)
    sparkle(c, 56, 20, 6, (255, 250, 214)); sparkle(c, 9, 34, 4.6, (255, 250, 214)); sparkle(c, 52, 46, 3.4, (255, 255, 255))
    return c.result()


# ---------------------------------------------------------------- 만들기

ITEM_H = {"bed": 104, "table": 96, "rug": 68, "lamp": 112, "window": 104, "shelf": 92, "frame": 74, "plant": 92}
SURF = ["dirt", "grass_edge", "rim"] + [f"{s}_{k}" for s in ("wall", "floor") for k in range(4)]
ITEMS = [f"{s}_{k}" for s in ITEM_H for k in (1, 2, 3)] + ["lamp_4"]
FX = ["fly_0", "fly_1", "fly_2", "fly_glow"]  # 반딧불 유리등에서 나와 날아다니는 것
MARMOTS = [f"marmots_{s}" for s in ("small", "medium", "large")]


def marmots(size: str) -> None:
    """먹은 마멋과 같은 자세 그림에서 배 숫자만 뺀 것. 엎드려 자는 그림도 여기서 나온다."""
    cells = _cells()
    for name in FRAMES:
        if name == "place":
            continue
        sq, belly = _place(cells[name])
        sq, _ = _shape(sq, size, belly)
        if size in TINT:
            sq = tint(sq, size)
        save(sq, f"m_{size}_{name}", FRAME_H, quality=86)


def job(name: str) -> str:
    if name == "fly_glow":
        save(fly_glow(), name, 80)
        return name
    if name in FX:
        save(fly(int(name[-1])), name, 28)
        return name
    kind, _, k = name.rpartition("_")
    if kind == "marmots":
        marmots(k)
    elif name == "dirt":
        save(dirt(), name, 960, (1, 2), 80)
    elif name == "grass_edge":
        save(grass_edge(), name, 46)
    elif name == "rim":
        save(rim(), name, RH)
    elif kind in ("wall", "floor"):
        save(globals()[kind](int(k)), name, RH, quality=84)
    else:
        save(globals()[name](), name, ITEM_H[kind])
    return name


def sheet() -> None:
    op = lambda n: Image.open(IMG / "burrow" / "2.0x" / f"{n}.webp").convert("RGBA")
    W = Image.new("RGBA", (1660, 1240), (214, 190, 156, 255))
    x, y, rh = 10, 10, 0
    for n in ITEMS:
        im = op(n)
        if x + im.width > 1650:
            x, y, rh = 10, y + rh + 8, 0
        W.alpha_composite(im, (x, y)); x += im.width + 8; rh = max(rh, im.height)
    W.convert("RGB").save(BUILD / "burrow_sheet.png")


def main(*picks: str) -> None:
    todo = [n for n in SURF + ITEMS + FX + MARMOTS if not picks or any(p in n for p in picks)]
    with ProcessPoolExecutor(5) as ex:
        list(ex.map(job, todo))
    BUILD.mkdir(parents=True, exist_ok=True)
    sheet()
    print(f"굴 그림 {len(todo)}묶음 완료")


if __name__ == "__main__":
    main(*sys.argv[1:])
