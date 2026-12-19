"""Kleiner Musik-Renderer: Sequencer + Synths + Mix/Master (Stereo, nahtlose Loops)."""
import ctypes, numpy as np, soundfile as sf, pyloudnorm as pyln, subprocess, os
from pedalboard import (Pedalboard, Reverb, Compressor, Limiter, HighpassFilter, LowpassFilter, LowShelfFilter,
                        HighShelfFilter, PeakFilter, Delay, Chorus, Distortion, Gain)

SR = 44100
_lib = ctypes.CDLL(os.path.join(os.path.dirname(__file__), 'libdsp.so'))
_fp = ctypes.POINTER(ctypes.c_float)
rng = np.random.default_rng(11)


def _p(a): return a.ctypes.data_as(_fp)


def svf(x, fc, q=0.5, mode=0):
    x = np.ascontiguousarray(x, np.float32)
    fc = np.ascontiguousarray(np.broadcast_to(fc, x.shape), np.float32)
    o = np.empty_like(x)
    _lib.svf(_p(x), _p(fc), len(x), ctypes.c_float(q), ctypes.c_float(SR), mode, _p(o))
    return o


def osc(freq, n, shape=0, pw=0.5, phase=None):
    f = np.ascontiguousarray(np.broadcast_to(np.float32(freq), (n,)), np.float32)
    o = np.empty(n, np.float32)
    _lib.osc(_p(f), n, ctypes.c_float(SR), ctypes.c_float(rng.random() if phase is None else phase), shape, ctypes.c_float(pw), _p(o))
    return o


NOTES = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
def midi(name):
    """'C#4', 'Bb3' -> MIDI"""
    n = NOTES[name[0]]
    i = 1
    while i < len(name) and name[i] in '#b':
        n += 1 if name[i] == '#' else -1
        i += 1
    return n + 12 * (int(name[i:]) + 1)
def hz(m): return 440.0 * 2 ** ((m - 69) / 12)

QUAL = {'': [0, 4, 7], 'm': [0, 3, 7], '7': [0, 4, 7, 10], 'm7': [0, 3, 7, 10], 'maj7': [0, 4, 7, 11], 'dim': [0, 3, 6],
        'sus4': [0, 5, 7], 'sus2': [0, 2, 7], 'm9': [0, 3, 7, 10, 14], 'add9': [0, 4, 7, 14], '5': [0, 7, 12], 'aug': [0, 4, 8],
        'm6': [0, 3, 7, 9], '6': [0, 4, 7, 9], 'dim7': [0, 3, 6, 9], 'mmaj7': [0, 3, 7, 11]}
def chord(sym):
    r = sym[0]
    i = 1
    if len(sym) > 1 and sym[1] in '#b':
        r += sym[1]; i = 2
    root = midi(r + '0') % 12
    return root, QUAL[sym[i:]]


def voicing(sym, center=62, prev=None):
    root, iv = chord(sym)
    best, bd = None, 1e9
    for base in range(center - 14, center + 2):
        if base % 12 != root:
            continue
        for inv in range(len(iv)):
            notes = sorted([base + iv[(j + inv) % len(iv)] + (12 if j + inv >= len(iv) else 0) for j in range(len(iv))])
            c = np.mean(notes)
            d = abs(c - center) * 0.6 + (sum(min(abs(a - b) for b in prev) for a in notes) if prev else 0)
            if d < bd:
                bd, best = d, notes
    return best


# ------------------------------------------------------------------ Hüllkurven / Utils
def adsr(n, a, d, s, r, gate):
    t = np.arange(n) / SR
    e = np.empty(n)
    a = max(a, 1e-4)
    e[:] = s
    m = t < a
    e[m] = t[m] / a
    m2 = (t >= a) & (t < gate)
    e[m2] = s + (1 - s) * np.exp(-(t[m2] - a) / max(d, 1e-4))
    gv = s + (1 - s) * np.exp(-(max(gate - a, 0)) / max(d, 1e-4)) if gate > a else min(gate / a, 1)
    m3 = t >= gate
    e[m3] = gv * np.exp(-(t[m3] - gate) / max(r, 1e-4))
    return e


