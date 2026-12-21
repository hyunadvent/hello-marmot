"""모든 에셋을 한 장에 모은 확인용 시트 → docs/art_preview.png

원본 캐릭터 시트 축소본을 맨 위에 두고 같은 느낌인지 나란히 비교한다.
실행: python tools/art/preview.py
"""
from __future__ import annotations

from PIL import Image, ImageDraw, ImageFont

from common import ASSETS, IMG, ROOT, SHEET

FONT = str(ASSETS / "fonts" / "Jua-Regular.ttf")
W = 2400
BROWN = (92, 58, 33)
SUB = (138, 106, 78)
SIZES = ("small", "medium", "large")
SIZE_KO = {"small": "작은(1)", "medium": "중간(2)", "large": "큰(3)"}
POSES = ("wave", "idle", "alarmed", "hiding", "victory", "sleeping", "eating", "fleeing")
POSE_KO = {"wave": "대표 손흔들기", "idle": "기본", "alarmed": "발견됐다", "hiding": "숨어있기", "victory": "승리", "sleeping": "잠자기", "eating": "먹는 중", "fleeing": "도망"}


def font(s):
    return ImageFont.truetype(FONT, s)


def img(rel, scale="3.0x"):
    p = IMG / rel.replace("/", f"/{scale}/", 1) if scale else IMG / rel
    return Image.open(f"{p}.png").convert("RGBA")


def fit_h(im, h):
    return im.resize((max(1, round(im.width * h / im.height)), h), Image.LANCZOS)


def tile_bg(w, h, rel):
    t = img(rel, "")
    out = Image.new("RGBA", (w, h))
    for y in range(0, h, t.height):
        for x in range(0, w, t.width):
            out.paste(t, (x, y))
    return out


class Sheet:
    def __init__(self, h):
        self.im = tile_bg(W, h, "bg/cream_grid_tile")
        self.d = ImageDraw.Draw(self.im)
        self.y = 30

    def title(self, text, sub=None):
        self.d.text((60, self.y), text, font=font(54), fill=BROWN)
        if sub:
            self.d.text((60 + self.d.textlength(text, font=font(54)) + 24, self.y + 18), sub, font=font(30), fill=SUB)
        self.y += 80

    def label(self, x, y, text, size=28, color=SUB, anchor="mt"):
        self.d.text((x, y), text, font=font(size), fill=color, anchor=anchor)

    def put(self, im, x, y):
        self.im.alpha_composite(im, (int(x), int(y)))


def board_mock(cell=96, cols=6, rows=5) -> Image.Image:
    """판 모형: 잔디밭 바탕 + 받침 + 칸들(닫힘·열림·숫자·쌀과자·깨어남·시작 반짝)."""
    pad = 70
    bw, bh = cols * cell + 40, rows * cell + 52
    out = tile_bg(bw + pad * 2, bh + pad * 2, "bg/meadow_tile")
    slab = img("bg/board_slab")
    # 9-조각 흉내(가운데 늘림)
    s = slab.width
    k = 60  # 3x 에서 모서리 크기
    tgt = Image.new("RGBA", (bw, bh))
    def piece(sx0, sy0, sx1, sy1, dx0, dy0, dx1, dy1):
        tgt.alpha_composite(slab.crop((sx0, sy0, sx1, sy1)).resize((max(1, dx1 - dx0), max(1, dy1 - dy0))), (dx0, dy0))
    xs = [(0, k, 0, k), (k, s - k, k, bw - k), (s - k, s, bw - k, bw)]
    ys = [(0, k, 0, k), (k, s - k, k, bh - k), (s - k, s, bh - k, bh)]
    for sx0, sx1, dx0, dx1 in xs:
        for sy0, sy1, dy0, dy1 in ys:
            piece(sx0, sy0, sx1, sy1, dx0, dy0, dx1, dy1)
    out.alpha_composite(tgt, (pad, pad))
    layout = [
        "CCCCCC",
        "C1o2CS",
        "CoorCA",
        "C3oRCC",
        "CCChCC",
    ]
    numcol = {1: (120, 150, 70), 2: (196, 130, 50), 3: (190, 80, 60), 4: (150, 70, 120)}
    nums = {(1, 1): 1, (1, 3): 2, (3, 1): 3, (2, 1): 2}
    f = font(int(cell * 0.62))
    for r, row in enumerate(layout):
        for c, ch in enumerate(row):
            x, y = pad + 20 + c * cell, pad + 16 + r * cell
            def put(rel):
                out.alpha_composite(img(rel).resize((cell, cell), Image.LANCZOS), (x, y))
            if ch in "CSr":
                put(f"tiles/closed_{(r * 7 + c * 13 + r * c) % 3}")
                if ch == "S":
                    put("tiles/start_sparkle")
                if ch == "r":
                    put("tiles/rice_2")
            elif ch == "R":
                put(f"tiles/closed_{(r + c) % 3}")
                put("tiles/rice_3")
            elif ch == "A":
                put("tiles/awake")
                put("marmot/peek_medium_alarmed")
                ImageDraw.Draw(out).text((x + cell - 14, y + 4), "3", font=font(40), fill=(232, 131, 58), anchor="rt", stroke_width=5, stroke_fill=(255, 255, 255))
            elif ch == "h":
                put("tiles/hole")
            else:
                put("tiles/open" if (r + c) % 2 else "tiles/open_alt")
                n = nums.get((r, c))
                if ch.isdigit():
                    n = int(ch)
                if n:
                    ImageDraw.Draw(out).text((x + cell / 2, y + cell / 2 + 2), str(n), font=f, fill=numcol[n], anchor="mm")
    return out


