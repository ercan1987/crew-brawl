import sys
import numpy as np
from engine import *

OUT = '/home/claude/crew-brawl/assets/music'


# ------------------------------------------------------------------ Bausteine
def parse(tokens):
    ev, pos = [], 0
    for tok in tokens.split():
        n, l = tok.split(':')
        l = float(l)
        if n != '-':
            ev.append((pos, l, midi(n)))
        pos += l
    return ev, pos


def melody(S, bar0, text, bus, fn, transpose=0, gain=1.0, pan=0.0, **kw):
    prev, prev_end = None, -99
    for bi, line in enumerate(text):
        ev, tot = parse(line)
        assert abs(tot - 16) < 1e-6, (S.name, bar0 + bi, line, tot)
        for st, l, m in ev:
            m += transpose
            dur = l * S.step * 0.92
            abs_st = (bar0 + bi) * 16 + st
            g = prev if (prev is not None and abs(abs_st - prev_end) < 0.01 and abs(m - prev) <= 7 and fn is lead) else None
            x = fn(m, dur, glide_from=g, **kw) if fn is lead else fn(m, dur, **kw)
            S.put(bus, x, bar0 + bi, st, pan, gain)
            prev, prev_end = m, abs_st + l


def bassline(S, bar0, chords, pattern, octave=2, gain=1.0, **kw):
    for bi, ch in enumerate(chords):
        root, _ = chord(ch)
        base = root + 12 * (octave + 1)
        if base > 12 * (octave + 1) + 7:
            base -= 12
        for st, l, iv in pattern:
            S.put('bass', bass(base + iv, l * S.step * 0.9, **kw), bar0 + bi, st, 0, gain)


def pads(S, bar0, chords, center=62, gain=1.0, bus='pad', every=16, length=None, **kw):
    prev = None
    for bi, ch in enumerate(chords):
        v = voicing(ch, center, prev)
        prev = v
        for st in range(0, 16, every):
            S.put(bus, supersaw(v, (length or every) * S.step * 0.98, **kw), bar0 + bi, st, 0, gain)


def stabs(S, bar0, chords, steps, center=64, gain=1.0, bus='stab', fn=None, length=1.5, **kw):
    prev = None
    for bi, ch in enumerate(chords):
        v = voicing(ch, center, prev)
        prev = v
        for st in steps:
            x = (fn or supersaw)(v, length * S.step, **kw)
            S.put(bus, x, bar0 + bi, st, 0, gain)


def arps(S, bar0, chords, center=72, rate=1, order='updown', gain=1.0, bus='arp', pan_spread=0.5, **kw):
    for bi, ch in enumerate(chords):
        v = voicing(ch, center)
        seq = v + [v[0] + 12]
        if order == 'updown':
            seq = seq + seq[-2:0:-1]
        elif order == 'down':
            seq = seq[::-1]
        for k, st in enumerate(np.arange(0, 16, rate)):
            m = seq[k % len(seq)]
            S.put(bus, pluck(m, rate * S.step * 0.8, **kw), bar0 + bi, st, pan_spread * np.sin(k * 0.9), gain)


def epchords(S, bar0, chords, rhythm, center=62, gain=1.0):
    prev = None
    for bi, ch in enumerate(chords):
        v = voicing(ch, center, prev)
        prev = v
        for st, l, vel in rhythm:
            S.put('keys', epiano(v, l * S.step, vel), bar0 + bi, st, 0, gain * vel, humanize=0.004)


def fx_crash(S, bar, gain=1.0):
    S.put('cym', crash(), bar, 0, 0.3, gain)


def fx_riser(S, bar_end, bars=2, gain=1.0):
    d = bars * 16 * S.step
    S.put('fx', pan_st(riser(d), 0), bar_end - bars, 0, 0, gain)


KIT = {
    'k': (lambda: kick(), 'kick', 0.0),
    's': (lambda: snare(), 'snare', 0.05),
    'c': (lambda: clap(), 'snare', -0.05),
    'h': (lambda: hat(False), 'hat', lambda: rng.uniform(0.15, 0.35)),
    'H': (lambda: hat(True), 'hat', 0.3),
    't': (lambda: tom(150), 'tom', -0.3),
    'T': (lambda: tom(95), 'tom', 0.3),
}

