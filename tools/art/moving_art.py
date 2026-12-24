"""움직이는 가구 그림: 별똥별 창문 · 물방울 어항 · 모닥불 벽난로 · 하트 무지개 오븐과 그 움직임 프레임.

가구(정지 그림)는 다른 가구처럼 <자리>_4로 저장하고, 움직이는 부분은 프레임마다 새로 그린다.
화면에서 겹치는 자리와 빠르기는 lib/screens/burrow_effects.dart가 정한다.
 - meteor_0~3 별똥별, twinkle_0~3 깜빡이는 별, stardust 창에서 흘러나온 별 가루
 - fish_<a|b|c>_0~3 헤엄, fish_<a|b|c>_turn 돌아설 때 앞모습, weed_0~7 물풀, bubble_0~1 물방울, bubble_pop
 - fire_0~11 불꽃, ember_0~1 불티, fire_glow 붉은 빛
 - hsteam_0~29 냄비에서 피어올라 하트가 되는 김

실행: python tools/art/moving_art.py [이름 일부 ...]
결과: assets/images/burrow/{,2.0x/,3.0x/}*.webp, 확인 시트 tools/art/build/moving_sheet.png
"""
from __future__ import annotations

import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from burrow_art import D1, D3, W1, W2, _sky, bracket, curve, heart, jar, plank, save, soft, stone_dot
from common import BUILD, IMG
from game_v2 import rrect_pts
from kitchen_art import WHITE, mug
from map_art import OL, RB, glow, mix, shadow, sparkle
from vec import Canvas, catmull, ellipse_pts, rice_cracker

TAU = 2 * math.pi


# ---------------------------------------------------------------- 별똥별 창문 (104×104)


def window_4():
    """밤하늘이 넓게 보이는 둥근 창. 살이 없어 별똥별이 막힘없이 지나간다."""
    c, V = Canvas(104, 104, 5, 3), Canvas(104, 104, 5, 3)
    _sky(V, (44, 46, 104), (150, 122, 190))
    for x, y, rx, ry in ((36, 44, 22, 5), (54, 34, 24, 6), (74, 24, 20, 5)):  # 은하수
        glow(V, x, y, rx, ry, (190, 176, 240), 80, 5)
    rnd = random.Random(8)
    for _ in range(46):
        V.dot(rnd.uniform(14, 90), rnd.uniform(12, 66), rnd.uniform(0.35, 0.95), rnd.choice([(255, 255, 255), (255, 240, 190), (206, 216, 255)]))
    V.poly([(0, 104)] + [(x, 71 + 4 * math.sin(x / 14 + 1)) for x in range(0, 105, 3)] + [(104, 104)], (86, 84, 142), (58, 54, 104), 1.2)
    V.poly([(0, 104)] + [(x, 78 + 3 * math.sin(x / 16 + 3.4)) for x in range(0, 105, 3)] + [(104, 104)], (62, 74, 112), (44, 46, 86), 1.2)
    for x, s in ((26, 0.9), (84, 0.8)):  # 먼 나무
        for j in range(3):
            y = 76 - j * 6 * s
            V.poly([(x, y - 10 * s), (x + (7.6 - j * 1.8) * s, y), (x - (7.6 - j * 1.8) * s, y)], (58, 70, 112), (40, 42, 82), 0.9)
    for x, s in ((58, 1.0), (66, 0.78)):  # 언덕에 앉아 하늘을 보는 마멋 둘
        V.blob([(x - 4.6 * s, 80), (x - 4.4 * s, 73 - 2 * s), (x - 2.6 * s, 68 - 4 * s), (x + 1.6 * s, 67 - 4 * s), (x + 3.6 * s, 71 - 3 * s), (x + 4.8 * s, 80)], (44, 42, 80), None, n=8)
        V.dot(x - 2.4 * s, 67.4 - 4 * s, 1.2 * s, (44, 42, 80))
    m = Image.new("L", c.img.size, 0)
    ImageDraw.Draw(m).ellipse([*c.P(12, 10), *c.P(92, 90)], fill=255)
    F, L = (112, 104, 168), (170, 162, 222)
    c.ellipse(52, 50, 47.6, 47.6, F, OL, 2.0)
    c.arc(52, 50, 43.6, 43.6, 150, 300, L, 2.8)
    c.arc(52, 50, 43.6, 43.6, -20, 100, mix(F, OL, 0.4), 2.8)
    out = Image.new("RGBA", c.img.size, (0, 0, 0, 0)); out.paste(V.img, (0, 0), m)
    c.img.alpha_composite(out); c.d = ImageDraw.Draw(c.img)
    c.arc(52, 50, 40, 40, 0, 360, OL, 1.8)
    for i in range(10):  # 테두리에 박은 금빛 별과 구슬
        a = i * TAU / 10 - math.pi / 2
        x, y = 52 + 43.8 * math.cos(a), 50 + 43.8 * math.sin(a)
        if i % 2:
            c.dot(x, y, 1.9, OL); c.dot(x, y, 1.1, (255, 236, 170))
        else:
            star(c, x, y, 4.6, (255, 214, 104))
    plank(c, 5, 89, 99, 98, 3, F, grain=False)
    # 창턱의 망원경과 작은 책
    for dx in (-5, 5):
        c.line([(80, 82), (80 + dx, 89.4)], OL, 2.8); c.line([(80, 82), (80 + dx, 89.4)], W1, 1.2)
    k = math.radians(-34)
    R = lambda x, y: (80 + x * math.cos(k) - y * math.sin(k), 80 + x * math.sin(k) + y * math.cos(k))
    c.poly([R(-9, -2.4), R(4, -3), R(4, 3), R(-9, 2.4)], (232, 176, 92), OL, 1.4)
    c.poly([R(4, -4), R(13, -4.6), R(13, 4.6), R(4, 4)], (250, 206, 122), OL, 1.4)
    c.line([R(5.6, -2.2), R(11.4, -2.6)], (255, 242, 200), 1.2)
    c.poly(rrect_pts(14, 84.4, 32, 89, 1), (226, 110, 104), OL, 1.3); c.poly(rrect_pts(16, 80.4, 31, 84.6, 1), (126, 180, 160), OL, 1.3)
    return c.result()


