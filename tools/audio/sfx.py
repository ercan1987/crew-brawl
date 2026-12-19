"""Crew Brawl – Soundeffekte in Studioqualität (synthetisch, mehrschichtig, gemastert).
Ausgabe: 44,1 kHz Mono WAV, Spitze -1 dBFS, Varianten als name_1 … name_n."""
import numpy as np, os, json
import soundfile as sf
from scipy import signal
from pedalboard import Pedalboard, Reverb, Compressor, Limiter, HighpassFilter, LowpassFilter, Distortion, Chorus, PeakFilter, LowShelfFilter, HighShelfFilter, Gain, Delay

SR = 44100
OUT = '/home/claude/crew-brawl/assets/sfx'
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)


def T(d): return np.arange(int(d * SR)) / SR
def noise(d): return rng.standard_normal(int(d * SR))
def env_exp(d, tau, attack=0.001):
    t = T(d)
    e = np.exp(-t / tau)
    a = int(attack * SR)
    if a > 1:
        e[:a] *= np.linspace(0, 1, a)
    return e
def env_ad(d, a, dec, curve=3.0):
    t = T(d)
    e = np.where(t < a, t / max(a, 1e-4), np.exp(-(t - a) / dec))
    return e
def bell(d, peak=0.4, sharp=2.0):
    t = T(d) / d
    return np.sin(np.pi * np.clip(t, 0, 1) ** (np.log(0.5) / np.log(peak))) ** sharp
def sos(kind, f, order=4):
    if kind == 'bp':
        return signal.butter(order, [f[0] / (SR / 2), f[1] / (SR / 2)], 'bandpass', output='sos')
    return signal.butter(order, f / (SR / 2), kind, output='sos')
def filt(x, kind, f, order=4): return signal.sosfilt(sos(kind, f, order), x)
def sweep_sine(d, f0, f1, tau=None, shape='exp'):
    t = T(d)
    if shape == 'exp':
        f = f1 + (f0 - f1) * np.exp(-t / tau)
    else:
        f = f0 + (f1 - f0) * (t / d)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)
def sweep_filter_noise(d, f_start, f_end, q=3.0, steps=64):
    """Rauschen durch einen wandernden Bandpass (für Whooshes)."""
    n = int(d * SR)
    x = rng.standard_normal(n)
    out = np.zeros(n)
    seg = n // steps + 1
    for i in range(steps):
        a, b = i * seg, min(n, (i + 1) * seg + 256)
        if a >= n: break
        k = i / max(steps - 1, 1)
        fc = f_start * (f_end / f_start) ** k
        bw = fc / q
        lo, hi = max(30, fc - bw), min(SR / 2 - 100, fc + bw)
        y = signal.sosfilt(sos('bp', (lo, hi), 2), x[max(0, a - 512):b])[-(b - a):]
        w = np.ones(b - a)
        out[a:b] += y * w
    return out
def pad(x, d):
    n = int(d * SR)
    return np.pad(x, (0, max(0, n - len(x))))[:n] if len(x) < n else x
