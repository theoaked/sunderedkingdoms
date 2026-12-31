"""Monta os efeitos do jogo a partir de gravações reais (CC0 e domínio público).

    python tools/build_sounds.py <pasta das gravações> [--only impact_*] [--out pasta]

As fontes e onde baixá-las estão em assets/audio/SOURCES.md. Cada som tem várias
tomadas: nome.wav, nome_v2.wav, nome_v3.wav... O jogo sorteia sem repetir a última.
Requer numpy, scipy e soundfile. Depois, importe pelo Godot.
"""
import argparse
import fnmatch
import json
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import soundfile as sf

from sound_kit import SR, Library, layer as L, loudness, mix

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/audio/fx"
SOUNDS = {}


def S(name, takes, *layers, level=-17.0):
    SOUNDS[name] = (takes, layers, level)


# Conjuntos usados em mais de um som.
PUNCH = "punches/hit01*|punches/hit04*|punches/hit05*|punches/hit10*|punches/hit14*|punches/hit31*"
BODY = "punches/hit07*|punches/hit21*|punches/hit33*|punches/hit20*|punches/hit35*"
SMACK = "tdc/FGHTImpt_BS_CU_Smacks_41#27.1,48.7,49.8,55.6,67.3,57.4"
DRUM = "tdc/MUSCPerc_SG_CU_Bass_Drum*#30.3,51,58,76.4,63.4"
LOW_SWISH = "tdc/SWSH_BS_CU_Swishes_Big*#0,1.3,6.2,7.5,8.7,12.5"
STICK = "tdc/SWSH_BS_CU_Stick*#0,1.1,2.5,3.5"
AIR = "swishes/swish-1|swishes/swish-3|swishes/swish-5|swishes/swish-7|swishes/swish-9"
SHORT_AIR = "swishes/swish-10|swishes/swish-11|swishes/swish-12|swishes/swish-13"
CLASH = "tdc/WEAPSwrd_SG_CU_Swords_Fighting*#24.1,39.3,61.7,108.8,146.4"
SHING = "tdc/WEAPSwrd_SG_Sword_Hits_Scrapes*#32,45.7,48.8,51,74.4"
SLICE = "kenneyrpg/knifeSlice|kenneyrpg/knifeSlice2"
CRUNCH = "tdc/GOREBone_SG_CU_Breaking*#1.6,4.5,21.7,26,35.1"
CELERY = "tdc/GOREBone_BS_MCU*#0.1,2.4,9.9,28.8"
BONES = "tdc/CREAHmn_BS*#4.3,6.2,8.1,81.5,85.7,40.7,29.6"
CLANG = "tdc/METLImpt_BS_Metal_Clang_01*|tdc/METLImpt_BS_Metal_Clang_03*|tdc/METLImpt_BS_Metal_Clang_04*"
CHIMES = "tdc/MUSCChim_BS*#103.8,141.2,0,97.7,38.9"
BIG_CHIMES = "tdc/MUSCChim_TS_CU_Wind_Chimes_Large*#7.4,0.9,3.4,16.9"
DING = "tdc/MUSCPerc_BS_CU_Finger*#26.5,20.1,41.1,31.2"
VASE = "tdc/GLASImpt*#60.9,57.2,62.9,55.4,50.1"
CYMBAL = "tdc/MUSCPerc_BS_CU_Hand_Cymbal*#0,19.2,3.6,73.1"
GHOST = "tdc/CREAEthr*#7.1,11.3,16.2,12.7"
DEATH_WHISTLE = "tdc/WHSTMech_BS_CU_Aztec*#57.3,63.5,70.9,75.1,3.3"
WHISPER = "tdc/VOXWhsp*#16,31.4,37.3,46.7"
BEAR = "nps/yell-YELLGrizzlyBearVocal*#33,54.5,64.5,79.9,89.1"
DOG = "tdc/ANMLDog_SG_CU_Aggresive*#1.8,8,33.9,18,38.5"
HISS = "tdc/ANMLRept_BS_Snake_Hiss*#14.3,1.6,19.6,26.9"
STONES = "rpg80/stones_01|rpg80/stones_02|rpg80/stones_04"
ROCKFALL = "breaking/bfh1_rock_falling_0[1-5]"
ROCKBREAK = "breaking/bfh1_rock_breaking_0*"
GLASS = "breaking/bfh1_glass_breaking_0*"
CRACKLE = "tdc/FRWKRec_SG_CU_Fireworks_Sizzle*#1.1,4.2,6.3,2.2,5.1"
GUST = "tdc/WINDDsgn_BS_CU_Gusts*#0.5,6.5,12.7,24.4"
WOODHIT = "woodmetal/wood_hit_05|woodmetal/wood_hit_07|woodmetal/wood_hit_08|woodmetal/wood_hit_09"


