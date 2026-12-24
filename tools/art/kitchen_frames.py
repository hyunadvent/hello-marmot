"""굴 부엌에서 쓰는 마멋 동작: 쌀과자 굽기(k_*), 간식 나르기(n_*), 벽 파내기(d_*).

fed_frames_sheet.webp와 같은 화풍(짙은 갈색 외곽선, 밝은 털, 크림색 배)으로 프레임마다 자세·팔·발·얼굴·소품을
따로 그린다. 좌표는 fed_frames의 정사각(400×400)과 같아서 다른 움직임과 이어 붙여도 몸이 튀지 않는다.

실행: python tools/art/kitchen_frames.py [이름 일부 ...]
결과: assets/images/burrow/{,2.0x/,3.0x/}m_<덩치>_<프레임>.webp, 확인 시트 tools/art/build/kitchen_frames.png
"""
from __future__ import annotations

import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from burrow_art import FRAME_H, save
from common import BUILD
from fed_frames import _shape
from map_art import mix, sparkle
from tint_sizes import TINT, tint
from vec import Canvas, catmull, ellipse_pts

LINE = (88, 52, 30)
FUR, SHADE, LIGHT = (236, 186, 128), (212, 156, 104), (250, 212, 158)
BELLY, MUZ = (247, 212, 163), (250, 220, 172)
HAND, HAND_D = (184, 128, 92), (150, 98, 68)
LW = 3.4
S = 400


def sp(pts, closed=False, n=14):
    return catmull(list(pts), closed=closed, n=n)


def rot(pts, c, deg):
    t = math.radians(deg)
    k, s = math.cos(t), math.sin(t)
    return [(c[0] + (x - c[0]) * k - (y - c[1]) * s, c[1] + (x - c[0]) * s + (y - c[1]) * k) for x, y in pts]


class Art(Canvas):
    def __init__(self):
        super().__init__(S, S, 2, 2)

    def _lay(self, lay):
        self.img.alpha_composite(lay)
        self.d = ImageDraw.Draw(self.img)

    def box(self, pts, pad):
        """점들을 감싸는 픽셀 상자(그림 밖은 자른다). 필요한 자리만 계산해 빠르다."""
        q = [self.P(x, y) for x, y in pts]
        g = int(pad * self.k) + 2
        xs, ys = [x for x, _ in q], [y for _, y in q]
        x0, y0 = max(0, int(min(xs)) - g), max(0, int(min(ys)) - g)
        x1, y1 = min(self.img.width, int(max(xs)) + g), min(self.img.height, int(max(ys)) + g)
        return x0, y0, x1, y1

    def shade(self, m, at, shade, light, depth):
        """덩어리 모양 [m] 안쪽에 오른쪽 아래 그늘과 왼쪽 위 밝은 테를 넣는다."""
        M = np.asarray(m, float) / 255
        for dx, dy, blur, col, a in ((-depth * 0.5, -depth, depth * 0.32, shade, 0.85), (depth * 0.35, depth * 0.42, 1.0, light, 0.8)):
            off = Image.new("L", m.size, 0)
            off.paste(m, (int(dx * self.k), int(dy * self.k)))
            o = np.asarray(off.filter(ImageFilter.GaussianBlur(blur * self.k)), float) / 255
            out = np.zeros((*M.shape, 4), np.uint8)
            out[..., :3] = col
            out[..., 3] = (np.clip(M * (1 - o), 0, 1) * a * 255).astype(np.uint8)
            self.img.alpha_composite(Image.fromarray(out), at)
        self.d = ImageDraw.Draw(self.img)

    def fur(self, pts, base=FUR, shade=SHADE, light=LIGHT, depth=9.0, line=True):
        """털 덩어리: 오른쪽 아래 안쪽은 그늘, 왼쪽 위 가장자리는 밝은 테."""
        self.poly(pts, base, None)
        x0, y0, x1, y1 = self.box(pts, depth * 2)
        m = Image.new("L", (x1 - x0, y1 - y0), 0)
        ImageDraw.Draw(m).polygon([(x * self.k - x0, y * self.k - y0) for x, y in pts], fill=255)
        self.shade(m, (x0, y0), shade, light, depth)
        if line:
            self.poly(pts, None, LINE, LW)

    def soft(self, pts, col, a=1.0, blur=1.6):
        x0, y0, x1, y1 = self.box(pts, blur * 3)
        lay = Image.new("RGBA", (x1 - x0, y1 - y0), (*col, 0))
        ImageDraw.Draw(lay).polygon([(x * self.k - x0, y * self.k - y0) for x, y in pts], fill=(*col, int(255 * a)))
        self.img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(blur * self.k)), (x0, y0))
        self.d = ImageDraw.Draw(self.img)

    def stroke(self, pts, w=LW, col=LINE, n=14):
        self.line(sp(pts, n=n) if len(pts) > 2 else pts, col, w)


# ---------------------------------------------------------------- 몸


def tail(c, x, y, ang=12, L=44, w=14):
    """엉덩이 뒤 납작한 꼬리. (x, y)는 뿌리."""
    p = [(x - 8, y - w * 0.62), (x + L * 0.42, y - w * 0.74), (x + L * 0.78, y - w * 0.88), (x + L * 0.98, y - w * 0.5), (x + L * 1.02, y + w * 0.12), (x + L * 0.84, y + w * 0.68), (x + L * 0.42, y + w * 0.7), (x - 8, y + w * 0.5)]
    c.fur(rot(sp(p, True), (x, y), ang), depth=6)


def foot(c, x, y, side, lift=0.0, ang=0.0):
    """바닥에 붙인 발. 들면(lift) 발바닥이 살짝 보인다."""
    y -= lift
    p = [(x - side * 22, y - 13), (x + side * 4, y - 15), (x + side * 20, y - 7), (x + side * 27, y - 1), (x + side * 20, y + 3), (x + side * 2, y + 3), (x - side * 18, y + 2), (x - side * 27, y - 3)]
    q = rot(sp(p, True), (x, y), side * ang)
    c.fur(q, HAND, HAND_D, (214, 158, 118), depth=5)
    for d in (8, 17):
        a, b = rot([(x + side * d, y - 5), (x + side * (d + 4), y + 2)], (x, y), side * ang)
        c.stroke([a, b], 2.4)


