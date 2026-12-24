"""찾아오는 마멋 친구 12종 → assets/images/friends/{,2.0x/,3.0x/}<id>_<0..3>.webp

몸은 손 흔들기 프레임(hello_frames.Rig)을 그대로 쓰고, 옷과 소품을 같은 화풍(굵은 갈색 선, 부드러운 음영,
윗면 밝은 테)으로 그려 머리·팔의 움직임에 맞춰 입힌다. 귀·손은 소품 앞으로 다시 꺼내 겹침을 맞춘다.
프레임: 0 기본, 1 눈 깜빡, 2·3 손 흔들기(날개·반짝임·불빛은 프레임마다 새로 그린다).

실행: python tools/art/friends_art.py [id ...]   (먼저 cut_sheet.py)
확인 시트: build/friends_sheet.png (전체 기본), build/friends_frames.png (네 프레임)
"""
from __future__ import annotations

import math
import random
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import hello_frames as hf
from common import IMG, ROOT
from vec import catmull, ellipse_pts

OUT = IMG / "friends"
# 작업판: 마멋 좌표(hello_frames의 1206×1000)에서 이 범위. 모자 자리로 위를 넓혔다.
X0, X1, Y0, Y1 = 125, 1032, -220, 1010
W, H = X1 - X0, Y1 - Y0
OUT_W, OUT_H = 118, 160
SS = 2
OL = (100, 58, 32)
TAU = 2 * math.pi
WHITE, CREAM = (255, 253, 248), (255, 244, 222)
G, GL, GW, GD = (248, 196, 80), (255, 228, 138), (255, 250, 220), (214, 142, 50)
YY, XX = np.mgrid[Y0:Y1, X0:X1].astype(np.float32)


def mix(a, b, t):
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


def E(x, y, rx, ry=None, ang=0.0, n=90):
    return ellipse_pts(x, y, rx, rx if ry is None else ry, ang, n)


def C(*p):
    return catmull(list(p), closed=True, n=14)


def O(*p):
    return catmull(list(p), closed=False, n=14)


def rot(pts, cx, cy, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c) for x, y in pts]


def rrect(x0, y0, x1, y1, r):
    out = []
    for cx, cy, a in ((x1 - r, y0 + r, -90), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180)):
        out += [(cx + r * math.cos(math.radians(a + t)), cy + r * math.sin(math.radians(a + t))) for t in range(0, 91, 10)]
    return out


def star_pts(x, y, r, inner=0.52, deg=0.0, n=5):
    return [(x + (r if i % 2 == 0 else r * inner) * math.sin(math.radians(deg) + i * math.pi / n), y - (r if i % 2 == 0 else r * inner) * math.cos(math.radians(deg) + i * math.pi / n)) for i in range(2 * n)]


def fat_star(x, y, r, deg=0.0):
    """모서리가 둥근 통통한 별."""
    return catmull([p for i, p in enumerate(star_pts(x, y, r, 0.6, deg))], closed=True, n=6)


def bumps(cx, cy, rx, ry, n, amp, deg=0.0, seed=1):
    """복슬복슬한 테두리."""
    rnd = random.Random(seed)
    out = []
    for i in range(n):
        a0, a1 = TAU * i / n, TAU * (i + 1) / n
        k = amp * rnd.uniform(0.8, 1.25)
        for t in np.linspace(0, 1, 9)[:-1]:
            a = a0 + (a1 - a0) * t
            r = 1 + k * abs(math.sin(math.pi * t)) ** 0.7
            out.append((cx + rx * r * math.cos(a), cy + ry * r * math.sin(a)))
    return rot(out, cx, cy, deg)


class Pen:
    """면 안에 무늬를 그리는 펜(좌표는 마멋 좌표)."""

    def __init__(self, im, ox, oy):
        self.d, self.ox, self.oy = ImageDraw.Draw(im), ox, oy

    def q(self, pts):
        return [((x - self.ox) * SS, (y - self.oy) * SS) for x, y in pts]

    def poly(self, pts, col):
        self.d.polygon(self.q(pts), fill=col)

    def line(self, pts, w, col, w1=None):
        q = self.q(pts)
        if w1 is None:
            self.d.line(q, fill=col, width=max(1, round(w * SS)), joint="curve")
            r = w * SS / 2
            for x, y in (q[0], q[-1]):
                self.d.ellipse([x - r, y - r, x + r, y + r], fill=col)
            return
        n = len(q)
        for i in range(n - 1):
            (xa, ya), (xb, yb) = q[i], q[i + 1]
            m = max(1, int(math.hypot(xb - xa, yb - ya)))
            for j in range(m):
                t = j / m
                r = (w + (w1 - w) * (i + t) / (n - 1)) * SS / 2
                x, y = xa + (xb - xa) * t, ya + (yb - ya) * t
                self.d.ellipse([x - r, y - r, x + r, y + r], fill=col)

    def ell(self, x, y, rx, ry=None, col=OL, ang=0.0):
        self.poly(E(x, y, rx, ry, ang, 40), col)


class Lay:
    """소품 층. 면마다 음영·밝은 테·굵은 선을 넣는다."""

    def __init__(self):
        self.a = np.zeros((H, W, 4), np.float32)

    def put(self, rgb, al, bx, by):
        """bx, by: 왼쪽 위 자리(마멋 좌표). rgb·al 은 SS배."""
        bx, by = bx - X0, by - Y0
        h, w = al.shape[0] // SS, al.shape[1] // SS
        p = np.concatenate([rgb * al[..., None], al[..., None] * 255], -1).reshape(h, SS, w, SS, 4).mean((1, 3))
        y0, x0, y1, x1 = max(0, by), max(0, bx), min(H, by + h), min(W, bx + w)
        if y1 <= y0 or x1 <= x0:
            return
        p = p[y0 - by : y1 - by, x0 - bx : x1 - bx]
        self.a[y0:y1, x0:x1] = p + self.a[y0:y1, x0:x1] * (1 - p[..., 3:] / 255)

    def shape(self, pts, col, lw=9.0, dep=20.0, sh=0.8, hi=0.45, hdep=8.0, soft=5.0, pat=None, grad=None, line=OL, alpha=1.0, light=(-0.5, -0.86), tint=(1.0, 0.86, 0.84), hicol=(255, 252, 236), clip=None):
        q = np.array(pts, float)
        m = int(dep + soft * 3 + lw + 4)
        bx, by = int(q[:, 0].min()) - m, int(q[:, 1].min()) - m
        w, h = int(q[:, 0].max()) + m - bx, int(q[:, 1].max()) + m - by
        mk = Image.new("L", (w * SS, h * SS), 0)
        xy = [((x - bx) * SS, (y - by) * SS) for x, y in pts]
        ImageDraw.Draw(mk).polygon(xy, fill=255)
        a = np.array(mk, np.float32) / 255
        if col is not None:
            im = Image.new("RGB", mk.size, tuple(col))
            if grad:
                t = np.linspace(0, 1, h * SS)
                lo, up = (q[:, 1].min() - by) / h, (q[:, 1].max() - by) / h
                t = np.clip((t - lo) / (up - lo), 0, 1)
                g = np.stack([np.interp(t, [s[0] for s in grad], [s[1][i] for s in grad]) for i in range(3)], -1)
                im = Image.fromarray(np.broadcast_to(g[:, None], (h * SS, w * SS, 3)).astype(np.uint8).copy())
            if pat:
                pat(Pen(im, bx, by))
            rgb = np.array(im, np.float32)
            blur = ndimage.gaussian_filter(a, soft * SS)

            def shifted(d):
                dx, dy = int(round(light[0] * d * SS)), int(round(light[1] * d * SS))
                return np.roll(blur, (dy, dx), (0, 1))

            if sh < 1:
                s = np.clip(1.35 * (1 - shifted(dep)) - 0.25, 0, 1)[..., None]
                mul = np.array([sh, sh * tint[1], sh * tint[2]], np.float32)
                rgb = rgb * (1 - s * (1 - mul))
            if hi > 0:
                b2 = ndimage.gaussian_filter(a, 1.6 * SS)
                e = hdep + lw * 0.5
                dx, dy = int(round(-light[0] * e * SS)), int(round(-light[1] * e * SS))
                g2 = np.clip(1 - np.roll(b2, (dy, dx), (0, 1)), 0, 1)[..., None]
                rgb = rgb * (1 - hi * g2) + np.array(hicol, np.float32) * hi * g2
            al = a * alpha
            if clip is not None:
                al = al * self._sub(clip, bx, by, w, h)
            self.put(rgb, al, bx, by)
        if line is not None and lw > 0:
            self.line(list(pts) + [pts[0]], lw, line, clip=clip)

    @staticmethod
    def _sub(m, bx, by, w, h):
        """층 크기 마스크 m에서 (bx,by) 마멋 좌표 조각을 SS배로 꺼낸다."""
        out = np.zeros((h, w), np.float32)
        x, y = bx - X0, by - Y0
        x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
        if x1 > x0 and y1 > y0:
            out[y0 - y : y1 - y, x0 - x : x1 - x] = m[y0:y1, x0:x1]
        return out.repeat(SS, 0).repeat(SS, 1)

    def line(self, pts, w, col=OL, w1=None, clip=None, alpha=1.0):
        q = np.array(pts, float)
        m = int(max(w, w1 or 0)) + 3
        bx, by = int(q[:, 0].min()) - m, int(q[:, 1].min()) - m
        ww, hh = int(q[:, 0].max()) + m - bx, int(q[:, 1].max()) + m - by
        im = Image.new("L", (ww * SS, hh * SS), 0)
        Pen(im, bx, by).line(pts, w, 255, w if w1 is None else w1)
        al = np.array(im, np.float32) / 255 * alpha
        if clip is not None:
            al = al * self._sub(clip, bx, by, ww, hh)
        self.put(np.broadcast_to(np.array(col, np.float32), (*al.shape, 3)), al, bx, by)

    def dot(self, x, y, r, col, ry=None, ang=0.0, alpha=1.0, blur=0.0, clip=None):
        self.flat(E(x, y, r, ry, ang), col, alpha, blur, clip)

    def flat(self, pts, col, alpha=1.0, blur=0.0, clip=None):
        q = np.array(pts, float)
        m = int(blur * 3) + 3
        bx, by = int(q[:, 0].min()) - m, int(q[:, 1].min()) - m
        w, h = int(q[:, 0].max()) + m - bx, int(q[:, 1].max()) + m - by
        im = Image.new("L", (w * SS, h * SS), 0)
        Pen(im, bx, by).poly(pts, 255)
        al = np.array(im, np.float32) / 255
        if blur:
            al = ndimage.gaussian_filter(al, blur * SS)
        al *= alpha
        if clip is not None:
            al = al * self._sub(clip, bx, by, w, h)
        self.put(np.broadcast_to(np.array(col, np.float32), (*al.shape, 3)), al, bx, by)


def mask(pts, blur=0.8):
    im = Image.new("L", (W * SS, H * SS), 0)
    Pen(im, X0, Y0).poly(pts, 255)
    m = np.array(im, np.float32).reshape(H, SS, W, SS).mean((1, 3)) / 255
    return ndimage.gaussian_filter(m, blur) if blur else m


# ---------------------------------------------------------------- 몸


EAR_L = O((478, 74), (462, 62), (440, 55), (415, 60), (400, 80), (398, 104), (405, 122), (417, 143)) + O((440, 132), (462, 108), (474, 88))
PAW_L = [(430, 640), (436, 622), (452, 610), (476, 603), (497, 598), (512, 612), (524, 634), (514, 648), (514, 664), (505, 672), (492, 664), (484, 682), (470, 684), (460, 672), (448, 672), (438, 660)]


def ring(t):
    """목을 감는 곡선. t 0 턱 바로 아래 ~ 1 어깨. 옆으로 갈수록 몸을 따라 말려 올라간다."""
    cx, a, y, b = 571 - 4 * t, 249 + 31 * t, 352 + 84 * t, 74 + 16 * t
    return [(cx - a * math.cos(v), y + b * math.sin(v) ** 0.9 + (5 - 8 * abs(math.cos(v))) * math.cos(v) * -1) for v in np.linspace(0.02, math.pi - 0.02, 11)]


NECK_U, NECK_L = ring(0), ring(1)


