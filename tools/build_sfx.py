#!/usr/bin/env python3
"""Renders the game's complete sound set into assets/sfx/*.wav.

Every sound is synthesised from scratch (no samples): additive bells and
celesta, marimba with mallet clicks, Karplus-Strong plucks, FM squeaks,
band-passed noise for paper, whooshes and drums, and a small synthetic room
reverb. Everything sits in C major / C pentatonic, so overlapping cues always
sound consonant.

    python3 tools/build_sfx.py

Requires numpy only. Output: 44.1 kHz mono 16-bit WAV.
"""
import os
import wave
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")
rng = np.random.default_rng(20261116)

# ------------------------------------------------------------------ helpers
NOTE = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1, "A": 0, "A#": 1, "B": 2}


def hz(name):
    """'C5' -> frequency."""
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((NOTE[pitch] + (octave - 4) * 12) / 12)


def silence(dur):
    return np.zeros(int(SR * dur))


def tt(dur):
    return np.arange(int(SR * dur)) / SR


def mix(*parts):
    """Each part: (signal, start_seconds[, gain])."""
    end = max(int(p[1] * SR) + len(p[0]) for p in parts)
    out = np.zeros(end)
    for p in parts:
        sig, start = p[0], int(p[1] * SR)
        gain = p[2] if len(p) > 2 else 1.0
        out[start:start + len(sig)] += sig * gain
    return out


def env(dur, attack=0.004, decay=0.25, curve=1.0):
    t = tt(dur)
    a = np.clip(t / max(attack, 1e-5), 0, 1)
    d = np.exp(-np.maximum(t - attack, 0) / max(decay, 1e-5) * curve)
    return a * d


def adsr(dur, a=0.01, d=0.1, s=0.7, r=0.2):
    t = tt(dur)
    out = np.where(t < a, t / a, np.where(t < a + d, 1 - (1 - s) * (t - a) / d, s))
    rel = np.clip((dur - t) / r, 0, 1)
    return out * rel


def sweep(f0, f1, dur, shape=1.0):
    """Sine with an exponential-ish pitch glide."""
    t = tt(dur)
    k = (t / dur) ** shape
    f = f0 * (f1 / f0) ** k
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def spectral(sig, lo, hi, soft=0.25):
    """Band-pass by spectral shaping (soft log-gaussian edges)."""
    n = len(sig)
    spec = np.fft.rfft(sig)
    f = np.fft.rfftfreq(n, 1 / SR) + 1e-3
    lf = np.log2(f)
    g = np.ones_like(f)
    if lo:
        g *= 1 / (1 + np.exp(-(lf - np.log2(lo)) / soft))
    if hi:
        g *= 1 / (1 + np.exp((lf - np.log2(hi)) / soft))
    return np.fft.irfft(spec * g, n)


def noise(dur):
    return rng.standard_normal(int(SR * dur))


def band_noise(dur, lo, hi, soft=0.3):
    return normalize_peak(spectral(noise(dur), lo, hi, soft))