def pan_st(x, p):
    """p -1..1, constant power"""
    a = (p + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)])


BAL = {'kick': 0.62, 'lead': 1.7, 'snare': 1.25, 'arp': 1.3, 'hat': 1.4, 'brass': 1.3, 'keys': 1.25, 'bell': 1.1}


class Bus:
    def __init__(self, n):
        self.b = np.zeros((2, n), np.float64)

    def add(self, x, start, pan=0.0, gain=1.0):
        if x.ndim == 1:
            x = pan_st(x, pan)
        i = int(start)
        if i >= self.b.shape[1]:
            return
        m = min(x.shape[1], self.b.shape[1] - i)
        self.b[:, i:i + m] += x[:, :m] * gain


def limit(x, ceiling_db=-1.2, hold_ms=12, smooth_ms=6):
    """Brickwall-Limiter mit Lookahead (kein Make-up-Gain)."""
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    c = 10 ** (ceiling_db / 20)
    pk = np.max(np.abs(x), axis=0)
    g = np.minimum(1.0, c / np.maximum(pk, 1e-9))
    g = minimum_filter1d(g, int(hold_ms * SR / 1000) * 2 + 1)
    g = uniform_filter1d(g, int(smooth_ms * SR / 1000))
    g = np.minimum(g, np.minimum(1.0, c / np.maximum(pk, 1e-9)) * 1.0 + 0.0) if False else g
    y = x * g[None, :]
    return np.clip(y, -c, c)


def board(x, *plugs):
    return Pedalboard(list(plugs))(np.ascontiguousarray(x, np.float32), SR).astype(np.float64)


# ------------------------------------------------------------------ Instrumente
def kick(punch=1.0, tone=48, dur=0.42):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = tone + (165 - tone) * np.exp(-t / 0.032) + 300 * np.exp(-t / 0.004)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / (0.16 * punch + 0.08))
    click = svf(rng.standard_normal(n), 3500, 0.3, 1) * np.exp(-t / 0.004) * 0.5
    x = np.tanh((body + click) * 1.8) / np.tanh(1.8)
    x[:32] *= np.linspace(0, 1, 32)
    return x


def snare(tone=185, dur=0.32, snap=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    body = (np.sin(2 * np.pi * tone * t * (1 + 0.25 * np.exp(-t / 0.01))) * 0.7 + np.sin(2 * np.pi * tone * 1.78 * t) * 0.3) * np.exp(-t / 0.05)
    nz = svf(rng.standard_normal(n), 5200, 0.25, 1) * np.exp(-t / 0.11) * snap
    crack = svf(rng.standard_normal(n), 2400, 0.4, 2) * np.exp(-t / 0.015)
    x = np.tanh((body * 0.9 + nz * 0.75 + crack * 0.4) * 1.5)
    return x


def clap(dur=0.35):
    n = int(dur * SR)
    t = np.arange(n) / SR
    env = np.zeros(n)
    for k, o in enumerate([0, 0.011, 0.022, 0.034]):
        m = t >= o
        env[m] += np.exp(-(t[m] - o) / (0.008 if k < 3 else 0.14))
    return svf(rng.standard_normal(n), 1300, 0.45, 1) * env * 0.9


def hat(open_=False, dur=None, bright=9000):
    dur = dur or (0.32 if open_ else 0.06)
    n = int(dur * SR)
    t = np.arange(n) / SR
    # metallisch: Summe hoher Rechtecke + Rauschen
    m = sum(np.sign(np.sin(2 * np.pi * f * t)) for f in [3140, 4720, 5980, 7420, 8640, 10110]) / 6
    x = svf(m * 0.6 + rng.standard_normal(n) * 0.6, bright, 0.2, 2)
    return x * np.exp(-t / (0.09 if open_ else 0.014))


def crash(dur=2.4):
    n = int(dur * SR)
    t = np.arange(n) / SR
    m = sum(np.sign(np.sin(2 * np.pi * f * t + rng.random() * 6)) for f in [2210, 3170, 4470, 5310, 6810, 7930, 9290, 11300]) / 8
    x = svf(m * 0.4 + rng.standard_normal(n), 5500, 0.15, 2) * np.exp(-t / 0.7)
    x[:20] *= np.linspace(0, 1, 20)
    return x


def tom(f=110, dur=0.5):
    n = int(dur * SR)
    t = np.arange(n) / SR
    ff = f * (1 + 0.6 * np.exp(-t / 0.03))
    return np.sin(2 * np.pi * np.cumsum(ff) / SR) * np.exp(-t / 0.18) + svf(rng.standard_normal(n), 1500, 0.3, 1) * np.exp(-t / 0.02) * 0.2


def riser(dur, up=True):
    n = int(dur * SR)
    t = np.arange(n) / SR
    k = t / dur
    fc = 300 * (40 ** (k if up else 1 - k))
    x = svf(rng.standard_normal(n), fc, 0.75, 1) * (k ** 2 if up else (1 - k) ** 2)
    return x


def impact(dur=2.5):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = 35 + 90 * np.exp(-t / 0.08)
    boom = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.6)
    nz = svf(rng.standard_normal(n), 900, 0.2, 0) * np.exp(-t / 0.25)
    return np.tanh((boom + nz * 0.4) * 1.4)


