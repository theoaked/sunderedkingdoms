"""Monta os ambientes em loop e os eventos avulsos com gravações de campo.

    python tools/build_ambience.py <pasta das gravações> [--only cave] [--out pasta]

Cada ambiente tem um leito contínuo e acontecimentos esparsos, com lado e
distância próprios. Fontes em assets/audio/SOURCES.md. Depois, importe no Godot.
"""
import argparse
import fnmatch
import json
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
import soundfile as sf

from build_sounds import BONES, CELERY, GHOST, GUST, ROCKFALL
from sound_kit import SR, Library, band, clean, cut, db, echo, fade, layer as L, limit, loudness, pitch

OUT = Path(__file__).resolve().parents[1] / "assets/audio"
LOOP = 48
SEAM = 4

TREES = "nps/yell-040201LowerGeyserBasinWindInTrees*"
DAWN = "nps/yell-YELLDawnChorus"
LAKE = "nps/yell-YELLLakeSoundscape20160914T03ms"
VENT = "tdc/AIRMisc*"
WHISTLE = "tdc/WINDDsgn_BS_CU_Whistling*"
HOWLING = "tdc/WINDDsgn_BS_CU_Heavy*"
CAVERN = "nps/yell-DragonsMouth"
FIRE = "nps/yell-YELLMapleFire20160814T04ms3"
SHIP = "tdc/WOODFric_BS_CU_Ship*"
DRIP = L("water/bubble_02|sfx1/plop_02|water/splash_10|water/bubble_01", dur=.5, lo=200)
CREAK = L(SHIP + "#12,29.8,39.1,55.1,63.5,72.9", dur=1.4, hi=3000)
STONE = L(ROCKFALL + "|rpg80/stones_01|rpg80/stones_04", dur=.8, hi=4000)
CROW = L("tdc/BIRDCrow*#22.3,51.5,56.1,77", dur=1.0, lo=500)
GROAN = L(GHOST, dur=1.8, pitch=.42, hi=900)
HOWL = L("nps/yell-YELLWolves20160111T20ms2#21.7,47.8,79.7", dur=3.4, lo=260, hi=1800, swell=True)
CRICKET = "tdc/AMBInsc_SG_CU_Crickets_Evening*"
CHAIN = L("tdc/CHAINMvmt_BS_CU_Chains_Rustling*#0.4,21,42.4,43", dur=1.0, hi=6000)
RAVEN = L("nps/yell-RavenBlackSandBasin#5,6.6,9.6", dur=1.2, lo=400)
ICE = L("tdc/ICEFric*#0.1,1.5,3.1,4.2", dur=.7)
SWARM = L("tdc/MOVEInsc*#0,2.5,5.6,8.5", dur=1.1, lo=120)
WAVE = "water/loop_water_02|sfx2/sfx100v2_loop_water_02|sfx2/sfx100v2_loop_water_03"