class Body:
    """팔·얼굴 층을 나눠 옷을 입힐 수 있게 한 마멋."""

    def __init__(self):
        self.rig = hf.Rig()

    @staticmethod
    def big(a):
        return np.pad(a[: min(hf.H, Y1), X0:X1], ((-Y0, Y1 - hf.H), (0, 0), (0, 0)))

    def layers(self):
        r = self.rig
        eyes = lambda k: self.big(r.eye_layer(k))
        return dict(
            face=self.big(r.face), arm=self.big(r.arm), shoulder=self.big(r.shoulder), torso=self.big(r.torso), tail=self.big(r.tail),
            eye=eyes, mouth=lambda k: self.big(r.mouth_layer(k)),
        )

    def peek(self):
        """자다가 한쪽 눈만 빼꼼 뜬 눈."""
        left = (hf.XX < 660)[..., None]
        return self.big(self.rig.eye_src * left + self.rig.eye_layer("blink") * ~left)


def warp(img, x, y):
    return hf.sample(img, x - X0, y - Y0)


def twirl(img, pivot, deg, r0, r1):
    if abs(deg) < 1e-3:
        return img
    dx, dy = XX - pivot[0], YY - pivot[1]
    a = math.radians(deg) * hf.smooth(r0, r1, np.hypot(dx, dy))
    c, s = np.cos(a), np.sin(a)
    return warp(img, pivot[0] + c * dx - s * dy, pivot[1] + s * dx + c * dy)


def bend(img, deg):
    if abs(deg) < 1e-3:
        return img
    px, py = hf.WRIST
    ax, ay = px - hf.ARM_PIVOT[0], py - hf.ARM_PIVOT[1]
    along = ((XX - px) * ax + (YY - py) * ay) / math.hypot(ax, ay)
    a = math.radians(deg) * hf.smooth(-34, 26, along)
    dx, dy = XX - px, YY - py
    c, s = np.cos(a), np.sin(a)
    return warp(img, px + c * dx - s * dy, py + s * dx + c * dy)


over = hf.over
FRAMES = [
    dict(arm=0, wrist=-5, eyes="open", mouth="smile", nod=0, lean=0),
    dict(arm=0, wrist=-5, eyes="blink", mouth="smile", nod=0, lean=0),
    dict(arm=9, wrist=-15, eyes="happy", mouth="open", nod=0.4, lean=-2),
    dict(arm=23, wrist=9, eyes="happy", mouth="open", nod=2.4, lean=-9),
]


class Suit:
    """옷 한 벌. 그리는 함수가 필요한 층만 채운다."""

    def __init__(self, k):
        self.k = k  # 프레임 번호
        self.back = Lay()  # 몸 뒤
        self.neck = Lay()  # 목·몸 앞
        self.hat = Lay()  # 머리 위
        self.top = Lay()  # 귀보다 앞
        self.sleeve = Lay()  # 흔드는 팔에 붙는 것
        self.hold = Lay()  # 왼손에 든 것(손가락이 앞에 온다)
        self.ear = True  # 왼쪽 귀를 모자 앞으로 꺼낼지
        self.dye = None  # 몸 색 바꾸기 함수(rgb, x, y) → rgb, 세기
        self.fur = (1, 1, 1)
        self.tail_front = True
        self.eyes = {}
        self.mouth = {}
        self.blush = True
        self.hat_shadow = True


def shadow_of(lay, dx, dy, blur, alpha):
    """소품이 털에 드리우는 그늘."""
    a = ndimage.gaussian_filter(np.roll(lay[..., 3], (dy, dx), (0, 1)), blur) / 255 * alpha
    return a


def darken(img, a):
    out = img.copy()
    k = np.array([0.80, 0.66, 0.60], np.float32)
    out[..., :3] *= 1 - a[..., None] * (1 - k)
    return out


def dress(body, s: Suit, L):
    p = FRAMES[s.k]
    eye, mouth = s.eyes.get(s.k, p["eyes"]), s.mouth.get(s.k, p["mouth"])
    parts = {n: L[n] for n in ("face", "arm", "shoulder", "torso", "tail")}

    def tone(a):
        """털빛 살짝 바꾸기 + 옷감 물들이기."""
        al = np.maximum(a[..., 3:], 1e-3) / 255
        rgb = a[..., :3] / al
        lum = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
        w = hf.smooth(80, 150, lum)[..., None]
        rgb = rgb * (1 + w * (np.array(s.fur, np.float32) - 1))
        if s.dye:
            new, k = s.dye(rgb, lum)
            rgb = rgb * (1 - k[..., None]) + new * k[..., None]
        out = a.copy()
        out[..., :3] = np.clip(rgb, 0, 255) * al
        return out

    parts = {n: tone(a) for n, a in parts.items()}
    head = parts["face"]
    if s.blush:
        b = 0.62 * np.exp(-(((XX - 512) / 36) ** 2 + ((YY - 236) / 21) ** 2) ** 1.3) + 0.55 * np.exp(-(((XX - 800) / 21) ** 2 + ((YY - 226) / 20) ** 2) ** 1.3)
        lum = head[..., :3] @ np.array([0.299, 0.587, 0.114], np.float32)
        b = (b * hf.smooth(110, 165, lum) * (head[..., 3] > 250))[..., None]
        head = head.copy()
        head[..., :3] = head[..., :3] * (1 - b) + np.array((246, 146, 132), np.float32) * b
    head = over(L["eye"](eye), over(L["mouth"](mouth), head))
    arm = over(s.sleeve.a, parts["arm"])
    far = hf.smooth(116, 126, np.hypot(XX - hf.ARM_PIVOT[0], YY - hf.ARM_PIVOT[1])) * (YY < 505)
    far_arm = twirl(bend(arm * far[..., None], p["wrist"]), hf.ARM_PIVOT, p["arm"], 12, 118)
    armed = twirl(bend(arm, p["wrist"]), hf.ARM_PIVOT, p["arm"], 12, 118)
    base = over(parts["torso"], over(parts["shoulder"], over(armed, head)))
    # 앞 소품: 털에 그늘을 먼저 깔고 얹는다
    base = darken(base, shadow_of(s.neck.a, 0, 15, 7, 0.75))
    base = over(s.neck.a, base)
    ears = mask(EAR_L)[..., None]
    ear = parts["face"] * ears
    if s.hat_shadow:
        base = darken(base, shadow_of(s.hat.a, 3, 16, 7, 0.72) * (YY < 330))
    base = over(s.hat.a, base)
    if s.ear:
        sh = np.roll(ear, (7, 5), (0, 1))
        base = darken(base, ndimage.gaussian_filter(sh[..., 3], 4) / 255 * 0.5 * (s.hat.a[..., 3] / 255))
        base = over(ear, base)
    base = over(s.top.a, base)
    lum = L["face"][..., :3] @ np.array([0.299, 0.587, 0.114], np.float32)
    paw = parts["face"] * (mask(PAW_L) * ndimage.gaussian_filter(1 - hf.smooth(158, 170, lum), 0.8))[..., None]
    if s.hold.a.any():
        base = darken(base, shadow_of(s.hold.a, 5, 10, 6, 0.6) * (base[..., 3] / 255))
        base = over(s.hold.a, base)
        base = over(paw, base)
    base = over(far_arm, base)
    img = over(base, over(parts["tail"], s.back.a)) if s.tail_front else over(base, over(s.back.a, parts["tail"]))
    # 몸짓: hello_frames 와 같은 식
    up = np.clip((930 - YY) / 890, 0, 1.1)
    x, y = XX - p["lean"] * up**1.7, YY
    if p["nod"]:
        a = math.radians(p["nod"]) * hf.smooth(470, 300, YY)
        a = a * (1 - hf.smooth(835, 880, XX) * hf.smooth(120, 200, YY))
        dx, dy = x - 610, y - 440
        c, n = np.cos(a), np.sin(a)
        x, y = 610 + c * dx - n * dy, 440 + n * dx + c * dy
        return warp(img, x, y)
    return warp(img, x, y) if p["lean"] else img


# ---------------------------------------------------------------- 함께 쓰는 소품


def gem(c, x, y, r, col, setting=True):
    if setting:
        c.shape(E(x, y, r * 1.45), G, lw=5, dep=5, hdep=2, soft=1.5, sh=0.75)
    c.shape(E(x, y, r), col, lw=3.5, dep=r * 0.8, hdep=1, soft=2, sh=0.62, hi=0.2, line=mix(col, (50, 16, 40), 0.6))
    c.dot(x - r * 0.3, y - r * 0.36, r * 0.34, WHITE, r * 0.22, -30, 0.95)
    c.dot(x + r * 0.34, y + r * 0.36, r * 0.17, WHITE, alpha=0.5)


def pearl(c, x, y, r):
    c.shape(E(x, y, r), (252, 240, 240), lw=5, dep=r * 0.8, soft=2, sh=0.82, hi=0.0)
    c.dot(x - r * 0.3, y - r * 0.34, r * 0.3, WHITE)


def twinkle(c, x, y, r, col=(255, 236, 140), line=(214, 150, 50)):
    p = []
    for i in range(8):
        a = i * math.pi / 4
        k = r if i % 2 == 0 else r * 0.3
        p.append((x + k * math.sin(a), y - k * math.cos(a)))
    if line:
        c.line(p + [p[0]], max(3, r * 0.22), line)
    c.flat(p, col)
    c.dot(x, y, r * 0.24, WHITE)


def heart_pts(x, y, s, deg=0.0):
    pts = []
    for i in range(60):
        u = TAU * i / 60
        pts.append((x + s * 16 * math.sin(u) ** 3 / 16, y - s * (13 * math.cos(u) - 5 * math.cos(2 * u) - 2 * math.cos(3 * u) - math.cos(4 * u)) / 16))
    return rot(pts, x, y, deg)


def clover_leaf4(c, x, y, r, deg=0.0, col=(122, 200, 92), lw=8.0):
    """도톰한 네잎클로버."""
    for i in (2, 3, 1, 0):
        a = deg + 45 + i * 90
        t = math.radians(a)
        lx, ly = x + r * 0.56 * math.sin(t), y - r * 0.56 * math.cos(t)

        def pat(p, a=a, lx=lx, ly=ly, t=t):
            # 잎의 연한 무늬와 잎맥
            band = [(lx + r * (u * math.cos(t) + v * math.sin(t)), ly + r * (u * math.sin(t) - v * math.cos(t))) for u, v in ((-0.44, 0.02), (-0.22, 0.24), (0, 0.06), (0.22, 0.24), (0.44, 0.02), (0.22, 0.08), (0, -0.08), (-0.22, 0.08))]
            p.poly(catmull(band, n=6), mix(col, (236, 255, 200), 0.55))
            p.line([(x, y), (lx + r * 0.3 * math.sin(t), ly - r * 0.3 * math.cos(t))], r * 0.05, mix(col, (50, 110, 50), 0.45))

        c.shape(heart_pts(lx, ly, r * 0.52, a), col, lw=lw, dep=r * 0.2, hdep=r * 0.05, soft=r * 0.05, sh=0.78, hi=0.5, pat=pat, tint=(0.94, 1.0, 0.86), line=(58, 96, 44))
    c.dot(x, y, r * 0.09, (74, 136, 60))


def daisy(c, x, y, r, petal=WHITE, eye=G, n=8, lw=6):
    for dr, col in ((lw, OL), (0, petal)):
        for i in range(n):
            a = TAU * i / n + 0.3
            c.dot(x + r * 0.62 * math.cos(a), y + r * 0.62 * math.sin(a), r * 0.36 + dr * 0.8, col, r * 0.25 + dr * 0.8, math.degrees(a))
    for i in range(n):
        a = TAU * i / n + 0.3
        if math.sin(a) > -0.2:
            c.dot(x + r * 0.74 * math.cos(a), y + r * 0.76 * math.sin(a), r * 0.2, mix(petal, (196, 160, 190), 0.4), r * 0.13, math.degrees(a), 0.7)
    c.shape(E(x, y, r * 0.32), eye, lw=4, dep=r * 0.2, soft=1.5, hdep=1, sh=0.75)