def star(c, x, y, r, col, line=OL, lw=1.1, rot=0.0):
    p = [(x + r * (1 if i % 2 == 0 else 0.52) * math.sin(rot + i * TAU / 10), y - r * (1 if i % 2 == 0 else 0.52) * math.cos(rot + i * TAU / 10)) for i in range(10)]
    c.poly(p, col, line, lw)


def meteor(k):
    """왼쪽 아래로 떨어지는 별똥별(48×48). 별이 돌고 꼬리가 일렁인다."""
    c = Canvas(48, 48, 8, 2)
    hx, hy = 12, 36
    ux, uy = math.cos(math.radians(-45)), math.sin(math.radians(-45))
    for w, L, col, a, b in ((5.6, 36, (150, 170, 255), 120, 1.6), (3.6, 32, (255, 226, 130), 190, 0.8), (1.7, 26, (255, 255, 236), 255, 0.3)):
        lay = Image.new("RGBA", c.img.size, (*col, 0)); d = ImageDraw.Draw(lay)
        n = 40
        for i in range(n, -1, -1):
            t = i / n
            wob = 1.1 * math.sin(t * 7 - k * TAU / 4) * t
            x, y = hx + ux * L * t - uy * wob, hy + uy * L * t + ux * wob
            r = w * (1 - t) ** 0.8 * 0.9 + 0.15
            d.ellipse([*c.P(x - r, y - r), *c.P(x + r, y + r)], fill=(*col, int(a * (1 - t) ** 1.2)))
        c.img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(b * c.k)))
    c.d = ImageDraw.Draw(c.img)
    for i in range(4):  # 꼬리에서 떨어지는 부스러기
        t = ((i + k / 4) / 4) % 1
        s = 1 if i % 2 else -1
        x, y = hx + ux * 30 * t - uy * s * (3 + 3 * t), hy + uy * 30 * t + ux * s * (3 + 3 * t)
        sparkle(c, x, y, 2.6 * (1 - t) + 0.5, (255, 246, 196))
    glow(c, hx, hy, 7, 7, (255, 236, 150), 200, 2)
    star(c, hx, hy, 6.4, (255, 224, 112), (150, 98, 40), 1.0, k * TAU / 20)
    c.dot(hx - 1.2, hy - 1.4, 1.3, (255, 252, 224))
    return c.result()


def twinkle(k):
    """제자리에서 깜빡이는 별(16×16): 점에서 십자로 커졌다 돌아온다."""
    c = Canvas(16, 16, 10, 3)
    r = (1.6, 3.6, 6.4, 4.6)[k]
    glow(c, 8, 8, r * 0.7, r * 0.7, (255, 244, 190), 150, 1.2)
    q = r * 0.16
    c.poly([(8, 8 - r), (8 + q, 8 - q), (8 + r, 8), (8 + q, 8 + q), (8, 8 + r), (8 - q, 8 + q), (8 - r, 8), (8 - q, 8 - q)], (255, 252, 226), None)
    if k == 2:
        d = r * 0.42
        c.line([(8 - d, 8 - d), (8 + d, 8 + d)], (255, 252, 226), 0.5); c.line([(8 - d, 8 + d), (8 + d, 8 - d)], (255, 252, 226), 0.5)
    c.dot(8, 8, 1.1, (255, 255, 255))
    return c.result()


def stardust():
    c = Canvas(16, 16, 10, 3)
    glow(c, 8, 8, 4, 4, (255, 232, 140), 170, 1.6)
    star(c, 8, 8.2, 4.8, (255, 224, 112), (168, 112, 48), 0.9, 0.2)
    c.dot(7, 6.8, 0.9, (255, 252, 224))
    return c.result()


# ---------------------------------------------------------------- 물방울 어항 (112×92)


