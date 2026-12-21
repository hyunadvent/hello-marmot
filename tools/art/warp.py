"""시트 그림을 같은 화풍으로 변형하는 왜곡 함수들."""
from __future__ import annotations

import numpy as np
from PIL import Image
from scipy import ndimage


def _sample(arr: np.ndarray, ys: np.ndarray, xs: np.ndarray) -> np.ndarray:
    """프리멀티플라이 RGBA 를 쌍삼차 보간으로 샘플링."""
    a = arr[..., 3:4] / 255.0
    pre = np.concatenate([arr[..., :3] * a, arr[..., 3:4]], axis=-1)
    out = np.stack(
        [ndimage.map_coordinates(pre[..., c], [ys, xs], order=3, mode="constant", cval=0.0) for c in range(4)],
        axis=-1,
    )
    out = np.clip(out, 0, 255)
    al = out[..., 3:4] / 255.0
    rgb = np.where(al > 1e-3, out[..., :3] / np.maximum(al, 1e-3), 0)
    return np.concatenate([np.clip(rgb, 0, 255), out[..., 3:4]], axis=-1).astype(np.uint8)


def _interp(knots: list[tuple[float, float]], t: np.ndarray) -> np.ndarray:
    k = sorted(knots)
    return np.interp(t, [p[0] for p in k], [p[1] for p in k])


def row_warp(
    img: Image.Image,
    height_knots: list[tuple[float, float]],
    width_knots: list[tuple[float, float]],
    cx: float | None = None,
    smooth: float = 0.0,
) -> Image.Image:
    """세로 구간별 늘이기/줄이기 + 높이별 가로 배율.

    height_knots: (원본 y 비율, 그 구간의 세로 배율) — 구간 시작점마다 배율.
    width_knots: (결과 y 비율, 가로 배율) — 부드럽게 보간.
    """
    arr = np.array(img).astype(float)
    h, w = arr.shape[:2]
    cx = w / 2 if cx is None else cx
    # 세로: 원본 y -> 결과 y 누적(배율 적분)
    src_y = np.linspace(0, 1, 2001)
    scale = _interp(height_knots, src_y)
    if smooth > 0:
        scale = ndimage.gaussian_filter1d(scale, smooth * 2000)
    dst_y = np.concatenate([[0], np.cumsum((scale[1:] + scale[:-1]) / 2 * np.diff(src_y))])
    new_h = int(round(dst_y[-1] * h))
    yd = (np.arange(new_h) + 0.5) / h  # 결과 y(원본 높이 단위)
    ys = np.interp(yd, dst_y, src_y) * h - 0.5
    # 가로
    sx = _interp(width_knots, yd / max(dst_y[-1], 1e-6))
    new_w = int(np.ceil(w * sx.max())) + 4
    xd = np.arange(new_w) - new_w / 2 + 0.5
    xs = cx + xd[None, :] / sx[:, None] - 0.5
    ys2 = np.broadcast_to(ys[:, None], xs.shape)
    out = _sample(arr, ys2, xs)
    return Image.fromarray(out)


def radial(img: Image.Image, centers: list[tuple[float, float, float, float]]) -> Image.Image:
    """부풀리기(+)·오므리기(-). centers: (x비율, y비율, 반지름(높이 비율), 세기)."""
    arr = np.array(img).astype(float)
    h, w = arr.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    sy, sx = yy.copy(), xx.copy()
    for (fx, fy, fr, k) in centers:
        cx, cy, r = fx * w, fy * h, fr * h
        dx, dy = sx - cx, sy - cy
        d = np.sqrt(dx * dx + dy * dy) / r
        inside = d < 1
        # 부풀리기: 안쪽 원본을 덜 멀리서 가져온다
        f = np.where(inside, 1 - k * (1 - d * d) ** 2, 1.0)
        sx = cx + dx * f
        sy = cy + dy * f
    out = _sample(arr, sy - 0.0, sx - 0.0)
    return Image.fromarray(out)


def pad(img: Image.Image, left=0, top=0, right=0, bottom=0) -> Image.Image:
    c = Image.new("RGBA", (img.width + left + right, img.height + top + bottom), (0, 0, 0, 0))
    c.alpha_composite(img, (left, top))
    return c


def local_scale(
    img: Image.Image,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    sx: float,
    sy: float,
    inner: float = 0.55,
    ay: float | None = None,
) -> Image.Image:
    """타원 영역 안만 가로 sx·세로 sy 배로(바깥으로 갈수록 부드럽게 1로).

    좌표는 모두 너비·높이 비율. ay: 세로 배율 기준선(예: 구멍 테두리) — 없으면 cy.
    """
    arr = np.array(img).astype(float)
    h, w = arr.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    X, Y = cx * w, cy * h
    AY = (cy if ay is None else ay) * h
    d = np.sqrt(((xx - X) / (rx * w)) ** 2 + ((yy - Y) / (ry * h)) ** 2)
    t = np.clip((d - inner) / (1 - inner), 0, 1)
    wgt = 1 - t * t * (3 - 2 * t)
    S = 1 + wgt * (sx - 1)
    T = 1 + wgt * (sy - 1)
    xs = X + (xx - X) / S
    ys = AY + (yy - AY) / T
    return Image.fromarray(_sample(arr, ys, xs))
