"""시트 6포즈 → 작은(1)·중간(2)·큰(3) 마멋. 결과: tools/art/build/marmot/<size>_<pose>.png

중간 = 시트 원본 그대로. 작은 = 몸통을 줄여 짧고 동그랗게(머리 비율이 커 보임).
큰 = 볼을 부풀리고 배 높이를 넓게. 색은 바꾸지 않고 실루엣만 바꾼다.
실행: python tools/art/marmots_sheet.py (먼저 cut_sheet.py)
"""
from __future__ import annotations

import numpy as np
from PIL import Image
from scipy import ndimage

from common import BUILD
from warp import local_scale, radial, row_warp

# 서 있는 포즈: 머리 끝(턱) y 비율, 발 시작 y 비율, 몸 가운데 x 비율, 볼 위치
STANDING = {
    # pose: (chin, feet, cx, cheeks[(x,y)], cheek_r)
    "idle": (0.42, 0.90, 0.50, [(0.36, 0.32), (0.64, 0.32)], 0.13),
    "wave": (0.40, 0.92, 0.47, [(0.52, 0.30), (0.80, 0.30)], 0.11),
    "victory": (0.46, 0.86, 0.50, [(0.36, 0.33), (0.66, 0.33)], 0.11),
}

# 소품(잔디 뚜껑·굴)이 함께 있는 포즈: 마멋 몸 가운데와 반지름(높이 비율)
PROPS = {
    # 작은/큰 각각: 몸 타원(cx, cy, rx, ry), 안쪽 비율, 세로 기준선(구멍 테두리), 배율(sx, sy)
    # 줄일 때는 몸 전체가 안쪽 영역에 들어가게 타원을 크게 잡는다(테두리 고리가 늘어나므로).
    "alarmed": {
        "small": ((0.37, 0.40, 0.36, 0.60), 0.62, 0.66, (0.95, 0.76)),
        "large": ((0.37, 0.42, 0.30, 0.42), 0.55, 0.68, (1.30, 1.06)),
    },
    "hiding": {
        "small": ((0.67, 0.80, 0.24, 0.40), 0.62, 0.95, (0.86, 0.84)),
        "large": ((0.67, 0.80, 0.21, 0.34), 0.55, 0.95, (1.40, 1.10)),
    },
    "sleeping": {
        "small": ((0.57, 0.64, 0.44, 0.50), 0.72, 0.90, (0.86, 0.82)),
        "large": ((0.57, 0.64, 0.33, 0.30), 0.55, 0.86, (1.30, 1.18)),
    },
}


def _fur_layer(img: Image.Image) -> tuple[np.ndarray, np.ndarray]:
    """굴 속 마멋만 털 색으로 분리. (마멋 마스크, 마멋 자리를 메운 배경) 반환."""
    arr = np.array(img).astype(float)
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    fur = (r > 205) & (g > 150) & (b < 190) & (arr[..., 3] > 200)
    lab, n = ndimage.label(fur)
    sizes = ndimage.sum(fur, lab, range(1, n + 1))
    m = lab == (int(np.argmax(sizes)) + 1)
    m = ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=3))
    m = ndimage.binary_dilation(m, iterations=5)  # 외곽선까지
    # 마멋 자리를 주변 색으로 메운다(정규화 블러 반복)
    bg = arr.copy()
    known = (~m) & (arr[..., 3] > 200)
    filled = bg * known[..., None]
    wsum = known.astype(float)
    for sigma in (3, 6, 12, 24, 48):
        num = np.stack([ndimage.gaussian_filter(filled[..., c], sigma) for c in range(4)], -1)
        den = ndimage.gaussian_filter(wsum, sigma)
        est = num / np.maximum(den[..., None], 1e-6)
        need = m & (den > 1e-3)
        bg[need] = est[need]
        filled = np.where(need[..., None], est, filled)
        wsum = np.where(need, 1.0, wsum)
        m = m & ~need
    bg[..., 3] = arr[..., 3]
    bg = ndimage.gaussian_filter(bg, (1.0, 1.0, 0))  # 메운 자리 결 다듬기
    return m, bg


def small_sleeping(img: Image.Image) -> Image.Image:
    arr = np.array(img).astype(float)
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    fur = (r > 205) & (g > 150) & (b < 190) & (arr[..., 3] > 200)
    lab, _ = ndimage.label(fur)
    sizes = ndimage.sum(fur, lab, range(1, lab.max() + 1))
    m = lab == (int(np.argmax(sizes)) + 1)
    m = ndimage.binary_dilation(ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=3)), iterations=5)
    _, bg = _fur_layer(img)
    soft = np.clip(ndimage.gaussian_filter(m.astype(float), 1.0) * 1.6 - 0.3, 0, 1)
    layer = arr.copy()
    layer[..., 3] = soft * 255
    ys, xs = np.nonzero(m)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    body = Image.fromarray(layer.astype(np.uint8)).crop((x0, y0, x1 + 1, y1 + 1))
    nw, nh = int(body.width * 0.84), int(body.height * 0.78)
    body = body.resize((nw, nh), Image.LANCZOS)
    base = Image.fromarray(np.clip(bg, 0, 255).astype(np.uint8))
    cx = (x0 + x1) / 2 - 0.04 * img.width
    base.alpha_composite(body, (int(cx - nw / 2), int(y1 + 1 - nh)))
    return base


def make_small(img: Image.Image, pose: str) -> Image.Image:
    if pose == "sleeping":
        return small_sleeping(img)
    if pose in STANDING:
        chin, feet, cx, _, _ = STANDING[pose]
        return row_warp(
            img,
            [(0, 1), (chin - 0.02, 1), (chin + 0.02, 0.60), (feet - 0.02, 0.60), (feet + 0.02, 0.95), (1, 0.95)],
            [(0, 1.0), (chin + 0.08, 1.02), (chin + 0.30, 1.16), (1, 1.08)],
            cx=img.width * cx,
            smooth=0.01,
        )
    (cx, cy, rx, ry), inner, ay, (sx, sy) = PROPS[pose]["small"]
    return local_scale(img, cx, cy, rx, ry, sx, sy, inner=inner, ay=ay)


def make_large(img: Image.Image, pose: str) -> Image.Image:
    if pose in STANDING:
        chin, feet, cx, cheeks, cr = STANDING[pose]
        img = radial(img, [(x, y, cr, 0.42) for x, y in cheeks])
        return row_warp(
            img,
            [(0, 1.0), (chin, 1.0), (chin + 0.03, 1.06), (feet, 1.06), (feet + 0.01, 1.0), (1, 1.0)],
            [
                (0, 1.05),
                (chin * 0.5, 1.12),
                (chin * 0.85, 1.22),
                (chin + 0.03, 1.16),
                ((chin + feet) / 2 + 0.06, 1.42),
                (feet, 1.36),
                (1, 1.22),
            ],
            cx=img.width * cx,
        )
    (cx, cy, rx, ry), inner, ay, (sx, sy) = PROPS[pose]["large"]
    return local_scale(img, cx, cy, rx, ry, sx, sy, inner=inner, ay=ay)


def main() -> None:
    src = BUILD / "sheet"
    out = BUILD / "marmot"
    out.mkdir(parents=True, exist_ok=True)
    for pose in list(STANDING) + list(PROPS):
        img = Image.open(src / f"{pose}.png")
        img.save(out / f"medium_{pose}.png")
        make_small(img, pose).save(out / f"small_{pose}.png")
        make_large(img, pose).save(out / f"large_{pose}.png")
        print(pose)


if __name__ == "__main__":
    main()