def interface():
    # Couro, papel, madeira e moeda: o menu soa como os objetos do mundo.
    S("focus", 3, L("rpg80/wood_01|rpg80/wood_02|rpg80/item_wood_02", dur=.09, hi=6500), level=-24)
    S("accept", 3, L("kenneyrpg/bookClose|kenneyrpg/bookPlace1|kenneyrpg/bookPlace3", dur=.2),
      L("kenneyrpg/metalLatch", -9, dur=.12, hi=7000), level=-20)
    S("back", 3, L("kenneyrpg/bookPlace2|kenneyrpg/bookPlace3|kenneyrpg/dropLeather", dur=.24, pitch=.92), level=-21)
    S("page", 3, L("kenneyrpg/bookFlip2|kenneyrpg/bookFlip3|kenneyrpg/bookFlip2", dur=.4, pitch=.92), level=-21)
    S("bag", 4, L("kenneyrpg/handleSmallLeather|kenneyrpg/handleSmallLeather2|kenneyrpg/dropLeather|kenneyrpg/cloth4", dur=.4),
      L("rpgpack/cloth*", -7, dur=.35), level=-19)
    S("equip", 4, L("kenneyrpg/beltHandle1|kenneyrpg/beltHandle2|rpgpack/chainmail1|rpgpack/armor-light", dur=.55),
      L("kenneyrpg/dropLeather|rpgpack/cloth-heavy", -3, dur=.3), L("rpgpack/metal-small*", -9, dur=.3, at=.06), level=-18)
    S("coin", 4, L("kenneyrpg/handleCoins2|rpg80/item_coins_01|rpg80/item_coins_03|rpgpack/coin3", dur=.5),
      L("rpgpack/coin|rpgpack/coin2", -10, dur=.45, at=.04), level=-19)
    S("chest", 2, L("sfx1/wooded_box_open", dur=.4), L("woodmetal/lock_open_01|sfx2/sfx100v2_lock_open_01", -4, dur=.5),
      L("kenneyrpg/creak2|kenneyrpg/creak1", -5, dur=.7, at=.14), L("rpg80/item_coins_02|kenneyrpg/handleCoins", -9, dur=.6, at=.5))
    S("potion", 3, L("sfx1/plop_01|sfx1/plop_02", dur=.2), L("rpgpack/bottle", -8, dur=.3),
      L("tdc/WATRBubl_SG_Bubble_Glugs_Multiple_Short_02*#1.6,6.1,9.3", 0, dur=.6, at=.13))
    S("reward", 2, L("tdc/MUSCTnprc_BS_CU_Steel_Tongue_Drum_Notes_Random*#2.5,8.9", 2, dur=1.2, pitch=1.26), L(DING, -7, dur=.9, pitch=.75), L("kenneyrpg/handleCoins", -5, dur=.8, at=.05), L(CHIMES, -9, dur=1.2, at=.1, pitch=.6), level=-18)
    drum = "tdc/MUSCTnprc_BS_CU_Steel_Tongue_Drum_Notes_Loud*"
    S("level", 1, L(DRUM, dur=.8), L(drum + "#2.8", 0, dur=1.6), L(drum + "#2.8", 0, dur=1.6, at=.15, pitch=1.26),
      L(drum + "#2.8", 1, dur=1.8, at=.3, pitch=1.5), L(CYMBAL, -9, dur=1.8, at=.3, lo=300), L(CHIMES, -9, dur=1.5, at=.4, pitch=.6))
    S("whistle", 1, L("tdc2/whistle_a", dur=.4, swell=True), L("tdc2/whistle_a", 0, dur=.42, at=.42, pitch=1.08, swell=True), level=-19)
    S("recall", 1, L("tdc/MUSCTnprc_BS_CU_Steel_Tongue_Drum_Notes_Soft*#4.6", dur=1.4), L(CHIMES, -10, dur=1.3, at=.1, pitch=.6), level=-20)


def swings():
    # O balanço é só ar e peso. O aço e o corpo ficam para o acerto.
    S("swing", 5, L(STICK, dur=.26, swell=True, pitch=1.08), L(AIR, -4, dur=.2, swell=True), level=-19)
    S("swing_light", 5, L(SHORT_AIR, dur=.14, swell=True), L(STICK, -5, dur=.17, pitch=1.45, swell=True), level=-20)
    S("heavy", 6, L(LOW_SWISH, dur=.4, swell=True, pitch=.88), L("rpgpack/cloth-heavy|rpgpack/cloth", -9, dur=.3), level=-18)
    S("fist", 5, L(SHORT_AIR, dur=.14, swell=True, pitch=.8), L("armorsteps/step_cloth*", -7, dur=.18), level=-21)
    S("combo_finish", 4, L(LOW_SWISH, dur=.42, swell=True), L(SHING, -8, dur=.5, lo=900), L(AIR, -4, dur=.2, swell=True), level=-17)
    # Aviso do golpe pesado do inimigo: grave e couro esticando, diferente de todo ataque.
    S("windup", 3, L(DRUM, dur=.35), L("woodmetal/wood_hit_08|woodmetal/wood_hit_05", -3, dur=.2, pitch=.8), L(LOW_SWISH, -1, dur=.6, pitch=.55, swell=True), L("kenneyrpg/creak3|kenneyrpg/creak1", -9, dur=.45, pitch=.7), level=-15.5)
    S("dodge", 4, L("rpgpack/cloth|rpgpack/cloth-heavy|kenneyrpg/cloth4|kenneyrpg/cloth2", dur=.35), L(STICK, -2, dur=.24, swell=True), level=-19)
    # Esquiva perfeita: o tempo prende a respiração e o metal canta.
    S("perfect", 3, L(DING, dur=1.3, pitch=.8), L(SHING, -7, dur=.5, lo=1500), L(LOW_SWISH, -5, dur=.4, swell=True), L(DRUM, -5, dur=.3), level=-16)


