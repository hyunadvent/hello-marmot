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

# 판 틀: 단위는 칸 너비 = 100. lib/game/ui/game_art.dart의 hexBoardSize와 같아야 한다.
FRAME_W, FRAME_H = 560.0, 512.0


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


# 잔디 윗면: 여섯 변이 같은 정육각형. 아래로 흙 두께만큼 그대로 밀어 내린 기둥 모양이다.
TOP_R, TOP_CY, DEPTH = 51.5, 54.5, 8.5


def top_hex(shrink: float = 0.0):
    """윗면 꼭짓점 여섯(맨 위부터 시계 방향). [shrink]는 변에서 안쪽으로 들어간 거리."""
    rad = TOP_R - shrink * 2 / R3
    return [(CX + rad * math.sin(math.radians(60 * i)), TOP_CY - rad * math.cos(math.radians(60 * i))) for i in range(6)]


def bush(kind: int) -> Image.Image:
    """닫힌 칸: 정육각형으로 깎은 잔디 뚜껑. 여섯 변마다 빛이 다른 비탈과 평평한 가운데 육각형이 있다.
    [kind]마다 클로버·꽃이 다르다."""
    rnd = random.Random(300 + kind * 7)
    c = Canvas(W, H, 4.0, 4)
    k = c.k
    # 흙 옆면
    face = mask_of(round_poly(top_hex(), 5))
    sm = face.copy()
    for d in range(0, int(DEPTH * k) + 1, 8):
        sm |= shifted(face, 0, d)
    c.img.alpha_composite(_mask_layer(ndimage.binary_dilation(sm, iterations=int(1.7 * k)), (98, 64, 38)))
    c.img.alpha_composite(_mask_layer(sm, (164, 118, 78)))
    c.img.alpha_composite(_field_layer(sm & ~shifted(sm, 0, -int(3.4 * k)), sm, (128, 86, 54), 0.8 * k, 0.9))

    # 윗면 윤곽: 변은 곧게, 결만 살짝. 잔 풀은 꼭짓점을 피해 모서리가 또렷하게 남는다.
    g = Canvas(W, H, 4.0, 4)
    g.poly(round_poly(top_hex(), 5), (0, 0, 0), None)
    v = top_hex()
    for i in range(6):
        (x0, y0), (x1, y1) = v[i], v[(i + 1) % 6]
        nx, ny = (y1 - y0) / TOP_R, -(x1 - x0) / TOP_R
        for j in range(15):
            t = 0.1 + 0.8 * (j + rnd.uniform(-0.2, 0.2)) / 14
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            if ny > 0.3:  # 아래 두 변: 흙 위로 늘어진 짧은 풀 끝
                g.poly([(x - 1.7, y - 1), (x + rnd.uniform(-0.6, 0.6), y + rnd.uniform(1.8, 3.4)), (x + 1.7, y - 1)], (0, 0, 0), None)
            else:
                r = rnd.uniform(1.0, 1.5)
                g.ellipse(x - nx * 0.5, y - ny * 0.5, r, r, (0, 0, 0), None)
    gm = np.array(g.img.getchannel("A")) > 128
    c.img.alpha_composite(_mask_layer(ndimage.binary_dilation(gm, iterations=int(1.6 * k)), (96, 120, 54)))
    c.img.alpha_composite(_mask_layer(gm, (170, 196, 100)))

    # 여섯 비탈: 바깥 육각형과 안쪽 육각형 사이. 왼쪽 위에서 빛이 온다.
    slope = Canvas(W, H, 4.0, 4)
    outer, inner = top_hex(-4), top_hex(9)
    tones = [(190, 214, 120), (164, 192, 96), (134, 164, 76), (142, 172, 82), (180, 206, 110), (214, 232, 148)]
    for i, col in enumerate(tones):
        j = (i + 1) % 6
        slope.poly([outer[i], outer[j], inner[j], inner[i]], col, None)
    s = np.array(slope.img.filter(ImageFilter.GaussianBlur(0.5 * k)))
    s[..., 3] = np.minimum(s[..., 3], np.array(_mask_layer(gm, (0, 0, 0)))[..., 3])
    c.img.alpha_composite(Image.fromarray(s))

    # 평평한 가운데 육각형
    flat = mask_of(round_poly(inner, 4))
    xx, yy = grid(flat.shape)
    c.img.alpha_composite(_mask_layer(flat, (188, 211, 118), 0.4 * k))
    light = np.clip(1 - (xx * 0.7 / 100 + yy * 1.1 / 115) / 0.95, 0, 1)
    c.img.alpha_composite(_field_layer(light, flat, (214, 232, 150), 5 * k, 0.8))
    edge = round_poly(inner, 4)
    c.line([p for p in edge if p[1] < TOP_CY - 20 and p[0] <= CX + 1], (226, 240, 168), 1.0)

    # 잔디 결
    room = ndimage.binary_erosion(flat, iterations=int(4 * k))
    taken = []

    def spot(gap: float):
        for _ in range(400):
            x, y = rnd.uniform(12, 88), rnd.uniform(12, 98)
            if room[int(y * k), int(x * k)] and all(math.hypot(x - a, y - b) > gap for a, b in taken):
                return x, y
        return CX, TOP_CY

    decor = [
        [("clover", 62, 38, 7.0), ("flower", 36, 66, 3.2)],
        [("flower", 38, 40, 3.2), ("flower", 45, 46, 2.5), ("clover", 63, 67, 6.4)],
        [("clover", 37, 45, 6.4), ("clover", 47, 72, 5.4)],
    ][kind]
    taken += [(x, y) for _, x, y, _ in decor]
    for _ in range(17):
        x, y = spot(8)
        taken.append((x, y))
        t = rnd.uniform(2.4, 3.6)
        col = (210, 230, 146) if y < 46 else (154, 184, 92)
        c.line([(x - t * 0.45, y - t), (x, y)], col, 0.8)
        c.line([(x + t * 0.45, y - t * 1.05), (x, y)], col, 0.8)
    for what, x, y, r in decor:
        if what == "clover":
            clover(c, x, y, r, rnd.uniform(0, 90), False, 1.0)
        else:
            tiny_flower(c, x, y, r)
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


