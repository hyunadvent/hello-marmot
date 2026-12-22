"""먹은 마멋 움직임 프레임(fed_<덩치>_<프레임>): 그림 AI가 그린 시트를 오려 덩치별로 만든다.

원본: tools/art/source/fed_frames_sheet.webp (투명 배경, 6열×5줄, 칸 아래에 이름 글자).
- 칸마다 마멋(+반짝이)만 오리고 이름 글자는 버린다.
- 배(밝은 크림색 덩어리) 가운데를 가로 기준, 발(그림 맨 아래)을 바닥 기준으로 맞춰
  프레임을 바꿔도 몸이 튀지 않게 한다.
- 작은 = 조금 작게 + 베이지, 큰 = 옆으로 퉁퉁 + 진갈색(tint_sizes와 같은 색).
- 배에 무게 숫자(1·2·3)를 모든 프레임에 쓴다(fed_marmots와 같은 글꼴·크기 비율).
실행: python tools/art/fed_frames.py
"""
from __future__ import annotations

from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image
from scipy import ndimage

from common import BUILD, ROOT, save_multi
from fed_marmots import FED_H, NUM, SIZES, _number
from tint_sizes import TINT, tint

SHEET = ROOT / "tools/art/source/fed_frames_sheet.webp"

# 시트 배치(줄 단위, 왼쪽부터). 이름은 시트 글자와 같다(fed_ 접두어 뺌).
GRID = [
    ["cheer0", "cheer1", "place", "idle0", "idle1", "blink"],
    ["m_reach", "m_lift", "m_bite", "m_chew0", "m_chew1", "m_crumb"],
    ["m_yum", "l_tall", "l_shade", "l_left", "l_left2", "l_right"],
    ["l_right2", "r_crouch", "r_sit", "r_flop", "r_lie0", "r_lie1"],
    ["r_rollL", "r_rollR", "r_kick", "r_side0", "r_side1"],
]
FRAMES = [f for row in GRID for f in row]

COL_X0, COL_W = 0, 2000 / 6
# 줄마다 그림이 있는 세로 구간(이름 글자 줄은 뺀다)
ROW_Y = [(60, 458), (495, 840), (875, 1222), (1262, 1602), (1645, 1950)]

SIDE = 400  # 원본 시트 픽셀 기준 정사각 한 변(중간 덩치 서 있는 키 ≈ 290)
FOOT = 0.985  # 발바닥 줄(한 변 비율), 기존 fed 그림과 같다
# 덩치별 (가로 배율, 세로 배율)
SHAPE = {"small": (0.84, 0.84), "medium": (1.0, 1.0), "large": (1.16, 1.03)}


def _cells() -> dict[str, Image.Image]:
    with Image.open(SHEET) as im:
        sheet = im.convert("RGBA")
    out = {}
    for r, row in enumerate(GRID):
        y0, y1 = ROW_Y[r]
        for c, name in enumerate(row):
            x0 = int(COL_X0 + c * COL_W)
            x1 = int(COL_X0 + (c + 1) * COL_W)
            out[name] = sheet.crop((x0, y0, x1, y1))
    return out


def _belly_mask(img: Image.Image) -> np.ndarray:
    a = np.asarray(img).astype(int)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    return (r > 238) & (g > 198) & (g < 228) & (b > 140) & (b < 185) & (al > 200)


def _belly(img: Image.Image) -> tuple[float, float]:
    """가장 큰 크림색 덩어리(배)의 가운데. 입 주변·쌀과자보다 크다."""
    m = _belly_mask(img)
    lab, k = ndimage.label(m)
    if k == 0:
        a = np.asarray(img)[..., 3] > 128
        ys, xs = np.nonzero(a)
        return float(xs.mean()), float(ys.mean())
    sizes = ndimage.sum(m, lab, range(1, k + 1))
    ys, xs = np.nonzero(lab == int(np.argmax(sizes)) + 1)
    return float(xs.mean()), float(ys.mean())