def torso(c, hx, hy, bx=200.0, top=214.0, wide=1.0, low=374.0):
    """목부터 엉덩이까지. (hx, hy)는 머리 가운데, bx는 엉덩이 가운데."""
    n = hy + 46  # 목
    H = low - n
    row = [(56, -0.06), (76, 0.1), (90, 0.32), (98, 0.6), (93, 0.82), (72, 0.955), (38, 1.0)]
    pt = lambda s, w, q: (hx + (bx - hx) * min(1, max(0, q) * 1.25) + s * w * wide, n + H * q)
    p = [pt(-1, w, q) for w, q in row] + [(bx, low - 1.5)] + [pt(1, w, q) for w, q in reversed(row)]
    c.fur(sp(p, True), depth=13)
    cy, ry = n + H * 0.63, H * 0.37
    c.soft(ellipse_pts(hx + (bx - hx) * 0.85, cy, 63 * wide, ry), BELLY, 1, 1.1)
    c.soft(ellipse_pts(hx + (bx - hx) * 0.85 - 6, cy - 8, 44 * wide, ry * 0.68), mix(BELLY, (255, 236, 200), 0.35), 0.8, 7)


def head(c, x, y, tilt=0.0, tx=0.0, ty=0.0, eyes="open", mouth="smile", blush=True, look=(0, 0), dirt=False):
    """머리. tx·ty만큼 얼굴이 돌아간다(왼쪽·아래가 -/+)."""
    R = lambda pts: rot([(x + a, y + b) for a, b in pts], (x, y + 40), tilt)
    P1 = lambda a, b: R([(a, b)])[0]
    for s in (-1, 1):  # 귀
        ex, ey = s * 55 - tx * 0.35, -42 - ty * 0.3
        q = 15.5 if s * tx <= 0 else 14
        c.fur(R(ellipse_pts(ex, ey, q, q + 1, s * 20)), depth=5)
        c.soft(R(ellipse_pts(ex + s * 0.8, ey + 2, q * 0.52, q * 0.6, s * 20)), (196, 136, 98), 1, 0.6)
    half = [(0, -59), (24, -57), (44, -48), (58, -32), (66, -10), (77, 12), (82, 30), (79, 42), (70, 54)]
    L = [(-a, b) for a, b in reversed(half[1:])]
    edge = L + half
    chin = [(48, 62), (0, 66), (-48, 62)]
    shape = R(sp(edge + chin, True))
    # 턱 아래는 몸과 이어지므로 선을 긋지 않는다
    c.fur(shape, depth=7, line=False)
    c.soft(R(ellipse_pts(0, 58, 44, 12)), FUR, 1, 3)
    c.soft(R(sp([(-17, 60), (0, 64), (17, 60), (0, 69)], True)), SHADE, 0.75, 1.2)
    c.stroke(R(sp(edge)), LW)
    for s in (-1, 1):  # 목 주름
        c.stroke(R([(s * 79, 42), (s * 73, 51), (s * 64, 57)]), 2.6)
    # 얼굴
    mx, my = tx * 1.05, 26 + ty
    c.soft(R(ellipse_pts(mx, my + 3, 29.5, 28.5)), MUZ, 1, 0.8)
    if blush:
        for s in (-1, 1):
            k = 1 - (0.35 if s * tx > 6 else 0)
            c.soft(R(ellipse_pts(s * 51 * (1 - 0.1 * abs(tx) / 14) + tx * 0.8, 17 + ty * 0.8, 14 * k, 8.4)), (244, 158, 138), 0.72, 2.2)
    ex0 = 35.5
    for s in (-1, 1):
        ex, ey = s * ex0 * (0.88 if s * tx > 4 else 1) + tx * 0.9, -8 + ty * 0.9
        if eyes == "open":
            c.poly(R(ellipse_pts(ex, ey, 7.4, 9.4)), (58, 34, 24), LINE, 0.8)
            c.poly(R(ellipse_pts(ex - 1.8 + look[0], ey - 3.4 + look[1], 2.7, 3.1)), (255, 255, 255), None)
        elif eyes == "happy":
            c.stroke(R([(ex - 9, ey + 5), (ex - 6, ey - 3), (ex, ey - 6), (ex + 6, ey - 3), (ex + 9, ey + 5)]), 3.6)
        elif eyes == "shut":
            c.stroke(R([(ex - 9, ey - 1), (ex, ey + 4), (ex + 9, ey - 1)]), 3.4)
        elif eyes == "squeeze":
            c.stroke(R([(ex + s * 7, ey - 7), (ex - s * 5, ey), (ex + s * 7, ey + 7)]), 3.6)
        elif eyes == "down":
            c.poly(R(ellipse_pts(ex - 0.6, ey + 2, 7.2, 8.2)), (58, 34, 24), LINE, 0.8)
            c.poly(R(ellipse_pts(ex - 2.6, ey + 4.4, 2.4, 2.6)), (255, 255, 255), None)
    nx, ny = tx * 1.35, 4 + ty * 1.1
    top = ny + 9
    if mouth in ("smile", "grin"):
        c.poly(R([(nx - 7.4, top + 11), (nx + 7.4, top + 11), (nx + 6.6, top + 22), (nx, top + 23), (nx - 6.6, top + 22)]), (255, 253, 246), LINE, 2.0)
        c.stroke(R([(nx, top + 12), (nx, top + 22)]), 1.6)
        c.stroke(R([(nx - 20, top + 8), (nx - 12, top + 14), (nx, top + 10), (nx + 12, top + 14), (nx + 20, top + 8)]), 3.2)
    elif mouth == "open":
        c.poly(R(sp([(nx - 17, top + 7), (nx, top + 9), (nx + 17, top + 7), (nx + 13, top + 24), (nx, top + 33), (nx - 13, top + 24)], True)), (150, 62, 52), LINE, 3)
        c.soft(R(ellipse_pts(nx, top + 25, 8, 5)), (238, 134, 122), 1, 0.6)
        c.poly(R([(nx - 7, top + 8.6), (nx + 7, top + 8.6), (nx + 6, top + 18), (nx - 6, top + 18)]), (255, 253, 246), LINE, 1.8)
        c.stroke(R([(nx, top + 9), (nx, top + 17)]), 1.4)
    elif mouth == "o":
        c.poly(R(ellipse_pts(nx, top + 14, 6.4, 8.6)), (170, 84, 70), LINE, 2.8)
        c.soft(R(ellipse_pts(nx, top + 17, 3.4, 3.2)), (238, 134, 122), 1, 0.5)
    elif mouth == "hum":
        c.stroke(R([(nx - 13, top + 9), (nx - 7, top + 13.5), (nx, top + 10), (nx + 7, top + 13.5), (nx + 13, top + 9)]), 3.0)
    elif mouth == "firm":
        c.stroke(R([(nx - 11, top + 13), (nx, top + 10), (nx + 11, top + 13)]), 3.0)
    c.stroke(R([(nx, ny + 6), (nx, top + 10 if mouth != "o" else top + 5)]), 2.8)
    c.poly(R(sp([(nx - 13, ny - 3), (nx, ny - 8), (nx + 13, ny - 3), (nx + 8, ny + 6), (nx, ny + 9), (nx - 8, ny + 6)], True)), (98, 60, 42), LINE, 1.8)
    c.soft(R(ellipse_pts(nx - 3, ny - 4, 5.4, 2)), (176, 132, 106), 0.9, 0.6)
    if dirt:
        for a, b, r in ((-46, 32, 9), (38, -34, 7.5), (58, 26, 6), (-22, -44, 5)):
            c.soft(R(ellipse_pts(a, b, r, r * 0.66, 20)), (150, 104, 70), 0.75, 0.9)