def shelf_4():
    """벽 선반에 올린 어항. 물고기·물풀·물방울은 따로 그려 화면에서 움직인다."""
    c = Canvas(112, 92, 5, 3)
    bracket(c, 20, 82, 1, 9); bracket(c, 92, 82, -1, 9)
    tank = rrect_pts(8, 12, 104, 77, 11)
    V = Canvas(112, 92, 5, 3)
    t = np.linspace(0, 1, V.img.height)[:, None, None]
    top, bot = np.array((176, 232, 244.0)), np.array((74, 160, 206.0))
    V.img.paste(Image.fromarray(np.broadcast_to(top + (bot - top) * t, (V.img.height, V.img.width, 3)).astype(np.uint8))); V.d = ImageDraw.Draw(V.img)
    V.poly([(0, 0), (112, 0), (112, 20), (0, 20)], (236, 248, 250), None)
    for x, w, a in ((26, 9, 60), (50, 13, 74), (80, 8, 56)):  # 물속으로 드는 빛
        soft(V, [(x, 20), (x + w, 20), (x + w - 13, 74), (x - 20, 74)], (240, 255, 255), a, 1.4)
    V.blob([(-4, 80), (4, 64), (18, 60), (32, 66), (44, 78)], (84, 142, 184), None, n=8)  # 먼 바위
    V.blob([(66, 80), (76, 66), (92, 58), (110, 66), (116, 80)], (84, 142, 184), None, n=8)
    V.poly([(0, 92)] + [(x, 68 + 1.8 * math.sin(x / 9 + 1)) for x in range(0, 113, 3)] + [(112, 92)], (250, 224, 166), (196, 150, 98), 1.3)
    rnd = random.Random(12)
    for _ in range(46):
        V.dot(rnd.uniform(10, 102), rnd.uniform(70.5, 76), rnd.uniform(0.4, 0.8), rnd.choice([(222, 180, 122), (255, 244, 208), (240, 160, 140)]))
    # 도토리 집: 문과 창이 난 작은 집
    V.blob([(66, 71), (65, 60), (69, 53), (78, 50), (87, 53), (91, 60), (90, 71)], (226, 168, 108), OL, 1.5, n=10)
    V.line(curve((69, 66), (68.6, 60), (71, 56)), (250, 208, 154), 1.8)
    V.blob([(62, 55), (66, 47), (78, 43), (90, 47), (94, 55), (86, 57), (78, 56), (70, 57)], (160, 106, 74), OL, 1.5, n=10)
    V.line([(78, 43.6), (79.4, 39)], OL, 3); V.line([(78, 43.6), (79.4, 39)], (160, 106, 74), 1.4)
    for x, y in ((69, 51), (75, 48.6), (81, 49), (87, 51)):
        V.arc(x, y, 2.6, 2, 20, 160, (116, 74, 54), 0.9)
    V.poly([(74, 72)] + [(78 + 4.4 * math.cos(a), 65 - 5 * math.sin(a)) for a in np.linspace(math.pi, 0, 14)] + [(82.4, 72)], (74, 70, 110), OL, 1.2)
    V.ellipse(86, 62, 2, 2, (74, 70, 110), OL, 1.0)
    stone_dot(V, 18, 71, 6, rnd, (190, 176, 200)); stone_dot(V, 27, 73, 4, rnd, (220, 190, 180)); stone_dot(V, 97, 72.6, 4.4, rnd, (180, 196, 200))
    # 조개와 불가사리
    V.poly([(44, 74.6)] + [(44 + 5.4 * math.cos(a), 73 - 5.4 * math.sin(a)) for a in np.linspace(math.pi, 0, 14)], (252, 184, 178), OL, 1.2)
    for a in (0.8, 1.57, 2.34):
        V.line([(44, 74), (44 + 4 * math.cos(a), 73 - 4 * math.sin(a))], (222, 130, 134), 0.8)
    star(V, 56, 73.4, 3.8, (255, 176, 92), OL, 1.0, 0.3)
    m = Image.new("L", c.img.size, 0); ImageDraw.Draw(m).polygon([c.P(x, y) for x, y in tank], fill=255)
    out = Image.new("RGBA", c.img.size, (0, 0, 0, 0)); out.paste(V.img, (0, 0), m)
    c.img.alpha_composite(out); c.d = ImageDraw.Draw(c.img)
    c.line([(x, 20 + 0.8 * math.sin(x / 6)) for x in range(9, 104, 2)], (255, 255, 255), 1.6)
    c.poly(tank, None, OL, 2.0)
    c.line(curve((13, 28), (12.4, 44), (13.4, 60)), (238, 252, 255), 2.4); c.line([(99, 30), (99, 38)], (214, 242, 250), 1.8)
    c.poly(rrect_pts(5, 8, 107, 15, 3), (150, 208, 188), OL, 1.7); c.line([(9, 10.4), (102, 10.4)], (220, 246, 234), 1.5)
    c.poly(rrect_pts(38, 2, 74, 9, 3), (255, 236, 176), OL, 1.6); c.line([(42, 4.4), (69, 4.4)], (255, 252, 226), 1.4)  # 덮개등
    plank(c, 4, 76, 108, 84, 2.6)
    return c.result()


FISH = {  # 몸, 배, 무늬, 지느러미
    "a": ((255, 146, 76), (255, 206, 136), (255, 250, 240), (244, 112, 62)),
    "b": ((116, 144, 232), (190, 212, 255), (255, 222, 110), (255, 206, 92)),
    "c": ((250, 150, 178), (255, 214, 220), (255, 240, 236), (222, 108, 150)),
}


