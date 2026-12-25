"""마멋 굴의 세 번째 방 "꽃 마당" 그림: 하늘·땅 네 가지씩, 가구 스물두 가지와 움직이는 가구의 프레임.

벽 자리에는 하늘과 먼 언덕을, 바닥 자리에는 풀밭을 그린다. 크기와 놓는 자리는 lib/services/burrow.dart와 같다.
 - gwall_0~3 · gfloor_0~3: 0은 아직 꾸미지 않은 마당
 - gsky · tree · fence · pond · swing · gbed _1~3(_4는 움직이는 가구의 정지 그림)
 - balloon_0~11 열기구, frog_* 개구리, ripple_0~7 물결, gswing_0~23 꽃 그네, tulip_0~15 튤립, bfly_<a|b>_0~7 나비
 - gdig_5: 부엌 벽을 다 파냈을 때 마당이 들여다보이는 구멍

실행: python tools/art/garden_art.py [이름 일부 ...]
결과: assets/images/burrow/{,2.0x/,3.0x/}*.webp, 확인 시트 tools/art/build/garden_*.png
"""
from __future__ import annotations

import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from burrow_art import CR, D1, D2, D3, LINE_Y, RH, RW, W1, W2, W3, clip, curve, fill_noise, fx, heart, plank, rope, save, soft, stone_dot
from common import BUILD, IMG
from game_v2 import rrect_pts
from map_art import OL, RB, bee, bloom, flower, foliage, glow, grass_tuft, leaf, lilypad, lotus, mix, shadow, sparkle, trunk
from vec import Canvas, catmull, clover, ellipse_pts

TAU = 2 * math.pi
WHITE = (255, 253, 246)
LG, LGL, LGD = (142, 196, 92), (188, 224, 126), (96, 150, 66)
WA, WAL, WAD = (126, 204, 222), (196, 238, 242), (84, 160, 196)