def hop_pad(n, chunks):
    return 2 * max(1, n // chunks) + 16


def moving_band(dur, f0, f1, width=1.0, chunks=24):
    """Noise whose pass band glides from f0 to f1 (overlap-add)."""
    n = int(SR * dur)
    out = np.zeros(n + hop_pad(n, chunks))
    hop = max(1, n // chunks)
    win = np.hanning(hop * 2)
    src = noise(dur + 0.2)
    for i in range(chunks + 1):
        k = i / chunks
        fc = f0 * (f1 / f0) ** k
        seg = src[i * hop:i * hop + hop * 2]
        if len(seg) < hop * 2:
            break
        seg = spectral(seg, fc / 2 ** (width / 2), fc * 2 ** (width / 2), 0.2)
        out[i * hop:i * hop + hop * 2] += seg * win
    return normalize_peak(out[:n])


def normalize_peak(sig, peak=1.0):
    m = np.max(np.abs(sig)) + 1e-9
    return sig / m * peak


def fade_out(sig, dur=0.02):
    n = min(len(sig), int(SR * dur))
    sig = sig.copy()
    sig[-n:] *= np.linspace(1, 0, n) ** 2
    return sig


def lowpass(sig, cutoff):
    return spectral(sig, None, cutoff, 0.2)


def highpass(sig, cutoff):
    return spectral(sig, cutoff, None, 0.2)


IRS = {}


def reverb(sig, size=1.2, wet=0.25, bright=6000):
    """Convolution with a synthetic room: early reflections + noise tail."""
    key = (size, bright)
    if key not in IRS:
        n = int(SR * size)
        t = np.arange(n) / SR
        tail = rng.standard_normal(n) * np.exp(-t / (size / 6.5))
        tail = lowpass(tail, bright)
        ir = tail * 0.6
        for delay, g in [(0.011, 0.5), (0.019, 0.38), (0.027, 0.3), (0.041, 0.22), (0.053, 0.16)]:
            ir[int(delay * SR)] += g
        ir[0] = 0
        IRS[key] = ir / np.sqrt(np.sum(ir ** 2))
    ir = IRS[key]
    n = len(sig) + len(ir)
    size_fft = 1 << (n - 1).bit_length()
    w = np.fft.irfft(np.fft.rfft(sig, size_fft) * np.fft.rfft(ir, size_fft), size_fft)[:n]
    dry = np.concatenate([sig, np.zeros(len(ir))])
    return dry * (1 - wet * 0.5) + w * wet


def trim(sig, threshold=1e-4):
    idx = np.where(np.abs(sig) > threshold)[0]
    if len(idx) == 0:
        return sig
    return sig[:idx[-1] + int(0.01 * SR)]


# ------------------------------------------------------------------ voices
def bell(f, dur=1.2, bright=1.0, decay=0.6):
    """Celesta / glockenspiel: inharmonic partials, the upper ones die first."""
    t = tt(dur)
    partials = [(1.0, 1.0, 1.0), (2.0, 0.45 * bright, 0.55), (2.76, 0.32 * bright, 0.38),
                (5.40, 0.18 * bright, 0.2), (8.93, 0.09 * bright, 0.11)]
    out = np.zeros_like(t)
    for ratio, amp, life in partials:
        if f * ratio > SR * 0.45:
            continue
        out += amp * np.sin(2 * np.pi * f * ratio * t + rng.random() * 6) * np.exp(-t / (decay * life))
    click = band_noise(0.006, f * 2, f * 6) * 0.15
    out[:len(click)] += click
    return out * np.clip(t / 0.0015, 0, 1)


def marimba(f, dur=0.6, decay=0.22):
    t = tt(dur)
    out = np.sin(2 * np.pi * f * t) * np.exp(-t / decay)
    out += 0.35 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t / (decay * 0.25))
    out += 0.12 * np.sin(2 * np.pi * f * 9.2 * t) * np.exp(-t / (decay * 0.08))
    mallet = band_noise(0.012, 800, 5000) * np.linspace(1, 0, int(SR * 0.012)) * 0.25
    out[:len(mallet)] += mallet
    return out * np.clip(t / 0.002, 0, 1)


def pluck(f, dur=0.6, damp=0.996, bright=0.5):
    """Karplus-Strong string."""
    n = int(SR * dur)
    period = int(SR / f)
    buf = spectral(rng.standard_normal(period), None, 2000 + bright * 9000, 0.4)
    out = np.zeros(n)
    out[:period] = buf
    for i in range(period, n):
        out[i] = damp * 0.5 * (out[i - period] + out[i - period - 1 if i - period - 1 >= 0 else 0])
    return out


def fm(f, dur, ratio=2.0, index=2.0, idecay=0.15, decay=0.4, vib=0.0):
    t = tt(dur)
    mod = index * np.exp(-t / idecay) * np.sin(2 * np.pi * f * ratio * t)
    v = 1 + vib * np.sin(2 * np.pi * 6 * t)
    return np.sin(2 * np.pi * np.cumsum(f * v) / SR + mod) * np.exp(-t / decay)


def brass(f, dur, attack=0.04, bright=3500):
    """Soft synth brass: band-limited saw, filter opening with the attack."""
    t = tt(dur)
    saw = np.zeros_like(t)
    k = 1
    while f * k < 9000:
        saw += np.sin(2 * np.pi * f * k * t * (1 + 0.0015 * np.sin(2 * np.pi * 5.2 * t))) / k
        k += 1
    sig = lowpass(saw, bright)
    return sig * adsr(dur, attack, 0.15, 0.75, min(0.25, dur * 0.4))


def pad(freqs, dur, attack=0.3, release=0.8, bright=2600):
    out = np.zeros(int(SR * dur))
    for f in freqs:
        for det in (-0.004, 0.0, 0.0047):
            out += brass(f * (1 + det), dur, attack, bright)
    return out * adsr(dur, attack, 0.2, 0.85, release) / (len(freqs) * 3)


def kick(dur=0.35, f0=150, f1=42, punch=1.0):
    t = tt(dur)
    body = sweep(f0, f1, dur, 0.35) * np.exp(-t / 0.12)
    click = band_noise(0.01, 1500, 7000) * np.linspace(1, 0, int(SR * 0.01)) * 0.5 * punch
    body[:len(click)] += click
    return body


def snare(dur=0.18, tone=210):
    t = tt(dur)
    n = band_noise(dur, 1500, 9000) * np.exp(-t / 0.05)
    b = np.sin(2 * np.pi * tone * t) * np.exp(-t / 0.04) * 0.6
    return n * 0.7 + b


def timpani(f, dur=1.4):
    t = tt(dur)
    out = np.zeros_like(t)
    for ratio, amp in [(1.0, 1.0), (1.5, 0.5), (1.99, 0.3), (2.44, 0.2)]:
        out += amp * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t / (0.5 / ratio))
    out += lowpass(noise(dur), 600) * np.exp(-t / 0.04) * 0.4
    return out