def mix(*parts):
    n = max(len(p) for p in parts)
    o = np.zeros(n)
    for p in parts:
        p = p.copy(); k = min(len(p) // 4, int(0.008 * SR))
        if k > 1: p[-k:] *= np.linspace(1, 0, k) ** 2
        o[:len(p)] += p
    return o
def at(x, t0, total):
    x = x.copy(); k = min(len(x) // 4, int(0.012 * SR))
    if k > 1: x[-k:] *= np.linspace(1, 0, k) ** 2
    o = np.zeros(int(total * SR))
    i = int(t0 * SR)
    o[i:i + len(x)] += x[:len(o) - i]
    return o
def sat(x, drive=2.0): return np.tanh(x * drive) / np.tanh(drive)
def fx(x, *plugins):
    b = Pedalboard(list(plugins))
    return b(x.astype(np.float32)[None, :], SR)[0].astype(np.float64)
def norm(x, peak_db=-1.0):
    m = np.max(np.abs(x)) + 1e-9
    return x / m * 10 ** (peak_db / 20)
def fade(x, fin=0.0015, fout=0.02):
    x = x.copy()
    a, b = int(fin * SR), int(fout * SR)
    if a > 0: x[:a] *= np.linspace(0, 1, a)
    if b > 0: x[-b:] *= np.linspace(1, 0, b)
    return x
def trim_tail(x, thresh_db=-60):
    m = np.max(np.abs(x)) + 1e-9
    idx = np.where(np.abs(x) > m * 10 ** (thresh_db / 20))[0]
    return x[: idx[-1] + int(0.01 * SR)] if len(idx) else x
def save(name, x, peak=-1.0):
    x = fade(trim_tail(x))
    x = norm(x, peak)
    sf.write(f'{OUT}/{name}.wav', x.astype(np.float32), SR, subtype='PCM_16')
    print(name, round(len(x) / SR, 2), 's')
def room(x, size=0.22, wet=0.12, damp=0.6):
    return fx(x, Reverb(room_size=size, damping=damp, wet_level=wet, dry_level=1.0, width=0.0))
def master(x, thr=-14, ratio=4):
    return fx(x, Compressor(threshold_db=thr, ratio=ratio, attack_ms=1.0, release_ms=80), Limiter(threshold_db=-1.0))


# ---------------------------------------------------------------- Treffer
def punch(weight=1.0, bright=1.0, var=0):
    """weight 0..1.5 (leicht bis schwer), bright = Höhenanteil"""
    d = 0.18 + 0.35 * weight
    f0 = 140 + rng.uniform(-15, 15)
    sub = sweep_sine(d, f0, 42 + 10 * (1 - weight), tau=0.035 + 0.02 * weight) * env_exp(d, 0.06 + 0.12 * weight, 0.0008)
    body = filt(noise(d), 'bp', (140, 1100)) * env_exp(d, 0.035 + 0.05 * weight, 0.0005)
    body = sat(body * 3.0, 2.5)
    slap = filt(noise(d), 'bp', (900, 3800)) * env_exp(d, 0.012 + 0.01 * (1 - weight), 0.0002)
    crack = filt(noise(d), 'hp', 3500) * env_exp(d, 0.006, 0.0001)
    click = np.zeros(int(d * SR)); click[:24] = np.hanning(48)[:24][::-1] * 1.0
    click = filt(click, 'hp', 1500, 2)
    x = mix(sub * (0.9 + 0.6 * weight), body * (0.55 + 0.25 * weight), slap * (0.55 * bright + 0.25 * (1 - weight)), crack * 0.35 * bright, click * 0.6)
    # leichte Schwere-Unterschiede: schwerer = mehr Knirschen
    if weight > 0.9:
        crunch = filt(noise(d), 'bp', (1800, 6000)) * env_exp(d, 0.02, 0.0003)
        crunch = sat(crunch * 4, 3)
        x = mix(x, crunch * 0.18 * weight)
    x = fx(x, LowShelfFilter(cutoff_frequency_hz=90, gain_db=3.0 * weight), PeakFilter(cutoff_frequency_hz=420, gain_db=-2.0, q=1.2),
           PeakFilter(cutoff_frequency_hz=2500, gain_db=2.0 * bright, q=1.0))
    x = room(x, 0.18 + 0.1 * weight, 0.09 + 0.05 * weight)
    return master(x, -16, 5)

def kick_hit(weight=1.0):
    d = 0.3 + 0.25 * weight
    thwack = filt(noise(d), 'bp', (350, 2200)) * env_exp(d, 0.045, 0.0004)
    thwack = sat(thwack * 2.5, 2)
    sub = sweep_sine(d, 120, 50, tau=0.05) * env_exp(d, 0.12 + 0.1 * weight, 0.001)
    cloth = filt(noise(d), 'bp', (2500, 7000)) * env_exp(d, 0.02, 0.0004)
    x = mix(thwack * 0.8, sub * (1.0 + 0.4 * weight), cloth * 0.25)
    x = fx(x, PeakFilter(cutoff_frequency_hz=900, gain_db=3, q=1.2))
    x = room(x, 0.22, 0.12)
    return master(x, -16, 5)

for i in range(4):
    save(f'hit_light_{i+1}', punch(0.25 + i * 0.05, 1.2))
for i in range(3):
    save(f'hit_med_{i+1}', punch(0.65 + i * 0.08, 1.0))
for i in range(3):
    save(f'hit_heavy_{i+1}', punch(1.1 + i * 0.12, 0.9))
for i in range(3):
    save(f'hit_kick_{i+1}', kick_hit(0.6 + i * 0.25))

# Final-Treffer / K.O.-Treffer: schwer + Boom + Glas-Sparkle + langer Hall
def ko_hit():
    d = 2.2
    base = pad(punch(1.5, 1.0), d)
    boom = sweep_sine(d, 90, 28, tau=0.25) * env_exp(d, 0.55, 0.002)
    boom = sat(boom * 1.5, 1.6)
    sweep = sweep_filter_noise(1.4, 6000, 300, q=2.5) * env_exp(1.4, 0.45, 0.001)
    sp = np.zeros(int(d * SR))
    for k in range(14):
        f = rng.uniform(3000, 9000)
        t0 = rng.uniform(0.0, 0.25)
        sp = mix(sp, at(np.sin(2 * np.pi * f * T(0.4)) * env_exp(0.4, 0.08), t0, d) * 0.12)
    x = mix(base * 1.0, boom * 0.9, pad(sweep, d) * 0.3, sp)
    x = fx(x, Reverb(room_size=0.85, damping=0.4, wet_level=0.3, dry_level=1.0))
    return master(x, -18, 4)
save('hit_ko', ko_hit())

# ---------------------------------------------------------------- Abwehr
def block():
    d = 0.35
    thud = filt(noise(d), 'lp', 500) * env_exp(d, 0.05, 0.0005)
    tock = (np.sin(2 * np.pi * 820 * T(d)) + 0.5 * np.sin(2 * np.pi * 1310 * T(d))) * env_exp(d, 0.035, 0.0003)
    metal = sum(np.sin(2 * np.pi * f * T(d)) * a for f, a in [(2150, 0.3), (3380, 0.2), (4720, 0.12)]) * env_exp(d, 0.09, 0.0003)
    x = mix(thud * 1.0, tock * 0.45, metal * 0.25, filt(noise(d), 'hp', 3000) * env_exp(d, 0.008) * 0.3)
    x = room(x, 0.2, 0.1)
    return master(x, -16, 4)
save('block_1', block()); save('block_2', block())

def parry():
    d = 1.3
    parts = [(1890, 1.0), (2810, 0.7), (4130, 0.5), (5470, 0.35), (7390, 0.2)]
    ring = sum(np.sin(2 * np.pi * f * (1 + 0.0004 * T(d) * 60) * T(d) + rng.uniform(0, 6)) * a * env_exp(d, 0.35 / (1 + i * 0.4), 0.0004)
               for i, (f, a) in enumerate(parts))
    shing = sweep_filter_noise(0.35, 2500, 9000, q=2) * env_exp(0.35, 0.08, 0.002)
    x = mix(ring * 0.5, shing * 0.6, pad(block() * 0.4, d))
    x = fx(x, Chorus(rate_hz=4, depth=0.15, mix=0.3), Reverb(room_size=0.6, wet_level=0.25, dry_level=1.0))
    return master(x, -16, 3)
save('parry', parry())

def counter():
    d = 1.6
    pre = sweep_filter_noise(0.25, 400, 6000, q=2) * bell(0.25, 0.9, 1.5)
    hit = pad(punch(1.35, 1.2), 1.35)
    glass = np.zeros(int(1.35 * SR))
    for k in range(30):
        f = rng.uniform(2500, 11000); t0 = rng.uniform(0, 0.3)
        glass = mix(glass, at(np.sin(2 * np.pi * f * T(0.25)) * env_exp(0.25, rng.uniform(0.02, 0.08)), t0, 1.35) * 1.0)
    x = np.concatenate([pre * 0.5, mix(hit, glass * 0.06)])
    x = fx(x, Reverb(room_size=0.5, wet_level=0.18, dry_level=1.0))
    return master(x, -16, 4)
save('counter', counter())

# ---------------------------------------------------------------- Bewegung
def whoosh(d=0.24, f0=350, f1=2600, f2=700, weight=0.5):
    a = sweep_filter_noise(d * 0.55, f0, f1, q=2.2)
    b = sweep_filter_noise(d * 0.45, f1, f2, q=2.2)
    x = np.concatenate([a, b]) * bell(len(np.concatenate([a, b])) / SR, 0.45, 1.6)
    if weight > 0.6:
        rum = filt(noise(d), 'lp', 220) * bell(d, 0.5, 1.5)
        x = mix(x, rum * 0.6 * weight)
    x = fx(x, Reverb(room_size=0.15, wet_level=0.06))
    return master(x, -20, 3)
for i in range(3):
    save(f'whoosh_{i+1}', whoosh(0.2 + i * 0.03, 400 + i * 80, 2400 + i * 400, 700))
for i in range(2):
    save(f'whoosh_heavy_{i+1}', whoosh(0.38 + i * 0.06, 180, 1500, 300, 1.0))

def jump():
    d = 0.3
    w = whoosh(0.18, 500, 2200, 1200) * 0.6
    scuff = filt(noise(0.08), 'bp', (600, 3000)) * env_exp(0.08, 0.02)
    x = mix(scuff * 0.8, at(w, 0.02, d))
    return master(x, -18, 3)
save('jump', jump())

def djump():
    d = 0.45
    puff = sweep_filter_noise(0.3, 800, 4000, q=1.5) * bell(0.3, 0.3, 1.2)
    chirp = sweep_sine(0.25, 600, 1500, shape='lin') * env_exp(0.25, 0.08) * 0.25
    x = mix(puff, chirp)
    x = fx(x, Reverb(room_size=0.4, wet_level=0.2))
    return master(x, -18, 3)
save('djump', djump())

def land(weight=0.6):
    d = 0.35
    thud = filt(noise(d), 'lp', 380) * env_exp(d, 0.04 + 0.04 * weight, 0.0005)
    sub = sweep_sine(d, 90, 45, tau=0.04) * env_exp(d, 0.08, 0.001)
    grit = filt(noise(d), 'bp', (1500, 5000)) * env_exp(d, 0.03) * 0.15
    x = mix(thud, sub * 0.8 * weight, grit)
    x = room(x, 0.2, 0.08)
    return master(x, -16, 4)
save('land', land(0.6))
def bodyfall():
    d = 0.9
    a = land(1.2)
    b = land(0.6) * 0.5
    rattle = np.zeros(int(0.5 * SR))
    for k in range(10):
        rattle = mix(rattle, at(filt(noise(0.03), 'bp', (800, 4000)) * env_exp(0.03, 0.006), rng.uniform(0.05, 0.4), 0.5) * rng.uniform(0.1, 0.3))
    x = mix(pad(a, d), at(b, 0.16, d), at(rattle, 0.05, d))
    return master(room(x, 0.3, 0.12), -16, 4)
save('fall', bodyfall())

def dash():
    d = 0.35
    w = whoosh(0.22, 300, 3200, 900) * 0.8
    skid = filt(noise(0.3), 'bp', (2000, 6500)) * env_ad(0.3, 0.01, 0.08) * (1 + 0.3 * np.sin(2 * np.pi * 70 * T(0.3)))
    return master(mix(w, skid * 0.35), -18, 3)
save('dash', dash())

def fastfall():
    d = 0.3
    x = sweep_sine(d, 1800, 500, shape='lin') * env_ad(d, 0.01, 0.1) * 0.4
    x = mix(x, sweep_filter_noise(d, 3000, 600, q=2) * bell(d, 0.3) * 0.6)
    return master(x, -18, 3)
save('fastfall', fastfall())

def charge():
    d = 1.1
    t = T(d)
    f = 180 * (1 + 2.2 * (t / d) ** 1.5)
    saw = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR)
    saw = filt(saw, 'lp', 2500) * (0.2 + 0.8 * t / d)
    shimmer = filt(noise(d), 'bp', (5000, 12000)) * (t / d) ** 2 * (0.5 + 0.5 * np.sin(2 * np.pi * 18 * t))
    x = mix(saw * 0.4, shimmer * 0.3)
    x = fx(x, Chorus(rate_hz=6, depth=0.3, mix=0.5), Reverb(room_size=0.3, wet_level=0.15))
    return master(x, -18, 3)
save('charge', charge())

def grab():
    d = 0.3
    cloth = filt(noise(d), 'bp', (700, 4000)) * env_ad(d, 0.005, 0.05)
    thud = filt(noise(d), 'lp', 400) * env_exp(d, 0.03)
    return master(mix(cloth * 0.7, thud * 0.8), -16, 4)
save('grab', grab())

def throw():
    d = 0.6
    w = whoosh(0.32, 250, 1800, 400, 0.9)
    x = mix(at(w, 0.0, d), at(punch(1.0, 0.8) * 0.8, 0.22, d))
    return master(x, -16, 4)
save('throw', throw())

# ---------------------------------------------------------------- Spezial / Effekte
def special():
    d = 1.1
    notes = [523.25, 659.25, 783.99, 1046.5, 1318.5]
    x = np.zeros(int(d * SR))
    for i, f in enumerate(notes):
        tone = (np.sin(2 * np.pi * f * T(0.5)) + 0.3 * np.sin(2 * np.pi * f * 2.01 * T(0.5))) * env_exp(0.5, 0.18, 0.003)
        x = mix(x, at(tone, i * 0.045, d) * 0.35)
    sparkle = filt(noise(d), 'bp', (6000, 14000)) * env_ad(d, 0.05, 0.25) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 30 * T(d))))
    swirl = sweep_filter_noise(0.6, 300, 4000, q=4) * bell(0.6, 0.5) * 0.5
    x = mix(x, sparkle * 0.12, swirl)
    x = fx(x, Chorus(rate_hz=3, depth=0.25, mix=0.4), Reverb(room_size=0.7, wet_level=0.28))
    return master(x, -18, 3)