def fish(kind, k):
    """물고기(28×20, 오른쪽을 봄). 꼬리를 젓는 네 장과 돌아서는 앞모습(turn)."""
    c = Canvas(28, 20, 9, 3)
    body, belly, band, fin = FISH[kind]
    if k == "turn":
        for s in (-1, 1):
            c.blob([(14 + s * 3.4, 10.4), (14 + s * 8, 8), (14 + s * 8.6, 11.6), (14 + s * 4, 13)], fin, OL, 1.0, n=8)
        c.blob([(12.4, 5), (14, 1.4), (15.6, 5)], fin, OL, 1.0, n=8)
        c.ellipse(14, 10.4, 4.8, 6.2, body, OL, 1.2); c.ellipse(14, 13.2, 3, 2.7, belly, None)
        for s in (-1, 1):
            c.ellipse(14 + s * 2.7, 8.4, 1.5, 1.8, (255, 255, 255), OL, 0.6); c.dot(14 + s * 2.5, 8.6, 0.8, (40, 26, 20))
        c.ellipse(14, 12, 1.1, 0.8, (190, 84, 78), OL, 0.5)
        return c.result()
    k = int(k)
    reach, sway = (1.0, 0.72, 0.42, 0.72)[k], (0.0, -1.3, 0.0, 1.3)[k]  # 꼬리가 보이는 길이와 위아래 휨
    bx = 8.4
    tx = bx - 6.6 * reach
    c.blob([(bx + 1.6, 10 + sway * 0.2), (tx + 1.2, 4.8 + sway), (tx - 0.2, 5.6 + sway), (tx + 1.8 * reach, 10 + sway), (tx - 0.2, 14.6 + sway), (tx + 1.2, 15.2 + sway)], fin, OL, 1.1, n=8)
    c.line([(bx, 9.2 + sway * 0.3), (tx + 2, 7 + sway)], mix(fin, OL, 0.3), 0.6); c.line([(bx, 10.8 + sway * 0.3), (tx + 2, 13 + sway)], mix(fin, OL, 0.3), 0.6)
    lift = (0, 0.5, 1.0, 0.5)[k]
    c.blob([(11, 5.6), (12.6, 1.8 + lift), (17.4, 2.4 + lift * 0.6), (19, 5.2)], fin, OL, 1.1, n=8)
    pts = [(7.4, 10 + sway * 0.4), (11, 5.4 + sway * 0.12), (17, 3.8), (22.6, 5.8), (25.4, 10), (22.6, 14.4), (17, 16.4), (11, 14.8 + sway * 0.12)]
    c.blob(pts, body, None, n=12)
    B = Canvas(28, 20, 9, 3)
    B.ellipse(17, 15.2, 8.4, 4.2, belly, None)
    B.poly(catmull([(12.2, 2), (14.6, 2), (15.4, 10), (14.6, 18), (12.2, 18), (13, 10)], n=8), band, None)
    m = Image.new("L", c.img.size, 0); ImageDraw.Draw(m).polygon([c.P(x, y) for x, y in catmull(pts, n=12)], fill=255)
    lay = Image.new("RGBA", c.img.size, (0, 0, 0, 0)); lay.paste(B.img, (0, 0), Image.fromarray(np.minimum(np.asarray(m), np.asarray(B.img.getchannel("A")))))
    c.img.alpha_composite(lay); c.d = ImageDraw.Draw(c.img)
    c.blob(pts, None, OL, 1.2, n=12)
    c.line(curve((15.6, 5.6), (18.4, 5.2), (20.8, 6.2)), mix(body, (255, 255, 255), 0.65), 1.2)
    fy = (13.4, 12.4, 11.2, 12.4)[k]
    c.blob([(17.4, 10.6), (13.4, fy - 1.4), (12.8, fy + 0.8), (16.6, 12.6)], fin, OL, 0.9, n=8)
    c.ellipse(21, 8.4, 1.9, 2.1, (255, 255, 255), OL, 0.7); c.dot(21.5, 8.6, 1.15, (40, 26, 20)); c.dot(21.9, 8.0, 0.4, (255, 255, 255))
    c.ellipse(20.6, 11.8, 1.3, 0.8, (255, 150, 140), None)
    c.arc(24.2, 11, 1.2, 0.9, 40, 170, OL, 0.8)
    return c.result()


def weed(k):
    """물풀 한 포기(24×40). 물결을 따라 휘는 여덟 장."""
    c = Canvas(24, 40, 8, 3)
    ph = k * TAU / 8
    for x0, h, col, li, off in ((7, 24, (92, 168, 108), (150, 212, 140), 1.2), (17, 28, (92, 168, 108), (150, 212, 140), 2.2), (12, 35, (118, 192, 104), (180, 230, 142), 0.0)):
        mid = []
        for i in range(13):
            t = i / 12
            mid.append((x0 + (0.6 + 2.6 * t) * t * math.sin(ph + off - t * 3.4), 39 - h * t))
        L, R = [], []
        for i, (x, y) in enumerate(mid):
            t = i / 12
            w = 2.5 * (1 - t ** 3) * (0.8 + 0.28 * math.sin(i * 1.6)) + 0.12
            L.append((x - w, y)); R.append((x + w, y))
        c.poly(catmull(L, closed=False, n=5) + catmull(R[::-1], closed=False, n=5), col, (54, 110, 80), 1.1)
        c.line(mid[1:-2], li, 0.9)
    return c.result()


def bubble(k):
    c = Canvas(12, 12, 12, 3)
    if k == "pop":
        for i in range(6):
            a = i * TAU / 6 + 0.3
            c.line([(6 + 2.6 * math.cos(a), 6 + 2.6 * math.sin(a)), (6 + 4.6 * math.cos(a), 6 + 4.6 * math.sin(a))], (255, 255, 255, 235), 0.9)
        return c.result()
    rx, ry = ((4.6, 4.4), (4.2, 4.8))[int(k)]
    c.poly(ellipse_pts(6, 6, rx, ry), (226, 250, 255, 110), (255, 255, 255, 240), 0.8)
    c.arc(6, 6, rx * 0.62, ry * 0.62, 190, 260, (255, 255, 255), 1.0); c.dot(7.8, 7.8, 0.5, (255, 255, 255, 220))
    return c.result()


# ---------------------------------------------------------------- 모닥불 벽난로 (120×136)


