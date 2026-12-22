"""게임 화면 2차 디자인(docs/reference/게임 화면 목표.png) 그림.

따뜻한 파스텔 잔디밭 바탕, 나무 판 틀, 덤불 닫힌 칸, 모래 열린 칸, 나무 리본 제목,
나무 테 알약·둥근 버튼, 바느질 말풍선, 장식(새싹·버섯·클로버·민들레), 마멋 발 손가락.

실행: python tools/art/game_v2.py
"""
from __future__ import annotations

import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

from common import save_multi
from tiles_ui import rrect_pts, star4
from vec import BELLY, FUR, FUR_SHADE, OUTLINE, Canvas, catmull, clover, grass_tuft, rice_cracker

# 목표 그림에서 뽑은 색
BG = (201, 214, 139)
BG_L = (214, 225, 156)
BG_D = (180, 198, 118)
BG_STROKE = (160, 184, 104)
OL = (122, 84, 52)  # 판·버튼의 부드러운 갈색 외곽선
OL_D = (98, 64, 38)
WOOD = (214, 166, 112)
WOOD_L = (230, 190, 138)
WOOD_D = (182, 134, 86)
WOOD_GRAIN = (192, 146, 98)
SAND = (232, 194, 146)
SAND_L = (240, 208, 162)
SAND_D = (214, 172, 124)
SAND_DOT = (210, 168, 118)
BUSH = (176, 204, 110)
BUSH_L = (198, 222, 134)
BUSH_D = (126, 156, 74)
BUSH_DD = (104, 132, 60)
SOIL = (176, 128, 84)
SOIL_D = (140, 98, 62)
CREAM = (252, 246, 230)
CREAM_D = (238, 224, 196)
TAN = (206, 160, 110)
TAN_L = (226, 186, 136)


def noise(w: int, h: int, scale: float, seed: int) -> np.ndarray:
    """0~1 부드러운 잡음(여러 크기 겹침)."""
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w))
    amp, tot = 1.0, 0.0
    s = scale
    for _ in range(4):
        n = rng.random((max(2, int(h / s)) + 2, max(2, int(w / s)) + 2))
        n = ndimage.zoom(n, (h / (n.shape[0] - 2), w / (n.shape[1] - 2)), order=3)[:h, :w]
        out += n * amp
        tot += amp
        amp *= 0.5
        s /= 2
    out /= tot
    return (out - out.min()) / (out.max() - out.min() + 1e-9)


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def tint_layer(mask: np.ndarray, color, alpha: float) -> Image.Image:
    h, w = mask.shape
    arr = np.zeros((h, w, 4), np.uint8)
    arr[..., 0], arr[..., 1], arr[..., 2] = color
    arr[..., 3] = np.clip(mask * alpha * 255, 0, 255).astype(np.uint8)
    return Image.fromarray(arr)


# ---------------------------------------------------------------- 바탕


def meadow_bg(W=390, H=844, k=3, seed=21) -> Image.Image:
    """화면 전체 잔디밭(이어 붙이지 않는 한 장). 옅은 얼룩 + 잔디 획 + 클로버."""
    w, h = W * k, H * k
    base = np.zeros((h, w, 3))
    n = noise(w, h, 260 * k / 3, seed)
    n2 = noise(w, h, 90 * k / 3, seed + 1)
    t = np.clip(n * 0.75 + n2 * 0.25, 0, 1)
    for i in range(3):
        base[..., i] = BG_D[i] + (BG_L[i] - BG_D[i]) * t
    img = Image.fromarray(base.astype(np.uint8)).convert("RGBA")
    rnd = random.Random(seed)
    c = Canvas(W, H, k, 1)
    c.img.alpha_composite(img.resize(c.img.size, Image.BILINEAR))
    # 옅은 밝은 원 얼룩(잔디밭 빛)
    glow = Image.new("RGBA", c.img.size, (200, 214, 140, 0))
    gd = ImageDraw.Draw(glow)
    for _ in range(70):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H)
        rx, ry = rnd.uniform(18, 34), rnd.uniform(8, 14)
        col = (222, 232, 168, 90) if rnd.random() < 0.5 else (170, 190, 106, 95)
        gd.ellipse([*c.P(x - rx, y - ry), *c.P(x + rx, y + ry)], fill=col)
    glow = glow.filter(ImageFilter.GaussianBlur(5 * c.k))
    c.img.alpha_composite(glow)
    # 잔디 획(짧은 V자)
    for _ in range(900):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H)
        s = rnd.uniform(2.6, 4.6)
        col = BG_STROKE if rnd.random() < 0.75 else (150, 174, 96)
        c.line([(x - s * 0.55, y - s), (x, y)], col, 0.55)
        c.line([(x + s * 0.5, y - s * 1.1), (x, y)], col, 0.55)
        if rnd.random() < 0.3:
            c.line([(x + 0.4, y - s * 1.3), (x + 0.2, y)], col, 0.5)
    # 작은 클로버(외곽선 없는 옅은 잎)
    for _ in range(110):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H)
        r = rnd.uniform(2.4, 4.0)
        col = (150, 178, 98) if rnd.random() < 0.7 else (138, 168, 90)
        nl = 3 if rnd.random() < 0.5 else 4
        a0 = rnd.uniform(0, math.pi)
        for j in range(nl):
            a = a0 + j * 2 * math.pi / nl
            c.ellipse(x + r * 0.62 * math.cos(a), y + r * 0.62 * math.sin(a), r * 0.56, r * 0.56, col, None)
    return c.result()