def leaf(c, x, y, s, deg, col=(112, 188, 84), lw=7):
    t = math.radians(deg)
    R = lambda u, v: (x + s * (u * math.cos(t) - v * math.sin(t)), y + s * (u * math.sin(t) + v * math.cos(t)))
    pts = C(R(0, 0), R(0.35, -0.3), R(0.75, -0.2), R(1.08, 0.02), R(0.72, 0.26), R(0.32, 0.28))
    dark = mix(col, (40, 90, 40), 0.4)

    def pat(p):
        p.line([R(0.05, 0), R(0.9, 0.02)], s * 0.05, dark)
        for u in (0.32, 0.56):
            p.line([R(u, 0), R(u + 0.16, -0.15)], s * 0.035, dark)
            p.line([R(u, 0), R(u + 0.16, 0.17)], s * 0.035, dark)

    c.shape(pts, col, lw=lw, dep=s * 0.14, hdep=s * 0.05, soft=s * 0.04, sh=0.8, hi=0.45, pat=pat, tint=(0.94, 1, 0.86), line=(58, 96, 44))


def lerp_curve(A, B, t):
    return [(ax + (bx - ax) * t, ay + (by - ay) * t) for (ax, ay), (bx, by) in zip(A, B)]


def band(c, U, L, col, pat=None, bulge=9, **kw):
    """목을 감는 띠."""
    u, l = O(*U), O(*L)
    (ax, ay), (bx, by) = u[-1], l[-1]
    (cx, cy), (dx, dy) = l[0], u[0]
    endR = O((ax, ay), (max(ax, bx) + bulge * 0.5, ay * 0.6 + by * 0.4), (bx + bulge * 0.3, by * 0.85 + ay * 0.15), (bx, by))
    endL = O((cx, cy), (cx - bulge * 0.3, cy * 0.85 + dy * 0.15), (min(cx, dx) - bulge * 0.5, cy * 0.4 + dy * 0.6), (dx, dy))
    kw = {"dep": 24, "hdep": 8, "sh": 0.78, **kw}
    c.shape(u + endR + l[::-1] + endL, col, pat=pat, light=(-0.15, -0.98), **kw)


def folds(c, items, col=OL, w=5.0):
    for pts in items:
        c.line(O(*pts), w, col, 1.5)


def bandana(c, col, pat=None, knot=True):
    """목에 두른 삼각 손수건."""
    pts = O(*ring(0.1)) + O((832, 404), (812, 446), (750, 492), (690, 540), (634, 584), (604, 588), (520, 532), (400, 480), (318, 440), (300, 404))
    c.shape(pts, col, dep=26, hdep=9, sh=0.78, pat=pat, light=(-0.2, -0.95))
    folds(c, [((418, 432), (500, 480), (560, 530)), ((770, 428), (710, 474), (668, 520)), ((560, 458), (590, 496), (604, 530))], mix(col, OL, 0.62))


HELMET = (586, 196, 272)  # 우주인 유리 헬멧: 가운데와 반지름


def dye_cloth(col, shade, keep_paws=True, pattern=None, top=430, belly=0.35, soft_edge=4, gloves=None):
    """목 아래 털을 옷감 색으로 물들인다. 음영은 원래 그림의 밝기를 따른다."""
    paws = np.maximum(mask(PAW_L, 1.2), ((XX - 915) * 0.74 - (YY - 352) * 0.68 > -4) & (YY < 460) & (XX > 860))
    feet = (YY > 905) & ((mask([(360, 942), (440, 942), (500, 930), (560, 1000), (360, 1000)]) > 0.5) | (mask([(655, 912), (700, 922), (770, 920), (800, 908), (850, 975), (655, 975)]) > 0.5))
    area = hf.smooth(top - soft_edge, top + soft_edge, YY)
    if gloves:  # 헬멧 바깥으로 보이는 목덜미도 우주복이다
        area = np.maximum(area, hf.smooth(-3, 3, np.hypot(XX - HELMET[0], YY - HELMET[1]) - HELMET[2]) * (YY > 250))
    ends = np.maximum(paws, feet).astype(np.float32)
    if gloves:
        keep_paws = False
    if keep_paws:
        area = area * (1 - paws) * (1 - feet)
    area = np.maximum(area, np.maximum(hf.smooth(842, 850, XX) * (YY > 300), hf.smooth(812, 820, XX) * hf.smooth(364, 370, YY)) * ((1 - paws) if keep_paws else 1))
    c0, c1 = np.array(col, np.float32), np.array(shade, np.float32)
    pat = pattern if pattern is not None else None

    def f(rgb, lum):
        t = hf.smooth(150, 192, lum)[..., None]
        base = c0
        dark = c1
        if pat is not None:
            pa = pat[..., 3:] / 255
            base = c0 * (1 - pa) + pat[..., :3]
            dark = base * (c1 / np.maximum(c0, 1))
        new = dark * (1 - t) + base * t
        if gloves:
            u = hf.smooth(100, 146, lum)[..., None]
            gv = np.array(gloves, np.float32) * (0.82 + 0.18 * u)
            new = new * (1 - ends[..., None]) + gv * ends[..., None]
        lift = hf.smooth(200, 226, lum)[..., None] * belly
        new = new * (1 - lift) + (255 - (255 - new) * 0.45) * lift
        return new, area * np.where(ends > 0.5, hf.smooth(88, 118, lum), hf.smooth(92, 146, lum)) if gloves else area * hf.smooth(92, 146, lum)

    return f


# ---------------------------------------------------------------- 친구들


def clover(s: Suit):
    c = s.hat
    P = lambda a, k=1.0: (586 + 186 * k * math.cos(math.radians(a)), 46 + 40 * k * math.sin(math.radians(a)) - 10 * math.cos(math.radians(a)))
    # 머리 뒤로 넘어가는 화관
    v = [P(a) for a in range(180, 361, 6)]
    s.back.line(v, 17, (70, 96, 44)); s.back.line(v, 8, (112, 156, 72))
    for a, d in ((196, 215), (214, 250), (232, 215), (250, 262), (268, 240), (286, 300), (304, 272), (322, 325), (340, 290)):
        x, y = P(a)
        leaf(s.back, x, y + 3, 46, d, (92, 164, 76))
    v = [P(a) for a in range(-6, 189, 6)]
    c.line(v, 17, (70, 96, 44)); c.line(v, 8, (134, 176, 80))
    for i, a in enumerate(range(0, 184, 13)):
        x, y = P(a)
        leaf(c, x, y, 50, (a + 90 if i % 2 else a - 90) + (34 if i % 2 else -34) * (1 if a < 90 else -1), (112, 188, 84) if i % 3 else (150, 208, 96))
    for a, r in ((178, 34), (128, 30), (6, 30)):
        x, y = P(a); daisy(c, x, y, r)
    x, y = P(40); clover_leaf4(c, x, y - 6, 52, 14, (136, 208, 100), 7)
    x, y = P(154); clover_leaf4(c, x, y - 4, 48, -20, (104, 186, 88), 7)
    x, y = P(94); clover_leaf4(c, x - 4, y - 34, 84, 8)
    x, y = P(66); daisy(c, x + 4, y + 4, 26, (255, 214, 224))
    # 손에 든 클로버 한 줄기
    h = s.hold
    st = O((470, 668), (492, 600), (540, 540), (586, 508))
    h.line(st, 19, (58, 96, 44)); h.line(st, 9, (128, 190, 88))
    clover_leaf4(h, 596, 492, 82, 24, (124, 204, 94))
    s.ear = True


def straw(s: Suit):
    c = s.hat
    ST, SD = (248, 212, 122), (206, 154, 70)
    cx, cy = 592, 58

    def brim_pat(p):
        for k in (0.94, 0.86, 0.78, 0.70, 0.62):
            p.line([(cx + 302 * k * math.cos(t), cy + 68 * k * math.sin(t)) for t in np.linspace(0, TAU, 90)], 2.6, SD)
        for i in range(66):
            t = TAU * i / 66
            f = lambda k, o=0.0: (cx + 302 * k * math.cos(t + o), cy + 68 * k * math.sin(t + o))
            p.line([f(0.55), f(1.0, 0.05 if i % 2 else -0.05)], 2.6, SD if i % 2 else mix(ST, SD, 0.5))

    rnd = random.Random(4)
    edge = [(cx + (302 + rnd.uniform(-4, 5)) * math.cos(t), cy + (68 + rnd.uniform(-2, 3)) * math.sin(t)) for t in np.linspace(0, TAU, 46)[:-1]]
    c.shape(rot(catmull(edge, n=5), cx, cy, -3), ST, dep=18, hdep=8, sh=0.8, pat=brim_pat)
    for a in (28, 62, 118, 150, 200):  # 삐져나온 밀짚
        t = math.radians(a); x, y = cx + 300 * math.cos(t), cy + 68 * math.sin(t) - (cx + 300 * math.cos(t) - cx) * 0.052
        c.line([(x, y), (x + 24 * math.cos(t) + 6, y + 14 * math.sin(t))], 8, OL); c.line([(x - 3 * math.cos(t), y), (x + 21 * math.cos(t) + 5, y + 12 * math.sin(t))], 4, ST)
    crown = O((446, 46), (450, -20), (476, -92), (528, -126), (598, -120), (660, -132), (706, -98), (730, -28), (738, 30)) + O((738, 30), (680, 56), (592, 68), (500, 62), (446, 46))

    def crown_pat(p):
        for i in range(-3, 24):
            p.line(O((430 + i * 18, -150), (424 + i * 18, -40), (440 + i * 18, 90)), 2.8, SD if i % 2 else mix(ST, SD, 0.55))
        for j in range(9):
            y = -112 + j * 22
            p.line(O((430, y), (590, y + 20), (750, y - 6)), 2.8, SD)
            for i in range(9):
                x = 440 + i * 36 + (j % 2) * 18
                p.line([(x, y + 12), (x + 14, y + 13)], 6, mix(ST, (255, 246, 200), 0.6))

    c.shape(crown, ST, dep=30, hdep=9, sh=0.78, pat=crown_pat)
    folds(c, [((520, -118), (580, -96), (640, -120))], SD, 7)
    rib = O((444, 4), (520, 24), (596, 28), (670, 20), (734, -8)) + O((740, 34), (680, 60), (592, 72), (500, 66), (442, 48))

    def rp(p):
        for i in range(12):
            p.ell(452 + i * 27, 30 + 14 * math.sin(math.pi * (i + 0.5) / 12) - i * 1.2, 5.4, 5.4, (255, 244, 232))

    c.shape(rib, (226, 82, 70), dep=14, hdep=5, sh=0.78, pat=rp)
    # 띠에 꽂은 들꽃
    leaf(c, 690, 22, 50, -40); leaf(c, 676, 32, 46, 200)
    daisy(c, 690, 16, 40)
    # 목 손수건(체크)
    def gingham(p):
        for i in range(-2, 22):
            p.line([(260 + i * 36, 340), (200 + i * 36, 620)], 15, (112, 164, 226))
        for j in range(9):
            p.line(O((260, 360 + j * 36), (560, 420 + j * 36), (880, 340 + j * 36)), 15, (92, 146, 214))

    bandana(s.neck, (232, 244, 255), gingham)
    # 입에 문 풀잎
    m = s.top
    q = O((656, 268), (604, 284), (556, 276), (522, 250))
    m.line(q, 11, (58, 96, 44)); m.line(q, 5, (150, 200, 90))
    leaf(m, 530, 256, 46, 214, (140, 204, 96), 6)
    # 갓 뽑은 당근
    h = s.hold
    for d, l in ((-66, 84), (-42, 92), (-92, 78), (-18, 74)):
        t = math.radians(d); x, y = 516, 596
        e = (x + l * math.cos(t), y + l * math.sin(t))
        h.line(O((x, y), ((x + e[0]) / 2 + 6, (y + e[1]) / 2), e), 14, (58, 96, 44)); h.line(O((x, y), ((x + e[0]) / 2 + 6, (y + e[1]) / 2), e), 7, (118, 192, 86))
        leaf(h, e[0] - 14 * math.cos(t), e[1] - 14 * math.sin(t), 44, d - 34, (118, 192, 86), 6); leaf(h, e[0] - 14 * math.cos(t), e[1] - 14 * math.sin(t), 44, d + 30, (140, 206, 96), 6)

    def cp(p):
        for a, b, w in (((478, 602), (506, 622), 5), ((470, 690), (444, 672), 5), ((432, 706), (452, 716), 5), ((504, 660), (484, 646), 5), ((420, 748), (404, 736), 5)):
            p.line([a, b], w, (214, 104, 40))

    h.shape(C((486, 584), (524, 588), (542, 616), (526, 656), (486, 706), (430, 764), (388, 794), (384, 780), (408, 722), (446, 648), (462, 600)), (248, 146, 66), dep=20, hdep=8, sh=0.8, pat=cp)


