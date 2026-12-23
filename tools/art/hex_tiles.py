"""육각형 판(스테이지 21부터) 그림: 덤불 닫힌 칸, 모래 열린 칸, 구멍, 깨어난 칸, 빛 테, 큰 육각형 나무 틀.

네모 칸(game_v2.py)과 같은 색·같은 화풍이다. 칸은 꼭짓점이 위로 선 육각형(너비 100, 높이 115.47).

실행: python tools/art/hex_tiles.py
"""
from __future__ import annotations

import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

from common import save_multi
from game_v2 import BUSH, BUSH_L, OL, OL_D, SOIL, SOIL_D, WOOD, WOOD_D, WOOD_GRAIN, WOOD_L, _field_layer, _mask_layer, tiny_flower
from vec import Canvas, clover

R3 = math.sqrt(3)
W, H = 100.0, 200 / R3  # 칸 하나
CX, CY = W / 2, H / 2
TILE_H = 74  # 1배 그림 높이(너비 64)

# 판 크기(가장 긴 줄의 칸 수). 틀 크기 식은 lib/game/ui/game_art.dart의 hexBoardSize와 같아야 한다.
BOARD_SIZES = (5, 6, 7, 8)


def round_poly(pts, r: float, n=8):
    """모서리를 [r]만큼 둥글린 다각형."""
    out = []
    m = len(pts)
    for i, (x, y) in enumerate(pts):
        (ax, ay), (bx, by) = pts[i - 1], pts[(i + 1) % m]
        la, lb = math.hypot(ax - x, ay - y), math.hypot(bx - x, by - y)
        p = (x + (ax - x) / la * r, y + (ay - y) / la * r)
        q = (x + (bx - x) / lb * r, y + (by - y) / lb * r)
        for j in range(n + 1):
            t = j / n
            out.append(tuple((1 - t) ** 2 * p[k] + 2 * t * (1 - t) * (x, y)[k] + t * t * q[k] for k in (0, 1)))
    return out


def cell_pts(inset: float, r: float = 9.0):
    """칸 육각형을 [inset]만큼 줄인 윤곽."""
    rad = H / 2 - inset * 2 / R3
    pts = []
    for i in range(6):
        a = math.radians(-90 + 60 * i)
        pts.append((CX + rad * math.cos(a), CY + rad * math.sin(a)))
    return round_poly(pts, r)


def grid(shape):
    hh, ww = shape
    return np.ones((hh, 1)) * np.linspace(0, W, ww)[None, :], np.linspace(0, H, hh)[:, None] * np.ones((1, ww))


def mask_of(pts) -> np.ndarray:
    m = Canvas(W, H, 4.0, 4)
    m.poly(pts, (0, 0, 0), None)
    return np.array(m.img.getchannel("A")) > 128


def shifted(m: np.ndarray, dx: int, dy: int) -> np.ndarray:
    """마스크를 옮긴 것(빈 자리는 거짓)."""
    return ndimage.shift(m, (dy, dx), order=0, cval=False)


def sand(seed=3, alt=False) -> Canvas:
    """열린 칸: 판에 살짝 파묻힌 육각형 모래 판."""
    rnd = random.Random(seed)
    c = Canvas(W, H, 4.0, 4)
    k = c.k
    m = mask_of(cell_pts(3.6))
    c.img.alpha_composite(_mask_layer(ndimage.binary_dilation(m, iterations=int(1.7 * k)), (160, 112, 72), 0.5))
    c.img.alpha_composite(_mask_layer(m, (235, 202, 154) if alt else (234, 200, 152), 0.5))
    # 위쪽 두 변 안의 그늘, 옆은 옅게, 아래 두 변은 살짝 밝게
    c.img.alpha_composite(_field_layer(m & ~shifted(m, 0, int(7 * k)), m, (214, 170, 122), 0.6 * k, 1.0))
    side = m & ~(shifted(m, int(3.2 * k), 0) & shifted(m, -int(3.2 * k), 0))
    c.img.alpha_composite(_field_layer(side, m, (222, 184, 136), 0.9 * k, 0.7))
    c.img.alpha_composite(_field_layer(m & ~shifted(m, 0, -int(4 * k)), m, (242, 214, 168), 0.8 * k, 0.9))
    for _ in range(7):
        x, y = rnd.uniform(18, 82), rnd.uniform(32, 88)
        c.ellipse(x, y, rnd.uniform(2.2, 3.2), rnd.uniform(1.0, 1.3), (212, 166, 118), None, angle=rnd.uniform(-6, 6))
    for _ in range(4):
        c.dot(rnd.uniform(20, 80), rnd.uniform(28, 92), rnd.uniform(0.6, 0.9), (220, 178, 130))
    return c


