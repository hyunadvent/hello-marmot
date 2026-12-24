"""걷는 마멋: 사용자가 그린 옆모습 걷기 시트(source/walk_frames_sheet.webp, 가로 4장)를 프레임으로 만든다.

- walk_<덩치>_0..3: 걷기 4장. 굴에서 거닐 때와 판에서 도망갈 때 쓴다.
- <덩치>_fleeing: 도망 포즈 한 장(팝업·로비·튜토리얼). 첫 장에 땀방울·속도선·먼지만 얹는다.
그림 자체는 변형하지 않고, 발바닥 높이와 몸 가운데만 맞춘다. 덩치 비율은 먹은 마멋 프레임(fed_frames)과 같다.
실행: python tools/art/walk_frames.py (먼저 assemble_marmots.py, 뒤에 gen_dart.py)
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

import tint_sizes
from common import save_multi
from fed_frames import SHAPE
from vec import OUTLINE, Canvas

SHEET = Path(__file__).resolve().parent / "source" / "walk_frames_sheet.webp"
COUNT = 4
SPRITE_H = 160
# 캔버스(시트 픽셀): 너비, 높이, 발바닥 아래 여백. 굴 화면에서 앉은 프레임과 키가 같아지는 높이다.
W, H, FOOT = 720, 700, 6


def _smooth(a: np.ndarray) -> np.ndarray:
    """압축 때문에 생긴 네모난 색 얼룩을 편다(덩치 색을 입히면 도드라진다). 밝기의 선명한 선은 그대로 둔다."""
    f = a[..., :3].astype(float)
    al = a[..., 3] / 255.0
    lum = f @ np.array([0.299, 0.587, 0.114])
    den = np.maximum(ndimage.gaussian_filter(al, 4), 1e-3)
    base = ndimage.gaussian_filter(lum * al, 4) / den
    flat = np.abs(lum - base)  # 넓고 고른 털만 밝기도 살짝 편다
    flat = ndimage.maximum_filter(flat, 7)
    k = np.clip(1 - (flat - 3) / 5, 0, 1)
    k = ndimage.gaussian_filter(k, 2)
    new_lum = lum * (1 - k) + base * k
    out = a.copy()
    for c in range(3):
        d = ndimage.gaussian_filter((f[..., c] - lum) * al, 4) / den
        edge = np.clip((flat - 25) / 25, 0, 1)  # 이·코·선 둘레는 원래 색
        out[..., c] = np.clip(new_lum + d * (1 - edge) + (f[..., c] - lum) * edge, 0, 255)
    return out


def _cut() -> list[tuple[Image.Image, float, int]]:
    """(마멋 한 마리, 몸 가운데 x, 발바닥 y)를 왼쪽부터. 손과 다음 꼬리가 가로로 겹쳐 덩어리로 떼어 낸다."""
    a = np.array(Image.open(SHEET).convert("RGBA"))
    a = _smooth(a)
    core, _ = ndimage.label(a[..., 3] > 30)
    sizes = np.bincount(core.ravel())
    sizes[0] = 0
    ids = np.argsort(sizes)[-COUNT:]
    ids = sorted(ids, key=lambda i: np.nonzero(core == i)[1].mean())
    # 옅은 가장자리는 가장 가까운 마멋에게 준다
    near = ndimage.distance_transform_edt(~np.isin(core, ids), return_distances=True, return_indices=True)
    owner = np.where(near[0] <= 3, core[near[1][0], near[1][1]], 0)
    out = []
    for i in ids:
        m = owner == i
        b = a.copy()
        b[~m] = 0
        ys, xs = np.nonzero(core == i)
        foot = int(ys.max()) + 1
        # 몸 가운데 = 배 높이 몸통 폭의 가운데와 눈의 중간(팔·꼬리는 흔들리므로 빼고 잰다)
        rows = [np.nonzero(core[y] == i)[0] for y in range(foot - 190, foot - 170)]
        torso = float(np.median([(r[0] + r[-1]) / 2 for r in rows]))
        # 눈 = 머리 높이에서 속이 찬 검은 점 가운데 가장 왼쪽(오른쪽은 코)
        dark, _ = ndimage.label((b[..., 3] > 250) & (b[..., :3].mean(-1) < 75))
        dots = []
        for k, (sy, sx) in enumerate(ndimage.find_objects(dark), 1):
            w, h = sx.stop - sx.start, sy.stop - sy.start
            if sy.stop < foot - 400 and 15 < w < 50 and 15 < h < 50 and (dark[sy, sx] == k).mean() > 0.6:
                dots.append((sx.start + sx.stop) / 2)
        eye = min(dots)
        out.append((Image.fromarray(b), (torso + eye) / 2, foot))
        print(f"  몸통 {torso:.0f} 눈 {eye:.0f} 발 {foot}")
    return out


def frame(cut: tuple[Image.Image, float, int], size: str, w: int = W, h: int = H, left: float = W / 2) -> Image.Image:
    """바닥선에 발바닥을, [left]에 몸 가운데를 맞춘 w×h 그림."""
    img, cx, foot = cut
    sx, sy = SHAPE[size]
    up = 2  # 줄일 때 계단이 지지 않게 크게 뽑아 줄인다
    m = (1 / sx / up, 0, cx - left / sx, 0, 1 / sy / up, foot - (h - FOOT) / sy)
    return _straight(_premul(img).transform((w * up, h * up), Image.AFFINE, m, Image.BICUBIC).resize((w, h), Image.LANCZOS))


def _premul(img: Image.Image) -> Image.Image:
    return img.convert("RGBa")


def _straight(img: Image.Image) -> Image.Image:
    return img.convert("RGBA")


def fleeing(cut: tuple[Image.Image, float, int], size: str) -> Image.Image:
    """첫 걷기 장에 속도선·먼지·땀방울만 얹는다."""
    sx, sy = SHAPE[size]
    w, h, left = 760, 660, 420
    ground, back = h - FOOT, left - 200 * sx
    c = Canvas(w, h, 1.0, 3)
    for i, t in enumerate((0.70, 0.56)):
        x0, y = back - 60 - i * 40, ground - 580 * sy * t
        c.line([(x0, y), (x0 + 74 - i * 10, y)], (166, 134, 104), 8)
    for ox, r in ((-14, 25), (-62, 19), (-98, 13)):
        c.ellipse(back + ox, ground - r - 1, r * 1.25, r, (240, 231, 214), (190, 170, 142), 5)
    out = c.result()
    out.alpha_composite(frame(cut, size, w, h, left))
    # 땀방울: 뒤통수 위
    d = Canvas(w, h, 1.0, 3)
    x, y = left - 150 * sx, ground - 548 * sy
    d.blob([(x - 12, y - 48), (x - 26, y - 6), (x - 4, y + 16), (x + 20, y - 4)], (170, 214, 240), OUTLINE, 6)
    d.ellipse(x - 12, y - 4, 4, 7, (228, 243, 252), None)
    out.alpha_composite(d.result())
    return out


def main() -> None:
    cuts = _cut()
    names = []
    for size in SHAPE:
        for k, cut in enumerate(cuts):
            save_multi(frame(cut, size), f"marmot/walk_{size}_{k}", SPRITE_H)
            names.append(f"walk_{size}_{k}")
        save_multi(fleeing(cuts[0], size), f"marmot/{size}_fleeing", SPRITE_H)
        names.append(f"{size}_fleeing")
    tint_sizes.main(names)
    print("walk 프레임 완료")


if __name__ == "__main__":
    main()