save('special', special())

def beam():
    d = 1.0
    t = T(d)
    f = 480 + 40 * np.sin(2 * np.pi * 9 * t)
    core = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) + signal.sawtooth(2 * np.pi * np.cumsum(f * 1.503) / SR) * 0.6
    core = filt(core, 'lp', 3500) * env_ad(d, 0.04, 0.6)
    hiss = filt(noise(d), 'bp', (3000, 9000)) * env_ad(d, 0.02, 0.5) * 0.5
    zapst = sweep_sine(0.2, 3000, 300, shape='lin') * env_exp(0.2, 0.06)
    x = mix(core * 0.5, hiss * 0.4, zapst * 0.4)
    x = fx(x, Distortion(drive_db=6), Chorus(rate_hz=8, depth=0.4, mix=0.5), Reverb(room_size=0.5, wet_level=0.2))
    return master(x, -18, 4)
save('beam', beam())

def zap():
    d = 0.4
    x = np.zeros(int(d * SR))
    t0 = 0.0
    while t0 < 0.3:
        seg = rng.uniform(0.01, 0.03)
        f = rng.uniform(300, 2200)
        x = mix(x, at(signal.square(2 * np.pi * f * T(seg)) * 0.5, t0, d))
        t0 += seg
    x = filt(x, 'bp', (300, 7000)) * env_ad(d, 0.003, 0.12)
    x = mix(x, filt(noise(d), 'hp', 4000) * env_exp(d, 0.05) * 0.3)
    x = fx(x, Distortion(drive_db=8), Reverb(room_size=0.3, wet_level=0.15))
    return master(x, -18, 4)