def arm(c, pts, w0=20, w1=13, hand=0.0, grip=False, big=1.0, part="all", n=16):
    """어깨에서 손까지. pts: 가운데 선. 손은 마지막 점에서 hand도 방향(0=아래)으로 뻗는다."""
    (x0, y0), rest = pts[0], pts[1:]
    m = sp([(x0 + (200 - x0) * 0.2, y0 + 17), *rest], n=n)
    N = len(m)
    W = [w0 + (w1 - w0) * (i / (N - 1)) ** 0.9 for i in range(N)]
    x, y = m[-1]
    t = math.radians(hand)
    f = lambda u, v: (x + (u * math.cos(t) - v * math.sin(t)) * big, y + (u * math.sin(t) + v * math.cos(t)) * big)
    k = w1 / 13
    if grip:
        H = [f(-12 * k, -6), f(-14 * k, 6), f(-9 * k, 15), f(0, 17), f(9 * k, 15), f(14 * k, 6), f(12 * k, -6)]
    else:
        H = [f(-11 * k, -7), f(-15 * k, 7), f(-13 * k, 19), f(-7 * k, 17), f(-4 * k, 24), f(1 * k, 19), f(6 * k, 24), f(8 * k, 16), f(14 * k, 17), f(14 * k, 5), f(11 * k, -7)]
    if part != "hand":
        # 굽은 안쪽에서도 선이 엉키지 않게 동그라미를 이어 붙여 한 덩어리로 그린다
        skip = int(N * 0.2)
        for (px, py), w in list(zip(m, W))[skip:]:
            c.dot(px, py, w + LW / 2, LINE)
        X0, Y0, X1, Y1 = c.box(m, w0 + 12)
        M = Image.new("L", (X1 - X0, Y1 - Y0), 0)
        md = ImageDraw.Draw(M)
        for (px, py), w in zip(m, W):
            r = (w - LW / 2) * c.k
            qx, qy = px * c.k - X0, py * c.k - Y0
            md.ellipse([qx - r, qy - r, qx + r, qy + r], fill=255)
        c.img.paste((*FUR, 255), (X0, Y0), M)
        c.shade(M, (X0, Y0), SHADE, LIGHT, 6)
        c.soft(ellipse_pts(m[0][0], m[0][1], w0 * 1.12, w0 * 1.12), FUR, 1, 2.6)  # 어깨는 몸털과 이어진다
    if part == "arm":
        return
    c.fur(sp(H, True, 8), HAND, HAND_D, (212, 156, 116), depth=5)
    if grip:
        for u in (-4.4, 4.4):
            c.stroke([f(u, 5), f(u, 15)], 2.2)
    else:
        for u in (-5, 3.4):
            c.stroke([f(u, 11), f(u + 0.4, 18)], 2.0)
    c.soft([f(-9 * k, -2), f(9 * k, -2), f(10 * k, 9), f(-10 * k, 9)], HAND, 0.9, 2.0)


# ---------------------------------------------------------------- 소품

IRON, IRON_L, IRON_D = (104, 100, 116), (150, 148, 166), (70, 66, 80)
RAW, TOAST = ((255, 246, 222), (236, 214, 172)), ((246, 206, 136), (216, 158, 86))


def cracker(c, x, y, rx, ry, col=TOAST, ang=0.0, seed=1):
    """둥근 쌀과자. ry가 작으면 비스듬히 누운 모습, 두께가 보인다."""
    th = 5.5 * (1 - 0.5 * ry / rx)
    R = lambda p: rot(p, (x, y), ang)
    c.poly(R(ellipse_pts(x, y + th, rx, ry)), col[1], LINE, 2.8)
    c.poly(R(ellipse_pts(x, y, rx, ry)), col[0], LINE, 2.8)
    rnd = random.Random(seed)
    for _ in range(int(rx * 0.7)):
        a, q = rnd.uniform(0, 6.28), math.sqrt(rnd.uniform(0.02, 0.62))
        c.poly(R(ellipse_pts(x + rx * q * math.cos(a), y + ry * q * math.sin(a), rx * 0.09, max(1.0, ry * 0.11))), col[1], None)
    c.line(R(sp([(x - rx * 0.66, y - ry * 0.3), (x - rx * 0.3, y - ry * 0.66), (x + rx * 0.1, y - ry * 0.74)])), (255, 250, 232), 2.2)


def pan(c, x, y, ang=0.0, food=None, dy=0.0):
    """손잡이가 오른쪽인 프라이팬. (x, y)는 팬 가운데. food: (색, 기울기)."""
    R = lambda p: rot(p, (x, y), ang)
    c.poly(R(sp([(x + 38, y - 1), (x + 70, y - 6), (x + 100, y - 8), (x + 101, y + 1), (x + 70, y + 4), (x + 38, y + 8)], True)), (176, 118, 72), LINE, 3)
    c.line(R([(x + 62, y - 2.6), (x + 92, y - 4.4)]), (222, 170, 116), 2.2)
    c.poly(R(sp([(x - 46, y), (x - 40, y + 15), (x - 22, y + 21), (x + 22, y + 21), (x + 40, y + 15), (x + 46, y)], True)), IRON_D, LINE, 3.2)
    c.poly(R(ellipse_pts(x, y, 46, 14)), IRON_L, LINE, 3)
    c.poly(R(ellipse_pts(x, y + 1.6, 39, 10)), IRON, None)
    if food:
        fx, fy = R([(x, y - 3 + dy)])[0]
        cracker(c, fx, fy, 28, 8.4, food, ang)


