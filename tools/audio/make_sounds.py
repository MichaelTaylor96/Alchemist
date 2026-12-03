"""Synthesizes every sound effect, ambience loop and music track in
assets/audio/ from scratch with numpy (no samples), then encodes the long
loops as Ogg Vorbis with ffmpeg. Run: python3 tools/audio/make_sounds.py
"""
import os, subprocess, wave
import numpy as np

SR = 22050
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "audio")
rng = np.random.default_rng(3)


def t(d):
    return np.arange(int(SR * d)) / SR


def env(n, a=0.005, d=0.1, s=0.0, r=0.0, total=None):
    """Attack-decay(-sustain-release) envelope over n samples."""
    x = np.zeros(n)
    A, D, R = int(a * SR), int(d * SR), int(r * SR)
    A = max(A, 1)
    x[:A] = np.linspace(0, 1, A)
    end = min(n, A + D)
    x[A:end] = np.linspace(1, s, end - A)
    if end < n:
        x[end:n - R] = s
        if R:
            x[n - R:] = np.linspace(s, 0, R)
    return x


def expdecay(n, tau):
    return np.exp(-np.arange(n) / (tau * SR))


def noise(n):
    return rng.uniform(-1, 1, n)


def lowpass(x, cutoff):
    """One-pole low-pass, cutoff in Hz (can be an array)."""
    cutoff = np.broadcast_to(np.asarray(cutoff, float), x.shape)
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a[i]) * x[i] + a[i] * acc
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def sweep(f0, f1, d, curve=2.0):
    n = int(SR * d)
    k = np.linspace(0, 1, n) ** curve
    f = f0 + (f1 - f0) * k
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def pluck(freq, d, bright=0.5, decay=0.996):
    """Karplus-Strong plucked string, processed a period at a time."""
    n = int(SR * d)
    N = max(2, int(SR / freq))
    buf = lowpass(noise(N), 2000 + 6000 * bright)
    out = np.zeros(n + N)
    out[:N] = buf
    i = N
    while i < n + N:
        seg = out[i - N:i]
        nxt = decay * 0.5 * (seg + np.roll(seg, -1))
        nxt[-1] = decay * 0.5 * (seg[-1] + out[i - N]) if i - N < len(out) else nxt[-1]
        k = min(N, n + N - i)
        out[i:i + k] = nxt[:k]
        i += N
    return out[N:N + n]


def reverb(x, seconds=2.0, mix=0.3, damp=3000):
    n = int(SR * seconds)
    ir = noise(n) * np.exp(-np.arange(n) / (SR * seconds / 6.0))
    ir = lowpass(ir, damp)
    ir[0] = 0
    L = len(x) + n
    size = 1 << int(np.ceil(np.log2(L)))
    wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:len(x)]
    wet /= np.max(np.abs(wet)) + 1e-9
    return x * (1 - mix) + wet * mix * np.max(np.abs(x))


def loop_reverb(x, seconds=2.5, mix=0.35, damp=3000):
    """Reverb that wraps around, so a loop's tail feeds its start."""
    n = int(SR * seconds)
    ir = noise(n) * np.exp(-np.arange(n) / (SR * seconds / 6.0))
    ir = lowpass(ir, damp)
    ir[0] = 0
    X = np.fft.rfft(x)
    irp = np.zeros(len(x))
    irp[:min(n, len(x))] = ir[:min(n, len(x))]
    wet = np.fft.irfft(X * np.fft.rfft(irp), len(x))
    wet /= np.max(np.abs(wet)) + 1e-9
    return x * (1 - mix) + wet * mix * np.max(np.abs(x))