save('zap', zap())

def flash():
    d = 0.6
    pop = filt(noise(d), 'bp', (1000, 6000)) * env_exp(d, 0.01, 0.0002)
    whine = sweep_sine(0.5, 2200, 9000, shape='lin') * env_ad(0.5, 0.01, 0.2) * 0.2
    x = mix(pop, whine)
    return master(room(x, 0.4, 0.2), -18, 3)
save('flash', flash())

def explode(size=1.0):
    d = 1.8 * size
    boom = sweep_sine(d, 70, 28, tau=0.4) * env_exp(d, 0.5 * size, 0.003)
    body = sweep_filter_noise(d, 3500, 120, q=0.8) * env_ad(d, 0.004, 0.35 * size)
    crack = filt(noise(d), 'hp', 2500) * env_exp(d, 0.03)
    deb = np.zeros(int(d * SR))
    for k in range(int(25 * size)):
        deb = mix(deb, at(filt(noise(0.04), 'bp', (1200, 6000)) * env_exp(0.04, 0.008), rng.uniform(0.1, 1.0 * size), d) * rng.uniform(0.05, 0.2))
    x = mix(boom * 1.0, sat(body * 2, 2) * 0.8, crack * 0.4, deb)
    x = fx(x, LowShelfFilter(cutoff_frequency_hz=100, gain_db=4), Reverb(room_size=0.7, wet_level=0.22, damping=0.5))
    return master(x, -20, 4)
