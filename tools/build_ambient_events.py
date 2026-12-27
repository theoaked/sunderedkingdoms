"""Gera os eventos estéreo independentes dos loops. Mesmas dependências de build_audio."""
import numpy as np
import soundfile as sf
from scipy import signal

from build_audio import OUT, SR, env, mode, noise, osc, put, rand, rng, room, t, thud


def crowd(a):
    # Grupos de sílabas sem texto. Filtra cada voz nas regiões dos formantes.
    vowels = [(700, 1200), (390, 1890), (450, 860), (530, 1570), (330, 2240)]
    for _ in range(24):
        pan, base = rand(-.9, .9), rand(98, 229)
        start = rand(0, 4)
        for _ in range(rng.integers(5, 14)):
            x = t(rand(.12, .31))
            hz = base * rand(.87, 1.17) * np.linspace(1, rand(.8, 1.2), len(x))
            buzz = sum(osc(hz*i)/i**.7 for i in range(1, 18)) + .1*noise(x, 450, 3100)
            v = .12*buzz
            for f in vowels[rng.integers(len(vowels))]:
                v += signal.lfilter(*signal.iirpeak(f, 4, SR), buzz)
            put(a, start, v*np.hanning(len(x))**.55, rand(.4, 1), pan)
            start += len(x)/SR + rand(-.05, .08)


def forge(a):
    x = t(1.45)
    for i, start in enumerate([.15, .77, 1.45, 2.6, 3.2]):
        clang = mode(x, 814+rand(-8, 8), .34, (1, 1.63, 2.72, 3.8, 6.23))
        hit = thud(x, 156) + 1.4*noise(x, 800, 6500)*env(x,.001,.012)
        put(a, start+rand(-.04,.04), clang+hit, .55 if i%2 else 1, -.43)
    y = t(1.4)
    put(a, 3.68, noise(y, 920, 5800)*env(y,.09,.38), .16, -.33)


def horse(a):
    for i in range(8):
        for offset, hz in [(0, 265), (.095, 370), (.34, 297), (.43, 330)]:
            x = t(.22)
            hoof = mode(x, hz*rand(.93,1.06), .032) + .75*thud(x, 98, .039)
            put(a, .14+i*.65+offset+rand(-.018,.018), hoof, rand(.6,1), i*.22-.8)
    x = t(1.1)
    snort = noise(x, 170, 1460)*(.55+.45*np.sin(114*x+26*x*x))
    put(a, 2.4, snort*env(x,.08,.3), .65, .15)


def bats(a):
    for _ in range(5):
        start = rand(.12, 1.9)
        for i in range(13):
            x = t(.115)
            flap = noise(x, 180, 1580)*np.hanning(len(x))**2
            put(a, start+.124*i, flap, rand(.25,.7), .84-.14*i)
            if rng.random() < .22:
                y = t(rand(.04,.12))
                chirp = osc(rand(4100,5900)*(.71+.52*np.exp(-y/.026)) + 140*np.sin(y*224))
                put(a, start+.125*i, chirp*np.hanning(len(y)), .33, .84-.14*i)


def drops(a):
    for start in [.18, rand(.52,1.13), rand(1.8,2.45), 2.61]:
        x = t(.57)
        bubble = osc(rand(430,920)*(1.89-.89*np.exp(-x/.019)))*env(x,.001,.046)
        splash = noise(x, 450, 4900)*env(x,.002,.06)
        put(a, start, bubble+.26*splash, rand(.5,1), rand(-.8,.8))


def groan(a):
    x = t(4.5)
    f = rand(104,168)*(1+.14*np.sin(1.2*x)+.013*np.sin(27*x))+noise(x,4,16)*2
    breath = noise(x, 100, 830)*(.4+.15*np.sin(5*x))
    v = osc(f)+.43*osc(2.06*f)+.23*osc(3.71*f)+breath
    put(a,.1,v*np.hanning(len(x))**2,.8,.42)


def fracture(a):
    for i in range(16):
        x = t(.66)
        crack = mode(x, rand(390,1630), .094)+thud(x, rand(70,190))
        put(a, .21+rand(0,1)**2*2.8, crack, rand(.21,1), rand(-.92,.92))


def chains(a):
    for start in [.2, .71, 2.3]:
        for _ in range(8):
            x = t(.6)
            link = mode(x,rand(780,1640),.088,(1,1.47,2.71,3.63))
            put(a,start+rand(0,.34),link,rand(.2,1),-.4)


def timber(a):
    for start in [.2, 1.52, 2.35]:
        x = t(rand(.64,1.22))
        f = rand(180,370)+38*np.sin(5*x)+noise(x,6,38)*13
        creak = (osc(f)+.51*osc(2.72*f))*(1+.4*noise(x,20,84))
        put(a,start,creak*np.hanning(len(x)),.44,.5)
        put(a,start,thud(x,117),1,.5)


def render(source, duration, tail, variant):
    a = np.zeros((round(duration*SR), 2))
    source(a)
    a *= signal.windows.tukey(len(a), .32 if source in (crowd,horse) else .04)[:,None]
    if variant:
        a = a[:,::-1]
    # Reflexões nas paredes opostas antes da cauda difusa.
    if tail > 1:
        for delay, gain in [(.118,.32),(.283,.17),(.46,.09)]:
            n = round(SR*delay)
            a[n:] += gain*a[:-n,::-1]
    a = np.column_stack([room(side, tail) for side in a.T])
    rms = max(np.sqrt(np.mean(win**2)) for win in np.array_split(a, len(a)//3200))
    a *= min(.74/np.max(abs(a)), .18/rms)
    sf.write(folder/f"{source.__name__}_{variant}.ogg", a, SR, subtype="VORBIS")


if __name__ == "__main__":
    folder = OUT/"events"
    folder.mkdir(exist_ok=True)
    for spec in [(crowd,7,.52),(horse,5.4,.45),(forge,5.2,.74),(timber,4,.88),
                 (drops,3.5,2.3),(bats,4,1.6),(groan,5,2.8),(chains,3.4,2),(fracture,4,2)]:
        for variant in range(2):
            render(*spec, variant)