DRUM_FX = [Compressor(threshold_db=-12, ratio=3, attack_ms=8, release_ms=90)]
STD_MIX = lambda: {
    'kick': (0.8, None, 0.0, 0.0),
    'snare': (0.55, DRUM_FX + [PeakFilter(cutoff_frequency_hz=200, gain_db=2, q=1)], 0.0, 0.25),
    'hat': (0.15, [HighpassFilter(cutoff_frequency_hz=600), LowpassFilter(cutoff_frequency_hz=12000)], 0.0, 0.05),
    'tom': (0.5, None, 0.0, 0.2),
    'cym': (0.16, [HighpassFilter(cutoff_frequency_hz=400)], 0.0, 0.1),
    'bass': (0.55, [Compressor(threshold_db=-14, ratio=4, attack_ms=3, release_ms=80)], 0.55, 0.0),
    'pad': (0.42, [HighpassFilter(cutoff_frequency_hz=180), Chorus(rate_hz=0.4, depth=0.2, mix=0.25)], 0.65, 0.35),
    'stab': (0.45, [HighpassFilter(cutoff_frequency_hz=200)], 0.5, 0.25),
    'arp': (0.22, [HighpassFilter(cutoff_frequency_hz=300), Delay(delay_seconds=0.0, feedback=0.0, mix=0.0)], 0.35, 0.3),
    'lead': (0.40, [HighpassFilter(cutoff_frequency_hz=200), Compressor(threshold_db=-16, ratio=3), PeakFilter(cutoff_frequency_hz=2500, gain_db=2, q=0.8)], 0.15, 0.35),
    'bell': (0.25, [HighpassFilter(cutoff_frequency_hz=400)], 0.0, 0.5),
    'keys': (0.45, [HighpassFilter(cutoff_frequency_hz=120), Chorus(rate_hz=0.6, depth=0.25, mix=0.35)], 0.25, 0.3),
    'brass': (0.45, [HighpassFilter(cutoff_frequency_hz=150)], 0.3, 0.3),
    'fx': (0.3, None, 0.0, 0.3),
}


def delay_for(S, frac=0.75):
    return Delay(delay_seconds=S.step * 4 * frac, feedback=0.35, mix=0.28)


# ================================================================== FIGHT 1 – "Deadline Rush" (D-Moll, 150 BPM)
def fight1():
    S = Song('fight1', 150, 32)
    A = ['Dm', 'Bb', 'C', 'Am', 'Dm', 'Bb', 'C', 'A7']
    B = ['Gm', 'Bb', 'C', 'Dm', 'Gm', 'Bb', 'A7', 'A7']
    BR = ['Bbmaj7', 'C', 'Am7', 'Dm', 'Bbmaj7', 'C', 'Asus4', 'A7']
    lead_A = ['D5:3 F5:3 A5:2 G5:2 F5:2 E5:2 F5:2', 'D5:6 -:2 C5:2 D5:2 F5:4', 'E5:3 G5:3 C6:2 Bb5:2 A5:2 G5:2 E5:2',
              'A5:8 G5:2 F5:2 E5:4', 'D5:3 F5:3 A5:2 D6:4 C6:2 A5:2', 'Bb5:6 A5:2 G5:2 F5:2 G5:4',
              'A5:3 G5:3 E5:2 C5:2 E5:2 G5:4', 'A5:4 C#6:4 E6:4 -:4']
    lead_B = ['G5:2 Bb5:2 D6:3 C6:3 Bb5:2 A5:2 G5:2', 'F5:4 Bb5:4 A5:2 G5:2 F5:4', 'E5:2 G5:2 C6:3 Bb5:3 A5:2 G5:2 E5:2',
              'F5:6 E5:2 D5:8', 'G5:2 Bb5:2 D6:3 F6:3 E6:2 D6:2 Bb5:2', 'D6:6 C6:2 Bb5:2 A5:2 F5:4',
              'D6:4 E6:4 D6:4 C#6:4', 'E6:8 -:2 A5:2 C#6:2 E6:2']
    bpat = [(0, 3, 0), (3, 1, 0), (4, 2, 12), (6, 2, 0), (8, 3, 0), (11, 1, 0), (12, 2, 12), (14, 2, 7)]
    bpat_half = [(0, 6, 0), (6, 2, 0), (8, 6, 0), (14, 2, 12)]
    d_main = {'k': 'x.....x.x.....x.', 's': '....x.......x...', 'h': 'x.xox.xox.xox.xo'}
    d_drive = {'k': 'x.....x.x.x...x.', 's': '....x.......x..o', 'h': 'xoxoxoxoxoxoxoxo', 'H': '..............x.'}
    d_fill = {'k': 'x.....x.x.......', 's': '....x.....x.xxXX', 'h': 'x.x.x.x.x.......', 't': '..........x.....', 'T': '............x...'}
    d_half = {'k': 'x.........x.....', 's': '........x.......', 'h': 'x...x...x...x...'}
    d_build = {'k': 'x...x...x...x...', 's': 'x.x.x.x.xxxxXXXX'}
    # A (0-7)
    for b in range(8):
        S.drums(b, d_fill if b == 7 else d_main, KIT)
    fx_crash(S, 0)
    bassline(S, 0, A, bpat, cut=500, env_amt=2200)
    pads(S, 0, A, 62, 0.8, cut=2600)
    melody(S, 0, lead_A, 'lead', lead)
    # B (8-15)
    for b in range(8, 16):
        S.drums(b, d_fill if b == 15 else d_drive, KIT)
    fx_crash(S, 8)
    bassline(S, 8, B, bpat, cut=600, env_amt=2600)
    pads(S, 8, B, 64, 0.9, cut=3400)
    arps(S, 8, B, 74, 1, 'updown', 0.8, cut=700, env_amt=3500)
    melody(S, 8, lead_B, 'lead', lead)
    # Break (16-23) – Halbtempo, Arps, Riser
    for b in range(16, 22):
        S.drums(b, d_half, KIT)
    for b in (22, 23):
        S.drums(b, d_build, KIT)
    fx_crash(S, 16, 0.8)
    bassline(S, 16, BR, bpat_half, cut=350, env_amt=900, decay=0.3)
    pads(S, 16, BR, 64, 1.0, cut=1800, attack=0.4, release=0.6)
    arps(S, 16, BR, 76, 1, 'up', 1.0, cut=900, env_amt=4500, decay=0.12)
    melody(S, 16, ['A5:12 G5:2 F5:2', 'G5:12 E5:4', 'E5:8 C6:8', 'D6:16', 'D6:12 C6:2 Bb5:2', 'C6:8 G5:8', 'A5:16', 'C#6:8 E6:8'], 'bell', lambda m, d: bell_tone(m, d))
    fx_riser(S, 24, 4, 0.9)
    # A' (24-31) – Höhepunkt, Lead + Oktave
    for b in range(24, 32):
        S.drums(b, d_fill if b == 31 else d_drive, KIT)
    fx_crash(S, 24, 1.2)
    S.put('fx', impact() * 0.7, 24)
    bassline(S, 24, A, bpat, cut=650, env_amt=3000)
    pads(S, 24, A, 64, 1.0, cut=4000)
    arps(S, 24, A, 74, 1, 'updown', 0.6, cut=700, env_amt=3500)
    melody(S, 24, lead_A, 'lead', lead)
    melody(S, 24, lead_A, 'lead', lead, transpose=12, gain=0.35)
    mix = STD_MIX()
    mix['arp'] = (0.2, [HighpassFilter(cutoff_frequency_hz=300), delay_for(S)], 0.35, 0.3)
    mix['lead'] = (0.36, mix['lead'][1] + [delay_for(S, 0.75)], 0.15, 0.35)
    S.mixdown(mix, OUT)


