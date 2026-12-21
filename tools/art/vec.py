"""시트 화풍(굵은 갈색 외곽선 + 파스텔 면)으로 벡터 그림을 그리는 도우미.

4배로 크게 그린 뒤 줄여 매끈한 선을 얻는다. 좌표는 '단위' 좌표(캔버스 w×h 단위)로 받는다.
"""
from __future__ import annotations

import math

from PIL import Image, ImageDraw, ImageFilter

OUTLINE = (93, 56, 31)
FUR = (236, 188, 130)
FUR_SHADE = (220, 166, 106)
BELLY = (246, 214, 167)
MUZZLE = (251, 224, 184)
PAW = (196, 140, 92)
EAR_IN = (200, 140, 96)
NOSE = (92, 52, 34)
EYE = (40, 26, 20)
TOOTH = (255, 255, 250)
BLUSH = (242, 163, 160)
CREAM = (251, 245, 232)
GRASS = (139, 195, 74)
GRASS_L = (166, 212, 107)
GRASS_D = (94, 154, 53)
DIRT = (154, 106, 67)
DIRT_L = (185, 138, 94)
DIRT_D = (110, 74, 46)
RICE = (243, 218, 166)
RICE_D = (214, 170, 104)
RICE_DOT = (226, 190, 128)


class Canvas:
    def __init__(self, w: float, h: float, px_per_unit: float = 4.0, ss: int = 4):
        self.w, self.h = w, h
        self.k = px_per_unit * ss
        self.ss = ss
        self.img = Image.new("RGBA", (int(round(w * self.k)), int(round(h * self.k))), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    # 좌표 변환
    def P(self, x: float, y: float) -> tuple[float, float]:
        return (x * self.k, y * self.k)

    def lw(self, units: float) -> int:
        return max(1, int(round(units * self.k)))

    # 기본 도형
    def ellipse(self, cx, cy, rx, ry, fill, outline=OUTLINE, width=1.6, angle: float = 0.0):
        if angle == 0:
            box = [*self.P(cx - rx, cy - ry), *self.P(cx + rx, cy + ry)]
            if outline is not None:
                self.d.ellipse(box, fill=outline)
                ins = width
                box2 = [*self.P(cx - rx + ins, cy - ry + ins), *self.P(cx + rx - ins, cy + ry - ins)]
                if rx > ins and ry > ins:
                    self.d.ellipse(box2, fill=fill)
            else:
                self.d.ellipse(box, fill=fill)
            return
        pts = ellipse_pts(cx, cy, rx, ry, angle)
        self.poly(pts, fill, outline, width)

    def poly(self, pts, fill, outline=OUTLINE, width=1.6, closed=True):
        q = [self.P(x, y) for x, y in pts]
        if fill is not None:
            self.d.polygon(q, fill=fill)
        if outline is not None and width > 0:
            seq = q + [q[0]] if closed else q
            self.d.line(seq, fill=outline, width=self.lw(width), joint="curve")
            r = self.lw(width) / 2
            for x, y in (seq if not closed else seq[:1]):
                pass
            if not closed:
                for x, y in (seq[0], seq[-1]):
                    self.d.ellipse([x - r, y - r, x + r, y + r], fill=outline)

    def blob(self, ctrl, fill, outline=OUTLINE, width=1.6, closed=True, n=24):
        """제어점을 지나는 매끈한 닫힌(또는 열린) 곡선."""
        pts = catmull(ctrl, closed=closed, n=n)
        if closed:
            self.poly(pts, fill, outline, width)
        else:
            self.line(pts, outline, width)

    def line(self, pts, color=OUTLINE, width=1.4, smooth=False):
        if smooth:
            pts = catmull(pts, closed=False)
        q = [self.P(x, y) for x, y in pts]
        self.d.line(q, fill=color, width=self.lw(width), joint="curve")
        r = self.lw(width) / 2
        for x, y in (q[0], q[-1]):
            self.d.ellipse([x - r, y - r, x + r, y + r], fill=color)

    def arc(self, cx, cy, rx, ry, a0, a1, color=OUTLINE, width=1.4):
        pts = [(cx + rx * math.cos(math.radians(a)), cy + ry * math.sin(math.radians(a))) for a in frange(a0, a1, 24)]
        self.line(pts, color, width)

    def dot(self, cx, cy, r, color):
        self.d.ellipse([*self.P(cx - r, cy - r), *self.P(cx + r, cy + r)], fill=color)

    def paste(self, img: Image.Image, x: float, y: float, w: float | None = None):
        """다른 RGBA 그림을 단위 좌표에 붙인다(w 단위 너비로 맞춤)."""
        if w is not None:
            s = w * self.k / img.width
            img = img.resize((max(1, int(img.width * s)), max(1, int(img.height * s))), Image.LANCZOS)
        self.img.alpha_composite(img, (int(x * self.k), int(y * self.k)))

    def result(self, scale: float = 1.0) -> Image.Image:
        """슈퍼샘플을 줄인 최종 그림. scale 로 추가 확대(고해상도 원본용)."""
        w = max(1, int(round(self.img.width / self.ss * scale)))
        h = max(1, int(round(self.img.height / self.ss * scale)))
        return self.img.resize((w, h), Image.LANCZOS)


def frange(a, b, n):
    return [a + (b - a) * i / (n - 1) for i in range(n)]


def ellipse_pts(cx, cy, rx, ry, angle=0.0, n=64):
    t = math.radians(angle)
    out = []
    for i in range(n):
        a = 2 * math.pi * i / n
        x, y = rx * math.cos(a), ry * math.sin(a)
        out.append((cx + x * math.cos(t) - y * math.sin(t), cy + x * math.sin(t) + y * math.cos(t)))
    return out


def catmull(pts, closed=True, n=16):
    if len(pts) < 3:
        return pts
    P = list(pts)
    out = []
    m = len(P)
    rng = range(m) if closed else range(m - 1)
    for i in rng:
        p0 = P[(i - 1) % m] if closed else P[max(i - 1, 0)]
        p1 = P[i]
        p2 = P[(i + 1) % m] if closed else P[min(i + 1, m - 1)]
        p3 = P[(i + 2) % m] if closed else P[min(i + 2, m - 1)]
        for j in range(n):
            t = j / n
            t2, t3 = t * t, t * t * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            out.append((x, y))
    if not closed:
        out.append(P[-1])
    return out


def soft_shadow(w: int, h: int, rx: float, ry: float, alpha: int = 70) -> Image.Image:
    """시트처럼 발밑의 옅은 회갈색 그림자."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([w / 2 - rx, h / 2 - ry, w / 2 + rx, h / 2 + ry], fill=(150, 125, 100, alpha))
    return im.filter(ImageFilter.GaussianBlur(max(1, ry / 4)))


# ---------------------------------------------------------------- 소품


def rice_cracker(c: Canvas, cx: float, cy: float, r: float, bite: bool = False, width: float = 1.6):
    """쌀과자(뻥튀기): 둥근 원판 + 곡물 결 점 + 윗면 하이라이트. bite=True 면 한 입 베어 문 자국."""
    import random

    from PIL import ImageChops

    L = Canvas(c.w, c.h, c.k / c.ss, c.ss)
    L.ellipse(cx, cy, r, r * 0.96, RICE, OUTLINE, width)
    L.arc(cx, cy, r * 0.80, r * 0.76, 20, 160, RICE_D, width * 0.7)
    rnd = random.Random(int(cx * 7 + cy * 13 + r))
    for _ in range(int(14 + r * 0.8)):
        a = rnd.uniform(0, 2 * math.pi)
        d = r * math.sqrt(rnd.uniform(0.02, 0.62))
        L.ellipse(cx + d * math.cos(a), cy + d * math.sin(a), r * 0.075, r * 0.05, RICE_DOT, None, angle=rnd.uniform(0, 180))
    L.arc(cx - r * 0.1, cy - r * 0.1, r * 0.55, r * 0.5, 200, 250, (255, 246, 222), width * 0.9)
    if bite:
        disk = L.img.getchannel("A")
        bites = [(cx + r * 0.78, cy - r * 0.50, r * 0.30), (cx + r * 0.98, cy - r * 0.10, r * 0.24), (cx + r * 0.45, cy - r * 0.84, r * 0.24)]
        ring = Canvas(c.w, c.h, c.k / c.ss, c.ss)
        for bx, by, br in bites:
            ring.ellipse(bx, by, br + width / 2, br + width / 2, (0, 0, 0, 0), OUTLINE, width)
        for bx, by, br in bites:
            L.d.ellipse([*L.P(bx - br, by - br), *L.P(bx + br, by + br)], fill=(0, 0, 0, 0))
        for bx, by, br in bites:
            ring.d.ellipse([*ring.P(bx - br, by - br), *ring.P(bx + br, by + br)], fill=(0, 0, 0, 0))
        ra = ImageChops.multiply(ring.img.getchannel("A"), disk)
        ring.img.putalpha(ra)
        L.img.alpha_composite(ring.img)
    c.img.alpha_composite(L.img)


def clover(c: Canvas, cx: float, cy: float, r: float, angle: float = 0.0, stem: bool = True, width: float = 1.2):
    """네잎클로버(하트 잎 4장 + 줄기)."""
    t = math.radians(angle)
    if stem:
        sx, sy = cx + r * 1.6 * math.sin(t + 0.4), cy + r * 1.6 * math.cos(t + 0.4)
        c.line([(cx, cy), ((cx + sx) / 2 + r * 0.3, (cy + sy) / 2), (sx, sy)], (88, 150, 60), width * 1.3, smooth=True)
    for i in range(4):
        a = t + i * math.pi / 2 - math.pi / 4
        lx, ly = cx + r * 0.55 * math.cos(a), cy + r * 0.55 * math.sin(a)
        heart_leaf(c, lx, ly, r * 0.62, a, width)
    c.dot(cx, cy, r * 0.12, (88, 150, 60))


def heart_leaf(c: Canvas, cx, cy, s, a, width):
    """잎 하나(바깥쪽이 오목한 하트)."""
    pts = []
    for i in range(48):
        u = 2 * math.pi * i / 48
        # 하트 곡선(끝이 중심 쪽)
        x = 16 * math.sin(u) ** 3
        y = -(13 * math.cos(u) - 5 * math.cos(2 * u) - 2 * math.cos(3 * u) - math.cos(4 * u))
        pts.append((x / 17, y / 17))
    # 하트 아래 끝이 중심을 향하도록 회전: 하트 기본은 위(-y)가 오목, 아래 끝
    rot = a - math.pi / 2
    q = []
    for x, y in pts:
        X = -y * s
        Y = x * s
        q.append((cx + X * math.cos(rot + math.pi / 2) - Y * math.sin(rot + math.pi / 2), cy + X * math.sin(rot + math.pi / 2) + Y * math.cos(rot + math.pi / 2)))
    c.poly(q, (122, 196, 92), (66, 128, 50), width)
    # 잎맥 하이라이트
    hx, hy = cx + s * 0.15 * math.cos(a), cy + s * 0.15 * math.sin(a)
    c.dot(hx, hy, s * 0.16, (160, 220, 120))


def grass_tuft(c: Canvas, x: float, y: float, s: float, lean: float = 0.0, width: float = 1.0, n: int = 3):
    """시트의 잔디처럼 끝이 뾰족한 잎 몇 장(바닥 가운데 x,y, 높이 s)."""
    offs = [(-0.45, -18, 0.75), (0.0, 0, 1.0), (0.45, 20, 0.8), (-0.2, -6, 0.6), (0.25, 10, 0.65)][:n]
    for dx, ang, hk in offs:
        a = math.radians(ang + lean)
        bx = x + dx * s * 0.5
        tx, ty = bx + math.sin(a) * s * hk, y - math.cos(a) * s * hk
        w = s * 0.16
        pts = catmull([(bx - w, y), ((bx + tx) / 2 - w * 0.5, (y + ty) / 2), (tx, ty), ((bx + tx) / 2 + w * 0.6, (y + ty) / 2), (bx + w, y)], closed=False, n=6)
        c.poly(pts, GRASS, GRASS_D, width)