def steam(c, x, y, h, bend, a=210):
    """김 한 줄기: 아래는 굵고 위로 갈수록 가늘다."""
    m = sp([(x, y), (x + bend, y - h * 0.3), (x - bend * 0.8, y - h * 0.66), (x + bend * 0.5, y - h)], n=14)
    N = len(m)
    lay = Image.new("RGBA", c.img.size, (255, 255, 255, 0))
    d = ImageDraw.Draw(lay)
    for i, (px, py) in enumerate(m):
        r = (1.4 + 3.6 * math.sin(math.pi * min(1, 0.18 + i / N))) * c.k
        X, Y = c.P(px, py)
        d.ellipse([X - r, Y - r, X + r, Y + r], fill=(255, 255, 255, a))
    c._lay(lay.filter(ImageFilter.GaussianBlur(0.9 * c.k)))


def spatula(c, x, y, ang):
    R = lambda p: rot(p, (x, y), ang)
    c.poly(R([(x - 3.6, y + 8), (x + 3.6, y + 8), (x + 3, y - 44), (x - 3, y - 44)]), (206, 150, 98), LINE, 2.6)
    c.poly(R(sp([(x - 11, y - 42), (x + 11, y - 42), (x + 14, y - 70), (x + 7, y - 77), (x - 7, y - 77), (x - 14, y - 70)], True, 6)), (238, 200, 146), LINE, 3)
    for u in (-5, 1, 7):
        c.line(R([(x + u - 1, y - 50), (x + u - 1, y - 67)]), (196, 146, 96), 2.2)


def chef_hat(c, x, y, tilt):
    """작은 요리사 모자. (x, y)는 정수리."""
    R = lambda p: rot(p, (x, y), tilt)
    puff = [(-27, -14), (-37, -28), (-30, -44), (-14, -46), (0, -55), (15, -46), (31, -43), (37, -27), (27, -13)]
    c.fur(R(sp([(x + a, y + b) for a, b in puff] + [(x, y - 8)], True)), (255, 253, 247), (226, 214, 200), (255, 255, 255), depth=6)
    for u in (-13, 1, 14):
        c.stroke(R([(x + u, y - 16), (x + u * 1.16, y - 29)]), 2.0, (206, 190, 172))
    band = [(x - 27, y - 16), (x, y - 13), (x + 27, y - 16), (x + 27, y - 1), (x, y + 3), (x - 27, y - 1)]
    c.poly(R(sp(band[:3]) + sp(band[3:])), (246, 146, 126), LINE, 3)
    c.line(R(sp([(x - 23, y - 11.6), (x, y - 9), (x + 23, y - 11.6)])), (255, 204, 188), 2.2)


def tray(c, x, y, tilt=0.0, jig=(0, 0, 0), back=False):
    """쌀과자를 쌓은 쟁반과 찻잔. (x, y)는 쟁반 윗면 가운데."""
    R = lambda p: rot(p, (x, y), tilt)
    P1 = lambda a, b: R([(x + a, y + b)])[0]
    c.poly(R(sp([(x - 74, y), (x - 66, y + 13), (x - 30, y + 19), (x + 30, y + 19), (x + 66, y + 13), (x + 74, y)], True)), (168, 112, 70), LINE, 3.2)
    c.poly(R(ellipse_pts(x, y, 74, 14.5)), (226, 176, 120), LINE, 3.2)
    c.poly(R(ellipse_pts(x, y + 1, 64, 10.6)), (244, 206, 154), (196, 144, 94), 1.6)
    for i, (a, b, s) in enumerate(((-32, -5, 1), (6, -4, 2), (-13, -15, 3))):
        px, py = P1(a + jig[i], b)
        cracker(c, px, py, 24, 7.6, TOAST, tilt, s)
    px, py = P1(-12 + jig[2] * 1.5, -29)
    cracker(c, px, py, 20, 7, TOAST, tilt + jig[2] * 1.6, 5)
    # 찻잔
    q = lambda a, b: P1(46 + a, b)
    c.stroke([q(14, -20), q(24, -19), q(22, -8), q(11, -7)], 6.6); c.stroke([q(14, -20), q(24, -19), q(22, -8), q(11, -7)], 2.8, (160, 204, 214))
    c.poly(sp([q(-15, -25), q(-13, -8), q(-7, 0), q(7, 0), q(13, -8), q(15, -25)], True, 6), (160, 204, 214), LINE, 3)
    c.poly(R(ellipse_pts(x + 46, y - 25, 15, 4.8)), (190, 126, 74), LINE, 2.6)
    c.line([q(-9, -17), q(-7, -8)], (226, 244, 246), 2.6)


def dust(c, spec):
    for x, y, r in spec:
        c.poly(sp([(x - r, y + r * 0.2), (x - r * 0.5, y - r * 0.8), (x + r * 0.6, y - r * 0.7), (x + r, y + r * 0.1), (x + r * 0.3, y + r * 0.8), (x - r * 0.6, y + r * 0.7)], True, 6), (166, 116, 78), LINE, 2.4)
        c.line([(x - r * 0.4, y - r * 0.3), (x + r * 0.1, y - r * 0.45)], (208, 160, 116), 2)


def motion(c, *lines):
    for ln in lines:
        c.stroke(ln, 2.8, (150, 106, 74))


def _hold(c, left, right, thing):
    """팔 → 든 물건 → 손 차례로 그린다(물건이 팔 앞, 손가락이 물건 앞)."""
    arms = [a for a in (left, right) if a]
    for a in arms:
        arm(c, *a, part="arm")
    thing()
    for a in arms:
        arm(c, *a, part="hand")


# ---------------------------------------------------------------- 굽기: 왼쪽에 팬을 들고 굽는다


def k_drop():
    """반죽 한 덩이를 팬에 톡 넣는다."""
    c = Art()
    tail(c, 288, 352, 10)
    foot(c, 144, 389, -1); foot(c, 256, 389, 1)
    torso(c, 194, 168, 200)
    head(c, 192, 168, -5, -11, 5, "down", "hum")
    chef_hat(c, 188, 112, -6)
    c.poly(sp([(66, 232), (80, 222), (95, 231), (93, 246), (80, 252), (67, 246)], True), RAW[0], LINE, 3)
    c.soft(ellipse_pts(84, 243, 8, 4), RAW[1], 0.9, 1)
    motion(c, [(62, 214), (62, 224)], [(98, 212), (98, 222)])
    arm(c, [(274, 232), (262, 262), (206, 262), (160, 240)], 21, 13, 98)
    _hold(c, ([(124, 238), (110, 274), (132, 294)], 19, 13, -88, True), None, lambda: pan(c, 82, 286, -3))
    return c