# ================================================================== FIGHT 2 – "Krawall im Konferenzraum" (A-Moll, 140 BPM)
def fight2():
    S = Song('fight2', 140, 32)
    A = ['Am', 'F', 'C', 'G'] * 2
    B = ['F', 'G', 'Em', 'Am', 'F', 'G', 'Em', 'Am']
    hook = ['A4:2 C5:2 E5:2 A5:3 G5:1 E5:2 C5:2 D5:2', 'C5:2 F5:2 A5:2 C6:3 A5:1 F5:2 E5:2 F5:2',
            'E5:2 G5:2 C6:2 E6:3 D6:1 C6:2 G5:2 E5:2', 'D5:2 G5:2 B5:2 D6:3 C6:1 B5:2 G5:2 B5:2',
            'A4:2 C5:2 E5:2 A5:3 G5:1 E5:2 C5:2 D5:2', 'C5:2 F5:2 A5:2 C6:3 A5:1 F5:2 E5:2 F5:2',
            'E5:2 G5:2 C6:2 E6:3 D6:1 C6:2 G5:2 E5:2', 'D6:4 B5:4 G5:4 D6:4']
    leadB = ['A5:6 C6:6 A5:4', 'B5:6 D6:6 G6:4', 'G6:4 E6:4 B5:4 D6:4', 'C6:12 B5:2 A5:2',
             'A5:6 C6:6 F6:4', 'G6:6 F6:2 E6:4 D6:4', 'E6:6 D6:2 B5:4 G5:4', 'A5:8 E6:4 A6:4']
    bpat_off = [(2, 2, 0), (6, 2, 0), (10, 2, 0), (14, 2, 12)]
    bpat_roll = [(0, 1, 0), (2, 2, 0), (4, 1, 12), (6, 2, 0), (8, 1, 0), (10, 2, 0), (12, 1, 12), (14, 2, 7)]
    four = {'k': 'x...x...x...x...', 'c': '....x.......x...', 'h': '..x...x...x...x.', 'H': '..x...x...x...x.'}
    four2 = {'k': 'x...x...x...x...', 'c': '....x.......x...', 'h': 'xoxoxoxoxoxoxoxo', 'H': '..x...x...x...x.'}
    fill = {'k': 'x...x...x...x...', 'c': '....x...x.x.xxxx', 'h': 'x.x.x.x.........'}
    brk = {'h': '..x...x...x...x.', 'c': '............x...'}
    build = {'k': 'x...x...x.x.xxxx', 's': 'x.x.x.x.xxxxXXXX'}
    # A Hook (0-7)
    for b in range(8):
        S.drums(b, fill if b == 7 else four, KIT)
    fx_crash(S, 0)
    bassline(S, 0, A, bpat_off, cut=400, env_amt=1800, decay=0.1, kind='pulse', sub=0.8)
    stabs(S, 0, A, [2, 6, 10, 14], 64, 0.9, length=1.6, cut=5000, attack=0.003, release=0.08, sustain=0.6, decay=0.08)
    melody(S, 0, hook, 'arp', pluck, cut=900, env_amt=5000, decay=0.12)
    # B Lead (8-15)
    for b in range(8, 16):
        S.drums(b, fill if b == 15 else four2, KIT)
    fx_crash(S, 8)
    bassline(S, 8, B, bpat_roll, cut=500, env_amt=2600, decay=0.09)
    pads(S, 8, B, 62, 0.8, cut=3000)
    stabs(S, 8, B, [2, 6, 10, 14], 66, 0.55, length=1.4, cut=6000, attack=0.003, release=0.06, sustain=0.5, decay=0.06)
    melody(S, 8, leadB, 'lead', lead, cut=4200)
    # Break (16-19) + Build (20-23)
    for b in range(16, 20):
        S.drums(b, brk, KIT)
    pads(S, 16, ['F', 'G', 'Em', 'Am'], 62, 1.0, cut=1400, attack=0.5, release=0.8)
    melody(S, 16, hook[:4], 'bell', lambda m, d: bell_tone(m, d), gain=0.8)
    for b in range(20, 24):
        S.drums(b, build if b >= 22 else four, KIT)
    pads(S, 20, ['F', 'G', 'Em', 'E7'], 62, 1.0, cut=2500)
    arps(S, 20, ['F', 'G', 'Em', 'E7'], 72, 0.5 * 2, 'up', 0.7, cut=800, env_amt=4000)
    fx_riser(S, 24, 4, 1.0)
    # A' Drop (24-31)
    for b in range(24, 32):
        S.drums(b, fill if b == 31 else four2, KIT)
    fx_crash(S, 24, 1.2)
    S.put('fx', impact() * 0.8, 24)
    bassline(S, 24, A, bpat_roll, cut=500, env_amt=3000, decay=0.09, kind='pulse')
    stabs(S, 24, A, [2, 6, 10, 14], 64, 1.0, length=1.6, cut=6000, attack=0.003, release=0.08, sustain=0.6, decay=0.08)
    pads(S, 24, A, 60, 0.6, cut=2500)
    melody(S, 24, hook, 'arp', pluck, cut=1100, env_amt=6000, decay=0.12)
    melody(S, 24, hook, 'lead', lead, transpose=12, gain=0.45, cut=3500)
    mix = STD_MIX()
    mix['arp'] = (0.30, [HighpassFilter(cutoff_frequency_hz=250), delay_for(S, 0.75)], 0.3, 0.25)
    mix['lead'] = (0.34, mix['lead'][1] + [delay_for(S, 0.5)], 0.2, 0.35)
    S.mixdown(mix, OUT)