def lobby_mock() -> Image.Image:
    """로비 카드 모형(참고 UI 구성 + 시트 색)."""
    w, h = 560, 760
    out = tile_bg(w, h, "bg/map_tile")
    d = ImageDraw.Draw(out)
    panel = img("ui/panel")
    # 카드 9-조각(대충): 늘린 판넬
    card = Image.new("RGBA", (w - 60, 470))
    k = 60
    s = panel.width
    for sx0, sx1, dx0, dx1 in ((0, k, 0, k), (k, s - k, k, card.width - k), (s - k, s, card.width - k, card.width)):
        for sy0, sy1, dy0, dy1 in ((0, k, 0, k), (k, s - k, k, card.height - k), (s - k, s, card.height - k, card.height)):
            card.alpha_composite(panel.crop((sx0, sy0, sx1, sy1)).resize((dx1 - dx0, dy1 - dy0)), (dx0, dy0))
    ears = fit_h(img("ui/card_ears"), 110)
    out.alpha_composite(ears, (40, 92))
    out.alpha_composite(card, (30, 190))
    d.text((80, 150), "마멋 도감", font=font(44), fill=BROWN)
    out.alpha_composite(fit_h(img("marmot/medium_sleeping"), 90), (360, 118))
    for i, s_ in enumerate(SIZES):
        out.alpha_composite(fit_h(img(f"marmot/peek_{s_}_calm"), 120), (60 + i * 150, 230))
        d.text((120 + i * 150, 360), SIZE_KO[s_], font=font(28), fill=SUB, anchor="mt")
    for i in range(3):
        out.alpha_composite(fit_h(img(f"ui/star_{'full' if i < 2 else 'empty'}"), 60), (150 + i * 70, 420))
    # 상단: 하트·주머니·설정
    for i in range(3):
        out.alpha_composite(fit_h(img("ui/heart_full" if i < 2 else "ui/heart_empty"), 54), (24 + i * 56, 24))
    out.alpha_composite(fit_h(img("ui/rice_bag"), 60), (220, 20))
    d.text((286, 50), "x7", font=font(36), fill=BROWN, anchor="lm")
    out.alpha_composite(fit_h(img("ui/settings"), 64), (w - 88, 18))
    # 하단 출발 버튼(9-조각 흉내)
    btn = img("ui/btn_yellow")
    bw = w - 160
    bk = 90
    b = Image.new("RGBA", (bw, btn.height))
    b.alpha_composite(btn.crop((0, 0, bk, btn.height)), (0, 0))
    b.alpha_composite(btn.crop((bk, 0, btn.width - bk, btn.height)).resize((bw - 2 * bk, btn.height)), (bk, 0))
    b.alpha_composite(btn.crop((btn.width - bk, 0, btn.width, btn.height)), (bw - bk, 0))
    out.alpha_composite(b, (120, 640))
    d.text((120 + bw / 2, 640 + btn.height / 2 - 8), "출발!", font=font(56), fill=BROWN, anchor="mm")
    out.alpha_composite(fit_h(img("marmot/medium_wave"), 150), (-10, 600))
    return out


def map_mock() -> Image.Image:
    w, h = 560, 760
    out = tile_bg(w, h, "bg/map_tile")
    d = ImageDraw.Draw(out)
    pts = [(120, 660), (300, 590), (430, 480), (280, 400), (130, 300), (290, 210), (430, 110)]
    kinds = ["cleared", "cleared", "cleared", "open", "locked", "locked", "locked"]
    for i, ((x, y), k) in enumerate(zip(pts, kinds)):
        st = fit_h(img(f"ui/stone_{k}"), 100)
        out.alpha_composite(st, (int(x - st.width / 2), int(y - st.height / 2)))
        d.text((x, y - 6), str(i + 1), font=font(44), fill=BROWN if k != "locked" else (90, 84, 76), anchor="mm")
        if k == "cleared":
            for j in range(3):
                out.alpha_composite(fit_h(img("ui/star_full"), 30), (int(x - 48 + j * 32), int(y + 34)))
        if k == "locked":
            out.alpha_composite(fit_h(img("ui/lock"), 40), (int(x + 30), int(y - 50)))
    out.alpha_composite(fit_h(img("marmot/medium_idle"), 110), (215, 300))
    return out


