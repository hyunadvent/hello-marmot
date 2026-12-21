"""'헬로우 마멋' 로고: 시트의 '마멋 찾기' 제목처럼 굵은 외곽선 + 입체 + 잔디 녹색/나무 갈색 글자 + 클로버.

'헬로우' = 잔디 녹색(위에 잔디 잎), '마멋' = 나무 갈색(나뭇결). 글꼴 assets/fonts/Jua-Regular.ttf.
실행: python tools/art/logo.py
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

from common import ASSETS, save_multi, trim
from vec import OUTLINE, Canvas, clover, grass_tuft

FONT = ASSETS / "fonts" / "Jua-Regular.ttf"
SIZE = 300  # 글자 크기(px)


def word_mask(text: str, size: int) -> Image.Image:
    f = ImageFont.truetype(str(FONT), size)
    l, t, r, b = f.getbbox(text)
    im = Image.new("L", (r - l + 40, b - t + 40), 0)
    ImageDraw.Draw(im).text((20 - l, 20 - t), text, font=f, fill=255)
    return im


def dilate(m: Image.Image, r: int) -> Image.Image:
    return m.filter(ImageFilter.MaxFilter(r * 2 + 1)) if r < 12 else _big_dilate(m, r)


def _big_dilate(m: Image.Image, r: int) -> Image.Image:
    out = m
    while r > 0:
        step = min(r, 6)
        out = out.filter(ImageFilter.MaxFilter(step * 2 + 1))
        r -= step
    return out


def texture(kind: str, w: int, h: int) -> Image.Image:
    y = np.linspace(0, 1, h)[:, None]
    x = np.linspace(0, 1, w)[None, :]
    if kind == "wood":
        top, bot = np.array([222, 160, 98]), np.array([176, 112, 60])
        base = top + (bot - top) * y[..., None]
        grain = np.sin((y * 34 + 0.35 * np.sin(x * 9) + 0.12 * np.sin(x * 23)) * math.pi * 2)
        base = base - (grain > 0.82)[..., None] * np.array([34, 26, 18])
        base = base + (grain < -0.9)[..., None] * np.array([14, 12, 8])
    else:
        top, bot = np.array([178, 222, 112]), np.array([104, 168, 56])
        base = top + (bot - top) * (y ** 0.8)[..., None]
    base = np.broadcast_to(base, (h, w, 3))
    return Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB")


def render_word(text: str, kind: str) -> Image.Image:
    m = word_mask(text, SIZE)
    pad = 60
    W, H = m.width + pad * 2, m.height + pad * 2
    mask = Image.new("L", (W, H), 0)
    mask.paste(m, (pad, pad))
    ol = 18  # 외곽선 두께
    depth = 16  # 입체 두께
    out = Image.new("RGBA", (W, H + depth), (0, 0, 0, 0))
    thick = dilate(mask, ol)
    dark = (70, 42, 22, 255)
    for d in range(depth, 0, -2):
        layer = Image.new("RGBA", (W, H + depth), dark)
        shifted = Image.new("L", (W, H + depth), 0)
        shifted.paste(thick, (0, d))
        out.paste(layer, (0, 0), shifted)
    o = Image.new("RGBA", (W, H + depth), OUTLINE + (255,))
    m2 = Image.new("L", (W, H + depth), 0)
    m2.paste(thick, (0, 0))
    out.paste(o, (0, 0), m2)
    # 글자 면(옆면 진한 띠 → 앞면 텍스처)
    side_col = (150, 92, 48) if kind == "wood" else (82, 140, 44)
    inner = dilate(mask, 4)
    sm = Image.new("L", (W, H + depth), 0)
    sm.paste(inner, (0, 6))
    out.paste(Image.new("RGBA", (W, H + depth), side_col + (255,)), (0, 0), sm)
    tex = texture(kind, W, H).convert("RGBA")
    fm = Image.new("L", (W, H + depth), 0)
    fm.paste(inner, (0, 0))
    full_tex = Image.new("RGBA", (W, H + depth))
    full_tex.paste(tex, (0, 0))
    out.paste(full_tex, (0, 0), fm)
    # 윗면 하이라이트(글자 안쪽 위 가장자리)
    hl = ImageChops.subtract(inner, ImageChops.offset(inner, 0, 10))
    hm = Image.new("L", (W, H + depth), 0)
    hm.paste(hl.filter(ImageFilter.GaussianBlur(2)), (0, 0))
    hcol = (255, 226, 176) if kind == "wood" else (214, 240, 160)
    out.paste(Image.new("RGBA", (W, H + depth), hcol + (255,)), (0, 0), hm.point(lambda v: int(v * 0.8)))
    return out, inner


def add_tufts(img: Image.Image, mask: Image.Image, n: int) -> None:
    """초록 글자 윗부분 곳곳에 잔디 잎(시트 '찾기' 글자처럼)."""
    a = np.array(mask) > 128
    cols = np.nonzero(a.any(0))[0]
    if len(cols) == 0:
        return
    c = Canvas(img.width / 4, img.height / 4, 4.0, 4)  # 1단위 = 4px
    xs = np.linspace(cols[0] + 40, cols[-1] - 40, n)
    for i, x in enumerate(xs):
        x = int(x)
        ys = np.nonzero(a[:, x])[0]
        if len(ys) == 0:
            continue
        top = ys[0]
        grass_tuft(c, x / 4, (top + 14) / 4, 12, (-12 if i % 2 else 12), 1.6, n=3)
    img.alpha_composite(c.result().resize(img.size, Image.LANCZOS))


def main() -> None:
    hello, hm = render_word("헬로우", "grass")
    add_tufts(hello, hm, 5)
    marmot, _ = render_word("마멋", "wood")
    hello, marmot = trim(hello, 0), trim(marmot, 0)
    gap = 40
    W = hello.width + marmot.width + gap
    H = max(hello.height, marmot.height)
    logo = Image.new("RGBA", (W + 420, H + 180), (0, 0, 0, 0))
    ox, oy = 210, 90
    logo.alpha_composite(hello, (ox, oy + (H - hello.height)))
    logo.alpha_composite(marmot, (ox + hello.width + gap, oy + (H - marmot.height) + 6))
    # 클로버 장식(시트 제목처럼 양쪽 + 위)
    c = Canvas(logo.width / 4, logo.height / 4, 4.0, 4)
    U, V = logo.width / 4, logo.height / 4
    clover(c, 26, V * 0.52, 19, -20, True, 2.4)
    clover(c, U - 30, V * 0.30, 16, 25, True, 2.2)
    clover(c, U - 46, V - 26, 9, 10, False, 1.8)
    clover(c, 62, 22, 8, 40, False, 1.6)
    logo.alpha_composite(c.result().resize(logo.size, Image.LANCZOS))
    logo = trim(logo, 8)
    save_multi(logo, "ui/logo", 110)
    print("로고", logo.size)


if __name__ == "__main__":
    main()