def _main_bbox(img: Image.Image) -> tuple[int, int, int, int]:
    """반짝이를 뺀 몸 덩어리의 bbox."""
    a = np.asarray(img)[..., 3] > 60
    lab, k = ndimage.label(a)
    sizes = ndimage.sum(a, lab, range(1, k + 1))
    ys, xs = np.nonzero(lab == int(np.argmax(sizes)) + 1)
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def _place(cell: Image.Image) -> tuple[Image.Image, tuple[float, float]]:
    """정사각 캔버스에 배 가운데 = 가로 가운데, 몸 맨 아래 = 발바닥 줄로 놓는다."""
    bx, by = _belly(cell)
    _, _, _, bottom = _main_bbox(cell)
    ox = SIDE / 2 - bx
    # 큰 덩치로 옆으로 늘려도 캔버스 밖으로 안 나가게(누운 프레임은 배가 한쪽으로 치우침)
    xs = np.nonzero((np.asarray(cell)[..., 3] > 20).any(0))[0]
    half = (SIDE / 2 - 4) / max(sx for sx, _ in SHAPE.values())
    lo, hi = SIDE / 2 - half, SIDE / 2 + half
    ox = min(max(ox, lo - xs.min()), hi - xs.max())
    oy = SIDE * FOOT - bottom
    sq = Image.new("RGBA", (SIDE, SIDE), (0, 0, 0, 0))
    sq.alpha_composite(cell, (int(round(ox)), int(round(oy))))
    return sq, (bx + round(ox), by + round(oy))


def _shape(img: Image.Image, size: str, belly: tuple[float, float]) -> tuple[Image.Image, tuple[float, float]]:
    """바닥 가운데를 기준으로 덩치 배율을 건다."""
    sx, sy = SHAPE[size]
    if (sx, sy) == (1.0, 1.0):
        return img, belly
    w, h = round(SIDE * sx), round(SIDE * sy)
    big = img.resize((w, h), Image.LANCZOS)
    fx, fy = SIDE / 2, SIDE * FOOT
    out = Image.new("RGBA", (SIDE, SIDE), (0, 0, 0, 0))
    dx, dy = round(fx - fx * sx), round(fy - fy * sy)
    out.paste(big, (dx, dy), big)
    bx, by = belly
    return out, (dx + bx * sx, dy + by * sy)


def frame(cell: Image.Image, size: str, n: int, name: str = "") -> Image.Image:
    sq, belly = _place(cell)
    sq, (bx, by) = _shape(sq, size, belly)
    if size in TINT:
        sq = tint(sq, size)
    if name == "r_side1":  # 배가 안 보이는 엎드린 자세: 얼굴 대신 몸통 가운데에 쓴다
        x0, y0, x1, y1 = _main_bbox(sq)
        bx, by = x0 + (x1 - x0) * 0.44, y0 + (y1 - y0) * 0.56
    _number(sq, n, bx, by, int(SIDE * NUM[n]))
    return sq


def _bake(i: int) -> None:
    cells, s = _cells(), SIZES[i]
    check = Image.new("RGB", (1200, 1000), (122, 170, 92))
    for j, name in enumerate(FRAMES):
        im = frame(cells[name], s, i + 1, name)
        save_multi(im, f"marmot/fed_{s}_{name}", FED_H)
        im = im.resize((200, 200), Image.LANCZOS)
        check.paste(im, (j % 6 * 200, j // 6 * 200), im)
    BUILD.mkdir(parents=True, exist_ok=True)
    check.save(BUILD / f"check_fed_{s}.png")


def main() -> None:
    with ProcessPoolExecutor(3) as ex:
        list(ex.map(_bake, range(len(SIZES))))
    print(f"fed 프레임 완료({len(FRAMES)}장 × {len(SIZES)}덩치)")


if __name__ == "__main__":
    main()