# 잔디 윗면: 여섯 변이 같은 정육각형. 그 아래로 흙이 DEPTH만큼 보인다.
TOP_R, TOP_CY, DEPTH = 49.8, 53.4, 11.0


def top_hex():
    """윗면 꼭짓점 여섯(맨 위부터 시계 방향)."""
    return [(CX + TOP_R * math.sin(math.radians(60 * i)), TOP_CY - TOP_R * math.cos(math.radians(60 * i))) for i in range(6)]


def bush(seed: int) -> Image.Image:
    """닫힌 칸: 네모 칸(game_v2.tile_bush)과 같은 색·결·장식으로 그린 정육각형 잔디 덩어리."""
    rnd = random.Random(seed)
    c = Canvas(W, H, 4.0, 4)
    k = c.k
    # 흙 받침
    face = mask_of(round_poly(top_hex(), 7))
    sm = face.copy()
    for d in range(0, int(DEPTH * k) + 1, 8):
        sm |= shifted(face, 0, d)
    c.img.alpha_composite(_mask_layer(ndimage.binary_dilation(sm, iterations=int(1.8 * k)), (98, 64, 38)))
    c.img.alpha_composite(_mask_layer(sm, (164, 118, 78)))
    c.img.alpha_composite(_field_layer(sm & ~shifted(sm, 0, -int(5 * k)), sm, (132, 90, 56), 1.2 * k, 0.9))

    def bottom(x):  # 윗면 아래쪽 두 변의 높이
        return TOP_CY + TOP_R - abs(x - CX) / R3

    for i in range(6):
        x = 13 + i * 14.8 + rnd.uniform(-3, 3)
        c.ellipse(x, bottom(x) + rnd.uniform(6.6, 8.6), rnd.uniform(1.4, 2.2), rnd.uniform(0.7, 1.0), (138, 96, 60), None)

    # 잔디 덩어리: 정육각형 + 가장자리 작은 혹들(보송한 윤곽)
    g = Canvas(W, H, 4.0, 4)
    g.poly(round_poly(top_hex(), 7), (0, 0, 0), None)
    v = top_hex()
    for i in range(6):
        (x0, y0), (x1, y1) = v[i], v[(i + 1) % 6]
        nx, ny = (y1 - y0) / TOP_R, -(x1 - x0) / TOP_R
        n = 14 if ny > 0.3 else 16
        for j in range(n):
            t = 0.07 + 0.86 * j / (n - 1)
            x, y = x0 + (x1 - x0) * t + rnd.uniform(-0.5, 0.5), y0 + (y1 - y0) * t
            if ny > 0.3:  # 아래 두 변: 흙 위로 늘어진 풀 끝(길이 들쭉날쭉)
                g.poly([(x - 1.9, y - 1), (x + rnd.uniform(-0.9, 0.9), y + rnd.uniform(1.6, 4.6)), (x + 1.9, y - 1)], (0, 0, 0), None)
            else:
                r, o = rnd.uniform(1.3, 2.2), rnd.uniform(-0.7, 0.2)
                g.ellipse(x + nx * o, y + ny * o, r, r, (0, 0, 0), None)
    gm = np.array(g.img.getchannel("A")) > 128
    xx, yy = grid(gm.shape)
    c.img.alpha_composite(_mask_layer(ndimage.binary_dilation(gm, iterations=int(1.6 * k)), (104, 126, 58)))
    c.img.alpha_composite(_mask_layer(gm, (184, 206, 114)))
    # 아래 두 변을 따라 짙게(네모 칸과 같은 너비로 번짐), 왼쪽 위는 밝게
    up = TOP_CY + TOP_R - np.abs(xx - CX) / R3 - yy
    c.img.alpha_composite(_field_layer(np.clip(1 - up / 26, 0, 1), gm, (138, 168, 80), 2.0 * k, 0.95))
    c.img.alpha_composite(_field_layer(np.clip(1 - (xx * 0.7 / 100 + yy * 1.1 / 115) / 0.85, 0, 1), gm, (212, 230, 146), 5 * k, 0.7))

    # 잔디 결·점·클로버·꽃: 네모 칸과 같은 크기, 같은 자리
    inner = ndimage.binary_erosion(gm, iterations=int(6 * k))

    def spot(y0, y1):
        while True:
            x, y = rnd.uniform(10, 90), rnd.uniform(y0, y1)
            if inner[int(y * k), int(x * k)]:
                return x, y

    for _ in range(26):
        x, y = spot(12, 88)
        s = rnd.uniform(2.2, 3.4)
        col = (204, 226, 140) if y < 46 else (150, 180, 92)
        c.line([(x - s * 0.45, y - s), (x, y)], col, 0.7)
        c.line([(x + s * 0.45, y - s * 1.05), (x, y)], col, 0.7)
    for _ in range(10):
        c.dot(*spot(12, 50), rnd.uniform(0.6, 1.0), (222, 238, 168))
    clover(c, rnd.uniform(61, 72), rnd.uniform(30, 37), 6.6, rnd.uniform(0, 90), False, 1.0)
    clover(c, rnd.uniform(22, 31), rnd.uniform(54, 63), 6.0, rnd.uniform(0, 90), False, 1.0)
    tiny_flower(c, rnd.uniform(62, 76), rnd.uniform(61, 70), 2.8)
    return c.result()