def impacts():
    n = 5
    # Do que o alvo é feito.
    S("impact_flesh", n, L(PUNCH, dur=.24, decay=.09), L(CRUNCH, -10, dur=.16, lo=500))
    S("impact_hide", n, L(BODY, dur=.26, decay=.1), L("rpgpack/cloth-heavy|kenneyrpg/cloth4", -8, dur=.18), L(SMACK, -10, dur=.1))
    S("impact_bone", n, L(BONES, dur=.24, decay=.07), L("woodmetal/wood_cracking_0*", -5, dur=.2), L("rpgpack/wood-small", -8, dur=.2, pitch=.9))
    S("impact_shell", n, L(CELERY, dur=.2), L("woodmetal/wood_cracking_0*", -4, dur=.2, skip=1), L(BODY, -7, dur=.15, decay=.06))
    S("impact_armor", n, L("woodmetal/metal_hit_01|woodmetal/metal_hit_03|breaking/bfh1_metal_hit_02|breaking/bfh1_metal_hit_04|breaking/bfh1_metal_hit_06", dur=.38, decay=.16),
      L("rpgpack/chainmail1|rpgpack/chainmail2", -8, dur=.25), L(BODY, -4, dur=.18, decay=.07))
    S("impact_wood", n, L("woodmetal/wood_hit_01|woodmetal/wood_hit_03|woodmetal/wood_hit_04|woodmetal/wood_hit_06|kenneyrpg/chop", dur=.28),
      L("woodmetal/wood_breaking_0*|breaking/bfh1_wood_breaking_0*", -8, dur=.25))
    S("impact_rock", n, L("rpg80/item_stone_02|rpg80/item_stone_04|breaking/bfh1_rock_falling_04|rpg80/stones_04|breaking/bfh1_rock_falling_08", dur=.32),
      L("crea2/stomp_01|breaking/bfh1_hit_02|breaking/bfh1_hit_07", -3, dur=.2, decay=.08))
    S("impact_slime", n, L("water/slime_04|water/slime_09|water/slime_10|water/slime_13|water/slime_15", dur=.34), L("mud/mud_04|mud/mud_08|mud/mud_13", -4, dur=.24))
    S("impact_spirit", n, L(GUST, dur=.34, pitch=.8, decay=.14), L(GHOST, -7, dur=.3, pitch=1.3, decay=.12), L(BODY, -6, dur=.14, decay=.05))
    # Com o que ele foi atingido.
    S("impact_blade", n, L(SLICE, dur=.3, decay=.12), L(CLASH, -5, dur=.24, lo=1400, decay=.08), L(PUNCH, -5, dur=.16, decay=.06, lo=110, skip=2))
    S("impact_pierce", n, L(SLICE, dur=.16, pitch=1.25, decay=.06), L(CRUNCH, -4, dur=.12, lo=300, skip=2), L(PUNCH, -4, dur=.12, decay=.05, skip=1))
    S("impact_chop", n, L("kenneyrpg/chop", dur=.24), L(CRUNCH, -3, dur=.22, skip=1), L(BODY, -2, dur=.2, decay=.08, skip=1))
    S("impact_blunt", n, L(BODY, dur=.28, decay=.11, skip=2), L("breaking/bfh1_hit_02|breaking/bfh1_hit_07|sfx1/slam_02", -2, dur=.25), L(PUNCH, -1, dur=.2, decay=.08, lo=300), L(CRUNCH, -6, dur=.16, skip=3))
    S("impact_fist", n, L(SMACK, dur=.12), L(PUNCH, -1, dur=.18, decay=.07, skip=3))
    S("impact_arrow", n, L(WOODHIT, dur=.2), L(SMACK, -3, dur=.09, skip=2), L(CRUNCH, -8, dur=.1, skip=1))
    S("impact_fire", n, L("rpg80/spell_fire_07|tdc/MAGPoof_SG_CU_Fire*", dur=.4, decay=.18), L("nps/yell-YELLMapleFire20160814T08ms#5.6,51.4", -6, dur=.35, lo=500, decay=.14))
    S("impact_ice", n, L("breaking/bfh1_glass_hit_0*|breaking/bfh1_glass_breaking_02|breaking/bfh1_glass_breaking_05", dur=.32), L("tdc/ICEBrk*#0,1.4", -3, dur=.25), L(BODY, -6, dur=.12, decay=.05))
    S("impact_lightning", n, L("tdc/THUN_SG_CU_Lightning_Strike*#0,0.8", -3, dur=.32, lo=220, decay=.1), L(SMACK, -2, dur=.09), L(CRACKLE, 0, dur=.3, decay=.1))
    S("impact_wind", n, L(LOW_SWISH, dur=.24, swell=True, pitch=1.2), L(PUNCH, -4, dur=.14, decay=.05))
    S("impact_earth", n, L(ROCKFALL, dur=.36, decay=.18), L(DRUM, -2, dur=.26, decay=.1))
    S("impact_poison", n, L("water/slime_0[1-8]", dur=.3), L("tdc/ANMLRept_BS_Snake_Strike*#0", -6, dur=.2))
    S("impact_shadow", n, L(DRUM, dur=.3, decay=.12, pitch=.8), L(WHISPER, -6, dur=.3, lo=700), L(GHOST, -8, dur=.3, pitch=.6, decay=.14))
    S("impact_holy", n, L(DING, dur=.45, decay=.2), L(PUNCH, -2, dur=.14, decay=.05))
    S("impact_arcane", n, L(VASE, dur=.38, decay=.16), L(PUNCH, -3, dur=.13, decay=.05), L(STICK, -7, dur=.15, pitch=1.4))
    # Camadas que recompensam: peso, crítico e golpe final.
    S("impact_weight", 4, L(DRUM, dur=.32, decay=.13), L(BODY, -1, dur=.24, decay=.1), L(PUNCH, -1, dur=.2, decay=.08, lo=350), level=-16)
    S("impact_crit", 5, L(SMACK, dur=.12, pitch=.85), L(SHING, -5, dur=.5, lo=1200), L(DRUM, -2, dur=.3, decay=.12), L(CELERY, -4, dur=.14), level=-15.5)
    S("impact_kill", 5, L(CRUNCH, dur=.4), L(BODY, 0, dur=.28, decay=.12), L(DRUM, -3, dur=.34, decay=.14), level=-16)