# ================================================================== STAGE – "Straßen von Düsseldorf" (C-Moll, 128 BPM, Swing)
def stage():
    S = Song('stage', 124, 32, swing=0.18)
    A = ['Cm9', 'Abmaj7', 'Fm7', 'G7'] * 2
    B = ['Ebmaj7', 'Abmaj7', 'Fm7', 'G7', 'Ebmaj7', 'Abmaj7', 'Fm7', 'G7']
    leadA = ['G5:3 Bb5:3 C6:4 -:2 Bb5:2 G5:2', 'Eb5:3 G5:3 C6:6 Bb5:2 Ab5:2', 'Ab5:3 G5:3 F5:2 Eb5:2 F5:2 Ab5:4',
             'G5:6 F5:2 D5:2 B4:2 D5:4', 'G5:3 Bb5:3 Eb6:4 -:2 D6:2 C6:2', 'C6:6 Bb5:2 G5:4 Eb5:4',
             'F5:3 Ab5:3 C6:4 Eb6:3 D6:3', 'D6:4 B5:4 G5:4 F5:2 D5:2']
    leadB = ['Bb5:2 -:2 Bb5:2 G5:2 -:4 Eb5:2 F5:2', 'G5:4 Ab5:2 C6:6 -:4', 'C6:2 -:2 C6:2 Ab5:2 -:4 F5:2 G5:2',
             'Ab5:4 G5:4 F5:4 D5:4', 'Bb5:2 -:2 Bb5:2 G5:2 -:4 Eb5:2 F5:2', 'G5:4 Ab5:2 C6:6 -:4',
             'C6:2 -:2 C6:2 Ab5:2 -:4 F5:2 G5:2', 'G5:8 B5:4 D6:4']
    bpat = [(0, 2, 0), (3, 1, 12), (4, 1, 0), (6, 2, 0), (8, 1, 0), (10, 1, 12), (11, 1, 10), (12, 2, 7), (14, 1, 0), (15, 1, 12)]
    beat = {'k': 'x...x...x...x...', 'c': '....x.......x...', 'h': 'x.xxx.xxx.xxx.xx', 'H': '..x...x...x...x.'}
    beat2 = {'k': 'x...x...x..xx...', 'c': '....x.......x..o', 'h': 'xxxxxxxxxxxxxxxx', 'H': '..x...x...x...x.'}
    fill = {'k': 'x...x...x...x...', 's': '..........x.xxXX', 'h': 'x.x.x.x.x.x.....', 't': '........x.......', 'T': '...........x....'}
    brk = {'k': 'x.........x.....', 'c': '....x.......x...', 'h': 'x.x.x.x.x.x.x.x.'}
    rh = [(0, 3, 1.0), (3, 3, 0.75), (6, 2, 0.8), (10, 2, 0.7), (12, 4, 0.85)]
    for b in range(8):
        S.drums(b, fill if b == 7 else beat, KIT)
    fx_crash(S, 0)
    bassline(S, 0, A, bpat, cut=700, env_amt=2400, decay=0.07, kind='pulse', q=0.45, sub=0.5)
    epchords(S, 0, A, rh, 63, 0.9)
    pads(S, 0, A, 60, 0.35, cut=1800, attack=0.3, release=0.5)
    melody(S, 0, leadA, 'lead', lead, cut=3000, square_mix=0.6)
    for b in range(8, 16):
        S.drums(b, fill if b == 15 else beat2, KIT)
    fx_crash(S, 8)
    bassline(S, 8, B, bpat, cut=800, env_amt=2600, decay=0.07, kind='pulse', q=0.45, sub=0.5)
    epchords(S, 8, B, rh, 63, 0.7)
    stabs(S, 8, B, [6, 14], 64, 0.9, bus='brass', fn=brass, length=1.8)
    arps(S, 8, B, 72, 1, 'updown', 0.5, cut=800, env_amt=3000, shape=1, pw=0.3)
    melody(S, 8, leadB, 'lead', lead, cut=3400, square_mix=0.6)
    for b in range(16, 24):
        S.drums(b, fill if b == 23 else beat2, KIT)
    fx_crash(S, 16)
    bassline(S, 16, A, bpat, cut=800, env_amt=2800, decay=0.07, kind='pulse', q=0.45, sub=0.5)
    epchords(S, 16, A, rh, 63, 0.8)
    pads(S, 16, A, 64, 0.5, cut=2600)
    melody(S, 16, leadA, 'lead', lead, cut=3400, square_mix=0.6)
    melody(S, 16, leadA, 'bell', lambda m, d: bell_tone(m, d), transpose=12, gain=0.4)
    for b in range(24, 32):
        S.drums(b, brk if b < 30 else (fill if b == 31 else beat), KIT)
    bassline(S, 24, ['Fm7', 'G7', 'Ebmaj7', 'Abmaj7', 'Fm7', 'G7', 'Abmaj7', 'G7'], [(0, 6, 0), (6, 2, 0), (8, 4, 0), (12, 4, 12)], cut=500, env_amt=1500, kind='pulse', sub=0.6)
    epchords(S, 24, ['Fm7', 'G7', 'Ebmaj7', 'Abmaj7', 'Fm7', 'G7', 'Abmaj7', 'G7'], [(0, 6, 0.9), (6, 2, 0.6), (8, 8, 0.8)], 64, 1.0)
    melody(S, 24, ['C6:6 Bb5:2 Ab5:8', 'B5:6 D6:2 F6:8', 'Eb6:6 D6:2 Bb5:8', 'C6:16', 'Ab5:6 C6:2 F6:8', 'D6:6 F6:2 B5:8', 'C6:8 Eb6:8', 'D6:8 B5:4 G5:4'], 'brass', lambda m, d: brass([m], d, 1200, 2500), gain=0.8)
    fx_riser(S, 32, 2, 0.7)
    mix = STD_MIX()
    mix['arp'] = (0.18, [HighpassFilter(cutoff_frequency_hz=300), delay_for(S, 0.75)], 0.2, 0.3)
    mix['lead'] = (0.36, mix['lead'][1] + [delay_for(S, 0.375)], 0.1, 0.3)
    mix['bass'] = (0.6, [Compressor(threshold_db=-14, ratio=4, attack_ms=3, release_ms=80)], 0.3, 0.0)
    S.mixdown(mix, OUT)


