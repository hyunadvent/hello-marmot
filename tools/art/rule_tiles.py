"""새 규칙 그림: 안개 숫자 칸 둘레의 뭉게 안개(네모·육각형).

숫자가 놓이는 가운데는 비워 둔다. 구름 뭉치마다 옅은 테를 둘러 다른 칸 그림과 화풍을 맞춘다.

실행: python tools/art/rule_tiles.py
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image, ImageFilter

from common import save_multi
from vec import Canvas

R3 = math.sqrt(3)
EDGE = (150, 158, 186)
SHADE = (214, 220, 236)
LIGHT = (250, 251, 255)


def puffs(w: float, h: float, spots) -> Image.Image:
    """겹친 원들을 한 덩이 구름으로: 테 → 그늘 → 밝은 면."""
    c = Canvas(w, h, 4.0, 4)
    for x, y, r in spots:
        c.ellipse(x, y, r + 1.5, (r + 1.5) * 0.9, EDGE, None)
    for x, y, r in spots:
        c.ellipse(x, y, r, r * 0.9, SHADE, None)
    for x, y, r in spots:
        c.ellipse(x - r * 0.1, y - r * 0.16, r * 0.84, r * 0.7, LIGHT, None)
    img = c.result()
    a = np.array(img)
    a[..., 3] = (a[..., 3] * 0.93).astype(np.uint8)
    return Image.fromarray(a)


def haze(img: Image.Image, w: float, h: float, hexagon: bool) -> Image.Image:
    """칸 바닥 위에 얹는 옅은 김. 가운데로 갈수록 옅다."""
    hh, ww = img.size[1], img.size[0]
    y, x = np.mgrid[0:hh, 0:ww]
    u, v = (x / ww - 0.5) * 2, (y / hh - 0.5) * 2
    if hexagon:
        d = np.maximum(np.abs(u), np.abs(u) * 0.5 + np.abs(v) * h / w * R3 / 2)
    else:
        qx, qy = np.maximum(np.abs(u) - 0.7, 0), np.maximum(np.abs(v) - 0.7, 0)
        d = np.where((qx > 0) & (qy > 0), 0.7 + np.hypot(qx, qy), np.maximum(np.abs(u), np.abs(v)))
    inside = np.clip((0.93 - d) / 0.05, 0, 1)
    alpha = inside * (0.38 + 0.4 * np.clip(d, 0, 1) ** 2)
    base = np.zeros((hh, ww, 4), np.uint8)
    base[..., :3] = (232, 237, 249)
    base[..., 3] = (alpha * 255).astype(np.uint8)
    out = Image.fromarray(base).filter(ImageFilter.GaussianBlur(ww * 0.008))
    out.alpha_composite(img)
    return out


SQUARE = [(16, 81, 11), (30, 86, 11), (46, 87, 10), (84, 81, 12), (72, 86, 11), (59, 88, 9), (83, 16, 11), (70, 13, 8), (88, 29, 7), (16, 15, 8), (27, 12, 6)]
HEX = [(16, 82, 11), (31, 93, 12), (48, 103, 11), (64, 95, 11), (82, 84, 12), (84, 32, 10), (70, 22, 10), (92, 46, 7), (18, 32, 7), (29, 25, 6)]

if __name__ == "__main__":
    save_multi(haze(puffs(100, 100, SQUARE), 100, 100, False), "tiles/fog", 64)
    save_multi(haze(puffs(100, 200 / R3, HEX), 100, 200 / R3, True), "tiles/hex_fog", 74)
    print("안개 그림 완료")
