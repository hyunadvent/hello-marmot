"""손 흔들며 인사하는 마멋(타이틀·로비) 프레임 → assets/images/hello/{,2.0x/,3.0x/}<이름>.webp

캐릭터 시트의 '대표 손흔들기' 그림을 밑그림으로 쓴다. 팔·꼬리·눈·입을 따로 오려
가려졌던 몸통 선과 털을 메워 그리고, 동작마다 팔 각도·손목·눈·입·몸 기울기를 바꿔 한 장씩 완성한다.
첫 프레임(w00)은 원래 그림과 자세가 같아 첫 화면(web/splash/marmot.webp)에서 끊김 없이 이어진다.
실행: python tools/art/hello_frames.py (먼저 cut_sheet.py)
확인용 시트: tools/art/build/hello_sheet.png
"""
from __future__ import annotations

import math
import os
from multiprocessing import Pool

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from common import BUILD, IMG

# 작업 캔버스: medium_wave 와 같은 비율(193:160). 아래 좌표는 모두 이 크기 기준.
W, H = 1206, 1000
S = 3  # 선을 그릴 때 확대 배율
LINE = (106, 62, 34)
CROP = (140, 1040)  # 저장할 가로 범위(양옆 빈 곳을 잘라 메모리를 아낀다). HelloMarmot 의 자리 계산과 같다.
OUT_H = 220  # 타이틀에 보이는 높이(1x)

ARM_PIVOT = (806, 452)
WRIST = (915, 352)
TAIL_ROOT = (300, 838)
MOUTH_TOP = (690, 262)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def base_canvas() -> np.ndarray:
    im = Image.open(BUILD / "sheet" / "wave.png").convert("RGBA")
    bb = im.getchannel("A").point(lambda v: 255 * (v > 40)).getbbox()
    ref = Image.open(IMG / "marmot" / "3.0x" / "medium_wave.png").convert("RGBA")
    rb = ref.getchannel("A").point(lambda v: 255 * (v > 40)).getbbox()
    k = W / ref.width
    x0, y0, x1, y1 = (v * k for v in rb)
    sx, sy = (bb[2] - bb[0]) / (x1 - x0), (bb[3] - bb[1]) / (y1 - y0)
    p = premul(np.array(im).astype(np.float32))
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    return sample(p, bb[0] + (xx - x0) * sx, bb[1] + (yy - y0) * sy)


def premul(a):
    a = a.copy()
    a[..., :3] *= a[..., 3:] / 255
    return a


def unpremul(a):
    a = a.copy()
    k = np.maximum(a[..., 3:], 1e-3) / 255
    a[..., :3] = np.where(a[..., 3:] > 0.5, a[..., :3] / k, 0)
    return Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8))


def sample(img, x, y, order=1):
    return np.stack(
        [ndimage.map_coordinates(img[..., c], [y, x], order=order, mode="constant", cval=0) for c in range(4)], -1
    )


def over(top, bottom):
    return top + bottom * (1 - top[..., 3:] / 255)


def poly_mask(pts, feather=1.2):
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return ndimage.gaussian_filter(np.array(m).astype(np.float32) / 255, feather)


def diffuse(img, hole, region=None, fur=True):
    """hole(참) 자리를 둘레 색으로 메운다(가까운 색부터 퍼뜨림)."""
    known = (~hole) & (img[..., 3] > 250)
    if fur:  # 선·그늘·크림색은 빼고 털색만 퍼뜨린다
        known &= (img[..., 0] > 222) & (img[..., 1] > 172) & (img[..., 1] < 200)
    if region is not None:
        known &= region
    num, den = img * known[..., None], known.astype(np.float32)
    out, todo = img.copy(), hole.copy()
    for s in (4, 8, 16, 32, 64):
        d = ndimage.gaussian_filter(den, s)
        e = np.stack([ndimage.gaussian_filter(num[..., c], s) for c in range(4)], -1) / np.maximum(d, 1e-6)[..., None]
        ok = todo & (d > 0.02)
        out[ok] = e[ok]
        todo &= ~ok
    # 메운 자리 안쪽만 부드럽게(경계 계단 없애기)
    soft = np.stack([ndimage.gaussian_filter(out[..., c], 5) for c in range(4)], -1)
    out[hole] = soft[hole]
    out[..., 3] = np.where(hole, 255, out[..., 3])
    return out