def casts():
    S("cast_steel", 5, L("rpg80/blade_0*|rpgpack/sword-unsheathe2|rpgpack/sword-unsheathe5", dur=.34), level=-19)
    S("cast_string", 4, L(SMACK, dur=.07, lo=400, hi=5200), L(WOODHIT, -2, dur=.12, pitch=1.3), level=-19)
    S("cast_flame", 4, L("rpg80/spell_fire_01|rpg80/spell_fire_02|rpg80/spell_fire_06", dur=.5, decay=.2), L("tdc/FIREIgn*#0", -8, dur=.3), level=-19)
    S("cast_crystal", 4, L(VASE, dur=.6, pitch=1.35), L(CHIMES, -8, dur=.6, pitch=.6), level=-20)
    S("cast_bolt", 3, L("tdc/THUN_SG_CU_Lightning_Strike*#0|tdc/THUN_SG_CU_Thunder_Crash*#0.1|tdc/THUN_SG_CU_Thunderclap*#0.2", dur=.4, lo=400, decay=.14), L(CRACKLE, 1, dur=.32, decay=.12), level=-19)
    S("cast_stone", 4, L(STONES, dur=.42), level=-20)
    S("cast_grace", 4, L(CHIMES, dur=1.0, pitch=.6), L(DING, -7, dur=.8, pitch=.75), level=-20)
    S("cast_void", 4, L(GHOST, dur=.6, pitch=.55, decay=.3), L(WHISPER, -6, dur=.5, lo=600), level=-20)


