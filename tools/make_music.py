#!/usr/bin/env python3
"""Compone y sintetiza la música de Maze Cube en audio/music/*.ogg.

Como los efectos de sonido (make_sfx.py), todo se genera aquí: no hay
grabaciones ni muestras externas. Cada tema es un bucle sin cortes:

- menu: el menú (tranquilo, marimba y pads).
- zone1a … zone1d, zone2a … zone2c … zone5c: cuatro para la zona I (la que
  más niveles tiene) y tres para cada una de las demás. Los de una misma
  zona comparten carácter (ver Music.TRACKS para los tramos de niveles):
  1. El mundo de los cubos: alegre y saltarín (a: aprendizaje; b: algo más
     aventurero, con marimba; c: luminoso y con más empuje; d: el vacío y
     los puentes, lidio y aéreo, con campanas).
  2. Las tierras salvajes: aventurero, con flauta y tambores (b: aire frío
     de montaña, campanas; c: el valle y el bosque, cálido, con marimba).
  3. El mundo desconocido: misterioso, campanas y pads amplios (b: desierto,
     escala exótica; c: cuevas de cristal, lento y brillante).
  4. Los territorios corrompidos: tenso, sierras desafinadas y pulso grave
     (b: volcán, más pesado; c: la plaga y el abismo, lento y oscuro).
  Mazmorras (dungeon1, dungeon2): piedra húmeda y eco, lento y grave, sin agudos
     (1: gotas de marimba grave y latido de bombo; 2: lo más hondo, hasta El
     Carcelero, con toms de marcha y una voz grave).
  Cumbres (peaks1, peaks2): la zona V, riscos de alta montaña (1: lidio y aéreo, flauta,
     campanas y toms lejanos; 2: menor, la tormenta que se acerca, bombo grave y marimba).
  Hielo (ice1, ice2): la zona VI (1: quieto y brillante, caja de música y flauta; 2: la
     ventisca, cuerdas que empujan, ráfagas de viento y trompa).
  Jefes (boss_*): uno para cada uno, con la melodía escrita a mano (ver
     Song.phrase_layer). El carácter de cada uno está en su función.
  5. El núcleo enemigo: intenso, rápido y con arpegios de semicorcheas (b: el
     final, aún más rápido; c: la fundición y el arsenal, mecánico).

Cómo se hace:
- Una canción es una lista de secciones (intro, A, B…) de varios compases,
  cada una con su progresión de acordes (grados de la escala).
- Para que no se haga repetitiva, cada tema se alarga hasta unos TARGET
  segundos con secciones derivadas: D, un respiro sobre los acordes de B
  (sin bombo ni caja y con el bajo entrando a mitad) y E, los acordes de A
  con otra melodía; luego vuelven B, A y C. Las capas de A y B suenan
  también en sus derivadas (ver Song.VARIANTS).
- Las capas (bajo, arpegio, melodía, batería…) se generan a partir de los
  acordes con patrones propios de cada tema; la melodía se compone con un
  motivo de un compás que se repite y varía (semilla fija, así que siempre
  sale igual). Cada capa suena solo en las secciones que se indiquen.
- Los instrumentos se sintetizan de forma aditiva o con FM; la reverb es una
  convolución con una respuesta sintética y hay un eco estéreo.
- La intro (sección «I») suena solo al empezar: el bucle vuelve al final de
  ella. Su punto de vuelta, en segundos, se guarda en audio/music/loops.json
  (Music lo pone como loop_offset). La cola de la reverb del final se suma
  ahí para que el bucle no tenga corte.

Requiere numpy y ffmpeg con libvorbis (el del sistema o el de imageio-ffmpeg).
Uso (desde la raíz del repositorio):
    uv run --with numpy --with imageio-ffmpeg python tools/make_music.py [nombre ...]
"""
import json
import os
import shutil
import subprocess
import sys
import wave
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

SR = 32000
OUT = Path(__file__).resolve().parent.parent / "audio" / "music"
TAIL = 4.0  # segundos de cola que se pliegan al principio del bucle
TARGET = 120.0  # duración aproximada de cada tema (s)
NYQ = SR / 2

SCALES = {
    "major": [0, 2, 4, 5, 7, 9, 11],
    "minor": [0, 2, 3, 5, 7, 8, 10],
    "dorian": [0, 2, 3, 5, 7, 9, 10],
    "phrygian": [0, 1, 3, 5, 7, 8, 10],
    "harmonic": [0, 2, 3, 5, 7, 8, 11],
    "lydian": [0, 2, 4, 6, 7, 9, 11],
    "mixolydian": [0, 2, 4, 5, 7, 9, 10],
    "hijaz": [0, 1, 4, 5, 7, 8, 10],  # frigio mayor: español, árabe
}


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def times(n):
    return np.arange(n) / SR


# --- Instrumentos -----------------------------------------------------------
# Cada uno devuelve una nota mono: instrumento(frecuencia, duración_s, velocidad).

def env_ar(n, attack, release, hold_n):
    """Ataque lineal, sostenido hasta hold_n y caída lineal de `release` s."""
    e = np.ones(n)
    a = min(n, max(1, int(attack * SR)))
    e[:a] = np.linspace(0, 1, a, endpoint=False)
    r = max(1, int(release * SR))
    end = min(n, hold_n + r)
    if hold_n < n:
        e[hold_n:end] *= np.linspace(1, 0, end - hold_n)
        e[end:] = 0
    return e


def additive(f, n, weight, vib=None, phase0=0.0, max_k=40):
    t = times(n)
    if vib is not None:
        phase = 2 * np.pi * np.cumsum(f * (1 + vib(t))) / SR
    else:
        phase = 2 * np.pi * f * t
    out = np.zeros(n)
    for k in range(1, max_k + 1):
        if k * f >= NYQ * 0.92:
            break
        w = weight(k, t)
        if np.isscalar(w) and w == 0:
            continue
        out += w * np.sin(k * phase + phase0 * k)
    return out


def pad(f, d, v):
    rel = 1.4
    n = int((d + rel) * SR)
    out = np.zeros(n)
    for cents, ph in ((-8, 0.0), (8, 1.3), (0, 2.1)):
        ff = f * 2 ** (cents / 1200)
        out += additive(ff, n, lambda k, t: (1 / k) * np.exp(-k / 5.0), phase0=ph, max_k=18)
    return out * env_ar(n, 0.7, rel, int(d * SR)) * v * 0.22


def airpad(f, d, v):
    """Pad suave y hueco (armónicos impares, con un leve trémolo)."""
    rel = 2.0
    n = int((d + rel) * SR)
    t = times(n)
    out = np.zeros(n)
    for cents in (-6, 6):
        ff = f * 2 ** (cents / 1200)
        out += additive(ff, n, lambda k, t: (1 / k ** 1.5) if k % 2 else 0.12 / k, max_k=12)
    trem = 1 + 0.15 * np.sin(2 * np.pi * 0.35 * t)
    return out * trem * env_ar(n, 1.2, rel, int(d * SR)) * v * 0.22


def pluck(f, d, v):
    rel = 0.25
    n = int((min(d, 1.2) + rel + 0.6) * SR)
    out = additive(f, n, lambda k, t: (1 / k ** 1.1) * np.exp(-t * (2.0 + 1.1 * k)), max_k=24)
    return out * env_ar(n, 0.003, rel, int((min(d, 1.2) + 0.6) * SR)) * v * 0.5


def marimba(f, d, v):
    n = int(1.2 * SR)
    t = times(n)
    index = 2.2 * np.exp(-t * 22)
    body = np.sin(2 * np.pi * f * t + index * np.sin(2 * np.pi * 4.0 * f * t))
    body += 0.25 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t * 10)
    env = np.exp(-t * 4.5) * np.minimum(1, t / 0.002)
    return body * env * v * 0.42


def bell(f, d, v):
    n = int(3.0 * SR)
    t = times(n)
    index = 2.4 * np.exp(-t * 2.5)
    body = np.sin(2 * np.pi * f * t + index * np.sin(2 * np.pi * 3.5 * f * t))
    body += 0.3 * np.sin(2 * np.pi * 2.76 * f * t) * np.exp(-t * 3)
    env = np.exp(-t * 1.6) * np.minimum(1, t / 0.002)
    return body * env * v * 0.28


def bass(f, d, v, bright=1.0):
    rel = 0.06
    n = int((d + rel) * SR)
    cut = lambda t: 0.35 + 0.5 * (1 - np.exp(-t * 7)) / bright
    out = additive(f, n, lambda k, t: (1 / k) * np.exp(-(k - 1) * cut(t)), max_k=20)
    out += 0.6 * np.sin(2 * np.pi * f * times(n))
    return out * env_ar(n, 0.004, rel, int(d * SR)) * v * 0.42


def bass_bright(f, d, v):
    return bass(f, d, v, bright=2.2)


def lead(f, d, v):
    """Cuadrada suave con vibrato que entra poco a poco."""
    rel = 0.12
    n = int((d + rel) * SR)
    vib = lambda t: 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip((t - 0.18) / 0.3, 0, 1)
    out = additive(f, n, lambda k, t: (1 / k) * np.exp(-k / 9.0) if k % 2 else 0.0, vib=vib, max_k=25)
    return out * env_ar(n, 0.015, rel, int(d * SR)) * v * 0.3


def flute(f, d, v):
    rel = 0.1
    n = int((d + rel) * SR)
    vib = lambda t: 0.007 * np.sin(2 * np.pi * 5.0 * t) * np.clip((t - 0.15) / 0.3, 0, 1)
    amps = {1: 1.0, 2: 0.32, 3: 0.12, 4: 0.05}
    out = additive(f, n, lambda k, t: amps.get(k, 0.0), vib=vib, max_k=4)
    breath = fft_filter(np.random.default_rng(int(f)).standard_normal(n), f * 0.8, f * 3.5) * 0.06
    env = env_ar(n, 0.04, rel, int(d * SR))
    return (out + breath) * env * v * 0.34


def saw_lead(f, d, v):
    """Sierras desafinadas, algo ásperas (territorios corrompidos)."""
    rel = 0.15
    n = int((d + rel) * SR)
    out = np.zeros(n)
    for cents, ph in ((-14, 0.0), (0, 0.9), (13, 2.0)):
        ff = f * 2 ** (cents / 1200)
        out += additive(ff, n, lambda k, t: (1 / k) * np.exp(-k / 12.0), phase0=ph, max_k=22)
    out = np.tanh(out * 1.6) / 1.6
    return out * env_ar(n, 0.02, rel, int(d * SR)) * v * 0.18


def arp_square(f, d, v):
    """Notas cortas de cuadrada filtrada (arpegios rápidos)."""
    n = int((d + 0.08) * SR)
    t = times(n)
    out = additive(f, n, lambda k, t: (1 / k) * np.exp(-k * (0.2 + 2.5 * t)) if k % 2 else 0.0, max_k=21)
    return out * env_ar(n, 0.002, 0.06, int(d * SR)) * np.exp(-t * 3) * v * 0.3


def formant(f, peaks):
    """Peso de cada armónico según su cercanía a unos formantes [(Hz, ancho, nivel)]."""
    return lambda k: sum(a * np.exp(-((k * f - c) / w) ** 2) for c, w, a in peaks)


def brass(f, d, v):
    """Trompa o trompeta: el brillo entra con el ataque y se va apagando."""
    rel = 0.12
    n = int((d + rel) * SR)
    vib = lambda t: 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.3) / 0.4, 0, 1)
    shine = lambda t: 2.2 + 4.5 * np.minimum(1, t / 0.06) * (0.55 + 0.45 * np.exp(-t * 3))
    out = additive(f, n, lambda k, t: k ** -0.7 * np.exp(-(k - 1) / shine(t)), vib=vib, max_k=18)
    return out * env_ar(n, 0.035, rel, int(d * SR)) * v * 0.2


def reed(f, d, v):
    """Caña grave y nasal (fagot, duduk)."""
    rel = 0.1
    n = int((d + rel) * SR)
    vib = lambda t: 0.006 * np.sin(2 * np.pi * 5.0 * t) * np.clip((t - 0.25) / 0.3, 0, 1)
    nasal = formant(f, [(500, 260, 1.0), (1150, 350, 0.45)])
    out = additive(f, n, lambda k, t: 0.45 / k + 0.55 * nasal(k), vib=vib, max_k=16)
    return out * env_ar(n, 0.025, rel, int(d * SR)) * v * 0.27


def choir(f, d, v):
    """Voces que cantan una «o» oscura: varias, algo desafinadas entre sí."""
    rel = 0.7
    n = int((d + rel) * SR)
    vowel = formant(f, [(420, 220, 1.0), (850, 260, 0.5), (2500, 500, 0.07)])
    out = np.zeros(n)
    for cents, ph, rate in ((-11, 0.0, 4.6), (4, 1.7, 5.3), (12, 3.1, 5.0)):
        vib = lambda t, rate=rate, ph=ph: 0.005 * np.sin(2 * np.pi * rate * t + ph)
        out += additive(f * 2 ** (cents / 1200), n, lambda k, t: 0.25 / k ** 2 + vowel(k) / k ** 0.3, vib=vib,
                        phase0=ph, max_k=20)
    return out * env_ar(n, 0.18, rel, int(d * SR)) * v * 0.14


def strings(f, d, v):
    """Cuerdas graves en golpes de arco cortos."""
    rel = 0.12
    n = int((d + rel) * SR)
    out = np.zeros(n)
    for cents, ph in ((-9, 0.0), (9, 1.1)):
        out += additive(f * 2 ** (cents / 1200), n, lambda k, t: (1 / k) * np.exp(-k * (0.09 + 0.5 * t)), phase0=ph,
                        max_k=24)
    return out * env_ar(n, 0.012, rel, int(d * SR)) * v * 0.26


