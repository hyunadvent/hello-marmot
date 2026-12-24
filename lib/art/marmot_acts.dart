/// 마멋 움직임 프레임 하나: (그림 이름, 보여 줄 ms). 이름은 `ArtAssets.fedFrames` 중 하나.
typedef MarmotBeat = (String, int);

/// 동작마다 따로 그린 프레임을 차례로 바꿔 끼우는 시간표. 판 위의 먹은 마멋과 마멋 굴이 함께 쓴다.
abstract final class MarmotActs {
  // 나오기: 만세 두 번 → 쌀과자 더미에 내려놓기
  static const List<MarmotBeat> intro = [
    ('cheer0', 190),
    ('cheer1', 190),
    ('cheer0', 190),
    ('cheer1', 260),
    ('place', 360),
    ('idle0', 260),
  ];
  // 오물오물: 집기 → 들어 올리기 → 한 입 → 씹기 → 부스러기 → 씹기 → 냠 → 내려놓기
  static const List<MarmotBeat> munch = [
    ('m_reach', 260),
    ('m_lift', 240),
    ('m_bite', 300),
    ('m_chew0', 150),
    ('m_chew1', 150),
    ('m_chew0', 150),
    ('m_chew1', 150),
    ('m_chew0', 150),
    ('m_chew1', 150),
    ('m_crumb', 300),
    ('m_chew0', 150),
    ('m_chew1', 150),
    ('m_chew0', 150),
    ('m_chew1', 150),
    ('m_yum', 700),
    ('m_lift', 200),
    ('m_reach', 240),
    ('place', 220),
  ];
  // 멀리 쳐다보기: 발끝 서기 → 손 얹기 → 왼쪽 → 더 왼쪽 → 돌아와 오른쪽 → 더 오른쪽 → 원래대로
  static const List<MarmotBeat> look = [
    ('l_tall', 420),
    ('l_shade', 300),
    ('l_left', 420),
    ('l_left2', 900),
    ('l_left', 260),
    ('l_shade', 240),
    ('l_right', 420),
    ('l_right2', 900),
    ('l_right', 260),
    ('l_shade', 300),
    ('l_tall', 320),
  ];
  // 뒹굴기: 웅크리기 → 앉기 → 벌렁 → 발 동동 → 데굴데굴 → 옆으로 누워 쉬기 → 거꾸로 일어나기
  static const List<MarmotBeat> roll = [
    ('r_crouch', 240),
    ('r_sit', 300),
    ('r_flop', 300),
    ('r_lie0', 260),
    ('r_lie1', 260),
    ('r_lie0', 260),
    ('r_lie1', 260),
    ('r_rollL', 300),
    ('r_lie0', 220),
    ('r_rollR', 300),
    ('r_lie0', 220),
    ('r_rollL', 300),
    ('r_lie0', 220),
    ('r_kick', 320),
    ('r_lie1', 240),
    ('r_kick', 320),
    ('r_side0', 500),
    ('r_side1', 1400),
    ('r_side0', 500),
    ('r_flop', 260),
    ('r_sit', 300),
    ('r_crouch', 260),
  ];

  // ---- 부엌(마멋 굴에서만. 그림은 tools/art/kitchen_frames.py) ----

  static const List<MarmotBeat> _fry = [('k_fry0', 300), ('k_fry1', 300), ('k_fry0', 300), ('k_fry1', 300)];
  static const List<MarmotBeat> _flip = [
    ('k_dip', 240),
    ('k_toss', 110),
    ('k_air', 300),
    ('k_fall', 130),
    ('k_catch', 280),
  ];
  // 굽기: 반죽 넣기 → 지글지글 → 휙 뒤집기 → 지글지글 → 킁킁 → 완성
  static const List<MarmotBeat> bake = [
    ('k_drop', 520),
    ..._fry,
    ..._fry,
    ..._flip,
    ('k_fry1', 300),
    ('k_fry0', 300),
    ('k_sniff', 900),
    ('k_done', 1000),
  ];
  // 나르기: 쟁반 들기 → (뒤뚱뒤뚱 걷기) → 내밀기 → 내려놓기 → 으쓱
  static const List<MarmotBeat> lift = [('r_crouch', 260), ('n_lift', 460)];
  static const carry = ['n_step0', 'n_mid0', 'n_step1', 'n_mid1'];
  static const List<MarmotBeat> offer = [('n_offer', 1100), ('n_lift', 420)];
  static const List<MarmotBeat> proud = [('n_proud', 1100)];

  static const kitchenFrames = [
    'k_drop', 'k_fry0', 'k_fry1', 'k_dip', 'k_toss', 'k_air', 'k_fall', 'k_catch', 'k_sniff', 'k_done', //
    'n_lift', 'n_step0', 'n_mid0', 'n_step1', 'n_mid1', 'n_offer', 'n_proud',
  ];

  // ---- 벽 파내기(중간 마멋만) ----

  static const digFrames = ['d_up0', 'd_down0', 'd_up1', 'd_down1', 'd_push', 'd_wipe', 'd_cheer'];
}
