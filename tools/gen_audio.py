"""Procedural soundtrack and sound design for Ashen Last Exit (numpy/scipy).

Run:
    python tools/gen_audio.py
"""
from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "audio"
OUT.mkdir(parents=True, exist_ok=True)
SR = 44100
rng = np.random.default_rng(30719)


# ---------------------------------------------------------------------------
# IO / utilities
# ---------------------------------------------------------------------------
def write_wav(name: str, x: np.ndarray, peak: float = 0.86) -> None:
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) + 1e-9
    if m > 0:
        x = x / m * peak
    pcm = np.int16(np.clip(x, -1, 1) * 32767)
    ch = 1 if pcm.ndim == 1 else pcm.shape[1]
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"audio: {name:28s} {len(x)/SR:5.1f}s  ch={ch}")


def t(n: int) -> np.ndarray:
    return np.arange(n, dtype=np.float64) / SR


def env_adsr(n: int, a=0.01, d=0.1, s=0.6, r=0.2) -> np.ndarray:
    a_n = max(1, int(a * SR)); d_n = max(1, int(d * SR)); r_n = max(1, int(r * SR))
    s_n = max(0, n - a_n - d_n - r_n)
    if a_n + d_n + r_n > n:
        a_n = max(1, n // 5); d_n = max(1, n // 5); r_n = max(1, n // 5); s_n = max(0, n - a_n - d_n - r_n)
    env = np.concatenate([np.linspace(0, 1, a_n), np.linspace(1, s, d_n), np.full(s_n, s), np.linspace(s, 0, r_n)])
    return env[:n]


def add(buf: np.ndarray, x: np.ndarray, start: float, gain: float = 1.0) -> None:
    if x.ndim == 2 and buf.ndim == 1:
        x = x.mean(axis=1)
    i = int(start * SR)
    if i >= len(buf):
        return
    if i < 0:
        x = x[-i:]; i = 0
    n = min(len(x), len(buf) - i)
    buf[i:i + n] += x[:n] * gain


def add_stereo(buf: np.ndarray, x: np.ndarray, start: float, gain: float = 1.0) -> None:
    i = int(start * SR)
    if i >= len(buf):
        return
    n = min(len(x), len(buf) - i)
    if x.ndim == 1:
        buf[i:i + n, 0] += x[:n] * gain
        buf[i:i + n, 1] += x[:n] * gain
    else:
        buf[i:i + n] += x[:n] * gain


def to_stereo(x: np.ndarray, pan: float = 0.0) -> np.ndarray:
    # constant power pan
    ang = (pan + 1) * math.pi / 4
    if x.ndim == 1:
        return np.stack([x * math.cos(ang), x * math.sin(ang)], axis=1)
    return x


def loopify(x: np.ndarray, fade_s: float = 1.8) -> np.ndarray:
    """Crossfade tail into head so the clip loops smoothly."""
    n = int(fade_s * SR)
    if n <= 0 or len(x) <= n * 2:
        return x
    body = x[:-n].copy() if len(x) > n else x.copy()
    # treat last n samples as continuation to blend into start
    split = len(x) - n
    out = x[:split].copy()
    ramp = np.linspace(0, 1, n)
    if out.ndim == 2:
        ramp = ramp[:, None]
    out[:n] = out[:n] * ramp + x[split:] * (1 - ramp)
    return out


def reverb(x: np.ndarray, decay: float = 2.0, mix: float = 0.3, damp: float = 3500.0, seed: int = 1) -> np.ndarray:
    r = np.random.default_rng(seed)
    n = int(decay * SR)
    tt = t(n)
    imp = r.standard_normal((n, 2)) * np.exp(-tt / (decay / 5.5))[:, None]
    sos = signal.butter(2, damp, 'low', fs=SR, output='sos')
    imp = signal.sosfilt(sos, imp, axis=0)
    imp[: int(0.008 * SR)] *= 0.2
    imp /= np.max(np.abs(imp)) + 1e-9
    xst = to_stereo(x) if x.ndim == 1 else x
    wet = np.stack([signal.fftconvolve(xst[:, c], imp[:, c])[: len(xst) + n - 1] for c in range(2)], axis=1)
    dry = np.pad(xst, ((0, n - 1), (0, 0)))
    return dry * (1 - mix * 0.4) + wet * mix * 0.55


def lowpass(x, cutoff, order=2):
    return signal.sosfilt(signal.butter(order, cutoff, 'low', fs=SR, output='sos'), x, axis=0)


def highpass(x, cutoff, order=2):
    return signal.sosfilt(signal.butter(order, cutoff, 'high', fs=SR, output='sos'), x, axis=0)


def bandpass(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, [lo, hi], 'bandpass', fs=SR, output='sos'), x, axis=0)


def noise(n: int) -> np.ndarray:
    return rng.standard_normal(n)


def brown(n: int) -> np.ndarray:
    w = rng.standard_normal(n)
    b = np.cumsum(w)
    b = highpass(b, 20)
    return b / (np.std(b) + 1e-9)


def sine(freq, dur, phase=0.0):
    tt = t(int(dur * SR))
    return np.sin(2 * math.pi * freq * tt + phase)


def sweep(f0, f1, dur, shape='exp'):
    tt = t(int(dur * SR)); u = tt / max(dur, 1e-6)
    if shape == 'exp':
        f = f0 * (f1 / f0) ** u
    else:
        f = f0 + (f1 - f0) * u
    return np.sin(2 * math.pi * np.cumsum(f) / SR)


def fm_tone(freq, dur, ratio=2.0, index=2.0, decay=3.0):
    tt = t(int(dur * SR))
    mod = np.sin(2 * math.pi * freq * ratio * tt) * index * np.exp(-tt * decay)
    return np.sin(2 * math.pi * freq * tt + mod) * np.exp(-tt * decay)


# ---------------------------------------------------------------------------
# Instruments
# ---------------------------------------------------------------------------
def piano(freq: float, dur: float, amp: float = 0.4, bright: float = 1.0) -> np.ndarray:
    n = int(dur * SR); tt = t(n)
    out = np.zeros(n)
    for k in range(1, 10):
        inh = k * freq * (1 + 0.0009 * k * k)
        if inh > 9000:
            break
        a = (1.0 / (k ** 1.25)) * bright
        out += a * np.sin(2 * math.pi * inh * tt + k * 0.37) * np.exp(-tt * (1.15 + 0.42 * k) / max(0.6, dur * 0.45))
    # hammer click
    out += rng.standard_normal(n) * np.exp(-tt * 190) * 0.09
    out *= env_adsr(n, 0.004, 0.2, 0.25, min(0.5, dur * 0.4))
    return out * amp


def bell(freq: float, dur: float, amp: float = 0.25) -> np.ndarray:
    n = int(dur * SR); tt = t(n)
    out = np.zeros(n)
    for ratio, a, d in [(1.0, 1.0, 0.7), (2.01, 0.42, 1.2), (3.02, 0.25, 1.7), (4.21, 0.15, 2.3), (5.43, 0.08, 3.0)]:
        out += a * np.sin(2 * math.pi * freq * ratio * tt + ratio) * np.exp(-tt * d)
    out *= env_adsr(n, 0.01, 0.2, 0.5, min(1.4, dur * 0.5))
    return out * amp