def shimmer(dur, density=60, lo=2500, hi=7000, decay=0.12):
    """Glitter: lots of tiny high bell pings."""
    out = np.zeros(int(SR * dur) + int(SR * 0.4))
    count = int(density * dur)
    pent = [hz(n) for n in ["C7", "D7", "E7", "G7", "A7", "C8"]]
    for _ in range(count):
        start = rng.random() * dur
        f = rng.choice(pent) * (1 + rng.uniform(-0.003, 0.003))
        if f < lo or f > hi * 1.2:
            f = rng.uniform(lo, hi)
        ping = bell(f, 0.3, 0.4, decay) * rng.uniform(0.15, 0.5)
        i = int(start * SR)
        out[i:i + len(ping)] += ping
    return out


def click(freq=3000, dur=0.012, q=0.5):
    return band_noise(dur, freq * (1 - q), freq * (1 + q)) * np.linspace(1, 0, int(SR * dur)) ** 2


def chord_arp(notes, step, voice=bell, **kw):
    return mix(*[(voice(hz(n), **kw), i * step) for i, n in enumerate(notes)])


# ------------------------------------------------------------------ sounds
S = {}

# --- UI: every button family has its own material -------------------------
S["tap"] = mix((sweep(950, 480, 0.06, 0.5) * env(0.06, 0.001, 0.025), 0), (click(4200, 0.006), 0, 0.3))
S["paper"] = mix((band_noise(0.07, 1800, 7000) * env(0.07, 0.002, 0.018), 0, 0.6),
                 (sweep(260, 150, 0.08) * env(0.08, 0.002, 0.03), 0, 0.5),
                 (band_noise(0.05, 2500, 6000) * env(0.05, 0.002, 0.012), 0.035, 0.25))
S["glass"] = reverb(mix((bell(hz("E6"), 0.6, 0.7, 0.35), 0), (bell(hz("B6"), 0.4, 0.4, 0.2), 0.012, 0.35)), 0.9, 0.22)
S["sweet"] = reverb(mix((sweep(420, 1300, 0.05, 0.6) * env(0.05, 0.001, 0.03), 0, 0.8),
                        (bell(hz("G6"), 0.5, 0.6, 0.25), 0.03, 0.5),
                        (bell(hz("C7"), 0.4, 0.4, 0.2), 0.07, 0.3)), 0.8, 0.2)
S["honey"] = reverb(mix((marimba(hz("C5")), 0), (marimba(hz("G5")), 0.035, 0.7)), 0.8, 0.18)
S["sky"] = reverb(mix((fm(hz("A5"), 0.6, 3.01, 1.2, 0.08, 0.3), 0, 0.6),
                      (band_noise(0.15, 3000, 9000) * env(0.15, 0.03, 0.05), 0, 0.15),
                      (bell(hz("E6"), 0.5, 0.5, 0.25), 0.02, 0.4)), 1.0, 0.28)
S["toggle_on"] = mix((marimba(hz("E5"), 0.3, 0.1), 0), (marimba(hz("B5"), 0.4, 0.12), 0.06), (click(5000, 0.005), 0, 0.4))
S["toggle_off"] = mix((marimba(hz("B4"), 0.3, 0.1), 0), (marimba(hz("E4"), 0.4, 0.12), 0.06), (click(3000, 0.005), 0, 0.4))
S["sheet_open"] = reverb(mix((moving_band(0.26, 500, 4200, 1.2) * adsr(0.26, 0.12, 0.05, 0.6, 0.12), 0, 0.35),
                             (bell(hz("C6"), 0.7, 0.6, 0.3), 0.17, 0.55),
                             (bell(hz("G6"), 0.6, 0.5, 0.25), 0.2, 0.35)), 1.0, 0.22)
S["sheet_close"] = mix((moving_band(0.18, 3000, 600, 1.2) * adsr(0.18, 0.04, 0.05, 0.6, 0.1), 0, 0.3),
                       (marimba(hz("G4"), 0.3, 0.07), 0.12, 0.5))
S["discovery"] = reverb(mix((chord_arp(["C6", "E6", "G6", "C7"], 0.045, bell, dur=0.9, decay=0.45), 0),
                            (shimmer(0.4, 50), 0.12, 0.35)), 1.4, 0.3)
S["gear"] = mix((click(2600, 0.01, 0.3), 0), (click(3400, 0.01, 0.3), 0.045, 0.8),
                (sweep(700, 650, 0.05) * env(0.05, 0.001, 0.02), 0.045, 0.25))