# ================================================================== MENU – "Crew Lounge" (C-Dur/A-Moll, 104 BPM)
def menu():
    S = Song('menu', 104, 24, swing=0.14)
    A = ['Fmaj7', 'Em7', 'Dm7', 'Gsus4', 'Fmaj7', 'Em7', 'Am7', 'G']
    B = ['Dm7', 'G7', 'Em7', 'Am7', 'Dm7', 'G7', 'Cmaj7', 'Cmaj7']
    mel = ['E5:2 -:2 A5:2 C6:4 -:2 B5:2 A5:2', 'G5:6 -:4 E5:2 G5:2 B5:2', 'A5:4 F5:2 A5:2 C6:4 D6:4', 'C6:8 -:4 D6:2 C6:2',
           'E6:4 -:2 C6:2 A5:4 G5:2 A5:2', 'B5:6 G5:2 E5:8', 'C6:3 B5:3 A5:2 G5:2 E5:2 G5:4', 'G5:12 -:4']
    melB = ['F5:3 A5:3 C6:4 E6:6', 'D6:3 B5:3 G5:4 F5:6', 'G5:3 B5:3 D6:4 E6:6', 'C6:4 B5:4 A5:8',
            'F5:3 A5:3 C6:4 F6:6', 'E6:3 D6:3 B5:4 G5:6', 'E6:4 D6:2 C6:2 G5:8', 'E5:4 G5:4 B5:4 E6:4']
    bpat = [(0, 3, 0), (3, 1, 0), (6, 2, 12), (8, 2, 0), (10, 1, 7), (11, 3, 0), (14, 2, 12)]
    beat = {'k': 'x.......x.x.....', 's': '....x.......x...', 'h': 'x.x.x.x.x.x.x.xo', 'H': '..............x.'}
    beat2 = {'k': 'x.....x.x.x.....', 's': '....x.......x..o', 'h': 'xoxoxoxoxoxoxoxo'}
    fill = {'k': 'x.......x.......', 's': '....x.....x.x.xx', 'h': 'x.x.x.x.x.......'}
    rh = [(0, 3, 0.9), (3, 3, 0.7), (6, 4, 0.8), (10, 2, 0.6), (12, 4, 0.75)]
    for b in range(8):
        S.drums(b, fill if b == 7 else beat, KIT)
    bassline(S, 0, A, bpat, cut=450, env_amt=1200, decay=0.12, kind='saw', sub=0.7, drive=1.2)
    epchords(S, 0, A, rh, 62, 1.0)
    melody(S, 0, mel, 'bell', lambda m, d: bell_tone(m, d), gain=0.9)
    for b in range(8, 16):
        S.drums(b, fill if b == 15 else beat2, KIT)
    fx_crash(S, 8, 0.7)
    bassline(S, 8, B, bpat, cut=500, env_amt=1500, decay=0.12, kind='saw', sub=0.7, drive=1.2)
    epchords(S, 8, B, rh, 62, 0.9)
    pads(S, 8, B, 64, 0.45, cut=2200, attack=0.25, release=0.5)
    melody(S, 8, melB, 'lead', lead, cut=2400, vib=0.12, square_mix=0.2)
    for b in range(16, 24):
        S.drums(b, fill if b == 23 else beat2, KIT)
    fx_crash(S, 16, 0.7)
    bassline(S, 16, A, bpat, cut=500, env_amt=1500, decay=0.12, kind='saw', sub=0.7, drive=1.2)
    epchords(S, 16, A, rh, 62, 0.9)
    arps(S, 16, A, 74, 2, 'updown', 0.6, cut=900, env_amt=3000, decay=0.15)
    melody(S, 16, mel, 'lead', lead, cut=2600, vib=0.12, square_mix=0.2)
    melody(S, 16, mel, 'bell', lambda m, d: bell_tone(m, d), transpose=12, gain=0.35)
    mix = STD_MIX()
    mix['kick'] = (0.85, [LowShelfFilter(cutoff_frequency_hz=70, gain_db=2)], 0.0, 0.0)
    mix['bass'] = (0.55, [Compressor(threshold_db=-14, ratio=4, attack_ms=3, release_ms=80)], 0.25, 0.0)
    mix['arp'] = (0.18, [HighpassFilter(cutoff_frequency_hz=300), delay_for(S, 0.75)], 0.2, 0.35)
    mix['lead'] = (0.32, mix['lead'][1] + [delay_for(S, 0.375)], 0.1, 0.4)
    S.mixdown(mix, OUT, lufs=-15.0)