def pad(freqs, dur: float, amp: float = 0.2, cutoff: float = 900.0, wobble: float = 0.25) -> np.ndarray:
    n = int(dur * SR); tt = t(n)
    out = np.zeros(n)
    for f in freqs:
        for det in (-0.006, 0.0, 0.007):
            ph = 2 * math.pi * f * (1 + det) * tt + rng.random() * math.tau
            # mellow saw-ish using a few harmonics
            for h, ha in [(1, 1.0), (2, 0.34), (3, 0.18), (4, 0.09), (5, 0.05)]:
                if f * h < cutoff * 2.5:
                    out += ha * np.sin(h * ph + h * 0.4)
    # slow modulation & fade
    lfo = 0.8 + wobble * np.sin(2 * math.pi * 0.07 * tt + 0.4)
    out *= lfo
    env = np.minimum(1, tt / 2.2) * np.minimum(1, (dur - tt) / 2.6)
    out = lowpass(out, cutoff, 2)
    return out * env * amp / (len(freqs) * 3)


def sub_pulse(freq=48, dur=0.8, amp=0.4):
    n = int(dur * SR); tt = t(n)
    x = np.sin(2 * math.pi * freq * tt + 0.001 * np.sin(2 * math.pi * 7 * tt) * 20) * np.exp(-tt * 4.2)
    x += np.sin(2 * math.pi * freq * 2 * tt) * np.exp(-tt * 6) * 0.3
    return x * env_adsr(n, 0.02, 0.1, 0.5, 0.2) * amp


def heartbeat(rate=1.12, n_beats=1, amp=0.7, pitch=1.0):
    dur = rate * n_beats + 0.4
    buf = np.zeros(int(dur * SR))
    for b in range(n_beats):
        for off, a, f0, len_ in [(0.0, 1.0, 54, 0.24), (0.22, 0.62, 47, 0.3)]:
            n = int(len_ * SR); tt = t(n)
            th = np.sin(2 * math.pi * f0 * pitch * tt * (1 + 1.5 * np.exp(-tt * 30))) * np.exp(-tt * 18) * a
            th += rng.standard_normal(n) * np.exp(-tt * 100) * 0.05
            add(buf, th, b * rate + off, 1.0)
    return buf * amp


# ---------------------------------------------------------------------------
# Music
# ---------------------------------------------------------------------------
def make_title_theme():
    dur = 48.0
    buf = np.zeros((int(dur * SR) + SR * 4, 2))
    # chords — 4 slow sections of 12s
    chords = [
        (0.0, 12.0, [73.42, 146.83, 174.61, 220.0, 329.63]),     # Dm add9
        (12.0, 12.0, [58.27, 116.54, 146.83, 174.61, 220.0]),     # Bbmaj7
        (24.0, 12.0, [87.31, 174.61, 220.0, 261.63, 329.63]),     # Fmaj7
        (36.0, 12.0, [65.41, 130.81, 196.0, 220.0, 293.66]),      # C add9
        (0.0, 48.0, [36.71, 73.42]),
    ]
    for st, ln, fs in chords:
        p = pad(fs, ln + 2.0, amp=0.7 if len(fs) > 2 else 0.5, cutoff=640, wobble=0.25)
        add_stereo(buf, to_stereo(p, 0.0), st, 0.8)
    # piano melody fragments
    D4, E4, F4, G4, A4, Bb4, C5, D5, E5, F5, G5, A5 = [293.66, 329.63, 349.23, 392.0, 440.0, 466.16, 523.25, 587.33, 659.25, 698.46, 783.99, 880.0]
    melody = [
        (1.5, A4, 3.2, .48), (3.3, D5, 3.6, .42), (5.2, C5, 3.0, .36), (6.7, A4, 3.2, .32),
        (9.3, F4, 3.5, .30), (11.0, E4, 3.0, .32),
        (13.0, F4, 3.2, .42), (14.6, A4, 3.3, .40), (16.4, Bb4, 3.6, .34), (18.2, A4, 3.5, .32),
        (21.2, F4, 4.0, .28), (23.0, D4, 3.5, .25),
        (25.0, C5, 3.4, .40), (26.7, A4, 3.5, .36), (28.3, G4, 3.2, .32), (30.0, E4, 3.8, .30),
        (33.0, F4, 3.4, .28), (35.2, A4, 3.8, .26),
        (37.0, G4, 3.4, .38), (38.8, E4, 3.6, .35), (40.5, D4, 3.8, .32), (42.2, C5, 3.2, .30),
        (44.4, D4, 4.0, .28),
    ]
    for st, f, ln, a in melody:
        add_stereo(buf, to_stereo(piano(f, ln, a, 0.8), rng.uniform(-0.35, 0.35)), st, 0.8)
        add_stereo(buf, to_stereo(bell(f * 2, ln * 0.8, a * 0.22), rng.uniform(-0.5, 0.5)), st + 0.02, 1.0)
    # distant heartbeat pulse
    for i in range(20):
        add_stereo(buf, heartbeat(1.0, 1, 0.16, 0.8), i * 2.4 + 0.4, 1.0)
    # airy high shimmer and noise
    n = int(dur * SR)
    wind = lowpass(rng.standard_normal(n), 550) * (0.5 + 0.5 * np.sin(2 * math.pi * 0.056 * t(n)))
    add_stereo(buf, to_stereo(wind.astype(np.float64), 0.0), 0, 0.035)
    for i in range(5):
        add_stereo(buf, to_stereo(bell(D5 * rng.choice([1, 1.5, 2, 3]), 5.0, 0.08), rng.uniform(-0.7, 0.7)), 7 + i * 8.2, 1.0)
    wet = reverb(buf, decay=3.3, mix=0.46, damp=2900, seed=11)
    wet = wet[: int(dur * SR)]
    wet = loopify(wet, fade_s=3.2)
    write_wav("title_theme.wav", wet, 0.78)