def k_fry0():
    """지글지글: 뒤집개를 들고 들여다본다."""
    c = Art()
    tail(c, 288, 352, 8)
    foot(c, 144, 389, -1); foot(c, 256, 389, 1)
    torso(c, 196, 168, 200)
    head(c, 195, 168, -3, -10, 4, "down", "hum")
    chef_hat(c, 192, 112, -4)
    steam(c, 62, 262, 52, 7); steam(c, 88, 258, 66, -7)
    spatula(c, 312, 232, 14)
    arm(c, [(274, 234), (300, 268), (310, 238)], 20, 13, 186, True)
    _hold(c, ([(124, 238), (110, 274), (132, 292)], 19, 13, -88, True), None, lambda: pan(c, 82, 284, -3, RAW))
    return c


def k_fry1():
    """지글지글 두 번째: 팬을 살짝 흔들고 몸이 반대로 기운다."""
    c = Art()
    tail(c, 290, 350, -4)
    foot(c, 144, 389, -1); foot(c, 256, 389, 1)
    torso(c, 203, 170, 200)
    head(c, 204, 170, 4, -7, 4, "happy", "hum")
    chef_hat(c, 208, 114, 5)
    steam(c, 66, 256, 62, -7); steam(c, 94, 254, 48, 6); steam(c, 46, 262, 34, 5)
    motion(c, [(28, 270), (24, 281), (28, 292)], [(136, 304), (128, 310), (116, 311)])
    spatula(c, 318, 226, 26)
    arm(c, [(278, 236), (306, 266), (316, 234)], 20, 13, 194, True)
    _hold(c, ([(128, 240), (112, 272), (132, 290)], 19, 13, -88, True), None, lambda: pan(c, 80, 280, 2, RAW))
    return c


def k_dip():
    """던지기 앞: 무릎을 굽혀 팬을 낮춘다."""
    c = Art()
    tail(c, 292, 358, 22)
    foot(c, 138, 389, -1); foot(c, 262, 389, 1)
    torso(c, 198, 190, 200, wide=1.07)
    head(c, 196, 190, -4, -9, 0, "open", "firm", look=(-1.4, 0))
    chef_hat(c, 192, 135, -5)
    motion(c, [(40, 292), (40, 304)], [(120, 290), (120, 302)])
    spatula(c, 316, 262, 32)
    arm(c, [(276, 256), (304, 290), (314, 266)], 20, 13, 194, True)
    _hold(c, ([(124, 258), (108, 300), (131, 332)], 19, 13, -80, True), None, lambda: pan(c, 80, 324, 8, RAW))
    return c


def k_toss():
    """휙: 발끝으로 서서 팬을 올려 친다. 쌀과자가 막 떠오른다."""
    c = Art()
    tail(c, 286, 344, -14)
    foot(c, 150, 389, -1, 6, 14); foot(c, 250, 389, 1, 6, 14)
    torso(c, 202, 156, 200, wide=0.95, low=370)
    head(c, 204, 156, 3, -9, -7, "open", "o", look=(-1, -2))
    chef_hat(c, 208, 99, 4)
    cracker(c, 76, 186, 28, 13, RAW, -24)
    motion(c, [(50, 206), (46, 220)], [(78, 214), (77, 226)], [(106, 198), (108, 212)])
    spatula(c, 322, 204, 36)
    arm(c, [(276, 224), (308, 240), (320, 208)], 20, 13, 200, True)
    _hold(c, ([(126, 226), (108, 238), (131, 230)], 19, 13, -104, True), None, lambda: pan(c, 84, 240, -16))
    return c


def k_air():
    """공중제비: 쌀과자가 머리 위에서 모로 선다. 고개를 젖혀 올려다본다."""
    c = Art()
    tail(c, 286, 344, -18)
    foot(c, 148, 389, -1); foot(c, 252, 389, 1)
    torso(c, 206, 162, 200, wide=0.97)
    head(c, 210, 162, 8, -13, -11, "open", "open", look=(-1.4, -2))
    chef_hat(c, 219, 106, 11)
    cracker(c, 74, 98, 8, 27, RAW, 18)
    motion(c, [(44, 84), (40, 100), (46, 116)], [(104, 82), (109, 98), (104, 114)], [(76, 142), (77, 158)])
    spatula(c, 324, 196, 40)
    arm(c, [(278, 230), (312, 238), (322, 202)], 20, 13, 200, True)
    _hold(c, ([(130, 232), (110, 254), (133, 258)], 19, 13, -96, True), None, lambda: pan(c, 84, 262, -6))
    return c


def k_fall():
    """노릇한 면을 위로 하고 떨어진다. 팬을 받치며 눈으로 좇는다."""
    c = Art()
    tail(c, 288, 350, 2)
    foot(c, 142, 389, -1); foot(c, 258, 389, 1)
    torso(c, 200, 172, 200, wide=1.02)
    head(c, 199, 172, -2, -12, -3, "open", "o", look=(-1.6, -1))
    chef_hat(c, 197, 116, -2)
    cracker(c, 80, 212, 28, 11, TOAST, 12)
    motion(c, [(56, 172), (55, 190)], [(82, 164), (82, 184)], [(106, 176), (107, 192)])
    spatula(c, 318, 224, 28)
    arm(c, [(276, 238), (306, 264), (316, 232)], 20, 13, 194, True)
    _hold(c, ([(126, 242), (110, 280), (132, 298)], 19, 13, -86, True), None, lambda: pan(c, 82, 292, 0))
    return c


def k_catch():
    """착! 받으면서 몸이 눌리고 김이 훅 오른다."""
    c = Art()
    tail(c, 292, 360, 26)
    foot(c, 136, 389, -1); foot(c, 264, 389, 1)
    torso(c, 197, 194, 200, wide=1.09)
    head(c, 195, 194, -5, -8, 2, "squeeze", "smile")
    chef_hat(c, 190, 137, -8)
    steam(c, 52, 300, 40, -8); steam(c, 82, 292, 56, 7)
    motion(c, [(30, 312), (20, 306)], [(28, 330), (17, 332)])
    spatula(c, 320, 262, 40)
    arm(c, [(276, 260), (306, 292), (318, 268)], 20, 13, 198, True)
    _hold(c, ([(124, 262), (108, 304), (131, 334)], 19, 13, -82, True), None, lambda: pan(c, 80, 326, 5, TOAST, 2))
    return c


def k_sniff():
    """킁킁: 팬을 얼굴 가까이 들고 냄새를 맡는다."""
    c = Art()
    tail(c, 288, 350, -8)
    foot(c, 144, 389, -1); foot(c, 256, 389, 1)
    torso(c, 192, 172, 200)
    head(c, 186, 174, -10, -9, 7, "shut", "hum")
    chef_hat(c, 176, 119, -12)
    steam(c, 66, 226, 58, 8); steam(c, 92, 220, 42, -6)
    arm(c, [(262, 244), (292, 280), (262, 302)], 21, 14, 62)
    _hold(c, ([(120, 242), (106, 270), (131, 264)], 19, 13, -96, True), None, lambda: pan(c, 80, 254, -4, TOAST))
    return c