# ================================================================== BOSS – "Dr. Änderung" (E-Moll/Phrygisch, 165 BPM)
def boss():
    S = Song('boss', 165, 32)
    A = ['Em', 'F', 'Em', 'B7', 'Em', 'F', 'Em', 'B7']
    B = ['C', 'D', 'B7sus4'.replace('7sus4', 'sus4'), 'B7', 'Am', 'C', 'F', 'B7']
    leadA = ['E5:4 B5:4 C6:2 B5:2 A5:2 G5:2', 'A5:6 G5:2 F5:4 E5:4', 'G5:4 B5:4 E6:4 D#6:2 E6:2', 'F#6:8 D#6:4 B5:4',
             'E6:4 D6:2 C6:2 B5:4 G5:4', 'C6:4 A5:4 F5:4 A5:4', 'B5:4 G5:2 E5:2 G5:4 B5:4', 'D#6:6 C6:2 B5:8']
    leadB = ['E6:6 D6:2 C6:4 G5:4', 'F#6:6 E6:2 D6:4 A5:4', 'B5:4 E6:4 D#6:4 E6:4', 'F#6:12 -:4',
             'A5:4 C6:4 E6:4 A6:4', 'G6:6 E6:2 C6:4 G5:4', 'F6:6 E6:2 C6:4 A5:4', 'B5:4 D#6:4 F#6:4 A6:4']
    chug = [(i, 1, 0 if i % 4 != 3 else 12) for i in range(0, 16, 1) if i % 2 == 0] + [(15, 1, 12)]
    drive = {'k': 'x.x...x.x.x...x.', 's': '....x.......x...', 'h': 'xxxxxxxxxxxxxxxx', 'H': '..x...x...x...x.'}
    drive2 = {'k': 'x.x.x.x.x.x.x.x.', 's': '....x.......x.xx', 'h': 'xoxoxoxoxoxoxoxo', 'H': '..x...x...x...x.'}
    fill = {'k': 'x.x...x.........', 's': '....x...xxxxXXXX', 't': '........x.x.....', 'T': '............x.x.'}
    brk = {'k': 'x.........x.....', 's': '........x.......', 'h': 'x.x.x.x.x.x.x.x.', 't': '..............x.'}
    for b in range(8):
        S.drums(b, fill if b == 7 else drive, KIT)
    fx_crash(S, 0, 1.2)
    S.put('fx', impact() * 0.8, 0)
    bassline(S, 0, A, chug, cut=500, env_amt=2400, decay=0.06, kind='saw', drive=2.5)
    pads(S, 0, A, 60, 0.7, cut=2000)
    stabs(S, 0, A, [0, 6, 12], 64, 0.9, bus='brass', fn=brass, length=2.5)
    melody(S, 0, leadA, 'lead', lead, cut=3600)
    for b in range(8, 16):
        S.drums(b, fill if b == 15 else drive2, KIT)
    fx_crash(S, 8)
    bassline(S, 8, B, chug, cut=600, env_amt=2800, decay=0.06, kind='saw', drive=2.5)
    pads(S, 8, B, 64, 0.9, cut=3200)
    arps(S, 8, B, 76, 1, 'down', 0.6, cut=900, env_amt=4000, decay=0.08)
    melody(S, 8, leadB, 'lead', lead, cut=4200)
    for b in range(16, 24):
        S.drums(b, brk if b < 22 else fill, KIT)
    fx_crash(S, 16)
    bassline(S, 16, A, [(0, 8, 0), (8, 8, 0)], cut=300, env_amt=800, decay=0.4, kind='saw', drive=2.0)
    pads(S, 16, A, 60, 1.0, cut=1400, attack=0.3, release=0.6)
    stabs(S, 16, A, [0], 64, 0.7, bus='brass', fn=brass, length=10)
    melody(S, 16, leadA, 'bell', lambda m, d: bell_tone(m, d), transpose=-12, gain=0.8)
    fx_riser(S, 24, 2, 1.0)
    for b in range(24, 32):
        S.drums(b, fill if b == 31 else drive2, KIT)
    fx_crash(S, 24, 1.2)
    S.put('fx', impact() * 0.8, 24)
    bassline(S, 24, A, chug, cut=650, env_amt=3000, decay=0.06, kind='saw', drive=2.5)
    pads(S, 24, A, 64, 0.9, cut=3600)
    stabs(S, 24, A, [0, 6, 12], 64, 1.0, bus='brass', fn=brass, length=2.5)
    melody(S, 24, leadA, 'lead', lead, cut=4000)
    melody(S, 24, leadA, 'lead', lead, transpose=12, gain=0.35)
    mix = STD_MIX()
    mix['arp'] = (0.2, [HighpassFilter(cutoff_frequency_hz=300), delay_for(S, 0.75)], 0.3, 0.3)
    mix['lead'] = (0.36, mix['lead'][1] + [delay_for(S, 0.5)], 0.15, 0.3)
    mix['bass'] = (0.5, [Compressor(threshold_db=-14, ratio=4, attack_ms=3, release_ms=80)], 0.35, 0.0)
    S.mixdown(mix, OUT)