def norm(x, peak=0.85):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def write(name, x, peak=0.85):
    os.makedirs(OUT, exist_ok=True)
    x = norm(x, peak)
    fade = min(len(x), int(0.004 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    return path


def write_ogg(name, x, peak=0.8):
    tmp = write("_tmp_" + name, x, peak)
    out = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4", out], check=True)
    os.remove(tmp)


def note(name):
    names = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
    octave = int(name[-1])
    return 440.0 * 2 ** ((names[name[:-1]] + (octave - 4) * 12 - 9) / 12)


# ------------------------------------------------------------------ SFX

def sfx():
    n = lambda d: int(SR * d)
    # footstep: a soft thud of filtered noise
    x = lowpass(noise(n(0.09)), 900) * expdecay(n(0.09), 0.02)
    write("step", x, 0.5)
    # dodge: a quick whoosh
    d = n(0.25)
    x = lowpass(noise(d), np.linspace(600, 3000, d)) * env(d, 0.03, 0.22)
    write("dodge", x, 0.6)
    # throw: higher whoosh
    x = highpass(lowpass(noise(d), np.linspace(1500, 5000, d)), 400) * env(d, 0.02, 0.2)
    write("throw", x, 0.5)
    # glass shatter: bright noise burst + several high pings
    d = n(0.6)
    x = highpass(noise(d), 3000) * expdecay(d, 0.06)
    for i in range(9):
        start = rng.integers(0, n(0.15))
        f = rng.uniform(2500, 6000)
        p = np.sin(2 * np.pi * f * t(0.25)) * expdecay(n(0.25), rng.uniform(0.02, 0.06))
        x[start:start + len(p)] += p[:len(x) - start] * 0.4
    splash = lowpass(noise(d), 1200) * expdecay(d, 0.12) * 0.7
    write("shatter", reverb(x + splash, 0.8, 0.2), 0.8)
    # harvest: sparkly rising arpeggio
    x = np.zeros(n(0.6))
    for i, f in enumerate([880, 1108, 1318, 1760]):
        p = np.sin(2 * np.pi * f * t(0.3)) * expdecay(n(0.3), 0.08)
        s = n(0.06 * i)
        x[s:s + len(p)] += p
    write("harvest", reverb(x, 1.0, 0.3), 0.6)
    # pickup: two-note chime
    x = np.zeros(n(0.5))
    for i, f in enumerate([1046, 1568]):
        p = (np.sin(2 * np.pi * f * t(0.4)) + 0.3 * np.sin(4 * np.pi * f * t(0.4))) * expdecay(n(0.4), 0.1)
        s = n(0.08 * i)
        x[s:s + len(p)] += p
    write("pickup", reverb(x, 0.8, 0.25), 0.6)
    # ignite: whump of noise with a low swell
    d = n(0.7)
    x = lowpass(noise(d), np.linspace(300, 2500, d) ** 1.0) * env(d, 0.05, 0.6) + 0.5 * sweep(60, 120, 0.7) * env(d, 0.05, 0.6)
    write("ignite", x, 0.7)
    # crumble: crackling and settling debris
    d = n(0.8)
    x = lowpass(noise(d), 1500) * expdecay(d, 0.25)
    crack = (rng.random(d) < 0.004) * rng.uniform(-1, 1, d)
    x += lowpass(crack, 3000) * 3
    write("crumble", x, 0.7)
    # ice crack: sharp crack + tinkling
    d = n(0.9)
    x = highpass(noise(d), 2000) * expdecay(d, 0.03) * 1.5
    for i in range(12):
        s = rng.integers(n(0.05), n(0.6))
        f = rng.uniform(3000, 7000)
        p = np.sin(2 * np.pi * f * t(0.15)) * expdecay(n(0.15), 0.03)
        x[s:s + len(p)] += p[:d - s] * 0.3
    write("ice_crack", reverb(x, 1.2, 0.3), 0.8)
    # rune door: deep stone grinding with a magical shimmer
    d = n(2.2)
    grind = lowpass(noise(d), 200) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t(2.2)))
    shimmer = sum(np.sin(2 * np.pi * f * t(2.2)) for f in (523, 659, 784, 1046)) * 0.15
    x = (grind + shimmer * np.linspace(0, 1, d)) * env(d, 0.1, 0.1, 0.9, 0.8)
    write("door", reverb(x, 2.0, 0.35), 0.8)
    # rest: warm low chord swell
    d = n(1.6)
    x = sum(np.sin(2 * np.pi * note(nn) * t(1.6)) for nn in ("D3", "A3", "D4", "F4")) * env(d, 0.4, 0.2, 0.8, 0.9)
    write("rest", reverb(x, 2.0, 0.4), 0.6)
    # page: paper rustle
    d = n(0.35)
    x = highpass(noise(d), 2500) * (env(d, 0.01, 0.1) + 0.6 * np.roll(env(d, 0.01, 0.12), n(0.12)))
    write("page", x, 0.45)
    # triumph: rising major arpeggio + chord
    d = n(3.0)
    x = np.zeros(d)
    for i, nn in enumerate(("D4", "F#4", "A4", "D5", "F#5", "A5")):
        p = pluck(note(nn), 2.5, 0.7, 0.998)
        s = n(0.09 * i)
        x[s:s + len(p)] += p[:d - s]
    x += 0.4 * sum(np.sin(2 * np.pi * note(nn) * t(3.0)) for nn in ("D3", "A3", "D4")) * env(d, 0.5, 0.5, 0.6, 1.5)
    write("triumph", reverb(x, 3.0, 0.45), 0.8)
    # death: low falling tone
    d = n(1.8)
    x = (sweep(220, 55, 1.8, 0.7) + 0.5 * sweep(330, 70, 1.8, 0.7)) * env(d, 0.02, 1.7)
    write("death", reverb(x, 2.5, 0.45), 0.7)
    # player hurt: punchy thud + grunt-ish formant
    d = n(0.3)
    x = sweep(180, 70, 0.3) * expdecay(d, 0.08) + 0.5 * lowpass(noise(d), 1200) * expdecay(d, 0.03)
    write("hurt_player", x, 0.75)
    # creature sounds
    d = n(0.6)
    gurgle = lowpass(noise(d), 400) * (0.5 + 0.5 * np.sin(2 * np.pi * 18 * t(0.6))) * env(d, 0.05, 0.5)
    write("alert_shambler", gurgle + 0.5 * sweep(120, 200, 0.6) * env(d, 0.05, 0.5), 0.7)
    write("hurt_shambler", lowpass(noise(n(0.25)), 700) * expdecay(n(0.25), 0.06) + 0.4 * sweep(200, 90, 0.25) * expdecay(n(0.25), 0.08), 0.7)
    write("die_shambler", reverb(lowpass(noise(n(0.9)), 500) * expdecay(n(0.9), 0.3) + 0.6 * sweep(160, 40, 0.9) * expdecay(n(0.9), 0.3), 1.0, 0.3), 0.75)
    d = n(0.5)
    whoosh = lowpass(noise(d), np.linspace(800, 4000, d)) * env(d, 0.1, 0.4)
    write("alert_wisp", whoosh + 0.3 * sweep(400, 900, 0.5) * env(d, 0.1, 0.4), 0.6)
    write("hurt_wisp", highpass(noise(n(0.2)), 1500) * expdecay(n(0.2), 0.04), 0.6)
    write("die_wisp", reverb(lowpass(noise(n(0.8)), np.linspace(4000, 200, n(0.8))) * expdecay(n(0.8), 0.3), 1.0, 0.3), 0.7)
    d = n(2.0)
    roar = lowpass(noise(d), 250) * (0.6 + 0.4 * np.sin(2 * np.pi * 9 * t(2.0))) + 0.8 * sweep(55, 80, 2.0) * (0.7 + 0.3 * np.sin(2 * np.pi * 5 * t(2.0)))
    write("alert_warden", reverb(roar * env(d, 0.3, 0.3, 0.8, 1.0), 2.0, 0.4), 0.85)
    write("hurt_warden", lowpass(noise(n(0.4)), 300) * expdecay(n(0.4), 0.1) + 0.6 * sweep(90, 50, 0.4) * expdecay(n(0.4), 0.12), 0.8)
    d = n(3.0)
    x = lowpass(noise(d), 300) * expdecay(d, 0.8) + sweep(70, 25, 3.0, 0.6) * expdecay(d, 1.0)
    write("die_warden", reverb(x, 3.0, 0.45), 0.9)
    # combat
    write("windup", lowpass(noise(n(0.4)), np.linspace(200, 1200, n(0.4))) * env(n(0.4), 0.3, 0.1), 0.4)
    write("lunge", lowpass(noise(n(0.2)), 2000) * env(n(0.2), 0.01, 0.18), 0.6)
    d = n(0.5)
    write("fireball", lowpass(noise(d), np.linspace(3000, 600, d)) * env(d, 0.02, 0.45) + 0.4 * sweep(300, 150, 0.5) * env(d, 0.02, 0.45), 0.6)
    write("fire_hit", lowpass(noise(n(0.4)), 1800) * expdecay(n(0.4), 0.08), 0.6)
    d = n(1.2)
    slam = sweep(90, 30, 1.2, 0.5) * expdecay(d, 0.3) * 1.2 + lowpass(noise(d), 500) * expdecay(d, 0.2)
    write("slam", reverb(slam, 1.5, 0.3), 0.9)
    d = n(1.0)
    write("gas", lowpass(noise(d), 900) * env(d, 0.15, 0.2, 0.6, 0.6), 0.5)
    # explosion: big low boom
    d = n(1.6)
    boom = sweep(110, 30, 1.6, 0.4) * expdecay(d, 0.35) * 1.3 + lowpass(noise(d), np.linspace(4000, 200, d)) * expdecay(d, 0.3)
    write("explosion", reverb(boom, 2.0, 0.3), 0.95)
    # drinking
    d = n(0.22)
    write("gulp", lowpass(noise(d), 500) * env(d, 0.02, 0.18) + 0.6 * sweep(300, 150, 0.22) * env(d, 0.02, 0.18), 0.5)
    # UI
    write("tick", np.sin(2 * np.pi * 1800 * t(0.03)) * expdecay(n(0.03), 0.008), 0.35)
    write("click", np.sin(2 * np.pi * 900 * t(0.06)) * expdecay(n(0.06), 0.015) + 0.3 * highpass(noise(n(0.06)), 3000) * expdecay(n(0.06), 0.005), 0.45)
    d = n(1.5)
    x = sum(pluck(note(nn), 1.4, 0.6) for nn in ("A3", "D4", "F4", "A4"))
    write("start", reverb(x, 2.0, 0.4), 0.7)
    d = n(0.5)
    write("bench_open", reverb(sum(np.sin(2 * np.pi * f * t(0.5)) * expdecay(d, 0.15) for f in (660, 990)) + 0.3 * highpass(noise(d), 4000) * expdecay(d, 0.02), 0.8, 0.3), 0.5)
    write("bench_close", reverb(sum(np.sin(2 * np.pi * f * t(0.5)) * expdecay(d, 0.12) for f in (990, 660)), 0.6, 0.3), 0.4)
    # bench pour: liquid glugging loop-ish
    d = n(0.6)
    glug = sum(lowpass(noise(d), 400 + 200 * k) * np.maximum(0, np.sin(2 * np.pi * (9 + k) * t(0.6))) ** 4 for k in range(3))
    write("pour", glug * env(d, 0.05, 0.1, 0.9, 0.1), 0.5)
    # bubbles (mixing bench)
    x = np.zeros(n(0.4))
    for i in range(5):
        s = rng.integers(0, n(0.3))
        f0 = rng.uniform(500, 1200)
        p = sweep(f0, f0 * 2.2, 0.06) * expdecay(n(0.06), 0.02)
        x[s:s + len(p)] += p[:len(x) - s]
    write("bubble", x, 0.4)