# ---------------------------------------------------------------- 판 틀


def board_frame() -> Image.Image:
    """나무 쟁반 판 틀. 9-조각(centerSlice 30..170). 안쪽은 칸 사이 홈 색."""
    c = Canvas(200, 200, 4.0, 4)
    # 아래 두께(그림자 쪽)
    c.poly(rrect_pts(3, 6, 197, 197, 20), WOOD_D, OL, 2.6)
    # 윗면 나무
    c.poly(rrect_pts(3, 3, 197, 191, 20), WOOD, OL, 2.6)
    # 테두리 하이라이트
    c.line(catmull([(22, 7), (100, 6), (178, 7)], closed=False), WOOD_L, 2.2)
    # 나뭇결
    rnd = random.Random(5)
    for y in (12, 186):
        for _ in range(6):
            x0 = rnd.uniform(20, 160)
            c.line([(x0, y + rnd.uniform(-1, 1)), (x0 + rnd.uniform(12, 30), y + rnd.uniform(-1, 1))], WOOD_GRAIN, 0.9)
    for x in (9, 191):
        for _ in range(6):
            y0 = rnd.uniform(20, 160)
            c.line([(x + rnd.uniform(-1, 1), y0), (x + rnd.uniform(-1, 1), y0 + rnd.uniform(12, 30))], WOOD_GRAIN, 0.9)
    # 안쪽 홈(칸이 놓이는 자리)
    c.poly(rrect_pts(14, 14, 186, 182, 12), (196, 148, 98), (150, 106, 66), 1.6)
    c.poly(rrect_pts(15.5, 17, 184.5, 180.5, 11), (205, 159, 110), None)
    return c.result()


# ---------------------------------------------------------------- 칸


def _mask_layer(msk: np.ndarray, col, blur=0.8, alpha=1.0) -> Image.Image:
    h, w = msk.shape
    a = np.zeros((h, w, 4), np.uint8)
    a[..., 0], a[..., 1], a[..., 2] = col
    a[..., 3] = (np.clip(ndimage.gaussian_filter(msk.astype(float), blur), 0, 1) * 255 * alpha).astype(np.uint8)
    return Image.fromarray(a)


def _field_layer(field: np.ndarray, msk: np.ndarray, col, blur: float, alpha=1.0) -> Image.Image:
    """[field]를 흐린 뒤 [msk] 안쪽만 남긴 색 층(바깥으로 번지지 않음)."""
    f = np.clip(ndimage.gaussian_filter(field.astype(float), blur), 0, 1)
    soft = np.clip(ndimage.gaussian_filter(msk.astype(float), 0.8), 0, 1)
    h, w = msk.shape
    a = np.zeros((h, w, 4), np.uint8)
    a[..., 0], a[..., 1], a[..., 2] = col
    a[..., 3] = (f * soft * 255 * alpha).astype(np.uint8)
    return Image.fromarray(a)


def tile_sand(seed=3, alt=False) -> Image.Image:
    """열린 칸(칸 디자인 목표.png): 판에 살짝 파묻힌 모래 판.
    얇은 짙은 갈색 테, 위쪽 안에 진한 그늘 띠(옆은 옅게), 아래쪽은 살짝 밝게, 짧은 알갱이.
    칸 밖(홈)은 비워 두고 판 틀 안쪽 홈 색(205,159,110)이 보이게 한다."""
    rnd = random.Random(seed)
    c = Canvas(100, 100, 4.0, 4)
    k = c.k
    base = (235, 202, 154) if alt else (234, 200, 152)
    mask = Canvas(100, 100, 4.0, 4)
    mask.poly(rrect_pts(4.5, 4.5, 95.5, 95.5, 11), (0, 0, 0), None)
    m = np.array(mask.img.getchannel("A")) > 128
    outer = ndimage.binary_dilation(m, iterations=int(1.7 * k))
    c.img.alpha_composite(_mask_layer(outer, (160, 112, 72), 0.5))
    c.img.alpha_composite(_mask_layer(m, base, 0.5))
    hh, ww = m.shape
    yy = np.linspace(0, 1, hh)[:, None] * np.ones((1, ww))
    xx = np.ones((hh, 1)) * np.linspace(0, 1, ww)[None, :]
    # 위쪽 안 그늘 띠(파묻힌 느낌): 진한 띠가 잠깐 이어지다 빠르게 사라짐
    top = np.clip(1 - (yy - 0.10) / 0.04, 0, 1)
    c.img.alpha_composite(_field_layer(top, m, (214, 170, 122), 0.5 * k, 1.0))
    # 양옆 안쪽 옅은 그늘
    side = np.clip(1 - np.minimum(xx - 0.045, 0.955 - xx) / 0.045, 0, 1) * np.clip((yy - 0.08) / 0.1, 0, 1)
    c.img.alpha_composite(_field_layer(side, m, (222, 184, 136), 0.8 * k, 0.8))
    # 아래쪽 밝은 가장자리
    bot = np.clip((yy - 0.9) / 0.05, 0, 1)
    c.img.alpha_composite(_field_layer(bot, m, (240, 210, 162), 0.8 * k, 0.9))
    # 짧은 가로 알갱이
    for _ in range(7):
        x, y = rnd.uniform(16, 84), rnd.uniform(20, 84)
        c.ellipse(x, y, rnd.uniform(2.2, 3.2), rnd.uniform(1.0, 1.3), (212, 166, 118), None, angle=rnd.uniform(-6, 6))
    for _ in range(3):
        c.dot(rnd.uniform(16, 84), rnd.uniform(20, 84), rnd.uniform(0.6, 0.9), (220, 178, 130))
    return c.result()


