"""캐릭터 시트(design.png)에서 6포즈를 오려 배경을 지운다 → tools/art/build/sheet/<pose>.png

실행: python tools/art/cut_sheet.py
"""
from common import BUILD, cutout, load_sheet

# 원본 좌표(2720×1530). 글씨(아야~)·클로버·색종이는 가장 큰 덩어리만 남겨 빠진다.
BOXES = {
    "wave": (170, 440, 975, 1345),
    "idle": (1375, 410, 1715, 828),
    "alarmed": (1900, 400, 2435, 820),
    "hiding": (1105, 1070, 1605, 1340),
    "victory": (1680, 975, 2030, 1360),
    "sleeping": (2125, 1005, 2585, 1340),
}


def main() -> None:
    sheet = load_sheet()
    out = BUILD / "sheet"
    out.mkdir(parents=True, exist_ok=True)
    for pose, box in BOXES.items():
        img = cutout(sheet, box)
        img.save(out / f"{pose}.png")
        print(pose, img.size)


if __name__ == "__main__":
    main()
