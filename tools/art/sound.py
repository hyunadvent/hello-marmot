"""효과음·배경음 합성 → assets/audio/*.wav (22050Hz 16bit 모노).

배경음은 끝에서 넘친 꼬리를 앞에 겹쳐 넣어(원형 합성) 반복 재생 시 이음매가 없다.
실행: python tools/art/sound.py
"""
from __future__ import annotations

import wave

import numpy as np
from scipy.signal import lfilter

from common import ASSETS

SR = 22050
OUT = ASSETS / "audio"
rng = np.random.default_rng(7)


def t_(dur):
    return np.arange(int(SR * dur)) / SR


def env(n, a=0.005, d=0.1, kind="exp"):
    t = np.arange(n) / SR
    att = np.clip(t / max(a, 1e-4), 0, 1)
    if kind == "exp":
        return att * np.exp(-t / max(d, 1e-4))
    return att * np.clip(1 - t / max(d, 1e-4), 0, 1)


def note_hz(n: int) -> float:
    """MIDI 번호 → Hz."""
    return 440.0 * 2 ** ((n - 69) / 12)


def marimba(f, dur=0.5, vel=1.0):
    t = t_(dur)
    s = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 4 * t) * np.exp(-t / 0.03) + 0.15 * np.sin(2 * np.pi * f * 10 * t) * np.exp(-t / 0.01)
    return vel * s * env(len(t), 0.002, dur * 0.35)


def pluck(f, dur=0.6, vel=1.0, bright=0.5):
    """카플러스-스트롱 현 뜯기(우쿨렐레 느낌)."""
    n = int(SR * dur)
    p = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, p)
    out = np.zeros(n)
    for i in range(n):
        out[i] = buf[i % p]
        buf[i % p] = (1 - bright * 0.5) * 0.5 * (buf[i % p] + buf[(i + 1) % p]) + bright * 0.5 * buf[i % p] * 0.996
    return vel * out * env(n, 0.001, dur * 0.6)


def bell(f, dur=1.0, vel=1.0):
    t = t_(dur)
    s = np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t / 0.2) + 0.2 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t / 0.08)
    return vel * s * env(len(t), 0.002, dur * 0.4)


def tri(f, dur, vel=1.0):
    t = t_(dur)
    s = 2 * np.abs(2 * ((f * t) % 1) - 1) - 1
    return vel * s * env(len(t), 0.01, dur * 0.5)


def noise(dur):
    return rng.uniform(-1, 1, int(SR * dur))


def onepole_lp(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    return lfilter([1 - a], [1, -a], x)


def bandpass(x, lo, hi):
    return onepole_lp(x, hi) - onepole_lp(x, lo)


def sweep(f0, f1, dur, shape="exp"):
    t = t_(dur)
    if shape == "exp":
        f = f0 * (f1 / f0) ** (t / dur)
    else:
        f = f0 + (f1 - f0) * t / dur
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph)


def mix(total, parts):
    out = np.zeros(int(SR * total))
    for start, sig in parts:
        i = int(SR * start)
        j = min(len(out), i + len(sig))
        out[i:j] += sig[: j - i]
    return out


def write(name, x, peak=0.85, fade=0.01):
    x = np.asarray(x, dtype=float)
    if fade > 0:
        n = int(SR * fade)
        x[-n:] *= np.linspace(1, 0, n)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(name, f"{len(x) / SR:.2f}s")


# ---------------------------------------------------------------- 효과음


def sfx_open():
    """풀 부스럭: 높은 대역 잡음 알갱이 몇 개."""
    parts = []
    for k in range(6):
        d = rng.uniform(0.02, 0.05)
        g = bandpass(noise(d), 2500, 7000) * env(int(SR * d), 0.002, d * 0.4) * rng.uniform(0.5, 1.0)
        parts.append((k * 0.022 + rng.uniform(0, 0.01), g))
    parts.append((0.0, bandpass(noise(0.12), 600, 2500) * env(int(SR * 0.12), 0.005, 0.04) * 0.4))
    return mix(0.2, parts)


def sfx_feed():
    """오물오물: 통통 튀는 짧은 '냠' 세 번."""
    parts = []
    for k, f in enumerate((520, 600, 560)):
        d = 0.09
        t = t_(d)
        wob = np.sin(2 * np.pi * (f + 120 * np.sin(2 * np.pi * 18 * t)) * t)
        parts.append((k * 0.12, wob * env(len(t), 0.004, 0.035) + 0.25 * bandpass(noise(d), 800, 3000) * env(len(t), 0.002, 0.015)))
    return mix(0.42, parts)