def make_ambient(name: str, dur: float, mode: str):
    n = int(dur * SR); tt = t(n)
    buf = np.zeros((n, 2))
    if mode == "b1":
        # deep station room tone + slow wind + drips/creaks
        for c in range(2):
            base = lowpass(rng.standard_normal(n), 160, 2)
            base *= 0.55 + 0.45 * np.sin(2 * math.pi * 0.031 * tt + c * 1.1)
            buf[:, c] += base * 0.9
            air = bandpass(rng.standard_normal(n), 220, 900, 2)
            air *= 0.42 + 0.36 * np.sin(2 * math.pi * 0.052 * tt + c * 2.0)
            buf[:, c] += air * 0.20
        hum = np.sin(2 * math.pi * 50 * tt) * 0.05 + np.sin(2 * math.pi * 100 * tt + 0.5) * 0.025
        buf += hum[:, None] * (0.8 + 0.2 * np.sin(2 * math.pi * 0.13 * tt))[:, None]
        # distant metal groans
        for i, st in enumerate([3.5, 12.8, 21.2, 31.4, 37.0]):
            f = rng.uniform(80, 150); dr = rng.uniform(2.5, 4.5)
            x = fm_tone(f, dr, ratio=1.41, index=3.0, decay=1.0) * (0.08 + 0.05 * rng.random())
            add_stereo(buf, to_stereo(lowpass(x, 700), rng.uniform(-0.65, 0.65)), st, 0.45)
            add_stereo(buf, to_stereo(lowpass(x, 500, 1), rng.uniform(-0.65, 0.65)), st + rng.uniform(0.2, 0.4), 0.35)
        # drips
        for i in range(22):
            st = rng.uniform(0.5, dur - 1.5)
            f0 = rng.uniform(1000, 1900)
            d = sweep(f0, f0 * rng.uniform(0.48, 0.7), 0.11) * np.exp(-t(int(0.11 * SR)) * 36)
            add_stereo(buf, to_stereo(d, rng.uniform(-0.8, 0.8)), st, 0.07)
            add_stereo(buf, to_stereo(d * 0.3, rng.uniform(-0.6, 0.6)), st + rng.uniform(0.14, 0.28), 0.05)
        # far rumble
        for st in (8.0, 25.5):
            d = lowpass(rng.standard_normal(int(3.5 * SR)), 55) * np.exp(-t(int(3.5 * SR)) * 1.2) * 0.26
            add_stereo(buf, to_stereo(d, 0.0), st, 0.8)
        wet = reverb(buf[: n], decay=1.7, mix=0.18, damp=2200, seed=21)[:n]
        wet = loopify(wet, 2.5)
        write_wav(name, wet, 0.60)
    elif mode == "electric":
        # fluorescent electric hum + ventilation hiss + relay ticks
        for c in range(2):
            nz = bandpass(rng.standard_normal(n), 800, 5200, 2) * 0.06
            nz *= 0.55 + 0.45 * np.sin(2 * math.pi * 0.17 * tt + c * 1.3)
            buf[:, c] += nz
            vent = bandpass(rng.standard_normal(n), 180, 700, 2) * 0.12
            buf[:, c] += vent * (0.8 + 0.2 * np.sin(2 * math.pi * 0.09 * tt + c))
        sq = signal.square(2 * math.pi * 100 * tt) * 0.022 + np.sin(2 * math.pi * 50 * tt) * 0.06
        buf += sq[:, None]
        # fluorescent crackle
        for i in range(26):
            st = rng.uniform(0.3, dur - 0.5)
            ln = rng.uniform(0.04, 0.18)
            z = highpass(rng.standard_normal(int(ln * SR)), 1800) * np.exp(-t(int(ln * SR)) * 35)
            add_stereo(buf, to_stereo(z, rng.uniform(-0.8, 0.8)), st, 0.07)
        for i in range(16):
            st = rng.uniform(0.2, dur - 0.4)
            beep = np.sin(2 * math.pi * rng.choice([880, 1320, 660]) * t(int(0.05 * SR))) * np.exp(-t(int(0.05 * SR)) * 40)
            add_stereo(buf, to_stereo(beep, rng.uniform(-0.8, 0.8)), st, 0.035)
        wet = loopify(reverb(buf, 1.0, 0.13, 3500, 22)[:n], 2.0)
        write_wav(name, wet, 0.50)
    else:  # b2 platform
        for c in range(2):
            wind = lowpass(rng.standard_normal(n), 210, 2)
            wind *= 0.45 + 0.5 * (0.5 + 0.5 * np.sin(2 * math.pi * 0.037 * tt + c * 2.1)) ** 1.4
            buf[:, c] += wind * 1.05
            whistle = bandpass(rng.standard_normal(n), 340, 520, 4)
            whistle *= (0.5 + 0.5 * np.sin(2 * math.pi * 0.026 * tt + c * 1.6)) ** 2
            buf[:, c] += whistle * 0.24
        sub = np.sin(2 * math.pi * 37 * tt) * (0.5 + 0.5 * np.sin(2 * math.pi * 0.043 * tt)) * 0.18
        buf += sub[:, None]
        # deep tunnel swells
        for st in (4.0, 17.0, 29.5):
            sw = lowpass(rng.standard_normal(int(4.0 * SR)), 85) * np.sin(np.linspace(0, math.pi, int(4.0 * SR))) ** 1.5 * 0.42
            add_stereo(buf, to_stereo(sw, rng.uniform(-0.2, 0.2)), st, 1.0)
        # metallic distant screeches
        for i, st in enumerate([6.8, 15.5, 23.0, 33.6, 38.1]):
            f = rng.uniform(480, 870); dr = rng.uniform(1.3, 2.4)
            x = sweep(f, f * rng.uniform(0.86, 0.95), dr) * np.sin(np.linspace(0, math.pi, int(dr * SR))) * 0.07
            x *= 0.6 + 0.4 * np.sin(2 * math.pi * rng.uniform(6, 13) * t(len(x)))
            add_stereo(buf, to_stereo(x, rng.uniform(-0.7, 0.7)), st, 0.5)
        for i in range(16):
            st = rng.uniform(0.5, dur - 1.5)
            f0 = rng.uniform(800, 1500)
            d = sweep(f0, f0 * 0.55, 0.12) * np.exp(-t(int(0.12 * SR)) * 32)
            add_stereo(buf, to_stereo(d, rng.uniform(-0.8, 0.8)), st, 0.07)
        wet = loopify(reverb(buf, 2.2, 0.22, 2000, 23)[:n], 3.0)
        write_wav(name, wet, 0.62)