def cello(f, d, v):
    """Cuerda grave sostenida, con trémolo de arco."""
    rel = 0.35
    n = int((d + rel) * SR)
    t = times(n)
    out = additive(f, n, lambda k, t: (1 / k) * np.exp(-k / 7.0), max_k=22)
    out += additive(f * 1.004, n, lambda k, t: (1 / k) * np.exp(-k / 7.0), phase0=1.0, max_k=22)
    return out * (1 - 0.3 * (0.5 + 0.5 * np.sin(2 * np.pi * 7.5 * t))) * env_ar(n, 0.15, rel, int(d * SR)) * v * 0.22


def musicbox(f, d, v):
    """Lámina de caja de música: como la campana, pero más dulce y corta."""
    n = int(1.8 * SR)
    t = times(n)
    body = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * 3.0 * f * t) * np.exp(-t * 9)
    body += 0.12 * np.sin(2 * np.pi * 5.4 * f * t) * np.exp(-t * 25)
    return body * np.exp(-t * 3.2) * np.minimum(1, t / 0.002) * v * 0.3


def toll(f, d, v):
    """Campana grande que tañe: parciales inarmónicos y cola larga."""
    n = int(4.5 * SR)
    t = times(n)
    out = np.zeros(n)
    for ratio, level, decay in ((0.5, 0.7, 0.6), (1.0, 1.0, 0.8), (1.19, 0.5, 1.1), (1.5, 0.3, 1.5), (2.0, 0.45, 1.8),
                                (2.74, 0.2, 3.0)):
        out += level * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t * decay)
    return out * np.minimum(1, t / 0.004) * np.minimum(1, (n / SR - t) / 0.4) * v * 0.22


def wind(f, d, v):
    """Ráfaga de viento: ruido alrededor de `f`, que crece y se va."""
    n = int(d * SR)
    t = times(n) / d
    gust = fft_filter(np.random.default_rng(int(f)).standard_normal(n), f * 0.7, f * 1.9)
    return gust * np.sin(np.pi * t) ** 2 * (0.75 + 0.25 * np.sin(2 * np.pi * 2.7 * t)) * v * 0.55


# --- Batería ----------------------------------------------------------------

def fft_filter(x, lo=None, hi=None, slope=1.0):
    """Filtro suave por FFT: paso alto en `lo` y paso bajo en `hi` (Hz)."""
    spec = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    gain = np.ones_like(freqs)
    if lo:
        gain *= 1 / (1 + (lo / np.maximum(freqs, 1)) ** (4 * slope))
    if hi:
        gain *= 1 / (1 + (freqs / hi) ** (4 * slope))
    return np.fft.irfft(spec * gain, len(x))


_noise = np.random.default_rng(42)


def kick(v, low=45.0, punch=1.0):
    n = int(0.45 * SR)
    t = times(n)
    f = low + (150 - low) * np.exp(-t * 28)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7)
    click = fft_filter(_noise.standard_normal(n), 1500, 6000) * np.exp(-t * 300) * 0.4
    return np.tanh((body + click) * 1.5 * punch) * v * 0.9


def snare(v):
    n = int(0.3 * SR)
    t = times(n)
    noise = fft_filter(_noise.standard_normal(n), 900, 7000) * np.exp(-t * 18)
    tone = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 25)
    return (noise * 0.7 + tone * 0.6) * v * 0.6


def clap(v):
    n = int(0.3 * SR)
    t = times(n)
    noise = fft_filter(_noise.standard_normal(n), 1000, 5000)
    env = np.zeros(n)
    for off in (0.0, 0.011, 0.022):
        env += np.exp(-np.maximum(t - off, 0) * 60) * (t >= off)
    env += np.exp(-t * 14) * 0.5
    return noise * env * v * 0.35


def hat(v, open_=False):
    n = int((0.35 if open_ else 0.08) * SR)
    t = times(n)
    noise = fft_filter(_noise.standard_normal(n), 7000, None)
    return noise * np.exp(-t * (9 if open_ else 55)) * v * 0.22


def shaker(v):
    n = int(0.09 * SR)
    t = times(n)
    noise = fft_filter(_noise.standard_normal(n), 4000, 11000)
    return noise * np.sin(np.pi * np.minimum(t / 0.09, 1)) ** 2 * v * 0.13


def tom(v, f=110.0):
    n = int(0.5 * SR)
    t = times(n)
    freq = f * (1 + 0.6 * np.exp(-t * 20))
    body = np.sin(2 * np.pi * np.cumsum(freq) / SR) * np.exp(-t * 6)
    return np.tanh(body * 1.3) * v * 0.55


def rim(v):
    n = int(0.06 * SR)
    t = times(n)
    return (np.sin(2 * np.pi * 1700 * t) * 0.6 + fft_filter(_noise.standard_normal(n), 2000, 8000) * 0.4) \
        * np.exp(-t * 90) * v * 0.3


def anvil(v):
    """Golpe de metal grande, apagado."""
    n = int(0.7 * SR)
    t = times(n)
    out = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, a, d in
              ((310, 1.0, 7), (523, 0.7, 9), (811, 0.5, 12), (1370, 0.3, 18)))
    return np.tanh(out * np.minimum(1, t / 0.001)) * v * 0.4


def chain(v):
    """Cadena que se arrastra: eslabones que tintinean."""
    n = int(0.5 * SR)
    t = times(n)
    out = np.zeros(n)
    for i, f in enumerate((1150, 1420, 980, 1610, 1240)):
        at = 0.075 * i
        out += np.sin(2 * np.pi * f * (t - at)) * np.exp(-np.maximum(t - at, 0) * 45) * (t >= at) * (1 - 0.13 * i)
    return out * v * 0.2


def jingle(v):
    """Cascabel de nieve, suave."""
    n = int(0.14 * SR)
    t = times(n)
    out = sum(np.sin(2 * np.pi * f * t) for f in (3100, 3730, 4510)) / 3
    return out * np.exp(-t * 32) * np.minimum(1, t / 0.004) * v * 0.16


DRUMS = {
    "K": kick, "S": snare, "C": clap, "h": hat, "o": lambda v: hat(v, True), "s": shaker,
    "t": lambda v: tom(v, 95.0), "T": lambda v: tom(v, 140.0), "r": rim,
    "B": lambda v: kick(v, 38.0, 1.6), "m": anvil, "c": chain, "i": jingle,
}


# --- Composición ------------------------------------------------------------

