"""Mesa de edição dos sons: corta, limpa, empilha e nivela gravações reais.

Nada aqui gera som. Só entram gravações, e as operações são corte, fade,
filtro, tom, camadas, eco e volume. As receitas ficam em build_sounds.py.
"""
import fnmatch
import functools
import re
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100
KINDS = (".wav", ".ogg", ".mp3", ".flac")


def db(x):
    return 10 ** (x / 20)


class Library:
    """Gravações da pasta de fontes, chamadas por "pacote/nome"."""

    def __init__(self, root):
        self.root = Path(root)
        self.files = {}
        self.used = set()
        for p in sorted(self.root.rglob("*")):
            if p.suffix.lower() in KINDS and "__MACOSX" not in p.parts and "flac" not in p.parts:
                self.files.setdefault(f"{p.relative_to(self.root).parts[0]}/{p.stem}", p)

    def takes(self, ref):
        """"pacote/nome*" = todas as que casam; "...#1.2,8" = cortes nesses segundos.
        Vários trechos separados por "|" formam um só conjunto."""
        out = []
        for part in ref.split("|"):
            name, _, cuts = part.partition("#")
            found = [k for k in self.files if fnmatch.fnmatchcase(k, name)]
            found.sort(key=lambda k: [int(n) if n.isdigit() else n for n in re.split(r"(\d+)", k)])
            if not found:
                raise KeyError("sem gravação para " + part)
            for k in found:
                out += [(k, float(c)) for c in cuts.split(",")] if cuts else [(k, None)]
        return out

    def read(self, key, start=None, length=2.5, stereo=False):
        self.used.add(key)
        path = str(self.files[key])
        if start is None:
            x, rate = sf.read(path, always_2d=True)
        else:
            info = sf.info(path)
            rate = info.samplerate
            a = max(0, int((start - .03) * rate))
            x, _ = sf.read(path, start=a, stop=min(info.frames, a + int((length + .1) * rate)), always_2d=True)
        if not stereo:
            x = x.mean(axis=1, keepdims=True)
        if rate != SR:
            x = signal.resample_poly(x, SR, rate, axis=0)
        return x if stereo else x[:, 0]

    @functools.lru_cache(maxsize=64)
    def hiss(self, key):
        """Espectro do ruído de fundo: os 10% de quadros mais quietos da gravação."""
        info = sf.info(str(self.files[key]))
        if info.duration < 4:
            return None
        x = self.read(key, 0, min(30.0, info.duration))
        _, _, z = signal.stft(x, SR, nperseg=1024)
        return np.percentile(np.abs(z), 10, axis=1)


def clean(x, profile, amount=1.6, floor=.08):
    """Tira o chiado do microfone sem tocar no que passa dele."""
    if profile is None or len(x) < 2048:
        return x
    _, _, z = signal.stft(x, SR, nperseg=1024)
    mag = np.abs(z)
    gain = np.clip(1 - amount * profile[:, None] / (mag + 1e-9), floor, 1)
    gain = signal.convolve2d(gain, np.ones((3, 3)) / 9, mode="same", boundary="symm")
    _, y = signal.istft(z * gain, SR, nperseg=1024)
    return y[:len(x)] if len(y) >= len(x) else np.pad(y, (0, len(x) - len(y)))


def band(x, lo=None, hi=None, order=2):
    if lo:
        x = signal.sosfilt(signal.butter(order, lo, "high", fs=SR, output="sos"), x, axis=0)
    if hi and hi < SR * .48:
        x = signal.sosfilt(signal.butter(order, hi, "low", fs=SR, output="sos"), x, axis=0)
    return x


def pitch(x, ratio):
    """Tom e duração juntos, como mudar a rotação de uma fita."""
    if ratio == 1:
        return x
    i = np.arange(0, len(x) - 1, ratio)
    if ratio > 1:
        x = band(x, hi=SR * .45 / ratio, order=6)
    return np.interp(i, np.arange(len(x)), x)


def envelope(x, ms=2.0):
    n = max(1, int(SR * ms / 1000))
    return np.sqrt(signal.fftconvolve(x * x, np.ones(n) / n, mode="same").clip(0))


def onset(x, level):
    e = envelope(x)
    return int(np.argmax(e > level * e.max()))


def contact(x):
    """Onde o golpe encosta: a subida forte, sem o sopro que vem antes dela."""
    e = envelope(x)
    hit = int(np.argmax(e > .5 * e.max()))
    back = max(0, hit - int(.012 * SR))
    quiet = np.nonzero(e[back:hit] < .15 * e.max())[0]
    return back + int(quiet[-1]) if len(quiet) else back