def make_chase_theme():
    bpm = 144.0
    beat = 60.0 / bpm
    bars = 16
    total = bars * 4 * beat + 0.8
    n = int(total * SR)
    buf = np.zeros((n, 2))
    # pattern in D phrygian-ish
    bass_seq = [73.42, 73.42, 87.31, 77.78, 73.42, 73.42, 98.0, 92.5, 73.42, 73.42, 87.31, 103.83, 98.0, 92.5, 87.31, 77.78]
    # drums + bass
    for bar in range(bars):
        section = bar // 4
        for b in range(4):
            st = bar * 4 * beat + b * beat
            # kick on 1 and 3 (+ pickup in later sections)
            if b in (0, 2) or (section >= 2 and b == 3):
                k = sweep(130, 42, 0.28) * np.exp(-t(int(0.28 * SR)) * 15)
                k += rng.standard_normal(int(0.28 * SR)) * np.exp(-t(int(0.28 * SR)) * 120) * 0.3
                add_stereo(buf, to_stereo(k, 0.0), st, 0.95)
            if b in (1, 3):
                sn = bandpass(rng.standard_normal(int(0.22 * SR)), 700, 5200, 2) * np.exp(-t(int(0.22 * SR)) * 22)
                sn += np.sin(2 * math.pi * 170 * t(int(0.22 * SR))) * np.exp(-t(int(0.22 * SR)) * 28) * 0.5
                add_stereo(buf, to_stereo(sn, rng.uniform(-0.15, 0.15)), st, 0.52)
            # hats every 8th
            for sub in (0, 0.5):
                ht = highpass(rng.standard_normal(int(0.045 * SR)), 6800) * np.exp(-t(int(0.045 * SR)) * 80)
                add_stereo(buf, to_stereo(ht, 0.25 if sub == 0 else -0.25), st + sub * beat, 0.22 if section >= 1 else 0.14)
        # bass eighth-notes
        for e in range(8):
            st = bar * 4 * beat + e * beat * 0.5
            freq = bass_seq[(bar * 8 + e) % len(bass_seq)]
            ln = beat * 0.48
            tt = t(int(ln * SR))
            saw = 2 * ((freq * tt) % 1.0) - 1.0
            saw += 0.5 * (2 * ((freq * 1.006 * tt + 0.3) % 1.0) - 1.0)
            env = np.exp(-tt * 7) * env_adsr(len(tt), 0.005, 0.04, 0.7, 0.05)
            bz = lowpass(saw * env, 360 + section * 160, 2)
            add_stereo(buf, to_stereo(bz, 0.0), st, 0.42 + 0.05 * section)
        # dissonant high fret/noise at bar ends in second half
        if bar >= 8:
            for q in range(4):
                st = bar * 4 * beat + q * beat + beat * 0.25
                f = [1174.66, 1244.5, 1108.7, 1396.9][(bar + q) % 4]
                x = fm_tone(f, 0.35, ratio=3.01, index=4.0, decay=5.0) * 0.16
                add_stereo(buf, to_stereo(x, rng.uniform(-0.5, 0.5)), st, 0.6)
    # cinematic braams / risers
    for st in (0.0, bars * 1.5 * beat, bars * 4 * beat - beat * 5):
        x = pad([36.71, 73.42, 110.0, 146.83], 2.6, 0.9, 520, 0.15)
        add_stereo(buf, to_stereo(x, 0.0), st, 1.4)
    for st, ln in [(bars * 2 * beat, 3.2), (bars * 4 * beat - 4.5, 4.4)]:
        r = bandpass(rng.standard_normal(int(ln * SR)), 400, 4000, 2) * np.linspace(0, 1, int(ln * SR)) ** 3 * 0.25
        add_stereo(buf, to_stereo(r, 0.0), st, 0.8)
    # alarm motif
    for bar in range(8, bars):
        if bar % 2 == 0:
            for i in range(4):
                st = bar * 4 * beat + i * beat
                x = np.sin(2 * math.pi * 932 * t(int(0.22 * SR)) + 3 * np.sin(2 * math.pi * 14 * t(int(0.22 * SR)))) * np.exp(-t(int(0.22 * SR)) * 8)
                add_stereo(buf, to_stereo(x, 0.45 if i % 2 else -0.45), st, 0.15)
    wet = reverb(buf, decay=1.3, mix=0.2, damp=4800, seed=31)
    wet = lowpass(wet, 7800)
    # trim to exact bars and loop crossfade the end
    main = wet[: int((bars * 4 * beat) * SR)]
    main = loopify(np.concatenate([main, wet[int((bars * 4 * beat) * SR): int((bars * 4 * beat) * SR) + int(0.8 * SR)]]), 0.4)
    write_wav("chase_theme.wav", main, 0.86)


def make_ending_music():
    # Dawn — hopeful, bittersweet
    dur = 42.0
    buf = np.zeros((int(dur * SR) + SR * 4, 2))
    sections = [
        (0.0, 10.5, [87.31, 130.81, 164.81, 220.0, 261.63]),       # Fmaj7
        (10.5, 10.5, [65.41, 130.81, 196.0, 220.0, 293.66]),       # C add9
        (21.0, 10.5, [98.0, 146.83, 196.0, 246.94, 329.63]),       # G add9? G B D E
        (31.5, 10.5, [110.0, 146.83, 220.0, 261.63, 329.63]),      # Am add9
    ]
    for st, ln, fs in sections:
        add_stereo(buf, to_stereo(pad(fs, ln + 1.5, 0.6, 1300, 0.18), 0.0), st, 0.9)
    C5, D5, E5, F5, G5, A5, B5, C6, D6, E6 = [523.25, 587.33, 659.25, 698.46, 783.99, 880.0, 987.77, 1046.5, 1174.66, 1318.5]
    mel = [(0.8, E5, 3.2, .42), (2.2, G5, 3.2, .38), (3.7, C6, 3.8, .4), (5.4, B5, 3.0, .33), (6.8, G5, 3.3, .32), (8.4, E5, 3.4, .3),
           (11.4, D5, 3.2, .38), (12.9, E5, 3.2, .34), (14.4, G5, 3.4, .36), (16.0, E5, 3.4, .32), (17.6, D5, 3.2, .30), (19.2, C5, 3.6, .28),
           (22.0, D5, 3.2, .4), (23.6, G5, 3.3, .38), (25.1, B5, 3.6, .37), (26.8, A5, 3.2, .33), (28.4, G5, 3.3, .31), (30.0, D5, 3.5, .28),
           (32.4, E5, 3.4, .38), (34.0, A5, 3.5, .36), (35.5, C6, 3.8, .38), (37.2, B5, 3.4, .32), (38.8, G5, 3.6, .3), (40.2, E5, 4.0, .27)]
    for st, f, ln, a in mel:
        add_stereo(buf, to_stereo(piano(f, ln, a, 1.0), rng.uniform(-0.4, 0.4)), st, 0.92)
        add_stereo(buf, to_stereo(piano(f / 2, ln * 1.05, a * 0.35, 0.7), 0.15), st + 0.02, 0.8)
        add_stereo(buf, to_stereo(bell(f * 2, ln * 0.8, a * 0.2), -0.2), st, 0.8)
    for i in range(14):
        add_stereo(buf, heartbeat(1.4, 1, 0.12, 0.7), 1.0 + i * 2.8, 1.0)
    wet = reverb(buf, decay=3.4, mix=0.44, damp=3600, seed=41)[: int(dur * SR)]
    write_wav("ending_dawn.wav", wet, 0.78)

    # Sparse, lonely "echo" / alone theme
    dur = 38.0
    buf = np.zeros((int(dur * SR) + SR * 4, 2))
    add_stereo(buf, to_stereo(pad([36.71, 73.42, 146.83, 220.0], dur, 0.7, 520, 0.1), 0.0), 0.0, 1.0)
    add_stereo(buf, to_stereo(pad([87.31, 174.61, 261.63], 18.0, 0.4, 700, 0.1), 0.0), 19.0, 0.8)
    A4, Bb4, C5, D5, E5, F5, G5, A5 = [440.0, 466.16, 523.25, 587.33, 659.25, 698.46, 783.99, 880.0]
    notes = [(2.0, A4, 4.0, .42), (4.8, D5, 4.0, .36), (7.2, C5, 4.0, .31), (9.4, A4, 4.5, .3), (12.8, F5, 4.0, .32),
             (15.2, E5, 4.0, .31), (17.6, D5, 4.5, .28), (20.6, C5, 4.0, .34), (23.2, A4, 4.0, .3), (25.2, G5, 4.0, .27),
             (27.8, F5, 4.0, .3), (30.2, D5, 4.2, .29), (32.8, E5, 4.5, .25), (35.4, A4, 4.0, .22)]
    for st, f, ln, a in notes:
        add_stereo(buf, to_stereo(piano(f, ln, a, 0.72), rng.uniform(-0.45, 0.45)), st, 0.9)
        add_stereo(buf, to_stereo(bell(f * 2, ln * 0.6, a * 0.16), -0.25), st + 0.03, 0.8)
    # radio static fading in and out
    n = int(dur * SR)
    st_noise = bandpass(rng.standard_normal(n), 1200, 4200, 2) * 0.045 * (0.45 + 0.55 * np.sin(2 * math.pi * 0.04 * t(n)) ** 2)
    add_stereo(buf, to_stereo(st_noise, 0.5), 0.0, 1.0)
    for i in range(7):
        add_stereo(buf, to_stereo(fm_tone(880 + i * 33, 0.25, 2.0, 5.0, 8.0) * 0.05, -0.55), 3.0 + i * 5.2, 0.8)
    wet = reverb(buf, decay=3.8, mix=0.5, damp=2800, seed=42)[:n]
    wet = loopify(wet, 2.5)
    write_wav("ending_echo.wav", wet, 0.75)