# ================================================================== Jingles (kein Loop)
def jingle(name, bpm, parts, lufs=-14.0):
    S = Song(name, bpm, 3)
    parts(S)
    S.tail = 0.0
    mix = STD_MIX()
    total = np.zeros((2, S.N))
    sends = np.zeros((2, S.N))
    for nm, b in S.buses.items():
        gain, fxs, sc, send = mix.get(nm, (1.0, None, 0.0, 0.0))
        x = board(b.b, *fxs) if fxs else b.b
        total += x * gain
        sends += x * gain * send
    total += board(sends, Reverb(room_size=0.85, wet_level=1.0, dry_level=0.0)) * 0.4
    import pyloudnorm as pyln, subprocess
    meter = pyln.Meter(SR)
    total *= 10 ** ((lufs - meter.integrated_loudness(total.T)) / 20)
    total = limit(total)
    i = np.where(np.max(np.abs(total), 0) > 10 ** (-60 / 20))[0][-1]
    total = total[:, :i]
    total[:, -2000:] *= np.linspace(1, 0, 2000)
    sf.write(f'/tmp/{name}.wav', total.T.astype(np.float32), SR, subtype='FLOAT')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f'/tmp/{name}.wav', '-c:a', 'libvorbis', '-q:a', '5', f'{OUT}/{name}.ogg'], check=True)
    print(name, round(total.shape[1] / SR, 1), 's')


