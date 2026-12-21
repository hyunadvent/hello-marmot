"""웹 파비콘·앱 아이콘(web/favicon.png, web/icons/*) 만들기.

구멍에서 고개를 내민 마멋(peek_medium_happy)을 연두 바탕 둥근 사각형에 앉힌다.
16~32px 파비콘은 작아서 얼굴만 크게 잘라 쓴다.
실행: python tools/art/web_icons.py
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "tools" / "art" / "hires" / "marmot" / "peek_medium_happy.png"
WEB = ROOT / "web"

GRASS_LIGHT = (0xC9, 0xD6, 0x8B)  # Wood.meadowColor
GRASS = (0x8B, 0xC3, 0x4A)  # Palette.grass
OUTLINE = (0x5C, 0x3A, 0x21)  # Palette.outline


def _bg(size: int, radius_ratio: float) -> Image.Image:
    """위는 밝고 아래는 진한 연두 세로 그라데이션 + 둥근 모서리(radius_ratio=0이면 꽉 찬 사각형)."""
    grad = Image.new("RGBA", (size, size))
    d = ImageDraw.Draw(grad)
    for y in range(size):
        t = y / max(1, size - 1)
        c = tuple(round(a + (b - a) * t) for a, b in zip(GRASS_LIGHT, GRASS))
        d.line([(0, y), (size, y)], fill=(*c, 255))
    if radius_ratio <= 0:
        return grad
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, size * 4 - 1, size * 4 - 1], radius=round(size * 4 * radius_ratio), fill=255
    )
    mask = mask.resize((size, size), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(grad, (0, 0), mask)
    return out


def _fit(src: Image.Image, box: int) -> Image.Image:
    w, h = src.size
    s = box / max(w, h)
    return src.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)


def icon(size: int, *, content: float, radius: float, face_only: bool = False) -> Image.Image:
    """[content] = 그림이 차지하는 비율(마스커블은 안전 영역 때문에 작게)."""
    src = Image.open(SRC).convert("RGBA")
    if face_only:
        src = src.crop((78, 100, 312, 334))  # 머리와 귀
    else:
        src = src.crop(src.getbbox())
    bg = _bg(size, radius)
    art = _fit(src, round(size * content))
    x = (size - art.width) // 2
    y = (size - art.height) // 2 + (round(size * 0.03) if not face_only else 0)
    bg.alpha_composite(art, (x, y))
    return bg


def main() -> None:
    (WEB / "icons").mkdir(parents=True, exist_ok=True)
    # 파비콘: 32px 얼굴(브라우저가 16px로 줄여도 알아보게).
    icon(32, content=0.9, radius=0.22, face_only=True).save(WEB / "favicon.png", optimize=True)
    icon(64, content=0.9, radius=0.22, face_only=True).save(WEB / "icons" / "favicon-64.png", optimize=True)
    # 일반 아이콘(둥근 사각형), iOS 홈 화면(꽉 찬 사각형, iOS가 알아서 둥글게 깎음).
    for s in (192, 512):
        icon(s, content=0.86, radius=0.2).save(WEB / "icons" / f"Icon-{s}.png", optimize=True)
        # 마스커블: 바깥 20%가 잘릴 수 있어 그림을 안쪽 60%에 둔다.
        icon(s, content=0.62, radius=0).save(WEB / "icons" / f"Icon-maskable-{s}.png", optimize=True)
    icon(180, content=0.84, radius=0).save(WEB / "icons" / "apple-touch-icon.png", optimize=True)
    print("웹 아이콘 저장:", WEB)


if __name__ == "__main__":
    main()