def k_done():
    """완성: 팬을 번쩍 들고 만세."""
    c = Art()
    tail(c, 286, 344, -22)
    foot(c, 146, 389, -1, 0, 8); foot(c, 254, 389, 1, 0, 8)
    torso(c, 202, 160, 200, wide=0.98)
    head(c, 204, 160, 4, -3, -2, "happy", "open")
    chef_hat(c, 209, 103, 6)
    for x, y, r in ((46, 160, 11), (104, 158, 8), (76, 142, 9), (344, 118, 11), (322, 90, 7)):
        sparkle(c, x, y, r, (255, 206, 96))
    arm(c, [(272, 226), (304, 216), (320, 176)], 20, 13, 196)
    _hold(c, ([(128, 228), (106, 226), (131, 206)], 19, 13, -100, True), None, lambda: pan(c, 78, 208, -8, TOAST))
    return c


# ---------------------------------------------------------------- 나르기: 쟁반을 들고 옆으로 걷는다
#
# 몸은 사용자가 그린 걷기 프레임(hires/marmot/walk_medium_*)을 그대로 쓴다. 흔드는 두 팔만 지워 등선과 배를
# 새로 잇고, 쟁반을 받쳐 든 팔을 장마다 새로 그린다. 오른쪽을 보고 그린 뒤 뒤집어 왼쪽을 보게 저장한다.

WALK = Path(__file__).resolve().parent / "hires" / "marmot"
# 팔을 지울 자리(걷기 그림 픽셀). back은 팔 뒤에 가려졌던 등선, arm은 몸 안에서 팔이 지나는 자리,
# front는 이 x 오른쪽에 있는 먼 팔을 지우는 배 앞선.
_STEP = {
    "back": [(229, 306), (214, 334), (200, 368), (188, 408), (181, 446), (178, 484)],
    "arm": [(170, 312), (250, 312), (280, 345), (280, 425), (240, 440), (205, 476), (170, 482)],
    "front": [(450, 336), (456, 362), (464, 392), (471, 424), (475, 456), (476, 480)],
}
_BODY = [
    _STEP,
    {
        "arm": [(238, 380), (262, 368), (326, 360), (362, 364), (386, 440), (388, 512), (340, 516), (250, 460)],
        "front": [(462, 362), (467, 384), (471, 412), (474, 440), (474, 468), (472, 496)],
    },
    {
        "back": [(228, 310), (212, 338), (198, 372), (186, 412), (178, 450), (175, 488)],
        "arm": _STEP["arm"],
        "front": [(450, 340), (454, 366), (461, 396), (468, 428), (472, 460), (472, 484)],
    },
    {"arm": [(276, 420), (350, 360), (384, 362), (458, 440), (462, 504), (420, 510), (310, 488)]},
]