save('explode', explode())

def blast():
    d = 2.6
    e = pad(explode(1.2), d)
    w = whoosh(0.6, 200, 4000, 300, 1.0)
    sp = np.zeros(int(d * SR))
    for k in range(20):
        f = rng.uniform(2500, 8000)
        sp = mix(sp, at(np.sin(2 * np.pi * f * T(0.6)) * env_exp(0.6, 0.15), rng.uniform(0.05, 0.6), d) * 0.08)
    x = mix(at(w, 0, d) * 0.7, at(e, 0.08, d), sp)
    x = fx(x, Reverb(room_size=0.9, wet_level=0.3, damping=0.3))
    return master(x, -20, 4)
save('blast', blast())

def star():
    d = 1.6
    x = np.zeros(int(d * SR))
    for i, f in enumerate([1568, 2093, 2637, 3136, 4186]):
        tone = np.sin(2 * np.pi * f * T(0.8)) * env_exp(0.8, 0.25)
        x = mix(x, at(tone, i * 0.07, d) * 0.3)
    x = fx(x, Chorus(rate_hz=5, depth=0.2, mix=0.4), Reverb(room_size=0.85, wet_level=0.4))
    return master(x, -18, 3)
save('star', star())

def wallbreak():
    d = 1.6
    base = pad(explode(0.6), d) * 0.6
    crash = np.zeros(int(d * SR))
    for k in range(40):
        f0 = rng.uniform(500, 3000)
        crash = mix(crash, at(filt(noise(0.06), 'bp', (f0, f0 * 2.2)) * env_exp(0.06, 0.015), rng.uniform(0, 0.5) ** 2, d) * rng.uniform(0.1, 0.4))
    x = mix(base, crash, pad(punch(1.4, 1.0), d) * 0.8)
    return master(room(x, 0.5, 0.18), -18, 4)
