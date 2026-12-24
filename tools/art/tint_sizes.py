"""덩치별 털색 바꾸기: 작은 마멋은 더 베이지, 큰 마멋은 더 갈색으로.

실행: python tools/art/tint_sizes.py  (run_all.py 안에서도 돈다)
tools/art/hires/marmot 의 원본(색 바꾸기 전)을 읽어 assets/images/marmot 의 1x·2.0x·3.0x 를 다시 쓴다.
원본은 건드리지 않으므로 몇 번을 돌려도 결과가 같다.
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
HIRES = ROOT / "tools/art/hires/marmot"
IMG = ROOT / "assets/images/marmot"

# (채도 배수, 밝기 배수, 색상 이동, 밝은 쪽 끌어올림)
TINT = {
    "small": (0.68, 1.07, 0.010, 0.05),  # 연한 베이지
    "large": (1.35, 0.74, -0.018, 0.0),  # 진한 갈색
}


def _rgb_to_hsv(rgb: np.ndarray) -> np.ndarray:
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = rgb.max(-1)
    mn = rgb.min(-1)
    d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    rc = np.where(m, (mx - r) / np.where(m, d, 1), 0)
    gc = np.where(m, (mx - g) / np.where(m, d, 1), 0)
    bc = np.where(m, (mx - b) / np.where(m, d, 1), 0)
    h = np.where(r == mx, bc - gc, np.where(g == mx, 2.0 + rc - bc, 4.0 + gc - rc))
    h = np.where(m, (h / 6.0) % 1.0, 0)
    s = np.where(mx > 1e-6, d / np.where(mx > 1e-6, mx, 1), 0)
    return np.stack([h, s, mx], -1)


def _hsv_to_rgb(hsv: np.ndarray) -> np.ndarray:
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    i = np.floor(h * 6).astype(int) % 6
    f = h * 6 - np.floor(h * 6)
    p = v * (1 - s)
    q = v * (1 - s * f)
    t = v * (1 - s * (1 - f))
    out = np.zeros(hsv.shape)
    for k, (a, b, c) in enumerate(((v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q))):
        sel = i == k
        out[..., 0] = np.where(sel, a, out[..., 0])
        out[..., 1] = np.where(sel, b, out[..., 1])
        out[..., 2] = np.where(sel, c, out[..., 2])
    return out


def tint(img: Image.Image, kind: str) -> Image.Image:
    sat_k, val_k, hue_d, lift = TINT[kind]
    a = np.asarray(img.convert("RGBA")).astype(np.float64) / 255.0
    rgb, alpha = a[..., :3], a[..., 3:]
    hsv = _rgb_to_hsv(rgb)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    # 털·배 색(주황~황갈 계열)만: 분홍 볼·검은 눈·짙은 테두리는 거의 그대로 둔다.
    hue_w = np.clip(1 - np.abs(h - 0.085) / 0.075, 0, 1)
    val_w = np.clip((v - 0.30) / 0.25, 0, 1)
    w = hue_w * val_w * np.clip(s / 0.12, 0, 1)
    ns = np.clip(s * (1 + (sat_k - 1) * w), 0, 1)
    nv = v * (1 + (val_k - 1) * w)
    nv = nv + (1 - nv) * lift * w
    nh = (h + hue_d * w) % 1.0
    out = _hsv_to_rgb(np.stack([nh, ns, np.clip(nv, 0, 1)], -1))
    res = np.concatenate([out, alpha], -1)
    return Image.fromarray((res * 255).round().astype(np.uint8), "RGBA")


def _kind(name: str) -> str | None:
    for kind in TINT:
        if name.startswith(f"{kind}_") or name.startswith(f"peek_{kind}_") or name.startswith(f"walk_{kind}_"):
            return kind
    return None


def main(names: list[str] | None = None) -> None:
    """[names]를 주면 그 그림만 바꾼다(방금 다시 만든 것만 물들일 때)."""
    n = 0
    for src in sorted(HIRES.glob("*.png")):
        kind = _kind(src.stem)
        if kind is None or (names is not None and src.stem not in names):
            continue
        base = IMG / src.name
        if not base.exists():
            continue
        with Image.open(src) as im:
            img = tint(im, kind)
        for sub in ("", "2.0x", "3.0x"):
            target = IMG / sub / src.name if sub else base
            if not target.exists():
                continue
            with Image.open(target) as t:
                size = t.size  # 원래 크기 그대로
            r = img.resize(size, Image.LANCZOS) if size != img.size else img
            r.save(target, optimize=True)
        n += 1
    print(f"덩치별 색 바꿈: {n}장")


if __name__ == "__main__":
    main()
