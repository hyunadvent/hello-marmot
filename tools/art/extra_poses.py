"""추가 포즈: 먹는 중(eating) — 3덩치 모두. 걷기·도망은 walk_frames.py 가 만든다.

- 먹는 중: 덩치별 기본 포즈(시트 변형본) 위에 볼 부풀리기 + 웃는 눈 + 쌀과자 든 앞발을 그린다.
실행: python tools/art/extra_poses.py (먼저 marmots_sheet.py)
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image
from scipy import ndimage

from common import BUILD
from vec import (
    BLUSH, FUR, OUTLINE,
    Canvas, rice_cracker,
)
from warp import radial

SIZES = ("small", "medium", "large")


# ---------------------------------------------------------------- 먹는 중


def find_face(img: Image.Image):
    """눈 두 개·코 위치(픽셀)와 눈 반지름을 찾는다."""
    a = np.array(img).astype(float)
    h, w = a.shape[:2]
    inside = ndimage.binary_erosion(a[..., 3] > 250, iterations=max(6, int(h * 0.025)))
    lum = a[..., :3].mean(-1)
    dark = inside & (lum < 80)
    dark[int(h * 0.5):] = False
    lab, n = ndimage.label(dark)
    comps = []
    for i in range(1, n + 1):
        ys, xs = np.nonzero(lab == i)
        if len(ys) < 6:
            continue
        comps.append((len(ys), xs.mean(), ys.mean(), a[ys, xs, :3].mean(0)))
    # 코 = 붉은 기가 있는 갈색(가장 큰 것), 눈 = 거의 검은 것 두 개
    nose = max(comps, key=lambda c: c[0] if c[3][0] - c[3][2] > 25 else 0)
    eyes = [c for c in comps if c is not nose and abs(c[2] - nose[2]) < h * 0.12]
    eyes = sorted(eyes, key=lambda c: -c[0])[:2]
    eyes = sorted(eyes, key=lambda c: c[1])
    er = math.sqrt(max(e[0] for e in eyes) / math.pi)
    return [(e[1], e[2]) for e in eyes], (nose[1], nose[2]), er


def make_eating(idle: Image.Image) -> Image.Image:
    h, w = idle.height, idle.width
    eyes, nose, er = find_face(idle)
    (lx, ly), (rx_, ry_) = eyes
    nx, ny = nose
    dx = (rx_ - lx) / 2
    # 1) 볼 빵빵
    cheeks = [(nx - dx * 1.25, ny + h * 0.035), (nx + dx * 1.25, ny + h * 0.035)]
    img = radial(idle, [(x / w, y / h, 0.11, 0.45) for x, y in cheeks])
    # 눈 위치 다시(부풀리기로 약간 움직임)
    eyes, nose, er = find_face(img)
    (lx, ly), (rx_, ry_) = eyes
    nx, ny = nose
    lw = max(2.0, h * 0.012)
    c = Canvas(w, h, 1.0, 4)
    c.img.alpha_composite(img.resize((c.img.width, c.img.height), Image.LANCZOS))
    arr = np.array(img).astype(float)
    # 2) 눈을 털 색으로 덮고 웃는 눈(∩) 그리기
    for ex, ey in eyes:
        ring = arr[int(ey - er * 3):int(ey + er * 3), int(ex - er * 3):int(ex + er * 3), :3].reshape(-1, 3)
        fur = tuple(int(v) for v in np.median(ring[ring.mean(1) > 150], 0))
        c.ellipse(ex, ey, er * 1.7, er * 1.7, fur, None)
        c.arc(ex, ey + er * 0.6, er * 1.35, er * 1.25, 200, 340, OUTLINE, lw * 0.95)
    # 3) 볼 홍조
    for x, y in [(lx - er * 0.8, ly + er * 3.0), (rx_ + er * 0.8, ry_ + er * 3.0)]:
        c.ellipse(x, y, er * 2.0, er * 1.2, BLUSH + (150,), None)
    # 4) 쌀과자 + 앞발
    r = h * 0.12
    cx, cy = nx, ny + h * 0.13
    rice_cracker(c, cx, cy, r, bite=True, width=lw)
    for side in (-1, 1):
        px, py = cx + side * r * 0.92, cy + r * 0.25
        c.ellipse(px, py, r * 0.36, r * 0.44, FUR, OUTLINE, lw, angle=side * 20)
        for k in (-1, 0, 1):
            c.line([(px - side * r * 0.12 + k * r * 0.12, py - r * 0.30), (px - side * r * 0.14 + k * r * 0.12, py - r * 0.12)], (150, 100, 62), lw * 0.55)
    # 5) 부스러기
    for (ox, oy, s) in [(1.25, -0.6, 0.09), (1.45, -0.2, 0.06), (-1.3, -0.4, 0.07), (1.1, 0.9, 0.06)]:
        c.ellipse(cx + ox * r, cy + oy * r, r * s * 1.3, r * s, (243, 218, 166), OUTLINE, lw * 0.4)
    return c.result()


def main() -> None:
    src = BUILD / "marmot"
    for size in SIZES:
        idle = Image.open(src / f"{size}_idle.png")
        make_eating(idle).save(src / f"{size}_eating.png")
        print(size)


if __name__ == "__main__":
    main()