def hole() -> Image.Image:
    """마멋이 드나드는 구멍(모래 바닥)."""
    c = sand(5)
    c.ellipse(50, 64, 32, 19, SOIL_D, OL_D, 2.2)
    c.ellipse(50, 67, 26, 13, (88, 58, 36), None)
    c.arc(50, 66, 31, 18, 20, 160, SOIL, 2.6)
    for x, y, r in ((20, 38, 2.2), (79, 36, 1.8), (76, 90, 2.4), (24, 88, 1.6)):
        c.ellipse(x, y, r, r * 0.8, SOIL, OL_D, 0.8)
    return c.result()


def awake() -> Image.Image:
    """깨어난 칸: 모래 바닥 + 뒤로 젖혀 세운 덤불 뚜껑."""
    c = sand(5)
    c.poly([(22, 22), (78, 22), (86, 48), (14, 48)], SOIL, OL_D, 2.4)
    rnd = random.Random(4)
    for _ in range(7):
        c.ellipse(rnd.uniform(26, 74), rnd.uniform(29, 44), rnd.uniform(1.2, 2.0), rnd.uniform(0.8, 1.3), SOIL_D, None)
    for i in range(5):
        c.ellipse(25 + i * 12.5, 19 + (1.2 if i % 2 else 0), 8.2, 6.6, BUSH, OL_D, 1.8)
    c.poly([(21, 19), (79, 19), (79, 24), (21, 24)], BUSH, None)
    for i in range(5):
        c.ellipse(24 + i * 12.5, 17, 3.6, 2.4, BUSH_L, None)
    for x, y, r in ((14, 66, 2.2), (86, 70, 2.6), (84, 58, 1.6), (18, 55, 1.4)):
        c.ellipse(x, y, r, r * 0.8, SOIL, OL_D, 0.8)
    return c.result()


def glow() -> Image.Image:
    """시작 칸·힌트 강조: 칸보다 20% 큰 육각형 노란 빛 테."""
    s = 1.2
    c = Canvas(W * s, H * s, 4.0, 4)
    off = (W * s - W) / 2, (H * s - H) / 2
    pts = [(x + off[0], y + off[1]) for x, y in cell_pts(0.5, r=13)]
    g = Canvas(W * s, H * s, 4.0, 4)
    g.poly(pts + pts[:2], None, (255, 226, 120), 12, closed=False)
    blur = g.img.filter(ImageFilter.GaussianBlur(4.5 * c.k))
    # 투명한 곳의 검은색이 섞여 탁해지지 않게 색은 고정하고 투명도만 흐린다.
    flat = Image.new("RGBA", c.img.size, (255, 226, 120, 0))
    flat.putalpha(blur.getchannel("A"))
    c.img.alpha_composite(flat)
    c.img.alpha_composite(flat)
    c.poly(pts + pts[:2], None, (255, 244, 190), 2.4, closed=False)
    return c.result()


