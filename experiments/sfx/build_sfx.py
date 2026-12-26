"""게임 효과음을 만든다. 결과: assets/audio/sfx/*.wav (모노 44.1 kHz)

재료: Kenney의 CC0 소리(npm game-sound-effects 0.2.6의 public/sounds)와 여기서 계산으로 만든 소리.
쓰는 법: npm pack game-sound-effects 로 받아 푼 뒤  python build_sfx.py <package/public/sounds 폴더>
필요한 것: numpy, scipy, ffmpeg
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = Path(__file__).resolve().parents[2] / "assets" / "audio" / "sfx"
SRC = Path(sys.argv[1])
rng = np.random.default_rng(7)


def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    a = np.frombuffer(raw, np.float32).astype(float)
    start = np.argmax(np.abs(a) > 0.12 * np.abs(a).max())   # 앞의 조용한 부분을 없애 닿는 순간과 맞춘다
    return a[max(0, start - 60):]


def kenney(name, pitch=1.0):
    return speed(load(SRC / f"{name}.mp3"), pitch)


def speed(a, pitch):
    return np.interp(np.arange(0, len(a) - 1, pitch), np.arange(len(a)), a)


def t(sec):
    return np.arange(int(sec * SR)) / SR


def noise(sec):
    return rng.standard_normal(int(sec * SR))


def band(a, low, high):
    return sosfilt(butter(2, [low, high], "band", fs=SR, output="sos"), a)


def lowpass(a, f):
    return sosfilt(butter(2, f, fs=SR, output="sos"), a)


def mix(*parts):
    """parts: (소리, 크기, 시작 초)"""
    n = max(len(a) + int(at * SR) for a, _, at in parts)
    out = np.zeros(n)
    for a, gain, at in parts:
        i = int(at * SR)
        out[i:i + len(a)] += a * gain
    return out


def snap(low, high, decay):
    """가죽이 닿는 날카로운 앞부분"""
    x = t(decay * 6)
    a = band(noise(decay * 6), low, high) * np.exp(-x / decay)
    return a / np.abs(a).max()


def thump(f0, f1, decay):
    """작은 스피커에서도 들리게 음이 뚝 떨어지는 몸통"""
    x = t(decay * 5)
    f = f1 + (f0 - f1) * np.exp(-x / (decay * 0.3))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x / decay)


def swoosh(sec, low, high, top):
    """바람 가르는 소리: 소리가 커졌다 작아지며 높이도 따라 움직인다"""
    x = t(sec)
    n = noise(sec)
    env = np.sin(np.pi * (x / sec) ** 0.8) ** 2
    k = np.clip(env, 0, 1)
    a = band(n, low, high) * (1 - k) + band(n, high * 0.7, top) * k
    a *= env
    return a / np.abs(a).max()


def bell(f, sec, soft=1.0):
    x = t(sec)
    parts = [(1.0, 1.0, 1.0), (1.51, 0.5, 0.7), (2.0, 0.55, 0.6), (2.76, 0.4, 0.4), (4.07, 0.25 * soft, 0.22), (5.4, 0.18 * soft, 0.13)]
    a = sum(g * np.sin(2 * np.pi * f * r * x + r) * np.exp(-x / (sec * 0.3 * d)) for r, g, d in parts)
    a[:88] *= np.linspace(0, 1, 88)
    return a / np.abs(a).max()


def brass(notes, sec, bright=2600.0):
    """살짝 어긋난 톱니파 화음. 배경음악의 레트로 음색에 맞춘다"""
    x = t(sec)
    a = np.zeros(len(x))
    for m in notes:
        f = 440 * 2 ** ((m - 69) / 12)
        for d in (0.997, 1.0, 1.004):
            for k in range(1, int(min(18, 9000 / f))):
                a += np.sin(2 * np.pi * f * d * k * x + k * d * 9) / k
    a = 0.5 * lowpass(a, bright) + 0.5 * lowpass(a, bright * 0.4)
    env = np.minimum(x / 0.012, 1) * np.exp(-x / (sec * 0.45)) * np.minimum((sec - x) / 0.04, 1)
    return a * env / np.abs(a).max()


def room(a, amount, sec=0.35):
    """짧은 울림"""
    x = t(sec)
    ir = lowpass(noise(sec), 5000) * np.exp(-x / (sec * 0.25))
    wet = np.convolve(a, ir / np.sqrt((ir ** 2).sum()))
    return mix((a, 1.0, 0.0), (wet, amount, 0.012))


def save(name, a, peak, drive=0.0, max_sec=None):
    if max_sec:
        a = a[: int(max_sec * SR)]
    if drive:
        a = np.tanh(a / np.abs(a).max() * drive)
    fade = min(len(a) // 4, int(0.03 * SR))
    a = a.copy()
    a[-fade:] *= np.linspace(1, 0, fade)
    a = a / np.abs(a).max() * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((a * 32767).astype("<i2").tobytes())


def norm(a):
    return a / np.abs(a).max()


crack = norm(load(Path(__file__).with_name("punch_v1.wav")))   # v1.1까지 쓰던 타격음

# 때리기: 약 · 보통 · 강 (여러 벌을 번갈아 쓴다)
for i in range(3):
    body = norm(kenney(f"impact-sounds/impactPunch_medium_00{i}", 1.15))
    save(f"hit_weak_{i + 1}", mix((speed(crack, 1.3 + 0.08 * i), 0.7, 0), (body, 0.5, 0), (snap(1500, 5000, 0.006), 0.15, 0)), 0.55, max_sec=0.18)
for i in range(4):
    body = norm(kenney(f"impact-sounds/impactPunch_medium_00{i}"))
    save(f"hit_{i + 1}", mix((speed(crack, 0.98 + 0.05 * i), 0.8, 0), (body, 0.8, 0), (thump(210, 70, 0.05), 0.5, 0), (snap(1200, 5500, 0.010), 0.3, 0)), 0.8, 1.3, 0.3)
for i in range(3):
    body = norm(kenney(f"impact-sounds/impactPunch_heavy_00{i}"))
    save(f"hit_strong_{i + 1}", mix((speed(crack, 0.78 + 0.04 * i), 0.9, 0), (body, 1.0, 0), (thump(260, 52, 0.09), 0.9, 0), (snap(900, 6000, 0.018), 0.5, 0),
        (norm(kenney(f"impact-sounds/impactPlank_medium_00{i}")), 0.7, 0), (band(noise(0.2), 350, 1500) * np.exp(-t(0.2) / 0.03), 1.2, 0)), 0.95, 2.0, 0.45)
save("counter", room(mix((bell(1320, 0.5), 0.5, 0), (norm(kenney("impact-sounds/impactMetal_light_000", 0.9)), 0.5, 0)), 0.3), 0.55, max_sec=0.6)
for i in range(3):
    save(f"swing_{i + 1}", swoosh(0.15 + 0.01 * i, 350, 1200 + 120 * i, 3200), 0.5)
save("swing_strong", swoosh(0.22, 220, 800, 2600), 0.7)
save("miss", swoosh(0.26, 300, 900, 1900), 0.45)

# 막기 · 맞기 · 피하기
for i in range(2):
    save(f"guard_{i + 1}", mix((norm(kenney(f"impact-sounds/impactSoft_medium_00{i}", 1.3)), 0.9, 0), (speed(crack, 0.7), 0.5, 0), (norm(kenney("rpg-audio/dropLeather", 1.1)), 0.35, 0), (thump(300, 130, 0.04), 0.5, 0)), 0.7, 1.4, 0.3)
save("guard_perfect", room(mix((norm(kenney("impact-sounds/impactMetal_light_001")), 0.7, 0), (bell(1760, 0.6), 0.45, 0.01), (norm(kenney("impact-sounds/impactSoft_medium_002", 1.3)), 0.8, 0)), 0.35), 0.7, max_sec=0.75)
for name, p, d, sec in [("hurt", 0.85, 2.2, 0.45), ("hurt_heavy", 0.65, 3.0, 0.8)]:
    save(name, mix((norm(kenney("impact-sounds/impactPunch_heavy_003", p)), 1.0, 0), (norm(kenney("impact-sounds/impactSoft_heavy_001", p)), 0.8, 0), (speed(crack, p * 0.75), 0.8, 0), (thump(180, 45, 0.12 / p), 0.8, 0), (snap(500, 3000, 0.02), 0.4, 0), (norm(kenney("impact-sounds/impactPlank_medium_003", p)), 0.9, 0), (band(noise(0.25), 250, 900) * np.exp(-t(0.25) / 0.05), 1.0, 0)), 0.9, d, sec)
save("dodge", swoosh(0.32, 260, 900, 2400), 0.5)
save("recover", mix((bell(784, 0.35, 0.3), 0.6, 0), (bell(1175, 0.4, 0.3), 0.6, 0.08)), 0.3)

# 강한 공격 예고: 낮게 깔린 폭발음을 거꾸로 돌려 점점 커지게 한다
boom = norm(kenney("sci-fi-sounds/lowFrequency_explosion_001"))[: int(0.75 * SR)][::-1]
rise = t(0.75)
save("warn_heavy", mix((boom, 1.0, 0), (lowpass(sum(np.sign(np.sin(2 * np.pi * f * np.cumsum(1 + rise * 0.9) / SR)) for f in (92, 138)), 900) * (rise / 0.75) ** 2, 0.5, 0), (band(noise(0.75), 300, 1400) * (rise / 0.75) ** 3, 0.9, 0)), 0.6, 1.5)

# 경기 진행
save("land", mix((norm(kenney("impact-sounds/impactPunch_heavy_004", 0.7)), 1.0, 0), (norm(kenney("impact-sounds/impactSoft_heavy_003")), 1.0, 0), (thump(150, 42, 0.14), 0.8, 0), (norm(kenney("impact-sounds/impactPlank_medium_001", 0.8)), 0.8, 0), (snap(300, 2500, 0.04), 0.6, 0)), 0.85, 2.0, 0.6)
save("count", mix((bell(660, 0.16, 0.2), 0.5, 0), (norm(kenney("impact-sounds/impactWood_medium_000", 1.2)), 0.7, 0)), 0.45, max_sec=0.18)
ring = mix((bell(1046, 1.5), 1.0, 0), (norm(kenney("impact-sounds/impactBell_heavy_000", 2.2)), 0.5, 0), (snap(2000, 7000, 0.006), 0.3, 0))
save("bell", room(ring, 0.25), 0.6)
save("bell_ko", room(mix(*[(ring, 1.0, at) for at in (0.0, 0.28, 0.56)]), 0.25), 0.65, 1.2)
save("rage", mix((norm(kenney("sci-fi-sounds/lowFrequency_explosion_000", 1.2)), 1.0, 0), (norm(kenney("sci-fi-sounds/explosionCrunch_000", 0.8)), 0.9, 0.05), (norm(kenney("sci-fi-sounds/explosionCrunch_002", 0.6)), 0.8, 0.0)), 0.85, 2.6, 1.6)
save("star", room(mix((bell(1046, 0.5, 0.4), 0.8, 0), (norm(kenney("impact-sounds/impactSoft_medium_001", 1.4)), 0.7, 0)), 0.3), 0.6, max_sec=0.6)
C5 = 72
win = [([C5 - 12, C5], 0.16, 0.0), ([C5 - 8, C5 + 4], 0.16, 0.13), ([C5 - 5, C5 + 7], 0.16, 0.26), ([C5 - 24, C5 - 5, C5, C5 + 4, C5 + 7, C5 + 12], 1.3, 0.39)]
save("win", room(mix(*[(brass(n, s), 1.0 if len(n) > 2 else 0.6, at) for n, s, at in win]), 0.4), 0.6)
lose = [([C5 - 5, C5 - 9], 0.3, 0.0), ([C5 - 6, C5 - 10], 0.3, 0.26), ([C5 - 7, C5 - 12], 0.3, 0.52), ([C5 - 24, C5 - 17, C5 - 12, C5 - 9], 1.2, 0.8)]
save("lose", room(mix(*[(brass(n, s, 1500), 1.0 if len(n) > 2 else 0.6, at) for n, s, at in lose]), 0.4), 0.55)

# 화면
save("ui_move", kenney("interface-sounds/click_002"), 0.25)
save("ui_ok", mix((norm(kenney("interface-sounds/click_005", 0.8)), 1.0, 0), (thump(520, 240, 0.02), 0.8, 0), (snap(1500, 5000, 0.004), 0.3, 0)), 0.45)
save("ui_back", mix((thump(360, 170, 0.025), 1.0, 0), (snap(1000, 3500, 0.004), 0.25, 0)), 0.4)
save("ui_buy", mix((norm(kenney("rpg-audio/handleCoins2")), 0.8, 0), (bell(1568, 0.4, 0.5), 0.4, 0.1)), 0.5)
save("achievement", room(mix((bell(1046, 0.4, 0.4), 0.7, 0), (bell(1318, 0.4, 0.4), 0.7, 0.09), (bell(1568, 0.6, 0.4), 0.8, 0.18)), 0.35), 0.4)