def spells():
    S("arcane", 4, L(VASE, dur=.9, pitch=.75), L(LOW_SWISH, -1, dur=.35, swell=True), L(BIG_CHIMES, -8, dur=1.0, at=.05), L(CYMBAL, -11, dur=.5, at=.03, rev=True, lo=800))
    S("fire", 4, L("rpg80/spell_fire_01|rpg80/spell_fire_02|rpg80/spell_fire_06|rpg80/spell_fire_04", dur=1.2), L("tdc/MAGPoof_SG_CU_Fire*", -3, dur=.5), L("nps/yell-YELLMapleFire20160814T08ms#51", -11, dur=1.0, lo=500))
    S("ice", 4, L(GLASS, dur=.8, pitch=.85), L("tdc/ICEBrk*#0,1.4", 0, dur=.5), L("tdc/MUSCChim_TS_CU_Wind_Chimes_Ceramic*#9.5,26.5,36.1,98.5", -8, dur=1.0, at=.04), L(GUST, -10, dur=.7, pitch=1.2))
    S("lightning", 4, L("tdc/THUN_SG_CU_Lightning_Strike*#0.8|tdc/THUN_SG_CU_Thunder_Crash*#0.1|tdc/THUN_SG_CU_Thunderclap*#0.2|tdc/THUN_SG_CU_Thunder_Sharp*#1.5", dur=1.7, lo=60),
      L(CRACKLE, -1, dur=.55, decay=.18), L(SMACK, -4, dur=.08, lo=1200))
    S("wind", 4, L(LOW_SWISH, dur=.45, swell=True), L(GUST, -4, dur=1.0, pitch=.7, hi=4500), L("tdc/CLOTHFlp*#6.8,16.7,32.8,60.3", -10, dur=.4))
    S("heal", 3, L("tdc/MUSCTnprc_BS_CU_Steel_Tongue_Drum_Notes_Random*#2.5,8.9,19.3", dur=1.5), L(CHIMES, -6, dur=1.5, at=.08, pitch=.6), L(GUST, -14, dur=1.0, pitch=.8, hi=3000))
    S("ward", 3, L("tdc/METLImpt_BS_Metal_Clang_Dull*", dur=1.3, pitch=.8), L(BIG_CHIMES, -6, dur=1.3, at=.03), L(DRUM, -4, dur=.4))
    S("earth", 4, L(ROCKBREAK, dur=1.1, pitch=.85), L(DRUM, -1, dur=.45), L(ROCKFALL, -5, dur=.9, at=.16), L("tdc/THUN_SG_CU_Lightning_Big*#0.1", -8, dur=1.2, hi=300))
    S("meteor", 3, L("tdc/THUN_SG_CU_Lightning_Big*#0.1", dur=1.9), L(ROCKBREAK, -1, dur=1.0, pitch=.75), L("rpg80/spell_fire_05|rpg80/spell_fire_03", -4, dur=1.4), L(DRUM, 0, dur=.5, pitch=.8), level=-15.5)
    S("shadow", 4, L(GHOST, dur=1.2, pitch=.5), L(WHISPER, -5, dur=.8, lo=500), L(DRUM, -5, dur=.4, pitch=.75), L(CYMBAL, -12, dur=.7, rev=True, pitch=.6))
    S("curse", 4, L(WHISPER, dur=.9, lo=300, pitch=.8), L(BONES, -5, dur=.6), L(GHOST, -5, dur=1.1, pitch=.45), L(DRUM, -5, dur=.4, pitch=.8))
    S("poison", 4, L(HISS, dur=.9, swell=True), L("tdc/WATRBubl_SG_CU_Large_Cauldron_Bubbling*#23.4,31.9,42.5,43.1", 1, dur=.8), L("water/slime_1[0-3]", -4, dur=.5))
    S("portal", 2, L("tdc/BELLGong*#7.1,38.9", dur=2.0, pitch=.42), L(GUST, -5, dur=1.8, pitch=.5), L(BIG_CHIMES, -8, dur=1.8, at=.1), L(CYMBAL, -9, dur=.8, rev=True, pitch=.7))
    S("roar", 3, L(BEAR, dur=2.0, pitch=.74), L("crea2/roar_04|crea2/roar_05|crea2/roar_06", -3, dur=1.2, pitch=.8), level=-16)
    S("beast", 4, L(DOG, dur=1.0, pitch=.72), L(BEAR, -5, dur=.9, pitch=.95, skip=1))
    S("metal", 3, L(CLANG, dur=.9, decay=.35), L("tdc/METLImpt_SG_CU_Sledgehammer*#8,14.3,20.4", -5, dur=.5), L(BODY, -5, dur=.2, decay=.08))


def bow(k=0):
    # Não achei arco em domínio público: corda e lâmina são um tapa seco e madeira.
    return (L(SMACK, dur=.08, lo=350, hi=4800, skip=k), L(WOODHIT, -1, dur=.14, pitch=1.2, skip=k), L(SHORT_AIR, -4, dur=.14, at=.018, swell=True, skip=k))