save('wallbreak', wallbreak())

def item():
    d = 0.45
    pop = sweep_sine(0.1, 300, 900, shape='lin') * env_exp(0.1, 0.03)
    tw = (np.sin(2 * np.pi * 1760 * T(0.3)) * 0.5 + np.sin(2 * np.pi * 2637 * T(0.3)) * 0.3) * env_exp(0.3, 0.08)
    x = mix(pop * 0.7, at(tw, 0.06, d))
    return master(room(x, 0.3, 0.15), -18, 3)
save('item', item())

def pickup():
    d = 0.4
    x = np.zeros(int(d * SR))
    for i, f in enumerate([880, 1318.5]):
        tone = (signal.square(2 * np.pi * f * T(0.15), 0.3) * 0.25 + np.sin(2 * np.pi * f * T(0.15))) * env_exp(0.15, 0.05)
        x = mix(x, at(filt(tone, 'lp', 6000), i * 0.06, d))
    return master(room(x, 0.3, 0.12), -18, 3)
save('pickup', pickup())

def coin():
    d = 0.55
    a = (signal.square(2 * np.pi * 987.8 * T(0.07), 0.5)) * 0.4
    b = (signal.square(2 * np.pi * 1318.5 * T(0.45), 0.5)) * 0.4 * env_exp(0.45, 0.12)
    x = filt(np.concatenate([a, b]), 'lp', 7000)
    return master(room(x, 0.25, 0.1), -18, 3)
save('coin', coin())

def tick():
    d = 0.12
    x = (np.sin(2 * np.pi * 2400 * T(d)) * 0.5 + filt(noise(d), 'bp', (2000, 6000))) * env_exp(d, 0.012, 0.0002)
    return master(x, -16, 3)
