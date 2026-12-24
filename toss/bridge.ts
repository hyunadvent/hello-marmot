/**
 * 토스 앱과 게임(Flutter 웹)을 잇는 다리. build.mjs 가 묶어 index.html 에 넣는다.
 * 게임은 window.marmotToss 만 본다(lib/services/toss_bridge_web.dart). 토스 밖에서는 이 파일이 아예 없다.
 * SDK 호출은 실패하거나 응답이 없어도 게임이 멈추지 않게 모두 감싼다.
 */
import { Device, SafeArea, Screen, Storage, User, graniteEvent } from '@apps-in-toss/web-framework';

type Insets = { top: number; bottom: number; left: number; right: number };
type Haptic = Parameters<typeof Device.triggerHaptic>[0]['type'];

const warn = (e: unknown) => console.warn('[toss]', e);

/** 실패하거나 [ms] 안에 답이 없으면 [fallback]. */
function within<T>(fn: () => Promise<T>, ms: number, fallback: T): Promise<T> {
  const run = (async () => fn())().catch((e) => (warn(e), fallback));
  return Promise.race([run, new Promise<T>((r) => setTimeout(() => r(fallback), ms))]);
}

// ── 화면 여백 ──
let insets: Insets = { top: 0, bottom: 0, left: 0, right: 0 };
let onInsets: (() => void) | null = null;

function setInsets(i: Insets) {
  insets = i;
  // 첫 화면(#splash)의 여백. 게임 화면(PhoneFrame)과 같은 값이라 걷힐 때 그림이 튀지 않는다.
  const s = document.documentElement.style;
  s.setProperty('--toss-top', `${i.top + NAV_ROW}px`);
  s.setProperty('--toss-bottom', `${i.bottom}px`);
  onInsets?.();
}

/** 토스의 더보기·닫기 버튼이 차지하는 줄 높이. 게임 버튼과 겹치면 검수에서 반려된다. */
const NAV_ROW = 44;

try {
  setInsets(SafeArea.get());
  SafeArea.subscribe({ onEvent: setInsets });
} catch (e) {
  warn(e);
  setInsets(insets);
}

// ── 저장 ── 게임은 localStorage 에 쓰고, 토스 저장소에 한 벌 더 둔다.
const SAVES = ['hello_marmot_save_v1', 'hello_marmot_board_v1'];
const waiting = new Map<string, string>();
let timer = 0;

function flush() {
  clearTimeout(timer);
  timer = 0;
  for (const [k, v] of waiting) void within(() => Storage.setItem(k, v), 5000, undefined);
  waiting.clear();
}

/** 한 수마다 저장이 불리므로 모았다가 한 번에 보낸다(브리지를 자주 부르지 않기). */
function save(key: string, value: string) {
  waiting.set(key, value);
  if (!timer) timer = window.setTimeout(flush, 800);
}

document.addEventListener('visibilitychange', () => document.hidden && flush());
window.addEventListener('pagehide', flush);

/** 웹뷰의 localStorage 가 비었으면 토스 저장소에서 되살린다. 게임보다 먼저 끝나야 한다. */
async function restore() {
  await Promise.all(
    SAVES.map(async (k) => {
      try {
        if (localStorage.getItem(`flutter.${k}`) !== null) return;
        const v = await within(() => Storage.getItem(k), 1500, null);
        // shared_preferences 는 문자열도 JSON 으로 한 번 더 감싸 둔다.
        if (v) localStorage.setItem(`flutter.${k}`, JSON.stringify(v));
      } catch (e) {
        warn(e);
      }
    }),
  );
}

// ── 진동 ── 게임이 넘기는 떨림 무늬(ms)를 토스 진동 종류로 바꾼다.
let lastHaptic = 0;
function haptic(pattern: number[]) {
  if (!pattern.length) return;
  const now = performance.now();
  const type: Haptic =
    pattern.length > 5 ? 'success' : pattern.length > 1 ? 'tap' : pattern[0] > 40 ? 'basicMedium' : 'tickWeak';
  if (type === 'tickWeak' && now - lastHaptic < 60) return;
  lastHaptic = now;
  void (async () => Device.triggerHaptic({ type }))().catch(warn);
}

// ── 뒤로 가기 ── 구독하면 토스의 기본 뒤로 가기는 막히고, 게임이 화면을 하나씩 닫는다.
function onBack(fn: () => void) {
  try {
    graniteEvent.addEventListener('backEvent', { onEvent: fn, onError: warn });
  } catch (e) {
    warn(e);
  }
}

/** 첫 화면에서 뒤로 가면 토스의 종료 확인 창을 띄운다. */
const close = () => void (async () => Screen.close({ confirm: true }))().catch(warn);

// ── 시작 ──
// Flutter 가 viewport 를 자기 값으로 바꿔 끼우므로, 노치까지 채우는 설정을 다시 붙인다.
function coverNotch() {
  const m = document.querySelector<HTMLMetaElement>('meta[name=viewport]');
  if (m && !m.content.includes('viewport-fit')) m.content += ', viewport-fit=cover';
}
coverNotch();
new MutationObserver(coverNotch).observe(document.head, { childList: true });

// 판에서 옆으로 긋다가 화면이 닫히지 않게 하고, 세로로 고정한다.
void within(async () => Screen.setOrientation({ type: 'portrait' }), 3000, undefined);
void within(async () => Screen.setIosSwipeBack({ isEnabled: false }), 3000, undefined);

/** 사용자 식별키. 지금은 기기에만 적어 두고, 순위·서버 저장을 붙일 때 쓴다. */
void within(
  async () => {
    const r = await User.getAnonymousKey();
    if (r?.type === 'HASH') localStorage.setItem('marmot_toss_user', r.hash);
  },
  5000,
  undefined,
);

Object.assign(window, {
  marmotHaptic: haptic,
  marmotToss: {
    top: () => insets.top + NAV_ROW,
    bottom: () => insets.bottom,
    left: () => insets.left,
    right: () => insets.right,
    onInsets: (fn: () => void) => void (onInsets = fn),
    onBack,
    close,
    save,
    ready: restore(),
  },
});