def world():
    S("bow", 4, *bow(), level=-18)
    S("volley", 3, *[dict(s, at=s.get("at", 0) + i * .075, gain=s["gain"] - i * 1.5) for i in range(4) for s in bow(i)], level=-17)
    S("burst", 4, L("breaking/bfh1_glass_hit_0*", dur=.4), L(BODY, 0, dur=.24, decay=.1), L(LOW_SWISH, -5, dur=.3))
    S("shaft", 4, L("woodmetal/wood_hit_01|woodmetal/wood_hit_04|woodmetal/wood_hit_06|woodmetal/wood_hit_02", dur=.3), L(WOODHIT, -3, dur=.2))
    S("embers", 4, L("rpg80/spell_fire_05|rpg80/spell_fire_07", dur=.9), L("tdc/MAGPoof_SG_CU_Fire*|sfx1/explosion", 0, dur=.5), L(DRUM, -3, dur=.35))
    S("shatter", 5, L(GLASS, dur=.7), L("tdc/ICEBrk*#0,1.4", -2, dur=.45), L(BODY, -7, dur=.15, decay=.06))
    S("fall", 4, L("tdc/FGHTBf_SG_CU_Bodyfall_On_Grass*|breaking/bfh1_hit_02|sfx1/slam_02", dur=.5), L(BODY, 0, dur=.3, decay=.12), L("rpgpack/armor-light|rpgpack/cloth-heavy", -6, dur=.35, at=.05))
    S("hit", 4, L(PUNCH, dur=.3, decay=.12), L(SMACK, -5, dur=.1))
    # Dano no jogador: abafado e perto, para não se confundir com o golpe que ele dá.
    S("hurt", 5, L(BODY, dur=.36, decay=.15, pitch=.9), L(PUNCH, -3, dur=.2, lo=300, hi=3500, decay=.08), L("armorsteps/step_metal*|rpgpack/armor-light", -6, dur=.25), L("tdc/CLOTHImpt*#0,25.3,40.6,47.6", -3, dur=.3, lo=80), level=-15.5)
    S("death", 1, L(DRUM, dur=.9, pitch=.7), L("sfx1/slam_02", -2, dur=.6), L("rpgpack/chainmail2", -9, dur=.6, at=.22), L("tdc/BELLGong*#38.9", -3, dur=2.6, pitch=.33, at=.05), level=-16)