def curve(pts, n=14):
    """점들을 지나는 부드러운 선(캐트멀-롬)."""
    p = [pts[0], *pts, pts[-1]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = (np.array(q, float) for q in p[i - 1 : i + 3])
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    out.append(np.array(pts[-1], float))
    return out


class Ink:
    """확대해 그린 뒤 줄여 매끈한 선을 얻는 층."""

    def __init__(self):
        self.im = Image.new("RGBA", (W * S, H * S), (*LINE, 0))
        self.d = ImageDraw.Draw(self.im)

    def line(self, pts, w0, w1=None, color=LINE):
        w1 = w0 if w1 is None else w1
        c = curve(pts, 40)
        for i, (x, y) in enumerate(c):
            t = i / (len(c) - 1)
            r = (w0 + (w1 - w0) * t) / 2 * S
            self.d.ellipse([x * S - r, y * S - r, x * S + r, y * S + r], fill=(*color, 255))

    def fill(self, pts, color):
        self.d.polygon([(x * S, y * S) for x, y in pts], fill=(*color, 255))

    def layer(self):
        out = np.zeros((H, W, 4), np.float32)
        bb = self.im.getchannel("A").getbbox()
        if bb is None:
            return out
        x0, y0, x1, y1 = bb[0] // S, bb[1] // S, -(-bb[2] // S), -(-bb[3] // S)
        a = premul(np.array(self.im.crop((x0 * S, y0 * S, x1 * S, y1 * S))).astype(np.float32))
        out[y0:y1, x0:x1] = a.reshape(y1 - y0, S, x1 - x0, S, 4).mean((1, 3))
        return out


YY, XX = np.mgrid[0:H, 0:W].astype(np.float32)


def twirl(img, pivot, deg, r0, r1):
    """pivot 둘레 회전. 거리 r0 안은 그대로, r1 밖은 전부 돈다(어깨가 접히지 않고 이어진다)."""
    if abs(deg) < 1e-3:
        return img
    dx, dy = XX - pivot[0], YY - pivot[1]
    a = math.radians(deg) * smooth(r0, r1, np.hypot(dx, dy))
    c, s = np.cos(a), np.sin(a)
    return sample(img, pivot[0] + c * dx - s * dy, pivot[1] + s * dx + c * dy)


def bend_wrist(img, deg):
    """팔목 앞쪽(손)만 돌린다. 팔을 따라 간 거리로 세기를 정한다."""
    if abs(deg) < 1e-3:
        return img
    ax, ay = WRIST[0] - ARM_PIVOT[0], WRIST[1] - ARM_PIVOT[1]
    n = math.hypot(ax, ay)
    along = ((XX - WRIST[0]) * ax + (YY - WRIST[1]) * ay) / n
    a = math.radians(deg) * smooth(-34, 26, along)
    dx, dy = XX - WRIST[0], YY - WRIST[1]
    c, s = np.cos(a), np.sin(a)
    return sample(img, WRIST[0] + c * dx - s * dy, WRIST[1] + s * dx + c * dy)


class Rig:
    def __init__(self):
        self.src = base_canvas()
        self._split()

    def _split(self):
        src = self.src
        # 팔: 턱 옆 홈 ~ 겨드랑이 바깥쪽. 어깨 안쪽은 넓게 물려 이음매를 털로 흐린다.
        hard = [(822, 349), (870, 330), (890, 270), (1010, 260), (1010, 420), (900, 530), (868, 519), (858, 500), (838, 478), (824, 452), (812, 440), (806, 405), (813, 374)]
        self.arm = src * poly_mask(hard, 1.0)[..., None]
        # 팔 밑선은 겨드랑이에서 끊겨 있다. 팔을 들어도 이어져 보이게 몸통 뒤쪽까지 선과 털을 더 그린다.
        under = [(892, 492), (870, 509), (850, 521), (828, 532), (804, 540), (776, 545)]
        ext = np.array([221, 165, 107, 255], np.float32) * poly_mask([*[tuple(q) for q in curve(under)], (770, 450), (830, 450), (862, 490)], 0.8)[..., None]
        ink = Ink()
        ink.line(under[1:], 6.5)
        # 목 옆 홈: 팔을 내려도 틈이 비지 않게 털을 받쳐 둔다.
        ext = over(ext, np.array([233, 186, 126, 255], np.float32) * poly_mask([(800, 380), (816, 364), (838, 366), (838, 420), (800, 420)], 0.8)[..., None])
        self.arm = over(self.arm, over(ink.layer(), ext))
        shoulder = poly_mask([(770, 398), (800, 380), (830, 400), (850, 470), (836, 486), (800, 470), (774, 440)], 9)
        # 꼬리
        tail = poly_mask([(140, 780), (268, 792), (282, 806), (296, 838), (318, 874), (300, 930), (140, 930)], 1.0)
        self.tail = src * tail[..., None]
        # 꼬리가 돌 때 뿌리가 비지 않도록 몸 안쪽까지 털을 이어 둔다.
        root = poly_mask([(262, 822), (330, 800), (352, 860), (322, 868), (300, 872)], 2)
        fur = np.array([222, 166, 108, 255], np.float32)
        self.tail = over(self.tail, fur * root[..., None])

        body = src * (1 - poly_mask(hard, 0.8))[..., None] * (1 - tail)[..., None]
        # 팔이 비운 자리: 옆구리 선 안쪽을 털로 메우고 선을 새로 긋는다.
        side = [(800, 372), (812, 410), (824, 454), (832, 480), (842, 506), (850, 529), (856, 552)]
        c = curve(side)
        inside = poly_mask([(740, 372), *[tuple(p) for p in c], (740, 552)], 0.7)
        gap = inside > 0.02
        hole = gap & (body[..., 3] < 252)
        hole |= poly_mask([(790, 372), (836, 372), (852, 540), (838, 540), (818, 452), (790, 440)], 0) > 0.5
        hole |= poly_mask([(784, 352), (822, 352), (822, 392), (784, 392)], 0) > 0.5
        hole &= gap | (YY < 392)
        filled = diffuse(body, hole & gap, region=(YY > 395) & (XX < 835))
        keep = np.where((hole & gap)[..., None], filled * inside[..., None] + body * (1 - inside[..., None]), body)
        ink = Ink()
        ink.line(side[2:], 2.5, 6.8)
        # 턱 옆 홈의 원래 선은 살려 둔다.
        cheek = poly_mask([(780, 330), (850, 330), (850, 366), (806, 384), (780, 388)], 0.8)
        cheek_layer = src * cheek[..., None] * (1 - poly_mask([(823, 351), (860, 320), (860, 400), (812, 375)], 0.8))[..., None]
        # 옆구리 밝은 테를 원래 테와 이어 준다.
        rim = Ink()
        rim.line([(838, 486), (841, 512), (846, 534), (850, 562)], 2, 10, color=(250, 215, 163))
        glow = np.stack([ndimage.gaussian_filter(ch, 1.6) for ch in np.moveaxis(rim.layer(), -1, 0)], -1) * 0.85
        self.body = over(cheek_layer, over(ink.layer(), over(glow, keep)))
        self.shoulder = src * shoulder[..., None]
        # 겨드랑이 아래 몸통은 팔보다 앞에 있다.
        front = poly_mask([(700, 440), *[tuple(q + (4, 0)) for q in curve(side) if q[1] > 440], (700, 552)], 0.8)
        self.torso = self.body * (front * smooth(446, 462, YY))[..., None]

        self._face()

    def _face(self):
        b = self.body
        # 눈
        self.eyes = [((559, 170), 26, 29), ((751, 160), 21, 27)]
        m = np.zeros((H, W), bool)
        for (cx, cy), rx, ry in self.eyes:
            m |= ((XX - cx) / rx) ** 2 + ((YY - cy) / ry) ** 2 < 1
        self.eye_src = b * ndimage.gaussian_filter(m.astype(np.float32), 0.8)[..., None]
        b = diffuse(b, m, region=((XX - 682) / 96) ** 2 + ((YY - 272) / 112) ** 2 > 1)
        # 입(코 아래 선 끝부터)
        mouth = poly_mask([(706, 240), (728, 246), (742, 262), (738, 312), (716, 350), (684, 364), (654, 350), (638, 316), (638, 284), (656, 268), (694, 254)], 0)
        mm = mouth > 0.5
        self.mouth_src = b * ndimage.gaussian_filter(mm.astype(np.float32), 0.8)[..., None]
        # 주둥이 크림색은 고르다: 둘레 크림색만으로 메운다.
        muzzle = ((XX - 682) / 84) ** 2 + ((YY - 285) / 92) ** 2 < 1
        self.face = diffuse(b, ndimage.binary_dilation(mm, iterations=3), region=muzzle & (YY > 226) & (b[..., 1] > 205), fur=False)
        line = Ink()
        line.line([(711, 222), (711, 236), (710, 247)], 5, 5)
        self.philtrum = line.layer()

    # ---- 부품

    def eye_layer(self, kind):
        if kind == "open":
            return self.eye_src
        if kind == "half":
            out = np.zeros_like(self.eye_src)
            for (cx, cy), rx, ry in self.eyes:
                box = (abs(XX - cx) < rx + 4) & (abs(YY - cy) < ry + 4)
                y = cy + 6 + (YY - cy - 6) / 0.5
                part = sample(self.eye_src, XX, y)
                out += part * box[..., None]
            return np.minimum(out, 255)
        ink = Ink()
        for (cx, cy), rx, ry in self.eyes:
            r = rx - 5
            if kind == "happy":  # 웃는 눈 ⌒
                ink.line([(cx - r, cy + 8), (cx - r * 0.55, cy - 6), (cx, cy - 11), (cx + r * 0.55, cy - 6), (cx + r, cy + 8)], 6.5)
            else:  # 깜빡 ‿
                ink.line([(cx - r, cy + 2), (cx, cy + 10), (cx + r, cy + 2)], 6)
        return ink.layer()

    def mouth_layer(self, kind):
        if kind == "open":
            return over(self.mouth_src, self.philtrum)
        if kind == "half":
            x0, y0 = MOUTH_TOP[0] + 18, 247
            return over(sample(self.mouth_src, x0 + (XX - x0) / 0.9, y0 + (YY - y0) / 0.62), self.philtrum)
        # 다문 입: 웃는 선 둘과 앞니
        ink = Ink()
        ink.fill([(696, 258), (724, 256), (723, 277), (717, 281), (711, 279), (704, 282), (697, 279)], (255, 252, 244))
        ink.line([(696, 258), (697, 278), (703, 282), (710, 279)], 3.6)
        ink.line([(710, 279), (717, 281), (723, 276), (724, 256)], 3.6)
        ink.line([(710, 258), (710, 278)], 3)
        ink.line([(650, 256), (661, 268), (680, 270), (698, 262), (710, 248)], 5)
        ink.line([(710, 248), (721, 260), (734, 262), (745, 252)], 5)
        return over(ink.layer(), self.philtrum)

    def frame(self, arm=0.0, wrist=0.0, lean=0.0, breath=0.0, tail=0.0, nod=0.0, eyes="open", mouth="open"):
        """arm·wrist·tail·nod 도(양수 = 위로/시계 반대), lean 머리 끝 가로 이동 px, breath 0~1."""
        head = over(self.eye_layer(eyes), over(self.mouth_layer(mouth), self.face))
        armed = twirl(bend_wrist(self.arm, wrist), ARM_PIVOT, arm, 12, 118)
        # 어깨 이음매: 팔을 얹은 뒤 가운데 털을 한 번 더 덮는다(회전이 0에 가까운 자리).
        img = over(armed, head)
        img = over(self.shoulder, img)
        img = over(self.torso, img)
        img = over(img, twirl(self.tail, TAIL_ROOT, tail, 14, 90))
        # 몸: 발은 붙이고 위로 갈수록 기운다 + 숨쉬기(배가 부풀고 키가 살짝 준다) + 고개 갸웃
        up = np.clip((930 - YY) / 890, 0, 1.1)
        x = XX - lean * up**1.7
        y = 930 - (930 - YY) / (1 - 0.013 * breath)
        y = np.where(YY > 930, YY, y)
        belly = np.exp(-(((YY - 640) / 230) ** 2))
        x = 565 + (x - 565) / (1 + 0.016 * breath * belly)
        if nod:
            a = math.radians(nod) * smooth(470, 300, YY)
            # 고개만: 팔(오른쪽 바깥)은 흔들림에서 뺀다.
            a = a * (1 - smooth(835, 880, XX))
            dx, dy = x - 610, y - 440
            c, s = np.cos(a), np.sin(a)
            x, y = 610 + c * dx - s * dy, 440 + s * dx + c * dy
        return sample(img, x, y)


WAVE = 10  # 한 번 흔드는 프레임 수


def poses() -> dict[str, dict]:
    out = {}
    for i in range(WAVE):
        ph = 2 * math.pi * i / WAVE
        up = (1 - math.cos(ph)) / 2  # 0(원래 자세) → 1(가장 위)
        p = dict(
            arm=32 * up,
            wrist=-15 * math.sin(ph) + 6 * up,  # 손은 팔보다 늦게 따라온다
            lean=-9 * up,
            breath=0.25 * up,
            tail=9 * math.sin(2 * ph),
            nod=2.2 * up,
        )
        out[f"w{i:02d}"] = dict(p, mouth="open", eyes="open")
        out[f"h{i:02d}"] = dict(p, mouth="open" if up > 0.3 else "half", eyes="happy")
    # 쉬기: 손은 살짝 든 채 숨쉬기 → 깜빡임 → 고개 갸웃
    rest = dict(arm=-3, wrist=-14, mouth="smile", eyes="open")
    out["d0"] = dict(arm=-2, wrist=-6, mouth="half", eyes="open")
    for i, b in enumerate((0, 0.35, 0.7, 1)):
        out[f"r{i}"] = dict(rest, arm=-3 - b, wrist=-14 + 5 * b, breath=b, tail=5 * b, lean=2 * b)
    out["b0"] = dict(rest, eyes="half")
    out["b1"] = dict(rest, eyes="blink")
    out["t0"] = dict(rest, nod=2.5, tail=8, lean=2)
    out["t1"] = dict(rest, nod=5, tail=-6, lean=4)
    return out


_rig = None


def _init():
    global _rig
    _rig = Rig()


def _bake(item):
    name, p = item
    # 첫 프레임은 원래 그림 그대로.
    im = unpremul(_rig.src if name == "w00" else _rig.frame(**p))
    for sub, k in (("", 1), ("2.0x", 2), ("3.0x", 3)):
        h = OUT_H * k
        out = im.crop((CROP[0], 0, CROP[1], H)).resize((round(h * (CROP[1] - CROP[0]) / H), h), Image.LANCZOS)
        out.save(IMG / "hello" / sub / f"{name}.webp", quality=86, alpha_quality=90, method=6)
    return name, im


def main() -> None:
    for sub in ("", "2.0x", "3.0x"):
        (IMG / "hello" / sub).mkdir(parents=True, exist_ok=True)
    with Pool(min(3, os.cpu_count() or 1), _init) as pool:
        done = dict(pool.map(_bake, poses().items(), chunksize=2))
    cols = 6
    rows = math.ceil(len(done) / cols)
    cw, ch = 320, 266
    sheet = Image.new("RGBA", (cols * cw, rows * ch), (201, 214, 139, 255))
    for i, (n, im) in enumerate(done.items()):
        t = im.resize((cw, ch), Image.LANCZOS)
        sheet.alpha_composite(t, (i % cols * cw, i // cols * ch))
        ImageDraw.Draw(sheet).text((i % cols * cw + 6, i // cols * ch + 6), n, fill=(60, 40, 20))
    sheet.convert("RGB").save(BUILD / "hello_sheet.png")
    big = Image.new("RGBA", (1600, 1300), (201, 214, 139, 255))
    for i, n in enumerate(("w05", "h05", "w02", "r3")):
        z = Image.new("RGBA", (W, H), (201, 214, 139, 255))
        z.alpha_composite(done[n])
        big.paste(z.crop((500, 90, 1040, 620)).resize((800, 650), Image.LANCZOS), (i % 2 * 800, i // 2 * 650))
    big.convert("RGB").save(BUILD / "hello_big.png")
    print("hello", len(done))


if __name__ == "__main__":
    main()