def tile_bush(seed: int) -> Image.Image:
    """닫힌 칸(칸 디자인 목표.png): 윗면이 평평하고 가장자리가 보송한 잔디 덩어리가
    갈색 흙 받침 위에 얹혀 있다. 클로버·작은 흰 꽃."""
    rnd = random.Random(seed)
    c = Canvas(100, 100, 4.0, 4)
    k = c.k
    # 흙 받침
    soil = Canvas(100, 100, 4.0, 4)
    soil.poly(rrect_pts(4.5, 50, 95.5, 96.5, 11), (0, 0, 0), None)
    sm = np.array(soil.img.getchannel("A")) > 128
    hh, ww = sm.shape
    yy = np.linspace(0, 1, hh)[:, None] * np.ones((1, ww))
    xx = np.ones((hh, 1)) * np.linspace(0, 1, ww)[None, :]
    c.img.alpha_composite(_mask_layer(ndimage.binary_dilation(sm, iterations=int(1.8 * k)), (98, 64, 38)))
    c.img.alpha_composite(_mask_layer(sm, (164, 118, 78)))
    c.img.alpha_composite(_field_layer(np.clip((yy - 0.82) / 0.12, 0, 1), sm, (132, 90, 56), 1.2 * k, 0.9))
    for _ in range(6):
        c.ellipse(rnd.uniform(14, 86), rnd.uniform(84, 91), rnd.uniform(1.4, 2.4), rnd.uniform(0.7, 1.1), (138, 96, 60), None)
    # 잔디 덩어리: 둥근 사각형 + 가장자리 작은 혹들(보송한 윤곽)
    g = Canvas(100, 100, 4.0, 4)
    g.poly(rrect_pts(5, 5, 95, 78, 12), (0, 0, 0), None)
    for i in range(30):  # 윗변: 크기가 들쭉날쭉한 잔 혹
        x = 7 + i * 2.95 + rnd.uniform(-0.8, 0.8)
        r = rnd.uniform(1.4, 2.6)
        g.ellipse(x, 5.2 + rnd.uniform(-0.9, 0.5), r, r * 0.9, (0, 0, 0), None)
    for i in range(24):  # 옆변
        y = 9 + i * 2.8 + rnd.uniform(-0.6, 0.6)
        g.ellipse(4.8 + rnd.uniform(-0.6, 0.3), y, rnd.uniform(1.2, 2.2), rnd.uniform(1.4, 2.4), (0, 0, 0), None)
        g.ellipse(95.2 + rnd.uniform(-0.3, 0.6), y, rnd.uniform(1.2, 2.2), rnd.uniform(1.4, 2.4), (0, 0, 0), None)
    for i in range(26):  # 아랫변: 흙 위로 늘어진 풀 끝(길이 들쭉날쭉)
        x = 6.5 + i * 3.5 + rnd.uniform(-0.6, 0.6)
        g.poly([(x - 1.9, 76.5), (x + rnd.uniform(-0.9, 0.9), 79.5 + rnd.uniform(0, 3.2)), (x + 1.9, 76.5)], (0, 0, 0), None)
    gm = np.array(g.img.getchannel("A")) > 128
    c.img.alpha_composite(_mask_layer(ndimage.binary_dilation(gm, iterations=int(1.6 * k)), (104, 126, 58)))
    c.img.alpha_composite(_mask_layer(gm, (184, 206, 114)))
    # 아래쪽은 짙게, 왼쪽 위는 밝게
    c.img.alpha_composite(_field_layer(np.clip((yy - 0.52) / 0.26, 0, 1), gm, (138, 168, 80), 2.0 * k, 0.95))
    c.img.alpha_composite(_field_layer(np.clip(1 - (xx * 0.7 + yy * 1.1) / 0.85, 0, 1), gm, (212, 230, 146), 5 * k, 0.7))
    # 잔디 결: 짧은 획(밝은 것·짙은 것)
    for _ in range(26):
        x, y = rnd.uniform(12, 88), rnd.uniform(11, 66)
        s2 = rnd.uniform(2.2, 3.4)
        col = (204, 226, 140) if y < 38 else (150, 180, 92)
        c.line([(x - s2 * 0.45, y - s2), (x, y)], col, 0.7)
        c.line([(x + s2 * 0.45, y - s2 * 1.05), (x, y)], col, 0.7)
    for _ in range(10):
        c.dot(rnd.uniform(12, 88), rnd.uniform(10, 40), rnd.uniform(0.6, 1.0), (222, 238, 168))
    clover(c, rnd.uniform(64, 76), rnd.uniform(18, 26), 6.6, rnd.uniform(0, 90), False, 1.0)
    clover(c, rnd.uniform(18, 28), rnd.uniform(46, 56), 6.0, rnd.uniform(0, 90), False, 1.0)
    tiny_flower(c, rnd.uniform(66, 80), rnd.uniform(52, 62), 2.8)
    return c.result()