def main() -> None:
    sh = Sheet(6400)
    # 원본 시트
    sh.title("헬로우 마멋 아트 확인 시트", "위: 원본 캐릭터 시트(design.png), 아래: 만든 에셋")
    ref = Image.open(SHEET).convert("RGBA")
    ref = fit_h(ref, 640)
    sh.put(ref, (W - ref.width) / 2, sh.y)
    sh.y += 660
    logo = fit_h(img("ui/logo"), 220)
    sh.put(logo, (W - logo.width) / 2, sh.y)
    sh.y += 250
    # 마멋 표
    sh.title("마멋 3덩치 x 8포즈", "같은 높이로 그림 — 실루엣으로 덩치 구분")
    cw = (W - 260) / len(POSES)
    for i, p in enumerate(POSES):
        sh.label(240 + cw * i + cw / 2, sh.y, POSE_KO[p], 30, BROWN)
    sh.y += 50
    for s in SIZES:
        sh.label(130, sh.y + 100, SIZE_KO[s], 34, BROWN)
        for i, p in enumerate(POSES):
            m = img(f"marmot/{s}_{p}")
            m = m.resize((int(cw - 16), int((cw - 16) * m.height / m.width)), Image.LANCZOS)
            if m.height > 220:
                m = fit_h(m, 220)
            sh.put(m, 240 + cw * i + (cw - m.width) / 2, sh.y + 220 - m.height)
        sh.y += 250
    # 칸 얼굴 + 걷기
    sh.title("칸 얼굴(구멍에서 내민 상반신)", "평온, 깜짝, 만세, 먹는 중")
    x = 80
    for s in SIZES:
        for m in ("calm", "alarmed", "happy", "eating"):
            sh.put(fit_h(img(f"marmot/peek_{s}_{m}"), 170), x, sh.y)
            x += 182
        x += 30
    sh.y += 200
    sh.title("로딩 걷기 프레임", "0~3 반복")
    x = 80
    for s in SIZES:
        for k in range(4):
            sh.put(fit_h(img(f"marmot/walk_{s}_{k}"), 150), x, sh.y)
            x += 190
    sh.y += 180
    # 칸 타일
    sh.title("칸 타일, 쌀과자", "닫힘 3종, 열림 2종, 시작 반짝, 깨어남, 빈 구멍, 쌀과자 1/2/3")
    names = ["closed_0", "closed_1", "closed_2", "open", "open_alt", "start_sparkle", "awake", "hole", "rice_1", "rice_2", "rice_3"]
    for i, n in enumerate(names):
        t = img(f"tiles/{n}").resize((180, 180), Image.LANCZOS)
        if n in ("start_sparkle", "rice_1", "rice_2", "rice_3"):
            base = img("tiles/closed_1").resize((180, 180), Image.LANCZOS)
            base.alpha_composite(t)
            t = base
        sh.put(t, 70 + i * 210, sh.y)
    sh.y += 210
    # 판 모형 + 로비 + 지도
    sh.title("모형: 게임 판, 로비 카드, 스테이지 지도")
    b = board_mock()
    b = fit_h(b, 760)
    sh.put(b, 60, sh.y)
    sh.put(lobby_mock(), 60 + b.width + 40, sh.y)
    sh.put(map_mock(), 60 + b.width + 40 + 600, sh.y)
    sh.y += 800
    # UI 아이콘
    sh.title("UI 아이콘, 버튼, 배지")
    icons = ["heart_full", "heart_empty", "rice_bag", "clock", "pause", "undo", "hint", "cracker_mode", "cracker_mode_on", "settings", "lock", "star_full", "star_empty", "clover", "sparkle", "paw_pointer"]
    for i, n in enumerate(icons):
        sh.put(fit_h(img(f"ui/{n}"), 120), 70 + i * 142, sh.y)
    sh.y += 150
    x = 70
    for n, h in (("badge_timer", 110), ("btn_yellow", 130), ("btn_green", 130), ("btn_cream", 130), ("bubble", 150), ("card_ears", 120), ("loading_track", 60)):
        im = fit_h(img(f"ui/{n}"), h)
        sh.put(im, x, sh.y)
        x += im.width + 40
    sh.y += 180
    x = 70
    for n in ("stone_open", "stone_locked", "stone_cleared"):
        im = fit_h(img(f"ui/{n}"), 130)
        sh.put(im, x, sh.y)
        x += im.width + 40
    for n in ("bg/meadow_tile", "bg/map_tile"):
        t = img(n, "")
        sh.put(tile_bg(390, 260, n), x, sh.y - 60)
        x += 430
    sh.y += 230
    out = sh.im.crop((0, 0, W, sh.y + 20)).convert("RGB")
    path = ROOT / "docs" / "art_preview.png"
    out.save(path, optimize=True)
    print("docs/art_preview.png", out.size)


if __name__ == "__main__":
    main()