class Song:
    # Secciones derivadas: letra -> (sección de la que sale, es un respiro).
    VARIANTS = {"D": ("B", True), "E": ("A", False)}
    # Voces de batería que callan en el respiro (las de toms, salvo en su
    # último compás, que prepara la vuelta).
    BREAK_DRUMS = "KBSC"

    def __init__(self, name, bpm, root, scale, sections, seed, target=TARGET):
        self.name = name
        self.bpm = bpm
        self.root = root
        self.scale = SCALES[scale]
        self.beat = 60.0 / bpm
        sections = self.extend(sections, target)
        self.sections = sections  # [(letra, [grados por compás])]
        self.rng = np.random.default_rng(seed)
        self.bars = []  # (letra, grado, índice dentro de la sección)
        for letter, chords in sections:
            for i, degree in enumerate(chords):
                self.bars.append((letter, degree, i))
        self.length = len(self.bars) * 4 * self.beat
        self.loop_start = sum(1 for b in self.bars if b[0] == "I") * 4 * self.beat
        self.layers = []  # (instrumento, notas, pan, ganancia, reverb, eco)
        # Compases del respiro: callados (bajo fuera) y el último de cada uno.
        self.break_bars, self.break_quiet, self.break_last = set(), set(), set()
        bar = 0
        for letter, chords in sections:
            if self.VARIANTS.get(letter, (None, False))[1]:
                span = range(bar, bar + len(chords))
                self.break_bars.update(span)
                self.break_quiet.update(span[: len(chords) // 2])
                self.break_last.add(span[-1])
            bar += len(chords)

    def extend(self, sections, target):
        """Añade secciones (respiro, variación de A, B, A, C…) hasta acercarse
        a `target` segundos."""
        chords = {}
        for letter, prog in sections:
            chords.setdefault(letter, prog)
        bar_time = 4 * self.beat
        pool = [("D", chords["B"]), ("E", chords["A"]), ("B", chords["B"]), ("A", chords["A"])]
        if "C" in chords:
            pool.append(("C", chords["C"]))
        out = list(sections)
        length = sum(len(p) for _, p in out) * bar_time
        i = 0
        while length < target * 0.94:
            letter, prog = pool[i % len(pool)]
            out.append((letter, prog))
            length += len(prog) * bar_time
            i += 1
        return out

    def note(self, degree, octave=0):
        """Nota MIDI del grado `degree` de la escala (puede pasar de 7)."""
        o, d = divmod(degree, 7)
        return self.root + self.scale[d] + 12 * (o + octave)

    def chord(self, degree, size=3):
        return [degree + 2 * i for i in range(size)]

    def add(self, instrument, notes, pan=0.0, gain=1.0, reverb=0.25, echo=0.0):
        if instrument == "drums":
            notes = [n for n in notes if not self._break_drop(int(n[0] // 4), n[1])]
        elif instrument in (bass, bass_bright):
            notes = [n for n in notes if int(n[0] // 4) not in self.break_quiet]
        self.layers.append((instrument, notes, pan, gain, reverb, echo))

    def _break_drop(self, bar, voice):
        if bar not in self.break_bars:
            return False
        return voice in self.BREAK_DRUMS or (voice in "tT" and bar not in self.break_last)

    def bars_in(self, letters):
        """Compases de esas secciones y de sus derivadas (VARIANTS)."""
        def wanted(letter):
            base = self.VARIANTS.get(letter, (None,))[0]
            return letter in letters or (base is not None and base in letters)
        return [(i, b) for i, b in enumerate(self.bars) if wanted(b[0])]

    # Generadores de capas: devuelven [(inicio_en_pulsos, duración_en_pulsos, midi, velocidad)].

    def pad_layer(self, letters, octave=0, size=3, bars_per_chord=1):
        notes = []
        for i, (letter, degree, k) in self.bars_in(letters):
            if k % bars_per_chord:
                continue
            for d in self.chord(degree, size):
                notes.append((i * 4, 4 * bars_per_chord - 0.1, self.note(d, octave), 0.8))
        return notes

    def bass_layer(self, letters, pattern, octave=-2):
        """pattern: lista de (pulso, duración, salto en grados, velocidad) por compás.
        El salto 7 es la octava; 4, la quinta."""
        notes = []
        for i, (letter, degree, k) in self.bars_in(letters):
            for beat, dur, step, vel in pattern:
                notes.append((i * 4 + beat, dur, self.note(degree + step, octave), vel))
        return notes

    def arp_layer(self, letters, order, step=0.5, octave=0, dur=None, vel=0.7, size=4):
        """Arpegio sobre el acorde: order indexa las notas del acorde (y +10 la octava)."""
        notes = []
        per_bar = int(4 / step)
        for i, (letter, degree, k) in self.bars_in(letters):
            tones = [self.note(d, octave) for d in self.chord(degree, size)]
            for j in range(per_bar):
                idx = order[j % len(order)]
                m = tones[idx % 10 % len(tones)] + (12 if idx >= 10 else 0)
                accent = 1.0 if j % (per_bar // 4 or 1) == 0 else 0.8
                notes.append((i * 4 + j * step, dur or step * 0.9, m, vel * accent))
        return notes

    def melody_layer(self, letters, rhythms, octave=1, seed=0, rest_end=True):
        """Melodía por frases de 4 compases: motivo, variación, motivo sobre el
        nuevo acorde y final en la fundamental. Misma letra = misma melodía."""
        notes = []
        motifs = {}
        for i, (letter, degree, k) in self.bars_in(letters):
            if letter not in motifs:
                rng = np.random.default_rng(seed + ord(letter))
                rhythm = rhythms[rng.integers(len(rhythms))]
                contour = [int(x) for x in rng.integers(-2, 3, len(rhythm))]
                var_rhythm = rhythms[rng.integers(len(rhythms))]
                var_contour = [int(x) for x in rng.integers(-2, 3, len(var_rhythm))]
                motifs[letter] = (rhythm, contour, var_rhythm, var_contour)
            rhythm, contour, var_rhythm, var_contour = motifs[letter]
            pos = k % 4
            last_phrase = (k // 4) % 2 == 1
            if pos == 3:
                # Final de frase: nota larga en la fundamental o la tercera.
                target = degree if last_phrase else degree + 2
                notes.append((i * 4, 2.5 if rest_end else 3.5, self.note(target, octave), 0.85))
                if not rest_end:
                    continue
                notes.append((i * 4 + 3, 0.9, self.note(target + 1, octave), 0.6))
                continue
            rh, co = (var_rhythm, var_contour) if pos == 1 else (rhythm, contour)
            current = degree + (4 if pos == 2 and last_phrase else 2 if pos == 2 else 0)
            for j, (beat, dur) in enumerate(rh):
                if j:
                    current += co[j]
                # Las notas fuertes caen en notas del acorde.
                if beat in (0, 2) and (current - degree) % 2:
                    current += 1 if co[j] >= 0 else -1
                current = max(degree - 3, min(degree + 9, current))
                vel = 0.9 if beat == int(beat) else 0.72
                notes.append((i * 4 + beat, dur, self.note(current, octave), vel))
        return notes

    def phrase_layer(self, parts, octave=1, shift=0, delay=0.0, vel=0.85):
        """Melodía escrita: parts = {letra: [compás, ...]}, cada compás «grado:duración»
        separados por espacios (r = silencio). Las secciones derivadas usan la de
        su base si no tienen la suya. `shift` la dobla a otro intervalo (en grados)."""
        notes = []
        for i, (letter, degree, k) in enumerate(self.bars):
            bars = parts.get(letter) or parts.get(self.VARIANTS.get(letter, (None,))[0])
            if not bars:
                continue
            beat = 0.0
            for token in bars[k % len(bars)].split():
                name, dur = token.split(":")
                dur = float(dur)
                if name != "r":
                    accent = 1.0 if beat in (0, 2) else 0.88
                    notes.append((i * 4 + beat + delay, dur * 0.94, self.note(int(name) + shift, octave), vel * accent))
                beat += dur
            assert abs(beat - 4) < 1e-6, f"{self.name} {letter}{k}: {beat} pulsos"
        return notes

    def drum_layer(self, letters, patterns, fill=None, vel=1.0):
        """patterns: {voz: cadena de 16 pasos}, con mayúsculas fuertes ('X') y
        minúsculas suaves ('x'). Cada 8 compases (o al final de sección), `fill`."""
        hits = []
        last_of_section = {}
        for i, (letter, degree, k) in enumerate(self.bars):
            last_of_section[letter] = max(last_of_section.get(letter, 0), k)
        for i, (letter, degree, k) in self.bars_in(letters):
            use = patterns
            is_last = k == last_of_section[letter] or k % 8 == 7
            if fill and is_last:
                use = fill
            for voice, steps in use.items():
                for j, ch in enumerate(steps):
                    if ch in ".-":
                        continue
                    strength = 1.0 if ch.isupper() else 0.6
                    hits.append((i * 4 + j * 0.25, voice, strength * vel))
        return hits


# --- Mezcla -----------------------------------------------------------------

def render_song(song):
    total = int((song.length + TAIL) * SR)
    dry = np.zeros((2, total))
    rev_send = np.zeros((2, total))
    echo_send = np.zeros((2, total))
    rng = np.random.default_rng(7)

    def place(buf, sound, start, pan, gain):
        s = int(start * SR)
        if s >= total:
            return
        e = min(total, s + len(sound))
        theta = (pan + 1) * np.pi / 4
        buf[0, s:e] += sound[: e - s] * np.cos(theta) * gain
        buf[1, s:e] += sound[: e - s] * np.sin(theta) * gain

    for instrument, notes, pan, gain, reverb, echo in song.layers:
        if instrument == "drums":
            cache = {}
            for beat, voice, vel in notes:
                key = (voice, round(vel, 2))
                if key not in cache:
                    cache[key] = DRUMS[voice](vel)
                p = pan.get(voice, 0.0) if isinstance(pan, dict) else pan
                g = gain.get(voice, 1.0) if isinstance(gain, dict) else gain
                start = beat * song.beat
                sound = cache[key]
                place(dry, sound, start, p, g)
                place(rev_send, sound, start, p, g * (reverb if voice not in "KB" else reverb * 0.3))
            continue
        cache = {}
        for beat, dur, midi, vel in notes:
            key = (midi, round(dur, 3), round(vel, 2))
            if key not in cache:
                cache[key] = instrument(hz(midi), dur * song.beat, vel)
            sound = cache[key]
            # Un pelín tarde al azar, para que no suene mecánico.
            start = beat * song.beat + abs(rng.normal(0, 0.004))
            place(dry, sound, start, pan, gain)
            if reverb:
                place(rev_send, sound, start, pan, gain * reverb)
            if echo:
                place(echo_send, sound, start, pan, gain * echo)

    wet = reverb_fx(rev_send) + echo_fx(echo_send, song.beat * 0.75)
    mix = dry + wet
    # La cola del final suena al principio del bucle (al acabar la intro).
    # Para que la primera vez tampoco entre de golpe, el final del tema se
    # funde también en los últimos instantes de la intro (así la cola continúa
    # lo que ya sonaba en las dos pasadas).
    n = int(song.length * SR)
    start = int(song.loop_start * SR)
    lead_in = int(0.4 * SR)
    end_part = mix[:, n - lead_in: n].copy()
    mix[:, start: start + total - n] += mix[:, n:]
    mix[:, start - lead_in: start] += end_part * np.linspace(0, 1, lead_in) ** 2
    mix = mix[:, :n]
    mix = master(mix)
    # Al volver, lo que sigue es lo que sonaba justo antes del final de la
    # intro: un fundido corto hacia eso evita el chasquido del empalme. (Va
    # después del mastering: su filtro paso alto trata la pista como circular
    # y movería el final respecto al punto de vuelta.)
    fade = int(0.05 * SR)
    w = np.sin(np.linspace(0, np.pi / 2, fade)) ** 2
    mix[:, n - fade:] = mix[:, n - fade:] * (1 - w) + mix[:, start - fade: start] * w
    return mix


def reverb_fx(x, rt=2.2):
    n = int(rt * SR)
    t = times(n)
    rng = np.random.default_rng(3)
    out = np.zeros_like(x)
    for ch in range(2):
        bright = rng.standard_normal(n) * np.exp(-t * 6.9 / (rt * 0.45))
        dark = fft_filter(rng.standard_normal(n), None, 2500) * np.exp(-t * 6.9 / rt)
        ir = bright * 0.5 + dark
        ir[: int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
        ir /= np.sqrt(np.sum(ir ** 2))
        size = 1 << int(np.ceil(np.log2(x.shape[1] + n)))
        y = np.fft.irfft(np.fft.rfft(x[ch], size) * np.fft.rfft(ir, size), size)
        out[ch] = y[: x.shape[1]]
    return out * 0.9


def echo_fx(x, delay, feedback=0.42, repeats=6):
    out = np.zeros_like(x)
    d = int(delay * SR)
    src = fft_filter(x[0] + x[1], 300, 4500) * 0.5
    for r in range(1, repeats + 1):
        ch = r % 2  # rebota de un lado al otro
        shift = d * r
        if shift >= x.shape[1]:
            break
        out[ch, shift:] += src[: x.shape[1] - shift] * feedback ** r
    return out


def master(mix, target_rms=0.16):
    mix = fft_filter(mix[0], 28, None), fft_filter(mix[1], 28, None)
    mix = np.array(mix)
    rms = np.sqrt(np.mean(mix ** 2))
    mix *= target_rms / max(rms, 1e-9)
    # Limitador suave.
    return np.tanh(mix * 1.1) / np.tanh(1.1) * 0.95


def ffmpeg():
    if shutil.which("ffmpeg"):
        return "ffmpeg"
    import imageio_ffmpeg
    return imageio_ffmpeg.get_ffmpeg_exe()


def write_ogg(name, stereo):
    OUT.mkdir(parents=True, exist_ok=True)
    wav_path = OUT / f"{name}.tmp.wav"
    data = (np.clip(stereo.T, -1, 1) * 32767).astype("<i2")
    with wave.open(str(wav_path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    subprocess.run([ffmpeg(), "-y", "-loglevel", "error", "-i", str(wav_path), "-c:a", "libvorbis",
                    "-q:a", "3", str(OUT / f"{name}.ogg")], check=True)
    wav_path.unlink()


# --- Temas ------------------------------------------------------------------
# Ritmos de melodía de un compás: (pulso, duración).
R_CALM = [
    [(0, 1.5), (1.5, 0.5), (2, 2)],
    [(0, 1), (1, 1), (2, 1.5), (3.5, 0.5)],
    [(0, 0.5), (0.5, 0.5), (1, 1), (2, 2)],
    [(0, 2), (2, 1), (3, 1)],
]
R_BOUNCY = [
    [(0, 0.5), (0.5, 0.5), (1, 0.5), (1.5, 0.5), (2, 1), (3, 0.5), (3.5, 0.5)],
    [(0, 0.75), (0.75, 0.25), (1, 0.5), (1.5, 0.5), (2, 1.5), (3.5, 0.5)],
    [(0, 1), (1, 0.5), (1.5, 0.5), (2, 0.5), (2.5, 0.5), (3, 1)],
    [(0.5, 0.5), (1, 0.5), (1.5, 0.5), (2, 1), (3, 1)],
]
R_DRIVE = [
    [(0, 0.5), (0.5, 0.25), (0.75, 0.25), (1, 0.5), (1.5, 0.5), (2, 0.75), (2.75, 0.25), (3, 1)],
    [(0, 0.25), (0.25, 0.25), (0.5, 0.5), (1, 1), (2, 0.5), (2.5, 0.5), (3, 0.5), (3.5, 0.5)],
    [(0, 1), (1, 0.25), (1.25, 0.25), (1.5, 0.5), (2, 1), (3, 0.5), (3.5, 0.5)],
]


def song_menu():
    prog_a = [0, 5, 3, 4] * 2           # I vi IV V
    prog_b = [3, 4, 2, 5, 3, 4, 0, 0]   # IV V iii vi IV V I I
    s = Song("menu", 88, 60, "major", [("I", [0, 3, 0, 3]), ("A", prog_a), ("B", prog_b), ("A", prog_a)],
             seed=11)
    s.add(pad, s.pad_layer("IAB", octave=-1, size=4), gain=0.7, reverb=0.5)
    s.add(marimba, s.arp_layer("IAB", [0, 2, 1, 3, 2, 1, 10, 2], step=0.5, octave=0, vel=0.55), pan=-0.3,
          gain=0.8, reverb=0.35, echo=0.25)
    s.add(bass, s.bass_layer("AB", [(0, 1.8, 0, 0.8), (2, 1, 4, 0.6), (3, 0.9, 7, 0.55)]), gain=0.8, reverb=0.05)
    s.add(bell, s.melody_layer("AB", R_CALM, octave=1, seed=3), pan=0.25, gain=0.75, reverb=0.45, echo=0.3)
    s.add("drums", s.drum_layer("AB", {"s": "xxXxxxXxxxXxxxXx", "r": "......X.......X."}), gain=0.8,
          pan={"s": 0.4, "r": -0.2}, reverb=0.2)
    return s


def song_zone1a():
    prog_a = [0, 4, 5, 3] * 2           # I V vi IV
    prog_b = [3, 4, 0, 5, 1, 4, 0, 0]
    s = Song("zone1a", 116, 67 - 12, "major",
             [("I", [0, 4, 0, 4]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [3, 4, 5, 4])], seed=21)
    s.add(pad, s.pad_layer("IABC", octave=0, size=3), gain=0.45, reverb=0.4)
    s.add(pluck, s.arp_layer("IABC", [0, 1, 2, 10, 2, 1], step=0.5, octave=1, vel=0.5), pan=-0.35,
          gain=0.7, reverb=0.25, echo=0.2)
    s.add(bass_bright, s.bass_layer("ABC", [(0, 0.45, 0, 0.9), (1, 0.45, 7, 0.6), (1.5, 0.45, 0, 0.7),
                                           (2, 0.45, 4, 0.8), (3, 0.45, 7, 0.6), (3.5, 0.45, 4, 0.6)]),
          gain=0.8, reverb=0.05)
    s.add(lead, s.melody_layer("AB", R_BOUNCY, octave=1, seed=5), pan=0.15, gain=0.8, reverb=0.3, echo=0.2)
    s.add(marimba, s.melody_layer("C", R_BOUNCY, octave=1, seed=9), pan=0.2, gain=0.9, reverb=0.3)
    s.add("drums", s.drum_layer("ABC", {"K": "X.....x.X.......", "C": "....X.......X...",
                                        "h": "x.x.x.x.x.x.x.xo"},
                                fill={"K": "X.....x.X.......", "C": "....X.......X.X.", "t": "..........x.xxXX"}),
          gain={"K": 1.0, "C": 0.9, "h": 0.8, "t": 0.8}, pan={"h": 0.35, "t": -0.2}, reverb=0.15)
    s.add("drums", s.drum_layer("I", {"h": "x.x.x.x.x.x.x.x."}), gain=0.6, pan=0.35, reverb=0.15)
    return s


def song_zone2a():
    prog_a = [0, 6, 3, 0, 0, 6, 4, 4]   # i bVII IV i (dórico)
    prog_b = [5, 6, 0, 0, 5, 6, 4, 4]
    s = Song("zone2a", 120, 62 - 12, "dorian",
             [("I", [0, 0, 6, 6]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [3, 3, 6, 6])], seed=31)
    s.add(pad, s.pad_layer("IABC", octave=0, size=3, bars_per_chord=1), gain=0.45, reverb=0.45)
    s.add(pluck, s.arp_layer("ABC", [0, 2, 1, 2, 0, 2, 10, 2], step=0.5, octave=1, vel=0.45), pan=0.4,
          gain=0.6, reverb=0.25, echo=0.15)
    s.add(bass, s.bass_layer("ABC", [(0, 0.7, 0, 0.9), (0.75, 0.25, 0, 0.6), (1.5, 0.5, 4, 0.7),
                                    (2, 0.7, 0, 0.85), (2.75, 0.25, 0, 0.6), (3.5, 0.5, 6, 0.65)]),
          gain=0.85, reverb=0.05)
    s.add(flute, s.melody_layer("AB", R_CALM + R_BOUNCY[:2], octave=1, seed=8), pan=-0.1, gain=0.85,
          reverb=0.45, echo=0.2)
    drums = {"t": "X..x..X...x.X...", "T": "..........X...x.", "s": "x.x.x.x.x.x.x.x.", "K": "X.......X.......",
             "r": "....X.......X..."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "T": "........X.X.XXXX"}),
          gain={"t": 0.9, "T": 0.8, "s": 0.8, "K": 0.9, "r": 0.8}, pan={"t": -0.3, "T": 0.3, "s": 0.4, "r": -0.15},
          reverb=0.25)
    s.add("drums", s.drum_layer("I", {"t": "X.....X.....X..."}), gain=0.7, pan=-0.3, reverb=0.3)
    return s


def song_zone3a():
    prog_a = [0, 0, 5, 5, 3, 3, 4, 4]   # i i VI VI iv iv v v (menor)
    prog_b = [5, 6, 0, 0, 3, 5, 4, 4]
    s = Song("zone3a", 92, 64 - 12, "minor", [("I", [0, 0, 5, 5]), ("A", prog_a), ("B", prog_b), ("A", prog_a)],
             seed=41)
    s.add(airpad, s.pad_layer("IAB", octave=0, size=4, bars_per_chord=2), gain=0.8, reverb=0.6)
    s.add(bell, s.arp_layer("IAB", [0, 3, 2, 10, 1, 3, 2, 13], step=0.5, octave=1, vel=0.38), pan=0.35,
          gain=0.55, reverb=0.5, echo=0.35)
    s.add(bass, s.bass_layer("AB", [(0, 3.8, 0, 0.75)]), gain=0.75, reverb=0.1)
    s.add(lead, s.melody_layer("B", R_CALM, octave=1, seed=12), pan=-0.2, gain=0.55, reverb=0.55, echo=0.35)
    s.add(flute, s.melody_layer("A", R_CALM, octave=1, seed=2), pan=-0.25, gain=0.6, reverb=0.55, echo=0.3)
    s.add("drums", s.drum_layer("AB", {"K": "X.........X.....", "r": "........X.......",
                                       "s": "..x...x...x...x."}), gain={"K": 0.7, "r": 0.7, "s": 0.7},
          pan={"r": 0.3, "s": -0.35}, reverb=0.35)
    return s


def song_zone4a():
    prog_a = [0, 0, 1, 1, 0, 0, 5, 4]   # i bII i … (frigio)
    prog_b = [5, 5, 1, 1, 3, 3, 4, 4]
    s = Song("zone4a", 104, 61 - 12, "phrygian",
             [("I", [0, 0, 1, 1]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [0, 1, 0, 1])], seed=51)
    s.add(pad, s.pad_layer("IABC", octave=-1, size=3), gain=0.5, reverb=0.5)
    s.add(bass, s.bass_layer("ABC", [(j * 0.5, 0.4, 0, 0.9 if j % 2 == 0 else 0.65) for j in range(8)]),
          gain=0.85, reverb=0.05)
    s.add(arp_square, s.arp_layer("IABC", [0, 1, 2, 1], step=0.25, octave=0, vel=0.4, size=3), pan=0.35,
          gain=0.55, reverb=0.2, echo=0.25)
    s.add(saw_lead, s.melody_layer("AB", R_CALM + R_DRIVE[:1], octave=1, seed=14), pan=-0.15, gain=0.9,
          reverb=0.4, echo=0.25)
    s.add(bell, s.melody_layer("C", R_CALM, octave=2, seed=6), pan=0.2, gain=0.5, reverb=0.6, echo=0.3)
    drums = {"K": "X.....X...X.....", "S": "....X.......X...", "h": "..x...x...x...x.", "r": "...........x..x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "t": "..........X.XtXT"}),
          gain={"K": 1.0, "S": 0.75, "h": 0.7, "r": 0.6, "t": 0.8, "T": 0.8},
          pan={"h": 0.3, "r": -0.3, "t": -0.25, "T": 0.25}, reverb=0.25)
    return s


def song_zone5a():
    prog_a = [0, 0, 5, 5, 3, 3, 4, 4]   # i VI iv V (menor armónica)
    prog_b = [3, 4, 0, 5, 3, 4, 4, 4]
    s = Song("zone5a", 132, 57 - 12, "harmonic",
             [("I", [0, 0, 5, 4]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [5, 5, 4, 4])], seed=61)
    s.add(pad, s.pad_layer("ABC", octave=-1, size=3), gain=0.45, reverb=0.45)
    s.add(bass_bright, s.bass_layer("IABC", [(j * 0.5, 0.4, 7 if j % 4 == 3 else 0, 0.9 if j % 2 == 0 else 0.7)
                                            for j in range(8)]), gain=0.8, reverb=0.05)
    s.add(arp_square, s.arp_layer("IABC", [0, 1, 2, 10, 2, 1, 0, 1], step=0.25, octave=1, vel=0.38, size=3),
          pan=-0.35, gain=0.55, reverb=0.2, echo=0.2)
    s.add(saw_lead, s.melody_layer("AB", R_DRIVE, octave=1, seed=17), pan=0.1, gain=0.95, reverb=0.35, echo=0.2)
    s.add(lead, s.melody_layer("C", R_DRIVE, octave=1, seed=19), pan=0.2, gain=0.8, reverb=0.35, echo=0.2)
    drums = {"B": "X...X...X...X...", "C": "....X.......X...", "h": "xxXxxxXxxxXxxxXx", "o": "..............X."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "S": "........x.xXXXXX"}),
          gain={"B": 0.95, "C": 0.85, "h": 0.6, "o": 0.6, "S": 0.7}, pan={"h": 0.3, "o": 0.3}, reverb=0.2)
    s.add("drums", s.drum_layer("I", {"B": "X...X...X...X...", "h": "..x...x...x...x."}), gain=0.8,
          pan={"h": 0.3}, reverb=0.2)
    return s


def song_zone1b():
    prog_a = [3, 4, 2, 5, 3, 4, 0, 0]     # IV V iii vi IV V I I
    prog_b = [5, 3, 0, 4, 5, 3, 1, 4]     # vi IV I V vi IV ii V
    s = Song("zone1b", 108, 65 - 12, "major",
             [("I", [0, 3, 0, 4]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [3, 4, 3, 4])], seed=23)
    s.add(pad, s.pad_layer("IABC", octave=0, size=4), gain=0.4, reverb=0.45)
    s.add(marimba, s.arp_layer("IABC", [0, 2, 10, 2, 1, 2, 10, 3], step=0.5, octave=0, vel=0.5), pan=0.35,
          gain=0.75, reverb=0.3, echo=0.2)
    s.add(bass, s.bass_layer("ABC", [(0, 0.9, 0, 0.9), (1, 0.45, 2, 0.6), (1.5, 0.45, 4, 0.65),
                                    (2, 0.9, 7, 0.75), (3, 0.45, 4, 0.6), (3.5, 0.45, 2, 0.6)]),
          gain=0.8, reverb=0.05)
    s.add(pluck, s.melody_layer("AB", R_BOUNCY + R_CALM[:2], octave=1, seed=31), pan=-0.2, gain=0.95,
          reverb=0.3, echo=0.25)
    s.add(lead, s.melody_layer("C", R_CALM, octave=1, seed=33), pan=-0.1, gain=0.7, reverb=0.35, echo=0.2)
    s.add("drums", s.drum_layer("ABC", {"K": "X.......X.x.....", "r": "....X.......X...",
                                        "s": "x.xxx.xxx.xxx.xx"},
                                fill={"K": "X.......X.......", "r": "....X.......X...", "t": "........x.x.XtXT"}),
          gain={"K": 0.95, "r": 0.85, "s": 0.75, "t": 0.8, "T": 0.8}, pan={"s": 0.4, "r": -0.2},
          reverb=0.2)
    s.add("drums", s.drum_layer("I", {"s": "x.x.x.x.x.x.x.x."}), gain=0.6, pan=0.4, reverb=0.2)
    return s


def song_zone1c():
    prog_a = [0, 6, 3, 0, 0, 6, 3, 4]     # I bVII IV I (mixolidio)
    prog_b = [3, 4, 5, 3, 1, 4, 6, 4]
    s = Song("zone1c", 124, 62 - 12, "mixolydian",
             [("I", [0, 6, 3, 0]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [5, 3, 6, 4])], seed=25)
    s.add(pad, s.pad_layer("IABC", octave=0, size=3), gain=0.45, reverb=0.4)
    s.add(pluck, s.arp_layer("IABC", [0, 1, 2, 10, 11, 10, 2, 1], step=0.5, octave=1, vel=0.45), pan=-0.4,
          gain=0.65, reverb=0.25, echo=0.2)
    s.add(bass_bright, s.bass_layer("ABC", [(j * 0.5, 0.4, 7 if j in (3, 6) else 0, 0.9 if j % 2 == 0 else 0.65)
                                           for j in range(8)]), gain=0.8, reverb=0.05)
    s.add(lead, s.melody_layer("AB", R_BOUNCY, octave=1, seed=41), pan=0.15, gain=0.85, reverb=0.3, echo=0.25)
    s.add(bell, s.melody_layer("C", R_CALM, octave=2, seed=43), pan=0.25, gain=0.6, reverb=0.45, echo=0.3)
    drums = {"K": "X...X...X...X...", "C": "....X.......X...", "h": "..x...x...x...x.", "s": "x.x.x.x.x.x.x.x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "C": "....X.......X.XX", "t": "..........x.XtTT"}),
          gain={"K": 0.95, "C": 0.85, "h": 0.75, "s": 0.55, "t": 0.8, "T": 0.8},
          pan={"h": 0.35, "s": -0.35, "t": -0.2, "T": 0.2}, reverb=0.15)
    s.add("drums", s.drum_layer("I", {"K": "X.......X.......", "h": "..x...x...x...x."}), gain=0.7,
          pan={"h": 0.35}, reverb=0.15)
    return s


def song_zone2b():
    prog_a = [0, 5, 3, 6, 0, 5, 4, 4]     # i VI iv VII (menor, montaña)
    prog_b = [3, 3, 0, 0, 5, 6, 4, 4]
    s = Song("zone2b", 112, 59 - 12, "minor",
             [("I", [0, 0, 5, 5]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [5, 6, 0, 0])], seed=33)
    s.add(airpad, s.pad_layer("IABC", octave=0, size=4), gain=0.75, reverb=0.55)
    s.add(bell, s.arp_layer("IABC", [0, 2, 3, 2, 10, 2, 3, 2], step=0.5, octave=1, vel=0.35), pan=0.35,
          gain=0.55, reverb=0.45, echo=0.3)
    s.add(bass, s.bass_layer("ABC", [(0, 1.4, 0, 0.9), (1.5, 0.5, 4, 0.65), (2, 1.4, 0, 0.85),
                                    (3.5, 0.5, 6, 0.6)]), gain=0.8, reverb=0.05)
    s.add(flute, s.melody_layer("AB", R_CALM + R_BOUNCY[2:], octave=1, seed=51), pan=-0.15, gain=0.9,
          reverb=0.5, echo=0.25)
    s.add(pluck, s.melody_layer("C", R_BOUNCY, octave=1, seed=53), pan=-0.25, gain=0.8, reverb=0.35, echo=0.2)
    drums = {"t": "X.....x...X.....", "T": "......X.......x.", "K": "X.........X.....", "s": "..x...x...x...x.",
             "r": "....x.......x..."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "T": "........XxXxXXXX"}),
          gain={"t": 0.85, "T": 0.75, "K": 0.85, "s": 0.7, "r": 0.6}, pan={"t": -0.3, "T": 0.3, "s": 0.4},
          reverb=0.3)
    return s


def song_zone3b():
    prog_a = [0, 1, 0, 0, 0, 1, 6, 0]     # i bII i i … (menor armónica, aire de desierto)
    prog_b = [3, 3, 1, 1, 5, 5, 4, 4]
    s = Song("zone3b", 96, 62 - 12, "harmonic",
             [("I", [0, 0, 1, 1]), ("A", prog_a), ("B", prog_b), ("A", prog_a)], seed=43)
    s.add(airpad, s.pad_layer("IAB", octave=-1, size=3, bars_per_chord=2), gain=0.75, reverb=0.6)
    s.add(pluck, s.arp_layer("IAB", [0, 1, 2, 1, 10, 2, 1, 2], step=0.5, octave=1, vel=0.4), pan=-0.35,
          gain=0.6, reverb=0.35, echo=0.3)
    s.add(bass, s.bass_layer("AB", [(0, 1.4, 0, 0.85), (1.5, 0.5, 0, 0.6), (2.5, 1.4, 4, 0.7)]), gain=0.8,
          reverb=0.08)
    s.add(flute, s.melody_layer("A", R_CALM, octave=1, seed=61), pan=0.15, gain=0.85, reverb=0.5, echo=0.3)
    s.add(bell, s.melody_layer("B", R_CALM, octave=2, seed=63), pan=0.25, gain=0.55, reverb=0.6, echo=0.35)
    s.add("drums", s.drum_layer("AB", {"t": "X..x..X...X.....", "r": "....X.......X..x", "s": "x.xxx.xxx.xxx.xx"},
                                fill={"t": "X..x..X...X.T.TT", "r": "....X.......X...", "s": "x.xxx.xxx.xxx.xx"}),
          gain={"t": 0.8, "r": 0.7, "s": 0.6, "T": 0.7}, pan={"t": -0.25, "r": 0.3, "s": 0.4, "T": 0.25},
          reverb=0.35)
    return s


def song_zone4b():
    prog_a = [0, 0, 5, 5, 6, 6, 4, 4]     # i VI VII V (menor)
    prog_b = [3, 3, 5, 5, 1, 1, 4, 4]
    s = Song("zone4b", 112, 53 - 12, "minor",
             [("I", [0, 0, 5, 4]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [0, 5, 0, 4])], seed=53)
    s.add(pad, s.pad_layer("IABC", octave=-1, size=3), gain=0.5, reverb=0.5)
    s.add(bass, s.bass_layer("IABC", [(j * 0.5, 0.4, 0, 1.0 if j % 4 == 0 else 0.7) for j in range(8)]),
          gain=0.85, reverb=0.05)
    s.add(arp_square, s.arp_layer("ABC", [0, 2, 1, 2, 10, 2, 1, 2], step=0.25, octave=0, vel=0.38, size=3),
          pan=-0.35, gain=0.55, reverb=0.2, echo=0.25)
    s.add(saw_lead, s.melody_layer("AB", R_DRIVE + R_CALM[:1], octave=1, seed=71), pan=0.15, gain=0.95,
          reverb=0.35, echo=0.25)
    s.add(bell, s.melody_layer("C", R_CALM, octave=2, seed=73), pan=0.2, gain=0.5, reverb=0.55, echo=0.3)
    drums = {"B": "X.....X.X.......", "S": "....X.......X...", "h": "x.x.x.x.x.x.x.x.", "t": "..............x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "t": "........X.XtX.TT"}),
          gain={"B": 0.95, "S": 0.8, "h": 0.6, "t": 0.85, "T": 0.85}, pan={"h": 0.3, "t": -0.25, "T": 0.25},
          reverb=0.25)
    s.add("drums", s.drum_layer("I", {"B": "X.......X.......", "t": "............X.t."}), gain=0.8,
          pan={"t": -0.25}, reverb=0.3)
    return s


def song_zone5b():
    prog_a = [0, 5, 3, 4, 0, 5, 1, 4]     # i VI iv V i VI ii° V (menor armónica)
    prog_b = [5, 5, 3, 3, 0, 0, 4, 4]
    s = Song("zone5b", 140, 60 - 12, "harmonic",
             [("I", [0, 0, 4, 4]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [5, 3, 4, 4])], seed=63)
    s.add(pad, s.pad_layer("ABC", octave=-1, size=3), gain=0.45, reverb=0.45)
    s.add(bass_bright, s.bass_layer("IABC", [(j * 0.25, 0.22, 7 if j % 8 == 6 else 0, 0.95 if j % 4 == 0 else 0.6)
                                            for j in range(16)]), gain=0.75, reverb=0.05)
    s.add(arp_square, s.arp_layer("IABC", [0, 2, 1, 10, 2, 1, 11, 2], step=0.25, octave=1, vel=0.36, size=3),
          pan=0.35, gain=0.5, reverb=0.2, echo=0.2)
    s.add(saw_lead, s.melody_layer("AB", R_DRIVE, octave=1, seed=81), pan=-0.1, gain=0.95, reverb=0.35, echo=0.2)
    s.add(bell, s.melody_layer("C", R_DRIVE[:2], octave=2, seed=83), pan=0.2, gain=0.55, reverb=0.5, echo=0.3)
    drums = {"B": "X...X...X...X...", "C": "....X.......X...", "h": "xxXxxxXxxxXxxxXx", "o": "......X.......X."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "S": "....x.x.xXxXXXXX", "t": "............X.XT"}),
          gain={"B": 1.0, "C": 0.85, "h": 0.55, "o": 0.55, "S": 0.7, "t": 0.8, "T": 0.8},
          pan={"h": 0.3, "o": 0.3, "t": -0.2, "T": 0.2}, reverb=0.2)
    s.add("drums", s.drum_layer("I", {"B": "X...X...X...X...", "h": "xxXxxxXxxxXxxxXx"}), gain=0.8,
          pan={"h": 0.3}, reverb=0.2)
    return s


def song_zone1d():
    prog_a = [0, 1, 4, 0, 5, 1, 3, 4]     # I II V I vi II IV V (lidio, aéreo)
    prog_b = [3, 1, 5, 4, 3, 1, 4, 4]
    s = Song("zone1d", 100, 65 - 12, "lydian",
             [("I", [0, 1, 0, 1]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [5, 1, 3, 4])], seed=27)
    s.add(airpad, s.pad_layer("IABC", octave=0, size=4), gain=0.7, reverb=0.55)
    s.add(bell, s.arp_layer("IABC", [0, 2, 10, 2, 3, 2, 10, 1], step=0.5, octave=1, vel=0.36), pan=-0.35,
          gain=0.55, reverb=0.45, echo=0.3)
    s.add(bass, s.bass_layer("ABC", [(0, 1.4, 0, 0.85), (1.5, 0.5, 4, 0.6), (2, 1.4, 7, 0.7),
                                    (3.5, 0.5, 4, 0.55)]), gain=0.8, reverb=0.05)
    s.add(lead, s.melody_layer("AB", R_CALM + R_BOUNCY[1:3], octave=1, seed=91), pan=0.15, gain=0.8,
          reverb=0.4, echo=0.3)
    s.add(marimba, s.melody_layer("C", R_BOUNCY, octave=1, seed=93), pan=0.25, gain=0.85, reverb=0.3)
    drums = {"K": "X.......X.......", "r": "....X.......X...", "s": "x.xxx.xxx.xxx.xx", "o": "..............x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "t": "..........x.XtXT"}),
          gain={"K": 0.85, "r": 0.75, "s": 0.7, "o": 0.5, "t": 0.75, "T": 0.75},
          pan={"s": 0.4, "r": -0.2, "o": 0.3, "t": -0.2, "T": 0.2}, reverb=0.25)
    s.add("drums", s.drum_layer("I", {"s": "x...x...x...x..."}), gain=0.55, pan=0.4, reverb=0.3)
    return s


def song_zone2c():
    prog_a = [0, 3, 6, 0, 0, 3, 4, 4]     # I IV bVII I (mixolidio, valle y bosque)
    prog_b = [5, 3, 0, 6, 5, 3, 4, 4]
    s = Song("zone2c", 104, 67 - 12, "mixolydian",
             [("I", [0, 6, 0, 6]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [3, 6, 0, 4])], seed=35)
    s.add(pad, s.pad_layer("IABC", octave=0, size=3), gain=0.45, reverb=0.45)
    s.add(marimba, s.arp_layer("IABC", [0, 1, 2, 1, 10, 2, 1, 2], step=0.5, octave=0, vel=0.5), pan=-0.35,
          gain=0.75, reverb=0.3, echo=0.2)
    s.add(bass, s.bass_layer("ABC", [(0, 0.9, 0, 0.9), (1, 0.45, 4, 0.6), (1.5, 0.45, 7, 0.6),
                                    (2, 0.9, 0, 0.8), (3, 0.9, 4, 0.65)]), gain=0.8, reverb=0.05)
    s.add(flute, s.melody_layer("AB", R_BOUNCY[:2] + R_CALM[1:3], octave=1, seed=95), pan=0.15, gain=0.9,
          reverb=0.45, echo=0.2)
    s.add(pluck, s.melody_layer("C", R_CALM, octave=1, seed=97), pan=0.3, gain=0.85, reverb=0.35, echo=0.25)
    drums = {"t": "X.....X...X.....", "T": "....x.......x...", "s": "x.xxx.xxx.xxx.xx", "K": "X.......X.......",
             "r": "....X.......X..."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "T": "........X.XxXXXX"}),
          gain={"t": 0.85, "T": 0.75, "s": 0.7, "K": 0.85, "r": 0.7}, pan={"t": -0.3, "T": 0.3, "s": 0.4, "r": -0.15},
          reverb=0.25)
    s.add("drums", s.drum_layer("I", {"t": "X.....X...X....."}), gain=0.7, pan=-0.3, reverb=0.3)
    return s


def song_zone3c():
    prog_a = [0, 0, 1, 1, 5, 5, 4, 4]     # I II vi V (lidio, cuevas de cristal)
    prog_b = [3, 3, 1, 1, 2, 2, 4, 4]
    s = Song("zone3c", 84, 64 - 12, "lydian", [("I", [0, 0, 1, 1]), ("A", prog_a), ("B", prog_b), ("A", prog_a)],
             seed=45)
    s.add(airpad, s.pad_layer("IAB", octave=-1, size=4, bars_per_chord=2), gain=0.8, reverb=0.65)
    s.add(bell, s.arp_layer("IAB", [0, 2, 3, 10, 12, 10, 3, 2], step=0.25, octave=1, vel=0.3, size=4), pan=0.35,
          gain=0.5, reverb=0.55, echo=0.4)
    s.add(bass, s.bass_layer("AB", [(0, 3.8, 0, 0.7)]), gain=0.75, reverb=0.1)
    s.add(flute, s.melody_layer("A", R_CALM, octave=1, seed=99), pan=-0.2, gain=0.7, reverb=0.6, echo=0.35)
    s.add(bell, s.melody_layer("B", R_CALM, octave=2, seed=101), pan=-0.25, gain=0.5, reverb=0.6, echo=0.4)
    s.add("drums", s.drum_layer("AB", {"K": "X.........x.....", "r": "........X.......", "s": "..x...x...x...x."}),
          gain={"K": 0.65, "r": 0.6, "s": 0.6}, pan={"r": -0.3, "s": 0.35}, reverb=0.4)
    return s


def song_zone4c():
    prog_a = [0, 0, 1, 0, 0, 0, 6, 1]     # i bII … (frigio, la plaga y el abismo)
    prog_b = [5, 5, 3, 3, 1, 1, 0, 0]
    s = Song("zone4c", 92, 50 - 12, "phrygian",
             [("I", [0, 0, 1, 0]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [3, 1, 5, 1])], seed=55)
    s.add(airpad, s.pad_layer("IABC", octave=0, size=3, bars_per_chord=2), gain=0.75, reverb=0.6)
    s.add(bass, s.bass_layer("IABC", [(0, 1.4, 0, 1.0), (1.5, 0.4, 0, 0.6), (2, 0.4, 1, 0.7), (2.5, 1.4, 0, 0.8)]),
          gain=0.85, reverb=0.05)
    s.add(arp_square, s.arp_layer("ABC", [0, 1, 2, 1, 0, 2, 1, 10], step=0.5, octave=0, vel=0.38, size=3),
          pan=0.35, gain=0.5, reverb=0.3, echo=0.35)
    s.add(saw_lead, s.melody_layer("AB", R_CALM, octave=1, seed=103), pan=-0.15, gain=0.85, reverb=0.45, echo=0.3)
    s.add(bell, s.melody_layer("C", R_CALM, octave=2, seed=105), pan=0.2, gain=0.5, reverb=0.6, echo=0.35)
    drums = {"B": "X.........X.....", "S": "........X.......", "r": "..x...x.....x.x.", "t": "...........x..x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "t": "........X.X.XtXT"}),
          gain={"B": 0.95, "S": 0.75, "r": 0.6, "t": 0.8, "T": 0.8}, pan={"r": 0.3, "t": -0.25, "T": 0.25},
          reverb=0.35)
    s.add("drums", s.drum_layer("I", {"B": "X...............", "r": "........x......."}), gain=0.75,
          pan={"r": 0.3}, reverb=0.4)
    return s


def song_zone5c():
    prog_a = [0, 0, 6, 6, 5, 5, 4, 4]     # i VII VI V (menor armónica, fundición)
    prog_b = [3, 3, 0, 0, 1, 1, 4, 4]
    s = Song("zone5c", 128, 59 - 12, "harmonic",
             [("I", [0, 0, 6, 4]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [5, 3, 1, 4])], seed=65)
    s.add(pad, s.pad_layer("ABC", octave=-1, size=3), gain=0.45, reverb=0.45)
    s.add(bass_bright, s.bass_layer("IABC", [(j * 0.5, 0.3, 7 if j in (3, 7) else 0, 0.95 if j % 2 == 0 else 0.7)
                                            for j in range(8)]), gain=0.8, reverb=0.05)
    s.add(arp_square, s.arp_layer("IABC", [0, 0, 2, 0, 1, 0, 2, 10], step=0.25, octave=1, vel=0.36, size=3),
          pan=0.35, gain=0.5, reverb=0.2, echo=0.2)
    s.add(lead, s.melody_layer("AB", R_DRIVE, octave=1, seed=107), pan=-0.1, gain=0.85, reverb=0.35, echo=0.2)
    s.add(saw_lead, s.melody_layer("C", R_DRIVE[1:], octave=1, seed=109), pan=0.15, gain=0.9, reverb=0.35,
          echo=0.2)
    drums = {"K": "X..X..X...X..X..", "C": "....X.......X...", "h": "x.xxx.xxx.xxx.xx", "r": "..x.......x....x"}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "S": "........xxXXxXXX"}),
          gain={"K": 0.95, "C": 0.85, "h": 0.55, "r": 0.6, "S": 0.7}, pan={"h": 0.3, "r": -0.3}, reverb=0.2)
    s.add("drums", s.drum_layer("I", {"K": "X..X..X...X..X..", "h": "x.xxx.xxx.xxx.xx"}), gain=0.75,
          pan={"h": 0.3}, reverb=0.2)
    return s


