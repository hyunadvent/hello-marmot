"""칸 타일·쌀과자·UI 아이콘·버튼·지도 돌·배경 무늬 — 시트 화풍 벡터.

실행: python tools/art/tiles_ui.py
"""
from __future__ import annotations

import math
import random

from PIL import Image, ImageDraw, ImageFilter

from common import save_multi
from vec import (
    BELLY, CREAM, DIRT, DIRT_D, DIRT_L, EAR_IN, FUR, FUR_SHADE, GRASS, GRASS_D, GRASS_L, OUTLINE, PAW, RICE,
    Canvas, catmull, clover, ellipse_pts, grass_tuft, rice_cracker,
)

TILE_H = 64  # 칸 1x 크기(2.0x·3.0x 에 128·192)
ICON_H = 48
YELLOW = (240, 196, 98)
YELLOW_D = (214, 160, 66)
YELLOW_L = (252, 226, 150)
HEART = (224, 96, 79)
HEART_D = (186, 66, 56)
STONE = (222, 214, 196)
STONE_SIDE = (176, 164, 144)
STONE_D = (128, 116, 100)
CREAM_DEEP = (243, 234, 214)
FLOOR = (222, 186, 140)
FLOOR_D = (196, 154, 108)


def rrect_pts(x0, y0, x1, y1, r, n=10):
    pts = []
    for cx, cy, a0 in ((x1 - r, y0 + r, -90), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


# ---------------------------------------------------------------- 칸


def tile_closed(seed: int) -> Image.Image:
    """닫힌 칸: 위는 잔디, 앞면은 흙(시트의 잔디 덩어리)."""
    rnd = random.Random(seed)
    c = Canvas(100, 100, 4.0, 4)
    # 흙 앞면(아래 띠)
    c.poly(rrect_pts(3, 10, 97, 97, 16), DIRT, OUTLINE, 3.0)
    for _ in range(7):
        x, y = rnd.uniform(14, 86), rnd.uniform(80, 91)
        c.ellipse(x, y, rnd.uniform(1.6, 2.6), rnd.uniform(1.1, 1.8), DIRT_D, None)
    # 잔디 윗면: 아래 테두리가 물결(잔디가 흙 위로 늘어진 모양)
    wave = []
    for i in range(13):
        x = 97 - i * (94 / 12)
        y = 72 + (3.5 if i % 2 else -1.0) + rnd.uniform(-0.8, 0.8)
        wave.append((x, y))
    a = rrect_pts(3, 3, 97, 73, 16)  # 오른쪽 위 → 오른쪽 아래 → 왼쪽 아래 → 왼쪽 위
    low = [k for k, p in enumerate(a) if p[1] > 63]
    poly = a[: low[0]] + catmull(wave, closed=False, n=5) + a[low[-1] + 1 :]
    c.poly(poly, GRASS, OUTLINE, 3.0)
    # 윗면 하이라이트·결
    c.blob([(14, 12), (50, 9), (86, 12), (88, 22), (50, 20), (12, 22)], GRASS_L, None)
    for _ in range(9):
        x, y = rnd.uniform(16, 84), rnd.uniform(28, 62)
        s = rnd.uniform(3.2, 4.6)
        c.line([(x - s * 0.6, y - s), (x, y), (x + s * 0.5, y - s * 1.1)], GRASS_D, 1.5)
    # 가장자리 잔디 잎
    for x in (rnd.uniform(10, 22), rnd.uniform(70, 88)):
        grass_tuft(c, x, 10, 7, rnd.uniform(-15, 15), 1.2)
    return c.result()


def tile_open(alt: bool = False) -> Image.Image:
    """열린 칸: 움푹한 흙바닥(숫자가 잘 보이도록 밝은 흙)."""
    rnd = random.Random(7 if alt else 3)
    c = Canvas(100, 100, 4.0, 4)
    base = (226, 192, 148) if alt else FLOOR
    c.poly(rrect_pts(3, 3, 97, 97, 14), base, (150, 104, 66), 2.4)
    # 위쪽 안쪽 그림자(이웃 칸 벽)
    c.blob([(10, 8), (50, 6), (90, 8), (92, 15), (50, 13), (8, 15)], FLOOR_D, None)
    for _ in range(6):
        x, y = rnd.uniform(14, 86), rnd.uniform(22, 88)
        c.ellipse(x, y, rnd.uniform(1.4, 2.4), rnd.uniform(1.0, 1.6), (204, 166, 120), None)
    return c.result()


def tile_start_sparkle() -> Image.Image:
    """시작 칸 반짝이(닫힌 칸 위에 얹는 투명 그림)."""
    c = Canvas(100, 100, 4.0, 4)
    # 은은한 빛 테두리
    glow = Image.new("RGBA", c.img.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    k = c.k
    gd.rounded_rectangle([6 * k, 6 * k, 94 * k, 94 * k], radius=16 * k, outline=(255, 236, 150, 220), width=int(6 * k))
    glow = glow.filter(ImageFilter.GaussianBlur(3 * k))
    c.img.alpha_composite(glow)
    for x, y, s in ((30, 34, 13), (70, 56, 9), (62, 24, 6), (34, 70, 6)):
        star4(c, x, y, s)
    return c.result()


def star4(c: Canvas, x, y, s, fill=(255, 232, 120), outline=(214, 160, 66), width=1.4):
    pts = []
    for i in range(8):
        a = math.radians(-90 + 45 * i)
        r = s if i % 2 == 0 else s * 0.32
        pts.append((x + r * math.cos(a), y + r * math.sin(a)))
    c.blob(pts, fill, outline, width, n=4)


def lid(c: Canvas, x0, x1, y_top, y_bot, slant=6.0):
    """젖혀 세운 잔디 뚜껑: 흙 밑면이 보이고 위 끝에 잔디."""
    pts = [(x0 + slant, y_top), (x1 - slant, y_top), (x1, y_bot), (x0, y_bot)]
    c.poly(pts, (150, 104, 64), OUTLINE, 2.6)
    rnd = random.Random(int(x0 * 3 + y_top))
    for _ in range(8):
        c.ellipse(rnd.uniform(x0 + 10, x1 - 10), rnd.uniform(y_top + 6, y_bot - 4), rnd.uniform(1.2, 2.2), rnd.uniform(1.0, 1.6), (118, 80, 48), None)
    # 위 끝 잔디 띠
    c.poly([(x0 + slant - 1, y_top - 1), (x1 - slant + 1, y_top - 1), (x1 - slant + 2, y_top + 5), (x0 + slant - 2, y_top + 5)], GRASS, OUTLINE, 2.0)
    for gx in (x0 + 18, (x0 + x1) / 2, x1 - 18):
        grass_tuft(c, gx, y_top, 5.5, 0, 1.0)


def tile_awake() -> Image.Image:
    """깨어난 칸: 흙바닥 + 뒤로 젖혀 세운 잔디 뚜껑. 위에 peek_<덩치>_alarmed 를 겹친다."""
    c = Canvas(100, 100, 4.0, 4)
    c.img.alpha_composite(tile_open().resize(c.img.size, Image.LANCZOS))
    lid(c, 10, 90, 4, 40)
    # 흙 부스러기
    for x, y, r in ((12, 58, 2.2), (88, 62, 2.6), (84, 50, 1.6), (18, 46, 1.4)):
        c.ellipse(x, y, r, r * 0.8, DIRT, OUTLINE, 0.8)
    return c.result()


def tile_hole() -> Image.Image:
    """마멋이 도망간 빈 구멍."""
    c = Canvas(100, 100, 4.0, 4)
    c.img.alpha_composite(tile_open().resize(c.img.size, Image.LANCZOS))
    c.ellipse(50, 58, 34, 20, DIRT_D, OUTLINE, 2.4)
    c.ellipse(50, 61, 28, 14, (74, 48, 30), None)
    c.arc(50, 60, 33, 19, 20, 160, DIRT, 3.0)
    for x, y, r in ((16, 30, 2.4), (82, 28, 2.0), (86, 82, 2.6), (14, 84, 1.8)):
        c.ellipse(x, y, r, r * 0.8, DIRT, OUTLINE, 0.8)
    return c.result()


def rice_pile(n: int) -> Image.Image:
    """칸 위 쌀과자 1·2·3개."""
    c = Canvas(100, 100, 4.0, 4)
    if n == 1:
        rice_cracker(c, 50, 52, 30, width=2.6)
    elif n == 2:
        rice_cracker(c, 40, 42, 25, width=2.4)
        rice_cracker(c, 60, 62, 25, width=2.4)
    else:
        rice_cracker(c, 32, 40, 21, width=2.2)
        rice_cracker(c, 68, 40, 21, width=2.2)
        rice_cracker(c, 50, 66, 22, width=2.2)
    return c.result()


# ---------------------------------------------------------------- 아이콘


def heart_pts(cx, cy, s):
    pts = []
    for i in range(64):
        u = 2 * math.pi * i / 64
        x = 16 * math.sin(u) ** 3
        y = -(13 * math.cos(u) - 5 * math.cos(2 * u) - 2 * math.cos(3 * u) - math.cos(4 * u))
        pts.append((cx + x * s / 17, cy + y * s / 17))
    return pts


def icon_heart(full: bool) -> Image.Image:
    c = Canvas(100, 100, 4.0, 4)
    if full:
        c.poly(heart_pts(50, 52, 44), HEART, OUTLINE, 4.5)
        c.ellipse(32, 36, 8, 5.5, (246, 160, 150), None, angle=-35)
    else:
        c.poly(heart_pts(50, 52, 44), (232, 220, 200), OUTLINE, 4.5)
        c.poly(heart_pts(50, 54, 30), (222, 206, 182), None)
    return c.result()


def icon_rice_bag() -> Image.Image:
    """쌀과자 주머니: 천 주머니 + 묶은 끈 + 쌀과자 무늬."""
    c = Canvas(100, 100, 4.0, 4)
    body = [(30, 34), (16, 60), (20, 86), (50, 94), (80, 86), (84, 60), (70, 34)]
    c.blob(body, (236, 214, 176), OUTLINE, 4.0)
    c.blob([(30, 34), (38, 18), (50, 26), (62, 18), (70, 34), (50, 38)], (236, 214, 176), OUTLINE, 3.6)
    c.blob([(28, 33), (50, 30), (72, 33), (70, 40), (50, 38), (30, 40)], (204, 120, 96), OUTLINE, 3.0)
    rice_cracker(c, 50, 66, 17, width=3.0)
    return c.result()


def icon_clock() -> Image.Image:
    c = Canvas(100, 100, 4.0, 4)
    for sx in (-1, 1):
        c.ellipse(50 + sx * 26, 20, 11, 9, (232, 131, 58), OUTLINE, 3.6, angle=sx * 30)
        c.line([(50 + sx * 26, 84), (50 + sx * 34, 94)], OUTLINE, 5.0)
    c.ellipse(50, 56, 36, 36, CREAM, OUTLINE, 5.0)
    c.ellipse(50, 56, 28, 28, (255, 252, 242), None)
    c.line([(50, 56), (50, 36)], OUTLINE, 5.0)
    c.line([(50, 56), (64, 64)], OUTLINE, 5.0)
    c.dot(50, 56, 4, OUTLINE)
    return c.result()


def badge_timer() -> Image.Image:
    """타이머 배지(알약 모양, 시계는 왼쪽). 글자는 화면에서 오른쪽 빈자리에 쓴다."""
    c = Canvas(200, 80, 4.0, 4)
    c.poly(rrect_pts(4, 8, 196, 76, 34), (214, 196, 166), None)
    c.poly(rrect_pts(4, 4, 196, 70, 33), CREAM, OUTLINE, 4.0)
    clk = icon_clock()
    c.paste(clk, 2, -4, 74)
    return c.result()


def round_icon(draw_fn, base=CREAM) -> Image.Image:
    """둥근 버튼 바탕 + 아이콘(일시정지 등)."""
    c = Canvas(100, 100, 4.0, 4)
    c.ellipse(50, 54, 44, 44, (210, 190, 156), None)
    c.ellipse(50, 50, 44, 44, base, OUTLINE, 4.5)
    draw_fn(c)
    return c.result()


def _pause(c):
    for x in (39, 61):
        c.poly(rrect_pts(x - 7, 30, x + 7, 70, 6), FUR, OUTLINE, 4.0)


def _undo(c):
    path = catmull([(64, 72), (68, 52), (58, 38), (42, 37)], closed=False, n=8)
    c.line(path, OUTLINE, 13)
    c.line(path, FUR, 6)
    c.poly([(24, 37), (44, 23), (44, 51)], FUR, OUTLINE, 4.0)


def _hint(c):
    # 전구
    c.ellipse(50, 42, 20, 20, YELLOW_L, OUTLINE, 4.0)
    c.poly(rrect_pts(40, 58, 60, 76, 4), (200, 190, 176), OUTLINE, 3.6)
    c.line([(42, 66), (58, 66)], OUTLINE, 2.6)
    c.arc(50, 42, 12, 12, 200, 260, (255, 255, 240), 3.4)
    for a in (-150, -90, -30):
        r0, r1 = 26, 33
        t = math.radians(a)
        c.line([(50 + r0 * math.cos(t), 42 + r0 * math.sin(t)), (50 + r1 * math.cos(t), 42 + r1 * math.sin(t))], YELLOW_D, 3.4)


def _cracker_mode(c):
    rice_cracker(c, 50, 52, 24, width=3.6)


def _settings(c):
    pts = []
    for i in range(48):
        a = 2 * math.pi * i / 48
        r = 30 if (i // 3) % 2 == 0 else 23
        pts.append((50 + r * math.cos(a), 50 + r * math.sin(a)))
    c.poly(pts, FUR, OUTLINE, 4.0)
    c.ellipse(50, 50, 10, 10, CREAM, OUTLINE, 4.0)


def icon_lock() -> Image.Image:
    c = Canvas(100, 100, 4.0, 4)
    c.arc(50, 44, 18, 20, 180, 360, OUTLINE, 13)
    c.arc(50, 44, 18, 20, 180, 360, (200, 190, 176), 6)
    c.poly(rrect_pts(22, 42, 78, 90, 10), YELLOW, OUTLINE, 4.5)
    c.ellipse(50, 61, 6, 6, OUTLINE, None)
    c.poly([(47, 62), (53, 62), (55, 76), (45, 76)], OUTLINE, None)
    return c.result()


def icon_star(full: bool) -> Image.Image:
    c = Canvas(100, 100, 4.0, 4)
    pts = []
    for i in range(10):
        a = math.radians(-90 + 36 * i)
        r = 44 if i % 2 == 0 else 21
        pts.append((50 + r * math.cos(a), 54 + r * math.sin(a)))
    if full:
        c.blob(pts, YELLOW, OUTLINE, 4.5, n=5)
        c.ellipse(40, 40, 6, 4, YELLOW_L, None, angle=-30)
    else:
        c.blob(pts, (232, 220, 200), OUTLINE, 4.5, n=5)
    return c.result()


def icon_clover() -> Image.Image:
    c = Canvas(100, 100, 4.0, 4)
    clover(c, 46, 42, 30, 15, True, 3.0)
    return c.result()


def icon_sparkle() -> Image.Image:
    c = Canvas(100, 100, 4.0, 4)
    star4(c, 50, 50, 42, width=3.4)
    return c.result()


def paw_pointer() -> Image.Image:
    """튜토리얼 손가락 안내: 마멋 앞발(아래 왼쪽 끝이 가리키는 곳)."""
    c = Canvas(100, 100, 4.0, 4)
    c.ellipse(60, 64, 26, 30, FUR, OUTLINE, 4.0, angle=-30)
    c.ellipse(28, 30, 9, 15, FUR, OUTLINE, 4.0, angle=-40)  # 뻗은 손가락
    for (x, y, a) in ((56, 40, -20), (74, 46, 10), (82, 62, 40)):
        c.ellipse(x, y, 7, 10, FUR, OUTLINE, 3.6, angle=a)
    c.ellipse(62, 70, 13, 11, PAW, None)
    c.ellipse(22, 22, 4, 3, (150, 100, 62), None, angle=-40)
    return c.result()


# ---------------------------------------------------------------- 카드·버튼·말풍선


def card_ears() -> Image.Image:
    """카드 머리 장식: 둥근 마멋 귀 두 개가 달린 혹(참고 UI 고양이 귀 자리).

    카드 위쪽 왼편에 바닥선을 맞춰 얹는다. 아래 12% 는 카드 테두리와 겹치는 크림색.
    """
    c = Canvas(240, 100, 4.0, 4)
    for x in (52, 188):
        c.ellipse(x, 30, 26, 24, FUR, OUTLINE, 5.0)
        c.ellipse(x, 33, 14, 13, EAR_IN, None)
    body = [(4, 100), (8, 60), (40, 34), (120, 26), (200, 34), (232, 60), (236, 100)]
    c.blob(body, (251, 247, 238), OUTLINE, 5.0)
    c.poly([(0, 88), (240, 88), (240, 100), (0, 100)], (251, 247, 238), None)
    return c.result()


def button(fill, light, dark, w=240, h=100) -> Image.Image:
    """굵은 버튼 9-조각 바탕(가운데 늘림). centerSlice 는 상수 파일 참고."""
    c = Canvas(w, h, 4.0, 4)
    r = (h - 12) / 2
    c.poly(rrect_pts(4, 12, w - 4, h - 3, r), dark, OUTLINE, 4.5)
    c.poly(rrect_pts(4, 4, w - 4, h - 13, r), fill, OUTLINE, 4.5)
    c.poly(rrect_pts(22, 12, w - 22, 26, 7), light, None)
    return c.result()


def bubble() -> Image.Image:
    """말풍선 9-조각(꼬리는 아래 왼쪽)."""
    c = Canvas(200, 120, 4.0, 4)
    c.poly(rrect_pts(4, 4, 196, 96, 26), (255, 252, 244), OUTLINE, 4.0)
    c.poly([(36, 92), (58, 92), (30, 116)], (255, 252, 244), None)
    c.line([(36, 95), (30, 116), (60, 95)], OUTLINE, 4.0)
    return c.result()


def panel() -> Image.Image:
    """크림 카드 9-조각(굵은 갈색 테두리)."""
    c = Canvas(160, 160, 4.0, 4)
    c.poly(rrect_pts(4, 10, 156, 156, 30), (214, 196, 166), None)
    c.poly(rrect_pts(4, 4, 156, 150, 30), (251, 247, 238), OUTLINE, 5.0)
    return c.result()


# ---------------------------------------------------------------- 지도


def stone(kind: str) -> Image.Image:
    """징검다리 돌(3/4 시점 납작 돌). kind: open | locked | cleared. 숫자는 화면에서 윗면에 쓴다."""
    c = Canvas(140, 100, 4.0, 4)
    top_c = {"open": STONE, "locked": (184, 178, 168), "cleared": (232, 224, 204)}[kind]
    side_c = {"open": STONE_SIDE, "locked": (140, 134, 124), "cleared": STONE_SIDE}[kind]
    side = ellipse_pts(70, 58, 64, 34)
    c.poly(side, side_c, OUTLINE, 4.5)
    top = [(70 + 62 * math.cos(a) * (1 + 0.04 * math.sin(3 * a)), 46 + 32 * math.sin(a) * (1 + 0.05 * math.cos(2 * a))) for a in [2 * math.pi * i / 72 for i in range(72)]]
    c.poly(top, top_c, OUTLINE, 4.5)
    c.blob([(30, 32), (70, 22), (110, 32), (100, 38), (70, 30), (40, 38)], (240, 236, 224) if kind != "locked" else (200, 194, 184), None)
    if kind == "cleared":
        for x, y, a in ((14, 62, -30), (126, 60, 30)):
            grass_tuft(c, x, y + 8, 12, a, 2.2)
        clover(c, 118, 26, 10, 20, False, 1.8)
    if kind == "locked":
        # 이끼
        c.blob([(20, 50), (34, 44), (44, 52), (30, 58)], (126, 168, 92), None)
        c.blob([(100, 64), (116, 58), (124, 66), (108, 70)], (126, 168, 92), None)
    return c.result()


# ---------------------------------------------------------------- 무늬(이어 붙이는 바탕)


def wrap_draw(c: Canvas, fn, x, y, W, H, margin):
    for dx in (-W, 0, W):
        for dy in (-H, 0, H):
            X, Y = x + dx, y + dy
            if -margin < X < W + margin and -margin < Y < H + margin:
                fn(c, X, Y)


def meadow_tile(seed: int, flowers: bool, W=130, H=130) -> Image.Image:
    """이어 붙여도 이음매 없는 잔디밭(판 둘레·지도 바탕)."""
    rnd = random.Random(seed)
    c = Canvas(W, H, 4.0, 4)
    c.d.rectangle([0, 0, c.img.width, c.img.height], fill=(150, 200, 92))
    # 큰 얼룩(밝고 어두운 잔디)
    for _ in range(10):
        x, y, r = rnd.uniform(0, W), rnd.uniform(0, H), rnd.uniform(12, 26)
        col = rnd.choice([(160, 208, 100), (140, 192, 84)])
        wrap_draw(c, lambda cc, X, Y, r=r, col=col: cc.ellipse(X, Y, r, r * 0.7, col, None), x, y, W, H, 30)
    soft = c.img.filter(ImageFilter.GaussianBlur(10 * c.k / 4))
    # 가장자리 흐림 때문에 이음매가 생기지 않도록 3×3 로 붙여 흐린 뒤 가운데를 잘라낸다
    big = Image.new("RGBA", (c.img.width * 3, c.img.height * 3))
    for i in range(3):
        for j in range(3):
            big.paste(c.img, (i * c.img.width, j * c.img.height))
    big = big.filter(ImageFilter.GaussianBlur(10 * c.k / 4))
    soft = big.crop((c.img.width, c.img.height, c.img.width * 2, c.img.height * 2))
    c.img = soft
    c.d = ImageDraw.Draw(c.img)
    # 잔디 결
    for _ in range(46):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H)
        s = rnd.uniform(2.6, 4.0)

        def g(cc, X, Y, s=s):
            cc.line([(X - s * 0.6, Y - s), (X, Y), (X + s * 0.5, Y - s * 1.1)], (104, 164, 62), 1.1)

        wrap_draw(c, g, x, y, W, H, 8)
    if flowers:
        for _ in range(5):
            x, y = rnd.uniform(0, W), rnd.uniform(0, H)
            col = rnd.choice([(255, 255, 250), (255, 230, 120), (250, 190, 200)])

            def f(cc, X, Y, col=col):
                for i in range(5):
                    a = 2 * math.pi * i / 5
                    cc.ellipse(X + 2.2 * math.cos(a), Y + 2.2 * math.sin(a), 1.8, 1.8, col, (120, 110, 90), 0.5)
                cc.dot(X, Y, 1.2, (240, 180, 60))

            wrap_draw(c, f, x, y, W, H, 8)
        for _ in range(2):
            x, y = rnd.uniform(0, W), rnd.uniform(0, H)
            a = rnd.uniform(0, 90)
            wrap_draw(c, lambda cc, X, Y, a=a: clover(cc, X, Y, 4.5, a, False, 0.8), x, y, W, H, 10)
    for _ in range(6):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H)
        wrap_draw(c, lambda cc, X, Y: grass_tuft(cc, X, Y, 5, 0, 0.8), x, y, W, H, 8)
    return c.result()


def cream_grid_tile() -> Image.Image:
    """시트 바탕: 크림색 + 옅은 격자(한 칸)."""
    c = Canvas(48, 48, 4.0, 4)
    c.d.rectangle([0, 0, c.img.width, c.img.height], fill=(251, 245, 232))
    k = c.k
    w = max(1, int(0.6 * k))
    c.d.rectangle([0, 0, c.img.width, w], fill=(237, 227, 204))
    c.d.rectangle([0, 0, w, c.img.height], fill=(237, 227, 204))
    return c.result()


def board_slab() -> Image.Image:
    """판 아래 받침(잔디 윗면 + 흙 옆면 덩어리). 9-조각으로 늘려 판 크기에 맞춘다."""
    c = Canvas(200, 200, 4.0, 4)
    c.poly(rrect_pts(4, 16, 196, 196, 30), DIRT, OUTLINE, 5.0)
    rnd = random.Random(11)
    for _ in range(10):
        c.ellipse(rnd.uniform(20, 180), rnd.uniform(178, 188), rnd.uniform(2, 3.2), rnd.uniform(1.4, 2.2), DIRT_D, None)
    c.poly(rrect_pts(4, 4, 196, 172, 30), GRASS, OUTLINE, 5.0)
    c.poly(rrect_pts(16, 14, 184, 160, 20), (150, 200, 92), None)
    return c.result()


def loading_track() -> Image.Image:
    """로딩 막대 길(잔디 띠 + 흙 옆면). 가로로 9-조각 늘림."""
    c = Canvas(200, 40, 4.0, 4)
    c.poly(rrect_pts(3, 10, 197, 37, 13), DIRT, OUTLINE, 3.0)
    c.poly(rrect_pts(3, 3, 197, 28, 12), GRASS, OUTLINE, 3.0)
    c.poly(rrect_pts(12, 7, 188, 12, 2.5), GRASS_L, None)
    return c.result()


def main() -> None:
    for i in range(3):
        save_multi(tile_closed(100 + i), f"tiles/closed_{i}", TILE_H)
    save_multi(tile_open(False), "tiles/open", TILE_H)
    save_multi(tile_open(True), "tiles/open_alt", TILE_H)
    save_multi(tile_start_sparkle(), "tiles/start_sparkle", TILE_H)
    save_multi(tile_awake(), "tiles/awake", TILE_H)
    save_multi(tile_hole(), "tiles/hole", TILE_H)
    for n in (1, 2, 3):
        save_multi(rice_pile(n), f"tiles/rice_{n}", TILE_H)
    icons = {
        "heart_full": icon_heart(True),
        "heart_empty": icon_heart(False),
        "rice_bag": icon_rice_bag(),
        "clock": icon_clock(),
        "pause": round_icon(_pause),
        "undo": round_icon(_undo),
        "hint": round_icon(_hint),
        "cracker_mode": round_icon(_cracker_mode),
        "cracker_mode_on": round_icon(_cracker_mode, base=(190, 226, 140)),
        "settings": round_icon(_settings),
        "lock": icon_lock(),
        "star_full": icon_star(True),
        "star_empty": icon_star(False),
        "clover": icon_clover(),
        "sparkle": icon_sparkle(),
        "paw_pointer": paw_pointer(),
    }
    for k, im in icons.items():
        save_multi(im, f"ui/{k}", ICON_H)
    save_multi(badge_timer(), "ui/badge_timer", 40)
    save_multi(card_ears(), "ui/card_ears", 50)
    save_multi(button(YELLOW, YELLOW_L, YELLOW_D), "ui/btn_yellow", 50)
    save_multi(button((139, 195, 74), (176, 220, 120), (94, 154, 53)), "ui/btn_green", 50)
    save_multi(button((251, 247, 238), (255, 255, 252), (214, 196, 166)), "ui/btn_cream", 50)
    save_multi(bubble(), "ui/bubble", 60)
    save_multi(panel(), "ui/panel", 80)
    for k in ("open", "locked", "cleared"):
        save_multi(stone(k), f"ui/stone_{k}", 50)
    save_multi(meadow_tile(5, False), "bg/meadow_tile", 130)
    save_multi(meadow_tile(9, True), "bg/map_tile", 130)
    save_multi(cream_grid_tile(), "bg/cream_grid_tile", 48)
    save_multi(board_slab(), "bg/board_slab", 100)
    save_multi(loading_track(), "ui/loading_track", 20)
    print("타일·UI 완료")


if __name__ == "__main__":
    main()