def table_4():
    """둥근 돌을 쌓은 벽난로. 선반에 코코아와 쌀과자를 차려 식탁으로도 쓴다. 불은 fire_*."""
    c = Canvas(120, 136, 5, 3)
    shadow(c, 60, 131, 57, 5)
    rnd = random.Random(21)
    body = [(13, 44), (107, 44), (109, 126), (11, 126)]
    c.poly(body, (150, 120, 104), OL, 1.9)
    cols = [(214, 196, 178), (196, 176, 162), (226, 208, 184), (206, 182, 160), (188, 172, 166)]
    y, j = 45.6, 0
    while y < 125:  # 돌 쌓기
        h, x = 12.8, 12.6 - (7 if j % 2 else 0)
        while x < 107:
            w = rnd.uniform(13, 19)
            a, b = max(13.4, x), min(106.8, x + w)
            if b - a > 4:
                col = rnd.choice(cols)
                e = 0.5
                c.poly(catmull([(a + 2.6, y + e), (b - 2.6, y + e), (b - 0.5, y + 3), (b - 0.5, y + h - 3), (b - 2.6, y + h - 1), (a + 2.6, y + h - 1), (a + 0.5, y + h - 3), (a + 0.5, y + 3)], n=6), col, (120, 90, 76), 1.0)
                c.line([(a + 3, y + 2.8), (b - 4, y + 2.8)], mix(col, (255, 250, 236), 0.65), 1.2)
            x += w
        y += h + 0.6; j += 1
    soft(c, [(98, 46), (107, 46), (109, 126), (97, 126)], D3, 110, 2)
    c.poly(body, None, OL, 1.9)
    arch = lambda q, x=60, y0=90: [(x + 32 * q * math.cos(a), y0 - 30 * q * math.sin(a)) for a in np.linspace(math.pi, 0, 30)]
    c.poly([(60 - 32 * 1.24, 126)] + arch(1.24) + [(60 + 32 * 1.24, 126)], (222, 140, 104), OL, 1.7)  # 벽돌 아치
    for i, a in enumerate(np.linspace(0, math.pi, 12)):
        c.line([(60 + 32 * math.cos(a), 90 - 30 * math.sin(a)), (60 + 39.6 * math.cos(a), 90 - 37 * math.sin(a))], OL, 1.1)
    for s in (-1, 1):
        for yy in (100, 110, 119):
            c.line([(60 + s * 32, yy), (60 + s * 39.6, yy)], OL, 1.1)
    c.line([(60 + 36.6 * math.cos(a), 90 - 34.6 * math.sin(a)) for a in np.linspace(2.8, 1.75, 12)], (252, 190, 150), 1.6)
    hole = [(28, 126)] + arch(1.0) + [(92, 126)]
    V = Canvas(120, 136, 5, 3)
    V.poly([(0, 0), (120, 0), (120, 136), (0, 136)], (66, 40, 40), None)
    for yy in range(62, 124, 9):
        V.line([(26, yy), (94, yy)], (86, 54, 48), 1.0)
        for xx in range(30 + (yy % 2) * 7, 94, 14):
            V.line([(xx, yy), (xx, yy + 9)], (86, 54, 48), 1.0)
    glow(V, 60, 120, 30, 24, (240, 112, 52), 150, 8)
    m = Image.new("L", c.img.size, 0); ImageDraw.Draw(m).polygon([c.P(x, y) for x, y in hole], fill=255)
    out = Image.new("RGBA", c.img.size, (0, 0, 0, 0)); out.paste(V.img, (0, 0), m)
    c.img.alpha_composite(out); c.d = ImageDraw.Draw(c.img)
    c.poly(hole, None, OL, 1.7)
    c.line([(36, 121), (74, 115)], OL, 8.4); c.line([(36, 121), (74, 115)], D3, 5.4)  # 뒤쪽 장작
    c.poly(rrect_pts(4, 124, 116, 133, 3), (206, 190, 176), OL, 1.8); c.line([(9, 126.6), (110, 126.6)], (240, 228, 212), 1.6)
    # 나무 선반과 차린 것
    for x in (18, 102):
        c.poly(catmull([(x - 5, 44), (x - 5, 52), (x, 57), (x + 5, 52), (x + 5, 44)], closed=False, n=6), D1, OL, 1.5)
    plank(c, 3, 36, 117, 46, 3.4, W1)
    c.ellipse(34, 36, 19, 3.2, WHITE, OL, 1.4)
    rice_cracker(c, 25, 26, 8.6, width=1.4); rice_cracker(c, 43, 26.4, 8.2, width=1.4); rice_cracker(c, 34, 22, 9.2, width=1.4)
    mug(c, 66, 36, 8, (238, 122, 110), "heart")
    for x, y0 in ((62, 22.6), (67.4, 21.8)):
        c.poly(rrect_pts(x - 2.8, y0 - 2, x + 2.8, y0 + 2.4, 1.4), (255, 252, 244), OL, 1.0)
    jar(c, 95, 36, 9.6, 21, (250, 244, 246))
    for x, y0, col in [(90, 32.6, (255, 255, 255)), (96.4, 33, (255, 214, 220)), (100.6, 30, (255, 255, 255)), (92.4, 27.6, (255, 214, 220)), (98, 26, (255, 255, 255)), (91, 23, (255, 236, 200))]:
        c.poly(rrect_pts(x - 2.6, y0 - 2, x + 2.6, y0 + 2, 1.3), col, (190, 150, 140), 0.8)
    c.line([(88.4, 20), (88.4, 31)], (255, 255, 255), 1.6)
    return c.result()