def bush_top_poly(rnd: random.Random, x0, y0, x1, y1, bumps=7, amp=3.2):
    """윗변·옆이 몽글몽글한 덤불 윤곽(시계 방향)."""
    pts = []
    # 윗변(왼→오)
    for i in range(bumps + 1):
        t = i / bumps
        x = x0 + 6 + (x1 - x0 - 12) * t
        y = y0 + (0 if i % 2 else amp) + rnd.uniform(-0.8, 0.8)
        pts.append((x, y))
    # 오른쪽 변(위→아래)
    for i in range(1, 4):
        t = i / 4
        pts.append((x1 - (0 if i % 2 else amp * 0.8) + rnd.uniform(-0.5, 0.5), y0 + 6 + (y1 - y0 - 6) * t))
    # 아래변(오→왼) 물결로 흙 위에 늘어짐
    for i in range(bumps + 1):
        t = i / bumps
        x = x1 - 4 - (x1 - x0 - 8) * t
        y = y1 + (amp * 0.9 if i % 2 else 0) + rnd.uniform(-0.6, 0.6)
        pts.append((x, y))
    for i in range(1, 4):
        t = i / 4
        pts.append((x0 + (0 if i % 2 else amp * 0.8) + rnd.uniform(-0.5, 0.5), y1 - (y1 - y0 - 6) * t))
    return pts


def leaf_clump(c: Canvas, x, y, r, col, rnd):
    """작은 잎 덩어리 획(덤불 결)."""
    for j in range(3):
        a = math.radians(-120 + j * 30 + rnd.uniform(-10, 10))
        c.line([(x, y), (x + r * math.cos(a), y + r * math.sin(a))], col, 1.1)


def tiny_flower(c: Canvas, x, y, r):
    for j in range(5):
        a = j * 2 * math.pi / 5
        c.ellipse(x + r * 0.7 * math.cos(a), y + r * 0.7 * math.sin(a), r * 0.55, r * 0.55, (255, 252, 240), None)
    c.dot(x, y, r * 0.38, (246, 206, 92))


def glow_ring() -> Image.Image:
    """튜토리얼·시작 칸 강조: 노란 부드러운 빛 테두리(칸 위에 얹는 투명 그림, 칸보다 조금 큼)."""
    c = Canvas(120, 120, 4.0, 4)
    g = Image.new("RGBA", c.img.size, (255, 232, 140, 0))
    d = ImageDraw.Draw(g)
    k = c.k
    d.rounded_rectangle([8 * k, 8 * k, 112 * k, 112 * k], radius=20 * k, outline=(255, 226, 120, 255), width=int(12 * k))
    g = g.filter(ImageFilter.GaussianBlur(4.5 * k))
    c.img.alpha_composite(g)
    c.img.alpha_composite(g)
    d2 = ImageDraw.Draw(c.img)
    d2.rounded_rectangle([10 * k, 10 * k, 110 * k, 110 * k], radius=18 * k, outline=(255, 244, 190, 230), width=int(2.4 * k))
    return c.result()


def tap_ripple() -> Image.Image:
    """손끝 동그라미 물결(두 겹)."""
    c = Canvas(60, 60, 4.0, 4)
    for r, a, w in ((26, 150, 2.2), (17, 210, 2.4)):
        c.ellipse(30, 30, r, r, (0, 0, 0, 0), (255, 248, 214, a), w)
    return c.result()


def paw_pointer() -> Image.Image:
    """마멋 팔과 통통한 발(분홍 발바닥). 손끝은 왼쪽 위(그림 너비 26%, 높이 14%)."""
    c = Canvas(70, 100, 4.0, 4)
    ang = math.radians(-30)
    ux, uy = math.sin(ang), -math.cos(ang)
    px, py = -uy, ux
    hx, hy = 28, 26
    L = 50
    w0, w1 = 10.5, 13.5
    bx, by = hx - ux * L, hy - uy * L
    arm = [(hx + px * w0, hy + py * w0), (bx + px * w1, by + py * w1), (bx - px * w1, by - py * w1), (hx - px * w0, hy - py * w0)]
    c.poly(arm, FUR, OUTLINE, 2.0)
    # 팔 끝은 둥글게(잘린 막대처럼 보이지 않게)
    c.ellipse(bx, by, w1, w1 * 0.8, FUR, OUTLINE, 2.0, angle=math.degrees(ang))
    c.poly([(bx + px * (w1 - 2) + ux * 2, by + py * (w1 - 2) + uy * 2), (bx - px * (w1 - 2) + ux * 2, by - py * (w1 - 2) + uy * 2), (bx - px * (w1 - 2) + ux * 14, by - py * (w1 - 2) + uy * 14), (bx + px * (w1 - 2) + ux * 14, by + py * (w1 - 2) + uy * 14)], FUR, None)
    c.line([(hx - px * 6 - ux * 16, hy - py * 6 - uy * 16), (bx - px * 8, by - py * 8)], FUR_SHADE, 4.0)
    c.line([(hx + px * 7 - ux * 20, hy + py * 7 - uy * 20), (bx + px * 9, by + py * 9)], (246, 206, 156), 2.0)
    # 발
    c.ellipse(hx, hy, 18.5, 17.0, (242, 200, 146), OUTLINE, 2.0, angle=math.degrees(ang))
    c.ellipse(hx - ux * 2.5, hy - uy * 2.5, 7.6, 6.2, (240, 152, 152), (178, 98, 88), 1.0, angle=math.degrees(ang))
    for i, off in enumerate((-9.0, -3.1, 3.1, 9.0)):
        d = 10.4 if i in (1, 2) else 8.2
        tx = hx + ux * d + px * off
        ty = hy + uy * d + py * off
        c.ellipse(tx, ty, 3.1, 2.8, (240, 152, 152), (178, 98, 88), 0.8)
    return c.result()