def _fill(a, hole):
    """[hole] 안을 둘레 색에서 고르게 번지게 채운다(투명한 쪽에서는 번지지 않는다)."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.linalg import spsolve

    ys, xs = np.nonzero(hole)
    idx = np.full(hole.shape, -1)
    idx[ys, xs] = np.arange(len(ys))
    n = len(ys)
    diag, rhs, I, J = np.zeros(n), np.zeros((n, 3)), [], []
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        y, x = ys + dy, xs + dx
        q = idx[y, x]
        ok = q >= 0
        I.append(np.nonzero(ok)[0]); J.append(q[ok])
        e = ~ok & (a[y, x, 3] > 250) & (a[y, x, :3].mean(-1) > 150)  # 외곽선 색은 번지지 않게
        rhs[e] += a[y[e], x[e], :3]
        diag += ok | e
    I, J = np.concatenate(I), np.concatenate(J)
    near = rhs[diag > 0].sum(0) / max(1, (rhs[:, 0] > 0).sum())  # 외따로 갇힌 점은 평균색
    rhs += near * 1e-6
    m = coo_matrix((-np.ones(len(I)), (I, J)), (n, n)).tocsr() + coo_matrix((diag + 1e-6, (range(n), range(n))), (n, n)).tocsr()
    for c in range(3):
        a[ys, xs, c] = np.clip(spsolve(m, rhs[:, c]), 0, 255)
    a[ys, xs, 3] = 255


def _walker(i):
    """팔 없는 걷기 [i]번째 몸(720×700)."""
    im = Image.open(WALK / f"walk_medium_{i}.png").convert("RGBA")
    a, spec = np.array(im), _BODY[i]
    h, w = a.shape[:2]

    def region(pts):
        m = Image.new("L", (w, h), 0)
        ImageDraw.Draw(m).polygon([tuple(p) for p in pts], fill=255)
        return np.asarray(m) > 0

    inner = np.ones((h, w), bool)
    lines = []
    for key, far in (("back", 0), ("front", w - 1)):
        if key in spec:
            ln = sp(spec[key], n=10)
            out = region([(far, ln[0][1]), *ln, (far, ln[-1][1])])
            if key == "back":  # 꼬리·머리는 남긴다
                out &= np.arange(w)[None, :] < 260
            a[out] = 0
            inner &= ~out
            yy, xx = np.mgrid[:h, :w]
            for (ex, ey), past in ((ln[0], yy < ln[0][1]), (ln[-1], yy > ln[-1][1])):  # 선 끝 너머의 몸 밖은 비워 둔다
                inner &= ~(past & ((xx < ex + 4) if key == "back" else (xx > ex - 4)))
            lines.append(ln)
    hole = region(sp(spec["arm"], True, 8)) & inner
    for ln in lines:  # 새로 잇는 선 둘레에 남은 예전 선도 지운다
        m = Image.new("L", (w, h), 0)
        md = ImageDraw.Draw(m)
        for x, y in ln:
            md.ellipse([x - 12, y - 12, x + 12, y + 12], fill=255)
        hole |= (np.asarray(m) > 0) & inner
    _fill(a, hole)
    return Image.fromarray(a), lines


def _carry(i, tx, ty, tilt, jig, elbow):
    """걷기 [i]번째 몸에 쟁반 든 팔. (tx, ty)는 쟁반 가운데, elbow는 가까운 팔꿈치."""
    c = Art()
    U = lambda x, y: (x / 2 + 20, y / 2 + 45)  # 걷기 그림 픽셀 → 이 그림의 단위
    body, lines = _walker(i)
    k = c.k / 2
    # 먼 팔: 몸 뒤에서 나와 쟁반 저쪽을 받친다
    arm(c, [(236, 228), (262, 262), (tx + 14, ty + 4)], 14, 10, -84, True, 0.8, part="arm", n=60)
    big = body.resize((round(body.width * k), round(body.height * k)), Image.LANCZOS)
    c.img.alpha_composite(big, (round(20 * c.k), round(45 * c.k)))
    c.d = ImageDraw.Draw(c.img)
    for ln in lines:
        c.stroke([U(x, y) for x, y in ln], 2.7, WALK_LINE, 4)
    # 쟁반은 옆에서 본 만큼 작게
    t = Art()
    tray(t, 200, 200, tilt, jig)
    z = 0.74
    q = t.img.resize((round(t.img.width * z),) * 2, Image.LANCZOS)
    c.img.alpha_composite(q.crop(((q.width - round(230 * z * c.k)) // 2, 0, (q.width + round(230 * z * c.k)) // 2, q.height)).crop((0, 0, round(230 * z * c.k), q.height)), (round((tx - 115 * z) * c.k), round((ty - 200 * z) * c.k)))
    c.d = ImageDraw.Draw(c.img)
    arm(c, [(172, 236), elbow, (tx - 32, ty + 13)], 19, 12, -76, True, n=60)
    c.img = c.img.transpose(Image.FLIP_LEFT_RIGHT)
    return c


WALK_LINE = (92, 53, 28)


def n_step0():
    """성큼 내딛는다. 쟁반이 뒤로 살짝 기운다."""
    return _carry(0, 300, 268, -3, (3, 2, 4), (186, 284))


def n_mid0():
    """발을 모으며 몸이 올라간다."""
    return _carry(1, 299, 263, 0, (0, 0, 0), (188, 280))


def n_step1():
    """다시 성큼. 쌀과자가 앞으로 쏠린다."""
    return _carry(2, 300, 269, 3, (-3, -2, -4), (185, 285))


def n_mid1():
    """발을 들어 옮긴다."""
    return _carry(3, 298, 266, 1, (-1, 0, -2), (187, 283))


def n_lift():
    """몸을 굽혀 쟁반을 든다."""
    c = Art()
    tail(c, 292, 360, 24)
    foot(c, 136, 389, -1); foot(c, 264, 389, 1)
    torso(c, 196, 198, 200, wide=1.09)
    head(c, 194, 198, -4, -8, 8, "down", "firm")
    _hold(c, ([(120, 268), (92, 312), (120, 340)], 19, 13, -72, True), ([(274, 268), (300, 312), (270, 340)], 19, 13, 72, True), lambda: tray(c, 194, 330))
    return c


def n_offer():
    """"드세요!" 쟁반을 앞으로 내민다."""
    c = Art()
    tail(c, 288, 350, -12)
    foot(c, 144, 389, -1); foot(c, 256, 389, 1)
    torso(c, 200, 164, 200)
    head(c, 201, 164, 3, 0, 0, "happy", "open")
    _hold(c, ([(124, 236), (94, 282), (126, 306)], 19, 14, -76, True), ([(276, 236), (306, 282), (274, 306)], 19, 14, 76, True), lambda: tray(c, 200, 296))
    steam(c, 246, 262, 34, 5, 200)
    return c


def n_proud():
    """두 손을 허리에 얹고 으쓱."""
    c = Art()
    tail(c, 288, 346, -20)
    foot(c, 142, 389, -1); foot(c, 258, 389, 1)
    torso(c, 202, 162, 200)
    head(c, 203, 160, 3, 2, -4, "happy", "smile")
    arm(c, [(128, 230), (84, 262), (112, 300)], 20, 13, -62)
    arm(c, [(276, 230), (318, 262), (288, 300)], 20, 13, 62)
    for x, y, r in ((82, 142, 10), (326, 128, 11), (344, 158, 7)):
        sparkle(c, x, y, r, (255, 206, 96))
    return c


# ---------------------------------------------------------------- 파내기: 벽을 보고 선 뒷모습


def _back(hx, hy, tilt, bx, feet, tl, wide=1.0):
    """뒷모습 몸통과 머리(얼굴이 안 보인다). 팔은 몸보다 앞(벽 쪽)이라 먼저 그린다."""
    def paint(c):
        for s, (l, a) in zip((-1, 1), feet):
            foot(c, bx + s * 56, 389, s, l, a)
        n = hy + 46
        H = 376 - n
        row = [(56, -0.06), (78, 0.1), (92, 0.32), (100, 0.62), (95, 0.83), (72, 0.96), (38, 1.0)]
        pt = lambda s, w, q: (hx + (bx - hx) * min(1, max(0, q) * 1.25) + s * w * wide, n + H * q)
        c.fur(sp([pt(-1, w, q) for w, q in row] + [(bx, 375)] + [pt(1, w, q) for w, q in reversed(row)], True), depth=14)
        c.soft(sp([(hx - 30, n + 14), (hx + (bx - hx) * 0.5 - 40, n + H * 0.45), (bx - 26, n + H * 0.72), (bx + 26, n + H * 0.72), (hx + (bx - hx) * 0.5 + 40, n + H * 0.45), (hx + 30, n + 14)], True), mix(FUR, SHADE, 0.5), 0.55, 9)
        R = lambda pts: rot([(hx + a, hy + b) for a, b in pts], (hx, hy + 40), tilt)
        for s in (-1, 1):
            c.fur(R(ellipse_pts(s * 55, -42, 15, 16, s * 20)), mix(FUR, SHADE, 0.3), depth=5)
        half = [(0, -59), (24, -57), (44, -48), (58, -32), (66, -10), (77, 12), (82, 30), (79, 42), (70, 54)]
        edge = [(-a, b) for a, b in reversed(half[1:])] + half
        c.fur(R(sp(edge + [(48, 62), (0, 66), (-48, 62)], True)), depth=7, line=False)
        c.soft(R(ellipse_pts(0, 60, 46, 12)), FUR, 1, 3)
        c.stroke(R(sp(edge)), LW)
        for s in (-1, 1):
            c.stroke(R([(s * 79, 42), (s * 73, 51), (s * 62, 57)]), 2.6)
        for a, b in ((-20, -22), (2, -14), (22, -24), (-8, 8), (16, 6)):  # 뒤통수 털 결
            c.stroke(R([(a - 5, b), (a, b + 4), (a + 5, b)]), 2.2, SHADE)
        for a, q in ((-26, 0.3), (20, 0.36), (-4, 0.5), (38, 0.58), (-44, 0.6)):
            x, y = hx + (bx - hx) * q + a, n + H * q
            c.stroke([(x - 6, y), (x, y + 4), (x + 6, y)], 2.2, SHADE)
        # 꼬리는 이쪽으로 늘어진다
        t = [(bx - 13, 344), (bx - 20, 366), (bx - 17, 388), (bx, 394), (bx + 17, 388), (bx + 20, 366), (bx + 13, 344), (bx, 338)]
        c.fur(rot(sp(t, True), (bx, 344), tl), mix(FUR, HAND, 0.25), depth=6)
    return paint


def _dig(hx, hy, tilt, feet, tl, left, right, clods, wide=1.0):
    c = Art()
    arm(c, *left); arm(c, *right)
    _back(hx, hy, tilt, 200, feet, tl, wide)(c)
    dust(c, clods)
    return c


def d_up0():
    """왼손을 높이 치켜든다."""
    return _dig(206, 172, 4, ((0, 0), (0, 0)), -8, ([(136, 236), (92, 190), (86, 132)], 21, 15, 184, False, 1.1), ([(270, 236), (312, 238), (322, 206)], 20, 14, 190, False, 1.0), [(352, 190, 7)])


def d_down0():
    """왼손으로 콱 긁어내린다. 흙이 튄다."""
    return _dig(192, 184, -5, ((0, 0), (0, 0)), 10, ([(130, 246), (78, 252), (70, 274)], 21, 15, 20, False, 1.1), ([(268, 240), (308, 206), (316, 172)], 20, 14, 190, False, 1.0), [(48, 236, 9), (70, 216, 6), (40, 268, 6), (104, 206, 5)], 1.03)


def d_up1():
    """오른손을 높이 치켜든다."""
    return _dig(194, 172, -4, ((0, 0), (0, 0)), 8, ([(130, 236), (88, 238), (78, 206)], 20, 14, 170, False, 1.0), ([(264, 236), (308, 190), (314, 132)], 21, 15, 176, False, 1.1), [(48, 190, 7)])


def d_down1():
    """오른손으로 콱 긁어내린다."""
    return _dig(208, 184, 5, ((0, 0), (0, 0)), -10, ([(132, 240), (92, 206), (84, 172)], 20, 14, 170, False, 1.0), ([(270, 246), (322, 252), (330, 274)], 21, 15, -20, False, 1.1), [(352, 236, 9), (330, 216, 6), (360, 268, 6), (296, 206, 5)], 1.03)


def d_push():
    """두 손으로 힘껏 민다."""
    return _dig(200, 194, 0, ((0, 0), (0, 0)), 0, ([(134, 250), (98, 214), (104, 160)], 21, 15, 176, False, 1.1), ([(266, 250), (302, 214), (296, 160)], 21, 15, 184, False, 1.1), [(60, 170, 6), (344, 176, 7), (200, 104, 5)], 1.06)


def d_wipe():
    """돌아서서 이마를 닦는다. 얼굴에 흙이 묻었다."""
    c = Art()
    tail(c, 288, 352, 6)
    foot(c, 144, 389, -1); foot(c, 256, 389, 1)
    torso(c, 200, 170, 200)
    c.soft(ellipse_pts(172, 322, 14, 8, 20), (170, 120, 82), 0.6, 1.4)
    head(c, 199, 170, -3, 3, 0, "shut", "smile", dirt=True)
    arm(c, [(124, 236), (92, 268), (100, 300)], 20, 13, 4)
    arm(c, [(278, 236), (320, 206), (268, 140)], 20, 14, 112)
    c.poly(sp([(308, 112), (315, 125), (308, 133), (301, 125)], True, 6), (168, 214, 240), LINE, 2.4)
    return c


def d_cheer():
    """뚫었다! 흙투성이로 만세."""
    c = Art()
    tail(c, 286, 344, -20)
    foot(c, 142, 389, -1, 0, 8); foot(c, 258, 389, 1, 0, 8)
    torso(c, 200, 160, 200, wide=0.98)
    c.soft(ellipse_pts(228, 316, 13, 8, -20), (170, 120, 82), 0.6, 1.4)
    head(c, 200, 160, 2, 0, -3, "happy", "open", dirt=True)
    arm(c, [(128, 226), (92, 210), (76, 166)], 20, 13, 166)
    arm(c, [(272, 226), (308, 210), (324, 166)], 20, 13, 194)
    for x, y, r in ((56, 116, 11), (346, 110, 11), (330, 84, 7), (76, 88, 7)):
        sparkle(c, x, y, r, (255, 206, 96))
    return c


COOK = ["k_drop", "k_fry0", "k_fry1", "k_dip", "k_toss", "k_air", "k_fall", "k_catch", "k_sniff", "k_done"]
CARRY = ["n_lift", "n_step0", "n_mid0", "n_step1", "n_mid1", "n_offer", "n_proud"]
DIG = ["d_up0", "d_down0", "d_up1", "d_down1", "d_push", "d_wipe", "d_cheer"]


def job(name: str, draft: bool = False) -> str:
    raw = globals()[name]().result(0.5)  # 400×400의 1배 → 아래에서 덩치를 입힌다
    raw = raw.resize((S, S), Image.LANCZOS) if raw.width != S else raw
    BUILD.mkdir(parents=True, exist_ok=True)
    raw.save(BUILD / f"kf_{name}.png")
    if draft:
        return name
    for size in ("medium",) if name in DIG else ("small", "medium", "large"):
        sq, _ = _shape(raw, size, (200, 300))
        if size in TINT:
            sq = tint(sq, size)
        save(sq, f"m_{size}_{name}", FRAME_H, quality=86)
    return name


def sheet() -> None:
    names = COOK + CARRY + DIG
    W = Image.new("RGBA", (6 * 300, 4 * 300), (205, 220, 190, 255))
    for i, n in enumerate(names):
        im = Image.open(BUILD / f"kf_{n}.png").resize((300, 300), Image.LANCZOS)
        W.alpha_composite(im, (i % 6 * 300, i // 6 * 300))
    W.convert("RGB").save(BUILD / "kitchen_frames.png")


def main(*picks: str) -> None:
    draft = "-d" in picks  # 확인 시트만
    picks = tuple(p for p in picks if p != "-d")
    todo = [n for n in COOK + CARRY + DIG if not picks or any(p in n for p in picks)]
    with ProcessPoolExecutor(5) as ex:
        list(ex.map(job, todo, [draft] * len(todo)))
    sheet()
    print(f"부엌 동작 {len(todo)}장 완료")


if __name__ == "__main__":
    main(*sys.argv[1:])