def sfx_place():
    """쌀과자 놓기: 뾱."""
    d = 0.12
    s = sweep(900, 500, d) * env(int(SR * d), 0.002, 0.04)
    return s + 0.2 * bandpass(noise(d), 1500, 4000) * env(int(SR * d), 0.001, 0.01)


def sfx_pickup():
    """쌀과자 회수: 쏙(올라가는 뾱)."""
    d = 0.12
    return sweep(500, 1000, d) * env(int(SR * d), 0.002, 0.04)


def sfx_alarm():
    """깜짝: 튀어 오르는 소리 + 놀란 삑."""
    d = 0.32
    t = t_(d)
    boing = sweep(300, 1100, d) * (1 + 0.3 * np.sin(2 * np.pi * 28 * t)) * env(len(t), 0.003, 0.14)
    squeak = sweep(1400, 2000, 0.1) * env(int(SR * 0.1), 0.003, 0.05)
    return mix(0.4, [(0, boing), (0.12, 0.6 * squeak)])


def sfx_flee():
    """도망: 다다닥 발소리 + 멀어지는 휙."""
    parts = []
    for k in range(7):
        d = 0.035
        parts.append((k * 0.055, bandpass(noise(d), 300, 1800) * env(int(SR * d), 0.001, 0.012) * (1 - k * 0.1)))
    whoosh = bandpass(noise(0.45), 400, 3000) * np.sin(np.linspace(0, np.pi, int(SR * 0.45))) ** 2
    parts.append((0.1, 0.5 * whoosh))
    parts.append((0.0, 0.5 * sweep(900, 300, 0.4) * env(int(SR * 0.4), 0.005, 0.2)))
    return mix(0.6, parts)


def sfx_calm():
    """진정: 따뜻한 종 두 음(내려가며 편안하게)."""
    return mix(1.0, [(0, bell(note_hz(84), 0.9, 0.8)), (0.16, bell(note_hz(79), 0.85, 0.9))])


def sfx_win():
    """승리 징글: 마림바 상행 아르페지오 + 화음."""
    seq = [72, 76, 79, 84]
    parts = [(i * 0.11, marimba(note_hz(n), 0.4)) for i, n in enumerate(seq)]
    for n in (72, 76, 79, 84, 88):
        parts.append((0.5, marimba(note_hz(n), 1.1, 0.6)))
    parts.append((0.5, bell(note_hz(96), 1.0, 0.3)))
    return mix(1.7, parts)


def sfx_fail():
    """실패: 처지는 하행 네 음(부드러운 삼각파 + 떨림)."""
    parts = []
    for i, n in enumerate((67, 66, 65)):
        parts.append((i * 0.28, tri(note_hz(n), 0.3, 0.8)))
    t = t_(0.8)
    last = (2 * np.abs(2 * ((note_hz(64) * (1 + 0.012 * np.sin(2 * np.pi * 6 * t)) * t) % 1) - 1) - 1) * env(len(t), 0.01, 0.5)
    parts.append((0.84, last))
    return mix(1.7, parts)


def sfx_tap():
    """버튼 탭: 짧은 나무 똑."""
    d = 0.07
    t = t_(d)
    return (np.sin(2 * np.pi * 1200 * t) * 0.7 + np.sin(2 * np.pi * 2400 * t) * 0.3) * env(len(t), 0.001, 0.012)


def sfx_star():
    """별 획득: 반짝 딩."""
    return mix(0.7, [(0, bell(note_hz(88), 0.6, 0.8)), (0.07, bell(note_hz(95), 0.55, 0.5))])


def sfx_heart():
    """하트 잃음: 둔탁한 퉁."""
    d = 0.35
    return sweep(220, 120, d) * env(int(SR * d), 0.003, 0.12)


# ---------------------------------------------------------------- 배경음

# C 장조, 마디당 4박. 코드: C Am F G | C Am Dm G
CHORDS = [(48, [60, 64, 67]), (45, [57, 60, 64]), (41, [57, 60, 65]), (43, [55, 59, 62]),
          (48, [60, 64, 67]), (45, [57, 60, 64]), (50, [57, 62, 65]), (43, [55, 59, 62])]