def ribbon() -> Image.Image:
    """나무 리본 띠. 9-조각(centerSlice 가로 70..230, 세로 14..40). 오른쪽 위 잎은 따로."""
    c = Canvas(300, 56, 4.0, 4)
    # 뒤로 접힌 꼬리
    for side in (0, 1):
        if side == 0:
            tail = [(2, 20), (44, 18), (44, 50), (2, 52), (14, 36)]
            fold = [(30, 40), (46, 44), (46, 52)]
        else:
            tail = [(298, 20), (256, 18), (256, 50), (298, 52), (286, 36)]
            fold = [(270, 40), (254, 44), (254, 52)]
        c.poly(tail, WOOD_D, OL_D, 2.0)
        c.poly(fold, (150, 104, 64), OL_D, 1.6)
    # 본 띠(살짝 아치)
    top = catmull([(26, 10), (150, 3), (274, 10)], closed=False, n=20)
    bot = catmull([(274, 44), (150, 37), (26, 44)], closed=False, n=20)
    c.poly(top + bot, WOOD, OL_D, 2.2)
    c.line(catmull([(34, 13), (150, 7), (266, 13)], closed=False, n=20), WOOD_L, 1.6)
    rnd = random.Random(2)
    for _ in range(10):
        x = rnd.uniform(40, 250)
        y = rnd.uniform(18, 34)
        c.line([(x, y), (x + rnd.uniform(14, 30), y + rnd.uniform(-0.6, 0.6))], WOOD_GRAIN, 0.8)
    return c.result()


def leaf_pair(flip=False) -> Image.Image:
    """잎 두 장(리본·말풍선 장식)."""
    c = Canvas(40, 30, 4.0, 4)

    def leaf(cx, cy, l, a, col):
        t = math.radians(a)
        ux, uy = math.cos(t), math.sin(t)
        px, py = -uy, ux
        pts = [(cx - ux * l / 2, cy - uy * l / 2), (cx + px * l * 0.28, cy + py * l * 0.28), (cx + ux * l / 2, cy + uy * l / 2), (cx - px * l * 0.28, cy - py * l * 0.28)]
        c.blob(pts, col, (78, 120, 52), 1.2, n=10)
        c.line([(cx - ux * l * 0.4, cy - uy * l * 0.4), (cx + ux * l * 0.38, cy + uy * l * 0.38)], (96, 146, 64), 0.8)

    leaf(14, 18, 20, -40, (150, 198, 104))
    leaf(26, 14, 18, -95, (130, 184, 92))
    im = c.result()
    return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im


# ---------------------------------------------------------------- HUD 알약·둥근 버튼


def hud_pill() -> Image.Image:
    """나무 테 크림 알약. 9-조각(centerSlice 가로 24..96, 세로 20..24)."""
    c = Canvas(120, 44, 4.0, 4)
    c.poly(rrect_pts(2, 4, 118, 43, 19), (150, 108, 70), OL_D, 1.8)  # 아래 두께
    c.poly(rrect_pts(2, 2, 118, 41, 19), TAN, OL_D, 1.8)
    c.poly(rrect_pts(6, 6, 114, 37, 15.5), CREAM, (176, 130, 86), 1.2)
    c.line(catmull([(22, 9), (60, 8.2), (98, 9)], closed=False), (255, 252, 244), 1.0)
    return c.result()


def round_button(inner=CREAM) -> Image.Image:
    """나무 테 둥근 버튼 바탕(아이콘은 위에 따로)."""
    c = Canvas(64, 66, 4.0, 4)
    c.ellipse(32, 35, 30, 30, (150, 108, 70), OL_D, 1.8)
    c.ellipse(32, 32, 30, 30, TAN, OL_D, 1.8)
    c.arc(32, 32, 26.5, 26.5, 200, 330, TAN_L, 1.6)
    c.ellipse(32, 32, 22.5, 22.5, inner, (176, 130, 86), 1.2)
    c.arc(32, 31, 18, 18, 210, 300, (255, 252, 244), 1.2)
    return c.result()


def icon_undo() -> Image.Image:
    c = Canvas(40, 40, 4.0, 4)
    pts = [(28, 30), (31, 24), (30, 17), (24, 13), (16, 13)]
    c.line(catmull(pts, closed=False, n=8), OL_D, 6.4)
    c.line(catmull(pts, closed=False, n=8), (150, 104, 64), 3.4)
    c.poly([(9, 13), (18, 5.5), (18, 20.5)], (150, 104, 64), OL_D, 1.6)
    return c.result()