def scarf(s: Suit):
    n = s.neck
    R, RD = (226, 74, 66), (178, 44, 48)

    def knit(p, pts_u, pts_l, stripes, step=15):
        u, l = O(*pts_u), O(*pts_l)
        N = len(u) - 1
        for a, b in stripes:
            ia, ib = int(a * N), int(b * N)
            p.poly(u[ia : ib + 1] + l[ia : ib + 1][::-1], (255, 246, 234))
        for j in range(7):  # 뜨개 코
            q = lerp_curve(u, l, (j + 0.5) / 7)
            for i in range(1, N, 3):
                (x, y), (x2, y2) = q[i], q[min(N, i + 1)]
                a = i / N
                w = any(s0 <= a <= s1 for s0, s1 in stripes)
                col = (232, 206, 190) if w else (200, 54, 54)
                p.line([(x - 5, y - 4), (x, y + 3), (x + 5, y - 4)], 2.4, col)

    # 늘어뜨린 끝
    def tail(cx0, y0, cx1, y1, w, deg_col=R):
        U = [(cx0 - w * 0.8, y0), (cx0 - w, (y0 + y1) / 2), (cx1 - w * 1.05, y1)]
        L = [(cx0 + w * 0.8, y0), (cx0 + w, (y0 + y1) / 2), (cx1 + w * 1.05, y1)]
        for i in range(6):  # 술
            t = i / 5
            x = U[-1][0] + 8 + (L[-1][0] - U[-1][0] - 16) * t
            n.line(O((x, y1 - 4), (x + (-3 if i % 2 else 3), y1 + 20), (x + (t - 0.5) * 14, y1 + 38)), 17, OL)
        for i in range(6):
            t = i / 5
            x = U[-1][0] + 8 + (L[-1][0] - U[-1][0] - 16) * t
            n.line(O((x, y1 - 4), (x + (-3 if i % 2 else 3), y1 + 20), (x + (t - 0.5) * 14, y1 + 36)), 8, (255, 246, 234) if i % 2 else R)
        n.shape(O(*U) + O(*L)[::-1], R, dep=18, hdep=7, sh=0.78, pat=lambda p: knit2(p, U, L))

    def knit2(p, U, L):
        u, l = O(*U), O(*L)
        N = len(u) - 1
        st = ((0.34, 0.52), (0.7, 0.88))
        for a, b in st:
            ia, ib = int(a * N), int(b * N)
            p.poly(u[ia : ib + 1] + l[ia : ib + 1][::-1], (255, 246, 234))
        for i in range(1, N, 3):
            for j in range(7):
                (x, y), (x2, y2) = u[i], l[i]
                t = (j + 0.5) / 7
                X, Y = x + (x2 - x) * t, y + (y2 - y) * t
                w = any(a <= i / N <= b for a, b in st)
                p.line([(X - 5, Y - 4), (X, Y + 3), (X + 5, Y - 4)], 2.4, (232, 206, 190) if w else (200, 54, 54))

    tail(690, 490, 736, 676, 40); tail(646, 500, 652, 730, 44)
    U, L = ring(-0.12), ring(1.1)
    band(n, U, L, R, pat=lambda p: knit(p, U, L, ((0.1, 0.2), (0.32, 0.42), (0.54, 0.64), (0.8, 0.9))), dep=30, bulge=20)
    folds(n, [((330, 392), (430, 440), (520, 458)), ((820, 408), (760, 440), (700, 452))], RD, 7)
    k = C((614, 440), (664, 428), (712, 440), (724, 482), (712, 524), (664, 538), (616, 528), (602, 486))
    n.shape(k, R, dep=26, hdep=8, sh=0.76, pat=lambda p: [p.line([(x - 5 + (j % 2) * 8, y - 4), (x + (j % 2) * 8, y + 3), (x + 5 + (j % 2) * 8, y - 4)], 2.4, (200, 54, 54)) for j, y in enumerate(range(444, 545, 13)) for x in range(608, 728, 16)])
    folds(n, [((636, 452), (648, 486), (638, 516)), ((694, 454), (684, 486), (692, 512))], RD, 6)
    # 김이 나는 코코아
    h = s.hold
    X = lambda pts: [(x + 40, y + 6) for x, y in pts]
    h.line(X(O((506, 566), (566, 560), (582, 606), (566, 650), (506, 648))), 34, OL); h.line(X(O((506, 566), (564, 562), (578, 606), (562, 646), (506, 644))), 16, (120, 178, 226))
    h.shape(X(O((420, 556), (424, 640), (438, 684), (480, 694), (522, 684), (536, 640), (540, 556))), (134, 190, 234), dep=22, hdep=8, sh=0.78, tint=(0.92, 0.96, 1.0), pat=lambda p: p.line(X([(410, 666), (550, 666)]), 12, (255, 250, 242)))
    h.shape(E(520, 560, 61, 20), (255, 250, 242), dep=8, hdep=3)
    h.shape(E(520, 563, 48, 13), (150, 92, 62), lw=5, dep=6, hdep=0, hi=0)
    for x, y in ((502, 556), (530, 552), (550, 560)):
        h.shape(rrect(x - 13, y - 11, x + 13, y + 9, 6), WHITE, lw=5, dep=6, hdep=2, sh=0.86)
    h.shape(heart_pts(553, 632, 15, 6), (255, 250, 242), lw=0, line=None, dep=3, hdep=1)
    for i, x in enumerate((500, 538)):
        d = (0, 3, 8, -7)[s.k] * (1 if i else -1)
        h.line(O((x, 532), (x + 10 + d, 512), (x - 4 - d, 492), (x + 6 + d, 470)), 9, (255, 255, 255), 3, alpha=0.8)
    # 귀마개
    c = s.hat
    hb = O((418, 104), (446, 52), (510, 27), (592, 18), (668, 26), (726, 52), (766, 92))
    c.line(hb, 40, OL); c.line(hb, 23, R); c.line([(x - 1, y - 5) for x, y in hb], 6, (255, 156, 140))
    s.ear = False
    t = s.top
    for x, y, rx, ry, sd in ((782, 82, 34, 50, 5), (416, 108, 64, 70, 2)):
        t.shape(bumps(x, y, rx, ry, 13 if rx > 50 else 11, 0.13, 0, sd), (255, 250, 244), dep=26, hdep=6, soft=9, sh=0.86, hi=0.3, tint=(1, 0.93, 0.95))
        rnd = random.Random(sd)
        for _ in range(int(rx / 3.4)):
            a, k = rnd.uniform(0, TAU), rnd.uniform(0.2, 0.8)
            X, Y = x + rx * k * math.cos(a), y + ry * k * math.sin(a)
            t.line(O((X - 8, Y - 3), (X, Y + 4), (X + 8, Y - 2)), 4, (232, 204, 206), 3)
        for a in range(0, 360, 60):  # 눈꽃
            r = rx * 0.36
            u = math.radians(a)
            t.line([(x, y), (x + r * math.sin(u) * (rx / ry), y - r * math.cos(u))], 6, (236, 108, 100))
            if rx > 50:
                for d in (-0.5, 0.5):
                    q = (x + r * 0.62 * math.sin(u), y - r * 0.62 * math.cos(u))
                    t.line([q, (q[0] + 10 * math.sin(u + d), q[1] - 10 * math.cos(u + d))], 4.4, (236, 108, 100))


def chef(s: Suit):
    c = s.hat
    W1, SHD = (255, 252, 246), (222, 214, 226)
    puff = catmull([(486, -4), (440, -26), (420, -82), (452, -136), (512, -150), (540, -188), (610, -204), (668, -178), (690, -150), (748, -140), (776, -92), (752, -38), (704, -12), (600, 10)], n=14)
    c.shape(puff, W1, dep=36, hdep=8, soft=9, sh=0.88, hi=0.2, tint=(0.98, 0.96, 1.03))
    folds(c, [((512, -150), (524, -120), (516, -92)), ((690, -150), (672, -124), (678, -98)), ((520, -6), (512, -44), (524, -78)), ((566, 2), (562, -40), (572, -72)), ((622, 2), (626, -40), (618, -72)), ((672, -8), (682, -48), (672, -80))], (176, 156, 176), 7)
    bnd = O((478, -22), (540, -6), (598, -2), (656, -8), (714, -28)) + O((722, 60), (660, 84), (596, 90), (532, 86), (470, 66))

    def bp(p):
        for i in range(9):
            x = 492 + i * 27
            p.line([(x, -30), (x - 2 + i * 0.5, 96)], 3.4, SHD)
        p.poly(O((470, 38), (540, 58), (598, 62), (660, 56), (724, 34)) + O((724, 52), (660, 74), (596, 80), (532, 76), (468, 56)), (232, 92, 78))

    c.shape(bnd, W1, dep=18, hdep=6, sh=0.86, hi=0.2, pat=bp, tint=(0.98, 0.96, 1.03))
    # 앞치마
    n = s.neck
    ap = O((588, 488), (650, 500), (764, 484)) + O((772, 540), (812, 612), (868, 660)) + O((878, 740), (866, 820), (826, 872)) + O((760, 892), (650, 900), (548, 884)) + O((520, 820), (508, 740), (512, 664)) + O((556, 620), (580, 556))
    st = lambda p: [p.line([(500 + i * 30, 470), (490 + i * 31, 920)], 3, (232, 224, 230)) for i in range(14)]
    strap = O((588, 494), (576, 470), (570, 452))
    for q in (strap, O((764, 490), (776, 456), (778, 440))):
        n.line(q, 30, OL); n.line(q, 14, W1)
    n.shape(ap, W1, dep=26, hdep=8, sh=0.88, hi=0.2, pat=st, tint=(0.98, 0.95, 1.02))
    # 허리끈
    wb = O((510, 676), (600, 700), (700, 698), (874, 656)) + O((878, 690), (704, 730), (600, 732), (508, 708))
    n.shape(wb, (232, 92, 78), lw=7, dep=12, hdep=4, sh=0.8)
    # 주머니: 발자국 자수
    pk = O((622, 762), (690, 768), (786, 756)) + O((784, 800), (764, 838), (706, 846), (648, 840), (626, 806))
    n.shape(pk, (255, 246, 232), lw=7, dep=14, hdep=4, sh=0.88)
    n.line([(630, 776), (690, 782), (780, 770)], 3, (232, 150, 130))
    for x, y, r, ry in ((706, 822, 15, 12), (684, 803, 6, 8), (699, 795, 6, 8), (715, 794, 6, 8), (730, 801, 6, 8)):
        n.dot(x, y, r, (232, 122, 104), ry)
    # 빨간 스카프 매듭
    band(n, ring(0.05), ring(0.6), (232, 92, 78), dep=16)
    for q in (C((640, 470), (600, 500), (572, 552), (600, 556), (640, 530), (664, 490)), C((654, 470), (700, 494), (738, 536), (706, 548), (664, 520), (640, 488))):
        n.shape(q, (232, 92, 78), dep=14, hdep=5, sh=0.78)
    n.shape(E(650, 474, 27, 25), (240, 108, 92), dep=14, hdep=5, sh=0.78)
    # 한 입 베어 문 쌀과자
    h = s.hold
    x, y, r = 532, 588, 74
    pts = [(x + r * math.cos(t), y + r * 0.97 * math.sin(t)) for t in np.linspace(0, TAU, 80)]
    bites = [(x + 54, y - 52, 24), (x + 74, y - 22, 20), (x + 26, y - 74, 20)]
    out = []
    for px, py in pts:
        for bx, by, br in bites:
            d = math.hypot(px - bx, py - by)
            if d < br:
                px, py = bx + (px - bx) / max(d, 1) * br, by + (py - by) / max(d, 1) * br
                t = math.atan2(py - y, px - x)
                k = math.hypot(bx - x, by - y)
                px, py = bx - math.cos(t) * br * 0.86, by - math.sin(t) * br * 0.86
        out.append((px, py))

    def rp(p):
        rnd = random.Random(3)
        p.ell(x, y, r * 0.8, r * 0.78, (250, 226, 172))
        for _ in range(70):
            a, d = rnd.uniform(0, TAU), r * 0.9 * math.sqrt(rnd.random())
            q = (x + d * math.cos(a), y + d * math.sin(a))
            p.ell(q[0] + 1.5, q[1] + 2, 6, 4.4, (222, 176, 110), rnd.uniform(0, 180)); p.ell(*q, 5, 3.6, (255, 242, 206), rnd.uniform(0, 180))

    h.shape(out, (243, 212, 150), dep=16, hdep=7, sh=0.82, pat=rp)
    s.fur = (1.02, 1.03, 1.06)