# ---------------------------------------------------------------------------
# SFX
# ---------------------------------------------------------------------------
def sfx_footsteps():
    for i in range(4):
        n = int(0.34 * SR); tt = t(n)
        x = lowpass(rng.standard_normal(n), 170) * np.exp(-tt * 35) * 0.9
        x += bandpass(rng.standard_normal(n), 450, 1800) * np.exp(-tt * 58) * 0.5
        x += np.sin(2 * math.pi * 78 * tt) * np.exp(-tt * 36) * 0.4
        add(x, bandpass(rng.standard_normal(int(0.09 * SR)), 1200, 3000) * np.exp(-t(int(0.09 * SR)) * 70), 0.035, 0.22)
        wet = reverb(x, 0.8, 0.14, 1800, 50 + i + i)[:, 0]
        write_wav(f"footstep_tile_{i+1}.wav", wet, 0.62)
    for i in range(3):
        n = int(0.42 * SR); tt = t(n)
        x = np.sin(2 * math.pi * (155 + i * 14) * tt) * np.exp(-tt * 23) * 0.5
        x += bandpass(rng.standard_normal(n), 260, 900) * np.exp(-tt * 30) * 0.55
        x += lowpass(rng.standard_normal(n), 140) * np.exp(-tt * 26) * 0.6
        add(x, bandpass(rng.standard_normal(int(0.1 * SR)), 1800, 4200) * np.exp(-t(int(0.1 * SR)) * 50), 0.01, 0.2)
        wet = reverb(x, 1.1, 0.2, 1500, 70 + i)[:, 0]
        write_wav(f"footstep_metal_{i+1}.wav", wet, 0.62)
    for i in range(3):
        n = int(0.38 * SR); tt = t(n)
        x = bandpass(rng.standard_normal(n), 250, 1600) * np.exp(-tt * 20) * 0.6
        x *= 0.6 + 0.4 * np.sin(2 * math.pi * 37 * tt + rng.random() * 6) ** 2
        x += lowpass(rng.standard_normal(n), 120) * np.exp(-tt * 28) * 0.55
        wet = reverb(x, 0.7, 0.12, 1600, 80 + i)[:, 0]
        write_wav(f"footstep_wet_{i+1}.wav", wet, 0.6)


def sfx_ui_and_reading():
    n = int(0.08 * SR); tt = t(n)
    x = np.sin(2 * math.pi * 1900 * tt) * np.exp(-tt * 70) + bandpass(rng.standard_normal(n), 2400, 6000) * np.exp(-tt * 130) * 0.2
    write_wav("ui_hover.wav", x, 0.25)
    x = sweep(420, 760, 0.11) * np.exp(-t(int(0.11 * SR)) * 25) * 0.6 + bandpass(rng.standard_normal(int(0.11 * SR)), 1200, 4500) * np.exp(-t(int(0.11 * SR)) * 60) * 0.25
    write_wav("ui_click.wav", reverb(x, 0.25, 0.1, 3500, 1)[:, 0], 0.38)
    x = rng.standard_normal(int(0.32 * SR))
    x = bandpass(x, 900, 4300) * env_adsr(len(x), 0.04, 0.12, 0.2, 0.12) * (0.6 + 0.4 * np.sin(2 * math.pi * 27 * t(len(x))))
    write_wav("note_open.wav", x, 0.25)
    x = bandpass(rng.standard_normal(int(0.22 * SR)), 500, 2400) * env_adsr(int(0.22 * SR), 0.02, 0.1, 0.2, 0.08)
    write_wav("note_close.wav", x, 0.22)
    # tiny text blip
    x = np.sin(2 * math.pi * 760 * t(int(0.025 * SR))) * env_adsr(int(0.025 * SR), 0.002, 0.02, 0.1, 0.002)
    write_wav("text_blip.wav", x, 0.14)
    # pickup
    x = bandpass(rng.standard_normal(int(0.25 * SR)), 700, 3500) * env_adsr(int(0.25 * SR), 0.05, 0.1, 0.1, 0.1) * 0.55
    add(x, bell(660, 0.55, 0.28), 0.05, 1.0)
    add(x, bell(990, 0.55, 0.14), 0.1, 1.0)
    write_wav("pickup.wav", x, 0.55)
    # small melancholy confirmation used for reading a key clue
    x = np.zeros(int(1.2 * SR)); add(x, bell(523.25, 1.1, 0.4), 0.0); add(x, bell(659.25, 1.1, 0.28), 0.12); add(x, bell(783.99, 1.1, 0.2), 0.26)
    write_wav("clue_sting.wav", reverb(x, 1.4, 0.35, 3200, 4)[:, 0], 0.5)


