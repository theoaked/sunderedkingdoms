"""Gera a trilha do jogo (assets/audio/music/*.ogg).

As músicas são nossas, escritas aqui em notas, e tocadas com gravações reais da
VSCO 2: Community Edition (Versilian Studios, CC0 1.0):
https://github.com/sgossner/VSCO-2-CE

    python -X utf8 tools/build_music.py --samples <pasta fora do repositório> [--only boss,combat]

Só baixa as amostras que faltam na pasta (uns 280 MB). Cada faixa fecha em
laço: a cauda do fim é somada ao começo.
"""
import argparse
import re
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import fftconvolve, resample_poly

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/audio/music"
RAW = "https://raw.githubusercontent.com/sgossner/VSCO-2-CE/master/"
SR = 44100

# nome: (pasta, modelo do arquivo, notas, ganho)
KITS = {
    "cello": ("Strings/Cello Section/susvib", "susvib_{}_v1_1.wav", "C1 E1 G1 B1 D2 F2 A2 C3 E3 G3 B3 D4 F4", 1.0),
    "cello_f": ("Strings/Cello Section/susvib", "susvib_{}_v3_1.wav", "C1 E1 G1 B1 D2 F2 A2 C3 E3 G3 B3 D4 F4", 1.0),
    "viola": ("Strings/Viola Section/susvib", "ViolaEns_susvib_{}_v1_1.wav", "C2 D2 E2 G2 B2 D3 F3 A3 C4 E4 G4 B4 D5", 1.0),
    "violin": ("Strings/Violin Section/susVib", "VlnEns_susVib_{}_v1.wav", "G2 A2 B2 D3 F#3 A3 C4 E4 G4 B4 D5", 1.0),
    "violin_f": ("Strings/Violin Section/susVib", "VlnEns_susVib_{}_v2.wav", "G2 A2 B2 D3 F#3 A3 C4 E4 G4 B4 D5", 1.0),
    "bass": ("Strings/Solo Contrabass/SusVib", "BKCtbss_SusVib_{}_v3_rr1.wav", "F#0 G0 A#0 C1 D1 E1 F#1 G#1 A1 C#2 E2 G#2 B2", 1.0),
    "harp": ("Strings/Harp", "KSHarp_{}_mf.wav", "B1 D2 F2 A2 C3 E3 G3 B3 D4 F4 A4 C5 E5 G5 B5 D6 F6 A6", 1.0),
    "flute": ("Woodwinds/Flute/susvib", "LDFlute_susvib_{}_v1_1.wav", "C3 E3 A3 C4 E4 A4 C5 E5 A5 C6", 1.0),
    "clarinet": ("Woodwinds/Clarinet/susLong", "DCClar_susLong_{}_v2_rr1_sum.wav", "D2 F2 A#2 D3 F3 A#3 D4 F4 A#4 D5 F#5", 1.0),
    "oboe": ("Woodwinds/Oboe/Vib", "Oboe_Vib_{}_v1_Main.wav", "A#2 D3 F3 A#3 D4 F4 A#4 D5 F5", 1.0),
    "horn": ("Brass/F Horn/sus", "MOHorn_sus_{}_v2_1.wav", "C1 D#1 G1 A#1 D2 F2 A2 C3", 1.0),
    "cello_spic": ("Strings/Cello Section/spic", "spic_{}_v2_RR1.wav", "C1 E1 G1 B1 D2 F2 A2 C3 E3 G3 B3 D4 F4", 1.0),
    "violin_spic": ("Strings/Violin Section/Spic", "VlnEns_Spic_{}_v2_rr1.wav", "G2 A2 B2 D3 F#3 A3 C4 E4 G4 B4 D5", 1.0),
    "violin_trem": ("Strings/Violin Section/Trem", "VlnEns_Trem_{}_v1.wav", "G2 A2 B2 D3 F#3 A3 C4 E4 G4 B4 D5", 1.0),
    "cello_trem": ("Strings/Cello Section/trem", "trem_{}_v2_1.wav", "C1 E1 G1 D2 F2 A2 B2 C3 E3 G3 B3 D4 F4", 1.0),
    "pizz": ("Strings/Viola Section/pizz", "ViolaEns_pizz_{}_v1_rr1.wav", "C2 E2 G2 B2 D3 F3 A3 C4 E4 G4 B4 D5", 1.0),
    "bass_pizz": ("Strings/Solo Contrabass/Pizz", "BKCtbss_Pizz_{}_v1_rr1.wav", "E0 F#0 G0 A#0 C1 D1 E1 F#1 G#1 A1 C#2 E2 G#2 B2", 1.0),
    "glock": ("Percussion/Glock", "glock_medium_{}.wav", "G4 C5 G5 C6 G6 C7", 1.0),
}
# Sem altura definida: uma gravação por nome.
HITS = {
    "big": ("VSCO 1 Percussion/drums/other/ethnic/giant/hand", "EthnicLargeHand_hit_ff_1.wav"),
    "big2": ("VSCO 1 Percussion/drums/other/ethnic/giant/hand", "EthnicLargeHand_hit_f_1.wav"),
    "soft": ("VSCO 1 Percussion/drums/other/ethnic/giant/hand", "EthnicLargeHand_hit_mp_1.wav"),
    "congo": ("VSCO 1 Percussion/drums/other/ethnic/congo/open", "ethnicHighOpen_hit_f_1.wav"),
    "conga": ("VSCO 1 Percussion/drums/other/ethnic/congo/open", "ethnicLowOpen_hit_f_1.wav"),
    "conga_p": ("VSCO 1 Percussion/drums/other/ethnic/congo/open", "ethnicLowOpen_hit_mp_1.wav"),
    "bdrum": ("VSCO 1 Percussion/drums/bass", "bdrum3_fff_1.wav"),
    "bdrum_p": ("VSCO 1 Percussion/drums/bass", "bdrum3_mp_1.wav"),
    "cym": ("VSCO 1 Percussion/varMetal/Cymbals/susp", "susp_hit_hardmall_mf.wav"),
    "timp": ("Percussion/Timpani", "Timpani2_Hit_v3_rr1_Sum.wav"),
}
STEPS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
SUSTAINED = {"cello", "cello_f", "viola", "violin", "violin_f", "bass", "flute", "clarinet", "oboe", "horn", "violin_trem", "cello_trem"}
PAN = {"violin": -.45, "violin_f": -.45, "violin_trem": -.4, "violin_spic": -.45, "viola": .2, "cello": .4, "cello_f": .4, "cello_spic": .35,
       "cello_trem": .4, "bass": .3, "bass_pizz": .3, "harp": -.25, "flute": -.1, "clarinet": .12, "oboe": .05, "horn": -.2, "pizz": .2, "glock": -.3}


