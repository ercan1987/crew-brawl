"""Ansager-Stimme: Piper (Thorsten) + Arena-Bearbeitung (tiefer, Exciter, Kompression, Hall)."""
import io, wave, json, os, sys, subprocess
import numpy as np, soundfile as sf
from scipy import signal
from piper import PiperVoice
from piper.config import SynthesisConfig
from pedalboard import (Pedalboard, Reverb, Compressor, Limiter, HighpassFilter, LowShelfFilter, PeakFilter,
                        HighShelfFilter, Chorus, Delay, Distortion, Gain, LowpassFilter)

SR = 44100
OUT = '/home/claude/crew-brawl/assets/voice'
os.makedirs(OUT, exist_ok=True)
V = PiperVoice.load('/home/claude/snd/voice/de-thorsten-low.onnx')


def synth(text, speed=1.0, ns=0.5, nw=0.7):
    buf = io.BytesIO()
    with wave.open(buf, 'wb') as w:
        V.synthesize_wav(text, w, SynthesisConfig(length_scale=speed, noise_scale=ns, noise_w_scale=nw))
    buf.seek(0)
    x, sr = sf.read(buf)
    return x.astype(np.float64), sr


def big_voice(x, sr, semis=-2.5, hall=0.22):
    # tiefer + langsamer durch Resampling (kein Phasenvokoder -> keine Artefakte)
    ratio = 2 ** (-semis / 12)
    x = signal.resample_poly(x, int(SR * ratio), sr)
    # Exciter: Obertöne über 6 kHz aus dem Präsenzband erzeugen (Thorsten-low endet bei 8 kHz)
    sos = signal.butter(4, [2500 / (SR / 2), 7000 / (SR / 2)], 'bandpass', output='sos')
    band = signal.sosfilt(sos, x)
    harm = np.tanh(band * 14)
    harm = signal.sosfilt(signal.butter(4, 6800 / (SR / 2), "hp", output='sos'), harm)
    x = x + harm * 0.035
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.7
    dry = Pedalboard([
        HighpassFilter(cutoff_frequency_hz=85),
        LowShelfFilter(cutoff_frequency_hz=160, gain_db=3.5),
        PeakFilter(cutoff_frequency_hz=420, gain_db=-3.0, q=1.0),
        PeakFilter(cutoff_frequency_hz=2800, gain_db=4.0, q=0.8),
        HighShelfFilter(cutoff_frequency_hz=7000, gain_db=3.0),
        Distortion(drive_db=4),
        Compressor(threshold_db=-22, ratio=6, attack_ms=2, release_ms=90),
        Gain(gain_db=6),
    ])(x.astype(np.float32)[None, :], SR)[0]
    # Doppelung (leicht verstimmt) für "Arena-Größe"
    dbl = Pedalboard([Chorus(rate_hz=0.8, depth=0.12, centre_delay_ms=14, feedback=0.0, mix=1.0)])(dry[None, :], SR)[0]
    tail = np.zeros(int(1.6 * SR), dtype=np.float32)
    y = np.concatenate([dry * 0.85 + dbl * 0.3, tail])
    wet = Pedalboard([
        Delay(delay_seconds=0.11, feedback=0.18, mix=0.12),
        Reverb(room_size=0.82, damping=0.45, wet_level=hall, dry_level=1.0, width=0.0),
        Compressor(threshold_db=-14, ratio=3, attack_ms=5, release_ms=150),
        Limiter(threshold_db=-1.0),
    ])(y[None, :], SR)[0]
    w = wet.astype(np.float64)
    idx = np.where(np.abs(w) > np.max(np.abs(w)) * 10 ** (-55 / 20))[0]
    w = w[: idx[-1] + int(0.02 * SR)]
    k = int(0.03 * SR); w[-k:] *= np.linspace(1, 0, k)
    return w / np.max(np.abs(w)) * 10 ** (-1 / 20)


def make(name, text, speed=1.05, semis=-2.5, hall=0.22, ns=0.45):
    x, sr = synth(text, speed, ns)
    y = big_voice(x, sr, semis, hall)
    tmp = f'/tmp/voice_{name}.wav'
    sf.write(tmp, y.astype(np.float32), SR)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp, '-c:a', 'libvorbis', '-q:a', '4', f'{OUT}/{name}.ogg'], check=True)
    print(name, round(len(y) / SR, 2))


LINES = {
    'runde_1': 'Runde eins!', 'runde_2': 'Runde zwei!', 'runde_3': 'Runde drei!', 'runde_4': 'Runde vier!',
    'runde_5': 'Runde fünf!', 'runde_final': 'Letzte Runde!',
    'kampf': 'Kämpft!', 'bereit': 'Seid ihr bereit?', 'los': 'Los gehts!',
    'ko': 'Ka. Oh!', 'zeit': 'Die Zeit ist um!', 'sieg': 'Sieg!', 'niederlage': 'Niederlage!',
    'perfekt': 'Perfekt!', 'game_over': 'Gähm. Ohwer.', 'geschafft': 'Geschafft!',
    'kapitel_geschafft': 'Kapitel geschafft!', 'stage_clear': 'Stage geschafft!', 'arcade_geschafft': 'Arcade geschafft! Unglaublich!',
    'boss': 'Achtung! Boss!', 'chef_besiegt': 'Der Chef ist besiegt!', 'training': 'Training!',
    'team_1': 'Team eins gewinnt!', 'team_2': 'Team zwei gewinnt!', 'team_3': 'Team drei gewinnt!', 'team_4': 'Team vier gewinnt!',
    'meteor': 'Meteor!', 'konter': 'Konter!', 'neuer_rekord': 'Neuer Rekord!', 'waehle': 'Wähle deinen Kämpfer!',
    'crew_brawl': 'Kru Brohl!', 'kapitel': 'Neues Kapitel!', 'unentschieden': 'Unentschieden!',
    'king_of_the_hill': 'King of the Hill!', 'heisse_kartoffel': 'Heiße Kartoffel!', 'muenzjagd': 'Münzjagd!', 'chef_kampf': 'Chef-Kampf!',
    'brawl': 'Brohl!', 'zone': 'Die Zone wandert!', 'windboe': 'Windböe!',
}
# Namen, wie man sie spricht (Phonetik für die deutsche Stimme)
SAY = {'Mr. Bosstürk': 'Mister Bosstürk', 'Dr. Keller': 'Doktor Keller', 'Phillip': 'Philipp', 'Ercan': 'Erdschan',
       'Tsipitsoudis': 'Tsipitsudis', 'Matas': 'Matas', 'Luca': 'Luka', 'Mevissen': 'Mevissen'}

if __name__ == '__main__':
    only = sys.argv[1:]
    for k, t in LINES.items():
        if not only or k in only:
            make(k, t, 1.08 if len(t) > 14 else 1.15)
    d = json.load(open('/home/claude/crew-brawl/data/characters.json'))
    d = d if isinstance(d, list) else d.get('characters', d)
    for c in d:
        if only and 'names' not in only:
            continue
        n = SAY.get(c['short'], c['short'])
        make('name_' + c['id'], n + '!', 1.15, hall=0.18)
        make('win_' + c['id'], n + ' gewinnt!', 1.1)