def creatures():
    def V(name, alert, death, takes=3, level=-17.0):
        S("enemy/" + name, takes, *alert, level=level)
        S("enemy/" + name + "_down", takes, *death, level=level)

    squirrel = "nps/uintagroundsquirrel*#3,13,4.2"
    V("rat", [L(squirrel, dur=.3, pitch=.62, lo=700)], [L(squirrel, dur=.42, pitch=.48, lo=500), L("woodmetal/wood_squeak_0*", -6, dur=.25, pitch=1.5)], level=-20)
    flap = "tdc/WINGBird_BS_MCU_Pigeon_Flap_Away*#0.1,0.6,1.1"
    V("bat", [L("nps/redsquirrel*#2.3,7.9,4", dur=.32, pitch=1.6, lo=1500), L(flap, -2, dur=.4)], [L("nps/redsquirrel*#7.9,2.3", dur=.34, pitch=1.2, lo=1000), L(flap, 0, dur=.5, pitch=.85)], level=-19)
    V("spider", [L("tdc/ANMLRept_BS_Snake_Strike*#0", dur=.3, pitch=1.15), L("tdc/FEETAnml*#0,1.2,3", -2, dur=.4)], [L(HISS, -3, dur=.5, pitch=.75, hi=7000, decay=.2), L(CELERY, -1, dur=.25)], level=-18)
    V("scorpion", [L(CELERY, dur=.2, pitch=1.2), L("tdc/FEETAnml*#0.6,1.8,3.2", 0, dur=.42, pitch=.8), L(HISS, -9, dur=.4)], [L(CELERY, dur=.3, pitch=.85, skip=1), L("woodmetal/wood_cracking_0*", -1, dur=.3), L(HISS, -9, dur=.5, pitch=.6, hi=6000)], level=-18)
    V("slime", [L("water/slime_0[1-9]", dur=.5), L("water/bubble_0*", -4, dur=.4)], [L("water/slime_1*", dur=.6, pitch=.8), L("water/splash_02|water/splash_08|water/splash_12", -4, dur=.6)], 4)
    V("wolf", [L(DOG, dur=.7, pitch=.86)], [L("nps/yell-Coyotes#16.6,27.6,39.3", dur=.55, pitch=.86, lo=250), L(BODY, -6, dur=.2, decay=.08)], 4)
    S("enemy/howl", 3, L("nps/yell-YELLWolves20160111T20ms2#21.7,47.8|nps/yell-YELLWolvesDec252013#50", dur=2.6, lo=260, hi=3200, swell=True), level=-19)
    bison = "nps/yell-YELLMM8K2005914Bison#1,4.9|nps/YELL-BisonRut*#7.7"
    V("boar", [L(bison, dur=.5, pitch=1.4), L("tdc/ANMLFarm*#1,2.4,5.3", -3, dur=.4, pitch=.85)], [L(bison, dur=.7, pitch=1.15), L("tdc/ANMLFarm*#3.2,4.3,2.4", 0, dur=.4, pitch=1.25)])
    V("goblin", [L("rpgpack/mnstr1|rpgpack/mnstr4|rpgpack/mnstr10|rpgpack/mnstr12", dur=.55, pitch=1.3)], [L("rpgpack/mnstr5|rpgpack/mnstr11|rpgpack/mnstr9", dur=.7, pitch=1.2)], 4)
    V("raider", [L("tdc/VOXEfrt*#0,1.4,15.8,34.8,42.6", dur=.5, pitch=.95, lo=90)], [L("voice/humanDeath1|voice/humanDeath2|voice/humanYell2", dur=.8)], 4, -18)
    V("orc", [L("rpgpack/ogre1|rpgpack/ogre2|rpgpack/ogre3|rpgpack/ogre4", dur=.6)], [L("rpgpack/giant1|rpgpack/giant3|rpgpack/ogre5", dur=.7, pitch=.92)], 4)
    V("giant", [L("rpgpack/giant2|rpgpack/giant4|rpgpack/giant5|rpgpack/giant1", dur=1.0, pitch=.72)], [L("crea2/roar_04|crea2/roar_05|crea2/roar_06", dur=1.3, pitch=.8), L("rpgpack/giant2", -4, dur=1.2, pitch=.6)])
    ship = "tdc/WOODFric_BS_CU_Ship*#12,29.8,55.1,63.5"
    V("tree", [L(ship, dur=.9, pitch=.7), L("tdc/WOODBrk_BS_CU_Twig*#3.4,6.8", -7, dur=.3)], [L(ship, dur=1.0, pitch=.5), L("woodmetal/wood_breaking_0*|breaking/bfh1_wood_breaking_03", 0, dur=.6, pitch=.75), L("tdc/WOODBrk_BS_CU_Branch*#1.1,4.7", -4, dur=.5, at=.12)])
    V("mummy", [L("voice/zombieYell1|voice/zombieYell4|voice/zombieYell5|voice/zombieYell10", dur=.8, pitch=.78)], [L("voice/zombieDeath*", dur=1.1, pitch=.76)], 4)
    V("wraith", [L("rpgpack/shade1|rpgpack/shade4|rpgpack/shade6", dur=1.1), L(DEATH_WHISTLE, -9, dur=1.0, pitch=.8)], [L("rpgpack/shade8|rpgpack/shade9|rpgpack/shade11", dur=1.4), L(DEATH_WHISTLE, -5, dur=1.3, pitch=.62)], level=-18)
    V("void", [L("rpgpack/shade12|rpgpack/shade13|rpgpack/shade7", dur=1.5, pitch=.6), L(BEAR, -6, dur=1.2, pitch=.45)], [L("rpgpack/shade8|rpgpack/shade9|rpgpack/shade13", dur=2.0, pitch=.5), L(DRUM, -3, dur=.6, pitch=.6), L(GHOST, -5, dur=1.6, pitch=.4)])
    V("dragon", [L(BEAR, dur=1.6, pitch=.56), L("crea2/roar_05|crea2/roar_06", -5, dur=1.2, pitch=.6), L(HISS, -12, dur=1.0, pitch=.6)], [L(BEAR, dur=2.2, pitch=.45, skip=2), L("crea2/roar_04", -3, dur=1.6, pitch=.5), L(DRUM, -4, dur=.6, pitch=.7)], level=-16)
    V("bones", [L(BONES, dur=.45), L("tdc/CREAHmn_BS*#9.7", -7, dur=.6)], [L("tdc/CREAHmn_BS*#9.7,204,8.1", dur=.95), L("woodmetal/wood_falling_0*", -4, dur=.6, pitch=1.2), L("woodmetal/wood_cracking_0*", -4, dur=.2)], 4)
    V("rock", [L("rpg80/stones_03|rpg80/stones_02|breaking/bfh1_rock_falling_03", dur=.8, pitch=.7), L(DRUM, -6, dur=.3)], [L(ROCKBREAK, dur=1.1, pitch=.7), L(ROCKFALL, -4, dur=.9, at=.14, pitch=.85), L(DRUM, -3, dur=.4)])