def ear(x):
    """Curva K (ITU-R BS.1770): pesa o que o ouvido percebe mais."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    s = 1j * f / 38.135
    high = np.abs(s * s / (s * s + s / .5003 + 1))
    s, v = 1j * f / 1681.97, 10 ** (3.99984 / 20)
    shelf = np.abs((v * s * s + v ** .49967 * s / .70718 + 1) / (s * s + s / .70718 + 1))
    return np.fft.irfft(np.fft.rfft(x) * high * shelf, len(x))


def loudness(x, window=.08):
    """Energia percebida no trecho mais forte, em dB."""
    n = int(window * SR)
    y = ear(np.pad(x, (0, n))) ** 2
    c = np.cumsum(np.concatenate([[0], y]))
    return 10 * np.log10(max((c[n:] - c[:-n]).max() / n, 1e-12))


def fade(x, a=.002, b=.02):
    x = x.copy()
    a, b = min(int(a * SR), len(x) // 2), min(int(b * SR), len(x) // 2)
    if a:
        x[:a] = (x[:a].T * np.linspace(0, 1, a)).T
    if b:
        x[-b:] = (x[-b:].T * np.linspace(1, 0, b) ** 1.6).T
    return x


def limit(x, top=.89):
    """Segura só os picos, com 3 ms de antecedência para não achatar o ataque."""
    n = int(.003 * SR)
    peak = signal.convolve(np.abs(x), np.ones(1), mode="same")
    peak = np.lib.stride_tricks.sliding_window_view(np.pad(peak, (n, n)), 2 * n + 1).max(axis=1)
    gain = np.minimum(1, top / np.maximum(peak, 1e-9))
    gain = signal.fftconvolve(np.pad(gain, (n, n), mode="edge"), np.hanning(2 * n + 1) / np.hanning(2 * n + 1).sum(), mode="valid")
    return np.clip(x * gain, -top, top)


def layer(ref, gain=0.0, **opts):
    """Uma camada da receita.
    dur, pitch, lo, hi  corte, tom e faixa      at     atraso em segundos
    swell=True          sopro: mantém a subida   rev    toca ao contrário
    skip                pula tomadas do conjunto decay  cauda mais curta (s)"""
    return dict(ref=ref, gain=gain, **opts)


def cut(lib, spec, k):
    takes = lib.takes(spec["ref"])
    key, start = takes[(k + spec.get("skip", 0)) % len(takes)]
    ratio = spec.get("pitch", 1.0)
    dur = spec.get("dur", 1.2)
    x = lib.read(key, start, dur * ratio + .15)
    if start is not None or spec.get("clean"):
        x = clean(x, lib.hiss(key))
    x = pitch(x, ratio)
    x = band(x, spec.get("lo", 35), spec.get("hi"))
    if spec.get("rev"):
        x = fade(x[onset(x, .05):][:int(dur * SR)], .001, .01)[::-1]
    else:
        # A gravação começa no contato. O resto do silêncio só atrasaria o golpe.
        start = onset(x, .03) if spec.get("swell") else contact(x)
        x = x[max(0, start - int(.002 * SR)):][:int(dur * SR)]
    if spec.get("decay"):
        t = np.arange(len(x)) / SR
        x = x * np.exp(-np.maximum(0, t - .02) / spec["decay"])
    # A cauda termina onde o som termina.
    e = envelope(x, 10)
    alive = np.nonzero(e > e.max() * .004)[0]
    x = fade(x[:alive[-1] + 1], .0015, max(.012, min(.45, .3 * len(x) / SR)))
    return x * db(spec["gain"] - loudness(x))


def mix(lib, layers, k, level=-17.0):
    """Empilha as camadas com os ataques alinhados e iguala o volume."""
    parts = [(int(s.get("at", 0) * SR), cut(lib, s, k)) for s in layers]
    out = np.zeros(max(a + len(x) for a, x in parts))
    for a, x in parts:
        out[a:a + len(x)] += x
    out = band(out, 35)
    out = limit(out * db(level - loudness(out)))
    return fade(out, .001, .008)


def echo(x, delay, feedback, hi=2600, taps=7):
    """Eco de caverna: a própria gravação volta mais fraca e abafada."""
    n = int(delay * SR)
    out = np.pad(x, (0, n * taps))
    wet = x
    for i in range(1, taps + 1):
        wet = band(wet, hi=hi, order=1) * feedback
        out[n * i:n * i + len(wet)] += wet
        side = int(n * (i - .43))
        out[side:side + len(wet)] += wet * .6
    return out