def board(size: int) -> Image.Image:
    """큰 육각형 나무 쟁반. 크기 5면 3·4·5·4·3칸, 6이면 3·4·5·6·5·4칸이 놓이는 자리에 꼭 맞춘 한 장."""
    row = 50 * R3
    fw, fh = size * 100 + 60, (size - 1) * row + 165.6
    c = Canvas(fw, fh, 2.4, 3)
    longest = size - (size + 1) // 2
    top, bottom = size - longest, longest + 1  # 맨 위·맨 아래 행의 칸 수
    y0 = fh / 2 - 6 - (size - 1) * row / 2
    cx, cy = fw / 2, y0 + longest * row
    # 바깥 칸 중심을 이은 육각형(오른쪽 꼭짓점부터 시계 방향)
    core = [(size - 1, longest), (bottom - 1, size - 1), (1 - bottom, size - 1), (1 - size, longest), (1 - top, 0), (top - 1, 0)]
    core = [(fw / 2 + x * 50, y0 + r * row) for x, r in core]

    def big(out: float, r: float, dy=0.0):
        """그 육각형을 변마다 [out]만큼 바깥으로 넓힌 윤곽."""
        d = out * 2 / R3
        return round_poly([(x + d * math.cos(math.radians(60 * i)), y + dy + d * math.sin(math.radians(60 * i))) for i, (x, y) in enumerate(core)], r, 14)

    c.poly(big(72.8, 44, 9), WOOD_D, OL, 3.6)  # 아래 두께
    c.poly(big(72.8, 44), WOOD, OL, 3.6)
    # 나뭇결: 여섯 변을 따라
    rnd = random.Random(5)
    for i in range(6):
        a = math.radians(30 + 60 * i)
        nx, ny, tx, ty = math.cos(a), math.sin(a), -math.sin(a), math.cos(a)
        (x0, y1), (x2, y2) = core[i], core[(i + 1) % 6]
        mx, my, half = (x0 + x2) / 2, (y1 + y2) / 2, math.hypot(x2 - x0, y2 - y1) / 2
        for _ in range(round(half * 0.09)):
            d, s, ln = 65.3 + rnd.uniform(-3.4, 3.4), rnd.uniform(-half - 18, half - 4), rnd.uniform(14, 34)
            c.line([(mx + nx * d + tx * s, my + ny * d + ty * s), (mx + nx * d + tx * (s + ln), my + ny * d + ty * (s + ln))], WOOD_GRAIN, 1.2)
    c.line([p for p in big(68.8, 42) if p[1] < core[4][1] + 23], WOOD_L, 2.6)
    # 안쪽 홈(칸이 놓이는 자리)
    c.poly(big(58.8, 34), (196, 148, 98), (150, 106, 66), 2.2)
    c.poly(big(56.3, 32, 1.5), (205, 159, 110), None)
    return c.result()


JOBS = {
    "bush_0": lambda: save_multi(bush(300), "tiles/hex_bush_0", TILE_H),
    "bush_1": lambda: save_multi(bush(307), "tiles/hex_bush_1", TILE_H),
    "bush_2": lambda: save_multi(bush(314), "tiles/hex_bush_2", TILE_H),
    "sand": lambda: save_multi(sand(3).result(), "tiles/hex_sand", TILE_H),
    "sand_alt": lambda: save_multi(sand(9, True).result(), "tiles/hex_sand_alt", TILE_H),
    "hole": lambda: save_multi(hole(), "tiles/hex_hole", TILE_H),
    "awake": lambda: save_multi(awake(), "tiles/hex_awake", TILE_H),
    "glow": lambda: save_multi(glow(), "tiles/hex_glow", 89),
    **{f"board_{n}": lambda n=n: save_multi(board(n), f"bg/hex_board_{n}", round(((n - 1) * R3 / 2 + 1.656) * 68)) for n in BOARD_SIZES},
}


def job(name: str) -> None:
    JOBS[name]()


def main(pick: str = "") -> None:
    with ProcessPoolExecutor(5) as ex:
        list(ex.map(job, [n for n in JOBS if pick in n]))
    print("육각형 판 그림 완료")


if __name__ == "__main__":
    main(*sys.argv[1:2])