def board() -> Image.Image:
    """큰 육각형 나무 쟁반. 칸 19개(3·4·5·4·3)가 놓이는 자리에 꼭 맞춘 한 장."""
    c = Canvas(FRAME_W, FRAME_H, 2.4, 3)
    cx, cy = FRAME_W / 2, 250.0

    def big(apothem: float, r: float, dy=0.0):
        rad = apothem * 2 / R3
        return round_poly([(cx + rad * math.cos(math.radians(60 * i)), cy + dy + rad * math.sin(math.radians(60 * i))) for i in range(6)], r, 14)

    c.poly(big(246, 44, 9), WOOD_D, OL, 3.6)  # 아래 두께
    c.poly(big(246, 44, 0), WOOD, OL, 3.6)
    # 나뭇결: 여섯 변을 따라
    rnd = random.Random(5)
    for i in range(6):
        a = math.radians(30 + 60 * i)
        nx, ny, tx, ty = math.cos(a), math.sin(a), -math.sin(a), math.cos(a)
        for _ in range(9):
            d, s, ln = 238.5 + rnd.uniform(-3.4, 3.4), rnd.uniform(-118, 96), rnd.uniform(14, 34)
            c.line([(cx + nx * d + tx * s, cy + ny * d + ty * s), (cx + nx * d + tx * (s + ln), cy + ny * d + ty * (s + ln))], WOOD_GRAIN, 1.2)
    top = big(242, 42)
    c.line([p for p in top if p[1] < cy - 150][:], WOOD_L, 2.6)
    # 안쪽 홈(칸이 놓이는 자리)
    c.poly(big(232, 34), (196, 148, 98), (150, 106, 66), 2.2)
    c.poly(big(229.5, 32, 1.5), (205, 159, 110), None)
    return c.result()


JOBS = {
    "bush_0": lambda: save_multi(bush(0), "tiles/hex_bush_0", TILE_H),
    "bush_1": lambda: save_multi(bush(1), "tiles/hex_bush_1", TILE_H),
    "bush_2": lambda: save_multi(bush(2), "tiles/hex_bush_2", TILE_H),
    "sand": lambda: save_multi(sand(3).result(), "tiles/hex_sand", TILE_H),
    "sand_alt": lambda: save_multi(sand(9, True).result(), "tiles/hex_sand_alt", TILE_H),
    "hole": lambda: save_multi(hole(), "tiles/hex_hole", TILE_H),
    "awake": lambda: save_multi(awake(), "tiles/hex_awake", TILE_H),
    "glow": lambda: save_multi(glow(), "tiles/hex_glow", 89),
    "board": lambda: save_multi(board(), "bg/hex_board", 348),
}


def job(name: str) -> None:
    JOBS[name]()


def main(pick: str = "") -> None:
    with ProcessPoolExecutor(5) as ex:
        list(ex.map(job, [n for n in JOBS if pick in n]))
    print("육각형 판 그림 완료")


if __name__ == "__main__":
    main(*sys.argv[1:2])
