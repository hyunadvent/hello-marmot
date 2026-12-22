"""웹 시작을 빠르게 하려고 글꼴을 줄인다.

- assets/fonts/Jua-Regular.ttf: 화면 렌더러(CanvasKit)가 쓰지 않는 힌팅만 뺀다(글자는 그대로).
  말풍선 줄바꿈용 결합 문자(U+2060)가 없으면 빈 폭 0 글자로 넣어, 대체 글꼴을 따로 받지 않게 한다.
- assets/fonts/Jua-Latin.ttf: 영문·숫자·기호만. pubspec에서 'Roboto' 이름으로 등록해
  Flutter 웹이 첫 화면 전에 구글에서 Roboto를 받아 오지 않게 한다.

실행: python tools/web/optimize_fonts.py  (여러 번 돌려도 결과가 같다)
"""
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import Glyph

FONTS = Path(__file__).resolve().parents[2] / "assets" / "fonts"
SRC = FONTS / "Jua-Regular.ttf"
ZERO = (0x200B, 0x2060)


def _subset(font: TTFont, unicodes) -> TTFont:
    o = subset.Options()
    o.hinting = False
    o.layout_features = ["*"]
    o.name_IDs = ["*"]
    o.notdef_outline = True
    s = subset.Subsetter(o)
    s.populate(unicodes=unicodes)
    s.subset(font)
    return font


def main() -> None:
    font = TTFont(SRC)
    missing = [u for u in ZERO if u not in font.getBestCmap()]
    if missing:
        name = "zerowidth"
        font.setGlyphOrder(font.getGlyphOrder() + [name])
        font["glyf"][name] = Glyph()
        font["hmtx"][name] = (0, 0)
        for t in font["cmap"].tables:
            if t.isUnicode():
                for u in missing:
                    t.cmap[u] = name
    full = _subset(font, list(font.getBestCmap()))
    latin = _subset(TTFont(SRC), list(range(0x20, 0x7F)))
    latin.save(FONTS / "Jua-Latin.ttf")
    full.save(SRC)
    for p in (SRC, FONTS / "Jua-Latin.ttf"):
        print(p.name, p.stat().st_size)


if __name__ == "__main__":
    main()