# leito: (gravação, dB, grave, agudo, tom)     esparso: (camada, vezes, dB, eco)
PLACES = {
    "forest": ([(TREES, 0, 90, 6000, 1), (DAWN, -5, 700, None, 1)], [(RAVEN, 2, -12, 0)]),
    "plains": ([(TREES, -2, 120, 3500, 1.12), (LAKE, -5, 300, None, 1), (CRICKET, -15, 2500, None, 1)], [(CROW, 3, -14, 0)]),
    "village": ([(TREES, -3, 120, 4500, 1), (DAWN, -10, 900, None, 1), ("tdc/AMBRest*", -13, 200, 1500, 1)], [(CREAK, 2, -14, 0), (CROW, 1, -16, 0)]),
    "desert": ([("wind/wind1", 0, 70, 3000, 1), (VENT, -7, 250, 4000, 1), (HOWLING, -16, 500, 3000, .8)], [(L(GUST, dur=2.5, pitch=.7, hi=2500, swell=True), 5, -9, 0)]),
    "snow": ([("wind/wind2", 0, 60, 2600, .9), (WHISTLE, -13, 400, 2600, .7), (TREES, -8, 200, 2500, .9)], [(HOWL, 2, -13, 0)]),
    "crater": ([(FIRE, 0, 50, 4500, .9), ("nps/yell-FountainPaintPot", -2, 50, 2500, .8), ("nps/yell-NorrisBlackGrowler", -12, 80, 1200, .7)], [(STONE, 5, -10, .1)]),
    "harbor": ([("wave", 0, 90, 5000, .8), ("wind/wind3", -9, 90, 1800, 1)], [(CREAK, 6, -7, 0), (RAVEN, 2, -15, 0)]),
    "lighthouse": ([("wave", 0, 60, 3000, .62), ("wind/wind4", -3, 70, 2200, .9), (WHISTLE, -15, 350, 2000, .6)], [(CREAK, 4, -9, .13), (DRIP, 7, -13, .17)]),
    "crypt": ([(CAVERN, -4, 45, 500, .7), (VENT, 0, 60, 900, .8)], [(DRIP, 8, -7, .21), (GROAN, 2, -13, .27), (CHAIN, 1, -17, .23)]),
    "cave": ([(CAVERN, 0, 45, 700, .85), ("wind/wind5", -4, 60, 700, .8)], [(DRIP, 22, -5, .19), (STONE, 2, -13, .24)]),
    "mine": ([("wind/wind5", 0, 50, 600, .7), (CAVERN, -5, 45, 500, .8)], [(DRIP, 9, -8, .16), (CREAK, 5, -7, .14), (STONE, 5, -8, .18)]),
    "roots": ([(TREES, -5, 60, 900, .7), (CAVERN, -2, 45, 700, .9), ("nps/yell-ChorusFrogs", -20, 900, 3500, .8)], [(DRIP, 14, -6, .15), (CREAK, 6, -7, .12)]),
    "fort": ([("wind/wind1", 0, 60, 1600, .85), (WHISTLE, -16, 350, 1800, .65)], [(L("tdc/CLOTHFlp*#6.8,32.8,55.8,68.4,77.4", dur=1.3), 9, -8, 0), (CREAK, 4, -9, .11), (CHAIN, 3, -13, .1), (CROW, 2, -16, .1)]),
    "tomb": ([(VENT, 0, 45, 500, .6), ("wind/wind2", -3, 60, 700, .7)], [(L("tdc/ROCKCrsh*#0,2.7,5,7.2", dur=1.0, hi=3500), 6, -9, .22), (GROAN, 2, -12, .3)]),
    "nest": ([("wind/wind5", 0, 50, 900, .75), ("tdc/ANMLInsc_SG_CU_Cicada_Long*", -17, 800, 4000, .5)], [(SWARM, 12, -4, .1), (L(CELERY, dur=.3), 6, -9, .14), (DRIP, 5, -10, .16)]),
    "glacier": ([("wind/wind4", 0, 50, 1500, .7), (WHISTLE, -11, 300, 2200, .5)], [(ICE, 9, -4, .23), (DRIP, 6, -11, .25), (L("tdc/ICEFric*#3.1", dur=1.2, pitch=.4), 4, -5, .28)]),
    "abyss": ([(CAVERN, 0, 40, 500, .5), (VENT, -4, 45, 600, .45)], [(GROAN, 5, -7, .33), (STONE, 5, -11, .27), (L("tdc/THUN_SG_CU_Lightning_Big*#8.8,14.7", dur=3, pitch=.6, hi=300, swell=True), 3, -5, 0)]),
}