def icon_bulb() -> Image.Image:
    c = Canvas(40, 40, 4.0, 4)
    glow = Canvas(40, 40, 4.0, 4)
    glow.img = Image.new("RGBA", glow.img.size, (255, 236, 150, 0)); glow.d = ImageDraw.Draw(glow.img)
    glow.ellipse(20, 16, 14, 14, (255, 236, 150, 140), None)
    glow.img = glow.img.filter(ImageFilter.GaussianBlur(3 * c.k))
    c.img.alpha_composite(glow.img)
    c.blob([(20, 4), (30, 11), (28, 22), (24, 26), (16, 26), (12, 22), (10, 11)], (255, 226, 120), (176, 120, 50), 1.6, n=10)
    c.ellipse(16, 12, 3.2, 4.4, (255, 248, 210), None, angle=-20)
    c.line([(17, 25), (18.5, 17), (21.5, 17), (23, 25)], (214, 160, 66), 1.0)
    for i, y in enumerate((27, 30, 33)):
        c.poly(rrect_pts(14 + i * 0.5, y, 26 - i * 0.5, y + 3, 1.4), (176, 170, 160), (110, 100, 90), 1.0)
    c.ellipse(20, 37, 2.6, 1.6, (110, 100, 90), None)
    return c.result()


def icon_rice_mode() -> Image.Image:
    c = Canvas(40, 40, 4.0, 4)
    rice_cracker(c, 21, 22, 13, False, 1.6)
    rice_cracker(c, 14, 15, 8, False, 1.4)
    return c.result()


def icon_pause() -> Image.Image:
    c = Canvas(40, 40, 4.0, 4)
    for x in (13, 23):
        c.poly(rrect_pts(x, 9, x + 6, 31, 3), (150, 104, 64), OL_D, 1.6)
    return c.result()


def icon_marmot_head() -> Image.Image:
    """쌀과자 주머니 옆 마멋 얼굴."""
    c = Canvas(44, 40, 4.0, 4)
    for ex in (9, 35):
        c.ellipse(ex, 10, 5.4, 5.0, FUR, OUTLINE, 1.6)
        c.ellipse(ex, 10.5, 2.6, 2.4, (200, 140, 96), None)
    c.blob([(22, 4), (36, 9), (40, 22), (34, 35), (22, 38), (10, 35), (4, 22), (8, 9)], FUR, OUTLINE, 1.8, n=10)
    c.ellipse(22, 27, 9.5, 7.6, BELLY, None)
    c.dot(14.5, 20, 1.9, (40, 26, 20))
    c.dot(29.5, 20, 1.9, (40, 26, 20))
    c.dot(15, 19.3, 0.6, (255, 255, 255))
    c.dot(30, 19.3, 0.6, (255, 255, 255))
    c.ellipse(22, 23.5, 2.6, 1.8, (92, 52, 34), None)
    c.line([(22, 25), (22, 27.5)], OUTLINE, 0.9)
    c.poly([(19.8, 27.4), (24.2, 27.4), (24, 31.5), (20, 31.5)], (255, 255, 250), OUTLINE, 0.9)
    c.line([(22, 27.6), (22, 31.3)], OUTLINE, 0.6)
    c.ellipse(10.5, 26, 2.6, 1.6, (242, 163, 160, 160), None)
    c.ellipse(33.5, 26, 2.6, 1.6, (242, 163, 160, 160), None)
    return c.result()


def icon_stopwatch() -> Image.Image:
    c = Canvas(40, 42, 4.0, 4)
    c.poly(rrect_pts(16.5, 1.5, 23.5, 7, 1.6), (186, 140, 92), OL_D, 1.3)
    c.poly([(29, 7), (33, 4), (35.5, 7.5), (32, 10.5)], (186, 140, 92), OL_D, 1.2)
    c.ellipse(20, 23, 16.5, 16.5, (186, 140, 92), OL_D, 1.8)
    c.ellipse(20, 23, 12.8, 12.8, (255, 251, 240), (150, 104, 64), 1.0)
    for i in range(12):
        a = math.radians(i * 30)
        r0 = 10.6 if i % 3 else 9.4
        c.line([(20 + r0 * math.cos(a), 23 + r0 * math.sin(a)), (20 + 11.6 * math.cos(a), 23 + 11.6 * math.sin(a))], (130, 96, 64), 0.8)
    c.line([(20, 23), (20, 15.5)], OL_D, 1.6)
    c.line([(20, 23), (25.5, 25.5)], OL_D, 1.6)
    c.dot(20, 23, 1.4, OL_D)
    return c.result()


# ---------------------------------------------------------------- 말풍선


def bubble() -> Image.Image:
    """바느질 선 크림 말풍선. 꼬리는 왼쪽 아래. 9-조각(centerSlice 가로 40..200, 세로 22..50)."""
    c = Canvas(240, 84, 4.0, 4)
    body = rrect_pts(4, 4, 236, 70, 16)
    c.poly(body, CREAM, (150, 112, 78), 2.2)
    # 꼬리(왼쪽 아래)
    c.poly([(22, 68), (40, 68), (14, 82)], CREAM, None)
    c.line([(22, 70.2), (14, 82), (40, 70.2)], (150, 112, 78), 2.2)
    # 바느질 선
    pts = rrect_pts(10, 10, 230, 64, 11, n=14)
    seg = []
    for i in range(len(pts)):
        seg.append(pts[i])
    total = []
    for i in range(len(seg)):
        a, b = seg[i], seg[(i + 1) % len(seg)]
        L = math.dist(a, b)
        n = max(1, int(L / 1.2))
        for j in range(n):
            t = j / n
            total.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    dash, gap = 4.6, 3.2
    acc, on, cur = 0.0, True, [total[0]]
    for i in range(1, len(total)):
        d = math.dist(total[i - 1], total[i])
        acc += d
        if on:
            cur.append(total[i])
        if acc >= (dash if on else gap):
            if on and len(cur) > 1:
                c.line(cur, (214, 190, 156), 0.9)
            on = not on
            acc = 0.0
            cur = [total[i]]
    return c.result()