def fire(k, N=12):
    """불꽃(76×70). 혀마다 다른 박자로 오르내리고, 끝에서 떨어진 불꽃이 위로 사라진다. 앞 장작까지 함께 그린다."""
    c = Canvas(76, 70, 6, 3)
    ph = k / N
    S = lambda n, o: math.sin(TAU * (ph * n + o))
    B = 63
    tongues = [(12, 19, 1, 0.1), (24, 34, 2, 0.55), (38, 47, 1, 0.8), (51, 35, 2, 0.2), (64, 21, 1, 0.45)]

    def layer(q, up, col, line, lw):
        pts = [(38 - 31 * q, B)]
        prev = None
        for i, (x, h, n, o) in enumerate(tongues):
            X = 38 + (x - 38) * q
            H = h * up * (1 + 0.17 * S(n, o) + 0.07 * S(3, o * 2))
            tip = (X + (3.6 * S(1, o + 0.3) + 1.8 * S(2, o)) * q, B - H)
            if prev is not None:
                vx = (prev[0] + X) / 2
                vy = B - min(prev[1], H) * (0.52 + 0.1 * S(1, o + 0.6))
                pts.append((vx, vy))
            w = 5.6 * q
            pts += [(X - w, B - H * 0.5), tip, (X + w * 0.86, B - H * 0.56)]
            prev = (X, H)
        pts.append((38 + 31 * q, B))
        pts.append((38, B + 2))
        c.blob(pts, col, line, lw, n=10)

    glow(c, 38, 48, 26, 18, (255, 150, 60), 150, 5)
    layer(1.0, 1.0, (244, 110, 56), (178, 66, 38), 1.3)
    layer(0.80, 0.80, (255, 158, 62), None, 0)
    layer(0.60, 0.60, (255, 208, 92), None, 0)
    layer(0.36, 0.42, (255, 248, 206), None, 0)
    for x, o, top in ((24, 0.1, 26), (39, 0.6, 14), (53, 0.85, 26)):  # 끝에서 떨어져 나간 불꽃
        t = (ph + o) % 1
        if t < 0.62:
            u = t / 0.62
            s = 3.7 * (1 - u) ** 0.7
            y = top - 11 * u
            x += 2.4 * math.sin(u * 5 + o * 9)
            if s > 0.7:
                c.blob([(x, y - s * 1.7), (x + s * 0.8, y - s * 0.1), (x, y + s), (x - s * 0.8, y - s * 0.1)], mix((255, 158, 62), (244, 110, 56), u), (178, 66, 38) if s > 1.6 else None, 0.9, n=8)
    for (x0, y0), (x1, y1) in (((8, 65), (47, 60.6)), ((68, 65), (32, 61))):  # 앞 장작
        c.line([(x0, y0), (x1, y1)], OL, 9.2); c.line([(x0, y0), (x1, y1)], D1, 6.4)
        c.line([(x0 + (x1 - x0) * 0.16, y0 - 1.9), (x0 + (x1 - x0) * 0.86, y1 - 1.2)], (250, 150, 84), 1.5)  # 불빛을 받은 윗면
        c.ellipse(x0, y0, 3.4, 4.4, W2, OL, 1.3); c.ellipse(x0, y0, 1.5, 2.1, W1, None)
    for i, x in enumerate((20, 30, 41, 52, 60)):  # 숨 쉬는 숯불
        a = 0.5 + 0.5 * S(1, i * 0.23)
        c.ellipse(x, 67.4, 3.2, 1.7, mix((190, 66, 44), (255, 186, 88), a), (110, 48, 40), 0.9)
    return c.result()


def ember(k):
    c = Canvas(10, 10, 12, 3)
    glow(c, 5, 5, 2.6, 2.6, (255, 150, 60), 200, 1.0)
    if k == 0:
        c.blob([(5, 2.8), (6.6, 5), (5, 7), (3.6, 5)], (255, 206, 96), None, n=8)
    else:
        c.blob([(3, 4.6), (5.2, 3.8), (7, 5.4), (4.8, 6.2)], (255, 236, 160), None, n=8)
    return c.result()


def fire_glow():
    n = 240
    y, x = np.mgrid[:n, :n]
    r = np.clip(np.hypot(x - n / 2 + 0.5, y - n / 2 + 0.5) / (n / 2), 0, 1)
    a = np.zeros((n, n, 4), np.uint8)
    a[..., :3] = (255, 164, 74)
    a[..., 3] = (255 * (0.55 * (1 - r) ** 2 + 0.45 * np.exp(-(r * 3.4) ** 2) * (1 - r))).astype(np.uint8)
    return Image.fromarray(a)


# ---------------------------------------------------------------- 하트 무지개 오븐 (116×206)

PK, PK_L, PK_D = (250, 168, 176), (255, 218, 220), (214, 116, 134)


