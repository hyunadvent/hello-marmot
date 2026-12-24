"""아트·사운드 전체 다시 만들기: python tools/art/run_all.py

필요: Python 3.12 + Pillow, numpy, scipy. 로고·확인 시트는 assets/fonts/Jua-Regular.ttf 를 쓴다.
순서: 시트 오리기 → 덩치 변형 → 추가 포즈 → 캔버스 맞춤·칸 얼굴 → 덩치 색 → 먹은 마멋 → 먹은 마멋 움직임 프레임 → 걷기·도망 프레임 → 인사하는 마멋 프레임 → 칸·UI → 징검다리 지도 → 마멋 굴 → 로고 → 소리 → Dart 상수 → 확인 시트
"""
import assemble_marmots
import burrow_art
import cut_sheet
import extra_poses
import fed_frames
import fed_marmots
import game_v2
import hex_tiles
import gen_dart
import hello_frames
import logo
import map_art
import marmots_sheet
import preview
import sound
import tiles_ui
import tint_sizes
import walk_frames

if __name__ == "__main__":
    for m in (cut_sheet, marmots_sheet, extra_poses, assemble_marmots, tint_sizes, fed_marmots, fed_frames, walk_frames, hello_frames, tiles_ui, game_v2, hex_tiles, map_art, burrow_art, logo, sound, gen_dart, preview):
        print("==", m.__name__)
        m.main()