def sfx_doors_and_power():
    # gate shutter open (rolling steel)
    dur = 2.8; n = int(dur * SR); tt = t(n)
    x = lowpass(rng.standard_normal(n), 850) * (0.35 + 0.65 * np.sin(2 * math.pi * 17 * tt) ** 2) * env_adsr(n, 0.2, 0.3, 0.75, 0.4)
    x *= 0.55
    x += np.sin(2 * math.pi * 61 * tt) * 0.55 * (0.4 + 0.6 * np.sin(2 * math.pi * 17 * tt) ** 2) * env_adsr(n, 0.15, 0.3, 0.65, 0.4)
    for st in (0.0, 0.35, 2.35):
        add(x, lowpass(rng.standard_normal(int(0.3 * SR)), 500) * np.exp(-t(int(0.3 * SR)) * 18) * 0.8, st)
    write_wav("gate_open.wav", reverb(x, 1.8, 0.25, 1900, 6)[:, 0], 0.75)
    # locked door rattle
    n = int(0.55 * SR); x = np.zeros(n)
    for st in (0.0, 0.09, 0.19, 0.3):
        c = bandpass(rng.standard_normal(int(0.13 * SR)), 450, 2800) * np.exp(-t(int(0.13 * SR)) * 34)
        c += np.sin(2 * math.pi * 208 * t(int(0.13 * SR))) * np.exp(-t(int(0.13 * SR)) * 28) * 0.7
        add(x, c, st, 0.5 + 0.2 * rng.random())
    write_wav("door_locked.wav", reverb(x, 0.8, 0.2, 2200, 7)[:, 0], 0.5)
    # breaker toggle
    n = int(0.2 * SR); tt = t(n)
    x = np.sin(2 * math.pi * 135 * tt) * np.exp(-tt * 42) * 0.8 + bandpass(rng.standard_normal(n), 900, 4200) * np.exp(-tt * 95) * 0.5
    x += lowpass(rng.standard_normal(n), 300) * np.exp(-tt * 36) * 0.6
    write_wav("breaker_toggle.wav", reverb(x, 0.5, 0.14, 2500, 8)[:, 0], 0.6)
    # breaker failure zap
    n = int(0.7 * SR); tt = t(n)
    zap = bandpass(rng.standard_normal(n), 1100, 6200) * (0.4 + 0.6 * np.abs(np.sin(2 * math.pi * 31 * tt))) * np.exp(-tt * 7)
    x = zap * 0.5 + np.sin(2 * math.pi * 55 * tt) * np.exp(-tt * 8) * 0.7 + sweep(95, 38, 0.7) * np.exp(-tt * 4) * 0.6
    write_wav("breaker_fail.wav", reverb(x, 1.1, 0.2, 2600, 9)[:, 0], 0.7)
    # breaker success — clunks, buzz swell, power rises
    n = int(3.6 * SR); x = np.zeros(n); tt = t(n)
    for i, st in enumerate((0.0, 0.22, 0.43, 0.66)):
        add(x, lowpass(rng.standard_normal(int(0.22 * SR)), 500) * np.exp(-t(int(0.22 * SR)) * 25) * 0.9, st)
        add(x, np.sin(2 * math.pi * (160 - i * 18) * t(int(0.22 * SR))) * np.exp(-t(int(0.22 * SR)) * 32), st, 0.5)
    rise = sweep(34, 100, 2.4) * np.linspace(0, 1, int(2.4 * SR)) ** 1.6 * 0.5
    add(x, rise, 0.8)
    buzz = np.sin(2 * math.pi * 100 * tt) * 0.22 + np.sin(2 * math.pi * 50 * tt) * 0.13
    buzz *= np.clip((tt - 0.8) / 0.5, 0, 1) * np.clip((3.6 - tt) / 0.6, 0, 1)
    x += buzz
    for st in (0.4, 1.0, 1.8, 2.3):
        add(x, highpass(rng.standard_normal(int(0.1 * SR)), 2500) * np.exp(-t(int(0.1 * SR)) * 60), st, 0.25)
    write_wav("breaker_success.wav", reverb(x, 2.2, 0.28, 2800, 10)[:, 0], 0.82)
    # big power on (for light change) + glass shatter
    n = int(0.9 * SR); tt = t(n)
    x = np.zeros(n)
    for st in (0.0, 0.04, 0.11, 0.19, 0.31):
        sh = highpass(rng.standard_normal(int(0.22 * SR)), 1700) * np.exp(-t(int(0.22 * SR)) * 34)
        add(x, sh, st, 0.4 + 0.2 * rng.random())
    add(x, bandpass(rng.standard_normal(int(0.4 * SR)), 300, 2400) * np.exp(-t(int(0.4 * SR)) * 18), 0.0, 0.6)
    write_wav("glass_break.wav", reverb(x, 1.4, 0.3, 4500, 11)[:, 0], 0.74)
    # keypad
    for name, f, dr in [("keypad_press.wav", 1120, .07), ("lock_success.wav", 880, .42), ("lock_fail.wav", 190, .4)]:
        n = int(dr * SR); tt = t(n)
        if name == "keypad_press.wav":
            x = np.sin(2 * math.pi * f * tt) * np.exp(-tt * 55) * 0.7 + bandpass(rng.standard_normal(n), 2000, 5000) * np.exp(-tt * 160) * 0.25
            write_wav(name, x, 0.38)
        elif name == "lock_success.wav":
            x = np.zeros(n)
            add(x, bell(880, 0.35, 0.3), 0.0); add(x, bell(1320, 0.42, 0.26), 0.13)
            add(x, lowpass(rng.standard_normal(int(0.15 * SR)), 400) * np.exp(-t(int(0.15 * SR)) * 24) * 0.8, 0.32)
            write_wav(name, reverb(x, 0.7, 0.22, 3800, 12)[:, 0], 0.5)
        else:
            x = signal.square(2 * math.pi * f * tt) * 0.28 + np.sin(2 * math.pi * f * 0.5 * tt) * 0.24
            x *= env_adsr(n, 0.01, 0.05, 0.8, 0.1) * (0.7 + 0.3 * np.sin(2 * math.pi * 24 * tt))
            write_wav(name, lowpass(x, 1200), 0.38)
    # flashlight click
    n = int(0.1 * SR); tt = t(n)
    x = bandpass(rng.standard_normal(n), 1500, 6000) * np.exp(-tt * 120) * 0.6 + np.sin(2 * math.pi * 2400 * tt) * np.exp(-tt * 90) * 0.3
    write_wav("flashlight_click.wav", x, 0.45)