# ---------------------------------------------------------------- 장식


def deco_sprout() -> Image.Image:
    c = Canvas(30, 34, 4.0, 4)
    c.line(catmull([(15, 33), (14.5, 24), (16, 15)], closed=False), (96, 146, 64), 1.6)
    c.blob([(16, 16), (6, 8), (2, 14), (8, 19)], (150, 198, 104), (78, 120, 52), 1.2, n=8)
    c.blob([(16, 15), (24, 4), (29, 10), (22, 17)], (130, 184, 92), (78, 120, 52), 1.2, n=8)
    return c.result()


def deco_mushrooms() -> Image.Image:
    c = Canvas(44, 40, 4.0, 4)
    for (x, s) in ((28, 1.0), (13, 0.68)):
        top = 39 - 34 * s
        c.poly(rrect_pts(x - 3.4 * s, 39 - 18 * s, x + 3.4 * s, 38.5, 2.4 * s), (250, 238, 214), OL, 1.2)
        cap = [(x - 12 * s, 39 - 16 * s), (x - 8 * s, top + 5 * s), (x, top), (x + 8 * s, top + 5 * s), (x + 12 * s, 39 - 16 * s), (x, 39 - 14 * s)]
        c.blob(cap, (222, 150, 92), OL, 1.4, n=8)
        c.dot(x - 4 * s, top + 7 * s, 1.8 * s, (246, 214, 172))
        c.dot(x + 4.5 * s, top + 10 * s, 1.3 * s, (246, 214, 172))
    grass_tuft(c, 21, 39.5, 6, 0, 0.8)
    return c.result()

def deco_clover_patch() -> Image.Image:
    c = Canvas(36, 30, 4.0, 4)
    grass_tuft(c, 10, 29, 9, -10, 0.8)
    grass_tuft(c, 28, 29, 8, 10, 0.8)
    clover(c, 20, 15, 7.5, 15, True, 1.0)
    return c.result()


def deco_dandelion() -> Image.Image:
    c = Canvas(26, 40, 4.0, 4)
    c.line(catmull([(13, 39), (12, 28), (13, 16)], closed=False), (110, 156, 72), 1.2)
    c.blob([(12, 36), (4, 28), (6, 26), (12, 32)], (130, 180, 88), (90, 132, 60), 0.8, n=6)
    for j in range(10):
        a = j * 2 * math.pi / 10
        c.ellipse(13 + 5 * math.cos(a), 12 + 5 * math.sin(a), 3.0, 3.0, (255, 250, 236), (214, 200, 170), 0.6)
    c.dot(13, 12, 2.6, (240, 210, 120))
    return c.result()


def deco_grass() -> Image.Image:
    c = Canvas(30, 18, 4.0, 4)
    grass_tuft(c, 10, 17, 10, -12, 0.8, n=5)
    grass_tuft(c, 21, 17, 8, 14, 0.8)
    return c.result()


def tile_awake_v2() -> Image.Image:
    """깨어난 칸: 모래 바닥 + 뒤로 젖혀 세운 덤불 뚜껑. 위에 peek 얼굴을 겹친다."""
    from tiles_ui import lid
    c = Canvas(100, 100, 4.0, 4)
    c.img.alpha_composite(tile_sand(5).resize(c.img.size, Image.LANCZOS))
    # 젖혀 세운 덤불 뚜껑: 흙 밑면 + 위 끝 몽글몽글한 덤불 띠
    c.poly([(16, 12), (84, 12), (90, 40), (10, 40)], SOIL, OL_D, 2.4)
    rnd = random.Random(4)
    for _ in range(7):
        c.ellipse(rnd.uniform(20, 80), rnd.uniform(20, 36), rnd.uniform(1.2, 2.0), rnd.uniform(0.8, 1.3), SOIL_D, None)
    for i in range(6):
        x = 18 + i * 12.8
        c.ellipse(x, 9 + (1.2 if i % 2 else 0), 8.2, 6.6, BUSH, OL_D, 1.8)
    c.poly([(14, 9), (86, 9), (86, 14), (14, 14)], BUSH, None)
    for i in range(6):
        c.ellipse(16 + i * 12.8, 7, 3.6, 2.4, BUSH_L, None)
    for x, y, r in ((12, 58, 2.2), (88, 62, 2.6), (84, 50, 1.6), (18, 46, 1.4)):
        c.ellipse(x, y, r, r * 0.8, SOIL, OL_D, 0.8)
    return c.result()


