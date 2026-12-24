/**
 * 미리보기(`npm run preview`) 전용 흉내 SDK. 토스 앱이 없어도 여백·뒤로 가기·진동·저장을 눈으로 확인한다.
 * 실제 묶음(.ait)에는 들어가지 않는다. 부른 내용은 window.fakeToss.calls 에 쌓인다.
 */
const calls: unknown[][] = [];
const saw = (...a: unknown[]) => (calls.push(a), Promise.resolve());
let back: (() => void) | undefined;
let insets = { top: 47, bottom: 34, left: 0, right: 0 };
let onInsets: ((i: typeof insets) => void) | undefined;

export const Device = { triggerHaptic: (o: { type: string }) => saw('진동', o.type) };
export const Screen = {
  close: (o: unknown) => saw('닫기', o),
  setOrientation: (o: unknown) => saw('방향', o),
  setIosSwipeBack: (o: unknown) => saw('밀어서 뒤로', o),
};
export const SafeArea = {
  get: () => insets,
  subscribe: (o: { onEvent: typeof onInsets }) => ((onInsets = o.onEvent), () => {}),
};
export const Storage = {
  getItem: async (k: string) => (saw('읽기', k), localStorage.getItem(`fake.${k}`)),
  setItem: async (k: string, v: string) => (saw('저장', k), localStorage.setItem(`fake.${k}`, v)),
};
export const User = { getAnonymousKey: async () => ({ type: 'HASH', hash: 'fake-user' }) };
export const graniteEvent = {
  addEventListener: (_: string, o: { onEvent: () => void }) => ((back = o.onEvent), () => {}),
};

Object.assign(window, {
  fakeToss: {
    calls,
    back: () => back?.(),
    setInsets: (i: typeof insets) => ((insets = i), onInsets?.(i)),
  },
});

// 토스가 띄우는 더보기·닫기 버튼과 노치 자리(iOS 기준: 위 여백 + 5, 오른쪽 + 10)
addEventListener('DOMContentLoaded', () => {
  const d = document.createElement('div');
  d.style.cssText =
    'position:fixed;top:52px;right:10px;width:84px;height:34px;border-radius:17px;background:#0006;color:#fff;z-index:99;' +
    'display:flex;align-items:center;justify-content:space-around;font:18px sans-serif;pointer-events:none';
  d.textContent = '⋯  ✕';
  document.body.append(d);
});