def stove_4():
    """분홍 오븐. 하트 냄비에서 오른 김(hsteam_*)이 하트가 된다."""
    c = Canvas(116, 206, 5, 2)
    shadow(c, 58, 198, 54, 6)
    # 굴뚝: 무지개 띠를 두른 연통
    c.poly(rrect_pts(80, 22, 100, 118, 3), (255, 246, 230), OL, 1.8)
    for i, col in enumerate(RB):
        y = 44 + i * 6.4
        c.poly([(81, y), (99, y), (99, y + 6.4), (81, y + 6.4)], mix(col, (255, 255, 255), 0.12), None)
    c.poly([(93.6, 24), (98.6, 24), (98.6, 117), (93.6, 117)], None, None); soft(c, [(94, 23), (99.4, 23), (99.4, 117), (94, 117)], (170, 96, 104), 110, 0.5); c.line([(84.4, 26), (84.4, 114)], (255, 255, 255), 1.8)
    c.poly(rrect_pts(80, 22, 100, 118, 3), None, OL, 1.8)
    for y in (40, 44 + len(RB) * 6.4):
        c.poly(rrect_pts(77.6, y - 2.4, 102.4, y + 3, 2), (252, 214, 124), OL, 1.4)
    c.poly(catmull([(73, 22), (78, 12), (90, 7), (102, 12), (107, 22)], closed=False, n=8), PK, OL, 1.8); c.line(curve((79, 18), (84, 13), (90, 11.4)), PK_L, 2.4)
    heart(c, 90, 4.4, 4.6, (238, 96, 104), OL, 1.2)
    # 등판: 물결 모양 타일
    c.poly([(9, 140), (9, 112)] + catmull([(9, 112), (22, 104), (35, 112), (48, 104), (61, 112), (74, 104), (87, 112), (98, 104), (107, 112)], closed=False, n=8) + [(107, 140)], (255, 250, 240), OL, 1.7)
    for i in range(7):
        heart(c, 16 + i * 14, 124, 3.0, RB[i % len(RB)], None)
    # 하트 냄비
    for s in (-1, 1):
        c.arc(42 + s * 21, 122, 5, 4, 0, 360, OL, 4.0); c.arc(42 + s * 21, 122, 5, 4, 0, 360, (238, 96, 104), 1.6)
    c.poly(catmull([(22, 114), (22.6, 130), (27, 138), (57, 138), (61.4, 130), (62, 114)], closed=False, n=8), (238, 96, 104), OL, 1.8)
    c.poly(catmull([(54, 116), (60, 116), (59.4, 130), (55, 136), (51, 136), (53.4, 128)], n=6), (196, 66, 84), None)
    c.line([(27, 119), (28.4, 130)], (255, 190, 186), 2.4)
    heart(c, 42, 127, 5.4, (255, 246, 236), None)
    c.ellipse(42, 114, 21.4, 5, (255, 202, 196), OL, 1.7); c.ellipse(42, 114.4, 17.6, 3.2, (255, 236, 200), (196, 120, 90), 1.0)  # 열린 냄비 속 수프
    for x, y, col in ((34, 114, (250, 150, 90)), (43, 115, (150, 196, 98)), (50, 113.8, (250, 150, 90))):
        heart(c, x, y, 2.0, col, None)
    # 몸통
    c.poly(rrect_pts(3, 136, 113, 146, 3.4), (255, 250, 240), OL, 1.8); c.line([(8, 138.8), (107, 138.8)], (255, 255, 255), 1.6)
    c.poly(rrect_pts(8, 146, 108, 195, 6), PK, OL, 1.9)
    c.poly(rrect_pts(98, 148, 106, 193, 4), PK_D, None); c.line([(11.8, 151), (11.8, 188)], PK_L, 2.4)
    for i, x in enumerate((22, 40, 58, 76, 94)):
        c.dot(x, 152.6, 4, OL); c.dot(x, 152.6, 2.8, RB[i]); c.line([(x, 152.6), (x + 1.4, 150.6)], WHITE, 1.0)
    c.poly(rrect_pts(20, 160, 96, 191, 6), (255, 246, 230), OL, 1.6)
    c.line([(32, 163.8), (84, 163.8)], OL, 3.8); c.line([(33, 163.8), (83, 163.8)], (252, 214, 124), 1.8)
    # 하트 창: 속에서 쿠키가 구워진다
    def hp(s, dy=0.0):
        p = []
        for i in range(60):
            u = TAU * i / 60
            p.append((58 + s * 1.5 * math.sin(u) ** 3, 178 + dy - s * (13 * math.cos(u) - 5 * math.cos(2 * u) - 2 * math.cos(3 * u) - math.cos(4 * u)) / 17))
        return p
    c.poly(hp(14.4), (112, 58, 56), OL, 1.7)
    glow(c, 58, 178, 13, 6, (255, 172, 84), 220, 3)
    c.line([(44, 181), (72, 181)], (90, 50, 50), 1.4)
    for x in (51, 58, 65):
        heart(c, x, 178, 3.0, (250, 210, 146), OL, 0.9)
    c.line([(46, 175), (50, 170)], (206, 164, 150), 2.0)
    for x in (18, 98):
        c.poly([(x - 5, 194), (x + 5, 194), (x + 3, 202), (x - 3, 202)], (252, 214, 124), OL, 1.4)
    # 조리대 위 주걱 통
    for x, a in ((72, -4), (77, 3)):
        c.line([(74.6, 132), (x, 114 + abs(a))], OL, 3.2); c.line([(74.6, 132), (x, 114 + abs(a))], W1, 1.5); c.ellipse(x, 113 + abs(a), 2.6, 3.4, W2, OL, 1.1)
    c.poly(rrect_pts(69, 124, 80, 137, 2), (150, 208, 188), OL, 1.4); c.line([(71.6, 127), (71.6, 134)], (220, 246, 234), 1.3)
    return c.result()


