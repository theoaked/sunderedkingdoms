"""Recria as duas camadas dos impactos. Execute python tools/build_impacts.py."""
import numpy as np

from build_audio import env, mode, noise, osc, put, rand, save, t, thud


def build():
    x = t(.32)

    def burst(lo, hi, decay, attack=.0004):
        return noise(x, lo, hi) * env(x, attack, decay)

    def emit(name, wave, duration=.24):
        save("impact_" + name, wave[:len(t(duration))])

    def fragments(hz, count, spread, decay):
        # Fragmentos menores e mais fracos depois da primeira fratura.
        a = np.zeros_like(x)
        for at in sorted(rand(0, spread, count)):
            f = hz * rand(.65, 1.5)
            chip = mode(x, f, decay) + .55 * burst(f, f*3, .004)
            put(a, at, chip, rand(.6, 1.2) * np.exp(-at/spread))
        return a

    # Superfícies. O corpo do impacto fica abaixo do estalo da arma.
    emit("flesh", thud(x, 107, .036) + .55*burst(320, 1800, .021), .16)
    emit("hide", thud(x, 69, .058) + .44*burst(110, 520, .042))
    # O segundo choque oco atravessa a cauda do balanço da arma.
    bones = mode(x, 680, .018) + fragments(1140, 7, .108, .015)
    put(bones, .127, mode(x, 518, .023, (1, 1.83, 3.18, 5.42)), 1.35)
    put(bones, .158, mode(x, 913, .016), .94)
    put(bones, .206, mode(x, 734, .013), .56)
    emit("bone", bones, .32)
    emit("shell", burst(800, 5500, .013) + fragments(1720, 10, .065, .009), .17)
    emit("armor", mode(x, 491, .08, (1, 1.49, 2.81, 4.23, 6.3))
         + .7*mode(x, 1263, .053) + .55*burst(1200, 6900, .012), .32)
    emit("wood", mode(x, 243, .031) + .52*fragments(815, 12, .078, .008))
    emit("rock", thud(x, 60) + burst(120, 1120, .037) + .65*fragments(590, 9, .15, .018), .3)
    slime = burst(250, 1100, .05)
    for at in rand(.002, .128, 13):
        put(slime, at, osc(rand(280, 940)*(1+32*x))*env(x, .002, .012), .82)
    emit("slime", slime)
    emit("spirit", burst(550, 3100, .067, .008)
         + .65*osc(270+540*np.exp(-x/.065))*env(x, .005, .07), .32)

    # Armas. Diferentes tempos de contato, raspagem e vibração residual.
    emit("blade", burst(1600, 8200, .025) + .5*mode(x, 1931, .042)
         + .74*burst(590, 2500, .037, .009))
    emit("pierce", burst(2500, 9000, .009) + .75*mode(x, 1175, .014)
         + .58*burst(470, 1700, .019), .13)
    emit("chop", thud(x, 115, .032) + burst(670, 4050, .021) + .35*mode(x, 915, .029))
    emit("blunt", thud(x, 74) + .68*mode(x, 313, .04) + .68*burst(400, 3800, .012))
    emit("fist", thud(x, 144, .029) + .85*burst(210, 2050, .017), .15)
    emit("arrow", burst(1100, 6100, .011) + mode(x, 375, .023)
         + .65*osc(192+93*np.exp(-x/.032))*env(x, .011, .045))

    # Magia. Ataque imediato e cauda curta para não encobrir o próximo golpe.
    emit("fire", burst(90, 780, .056) + .37*fragments(1680, 16, .17, .004)
         + .38*burst(980, 5300, .036), .3)
    emit("ice", mode(x, 1720, .051) + fragments(2010, 11, .125, .032), .29)
    bolt = thud(x, 125, .025)
    for at in (0, .008, .023, .057, .072):
        put(bolt, at, burst(720, 8400, .006), 1.4-11*at)
    emit("lightning", bolt, .16)
    emit("arcane", osc(420+990*np.exp(-x/.019))*env(x, .001, .045)
         + .66*mode(x, 859, .067) + burst(700, 3800, .014), .29)
    emit("holy", mode(x, 784, .09, (1, 1.5, 2, 3.01)) + burst(940, 4800, .023), .32)
    emit("shadow", osc(78+310*np.exp(-x/.044))*env(x, .002, .063)
         + burst(170, 1770, .042), .31)
    emit("poison", burst(2900, 8200, .051) + .75*burst(390, 1400, .022)
         + .6*osc(730+3200*x)*env(x, .003, .024))
    emit("wind", burst(360, 2700, .047, .006) + .6*burst(1450, 6300, .015))
    emit("earth", thud(x, 53, .065) + .69*burst(200, 1600, .046)
         + .46*fragments(410, 7, .116, .012), .32)

    # Quarto ataque: ar comprimido, batida grave e ressonância curta.
    finish = burst(360, 3100, .036, .009)
    put(finish, .041, 1.5*thud(x, 82, .072) + .65*burst(1600, 6800, .014))
    put(finish, .046, mode(x, 634, .067, (1, 1.52, 2.78, 4.1)), .86)
    put(finish, .089, burst(140, 1020, .05), .52)
    save("combo_finish", finish, tail=.11)


if __name__ == "__main__":
    build()