def song_dungeon1():
    prog_a = [0, 0, 5, 5, 3, 3, 4, 4]     # i VI iv v (dórico, las mazmorras)
    prog_b = [3, 3, 0, 0, 6, 6, 4, 4]
    s = Song("dungeon1", 76, 50 - 12, "dorian", [("I", [0, 0, 5, 5]), ("A", prog_a), ("B", prog_b), ("A", prog_a)],
             seed=81)
    s.add(airpad, s.pad_layer("IAB", octave=-1, size=3, bars_per_chord=2), gain=0.75, reverb=0.6)
    # Gotas: notas sueltas de marimba grave con mucho eco.
    s.add(marimba, s.arp_layer("IAB", [0, 2, 1, 10], step=1.0, octave=0, dur=0.6, vel=0.32, size=3), pan=-0.3,
          gain=0.6, reverb=0.55, echo=0.5)
    s.add(bass, s.bass_layer("AB", [(0, 1.8, 0, 0.85), (2.5, 1.3, 4, 0.55)]), gain=0.8, reverb=0.1)
    s.add(flute, s.melody_layer("A", R_CALM, octave=0, seed=111), pan=0.2, gain=0.65, reverb=0.6, echo=0.35)
    s.add(pluck, s.melody_layer("B", R_CALM, octave=0, seed=113), pan=-0.15, gain=0.75, reverb=0.5, echo=0.4)
    drums = {"B": "X..x............", "t": "..........x.....", "r": "............x..."}
    s.add("drums", s.drum_layer("AB", drums, fill={**drums, "t": "..........x.t.t."}),
          gain={"B": 0.8, "t": 0.6, "r": 0.4}, pan={"t": -0.3, "r": 0.3}, reverb=0.5)
    s.add("drums", s.drum_layer("I", {"B": "X..x............"}), gain=0.6, reverb=0.5)
    return s