def midi(name):
    """C4 = 60."""
    m = re.fullmatch(r"([A-G])(#|b)?(-?\d)", name)
    return STEPS[m[1]] + {"#": 1, "b": -1, None: 0}[m[2]] + 12 * (int(m[3]) + 1)


def fetch(folder, path):
    dest = folder / path
    if dest.exists():
        return dest
    dest.parent.mkdir(parents=True, exist_ok=True)
    for attempt in range(3):
        try:
            with urllib.request.urlopen(RAW + urllib.parse.quote(path), timeout=90) as r:
                data = r.read()
            dest.write_bytes(data)
            return dest
        except OSError as e:
            if attempt == 2:
                raise RuntimeError(f"{path}: {e}") from e
    return dest


def load(path):
    x, sr = sf.read(path, dtype="float32", always_2d=True)
    x = x.mean(axis=1)
    if sr != SR:
        x = resample_poly(x, SR, sr).astype("float32")
    # Tira o silêncio antes do ataque.
    peak = np.abs(x).max() or 1.0
    start = max(0, int(np.argmax(np.abs(x) > peak * .02)) - 200)
    return x[start:] / peak


def pitch(x):
    """Altura real, em midi: os nomes da biblioteca não dizem a oitava nem a afinação."""
    a = int(.35 * SR)
    seg = x[a:a + 32768]
    if len(seg) < 8192:
        seg = x[:32768]
    seg = seg * np.hanning(len(seg))
    n = 1 << 17
    ac = np.fft.irfft(np.abs(np.fft.rfft(seg, n)) ** 2)[:SR // 28]
    ac = ac / ac[0]
    lo = SR // 2600
    # Primeiro pico alto depois do vale inicial.
    dip = int(np.argmax(ac < .3)) or lo
    lo = max(lo, dip)
    best = ac[lo:].max()
    i = lo
    while i < len(ac) - 1:
        if ac[i] >= best * .9 and ac[i] >= ac[i - 1] and ac[i] >= ac[i + 1]:
            break
        i += 1
    if i >= len(ac) - 1:
        i = lo + int(np.argmax(ac[lo:]))
    y0, y1, y2 = ac[i - 1], ac[i], ac[min(i + 1, len(ac) - 1)]
    i = i + .5 * (y0 - y2) / (y0 - 2 * y1 + y2 + 1e-12)
    return 69 + 12 * np.log2(SR / i / 440)


class Orchestra:
    def __init__(self, folder):
        jobs = [(k, n, f"{d}/{p.format(n)}") for k, (d, p, notes, _) in KITS.items() for n in notes.split()]
        hits = [(k, f"{d}/{p}") for k, (d, p) in HITS.items()]
        with ThreadPoolExecutor(6) as pool:
            files = list(pool.map(lambda j: fetch(folder, j), [j[2] for j in jobs] + [h[1] for h in hits]))
        self.keys = {}
        self.report = []
        offsets = {}
        sounds = {}
        for (kit, name, _), path in zip(jobs, files):
            x = load(path)
            sounds[kit, name] = x
            offsets.setdefault(kit, []).append(pitch(x) - midi(name))
        for (kit, name), x in sounds.items():
            # A oitava vale para o naipe inteiro; o resto é desafinação da nota.
            octave = 12 * round(float(np.median(offsets[kit])) / 12)
            off = pitch(x) - midi(name) - octave
            tune = off if abs(off) < .35 else 0.0
            self.report.append((kit, name, octave, round(float(off), 2)))
            self.keys.setdefault(kit, []).append((midi(name) + octave + tune, x))
        self.hits = {k: load(p) for (k, _), p in zip(hits, files[len(jobs):])}
        self.cache = {}

    def note(self, kit, m, seconds):
        base, x = min(self.keys[kit], key=lambda s: abs(s[0] - m))
        ratio = 2 ** ((m - base) / 12)
        # Só o que vai soar: afinar a gravação inteira custa caro.
        need = int((seconds + 1.6) * SR)
        pos = np.arange(min(need, int((len(x) - 1) / ratio))) * ratio
        y = np.interp(pos, np.arange(len(x)), x).astype("float32")
        if kit in SUSTAINED:
            hold = int(seconds * SR)
            fade = int(.35 * SR)
            if hold < len(y):
                y = y[:hold + fade].copy()
                k = min(fade, len(y))
                y[-k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 2
            else:
                k = min(int(.5 * SR), len(y))
                y[-k:] *= np.linspace(1, 0, k)
            k = min(int(.05 * SR), len(y))
            y[:k] *= np.linspace(0, 1, k)
        else:
            k = min(int(.25 * SR), len(y))
            y[-k:] *= np.linspace(1, 0, k)
        return y


class Track:
    def __init__(self, band, bpm, beats, room=.3, tail=2.6):
        self.band, self.beat = band, 60 / bpm
        self.len = int(round(beats * self.beat * SR))
        self.dry = np.zeros((self.len + 12 * SR, 2), "float32")
        self.room, self.tail = room, tail
        self.rng = np.random.default_rng(7)

    def _put(self, y, beat, gain, pan):
        # Ninguém toca cravado no tempo.
        at = max(0, int((beat * self.beat + self.rng.normal(0, .006)) * SR))
        y = y[:len(self.dry) - at] * gain
        a = (pan + 1) * np.pi / 4
        self.dry[at:at + len(y), 0] += y * np.cos(a)
        self.dry[at:at + len(y), 1] += y * np.sin(a)

    def play(self, kit, beat, m, dur, vel=.5):
        if isinstance(m, (list, tuple)):
            for one in m:
                self.play(kit, beat, one, dur, vel)
            return
        if isinstance(m, str):
            m = midi(m)
        self._put(self.band.note(kit, m, dur * self.beat), beat, vel * float(self.rng.uniform(.92, 1.04)), PAN.get(kit, 0))

    def hit(self, name, beat, vel=.5, pan=0.0):
        self._put(self.band.hits[name], beat, vel * float(self.rng.uniform(.9, 1.05)), pan)

    def line(self, kit, start, text, vel=.5, octave=0):
        """`D4:2 E4:1 -:1 ...` (nota:tempos)."""
        at = start
        for token in text.split():
            n, d = token.split(":")
            if n != "-":
                self.play(kit, at, midi(n) + 12 * octave, float(d) * .98, vel)
            at += float(d)
        return at

    def finish(self, level):
        n = int(self.tail * SR)
        t = np.arange(n) / SR
        rng = np.random.default_rng(3)
        wet = np.zeros_like(self.dry)
        for ch in (0, 1):
            ir = rng.normal(0, 1, n) * np.exp(-6.2 * t / self.tail)
            ir[:int(.018 * SR)] = 0
            # Sala escura: o agudo morre antes.
            k = np.hanning(9)
            ir = np.convolve(ir, k / k.sum(), "same")
            ir /= np.sqrt((ir ** 2).sum())
            wet[:, ch] = fftconvolve(self.dry[:, ch], ir)[:len(self.dry)]
        mix = self.dry + wet * self.room
        out = mix[:self.len].copy()
        rest = mix[self.len:]
        while len(rest):
            k = min(len(rest), self.len)
            out[:k] += rest[:k]
            rest = rest[k:]
        # Corta o que é grave demais para se ouvir e nivela pelo volume médio.
        spec = np.fft.rfft(out, axis=0)
        f = np.fft.rfftfreq(len(out), 1 / SR)[:, None]
        out = np.fft.irfft(spec * np.clip((f - 25) / 20, 0, 1), len(out), axis=0)
        rms = np.sqrt((out ** 2).mean())
        out *= 10 ** (level / 20) / rms
        out = np.tanh(out * 1.05) / 1.05
        return out.astype("float32")


# ---------------------------------------------------------------- composições

def chord(root, *steps):
    r = midi(root)
    return [r + s for s in steps]


MIN, MAJ, SUS2, SUS4, M7, MAJ7 = (0, 7, 12, 15), (0, 7, 12, 16), (0, 7, 12, 14), (0, 7, 12, 17), (0, 7, 10, 15), (0, 7, 11, 16)


def arp(t, kit, start, notes, beats, step, vel):
    order = [0, 1, 2, 3, 2, 1]
    i = 0
    while i * step < beats - .01:
        t.play(kit, start + i * step, notes[order[i % 6] % len(notes)] + 12, step * 2, vel * (1.0 if i % 6 == 0 else .72))
        i += 1


def forest(b):
    t = Track(b, 70, 64, .42)
    prog = [("D3", MIN), ("C3", MAJ), ("G2", MAJ), ("D3", MIN), ("F2", MAJ7), ("C3", MAJ), ("A2", M7), ("D3", SUS2)] * 2
    for i, (r, q) in enumerate(prog):
        c = chord(r, *q)
        t.play("cello", i * 4, c[0], 4.1, .30)
        t.play("viola", i * 4, c[2:], 4.1, .17)
        arp(t, "harp", i * 4, c, 4, .5 if i % 4 else 1, .26)
    a = "A4:3 G4:1 E4:3 -:1 G4:2 F4:1 E4:1 D4:3 -:1"
    t.line("flute", 0, a + " A4:2 C5:2 B4:1 G4:3 E4:2 C5:1 B4:1 A4:3 -:1", .34)
    t.line("clarinet", 32, "D4:3 E4:1 G4:3 -:1 B4:2 A4:1 G4:1 F4:3 -:1", .30)
    t.line("flute", 48, "C5:2 A4:2 G4:3 E4:1 G4:1 E4:1 C4:2 D4:3 -:1", .32)
    return t, -25


def plains(b):
    t = Track(b, 88, 72, .3)
    prog = [("G2", MAJ), ("D3", SUS4), ("C3", MAJ), ("G2", MAJ), ("E3", MIN), ("C3", MAJ), ("F2", MAJ), ("D3", MAJ), ("G2", MAJ)] * 2
    for i, (r, q) in enumerate(prog):
        c = chord(r, *q)
        t.play("bass_pizz", i * 4, c[0] - 12, 1, .42)
        t.play("bass_pizz", i * 4 + 2, c[1] - 12, 1, .30)
        for k in (1, 1.5, 3, 3.5):
            t.play("pizz", i * 4 + k, c[2:], .5, .16)
        arp(t, "harp", i * 4, c, 4, .5, .19)
        if i >= 9:
            t.play("violin", i * 4, c[2:], 4.1, .13)
    m = "D4:1.5 E4:.5 G4:2 A4:1.5 G4:.5 E4:2 G4:1 A4:1 B4:1 G4:1 D4:3 -:1 B4:1.5 A4:.5 G4:2 E4:1.5 G4:.5 C5:2 A4:1 G4:1 F4:1 A4:1 A4:2 F#4:2 G4:3 -:1"
    t.line("clarinet", 0, m, .33)
    t.line("oboe", 36, m, .22)
    t.line("flute", 52, "E5:1.5 D5:.5 B4:2 C5:1.5 B4:.5 G4:2 A4:2 C5:2 D5:4 B4:3 -:1", .24)
    return t, -25


def desert(b):
    t = Track(b, 76, 64, .36)
    for i in range(8):
        t.play("cello", i * 8, "D2", 8.2, .32)
        t.play("viola", i * 8, ["A2", "D3"][i % 2], 8.2, .15)
    for i in range(16):
        s = i * 4
        t.hit("conga", s, .30, -.2)
        t.hit("congo", s + 1.5, .15, .3)
        t.hit("conga_p", s + 2, .22, -.2)
        t.hit("congo", s + 2.5, .13, .3)
        t.hit("congo", s + 3, .17, .3)
        if i % 2:
            t.hit("congo", s + 3.5, .11, .3)
    a = "A4:1.5 Bb4:.5 A4:1 G4:1 F#4:2 Eb4:1 D4:1 -:1 D4:1 Eb4:1 F#4:1 G4:3 -:1 A4:1 Bb4:.5 C5:.5 Bb4:1 A4:1 G4:1 F#4:1 Eb4:2 F#4:1.5 Eb4:.5 D4:5 -:1"
    t.line("oboe", 0, a, .33)
    t.line("flute", 32, "D5:3 C5:1 Bb4:2 A4:2 G4:1.5 A4:.5 Bb4:2 A4:3 -:1", .24)
    t.line("oboe", 48, "F#4:1 G4:1 A4:2 Bb4:1 A4:1 G4:1 F#4:1 Eb4:3 F#4:1 D4:3 -:1", .33)
    for i, n in enumerate("D3 A3 D4 F#4 Eb4 D4 A3 F#3".split() * 2):
        t.play("harp", 32 + i * 2, n, 2, .22)
    return t, -25


def snow(b):
    t = Track(b, 58, 48, .6, 3.6)
    prog = [("A2", MIN), ("F2", MAJ7), ("C3", MAJ), ("G2", SUS2), ("A2", M7), ("F2", MAJ7)] * 2
    for i, (r, q) in enumerate(prog):
        c = chord(r, *q)
        t.play("cello", i * 4, c[0], 4.2, .24)
        t.play("violin", i * 4, [c[2] + 12, c[3] + 12], 4.2, .14)
        for k, n in enumerate([c[1], c[2], c[3], c[2] + 12]):
            t.play("harp", i * 4 + k, n + 12, 2, .24 if k == 0 else .16)
    t.line("glock", 0, "E5:2 -:2 C5:2 B4:2 G4:2 -:2 A4:4 E5:2 D5:2 C5:4", .15, 1)
    t.line("flute", 24, "E4:3 D4:1 C4:3 E4:1 G4:3 E4:1 D4:3 -:1 C5:2 B4:1 G4:1 A4:3 -:1", .30)
    return t, -26


def crater(b):
    t = Track(b, 54, 48, .55, 3.8)
    roots = ["C2", "C2", "Db2", "C2", "Ab1", "G1"] * 2
    for i, r in enumerate(roots):
        t.play("bass", i * 4, r, 4.2, .42)
        t.play("cello_trem", i * 4, [midi(r) + 12, midi(r) + 18 if i % 3 == 2 else midi(r) + 19], 4.2, .12)
        if i % 2 == 0:
            t.hit("bdrum_p", i * 4, .34)
            t.hit("bdrum_p", i * 4 + .75, .18)
    t.line("horn", 4, "C3:3 Db3:1 G2:4 -:4 Ab2:2 C3:2 B2:4", .30)
    t.line("cello", 24, "G3:3 Ab3:1 F#3:4 G3:2 Eb3:2 Db3:4 C3:6 -:2", .34)
    for beat, n in ((2, "C5"), (9.5, "Db5"), (17, "F#5"), (27, "G4"), (34.5, "C5"), (43, "B4")):
        t.play("glock", beat, n, 4, .11)
    t.hit("cym", 23, .12, .4)
    return t, -26


def dungeon(b):
    t = Track(b, 60, 56, .65, 3.8)
    prog = ["D2", "D2", "Bb1", "A1", "D2", "G1", "A1"] * 2
    for i, r in enumerate(prog):
        t.play("cello", i * 4, r, 4.2, .34)
        t.play("viola", i * 4, midi(r) + (15 if r in ("D2", "G1") else 16), 4.2, .12)
        t.play("harp", i * 4 + 1, midi(r) + 24, 3, .20)
        t.play("harp", i * 4 + 2.5, midi(r) + 31, 2, .13)
        if i % 2:
            t.hit("soft", i * 4 + 3, .16)
    t.line("clarinet", 4, "D3:3 E3:1 F3:3 -:1 E3:2 C#3:2 D3:3 -:5 A3:2 G3:1 F3:1 E3:4", .32)
    t.line("violin", 32, "A4:4 G4:3 F4:1 E4:6 -:2 D4:2 F4:2 C#4:3 -:1", .16)
    return t, -26


def city(b):
    t = Track(b, 104, 72, .28)
    prog = [("C3", MAJ), ("G2", MAJ), ("A2", MIN), ("F2", MAJ), ("C3", MAJ), ("D3", MIN), ("G2", MAJ), ("C3", MAJ)] * 3
    for i, (r, q) in enumerate(prog):
        s, c = i * 3, chord(r, *q)
        t.play("bass_pizz", s, c[0] - 12, 1, .42)
        t.play("pizz", s + 1, c[2:], .8, .19)
        t.play("pizz", s + 2, c[2:], .8, .15)
        for k, n in enumerate((c[0], c[1], c[2], c[3], c[2], c[1])):
            t.play("harp", s + k * .5, n + 12, 1, .15)
        if i >= 16:
            t.play("viola", s, c[1:3], 3.1, .13)
    m = "E4:1 G4:1 C5:1 B4:1.5 A4:.5 G4:1 A4:1 C5:1 A4:1 F4:2 G4:1 E4:1 G4:1 C5:1 D5:1.5 C5:.5 A4:1 B4:1 G4:1 B4:1 C5:2 -:1"
    t.line("clarinet", 0, m, .30)
    t.line("flute", 24, "G4:1.5 E4:.5 G4:1 D5:2 B4:1 C5:1 B4:1 A4:1 A4:2 F4:1 G4:1.5 A4:.5 C5:1 F4:1 A4:1 D5:1 B4:2 G4:1 C5:2 -:1", .29)
    t.line("oboe", 48, m, .22)
    return t, -26


def combat(b):
    t = Track(b, 138, 128, .22, 1.8)
    prog = ["D2", "D2", "Bb1", "C2", "D2", "F2", "G1", "A1"] * 4
    for i, r in enumerate(prog):
        s, m = i * 4, midi(r)
        third = 4 if r in ("Bb1", "C2", "F2", "A1") else 3
        for k in range(8):
            t.play("cello_spic", s + k * .5, m + (12 if k in (3, 6) else 0), .5, .46 if k % 4 == 0 else .3)
        t.hit("big", s, .52)
        t.hit("big2", s + 1.5, .30, -.2)
        t.hit("big2", s + 2.5, .34, .2)
        if i % 2:
            t.hit("conga", s + 3, .26, .3)
            t.hit("conga", s + 3.5, .30, -.3)
        if i >= 8:
            for k in range(8):
                t.play("violin_spic", s + k * .5, m + [24, 24 + third, 31, 24 + third][k % 4], .5, .22)
        if 8 <= i < 16 or i >= 24:
            t.play("viola", s, [m + 12 + third, m + 19], 4, .15)
    t.line("horn", 64, "D3:3 E3:1 F3:3 E3:1 D3:2 Bb2:2 C3:4 D3:3 F3:1 A3:3 G3:1 D3:2 G3:2 E3:4", .42)
    t.line("violin_f", 96, "D4:3 E4:1 F4:2 A4:2 Bb4:3 A4:1 G4:2 E4:2 F4:3 G4:1 A4:2 C5:2 Bb4:2 D4:2 C#4:4", .27)
    for s in (0, 32, 64, 96):
        t.hit("cym", s, .16, .4)
    return t, -22


def boss(b):
    t = Track(b, 150, 144, .3, 2.4)
    prog = ["C2", "C2", "Ab1", "G1", "C2", "Eb2", "Db2", "G1", "C2"] * 4
    for i, r in enumerate(prog):
        s, m = i * 4, midi(r)
        third = 3 if r == "C2" else 4
        for k in range(8):
            t.play("cello_spic", s + k * .5, m + [0, 0, 12, 0, 0, 13 if r == "C2" else 12, 0, 7][k], .5, .5 if k in (0, 3, 6) else .3)
        t.play("bass", s, m - 12 if m >= 33 else m, 4, .30)
        for k, v in ((0, .6), (1.5, .4), (3, .46)):
            t.hit("big", s + k, v, -.1)
        t.hit("bdrum", s, .42)
        if i % 4 == 3:
            for k in range(8):
                t.hit("timp", s + 2 + k * .25, .14 + k * .035, .15)
        if i >= 9:
            t.play("violin_trem", s, [m + 24 + third, m + 31], 4, .17)
        if i >= 18:
            for k in range(8):
                t.play("violin_spic", s + k * .5, m + [24, 31, 24 + third, 31][k % 4], .5, .20)
    low = "C3:4 Eb3:2 D3:2 C3:4 B2:4 G3:4 Eb3:4 F3:2 Db3:2 D3:4 C3:3 -:1"
    t.line("horn", 0, low, .44)
    t.line("cello_f", 36, low, .30, 0)
    t.line("violin_f", 72, "G4:3 Ab4:1 G4:2 Eb4:2 C5:3 Ab4:1 B4:4 C5:2 D5:2 Eb5:4 Db5:2 F4:2 D4:4 C4:3 -:1", .30)
    t.line("horn", 108, low, .48)
    t.line("violin_f", 108, "C5:4 Eb5:2 D5:2 C5:4 B4:4 G4:4 Bb4:4 Ab4:2 F4:2 G4:4 C5:3 -:1", .26)
    for s in (0, 36, 72, 108):
        t.hit("cym", s, .22, .4)
    return t, -21


SONGS = {f.__name__: f for f in (forest, plains, desert, snow, crater, dungeon, city, combat, boss)}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--samples", required=True, type=Path)
    p.add_argument("--only", default="")
    p.add_argument("--fetch", action="store_true", help="só baixa as amostras")
    args = p.parse_args()
    band = Orchestra(args.samples)
    if args.fetch:
        for row in band.report:
            print(*row)
        return
    OUT.mkdir(parents=True, exist_ok=True)
    for name, song in SONGS.items():
        if args.only and name not in args.only.split(","):
            continue
        track, level = song(band)
        mix = track.finish(level)
        path = OUT / f"{name}.ogg"
        with sf.SoundFile(path, "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=.62) as f:
            for i in range(0, len(mix), 8192):
                f.write(mix[i:i + 8192])
        print(f"{name}: {len(mix) / SR:.1f} s, pico {np.abs(mix).max():.2f}, emenda {np.abs(mix[0] - mix[-1]).max():.4f}, {path.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