def grad_bg(c, stops, y1):
    """위에서 아래로 이어지는 하늘."""
    t = np.linspace(0, RH / y1, c.img.height)
    col = np.stack([np.interp(t, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], -1)
    c.img.paste(Image.fromarray(np.broadcast_to(col[:, None, :], (c.img.height, c.img.width, 3)).astype(np.uint8).copy()))
    c.d = ImageDraw.Draw(c.img)


def cloud(c, x, y, s, col=(255, 255, 255), sh=(218, 232, 248), line=None, lw=1.4):
    """뭉게구름. s는 너비의 반."""
    balls = [(-0.68, 0.04, 0.3), (-0.3, -0.16, 0.42), (0.18, -0.24, 0.48), (0.62, 0.0, 0.34), (0.0, 0.1, 0.36)]
    if line:
        for dx, dy, r in balls:
            c.dot(x + dx * s, y + dy * s, r * s + lw, line)
    for dx, dy, r in balls:
        c.dot(x + dx * s, y + dy * s, r * s, sh)
    for dx, dy, r in balls:
        c.dot(x + dx * s - 0.03 * s, y + dy * s - 0.08 * s, r * s * 0.9, col)


def hill(c, pts, col, light, y1=LINE_Y + 4):
    top = curve((-10, pts[0][1]), *pts, (RW + 10, pts[-1][1]))
    c.poly(top + [(RW + 10, y1), (-10, y1)], col, None)
    c.line([(x, y + 1.6) for x, y in top], light, 2.6)


def far_tree(c, x, y, s, col, light, dark):
    c.line([(x, y), (x, y - s * 0.6)], (150, 112, 84), s * 0.14)
    foliage(c, [(x - s * 0.24, y - s * 0.72, s * 0.3), (x + s * 0.24, y - s * 0.7, s * 0.28), (x, y - s * 1.0, s * 0.34)], col, light, dark, mix(dark, (60, 60, 60), 0.2), 0.9, int(x), False)


def gwall(k):
    c = Canvas(RW, RH, 3, 2)
    rnd = random.Random(70 + k)
    B = LINE_Y
    if k == 0:  # 아직 옅은 안개가 낀 아침
        grad_bg(c, [(0, (196, 214, 222)), (1, (232, 236, 224))], B)
        for x, y, s in ((90, 110, 46), (300, 80, 38)):
            cloud(c, x, y, s, (228, 234, 236), (212, 220, 226))
        hill(c, [(60, 252), (170, 232), (280, 250), (360, 240)], (196, 208, 182), (212, 222, 196))
        hill(c, [(50, 284), (160, 292), (270, 276), (360, 288)], (178, 194, 152), (198, 212, 172))
    elif k == 1:  # 뭉게구름 하늘
        grad_bg(c, [(0, (120, 194, 240)), (0.7, (190, 230, 250)), (1, (232, 248, 246))], B)
        glow(c, 318, 74, 40, 40, (255, 246, 190), 170, 10)
        for i in range(12):
            a = i * TAU / 12 + 0.1
            c.line([(318 + 30 * math.cos(a), 74 + 30 * math.sin(a)), (318 + 37 * math.cos(a), 74 + 37 * math.sin(a))], (255, 222, 120), 3.4)
        c.dot(318, 74, 24, (255, 214, 104)); c.dot(316, 72, 21, (255, 230, 138)); c.arc(314, 70, 14, 14, 190, 260, (255, 250, 214), 2.6)
        for x, y, s in ((92, 96, 50), (226, 142, 34), (344, 168, 40), (40, 186, 30), (196, 58, 26)):
            cloud(c, x, y, s)
        for x, y, s in ((150, 78, 5), (166, 86, 4)):  # 먼 새
            c.line(curve((x - s, y - s * 0.4), (x - s * 0.4, y - s * 0.7), (x, y), (x + s * 0.4, y - s * 0.7), (x + s, y - s * 0.4)), (110, 140, 170), 1.3)
        hill(c, [(60, 238), (150, 216), (250, 240), (350, 222)], (166, 214, 172), (194, 230, 190))
        for x, y, s in ((44, 240, 20), (70, 236, 15), (322, 228, 18), (344, 226, 22)):
            far_tree(c, x, y + 4, s, (126, 188, 136), (166, 214, 160), (98, 158, 116))
        hill(c, [(50, 270), (140, 282), (250, 260), (350, 278)], (160, 208, 118), (196, 228, 146))
        for _ in range(26):
            x = rnd.uniform(10, 380); flower(c, x, rnd.uniform(288, 312), 2.4, rnd.choice([(255, 253, 244), (252, 206, 212), (255, 232, 150)]))
        x, y = 206, 262  # 언덕 위 풍차
        c.poly([(x - 8, y + 14), (x - 5, y - 16), (x + 5, y - 16), (x + 8, y + 14)], (255, 246, 226), OL, 1.2)
        c.poly([(x - 7, y - 15), (x, y - 24), (x + 7, y - 15)], (236, 130, 112), OL, 1.2)
        for i in range(4):
            a = i * TAU / 4 + 0.5
            d = (math.cos(a), math.sin(a)); n = (-d[1], d[0])
            c.poly([(x + d[0] * 3, y - 15 + d[1] * 3), (x + d[0] * 20, y - 15 + d[1] * 20), (x + d[0] * 20 + n[0] * 5, y - 15 + d[1] * 20 + n[1] * 5), (x + d[0] * 5 + n[0] * 5, y - 15 + d[1] * 5 + n[1] * 5)], WHITE, OL, 0.9)
        c.dot(x, y - 15, 1.8, OL)
    elif k == 2:  # 노을 언덕
        grad_bg(c, [(0, (150, 128, 196)), (0.34, (238, 158, 172)), (0.68, (255, 202, 142)), (1, (255, 236, 178))], B)
        for _ in range(46):
            c.dot(rnd.uniform(0, RW), rnd.uniform(20, 110), rnd.uniform(0.5, 1.2), (255, 240, 220))
        for x, y in ((80, 70), (150, 48), (300, 66), (336, 110), (232, 90)):
            sparkle(c, x, y, 4.6, (255, 246, 206))
        glow(c, 196, 236, 70, 60, (255, 240, 180), 190, 18)
        c.dot(196, 234, 34, (255, 224, 132)); c.dot(194, 231, 30, (255, 240, 170))
        for x, y, s in ((70, 150, 46), (316, 170, 52), (190, 118, 32)):
            cloud(c, x, y, s, (255, 214, 196), (240, 164, 168))
        for q, (dx, dy) in enumerate(((0, 0), (14, 7), (-15, 8), (29, 15), (-30, 17))):
            x, y = 262 + dx, 128 + dy
            c.line(curve((x - 5, y - 2.4), (x - 2, y - 3.6), (x, y), (x + 2, y - 3.6), (x + 5, y - 2.4)), (130, 90, 124), 1.5)
        hill(c, [(60, 238), (150, 254), (260, 246), (350, 226)], (206, 142, 148), (240, 180, 160))
        for x, s in ((38, 24), (62, 18), (338, 22), (360, 28)):
            far_tree(c, x, 244 if x < 200 else 236, s, (172, 116, 138), (216, 150, 148), (138, 92, 124))
        hill(c, [(50, 276), (150, 264), (250, 282), (350, 270)], (176, 156, 92), (232, 206, 124))
        for _ in range(120):
            x, y = rnd.uniform(0, RW), rnd.uniform(284, 316)
            c.line([(x, y), (x + 1.4, y - 8)], rnd.choice([(212, 186, 108), (152, 136, 82), (244, 214, 134)]), 1.0)
    else:  # 벚꽃 동산
        grad_bg(c, [(0, (174, 208, 246)), (0.6, (236, 226, 250)), (1, (255, 240, 240))], B)
        for x, y, s in ((60, 90, 36), (222, 74, 42), (330, 130, 40)):
            cloud(c, x, y, s, (255, 255, 255), (238, 224, 244))
        hill(c, [(50, 214), (110, 176), (176, 220), (250, 204), (350, 228)], (196, 204, 236), (222, 226, 248))
        c.blob([(92, 188), (110, 176), (128, 188), (122, 194), (114, 189), (106, 195), (99, 190)], (255, 255, 255), None)
        hill(c, [(60, 254), (160, 236), (260, 252), (350, 236)], (188, 220, 172), (214, 236, 192))
        PK = ((250, 192, 208), (255, 226, 232), (232, 158, 184))
        for x, y, s in ((36, 258, 44), (84, 252, 32), (150, 246, 26), (246, 254, 28), (300, 250, 36), (356, 248, 48)):
            far_tree(c, x, y, s, *PK)
        hill(c, [(50, 286), (150, 274), (260, 290), (350, 278)], (172, 212, 130), (206, 232, 154))
        for _ in range(60):
            x, y = rnd.uniform(6, 384), rnd.uniform(150, 312)
            c.ellipse(x, y, 2.3, 1.4, rnd.choice([(255, 206, 218), (250, 186, 204), (255, 236, 240)]), None, angle=rnd.uniform(0, 180))
    clip(c, 0, B + 1)
    return c.result()


def _turf(c, lo, hi, seed, n=520):
    """풀밭 바탕: 결이 있는 색 위에 풀잎."""
    fill_noise(c, lo, hi, seed, 60)
    rnd = random.Random(seed)
    for _ in range(n):
        y = LINE_Y + (RH - LINE_Y) * rnd.random() ** 0.85; x = rnd.uniform(0, RW)
        s = 2.6 + 3.8 * (y - LINE_Y) / (RH - LINE_Y)
        col = rnd.choice([mix(lo, (60, 90, 40), 0.25), mix(lo, (60, 90, 40), 0.14), mix(hi, (255, 255, 210), 0.35)])
        c.line([(x - s * 0.5, y - s), (x, y)], col, 0.9); c.line([(x + s * 0.5, y - s * 1.1), (x, y)], col, 0.9)


def gfloor(k):
    c = Canvas(RW, RH, 3, 2)
    rnd = random.Random(90 + k)
    T = LINE_Y
    d = lambda y: (y - T) / (RH - T)
    if k == 0:  # 고르지 않은 흙마당
        fill_noise(c, (190, 158, 112), (212, 184, 138), 91, 50)
        for _ in range(110):
            y = rnd.uniform(T, RH); c.ellipse(rnd.uniform(0, RW), y, rnd.uniform(1.4, 3.4), rnd.uniform(0.6, 1.4), rnd.choice([(172, 140, 98), (228, 204, 160)]), None)
        for _ in range(14):
            stone_dot(c, rnd.uniform(16, 374), rnd.uniform(T + 14, RH - 16), rnd.uniform(2.4, 4.6), rnd, (198, 182, 156))
        for _ in range(26):
            grass_tuft(c, rnd.uniform(8, 382), rnd.uniform(T + 10, RH - 8), rnd.uniform(6, 11), rnd.uniform(-10, 10), 0.9)
    elif k == 1:  # 클로버 잔디
        _turf(c, (142, 192, 92), (184, 222, 124), 92)
        for _ in range(64):
            y = T + 12 + (RH - T - 20) * rnd.random(); x = rnd.uniform(10, 380); s = 3 + 3.4 * d(y)
            for j in range(3):
                a = -math.pi / 2 + j * TAU / 3 + rnd.uniform(-0.2, 0.2)
                c.ellipse(x + s * 0.62 * math.cos(a), y + s * 0.5 * math.sin(a), s * 0.52, s * 0.44, (100, 164, 78), None)
                c.ellipse(x + s * 0.66 * math.cos(a), y + s * 0.52 * math.sin(a) - 0.3, s * 0.32, s * 0.26, (138, 196, 100), None)
        for x, y in ((66, 446), (150, 352), (330, 440)):
            clover(c, x, y, 6.4, 20, True, 1.0)
        for _ in range(30):
            y = rnd.uniform(T + 12, RH - 10); x = rnd.uniform(10, 380); r = 1.8 + 2 * d(y)
            c.line([(x, y + r * 2), (x, y)], (112, 164, 78), 0.9)
            for j in range(8):
                a = j * TAU / 8; c.dot(x + r * 0.7 * math.cos(a), y + r * 0.6 * math.sin(a), r * 0.42, (255, 250, 248))
            c.dot(x, y, r * 0.55, (252, 220, 226))
    elif k == 2:  # 징검돌 꽃길
        _turf(c, (152, 200, 100), (194, 228, 134), 93)
        mid = lambda y: 195 + 46 * math.sin(d(y) * 4.4 + 0.5) * (0.35 + d(y))
        for y in np.linspace(T + 3, RH, 60):
            w = 20 + 58 * d(y); c.ellipse(mid(y), y, w, 3.4, (232, 210, 164), None)
        y = T + 8.0
        while y < RH + 6:
            w = 13 + 38 * d(y); h = 3.6 + 9.6 * d(y)
            for sx in ((-0.42, 0.5) if int(y) % 2 else (0.06,)):
                x = mid(y) + sx * w; ww = w * (0.46 if sx != 0.06 else 0.72)
                p = [(x + ww * rnd.uniform(0.9, 1.08) * math.cos(a), y + h * rnd.uniform(0.86, 1.1) * math.sin(a)) for a in np.linspace(0, TAU, 10)[:-1]]
                col = rnd.choice([(226, 216, 200), (212, 204, 194), (236, 222, 198)])
                c.blob([(a, b + h * 0.24) for a, b in p], mix(col, D3, 0.4), OL, 1.2, n=8); c.blob(p, col, OL, 1.2, n=8)
                c.arc(x, y, ww * 0.68, h * 0.62, 200, 262, WHITE, 1.2 + d(y))
            y += h * 2.5
        for i in range(70):
            y = T + 10 + (RH - T - 14) * (i / 70); s = 2.4 + 3.4 * d(y); sg = -1 if i % 2 else 1
            x = mid(y) + sg * (24 + 66 * d(y) + rnd.uniform(0, 8))
            leaf(c, x - s, y + s, s, 30, (110, 168, 78)); leaf(c, x + s, y + s, s, 150, (110, 168, 78))
            flower(c, x, y, s, rnd.choice([(252, 172, 186), (255, 253, 244), (255, 222, 120), (190, 178, 246)]))
    else:  # 튤립 들판
        _turf(c, (140, 192, 96), (180, 218, 126), 94, 300)
        cols = [(244, 124, 132), (255, 208, 96), (250, 168, 196), (188, 158, 236), (255, 246, 236), (252, 158, 96)]
        ys = [T + 13, T + 27, T + 46, T + 71, T + 103, T + 144]
        for j, y in enumerate(ys):  # 멀리서부터 색 줄
            s = 5.4 + 9 * d(y)
            c.poly([(0, y - s * 0.1), (RW, y - s * 0.1), (RW, y + s * 0.5), (0, y + s * 0.5)], (118, 168, 82), None)
            x = -s + (j % 2) * s * 0.6
            while x < RW + s:
                q = x + rnd.uniform(-1, 1); yy = y + rnd.uniform(-0.8, 0.8)
                tulip_head(c, q, yy, s, cols[j], 0, 0.8)
                x += s * 1.45
        soft(c, [(110, 420), (280, 420), (300, 470), (90, 470)], (206, 232, 150), 90, 12)
    clip(c, T, RH)
    x = 4.0
    while x < RW:  # 땅과 하늘이 만나는 풀숲
        grass_tuft(c, x, T + 9, rnd.uniform(9, 14), rnd.uniform(-10, 10), 0.9, n=3)
        x += rnd.uniform(7, 14) * (2.2 if k == 0 else 1)
    clip(c, T - 12, RH)
    return c.result()


def tulip_head(c, x, y, s, col, lean=0.0, lw=1.2, stem=True):
    """튤립 한 송이. (x, y)는 줄기 밑, s는 키의 반쯤."""
    tx, ty = x + lean, y - s * 1.15
    if stem:
        c.line(curve((x, y + s * 0.3), (x + lean * 0.3, y - s * 0.4), (tx, ty)), (86, 142, 62), max(1, s * 0.16))
        for sg in (-1, 1):
            c.blob([(x, y + s * 0.3), (x + sg * s * 0.36 + lean * 0.1, y - s * 0.24), (x + sg * s * 0.5 + lean * 0.4, y - s * 0.72), (x + sg * s * 0.12 + lean * 0.1, y - s * 0.2)], (112, 172, 82), (78, 126, 58), lw * 0.7, n=6)
    r = s * 0.42
    c.blob([(tx - r, ty - r * 0.9), (tx - r * 0.5, ty - r * 0.3), (tx, ty - r * 1.2), (tx + r * 0.5, ty - r * 0.3), (tx + r, ty - r * 0.9), (tx + r * 0.86, ty + r * 0.6), (tx, ty + r), (tx - r * 0.86, ty + r * 0.6)], col, mix(col, OL, 0.62), lw, n=7)
    c.blob([(tx - r * 0.42, ty - r * 0.2), (tx, ty - r * 0.92), (tx + r * 0.42, ty - r * 0.2), (tx, ty + r * 0.7)], mix(col, (255, 255, 255), 0.35), None, n=6)


# ---------------------------------------------------------------- 하늘 장식 (200×96)


def gsky_1():
    """나뭇가지 사이에 건 세모 깃발 두 줄."""
    c = Canvas(200, 96, 6, 3)
    cols = [(246, 132, 128), (255, 214, 112), (150, 208, 150), (140, 190, 240), (196, 164, 236), (255, 176, 118)]
    for row, (y0, sag, n, s) in enumerate(((8, 26, 9, 1.0), (22, 44, 10, 1.1))):
        P = [(2 + 196 * t, y0 + sag * 4 * t * (1 - t)) for t in np.linspace(0, 1, 60)]
        c.line(P, OL, 2.6); c.line(P, (232, 206, 160), 1.1)
        for i in range(n):
            t = (i + 0.7) / (n + 0.4)
            x, y = 2 + 196 * t, y0 + sag * 4 * t * (1 - t)
            a = math.atan2(sag * 4 * (1 - 2 * t), 196) * 0.8
            R = lambda u, v: (x + u * math.cos(a) - v * math.sin(a), y + u * math.sin(a) + v * math.cos(a))
            col = cols[(i + row * 3) % 6]; w, h = 7.6 * s, 17 * s
            c.poly([R(-w, 0), R(w, 0), R(0.6, h), R(-0.6, h)], col, OL, 1.4)
            c.poly([R(w * 0.2, 1), R(w * 0.86, 1), R(0.6, h - 2.4)], mix(col, OL, 0.16), None)
            c.line([R(-w * 0.7, 2.2), R(w * 0.7, 2.2)], mix(col, (255, 255, 255), 0.6), 1.3)
            q = R(-0.6, h * 0.36)
            if i % 3 == 0:
                heart(c, *q, 2.6, WHITE, None)
            elif i % 3 == 1:
                flower(c, *q, 3, WHITE, (246, 200, 84))
            else:
                c.dot(*R(-3, h * 0.3), 1.2, WHITE); c.dot(*R(2.4, h * 0.3), 1.2, WHITE); c.dot(*R(-0.3, h * 0.55), 1.2, WHITE)
    for x in (3, 197):
        c.dot(x, 9, 3.2, OL); c.dot(x, 9, 2, W2)
    return c.result()


def gsky_2():
    """꼬리가 긴 마멋 얼굴 연과 작은 나비 연."""
    c = Canvas(200, 96, 6, 3)
    c.line(curve((84, 46), (108, 66), (128, 78), (170, 95)), (255, 252, 240), 1.1)
    q = curve((58, 62), (50, 74), (30, 72), (24, 84), (8, 88))
    c.line(q, OL, 2.4); c.line(q, (255, 226, 150), 1.1)
    for t, col in ((0.22, (246, 140, 136)), (0.5, (150, 208, 150)), (0.78, (150, 190, 242))):
        x, y = q[int(t * (len(q) - 1))]
        for sg in (-1, 1):
            c.blob([(x, y), (x + sg * 6.4, y - 4), (x + sg * 6.8, y + 4)], col, OL, 1.2, n=6)
        c.dot(x, y, 1.7, OL)
    R = lambda u, v: (72 + u * 0.94 - v * 0.34, 34 + u * 0.34 + v * 0.94)
    top, rt, bt, lf = R(0, -31), R(25, -4), R(0, 31), R(-25, -4)
    c.poly([top, rt, bt, lf], (255, 214, 128), OL, 1.9)
    c.poly([top, rt, R(0, -4)], (250, 178, 112), None); c.poly([lf, R(0, -4), bt], (252, 194, 118), None)
    c.poly([R(0, -4), rt, bt], (246, 158, 104), None)
    c.line([top, bt], (190, 124, 82), 1.1); c.line([lf, rt], (190, 124, 82), 1.1); c.poly([top, rt, bt, lf], None, OL, 1.9)
    for sg in (-1, 1):
        c.ellipse(*R(sg * 9.5, -13), 4, 4, (214, 160, 104), OL, 1.2)
    c.ellipse(*R(0, -4), 14, 12.6, (240, 196, 138), OL, 1.5); c.ellipse(*R(0, 0.6), 7, 5.6, (255, 232, 196), None)
    for sg in (-1, 1):
        c.dot(*R(sg * 5.4, -6), 1.6, (50, 32, 24)); c.dot(*R(sg * 5.4 + 0.5, -6.6), 0.5, WHITE); c.ellipse(*R(sg * 9, -1.6), 2.2, 1.4, (246, 150, 130), None)
    c.ellipse(*R(0, -2.4), 2.1, 1.5, (92, 52, 34), None); c.arc(*R(-1.6, 0.4), 1.7, 1.5, 20, 160, OL, 0.9); c.arc(*R(1.6, 0.4), 1.7, 1.5, 20, 160, OL, 0.9)
    x, y = 152, 30  # 나비 연
    c.line(curve((x, y + 10), (x - 6, y + 26), (x + 4, y + 40), (x - 2, y + 58)), (255, 252, 240), 1.0)
    for sg in (-1, 1):
        c.blob([(x, y + 1), (x + sg * 10, y - 15), (x + sg * 22, y - 13), (x + sg * 19, y + 1), (x + sg * 8, y + 4)], (178, 160, 240), OL, 1.6, n=8)
        c.blob([(x, y + 3), (x + sg * 13, y + 4), (x + sg * 14, y + 14), (x + sg * 5, y + 15)], (250, 176, 206), OL, 1.6, n=8)
        c.dot(x + sg * 14, y - 7, 2.7, (255, 238, 170)); c.dot(x + sg * 9, y + 9, 1.7, WHITE)
        c.line(curve((x + sg * 1, y - 7), (x + sg * 4, y - 14), (x + sg * 7, y - 16)), OL, 1.1)
    c.poly(rrect_pts(x - 2.2, y - 8, x + 2.2, y + 14, 2), (124, 84, 62), OL, 1.1)
    return c.result()


def gsky_3():
    """구름과 구름을 잇는 큰 무지개."""
    c = Canvas(200, 96, 6, 3)
    glow(c, 100, 42, 78, 26, (255, 250, 220), 80, 6)
    for i, col in enumerate(RB):
        r = 84 - i * 7.6
        p = [(100 + r * math.cos(a), 88 - r * 0.96 * math.sin(a)) for a in np.linspace(0, math.pi, 90)]
        q = [(100 + (r - 7.8) * math.cos(a), 88 - (r - 7.8) * 0.96 * math.sin(a)) for a in np.linspace(math.pi, 0, 90)]
        c.poly(p + q, mix(col, (255, 255, 255), 0.12), None)
        c.line([(100 + (r - 2) * math.cos(a), 88 - (r - 2) * 0.96 * math.sin(a)) for a in np.linspace(1.7, 2.5, 20)], mix(col, (255, 255, 255), 0.6), 1.3)
    for r in (84.4, 38.4):
        c.line([(100 + r * math.cos(a), 88 - r * 0.96 * math.sin(a)) for a in np.linspace(0, math.pi, 90)], OL, 1.6)
    for x, s, f in ((27, 26, 1), (173, 26, -1)):
        cloud(c, x, 80, s, (255, 255, 255), (214, 228, 248), OL, 1.6)
        for dx in (-5, 5):
            c.arc(x + dx + f, 79, 2, 1.7, 200, 340, OL, 1.1); c.ellipse(x + dx * 1.9 + f, 83, 2.2, 1.3, (252, 180, 180), None)
        c.arc(x + f, 81.6, 1.6, 1.4, 20, 160, OL, 1.0)
    for x, y, r in ((62, 14, 6), (152, 30, 5), (100, 70, 6), (84, 56, 3.6), (120, 56, 4)):
        sparkle(c, x, y, r, (255, 250, 210))
    return c.result()


def gsky_4():
    """열기구가 떠다닐 하늘: 구름만 먼저 놓는다(열기구는 balloon_*)."""
    c = Canvas(200, 96, 6, 3)
    for x, y, s in ((36, 74, 28), (166, 68, 30), (108, 86, 20)):
        cloud(c, x, y, s, (255, 255, 255), (214, 228, 248), OL, 1.5)
    for x, y, r in ((22, 34, 5), (180, 28, 5.6), (150, 12, 4)):
        sparkle(c, x, y, r, (255, 248, 206))
    return c.result()


# ---------------------------------------------------------------- 나무 (132×180)


def _ground(c, x, y, rx, n=5, seed=1, blooms=True):
    """밑동 둘레의 풀과 꽃."""
    rnd = random.Random(seed)
    for i in range(n):
        q = x - rx + 2 * rx * (i + 0.5) / n + rnd.uniform(-2, 2)
        grass_tuft(c, q, y + rnd.uniform(-1, 2), rnd.uniform(9, 13), rnd.uniform(-10, 10), 1.0)
    if blooms:
        for q, col in ((-0.8, (255, 253, 244)), (0.72, (252, 182, 196))):
            bloom(c, x + q * rx, y - 1, 4, col, (246, 200, 84))


def _bark(c, x, y0, y1, w):
    trunk(c, x, y0, y1, w * 0.72, w)
    c.ellipse(x - w * 0.2, y0 + (y1 - y0) * 0.55, w * 0.32, w * 0.42, (112, 74, 50), OL, 1.1)
    c.arc(x - w * 0.2, y0 + (y1 - y0) * 0.55, w * 0.46, w * 0.6, 110, 250, D2, 1.0)


def tree_1():
    c = Canvas(132, 180, 5, 3)
    shadow(c, 66, 172, 46, 6, 80)
    _bark(c, 66, 92, 172, 11)
    for a, b in (((66, 112), (36, 88)), ((68, 106), (98, 84))):
        c.line([a, b], OL, 9); c.line([a, b], (168, 118, 78), 6)
    foliage(c, [(34, 86, 25), (98, 84, 26), (66, 92, 24), (24, 60, 20), (108, 56, 21), (44, 40, 26), (86, 36, 27), (66, 60, 32), (66, 22, 18)], LG, LGL, LGD, (66, 100, 50), 1.9, 4)
    for x, y in ((32, 72), (54, 94), (88, 92), (106, 70), (70, 66), (44, 44), (90, 44), (68, 26)):
        c.line([(x, y - 6), (x + 1.6, y - 10)], OL, 1.5); leaf(c, x + 5, y - 9, 3.6, -20, (190, 226, 128))
        c.ellipse(x, y, 6.8, 6.6, (236, 84, 76), OL, 1.5); c.ellipse(x + 1, y + 2.4, 4.6, 3, (212, 60, 64), None); c.ellipse(x - 2.4, y - 2.4, 1.8, 1.3, (255, 206, 190), None, angle=-30)
    _ground(c, 66, 173, 40, 6, 2)
    c.poly([(84, 158), (112, 158), (108, 174), (88, 174)], (222, 172, 108), OL, 1.6)
    for q in (163, 168.6):
        c.line([(86, q), (110, q)], (180, 128, 78), 1.2)
    for q in (91, 98, 105):
        c.line([(q, 159), (q, 173)], (240, 204, 146), 1.2)
    for a, b in ((90, 155), (98, 152.6), (106, 155)):
        c.ellipse(a, b, 5.4, 5.2, (240, 92, 80), OL, 1.4); c.ellipse(a - 1.8, b - 1.8, 1.5, 1.1, (255, 210, 196), None)
    c.poly(rrect_pts(82.6, 156, 113.4, 161, 2.2), (240, 200, 140), OL, 1.5)
    return c.result()


def _maple(c, x, y, s, ang, col):
    p = []
    for i, (a, r) in enumerate(((-90, 1), (-66, 0.5), (-34, 0.92), (-10, 0.46), (30, 0.7), (62, 0.36), (90, 0.4), (118, 0.36), (150, 0.7), (190, 0.46), (214, 0.92), (246, 0.5))):
        t = math.radians(a + ang); p.append((x + s * r * math.cos(t), y + s * r * math.sin(t)))
    c.poly(p, col, mix(col, OL, 0.6), max(0.7, s * 0.14))


def tree_2():
    c = Canvas(132, 180, 5, 3)
    shadow(c, 66, 172, 46, 6, 80)
    _bark(c, 64, 92, 172, 11)
    for a, b in (((64, 114), (34, 86)), ((66, 108), (98, 88))):
        c.line([a, b], OL, 9); c.line([a, b], (168, 118, 78), 6)
    foliage(c, [(32, 84, 24), (100, 86, 25), (64, 94, 22), (22, 58, 20), (110, 60, 20), (42, 40, 25), (88, 38, 26), (66, 62, 31), (62, 20, 18)], (246, 158, 78), (255, 206, 116), (222, 108, 62), (140, 72, 50), 1.9, 7)
    rnd = random.Random(8)
    for x, y, a in ((26, 70, 10), (48, 88, -20), (82, 90, 30), (108, 74, -10), (62, 66, 14), (40, 42, -30), (88, 48, 20), (64, 24, 0), (100, 32, -24), (22, 48, 40)):
        _maple(c, x, y, 7.6, a, rnd.choice([(232, 88, 66), (255, 216, 120), (238, 116, 62)]))
    # 나뭇잎 더미와 갈퀴
    for i in range(26):
        x = 98 + rnd.gauss(0, 11); y = 170 - max(0, 15 - abs(x - 98) * 0.8) * rnd.random()
        _maple(c, x, y, 5.4, rnd.uniform(0, 360), rnd.choice([(240, 128, 70), (255, 206, 110), (226, 92, 66)]))
    for x, y, a in ((14, 128, 30), (120, 124, -20), (28, 158, 70)):
        _maple(c, x, y, 5.6, a, (244, 140, 74))
    grass_tuft(c, 36, 174, 11, -6); grass_tuft(c, 54, 176, 9, 8)
    acorn_x = ((44, 172), (30, 175))
    for x, y in acorn_x:
        c.ellipse(x, y, 3.6, 4.2, (206, 148, 84), OL, 1.2); c.poly(rrect_pts(x - 4.2, y - 5, x + 4.2, y - 1.4, 1.8), (146, 100, 64), OL, 1.1)
    return c.result()


def tree_3():
    """등불을 매단 버드나무."""
    c = Canvas(132, 180, 5, 3)
    shadow(c, 66, 172, 48, 6, 80)
    _bark(c, 66, 74, 172, 12)
    M, ML, MD = (138, 196, 140), (198, 232, 170), (88, 150, 116)
    rnd = random.Random(3)

    def strand(x, y0, L, bend, col):
        q = curve((x, y0), (x + bend * 0.5, y0 + L * 0.5), (x + bend, y0 + L))
        c.line(q, MD, 1.6)
        for i in range(3, len(q), 4):
            a, b = q[i]
            for sg in (-1, 1):
                leaf(c, a + sg * 2.4, b + 1.4, 3.6, 90 - sg * 34, col)
    for i in range(9):
        x = 12 + i * 13.4; strand(x, 62, 62 + 14 * math.sin(i * 2.1), (x - 66) * 0.12, mix(M, MD, 0.5))
    foliage(c, [(26, 58, 22), (106, 58, 22), (48, 38, 25), (86, 36, 25), (66, 54, 28), (66, 22, 17)], M, ML, MD, (54, 100, 80), 1.9, 5)
    for i, (x, L) in enumerate(((10, 78), (22, 54), (36, 40), (96, 42), (110, 56), (122, 76))):
        strand(x, 60 + (i % 2) * 4, L, (x - 66) * 0.1, ML if i % 2 else M)
    for x, y, col in ((34, 98, (255, 196, 110)), (96, 104, (255, 170, 170)), (66, 86, (255, 226, 130))):
        c.line([(x, y - 34), (x, y - 11)], OL, 1.6)
        glow(c, x, y, 17, 17, mix(col, (255, 246, 190), 0.5), 170, 5)
        c.poly(rrect_pts(x - 4, y - 12, x + 4, y - 8.6, 1), (150, 98, 66), OL, 1.2)
        c.ellipse(x, y, 9.6, 9.6, col, OL, 1.6)
        for q in (0.42, 0.84):
            c.arc(x, y, 9 * q, 9, 0, 360, mix(col, OL, 0.26), 0.8)
        c.ellipse(x - 2, y - 1, 4, 5.4, (255, 252, 220), None)
        c.poly(rrect_pts(x - 4, y + 8.4, x + 4, y + 11.4, 1), (150, 98, 66), OL, 1.2)
        c.line([(x, y + 12), (x, y + 18)], (232, 92, 92), 1.6)
    _ground(c, 66, 173, 44, 7, 6)
    for x, y, s in ((30, 172, 13), (39, 174, 9)):
        c.poly(rrect_pts(x - s * .15, y - s * .55, x + s * .15, y, 1), (252, 240, 216), OL, 1); c.blob([(x - s * .46, y - s * .46), (x - s * .34, y - s * .82), (x, y - s), (x + s * .34, y - s * .82), (x + s * .46, y - s * .46), (x, y - s * .38)], (150, 206, 214), OL, 1.2, n=8); c.dot(x - s * .15, y - s * .7, s * .08, WHITE); c.dot(x + s * .16, y - s * .62, s * .07, WHITE)
    return c.result()


# ---------------------------------------------------------------- 울타리 (352×60)


def fence_1():
    """통나무를 엮은 울타리."""
    c = Canvas(352, 60, 5, 3)
    shadow(c, 176, 56, 170, 3.4, 60)
    for y in (24, 41):
        p = [(0, y - 4.4)] + [(x, y - 4.4 + 0.7 * math.sin(x / 19)) for x in range(4, 352, 8)] + [(352, y - 4.4), (352, y + 4.4)] + [(x, y + 4.4 + 0.7 * math.sin(x / 23)) for x in range(348, 0, -8)] + [(0, y + 4.4)]
        c.poly(p, W1, OL, 1.7); c.line([(4, y - 1.6), (348, y - 1.6)], W2, 1.8); c.line([(4, y + 2.6), (348, y + 2.6)], W3, 1.2)
    for i in range(8):
        x = 14 + i * 46.3
        c.poly(rrect_pts(x - 6.4, 9 + (i % 2) * 2, x + 6.4, 57, 3), (196, 146, 96), OL, 1.8)
        c.line([(x - 3, 18), (x - 3, 53)], W2, 1.9); c.line([(x + 3.6, 18), (x + 3.6, 53)], W3, 1.5)
        c.ellipse(x, 9.6 + (i % 2) * 2, 6.6, 3.2, (246, 218, 170), OL, 1.6); c.ellipse(x, 9.8 + (i % 2) * 2, 3, 1.3, (222, 178, 124), None)
        for y in (24, 41):
            c.line([(x - 6.4, y - 3), (x + 6.4, y + 3)], (246, 224, 178), 2.2); c.line([(x - 6.4, y + 3), (x + 6.4, y - 3)], (246, 224, 178), 2.2)
        grass_tuft(c, x + 8, 58, 9, 6)
    return c.result()


def fence_2():
    """하얀 나무 울타리와 화분."""
    c = Canvas(352, 60, 5, 3)
    shadow(c, 176, 56, 170, 3.4, 60)
    for y in (24, 43):
        c.poly(rrect_pts(0, y - 3.4, 352, y + 3.4, 1.4), (240, 238, 232), OL, 1.6); c.line([(3, y + 1.8), (349, y + 1.8)], (208, 206, 210), 1.3)
    for i in range(19):
        x = 9.6 + i * 18.5; t = 9 + 3 * abs(math.sin(i * math.pi / 6))
        c.poly([(x - 5.6, 57), (x - 5.6, t + 5), (x, t - 1.6), (x + 5.6, t + 5), (x + 5.6, 57)], WHITE, OL, 1.6)
        c.line([(x + 3.4, t + 7), (x + 3.4, 55)], (216, 214, 220), 1.7); heart(c, x, t + 9, 1.9, (246, 160, 164), None)
    for i, x in enumerate((64, 176, 288)):  # 걸이 화분
        c.poly([(x - 13, 25), (x + 13, 25), (x + 10.4, 38), (x - 10.4, 38)], [(150, 200, 226), (250, 176, 150), (178, 214, 150)][i], OL, 1.7); c.line([(x - 10, 28), (x - 8.4, 35)], WHITE, 1.7)
        for dx, dy, col in ((-9, -4, (250, 160, 178)), (0, -8, (255, 222, 120)), (9, -4, (250, 250, 244)), (-4, -1, (196, 170, 240)), (5, -1, (252, 176, 122))):
            leaf(c, x + dx - 2, 27 + dy, 3.4, 30, (118, 178, 84)); bloom(c, x + dx, 24 + dy, 4.6, col, (246, 196, 80) if i != 1 or dx else (214, 120, 70))
        c.poly(rrect_pts(x - 14.4, 23.4, x + 14.4, 27.6, 1.6), WHITE, OL, 1.5)
    for x in range(20, 350, 37):
        grass_tuft(c, x, 58, 8, 4)
    return c.result()


def _rose(c, x, y, r, col):
    """겹꽃잎이 말린 장미."""
    dk, lt = mix(col, (150, 50, 70), 0.42), mix(col, (255, 255, 255), 0.5)
    for i in range(5):
        a = i * TAU / 5 + 0.3; c.dot(x + r * 0.5 * math.cos(a), y + r * 0.48 * math.sin(a), r * 0.62, mix(col, OL, 0.66))
    for i in range(5):
        a = i * TAU / 5 + 0.3; c.dot(x + r * 0.48 * math.cos(a), y + r * 0.46 * math.sin(a), r * 0.62 - 0.9, mix(col, dk, 0.18) if i in (0, 1) else col)
    for i in range(5):  # 바깥 꽃잎이 겹친 자리
        a = i * TAU / 5 + 0.3 + TAU / 10; c.line([(x + r * 0.56 * math.cos(a), y + r * 0.54 * math.sin(a)), (x + r * 0.86 * math.cos(a), y + r * 0.82 * math.sin(a))], dk, r * 0.11)
    c.dot(x, y, r * 0.6, mix(col, dk, 0.62)); c.dot(x, y - r * 0.03, r * 0.5, mix(col, lt, 0.35))
    q = [(x + r * (0.06 + 0.4 * t) * math.cos(t * 9.4 + 0.6), y - r * 0.02 + r * (0.06 + 0.38 * t) * math.sin(t * 9.4 + 0.6)) for t in np.linspace(0, 1, 40)]
    c.line(q, dk, r * 0.13)
    c.arc(x, y, r * 0.86, r * 0.82, 200, 246, lt, r * 0.14)


def fence_3():
    """장미 덩굴이 뒤덮은 아치 울타리."""
    c = Canvas(352, 60, 5, 3)
    shadow(c, 176, 56, 170, 3.4, 60)
    I, IL = (148, 176, 158), (206, 226, 206)
    for y in (18, 50):
        c.line([(0, y), (352, y)], OL, 4.4); c.line([(0, y), (352, y)], I, 2.4)
    for i in range(12):
        x = 16 + i * 29.1
        p = [(x - 14.5, 56), (x - 14.5, 24)] + [(x - 14.5 * math.cos(a), 24 - 14 * math.sin(a)) for a in np.linspace(0, math.pi, 20)] + [(x + 14.5, 24), (x + 14.5, 56)]
        c.line(p, OL, 4); c.line(p, I, 2.1); c.line(p[2:9], IL, 1)
        c.line([(x, 18), (x, 56)], OL, 3.4); c.line([(x, 18), (x, 56)], I, 1.6)
        heart(c, x, 33, 4, IL, OL, 1.2)
    rnd = random.Random(4)
    for ph, a0 in ((0, 26), (2.4, 34)):
        q = [(x, a0 + 11 * math.sin(x / 26 + ph)) for x in range(0, 353, 4)]
        c.line(q, (70, 104, 56), 3); c.line(q, (120, 172, 86), 1.5)
        for x, y in q[1::2]:
            for _ in range(2):
                leaf(c, x + rnd.uniform(-5, 5), y + rnd.uniform(-6, 6), rnd.uniform(3.4, 5), rnd.uniform(0, 180), rnd.choice([(112, 170, 80), (142, 196, 98), (90, 148, 72)]))
    for i in range(24):
        x = 8 + i * 14.6; y = 26 + 12 * math.sin(x / 26 + (0 if i % 2 else 2.4)) + rnd.uniform(-3, 3)
        _rose(c, x, y, rnd.uniform(4.8, 7), [(244, 104, 122), (255, 176, 190), (255, 250, 240), (240, 128, 140)][i % 4])
    for x in range(12, 350, 31):
        grass_tuft(c, x, 58, 8, -4)
    return c.result()


# ---------------------------------------------------------------- 연못 (156×76)


def _oval(cx, cy, rx, ry, seed=1, rough=0.05, n=20):
    rnd = random.Random(seed)
    return catmull([(cx + rx * rnd.uniform(1 - rough, 1 + rough) * math.cos(TAU * i / n), cy + ry * rnd.uniform(1 - rough, 1 + rough) * math.sin(TAU * i / n)) for i in range(n)], n=6)


def _water(c, cx, cy, rx, ry, seed=1, rough=0.04):
    P = _oval(cx, cy, rx, ry, seed, rough)
    c.poly(P, WAD, OL, 1.7)
    c.poly([(x, y + 3.4) for x, y in _oval(cx, cy, rx - 2, ry - 3.4, seed, rough)], WA, None)
    c.poly([(x - rx * 0.06, y + 4.6) for x, y in _oval(cx, cy, rx * 0.72, ry * 0.6, seed, rough)], mix(WA, WAL, 0.45), None)
    c.line(P + P[:1], OL, 1.7)
    for x, y, w in ((-0.5, -0.2, 0.2), (0.24, -0.36, 0.26), (0.46, 0.24, 0.2), (-0.16, 0.5, 0.24)):
        q = [(cx + rx * x + rx * w * (t - 0.5) * 2, cy + ry * y + 1.1 * math.sin(t * math.pi)) for t in np.linspace(0, 1, 12)]
        c.line(q, (236, 252, 252), 1.4)


def _stones(c, cx, cy, rx, ry, a0, a1, n, seed, size=(7, 10)):
    """물가의 돌. 각도(도)를 따라 뒤에서 앞으로 놓는다."""
    rnd = random.Random(seed)
    for i in range(n):
        a = math.radians(a0 + (a1 - a0) * i / max(1, n - 1))
        r = rnd.uniform(*size); x, y = cx + rx * math.cos(a), cy + ry * math.sin(a)
        col = rnd.choice([(204, 198, 190), (186, 184, 184), (216, 204, 186), (176, 180, 188)])
        P = [(x + r * math.cos(t) * rnd.uniform(0.92, 1.06), y + r * 0.66 * math.sin(t) * rnd.uniform(0.92, 1.06)) for t in np.linspace(0, TAU, 9)[:-1]]
        c.blob(P, mix(col, OL, 0.24), OL, 1.5, n=6)
        c.blob([(q[0] - 0.4, (q[1] - y) * 0.7 + y - r * 0.14) for q in P], col, None, 0, n=6)
        c.ellipse(x - r * 0.3, y - r * 0.3, r * 0.34, r * 0.16, mix(col, (255, 255, 255), 0.6), None, angle=-12)


def _reed(c, x, y, h, lean=0.0):
    """부들."""
    for dx, k in ((-3.4, 0.72), (3.6, 0.62)):
        c.line(curve((x + dx * 0.3, y), (x + dx, y - h * k * 0.6), (x + dx * 2.2 + lean, y - h * k)), (74, 120, 62), 3)
        c.line(curve((x + dx * 0.3, y), (x + dx, y - h * k * 0.6), (x + dx * 2.2 + lean, y - h * k)), (138, 190, 96), 1.5)
    c.line([(x, y), (x + lean, y - h)], (74, 120, 62), 2.4); c.line([(x, y), (x + lean, y - h)], (138, 190, 96), 1)
    c.poly(rrect_pts(x + lean * 0.8 - 2.7, y - h * 0.94, x + lean * 0.8 + 2.7, y - h * 0.62, 2.6), (164, 108, 70), OL, 1.3)
    c.line([(x + lean * 0.8 - 1, y - h * 0.88), (x + lean * 0.8 - 1, y - h * 0.7)], (210, 156, 108), 1.1)


def pond_1():
    """비 온 뒤 고인 물과 노란 장화, 종이배."""
    c = Canvas(156, 76, 6, 3)
    shadow(c, 74, 54, 66, 17, 40)
    c.poly(_oval(72, 50, 62, 20, 4, 0.08), (178, 140, 98), OL, 1.6)
    _water(c, 72, 49, 54, 15.6, 4, 0.07)
    for x, y, r in ((40, 44, 8), (92, 55, 9)):
        c.arc(x, y, r, r * 0.42, 0, 360, WHITE, 1.1); c.arc(x, y, r * 0.5, r * 0.2, 0, 360, WHITE, 0.9)
    x, y = 66, 42  # 종이배
    c.poly([(x - 6, y - 2), (x, y - 17), (x + 6, y - 2)], WHITE, OL, 1.5); c.poly([(x, y - 16), (x + 5, y - 2), (x, y - 2)], (222, 226, 236), None)
    c.poly([(x - 17, y - 5), (x - 5, y - 1), (x + 5, y - 1), (x + 17, y - 5), (x + 10, y + 6), (x - 10, y + 6)], WHITE, OL, 1.6)
    c.line([(x - 12, y + 3.4), (x + 11, y + 3.4)], (214, 220, 232), 1.6); heart(c, x, y + 1.4, 2, (246, 140, 140), None)
    for dx, yy in ((0, 0), (15, 4)):  # 장화
        a, b = 122 + dx, 60 + yy
        c.poly(catmull([(a - 5.6, b - 25), (a + 5, b - 25), (a + 5.4, b - 10), (a + 12, b - 5.4), (a + 13, b), (a - 6, b), (a - 5.8, b - 12)], n=5), (255, 210, 84), OL, 1.6)
        c.poly(rrect_pts(a - 6.6, b - 28, a + 6, b - 23, 2), (255, 232, 146), OL, 1.4); c.line([(a - 6, b + 0.4), (a + 13, b + 0.4)], (226, 150, 60), 2.2)
        c.line([(a - 3, b - 20), (a - 3, b - 9)], (255, 246, 200), 1.7); flower(c, a + 1.4, b - 14, 2.8, WHITE, (246, 150, 90))
    for x, y in ((14, 58), (24, 66), (104, 70), (52, 71)):
        grass_tuft(c, x, y, 10, -4 if x < 50 else 5)
    for x, y, r in ((36, 69, 3.4), (88, 71, 2.8), (10, 45, 3)):
        c.ellipse(x, y, r * 1.3, r * 0.9, (206, 196, 184), OL, 1.2)
    return c.result()


def pond_2():
    """연꽃이 핀 동그란 연못."""
    c = Canvas(156, 76, 6, 3)
    shadow(c, 78, 52, 74, 20, 50)
    for x, h, l in ((128, 40, 4), (138, 32, 6), (22, 34, -4)):
        _reed(c, x, 36 if x > 100 else 40, h * 0.86, l)
    _stones(c, 78, 47, 66, 20, 185, 355, 13, 3, (6, 8.4))
    _water(c, 78, 49, 63, 20.5, 5)
    for x, y, r, a in ((46, 46, 15, 200), (104, 43, 13, 20), (88, 60, 12, 80), (62, 62, 7, 140)):
        c.ellipse(x + 1, y + 2.4, r * 1.02, r * 0.58, WAD, None); lilypad(c, x, y, r, a)
    lotus(c, 46, 45, 12); lotus(c, 105, 42, 9.4, (255, 250, 240)); lotus(c, 71, 52, 6.4, (252, 206, 150))
    c.dot(92, 57, 1.6, WHITE); c.dot(95, 60, 1, WHITE)
    _stones(c, 78, 49, 67, 20, 172, 10, 15, 6, (6.4, 9))
    for x, y in ((9, 66), (146, 68), (40, 74)):
        grass_tuft(c, x, y, 10, 0)
    return c.result()


def pond_3():
    """무지개 돌다리가 놓인 연못과 오리."""
    c = Canvas(156, 76, 6, 3)
    shadow(c, 78, 55, 75, 18, 50)
    _reed(c, 138, 40, 32, 5); _reed(c, 146, 44, 24, 5)
    _stones(c, 78, 50, 67, 18, 190, 350, 12, 8, (5.6, 8))
    _water(c, 78, 52, 65, 19, 7)
    # 다리: 뒤 난간 → 바닥 → 앞 난간
    A = lambda x, d: 40 - 22 * math.sin(math.pi * (x - 20) / 112) + d
    xs = np.linspace(20, 132, 40)
    arch = [(76 + 27 * math.cos(t), 54 - 25 * math.sin(t)) for t in np.linspace(0, math.pi, 30)]
    c.poly([(x, A(x, -4)) for x in xs] + [(x, A(x, 6)) for x in xs[::-1]], (238, 224, 200), OL, 1.5)
    body = [(x, A(x, 6)) for x in xs] + [(134, 55), (103, 57)] + arch + [(49, 57), (18, 55)]
    c.poly(body, (206, 196, 186), OL, 1.7)
    rnd = random.Random(5)
    for i in range(13):  # 아치 돌
        t = math.pi * i / 12; a = (76 + 27 * math.cos(t), 54 - 25 * math.sin(t)); b = (76 + 34 * math.cos(t), 54 - 32 * math.sin(t))
        c.line([a, b], OL, 1.1)
    c.line([(76 + 34 * math.cos(t), 54 - 32 * math.sin(t)) for t in np.linspace(0.12, math.pi - 0.12, 30)], (150, 138, 130), 1.1)
    for x, y in ((28, 46), (36, 52), (118, 46), (124, 52), (33, 41), (112, 40)):
        c.line([(x - 4, y), (x + 4, y)], (150, 138, 130), 1.3)
    c.line([(x, A(x, 8.4)) for x in xs[2:-2]], (240, 234, 224), 1.5)
    for x in (24, 50, 76, 102, 128):
        y = A(x, 5); c.poly(rrect_pts(x - 3, y - 15, x + 3, y + 3, 1), (222, 212, 200), OL, 1.4); c.ellipse(x, y - 16, 3.7, 3.3, (250, 212, 140) if x != 76 else (246, 160, 160), OL, 1.3)
    rail = [(x, A(x, -7)) for x in np.linspace(24, 128, 40)]
    c.line(rail, OL, 4); c.line(rail, (234, 226, 214), 2)
    for x in (24, 50, 76, 102, 128):
        y = A(x, 5); c.poly(rrect_pts(x - 3, y - 15, x + 3, y - 6, 1), (222, 212, 200), OL, 1.4)
    for i, x in enumerate(np.linspace(30, 122, 9)):  # 난간의 덩굴꽃
        y = A(x, -5 + 2 * math.sin(i * 2)); leaf(c, x - 3, y + 1, 3.6, 30 * i, (128, 184, 92)); bloom(c, x, y, 3.7, [(252, 176, 196), WHITE, (255, 222, 130)][i % 3], (246, 196, 80) if i % 3 != 2 else (226, 130, 80))
    x, y = 77, 52  # 다리 밑의 오리
    c.arc(x, y + 4.6, 15, 3.4, 0, 180, WHITE, 1.2)
    c.blob([(x - 11, y - 3), (x - 4, y - 3.4), (x + 6, y - 2), (x + 9, y + 2), (x + 4, y + 5.4), (x - 7, y + 5)], (255, 220, 104), OL, 1.5, n=6)
    c.ellipse(x + 5, y - 6.6, 5.4, 5.2, (255, 226, 120), OL, 1.5); c.poly([(x + 9.4, y - 7), (x + 14, y - 5.4), (x + 9.4, y - 4)], (246, 150, 74), OL, 1.1)
    c.dot(x + 6.8, y - 7.4, 1, OL); c.ellipse(x + 5.4, y - 4.6, 1.5, 0.9, (250, 160, 120), None); c.arc(x - 3.4, y - 0.6, 4, 2.8, 10, 170, (224, 168, 60), 1.2)
    lilypad(c, 116, 62, 10, 30); lilypad(c, 34, 63, 9, 170); lotus(c, 117, 61, 7)
    _stones(c, 78, 52, 69, 17.6, 168, 12, 15, 9, (6, 8.4))
    for x, y in ((8, 68), (149, 69), (100, 75)):
        grass_tuft(c, x, y, 9, 0)
    return c.result()


# 개구리가 앉는 연잎(연못 그림 좌표). lib/screens/burrow_effects.dart의 _frogs와 같다.
PADS = ((39, 47, 17), (113, 45, 15), (78, 60, 14))


def pond_4():
    """개구리 합창 연못: 연잎 무대와 부들, 물가의 음표 푯말. 개구리는 frog_*."""
    c = Canvas(156, 76, 6, 3)
    shadow(c, 78, 53, 75, 20, 50)
    for x, y, h, l in ((62, 33, 26, -3), (72, 32, 30, 0), (134, 38, 34, 5), (145, 42, 27, 6), (16, 40, 30, -5)):
        _reed(c, x, y, h, l)
    _stones(c, 78, 48, 67, 21, 185, 355, 13, 13, (6, 8.4))
    _water(c, 78, 51, 65, 21, 15)
    for (x, y, r), a in zip(PADS, (215, -30, 60)):
        c.ellipse(x + 1, y + 2.6, r * 1.03, r * 0.6, WAD, None); lilypad(c, x, y, r, a)
    lilypad(c, 62, 42, 6.6, 120); lilypad(c, 91, 40, 5.6, 30)
    lotus(c, 58, 63, 8.6); lotus(c, 101, 64, 7, (255, 244, 220)); lotus(c, 84, 40, 5, (252, 206, 220))
    _stones(c, 78, 51, 69, 18.4, 170, 10, 15, 16, (6.4, 8.8))
    for x, y in ((8, 68), (150, 70), (52, 75), (110, 75)):
        grass_tuft(c, x, y, 9, 0)
    for x, y, col in ((18, 71, (252, 178, 196)), (138, 72, (255, 222, 130))):
        bloom(c, x, y, 4, col, (246, 196, 80))
    return c.result()


FROG = {"a": ((136, 204, 104), (188, 232, 140), (88, 152, 76)), "b": ((116, 200, 172), (176, 234, 210), (70, 146, 128)), "c": ((236, 208, 96), (252, 236, 160), (196, 150, 60))}


def frog(kind, k):
    """앞을 보는 개구리(44×42). 0 앉기, 1 눈 깜빡, 2 숨 들이쉬기, 3~5 울음주머니가 커짐, 6 입 벌려 노래, 7 웅크림, 8 뛰어오름, 9 떨어짐."""
    k = int(k); G, GL_, GD = FROG[kind]
    c = Canvas(44, 42, 9, 3)
    X, B = 22, 38
    sq = {0: 0, 1: 0.1, 2: -0.9, 3: -0.5, 4: 0, 5: 0.6, 6: -1.4, 7: 3.6, 8: -3, 9: -2}[k]  # 눌린 정도
    bag = {3: 3.6, 4: 6.2, 5: 8.6}.get(k, 0)
    if k in (8, 9):  # 공중
        up = k == 8
        for sg in (-1, 1):  # 뒷다리: 오를 때는 아래로 쭉, 내릴 때는 옆으로 벌린다
            q = curve((X + sg * 7, 27), (X + sg * 10, 32), (X + sg * (7 if up else 15), 38 if up else 34))
            c.line(q, OL, 6); c.line(q, G, 3.4)
            fx_, fy = q[-1]
            for d in (-3, 0, 3):
                c.ellipse(fx_ + d + sg * 1.4, fy + 1.4, 1.7, 1.5, GL_, OL, 1)
            q = curve((X + sg * 8, 21), (X + sg * 13, 19 if up else 17), (X + sg * 16, 22 if up else 12))
            c.line(q, OL, 5); c.line(q, G, 2.6); c.ellipse(q[-1][0], q[-1][1], 2.4, 2.2, GL_, OL, 1.1)
        by, bw, bh = 21, 12, 11
    else:
        by, bw, bh = B - 11 + sq * 0.6, 13 + sq * 0.5, 11 - sq * 0.6
        for sg in (-1, 1):  # 접은 뒷다리
            c.ellipse(X + sg * (12.6 + sq * 0.4), B - 6.4, 6.4, 5.8, mix(G, GD, 0.35), OL, 1.5, angle=sg * -18)
            for d in (-3.2, 0, 3.2):
                c.ellipse(X + sg * (14.4 + sq * 0.4) + d, B - 0.6, 2, 1.6, GL_, OL, 1.1)
    body = catmull([(X - bw * 0.7, by + bh), (X - bw, by + bh * 0.3), (X - bw * 0.94, by - bh * 0.5), (X - bw * 0.5, by - bh * 0.9), (X, by - bh * 0.84), (X + bw * 0.5, by - bh * 0.9), (X + bw * 0.94, by - bh * 0.5), (X + bw, by + bh * 0.3), (X + bw * 0.7, by + bh)], n=8)
    c.poly(body, G, OL, 1.7)
    c.poly([(X + (x - X) * 0.62, by + (y - by) * 0.62 + bh * 0.36) for x, y in body], mix(GL_, WHITE, 0.55), None)
    for x, y, r in ((-0.72, -0.1, 1.5), (0.76, 0.0, 1.3), (-0.6, 0.26, 1.0)):
        c.dot(X + bw * x, by + bh * y, r, GD)
    ey = by - bh * 0.92
    for sg in (-1, 1):
        x = X + sg * 6.6
        c.dot(x, ey, 5.2, OL); c.dot(x, ey, 3.8, G)
        if k in (1, 6, 5):  # 감은 눈
            c.arc(x, ey + (0.6 if k == 1 else 1.2), 2.4, 2.0, 200 if k != 1 else 20, 340 if k != 1 else 160, OL, 1.3)
        else:
            c.dot(x, ey - 0.2, 3.1, WHITE); c.dot(x + sg * -0.4, ey + (0.1 if k != 8 else -0.8), 2.1, (52, 36, 30)); c.dot(x - 0.9, ey - 1, 0.8, WHITE)
        c.ellipse(X + sg * 8.8, by - bh * 0.26, 2.2, 1.4, (250, 158, 132), None)
    my = by - bh * 0.36
    if k == 6:
        c.ellipse(X, my + 2.4, 5.6, 4.6, (128, 52, 48), OL, 1.4); c.ellipse(X, my + 4.8, 3.6, 1.9, (246, 138, 130), None)
    elif k in (8, 9):
        c.ellipse(X, my + 1, 2.6, 2.2, (128, 52, 48), OL, 1.2)
    else:
        q = [(X + 6.6 * t, my + 2.4 * (1 - t * t) - 0.4) for t in np.linspace(-1, 1, 16)]
        c.line(q, OL, 1.4)
    if bag:
        y = my + 3 + bag * 0.62
        c.ellipse(X, y, bag * 1.18, bag, (255, 236, 214), OL, 1.6)
        c.ellipse(X - bag * 0.36, y - bag * 0.36, bag * 0.34, bag * 0.24, WHITE, None, angle=-24)
        c.arc(X, y, bag * 0.84, bag * 0.74, 20, 100, (236, 190, 160), 1.2)
        q = [(X + 6.6 * t, my + 1.6 * (1 - t * t) - 0.4) for t in np.linspace(-1, 1, 16)]
        c.line(q, OL, 1.4)
    if k not in (8, 9):
        for sg in (-1, 1):  # 앞다리
            q = curve((X + sg * 7, B - 9 + sq * 0.7), (X + sg * 8.4, B - 5), (X + sg * 6.4, B - 1))
            c.line(q, OL, 5); c.line(q, G, 2.7)
            for d in (-2.6, 0, 2.6):
                c.ellipse(X + sg * 6 + d, B, 1.7, 1.5, GL_, OL, 1.0)
    if kind == "a":  # 노래를 이끄는 개구리의 나비넥타이
        y = by - bh * 0.02 if not bag else 99
        if k < 7 and not bag and k != 6:
            for sg in (-1, 1):
                c.poly([(X, y + 1), (X + sg * 5, y - 1.6), (X + sg * 5, y + 3.8)], (240, 104, 104), OL, 1.1)
            c.dot(X, y + 1, 1.5, (255, 214, 110))
    elif kind == "c":  # 머리에 꽃
        bloom(c, X + 0.4, ey - 1.6, 3.8, (252, 170, 196), (255, 238, 170))
    return c.result()


def ripple(k):
    """번지는 물결 여덟 장(60×26). 처음에는 물방울이 튀고 고리가 커지며 옅어진다."""
    k = int(k); t = (k + 0.6) / 8
    c = Canvas(60, 26, 8, 3)
    for j, lag in enumerate((0, 0.3)):
        u = t - lag
        if u <= 0:
            continue
        r = 5 + 24 * (1 - (1 - u) ** 1.7); w = 2.4 * (1 - u) ** 0.8 + 0.3
        c.arc(30, 14, r, r * 0.38, 0, 360, (246, 255, 255), w)
        c.arc(30, 14 + 1, r, r * 0.38, 20, 160, (112, 190, 216), w * 0.5)
    if k < 4:
        for i, (dx, h) in enumerate(((-9, 7), (-4, 11), (3, 12), (9, 8))):
            v = (k + 0.5) / 4; x = 30 + dx * (0.5 + v); y = 13 - h * 4 * v * (1 - v)
            c.ellipse(x, y, 1.7 - v * 0.8, 2.1 - v, (232, 250, 255), (92, 164, 200), 0.8)
    return c.result()


def note(k):
    """개구리 입에서 나오는 음표 세 가지(20×20)."""
    k = int(k); col = ((246, 132, 140), (116, 168, 240), (250, 186, 84))[k]
    c = Canvas(20, 20, 12, 3)
    for w, cc in ((3.6, OL), (1.7, col)):
        if k == 1:
            c.line([(6.2, 14), (6.2, 5.4), (15, 3.6), (15, 12.4)], cc, w); c.line([(6.2, 7), (15, 5.2)], cc, w)
        else:
            c.line([(9.6, 14.6), (9.6, 4)], cc, w); c.line(curve((9.6, 4), (12.4, 6), (15, 9.4)), cc, w)
    for x, y in (((4.4, 14.6), (13.2, 13)) if k == 1 else ((7.6, 15),)):
        c.ellipse(x, y, 3.3, 2.6, col, OL, 1.1, angle=-20); c.ellipse(x - 1, y - 0.8, 1, 0.6, WHITE, None)
    return c.result()


# ---------------------------------------------------------------- 쉼터 (136×150)


def swing_1():
    """통나무 벤치와 새집."""
    c = Canvas(136, 150, 5, 3)
    shadow(c, 68, 140, 62, 7, 80)
    c.poly(rrect_pts(106, 52, 113, 140, 2), W3, OL, 1.6); c.line([(108.4, 56), (108.4, 136)], W1, 1.6)  # 새집
    c.poly([(94, 34), (125, 34), (123, 60), (96, 60)], (250, 206, 150), OL, 1.7); c.poly([(116, 35), (125, 35), (123, 60), (116, 60)], (228, 172, 112), None)
    c.poly([(96, 37), (109.5, 23), (123, 37)], (250, 206, 150), None)
    c.poly([(88, 37), (109.5, 16), (131, 37), (126, 40), (109.5, 24), (93, 40)], (236, 120, 108), OL, 1.7); c.line([(95, 33), (109, 19.6)], (255, 186, 166), 1.7)
    c.dot(109, 46, 5.4, OL); c.dot(109, 46, 4.2, (96, 62, 46)); c.line([(109, 55), (109, 60)], OL, 2)
    c.ellipse(109, 47, 3.4, 3, (134, 188, 238), None); c.dot(107.8, 46.2, 0.8, OL); c.dot(110.4, 46.2, 0.8, OL); c.poly([(108.2, 47.4), (110.2, 47.4), (109.2, 49)], (250, 176, 76), None)
    for x in (22, 86):  # 벤치
        c.poly(rrect_pts(x - 7, 118, x + 7, 142, 4), (168, 118, 78), OL, 1.7); c.line([(x - 3.4, 124), (x - 3.4, 138)], W2, 1.6)
    c.poly(rrect_pts(6, 104, 102, 122, 8), W1, OL, 1.8); c.line([(14, 108), (90, 108)], W2, 2.4); c.line([(14, 117), (90, 117)], W3, 1.6); c.line([(34, 112.6), (62, 112.6)], W3, 1.2)
    for x in (22, 84):
        c.poly(rrect_pts(x - 4, 76, x + 4, 108, 2.4), W3, OL, 1.6)
    c.poly(rrect_pts(8, 76, 98, 92, 7), W1, OL, 1.8); c.line([(16, 80), (88, 80)], W2, 2.2); c.line([(18, 88), (86, 88)], W3, 1.5); heart(c, 53, 83, 5, (246, 150, 146), OL, 1.2)
    c.ellipse(100, 113, 5.6, 8.8, (246, 218, 170), OL, 1.6); c.ellipse(100, 113, 3, 5.2, (226, 184, 128), None); c.ellipse(100, 113, 1.2, 2.2, (190, 138, 90), None)
    c.poly(catmull([(15, 104), (16, 92), (30, 91), (33, 103), (25, 106)], n=6), (176, 212, 240), OL, 1.6); c.line([(19, 96), (29, 95)], WHITE, 1.4); flower(c, 24, 100, 3.6, WHITE, (246, 200, 84))
    for x, y in ((12, 143), (52, 142), (100, 144), (122, 143)):
        grass_tuft(c, x, y, 11, 4)
    bloom(c, 38, 141, 4.4, (252, 180, 196), (246, 196, 80)); bloom(c, 128, 144, 3.8, WHITE, (246, 196, 80))
    return c.result()


def swing_2():
    """기둥 사이에 건 줄무늬 해먹."""
    c = Canvas(136, 150, 5, 3)
    shadow(c, 68, 141, 62, 7, 80)
    for x, sg in ((14, 1), (122, -1)):
        c.poly([(x - 5, 36), (x + 5, 36), (x + 6, 142), (x - 6, 142)], (168, 118, 78), OL, 1.7); c.line([(x - 2, 42), (x - 2, 138)], W2, 1.7); c.ellipse(x, 36, 5.6, 3, W2, OL, 1.5)
        for y in (60, 63.6, 67.2):
            c.line([(x - 6, y), (x + 6, y)], OL, 3); c.line([(x - 5.4, y), (x + 5.4, y)], CR, 1.5)
        for i in range(5):  # 부챗살 줄
            c.line([(x + sg * 5, 63), (x + sg * 19, 78 + i * 5.2)], OL, 1.9); c.line([(x + sg * 5, 63), (x + sg * 19, 78 + i * 5.2)], CR, 0.8)
    top = lambda t: 77 + 25 * 4 * t * (1 - t)
    bot = lambda t: 99 + 33 * 4 * t * (1 - t)
    X = lambda t: 32 + 72 * t
    T = np.linspace(0, 1, 50)
    c.poly([(X(t), top(t)) for t in T] + [(X(t), bot(t)) for t in T[::-1]], (255, 236, 200), OL, 1.8)
    cols = [(250, 160, 138), (255, 248, 230), (134, 200, 206), (255, 248, 230), (255, 214, 124), (255, 248, 230), (250, 160, 138), (255, 248, 230), (134, 200, 206)]
    for i, col in enumerate(cols):
        a = np.linspace(i / 9, (i + 1) / 9, 9)
        c.poly([(X(t), top(t)) for t in a] + [(X(t), bot(t)) for t in a[::-1]], col, None)
    soft(c, [(X(t), bot(t) - 9 * math.sin(math.pi * t)) for t in T] + [(X(t), bot(t) - 0.6) for t in T[::-1]], (150, 92, 90), 60, 0.8)
    c.poly([(X(t), top(t)) for t in T] + [(X(t), bot(t)) for t in T[::-1]], None, OL, 1.8)
    c.line([(X(t), top(t) + 3) for t in T[3:-3]], WHITE, 1.4)
    for t in np.linspace(0.06, 0.94, 12):
        c.line([(X(t), bot(t) + 1), (X(t), bot(t) + 6.4)], OL, 2.4); c.line([(X(t), bot(t) + 1), (X(t), bot(t) + 5.8)], CR, 1)
    c.poly(catmull([(38, 86), (52, 85), (61, 96), (57, 107), (42, 101), (36, 94)], n=6), (252, 196, 208), OL, 1.6); heart(c, 48.6, 96, 4, WHITE, None); c.line([(42, 89), (51, 89)], WHITE, 1.4)
    c.poly(catmull([(80, 105), (98, 91), (103, 96), (87, 110)], n=5), (150, 180, 236), OL, 1.5)  # 책
    c.line([(84, 106), (99, 94.6)], WHITE, 1.3)
    for x, y in ((14, 143), (30, 144), (106, 144), (124, 143)):
        grass_tuft(c, x, y, 11, 3)
    for x, col in ((22, (255, 222, 130)), (114, (252, 180, 196))):
        bloom(c, x, 142, 4.4, col, (226, 130, 80) if x == 22 else (246, 196, 80))
    # 매달린 유리병 등
    c.line([(14, 36), (30, 40)], OL, 2); c.line([(30, 40), (30, 46)], OL, 1.3); glow(c, 30, 54, 12, 13, (255, 226, 130), 150, 4)
    c.poly(rrect_pts(25, 46, 35, 62, 3), (255, 240, 176), OL, 1.4); c.poly(rrect_pts(26, 44.4, 34, 48, 1), W3, OL, 1.1); c.dot(30, 55, 2.2, WHITE)
    return c.result()


def swing_3():
    """줄무늬 파라솔 아래 누울 의자와 주스."""
    c = Canvas(136, 150, 5, 3)
    shadow(c, 70, 141, 64, 7, 80)
    c.line([(76, 20), (76, 140)], OL, 5.4); c.line([(76, 20), (76, 139)], (250, 236, 210), 2.8)
    # 파라솔
    N = 6; rim = lambda t: (6 + 126 * t, 56 - 6 * math.sin(math.pi * t))
    cols = [(248, 134, 126), (255, 248, 232)]
    up = [(69 + 63 * -math.cos(math.pi * t), 54 - 44 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 40)]
    for i in range(N):
        a, b = i / N, (i + 1) / N
        L = curve((69, 9), (69 + (rim(a)[0] - 69) * 0.72, 9 + (rim(a)[1] - 9) * 0.34 + 0), rim(a))
        R_ = curve((69, 9), (69 + (rim(b)[0] - 69) * 0.72, 9 + (rim(b)[1] - 9) * 0.34 + 0), rim(b))
        x0, y0 = rim(a); x1, y1 = rim(b)
        sc = [(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + 7 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 12)]
        c.poly(L + sc + R_[::-1], cols[i % 2] if i < 3 else mix(cols[i % 2], (150, 90, 110), 0.12), OL, 1.6)
    c.line(curve((22, 42), (34, 25), (54, 15)), (255, 255, 255), 2.4)
    c.line([(69, 10), (69, 4)], OL, 3.4); c.dot(69, 4, 3.6, OL); c.dot(69, 4, 2.4, (255, 214, 110))
    # 의자
    for a, b in (((24, 116), (18, 141)), ((62, 122), (68, 141)), ((100, 124), (104, 141))):
        c.line([a, b], OL, 5.4); c.line([a, b], W1, 3)
    c.poly([(8, 78), (22, 74), (46, 112), (112, 114), (112, 124), (38, 124)], W1, OL, 1.8); c.line([(12, 80), (42, 119), (108, 119.4)], W2, 1.8)
    c.poly(catmull([(10, 75), (23, 70), (34, 86), (47, 105), (32, 111), (20, 92)], n=8), (138, 206, 214), OL, 1.7)
    c.poly(catmull([(38, 107), (60, 104), (106, 106), (112, 111), (104, 117), (44, 117), (36, 112)], n=8), (138, 206, 214), OL, 1.7)
    for a, b in (((15, 84), (29, 78)), ((22, 95), (36, 89)), ((29, 105), (43, 99))):
        c.line([a, b], WHITE, 3)
    for x in (56, 70, 84, 98):
        c.line([(x, 106), (x - 1, 116)], WHITE, 3)
    c.poly(catmull([(11, 74), (20, 66), (30, 76), (22, 86), (13, 83)], n=6), (255, 220, 130), OL, 1.5); flower(c, 20, 76, 4, WHITE, (246, 160, 90))
    # 탁자와 주스
    c.line([(120, 116), (120, 141)], OL, 5); c.line([(120, 116), (120, 140)], W3, 2.6); c.ellipse(120, 141, 8, 2.6, W3, OL, 1.4)
    c.ellipse(120, 114, 15, 5, W2, OL, 1.6); c.ellipse(120, 113, 12, 3.2, (252, 238, 206), None)
    c.line([(118, 98), (124, 84)], OL, 2.6); c.line([(118, 98), (124, 84)], (246, 130, 130), 1.2)
    c.poly([(111, 94), (125, 94), (123, 112), (113, 112)], (255, 186, 96), OL, 1.6); c.poly([(112, 95), (124, 95), (123.6, 99), (112.4, 99)], (255, 240, 200), None); c.line([(114.4, 100), (115.4, 109)], (255, 232, 180), 1.6)
    c.dot(126, 94, 5, OL); c.dot(126, 94, 3.8, (255, 206, 90)); c.dot(126, 94, 2.4, (255, 236, 160))
    for x, y in ((10, 143), (50, 144), (86, 144), (130, 145)):
        grass_tuft(c, x, y, 10, 4)
    bloom(c, 40, 143, 4.2, (255, 222, 130), (226, 130, 80)); bloom(c, 94, 144, 4, (252, 180, 196), (246, 196, 80))
    return c.result()


def swing_4():
    """꽃 그네의 틀: 하얀 아치와 장미 넝쿨. 그네와 병아리는 gswing_*."""
    c = Canvas(136, 150, 5, 3)
    shadow(c, 68, 141, 62, 7, 80)
    F, FD = (255, 250, 240), (222, 212, 206)
    for sg in (-1, 1):  # 뒤로 벌어진 다리
        q = [(68 + sg * 46, 32), (68 + sg * 60, 140)]
        c.line(q, OL, 8); c.line(q, FD, 5)
        q = [(68 + sg * 46, 30), (68 + sg * 50, 143)]
        c.line(q, OL, 9); c.line(q, F, 6); c.line([(x + 1.8, y) for x, y in q], FD, 1.6)
        c.line([(68 + sg * 49, 112), (68 + sg * 57, 112)], OL, 5); c.line([(68 + sg * 49, 112), (68 + sg * 57, 112)], F, 2.4)
    top = [(68 + 50 * math.cos(t), 34 - 19 * math.sin(t)) for t in np.linspace(0, math.pi, 40)]
    c.line(top, OL, 9.6); c.line(top, F, 6.4); c.line([(x, y + 1.6) for x, y in top], FD, 1.4)
    rnd = random.Random(3)
    path = [(16, 104), (20, 78), (20, 54), (24, 32), (38, 21), (54, 15), (68, 14), (84, 15), (100, 22), (112, 33), (116, 54), (116, 74), (121, 98)]
    P = catmull(path, closed=False, n=10)
    c.line(P, (86, 128, 66), 2.6)
    for x, y in P[::3]:
        for _ in range(3):
            leaf(c, x + rnd.uniform(-7, 7), y + rnd.uniform(-6, 6), rnd.uniform(4, 6), rnd.uniform(0, 180), rnd.choice([(126, 184, 92), (158, 208, 112), (98, 156, 78)]))
    for i, (x, y) in enumerate(P[2::7]):
        big = 26 < i * 7 < 90
        (_rose if i % 2 == 0 else lambda c, x, y, r, col: bloom(c, x, y, r * 0.96, col, (246, 196, 80)))(c, x + rnd.uniform(-3, 3), y + rnd.uniform(-2, 2), rnd.uniform(5.6, 7.4) * (1.08 if big else 0.86), [(248, 142, 160), WHITE, (255, 206, 150), (206, 176, 244)][i % 4])
    for x in (42, 94):  # 그넷줄 고리
        c.arc(x, 24.6, 2.8, 2.8, 0, 360, OL, 2.2)
    for x, y in ((14, 144), (30, 145), (106, 145), (124, 144)):
        grass_tuft(c, x, y, 11, 3)
    for x, col in ((22, (252, 178, 196)), (114, (255, 222, 130)), (128, WHITE)):
        bloom(c, x, 143, 4.4, col, (246, 196, 80) if x != 114 else (226, 130, 80))
    return c.result()


def _chick(c, x, y, a, lean, ph):
    """그네에 앉은 병아리. ph는 그네의 박자, lean은 몸이 쏠리는 정도."""
    R = lambda u, v: (x + u * math.cos(a) - v * math.sin(a), y + u * math.sin(a) + v * math.cos(a))
    Y, YL, YD = (255, 218, 98), (255, 240, 166), (232, 172, 66)
    kick = 3.4 * math.cos(ph)  # 발을 구른다
    for sg in (-1, 1):
        q = [R(sg * 5, 2), R(sg * 5 + kick * 0.8, 9 - abs(kick) * 0.4)]
        c.line(q, OL, 3.6); c.line(q, (248, 158, 78), 1.8); p, r = q[-1]
        c.ellipse(p + kick * 0.3, r + 0.6, 3.6, 1.9, (248, 158, 78), OL, 1.1)
    hx = lean * 2.4
    c.blob([R(-12, -2), R(-10 + hx * 0.3, -14), R(-9 + hx, -26), R(hx, -32), R(9 + hx, -26), R(10 + hx * 0.3, -14), R(12, -2), R(0, 3)], Y, OL, 1.8, n=10)
    c.blob([R(-7, -2), R(-6, -10), R(0, -13), R(6, -10), R(7, -2), R(0, 1)], YL, None, 0, n=8)
    for i, d in enumerate((-3, 0.4, 3.6)):  # 볏 깃털은 바람에 뒤로 눕는다
        q = curve(R(hx + d * 0.5, -31), R(hx + d - lean * 1.6, -36), R(hx + d * 1.5 - lean * 4.6, -39 + abs(d) * 0.5))
        c.line(q, OL, 2.6); c.line(q, Y, 1.2)
    up = 2.6 * max(0, math.sin(ph))
    for sg in (-1, 1):  # 날개로 줄을 잡는다
        c.blob([R(sg * 9.4, -15), R(sg * 15, -19 - up), R(sg * 20, -20 - up), R(sg * 16, -13), R(sg * 10, -8)], mix(Y, YD, 0.35), OL, 1.5, n=8)
    happy = abs(math.sin(ph)) > 0.86
    for sg in (-1, 1):
        ex, ey = R(hx * 1.2 + sg * 4.6, -23)
        if happy:
            c.arc(ex, ey + 0.8, 1.9, 1.8, 200, 340, OL, 1.3)
        else:
            c.dot(ex, ey, 1.8, (52, 36, 30)); c.dot(ex - 0.5, ey - 0.6, 0.6, WHITE)
        q = R(hx * 1.2 + sg * 7.6, -19.4); c.ellipse(*q, 2.1, 1.4, (250, 160, 128), None)
    c.poly([R(hx * 1.3 - 2.6, -21), R(hx * 1.3 + 2.6, -21), R(hx * 1.3, -17)], (250, 150, 74), OL, 1.1)
    if happy:
        c.poly([R(hx * 1.3 - 1.8, -18.4), R(hx * 1.3 + 1.8, -18.4), R(hx * 1.3, -15)], (214, 92, 72), OL, 0.9)


def gswing(k, N=24):
    """꽃 그네 한 바퀴 스물네 장(136×150): 줄·앉을깨·병아리와 뒤따라 흔들리는 리본."""
    ph = int(k) * TAU / N
    c = Canvas(136, 150, 5, 3)
    th = math.radians(17) * math.sin(ph)
    vel = math.cos(ph)
    L = 88
    dx, dy = L * math.sin(th), L * math.cos(th)
    a, b = (42, 26), (94, 26)
    A, B = (a[0] + dx + 2, a[1] + dy), (b[0] + dx - 2, b[1] + dy - 0.0)
    tilt = -th * 0.34
    cx, cy = (A[0] + B[0]) / 2, (A[1] + B[1]) / 2
    S = lambda u, v: (cx + u * math.cos(tilt) - v * math.sin(tilt), cy + u * math.sin(tilt) + v * math.cos(tilt))
    shadow(c, 68 + dx * 0.9, 142, 22 - abs(th) * 14, 3.4, 70)
    for p, q in ((a, S(-24, 0)), (b, S(24, 0))):
        bow = -vel * 2.4  # 줄이 살짝 휜다
        Q = [(p[0] + (q[0] - p[0]) * t + bow * math.sin(math.pi * t), p[1] + (q[1] - p[1]) * t) for t in np.linspace(0, 1, 30)]
        c.line(Q, OL, 3.8); c.line(Q, (236, 208, 158), 1.8)
        for i in range(4, 29, 4):
            x, y = Q[i]; leaf(c, x + (3 if i % 8 else -3), y, 3.6, 40 if i % 8 else 140, (134, 190, 98))
            if i in (8, 16, 24):
                bloom(c, x, y, 3.9, [(252, 176, 196), WHITE, (255, 222, 130)][i // 8 - 1], (246, 196, 80) if i != 24 else (226, 130, 80))
    # 앉을깨에서 늘어진 리본: 그네보다 한 박자 늦다
    for sg in (-1, 1):
        x, y = S(sg * 24, 4); lag = -11 * math.cos(ph - 0.5)
        Q = curve((x, y), (x + lag * 0.3, y + 8), (x + lag * 0.8 + 1.6 * math.sin(ph * 2 + sg), y + 15), (x + lag * 1.15, y + 20))
        c.line(Q, OL, 4); c.line(Q, (250, 160, 172), 2)
    c.poly([S(-27, -3), S(27, -3), S(27, 4), S(-27, 4)], W1, OL, 1.7); c.line([S(-25, -0.8), S(25, -0.8)], W2, 1.7)
    for sg in (-1, 1):
        x, y = S(sg * 24, 1)
        for q in (-1, 1):
            c.poly([(x, y), (x + q * 5.6, y - 3.4), (x + q * 5.6, y + 3.4)], (250, 160, 172), OL, 1.1)
        c.dot(x, y, 1.9, (255, 206, 212))
    x, y = S(0, -4)
    _chick(c, x, y, tilt, -vel * 1.0, ph)
    return c.result()


# ---------------------------------------------------------------- 꽃밭 (136×62)


def _soil(c, y0=44, col=(158, 112, 80)):
    """흙 두둑."""
    P = catmull([(5, 56), (8, y0 + 1), (26, y0 - 2), (50, y0), (76, y0 - 2), (104, y0), (126, y0 - 1), (131, 56), (110, 60), (68, 60.6), (26, 60)], n=8)
    c.poly(P, mix(col, OL, 0.25), OL, 1.6); c.poly([(x, y - 2.4 if y > 52 else y + 1) for x, y in P], col, None)
    c.line([(x, y + 2) for x, y in P[12:46]], mix(col, (255, 220, 170), 0.36), 1.6)
    rnd = random.Random(2)
    for _ in range(16):
        c.ellipse(rnd.uniform(14, 122), rnd.uniform(y0 + 4, 56), rnd.uniform(1, 2.2), 0.9, mix(col, OL, 0.34), None)


def gbed_1():
    c = Canvas(136, 62, 6, 3)
    shadow(c, 68, 56, 64, 5, 60)
    _soil(c)
    rnd = random.Random(6)
    for i in range(20):
        x = 11 + i * 6; y = 48 + rnd.uniform(-2, 6)
        grass_tuft(c, x, y, rnd.uniform(8, 12), rnd.uniform(-8, 8))
    pts = [(13 + i * 10.6 + rnd.uniform(-1.5, 1.5), 27 + 9 * (i % 2) + rnd.uniform(-3, 3)) for i in range(11)]
    for x, y in pts:
        c.line([(x, y), (x + 1, 52)], (78, 124, 60), 2.4); c.line([(x, y), (x + 1, 52)], (134, 188, 92), 1.1); leaf(c, x + 4, y + 13, 4.4, -30, (134, 188, 92))
    for i, (x, y) in enumerate(pts):
        r = 8 if i % 2 else 7
        n = 11
        for w, cc in ((r * 0.3, OL), (r * 0.18, WHITE if i % 4 else (255, 240, 214))):
            for j in range(n):
                a = j * TAU / n; c.ellipse(x + r * 0.62 * math.cos(a), y + r * 0.56 * math.sin(a), r * 0.36 + (0.9 if cc == OL else 0), w + (0.4 if cc == OL else 0.5), cc, None, angle=math.degrees(a))
        c.ellipse(x, y, r * 0.36, r * 0.33, (255, 206, 84), (206, 140, 60), 0.9); c.dot(x - 0.8, y - 0.8, 0.8, (255, 240, 170))
    return c.result()


def gbed_2():
    """당근 텃밭과 푯말."""
    c = Canvas(136, 62, 6, 3)
    shadow(c, 68, 56, 64, 5, 60)
    c.poly(rrect_pts(112, 20, 116.6, 52, 1), W3, OL, 1.4)
    c.poly(rrect_pts(98, 8, 131, 27, 3), W2, OL, 1.7); c.line([(102, 23.6), (127, 23.6)], W1, 1.4)
    c.poly(catmull([(111, 13), (118, 14), (116, 20), (109, 24), (107.6, 22.4)], n=5), (250, 150, 76), OL, 1.2); leaf(c, 120, 12.6, 3.6, -30, (126, 184, 92)); leaf(c, 118, 11, 3.2, -70, (126, 184, 92))
    _soil(c, 42)
    for x0, x1, y in ((10, 126, 50),):
        c.line([(x, y + 1.2 * math.sin(x / 5)) for x in range(x0, x1, 3)], (122, 82, 58), 1.6)
    for i, x in enumerate((17, 36, 55, 74, 93)):
        y = 45 + (i % 2) * 5; up = (0, 6, 1, 0, 4)[i]
        for a, L in ((-38, 17), (38, 17), (-18, 22), (18, 22), (0, 25)):  # 잎
            t = math.radians(a); q = curve((x, y - 5 - up), (x + math.sin(t) * L * 0.5, y - 5 - up - L * 0.6), (x + math.sin(t) * L, y - 5 - up - math.cos(t) * L))
            c.line(q, (70, 122, 58), 2.4); c.line(q, (130, 190, 90), 1.1)
            for j in range(5, len(q), 6):
                for sg in (-1, 1):
                    leaf(c, q[j][0] + sg * 2.4, q[j][1] - 0.6, 3.2, a - 90 + sg * 44, (142, 200, 98) if a else (160, 214, 112))
        c.poly(catmull([(x - 6.6, y - 4 - up), (x, y - 7.4 - up), (x + 6.6, y - 4 - up), (x + 5.4, y + 2), (x - 5.4, y + 2)], n=6), (250, 150, 74), OL, 1.6)
        c.line([(x - 3.6, y - 3 - up), (x - 0.6, y - 3 - up)], (255, 204, 140), 1.6); c.line([(x + 1, y - 0.4 - up * 0.4), (x + 4, y - 0.4 - up * 0.4)], (216, 110, 50), 1.2)
        c.ellipse(x, y + 2.6, 8.6, 2.8, (158, 112, 80), OL, 1.3); c.ellipse(x, y + 3.6, 8, 2.2, (158, 112, 80), None)
    for x in (8, 128):
        grass_tuft(c, x, 60, 9, 0)
    return c.result()


def gbed_3():
    """벽돌을 두른 장미 꽃밭."""
    c = Canvas(136, 62, 6, 3)
    shadow(c, 68, 56, 65, 5, 60)
    foliage(c, [(20, 38, 13), (116, 38, 13), (40, 33, 15), (96, 33, 15), (68, 30, 17), (54, 42, 13), (84, 42, 13)], (104, 166, 84), (150, 204, 108), (72, 126, 68), (48, 84, 48), 1.7, 6, False)
    rnd = random.Random(9)
    for _ in range(46):
        leaf(c, rnd.uniform(12, 124), rnd.uniform(24, 48), rnd.uniform(3, 4.4), rnd.uniform(0, 180), rnd.choice([(126, 186, 92), (150, 204, 108), (92, 150, 76)]))
    spots = [(18, 33, 6.6), (33, 24, 7.4), (49, 32, 7), (62, 19, 8.4), (78, 29, 7.4), (93, 21, 7.8), (106, 31, 6.8), (121, 34, 6.2), (30, 40, 6), (66, 40, 6.8), (92, 41, 6.2)]
    cols = [(240, 92, 108), (255, 172, 186), (255, 250, 238), (240, 92, 108), (255, 206, 130), (255, 160, 176)]
    for i, (x, y, r) in enumerate(spots):
        _rose(c, x, y, r, cols[i % 6])
    c.poly(rrect_pts(4, 45, 132, 60, 3), (226, 140, 112), OL, 1.7)
    c.line([(5, 52.6), (131, 52.6)], (246, 220, 200), 1.6)
    for i in range(7):
        x = 13 + i * 18.6; c.line([(x, 46.4), (x, 52)], (246, 220, 200), 1.5)
        if x + 9 < 130:
            c.line([(x + 9.3, 53), (x + 9.3, 59)], (246, 220, 200), 1.5)
    for x, y in ((18, 47.6), (55, 47.6), (92, 47.6), (28, 54.6), (66, 54.6), (102, 54.6)):
        c.line([(x, y + 0.4), (x + 8, y + 0.4)], (250, 184, 154), 1.4)
    c.poly(rrect_pts(4, 45, 132, 60, 3), None, OL, 1.7)
    return c.result()


TUL = [(250, 128, 138), (255, 206, 106), (206, 164, 246), (255, 168, 122), (250, 164, 196), (255, 250, 238)]


def gbed_4():
    """나비 튤립밭의 두둑과 하얀 테두리. 튤립은 tulip_*, 나비는 bfly_*."""
    c = Canvas(136, 62, 6, 3)
    shadow(c, 68, 56, 65, 5, 60)
    _soil(c, 42)
    return c.result()


def tulip(k, N=16):
    """바람결이 왼쪽에서 오른쪽으로 지나가는 튤립밭 한 바퀴(136×62)."""
    ph = int(k) * TAU / N
    c = Canvas(136, 62, 6, 3)
    for row, (n, y0, h, s) in enumerate(((7, 47, 29, 0.88), (6, 55, 26, 1.0))):
        for i in range(n):
            x = (12 if row == 0 else 20) + ((112 if row == 0 else 96) / (n - 1)) * i; u = ph - x / 24
            w = 3.8 * math.sin(u) + 1.0 * math.sin(2 * u + 1.2)
            hh = h + 2 * math.sin(i * 2.3 + row)
            for sg in (-1, 1):  # 잎도 늦게 따라 흔들린다
                v = 2.6 * math.sin(u - 0.7)
                L = curve((x + sg * 1, y0 + 2), (x + sg * 6 + v * 0.4, y0 - 8), (x + sg * 8 + v, y0 - 14 - 1.2 * math.sin(u + sg)))
                M = curve((x + sg * 8 + v, y0 - 14 - 1.2 * math.sin(u + sg)), (x + sg * 3 + v * 0.5, y0 - 9), (x - sg * 1.4, y0 + 2))
                c.poly(L + M, (122, 182, 96) if sg < 0 else (146, 202, 112), (66, 112, 60), 1.2)
            tx, ty = x + w, y0 - hh + w * w * 0.05
            q = curve((x, y0 + 2), (x + w * 0.24, y0 - hh * 0.5), (tx, ty))
            c.line(q, (66, 112, 60), 3); c.line(q, (140, 196, 102), 1.5)
            col = TUL[(i * 2 + row * 3) % 6]
            tulip_head(c, tx, ty + 10.4 * s, 12.5 * s, col, w * 0.12, 1.4, stem=False)
    for i in range(10):  # 앞쪽 하얀 울타리
        x = 9 + i * 13.1
        c.poly([(x - 3.6, 61), (x - 3.6, 52), (x, 48.6), (x + 3.6, 52), (x + 3.6, 61)], WHITE, OL, 1.3)
    c.poly(rrect_pts(3, 54.6, 133, 58, 1), WHITE, OL, 1.2)
    return c.result()


def bfly(kind, k):
    """튤립밭의 나비 두 마리(40×36)."""
    import royal_art
    royal_art.WING.update({"ga": ((255, 190, 110), (255, 226, 150), (255, 255, 240)), "gb": ((150, 190, 250), (206, 180, 250), (255, 255, 250))})
    return royal_art.butter("g" + kind, k)


# ---------------------------------------------------------------- 열기구 (68×104)


def balloon(k, N=12):
    """구름 열기구 열두 장: 불꽃이 너울대고, 꼬리 깃발이 물결치고, 막내 마멋이 손을 흔든다."""
    k = int(k); ph = k * TAU / N
    c = Canvas(68, 104, 7, 3)
    X = 34
    sh = catmull([(X, 3), (X + 19, 8), (X + 29, 24), (X + 27, 41), (X + 16, 55), (X + 7, 63), (X - 7, 63), (X - 16, 55), (X - 27, 41), (X - 29, 24), (X - 19, 8)], n=8)
    m = Image.new("L", c.img.size, 0); ImageDraw.Draw(m).polygon([c.P(x, y) for x, y in sh], fill=255)
    lay = Image.new("RGBA", c.img.size, (255, 178, 158, 255)); ld = ImageDraw.Draw(lay)
    for w, col in ((21, (255, 250, 236)), (12.6, (150, 206, 240)), (4.6, (255, 250, 236))):
        f = lambda t: w * math.sin(math.pi * min(1, t * 0.86 + 0.02)) ** 0.7
        ld.polygon([c.P(X + sg * f(t), 3 + 61 * t) for sg in (1, -1) for t in (np.linspace(0, 1, 26) if sg > 0 else np.linspace(1, 0, 26))], fill=col)
    ld.polygon([c.P(X - 32 + 64 * t, 33 + 5 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 20)] + [c.P(X + 32 - 64 * t, 42 + 5 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 20)], fill=(255, 218, 120))
    warm = Image.new("RGBA", c.img.size, (255, 206, 110, 0)); q = 74 + 26 * math.sin(ph * 2)
    ImageDraw.Draw(warm).ellipse([*c.P(X - 15, 40), *c.P(X + 15, 74)], fill=(255, 214, 120, int(q)))
    lay.alpha_composite(warm.filter(ImageFilter.GaussianBlur(5 * c.k)))
    dk = Image.new("RGBA", c.img.size, (110, 70, 120, 0)); ImageDraw.Draw(dk).ellipse([*c.P(X + 4, 8), *c.P(X + 60, 84)], fill=(110, 70, 120, 44))
    lay.alpha_composite(dk.filter(ImageFilter.GaussianBlur(5 * c.k)))
    o = Image.new("RGBA", c.img.size, (0, 0, 0, 0)); o.paste(lay, (0, 0), m); c.img.alpha_composite(o); c.d = ImageDraw.Draw(c.img)
    heart(c, X, 40, 6.6, (246, 130, 138), OL, 1.2)
    c.line(sh + sh[:1], OL, 1.8); c.line(curve((X - 22, 28), (X - 21, 18), (X - 14, 10)), WHITE, 2.8)
    for i in range(7):  # 천막 끝 물결 장식
        a = X - 15 + i * 5; c.arc(a, 58.4 - abs(i - 3) * 0.9, 2.7, 2.4, 0, 180, OL, 1.1)
    for sg in (-1, 1):
        c.line([(X + sg * 7, 63), (X + sg * 9.4, 88)], OL, 1.5)
    # 불꽃
    h = 9 + 2.4 * math.sin(ph * 3) + 1.2 * math.sin(ph * 2 + 1); s = 1.5 * math.sin(ph * 2 + 0.6)
    c.blob([(X - 3.4, 72), (X - 3, 72 - h * 0.5), (X + s, 72 - h), (X + 3, 72 - h * 0.5), (X + 3.4, 72), (X, 73.4)], (255, 158, 70), OL, 1.1, n=8)
    c.blob([(X - 1.8, 72), (X - 1.4 + s * 0.2, 72 - h * 0.36), (X + s * 0.6, 72 - h * 0.62), (X + 1.6, 72 - h * 0.34), (X + 1.8, 72), (X, 72.8)], (255, 236, 140), None, 0, n=8)
    # 마멋: 바구니 위로 얼굴과 흔드는 손
    F, FL = (206, 150, 98), (255, 230, 192)
    bob = 0.6 * math.sin(ph * 2); my = 81.4 + bob; hx = X - 1.4
    wv = math.sin(ph * 2) * 0.55 - 0.5  # 팔 각도
    sx, sy = hx + 6, my + 5; ex, ey = sx + 13.5 * math.cos(-0.95 + wv * 0.7), sy + 12 * math.sin(-0.95 + wv * 0.7)
    qv = curve((sx, sy), ((sx + ex) / 2 + 1.4, (sy + ey) / 2 + 0.6), (ex, ey))
    c.line(qv, OL, 5); c.line(qv, F, 2.9); c.ellipse(ex, ey, 2.7, 2.5, (232, 184, 130), OL, 1.2)
    for sg in (-1, 1):
        c.ellipse(hx + sg * 6.4, my - 6.2, 2.5, 2.5, (184, 128, 82), OL, 1.2)
    c.ellipse(hx, my, 9.4, 8.6, F, OL, 1.5); c.ellipse(hx, my + 2.6, 5.4, 4.2, FL, None)
    blink = k in (8,)
    for sg in (-1, 1):
        if blink:
            c.arc(hx + sg * 3.8, my - 1.2, 1.4, 1.2, 20, 160, OL, 1.0)
        else:
            c.dot(hx + sg * 3.8, my - 1.2, 1.35, (48, 32, 26)); c.dot(hx + sg * 3.8 - 0.4, my - 1.7, 0.45, WHITE)
        c.ellipse(hx + sg * 6.4, my + 1.6, 1.7, 1.1, (246, 150, 124), None)
    c.ellipse(hx, my + 0.8, 1.6, 1.1, (92, 52, 40), None); c.ellipse(hx, my + 3.3, 1.9, 1.5, (150, 66, 56), OL, 0.8)
    # 바구니
    c.poly([(X - 11, 89), (X + 11, 89), (X + 9, 102), (X - 9, 102)], (224, 172, 112), OL, 1.6)
    for y in (94, 98):
        c.line([(X - 9.6, y), (X + 9.6, y)], (178, 124, 78), 1.1)
    for x in (-5, 0, 5):
        c.line([(X + x, 91), (X + x * 0.9, 101)], (246, 210, 156), 1.1)
    c.poly(rrect_pts(X - 12.4, 87, X + 12.4, 91, 2), (244, 202, 144), OL, 1.4)
    c.ellipse(X - 8, 87.6, 2.6, 2.1, (232, 184, 130), OL, 1.1)  # 바구니를 잡은 손
    # 옆으로 나부끼는 깃발 줄
    Q = [(X - 12 - 17 * t, 90 + 2 * t + 2.6 * t * math.sin(ph - t * 5)) for t in np.linspace(0, 1, 16)]
    c.line(Q, OL, 1.3)
    for i, col in ((3, (250, 150, 150)), (8, (255, 220, 120)), (13, (150, 206, 170))):
        x, y = Q[i]; w = 1.4 * math.sin(ph - i / 3)
        c.poly([(x - 2.8, y), (x + 2.8, y), (x + w, y + 6.4)], col, OL, 1.0)
    return c.result()


# ---------------------------------------------------------------- 마당이 보이는 구멍


def gdig(k=5):
    """부엌 벽이 다 뚫린 구멍(280×280). 햇빛과 마당이 들여다보인다."""
    import kitchen_art as K
    c = Canvas(280, 280, 3, 2)
    rnd = random.Random(5); R = 124
    K._crack(c, K._crack_lines(rnd, 140, 140, 136, 11), 12)
    c.poly(K._hole_pts(R + 9, 7), (120, 80, 56), OL, 2.2); c.poly(K._hole_pts(R + 5, 7), (190, 142, 100), None)
    hole = K._hole_pts(R, 7)
    m = Image.new("L", c.img.size, 0); ImageDraw.Draw(m).polygon([c.P(x, y) for x, y in hole], fill=255)
    room = Image.new("RGBA", (780, 960)); g = lambda im, w, h: im.resize((w * 2, h * 2), Image.LANCZOS)
    room.alpha_composite(g(gwall(1), 390, 480)); room.alpha_composite(g(gfloor(1), 390, 480))
    for im, x, y, w, h in ((fence_2(), 195, 300, 352, 60), (tree_1(), 90, 236, 132, 180), (gsky_3(), 236, 160, 200, 96), (swing_1(), 282, 296, 136, 150), (gbed_1(), 196, 376, 136, 62)):
        room.alpha_composite(g(im, w, h), (2 * x - w, 2 * y - h))
    side = int(280 * c.k)
    V = room.crop((60, 200, 720, 860)).resize((side, side), Image.LANCZOS)
    sun = Canvas(280, 280, 3, 2); glow(sun, 140, 60, 120, 60, (255, 250, 210), 90, 24); V.alpha_composite(sun.img)  # 쏟아지는 햇빛(구멍 안에만)
    c.img.paste(V, (0, 0), m); c.d = ImageDraw.Draw(c.img)
    small = m.resize((280, 280)).filter(ImageFilter.GaussianBlur(7)).resize(c.img.size, Image.BICUBIC)
    K.put(c, np.array([92, 58, 36.0]), np.asarray(m) / 255 * np.clip(1 - np.asarray(small) / 255.0, 0, 1) * 1.0)
    c.d = ImageDraw.Draw(c.img); c.line(hole + hole[:1], OL, 2.2)
    for _ in range(14):
        a = rnd.uniform(0, TAU)
        stone_dot(c, 140 + (R + 5) * math.cos(a), 140 + (R + 5) * math.sin(a), rnd.uniform(4, 8), rnd, rnd.choice([(176, 128, 90), (196, 168, 140), (158, 112, 78)]))
    for a in (200, 236, 318, 344):  # 구멍 가장자리로 넘어온 풀과 꽃
        t = math.radians(a - 180); x, y = 140 + (R + 2) * math.cos(t), 140 + (R + 2) * math.sin(t)
        grass_tuft(c, x, y, 18, 0, 1.2); bloom(c, x + 7, y - 3, 6, (255, 250, 240) if a % 4 else (252, 178, 196), (246, 196, 80))
    return c.result()


# ---------------------------------------------------------------- 상점 카드(움직이는 부분까지 겹친 완성 그림)


def _over(base, layers, W):
    """1x 좌표의 가운데 (x, y)와 너비 w로 그림을 겹친다."""
    k = base.width / W; o = base.copy()
    for im, x, y, w in layers:
        s = im.resize((round(w * k), round(w * k * im.height / im.width)), Image.LANCZOS)
        t = Image.new("RGBA", o.size, (0, 0, 0, 0)); t.paste(s, (round(x * k - s.width / 2), round(y * k - s.height / 2))); o.alpha_composite(t)
    return o


def gsky_4_card():
    return _over(gsky_4(), [(balloon(0), 100, 48, 60)], 200)


def pond_4_card():
    f = [(frog(kd, k), x, y - 17 * w / 44, w) for (kd, k, w), (x, y, r) in zip((("a", 6, 38), ("b", 5, 34), ("c", 4, 30)), PADS)]
    return _over(pond_4(), f + [(note(0), 52, 14, 12), (note(1), 94, 14, 13)], 156)


def swing_4_card():
    return _over(swing_4(), [(gswing(3), 68, 75, 136)], 136)


def gbed_4_card():
    return _over(gbed_4(), [(tulip(2), 68, 31, 136), (bfly("a", 0), 34, 12, 20), (bfly("b", 1), 98, 10, 18)], 136)


# ---------------------------------------------------------------- 만들기

SURF = [f"{s}_{k}" for s in ("gwall", "gfloor") for k in range(4)]
SIZE = {"gsky": (200, 96), "tree": (132, 180), "fence": (352, 60), "pond": (156, 76), "swing": (136, 150), "gbed": (136, 62)}
ITEMS = [f"{s}_{k}" for s in SIZE for k in ((1, 2, 3, 4) if s not in ("tree", "fence") else (1, 2, 3))]
CARDS = [f"{s}_4_card" for s in ("gsky", "pond", "swing", "gbed")]
FX = {
    **{f"balloon_{k}": 104 for k in range(12)},
    **{f"frog_{s}_{k}": 42 for s in "abc" for k in range(10 if s == "c" else 7)},
    **{f"ripple_{k}": 26 for k in range(8)},
    **{f"note_{k}": 20 for k in range(3)},
    **{f"gswing_{k}": 150 for k in range(24)},
    **{f"tulip_{k}": 62 for k in range(16)},
    **{f"bfly_{s}_{k}": 36 for s in "ab" for k in range(8)},
}


def job(name: str) -> str:
    kind, *rest = name.split("_")
    G = globals()
    im = G[name]() if name in G else G[kind](*(int(r) if r.isdigit() else r for r in rest))
    h = RH if name in SURF else 280 if kind == "gdig" else FX.get(name) or SIZE[kind][1]
    save(im, name, h, quality=84 if name in SURF else 88)
    return name


def sheet() -> None:
    op = lambda n: Image.open(IMG / "burrow" / "3.0x" / f"{n}.webp").convert("RGBA")
    W = Image.new("RGBA", (1800, 5200), (176, 214, 190, 255))
    x, y, rh = 10, 10, 0
    for n in ITEMS + CARDS + list(FX) + ["gdig_5"]:
        im = op(n)
        if n[-1].isdigit() and n.startswith(("gswing", "tulip_")):
            im = im.resize((im.width * 2 // 3, im.height * 2 // 3), Image.LANCZOS)
        if x + im.width > 1790:
            x, y, rh = 10, y + rh + 8, 0
        W.alpha_composite(im, (x, y)); x += im.width + 8; rh = max(rh, im.height)
    W.crop((0, 0, 1800, min(5200, y + rh + 10))).convert("RGB").save(BUILD / "garden_sheet.png")


def main(*picks: str) -> None:
    todo = [n for n in [*SURF, *ITEMS, *CARDS, *FX, "gdig_5"] if not picks or any(p in n for p in picks)]
    BUILD.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:  # 한꺼번에 많이 그리면 메모리가 모자란다
        list(ex.map(job, todo))
    print(f"꽃 마당 그림 {len(todo)}장 완료")


if __name__ == "__main__":
    if sys.argv[1:] != ["-s"]:
        main(*sys.argv[1:])
    sheet()