def song_dungeon2():
    prog_a = [0, 0, 1, 1, 0, 0, 6, 4]     # i bII i VII V (menor armónica, lo más hondo)
    prog_b = [5, 5, 3, 3, 1, 1, 4, 4]
    s = Song("dungeon2", 70, 45 - 12, "harmonic",
             [("I", [0, 0, 1, 0]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [3, 1, 3, 4])], seed=83)
    s.add(airpad, s.pad_layer("IABC", octave=-1, size=3, bars_per_chord=2), gain=0.8, reverb=0.6)
    s.add(bass, s.bass_layer("IABC", [(0, 0.9, 0, 0.9), (1, 0.9, 0, 0.6), (2, 0.9, 1, 0.7), (3, 0.9, 0, 0.6)]),
          gain=0.8, reverb=0.08)
    s.add(marimba, s.arp_layer("ABC", [0, 1, 2, 1], step=1.0, octave=0, dur=0.7, vel=0.3, size=3), pan=0.3,
          gain=0.55, reverb=0.5, echo=0.45)
    s.add(lead, s.melody_layer("AB", R_CALM, octave=0, seed=117), pan=-0.15, gain=0.6, reverb=0.55, echo=0.3)
    s.add(flute, s.melody_layer("C", R_CALM, octave=0, seed=119), pan=0.2, gain=0.6, reverb=0.6, echo=0.35)
    drums = {"B": "X.......X.......", "t": "....x.......x...", "r": "..............x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "t": "....x...t.t.t.T."}),
          gain={"B": 0.85, "t": 0.65, "T": 0.6, "r": 0.4}, pan={"t": -0.25, "T": 0.25, "r": 0.3}, reverb=0.45)
    s.add("drums", s.drum_layer("I", {"B": "X.......X......."}), gain=0.65, reverb=0.5)
    return s


