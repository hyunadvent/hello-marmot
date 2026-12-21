"""쌀과자를 받은 마멋(fed_<size>): 칸 위에 얹는 그림 + 판 위 '남은 마멋' 아이콘.

잔디·구멍 없이 마멋만. 쥔 쌀과자 개수 = 무게라서 그림만 보고 덩치를 안다.
- 작은(1): 한 손에 1개
- 중간(2): 양손에 1개씩
- 큰(3): 양손 + 입에 1개
배에는 무게 숫자(1·2·3)를 크게 써서 한눈에 알아보게 한다.
실행: python tools/art/fed_marmots.py (assemble_marmots.py 다음. 색 바꾸기를 여기서 직접 한다)
"""
from __future__ import annotations

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

from common import ASSETS, HIRES, save_multi
from extra_poses import find_face
from tint_sizes import TINT, tint
from vec import OUTLINE, Canvas, rice_cracker

SIZES = ("small", "medium", "large")
FED_H = 64  # 1x 정사각 한 변(칸과 같음)


def _load(size: str) -> Image.Image:
    with Image.open(HIRES / "marmot" / f"{size}_victory.png") as im:
        img = im.convert("RGBA")
    return tint(img, size) if size in TINT else img


def _paws(img: Image.Image) -> list[tuple[float, float]]:
    """만세 포즈에서 양손(위쪽 좌우 끝 덩어리)의 가운데."""
    a = np.array(img)[..., 3] > 128
    h, w = a.shape
    ys, xs = np.nonzero(a)
    top = ys.min()
    out = []
    for side in (-1, 1):
        # 몸 가운데에서 먼 쪽 위 35% 안의 픽셀 중 가장 바깥쪽 덩어리
        cx = xs.mean()
        band = a.copy()
        band[int(top + (h - top) * 0.40):] = False
        if side < 0:
            band[:, int(cx - w * 0.18):] = False
        else:
            band[:, :int(cx + w * 0.18)] = False
        lab, n = ndimage.label(band)
        if n == 0:
            raise RuntimeError("손을 못 찾음")
        sizes = ndimage.sum(band, lab, range(1, n + 1))
        m = lab == int(np.argmax(sizes)) + 1
        py, px = np.nonzero(m)
        # 손끝(가장 바깥·위) 쪽으로 치우친 가운데
        ext = px.min() if side < 0 else px.max()
        sel = np.abs(px - ext) < w * 0.07
        out.append((float(px[sel].mean()), float(py[sel].mean())))
    return out


def _mouth(img: Image.Image) -> tuple[float, float]:
    """벌린 입 가운데: 코 바로 아래(눈 사이 거리로 잰다)."""
    eyes, (nx, ny), _ = find_face(img)
    d = abs(eyes[1][0] - eyes[0][0])
    return nx, ny + d * 0.55


FONT = ASSETS / "fonts" / "Jua-Regular.ttf"


def _belly(img: Image.Image) -> tuple[float, float, float]:
    """배(밝은 크림색 덩어리)의 가운데와 세로 반지름."""
    arr = np.array(img).astype(int)
    r, g, b, al = arr[..., 0], arr[..., 1], arr[..., 2], arr[..., 3]
    h = arr.shape[0]
    m = (r > 225) & (g > 195) & (b > 140) & (al > 200)
    m[: int(h * 0.45)] = False  # 얼굴(입 주변 크림색) 빼고 아래쪽만
    lab, k = ndimage.label(m)
    sizes = ndimage.sum(m, lab, range(1, k + 1))
    ys, xs = np.nonzero(lab == int(np.argmax(sizes)) + 1)
    return float(xs.mean()), float(ys.mean()), float(ys.max() - ys.min()) / 2


