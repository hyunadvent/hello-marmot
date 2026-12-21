"""덩치 3종을 포즈마다 같은 축척·같은 캔버스로 맞춰 assets/images/marmot/ 에 내보낸다.

같은 MarmotSprite(height:) 로 그리면 작은 마멋은 실제로 작게, 큰 마멋은 넓게 보인다.
칸 안에 쓰는 '구멍에서 내민 얼굴'(peek_<size>_<mood>)도 여기서 만든다.
실행: python tools/art/assemble_marmots.py (먼저 marmots_sheet.py, extra_poses.py)
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image
from scipy import ndimage

from common import BUILD, save_multi, trim
from marmots_sheet import STANDING
from vec import DIRT, DIRT_D, DIRT_L, OUTLINE, Canvas, grass_tuft

SIZES = ("small", "medium", "large")
POSES = ("idle", "wave", "alarmed", "hiding", "victory", "sleeping", "eating", "fleeing")
SPRITE_H = 160  # 1x 논리 높이(2.0x·3.0x 폴더에 320·480px)
PEEK_H = 64  # 칸 얼굴 1x 높이


def load(size, pose):
    return Image.open(BUILD / "marmot" / f"{size}_{pose}.png").convert("RGBA")


def unify(imgs: dict[str, Image.Image], pose: str) -> dict[str, Image.Image]:
    # 시트 원본(중간)의 몸 가운데가 캔버스 가운데에 오게
    if pose in STANDING or pose == "eating":
        cx = STANDING["idle" if pose == "eating" else pose][2]
        m = imgs["medium"]
        extra = int(abs(m.width - 2 * cx * m.width))
        c = Image.new("RGBA", (m.width + extra, m.height), (0, 0, 0, 0))
        c.alpha_composite(m, (extra if cx > 0.5 else 0, 0))
        imgs = dict(imgs, medium=c)
    W = max(i.width for i in imgs.values())
    H = max(i.height for i in imgs.values())
    out = {}
    for s, im in imgs.items():
        c = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        c.alpha_composite(im, ((W - im.width) // 2, H - im.height))
        out[s] = c
    return out


# ---------------------------------------------------------------- 칸 얼굴


def fur_only(img: Image.Image, grow: int = 3) -> Image.Image:
    """소품(잔디 뚜껑) 옆의 마멋만 남긴다: 털 색 덩어리 + 외곽선 두께만큼."""
    a = np.array(img).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    fur = (r > 175) & (g > 120) & (b < 200) & (r - b > 45) & (a[..., 3] > 200)
    lab, n = ndimage.label(fur)
    sizes = ndimage.sum(fur, lab, range(1, n + 1))
    m = lab == int(np.argmax(sizes)) + 1
    m = ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=4))
    m = ndimage.binary_dilation(m, iterations=grow)
    soft = np.clip(ndimage.gaussian_filter(m.astype(float), 0.8) * 1.5 - 0.25, 0, 1)
    a[..., 3] = np.minimum(a[..., 3], soft * 255)
    return Image.fromarray(a.astype(np.uint8))


def head_crop(size: str, mood: str) -> Image.Image:
    if mood in ("calm", "eating", "happy"):
        pose = {"calm": "idle", "eating": "eating", "happy": "victory"}[mood]
        im = trim(load(size, pose), 0)
        med = trim(load("medium", pose), 0)
        chin = STANDING["victory" if pose == "victory" else "idle"][0]
        # 머리는 덩치 변형에서 세로 배율 1 → 위에서부터 같은 픽셀 길이로 자른다
        cut = int(med.height * (chin + 0.14))
        return trim(im.crop((0, 0, im.width, min(cut, im.height))), 0)
    # 깜짝: 발견 포즈에서 마멋만 떼어 구멍 테두리 위쪽
    im = fur_only(load(size, "alarmed"))
    im = im.crop((0, 0, im.width, int(im.height * 0.66)))
    return trim(im, 0)


def peek(size: str, mood: str) -> Image.Image:
    """흙구멍에서 상반신을 내민 마멋(정사각). 칸 그림 위에 그대로 얹는다."""
    U = 100  # 단위 캔버스
    c = Canvas(U, U, 4.0, 4)
    hx, hy, hrx, hry = 50, 80, 40, 12
    # 구멍 안쪽(뒤)
    c.ellipse(hx, hy, hrx, hry, DIRT_D, OUTLINE, 2.2)
    c.ellipse(hx, hy + 2.2, hrx - 6, hry - 4, (74, 48, 30), None)
    head = head_crop(size, mood)
    scale_w = {"small": 0.62, "medium": 0.70, "large": 0.80}[size]
    if mood == "alarmed":
        scale_w += 0.06
    if mood == "happy":
        scale_w += 0.10
    tw = U * scale_w
    th = tw * head.height / head.width
    th_max = 78.0
    if th > th_max:
        tw *= th_max / th
        th = th_max
    k = c.k
    hp = head.resize((int(tw * k), int(th * k)), Image.LANCZOS)
    top = hy + 4 - th
    # 구멍 앞 테두리 아래로 나온 몸은 지운다
    ha = np.array(hp).astype(float)
    yy, xx = np.mgrid[0:ha.shape[0], 0:ha.shape[1]].astype(float)
    X = (xx / k + (50 - tw / 2) - hx) / (hrx - 1.5)
    Y = (yy / k + top - hy) / (hry - 1.5)
    keep = (yy / k + top < hy) | (X * X + Y * Y < 1)
    ha[..., 3] *= keep
    c.img.alpha_composite(Image.fromarray(ha.astype(np.uint8)), (int((50 - tw / 2) * k), int(top * k)))
    # 앞 테두리: 구멍 아래쪽 반을 덮는 흙 둔덕 + 잔디 잎
    front = [(hx + hrx * math.cos(math.radians(i)), hy + hry * math.sin(math.radians(i))) for i in range(0, 181, 6)]
    lower = [(hx + (hrx + 3) * math.cos(math.radians(i)), hy + 3 + (hry + 4) * math.sin(math.radians(i))) for i in range(180, -1, -6)]
    c.poly(front + lower, DIRT, OUTLINE, 2.2)
    c.arc(hx, hy + 2.0, hrx - 1, hry + 1, 25, 155, DIRT_L, 1.8)
    for gx, gy, sc, ln in ((hx - hrx + 1, hy + 3, 9, -15), (hx - 15, hy + hry + 2, 8, -5), (hx + 13, hy + hry + 2.5, 8.5, 8), (hx + hrx - 2, hy + 3, 9, 15)):
        grass_tuft(c, gx, gy, sc, ln, 1.0)
    return c.result(scale=1.0)


def main() -> None:
    for pose in POSES:
        imgs = unify({s: load(s, pose) for s in SIZES}, pose)
        for s, im in imgs.items():
            save_multi(im, f"marmot/{s}_{pose}", SPRITE_H)
        print(pose, imgs["medium"].size)
    for s in SIZES:
        walk = unify({str(k): load(s, f"walk_{k}") for k in range(4)}, "walk")
        for k, im in walk.items():
            save_multi(im, f"marmot/walk_{s}_{k}", SPRITE_H)
        for mood in ("calm", "alarmed", "happy", "eating"):
            save_multi(peek(s, mood), f"marmot/peek_{s}_{mood}", PEEK_H)
    print("peek, walk 완료")


if __name__ == "__main__":
    main()