def song_peaks1():
    prog_a = [0, 0, 1, 1, 3, 3, 0, 0]     # I II IV I (lidio: aire libre, en lo alto)
    prog_b = [3, 4, 5, 5, 3, 1, 4, 4]
    s = Song("peaks1", 98, 62 - 12, "lydian",
             [("I", [0, 0, 1, 1]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [5, 3, 1, 4])], seed=91)
    s.add(airpad, s.pad_layer("IABC", octave=0, size=4, bars_per_chord=2), gain=0.75, reverb=0.6)
    s.add(bell, s.arp_layer("IABC", [0, 2, 3, 10, 2, 13, 3, 2], step=0.5, octave=1, vel=0.36), pan=0.35,
          gain=0.55, reverb=0.5, echo=0.35)
    s.add(bass, s.bass_layer("ABC", [(0, 1.4, 0, 0.85), (1.5, 0.9, 4, 0.6), (3, 0.9, 7, 0.55)]), gain=0.8,
          reverb=0.08)
    s.add(flute, s.melody_layer("AB", R_CALM + R_BOUNCY[:1], octave=1, seed=131), pan=-0.2, gain=0.85,
          reverb=0.5, echo=0.3)
    s.add(pluck, s.melody_layer("C", R_CALM, octave=1, seed=133), pan=0.2, gain=0.75, reverb=0.45, echo=0.3)
    drums = {"t": "X.....x...X.....", "T": "..........x.....", "s": "..x...x...x...x.", "K": "X.......X......."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "T": "........x.x.XxXX"}),
          gain={"t": 0.8, "T": 0.7, "s": 0.6, "K": 0.75}, pan={"t": -0.3, "T": 0.3, "s": 0.4}, reverb=0.4)
    s.add("drums", s.drum_layer("I", {"t": "X.......X......."}), gain=0.6, pan=-0.3, reverb=0.45)
    return s


def song_peaks2():
    prog_a = [0, 0, 6, 6, 5, 5, 4, 4]     # i VII VI v (menor: la tormenta se acerca)
    prog_b = [3, 3, 5, 5, 6, 6, 4, 4]
    s = Song("peaks2", 108, 57 - 12, "minor",
             [("I", [0, 0, 6, 6]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [5, 6, 3, 4])], seed=93)
    s.add(airpad, s.pad_layer("IABC", octave=-1, size=3, bars_per_chord=2), gain=0.8, reverb=0.6)
    s.add(bass, s.bass_layer("ABC", [(0, 0.7, 0, 0.9), (0.75, 0.25, 0, 0.6), (1.5, 0.5, 7, 0.7),
                                    (2, 0.7, 0, 0.85), (3, 0.45, 4, 0.7), (3.5, 0.45, 6, 0.65)]),
          gain=0.85, reverb=0.05)
    s.add(marimba, s.arp_layer("IABC", [0, 1, 2, 10, 2, 1], step=0.5, octave=0, vel=0.4, size=3), pan=0.3,
          gain=0.6, reverb=0.4, echo=0.3)
    s.add(lead, s.melody_layer("AB", R_CALM + R_DRIVE[:1], octave=1, seed=137), pan=-0.15, gain=0.75,
          reverb=0.45, echo=0.25)
    s.add(flute, s.melody_layer("C", R_CALM, octave=1, seed=139), pan=0.2, gain=0.75, reverb=0.55, echo=0.3)
    drums = {"B": "X.....x...X.....", "t": "....x.......x...", "T": "..............x.", "s": "x.x.x.x.x.x.x.x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "T": "........t.t.TtTT"}),
          gain={"B": 0.85, "t": 0.7, "T": 0.65, "s": 0.5}, pan={"t": -0.3, "T": 0.3, "s": 0.4}, reverb=0.4)
    s.add("drums", s.drum_layer("I", {"B": "X.......X......."}), gain=0.6, reverb=0.5)
    return s


# --- Temas de los jefes ------------------------------------------------------
# Melodías escritas a mano: un texto por compás con «grado:duración» (en
# pulsos; r = silencio). Los grados son de la escala, no del acorde.

def song_boss_charger():
    """Embestida (25): una corrida de toros. Aire español (frigio mayor), trompetas,
    palmas y castañuelas; tenso, pero todavía festivo."""
    prog_a = [0, 0, 1, 1, 0, 0, 1, 0]
    prog_b = [3, 3, 1, 0, 3, 3, 1, 1]
    s = Song("boss_charger", 126, 64 - 12, "hijaz",
             [("I", [0, 0, 1, 0]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [0, 1, 0, 1])], seed=201)
    tune = {
        "A": ["4:1.5 5:.25 4:.25 2:1 1:.5 2:.5", "0:3 r:1", "1:1.5 2:.25 1:.25 3:1 2:.5 3:.5", "5:2 3:1 r:1",
              "4:1.5 5:.25 4:.25 7:1 6:.5 5:.5", "4:3 r:1", "5:.5 4:.5 3:.5 2:.5 1:1 3:1", "0:3 r:1"],
        "B": ["7:1 r:.5 7:.5 8:.5 7:.5 5:1", "3:2 r:.5 5:.5 6:.5 5:.5", "5:1 3:1 1:1 3:1", "2:1 4:2 r:1",
              "7:1 r:.5 7:.5 9:.5 8:.5 7:1", "10:2 r:.5 9:.5 8:.5 7:.5", "8:1 7:.5 5:.5 3:1 5:1", "8:3 r:1"],
        "C": ["0:.5 0:.25 0:.25 2:.5 0:.5 4:2", "1:.5 1:.25 1:.25 3:.5 1:.5 5:2"],
    }
    s.add(pad, s.pad_layer("IABC", octave=-1, size=3), gain=0.4, reverb=0.4)
    s.add(pluck, s.arp_layer("IABC", [0, 2, 10, 2, 1, 2, 10, 1], step=0.5, octave=0, vel=0.55, size=3), pan=-0.35,
          gain=0.75, reverb=0.2)
    s.add(bass_bright, s.bass_layer("ABC", [(0, 0.7, 0, 0.95), (1.5, 0.4, 4, 0.7), (2, 0.7, 0, 0.85),
                                           (3, 0.4, 4, 0.7), (3.5, 0.4, 7, 0.65)]), gain=0.8, reverb=0.05)
    s.add(brass, s.phrase_layer(tune, octave=1), pan=0.1, gain=0.95, reverb=0.35, echo=0.12)
    s.add(brass, s.phrase_layer({"E": tune["A"], "B": tune["B"]}, octave=1, shift=-2, vel=0.7), pan=0.35, gain=0.6,
          reverb=0.35)
    drums = {"K": "X.....X.X.......", "C": "....X..x....X.x.", "r": "x.xxx.x.x.xxx.xx", "t": "X.....x.X.....x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "r": "xxxxx.xxxxxxXxXx", "T": "............X.XX"}),
          gain={"K": 0.95, "C": 0.9, "r": 0.55, "t": 0.6, "T": 0.7}, pan={"C": 0.25, "r": -0.35, "t": -0.2, "T": 0.2},
          reverb=0.2)
    s.add("drums", s.drum_layer("I", {"C": "X..x..X...X.X...", "t": "X.......X......."}), gain=0.8, reverb=0.3)
    return s


def song_boss_devourer():
    """Devorador (50): el glotón del bosque. Pesado y con guasa: caña grave que
    camina a pisotones, marimba y toms de selva."""
    prog_a = [0, 0, 3, 0, 0, 0, 6, 4]
    prog_b = [3, 3, 0, 0, 6, 6, 4, 4]
    s = Song("boss_devourer", 106, 50 - 12, "dorian",
             [("I", [0, 0, 0, 4]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [0, 6, 3, 4])], seed=203)
    tune = {
        "A": ["0:.75 0:.25 2:.5 3:.5 4:1 r:1", "4:.5 3:.5 2:.5 3:.5 0:1 r:1", "3:.75 3:.25 5:.5 6:.5 7:1 r:1",
              "7:.5 6:.5 4:.5 2:.5 0:1 r:1", "0:.75 0:.25 2:.5 3:.5 4:1 r:1", "7:1 6:.5 4:.5 2:1 r:1",
              "6:.75 6:.25 8:.5 9:.5 8:.5 6:.5 r:1", "4:1 6:.5 5:.5 4:1 r:1"],
        "B": ["7:1.5 5:.5 3:1 5:1", "7:1.5 8:.5 7:1 r:1", "4:1.5 2:.5 0:1 2:1", "4:3 r:1",
              "6:1.5 8:.5 10:1 8:1", "6:2 8:1 r:1", "8:1.5 6:.5 4:1 6:1", "4:2 r:2"],
    }
    s.add(pad, s.pad_layer("ABC", octave=0, size=3, bars_per_chord=1), gain=0.35, reverb=0.45)
    # Pasos de gigante.
    s.add(bass, s.bass_layer("IABC", [(0, 0.8, 0, 1.0), (1, 0.4, 4, 0.7), (2, 0.8, 0, 0.9), (2.75, 0.25, 6, 0.6),
                                     (3, 0.8, 4, 0.75)], octave=-1), gain=0.95, reverb=0.08)
    s.add(reed, s.phrase_layer(tune, octave=1), pan=-0.1, gain=0.95, reverb=0.3, echo=0.12)
    s.add(marimba, s.phrase_layer({"E": tune["A"], "B": tune["B"]}, octave=2, vel=0.7), pan=0.3, gain=0.65,
          reverb=0.35)
    s.add(marimba, s.arp_layer("ABC", [0, 10, 2, 1, 10, 2, 0, 2], step=0.5, octave=1, vel=0.45, size=3), pan=0.4,
          gain=0.7, reverb=0.3, echo=0.15)
    drums = {"B": "X.......X.......", "t": "X..x..x.X..x..x.", "T": "....X.......X.x.", "r": "..x...x...x...x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "T": "....X...X.XxXXXX"}),
          gain={"B": 1.0, "t": 0.75, "T": 0.75, "r": 0.5}, pan={"t": -0.3, "T": 0.3, "r": 0.4}, reverb=0.25)
    s.add("drums", s.drum_layer("I", {"B": "X.......X.......", "t": "............x.x."}), gain=0.9, reverb=0.35)
    return s