def sfx_radio_and_voice():
    # radio on / static loop
    n = int(0.65 * SR); tt = t(n)
    x = bandpass(rng.standard_normal(n), 600, 3300) * (0.4 + 0.6 * np.abs(np.sin(2 * math.pi * 7 * tt))) * env_adsr(n, 0.02, 0.08, 0.6, 0.2) * 0.4
    x += np.sin(2 * math.pi * 660 * tt) * env_adsr(n, 0.005, 0.05, 0.0, 0.05) * 0.2 + np.sin(2 * math.pi * 990 * t(n)) * np.where(tt > 0.12, 1, 0) * env_adsr(n, 0.01, 0.05, 0.0, 0.05) * 0.15
    write_wav("radio_on.wav", x, 0.4)
    n = int(4.0 * SR); tt = t(n)
    x = bandpass(rng.standard_normal(n), 500, 3800) * (0.35 + 0.3 * np.sin(2 * math.pi * 0.74 * tt) ** 2 + 0.15 * np.sin(2 * math.pi * 5.3 * tt))
    x += lowpass(rng.standard_normal(n), 120) * 0.4
    for i in range(12):
        st = rng.uniform(0.1, 3.8); d = int(rng.uniform(0.03, 0.12) * SR)
        add(x, bandpass(rng.standard_normal(d), 1100, 4200) * np.exp(-t(d) * 30), st, 0.5)
    write_wav("radio_static_loop.wav", loopify(x, 0.5), 0.38)
    # radio squelch/voice-like beeps, three variants
    for i in range(3):
        dur = 0.34 + i * 0.06; n = int(dur * SR); tt = t(n)
        f0 = 480 + i * 80
        x = np.sin(2 * math.pi * (f0 + 40 * np.sin(2 * math.pi * 26 * tt)) * tt) * 0.5
        x = bandpass(x + rng.standard_normal(n) * 0.14, 420, 2700)
        x *= np.sin(np.linspace(0, math.pi, n)) ** 0.7 * (0.55 + 0.45 * np.sin(2 * math.pi * 18 * tt) ** 2)
        write_wav(f"radio_squelch_{i+1}.wav", x, 0.26)
    # child sob / whimper (soft, breathy)
    n = int(2.8 * SR); tt = t(n)
    x = np.zeros(n)
    for st, dur, f0 in [(0.1, 0.7, 520), (1.0, 0.55, 470), (1.9, 0.65, 505)]:
        m = int(dur * SR); tm = t(m)
        voice = np.sin(2 * math.pi * (f0 * (1 + 0.06 * np.sin(2 * math.pi * 3.2 * tm))) * tm) * 0.4
        voice += np.sin(2 * math.pi * f0 * 2 * tm) * 0.15 + bandpass(rng.standard_normal(m), 300, 1600) * 0.15
        voice *= np.sin(np.linspace(0, math.pi, m)) ** 1.2 * (0.6 + 0.4 * np.sin(2 * math.pi * 6.5 * tm) ** 2)
        add(x, voice, st)
    x = reverb(lowpass(x, 1900), 1.1, 0.22, 2200, 15)[:n, 0]
    write_wav("child_whimper.wav", x, 0.26)
    # train chime
    x = np.zeros(int(2.4 * SR))
    for i, f in enumerate([659.25, 523.25, 783.99]):
        add(x, bell(f, 1.5, 0.4), i * 0.34)
    write_wav("train_chime.wav", reverb(x, 2.1, 0.35, 3500, 16)[:, 0], 0.5)


def sfx_echo_and_horror():
    # scream / jumpscare hit
    dur = 2.3; n = int(dur * SR); tt = t(n)
    # vocal-like saw pitch bend cluster
    scream = np.zeros(n)
    for k, (f0, f1) in enumerate([(880, 260), (1320, 390), (560, 170), (1760, 1900)]):
        fcurve = f0 * (f1 / f0) ** (tt / dur) * (1 + 0.012 * np.sin(2 * math.pi * (9 + k * 2) * tt))
        ph = 2 * math.pi * np.cumsum(fcurve) / SR
        saw = 2 * ((ph / math.tau) % 1.0) - 1.0
        scream += saw * (0.3 - k * 0.04)
    scream = bandpass(scream, 280, 4200, 2) * (0.45 + 0.55 * np.abs(np.sin(2 * math.pi * 31 * tt)) ** 0.6)
    scream *= np.clip(tt / 0.05, 0, 1) * np.exp(-tt * 0.72)
    # sub hit and noise burst
    sub = sweep(92, 27, 1.4) * np.exp(-t(int(1.4 * SR)) * 2.4) * 1.25
    hit = lowpass(rng.standard_normal(n), 360) * np.exp(-tt * 5.5) * 1.0
    razz = highpass(rng.standard_normal(n), 2800) * np.exp(-tt * 6.5) * 0.35 * (0.3 + 0.7 * np.abs(np.sin(2 * math.pi * 48 * tt)))
    scrape = sweep(2400, 380, 1.1) * np.exp(-tt[: int(1.1 * SR)] * 3.3) * 0.32
    x = scream * 0.9 + hit + razz
    add(x, sub, 0.0, 0.9)
    add(x, scrape, 0.06, 0.5)
    # tail
    x = reverb(x, 2.2, 0.34, 3400, 61)[:n + int(1.0 * SR)]
    write_wav("echo_scare.wav", x, 0.96)
    # chase roar (lower, grows)
    dur = 2.0; n = int(dur * SR); tt = t(n)
    growl = np.zeros(n)
    for f0 in (58, 87, 116, 174):
        fcurve = f0 * (1 + 0.5 * tt / dur) * (1 + 0.04 * np.sin(2 * math.pi * 19 * tt))
        ph = 2 * math.pi * np.cumsum(fcurve) / SR
        growl += (2 * ((ph / math.tau) % 1.0) - 1.0) * 0.4
    growl = bandpass(growl, 65, 1400, 2) * env_adsr(n, 0.2, 0.3, 0.8, 0.4) * (0.6 + 0.4 * np.sin(2 * math.pi * 13 * tt) ** 2)
    growl += lowpass(rng.standard_normal(n), 180) * env_adsr(n, 0.2, 0.3, 0.8, 0.4) * 0.5
    fade_scream = np.sin(2 * math.pi * 740 * tt * (1 - 0.25 * tt / dur)) * env_adsr(n, 0.25, 0.2, 0.6, 0.5) * 0.28
    fade_scream = bandpass(fade_scream, 300, 3200)
    write_wav("echo_roar.wav", reverb(growl + fade_scream, 2.0, 0.3, 2600, 62), 0.86)
    # raspy breath loop 3s
    n = int(3.2 * SR); tt = t(n)
    br = bandpass(rng.standard_normal(n), 280, 1700, 2) * (0.28 + 0.4 * np.sin(2 * math.pi * 0.65 * tt) ** 2)
    br += lowpass(rng.standard_normal(n), 180) * 0.22
    br *= 0.55 + 0.45 * np.clip(np.sin(2 * math.pi * 0.65 * tt), 0, 1)
    write_wav("echo_breath.wav", loopify(br, 0.4), 0.32)
    # steps
    for i in range(3):
        n = int(0.5 * SR); tt = t(n)
        x = lowpass(rng.standard_normal(n), 140) * np.exp(-tt * 25) * 1.0
        x += bandpass(rng.standard_normal(n), 200, 1200) * np.exp(-tt * 30) * 0.55
        x += np.sin(2 * math.pi * (47 + i * 3) * tt) * np.exp(-tt * 23) * 0.8
        x += bandpass(rng.standard_normal(n), 800, 2600) * np.exp(-tt * 55) * 0.25
        write_wav(f"echo_step_{i+1}.wav", reverb(x, 0.9, 0.22, 1800, 65 + i)[:, 0], 0.74)
    # riser 1.5s
    dur = 1.7; n = int(dur * SR); tt = t(n)
    u = tt / dur
    x = sweep(50, 180, dur) * 0.5 + sweep(400, 1800, dur) * 0.2 + bandpass(rng.standard_normal(n), 300, 2500) * u ** 2 * 0.4
    x *= u ** 2
    write_wav("scare_riser.wav", x, 0.55)
    # heartbeat loop 1.1s
    hb = heartbeat(0.88, 2, 0.9, 1.0)
    n = int((0.88 * 2 + 0.44) * SR)
    full = np.zeros(n); full[: min(n, len(hb))] = hb[: min(n, len(hb))]
    write_wav("heartbeat_loop.wav", loopify(full, 0.15), 0.78)
    # alarm loop two-tone
    n = int(4.0 * SR); tt = t(n)
    x = np.zeros(n)
    for i in range(4):
        f = 620 if i % 2 == 0 else 465
        seg = np.sin(2 * math.pi * f * t(int(0.55 * SR)) + 0.6 * np.sin(2 * math.pi * 8 * t(int(0.55 * SR))))
        seg = env_adsr(len(seg), 0.02, 0.1, 0.8, 0.1) * (0.55 + 0.45 * np.sin(2 * math.pi * 16 * t(len(seg))) ** 2)
        add(x, seg, i * 0.9)
    x = bandpass(x, 280, 2800)
    write_wav("alarm_loop.wav", loopify(reverb(x, 1.3, 0.28, 2400, 66)[:n], 0.3), 0.44)
    # low drone tension
    n = int(12.0 * SR); tt = t(n)
    x = np.sin(2 * math.pi * 43.65 * tt) * 0.4 + np.sin(2 * math.pi * 65.41 * tt + 0.4) * 0.2
    x *= 0.55 + 0.45 * np.sin(2 * math.pi * 0.11 * tt) ** 2
    x += lowpass(rng.standard_normal(n), 100) * 0.35
    write_wav("tension_drone.wav", loopify(x, 1.2), 0.5)
    # eerie sighting whisper swell
    n = int(2.4 * SR); tt = t(n)
    x = bandpass(rng.standard_normal(n), 500, 1700, 3) * np.sin(np.linspace(0, math.pi, n)) ** 1.8
    x *= 0.5 + 0.5 * np.sin(2 * math.pi * 3.1 * tt) ** 2
    x += np.sin(2 * math.pi * 146.83 * tt) * np.sin(np.linspace(0, math.pi, n)) ** 3 * 0.3
    write_wav("echo_sighting.wav", reverb(x, 2.8, 0.45, 2000, 67)[:n, 0], 0.4)