def berry(s: Suit):
    c = s.hat
    R = (238, 78, 88)
    cap = O((388, 150), (372, 84), (400, 0), (470, -76), (560, -112), (650, -108), (728, -64), (770, 10), (782, 92)) + O((782, 92), (750, 98), (690, 108), (590, 122), (480, 142), (388, 150))

    def seeds(p):
        for j, y in enumerate(range(-86, 150, 44)):
            for i in range(9):
                x = 396 + i * 54 + (j % 2) * 27
                X = 590 + (x - 590) * (1.0 - 0.0006 * abs(y))
                p.ell(X + 2, y + 3, 8.6, 11.6, (186, 40, 62)); p.ell(X, y, 6.6, 9.6, (255, 224, 130)); p.ell(X - 2, y - 3, 2.2, 3.4, (255, 250, 220))

    c.shape(cap, R, dep=46, hdep=12, soft=14, sh=0.76, hi=0.42, pat=seeds, grad=[(0, (255, 112, 108)), (0.5, R), (1, (222, 58, 78))], hicol=(255, 206, 196))
    c.flat(rot(E(470, -8, 20, 52), 470, -8, 38), (255, 230, 222), 0.5, 5)
    # 챙 테(연분홍 골지)
    U = [(382, 108), (420, 112), (490, 106), (590, 88), (690, 70), (750, 60), (778, 62)]
    L = [(382, 148), (424, 154), (492, 147), (590, 128), (690, 109), (756, 100), (792, 106)]
    def rib(p):
        u, l = O(*U), O(*L)
        for i in range(2, len(u), 3):
            p.line([u[i], l[i]], 4, (240, 184, 190))
    band(c, U, L, (255, 232, 232), pat=rib, dep=12, hdep=5, sh=0.86)
    # 꼭지 잎
    LG = (116, 192, 86)
    for d, l in ((176, 118), (4, 118), (150, 112), (30, 112), (120, 100), (62, 100), (92, 92)):
        t = math.radians(d); x, y = 600, -104
        N = (-math.sin(t), math.cos(t))
        tip = (x + l * math.cos(t), y + l * 0.72 * math.sin(t) + 16)
        mid = ((x + tip[0]) / 2, (y + tip[1]) / 2 - 8)
        pts = C((x, y - 6), (mid[0] + N[0] * 25, mid[1] + N[1] * 22), tip, (mid[0] - N[0] * 25, mid[1] - N[1] * 22))
        c.shape(pts, LG, lw=8, dep=14, hdep=6, sh=0.8, hi=0.45, line=(58, 96, 44), tint=(0.94, 1, 0.86), pat=lambda p, m=mid, q=tip: p.line(O((x, y), m, (m[0] * 0.2 + q[0] * 0.8, m[1] * 0.2 + q[1] * 0.8)), 4, (78, 146, 62)))
    st = O((600, -104), (604, -146), (630, -178))
    c.line(st, 32, (58, 96, 44)); c.line(st, 16, (134, 200, 96)); c.line([(x - 4, y) for x, y in st[4:-6]], 5, (206, 240, 160))
    c.shape(E(600, -108, 26, 17), (134, 204, 96), lw=8, dep=9, hdep=4, line=(58, 96, 44), tint=(0.94, 1, 0.86))
    # 딸기꽃
    fx, fy = 716, 56
    leaf(s.top, fx + 12, fy + 6, 48, 30); leaf(s.top, fx - 8, fy + 8, 46, 150)
    for dr, col in ((6, OL), (0, WHITE)):
        for i in range(5):
            a = TAU * i / 5 - math.pi / 2
            s.top.dot(fx + 21 * math.cos(a), fy + 21 * math.sin(a), 17 + dr, col)
    s.top.shape(E(fx, fy, 12), G, lw=4, dep=8, soft=1.5, hdep=2)
    # 잎사귀 목깃
    n = s.neck
    pts = [(318, 402), (350, 428), (408, 448), (478, 462), (548, 470), (622, 472), (694, 464), (758, 442), (810, 404)]
    for i in (0, 8, 1, 7, 2, 6, 3, 5, 4):
        x, y = pts[i]; a = 90 + (4 - i) * 9; t = math.radians(a)
        tip = (x + 92 * math.cos(t), y + 92 * math.sin(t)); N = (-math.sin(t), math.cos(t))
        q = C((x + N[0] * 34, y - 26 + N[1] * 10), (x + N[0] * 42 + 34 * math.cos(t), y + 34 + N[1] * 42), tip, (x - N[0] * 42 + 34 * math.cos(t), y + 34 - N[1] * 42), (x - N[0] * 34, y - 26 - N[1] * 10))
        n.shape(q, (124, 198, 90) if i % 2 else (104, 182, 82), lw=8, dep=18, hdep=6, sh=0.8, hi=0.4, line=(58, 96, 44), tint=(0.94, 1, 0.86), pat=lambda p, x=x, y=y, tip=tip: p.line([(x, y), (x * 0.25 + tip[0] * 0.75, y * 0.25 + tip[1] * 0.75)], 4.5, (74, 142, 62)))
    band(n, ring(0.0), ring(0.45), (150, 212, 104), dep=12, hdep=5, line=(58, 96, 44), tint=(0.94, 1, 0.86))
    # 손에 든 작은 딸기
    h = s.hold
    b = C((506, 566), (566, 560), (596, 592), (584, 640), (548, 688), (524, 696), (492, 668), (474, 624), (478, 584))
    h.shape(b, R, dep=22, hdep=8, sh=0.76, pat=lambda p: [p.ell(x, y, 4.4, 6.6, (255, 224, 130)) for x, y in ((520, 600), (552, 594), (578, 612), (536, 630), (564, 642), (512, 644), (540, 666))])
    for d in (170, 130, 90, 50, 10):
        leaf(h, 536, 566, 46, d, (124, 198, 90), 6)
    h.line([(536, 564), (546, 534)], 14, (58, 96, 44)); h.line([(536, 562), (545, 537)], 6, (150, 208, 104))
    s.fur = (1.02, 0.985, 1.0)