def _number(img: Image.Image, n: int, cx: float, cy: float, size: int) -> None:
    """배에 무게 숫자: 진한 갈색 글자 + 크림 테두리."""
    f = ImageFont.truetype(str(FONT), size)
    d = ImageDraw.Draw(img)
    d.text((cx, cy), str(n), font=f, anchor="mm", fill=OUTLINE + (255,),
           stroke_width=max(3, size // 8), stroke_fill=(255, 248, 232, 255))


def _body(size: str, n: int) -> tuple[Image.Image, tuple[float, float, float]]:
    """숫자 쓰기 전 몸(쌀과자 쥔 그림)과 그 그림 좌표의 배 (x, y, 세로 반지름)."""
    base = _load(size)
    with Image.open(HIRES / "marmot" / f"{size}_victory.png") as im:
        raw = im.convert("RGBA")
    paws = _paws(raw)
    mouth = _mouth(raw)
    belly = _belly(raw)
    W, H = base.size
    c = Canvas(W, H, 1.0, 2)
    c.img.alpha_composite(base.resize(c.img.size, Image.LANCZOS))
    ref = max(W, H)
    r = ref * 0.10
    lw = max(2.0, ref * 0.008)
    # 손: 1개면 오른손만(보는 사람 기준 오른쪽)
    hands = [paws[1]] if n == 1 else paws
    for px, py in hands:
        rice_cracker(c, px, py - r * 0.35, r, width=lw)
    if n >= 3:
        mx, my = mouth
        rice_cracker(c, mx, my + r * 0.15, r * 0.80, bite=True, width=lw)
    out = c.result(scale=1.0) if hasattr(c, "result") else c.img
    # 손가락이 쌀과자 앞에 오도록 손 부분만 원본을 다시 얹는다
    big = base.resize(out.size, Image.LANCZOS)
    s = out.width / W
    ba = np.array(big).astype(float)
    yy, xx = np.mgrid[0:out.height, 0:out.width].astype(float)
    keep = np.zeros(out.size[::-1], bool)
    for px, py in hands:
        # 손 아래쪽 반(손바닥·손가락 끝)만
        d = ((xx / s - px) / (r * 0.55)) ** 2 + ((yy / s - (py + r * 0.15)) / (r * 0.45)) ** 2
        keep |= (d < 1) & (yy / s > py - r * 0.05)
    ba[..., 3] *= keep
    out.alpha_composite(Image.fromarray(ba.astype(np.uint8)))
    bx, by, bry = belly
    return out, (bx * s, by * s, bry * s)


def _square(out: Image.Image) -> Image.Image:
    """정사각 캔버스(바닥 가운데)."""
    side = max(out.width, out.height)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.alpha_composite(out, ((side - out.width) // 2, side - out.height))
    return sq


def _num_px(out: Image.Image) -> int:
    # 덩치와 상관없이 같은 크기(작은 칸에서도 읽히게)
    return int(max(out.size) * 0.27)


def fed(size: str, n: int) -> Image.Image:
    out, (bx, by, bry) = _body(size, n)
    _number(out, n, bx, by - bry * 0.1, _num_px(out))
    return _square(out)


def fed_lie(size: str, n: int) -> Image.Image:
    """옆으로 벌렁 누운 마멋(머리가 왼쪽). 몸만 돌리고 배 숫자는 똑바로 다시 써서 덩치가 읽히게 한다."""
    out, (bx, by, bry) = _body(size, n)
    px = _num_px(out)
    w, h = out.size
    rot = out.rotate(90, resample=Image.BICUBIC, expand=True)
    # 시계 반대 90°: (x, y) → (y, w - x)
    nx, ny = by - bry * 0.1, w - bx
    # 투명 여백 잘라내고 숫자 좌표도 같이 옮긴다
    l, t, r, b = rot.getbbox()
    rot = rot.crop((l, t, r, b))
    nx, ny = nx - l, ny - t
    _number(rot, n, nx, ny, px)
    # 원래 그림과 같은 정사각 한 변에 바닥 가운데로(축척 유지)
    side = max(w, h)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.alpha_composite(rot, ((side - rot.width) // 2, side - rot.height - int(side * 0.04)))
    return sq


def main() -> None:
    for i, s in enumerate(SIZES):
        save_multi(fed(s, i + 1), f"marmot/fed_{s}", FED_H)
        save_multi(fed_lie(s, i + 1), f"marmot/fed_lie_{s}", FED_H)
    print("fed 완료")


if __name__ == "__main__":
    main()