def song_boss_worm():
    """Gusano de arena (75): acecha bajo el desierto. Cuerdas cortas que reptan
    por semitonos, tambores de mano y una caña que serpentea."""
    prog_a = [0, 0, 1, 0, 0, 0, 3, 1]
    prog_b = [3, 3, 0, 0, 1, 1, 3, 1]
    s = Song("boss_worm", 116, 57 - 12, "hijaz",
             [("I", [0, 0, 1, 0]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [0, 0, 1, 1])], seed=205)
    tune = {
        "A": ["0:1 1:.5 0:.5 2:1 1:1", "0:3 r:1", "1:1 2:.5 3:.5 5:1 3:1", "2:1 1:.5 0:.5 0:1 r:1",
              "4:1 5:.5 4:.5 2:1 4:1", "7:3 r:1", "7:1 6:.5 5:.5 3:1 5:1", "5:1 3:1 1:1 r:1"],
        "B": ["7:2 8:.5 7:.5 5:1", "3:3 r:1", "4:2 5:.5 4:.5 2:1", "0:3 r:1",
              "1:.5 3:.5 5:1 8:1 5:1", "3:2 5:1 r:1", "10:1 9:.5 8:.5 7:1 5:1", "8:2 r:2"],
    }
    creep = [(0, 0.2, 0, 0.95), (0.5, 0.2, 0, 0.6), (0.75, 0.2, 0, 0.6), (1.5, 0.2, 1, 0.85), (2, 0.2, 0, 0.75),
             (2.5, 0.2, 0, 0.6), (3, 0.2, 1, 0.85), (3.5, 0.2, 2, 0.7)]
    s.add(airpad, s.pad_layer("IABC", octave=-1, size=3, bars_per_chord=2), gain=0.65, reverb=0.6)
    s.add(strings, s.bass_layer("IABC", creep, octave=-1), pan=-0.25, gain=0.9, reverb=0.25)
    s.add(strings, s.bass_layer("BC", creep, octave=0), pan=0.3, gain=0.55, reverb=0.3)
    s.add(bass, s.bass_layer("ABC", [(0, 1.4, 0, 0.9), (1.5, 1.4, 0, 0.75), (3, 0.9, 0, 0.75)], octave=-1),
          gain=0.7, reverb=0.05)
    s.add(reed, s.phrase_layer(tune, octave=1), pan=0.1, gain=0.8, reverb=0.45, echo=0.25)
    s.add(pluck, s.phrase_layer({"E": tune["A"], "B": tune["B"]}, octave=1, delay=0.5, vel=0.55), pan=-0.35, gain=0.7,
          reverb=0.4, echo=0.25)
    drums = {"B": "X.....x.........", "t": "X..x..X.x.X..xx.", "T": "....x.......X..x", "s": "x.xxx.xxx.xxx.xx"}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "T": "....x.x.XxXxXXXX"}),
          gain={"B": 0.95, "t": 0.75, "T": 0.65, "s": 0.55}, pan={"t": -0.25, "T": 0.3, "s": 0.4}, reverb=0.3)
    s.add("drums", s.drum_layer("I", {"t": "X.....x...X....."}), gain=0.7, reverb=0.45)
    return s


def song_boss_jailer():
    """Carcelero (100): suspense en lo hondo de las catacumbas. Marcha fúnebre con
    coro grave, campana que tañe, cadenas y un reloj que no para."""
    prog_a = [0, 0, 5, 5, 3, 3, 4, 0]
    prog_b = [1, 1, 0, 0, 1, 1, 4, 4]
    s = Song("boss_jailer", 74, 50 - 12, "harmonic",
             [("I", [0, 0, 1, 0]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [0, 5, 1, 4])], seed=207)
    tune = {
        "A": ["4:3 3:1", "2:3 r:1", "5:2 7:2", "5:3 r:1", "7:2 5:1 4:1", "3:3 r:1", "6:2 8:2", "7:3 r:1"],
        "B": ["8:2 5:2", "3:3 r:1", "2:2 4:2", "0:3 r:1", "5:2 3:2", "1:3 r:1", "4:2 6:2", "8:3 r:1"],
    }
    s.add(airpad, s.pad_layer("IABC", octave=0, size=3, bars_per_chord=1), gain=0.6, reverb=0.65)
    s.add(choir, s.phrase_layer(tune, octave=1), pan=-0.1, gain=1.0, reverb=0.65, echo=0.15)
    s.add(choir, s.phrase_layer({"E": tune["A"], "B": tune["B"]}, octave=1, shift=-2, vel=0.7), pan=0.25, gain=0.7,
          reverb=0.65)
    s.add(cello, s.bass_layer("ABC", [(0, 1.9, 0, 0.9), (2, 1.4, 0, 0.7), (3.5, 0.45, 1, 0.6)], octave=0),
          pan=0.15, gain=0.75, reverb=0.4)
    s.add(bass, s.bass_layer("IABC", [(0, 1.8, 0, 0.95), (2, 1.8, 0, 0.7)], octave=0), gain=0.6, reverb=0.08)
    # El reloj: dos notas de púa apagada que se alternan.
    s.add(marimba, s.arp_layer("IABC", [10, 1], step=0.5, octave=0, vel=0.26, size=3), pan=0.35, gain=0.6, reverb=0.5,
          echo=0.3)
    s.add(toll, [(i * 4, 4, s.note(0, 1), 0.8) for i, b in s.bars_in("IABC") if b[2] % 4 == 0], pan=-0.3, gain=0.75,
          reverb=0.6)
    drums = {"B": "X..x....X.......", "t": "....x.......x.x.", "c": "..............x.", "S": "............x..."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "t": "....x...x.x.xXxX", "c": "......x...x....."}),
          gain={"B": 0.95, "t": 0.7, "c": 0.6, "S": 0.35}, pan={"t": -0.25, "c": 0.4, "S": 0.1}, reverb=0.45)
    s.add("drums", s.drum_layer("I", {"B": "X..x............", "c": "..........x....."}), gain=0.75, reverb=0.55)
    return s


def song_boss_condor():
    """Cóndor (125): combate aéreo en plena tormenta. Heroico y al galope, con
    trompas, flauta que planea, viento y truenos de timbal."""
    prog_a = [0, 5, 6, 0, 0, 5, 6, 4]
    prog_b = [3, 3, 0, 0, 5, 6, 4, 4]
    s = Song("boss_condor", 128, 52 - 12, "minor",
             [("I", [0, 0, 5, 6]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [5, 6, 0, 4])], seed=209)
    tune = {
        "A": ["0:1 4:2 3:.5 2:.5", "5:1.5 4:.5 5:1 7:1", "6:1.5 5:.5 6:1 8:1", "7:3 r:1",
              "7:1 11:2 10:.5 9:.5", "9:1.5 8:.5 7:1 9:1", "8:1.5 7:.5 6:1 8:1", "8:2 6:1 r:1"],
        "B": ["7:2 5:1 7:1", "10:3 9:1", "9:1.5 8:.5 7:1 4:1", "7:3 r:1",
              "9:1 7:1 5:1 7:1", "10:1 8:1 6:1 8:1", "11:2 8:2", "6:1 8:1 4:1 r:1"],
        "C": ["12:1 11:.5 9:.5 7:1 9:1", "13:1 12:.5 10:.5 8:1 10:1", "14:2 11:1 9:1", "8:1 11:2 r:1"],
    }
    s.add(airpad, s.pad_layer("IABC", octave=0, size=3), gain=0.6, reverb=0.55)
    s.add(wind, [(i * 4, 14, 60 + (b[2] % 8), 0.8) for i, b in s.bars_in("IABC") if b[2] % 4 == 0], pan=-0.2,
          gain=0.5, reverb=0.4)
    s.add(strings, s.bass_layer("ABC", [(b + o, 0.2, st, v) for b in range(4) for o, st, v in
                                        ((0, 0, 0.9), (0.5, 0, 0.6), (0.75, 2 if b % 2 else 4, 0.65))], octave=0),
          pan=0.3, gain=0.65, reverb=0.25)
    s.add(bass, s.bass_layer("ABC", [(0, 0.45, 0, 0.95), (0.75, 0.25, 0, 0.6), (1, 0.45, 0, 0.75), (2, 0.45, 0, 0.9),
                                    (2.75, 0.25, 0, 0.6), (3, 0.9, 4, 0.75)], octave=-1), gain=0.8, reverb=0.05)
    s.add(brass, s.phrase_layer({"A": tune["A"], "B": tune["B"]}, octave=1), pan=-0.1, gain=1.0, reverb=0.45, echo=0.12)
    s.add(flute, s.phrase_layer({"E": tune["A"], "C": tune["C"], "D": tune["B"]}, octave=1), pan=0.2,
          gain=0.8, reverb=0.5, echo=0.25)
    drums = {"B": "X.....X.X.......", "t": "x.xxx.xxx.xxx.xx", "T": "....X.......X...", "S": "....X.......X..."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "T": "....X...XxXxXXXX"}),
          gain={"B": 1.0, "t": 0.5, "T": 0.75, "S": 0.5}, pan={"t": -0.3, "T": 0.3}, reverb=0.3)
    s.add("drums", s.drum_layer("I", {"B": "X...............", "t": "........x.x.xxxx"}), gain=0.8, reverb=0.45)
    return s


def song_boss_yeti():
    """Yeti (150): una mole entre la nieve. Lento y aplastante: golpes de bombo,
    trompas graves, cuerdas y campanitas de hielo por encima."""
    prog_a = [0, 0, 5, 5, 3, 3, 6, 4]
    prog_b = [5, 6, 0, 0, 5, 6, 4, 4]
    s = Song("boss_yeti", 96, 55 - 12, "minor",
             [("I", [0, 0, 5, 4]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [0, 3, 5, 4])], seed=211)
    tune = {
        "A": ["0:1.5 0:.5 2:1 3:1", "4:3 r:1", "5:1.5 5:.5 7:1 5:1", "9:2 7:1 r:1",
              "7:1.5 7:.5 5:1 3:1", "5:3 r:1", "6:1.5 6:.5 8:1 6:1", "4:3 r:1"],
        "B": ["5:1 7:1 9:2", "8:1 6:1 10:2", "9:1 8:.5 7:.5 4:2", "7:3 r:1",
              "9:1 7:1 5:2", "10:1 8:1 6:2", "8:1.5 6:.5 4:1 6:1", "8:3 r:1"],
    }
    s.add(airpad, s.pad_layer("IABC", octave=0, size=3), gain=0.6, reverb=0.55)
    s.add(musicbox, s.arp_layer("IABC", [0, 2, 1, 10, 2, 1, 10, 2], step=0.5, octave=1, vel=0.4, size=3), pan=0.35,
          gain=0.6, reverb=0.5, echo=0.3)
    s.add(strings, s.bass_layer("ABC", [(0, 0.35, 0, 1.0), (0.5, 0.35, 0, 0.8), (1.5, 0.35, 0, 0.75), (2, 0.35, 0, 0.95),
                                       (3, 0.35, 4, 0.8), (3.5, 0.35, 2, 0.75)], octave=0), pan=-0.25, gain=0.85,
          reverb=0.25)
    s.add(bass, s.bass_layer("IABC", [(0, 0.9, 0, 1.0), (2, 0.9, 0, 0.9), (3, 0.9, 4, 0.7)], octave=-1), gain=0.85,
          reverb=0.05)
    s.add(brass, s.phrase_layer(tune, octave=1), pan=0.0, gain=1.0, reverb=0.45, echo=0.1)
    s.add(brass, s.phrase_layer({"E": tune["A"], "B": tune["B"]}, octave=0, vel=0.8), pan=-0.3, gain=0.6, reverb=0.4)
    drums = {"B": "X.X.....X.X.....", "S": "....X.......X...", "t": "..............xx", "i": "x.x.x.x.x.x.x.x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "t": "........X.XxXXXX"}),
          gain={"B": 1.1, "S": 0.75, "t": 0.85, "i": 0.5}, pan={"t": -0.25, "i": 0.4}, reverb=0.3)
    s.add("drums", s.drum_layer("I", {"B": "X.......X.......", "i": "x...x...x...x..."}), gain=0.9, reverb=0.45)
    return s


def song_boss_hydra():
    """Hidra (175): varias cabezas a la vez. Tres voces se contestan el mismo motivo
    desde sitios distintos, sobre un pulso frigio y corrompido."""
    prog_a = [0, 0, 1, 1, 0, 0, 5, 1]
    prog_b = [5, 5, 6, 6, 3, 3, 1, 1]
    s = Song("boss_hydra", 130, 59 - 12, "phrygian",
             [("I", [0, 0, 1, 0]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [0, 1, 0, 1])], seed=213)
    tune = {
        "A": ["4:2 2:1 4:1", "2:3 r:1", "5:2 3:1 5:1", "1:3 r:1", "7:2 4:1 5:1", "4:3 r:1", "9:2 7:1 9:1", "8:2 5:1 r:1"],
        "B": ["9:1 8:.5 7:.5 5:1 7:1", "9:3 r:1", "10:1 9:.5 8:.5 6:1 8:1", "10:3 r:1",
              "10:1 9:.5 7:.5 7:1 5:1", "3:3 r:1", "8:1 7:.5 5:.5 3:1 5:1", "8:3 r:1"],
    }
    s.add(pad, s.pad_layer("ABC", octave=-1, size=3), gain=0.4, reverb=0.5)
    # Las tres cabezas.
    for at, octave, step, pan, instrument in ((0, 1, 0, -0.7, arp_square), (1.25, 1, 2, 0.7, arp_square),
                                              (2.5, 0, 0, 0.0, strings)):
        s.add(instrument, s.bass_layer("IABC", [(at, 0.22, step, 0.9), (at + 0.25, 0.22, step + 2, 0.75),
                                               (at + 0.5, 0.22, step + 4, 0.75), (at + 0.75, 0.35, step + 2, 0.8)],
                                      octave=octave), pan=pan, gain=0.75, reverb=0.3, echo=0.15)
    s.add(bass_bright, s.bass_layer("ABC", [(j * 0.5, 0.4, 0, 0.95 if j in (0, 3, 6) else 0.6) for j in range(8)],
                                   octave=-1), gain=0.6, reverb=0.05)
    s.add(saw_lead, s.phrase_layer(tune, octave=1), pan=-0.05, gain=1.6, reverb=0.4, echo=0.2)
    s.add(saw_lead, s.phrase_layer({"E": tune["A"], "B": tune["B"]}, octave=1, shift=-2, vel=0.7), pan=0.3, gain=0.9,
          reverb=0.4)
    drums = {"B": "X.....X.....X...", "S": "....X.......X...", "h": "x.x.x.x.x.x.x.x.", "t": "..........x..x.."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "T": "........X.XxXXXX"}),
          gain={"B": 1.0, "S": 0.8, "h": 0.45, "t": 0.7, "T": 0.8}, pan={"h": 0.3, "t": -0.3, "T": 0.25}, reverb=0.25)
    s.add("drums", s.drum_layer("I", {"B": "X.....X.....X..."}), gain=0.85, reverb=0.35)
    return s