S["error"] = mix((fm(330, 0.14, 1.0, 1.5, 0.03, 0.06), 0), (fm(247, 0.2, 1.0, 1.5, 0.03, 0.08), 0.11))
S["floor"] = mix((sweep(720, 520, 0.08) * env(0.08, 0.001, 0.035), 0, 0.8), (bell(hz("G6"), 0.25, 0.3, 0.08), 0.01, 0.15))
S["guest"] = reverb(mix((np.sin(2 * np.pi * np.cumsum(np.interp(tt(0.16), [0, 0.05, 0.16], [620, 1180, 900]) *
                                                     (1 + 0.03 * np.sin(2 * np.pi * 28 * tt(0.16)))) / SR) * adsr(0.16, 0.01, 0.05, 0.8, 0.06), 0, 0.7),
                        (marimba(hz("E6"), 0.3, 0.08), 0.1, 0.3)), 0.7, 0.18)
S["order"] = reverb(mix((sweep(380, 1500, 0.045, 0.5) * env(0.045, 0.001, 0.025), 0, 0.7),
                        (marimba(hz("G5"), 0.4, 0.14), 0.02, 0.7), (marimba(hz("D6"), 0.3, 0.1), 0.06, 0.35)), 0.8, 0.18)
S["capsule"] = mix(*[(click(rng.uniform(1800, 4200), 0.012, 0.25) * rng.uniform(0.4, 1.0), i * 0.028 + rng.uniform(0, 0.01)) for i in range(9)],
                   (marimba(hz("C6"), 0.35, 0.1), 0.24, 0.6))
S["toast"] = reverb(mix((marimba(hz("G5"), 0.4, 0.15), 0, 0.6), (marimba(hz("C6"), 0.5, 0.18), 0.08, 0.6)), 0.9, 0.2)

# --- service ---------------------------------------------------------------
def porcelain(f=2100, dur=0.45):
    t = tt(dur)
    out = np.zeros_like(t)
    for ratio, amp, life in [(1.0, 1.0, 0.18), (1.57, 0.6, 0.12), (2.48, 0.4, 0.08), (3.9, 0.2, 0.05)]:
        out += amp * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t / life)
    return out


S["pickup"] = reverb(mix((porcelain(2050), 0, 0.5), (porcelain(2380), 0.05, 0.35),
                         (sweep(300, 200, 0.06) * env(0.06, 0.001, 0.02), 0, 0.4)), 0.8, 0.2)
S["serve"] = reverb(mix((kick(0.15, 220, 90, 0.2), 0, 0.45), (porcelain(1900, 0.5), 0.005, 0.4),
                        (bell(hz("C6"), 0.8, 0.8, 0.4), 0.09, 0.5), (bell(hz("E6"), 0.8, 0.7, 0.4), 0.15, 0.45),
                        (bell(hz("G6"), 1.0, 0.7, 0.5), 0.21, 0.5), (shimmer(0.3, 40), 0.25, 0.25)), 1.3, 0.28)


def coin_ping(f, dur=0.5):
    """Bright struck metal: two close inharmonic partials beat like a coin."""
    t = tt(dur)
    out = (np.sin(2 * np.pi * f * t) + 0.7 * np.sin(2 * np.pi * f * 1.0065 * t)) * np.exp(-t / 0.16)
    out += 0.5 * np.sin(2 * np.pi * f * 2.63 * t) * np.exp(-t / 0.05)
    out += 0.25 * np.sin(2 * np.pi * f * 4.1 * t) * np.exp(-t / 0.025)
    out[:int(SR * 0.004)] += click(6500, 0.004) * 0.4
    return out


S["coin"] = reverb(mix((coin_ping(hz("B6") / 2), 0, 0.7), (coin_ping(hz("E7") / 2, 0.7), 0.075)), 0.9, 0.22)
for i, n in enumerate(["C7", "D7", "E7", "G7", "A7"]):
    S["coin_land%d" % i] = mix((coin_ping(hz(n) / 2, 0.25) * env(0.25, 0.001, 0.09), 0), (click(7000, 0.003), 0, 0.2))