def continuous(lib, name, low, high, tone, seconds, rng):
    """Leito estéreo. Gravação mono: cada lado toca um trecho diferente dela."""
    n = int(seconds * SR)
    if name == "wave":
        # Ondas: trechos de água que sobem, quebram e se afastam.
        out = np.zeros((n, 2))
        takes = [lib.read(k) for k, _ in lib.takes(WAVE)]
        at = -3.0
        while at < seconds:
            size = rng.uniform(4.5, 7)
            src = takes[rng.integers(len(takes))]
            src = pitch(np.tile(src, 1 + int(size * tone * SR * 1.2 / len(src))), tone)[:int(size * SR)]
            t = np.linspace(0, 1, len(src))
            src = src * np.where(t < .35, (t / .35) ** 2, ((1 - t) / .65) ** 1.5)
            pan = rng.uniform(-.6, .6)
            a = int(at * SR)
            i, j = max(0, a), min(n, a + len(src))
            if j > i:
                out[i:j] += src[i - a:j - a, None] * np.sqrt([1 - pan, 1 + pan]) * rng.uniform(.6, 1)
            at += rng.uniform(2.2, 3.8)
        return band(out, low, high)
    key = lib.takes(name)[0][0]
    x = lib.read(key, stereo=True)
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    edge = int(.25 * SR)
    x = x[edge:-edge]
    out = []
    for side in range(2):
        s = x[:, side]
        if tone != 1:
            s = pitch(s, tone)
        # Emenda curta quando a gravação é menor que o loop.
        join = min(2 * SR, len(s) // 4)
        ramp = np.sqrt(np.linspace(0, 1, join))
        whole = s
        while len(whole) < n * 2:
            whole = np.concatenate([whole[:-join], whole[-join:] * ramp[::-1] + s[:join] * ramp, s[join:]])
        start = int(len(s) * (.37 * side if np.allclose(x[:2000, 0], x[:2000, 1]) else 0)) % (len(whole) - n)
        out.append(whole[start:start + n])
    return band(np.stack(out, axis=1), low, high)


def power(x):
    return 10 * np.log10(max(loudness_long(x), 1e-12))


def loudness_long(x):
    from sound_kit import ear
    return float(np.mean([np.mean(ear(x[:, c]) ** 2) for c in range(x.shape[1])]))


def place(name, lib):
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    beds, sparse = PLACES[name]
    seconds = LOOP + SEAM
    out = np.zeros((seconds * SR, 2))
    for ref, gain, low, high, tone in beds:
        x = continuous(lib, ref, low, high, tone, seconds, rng)
        # Rajadas e estalos fortes não podem marcar a volta do loop.
        e = np.sqrt(np.convolve((x ** 2).mean(axis=1), np.ones(SR // 5) / (SR // 5), mode="same")) + 1e-9
        x = x * np.minimum(1, 2.0 * np.median(e) / e)[:, None]
        out += x * db(gain - power(x))
    out *= db(-power(out))
    for spec, count, gain, delay in sparse:
        slots = (np.arange(count) + rng.uniform(.1, .9, count)) * LOOP / count
        for i, at in enumerate(slots):
            x = cut(lib, dict(spec, gain=0, pitch=spec.get("pitch", 1) * rng.uniform(.9, 1.1)), int(rng.integers(50)))
            if delay:
                x = echo(x, delay, .42)
            pan = rng.uniform(-.85, .85)
            x = x[:, None] * np.sqrt([1 - pan, 1 + pan]) * db(gain + 9 + rng.uniform(-5, 0))
            # O que passa do fim continua no começo: o loop não corta ecos.
            pos = (int(at * SR) + np.arange(len(x))) % (LOOP * SR) + SEAM * SR // 2
            np.add.at(out, pos, x)
    n = SEAM * SR
    a = np.linspace(0, np.pi / 2, n)[:, None]
    out[:n] = out[:n] * np.sin(a) + out[-n:] * np.cos(a)
    out = out[:-n]
    out *= db(-21 - power(out))
    return np.stack([limit(out[:, c], .8) for c in range(2)], axis=1)


def event(name, k, lib):
    """Acontecimentos de 4 a 6 s que o jogo solta entre um silêncio e outro."""
    rng = np.random.default_rng(zlib.crc32(name.encode()) + k)
    out = np.zeros(int(7.5 * SR))

    def put(at, spec, gain=0.0, delay=0.0, take=None):
        x = cut(lib, dict(spec, gain=gain, pitch=spec.get("pitch", 1) * rng.uniform(.96, 1.04)), int(rng.integers(40)) if take is None else take)
        x = echo(x, delay, .45) if delay else x
        a = int(at * SR)
        x = x[:len(out) - a]
        out[a:a + len(x)] += x

    if name == "crowd":
        key = lib.takes("tdc/AMBRest*")[0][0]
        x = band(lib.read(key, 12 + k * 41, 5.5), 180, 2600)
        out[:len(x)] = fade(x, 1.2, 1.8)
    elif name == "forge":
        # Batidas de martelo com o ritmo de quem trabalha: forte, repique, forte.
        steel = L("tdc/METLImpt_BS_Metal_Clang_0[1345]*", dur=.9, decay=.25, lo=300)
        blow = L("tdc/TOOLHand*#1.8,8.3,15.6", dur=.2)
        at = .1
        for i in range(6 + k):
            soft = i % 3 == 2
            put(at, steel, -8 if soft else 0, take=k)
            put(at, blow, -9 if soft else -3)
            at += .34 if i % 3 == 1 else .68
    elif name == "horse":
        hoof = L("tdc/FEETHors_BS*#0.9,1.4,1.9,2.9,3.4,6.8,7.3", dur=.16, decay=.06, hi=3500)
        for i in range(11):
            put(.1 + i * .43 + (.05 if i % 2 else 0), hoof, -2 * (i % 2) - abs(i - 5) * 1.3)
        if k != 1:
            put(1.8, L("tdc/ANMLHors*#0,3.5", dur=1.2, pitch=1.15, hi=4000), -9)
    elif name == "timber":
        for i, at in enumerate((0, 1.7 + k * .3, 3.1)):
            put(at, CREAK, -3 * i)
    elif name == "chains":
        for i, at in enumerate((0, .8, 2.3 + k * .2)):
            put(at, CHAIN, -3 * i, .17)
    elif name == "drops":
        for i in range(5 + k):
            put(i * rng.uniform(.6, .85), DRIP, rng.uniform(-8, 0), .19)
    elif name == "bats":
        flap = L("tdc/WINGBird*#0.1,0.6,1.1", dur=.7)
        for i in range(5):
            put(i * .5, flap, -abs(i - 2) * 3, .12)
            put(i * .55 + .1, L("nps/redsquirrel*#2.3,4,7.9", dur=.25, pitch=1.7, lo=2000), -9 - abs(i - 2) * 3, .12)
    elif name == "groan":
        put(0, GROAN, 0, .31)
        put(1.9, CREAK, -9, .27)
    elif name == "fracture":
        put(0, STONE, 0, .21)
        put(.9 + k * .3, STONE, -6, .21)
        put(2.1, ICE, -7, .21)
    end = np.nonzero(np.abs(out) > np.abs(out).max() * .003)[0][-1]
    out = fade(out[:max(end, int(3.3 * SR))], .004, .4)
    out = limit(out * db(-18 - loudness(out)))
    # Um lado chega um pouco depois do outro: a distância aparece no fone.
    late = int(SR * (.006 + .003 * k))
    return np.stack([np.pad(out, (0, late)), .8 * np.pad(band(out, hi=6000, order=1), (late, 0))][::1 if k % 2 else -1], axis=1)


EVENTS = "crowd forge horse timber chains drops bats groan fracture".split()


def build(job):
    root, out, kind, name = job
    lib = Library(root)
    done = []
    for k in range(3 if kind == "events" else 1):
        x = event(name, k, lib) if kind == "events" else place(name, lib)
        path = Path(out) / kind / (f"{name}_{k}.ogg" if kind == "events" else name + ".ogg")
        path.parent.mkdir(parents=True, exist_ok=True)
        with sf.SoundFile(path, "w", SR, 2, format="OGG", subtype="VORBIS") as f:
            for i in range(0, len(x), 4096):
                f.write(x[i:i + 4096])
        done.append(f"{len(x) / SR:.1f}s pico {np.abs(x).max():.2f} volta {np.abs(x[0] - x[-1]).max():.3f}")
    return f"{kind}/{name}", done, sorted(lib.used)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("sources", type=Path)
    ap.add_argument("--only", default="*")
    ap.add_argument("--out", type=Path, default=OUT)
    ap.add_argument("--used", type=Path, help="grava em JSON as gravações que cada som usou")
    args = ap.parse_args()
    jobs = [("ambience", n) for n in PLACES] + [("events", n) for n in EVENTS]
    used = {}
    with ProcessPoolExecutor(5) as pool:
        for name, done, sources in pool.map(build, [(args.sources, args.out, k, n) for k, n in jobs if fnmatch.fnmatchcase(n, args.only)]):
            used[name] = sources
            print(name, *done, sep=" | ", flush=True)
    if args.used:
        args.used.write_text(json.dumps(used, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