# 멜로디(박, 길이, MIDI) — 오음계 위주로 통통 튀게
MELODY = [
    (0, 1, 76), (1, 0.5, 79), (1.5, 0.5, 76), (2, 1, 74), (3, 1, 72),
    (4, 1, 72), (5, 0.5, 74), (5.5, 0.5, 76), (6, 2, 74),
    (8, 1, 72), (9, 0.5, 74), (9.5, 0.5, 72), (10, 1, 69), (11, 1, 72),
    (12, 1.5, 74), (13.5, 0.5, 76), (14, 2, 79),
    (16, 1, 76), (17, 0.5, 79), (17.5, 0.5, 81), (18, 1, 79), (19, 1, 76),
    (20, 1, 72), (21, 0.5, 74), (21.5, 0.5, 76), (22, 2, 74),
    (24, 1, 74), (25, 0.5, 77), (25.5, 0.5, 76), (26, 1, 74), (27, 1, 72),
    (28, 1, 74), (29, 1, 71), (30, 2, 72),
]


def bgm(bpm: float, fast: bool):
    beat = 60.0 / bpm
    bars = len(CHORDS)
    total = bars * 4 * beat
    n = int(SR * total)
    out = np.zeros(n)

    def add(start, sig):
        i = int(SR * start) % n
        # 끝을 넘친 꼬리는 앞에 겹친다(이음매 없는 반복)
        k = 0
        while k < len(sig):
            j = min(n, i + len(sig) - k)
            out[i:j] += sig[k : k + (j - i)]
            k += j - i
            i = 0

    for b, (root, chord) in enumerate(CHORDS):
        t0 = b * 4 * beat
        # 베이스: 1·3박
        for q in (0, 2):
            add(t0 + q * beat, tri(note_hz(root), beat * 1.6, 0.55))
        # 우쿨렐레 반주: 엇박 화음
        for q in (0.5, 1.5, 2.5, 3.5) if not fast else (0.5, 1, 1.5, 2.5, 3, 3.5):
            for k, m in enumerate(chord):
                add(t0 + q * beat + k * 0.008, pluck(note_hz(m), beat * 0.9, 0.18))
        # 셰이커
        steps = 8 if not fast else 16
        for s in range(steps):
            d = 0.04
            v = 0.10 if s % 2 else 0.16
            add(t0 + s * 4 * beat / steps, bandpass(noise(d), 5000, 9000) * env(int(SR * d), 0.002, 0.012) * v * (1.6 if fast else 1.0))
        # 킥(부드럽게)
        for q in ((0, 2) if not fast else (0, 1, 2, 3)):
            add(t0 + q * beat, sweep(140, 50, 0.12) * env(int(SR * 0.12), 0.002, 0.06) * 0.5)
    for (bt, ln, m) in MELODY:
        add(bt * beat, marimba(note_hz(m), max(0.25, ln * beat * 1.2), 0.5))
        if fast:
            add(bt * beat, marimba(note_hz(m + 12), max(0.2, ln * beat), 0.12))
    return out


def sfx_sweep():
    """남은 칸이 촤르르 열림: 풀 스치는 소리 위로 빠르게 올라가는 마림바, 끝에 종."""
    global rng
    rng = np.random.default_rng(11)  # 다른 소리를 바꾸지 않게 따로 뽑는다
    notes = (60, 62, 64, 67, 69, 72, 74, 76, 79, 81, 84, 88)
    parts = []
    for k, m in enumerate(notes):
        t0 = k * 0.075
        parts.append((t0, marimba(note_hz(m), 0.34, 0.55 + 0.03 * k)))
        for j in range(3):
            d = rng.uniform(0.025, 0.05)
            parts.append((t0 + j * 0.022, bandpass(noise(d), 2500, 7500) * env(int(SR * d), 0.002, d * 0.4) * rng.uniform(0.35, 0.7)))
    end = len(notes) * 0.075
    for m, v in ((84, 0.5), (88, 0.4), (91, 0.4)):
        parts.append((end, bell(note_hz(m), 0.6, v)))
    return mix(end + 0.6, parts)


def main() -> None:
    write("sfx_reveal", sfx_open())
    write("sfx_eat", sfx_feed())
    write("sfx_place", sfx_place())
    write("sfx_pickup", sfx_pickup())
    write("sfx_alarm", sfx_alarm())
    write("sfx_flee", sfx_flee())
    write("sfx_calm", sfx_calm())
    write("sfx_win", sfx_win())
    write("sfx_lose", sfx_fail())
    write("sfx_button", sfx_tap(), fade=0.005)
    write("sfx_star", sfx_star())
    write("sfx_heart_lose", sfx_heart())
    write("bgm_normal", bgm(104, False), peak=0.6, fade=0)
    write("bgm_fast", bgm(140, True), peak=0.6, fade=0)
    write("sfx_sweep", sfx_sweep(), fade=0.05)


if __name__ == "__main__":
    main()
