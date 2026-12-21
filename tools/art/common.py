"""아트 도구 공용 함수. 색은 lib/app/palette.dart와 같다."""
from __future__ import annotations

import os
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
SHEET = ROOT / "docs" / "reference" / "design.png"
ASSETS = ROOT / "assets"
IMG = ASSETS / "images"
BUILD = ROOT / "tools" / "art" / "build"  # 중간 결과(커밋 안 함, 다시 만들 수 있음)
HIRES = ROOT / "tools" / "art" / "hires"  # 최종 고해상도 원본(커밋함)


def hexrgb(h: int) -> tuple[int, int, int]:
    return ((h >> 16) & 255, (h >> 8) & 255, h & 255)


# palette.dart 와 같은 값
P = {
    "cream": hexrgb(0xFBF5E8),
    "creamDeep": hexrgb(0xF3EAD6),
    "gridLine": hexrgb(0xEDE3CC),
    "outline": hexrgb(0x5C3A21),
    "fur": hexrgb(0xD8A56A),
    "furShade": hexrgb(0xC08A4E),
    "belly": hexrgb(0xF4DDB0),
    "cheek": hexrgb(0xF2A3A0),
    "grassLight": hexrgb(0xA6D46B),
    "grass": hexrgb(0x8BC34A),
    "grassDark": hexrgb(0x5E9A35),
    "dirtLight": hexrgb(0xB98A5E),
    "dirt": hexrgb(0x9A6A43),
    "dirtDark": hexrgb(0x6E4A2E),
    "clover": hexrgb(0x6DBE5A),
    "riceCracker": hexrgb(0xE9C07A),
    "riceCrackerDeep": hexrgb(0xCF9C4C),
    "heart": hexrgb(0xE0604F),
    "alarm": hexrgb(0xE8833A),
    "textSub": hexrgb(0x8A6A4E),
}

# 시트에서 직접 뽑은 마멋 색(시트와 똑같이 보이도록 벡터 그림에도 이 값을 쓴다)
SHEET_FUR = (234, 188, 128)
SHEET_FUR_SHADE = (214, 160, 100)
SHEET_BELLY = (246, 216, 170)
SHEET_OUTLINE = (112, 66, 34)


def rgba(name_or_rgb, a: int = 255):
    c = P[name_or_rgb] if isinstance(name_or_rgb, str) else name_or_rgb
    return (c[0], c[1], c[2], a)


def load_sheet() -> Image.Image:
    return Image.open(SHEET).convert("RGBA")


def foreground_mask(rgb: np.ndarray) -> np.ndarray:
    """시트 바탕(크림·격자·회색 그림자)이 아닌 픽셀."""
    r, g, b = rgb[..., 0].astype(int), rgb[..., 1].astype(int), rgb[..., 2].astype(int)
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    return (lum < 175) | ((mx - mn) > 52)


def cutout(img: Image.Image, box, keep_min_ratio: float = 0.0, pad: int = 6) -> Image.Image:
    """box 안의 가장 큰 덩어리(+ 비율 이상 덩어리)를 배경 없이 오린다."""
    crop = img.crop(box)
    arr = np.array(crop)
    fg = foreground_mask(arr[..., :3])
    fg = ndimage.binary_closing(fg, iterations=2)
    filled = ndimage.binary_fill_holes(fg)
    lab, n = ndimage.label(filled)
    sizes = ndimage.sum(filled, lab, range(1, n + 1))
    big = int(np.argmax(sizes)) + 1
    keep = lab == big
    if keep_min_ratio > 0:
        for i, s in enumerate(sizes, start=1):
            if s >= sizes[big - 1] * keep_min_ratio:
                keep |= lab == i
    # 외곽 안티앨리어싱: 1px 부드럽게
    alpha = ndimage.gaussian_filter(keep.astype(float), 0.7)
    alpha = np.clip((alpha - 0.15) / 0.7, 0, 1)
    arr[..., 3] = (alpha * 255).astype(np.uint8)
    out = Image.fromarray(arr)
    return trim(out, pad)


def trim(img: Image.Image, pad: int = 6) -> Image.Image:
    bbox = img.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    if not bbox:
        return img
    l, t, r, b = bbox
    l, t = max(0, l - pad), max(0, t - pad)
    r, b = min(img.width, r + pad), min(img.height, b + pad)
    return img.crop((l, t, r, b))


def fit_canvas(img: Image.Image, w: int, h: int, anchor: str = "bottom") -> Image.Image:
    """비율 유지하며 w×h 투명 캔버스에 넣는다(바닥 맞춤)."""
    s = min(w / img.width, h / img.height)
    nw, nh = max(1, round(img.width * s)), max(1, round(img.height * s))
    r = img.resize((nw, nh), Image.LANCZOS)
    c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    x = (w - nw) // 2
    y = h - nh if anchor == "bottom" else (h - nh) // 2
    c.alpha_composite(r, (x, y))
    return c


def save_multi(img: Image.Image, rel: str, base_h: int) -> None:
    """Flutter 해상도 변형: 1x = base_h 높이, 2.0x, 3.0x 폴더. 고해상도 원본은 tools/art/hires."""
    hi = HIRES / f"{rel}.png"
    hi.parent.mkdir(parents=True, exist_ok=True)
    img.save(hi, optimize=True)
    for scale, sub in ((1, ""), (2, "2.0x"), (3, "3.0x")):
        h = base_h * scale
        w = max(1, round(img.width * h / img.height))
        r = img.resize((w, h), Image.LANCZOS) if h < img.height else img
        rel_path = Path(rel)
        target = IMG / rel_path.parent / sub / f"{rel_path.name}.png" if sub else IMG / f"{rel}.png"
        target.parent.mkdir(parents=True, exist_ok=True)
        r.save(target, optimize=True)


def env_flag(name: str) -> bool:
    return os.environ.get(name, "") not in ("", "0")