def bass(m, dur, kind='saw', cut=900, env_amt=2500, decay=0.12, q=0.35, drive=1.6, sub=0.6):
    n = int((dur + 0.06) * SR)
    t = np.arange(n) / SR
    f = hz(m)
    if kind == 'saw':
        x = osc(f, n, 0) * 0.6 + osc(f * 1.004, n, 0) * 0.4
    elif kind == 'square':
        x = osc(f, n, 1, 0.5)
    else:
        x = osc(f, n, 1, 0.25) * 0.6 + osc(f, n, 0) * 0.4
    fc = cut + env_amt * np.exp(-t / decay)
    y = svf(x, fc, q, 0)
    y = np.tanh(y * drive) / np.tanh(drive)
    s = np.sin(2 * np.pi * f * t) * sub
    out = (y + s) * adsr(n, 0.003, 0.2, 0.85, 0.03, dur)
    return out


def supersaw(notes, dur, cut=3200, voices=7, detune=0.22, attack=0.02, release=0.25, sustain=1.0, decay=0.3):
    n = int((dur + release * 4) * SR)
    L = np.zeros(n); R = np.zeros(n)
    for m in notes:
        for v in range(voices):
            d = (v - (voices - 1) / 2) / ((voices - 1) / 2) * detune
            x = osc(hz(m + d), n, 0)
            p = (v - (voices - 1) / 2) / ((voices - 1) / 2) * 0.85
            a = (p + 1) * np.pi / 4
            L += x * np.cos(a); R += x * np.sin(a)
    env = adsr(n, attack, decay, sustain, release, dur)
    L = svf(L, cut, 0.2, 0) * env; R = svf(R, cut, 0.2, 0) * env
    g = 1 / (voices * len(notes)) ** 0.5 * 0.5
    return np.stack([L, R]) * g


def pluck(m, dur, cut=600, env_amt=5000, decay=0.09, shape=0, pw=0.5, q=0.3):
    n = int((dur + 0.4) * SR)
    t = np.arange(n) / SR
    x = osc(hz(m), n, shape, pw) * 0.6 + osc(hz(m) * 1.003, n, shape, pw) * 0.4
    y = svf(x, cut + env_amt * np.exp(-t / decay), q, 0)
    return y * adsr(n, 0.002, 0.18, 0.15, 0.12, dur)