def hsteam(k, N=30):
    """김(84×124) 서른 장: 두 줄기가 오르며 하트를 그리고, 속이 차올라 뭉게뭉게한 하트가 되어 떠오르다 작은 하트로 흩어진다."""
    c = Canvas(84, 124, 6, 2)
    t = k / (N - 1)
    ease = lambda v: max(0.0, min(1.0, v)) ** 2 * (3 - 2 * max(0.0, min(1.0, v)))
    base = (42, 118)
    form = ease(t / 0.46)
    puff = ease((t - 0.34) / 0.26)
    gone = ease((t - 0.72) / 0.28)
    cy = 62 - 30 * ease((t - 0.36) / 0.64)
    size = 17 + 5 * puff + 3 * gone
    H = lambda u, s=1.0: (42 + s * size * 1.06 * math.sin(u) ** 3, cy - s * size * (13 * math.cos(u) - 5 * math.cos(2 * u) - 2 * math.cos(3 * u) - math.cos(4 * u)) / 16)
    tip = H(math.pi)

    def layer(draw, col, a, blur):
        lay = Image.new("L", c.img.size, 0)
        draw(ImageDraw.Draw(lay))
        arr = np.asarray(lay.filter(ImageFilter.GaussianBlur(blur * c.k))).astype(float) / 255 * a
        out = np.zeros((*arr.shape, 4), np.uint8); out[..., :3] = col; out[..., 3] = (arr * 255).astype(np.uint8)
        c.img.alpha_composite(Image.fromarray(out)); c.d = ImageDraw.Draw(c.img)

    def disk(d, x, y, r):
        d.ellipse([*c.P(x - r, y - r), *c.P(x + r, y + r)], fill=255)

    # 줄기: 냄비에서 하트 아래 끝까지, 그다음 양쪽으로 갈라져 하트를 따라 오른다.
    def strands(grow):
        def d_(d):
            n = 90
            for s in (-1, 1):
                for i in range(n + 1):
                    v = i / n
                    if v > form:
                        break
                    if v < 0.36:
                        q = v / 0.36
                        x = base[0] + 3.4 * math.sin(q * 5.5 - t * 9) * math.sin(q * math.pi) + s * 3.4 * (1 - q) ** 0.7
                        y = base[1] + (tip[1] - base[1]) * q
                    else:
                        u = math.pi - (v - 0.36) / 0.64 * math.pi
                        x, y = H(u)
                        x = 42 + (x - 42) * s
                    # 줄기 밑동은 하트가 다 되면 걷힌다
                    keep = 1.0 if v >= 0.36 else 1 - ease((t - 0.36 - 0.2 * v) / 0.2)
                    r = (2.1 + 1.3 * math.sin(v * 9 + 1)) * keep * (0.55 + 0.45 * min(1, (form - v) * 6)) + grow * keep
                    if v < 0.36:
                        r *= 0.45 + 0.4 * math.sin(v / 0.36 * math.pi)  # 줄기는 가늘게
                    if r > 0.3 and keep > 0.05:
                        disk(d, x, y, r)
        return d_

    def cloud(grow, sc=1.0):
        def d_(d):
            if puff <= 0:
                return
            d.polygon([c.P(*H(TAU * i / 60, sc * (0.86 + 0.14 * puff))) for i in range(60)], fill=255)
            for i in range(16):  # 뭉게뭉게한 가장자리
                x, y = H(TAU * (i + 0.5) / 16, sc * (0.84 + 0.14 * puff))
                near = min(1.0, math.hypot(x - tip[0], y - tip[1]) / 14)  # 아래 끝은 뾰족하게 남긴다
                disk(d, x, y, (2.6 + 1.4 * math.sin(i * 2.3 + t * 9)) * puff * near + grow)
        return d_

    fade = max(0.0, 1 - gone * 1.5)
    if fade > 0.02:
        for fn, g, a in ((strands, 1.4, 1.0), (cloud, 1.4, puff)):
            layer(fn(g), (236, 128, 150), 0.62 * fade * a, 0.55)  # 분홍 가장자리
        layer(strands(0), (255, 255, 255), 0.95 * fade, 0.35)
        layer(cloud(0), (255, 246, 247), 0.95 * fade * puff, 0.4)
        if puff > 0.3:
            def hi(d):
                for u in np.linspace(5.0, 5.7, 14):
                    x, y = H(u, 0.68); disk(d, x, y, 1.7 * puff)
            layer(hi, (255, 255, 255), fade, 0.3)
            def lo(d):
                for u in np.linspace(1.1, 2.5, 24):
                    x, y = H(u, 0.74); disk(d, x, y, 1.8 * puff)
            layer(lo, (255, 206, 214), 0.75 * fade, 0.9)
    if gone > 0:  # 작은 하트로 흩어진다
        a = math.sin(min(1.0, gone * 1.02) * math.pi) ** 0.6
        S = Canvas(84, 124, 6, 2)
        for i, (u, col) in enumerate(((0.9, 0), (1.9, 1), (3.14, 3), (4.4, 4), (5.4, 5 % len(RB)), (0.05, 2))):
            x, y = H(u, 0.6 + 0.85 * gone)
            heart(S, x, y - 5 * gone, (5.4 - (i % 3) * 0.9) * (1 - 0.4 * gone), mix(RB[col % len(RB)], (255, 255, 255), 0.35), (214, 116, 134), 0.8)
        S.img.putalpha(S.img.getchannel("A").point(lambda v: int(v * a)))
        c.img.alpha_composite(S.img)
    return c.result()


# ---------------------------------------------------------------- 만들기

H1 = {"window_4": 104, "shelf_4": 92, "table_4": 136, "stove_4": 206}
FX = {
    **{f"meteor_{k}": 48 for k in range(4)}, **{f"twinkle_{k}": 16 for k in range(4)}, "stardust": 16,
    **{f"fish_{s}_{k}": 20 for s in "abc" for k in ("0", "1", "2", "3", "turn")}, **{f"weed_{k}": 40 for k in range(8)},
    "bubble_0": 12, "bubble_1": 12, "bubble_pop": 12,
    **{f"fire_{k}": 70 for k in range(12)}, "ember_0": 10, "ember_1": 10, "fire_glow": 80,
    **{f"hsteam_{k}": 124 for k in range(30)},
}


def job(name: str) -> str:
    kind, *rest = name.split("_")
    if name in H1 or name in ("stardust", "fire_glow"):
        im = globals()[name]()
    elif kind in ("fish", "bubble"):
        im = globals()[kind](*rest)
    else:
        im = globals()[kind](int(rest[0]))
    save(im, name, H1.get(name) or FX[name], quality=88)
    return name


def sheet() -> None:
    op = lambda n: Image.open(IMG / "burrow" / "3.0x" / f"{n}.webp").convert("RGBA")
    W = Image.new("RGBA", (1800, 2000), (188, 150, 112, 255))
    x, y, rh = 10, 10, 0
    for n in [*H1, *FX]:
        im = op(n)
        if n.startswith("hsteam"):
            im = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
        if x + im.width > 1790 or n in ("meteor_0", "fire_0", "hsteam_0"):
            x, y, rh = 10, y + rh + 8, 0
        W.alpha_composite(im, (x, y)); x += im.width + 8; rh = max(rh, im.height)
    W.crop((0, 0, 1800, min(2000, y + rh + 10))).convert("RGB").save(BUILD / "moving_sheet.png")


def main(*picks: str) -> None:
    todo = [n for n in [*H1, *FX] if not picks or any(p in n for p in picks)]
    BUILD.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(5) as ex:
        list(ex.map(job, todo))
    sheet()
    print(f"움직이는 가구 그림 {len(todo)}장 완료")


if __name__ == "__main__":
    main(*sys.argv[1:])