save('tick', tick())

def bell_ring(f=1180, n=1, gap=0.22):
    d = 2.2 + gap * (n - 1)
    ratios = [(1.0, 1.0), (2.76, 0.55), (5.40, 0.32), (8.93, 0.18), (13.34, 0.1)]
    one = sum(np.sin(2 * np.pi * f * r * T(2.0) + rng.uniform(0, 6)) * a * env_exp(2.0, 0.9 / (1 + k * 0.7), 0.001) for k, (r, a) in enumerate(ratios))
    strike = filt(noise(0.03), 'hp', 3000) * env_exp(0.03, 0.005)
    one = mix(one * 0.5, strike * 0.5)
    x = np.zeros(int(d * SR))
    for k in range(n):
        x = mix(x, at(one, k * gap, d))
    x = fx(x, Reverb(room_size=0.7, wet_level=0.25))
    return master(x, -18, 3)
save('gong', bell_ring(1180, 3, 0.2))
save('bell', bell_ring(1180, 1))

# Publikum: viele gefilterte "Stimmen" + Klatschen
def crowd(d=2.6, intensity=1.0, kind='cheer'):
    x = np.zeros(int(d * SR))
    formants = [(700, 1220), (530, 1840), (570, 840), (300, 2300), (440, 1020)]
    for v in range(70):
        f1, f2 = formants[rng.integers(len(formants))]
        sh = rng.uniform(0.85, 1.25)
        vd = rng.uniform(0.6, d)
        src = noise(vd)
        voice = filt(src, 'bp', (f1 * sh * 0.8, f1 * sh * 1.2), 2) + 0.6 * filt(src, 'bp', (f2 * sh * 0.85, f2 * sh * 1.15), 2)
        am = bell(vd, rng.uniform(0.15, 0.5), 1.2) * (0.7 + 0.3 * np.sin(2 * np.pi * rng.uniform(3, 7) * T(vd)))
        x = mix(x, at(voice * am * rng.uniform(0.3, 1.0), rng.uniform(0, 0.4 if kind == 'cheer' else 0.2), d))
    if kind == 'cheer':
        claps = np.zeros(int(d * SR))
        for c in range(int(160 * intensity)):
            cl = filt(noise(0.03), 'bp', (900, 3500)) * env_exp(0.03, 0.006)
            claps = mix(claps, at(cl * rng.uniform(0.2, 1.0), rng.uniform(0.2, d - 0.1), d))
        x = mix(x * 0.7, claps * 0.5)
    x *= bell(d, 0.25, 1.0)
    x = fx(x, Reverb(room_size=0.8, wet_level=0.35, damping=0.5), HighpassFilter(cutoff_frequency_hz=150))
    return master(x, -22, 3)
save('crowd_cheer', crowd(2.8, 1.0, 'cheer'))
save('crowd_ooh', crowd(1.8, 0.4, 'ooh'))

# ---------------------------------------------------------------- Menü
def ui_tone(freqs, d=0.18, tau=0.06, wet=0.12, gap=0.0, wave='sine'):
    x = np.zeros(int((d + gap * len(freqs)) * SR))
    for i, f in enumerate(freqs):
        if wave == 'sine':
            tone = np.sin(2 * np.pi * f * T(d)) + 0.25 * np.sin(2 * np.pi * f * 2 * T(d))
        else:
            tone = filt(signal.square(2 * np.pi * f * T(d), 0.4), 'lp', 5000) * 0.5
        x = mix(x, at(tone * env_exp(d, tau, 0.002), i * gap, len(x) / SR))
    return master(room(x, 0.35, wet), -18, 3)
save('move', ui_tone([1568], 0.07, 0.015, 0.05))
save('select', ui_tone([1046.5, 1568], 0.12, 0.04, 0.1, 0.045))
save('confirm', ui_tone([783.99, 1046.5, 1318.5, 1568], 0.4, 0.12, 0.2, 0.04))
save('back', ui_tone([1046.5, 698.46], 0.12, 0.04, 0.08, 0.05))
save('error', ui_tone([220, 207], 0.18, 0.08, 0.05, 0.08, 'square'))

print('fertig')