# ------------------------------------------------------------------ loops

def forest_ambience(d=32.0):
    N = int(SR * d)
    tt = np.arange(N) / SR
    # wind: noise through a slowly wandering filter
    w = noise(N)
    cut = 250 + 200 * (0.5 + 0.5 * np.sin(2 * np.pi * tt / d * 3)) * (0.6 + 0.4 * np.sin(2 * np.pi * tt / d * 7 + 1))
    wind = lowpass(w, cut) * (0.6 + 0.4 * np.sin(2 * np.pi * tt / d * 2))
    out = wind * 0.9
    # crickets: high chirps in short bursts
    for k in range(60):
        s = rng.integers(0, N - SR)
        f = rng.uniform(4200, 5200)
        L = int(SR * 0.25)
        chirp = np.sin(2 * np.pi * f * np.arange(L) / SR) * (np.sin(2 * np.pi * 28 * np.arange(L) / SR) > 0.2) * env(L, 0.01, 0.24)
        out[s:s + L] += chirp * 0.05
    # an owl, twice
    for s0 in (int(SR * 7), int(SR * 22)):
        for j, (f, L) in enumerate(((390, 0.35), (360, 0.6))):
            L = int(SR * L)
            hoot = np.sin(2 * np.pi * f * np.arange(L) / SR + 0.3 * np.sin(2 * np.pi * 5 * np.arange(L) / SR)) * env(L, 0.05, 0.1, 0.7, 0.2)
            s = s0 + j * int(SR * 0.5)
            out[s:s + L] += hoot * 0.18
    out = loop_reverb(out, 2.5, 0.3)
    write_ogg("amb_forest", out, 0.5)