def steps():
    # Os níveis são baixos: ouve-se o chão, não o passo.
    n = 6
    sole = "kenneyrpg/footstep0*"
    S("step_stone", n, L("fantozzi/Fantozzi-Stone*", dur=.3), level=-19)
    S("step_wood", n, L("sfx2/sfx100v2_footstep_wood_0*|steps/wood0*", dur=.26, lo=60), L(sole, -8, dur=.2, lo=300), level=-19)
    S("step_dirt", n, L(sole, dur=.26), L("steps/gravel", -13, dur=.25), level=-19)
    S("step_sand", n, L("fantozzi/Fantozzi-Sand*", dur=.32), level=-20)
    S("step_ash", n, L("fantozzi/Fantozzi-Sand*", dur=.3, pitch=.82, hi=4500), L("armorsteps/step_cloth*", -4, dur=.2), level=-20)
    S("step_grass", n, L("tdc/FEETHmn_SG_CU_Footsteps_Leaves*#6.1,8.4,16.1,17.4,18.7,23.9", -2, dur=.24, pitch=.8, hi=7000), L(sole, 0, dur=.2), level=-20)
    S("step_leaves", n, L("tdc/FEETHmn_SG_CU_Footsteps_Leaves*#4.2,7.7,10.2,16.7,19.3,22.1", dur=.34), L("steps/leaves0*", -5, dur=.34), L(sole, -6, dur=.18), level=-20)
    S("step_snow", n, L("tdc/FEETHmn_SG_CU_Footsteps_Snow*#5.3,6,12.1,13.4,14.8,17.3", dur=.34), level=-20)
    S("step_ice", n, L("fantozzi/Fantozzi-Stone*", dur=.26, pitch=1.1), L("tdc/ICEFric*#0.1,1.5,4.2", -8, dur=.22), level=-20)
    S("step_water", n, L("sfx2/sfx100v2_footstep_wet_0*", dur=.36), L("tdc/FEETHmn_SG_CU_Cold_Puddle*#3.2,4.8,15.4,27.2,37.7", -2, dur=.36), level=-20)
    S("gait_bear", 4, L("punches/hit22*|punches/hit33*|punches/hit35*", dur=.24, decay=.08, hi=1400), L("armorsteps/step_lth*", -3, dur=.22, pitch=.7), level=-20)
    S("gait_paws", 4, L("armorsteps/step_lth*", dur=.2, pitch=1.15), L("armorsteps/step_cloth*", -3, dur=.18, pitch=1.2), level=-21)
    S("gait_stomp", 4, L("crea2/stomp_01", dur=.4), L(DRUM, -3, dur=.35, decay=.14), L(STONES, -9, dur=.4), level=-18)
    S("gait_cinders", 4, L("nps/yell-YELLMapleFire20160814T08ms#5.6,51.3,59.9,30", dur=.3, lo=700, decay=.12), level=-22)
    S("gait_wings", 4, L("tdc/WINGBird_BS_MCU_Pigeon_Flap_*#0.1,0.6,0.9", dur=.28, pitch=.7), L("tdc/CLOTHFlp*#6.8,16.7,21,47", -1, dur=.28), level=-20)
    S("gait_bones", 4, L(BONES, dur=.2), L(sole, -5, dur=.18), level=-21)
    S("gait_scuttle", 4, L("tdc/FEETAnml*#0,0.7,1.4,3", dur=.3), level=-22)
    S("gait_ooze", 4, L("water/slime_0[2-8]", dur=.34, pitch=.85), level=-21)
    hoof = "tdc/FEETHors_BS*#0.9,1.4,1.9,2.9,3.4,6.8,7.3,12.1,13.1"
    pad = "armorsteps/step_lth*"
    for i, tone in enumerate((1.0, 1.1, .92)):
        S("gait_hooves" + ("_%d" % (i + 1) if i else ""), 3, L(hoof, dur=.16, decay=.06, pitch=tone, skip=i * 3), level=-19 - i * .5)
    for i, tone in enumerate((1.0, 1.12)):
        tail = "_2" if i else ""
        S("gait_pads" + tail, 3, L(pad, dur=.2, pitch=tone, skip=i), L("armorsteps/step_cloth*", -4, dur=.18), level=-21)
        S("gait_claws" + tail, 3, L(pad, dur=.18, pitch=tone * 1.1, skip=i), L("fantozzi/Fantozzi-StoneR*", -9, dur=.1, lo=2000, skip=i), level=-21)


for group in (interface, swings, impacts, casts, spells, world, creatures, steps):
    group()


def build(job):
    root, out, name = job
    takes, layers, level = SOUNDS[name]
    lib = Library(root)
    report = []
    for k in range(takes):
        x = mix(lib, layers, k, level)
        path = Path(out) / (name + (f"_v{k + 1}" if k else "") + ".wav")
        path.parent.mkdir(parents=True, exist_ok=True)
        sf.write(path, x, SR, subtype="PCM_16")
        report.append((path.stem, round(len(x) / SR, 2), round(loudness(x), 1), round(float(abs(x).max()), 2)))
    return name, report, sorted(lib.used)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("sources", type=Path)
    ap.add_argument("--only", default="*")
    ap.add_argument("--out", type=Path, default=OUT)
    ap.add_argument("--used", type=Path, help="grava em JSON as gravações que cada som usou")
    args = ap.parse_args()
    names = [n for n in SOUNDS if fnmatch.fnmatchcase(n, args.only)]
    used = {}
    with ProcessPoolExecutor(6) as pool:
        for name, report, sources in pool.map(build, [(args.sources, args.out, n) for n in names]):
            used[name] = sources
            print(name, *[f"{d}s/{l}/{p}" for _, d, l, p in report])
    if args.used:
        args.used.write_text(json.dumps(used, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