def sfx_train_and_misc():
    # train horn
    n = int(3.0 * SR); tt = t(n)
    x = np.zeros(n)
    for f in (98.0, 146.83, 196.0):
        for det in (-0.004, 0.004):
            ph = 2 * math.pi * f * (1 + det) * tt
            x += (2 * ((ph / math.tau) % 1.0) - 1) * 0.22
    x = lowpass(x, 1200, 2) * env_adsr(n, 0.22, 0.25, 0.8, 0.8)
    write_wav("train_horn.wav", reverb(x, 2.8, 0.35, 2100, 71)[: int(4.0 * SR), 0], 0.78)
    # train start rumble
    dur = 6.5; n = int(dur * SR); tt = t(n)
    x = lowpass(rng.standard_normal(n), 180) * (0.45 + 0.55 * np.sin(2 * math.pi * 3.1 * tt) ** 2) * np.clip(tt / 2.2, 0, 1)
    x += np.sin(2 * math.pi * 46 * tt * (1 + 0.02 * tt)) * 0.5 * np.clip(tt / 2.8, 0, 1)
    x += bandpass(rng.standard_normal(n), 500, 2500) * 0.12 * np.clip((tt - 1.2) / 2.5, 0, 1)
    x *= np.clip((dur - tt) / 1.1, 0, 1)
    write_wav("train_start.wav", lowpass(x, 4500), 0.78)
    # door hiss + clunk
    n = int(1.7 * SR); tt = t(n)
    x = highpass(rng.standard_normal(n), 2200) * 0.3 * env_adsr(n, 0.04, 0.25, 0.25, 0.4)
    add(x, lowpass(rng.standard_normal(int(0.32 * SR)), 350) * np.exp(-t(int(0.32 * SR)) * 20) * 0.9, 0.0, 0.9)
    # shift clunk
    add(x, lowpass(rng.standard_normal(int(0.28 * SR)), 450) * np.exp(-t(int(0.28 * SR)) * 22), 0.9, 0.9)
    add(x, np.sin(2 * math.pi * 90 * t(int(0.2 * SR))) * np.exp(-t(int(0.2 * SR)) * 26), 0.9, 0.6)
    write_wav("train_door.wav", reverb(x, 1.2, 0.22, 2600, 72)[:n + int(0.8 * SR), 0], 0.7)
    # tape click/static
    n = int(0.25 * SR); x = bandpass(rng.standard_normal(n), 700, 3900) * env_adsr(n, 0.01, 0.04, 0.3, 0.1) * 0.6
    add(x, np.sin(2 * math.pi * 180 * t(int(0.08 * SR))) * np.exp(-t(int(0.08 * SR)) * 45), 0.0, 0.8)
    write_wav("tape_click.wav", x, 0.36)
    # jump-scare sting "truth discovered" small gnarly cluster
    n = int(1.8 * SR); tt = t(n); x = np.zeros(n)
    for f in (146.83, 207.65, 293.66, 311.13):
        x += np.sin(2 * math.pi * f * tt + 1.7 * np.sin(2 * math.pi * f * 2.01 * tt) * np.exp(-tt * 2.4)) * np.exp(-tt * 1.5) * 0.25
    x *= env_adsr(n, 0.04, 0.2, 0.55, 0.6)
    write_wav("revelation_sting.wav", reverb(x, 2.4, 0.4, 2600, 73)[:n, 0], 0.52)
    # paper/pill rattle
    n = int(0.7 * SR); x = np.zeros(n)
    for i in range(12):
        st = rng.uniform(0, 0.45); d = int(rng.uniform(0.015, 0.05) * SR)
        add(x, bandpass(rng.standard_normal(d), 1800, 5200) * np.exp(-t(d) * 80), st, rng.uniform(0.2, 0.6))
    write_wav("pill_rattle.wav", x, 0.4)
    # wind gust transition
    n = int(2.4 * SR); tt = t(n)
    x = bandpass(rng.standard_normal(n), 200, 1100, 2) * np.sin(np.linspace(0, math.pi, n)) ** 1.2 * 0.5
    write_wav("wind_gust.wav", x + np.sin(2 * math.pi * 57 * tt) * np.sin(np.linspace(0, math.pi, n)) ** 2 * 0.3, 0.45)
    # power down
    n = int(1.5 * SR); tt = t(n)
    x = sweep(220, 38, 1.5) * np.exp(-tt * 1.6) * 0.6 + lowpass(rng.standard_normal(n), 600) * np.exp(-tt * 3.0) * 0.4
    x *= env_adsr(n, 0.01, 0.2, 0.4, 0.5)
    write_wav("power_down.wav", x, 0.6)


def main():
    make_title_theme()
    make_ambient("ambient_b1.wav", 40.0, "b1")
    make_ambient("ambient_electric.wav", 24.0, "electric")
    make_ambient("ambient_b2.wav", 40.0, "b2")
    make_chase_theme()
    make_ending_music()
    sfx_footsteps()
    sfx_ui_and_reading()
    sfx_doors_and_power()
    sfx_radio_and_voice()
    sfx_echo_and_horror()
    sfx_train_and_misc()
    print("AUDIO_DONE")


if __name__ == "__main__":
    main()