def song_boss_origin():
    """Merodeador (200, fuera): la nave que flota sobre la plaza. Coro amenazante,
    metales, un pulso eléctrico que no cesa y golpes de metal."""
    prog_a = [0, 0, 5, 5, 0, 0, 1, 4]
    prog_b = [3, 3, 0, 0, 5, 3, 4, 4]
    s = Song("boss_origin", 136, 54 - 12, "harmonic",
             [("I", [0, 0, 1, 4]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [0, 1, 0, 4])], seed=215)
    tune = {
        "A": ["0:3 4:1", "7:2 6:1 4:1", "9:2 7:1 5:1", "7:3 r:1", "7:3 4:1", "9:2 8:1 7:1", "8:2 5:1 3:1", "6:2 8:1 r:1"],
        "B": ["10:1.5 9:.5 7:1 5:1", "7:3 r:1", "9:1.5 8:.5 7:1 4:1", "2:3 r:1",
              "5:1 7:1 9:2", "10:1 9:1 7:2", "8:1 6:1 8:1 11:1", "11:2 r:2"],
        "C": ["7:4", "8:4", "9:2 7:2", "6:4"],
    }
    s.add(pad, s.pad_layer("ABC", octave=0, size=3), gain=0.35, reverb=0.5)
    s.add(arp_square, s.arp_layer("IABC", [0, 0, 2, 0, 1, 0, 10, 0], step=0.25, octave=1, vel=0.38, size=3), pan=0.4,
          gain=0.55, reverb=0.2, echo=0.2)
    s.add(bass_bright, s.bass_layer("IABC", [(j * 0.5, 0.4, 0, 0.95 if j % 2 == 0 else 0.65) for j in range(8)],
                                   octave=-1), gain=0.8, reverb=0.05)
    s.add(choir, s.phrase_layer(tune, octave=1), pan=-0.15, gain=0.95, reverb=0.55)
    s.add(brass, s.phrase_layer({"E": tune["A"], "B": tune["B"]}, octave=1), pan=0.15, gain=0.85, reverb=0.4, echo=0.12)
    s.add(brass, s.bass_layer("ABC", [(0, 0.4, 0, 1.0), (0.75, 0.25, 0, 0.7), (1.5, 0.4, 2, 0.8)], octave=0), pan=-0.35,
          gain=0.55, reverb=0.35)
    drums = {"B": "X...X...X...X...", "S": "....X.......X...", "m": "X.........x.....", "h": "..x...x...x...x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "t": "........X.XxXxXx", "T": "..............XX"}),
          gain={"B": 1.0, "S": 0.75, "m": 0.5, "h": 0.5, "t": 0.8, "T": 0.8},
          pan={"m": -0.35, "h": 0.3, "t": -0.25, "T": 0.25}, reverb=0.25)
    s.add("drums", s.drum_layer("I", {"B": "X.......X.......", "m": "X..............."}), gain=0.8, reverb=0.4)
    return s


def song_boss_first_cube():
    """Cubo Invasor (200, dentro): el último combate, el más rápido de todos. Es la
    melodía del primer nivel (zone1a: misma tónica, mismo motivo) vuelta oscura."""
    prog_a = [0, 4, 5, 3] * 2
    prog_b = [3, 4, 0, 5, 1, 4, 0, 0]
    s = Song("boss_first_cube", 150, 67 - 12, "harmonic",
             [("I", [0, 0, 5, 4]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [3, 5, 1, 4])], seed=217)
    s.add(choir, s.pad_layer("ABC", octave=0, size=3), pan=-0.1, gain=0.4, reverb=0.5)
    s.add(bass_bright, s.bass_layer("IABC", [(j * 0.25, 0.22, 7 if j in (6, 14) else 0, 0.95 if j % 4 == 0 else 0.6)
                                            for j in range(16)]), gain=0.65, reverb=0.05)
    s.add(arp_square, s.arp_layer("IABC", [0, 1, 2, 10, 2, 1], step=0.25, octave=0, vel=0.38, size=3), pan=-0.4,
          gain=0.55, reverb=0.2, echo=0.15)
    s.add(strings, s.bass_layer("ABC", [(0, 0.3, 0, 1.0), (0.75, 0.3, 0, 0.8), (1.5, 0.3, 0, 0.9), (2.5, 0.3, 2, 0.8),
                                       (3, 0.3, 4, 0.9), (3.5, 0.3, 2, 0.75)], octave=-1), pan=0.35, gain=0.7,
          reverb=0.2)
    # Misma semilla que la melodía de zone1a: el mismo motivo, en menor y una octava más grave.
    s.add(saw_lead, s.melody_layer("AB", R_BOUNCY, octave=0, seed=5), pan=0.1, gain=1.6, reverb=0.35, echo=0.18)
    s.add(brass, s.melody_layer("B", R_BOUNCY, octave=0, seed=5), pan=-0.2, gain=0.65, reverb=0.35)
    s.add(brass, s.phrase_layer({"C": ["7:3 5:1", "9:3 7:1", "8:2 5:2", "6:3 4:1"]}, octave=0), pan=0.0, gain=1.0,
          reverb=0.45)
    # Las dos notas con las que despierta.
    s.add(toll, s.phrase_layer({"I": ["0:2 4:2"]}, octave=0), pan=0.0, gain=0.8, reverb=0.5)
    drums = {"B": "X...X...X...X...", "S": "....X.......X..x", "h": "xxXxxxXxxxXxxxXx", "m": "X..............."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "S": "....X.x.XxXxXXXX", "T": "............X.XX"}),
          gain={"B": 1.05, "S": 0.8, "h": 0.42, "m": 0.45, "T": 0.8}, pan={"h": 0.3, "m": -0.3, "T": 0.2}, reverb=0.2)
    s.add("drums", s.drum_layer("I", {"B": "X...X...X...X...", "h": "..x...x...x...x."}), gain=0.85, reverb=0.3)
    return s


# --- Zona VI: el reino del hielo ----------------------------------------------

def song_ice1():
    """126-137: primeras nieves, lagos y glaciares. Quieto y brillante: caja de
    música, viento flojo y una flauta sola."""
    prog_a = [0, 0, 5, 5, 2, 2, 6, 6]     # i VI III VII (menor)
    prog_b = [3, 3, 0, 0, 5, 6, 4, 4]
    s = Song("ice1", 90, 64 - 12, "minor",
             [("I", [0, 0, 5, 5]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [5, 6, 2, 4])], seed=221)
    s.add(airpad, s.pad_layer("IABC", octave=0, size=4, bars_per_chord=1), gain=0.65, reverb=0.65)
    s.add(wind, [(i * 4, 14, 66 + (b[2] % 8), 0.7) for i, b in s.bars_in("IABC") if b[2] % 4 == 0], pan=0.3,
          gain=0.32, reverb=0.4)
    s.add(musicbox, s.arp_layer("IABC", [0, 2, 10, 3, 1, 2, 11, 2], step=0.5, octave=1, vel=0.5), pan=0.3, gain=0.85,
          reverb=0.5, echo=0.35)
    s.add(bass, s.bass_layer("ABC", [(0, 1.9, 0, 0.85), (2, 1.4, 4, 0.6), (3.5, 0.45, 7, 0.5)]), gain=0.8, reverb=0.08)
    s.add(flute, s.melody_layer("AB", R_CALM, octave=1, seed=223), pan=-0.2, gain=0.8, reverb=0.55, echo=0.3)
    s.add(marimba, s.melody_layer("C", R_CALM, octave=1, seed=225), pan=-0.1, gain=0.8, reverb=0.45, echo=0.3)
    drums = {"K": "X.........x.....", "i": "x...x.x.x...x.x.", "r": "........X......."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "t": "..........x.x.x."}),
          gain={"K": 0.75, "i": 0.55, "r": 0.5, "t": 0.55}, pan={"i": 0.4, "r": -0.3, "t": -0.2}, reverb=0.4)
    s.add("drums", s.drum_layer("I", {"i": "x.......x......."}), gain=0.5, pan=0.35, reverb=0.5)
    return s


def song_ice2():
    """138-149: la fortaleza, la ventisca y la guarida. El frío ya aprieta: cuerdas
    que empujan, ráfagas de viento, toms y trompa."""
    prog_a = [0, 6, 5, 6, 0, 6, 3, 4]     # i VII VI VII … iv v (menor)
    prog_b = [5, 5, 6, 6, 3, 3, 4, 4]
    s = Song("ice2", 118, 54 - 12, "minor",
             [("I", [0, 0, 5, 6]), ("A", prog_a), ("B", prog_b), ("A", prog_a), ("C", [5, 3, 6, 4])], seed=227)
    s.add(airpad, s.pad_layer("IABC", octave=0, size=3), gain=0.6, reverb=0.55)
    s.add(wind, [(i * 4, 7, 62 + 3 * (b[2] % 4), 0.9) for i, b in s.bars_in("IABC") if b[2] % 2 == 0], pan=-0.3,
          gain=0.42, reverb=0.4)
    s.add(strings, s.arp_layer("ABC", [0, 0, 2, 0, 1, 0, 2, 1], step=0.5, octave=0, dur=0.25, vel=0.7, size=3), pan=-0.3,
          gain=0.75, reverb=0.25)
    s.add(musicbox, s.arp_layer("IABC", [10, 2, 1, 2], step=0.5, octave=1, vel=0.42, size=3), pan=0.35, gain=0.6,
          reverb=0.45, echo=0.3)
    s.add(bass, s.bass_layer("ABC", [(0, 0.7, 0, 0.9), (0.75, 0.25, 0, 0.6), (1.5, 0.5, 4, 0.7), (2, 0.7, 0, 0.85),
                                    (3, 0.45, 7, 0.65), (3.5, 0.45, 4, 0.65)], octave=-1), gain=0.85, reverb=0.05)
    s.add(brass, s.melody_layer("AB", R_CALM + R_BOUNCY[1:3], octave=1, seed=229), pan=0.1, gain=0.8, reverb=0.45,
          echo=0.2)
    s.add(flute, s.melody_layer("C", R_CALM, octave=1, seed=231), pan=-0.15, gain=0.85, reverb=0.5, echo=0.3)
    drums = {"K": "X.....X...X.....", "t": "....x.......x...", "T": "..............x.", "i": "x.x.x.x.x.x.x.x."}
    s.add("drums", s.drum_layer("ABC", drums, fill={**drums, "T": "........x.xXtXXX"}),
          gain={"K": 0.95, "t": 0.75, "T": 0.7, "i": 0.45}, pan={"t": -0.3, "T": 0.3, "i": 0.4}, reverb=0.3)
    s.add("drums", s.drum_layer("I", {"K": "X.......X.......", "i": "x...x...x...x..."}), gain=0.65, reverb=0.4)
    return s


SONGS = {f.__name__[5:]: f for f in (song_menu, song_zone1a, song_zone1b, song_zone1c, song_zone1d, song_zone2a,
                                     song_zone2b, song_zone2c, song_zone3a, song_zone3b, song_zone3c, song_zone4a,
                                     song_zone4b, song_zone4c, song_zone5a, song_zone5b, song_zone5c,
                                     song_dungeon1, song_dungeon2, song_peaks1, song_peaks2, song_ice1, song_ice2,
                                     song_boss_charger, song_boss_devourer, song_boss_worm, song_boss_jailer,
                                     song_boss_condor, song_boss_yeti, song_boss_hydra, song_boss_origin,
                                     song_boss_first_cube)}


def make(name):
    song = SONGS[name]()
    write_ogg(name, render_song(song))
    return song


if __name__ == "__main__":
    names = sys.argv[1:] or list(SONGS)
    loops_path = OUT / "loops.json"
    loops = json.loads(loops_path.read_text()) if loops_path.exists() else {}
    # Varios a la vez, sin ocupar todo el equipo.
    with ProcessPoolExecutor(min(len(names), max(1, (os.cpu_count() or 2) // 3))) as pool:
        songs = pool.map(make, names)
        for name, song in zip(names, songs):
            # Un cuarto de muestra más para que, al pasarlo a muestras, no caiga en la anterior.
            loops[name] = round((int(song.loop_start * SR) + 0.25) / SR, 7)
            loops_path.write_text(json.dumps(loops, indent=1, sort_keys=True) + "\n")
            print(f"{name}: {song.length:.1f} s, {len(song.bars)} compases a {song.bpm} ppm")