cascade = []
for i in range(16):
    f = hz(["C6", "D6", "E6", "G6", "A6", "C7", "D7", "E7"][min(7, i // 2)]) * rng.uniform(0.995, 1.005)
    cascade.append((coin_ping(f, 0.35) * rng.uniform(0.45, 0.8), i * 0.045 + rng.uniform(0, 0.012)))
S["coin_shower"] = reverb(mix(*cascade, (shimmer(0.8, 40), 0.1, 0.35)), 1.2, 0.25)
S["star_land"] = reverb(mix((bell(hz("E7"), 0.5, 0.5, 0.2), 0, 0.5), (bell(hz("B7") / 1.0, 0.4, 0.3, 0.15), 0.02, 0.3),
                            (shimmer(0.25, 60), 0, 0.35)), 1.0, 0.3)
xp_notes = ["C5", "E5", "G5", "C6", "E6"]
S["xp"] = reverb(mix(*[(fm(hz(n), 0.18, 1.0, 0.8, 0.04, 0.07) * 0.6, i * 0.038) for i, n in enumerate(xp_notes)],
                     (sweep(500, 2200, 0.22, 1.5) * adsr(0.22, 0.05, 0.05, 0.6, 0.1) * 0.25, 0),
                     (shimmer(0.25, 40, 3000), 0.15, 0.3)), 1.0, 0.25)
S["heart"] = reverb(mix((pluck(hz("E6"), 0.5, 0.993, 0.6), 0, 0.6), (pluck(hz("B6"), 0.4, 0.99, 0.5), 0.05, 0.4),
                        (sweep(900, 1400, 0.05) * env(0.05, 0.001, 0.02), 0, 0.2)), 1.0, 0.25)
S["clean"] = reverb(mix((band_noise(0.36, 2500, 9000) * (0.5 + 0.5 * np.sin(2 * np.pi * 13 * tt(0.36))) * adsr(0.36, 0.03, 0.1, 0.8, 0.1), 0, 0.35),
                        (bell(hz("A6"), 0.6, 0.6, 0.3), 0.3, 0.45), (bell(hz("E7"), 0.5, 0.4, 0.25), 0.36, 0.3),
                        (shimmer(0.3, 50), 0.32, 0.3)), 1.2, 0.25)
S["dish_done"] = reverb(mix((bell(hz("A5"), 1.6, 0.9, 0.9), 0, 0.6), (bell(hz("A6"), 1.2, 0.4, 0.5), 0.004, 0.25),
                            (moving_band(0.3, 600, 3000, 1.5) * adsr(0.3, 0.05, 0.05, 0.5, 0.15), 0.02, 0.18),
                            (chord_arp(["E6", "A6", "C#7"], 0.05, bell, dur=0.9, decay=0.35), 0.05, 0.6), (shimmer(0.5, 50), 0.15, 0.3)), 1.5, 0.3)
S["perfect"] = reverb(mix((sweep(900, 3600, 0.3, 1.4) * adsr(0.3, 0.1, 0.05, 0.6, 0.12) * 0.25, 0),
                          (bell(hz("G6"), 1.2, 0.9, 0.6), 0.18, 0.5), (bell(hz("B6"), 1.2, 0.8, 0.6), 0.18, 0.4),
                          (bell(hz("D7"), 1.2, 0.7, 0.6), 0.18, 0.4), (shimmer(0.6, 90), 0.18, 0.5),
                          (kick(0.2, 300, 120, 0.3), 0.18, 0.25)), 1.6, 0.32)
S["grade_miss"] = mix((fm(196, 0.22, 1.0, 1.2, 0.05, 0.1), 0, 0.8), (fm(165, 0.3, 1.0, 1.2, 0.05, 0.12), 0.09, 0.7))
S["grade_good"] = reverb(mix((marimba(hz("E5")), 0), (marimba(hz("G5")), 0.06)), 0.8, 0.2)
S["grade_great"] = reverb(mix((marimba(hz("E5")), 0), (marimba(hz("G5")), 0.05), (marimba(hz("C6")), 0.1), (bell(hz("C7"), 0.5, 0.4, 0.2), 0.1, 0.3)), 1.0, 0.22)
S["whisk"] = mix((band_noise(0.08, 2500, 8000) * env(0.08, 0.008, 0.025), 0, 0.5),
                 (sweep(600, 950, 0.05) * env(0.05, 0.001, 0.02), 0.01, 0.25))
S["oven_stop"] = mix((kick(0.18, 260, 110, 0.6), 0, 0.6), (click(2200, 0.015, 0.3), 0, 0.5), (bell(hz("A5"), 0.5, 0.5, 0.25), 0.01, 0.35))
gloop = np.zeros(int(SR * 0.5))
for i in range(6):
    b = sweep(rng.uniform(350, 700), rng.uniform(900, 1500), 0.05, 0.6) * env(0.05, 0.002, 0.02)
    s0 = int(rng.uniform(0, 0.42) * SR)
    gloop[s0:s0 + len(b)] += b * rng.uniform(0.3, 0.7)
S["pour"] = mix((band_noise(0.5, 300, 1800) * adsr(0.5, 0.05, 0.1, 0.6, 0.15) * 0.25, 0), (gloop, 0))
S["upgrade"] = reverb(mix(*[(click(2200 + i * 220, 0.012, 0.2), i * 0.04, 0.7) for i in range(7)],
                          (kick(0.25, 200, 70, 0.4), 0.3, 0.5),
                          (bell(hz("C6"), 1.0, 0.8, 0.5), 0.3, 0.45), (bell(hz("E6"), 1.0, 0.7, 0.5), 0.33, 0.4),
                          (bell(hz("G6"), 1.0, 0.7, 0.5), 0.36, 0.4), (bell(hz("C7"), 1.2, 0.6, 0.6), 0.39, 0.4),
                          (shimmer(0.6, 70), 0.3, 0.4)), 1.5, 0.3)
S["gift"] = reverb(mix((moving_band(0.45, 800, 6000, 1.0) * adsr(0.45, 0.25, 0.05, 0.5, 0.15) * 0.3, 0),
                       (chord_arp(["G5", "C6", "E6", "G6", "C7"], 0.05, bell, dur=1.0, decay=0.5), 0.15), (shimmer(0.7, 60), 0.25, 0.4)), 1.6, 0.32)
S["combo_hit"] = reverb(mix((kick(0.3, 170, 48, 1.0), 0, 0.9), (snare(0.15), 0, 0.35)), 0.6, 0.15)
S["impact"] = reverb(mix((kick(0.6, 130, 35, 1.2), 0, 1.0), (lowpass(noise(0.5), 1200) * env(0.5, 0.002, 0.12), 0, 0.3),
                         (snare(0.25, 180), 0, 0.3)), 1.8, 0.3)
S["whoosh"] = moving_band(0.35, 400, 3500, 1.4) * adsr(0.35, 0.18, 0.05, 0.6, 0.14)
S["count_tick"] = mix((click(5200, 0.004, 0.2), 0, 0.6), (sweep(1800, 1500, 0.02) * env(0.02, 0.0005, 0.008), 0, 0.3))
S["stamp"] = reverb(mix((kick(0.35, 120, 40, 0.8), 0, 1.0), (band_noise(0.08, 300, 2500) * env(0.08, 0.001, 0.025), 0, 0.5)), 1.0, 0.18)
for i, n in enumerate(["C6", "E6", "G6"]):
    S["star_slam%d" % i] = reverb(mix((kick(0.3, 180, 55, 0.6), 0, 0.7), (bell(hz(n), 1.2, 0.9, 0.6), 0.005, 0.55),
                                      (bell(hz(n) * 2, 0.8, 0.5, 0.35), 0.01, 0.25), (shimmer(0.4, 60), 0.02, 0.35)), 1.4, 0.3)
# Pitch reference for blip(): a clean celesta C6 the code transposes.
S["bell_ref"] = reverb(bell(hz("C6"), 1.0, 0.7, 0.5), 0.8, 0.12)
S["pluck_ref"] = pluck(hz("C5"), 0.6, 0.995, 0.6)


# --- ceremonies ------------------------------------------------------------
def door_bell(dur=1.6, f=hz("E6")):
    """Shop-door bell on a spring: several quick strikes that ring on."""
    hits = []
    for i, (dt, g) in enumerate([(0, 1.0), (0.07, 0.7), (0.15, 0.55), (0.26, 0.35), (0.4, 0.2)]):
        hits.append((bell(f * (1 + 0.012 * (i % 2)), dur, 1.1, 0.7), dt, g))
        hits.append((bell(f * 1.5, dur * 0.7, 0.8, 0.4), dt + 0.004, g * 0.4))
    return mix(*hits)


def cymbal_swell(dur):
    t = tt(dur)
    return highpass(noise(dur), 4000) * (t / dur) ** 2.5 * 0.5


def roll(dur, f=hz("C3")):
    """Timpani roll swelling in."""
    out = np.zeros(int(SR * dur) + SR)
    n = int(dur / 0.045)
    for i in range(n):
        g = (i / n) ** 1.6
        hit = timpani(f, 0.5) * g * rng.uniform(0.7, 1.0)
        s0 = int(i * 0.045 * SR)
        out[s0:s0 + len(hit)] += hit
    return out


# Opening: door bell, a sweeping curtain whoosh, timpani swell, then a bright
# marimba/celesta flourish landing on a big C major chord with brass and glitter.
flourish = ["C5", "E5", "G5", "C6", "E6", "G6", "C7"]
S["open_fanfare"] = reverb(mix(
    (door_bell(1.5), 0, 0.5),
    (moving_band(0.7, 300, 5000, 1.5) * adsr(0.7, 0.45, 0.05, 0.6, 0.2), 0.15, 0.3),
    (roll(0.65), 0.2, 0.22), (cymbal_swell(0.75), 0.15, 0.6),
    *[(marimba(hz(n), 0.5, 0.18), 0.55 + i * 0.055, 0.55) for i, n in enumerate(flourish)],
    *[(bell(hz(n), 0.9, 0.6, 0.4), 0.55 + i * 0.055, 0.3) for i, n in enumerate(flourish)],
    (timpani(hz("C2"), 1.8), 0.95, 0.65), (kick(0.5, 120, 40, 0.8), 0.95, 0.5),
    (pad([hz("C4"), hz("E4"), hz("G4"), hz("C5")], 1.9, 0.02, 1.0, 3400), 0.95, 1.1),
    (pad([hz("G5"), hz("C6")], 1.5, 0.02, 0.9, 5000), 0.95, 0.35),
    (bell(hz("C7"), 2.0, 0.8, 1.0), 0.95, 0.35), (bell(hz("G7"), 1.6, 0.6, 0.8), 1.0, 0.2),
    (shimmer(1.4, 70), 0.95, 0.45)), 2.2, 0.3)

# Closing: a warm music-box lullaby over a soft pad, a gentle door bell and a
# plagal "amen" (F -> C) to say good night.
lull = [("G5", 0), ("E5", 0.22), ("C5", 0.44), ("D5", 0.66), ("E5", 0.88), ("G5", 1.1), ("C6", 1.42)]
S["close_fanfare"] = reverb(mix(
    (door_bell(1.8, hz("C6")), 0, 0.3),
    *[(bell(hz(n), 1.4, 0.55, 0.7), 0.25 + dt, 0.5) for n, dt in lull],
    *[(pluck(hz(n) / 2, 0.8, 0.996, 0.3), 0.25 + dt, 0.25) for n, dt in lull],
    (pad([hz("F3"), hz("A3"), hz("C4"), hz("F4")], 1.1, 0.3, 0.6, 1800), 0.25, 0.75),
    (pad([hz("C3"), hz("E3"), hz("G3"), hz("C4")], 1.9, 0.35, 1.2, 1800), 1.25, 0.85),
    (bell(hz("E6"), 2.0, 0.5, 1.2), 1.7, 0.25), (shimmer(1.0, 25, 2500, 6000, 0.2), 1.4, 0.3)), 2.6, 0.38)

# Achievement: snare roll crescendo -> impact, brass chord stab, glitter rain.
snroll = mix(*[(snare(0.12) * (0.25 + 0.75 * (i / 14) ** 1.5), i * 0.032) for i in range(15)])
S["achievement"] = reverb(mix(
    (snroll, 0, 0.45), (cymbal_swell(0.5), 0.02, 0.5),
    (kick(0.6, 140, 38, 1.2), 0.5, 0.9), (timpani(hz("G2"), 1.5), 0.5, 0.5),
    (pad([hz("C4"), hz("G4"), hz("C5"), hz("E5")], 0.35, 0.012, 0.25, 4200), 0.5, 1.2),
    (pad([hz("D4"), hz("A4"), hz("D5"), hz("F#5")], 0.3, 0.012, 0.2, 4200), 0.62, 1.1),
    (pad([hz("E4"), hz("B4"), hz("E5"), hz("G#5")], 1.6, 0.012, 1.0, 4600), 0.76, 1.3),
    *[(bell(hz(n), 1.4, 0.8, 0.7), 0.76 + i * 0.04, 0.35) for i, n in enumerate(["E6", "G#6", "B6", "E7"])],
    (shimmer(1.4, 90), 0.76, 0.55)), 2.0, 0.3)
S["level_up"] = reverb(mix(
    *[(brass(hz(n), 0.16, 0.01, 4000), i * 0.11, 0.5) for i, n in enumerate(["C5", "E5", "G5"])],
    (pad([hz("C4"), hz("E4"), hz("G4"), hz("C5"), hz("E5")], 1.4, 0.01, 0.9, 4500), 0.33, 1.4),
    (timpani(hz("C2"), 1.6), 0.33, 0.6), (kick(0.5, 130, 40, 1.0), 0.33, 0.5),
    *[(bell(hz(n), 1.2, 0.8, 0.6), 0.33 + i * 0.05, 0.35) for i, n in enumerate(["C6", "E6", "G6", "C7", "E7"])],
    (shimmer(1.2, 80), 0.33, 0.5)), 2.0, 0.3)

# --- capsule machine -------------------------------------------------------
S["crank_tick"] = mix((click(2400, 0.014, 0.25), 0, 1.0), (click(1200, 0.02, 0.3), 0.003, 0.4),
                      (sweep(500, 420, 0.04) * env(0.04, 0.001, 0.015), 0, 0.3))
drop = []
for i, (dt, g) in enumerate([(0, 1.0), (0.22, 0.55), (0.36, 0.32), (0.45, 0.18), (0.51, 0.1)]):
    drop.append((click(1600, 0.025, 0.5) * g, dt))
    drop.append((sweep(380, 300, 0.07) * env(0.07, 0.001, 0.03) * g, dt, 0.8))
    drop.append((porcelain(1350, 0.15) * g * 0.25, dt))
S["capsule_drop"] = reverb(mix(*drop), 0.8, 0.2)
S["capsule_shake"] = mix(*[(click(rng.uniform(2000, 4500), 0.01, 0.2) * rng.uniform(0.3, 0.8), i * 0.022) for i in range(10)])
tier_chords = [["C5", "E5", "G5"], ["D5", "F#5", "A5", "D6"], ["E5", "G#5", "B5", "E6"], ["F5", "A5", "C6", "F6", "A6"]]
for i, chord in enumerate(tier_chords):
    S["tier_up%d" % (i + 1)] = reverb(mix(
        (moving_band(0.3 + 0.05 * i, 500, 4500 + 1000 * i, 1.2) * adsr(0.3 + 0.05 * i, 0.22, 0.04, 0.6, 0.08), 0, 0.3),
        (kick(0.4, 150, 45, 0.9), 0.28, 0.6 + 0.1 * i),
        (pad([hz(n) for n in chord], 0.9 + 0.2 * i, 0.01, 0.6, 3500 + 600 * i), 0.28, 0.9),
        *[(bell(hz(n) * 2, 1.0, 0.8, 0.5), 0.28 + k * 0.035, 0.3) for k, n in enumerate(chord)],
        (shimmer(0.6 + 0.2 * i, 50 + 25 * i), 0.28, 0.35 + 0.08 * i)), 1.4 + 0.2 * i, 0.3)
S["rainbow_confirm"] = reverb(mix(
    (S["impact"], 0, 0.9), (cymbal_swell(0.2), 0, 0.4),
    (pad([hz("C4"), hz("G4"), hz("C5"), hz("E5"), hz("G5"), hz("C6")], 2.4, 0.01, 1.4, 5200), 0.02, 1.5),
    *[(bell(hz(n), 1.6, 0.9, 0.8), 0.05 + i * 0.06, 0.35) for i, n in enumerate(["C6", "E6", "G6", "C7", "E7", "G7", "C8"])],
    (timpani(hz("C2"), 2.0), 0.0, 0.7), (shimmer(2.2, 110), 0.05, 0.6)), 2.4, 0.32)
S["riser"] = reverb(mix((moving_band(1.2, 300, 7000, 1.0) * np.linspace(0, 1, int(SR * 1.2)) ** 2, 0, 0.35),
                        (sweep(200, 1600, 1.2, 1.6) * np.linspace(0, 1, int(SR * 1.2)) ** 2 * 0.25, 0),
                        (roll(1.1, hz("G2")), 0.05, 0.18)), 1.0, 0.2)
S["capsule_open"] = reverb(mix((sweep(300, 1800, 0.06, 0.5) * env(0.06, 0.001, 0.04), 0, 0.8), (click(3000, 0.02, 0.5), 0, 0.6),
                               (moving_band(0.4, 800, 6000, 1.2) * adsr(0.4, 0.05, 0.05, 0.6, 0.25), 0.02, 0.35),
                               (shimmer(0.6, 80), 0.05, 0.45)), 1.4, 0.28)
reveal_sets = [["C6", "E6", "G6"], ["C6", "E6", "G6", "C7"], ["D6", "F#6", "A6", "D7"], ["E6", "G#6", "B6", "E7"], ["C6", "E6", "G6", "C7", "E7", "G7"]]
for i, notes in enumerate(reveal_sets):
    parts = [*[(bell(hz(n), 1.4, 0.8, 0.6 + 0.1 * i), k * (0.07 - 0.008 * i), 0.45) for k, n in enumerate(notes)],
             (shimmer(0.6 + 0.3 * i, 40 + 20 * i), 0.1, 0.35 + 0.05 * i)]
    if i >= 2:
        parts.append((pad([hz(n) / 2 for n in notes[:3]], 1.2 + 0.3 * i, 0.02, 0.9, 3500 + 500 * i), 0.0, 0.7 + 0.1 * i))
        parts.append((kick(0.5, 140, 40, 1.0), 0, 0.6))
    if i >= 3:
        parts.append((timpani(hz(notes[0][:-1] + "2"), 1.6), 0, 0.6))
    S["reveal%d" % i] = reverb(mix(*parts), 1.4 + 0.2 * i, 0.3)


# ------------------------------------------------------------------ write
LOUDNESS = {  # target peak per family; quiet UI, bold ceremonies
    "count_tick": 0.35, "whisk": 0.55, "tap": 0.6, "paper": 0.6, "floor": 0.5, "crank_tick": 0.6,
    "capsule_shake": 0.5, "toast": 0.6, "bell_ref": 0.7, "pluck_ref": 0.7,
}


def write(name, sig):
    sig = np.tanh(normalize_peak(sig, 1.15)) / np.tanh(1.15)
    # Cut the tail once it has fallen 48 dB (inaudible next to the game).
    sig = trim(sig, 0.004)
    sig = fade_out(sig, 0.06) * LOUDNESS.get(name.rstrip("0123456789") if name not in LOUDNESS else name, 0.89)
    data = (np.clip(sig, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, sig in S.items():
        write(name, sig)
    print("wrote %d sounds to %s" % (len(S), os.path.abspath(OUT)))