def bee(s: Suit):
    k = s.k
    Y, B = (255, 206, 84), (126, 82, 60)
    # 몸 줄무늬
    L = Lay()
    arm = mask([(334, 470), (336, 524), (352, 560), (384, 604), (430, 642), (470, 640), (502, 600), (494, 552), (484, 486)], 0.5)
    for y in (560, 700, 836):
        q = O((180, y - 34), (420, y + 6), (600, y + 18), (780, y), (960, y - 50))
        L.line(q, 62, B)
    pat = L.a * (1 - arm)[..., None]
    s.dye = dye_cloth(Y, (236, 168, 62), pattern=pat, belly=0.12)
    s.fur = (1.02, 1.01, 0.97)
    # 날개: 프레임마다 각도와 크기가 다르다
    flap = {0: (0, 1.0), 1: (6, 0.96), 2: (-14, 1.0), 3: (12, 0.84)}[k]
    b = s.back
    for ox, oy, l, w, a in ((330, 520, 190, 66, 206), (338, 486, 226, 88, 236)):
        a = a + flap[0]
        t = math.radians(a)
        R = lambda u, v: (ox + 8 + l * u * math.cos(t) - w * v * flap[1] * math.sin(t), oy + l * u * math.sin(t) + w * v * flap[1] * math.cos(t))
        pts = C(R(-0.1, 0), R(0.2, -0.62), R(0.62, -1.0), R(0.96, -0.55), R(1.0, 0.18), R(0.72, 0.74), R(0.3, 0.52))

        def pat_w(p):
            for v in (-0.62, -0.2, 0.3):
                p.line(O(R(0.1, 0), R(0.5, v), R(0.88, v * 1.05)), 4.6, (150, 196, 226))
            p.line(O(R(0.52, -0.7), R(0.6, -0.1), R(0.54, 0.5)), 4, (150, 196, 226))

        b.shape(pts, (214, 238, 252), dep=20, hdep=10, sh=0.86, hi=0.7, pat=pat_w, tint=(0.96, 1.0, 1.04), grad=[(0, (240, 250, 255)), (1, (190, 224, 248))])
        b.flat(C(R(0.62, -0.72), R(0.86, -0.5), R(0.9, -0.2), R(0.76, -0.44)), WHITE, 0.85, 1.5)
    # 더듬이 머리띠
    c = s.hat
    sway = {0: 0, 1: 0, 2: 5, 3: -6}[k]
    for x0, x1, x2, sg in ((520, 486, 436, -1), (650, 676, 730, 1)):
        q = O((x0, 36), (x1, -56), (x2 + sway, -128))
        c.line(q, 19, OL); c.line(q, 7, (150, 104, 78))
        x, y = q[-1]
        c.shape(E(x, y - 14, 35), Y, dep=20, hdep=7, sh=0.78)
        c.dot(x - 11, y - 27, 9, WHITE, 6, -30, 0.95)
    hb = O((440, 88), (468, 58), (520, 38), (592, 30), (660, 37), (716, 60), (752, 96))
    c.line(hb, 38, OL); c.line(hb, 21, B); c.line([(x - 1, y - 4) for x, y in hb], 5, (190, 140, 108))
    # 복슬 목깃
    n = s.neck
    u, l = O(*NECK_U), O(*NECK_L)
    mid = lerp_curve(u, l, 0.45)
    out = Lay()
    idx = np.linspace(0, len(mid) - 1, 11).astype(int)
    for rr, col in ((45, OL), (36, None)):
        for j, i in enumerate(idx):
            x, y = mid[i]
            if col:
                n.dot(x, y, rr, col)
            else:
                n.dot(x, y + 4, rr, (236, 208, 178)); n.dot(x - 1, y - 3, rr - 4, (255, 246, 226))
    for j in range(len(idx) - 1):
        n.dot(*mid[(idx[j] + idx[j + 1]) // 2], 30, (255, 246, 226))
    rnd = random.Random(2)
    for i in idx:
        x, y = mid[i]
        n.line(O((x - 13, y + 14), (x, y + 24), (x + 14, y + 13)), 5, (222, 186, 150), 3)
        n.line(O((x - 10, y - 14), (x - 2, y - 8), (x + 8, y - 15)), 4, (238, 214, 184), 3)
    # 꿀단지
    h = s.hold
    pot = O((482, 566), (460, 602), (458, 652), (484, 700), (520, 714), (560, 714), (598, 698), (620, 650), (616, 600), (594, 562))
    h.shape(pot, (226, 146, 74), dep=26, hdep=8, sh=0.78)
    h.shape(rrect(466, 536, 610, 574, 15), (240, 170, 96), dep=12, hdep=5, sh=0.8)
    h.shape(C((474, 540), (538, 524), (604, 540), (610, 560), (596, 580), (584, 606), (572, 584), (552, 578), (540, 620), (526, 634), (514, 616), (510, 582), (488, 578), (468, 558)), (255, 200, 62), dep=12, hdep=6, sh=0.84, hi=0.75)
    h.dot(498, 552, 13, WHITE, 5, -8, 0.9)
    h.shape(C((556, 634), (578, 632), (592, 652), (578, 676), (556, 676), (544, 654)), (255, 240, 206), lw=5, dep=6, hdep=2)
    h.shape(heart_pts(568, 655, 9), (236, 104, 92), lw=0, dep=2, hdep=1, line=None)


def painter(s: Suit):
    c = s.hat
    B = (92, 132, 206)
    ber = C((408, 56), (396, 0), (436, -56), (520, -92), (620, -104), (716, -84), (782, -36), (796, 16), (756, 48), (690, 60), (600, 74), (500, 82))
    c.shape(ber, B, dep=40, hdep=11, soft=11, sh=0.76, hi=0.42, tint=(0.92, 0.94, 1.0))
    folds(c, [((470, 60), (478, 20), (520, -14)), ((740, 40), (738, 6), (704, -26)), ((560, 66), (566, 40), (586, 20))], (58, 82, 146), 7)
    c.flat(rot(E(540, -52, 52, 14), 540, -52, -22), (214, 230, 255), 0.5, 5)
    st = O((612, -98), (616, -122), (634, -138)); c.line(st, 24, OL); c.line(st, 9, (122, 160, 226))
    U, L = [(436, 62), (520, 74), (600, 70), (690, 54), (744, 36)], [(440, 96), (520, 108), (602, 104), (694, 88), (750, 68)]
    band(c, U, L, (72, 106, 178), dep=10, hdep=5, sh=0.8, tint=(0.92, 0.94, 1.0))
    # 모자에 튄 물감
    for x, y, r, col in ((646, -40, 17, (255, 206, 92)), (674, -58, 8, (255, 206, 92)), (460, -6, 13, (246, 128, 138)), (690, 4, 9, (150, 214, 130))):
        c.dot(x, y, r, col, r * 0.8, -20); c.dot(x - r * 0.3, y - r * 0.3, r * 0.3, WHITE, alpha=0.8)
    # 줄무늬 옷 + 멜빵 앞치마 대신 큰 리본
    st = Lay()
    for y in range(470, 960, 62):
        st.line(O((180, y - 34), (420, y + 6), (600, y + 18), (780, y), (960, y - 50)), 24, (104, 142, 212))
    arm = mask([(334, 470), (336, 524), (352, 560), (384, 604), (430, 642), (470, 640), (502, 600), (494, 552), (484, 486)], 0.5)
    sl = Lay()
    for i in range(5):
        x, y = 392 - 2 * i, 470 + i * 40
        sl.line(O((300, y - 14 + i * 14), (400, y + 10), (510, y - 14)), 22, (104, 142, 212))
    pat = st.a * (1 - arm)[..., None] + sl.a * arm[..., None]
    s.dye = dye_cloth((255, 250, 240), (226, 206, 204), pattern=pat, belly=0.0)
    n = s.neck
    band(n, ring(0.05), ring(0.58), (240, 104, 96), dep=16)
    for q in (C((640, 478), (590, 440), (536, 440), (520, 480), (536, 526), (588, 524)), C((656, 478), (704, 434), (756, 430), (776, 466), (764, 514), (712, 520))):
        n.shape(q, (244, 116, 106), dep=22, hdep=8, sh=0.76)
    for q in (C((632, 492), (610, 540), (586, 592), (622, 584), (650, 596), (656, 540), (654, 496)), C((652, 492), (676, 536), (716, 580), (728, 548), (752, 540), (708, 504), (668, 480))):
        n.shape(q, (236, 98, 92), dep=16, hdep=7, sh=0.78)
    folds(n, [((622, 478), (584, 474), (556, 486)), ((676, 474), (712, 466), (738, 472))], (176, 58, 62), 6)
    n.shape(C((622, 456), (650, 450), (676, 458), (682, 480), (672, 504), (646, 508), (622, 500), (616, 478)), (248, 128, 116), dep=14, hdep=6, sh=0.78)
    # 팔레트와 붓
    h = s.hold
    def brush(x0, y0, x1, y1, tip, w=15):
        d = math.hypot(x1 - x0, y1 - y0); ux, uy = (x1 - x0) / d, (y1 - y0) / d
        R = lambda u, v: (x0 + ux * u - uy * v, y0 + uy * u + ux * v)
        h.shape([R(0, -w * 0.34), R(d * 0.7, -w * 0.62), R(d * 0.7, w * 0.62), R(0, w * 0.34)], (236, 170, 96), lw=7, dep=6, hdep=3)
        h.shape([R(d * 0.68, -w * 0.72), R(d * 0.86, -w * 0.86), R(d * 0.86, w * 0.86), R(d * 0.68, w * 0.72)], (214, 220, 232), lw=7, dep=8, hdep=3)
        h.line([R(d * 0.77, -w * 0.6), R(d * 0.77, w * 0.6)], 3, (150, 150, 170))
        h.shape(C(R(d * 0.86, -w * 0.8), R(d * 1.0, -w * 1.25), R(d * 1.16, -w * 0.7), R(d * 1.32, w * 0.2), R(d * 1.12, w * 1.05), R(d * 0.98, w * 1.2), R(d * 0.86, w * 0.8)), tip, lw=7, dep=12, hdep=5, sh=0.8, hi=0.6)
    brush(482, 700, 560, 548, (255, 206, 92)); brush(470, 690, 484, 552, (246, 122, 140), 14)
    pl = C((478, 640), (520, 610), (590, 598), (670, 610), (722, 650), (724, 706), (690, 744), (640, 738), (612, 752), (590, 782), (530, 774), (482, 730), (464, 684))
    h.shape(pl, (240, 190, 126), dep=18, hdep=8, sh=0.8, pat=lambda p: [p.line(O((450, 620 + i * 26), (590, 604 + i * 28), (740, 630 + i * 24)), 3, (226, 168, 102)) for i in range(7)])
    h.shape(E(546, 734, 19, 14, 20), (200, 140, 84), lw=6, dep=8, hdep=0, hi=0)
    for x, y, r, col in ((560, 646, 22, (246, 96, 96)), (614, 634, 20, (255, 206, 80)), (664, 648, 21, (126, 204, 110)), (692, 690, 20, (96, 158, 236)), (640, 696, 17, (186, 130, 226)), (590, 694, 15, WHITE)):
        h.shape(C((x - r, y), (x - r * 0.5, y - r * 0.7), (x + r * 0.4, y - r * 0.8), (x + r, y - r * 0.1), (x + r * 0.7, y + r * 0.7), (x - r * 0.3, y + r * 0.66)), col, lw=4.5, dep=7, hdep=3, soft=2.5, sh=0.78, hi=0.3, line=mix(col, OL, 0.6))
        h.dot(x - r * 0.3, y - r * 0.3, r * 0.26, WHITE, r * 0.16, -20, 0.95)
    # 볼에 묻은 물감
    t = s.top
    t.flat(rot(E(494, 258, 26, 8), 494, 258, -14), (108, 168, 240), 0.95); t.flat(rot(E(502, 276, 19, 6.5), 502, 276, -14), (108, 168, 240), 0.95)


def sleepy(s: Suit):
    c = s.hat
    N, ND = (122, 132, 214), (76, 78, 158)
    ST = (255, 226, 120)
    # 늘어진 모자: 왼쪽으로 접혀 어깨까지 내려온다
    cap = O((782, 92), (774, 10), (730, -60), (650, -108), (540, -128), (430, -108), (336, -44), (276, 50), (254, 152), (262, 204)) + O((262, 204), (290, 208), (316, 196)) + O((316, 196), (330, 128), (358, 76), (396, 44), (404, 90), (388, 146)) + O((388, 146), (480, 134), (590, 114), (690, 98), (782, 92))

    def stars(p):
        for x, y, r, d in ((470, -60, 27, 10), (590, -64, 20, -14), (690, -34, 26, 12), (560, 20, 24, -8), (660, 48, 18, 18), (744, 50, 19, -10), (452, 50, 21, 14), (366, -10, 20, -20), (300, 86, 18, 20), (756, -4, 9, 0)):
            p.poly(fat_star(x + 2, y + 3, r, d), (92, 98, 184)); p.poly(fat_star(x, y, r, d), ST)
            p.line([(x - r * 0.3, y - r * 0.3), (x - r * 0.1, y - r * 0.42)], 4, (255, 250, 214))
        for x, y in ((520, -92), (630, -10), (510, 90), (404, -58), (330, 40), (620, 90), (716, 78), (282, 150), (540, -34)):
            p.ell(x, y, 4.6, 4.6, (214, 220, 255))

    c.shape(cap, N, dep=34, hdep=11, soft=10, sh=0.76, hi=0.4, pat=stars, tint=(0.94, 0.92, 1.0), grad=[(0, (146, 154, 232)), (1, (108, 116, 202))])
    folds(c, [((398, 44), (424, 4), (470, -22)), ((396, 60), (440, 30), (490, 24)), ((340, 0), (366, -36), (404, -58))], ND, 7)
    # 골지 테
    U = [(380, 104), (420, 108), (490, 102), (590, 84), (690, 64), (750, 54), (778, 56)]
    L = [(382, 150), (424, 156), (492, 149), (590, 130), (690, 111), (756, 101), (794, 107)]
    def rib(p):
        u, l = O(*U), O(*L)
        for i in range(1, len(u), 3):
            p.line([u[i], l[i]], 4.4, (226, 212, 216))
    band(c, U, L, (255, 250, 240), pat=rib, dep=14, hdep=5, sh=0.86)
    # 방울
    c.shape(bumps(284, 236, 46, 44, 11, 0.15, 0, 3), (255, 250, 240), dep=22, hdep=5, soft=8, sh=0.86, hi=0.3, tint=(1, 0.95, 1.0))
    for x, y in ((266, 224), (292, 218), (300, 246), (272, 252)):
        c.line(O((x - 9, y - 3), (x, y + 4), (x + 9, y - 3)), 4, (224, 204, 214), 3)
    # 잠옷
    st = Lay()
    rnd = random.Random(8)
    for x, y, r in ((560, 600, 20), (690, 570, 18), (800, 640, 20), (610, 720, 22), (736, 720, 18), (840, 780, 19), (560, 830, 19), (690, 840, 22), (800, 876, 16), (300, 640, 20), (380, 760, 20), (300, 800, 17), (460, 840, 19), (400, 520, 17), (430, 590, 14), (340, 540, 14), (450, 740, 14), (880, 460, 15), (890, 410, 11)):
        st.flat(fat_star(x, y, r, rnd.uniform(-20, 20)), (255, 236, 160))
    for _ in range(40):
        st.dot(rnd.uniform(240, 880), rnd.uniform(520, 920), 4.4, (238, 242, 255))
    s.dye = dye_cloth((168, 184, 240), (126, 138, 212), pattern=st.a, belly=0.12)
    n = s.neck
    n.line(O((650, 520), (662, 640), (664, 780), (648, 912)), 6, (92, 92, 166))
    for y in (768, 846):
        n.shape(E(684, y, 15), (255, 240, 200), lw=6, dep=9, hdep=3)
        n.dot(680, y, 2.6, OL); n.dot(688, y, 2.6, OL)
    for q in (O(*ring(0.05)[:7]) + O((632, 480), (606, 536), (560, 552), (440, 522), (330, 474), (292, 436), (300, 392)), O(*ring(0.05)[6:]) + O((838, 400), (838, 440), (790, 500), (724, 536), (684, 526), (654, 480))):
        n.shape(q, (255, 250, 242), dep=20, hdep=7, sh=0.86)
    # 별 베개
    h = s.hold
    x, y = 584, 646
    h.shape(fat_star(x, y, 124, -10), (255, 224, 116), dep=30, hdep=10, soft=9, sh=0.82, hi=0.6, pat=lambda p: [p.line([(x + 62 * math.sin(math.radians(a - 10)), y - 62 * math.cos(math.radians(a - 10))), (x + 90 * math.sin(math.radians(a - 10)), y - 90 * math.cos(math.radians(a - 10)))], 4, (240, 190, 84)) for a in range(0, 360, 72)])
    for u in (-26, 26):
        h.line(O((x + u - 11, y - 8 - u * 0.17), (x + u, y - 1 - u * 0.17), (x + u + 11, y - 8 - u * 0.17)), 5.5, OL)
        h.dot(x + u * 1.75, y + 13 - u * 0.3, 12, (250, 150, 124), 8, 0, 0.75)
    h.line(O((x - 9, y + 13), (x - 1, y + 19), (x + 8, y + 11)), 5, OL)
    s.eyes = {0: "blink", 1: "peek", 2: "happy", 3: "happy"}
    # 코골이 Z
    if s.k < 2:
        for x, y, r in ((880, 40, 24), (930, -34, 34)):
            d = 0 if s.k == 0 else 10
            q = [(x - r, y - r - d), (x + r, y - r - 4 - d), (x - r, y + r - d), (x + r, y + r - 4 - d)]
            c2 = s.back
            c2.line(q, r * 0.68, OL); c2.line(q, r * 0.32, (190, 202, 255))


def explorer(s: Suit):
    c = s.hat
    K, KD = (214, 190, 132), (150, 122, 74)
    cx, cy = 594, 60
    brim = rot(C((316, 66), (360, 26), (470, 2), (600, -6), (730, 0), (840, 22), (884, 58), (850, 96), (740, 114), (596, 124), (450, 118), (350, 100)), cx, cy, -3)
    c.shape(brim, K, dep=20, hdep=9, sh=0.78, pat=lambda p: p.line(rot(O((338, 78), (450, 104), (596, 110), (740, 100), (862, 70)), cx, cy, -3), 3.4, KD))
    dome = O((440, 50), (442, -22), (472, -94), (530, -138), (596, -150), (664, -140), (718, -98), (748, -30), (752, 34)) + O((752, 34), (690, 60), (596, 72), (510, 68), (440, 50))

    def dp(p):
        for q in (O((596, -150), (560, -60), (556, 80)), O((596, -150), (490, -90), (468, 60)), O((596, -150), (660, -70), (664, 74)), O((596, -150), (712, -80), (732, 60))):
            p.line(q, 4, KD)
            p.line([(x + 6, y) for x, y in q], 3, (238, 220, 170))
    c.shape(dome, K, dep=40, hdep=11, soft=10, sh=0.77, pat=dp)
    c.shape(E(597, -148, 24, 13), K, lw=8, dep=8, hdep=4)
    for x, y in ((520, -52), (538, -60), (690, -56)):
        c.dot(x, y, 5, KD)
    rib = O((440, 6), (520, 26), (598, 30), (676, 22), (750, -6)) + O((754, 36), (690, 62), (596, 74), (510, 70), (438, 50))
    c.shape(rib, (140, 92, 58), dep=14, hdep=5, sh=0.78)
    c.line(O((448, 40), (520, 58), (598, 62), (680, 54), (746, 28)), 3, (206, 152, 104))
    # 나침반 배지
    c.shape(E(600, 44, 34), G, dep=14, hdep=5, sh=0.76)
    c.shape(E(600, 44, 21), (250, 248, 236), lw=5, dep=7, hdep=0, hi=0, sh=0.86)
    c.flat([(610, 28), (605, 47), (596, 42)], (232, 84, 76)); c.flat([(590, 60), (605, 47), (596, 42)], (92, 132, 190))
    # 스카프
    G1 = (104, 172, 122)
    bandana(s.neck, G1, lambda p: [p.ell(300 + i * 46 + (j % 2) * 23, 380 + j * 30, 6, 6, (222, 244, 214)) for i in range(13) for j in range(8)])
    # 쌍안경
    n = s.neck
    for q in (O((512, 462), (562, 560), (616, 632)), O((800, 410), (790, 540), (752, 628))):
        n.line(q, 23, OL); n.line(q, 11, (170, 112, 70)); n.line([(x - 2, y) for x, y in q], 2.5, (220, 168, 120))
    D, DL = (92, 98, 116), (150, 160, 184)
    n.shape(rrect(650, 640, 720, 688, 12), D, dep=12, hdep=5, sh=0.75, hi=0.3)
    for x, dx in ((628, -6), (742, 6)):
        n.shape(O((x - 30, 622), (x, 616), (x + 30, 622)) + O((x + 34 + dx * .5, 676), (x + 44 + dx, 726)) + O((x + dx, 736), (x - 44 + dx, 726)) + O((x - 34 + dx * .5, 676), (x - 30, 622)), D, dep=22, hdep=8, sh=0.72, hi=0.35, light=(-0.9, -0.4))
        n.shape(E(x, 620, 32, 14), DL, lw=7, dep=8, hdep=3)
        n.shape(E(x + dx, 732, 47, 27), DL, dep=8, hdep=4, sh=0.8)
        n.shape(E(x + dx, 733, 33, 17), (110, 186, 232), lw=6, dep=14, hdep=0, hi=0, sh=0.7, tint=(0.8, 0.9, 1.0))
        n.dot(x + dx - 12, 727, 11, WHITE, 5, -16, 0.9)
    n.shape(E(685, 652, 15), G, lw=6, dep=8, hdep=3)
    # 돋보기
    h = s.hold
    hx, hy = 548, 540
    q = [(452, 700), (512, 596)]
    h.line(q, 42, OL); h.line(q, 25, (186, 108, 66)); h.line([(449, 688), (502, 596)], 6, (232, 164, 110))
    h.shape(E(hx, hy, 76), G, dep=16, hdep=6, sh=0.76)
    h.shape(E(hx, hy, 56), (206, 236, 248), lw=7, dep=26, hdep=0, hi=0, sh=0.86, tint=(0.92, 1.0, 1.05), pat=lambda p: [p.poly([(hx - 60, hy + 26), (hx + 14, hy - 62), (hx + 40, hy - 62), (hx - 60, hy + 56)], (232, 248, 255))])
    h.line(O((hx - 38, hy - 2), (hx - 28, hy - 28), (hx - 4, hy - 40)), 9, WHITE, 5)
    s.fur = (0.985, 0.975, 0.95)


def cape(s, col, lining, trim, pat=None):
    """등 뒤 망토. 옷자락이 양옆으로 퍼진다."""
    s.tail_front = False
    sw = {0: 0, 1: 0, 2: 6, 3: 14}[s.k]
    b = s.back
    out = O((330, 350), (266, 450), (222, 590), (192, 740), (170 - sw * 0.5, 872), (172 - sw * 0.5, 884)) + O((172 - sw * 0.5, 884), (216, 912), (262, 898), (320, 924), (420, 916), (560, 920), (700, 916), (800, 910), (850, 924), (908, 902), (962 + sw, 894)) + O((962 + sw, 894), (960 + sw, 860), (936, 730), (902, 600), (872, 500), (820, 380))
    b.shape(out, col, dep=26, hdep=10, sh=0.74, pat=pat)
    folds(b, [((248, 560), (220, 720), (208, 900)), ((286, 760), (268, 850), (268, 916)), ((900, 660), (916, 780), (916, 906)), ((878, 780), (880, 860), (870, 926))], mix(col, (50, 14, 40), 0.55), 8)
    hem = O((172 - sw * 0.5, 882), (216, 910), (262, 896), (320, 922), (420, 914), (560, 920), (700, 916), (800, 910), (850, 924), (908, 900), (962 + sw, 892))
    b.line(hem, 44, OL)
    b.line(hem, 27, trim)
    b.line([(x, y - 7) for x, y in hem], 6, mix(trim, WHITE, 0.7))
    return hem


def wizard(s: Suit):
    c = s.hat
    V, VD = (136, 92, 204), (84, 50, 140)

    def night(p):
        for x, y, r, d in ((214, 720, 20, 10), (196, 830, 15, -12), (238, 620, 13, 0), (926, 800, 18, 12), (904, 690, 13, -8), (940, 868, 11, 0)):
            p.poly(fat_star(x, y, r, d), GL)

    cape(s, (108, 74, 180), (190, 150, 240), G, night)
    cx, cy = 594, 62
    brim = rot(C((290, 64), (340, 22), (460, 0), (596, -8), (732, 0), (850, 22), (902, 62), (858, 102), (740, 122), (594, 130), (446, 124), (334, 106)), cx, cy, -3)
    c.shape(brim, V, dep=20, hdep=10, sh=0.74, tint=(0.94, 0.9, 1.0), hicol=(226, 200, 255), hi=0.6)
    cone = O((446, 44), (464, -40), (496, -116), (540, -172), (600, -200), (672, -204), (744, -182), (788, -142)) + O((788, -142), (782, -126), (764, -126)) + O((764, -126), (718, -140), (688, -124), (700, -72), (728, -10), (744, 34)) + O((744, 34), (690, 60), (596, 72), (510, 66), (446, 44))

    def sp(p):
        for x, y, r, d in ((548, -106, 27, -12), (640, -146, 21, 14), (506, -14, 21, 10), (622, -40, 32, 8), (690, -4, 17, -12), (712, -164, 12, 0)):
            p.poly(fat_star(x + 2, y + 4, r, d), VD); p.poly(fat_star(x, y, r, d), GL)
            p.line([(x - r * 0.32, y - r * 0.3), (x - r * 0.1, y - r * 0.42)], 4, WHITE)
        # 초승달
        p.ell(570, -156, 15, 15, GL); p.ell(577, -160, 13, 13, V)
        for x, y in ((590, -86), (530, -56), (664, -90), (574, 6), (654, 10), (482, 30), (610, -176), (680, -44)):
            p.ell(x, y, 4, 4, (232, 214, 255))

    c.shape(cone, V, dep=34, hdep=11, soft=9, sh=0.74, hi=0.5, pat=sp, tint=(0.94, 0.9, 1.0), grad=[(0, (166, 118, 226)), (1, (124, 82, 194))], hicol=(236, 214, 255))
    folds(c, [((688, -124), (660, -112), (630, -112)), ((694, -98), (672, -88), (652, -88)), ((474, -46), (508, -44), (536, -34)), ((736, -2), (700, 0), (676, 12))], VD, 7)
    rib = O((448, 2), (520, 24), (596, 30), (674, 22), (736, -4)) + O((746, 36), (690, 62), (596, 74), (510, 68), (444, 48))
    c.shape(rib, (246, 190, 78), dep=14, hdep=5, sh=0.76)
    c.shape(rrect(562, 16, 636, 86, 12), G, dep=12, hdep=5, sh=0.76)
    gem(c, 599, 51, 20, (94, 190, 236), False)
    x, y = 790, -134  # 고깔 끝 별
    c.line([(782, -138), (800, -116)], 8, OL)
    c.shape(fat_star(806, -92, 36, 12), GL, lw=8, dep=14, hdep=6, sh=0.8)
    # 망토 깃과 별 단추
    n = s.neck
    band(n, NECK_U, NECK_L, (124, 84, 196), dep=26, tint=(0.94, 0.9, 1.0), hicol=(226, 200, 255), hi=0.5)
    l = O(*lerp_curve(NECK_U, NECK_L, 0.86)); n.line(l, 7, G)
    n.shape(E(700, 472, 36), G, dep=16, hdep=6, sh=0.76)
    n.shape(fat_star(700, 472, 20, 0), WHITE, lw=5, dep=6, hdep=2)
    # 지팡이
    h = s.hold
    q = O((452, 770), (470, 670), (500, 560), (518, 500))
    h.line(q, 27, OL); h.line(q, 13, (170, 108, 72)); h.line([(x - 3, y - 1) for x, y in q], 4, (224, 164, 118))
    h.shape(E(452, 770, 16), G, lw=7, dep=9, hdep=3)
    sx, sy = 530, 452
    gl = {0: 1.0, 1: 0.85, 2: 1.15, 3: 1.35}[s.k]
    h.dot(sx, sy, 92 * gl, (255, 240, 150), alpha=0.5, blur=20)
    h.shape(rot(rrect(494, 500, 536, 520, 8), 515, 510, 14), G, lw=6, dep=8, hdep=3)
    h.shape(fat_star(sx, sy, 62, 16), (255, 222, 96), dep=20, hdep=9, sh=0.84, hi=0.75)
    h.dot(sx - 18, sy - 16, 11, WHITE, 7, -40, 0.95)
    sparks = {0: ((622, 398, 24), (436, 420, 18), (604, 524, 15)), 1: ((628, 412, 17), (430, 408, 24), (598, 534, 20)), 2: ((636, 392, 27), (426, 440, 16), (612, 520, 22), (520, 352, 15)), 3: ((640, 420, 19), (424, 396, 28), (600, 544, 24), (560, 344, 23))}[s.k]
    for a, b, r in sparks:
        twinkle(h, a, b, r)
    s.fur = (0.99, 0.975, 1.02)


def astronaut(s: Suit):
    s.ear = False
    # 우주복
    st = Lay()
    s.dye = dye_cloth((246, 248, 252), (196, 206, 226), pattern=None, belly=0.0, top=426, gloves=(206, 216, 236))
    # 산소통
    b = s.back
    b.shape(rrect(196, 420, 330, 740, 44), (224, 230, 242), dep=26, hdep=10, sh=0.8, tint=(0.94, 0.97, 1.03))
    b.shape(rrect(186, 520, 300, 566, 14), (250, 150, 74), dep=12, hdep=5)
    # 소매 띠(흔드는 팔)
    v = s.sleeve
    v.shape([(846, 382), (872, 368), (910, 440), (888, 464)], (250, 150, 74), lw=6, dep=8, hdep=3)
    v.shape([(888, 326), (916, 312), (962, 388), (938, 404)], (252, 252, 255), lw=8, dep=12, hdep=4, sh=0.84)
    n = s.neck
    # 왼소매
    n.shape(C((396, 640), (424, 606), (470, 580), (500, 574), (512, 600), (486, 616), (454, 634), (430, 666)), (250, 150, 74), lw=8, dep=12, hdep=5)
    # 허리띠·가슴판
    q = O((257, 726), (290, 748), (400, 778), (560, 792), (740, 782), (850, 754), (875, 736)); q2 = O((873, 772), (846, 800), (740, 826), (560, 838), (400, 820), (296, 792), (264, 768))
    n.shape(q + q2, (250, 150, 74), dep=14, hdep=6, sh=0.8)
    n.shape(rrect(628, 772, 716, 846, 14), (226, 232, 244), dep=12, hdep=5, sh=0.82, tint=(0.94, 0.97, 1.03))
    n.shape(star_pts(672, 810, 23, 0.5), G, lw=5, dep=6, hdep=2)
    n.shape(rrect(582, 556, 782, 700, 26), (230, 236, 247), dep=18, hdep=8, sh=0.82, tint=(0.94, 0.97, 1.03))
    n.shape(rrect(602, 576, 690, 632, 12), (54, 74, 120), lw=7, dep=10, hdep=0, hi=0, sh=0.8)
    n.line(O((612, 606), (628, 606), (636, 588), (648, 622), (658, 604), (680, 604)), 5, (130, 240, 190))
    lit = s.k
    for i, col in enumerate(((240, 90, 84), (255, 206, 84), (110, 206, 130))):
        on = (i + lit) % 3 != 0
        x, y = 612 + i * 34, 664
        n.shape(E(x, y, 14), col if on else mix(col, (90, 70, 90), 0.35), lw=6, dep=8, hdep=2)
        n.dot(x - 4, y - 5, 4, WHITE, 3, alpha=0.9)
    n.shape(E(738, 624, 28), (90, 126, 214), lw=7, dep=12, hdep=4, sh=0.76)
    n.dot(734, 618, 14, (255, 206, 120)); n.line(O((716, 634), (738, 630), (760, 612)), 5, WHITE)
    n.line([(718, 676), (760, 674)], 9, (150, 166, 200))
    # 헬멧: 유리 안쪽 → 목 고리 → 빛
    c = s.hat
    X, Y, R = HELMET
    r1, r2 = ring(0.02), ring(0.95)
    s.hat_shadow = False
    glass = E(X, Y, R, R * 0.985, n=140)
    c.shape(glass, (196, 230, 250), lw=0, line=None, alpha=0.08, dep=1, hi=0, sh=1)
    # 가장자리로 갈수록 짙은 유리
    d = np.hypot(XX - X, (YY - Y) / 0.985) / R
    al = np.where(d < 1, hf.smooth(0.74, 1.0, d) * 0.55, 0)
    g = np.concatenate([np.broadcast_to(np.array((150, 204, 240), np.float32), (H, W, 3)) * al[..., None], al[..., None] * 255], -1).astype(np.float32)
    c.a = over(g, c.a)
    c.line(glass + [glass[0]], 11, OL)
    c.line(E(X, Y, R - 12, (R - 12) * 0.985, n=140), 7, (236, 250, 255), alpha=0.85)
    A = lambda r, a0, a1: [(X + r * math.cos(math.radians(a)), Y + r * math.sin(math.radians(a))) for a in np.linspace(a0, a1, 40)]
    c.flat(A(R - 26, 188, 232) + A(R - 66, 230, 192), WHITE, 0.82, 1.5)
    c.flat(A(R - 26, 238, 248) + A(R - 58, 247, 238), WHITE, 0.82, 1.5)
    c.line(A(R - 34, 8, 34), 9, WHITE, 5, alpha=0.7)
    # 안테나
    c.line(O((734, -34), (756, -72), (764, -112)), 18, OL); c.line(O((734, -34), (756, -72), (764, -108)), 7, (206, 214, 232))
    c.shape(C((700, -56), (734, -52), (764, -30), (770, -12), (742, -18), (710, -36)), (226, 232, 244), lw=8, dep=9, hdep=4)
    lc = (255, 108, 92) if s.k % 2 == 0 else (255, 214, 104)
    c.dot(766, -128, 44, lc, alpha=0.4, blur=9)
    c.shape(E(766, -128, 23), lc, lw=8, dep=12, hdep=4)
    c.dot(759, -136, 7, WHITE, 5, -30)
    t = s.top
    band(t, r1, r2, (228, 234, 246), dep=22, hdep=8, sh=0.82, tint=(0.94, 0.97, 1.03))
    m = O(*lerp_curve(r1, r2, 0.62)); t.line(m, 15, (250, 150, 74))
    mm = O(*lerp_curve(r1, r2, 0.3))
    for i in range(8, len(mm), 14):
        t.dot(*mm[i], 5.4, (150, 164, 196))


def king(s: Suit):
    hem = cape(s, (214, 60, 70), (255, 220, 200), (255, 250, 242))
    for i in range(6, len(hem), 9):  # 담비 무늬
        x, y = hem[i]
        s.back.flat(C((x, y - 11), (x + 5, y + 3), (x, y + 10), (x - 5, y + 3)), (92, 70, 74))
    c = s.hat
    # 뒤쪽 테와 벨벳
    c.shape(C((470, 30), (478, -40), (520, -86), (598, -104), (676, -88), (722, -46), (734, 24), (600, 60)), (206, 54, 74), dep=30, hdep=9, soft=9, sh=0.72, hi=0.4, hicol=(255, 180, 180))
    for x in (548, 600, 652):
        c.line(O((x + (600 - x) * 0.4, -92), (x, -40), (x, 30)), 5, (150, 30, 54))
    top = [(444, -102), (498, -34), (524, -146), (562, -42), (600, -172), (640, -46), (680, -150), (706, -40), (762, -112)]
    base = O((752, 32), (690, 60), (600, 72), (512, 66), (450, 44))
    cr = top + [(752, 32)] + base
    # 바깥 금관: 뾰족한 살 사이로 벨벳이 보인다
    c.shape(cr, G, dep=24, hdep=9, sh=0.76, hi=0.75, grad=[(0, GL), (0.5, G), (1, (232, 162, 58))], hicol=GW)
    for a, b in (((478, -30), (486, 20)), ((560, -14), (562, 30)), ((640, -16), (640, 30))):
        c.line([a, b], 6, GW, 3)
    for x, y in ((526, -46), (600, -62), (680, -50)):
        c.shape(C((x, y - 20), (x + 12, y), (x, y + 20), (x - 12, y)), (96, 176, 236) if x != 600 else (236, 74, 104), lw=5, dep=8, hdep=2, sh=0.7, line=(110, 60, 40))
        c.dot(x - 3, y - 7, 4, WHITE, 5)
    for (x, y), r in ((top[0], 17), (top[2], 18), (top[4], 22), (top[6], 18), (top[8], 17)):
        pearl(c, x, y - 8, r)
    U = [(442, 10), (512, 32), (600, 38), (690, 28), (758, 0)]
    L = [(446, 56), (512, 80), (602, 86), (694, 74), (764, 44)]
    band(c, U, L, G, dep=14, hdep=6, sh=0.76, hi=0.75, hicol=GW, lw=8)
    for x, y, r, col in ((480, 44, 11, (110, 206, 130)), (538, 56, 11, (96, 170, 240)), (602, 62, 17, (236, 66, 92)), (668, 55, 11, (96, 170, 240)), (724, 38, 10, (110, 206, 130))):
        gem(c, x, y, r, col, False)
    # 담비 목깃
    n = s.neck
    u, l = O(*ring(-0.06)), O(*ring(1.42))
    N = len(l)
    scal = [(x, y + 9 * abs(math.sin(i * math.pi / (N / 11)))) for i, (x, y) in enumerate(l)]
    n.shape(u + O(u[-1], (836, 396), (854, 440), l[-1]) + scal[::-1] + O(l[0], (292, 440), (308, 396), u[0]), (255, 251, 244), dep=32, hdep=8, soft=8, sh=0.86, light=(-0.15, -0.98), tint=(1, 0.95, 0.97))
    for j, t in enumerate((0.24, 0.62)):
        m = lerp_curve(u, l, t)
        for i in range(4 + j * 5, len(m) - 2, 12):
            x, y = m[i]
            if abs(x - 690) < 46:
                continue
            n.flat(C((x, y - 13), (x + 7, y + 2), (x + 3, y + 14), (x, y + 6), (x - 3, y + 14), (x - 7, y + 2)), (92, 70, 74))
    gem(n, 690, 474, 28, (236, 66, 92))
    # 홀
    h = s.hold
    q = [(444, 790), (510, 520)]
    h.line(q, 30, OL); h.line(q, 15, G); h.line([(441, 782), (506, 518)], 4, GW)
    h.shape(E(443, 792, 18), G, lw=7, dep=9, hdep=4)
    h.shape(rot(rrect(482, 516, 542, 538, 9), 512, 527, 14), G, lw=7, dep=9, hdep=3)
    x, y = 526, 466
    h.shape(E(x, y, 52), (110, 160, 238), dep=26, hdep=6, sh=0.68, hi=0.4, tint=(0.9, 0.92, 1.0))
    h.line(O((x - 46, y - 2), (x, y + 14), (x + 46, y + 2)), 12, G); h.line(O((x + 8, y - 46), (x - 2, y), (x - 10, y + 46)), 12, G)
    h.dot(x - 22, y - 22, 13, WHITE, 8, -38, 0.9)
    pearl(h, x + 12, y - 60, 15)
    if s.k >= 2:
        twinkle(h, x + 74, y - 44 if s.k == 2 else y - 62, 20 if s.k == 2 else 28)
    s.fur = (1.02, 1.0, 0.96)


FRIENDS = dict(clover=clover, straw=straw, scarf=scarf, chef=chef, berry=berry, bee=bee, painter=painter, sleepy=sleepy, explorer=explorer, wizard=wizard, astronaut=astronaut, king=king)

_L = None


def _init():
    global _L
    b = Body()
    L = b.layers()
    L["eyes"] = {k: L["eye"](k) for k in ("open", "blink", "happy")}
    L["eyes"]["peek"] = b.peek()
    L["mouths"] = {k: L["mouth"](k) for k in ("smile", "open")}
    L["eye"], L["mouth"] = L["eyes"].__getitem__, L["mouths"].__getitem__
    _L = L


def _bake(item):
    name, k = item
    s = Suit(k)
    FRIENDS[name](s)
    im = dress(None, s, _L)
    big = hf.unpremul(im)
    for sub, m in (("", 1), ("2.0x", 2), ("3.0x", 3)):
        # 투명도를 곱한 채로 줄여 가장자리에 다른 색이 배지 않게 한다
        p = Image.fromarray(np.clip(im + 0.5, 0, 255).astype(np.uint8), "RGBA")
        chans = [ch.resize((OUT_W * m, OUT_H * m), Image.LANCZOS) for ch in p.split()]
        a = np.stack([np.array(ch, np.float32) for ch in chans], -1)
        a[..., :3] = np.minimum(a[..., :3], a[..., 3:])
        hf.unpremul(a).save(OUT / sub / f"{name}_{k}.webp", quality=92, alpha_quality=96, method=6)
    return name, k


def sheets():
    BG = (255, 248, 234, 255)
    names = list(FRIENDS)
    w, h = OUT_W * 3, OUT_H * 3
    sh = Image.new("RGBA", (6 * w, 2 * h + 60), BG)
    for i, n in enumerate(names):
        sh.alpha_composite(Image.open(OUT / "3.0x" / f"{n}_0.webp").convert("RGBA"), (i % 6 * w, i // 6 * (h + 30) + 20))
    sh.convert("RGB").save(ROOT / "build" / "friends_sheet.png")
    w2, h2 = OUT_W * 2, OUT_H * 2
    fr = Image.new("RGBA", (8 * w2, 6 * h2), BG)
    for i, n in enumerate(names):
        for k in range(4):
            fr.alpha_composite(Image.open(OUT / "2.0x" / f"{n}_{k}.webp").convert("RGBA"), ((i % 2 * 4 + k) * w2, i // 2 * h2))
    fr.convert("RGB").save(ROOT / "build" / "friends_frames.png")


def main(*args):
    ks = [int(a) for a in args if a.isdigit()] or [0, 1, 2, 3]
    names = [a for a in args if a in FRIENDS] or list(FRIENDS)
    for sub in ("", "2.0x", "3.0x"):
        (OUT / sub).mkdir(parents=True, exist_ok=True)
    (ROOT / "build").mkdir(exist_ok=True)
    with Pool(min(6, len(names) * len(ks)), _init) as pool:
        for n, k in pool.imap_unordered(_bake, [(n, k) for n in names for k in ks]):
            print(n, k, flush=True)
    if all((OUT / "3.0x" / f"{n}_{k}.webp").exists() for n in FRIENDS for k in range(4)):
        sheets()


if __name__ == "__main__":
    main(*sys.argv[1:])