def tile_hole_v2() -> Image.Image:
    """마멋이 도망간 빈 구멍(모래 바닥)."""
    c = Canvas(100, 100, 4.0, 4)
    c.img.alpha_composite(tile_sand(5).resize(c.img.size, Image.LANCZOS))
    c.ellipse(50, 56, 32, 19, SOIL_D, OL_D, 2.2)
    c.ellipse(50, 59, 26, 13, (88, 58, 36), None)
    c.arc(50, 58, 31, 18, 20, 160, SOIL, 2.6)
    for x, y, r in ((18, 28, 2.2), (82, 26, 1.8), (86, 82, 2.4), (14, 84, 1.6)):
        c.ellipse(x, y, r, r * 0.8, SOIL, OL_D, 0.8)
    return c.result()


def rice_overlay(n: int) -> Image.Image:
    """닫힌 칸 위에 얹는 쌀과자 1·2·3개(바탕 투명, 아래 그림자)."""
    c = Canvas(100, 100, 4.0, 4)
    spots = {1: [(50, 44, 27)], 2: [(38, 36, 23), (62, 54, 23)], 3: [(32, 34, 19), (68, 34, 19), (50, 58, 20)]}[n]
    sh = Image.new("RGBA", c.img.size, (60, 40, 20, 0))
    sd = ImageDraw.Draw(sh)
    for x, y, r in spots:
        sd.ellipse([*c.P(x - r, y - r * 0.55 + r * 0.75), *c.P(x + r, y + r * 0.55 + r * 0.75)], fill=(60, 40, 20, 90))
    sh = sh.filter(ImageFilter.GaussianBlur(2.5 * c.k))
    c.img.alpha_composite(sh)
    for x, y, r in spots:
        rice_cracker(c, x, y, r, False, 2.2)
    return c.result()


def icon_gear() -> Image.Image:
    """설정 톱니(갈색)."""
    c = Canvas(40, 40, 4.0, 4)
    pts = []
    for i in range(16):
        a = math.radians(i * 22.5)
        r = 15.5 if i % 2 == 0 else 11.5
        pts.append((20 + r * math.cos(a), 20 + r * math.sin(a)))
    c.poly(catmull(pts, closed=True, n=3), (150, 104, 64), OL_D, 1.6)
    c.ellipse(20, 20, 5.2, 5.2, (252, 246, 230), OL_D, 1.4)
    return c.result()


def icon_back() -> Image.Image:
    """뒤로(왼쪽 화살표, 갈색)."""
    c = Canvas(40, 40, 4.0, 4)
    c.line([(31, 20), (13, 20)], OL_D, 7.0)
    c.line([(31, 20), (13, 20)], (150, 104, 64), 4.0)
    c.poly([(7, 20), (18, 10), (18, 30)], (150, 104, 64), OL_D, 1.6)
    return c.result()


def main() -> None:
    save_multi(meadow_bg(), "bg/game_meadow", 844)
    # 화면 가득한 배경은 png로 두면 600KB가 넘어 webp로 바꾼다(고해상도 원본은 png 그대로).
    for sub in ("", "2.0x/", "3.0x/"):
        png = IMG / f"bg/{sub}game_meadow.png"
        Image.open(png).convert("RGB").save(png.with_suffix(".webp"), "WEBP", quality=88, method=6)
        png.unlink()
    save_multi(board_frame(), "bg/board_frame", 150)
    for i in range(3):
        save_multi(tile_bush(300 + i * 7), f"tiles/bush_{i}", 64)
    save_multi(tile_sand(3, False), "tiles/sand", 64)
    save_multi(tile_sand(9, True), "tiles/sand_alt", 64)
    save_multi(glow_ring(), "tiles/glow_ring", 77)
    save_multi(tile_awake_v2(), "tiles/awake_v2", 64)
    save_multi(tile_hole_v2(), "tiles/hole_v2", 64)
    for n in (1, 2, 3):
        save_multi(rice_overlay(n), f"tiles/rice_v2_{n}", 64)
    save_multi(tap_ripple(), "ui/tap_ripple", 40)
    save_multi(paw_pointer(), "ui/paw_arm", 90)
    save_multi(ribbon(), "ui/ribbon", 44)
    save_multi(leaf_pair(False), "ui/leaf_pair", 24)
    save_multi(leaf_pair(True), "ui/leaf_pair_flip", 24)
    save_multi(hud_pill(), "ui/hud_pill", 44)
    save_multi(round_button(), "ui/round_btn", 64)
    save_multi(round_button((206, 232, 164)), "ui/round_btn_on", 64)
    for k, f in (("icon_undo", icon_undo), ("icon_bulb", icon_bulb), ("icon_rice_mode", icon_rice_mode), ("icon_pause", icon_pause)):
        save_multi(f(), f"ui/{k}", 40)
    save_multi(icon_marmot_head(), "ui/icon_marmot_head", 40)
    save_multi(icon_gear(), "ui/icon_gear", 40)
    save_multi(icon_back(), "ui/icon_back", 40)
    save_multi(icon_stopwatch(), "ui/icon_stopwatch", 40)
    save_multi(bubble(), "ui/bubble_v2", 84)
    save_multi(deco_sprout(), "ui/deco_sprout", 34)
    save_multi(deco_mushrooms(), "ui/deco_mushrooms", 40)
    save_multi(deco_clover_patch(), "ui/deco_clover", 30)
    save_multi(deco_dandelion(), "ui/deco_dandelion", 40)
    save_multi(deco_grass(), "ui/deco_grass", 18)
    print("게임 화면 2차 그림 완료")


if __name__ == "__main__":
    main()