def lead(m, dur, cut=3800, vib=0.18, glide_from=None, bright=1.0, square_mix=0.35):
    n = int((dur + 0.35) * SR)
    t = np.arange(n) / SR
    mm = np.full(n, float(m))
    if glide_from is not None:
        g = int(0.045 * SR)
        mm[:g] = np.linspace(glide_from, m, g)
    vibr = vib * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - 0.22) / 0.25, 0, 1)
    f = 440.0 * 2 ** ((mm + vibr - 69) / 12)
    x = osc(f, n, 0) * 0.45 + osc(f * 1.006, n, 0) * 0.35 + osc(f * 0.5, n, 1, 0.5) * square_mix
    y = svf(x, cut * bright + 1500 * np.exp(-t / 0.08), 0.3, 0)
    return y * adsr(n, 0.006, 0.25, 0.8, 0.09, dur)


def epiano(notes, dur, vel=1.0):
    """FM-Rhodes"""
    n = int((dur + 1.2) * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for m in notes:
        f = hz(m)
        idx = 1.6 * vel * np.exp(-t / 0.25) + 0.25
        mod = np.sin(2 * np.pi * f * t) * idx
        car = np.sin(2 * np.pi * f * t + mod)
        tine = np.sin(2 * np.pi * f * 14.0 * t) * np.exp(-t / 0.02) * 0.08 * vel
        trem = 1 + 0.12 * np.sin(2 * np.pi * 4.5 * t)
        out += (car + tine) * trem
    env = adsr(n, 0.003, 1.0, 0.35, 0.3, dur)
    return out * env / max(len(notes), 1) ** 0.6


def brass(notes, dur, cut=900, env_amt=3500):
    n = int((dur + 0.4) * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for m in notes:
        for d in (-0.08, 0, 0.08):
            x += osc(hz(m + d), n, 0)
    fc = cut + env_amt * (1 - np.exp(-t / 0.03)) * np.exp(-t / 0.35) + 600
    y = svf(x, fc, 0.25, 0) / (3 * len(notes)) ** 0.5
    return np.tanh(y * 1.5) * adsr(n, 0.015, 0.3, 0.7, 0.15, dur)


def bell_tone(m, dur):
    n = int((dur + 2.0) * SR)
    t = np.arange(n) / SR
    f = hz(m)
    mod = np.sin(2 * np.pi * f * 3.5 * t) * 2.2 * np.exp(-t / 0.4)
    return np.sin(2 * np.pi * f * t + mod) * np.exp(-t / 0.9) * np.minimum(t / 0.002, 1)


# ------------------------------------------------------------------ Song-Gerüst
class Song:
    def __init__(self, name, bpm, bars, swing=0.0):
        self.name, self.bpm, self.bars, self.swing = name, bpm, bars, swing
        self.step = 60.0 / bpm / 4  # 16tel
        self.len_s = bars * 16 * self.step
        self.tail = 4.0
        self.N = int((self.len_s + self.tail) * SR)
        self.buses = {}
        self.kicks = []

    def t(self, bar, step=0.0):
        s = bar * 16 + step
        sw = self.swing * self.step if (int(step) % 2 == 1 and step == int(step)) else 0.0
        return s * self.step + sw

    def bus(self, name):
        if name not in self.buses:
            self.buses[name] = Bus(self.N)
        return self.buses[name]

    def put(self, busname, x, bar, step=0.0, pan=0.0, gain=1.0, humanize=0.0):
        tt = self.t(bar, step) + (rng.uniform(-humanize, humanize) if humanize else 0.0)
        self.bus(busname).add(np.asarray(x), max(0, int(tt * SR)), pan, gain)

    # ---- Drum-Pattern: dict instr -> string mit 16 Zeichen ('x' laut, 'o' leise, '.' nix)
    def drums(self, bar, pat, kit):
        for inst, s in pat.items():
            steps = len(s)
            for i, ch in enumerate(s):
                if ch == '.' or ch == ' ':
                    continue
                st = i * 16 / steps
                vel = {'x': 1.0, 'X': 1.25, 'o': 0.55, 'g': 0.3}.get(ch, 1.0)
                smp, busn, pan = kit[inst]
                v = vel * rng.uniform(0.92, 1.0)
                if inst == 'k':
                    self.kicks.append(self.t(bar, st))
                p = pan if not callable(pan) else pan()
                self.put(busn, smp() if callable(smp) else smp, bar, st, p, v, humanize=0.0015 if inst in 'hHs' else 0)

    def sidechain(self, depth=0.6, release=0.16):
        g = np.ones(self.N)
        tt = np.arange(int(0.5 * SR)) / SR
        shape = 1 - depth * np.exp(-tt / release) * np.minimum(tt / 0.004 + 0.3, 1)
        for k in self.kicks:
            for kk in (k, k + self.len_s):  # Loop-Nachlauf
                i = int(kk * SR)
                if i < self.N:
                    m = min(len(shape), self.N - i)
                    g[i:i + m] = np.minimum(g[i:i + m], shape[:m])
            i = int((k - self.len_s) * SR)
        return g

    def mixdown(self, mix, out_dir, lufs=-14.0, q=5):
        """mix: dict bus -> (gain, fx-list oder None, sidechain-depth)"""
        total = np.zeros((2, self.N))
        sends = np.zeros((2, self.N))
        for name, b in self.buses.items():
            gain, fxs, sc, send = mix.get(name, (1.0, None, 0.0, 0.0))
            gain *= BAL.get(name, 1.0)
            x = b.b
            if fxs:
                x = board(x, *fxs)
            if sc:
                x = x * self.sidechain(sc)[None, :]
            total += x * gain
            sends += x * gain * send
            print(f'   {name:6s} {10*np.log10(np.mean((x*gain)**2)+1e-12):6.1f} dB')
        rv = board(sends, HighpassFilter(cutoff_frequency_hz=250), Reverb(room_size=0.78, damping=0.5, wet_level=1.0, dry_level=0.0, width=1.0), LowpassFilter(cutoff_frequency_hz=9000))
        total += rv * 0.35
        # Loop nahtlos: Nachlauf nach vorne falten
        L = int(self.len_s * SR)
        loop = total[:, :L].copy()
        tail = total[:, L:]
        loop[:, :tail.shape[1]] += tail[:, :L]
        # Master
        L2 = loop.shape[1]
        loop = np.concatenate([loop, loop], axis=1)  # Dynamik-Effekte eingeschwungen am Loop-Punkt
        loop = board(loop, HighpassFilter(cutoff_frequency_hz=28), LowShelfFilter(cutoff_frequency_hz=70, gain_db=-1.5),
                     PeakFilter(cutoff_frequency_hz=320, gain_db=-1.5, q=0.8), PeakFilter(cutoff_frequency_hz=3200, gain_db=-1.5, q=0.9), HighShelfFilter(cutoff_frequency_hz=7000, gain_db=-2.0),
                     Compressor(threshold_db=-16, ratio=2.2, attack_ms=12, release_ms=160))
        meter = pyln.Meter(SR)
        l0 = meter.integrated_loudness(loop[:, L2:].T)
        loop = loop * 10 ** ((lufs - l0) / 20)
        loop = limit(loop)[:, L2:]
        # Limiter kennt den Loop-Anfang nicht -> zweimal hintereinander rendern und mittleren Teil nehmen wäre ideal;
        # hier genügt: Kurvenanfang leicht blenden ist nicht nötig, da Limiter am Anfang nur nachgibt.
        l1 = meter.integrated_loudness(loop.T)
        pk = 20 * np.log10(np.max(np.abs(loop)))
        wav = f'/tmp/{self.name}.wav'
        sf.write(wav, loop.T.astype(np.float32), SR, subtype='FLOAT')
        os.makedirs(out_dir, exist_ok=True)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-c:a', 'libvorbis', '-q:a', str(q), f'{out_dir}/{self.name}.ogg'], check=True)
        print(f'{self.name}: {self.len_s:.1f}s  {l1:.1f} LUFS  peak {pk:.1f} dB')
        return loop
