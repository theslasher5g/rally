#!/usr/bin/env python3
"""Synthesizes the comic-style sfx_*.ogg files for MUD RUSH (numpy + ffmpeg, no other deps).

Usage: python3 tools/gen_sfx.py [out_dir] [name ...]
Default out_dir: assets/audio. Output: OGG Vorbis, 44.1 kHz, mono. Deterministic (seeded).
Loops are seamless: noise is shaped in the frequency domain (periodic), tones use whole cycles.
"""
import os, subprocess, sys, tempfile, wave
import numpy as np

SR = 44100
TAU = 2 * np.pi


def t_(d):
    return np.arange(int(SR * d)) / SR


def rng(name):
    return np.random.default_rng(abs(hash_str(name)) % (2**32))


def hash_str(s):
    h = 5381
    for c in s:
        h = (h * 33 + ord(c)) & 0xFFFFFFFF
    return h


def env(n, a=0.005, r=0.05):
    e = np.ones(n)
    na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    e[:na] = np.linspace(0, 1, na)
    e[-nr:] *= np.linspace(1, 0, nr)
    return e


def expdecay(n, k):
    return np.exp(-k * np.arange(n) / SR)


def noise_shaped(d, lo, hi, g, slope=0.0):
    """Periodic band-limited noise (loop-safe) via FFT shaping."""
    n = int(SR * d)
    spec = np.fft.rfft(g.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    m = ((f >= lo) & (f <= hi)).astype(float) * (1.0 / np.maximum(f, 50.0)) ** slope
    x = np.fft.irfft(spec * m, n)
    return x / (np.abs(x).max() + 1e-9)


def sweep(d, f0, f1, shape="exp", wave_="sine"):
    t = t_(d)
    if shape == "exp":
        f = f0 * (f1 / f0) ** (t / d)
    else:
        f = f0 + (f1 - f0) * t / d
    ph = TAU * np.cumsum(f) / SR
    if wave_ == "square":
        return np.sign(np.sin(ph))
    if wave_ == "saw":
        return 2 * ((ph / TAU) % 1) - 1
    if wave_ == "tri":
        return 2 * np.abs(2 * ((ph / TAU) % 1) - 1) - 1
    return np.sin(ph)


def tone(f, d, wave_="sine", decay=0.0):
    x = sweep(d, f, f, "lin", wave_)
    return x * (expdecay(len(x), decay) if decay else 1)


def mix(*parts):
    n = max(len(p) for p, _ in parts)
    out = np.zeros(n)
    for p, off in parts:
        o = int(off * SR)
        out = np.pad(out, (0, max(0, o + len(p) - len(out))))
        out[o:o + len(p)] += p
    return out


def norm(x, peak=0.8):
    return x / (np.abs(x).max() + 1e-9) * peak


def engine(f_base, d, g, rough):
    """Loopable engine: saw harmonics at whole cycles + low-rate pulse + noise rumble."""
    n = int(SR * d)
    t = np.arange(n) / SR
    cyc = max(2, 2 * round(f_base * d / 2))  # even, so the half-rate pulse loops too
    f = cyc / d
    x = np.zeros(n)
    for h in range(1, 14):
        x += np.sin(TAU * f * h * t + h) / h ** 1.1
    pulse = 1 + 0.35 * np.sin(TAU * (f / 2) * t)  # putt-putt feel
    x *= pulse
    x += rough * noise_shaped(d, 40, 600, g)
    return norm(x, 0.7)


def make(name):
    g = rng(name)
    if name == "engine_idle":
        return engine(38, 1.6, g, 0.25)
    if name == "engine_rev":
        return engine(120, 1.6, g, 0.35)
    if name == "drift_loop":
        n = noise_shaped(1.5, 2500, 7000, g)
        am = 1 + 0.3 * np.sin(TAU * 6 * t_(1.5)[:len(n)] / 1.0)
        return norm(n * am, 0.45)
    if name == "mud_loop":
        n = noise_shaped(2.0, 60, 700, g, slope=0.5)
        b = 1 + 0.6 * noise_shaped(2.0, 1, 12, g)  # squelchy bursts
        return norm(n * b, 0.7)
    if name == "sand_loop":
        return norm(noise_shaped(2.0, 1500, 9000, g) * (1 + 0.2 * noise_shaped(2.0, 1, 8, g)), 0.4)
    if name == "gravel_loop":
        n = noise_shaped(2.0, 800, 10000, g)
        crackle = (g.random(len(n)) > 0.985) * g.standard_normal(len(n))
        return norm(n * 0.6 + crackle, 0.55)
    if name == "asphalt_loop":
        return norm(noise_shaped(2.0, 200, 1800, g, slope=0.8), 0.3)
    if name == "rain_loop":
        n = noise_shaped(3.0, 2000, 12000, g) + 0.4 * noise_shaped(3.0, 300, 900, g)
        drops = (g.random(len(n)) > 0.9985) * g.standard_normal(len(n))
        return norm(n + drops * 2, 0.5)
    if name == "boost":
        d = 0.9
        s = noise_shaped(d, 500, 9000, g) * np.linspace(0.2, 1, int(SR * d)) ** 2
        w = sweep(d, 180, 1400, "exp", "saw") * 0.4
        return norm((s * 0.8 + w) * env(len(s), 0.02, 0.35), 0.85)
    if name == "mini_turbo":
        d = 0.3
        return norm((sweep(d, 500, 2200, "exp", "square") * 0.5 + noise_shaped(d, 2000, 8000, g) * 0.4) * env(int(SR * d), 0.003, 0.1), 0.7)
    if name == "item_pickup":
        a = tone(880, 0.1, "sine") * env(int(SR * 0.1))
        b = tone(1320, 0.18, "sine", 6) * env(int(SR * 0.18))
        return norm(mix((a, 0), (b, 0.07), (tone(1760, 0.18, "tri", 8) * 0.3, 0.07)), 0.7)
    if name == "item_roulette":
        return norm(tone(1100, 0.05, "square", 40) * env(int(SR * 0.05), 0.001, 0.02), 0.5)
    if name == "item_use":
        d = 0.35
        return norm((sweep(d, 900, 250, "exp", "saw") * 0.4 + noise_shaped(d, 800, 6000, g) * 0.5) * env(int(SR * d), 0.005, 0.15), 0.7)
    if name == "hit":
        d = 0.7
        boom = sweep(d, 220, 40, "exp") * expdecay(int(SR * d), 6)
        crack = noise_shaped(d, 300, 6000, g) * expdecay(int(SR * d), 12)
        boing = sweep(0.5, 500, 150, "exp", "tri") * expdecay(int(SR * 0.5), 5) * 0.4
        return norm(mix((boom, 0), (crack * 0.7, 0), (boing, 0.05)), 0.9)
    if name == "bump":
        d = 0.22
        return norm(sweep(d, 150, 55, "exp") * expdecay(int(SR * d), 14) + 0.5 * noise_shaped(d, 200, 2500, g) * expdecay(int(SR * d), 25), 0.8)
    if name == "land":
        d = 0.35
        return norm(sweep(d, 120, 40, "exp") * expdecay(int(SR * d), 10) + 0.4 * noise_shaped(d, 60, 800, g) * expdecay(int(SR * d), 18), 0.85)
    if name == "splash":
        d = 0.9
        n = noise_shaped(d, 300, 9000, g) * expdecay(int(SR * d), 4) * env(int(SR * d), 0.01, 0.2)
        blub = sweep(0.15, 300, 800, "exp") * expdecay(int(SR * 0.15), 15) * 0.4
        return norm(mix((n, 0), (blub, 0.08)), 0.8)
    if name == "countdown_beep":
        return norm(tone(660, 0.25, "square") * env(int(SR * 0.25), 0.003, 0.08) * 0.6 + tone(1320, 0.25) * 0.2, 0.6)
    if name == "countdown_go":
        d = 0.7
        x = tone(990, d, "square") * 0.5 + tone(1485, d, "sine") * 0.3 + tone(1980, d, "tri") * 0.2
        return norm(x * env(int(SR * d), 0.003, 0.25), 0.7)
    if name == "lap":
        return norm(mix((tone(660, 0.12, "tri"), 0), (tone(880, 0.12, "tri"), 0.1), (tone(1100, 0.3, "tri", 5), 0.2)), 0.65)
    if name == "final_lap":
        notes = [(523, 0), (659, 0.12), (784, 0.24), (1047, 0.36)]
        parts = [(tone(f, 0.28, "square", 4) * 0.5 + tone(f * 2, 0.28, "sine", 4) * 0.2, o) for f, o in notes]
        return norm(mix(*parts), 0.7)
    if name == "win":
        notes = [(523, 0), (659, 0.15), (784, 0.3), (1047, 0.45), (784, 0.7), (1047, 0.85), (1319, 1.0)]
        parts = []
        for f, o in notes:
            dd = 0.5 if o >= 0.85 else 0.2
            parts.append((tone(f, dd, "tri", 3) * 0.6 + tone(f * 2, dd, "sine", 5) * 0.2, o))
        return norm(mix(*parts), 0.7)
    if name == "ui_move":
        return norm(tone(900, 0.05, "tri", 30) * env(int(SR * 0.05), 0.001, 0.02), 0.4)
    if name == "ui_select":
        return norm(mix((tone(700, 0.07, "square", 10) * 0.5, 0), (tone(1050, 0.12, "square", 10) * 0.5, 0.06)), 0.5)
    if name == "ui_back":
        return norm(mix((tone(700, 0.07, "square", 10) * 0.5, 0), (tone(480, 0.12, "square", 10) * 0.5, 0.06)), 0.5)
    if name == "crate_break":
        d = 0.5
        crack = noise_shaped(d, 400, 9000, g) * expdecay(int(SR * d), 10)
        thunk = sweep(0.2, 200, 80, "exp") * expdecay(int(SR * 0.2), 18)
        clicks = (g.random(int(SR * d)) > 0.997) * g.standard_normal(int(SR * d)) * expdecay(int(SR * d), 7)
        return norm(mix((crack + clicks * 2, 0), (thunk * 0.8, 0)), 0.85)
    if name == "prop_break":
        d = 0.55
        wood = noise_shaped(d, 500, 4000, g) * expdecay(int(SR * d), 12)
        thud = noise_shaped(d, 60, 400, g) * expdecay(int(SR * d), 9)
        return norm(mix((wood * 0.8 + thud * 0.8, 0), (sweep(0.12, 180, 70, "exp") * 0.5, 0)), 0.8)
    if name == "wash":
        d = 1.0
        return norm(noise_shaped(d, 1500, 11000, g) * env(int(SR * d), 0.05, 0.3), 0.6)
    if name == "coin":
        return norm(mix((tone(1568, 0.08, "square", 8) * 0.5, 0), (tone(2093, 0.25, "square", 7) * 0.5, 0.07)), 0.5)
    if name == "thunder":
        d = 3.5
        n = noise_shaped(d, 25, 220, g)
        e = (1 - np.exp(-np.arange(int(SR * d)) / (0.25 * SR))) * expdecay(int(SR * d), 1.1)
        rumble = 1 + 0.5 * noise_shaped(d, 1, 6, g)
        return norm(n * e * rumble, 0.9)
    raise KeyError(name)


LOOPS = {"engine_idle", "engine_rev", "drift_loop", "mud_loop", "sand_loop", "gravel_loop", "asphalt_loop", "rain_loop"}
NAMES = ["engine_idle", "engine_rev", "drift_loop", "mud_loop", "sand_loop", "gravel_loop", "asphalt_loop", "rain_loop",
         "boost", "mini_turbo", "item_pickup", "item_roulette", "item_use", "hit", "bump", "land", "splash",
         "countdown_beep", "countdown_go", "lap", "final_lap", "win", "ui_move", "ui_select", "ui_back",
         "crate_break", "prop_break", "wash", "coin", "thunder"]


def write_ogg(name, x, out_dir):
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as td:
        wav = os.path.join(td, "t.wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4",
                        os.path.join(out_dir, f"sfx_{name}.ogg")], check=True)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
    names = sys.argv[2:] or NAMES
    os.makedirs(out, exist_ok=True)
    for n in names:
        write_ogg(n, make(n), out)
        print("sfx_%s.ogg" % n)


if __name__ == "__main__":
    main()
