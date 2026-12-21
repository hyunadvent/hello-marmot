"""추가 포즈: 먹는 중(eating), 도망(fleeing), 로딩용 걷기 프레임(walk_0..3) — 3덩치 모두.

- 먹는 중: 덩치별 기본 포즈(시트 변형본) 위에 볼 부풀리기 + 웃는 눈 + 쌀과자 든 앞발을 그린다.
- 도망·걷기: 시트 화풍의 옆모습 벡터 마멋(덩치별 몸 비율이 다름).
실행: python tools/art/extra_poses.py (먼저 marmots_sheet.py)
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image
from scipy import ndimage

from common import BUILD
from vec import (
    BELLY, BLUSH, EYE, EAR_IN, FUR, FUR_SHADE, MUZZLE, NOSE, OUTLINE, PAW, TOOTH,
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


# ---------------------------------------------------------------- 옆모습(도망·걷기)

# 덩치별 비율: 몸 반지름(rx, ry), 머리 반지름, 배 크기, 볼, 꼬리
SIDE = {
    "small": dict(body=(21, 20), head=(19, 17.5), belly=(14, 13), cheek=0.0, tail=(11, 6), leg=6.0, H=82),
    "medium": dict(body=(28, 23), head=(19, 17), belly=(18, 15), cheek=0.0, tail=(14, 7), leg=7.0, H=92),
    "large": dict(body=(35, 28), head=(21, 18), belly=(25, 20), cheek=5.0, tail=(15, 8), leg=7.5, H=100),
}


def _leg(c: Canvas, x, y, ang, L, r, shade=False):
    """뭉툭한 다리(위 = 엉덩이/어깨 쪽 x,y). ang: 아래 기준 각도(도), +는 앞(오른쪽)."""
    t = math.radians(ang)
    ex, ey = x + L * math.sin(t), y + L * math.cos(t)
    col = FUR_SHADE if shade else FUR
    pts = []
    for i in range(24):
        a = 2 * math.pi * i / 24
        # 캡슐: 두 원을 잇는 볼록 껍질 근사
        pts.append((x + r * math.cos(a), y + r * math.sin(a)))
    c.ellipse((x + ex) / 2, (y + ey) / 2, r, L / 2 + r * 0.5, col, OUTLINE, 1.3, angle=-ang)
    # 발(진한 갈색)
    c.ellipse(ex + 1.6 * math.cos(t), ey - 0.5, r * 1.15, r * 0.62, PAW if not shade else (176, 124, 80), OUTLINE, 1.2, angle=-ang * 0.4)


def side_marmot(size: str, phase: float, mood: str) -> Image.Image:
    """phase: 0~1 걸음 주기. mood: 'flee'(겁먹고 달림) | 'walk'(신나게 걸음)."""
    S = SIDE[size]
    W, H = 132, S["H"] + 8
    c = Canvas(W, H, 4.0, 4)
    ground = H - 6
    brx, bry = S["body"]
    hrx, hry = S["head"]
    run = mood == "flee"
    lean = -16 if run else -4
    bob = (abs(math.sin(phase * 2 * math.pi)) * (4 if run else 2.5))
    bx = 58
    by = ground - S["leg"] - bry * 0.82 - bob
    swing = (46 if run else 26) * math.sin(phase * 2 * math.pi)
    # 먼 쪽 다리
    _leg(c, bx + brx * 0.55, by + bry * 0.55, swing * -1 + (10 if run else 0), S["leg"] + 2, 4.6, shade=True)
    _leg(c, bx - brx * 0.5, by + bry * 0.6, -swing - (8 if run else 0), S["leg"] + 1, 5.2, shade=True)
    # 꼬리
    trx, try_ = S["tail"]
    tail_up = 28 + (10 * math.sin(phase * 4 * math.pi) if run else 4 * math.sin(phase * 2 * math.pi))
    # 시트처럼 납작한 주걱 꼬리가 뒤로 비스듬히 뻗는다
    ta = math.radians(tail_up)
    tx, ty = bx - brx * 0.92 - trx * 0.55 * math.cos(ta), by + bry * 0.45 - trx * 0.55 * math.sin(ta)
    c.ellipse(tx, ty, trx, try_, FUR, OUTLINE, 1.35, angle=tail_up)
    c.ellipse(tx - trx * 0.45 * math.cos(ta), ty - trx * 0.45 * math.sin(ta), trx * 0.32, try_ * 0.55, FUR_SHADE, None, angle=tail_up)
    # 몸
    c.ellipse(bx, by, brx, bry, FUR, OUTLINE, 1.45, angle=lean)
    # 배
    blx, bly = S["belly"]
    c.ellipse(bx + brx * 0.18, by + bry * 0.22, blx, bly, BELLY, None, angle=lean)
    # 등 털 결(시트의 짧은 결 선)
    c.arc(bx - brx * 0.25, by - bry * 0.05, brx * 0.5, bry * 0.55, 200, 235, (200, 146, 92), 1.0)
    # 가까운 쪽 다리
    _leg(c, bx + brx * 0.45, by + bry * 0.65, swing + (10 if run else 0), S["leg"] + 2, 4.8)
    _leg(c, bx - brx * 0.45, by + bry * 0.7, -swing * 0.9 - (8 if run else 0), S["leg"] + 1, 5.4)
    # 머리
    hx = bx + brx * 0.78 + hrx * 0.35
    hy = by - bry * 0.62 - (2 if run else 0)
    # 귀
    c.ellipse(hx - hrx * 0.45, hy - hry * 0.85, 5.2, 4.8, FUR, OUTLINE, 1.3)
    c.ellipse(hx - hrx * 0.45, hy - hry * 0.82, 2.6, 2.4, EAR_IN, None)
    c.ellipse(hx, hy, hrx, hry, FUR, OUTLINE, 1.45, angle=lean * 0.5)
    if S["cheek"]:
        c.ellipse(hx + hrx * 0.25, hy + hry * 0.45, hrx * 0.55 + S["cheek"] * 0.4, hry * 0.45 + S["cheek"] * 0.3, FUR, None)
    # 앞발(팔): 달릴 땐 앞으로 쭉, 걸을 땐 흔들
    arm = 55 + (25 * math.sin(phase * 2 * math.pi + 1.2) if run else 18 * math.sin(phase * 2 * math.pi))
    ax, ay = bx + brx * 0.8, by + bry * 0.05
    _leg(c, ax, ay, arm, 7.5, 3.4)
    # 주둥이·코·이
    mx, my = hx + hrx * 0.62, hy + hry * 0.25
    c.ellipse(mx, my, hrx * 0.45, hry * 0.38, MUZZLE, None)
    c.ellipse(hx + hrx * 0.98, hy + hry * 0.02, 3.3, 2.6, NOSE, OUTLINE, 0.8)
    c.dot(hx + hrx * 0.92, hy - hry * 0.06, 0.9, (190, 140, 120))
    if run:
        # 깜짝 놀라 벌린 입 + 이 두 개
        c.ellipse(hx + hrx * 0.70, hy + hry * 0.52, 3.6, 4.2, (198, 84, 84), OUTLINE, 1.2)
        c.poly([(hx + hrx * 0.72, hy + hry * 0.30), (hx + hrx * 0.98, hy + hry * 0.30), (hx + hrx * 0.96, hy + hry * 0.52), (hx + hrx * 0.74, hy + hry * 0.52)], TOOTH, OUTLINE, 0.8)
        # 눈: 질끈 감은 >
        ex, ey = hx + hrx * 0.38, hy - hry * 0.22
        c.line([(ex - 3, ey - 2.6), (ex + 1.5, ey), (ex - 3, ey + 2.6)], OUTLINE, 1.3)
        # 땀방울
        c.blob([(hx - hrx * 0.1, hy - hry * 1.25), (hx - hrx * 0.35, hy - hry * 0.85), (hx - hrx * 0.1, hy - hry * 0.7), (hx + hrx * 0.08, hy - hry * 0.88)], (170, 214, 240), OUTLINE, 1.0)
    else:
        c.poly([(hx + hrx * 0.74, hy + hry * 0.30), (hx + hrx * 0.96, hy + hry * 0.30), (hx + hrx * 0.94, hy + hry * 0.50), (hx + hrx * 0.76, hy + hry * 0.50)], TOOTH, OUTLINE, 0.8)
        c.arc(hx + hrx * 0.6, hy + hry * 0.22, 3.2, 2.6, 30, 150, OUTLINE, 1.0)
        ex, ey = hx + hrx * 0.4, hy - hry * 0.22
        c.dot(ex, ey, 2.4, EYE)
        c.dot(ex + 0.8, ey - 0.9, 0.8, (255, 255, 255))
        c.ellipse(hx + hrx * 0.25, hy + hry * 0.42, 3.4, 2.0, BLUSH + (140,), None)
    if run:
        # 속도선·먼지
        for i, yy in enumerate((by - bry * 0.4, by + bry * 0.1, by + bry * 0.6)):
            x0 = bx - brx - 18 - i * 3
            c.line([(x0, yy), (x0 + 10 - i * 2, yy)], (190, 160, 130), 1.4)
        for k, (ox, r) in enumerate(((-brx - 6, 4.5), (-brx - 14, 3.4), (-brx - 20, 2.4))):
            c.ellipse(bx + ox, ground - r - 0.5 - k * 1.5, r * 1.3, r, (236, 226, 208), (200, 182, 156), 0.9)
    return c.result()


def main() -> None:
    src = BUILD / "marmot"
    for size in SIZES:
        idle = Image.open(src / f"{size}_idle.png")
        make_eating(idle).save(src / f"{size}_eating.png")
        side_marmot(size, 0.2, "flee").save(src / f"{size}_fleeing.png")
        for i in range(4):
            side_marmot(size, i / 4, "walk").save(src / f"{size}_walk_{i}.png")
        print(size)


if __name__ == "__main__":
    main()