def pad(freqs, d, bright=900):
    N = int(SR * d)
    tt = np.arange(N) / SR
    x = np.zeros(N)
    for f in freqs:
        for det in (-0.004, 0.0, 0.005):
            ph = 2 * np.pi * f * (1 + det) * tt
            x += (2 * ((ph / (2 * np.pi)) % 1) - 1) * 0.3 + np.sin(ph)  # saw + sine
    return lowpass(x, bright)


def music_gloamwood():
    bpm = 72
    beat = 60 / bpm
    bars = 16
    chords = [("D3", "A3", "D4", "F4"), ("A#2", "F3", "A#3", "D4"), ("F2", "C3", "F3", "A3"), ("C3", "G3", "C4", "E4")]
    bar = beat * 4
    N = int(SR * bar * bars)
    out = np.zeros(N)
    for b in range(bars):
        ch = chords[(b // 2) % 4]
        s = int(SR * bar * b)
        L = int(SR * bar * 1.0)
        p = pad([note(n) for n in ch], bar, 700 + 300 * ((b // 2) % 2)) * env(L, 0.8, 0.2, 0.85, 0.9)
        out[s:s + L] += p[:N - s] * 0.12
        # bass
        bl = int(SR * bar)
        bass = np.sin(2 * np.pi * note(ch[0]) / 2 * np.arange(bl) / SR) * env(bl, 0.05, 0.3, 0.6, 0.6)
        out[s:s + bl] += bass[:N - s] * 0.35
    # plucked melody / arpeggios (harp-like), from bar 4 on
    scale = ["D4", "E4", "F4", "G4", "A4", "A#4", "C5", "D5", "F5", "A5"]
    for b in range(bars):
        ch = chords[(b // 2) % 4]
        if b < 2:
            continue
        pattern = [0, 2, 1, 3, 2, 1, 3, 2] if b % 2 == 0 else [3, 1, 2, 0, 1, 2, 3, 1]
        for i, k in enumerate(pattern):
            if rng.random() < 0.15:
                continue
            nn = ch[k]
            octv = int(nn[-1]) + 1
            f = note(nn[:-1] + str(octv))
            s = int(SR * (bar * b + i * beat / 2))
            p = pluck(f, 1.6, 0.5, 0.997) * (0.55 if i % 2 else 0.8)
            out[s:s + len(p)] += p[:N - s] * 0.22
        if b >= 8 and b % 2 == 1:
            # a sparse high melody on top
            for j in range(2):
                f = note(scale[rng.integers(4, len(scale))])
                s = int(SR * (bar * b + j * bar / 2 + beat))
                p = pluck(f, 2.0, 0.8, 0.998)
                out[s:s + len(p)] += p[:N - s] * 0.18
    out = loop_reverb(out, 3.5, 0.4, 2500)
    write_ogg("music_gloamwood", out, 0.7)


def music_title():
    bars = 8
    bar = 4.0
    N = int(SR * bar * bars)
    out = np.zeros(N)
    chords = [("D3", "A3", "D4", "F4", "A4"), ("A#2", "F3", "D4", "F4", "A#4"), ("G2", "D3", "G3", "A#3", "D4"), ("A2", "E3", "A3", "C#4", "E4")]
    for b in range(bars):
        ch = chords[b % 4]
        s = int(SR * bar * b)
        L = int(SR * bar)
        out[s:s + L] += pad([note(n) for n in ch], bar, 600)[:L] * env(L, 1.2, 0.3, 0.8, 1.2) * 0.12
        for i in range(6):
            f = note(ch[(i * 2) % len(ch)][:-1] + str(int(ch[(i * 2) % len(ch)][-1]) + 1))
            p = pluck(f, 2.5, 0.4, 0.998)
            st = s + int(SR * i * bar / 6)
            out[st:st + len(p)] += p[:N - st] * 0.16
    out = loop_reverb(out, 4.0, 0.5, 2200)
    write_ogg("music_title", out, 0.7)


def music_boss():
    bpm = 112
    beat = 60 / bpm
    bars = 8
    bar = beat * 4
    N = int(SR * bar * bars)
    out = np.zeros(N)
    kick = sweep(120, 40, 0.3, 0.5) * expdecay(int(SR * 0.3), 0.08)
    tom = sweep(200, 90, 0.25, 0.6) * expdecay(int(SR * 0.25), 0.07)
    hat = highpass(noise(int(SR * 0.05)), 5000) * expdecay(int(SR * 0.05), 0.01)
    roots = ["D2", "D2", "A#1", "C2", "D2", "D2", "A#1", "A1"]
    for b in range(bars):
        s0 = int(SR * bar * b)
        for i in range(16):
            s = s0 + int(SR * i * beat / 4)
            if i in (0, 6, 8, 11):
                out[s:s + len(kick)] += kick[:N - s] * 0.9
            if i in (4, 12) or (b % 2 == 1 and i in (14, 15)):
                out[s:s + len(tom)] += tom[:N - s] * 0.6
            if i % 2 == 1:
                out[s:s + len(hat)] += hat[:N - s] * 0.15
            # driving bass ostinato
            if i % 2 == 0:
                f = note(roots[b]) * (2 if i % 8 == 4 else 1)
                L = int(SR * beat / 2)
                ph = 2 * np.pi * f * np.arange(L) / SR
                saw = (2 * ((ph / (2 * np.pi)) % 1) - 1)
                out[s:s + L] += lowpass(saw, 500)[:N - s] * env(L, 0.005, 0.2, 0.3, 0.05)[:N - s] * 0.35
        # tense pad: root + minor second rub
        L = int(SR * bar)
        r = note(roots[b]) * 4
        out[s0:s0 + L] += pad([r, r * 2 ** (1 / 12), r * 1.5], bar, 900)[:L] * env(L, 0.3, 0.2, 0.7, 0.3) * 0.06
    out = loop_reverb(out, 1.8, 0.25, 3500)
    write_ogg("music_boss", out, 0.8)


if __name__ == "__main__":
    sfx()
    print("sfx done")
    forest_ambience()
    print("ambience done")
    music_title()
    music_gloamwood()
    music_boss()
    print("music done")