def victory_parts(S):
    for st, notes, l in [(0, ['C5', 'E5', 'G5'], 1.5), (2, ['C5', 'E5', 'G5'], 1.5), (4, ['C5', 'E5', 'G5'], 1.5),
                         (6, ['Ab4', 'C5', 'Eb5'], 3.5), (10, ['Bb4', 'D5', 'F5'], 3.5), (14, ['C5', 'E5', 'G5', 'C6'], 14)]:
        S.put('brass', brass([midi(n) for n in notes], l * S.step, 1200, 4000), 0, st, 0, 1.0)
    for st, n in [(0, 'C6'), (2, 'C6'), (4, 'C6'), (6, 'Eb6'), (10, 'F6'), (14, 'G6')]:
        S.put('lead', lead(midi(n), (2.5 if st < 14 else 12) * S.step), 0, st, 0, 0.8)
    for st in (0, 2, 4, 6, 10):
        S.put('snare', snare(), 0, st, 0, 0.6)
    S.put('kick', kick(), 0, 14)
    S.put('cym', crash(3.0), 0, 14, 0, 1.2)
    S.put('fx', impact() * 0.6, 0, 14)
    S.put('pad', supersaw([60, 64, 67, 72, 76], 16 * S.step, cut=4000, attack=0.05, release=1.0), 0, 14, 0, 1.0)
    S.put('bell', bell_tone(midi('C7'), 1.0), 0, 14, 0, 1.0)


def defeat_parts(S):
    for st, notes, l in [(0, ['A4', 'C5', 'E5'], 3.5), (4, ['F4', 'A4', 'C5'], 3.5), (8, ['D4', 'F4', 'Ab4', 'B4'], 3.5), (12, ['A3', 'C4', 'E4'], 16)]:
        S.put('keys', epiano([midi(n) for n in notes], l * S.step, 0.8), 0, st, 0, 1.0)
    for st, n, l in [(0, 'E5', 4), (4, 'C5', 4), (8, 'B4', 4), (12, 'A4', 14)]:
        S.put('lead', lead(midi(n), l * S.step * 0.9, vib=0.3, cut=1800), 0, st, 0, 0.6)
    S.put('bass', bass(midi('A1'), 3.0, cut=300, env_amt=300), 0, 12, 0, 0.9)


if __name__ == '__main__':
    todo = sys.argv[1:] or ['menu', 'fight1', 'fight2', 'stage', 'boss', 'victory', 'defeat']
    for t in todo:
        if t == 'victory':
            jingle('victory', 120, victory_parts)
        elif t == 'defeat':
            jingle('defeat', 90, defeat_parts, -16.0)
        else:
            globals()[t]()
