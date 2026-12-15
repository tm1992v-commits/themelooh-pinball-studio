#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Original example music for the "Neon Lab" table, composed and synthesised entirely by code (no samples, no
third-party material). Licence of the code: GPL-3.0-or-later; licence of the generated music: CC0-1.0 (public domain).
Energetic electronic track, 128 BPM, A minor (Am - F - C - G), 32 bars (about 60 s), seamless loop.
Usage: python3 tools/crea_musica_neon_lab.py OUTPUT.wav   (needs numpy; convert to .ogg with ffmpeg)
"""
import sys, wave
import numpy as np

SR = 44100
BPM = 128.0
BEAT = 60.0 / BPM
BAR = 4 * BEAT
BARS = 32
N = int(round(BARS * BAR * SR))
rng = np.random.default_rng(7)
L = np.zeros(N)
R = np.zeros(N)


def note(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def put(sig, t, pan=0.0, gain=1.0):
    i = int(round(t * SR)) % N
    n = len(sig)
    idx = (np.arange(n) + i) % N            # wraps around: seamless loop
    np.add.at(L, idx, sig * gain * (1 - pan) * 0.5 * 2 ** 0.5)
    np.add.at(R, idx, sig * gain * (1 + pan) * 0.5 * 2 ** 0.5)


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for k in range(len(x)):
        acc = (1 - a) * x[k] + a * acc
        y[k] = acc
    return y


def saw(f, dur, detune=0.0):
    t = np.arange(int(dur * SR)) / SR
    s = 2 * ((t * f) % 1.0) - 1
    if detune:
        s = 0.5 * s + 0.5 * (2 * ((t * f * (1 + detune)) % 1.0) - 1)
    return s


def env(n, a=0.005, d=0.2, s=0.0):
    t = np.arange(n) / SR
    e = np.minimum(t / max(a, 1e-4), 1.0) * (s + (1 - s) * np.exp(-t / d))
    return e


# drums -----------------------------------------------------------------------------------------------------------
def kick():
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = 45 + 110 * np.exp(-t / 0.04)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t / 0.18) + 0.3 * np.sin(ph * 2) * np.exp(-t / 0.02)


def clap():
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    z = rng.standard_normal(n)
    z = z - lowpass(z, 900)
    burst = sum(np.exp(-np.maximum(t - k * 0.011, 0) / 0.012) * (t >= k * 0.011) for k in range(3))
    return z * (0.5 * burst + np.exp(-t / 0.09)) * 0.5


def hat(open_=False):
    n = int((0.18 if open_ else 0.05) * SR)
    t = np.arange(n) / SR
    z = rng.standard_normal(n)
    z = z - lowpass(z, 6000)
    return z * np.exp(-t / (0.06 if open_ else 0.015)) * 0.35


K, C, H, HO = kick(), clap(), hat(), hat(True)
duck = np.ones(N)                                # sidechain: bass and pads dip under the kick
for b in range(BARS):
    for q in range(4):
        t0 = b * BAR + q * BEAT
        put(K, t0, gain=0.9)
        i = int(t0 * SR)
        d = int(0.22 * SR)
        idx = (np.arange(d) + i) % N
        duck[idx] = np.minimum(duck[idx], 0.35 + 0.65 * (np.arange(d) / d) ** 0.7)
        if q in (1, 3):
            put(C, t0, pan=0.05, gain=0.7)
        put(HO if b % 4 == 3 and q == 3 else H, t0 + BEAT / 2, pan=0.25, gain=0.8)
        if b >= 8:                               # 16th hats from the second part
            put(H, t0 + BEAT / 4, pan=-0.3, gain=0.4)
            put(H, t0 + 3 * BEAT / 4, pan=-0.3, gain=0.4)

# harmony ---------------------------------------------------------------------------------------------------------
CHORDS = [(57, [0, 3, 7]), (53, [0, 4, 7]), (48, [0, 4, 7]), (55, [0, 4, 7])]   # Am F C G (roots: A3 F3 C3 G3)
bass_bus = np.zeros(N)
pad_bus = np.zeros(N)
for b in range(BARS):
    root, iv = CHORDS[b % 4]
    t_bar = b * BAR
    # bass: rolling 8ths with octave jumps
    for k in range(8):
        m = root - 24 + (12 if k % 2 else 0)
        s = saw(note(m), BEAT / 2 * 0.95) * env(int(BEAT / 2 * 0.95 * SR), 0.003, 0.12, 0.3)
        i = int((t_bar + k * BEAT / 2) * SR)
        bass_bus[(np.arange(len(s)) + i) % N] += s
    # pad: whole-bar chord
    for x in iv + [12]:
        s = saw(note(root + x), BAR, detune=0.006) * env(int(BAR * SR), 0.08, 3.0, 0.6)
        i = int(t_bar * SR)
        pad_bus[(np.arange(len(s)) + i) % N] += s * 0.25
bass_bus = lowpass(bass_bus, 380)
pad_bus = lowpass(pad_bus, 1800)
L += (bass_bus * 0.55 + pad_bus * 0.22) * duck
R += (bass_bus * 0.55 + pad_bus * 0.22) * duck

# arpeggio (16ths, two octaves) with ping-pong delay --------------------------------------------------------------
arp_l = np.zeros(N)
arp_r = np.zeros(N)
for b in range(BARS):
    root, iv = CHORDS[b % 4]
    tones = [root + 12 + x for x in iv] + [root + 24 + x for x in iv]
    pattern = [0, 1, 2, 3, 4, 3, 2, 1, 0, 2, 4, 5, 4, 2, 1, 2]
    for k in range(16):
        m = tones[pattern[k] % len(tones)]
        dur = BEAT / 4
        s = saw(note(m), dur * 0.9) * env(int(dur * 0.9 * SR), 0.002, 0.07, 0.0)
        s = np.sign(s) * np.abs(s) ** 0.6 * 0.5 + s * 0.5      # brighter, square-ish
        i = int((b * BAR + k * dur) * SR)
        idx = (np.arange(len(s)) + i) % N
        g = 0.35 if b >= 4 else 0.2                            # comes in stronger after 4 bars
        arp_l[idx] += s * g
        arp_r[idx] += s * g
dly = int(3 * BEAT / 4 * SR)
arp_l = lowpass(arp_l, 5000)
arp_r = lowpass(arp_r, 5000)
L += arp_l + 0.35 * np.roll(arp_r, dly)
R += arp_r + 0.35 * np.roll(arp_l, 2 * dly)

# lead melody in the second half ----------------------------------------------------------------------------------
MELODY = [(0, 76, 1.5), (1.5, 79, 0.5), (2, 81, 1), (3, 79, 1),       # bar 1 (Am)
          (4, 77, 1.5), (5.5, 76, 0.5), (6, 74, 2),                   # bar 2 (F)
          (8, 72, 1), (9, 74, 1), (10, 76, 1), (11, 79, 1),           # bar 3 (C)
          (12, 81, 1.5), (13.5, 83, 0.5), (14, 79, 2)]                # bar 4 (G)
for rep in range(4):
    start = (16 + rep * 4) * BAR
    for beat_pos, m, d in MELODY:
        dur = d * BEAT
        s = saw(note(m), dur, detune=0.004) * env(int(dur * SR), 0.01, 0.6, 0.5)
        s = lowpass(s, 3500)
        put(s, start + beat_pos * BEAT, pan=0.1, gain=0.22)

# riser before the loop point and before the second half ----------------------------------------------------------
for end_bar in (16, 32):
    n = int(2 * BAR * SR)
    z = rng.standard_normal(n)
    t = np.arange(n) / n
    z = (z - lowpass(z, 300 + 6000 * t[-1])) * t ** 2 * 0.25
    put(z, (end_bar - 2) * BAR, gain=1.0)

# master: soft clip and normalise ----------------------------------------------------------------------------------
mix = np.stack([L, R], axis=1)
mix = np.tanh(mix * 1.3)
mix /= np.max(np.abs(mix)) * 1.05
pcm = (mix * 32767).astype(np.int16)
out = sys.argv[1] if len(sys.argv) > 1 else "neon_lab_gioco.wav"
with wave.open(out, "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(pcm.tobytes())
print("written", out, "%.1f s" % (N / SR))
