#!/usr/bin/env python3
"""Compone la música de Maze Cube en audio/music/*.ogg.

No hay una receta común: cada tema tiene su partitura escrita a mano, su
compás, sus instrumentos, su acústica y su forma, para que no se parezcan.
Cada zona tiene un estilo, y cada jefe el de su zona con algo exclusivo:

  I. El mundo de los cubos      chiptune tranquilo de consola antigua
  II. El bosque salvaje         folk (guitarra, flauta dulce, acordeón, violín)
  III. Las montañas olvidadas   músicas del mundo (Andes, Japón, desierto, gamelán)
  IV. Las catacumbas            suspense: coro, órgano, contrabajos, ecos de piedra
  V. Las cumbres del cielo      orquesta
  VI. El reino del hielo        piano y celesta, casi vacío
  VII. Los corrompidos          industrial: distorsión, metal y ruido
  VIII. El núcleo enemigo       electrónica (synthwave, techno, drum and bass)

En las zonas I a III nunca suenan dos notas más seguidas que los pasos del cubo
(CUBE_STEP), porque una música más rápida que lo que se ve no encaja; en la I,
donde se aprende a jugar, los temas son además muy tranquilos.

Los niveles de cada tema están en scripts/music.gd. A la persona que encargó
el juego no le gustan los agudos: las melodías no pasan de la5 y casi todas
las pistas llevan un filtro (`cut`).

Los instrumentos acústicos salen del banco de sonidos FluidR3 GM (Frank Wen y
otros, licencia MIT: ver audio/music/LICENSE-FluidR3.txt); los electrónicos se
sintetizan aquí. Todos los temas duran más de dos minutos. La intro suena una
vez: el bucle vuelve al final de ella, en el punto que se guarda en
audio/music/loops.json (Music lo pone como loop_offset).

Uso (desde la raíz del repositorio; tinysoundfont tiene paquete para Python 3.12):
    uv venv --python 3.12 VENV
    VIRTUAL_ENV=VENV uv pip install numpy imageio-ffmpeg
    VIRTUAL_ENV=VENV uv pip install --no-deps tinysoundfont
    SOUNDFONT=ruta/FluidR3_GM.sf2 VENV/bin/python tools/make_music.py [nombre ...]
El banco está en el paquete fluid-soundfont-gm de Debian y Ubuntu.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import wave
from concurrent.futures import ProcessPoolExecutor, as_completed
from pathlib import Path

import numpy as np

SR = 44100
NYQ = SR / 2
OUT = Path(__file__).resolve().parent.parent / "audio" / "music"
SOUNDFONT = os.environ.get("SOUNDFONT", "/usr/share/sounds/sf2/FluidR3_GM.sf2")
TAIL = 7.0  # segundos de cola que se pliegan al principio del bucle
MIN_LENGTH = 120.0
CUBE_STEP = 0.4  # lo que tarda el cubo en avanzar una casilla (ver RollingCube)
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
QUALITIES = {"": (0, 4, 7), "m": (0, 3, 7), "dim": (0, 3, 6), "aug": (0, 4, 8), "5": (0, 7), "sus4": (0, 5, 7),
             "sus2": (0, 2, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11), "add9": (0, 2, 4, 7),
             "madd9": (0, 2, 3, 7), "6": (0, 4, 7, 9), "m6": (0, 3, 7, 9), "m9": (0, 2, 3, 7, 10)}
# Instrumentos del banco: (banco, programa).
GM = {"piano": (0, 0), "honky": (0, 3), "rhodes": (0, 4), "harpsichord": (0, 6), "celesta": (0, 8), "musicbox": (0, 10),
      "vibes": (0, 11), "marimba": (0, 12), "xylophone": (0, 13), "tubular": (0, 14), "dulcimer": (0, 15),
      "organ": (0, 19), "reedorgan": (0, 20), "accordion": (8, 21), "harmonica": (0, 22), "nylon": (0, 24),
      "steel": (0, 25), "twelve": (8, 25), "ukulele": (8, 24), "muted": (0, 28), "overdrive": (0, 29),
      "distortion": (0, 30), "upright": (0, 32), "fretless": (0, 35), "synthbass": (0, 38), "violin": (0, 40),
      "viola": (0, 41), "cello": (0, 42), "contrabass": (0, 43), "tremolo": (0, 44), "pizzicato": (0, 45),
      "harp": (0, 46), "timpani": (0, 47), "strings": (0, 48), "slowstrings": (0, 49), "synthstrings": (0, 50),
      "aah": (0, 52), "ooh": (0, 53), "hit": (0, 55), "trumpet": (0, 56), "trombone": (0, 57), "tuba": (0, 58),
      "horns": (0, 60), "brass": (0, 61), "oboe": (0, 68), "englishhorn": (0, 69), "bassoon": (0, 70),
      "clarinet": (0, 71), "flute": (0, 73), "recorder": (0, 74), "panflute": (0, 75), "shakuhachi": (0, 77),
      "ocarina": (0, 79), "spacevoice": (0, 91), "glass": (0, 92), "metalpad": (0, 93), "sitar": (0, 104),
      "banjo": (0, 105), "shamisen": (0, 106), "koto": (0, 107), "kalimba": (0, 108), "fiddle": (0, 110),
      "shenai": (0, 111), "agogo": (0, 113), "steeldrum": (0, 114), "woodblock": (0, 115), "taiko": (0, 116),
      "reverse": (0, 119), "churchbell": (8, 14), "castanets": (8, 115), "bassdrum": (8, 116)}
KITS = {"standard": 0, "room": 8, "power": 16, "electronic": 24, "808": 25, "jazz": 32, "brush": 40, "orchestra": 48}
DRUMS = {"kick": 36, "rim": 37, "snare": 38, "clap": 39, "hat": 42, "pedal": 44, "open": 46, "low": 41, "mid": 45,
         "high": 48, "top": 50, "crash": 49, "ride": 51, "tamb": 54, "cow": 56, "bongo": 60, "bongo2": 61,
         "mute": 62, "slap": 63, "conga": 64, "shaker": 70, "guiro": 73, "clave": 75, "wood": 76, "wood2": 77}


def midi(name):
    """«F#4», «Bb3» → número MIDI (C4 = 60)."""
    step, accidental, octave = re.fullmatch(r"([A-G])([#b]?)(-?\d)", name).groups()
    return 12 * (int(octave) + 1) + NAMES[step] + {"": 0, "#": 1, "b": -1}[accidental]


def hz(key):
    return 440.0 * 2 ** ((key - 69) / 12)


def parse_chord(name):
    """«F#m7», «C/G» → (notas del acorde de 0 a 11, bajo)."""
    name, _, under = name.partition("/")
    step, accidental, quality = re.fullmatch(r"([A-G])([#b]?)(.*)", name).groups()
    pitch = lambda s, a: (NAMES[s] + {"": 0, "#": 1, "b": -1}[a]) % 12
    root = pitch(step, accidental)
    return [(root + i) % 12 for i in QUALITIES[quality]], pitch(under[0], under[1:]) if under else root


class Score:
    """Una partitura. `beats`: tiempos por compás; `bpm`: tiempos por minuto;
    `form`: secciones y sus compases («I:4 A:8 B:8»; la I, si está, es la intro);
    `chords`: los acordes de cada sección, uno por compás y en bucle (A2 usa los
    de A si no tiene los suyos; «Dm,G» son dos en el mismo compás)."""

    def __init__(self, name, beats, bpm, form, chords=None, seed=1):
        self.name, self.beats, self.unit = name, beats, 60 / bpm
        self.sections, self.bars = [], 0
        for item in form.split():
            part, length = item.split(":")
            self.sections.append((part, self.bars, int(length)))
            self.bars += int(length)
        self.harmony = {}
        for part, start, length in self.sections:
            prog = (chords or {}).get(part, (chords or {}).get(part[0], "")).split()
            for i in range(length if prog else 0):
                self.harmony[start + i] = [parse_chord(c) for c in prog[i % len(prog)].split(",")]
        self.intro = self.sections[0][2] if self.sections[0][0] == "I" else 0
        self.length = self.bars * beats * self.unit
        assert self.length >= MIN_LENGTH, f"{name}: solo dura {self.length:.0f} s"
        self.loop_start = self.intro * beats * self.unit
        self.rng = np.random.default_rng(seed)
        self.n = int((self.length + TAIL) * SR)
        self.dry, self.send = np.zeros((2, self.n), np.float32), np.zeros((2, self.n), np.float32)
        self.onsets = []  # comienzo de cada nota (s)
        self.tracks = []  # (instrumento, notas), para revisar la partitura

    # Notas: listas de (tiempo, duración en tiempos, MIDI, fuerza 0-1).

    def where(self, parts):
        return [s for s in self.sections if s[0] in parts.split()]

    def line(self, bar, text, vel=0.8, shift=0, legato=0.96):
        """Notas desde el compás `bar`: «D5:2 E5:1 r:3 | ...», con duraciones en
        tiempos; «A3+C4+E4:2» es un acorde y un «!» final, un acento."""
        out = []
        for i, measure in enumerate(text.split("|")):
            at = 0.0
            for token in measure.split():
                what, dur = token.rstrip("!").split(":")
                dur = float(dur)
                if what != "r":
                    v = vel * (1.2 if token.endswith("!") else 1.0)
                    for name in what.split("+"):
                        out.append(((bar + i) * self.beats + at, dur * legato, midi(name) + shift, v))
                at += dur
            assert abs(at - self.beats) < 1e-3, f"{self.name}: compás {bar + i}, {at} tiempos en «{measure}»"
        return out

    def sing(self, parts, text, vel=0.8, shift=0, legato=0.96):
        """La misma melodía en cada sección de `parts` (repetida si se queda corta)."""
        out, bars = [], text.count("|") + 1
        for part, start, length in self.where(parts):
            assert length % bars == 0, f"{self.name}: {part} tiene {length} compases y la melodía {bars}"
            for i in range(0, length, bars):
                out += self.line(start + i, text, vel, shift, legato)
        return out

    def grid(self, parts, pattern, lo, vel=0.7, n=3, hold=1.0, longest=99):
        """Acompañamiento sobre los acordes. Cada compás se reparte entre los signos
        de `pattern` («|» separa compases alternos): 0-9, nota del acorde contando
        desde `lo`; r, f y o, bajo, su quinta y su octava; X y x, el acorde entero (n
        notas), fuerte o suave; «-», silencio; «.», sigue lo anterior."""
        out = []
        bars = [b.replace(" ", "") for b in pattern.split("|")]
        for part, start, length in self.where(parts):
            for i in range(length):
                steps = bars[i % len(bars)]
                size = self.beats / len(steps)
                marks = [j for j, c in enumerate(steps) if c != "."] + [len(steps)]
                for j, following in zip(marks, marks[1:]):
                    c = steps[j]
                    if c == "-":
                        continue
                    chords = self.harmony[start + i]
                    tones, bass = chords[int(j / len(steps) * len(chords))]
                    ladder = [k for k in range(lo, lo + 60) if k % 12 in tones]
                    root = lo + (bass - lo) % 12
                    fifth = next(k for k in range(root + 6, root + 13) if k % 12 in tones and k != root)
                    keys = {"r": [root], "f": [fifth], "o": [root + 12]}.get(c) \
                        or (ladder[:n] if c in "Xx" else [ladder[int(c)]])
                    v = vel * (1.0 if c == "X" or j == 0 else 0.7 if c == "x" else 0.82)
                    dur = min((following - j) * size * hold, longest)
                    out += [((start + i) * self.beats + j * size, dur, k, v) for k in keys]
        return out

    def pad(self, parts, lo, n=3, vel=0.6):
        """Acordes tenidos, un compás cada uno."""
        most = max(len(self.harmony[b]) for _, start, length in self.where(parts) for b in range(start, start + length))
        return self.grid(parts, "X" * most, lo, vel, n, 0.98)

    def drums(self, parts, voices, fill=None, vel=1.0):
        """voices: {golpe: patrón} (X fuerte, x medio, o suave; «|» separa compases
        alternos). `fill` sustituye a esas voces en el último compás de la sección."""
        out = []
        for part, start, length in self.where(parts):
            for i in range(length):
                use = {**voices, **fill} if fill and i == length - 1 else voices
                for voice, pattern in use.items():
                    bars = [b.replace(" ", "") for b in pattern.split("|")]
                    steps = bars[i % len(bars)]
                    for j, c in enumerate(steps):
                        if c in "Xxo":
                            out.append(((start + i) * self.beats + j * self.beats / len(steps), 0.4, DRUMS[voice],
                                        vel * {"X": 0.95, "x": 0.65, "o": 0.4}[c]))
        return out

    # Pistas.

    def play(self, instrument, notes, gain=1.0, pan=0.0, reverb=0.3, loose=0.008, **shape):
        """Toca las notas con un instrumento (GM) o una batería (KITS) del banco."""
        import tinysoundfont
        kit = instrument in KITS
        bank, preset = (128, KITS[instrument]) if kit else GM[instrument]
        synth = tinysoundfont.Synth(gain=-6, samplerate=SR)
        synth.program_select(0, synth.sfload(SOUNDFONT), bank, preset, kit)
        events = []
        for at, dur, key, vel in notes:
            start = max(0.0, at * self.unit + self.rng.normal(0, loose))
            v = int(np.clip(vel * 105 * (1 + self.rng.normal(0, 0.05)), 1, 127))
            events.append((int(start * SR), 1, key, v))
            events.append((int((start + dur * self.unit) * SR), 0, key, 0))
        events.sort()
        self.onsets += [at * self.unit for at, *_ in notes]
        chunks, now = [], 0
        for at, on, key, v in events + [(self.n, 0, None, 0)]:
            at = min(at, self.n)
            if at > now:
                chunks.append(np.frombuffer(bytes(synth.generate(at - now)), np.float32).copy())
                now = at
            if key is not None:
                synth.noteon(0, key, v) if on else synth.noteoff(0, key)
        if not kit:
            self.tracks.append((instrument, notes))
        self.add(np.concatenate(chunks).reshape(-1, 2).T, gain, pan, reverb, **shape)

    def synth(self, instrument, notes, gain=1.0, pan=0.0, reverb=0.2, **shape):
        """Lo mismo con un instrumento sintetizado: función(frecuencia, segundos, fuerza, compás)."""
        out = np.zeros(self.n)
        self.onsets += [at * self.unit for at, *_ in notes]
        cache = {}
        steady = getattr(instrument, "steady", False)  # no cambia con el compás
        for at, dur, key, vel in notes:
            bar = 0 if steady else at / self.beats
            same = (key, round(dur, 3), round(vel, 2), round(bar, 2))
            if same not in cache:
                cache[same] = instrument(hz(key), dur * self.unit, vel, bar)
            sound = cache[same]
            s = int(at * self.unit * SR)
            e = min(self.n, s + len(sound))
            out[s:e] += sound[: e - s]
        if not getattr(instrument, "noise", False):
            self.tracks.append((getattr(instrument, "__name__", "sinte"), notes))
        self.add(np.array([out, out]), gain, pan, reverb, **shape)

    def add(self, stereo, gain, pan, reverb, cut=None, low=None, effect=None):
        if cut or low:
            stereo = np.array([fft_filter(ch, low, cut) for ch in stereo])
        if effect:
            stereo = effect(stereo)
        # El nivel de cada pista se iguala antes de mezclar: `gain` manda.
        active = np.abs(stereo).max(axis=0) > 1e-3
        if active.any():
            stereo = stereo / np.sqrt(np.mean(stereo[:, active] ** 2)) * 0.1
        stereo = (stereo * np.array([[min(1, 1 - pan)], [min(1, 1 + pan)]]) * gain).astype(np.float32)
        self.dry += stereo
        if reverb:
            self.send += stereo * reverb

    def pump(self, kicks, depth=0.6, speed=9):
        """Efecto: la pista se agacha con cada bombo."""
        duck = np.ones(self.n, np.float32)
        shape = 1 - depth * np.exp(-np.arange(int(0.4 * SR)) / SR * speed)
        for at, *_ in kicks:
            i = int(at * self.unit * SR)
            duck[i: i + len(shape)] = np.minimum(duck[i: i + len(shape)], shape[: self.n - i])
        return lambda x: x * duck

    def echo(self, beats, feedback=0.4, repeats=5):
        """Efecto: eco a compás, que rebota de un lado al otro."""
        shift = int(beats * self.unit * SR)

        def apply(x):
            out = x.copy()
            source = fft_filter(x.mean(axis=0), 200, 3000)
            for r in range(1, repeats + 1):
                if shift * r < x.shape[1]:
                    out[r % 2, shift * r:] += source[: x.shape[1] - shift * r] * feedback ** r * 1.4
            return out
        return apply

    def mix(self, room, level, drive=1.0):
        mix = self.dry + room(self.send)
        n, start, fade = int(self.length * SR), int(self.loop_start * SR), int(0.4 * SR)
        # La cola del final cae sobre el principio del bucle y asoma ya en la
        # intro, para que las dos pasadas empalmen igual.
        end = mix[:, n - fade: n].copy()
        mix[:, start: start + self.n - n] += mix[:, n:]
        mix[:, start - fade: start] += end * np.linspace(0, 1, fade) ** 2
        mix = np.array([fft_filter(ch, 35, None) for ch in mix[:, :n]])
        mix *= level / np.sqrt(np.mean(mix ** 2))
        mix = np.tanh(mix * drive) / np.tanh(drive) * 0.93
        # Al volver, lo que sigue es lo que sonaba justo antes del final de la
        # intro: un fundido corto hacia eso evita el chasquido del empalme.
        fade = int(0.05 * SR)
        w = np.sin(np.linspace(0, np.pi / 2, fade)) ** 2
        mix[:, n - fade:] = mix[:, n - fade:] * (1 - w) + mix[:, start - fade: start] * w
        return mix


# --- Efectos y acústica ---------------------------------------------------------

def fft_filter(x, lo=None, hi=None):
    """Filtro suave por FFT: paso alto en `lo` y paso bajo en `hi` (Hz)."""
    size = fast_size(len(x))
    spec = np.fft.rfft(x, size)
    freqs = np.fft.rfftfreq(size, 1 / SR)
    gain = np.ones_like(freqs)
    if lo:
        gain *= 1 / (1 + (lo / np.maximum(freqs, 1)) ** 4)
    if hi:
        gain *= 1 / (1 + (freqs / hi) ** 4)
    return np.fft.irfft(spec * gain, size)[: len(x)]


def fast_size(n):
    """El primer tamaño de FFT rápido (2^a·3^b·5^c) desde n."""
    best = 1 << int(np.ceil(np.log2(max(n, 2))))
    for five in (1, 5, 25):
        for three in (1, 3, 9, 27):
            odd = five * three
            size = odd << max(0, int(np.ceil(np.log2(n / odd))))
            if n <= size < best:
                best = size
    return best


def reverb(rt, cut, predelay=0.02, wet=1.0, low=150):
    """Sala: duración de la cola (s), brillo (Hz) y distancia a las paredes (s)."""
    def apply(x):
        n = int(rt * 1.2 * SR)
        t = np.arange(n) / SR
        rng = np.random.default_rng(3)
        out = np.zeros_like(x)
        size = fast_size(x.shape[1] + n)
        for ch in range(2):
            ir = fft_filter(rng.standard_normal(n), low, cut) * np.exp(-t * 6.9 / rt)
            ir[: int(0.01 * SR)] *= np.linspace(0, 1, int(0.01 * SR))
            ir = np.concatenate([np.zeros(int(predelay * SR)), ir])[:n]
            ir /= np.sqrt(np.sum(ir ** 2))
            out[ch] = np.fft.irfft(np.fft.rfft(x[ch], size) * np.fft.rfft(ir, size), size)[: x.shape[1]]
        return out * wet
    return apply


def distort(amount, cut=3500):
    """Efecto: distorsión, con el nivel de entrada igualado y sin el siseo."""
    def apply(x):
        x = x / max(np.abs(x).max(), 1e-6) * amount
        return np.array([fft_filter(np.tanh(ch + 0.15 * ch ** 2), 40, cut) for ch in x])
    return apply


def crush(rate, bits=6):
    """Efecto: pocos bits y poca frecuencia de muestreo."""
    def apply(x):
        step = max(1, int(SR / rate))
        x = x / max(np.abs(x).max(), 1e-6)
        held = np.repeat(x[:, ::step], step, axis=1)[:, : x.shape[1]]
        return np.round(held * 2 ** bits) / 2 ** bits
    return apply


def wobble(depth=0.006, rate=0.7):
    """Efecto: cinta estropeada, el tono sube y baja."""
    def apply(x):
        i = np.arange(x.shape[1])
        t = i / SR
        shift = depth * SR / (2 * np.pi * rate) * (np.sin(2 * np.pi * rate * t) + 0.4 * np.sin(2 * np.pi * rate * 2.7 * t))
        return np.array([np.interp(i + shift, i, ch) for ch in x])
    return apply


def chain(*effects):
    def apply(x):
        for effect in effects:
            x = effect(x)
        return x
    return apply


# --- Instrumentos sintetizados -----------------------------------------------------
# Función(frecuencia, segundos, fuerza, compás). Los `steady` no miran el compás.

def steady(f):
    f.steady = True
    return f


def percussion(f):
    f.steady = f.noise = True
    return f


def env_ar(n, attack, release, hold_n):
    """Ataque lineal, sostenido hasta hold_n y caída lineal de `release` s."""
    e = np.ones(n)
    a = min(n, max(1, int(attack * SR)))
    e[:a] = np.linspace(0, 1, a, endpoint=False)
    r = max(1, int(release * SR))
    end = min(n, hold_n + r)
    if hold_n < n:
        e[hold_n:end] *= np.linspace(1, 0, r)[: end - hold_n]
        e[end:] = 0
    return e


def additive(f, n, weight, vib=None, phase0=0.0, max_k=40):
    t = np.arange(n) / SR
    phase = 2 * np.pi * np.cumsum(f * (1 + vib(t))) / SR if vib is not None else 2 * np.pi * f * t
    out = np.zeros(n)
    for k in range(1, max_k + 1):
        if k * f >= NYQ * 0.7:
            break
        out += weight(k, t) * np.sin(k * phase + phase0 * k)
    return out


def pulse(duty, decay=0.0, vibrato=0.0):
    """Onda de pulso de consola antigua."""
    @steady
    def play(f, d, v, _):
        n = int((d + 0.02) * SR)
        t = np.arange(n) / SR
        vib = (lambda t: vibrato * np.sin(2 * np.pi * 6 * t) * np.clip((t - 0.2) / 0.1, 0, 1)) if vibrato else None
        out = additive(f, n, lambda k, t: np.sin(np.pi * k * duty) / k, vib=vib, max_k=22)
        return out * env_ar(n, 0.002, 0.02, int(d * SR)) * np.exp(-t * decay) * v
    play.__name__ = "pulse"
    return play


def soft_pulse(duty, ring=0.35):
    """La misma onda, sin aristas: entra suave, se apaga sola y deja cola."""
    @steady
    def play(f, d, v, _):
        n = int((d + ring) * SR)
        t = np.arange(n) / SR
        out = additive(f, n, lambda k, t: np.sin(np.pi * k * duty) / k * np.exp(-(k - 1) * (0.12 + 0.5 * t)), max_k=16)
        return out * env_ar(n, 0.012, ring, int(d * SR)) * np.exp(-t * 0.9) * v
    play.__name__ = "soft_pulse"
    return play


@steady
def triangle(f, d, v, _):
    """El bajo de las consolas de 8 bits."""
    n = int((d + 0.02) * SR)
    out = additive(f, n, lambda k, t: (-1) ** (k // 2) / k ** 1.6 if k % 2 else 0.0, max_k=15)
    return out * env_ar(n, 0.003, 0.02, int(d * SR)) * v


_noise = np.random.default_rng(42).standard_normal(SR * 2)


@percussion
def chip_drum(f, d, v, _):
    """Batería de ruido: bombo (36), caja (38) y platillo (42), por su nota MIDI."""
    key = round(69 + 12 * np.log2(f / 440))
    t = np.arange(int(0.22 * SR)) / SR
    if key == 36:
        return np.sign(np.sin(2 * np.pi * np.cumsum(50 + 170 * np.exp(-t * 35)) / SR)) * np.exp(-t * 16) * v * 0.7
    held = np.repeat(_noise[: len(t) // 6 + 1], 6)[: len(t)]  # ruido grueso, de pocos bits
    if key == 38:
        return held * np.exp(-t * 20) * v * 0.5
    return (_noise[: len(t)] - np.roll(_noise[: len(t)], 1)) * np.exp(-t * 60) * v * 0.16


def swept(open_at):
    """Sierras gemelas con un filtro que se abre según el compás (open_at: compás → armónicos)."""
    def play(f, d, v, bar):
        n = int((d + 0.05) * SR)
        width = open_at(bar)
        out = np.zeros(n)
        for cents, ph in ((-9, 0.0), (9, 1.3)):
            out += additive(f * 2 ** (cents / 1200), n,
                            lambda k, t: (1 / k) * np.exp(-(k - 1) * f / 110 / (width * (0.35 + 0.65 * np.exp(-t * 9)))),
                            phase0=ph, max_k=32)
        return out * env_ar(n, 0.003, 0.045, int(d * SR)) * v
    return play


@steady
def hero(f, d, v, _):
    """Solista de sierra con vibrato tardío y un poco de saturación."""
    n = int((d + 0.2) * SR)
    vib = lambda t: 0.007 * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - 0.25) / 0.35, 0, 1) - 0.03 * np.exp(-t * 45)
    out = sum(additive(f * c, n, lambda k, t: (1 / k) * np.exp(-k / 6.0), vib=vib, phase0=p, max_k=20)
              for c, p in ((0.996, 0.0), (1.004, 1.0), (0.5, 0.4)))
    return np.tanh(out * 0.9) * env_ar(n, 0.02, 0.18, int(d * SR)) * v


@steady
def growl(f, d, v, _):
    """Bajo que gruñe: el filtro va y viene."""
    n = int((d + 0.05) * SR)
    out = additive(f, n, lambda k, t: (1 / k) * np.exp(-(k - 1) / (2.5 + 7 * (0.5 - 0.5 * np.cos(2 * np.pi * 4.67 * t)))), max_k=30)
    out += 0.7 * np.sin(2 * np.pi * f * np.arange(n) / SR)
    return np.tanh(out * 1.6) * env_ar(n, 0.008, 0.05, int(d * SR)) * v


def acid(open_at):
    """Bajo ácido: una sierra con el filtro muy resonante que se cierra en cada nota."""
    def play(f, d, v, bar):
        n = int((d + 0.03) * SR)
        top = open_at(bar)
        out = additive(f, n, lambda k, t: (1 / k) * (np.exp(-np.maximum(k * f / (200 + top * np.exp(-t * 11)) - 1, 0) * 3)
                                                     + 1.8 * np.exp(-((k * f / (200 + top * np.exp(-t * 11)) - 1) * 4) ** 2)),
                       max_k=40)
        return np.tanh(out * 1.3) * env_ar(n, 0.003, 0.03, int(d * SR)) * v
    return play


@percussion
def metal(f, d, v, _):
    """Chapa o tubería golpeada."""
    t = np.arange(int(0.9 * SR)) / SR
    out = sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * q) for r, a, q in
              ((1, 1, 6), (1.71, 0.8, 8), (2.63, 0.6, 10), (3.92, 0.4, 14), (5.3, 0.25, 20)))
    return np.tanh((out + 0.4 * _noise[: len(t)] * np.exp(-t * 70)) * 1.4) * v


@percussion
def steam(f, d, v, _):
    """Escape de vapor, ruido que se cierra."""
    n = int(d * SR)
    t = np.arange(n) / n
    noise = np.resize(_noise, n)
    return fft_filter(noise, f * 0.6, f * 3) * np.minimum(1, t / 0.03) * (1 - t) ** 2 * v


@percussion
def gust(f, d, v, _):
    """Ráfaga de viento."""
    n = int(d * SR)
    t = np.arange(n) / n
    noise = np.random.default_rng(int(f)).standard_normal(n)
    return fft_filter(noise, f * 0.7, f * 1.9) * np.sin(np.pi * t) ** 2 * v


@percussion
def drop(f, d, v, _):
    """Gota de agua."""
    t = np.arange(int(0.25 * SR)) / SR
    return np.sin(2 * np.pi * np.cumsum(f * (0.8 + 0.5 * np.minimum(1, t / 0.05))) / SR) * np.exp(-t * 28) \
        * np.minimum(1, t / 0.003) * v


@percussion
def chains(f, d, v, _):
    """Cadena que se arrastra."""
    t = np.arange(int(0.6 * SR)) / SR
    out = np.zeros(len(t))
    for i, r in enumerate((1.0, 1.23, 0.85, 1.4, 1.08, 0.93)):
        at = 0.07 * i
        out += np.sin(2 * np.pi * f * r * (t - at)) * np.exp(-np.maximum(t - at, 0) * 42) * (t >= at) * (1 - 0.12 * i)
    return out * v


# --- Menú -------------------------------------------------------------------------

def menu():
    """Tranquilo: la composición de la primera versión del juego (la que gustó), tocada con
    instrumentos de verdad. Marimba en arpegio, campanitas, contrabajo, cuerdas y maracas."""
    s = Score("menu", 4, 88, "I:4 A:8 B:8 A2:8 D:8 E:8 B2:8", {
        "I": "Cmaj7 Fmaj7", "A": "Cmaj7 Am7 Fmaj7 G7", "E": "Cmaj7 Am7 Fmaj7 G7",
        "B": "Fmaj7 G7 Em7 Am7 Fmaj7 G7 Cmaj7 Cmaj7", "D": "Fmaj7 G7 Em7 Am7 Fmaj7 G7 Cmaj7 Cmaj7"}, seed=11)
    a = ("C5:1 C5:1 E5:1.5 D5:.5 | A5:.5 B5:.5 D6:1 G6:2 | A5:1 A5:1 C6:1.5 B5:.5 | B5:3 C6:1 |"
         "C5:1 C5:1 E5:1.5 D5:.5 | A5:.5 B5:.5 D6:1 G6:2 | C6:1 C6:1 E6:1.5 D6:.5 | G5:3 A5:1")
    b = ("F5:1.5 G5:.5 A5:2 | G5:2 G5:1 A5:1 | G5:1.5 A5:.5 B5:2 | C6:3 D6:1 | F5:1.5 G5:.5 A5:2 | G5:2 G5:1 A5:1 | G5:1.5 A5:.5 B5:2 | C5:3 D5:1")
    d = ("F5:2 F5:1 F5:1 | G5:.5 F5:.5 G5:1 B5:2 | G5:2 G5:1 G5:1 | C6:3 D6:1 | F5:2 F5:1 F5:1 | G5:.5 F5:.5 G5:1 B5:2 | G5:2 G5:1 G5:1 | C5:3 D5:1")
    e = ("C5:2 E5:1 C5:1 | A5:1 F5:1 E5:1.5 E5:.5 | A5:2 C6:1 A5:1 | B5:3 C6:1 | C5:2 E5:1 C5:1 | A5:1 F5:1 E5:1.5 E5:.5 | C6:2 E6:1 C6:1 | G5:3 A5:1")
    tune = s.sing("A A2", a, 0.6) + s.sing("B B2", b, 0.6) + s.sing("D", d, 0.55) + s.sing("E", e, 0.6)
    s.play("celesta", tune, gain=0.7, pan=0.2, reverb=0.5, cut=4000, effect=s.echo(0.75, 0.3))
    s.play("vibes", [(at, dur, k - 12, v) for at, dur, k, v in tune], gain=0.55, pan=0.05, reverb=0.45)
    s.play("marimba", s.grid("I A A2 B B2 D E", "02132142", 60, 0.55), gain=0.75, pan=-0.3, reverb=0.35)
    s.play("slowstrings", s.pad("I A A2 B B2 D E", 48, 4, 0.5), gain=0.6, reverb=0.5, cut=2800, loose=0.02)
    s.play("upright", s.grid("A A2 B B2 E", "r.fo", 33, 0.8, hold=0.9), gain=0.75, reverb=0.08)
    s.play("room", s.drums("A A2 B B2 E", {"shaker": "ooxoooxoooxoooxo", "rim": "......x.......x."}), gain=0.22, pan=0.35, reverb=0.25, cut=6000)
    return s, s.mix(reverb(1.8, 3300, 0.025, 0.8), 0.14)


# --- I. El mundo de los cubos: chiptune ------------------------------------------------

CUBE_THEME = ("E4:.5 G4:.5 C5:1 B4:.5 C5:.5 G4:1 | D4:.5 G4:.5 B4:1 A4:.5 B4:.5 G4:1 |"
              "C5:.5 C5:.5 E5:1 D5:.5 C5:.5 A4:1 | C5:1.5 A4:.5 F4:1 r:1 |"
              "E4:.5 G4:.5 C5:1 B4:.5 C5:.5 E5:1 | D5:.5 B4:.5 G4:1 A4:.5 B4:.5 D5:1 |"
              "C5:.5 A4:.5 F4:.5 A4:.5 C5:1 D5:1 | B4:1 G4:2 r:1")


def zone1a():
    """1-5: los primeros pasos. Una consola antigua medio dormida, en do mayor: melodía,
    arpegio y bajo, sin batería."""
    s = Score("zone1a", 4, 66, "I:2 A:8 B:8 D:8 A2:8", {
        "I": "C F", "A": "C G Am F C G F G", "B": "F G Em Am F G C C", "D": "F F C C Dm Dm G G"}, seed=11)
    b = ("A4:1 C5:1 F4:2 | B4:1 D5:1 G4:2 | G4:1 B4:1 E4:2 | A4:1 C5:1 E5:2 | F5:1 D5:1 C5:1 A4:1 | B4:1 D5:1 G4:2 | C5:1 G4:1 E4:2 | r:4")
    s.synth(soft_pulse(0.25), s.sing("A A2", CUBE_THEME, 0.75) + s.sing("B", b, 0.75), gain=0.85, pan=0.05, reverb=0.35, cut=3200)
    s.synth(soft_pulse(0.5, 0.6), s.grid("I A A2 B D", "0.2.1.2.", 55, 0.6), gain=0.4, pan=-0.35, reverb=0.4, cut=2500)
    s.synth(soft_pulse(0.125, 0.8), s.sing("D", "C5:3 A4:1 | F4:4 | E4:3 G4:1 | C5:4 | D5:3 A4:1 | F4:4 | G4:2 B4:2 | D5:4", 0.7)
            + s.sing("A2", "G4:4 | G4:4 | A4:4 | A4:4 | G4:4 | G4:4 | F4:4 | D4:4", 0.45), gain=0.55, pan=0.35, reverb=0.45, cut=2500)
    s.synth(triangle, s.grid("A A2 B D", "r...f...", 36, 0.8, hold=0.9), gain=0.7, reverb=0.05, cut=1500)
    return s, s.mix(reverb(1.6, 3000, 0.02, 0.8), 0.13)


def zone1b():
    """6-10: primeras llaves y puertas. Nana de consola en sol, casi toda con las cinco notas
    de la escala pentatónica."""
    s = Score("zone1b", 4, 70, "I:2 A:8 B:8 A2:8 C:4 B:8", {
        "I": "G C", "A": "G Em C D G Em C,D G", "B": "C G Am Em C G D D", "C": "Em C Em D"}, seed=111)
    a = "B4:1 D5:1 G4:2 | E4:1 G4:1 B4:2 | E5:1 D5:1 G4:2 | A4:4 | B4:1 D5:1 G4:2 | E5:1 D5:1 B4:2 | G4:1 E4:1 A4:1 F#4:1 | G4:4"
    b = "E4:1 G4:1 C5:2 | B4:2 D5:2 | C5:1 A4:1 E4:2 | G4:4 | E4:1 G4:1 E5:2 | D5:2 B4:2 | A4:1 B4:1 D5:2 | A4:4"
    s.synth(soft_pulse(0.5, 0.7), s.sing("A A2", a, 0.75) + s.sing("B", b, 0.75), gain=0.8, pan=0.05, reverb=0.45, cut=2600)
    s.synth(soft_pulse(0.25, 0.7), s.grid("I A A2 B C", "0.2.3.2.", 55, 0.5), gain=0.4, pan=-0.3, reverb=0.45, cut=2300)
    s.synth(triangle, s.sing("A2", "D5:4 | B4:4 | G4:4 | F#4:4 | D5:4 | B4:4 | C5:2 A4:2 | B4:4", 0.5)
            + s.sing("C", "B4:3 G4:1 | E4:4 | B4:2 E5:2 | D5:4", 0.7), gain=0.5, pan=0.3, reverb=0.5, cut=2500)
    s.synth(triangle, s.grid("A A2 B C", "r.......", 36, 0.8, hold=0.9), gain=0.65, reverb=0.05, cut=1500)
    return s, s.mix(reverb(1.9, 2800, 0.02, 0.85), 0.13)


def zone1c():
    """11-15: ya hay algún enemigo, sin prisa. Vals lento de cajita de música electrónica en fa."""
    s = Score("zone1c", 3, 75, "I:4 A:16 C:8 B:16 A2:16", {
        "I": "F F C C", "A": "F F Bb F Gm C F C F F Bb F Gm C F F", "B": "Dm Am Bb F Gm Dm C C Dm Am Bb F Gm C F F",
        "C": "Bb C Am Dm Bb C F F"}, seed=12)
    a = ("C5:2 A4:1 | F4:1 A4:1 C5:1 | D5:2 Bb4:1 | A4:3 | G4:1 A4:1 Bb4:1 | E4:2 G4:1 | A4:1 F4:1 A4:1 | G4:3 |"
         "C5:2 A4:1 | F4:1 A4:1 C5:1 | F5:2 D5:1 | C5:3 | Bb4:1 A4:1 G4:1 | C5:1 G4:1 E4:1 | F4:3 | r:3")
    b = ("D5:2 A4:1 | C5:2 E4:1 | D4:1 F4:1 Bb4:1 | A4:3 | G4:2 Bb4:1 | A4:1 F4:1 D4:1 | E4:1 G4:1 C5:1 | E5:3 |"
         "D5:2 A4:1 | C5:2 E4:1 | D4:1 F4:1 Bb4:1 | C5:3 | Bb4:1 D5:1 Bb4:1 | G4:1 E4:1 G4:1 | F4:3 | r:3")
    c = "F4:1 Bb4:1 D5:1 | E5:2 C5:1 | E4:1 A4:1 C5:1 | D5:2 A4:1 | Bb4:1 A4:1 G4:1 | C5:2 E4:1 | F4:3 | r:3"
    s.synth(soft_pulse(0.5, 0.5), s.sing("A A2", a, 0.8) + s.sing("B", b, 0.8), gain=0.8, pan=-0.05, reverb=0.4, cut=2800)
    s.synth(soft_pulse(0.125, 0.8), s.sing("C", c, 0.8), gain=0.75, pan=0.15, reverb=0.5, cut=2800)
    s.synth(soft_pulse(0.25, 0.15), s.grid("I A A2 B", "-xx", 53, 0.55, longest=0.5), gain=0.4, pan=0.35, reverb=0.3, cut=2300)
    s.synth(soft_pulse(0.5, 0.6), s.grid("C", "012", 53, 0.55), gain=0.4, pan=-0.35, reverb=0.45, cut=2300)
    s.synth(triangle, s.grid("A A2 B C", "r..|f..", 36, 0.85, hold=0.6), gain=0.7, reverb=0.05, cut=1500)
    s.synth(soft_pulse(0.25, 0.8), s.sing("A2", "A4:3 | A4:3 | F4:3 | F4:3 | D4:3 | C4:3 | C4:3 | E4:3 | A4:3 | A4:3 | Bb4:3 | A4:3 | D4:3 | E4:3 | C4:3 | r:3", 0.5),
            gain=0.4, pan=0.4, reverb=0.45, cut=2300)
    s.synth(chip_drum, s.drums("B A2", {"kick": "x..", "hat": ".oo"}), gain=0.2, reverb=0.2, cut=4000)
    return s, s.mix(reverb(1.6, 3000, 0.02, 0.8), 0.13)


def zone1d():
    """16-20: mapas que piden pensar. Barcarola en 6/8 y la menor, meciéndose."""
    s = Score("zone1d", 6, 140, "I:4 A:8 B:8 A2:8 C:8 B:8 A2:8", {
        "I": "Am Am F G", "A": "Am F C G Am F G Am", "B": "F C G Am F C E E", "C": "Dm Dm Am Am Dm Dm E E"}, seed=113)
    a = "A4:2 C5:1 E5:3 | D5:2 C5:1 A4:3 | G4:2 C5:1 E5:3 | D5:6 | A4:2 C5:1 E5:3 | F5:2 E5:1 C5:3 | B4:2 D5:1 G4:3 | A4:6"
    b = "C5:3 A4:3 | G4:3 E4:3 | B4:2 C5:1 D5:3 | C5:6 | A4:3 F4:3 | E4:3 G4:3 | G#4:2 B4:1 E5:3 | E5:6"
    s.synth(soft_pulse(0.25, 0.6), s.sing("A A2", a, 0.78) + s.sing("B", b, 0.78), gain=0.8, pan=0.05, reverb=0.4, cut=2700)
    s.synth(soft_pulse(0.5, 0.5), s.grid("I A A2 B", "0.12.1", 52, 0.5), gain=0.4, pan=-0.3, reverb=0.4, cut=2300)
    s.synth(soft_pulse(0.125, 0.8), s.sing("C", "D5:3 F5:3 | A4:6 | C5:3 E5:3 | A4:6 | F4:3 A4:3 | D5:6 | B4:3 G#4:3 | E4:6", 0.7) , gain=0.6, pan=0.2, reverb=0.5, cut=2500)
    s.synth(soft_pulse(0.5, 0.9), s.grid("C", "0..2..", 52, 0.5), gain=0.35, pan=-0.35, reverb=0.45, cut=2300)
    s.synth(triangle, s.grid("A A2 B C", "r..f..", 33, 0.8, hold=0.85), gain=0.7, reverb=0.05, cut=1500)
    s.synth(chip_drum, s.drums("A2 B", {"kick": "x.....", "hat": "...o.."}), gain=0.2, reverb=0.2, cut=3500)
    return s, s.mix(reverb(1.7, 2900, 0.02, 0.8), 0.132)


def zone1e():
    """21-24: mapas más grandes. Aventura con calma en re menor: el bajo camina, un compás de
    bombo suave y una melodía curiosa."""
    s = Score("zone1e", 4, 74, "I:2 A:8 C:8 B:8 A2:8 B:8", {
        "I": "Dm C", "A": "Dm Dm Bb C Dm Dm Gm A", "B": "Bb C Dm Dm Gm Am Bb C", "C": "Gm Gm Dm Dm Bb Bb A A"}, seed=13)
    a = ("D5:1 A4:1 F4:.5 A4:.5 D5:1 | E5:.5 F5:.5 D5:1 A4:2 | Bb4:1 D5:1 F5:1 D5:1 | E5:1 C5:.5 G4:.5 C5:2 |"
         "D5:1 A4:1 F4:.5 A4:.5 D5:1 | F5:.5 E5:.5 D5:1 A4:2 | G4:.5 Bb4:.5 D5:1 Bb4:1 G4:1 | A4:1 C#5:1 E5:2")
    b = ("D5:1.5 C5:.5 Bb4:1 F4:1 | E5:1.5 D5:.5 C5:1 G4:1 | F5:3 D5:1 | A4:4 |"
         "Bb4:1.5 A4:.5 G4:1 D5:1 | C5:1.5 B4:.5 A4:1 E5:1 | F5:1 D5:1 Bb4:1 F4:1 | G4:1 C5:1 E5:2")
    s.synth(soft_pulse(0.25), s.sing("A A2", a, 0.8) + s.sing("B", b, 0.8), gain=0.85, pan=0.05, reverb=0.35, cut=3000)
    s.synth(soft_pulse(0.25, 0.5), s.sing("A2", a, 0.5, shift=-12), gain=0.3, pan=0.4, reverb=0.3, cut=2200)
    s.synth(soft_pulse(0.5, 0.5), s.grid("I C B", "0.1.2.3.2.1.2.1.", 50, 0.6), gain=0.45, pan=-0.35, reverb=0.4, cut=2300)
    s.synth(soft_pulse(0.125, 0.8), s.sing("C", "D5:4 | Bb4:3 G4:1 | A4:4 | F4:4 | F4:3 Bb4:1 | D5:4 | C#5:2 A4:2 | E4:4", 0.7), gain=0.55, pan=0.25, reverb=0.45, cut=2500)
    s.synth(triangle, s.grid("A A2 B", "r.f.o.f.", 38, 0.85, hold=0.8) + s.grid("I C", "r.......", 38, 0.8, hold=0.8), gain=0.75, reverb=0.05, cut=1500)
    s.synth(chip_drum, s.drums("A A2 B", {"kick": "X...x...", "hat": "..o...o."}), gain=0.28, reverb=0.2, cut=4000)
    return s, s.mix(reverb(1.4, 3000, 0.02, 0.8), 0.135)


def boss_charger():
    """Embestida (25): pasodoble. A la consola antigua le salen guitarra, castañuelas, palmas
    y dos trompetas de plaza."""
    s = Score("boss_charger", 4, 126, "I:4 A:8 B:8 A2:8 C:8 B:8 A2:8 C2:8 B:8", {
        "I": "E E F E", "A": "E E F E Am G F E", "B": "Am Am G G F F E E", "C": "E F E F"}, seed=21)
    a = ("B4:1.5 C5:.25 B4:.25 G#4:1 B4:1 | E5:3 r:1 | C5:1.5 D5:.25 C5:.25 A4:1 F4:1 | G#4:3 r:1 |"
         "C5:1.5 D5:.25 C5:.25 A4:1 E5:1 | D5:1.5 C5:.25 B4:.25 G4:2 | A4:.5 G4:.5 F4:.5 G4:.5 A4:1 C5:1 | B4:.5 A4:.5 G#4:1 E4:1 r:1")
    b = ("E5:1 r:.5 E5:.5 E5:.75 D5:.25 C5:1 | A4:3 B4:.5 C5:.5 | D5:1 r:.5 D5:.5 D5:.75 C5:.25 B4:1 | G4:3 A4:.5 B4:.5 |"
         "C5:1 r:.5 C5:.5 C5:.75 B4:.25 A4:1 | F4:2 A4:1 C5:1 | B4:1 G#4:.5 B4:.5 E5:1 D5:1 | B4:2 E4:1 r:1")
    s.play("trumpet", s.sing("A2", a, 0.8) + s.sing("B", b, 0.85), gain=0.75, pan=0.1, reverb=0.35, cut=2200)
    s.play("trumpet", s.sing("B", b, 0.6, shift=-12), gain=0.4, pan=0.4, reverb=0.35, cut=3000)
    s.play("nylon", s.sing("A", a, 0.95) + s.sing("C C2", "E4:.5 F4:.5 G#4:.5 F4:.5 E4:1 B3:1 | F4:.5 G4:.5 A4:.5 G4:.5 F4:1 C4:1", 0.9), gain=0.95,
           pan=-0.15, reverb=0.25)
    s.play("nylon", s.grid("I A A2 B C C2", "X...x.xxX...x.x.", 45, 0.85, 5, 0.6), gain=0.7, pan=-0.4, reverb=0.2)
    s.synth(pulse(0.25, 4), s.grid("B C2", "0213021302130213", 57, 0.7), gain=0.3, pan=0.35, reverb=0.1, cut=3500)
    s.synth(triangle, s.grid("A A2 B C C2", "r...f...r...f.f.", 36, 0.95, hold=0.6), gain=0.85, reverb=0)
    s.play("castanets", s.grid("I C C2 A A2", "0...0.00 0...0000", 60, 0.8, longest=0.2), gain=0.22, pan=0.3, reverb=0.3, cut=3500)
    s.play("standard", s.drums("A2 B C2", {"kick": "X.....x.X.......", "snare": "....x.xx....X.x.", "clap": "..x...x...x..xx."},
                               {"snare": "x.xxx.xxXxxxXxXX"})
           + s.drums("I C A", {"clap": "..x..xx...x..xx."}), gain=0.5, pan=-0.05, reverb=0.2, cut=4000)
    return s, s.mix(reverb(1.2, 3000, 0.03, 0.8), 0.16)


# --- II. El bosque salvaje: folk -------------------------------------------------------

def zone2a():
    """26-30: grandes travesías, vacío y puentes. Paseo sin prisa: ukelele, acordeón,
    silbido de ocarina, palmas y bombo a los pies."""
    s = Score("zone2a", 4, 75, "I:2 A:8 B:8 C:8 A2:8 B2:8", {
        "I": "G D", "A": "G Em C D G Em C,D G", "B": "C G Am Em C G D D", "C": "Em C G D Em C Am D"}, seed=22)
    a = ("D4:.5 G4:.5 B4:1.5 A4:.5 G4:1 | E4:.5 G4:.5 B4:2 r:1 | C5:1 B4:.5 A4:.5 G4:1 E4:1 | F#4:1 A4:2 r:1 |"
         "D4:.5 G4:.5 B4:1.5 A4:.5 B4:1 | D5:.5 B4:.5 G4:2 r:1 | E4:.5 G4:.5 C5:1 D5:.5 C5:.5 A4:1 | G4:3 r:1")
    b = ("E5:1.5 D5:.5 C5:1 G4:1 | B4:1.5 A4:.5 G4:2 | A4:.5 B4:.5 C5:1 E5:1 C5:1 | B4:3 r:1 |"
         "E5:1.5 D5:.5 C5:1 E5:1 | D5:1.5 B4:.5 G4:2 | A4:1 F#4:1 A4:1 D5:1 | A4:2 r:2")
    s.play("ukulele", s.grid("I A A2 B B2 C", "X.xx.xx.", 60, 0.75, 4, 0.7), gain=0.75, pan=-0.3, reverb=0.15)
    s.play("ocarina", s.sing("A A2", a, 0.7), gain=0.8, pan=0.05, reverb=0.35, cut=3500)
    s.play("accordion", s.sing("B B2", b, 0.75) + s.pad("C", 55, 3, 0.5), gain=0.75, pan=0.2, reverb=0.25, cut=3800)
    s.play("fiddle", s.sing("B2", "G4:4 | D4:4 | E4:4 | G4:3 r:1 | G4:4 | G4:4 | F#4:4 | F#4:2 r:2", 0.6)
           + s.sing("C", "B4:1 G4:1 E4:2 | C5:1 G4:1 E4:2 | D4:1 G4:1 B4:2 | A4:4 | B4:1 G4:1 E4:2 | G4:1 C5:1 E5:2 | C5:1 A4:1 E4:2 | F#4:4", 0.7),
           gain=0.7, pan=-0.1, reverb=0.3, cut=4000)
    s.play("upright", s.grid("A A2 B B2 C", "r.......f.....f.", 31, 0.85, hold=0.8), gain=0.8, reverb=0.08)
    s.play("banjo", s.grid("A2 B2", "0.2.1.32", 55, 0.6), gain=0.4, pan=0.45, reverb=0.2, cut=4500)
    s.play("room", s.drums("A A2 B B2 C", {"kick": "X.......X.......", "clap": "....x.......x...", "tamb": "..x...x...x...x."},
                           {"clap": "....x...x...x.x."}), gain=0.55, reverb=0.25, cut=7000)
    return s, s.mix(reverb(1.0, 3500, 0.015, 0.8), 0.15)


def zone2b():
    """31-35: al borde del abismo. Guitarra de cuerdas de acero que deja sonar los acordes,
    un violín lejano y mucho aire entre medias."""
    s = Score("zone2b", 4, 72, "I:2 A:8 B:8 C:8 A2:8 B2:8", {
        "I": "Asus2 Asus2", "A": "Asus2 F#m7 Dadd9 E A F#m7 Dadd9 A", "B": "Dadd9 A E F#m Dadd9 A Bm7 E", "C": "F#m D A E F#m D E E"}, seed=121)
    a = "E4:1.5 A4:.5 C#5:2 | B4:1 A4:1 F#4:2 | A4:1.5 D5:.5 E5:2 | B4:4 | C#5:1.5 E5:.5 C#5:2 | B4:1 A4:1 E4:2 | F#4:1 A4:1 E4:2 | A4:4"
    b = "F#4:2 A4:2 | E4:3 C#4:1 | B3:2 E4:2 | F#4:4 | A4:2 D5:2 | C#5:3 A4:1 | B4:2 D5:2 | B4:4"
    s.play("steel", s.grid("I A A2 B B2", "0.2.3.1.|0.1.3.24", 45, 0.65, hold=3), gain=0.9, pan=-0.25, reverb=0.3)
    s.play("steel", s.sing("A", a, 0.75), gain=0.8, pan=0.2, reverb=0.35)
    s.play("fiddle", s.sing("B B2", b, 0.65, legato=1.02) + s.sing("A2", a, 0.6, legato=1.0), gain=0.75, pan=0.1, reverb=0.55, cut=3200)
    s.play("nylon", s.grid("C", "X.......", 45, 0.6, 5, 1.0) + s.sing("C", "r:1 C#5:1 A4:2 | r:1 F#4:1 A4:2 | r:1 E4:1 A4:2 | B4:4 | r:1 C#5:1 F#4:2 | r:1 A4:1 D5:2 | r:1 B4:1 G#4:2 | E4:4", 0.75), gain=0.85, pan=0.05, reverb=0.45)
    s.play("reedorgan", s.pad("B2 C", 52, 3, 0.4), gain=0.35, pan=-0.35, reverb=0.4, cut=2300)
    s.play("upright", s.grid("A2 B B2", "r.....f.", 33, 0.7), gain=0.65, reverb=0.1)
    s.synth(gust, [(b * 4, 10, 58 + b % 5, 0.6) for b in range(1, s.bars - 3, 9)], gain=0.13, pan=0.4, reverb=0.4)
    return s, s.mix(reverb(2.0, 3200, 0.03, 0.85), 0.14)


def zone2c():
    """36-40: las praderas y las islas. Folk en 6/8 y re dórico: una guitarra que puntea, flauta dulce, violín de
    pueblo, dulcémele, contrabajo y percusión de mano. Seco, al aire libre."""
    s = Score("zone2c", 6, 150, "I:4 X:56", seed=2)
    guitar = {  # bajo y voces del punteo
        "Dm": "D3 A3 D4 F4", "C": "C3 G3 C4 E4", "G": "G2 D3 B3 D4", "F": "F2 C3 A3 C4", "Am": "A2 E3 A3 C4",
        "Em": "E2 B2 G3 B3"}
    form = [  # (sección, acordes)
        ("I", "Dm Dm C Dm"),
        ("A", "Dm C Dm G F C Am Dm"), ("A2", "Dm C Dm G F C G Dm"),
        ("B", "F C G Dm F C Am Am"), ("C", "Dm Dm G G Am C Dm Dm"),
        ("A2", "Dm C Dm G F C G Dm"), ("B2", "F C G Dm F C G G"),
        ("C2", "Dm Dm G G Am Em F G"),
    ]
    tune = {
        "A": "D5:2 E5:1 F5:2 E5:1 | E5:2 D5:1 C5:3 | A4:2 D5:1 D5:1 E5:1 F5:1 | G5:3 D5:2 r:1 |"
             "A5:2 G5:1 F5:2 C5:1 | G5:2 F5:1 E5:2 C5:1 | E5:2 C5:1 A4:2 C5:1 | D5:5 r:1",
        "A2": "D5:2 E5:1 F5:1 E5:1 D5:1 | E5:2 D5:1 C5:2 G4:1 | A4:1 B4:1 C5:1 D5:1 E5:1 F5:1 | G5:2 F5:1 D5:2 r:1 |"
              "F5:1 G5:1 A5:1 A5:2 F5:1 | G5:1 F5:1 E5:1 E5:2 C5:1 | D5:2 B4:1 G4:2 B4:1 | D5:5 r:1",
        "B": "C5:3 A4:3 | G4:2 C5:1 E5:3 | D5:2 B4:1 G4:2 B4:1 | A4:5 r:1 |"
             "F4:1 A4:1 C5:1 F5:3 | E5:2 D5:1 C5:2 G4:1 | A4:3 C5:2 B4:1 | A4:5 r:1",
        "B2": "C5:3 A4:3 | G4:2 C5:1 E5:3 | D5:2 E5:1 D5:2 B4:1 | A4:5 r:1 |"
              "F5:2 E5:1 F5:2 A4:1 | G5:2 E5:1 C5:2 E5:1 | D5:3 B4:3 | G4:4 A4:1 C5:1",
        "C": "D4:6 | F4:3 A4:3 | G4:6 | B4:3 D5:3 | C5:6 | G4:3 E4:3 | D4:6 | r:6",
        "C2": "D4:4 E4:2 | F4:3 D4:3 | G4:4 A4:2 | B4:5 r:1 | C5:3 A4:3 | B4:3 G4:3 | A4:3 C5:3 | B4:3 D5:3",
    }
    second = {  # segunda voz de las vueltas de A y B
        "A2": "A4:3 A4:3 | G4:3 E4:3 | F4:3 A4:3 | B4:3 B4:2 r:1 | C5:3 C5:3 | C5:3 G4:3 | B4:3 D4:3 | F4:5 r:1",
        "B2": "A4:3 F4:3 | E4:3 G4:3 | B4:3 G4:3 | F4:5 r:1 | A4:3 C5:3 | C5:3 G4:3 | G4:3 G4:3 | D4:6"}
    pick, strum, low, hammered, whistle, fiddle, reed, hands = ([] for _ in range(8))
    bar, seen = 0, {}
    for part, chords in form:
        chords = chords.split()
        first = seen.setdefault(part, bar) == bar
        busy = part[0] in "AB" and bar >= 12  # la primera A es solo flauta y guitarra
        for i, chord in enumerate(chords):
            b = (bar + i) * 6
            v = [midi(x) for x in guitar[chord].split()]
            pattern = (0, 2, 3, 1, 3, 2) if part[0] != "C" else (0, 1, 2, 3, 2, 1)
            for j, k in enumerate(pattern):
                pick.append((b + j, 2.4 if j else 5, v[k], 0.8 if j in (0, 3) else 0.55))
            if part[0] == "B" or (part == "A2" and not first):
                for j, d in ((0, 2), (2, 1), (3, 2), (5, 1)):
                    strum += [(b + j + 0.04 * q, d * 0.8, k + 12, 0.6 if j in (0, 3) else 0.4) for q, k in enumerate(v[1:])]
            if busy or part == "C2":
                root = v[0] - 12 if v[0] >= 48 else v[0]
                fifth = root + 7 if root + 7 <= 50 else root - 5
                low += [(b, 2.6, root, 0.85), (b + 3, 1.8, fifth, 0.65)]
                if i % 2:
                    low.append((b + 5, 0.9, root, 0.5))
            if part[0] == "C":
                hammered += [(b + j, 1.5, v[k] + 12, 0.5) for j, k in ((0, 1), (2, 2), (3, 3), (5, 2))]
            if busy:
                # Pandero (conga grave), palma de mano y shaker.
                last = i == 7
                hands += [(b, 1, 64, 0.9), (b + 2, 1, 63, 0.5), (b + 3, 1, 64, 0.7), (b + 4, 1, 63, 0.4), (b + 5, 1, 63, 0.55)]
                hands += [(b + j, 0.5, 70, 0.55 if j in (0, 3) else 0.3) for j in range(6)]
                if part[0] == "B":
                    hands.append((b + 3, 1, 54, 0.4))
                if last:
                    hands += [(b + 3 + j, 0.5, 61 if j % 2 else 60, 0.5 + 0.1 * j) for j in range(3)]
        if part in ("A", "A2"):
            whistle += s.line(bar, tune[part], 0.75)
        if part[0] == "B":
            fiddle += s.line(bar, tune[part], 0.8)
        if part in second and (part == "B2" or not first):
            (whistle if part == "B2" else fiddle).extend(s.line(bar, second[part], 0.55))
        if part[0] == "C":
            reed += s.line(bar, tune[part], 0.7, legato=1.0)
        bar += len(chords)
    assert bar == s.bars, bar
    s.play("nylon", pick, gain=1.0, pan=-0.25, reverb=0.2)
    s.play("steel", strum, gain=0.5, pan=0.45, reverb=0.2, cut=5000)
    s.play("upright", low, gain=0.85, reverb=0.08)
    s.play("recorder", whistle, gain=0.95, pan=0.1, reverb=0.35, cut=4500)
    s.play("fiddle", fiddle, gain=0.85, pan=-0.1, reverb=0.35, cut=4500)
    s.play("clarinet", reed, gain=0.8, pan=0.15, reverb=0.45)
    s.play("dulcimer", hammered, gain=0.5, pan=0.35, reverb=0.4, cut=5000)
    s.play("standard", hands, gain=0.45, pan=0.1, reverb=0.2, cut=7000)
    return s, s.mix(reverb(0.9, 3500, 0.012, 0.8), 0.15)


def zone2d():
    """41-45: ruinas y el templo del bosque. Danza antigua y lenta: flauta dulce sobre un
    bordón, arpa, clavecín y pandero."""
    s = Score("zone2d", 3, 80, "I:4 A:16 B:8 A2:16 B2:8 C:8", {
        "I": "Em", "A": "Em Em D D G D Em Em Em Em D D C D Em Em", "B": "G D Am Em G D Bm Bm", "C": "C G Am Em C G D D"}, seed=122)
    a = ("E4:2 F#4:1 | G4:1 F#4:1 E4:1 | F#4:2 G4:1 | A4:3 | B4:2 A4:1 | F#4:1 A4:1 F#4:1 | G4:2 F#4:1 | E4:3 |"
         "B4:2 C5:1 | B4:1 A4:1 G4:1 | A4:2 D5:1 | A4:3 | G4:2 E4:1 | F#4:1 G4:1 A4:1 | E4:3 | r:3")
    b = "D5:2 B4:1 | A4:2 D5:1 | C5:1 B4:1 A4:1 | G4:3 | B4:1 C5:1 D5:1 | A4:2 F#4:1 | F#4:1 A4:1 B4:1 | F#4:3"
    s.play("recorder", s.sing("A A2", a, 0.7) + s.sing("B2", b, 0.7), gain=0.8, pan=0.1, reverb=0.4, cut=3500)
    s.play("recorder", s.sing("A2", a, 0.55, shift=-5), gain=0.4, pan=-0.3, reverb=0.4, cut=2800)
    s.play("viola", s.sing("B B2", b, 0.7, shift=-12, legato=1.0), gain=0.7, pan=-0.15, reverb=0.4, cut=3000)
    s.play("reedorgan", [(st * 3, ln * 3 - 0.2, k, 0.5) for _, st, ln in s.where("I A A2") for k in (40, 47)], gain=0.4, reverb=0.3, cut=1800)
    s.play("harpsichord", s.grid("A2 C B2", "012", 52, 0.5), gain=0.4, pan=0.35, reverb=0.35, cut=3000)
    s.play("harp", s.grid("B B2 C", "r12", 40, 0.65, hold=2.5) + s.sing("C", "E5:2 C5:1 | D5:2 B4:1 | C5:2 A4:1 | B4:3 | G4:2 C5:1 | B4:2 D5:1 | A4:3 | F#4:3", 0.8), gain=0.75, pan=-0.2, reverb=0.45)
    s.play("room", s.drums("A2 B B2", {"tamb": "x.o", "low": "x.."}) + s.drums("A", {"low": "o..|..."}), gain=0.4, pan=0.1, reverb=0.4, cut=5000)
    return s, s.mix(reverb(2.4, 3000, 0.035, 0.9), 0.14)


def zone2e():
    """46-49: el valle y el bosque hondo. Balada en 3/4 de arpa, oboe y violonchelo, con la
    armónica al anochecer."""
    s = Score("zone2e", 3, 75, "I:4 A:16 B:8 A2:16 C:12 B:8", {
        "I": "Am Am F G", "A": "Am F C G Am F Dm E Am F C G F G Am Am", "B": "F G C Am F G E E", "C": "Dm Am Dm Am F C F C Dm Dm E E"}, seed=23)
    a = ("E4:2 A4:1 | C5:2 A4:1 | G4:2 E4:1 | D4:3 | E4:2 A4:1 | C5:1.5 D5:.5 C5:1 | A4:1 F4:1 D4:1 | E4:3 |"
         "E5:2 D5:1 | C5:2 A4:1 | G4:1.5 A4:.5 G4:1 | B4:2 D5:1 | C5:2 A4:1 | B4:2 G4:1 | A4:3 | r:3")
    b = "A4:1 C5:1 F5:1 | D5:2 B4:1 | C5:1 E5:1 G4:1 | A4:3 | F4:1 A4:1 C5:1 | B4:2 D5:1 | E5:3 | r:3"
    s.play("harp", s.grid("I A A2 B C", "012343|012321", 45, 0.7, hold=3), gain=0.85, pan=-0.3, reverb=0.35)
    s.play("oboe", s.sing("A", a, 0.65), gain=0.75, pan=0.1, reverb=0.45, cut=4000)
    s.play("harmonica", s.sing("B", b, 0.6), gain=0.7, pan=0.25, reverb=0.4, cut=3500)
    s.play("cello", s.sing("A2", a, 0.8, shift=-12, legato=1.0)
           + s.sing("C", "D3:2 F3:1 | E3:3 | A3:2 F3:1 | E3:3 | C4:2 A3:1 | G3:3 | A3:2 F3:1 | E3:3 | F3:2 D3:1 | A3:3 | G#3:2 B3:1 | E3:3", 0.8),
           gain=0.9, pan=0.15, reverb=0.4)
    s.play("clarinet", s.sing("A2", "C4:3 | A3:3 | E4:3 | D4:3 | C4:3 | F4:3 | F4:3 | B3:3 | C4:3 | F4:3 | E4:3 | D4:3 | A3:3 | D4:3 | E4:3 | r:3", 0.55),
           gain=0.5, pan=-0.4, reverb=0.4)
    s.play("upright", s.grid("A A2 B", "r..|r.f", 33, 0.7), gain=0.65, reverb=0.1)
    s.play("room", s.drums("A2 B", {"shaker": "o.x.x.", "conga": "x....x"}), gain=0.3, pan=0.3, reverb=0.3, cut=6000)
    return s, s.mix(reverb(1.8, 3200, 0.025, 0.9), 0.14)


def boss_devourer():
    """Devorador (50): el glotón. Polca torpe de fagot, tuba y dulcémele, cada vez más
    hambrienta, con troncos y tambores de selva."""
    s = Score("boss_devourer", 4, 118, "I:4 A:8 A2:8 B:8 C:8 A2:8 B:8 D:8 A3:8", {
        "I": "Dm", "A": "Dm Dm Gm Dm Bb Gm A Dm", "B": "Gm Gm Dm Dm A A Dm D", "C": "Bb F Gm Dm Bb F E A", "D": "Dm Eb Dm Eb Gm Eb A A"}, seed=24)
    a = ("D3:.75 D3:.25 F3:.5 G3:.5 A3:1 r:1 | A3:.5 G3:.5 F3:.5 E3:.5 D3:1 r:1 | G3:.75 G3:.25 Bb3:.5 C4:.5 D4:1 r:1 | D4:.5 C4:.5 A3:.5 F3:.5 D3:1 r:1 |"
         "F3:.75 F3:.25 Bb3:.5 D4:.5 F4:1 D4:1 | Bb3:.5 A3:.5 G3:1 Bb3:1 r:1 | A3:.5 C#4:.5 E4:.5 C#4:.5 A3:.5 G3:.5 E3:1 | D3:1 A3:1 D3:1 r:1")
    b = ("Bb3:1 G3:.5 Bb3:.5 D4:2 | Eb4:.5 D4:.5 C4:.5 Bb3:.5 G3:2 | A3:1 F3:.5 A3:.5 D4:2 | E4:.5 D4:.5 C4:.5 A3:.5 F3:2 |"
         "C#4:1 A3:.5 C#4:.5 E4:2 | F4:.5 E4:.5 C#4:.5 A3:.5 G3:2 | F3:.5 A3:.5 D4:.5 A3:.5 F4:1 D4:1 | A3:1 D4:1 r:2")
    s.play("bassoon", s.sing("A A2 A3", a, 0.9) + s.sing("B", b, 0.85), gain=1.0, pan=-0.1, reverb=0.25)
    s.play("clarinet", s.sing("A2 A3", a, 0.6, shift=12) + s.sing("C", "D4:3 F4:1 | A4:3 C5:1 | Bb4:2 G4:2 | A4:4 | D5:3 C5:.5 Bb4:.5 | A4:2 F4:2 | G#4:2 B4:2 | A4:2 E4:2", 0.65),
           gain=0.6, pan=0.3, reverb=0.3)
    s.play("tuba", s.grid("I A A2 A3 B", "r...f...r...f...", 29, 0.95, hold=0.5) + s.grid("C D", "r.....r.f.......", 29, 0.95, hold=0.7), gain=0.95, reverb=0.15)
    s.play("dulcimer", s.grid("A2 B A3", "-.X.-.X.-.X.-.Xx", 57, 0.6) + s.grid("D", "0101010101010101", 57, 0.7), gain=0.5, pan=0.4, reverb=0.25, cut=4500)
    s.play("trombone", s.sing("D", "D3:2 A3:1 D3:1 | Eb3:2 Bb3:2 | D3:2 A3:1 D3:1 | Eb3:4 | G3:2 D4:2 | Eb4:2 Bb3:2 | A3:2 C#4:2 | E4:3 r:1", 0.9), gain=0.8, pan=-0.3, reverb=0.3)
    s.play("room", s.drums("A2 A3 B D", {"conga": "X..x..x.X..x..x.", "slap": "....x.......x.x.", "low": "X.......X.......", "wood2": "..x...x...x...xx"},
                           {"mid": "........x.xxXXXX", "low": "X...X...X.X.X.X."})
           + s.drums("I A C", {"low": "X.......x.......", "wood2": "....x.......x..."}), gain=0.75, pan=0.05, reverb=0.25, cut=6000)
    s.play("taiko", s.grid("D A3", "r.......r.....r.", 41, 0.9, longest=1), gain=0.6, reverb=0.4)
    return s, s.mix(reverb(1.1, 3000, 0.02, 0.8), 0.16)


# --- III. Las montañas olvidadas: músicas del mundo ----------------------------------------

def zone3a():
    """51-55: la montaña. Huayno lento de los Andes: zampoña, charango, guitarra y bombo legüero."""
    s = Score("zone3a", 4, 75, "I:2 A:8 B:8 C:8 A2:8 B:8", {
        "I": "Em Em", "A": "Em G D Em C G B Em", "B": "G D Em Em C G B B", "C": "Am Em Am Em C G D B"}, seed=31)
    a = ("E4:.5 G4:.5 B4:1 A4:.5 G4:.5 B4:1 | D5:1 B4:.5 A4:.5 G4:2 | A4:.5 F#4:.5 D5:1 A4:.5 F#4:.5 D4:1 | E4:4 |"
         "E5:.5 D5:.5 G4:1 C5:.5 D5:.5 E5:1 | D5:1 B4:.5 A4:.5 B4:2 | F#4:.5 A4:.5 B4:1 D#5:1 B4:1 | E4:4")
    b = ("B4:1.5 D5:.5 B4:1 G4:1 | A4:1.5 B4:.5 A4:1 F#4:1 | G4:1 E4:.5 G4:.5 B4:2 | E4:3 r:1 |"
         "E5:1.5 D5:.5 C5:1 G4:1 | D5:1.5 B4:.5 G4:2 | F#4:1 A4:1 B4:1 D#5:1 | B4:3 r:1")
    s.play("panflute", s.sing("A A2", a, 0.75) + s.sing("B", b, 0.75), gain=0.85, pan=0.1, reverb=0.45, cut=3800)
    s.play("panflute", s.sing("B", "G4:4 | F#4:4 | E4:4 | G4:3 r:1 | G4:4 | G4:4 | D#4:4 | F#4:3 r:1", 0.55), gain=0.4, pan=-0.35, reverb=0.5, cut=3000)
    s.play("twelve", s.grid("I A2 B C", "X.x.x.xx", 60, 0.7, 4, 0.7), gain=0.5, pan=-0.4, reverb=0.2, cut=4500)
    s.play("nylon", s.grid("A A2 B C", "0.123.12|0.213.21", 45, 0.75, hold=2), gain=0.75, pan=0.3, reverb=0.2)
    s.play("nylon", s.sing("C", "A4:1 C5:.5 B4:.5 A4:2 | B4:1 G4:.5 F#4:.5 E4:2 | A4:1 C5:.5 D5:.5 E5:2 | B4:4 | G4:1 E5:.5 D5:.5 C5:2 | D5:1 B4:.5 A4:.5 G4:2 | F#4:1 A4:1 D5:2 | B4:2 D#4:2", 0.9),
           gain=0.85, pan=-0.05, reverb=0.35)
    s.play("upright", s.grid("A A2 B C", "r.....f.r...f...", 28, 0.8, hold=0.8), gain=0.7, reverb=0.08)
    s.play("bassdrum", s.grid("I A A2 B", "r..r..r.", 41, 0.85, longest=0.8), gain=0.65, reverb=0.3)
    s.play("room", s.drums("A2 B", {"shaker": "x.o.x.o.", "rim": "....x.......x..."}), gain=0.35, pan=0.3, reverb=0.25, cut=6000)
    return s, s.mix(reverb(1.9, 3200, 0.04, 0.8), 0.15)


def zone3b():
    """56-60: los pasos altos. Estepa: violonchelo ronco como un violín de crin, bordón, voz
    grave, guitarra seca y un galope lento de tambor."""
    s = Score("zone3b", 4, 75, "I:2 A:8 A2:8 B:8 C:4 A2:8 B:8", {
        "I": "A5", "A": "Am Am G Am C G Em Am", "B": "C G Am Am F G Am Am", "C": "Am G F Am"}, seed=131)
    a = "A3:1.5 C4:.5 D4:1 E4:1 | G4:1 E4:1 A3:2 | D4:1.5 E4:.5 D4:1 B3:1 | A3:4 | E4:1.5 G4:.5 E4:1 C4:1 | D4:1 B3:1 G3:2 | B3:1 D4:1 E4:1 B3:1 | A3:4"
    b = "G4:2 E4:1 C4:1 | D4:2 B3:2 | C4:1 E4:1 A4:2 | E4:4 | C4:1 F4:1 A4:2 | G4:1 D4:1 B3:2 | C4:1 B3:1 A3:2 | A3:4"
    s.play("cello", s.sing("A A2", a, 0.85, legato=1.0) + s.sing("B", b, 0.85, legato=1.0), gain=1.0, pan=0.05, reverb=0.35, cut=3000)
    s.play("viola", s.sing("A2", a, 0.55, shift=7), gain=0.35, pan=0.4, reverb=0.45, cut=2500)
    s.play("contrabass", s.pad("I A A2 B C", 33, 2, 0.55), gain=0.5, reverb=0.25, cut=1200)
    s.play("shamisen", s.grid("A2 B C", "0.02.012", 57, 0.65), gain=0.5, pan=-0.4, reverb=0.25, cut=3000)
    s.play("ooh", s.sing("C", "A3+E4:4 | G3+D4:4 | F3+C4:4 | A3+E4:4", 0.6) + s.sing("B", "C3+G3:4 | D3+G3:4 | A2+E3:4 | A2+E3:4 | F3+C4:4 | G3+D4:4 | A2+E3:4 | A2+E3:4", 0.4), gain=0.65, pan=-0.1, reverb=0.6, cut=2200, loose=0.03)
    s.play("taiko", s.grid("I A A2 B", "r..rr...|r..rr.r.", 41, 0.7, longest=0.8), gain=0.6, reverb=0.35)
    s.play("room", s.drums("A2 B", {"rim": "..x...x.", "shaker": "o.o.o.oo"}), gain=0.25, pan=0.3, reverb=0.3, cut=5000)
    return s, s.mix(reverb(1.9, 2900, 0.04, 0.8), 0.145)


def zone3c():
    """61-65: portales, pinchos y láseres. Jardín japonés en 5/4: koto, shakuhachi, shamisén,
    maderas y mucho silencio entre las frases."""
    s = Score("zone3c", 5, 75, "I:2 A:8 B:8 A2:8 C:6 B:8", {
        "I": "Dm", "A": "Dm Dm Bb Bb Gm Gm A A", "B": "Gm Dm Bb A Gm Dm A Dm", "C": "Eb Eb Dm Dm Eb Dm"}, seed=32)
    a = ("A4:1 D5:1 C#5:.5 D5:.5 A4:2 | r:2 G4:.5 A4:.5 Bb4:1 A4:1 | F4:2 D4:1 F4:2 | r:5 |"
         "G4:1 Bb4:1 A4:.5 Bb4:.5 D5:2 | r:2 Eb5:.5 D5:.5 Bb4:1 G4:1 | A4:3 E4:2 | r:5")
    b = ("Bb4:3 A4:1 G4:1 | A4:4 r:1 | D5:3 Bb4:1 F4:1 | E4:4 r:1 | G4:2 A4:1 Bb4:2 | D5:4 r:1 | C#5:2 Bb4:1 A4:2 | D4:4 r:1")
    s.play("koto", s.sing("A A2", a, 0.8) + s.grid("B", "0.1.2.1.3.", 50, 0.6, hold=2), gain=0.9, pan=-0.2, reverb=0.4, cut=4500)
    s.play("shakuhachi", s.sing("B", b, 0.7) + s.sing("A2", "r:5 | r:5 | Bb4:4 r:1 | r:5 | r:5 | r:5 | E4:2 A4:2 r:1 | r:5", 0.5), gain=0.85, pan=0.15, reverb=0.6, cut=3200)
    s.play("shamisen", s.grid("A2 C", "r-.r-r-.f-", 50, 0.75), gain=0.55, pan=0.4, reverb=0.25, cut=4000)
    s.play("kalimba", s.grid("I A A2 C", "02413 02413", 57, 0.45), gain=0.4, pan=-0.45, reverb=0.5, effect=s.echo(1.5, 0.45))
    s.play("contrabass", s.grid("A A2 B", "r....|.....", 33, 0.6) + s.grid("C", "r....", 33, 0.8), gain=0.7, reverb=0.3, cut=2000)
    s.play("koto", s.sing("C", "Eb4+Bb4:1 G4:1 Bb4:1 Eb5:2 | D5:1 Bb4:1 G4:3 | D4+A4:1 F4:1 A4:1 D5:2 | C5:1 A4:1 F4:3 | Eb4+Bb4:1 G4:1 Bb4:1 D5:2 | A4:5", 0.85),
           gain=0.8, pan=-0.1, reverb=0.4, cut=4500)
    s.play("taiko", s.grid("I A2 C", "r.........|r.....r.r.", 43, 0.7, longest=1), gain=0.55, reverb=0.5)
    s.play("woodblock", s.grid("A A2 B", "0.........|......0.00", 62, 0.6, longest=0.2), gain=0.25, pan=0.5, reverb=0.6, cut=4000)
    return s, s.mix(reverb(2.4, 2800, 0.04, 1.0), 0.14)


def zone3d():
    """66-70: el desierto. Caravana en 7/8 (3+2+2): laúd, chirimía, sitar y tambores de mano."""
    s = Score("zone3d", 7, 150, "I:2 A:8 A2:8 B:8 C:8 A2:8 B:8", {
        "I": "D5", "A": "D D Eb D D Cm Eb D", "B": "Gm Gm D D Eb Cm D D", "C": "D Eb D Cm"}, seed=33)
    a = ("D4:2 Eb4:1 F#4:2 G4:2 | A4:3 G4:1 F#4:1 Eb4:2 | G4:2 F#4:1 Eb4:2 G4:2 | F#4:5 r:2 |"
         "A4:2 Bb4:1 A4:2 F#4:2 | G4:3 F#4:1 Eb4:1 C4:2 | Eb4:2 F#4:1 G4:2 Bb4:2 | D4:5 r:2")
    b = ("D5:3 C5:2 Bb4:2 | A4:1 Bb4:1 A4:1 G4:4 | F#4:3 A4:2 D5:2 | A4:5 r:2 | Bb4:3 A4:2 G4:2 | Eb4:1 F#4:1 G4:1 C5:4 | A4:3 F#4:2 Eb4:2 | D4:5 r:2")
    s.play("steel", s.sing("A", a, 0.9) + s.sing("A2", a, 0.8), gain=0.85, pan=-0.2, reverb=0.25, cut=4000)
    s.play("englishhorn", s.sing("B", b, 0.75) + s.sing("A2", a, 0.6), gain=0.8, pan=0.15, reverb=0.4, cut=3500)
    s.play("sitar", s.grid("I C A2", "0.10.1.", 50, 0.6, hold=2) + s.sing("C", "A4:3 Bb4:2 A4:2 | G4:7 | F#4:3 G4:2 F#4:2 | Eb4:7", 0.7), gain=0.65, pan=0.35, reverb=0.35, cut=4000)
    s.play("contrabass", s.pad("I A A2 B C", 38, 2, 0.6), gain=0.5, reverb=0.3, cut=1500)
    s.play("fretless", s.grid("A A2 B", "r..r.f.", 38, 0.85, hold=0.8), gain=0.7, reverb=0.1)
    s.play("room", s.drums("I A A2 B C", {"conga": "X..x.x.", "slap": "..x.x.x", "tamb": "...o.o."}, {"bongo": "x.xx.x.", "bongo2": ".x..x.x"})
           + s.drums("A2 B", {"shaker": "xoxoxox"}), gain=0.7, pan=-0.05, reverb=0.25, cut=6000)
    return s, s.mix(reverb(1.3, 3000, 0.03, 0.8), 0.15)


def zone3e():
    """71-74: las cuevas de cristal. Gamelán soñador: vibráfono, marimba y copas de cristal con
    motivos de 3, 4 y 5 notas que se cruzan y nunca coinciden igual."""
    s = Score("zone3e", 4, 75, "I:2 A:8 B:8 A2:8 C:8 B2:8", {
        "I": "Eadd9", "A": "Eadd9 Eadd9 C#m7 C#m7 Aadd9 Aadd9 B B", "B": "F#m7 F#m7 E E Aadd9 Aadd9 C#m7 B", "C": "Cadd9 Cadd9 E E Cadd9 Cadd9 B B"}, seed=34)

    def cross(parts, count, step, lo, vel):
        """Las notas del acorde de `count` en `count`, sin hacer caso del compás."""
        out = []
        for _, start, length in s.where(parts):
            for j in range(int(length * 4 / step)):
                at = j * step
                tones = s.harmony[start + int(at // 4)][0][0]
                ladder = [k for k in range(lo, lo + 30) if k % 12 in tones]
                out.append((start * 4 + at, step * 2.5, ladder[(j * 2) % count], vel * (1 if j % count == 0 else 0.65)))
        return out
    s.play("vibes", cross("I A B A2 B2", 5, 0.5, 52, 0.55), gain=0.7, pan=-0.35, reverb=0.5)
    s.play("marimba", cross("A2 B B2 C", 3, 1, 52, 0.6), gain=0.6, pan=0.4, reverb=0.4)
    s.play("celesta", cross("B2 C", 7, 0.5, 64, 0.35), gain=0.3, pan=0.1, reverb=0.7, cut=3500)
    s.play("glass", s.pad("A B A2 B2 C", 57, 3, 0.5), gain=0.4, reverb=0.7, cut=2500, loose=0.03)
    s.play("vibes", s.sing("A A2", "B4:3 F#4:1 | G#4:4 | E4:2 G#4:2 | B4:4 | C#5:3 B4:1 | A4:4 | F#4:2 D#4:2 | B4:4", 0.75)
           + s.sing("B B2", "A4:2 C#5:2 | E5:4 | B4:2 G#4:2 | E4:4 | E4:2 A4:2 | C#5:3 B4:1 | G#4:4 | F#4:4", 0.75), gain=0.8, pan=0.1, reverb=0.6)
    s.play("ooh", s.sing("C", "G4:4 | E4:4 | G#4:4 | B4:4 | G4:4 | C5:4 | B4:4 | F#4:4", 0.6) + s.pad("B2", 52, 2, 0.4), gain=0.7, pan=-0.1, reverb=0.8, cut=2500)
    s.play("fretless", s.grid("A A2 B B2 C", "r.......|....f...", 28, 0.7), gain=0.7, reverb=0.2)
    return s, s.mix(reverb(3.4, 3000, 0.05, 0.9), 0.135)


def boss_worm():
    """Gusano de arena (75): acecha debajo. Danza en 9/8 (2+2+2+3) cada vez más cerca: cuerdas
    que reptan por semitonos, chirimía grave, sitar y tambores."""
    s = Score("boss_worm", 9, 300, "I:4 A:8 A2:8 B:8 C:8 A2:8 B:8 C2:8 B2:8 A2:4", {
        "I": "E5", "A": "E E F E", "B": "Am Am E E F Dm E E", "C": "E F E Dm"}, seed=35)
    a = ("E4:2 F4:2 E4:2 G#4:3 | A4:2 G#4:2 F4:2 E4:3 | F4:2 G4:1 A4:1 C5:2 A4:3 | G#4:2 F4:2 E4:5")
    b = ("C5:2 B4:2 A4:2 E4:3 | A4:2 B4:2 C5:2 D5:3 | B4:2 A4:2 G#4:2 B4:3 | E4:6 r:3 | C5:2 A4:2 F4:2 A4:3 | D5:2 C5:2 A4:2 F4:3 | G#4:2 B4:2 D5:2 B4:3 | E4:6 r:3")
    creep = "E2:1 F2:1 E2:1 r:1 E2:1 F2:1 G#2:1 F2:1 E2:1"
    s.play("contrabass", s.sing("I A A2 B B2 C C2", creep, 0.9, legato=0.6), gain=0.85, pan=-0.2, reverb=0.25, cut=2500)
    s.play("cello", s.sing("A2 B2 C2", creep, 0.8, shift=12, legato=0.6), gain=0.55, pan=0.3, reverb=0.25, cut=3000)
    s.play("englishhorn", s.sing("A2", a, 0.8) + s.sing("B B2", b, 0.8), gain=0.85, pan=0.1, reverb=0.4, cut=3300)
    s.play("sitar", s.sing("A", a, 0.8) + s.grid("B B2 C C2", "0.1.0.1.2", 52, 0.6), gain=0.6, pan=-0.4, reverb=0.3, cut=3800)
    s.play("trombone", s.sing("C C2", "E3:6 G#3:3 | F3:9 | B3:6 G#3:3 | A3:6 F3:3", 0.8), gain=0.7, pan=0.25, reverb=0.4)
    s.play("strings", s.sing("C2", "B3:9 | C4:9 | E4:9 | D4:9", 0.6), gain=0.5, reverb=0.5, cut=3000)
    s.play("taiko", s.grid("A2 B B2 C2", "r.....r..|r..r..r.r", 40, 0.9, longest=1.5), gain=0.8, reverb=0.35)
    s.play("room", s.drums("I A A2 B B2 C C2", {"conga": "X...x.x..", "slap": "..x....x.", "bongo2": "....x...x"}, {"bongo": "x.x.x.xxx"})
           + s.drums("A2 B B2", {"shaker": "x.x.x.xoo", "tamb": "..o.o.o.."}), gain=0.7, reverb=0.25, cut=6000)
    return s, s.mix(reverb(1.5, 2800, 0.03, 0.8), 0.16)


# --- IV. La oscuridad de las catacumbas: suspense ---------------------------------------------

def zone4a():
    """76-80: las primeras salas. Suspense, casi sin melodía y sin batería: 5 tiempos muy lentos, coro,
    contrabajos, un órgano que asoma, campana, golpes lejanos y gotas. Una nave
    de piedra enorme."""
    s = Score("zone4a", 5, 60, "I:2 X:23", seed=4)
    drone, choir, high, cello, organ, bell, hits, drops, pizz, horn, swell = ([] for _ in range(11))
    # Bajo continuo que cambia pocas veces: do, re bemol, do, la bemol, fa sostenido, do.
    for bar, n, notes in ((0, 5, "C2+G2"), (5, 2, "Db2+Ab2"), (7, 4, "C2+G2"), (11, 3, "Ab1+Eb2"), (14, 3, "F#1+C2"),
                          (17, 2, "G1+D2"), (19, 4, "C2+G2"), (23, 2, "Db2+Ab2")):
        drone += [(bar * 5, n * 5 - 0.2, midi(x), 0.7) for x in notes.split("+")]
    # Coro: acordes cerrados que entran voz a voz y se quedan en el aire.
    for bar, n, notes in ((2, 2.4, "C4 Eb4 G4"), (5, 1.7, "Db4 F4 Ab4"), (7, 2.4, "C4 Eb4 Ab4"), (11, 1.7, "C4 Eb4 G4"),
                          (13, 1, "B3 Eb4 G4"), (14, 2.4, "C4 Eb4 F#4"), (17, 1.8, "B3 D4 Ab4"), (19, 2.4, "C4 Eb4 G4"),
                          (23, 1.8, "Db4 F4 Ab4")):
        for i, x in enumerate(notes.split()):
            choir.append((bar * 5 + i * 1.25, n * 5 - i * 1.25, midi(x), 0.62 + 0.06 * i))
    for bar, x in ((8.4, "Eb5"), (12.2, "D5"), (15.2, "C5"), (20.4, "G4"), (21.2, "Ab4")):
        high.append((bar * 5, 4.4, midi(x), 0.4))
    # El violonchelo pregunta y no se le contesta.
    cello += s.line(4, "r:1 C3:1.5 Eb3:.5 D3:2 | Db3:4 r:1", 0.75)
    cello += s.line(9, "r:2 G3:1 Ab3:.5 G3:1.5 | F#3:3 r:2", 0.75)
    cello += s.line(16, "r:1 C4:1 B3:.5 Ab3:.5 F#3:2 | G3:4.5 r:.5", 0.85)
    cello += s.line(21, "r:1 C3:1.5 Eb3:.5 D3:2 | C3:4 r:1", 0.7)
    horn += s.line(12, "r:1 Eb4:2 D4:1 C4:1 | B3:3 r:2", 0.6)
    organ += [(14 * 5, 14.5, midi(x), 0.6) for x in ("F#2", "C3", "Eb3", "A3")]
    organ += [(17 * 5, 9.5, midi(x), 0.7) for x in ("G2", "D3", "F3", "B3")]
    bell += [(b * 5, 5, midi(x), v) for b, x, v in ((0, "C3", 0.7), (7, "C3", 0.6), (11, "Ab2", 0.6), (19, "C3", 0.8), (23, "Db3", 0.5))]
    for b, v in ((1, 0.5), (3, 0.6), (6, 0.5), (9, 0.6), (13, 0.7), (16, 0.6), (18, 0.9), (22, 0.6), (24, 0.5)):
        hits += [(b * 5 + 2, 3, 36, v), (b * 5 + 2.45, 3, 36, v * 0.6)]  # latido: dos golpes
    # Pasos de contrabajo en pizzicato, que se acercan.
    for b, v in ((5, 0.45), (6, 0.55), (10, 0.5), (11, 0.6), (15, 0.6), (16, 0.7), (20, 0.5), (21, 0.55)):
        pizz += [(b * 5 + j, 0.6, midi("C2") + k, v * (1.1 if j == 0 else 0.9)) for j, k in ((0, 0), (1, 1), (2, 0), (3.5, 6), (4, 7))]
    rng = np.random.default_rng(9)
    at = 1.5
    while at < 124:
        key = int(rng.choice([72, 75, 79, 80, 84]))
        drops.append((at, 0.3, key, float(rng.uniform(0.3, 0.7))))
        if rng.random() < 0.35:
            drops.append((at + 0.18, 0.3, key - 5, 0.3))
        at += float(rng.uniform(2.2, 5.5))
    swell += [(b * 5 - 2.6, 2.6, 60, 0.6) for b in (11, 14, 19)]

    s.play("contrabass", drone, gain=0.8, reverb=0.3, cut=1800)
    s.play("ooh", choir, gain=1.0, pan=-0.15, reverb=0.9, cut=3000, loose=0.05)
    s.play("spacevoice", high, gain=0.35, pan=0.4, reverb=1.2, cut=2500)
    s.play("cello", cello, gain=0.95, pan=0.25, reverb=0.7, cut=3500)
    s.play("englishhorn", horn, gain=0.6, pan=-0.35, reverb=1.0, cut=3000)
    s.play("organ", organ, gain=0.65, reverb=0.9, cut=2200)
    s.play("churchbell", bell, gain=0.7, pan=-0.4, reverb=1.2, cut=2500)
    s.play("taiko", hits, gain=1.1, pan=0.1, reverb=1.0)
    s.play("upright", pizz, gain=0.7, pan=0.2, reverb=0.7)
    s.play("reverse", swell, gain=0.3, pan=-0.2, reverb=0.8, cut=2500)
    s.synth(drop, drops, gain=0.45, pan=0.5, reverb=1.6)
    return s, s.mix(reverb(4.8, 2200, 0.06, 1.0), 0.13)


def zone4b():
    """81-85: salas abandonadas. Un clavecín que alguien toca muy lejos, violas que contestan y
    un golpe de portón de vez en cuando."""
    s = Score("zone4b", 4, 62, "I:2 A:8 B:8 A2:8 C:8", {
        "I": "Fm Fm", "A": "Fm Db Bbm C Fm Db C Fm", "B": "Ab Eb Bbm Fm Gb Db C C", "C": "Fm Gb Fm Gb Db Bbm C C"}, seed=141)
    a = "C5:1.5 Db5:.5 C5:1 Ab4:1 | F4:3 r:1 | Db5:1.5 C5:.5 Bb4:1 F4:1 | E4:3 r:1 | F4:1 Ab4:1 C5:2 | Db5:1 Ab4:1 F4:2 | G4:1.5 Bb4:.5 E4:2 | F4:3 r:1"
    s.play("harpsichord", s.sing("A A2", a, 0.6) + s.grid("I A A2", "r...2.1.", 41, 0.5, hold=1.5), gain=0.75, pan=0.25, reverb=0.8, cut=3000, loose=0.02)
    s.play("viola", s.sing("B", "Eb4:3 C4:1 | Bb3:4 | Db4:3 F4:1 | C4:4 | Bb3:2 Db4:2 | F4:4 | E4:2 G4:2 | C4:4", 0.75, legato=1.02) + s.sing("A2", "Ab3:4 | F3:4 | F3:4 | G3:4 | Ab3:4 | Ab3:4 | Bb3:4 | Ab3:4", 0.55, legato=1.0),
           gain=0.85, pan=-0.25, reverb=0.65, cut=2700)
    s.play("contrabass", s.grid("B C", "r.......", 33, 0.7), gain=0.7, reverb=0.35, cut=1500)
    s.play("ooh", s.pad("C", 53, 3, 0.5), gain=0.75, pan=0.05, reverb=0.9, cut=2300, loose=0.05)
    s.play("pizzicato", s.sing("C", "r:2 C4:1 Db4:1 | r:4 | r:2 C4:1 Db4:1 | r:4 | r:1 F4:1 Ab4:1 F4:1 | r:4 | r:1 G4:1 E4:1 C4:1 | r:4", 0.6), gain=0.5, pan=0.4, reverb=0.9)
    s.play("bassdrum", [(b * 4, 2, 36, v) for b, v in ((0, 0.8), (9, 0.6), (18, 0.8), (26, 0.7), (30, 0.6))], gain=0.9, reverb=1.1)
    s.play("reverse", [(b * 4 - 2.4, 2.4, 60, 0.5) for b in (10, 18, 26)], gain=0.2, pan=-0.3, reverb=0.8, cut=2200)
    s.synth(chains, [(b * 4 + 2, 1, 80, 0.5) for b in (7, 16, 24, 32)], gain=0.17, pan=-0.5, reverb=1.4, cut=2600)
    return s, s.mix(reverb(4.0, 2300, 0.055, 0.9), 0.133)


def zone4c():
    """86-90: las salas de abajo. Un órgano solo da vueltas al mismo bajo en 3/4; se le suman
    pasos de pizzicato, una viola y voces."""
    ground = "Cm Bb Ab G Fm Eb Ddim G"
    s = Score("zone4c", 3, 63, "I:4 A:8 B:8 C:8 D:8 A2:8", {"I": "Cm Cm Fm G", "A": ground, "B": ground, "C": ground, "D": "Ab Ab Fm Fm Dbmaj7 Dbmaj7 G G"}, seed=42)
    s.play("organ", s.pad("I A A2", 48, 3, 0.55) + s.pad("D", 48, 4, 0.6), gain=0.7, pan=-0.1, reverb=0.7, cut=2200, loose=0.02)
    s.play("contrabass", s.grid("A B C D A2", "r..", 36, 0.8), gain=0.75, reverb=0.3, cut=1800)
    s.play("viola", s.sing("B", "G4:2 Eb4:1 | F4:3 | Eb4:2 C4:1 | D4:3 | C4:2 Ab3:1 | G3:3 | F4:1.5 Eb4:.5 D4:1 | G3:3", 0.75, legato=1.0)
           + s.sing("C", "C5:2 G4:1 | D5:2 Bb4:1 | C5:2 Ab4:1 | B4:3 | Ab4:2 C5:1 | Bb4:2 G4:1 | Ab4:1.5 G4:.5 F4:1 | D4:3", 0.8, legato=1.0), gain=0.85, pan=0.25, reverb=0.6, cut=3000)
    s.play("pizzicato", s.grid("B C A2", "0.1.2.|2.1.0.", 48, 0.6), gain=0.5, pan=-0.4, reverb=0.7)
    s.play("ooh", s.pad("C D", 55, 3, 0.55), gain=0.65, pan=0.05, reverb=0.9, cut=2500, loose=0.05)
    s.play("churchbell", [(b * 3, 3, midi(k), 0.6) for b, k in ((0, "C3"), (4, "C3"), (20, "C3"), (28, "Ab2"), (36, "C3"))], gain=0.45, pan=0.4, reverb=1.1, cut=2200)
    s.play("bassdrum", s.grid("I D A2", "r.....|...r..", 36, 0.6, longest=1), gain=0.6, reverb=1.0)
    s.synth(drop, [(4.2 + 5.7 * i, 0.3, [72, 79, 75, 84][i % 4], 0.4) for i in range(21)], gain=0.25, pan=0.5, reverb=1.5)
    return s, s.mix(reverb(4.2, 2200, 0.05, 0.9), 0.135)


def zone4d():
    """91-95: a hurtadillas. Marimba grave, clarinete y contrabajo pellizcado en 7/4, con huesos
    que chocan. Da más risa nerviosa que miedo... al principio."""
    s = Score("zone4d", 7, 100, "I:2 A:8 B:6 A2:8 C:6 B2:6", {
        "I": "Gm", "A": "Gm Gm Ab Gm Cm Gm D Gm", "B": "Ebm Ebm Gm Gm Ab D", "C": "Gm Ab Gm Ab D D"}, seed=142)
    a = ("G3:1 Bb3:1 D4:1 r:1 C#4:1 D4:2 | G3:1 Bb3:1 F4:1 r:1 E4:1 D4:2 | C4:1 Eb4:1 Ab3:1 r:1 G3:1 Ab3:2 | G3:3 r:4 |"
         "C4:1 Eb4:1 G4:1 r:1 F#4:1 G4:2 | D4:1 Bb3:1 G3:1 r:1 F#3:1 G3:2 | A3:1 C4:1 F#4:1 r:1 Eb4:1 D4:2 | G3:3 r:4")
    s.play("clarinet", s.sing("A2", a, 0.7) + s.sing("B B2", "Bb3:4 Gb4:3 | Eb4:7 | D4:4 Bb3:3 | G3:7 | C4:4 Eb4:3 | D4:5 r:2", 0.75), gain=0.85, pan=0.15, reverb=0.6, cut=2800)
    s.play("marimba", s.sing("A", a, 0.8) + s.grid("B B2 C", "0.1.2.1", 43, 0.6), gain=0.8, pan=-0.25, reverb=0.55)
    s.play("upright", s.grid("I A A2 B B2", "r..rf..", 31, 0.8, hold=0.4), gain=0.8, reverb=0.35)
    s.play("woodblock", s.grid("I A A2 C", "....0.1|..0....", 50, 0.6, longest=0.2), gain=0.3, pan=0.45, reverb=0.9, cut=3000)
    s.play("tremolo", s.pad("C B2", 43, 3, 0.5), gain=0.6, pan=0.25, reverb=0.7, cut=2300)
    s.play("spacevoice", s.sing("C", "D5:7 | r:7 | Bb4:7 | r:7 | A4:7 | r:7", 0.4), gain=0.35, pan=-0.4, reverb=1.1, cut=2200)
    s.play("bassdrum", s.grid("B C B2", "r......", 36, 0.6, longest=1), gain=0.6, reverb=0.9)
    s.synth(drop, [(3.3 + 7.9 * i, 0.3, [74, 81, 77][i % 3], 0.4) for i in range(int(s.bars * 7 / 7.9) - 1)], gain=0.2, pan=0.5, reverb=1.5)
    return s, s.mix(reverb(3.2, 2400, 0.045, 0.85), 0.137)


def zone4e():
    """96-99: lo más hondo. Algo respira ahí: latido, cuerdas en trémolo, un ostinato de piano
    grave que no descansa y susurros."""
    s = Score("zone4e", 6, 84, "I:2 A:6 B:6 C:6 A2:6 D:6", {
        "I": "A5", "A": "Am Am Fm Fm Am Am", "B": "Dm Dm Bbm Bbm Am E", "C": "Fm Am Fm Am Bb E", "D": "Am Am Ebm Ebm E E"}, seed=43)
    s.play("piano", s.grid("I A A2 B C", "r.o.r.f.r.o.", 33, 0.55, hold=0.9) + s.grid("D", "r.....r.....", 33, 0.6), gain=0.75, pan=-0.15, reverb=0.4, cut=2000)
    s.play("bassdrum", s.grid("I A A2 B C D", "rr..........", 36, 0.75, longest=1), gain=0.75, reverb=0.7)
    s.play("tremolo", s.pad("B C", 45, 3, 0.55) + s.pad("A2", 57, 2, 0.4), gain=0.6, pan=0.3, reverb=0.6, cut=2600)
    s.play("cello", s.sing("A", "r:2 A3:2 C4:1 B3:1 | A3:5 r:1 | r:2 Ab3:2 C4:1 Ab3:1 | F3:5 r:1 | r:2 E4:2 C4:1 B3:1 | A3:5 r:1", 0.8)
           + s.sing("C", "C4:3 Ab3:3 | A3:3 E3:3 | F4:3 C4:3 | E4:3 C4:3 | D4:3 Bb3:3 | B3:3 G#3:3", 0.85), gain=0.85, pan=0.1, reverb=0.6, cut=3000)
    s.play("ooh", s.sing("B", "D4+F4:6 | A4:6 | Db4+F4:6 | Bb4:6 | C4+E4:6 | B3+G#4:6", 0.6) + s.sing("D", "A3+E4:6 | C4+E4:6 | Bb3+Eb4:6 | Bb3+Gb4:6 | B3+E4:6 | G#3+E4:4 r:2", 0.6),
           gain=0.75, pan=-0.2, reverb=0.9, cut=2400, loose=0.05)
    s.play("spacevoice", s.sing("A2 D", "E5:6 | r:6 | C5:6 | r:6 | B4:6 | r:6", 0.35), gain=0.3, pan=0.4, reverb=1.1, cut=2200)
    s.synth(gust, [(b * 6, 11, 48 + b % 5, 0.7) for b in range(1, 32, 4)], gain=0.3, pan=-0.4, reverb=0.8)
    s.synth(chains, [(b * 6 + 3, 1, 82, 0.6) for b in (5, 13, 19, 25, 31)], gain=0.22, pan=0.5, reverb=1.3, cut=3000)
    return s, s.mix(reverb(4.5, 2000, 0.06, 0.9), 0.135)


def boss_jailer():
    """Carcelero (100): marcha al patíbulo. Caja apagada, órgano a pleno pulmón, coro, campana
    y cadenas; en medio, silencio y solo sus pasos."""
    s = Score("boss_jailer", 4, 88, "I:4 A:8 A2:8 S:4 B:8 A2:8 B2:8", {
        "I": "Dm", "A": "Dm Dm Gm Dm Bb Gm A A", "S": "Dm Eb Dm A", "B": "Bb F Gm Dm Eb Bb E A"}, seed=44)
    a = ("D3:1.5 D3:.5 F3:1 E3:1 | D3:2 A3:2 | Bb3:1.5 A3:.5 G3:1 Bb3:1 | A3:3 r:1 | D4:1.5 D4:.5 F4:1 D4:1 | Bb3:2 G3:2 | A3:1.5 C#4:.5 E4:1 G3:1 | A3:3 r:1")
    b = "D4+F4:3 F4:1 | C4+F4:4 | Bb3+D4:3 G4:1 | D4+F4:4 | Bb3+Eb4:3 G4:1 | D4+F4:4 | B3+E4:2 G#4:2 | C#4+A4:3 r:1"
    s.play("trombone", s.sing("A A2", a, 0.85), gain=0.85, pan=0.15, reverb=0.45, cut=3000)
    s.play("organ", s.pad("A2 B B2", 38, 5, 0.7), gain=0.75, reverb=0.55, cut=2600)
    s.play("aah", s.sing("B B2", b, 0.75) + s.sing("A2", a, 0.6, shift=12), gain=0.9, pan=-0.1, reverb=0.65, cut=2800, loose=0.03)
    s.play("contrabass", s.grid("I A A2 B B2", "r.r.r.r.", 33, 0.85, hold=0.5) + s.grid("S", "r...|..f.", 33, 0.9), gain=0.8, reverb=0.3, cut=2200)
    s.play("orchestra", s.drums("I A A2 B2", {"snare": "x..oxxx.x..ox.x.|x..oxxx.xxoxx.xx"}, vel=0.7) + s.drums("A2 B B2", {"kick": "X.......X......."}), gain=0.5, pan=-0.2,
           reverb=0.5, cut=3500)
    s.play("timpani", s.grid("A2 B B2", "r.....r.r.......", 33, 0.8, longest=1.5), gain=0.65, reverb=0.45)
    s.play("strings", s.grid("B2 A2", "0101010101010101", 57, 0.55), gain=0.45, pan=0.35, reverb=0.4, cut=2800)
    s.play("churchbell", [(start * 4, 4, midi("D3"), 0.8) for _, start, _ in s.sections] + [(b * 4, 4, midi("D3"), 0.7) for b in (21, 22, 23)], gain=0.55, pan=-0.35, reverb=0.9, cut=2200)
    s.synth(chains, [(b * 4 + 3, 1, 80, 0.8) for b in range(1, s.bars, 2)] + [(b * 4 + j, 1, 78, 0.9) for b in range(20, 24) for j in (1, 3)], gain=0.3, pan=0.45, reverb=0.9, cut=3000)
    s.play("bassdrum", s.grid("S", "r.....r.........", 36, 1.0, longest=1), gain=0.8, reverb=0.9)
    return s, s.mix(reverb(3.2, 2400, 0.05, 0.85), 0.15)


# --- V. Las cumbres del cielo: orquesta --------------------------------------------------

def zone5a():
    """101-105: los riscos, por encima de las nubes. Trompas anchas en re, arpa y cuerdas; 3/4
    que sube y se abre."""
    s = Score("zone5a", 3, 116, "I:4 A:16 B:16 A2:16 C:16 B2:16", {
        "I": "D D E/D D", "A": "D D E/D E/D G A D D D D E/D E/D G Em A A", "B": "Bm Bm G G D D A A Bm Bm G G Em A D D",
        "C": "F F C C Bb Bb F F Gm Gm F F Em Em A A"}, seed=51)
    a = ("D4:2 A4:1 | F#4:3 | E4:2 B4:1 | G#4:3 | B4:2 G4:1 | A4:1 C#5:1 E5:1 | D5:3 | A4:2 r:1 |"
         "D4:2 A4:1 | D5:3 | E5:2 B4:1 | G#4:3 | B4:1 D5:1 B4:1 | G4:2 E4:1 | A4:3 | r:3")
    b = ("F#5:2 D5:1 | B4:3 | D5:2 B4:1 | G4:3 | A4:1 D5:1 F#5:1 | F#5:2 D5:1 | E5:3 | C#5:2 r:1 |"
         "F#5:2 D5:1 | B4:2 D5:1 | G5:2 D5:1 | B4:3 | E5:1 D5:1 B4:1 | C#5:1 E5:1 C#5:1 | D5:3 | r:3")
    s.play("horns", s.sing("A A2", a, 0.8, legato=1.0) + s.sing("B2", b, 0.8, shift=-12, legato=1.0), gain=0.95, pan=-0.2, reverb=0.5)
    s.play("strings", s.sing("B B2", b, 0.75, legato=1.02) + s.pad("A A2", 50, 3, 0.45), gain=0.85, pan=0.15, reverb=0.45, cut=4000)
    s.play("harp", s.grid("I A C", "012343", 50, 0.6, hold=3), gain=0.6, pan=0.4, reverb=0.45)
    s.play("flute", s.sing("C", "C5:1 F5:1 A5:1 | G5:2 F5:1 | E5:3 | C5:2 E5:1 | D5:1 F5:1 D5:1 | Bb4:2 D5:1 | C5:3 | A4:3 |"
                           "Bb4:1 D5:1 G5:1 | F5:2 D5:1 | C5:3 | A4:3 | G4:1 B4:1 E5:1 | D5:2 B4:1 | C#5:3 | E5:3", 0.7), gain=0.75, pan=0.1, reverb=0.5, cut=4500)
    s.play("oboe", s.sing("A2", "F#4:3 | A4:3 | G#4:3 | B4:3 | D5:3 | C#5:3 | A4:3 | F#4:3 | F#4:3 | A4:3 | B4:3 | B4:3 | G4:3 | B4:3 | E4:3 | C#5:3", 0.5), gain=0.45, pan=0.3, reverb=0.5)
    s.play("contrabass", s.grid("A A2 B B2 C", "r..|..f", 36, 0.75, hold=1), gain=0.75, reverb=0.25)
    s.play("trombone", s.pad("B2", 45, 3, 0.55), gain=0.55, pan=-0.35, reverb=0.45)
    s.play("timpani", s.grid("B B2", "r.....|r.r.r.", 38, 0.6, longest=1), gain=0.45, reverb=0.45)
    s.play("orchestra", s.drums("B2", {"crash": "x..|...|...|..."}), gain=0.15, reverb=0.5, cut=5000)
    return s, s.mix(reverb(2.2, 4000, 0.035, 0.8), 0.15)


def zone5b():
    """106-110: aguas termales y el mirador. Maderas y arpa que se funden como el vapor, muy
    despacio, sin prisa por llegar a ningún acorde."""
    s = Score("zone5b", 4, 72, "I:2 A:8 B:8 C:8 A2:8 B2:4", {
        "I": "Fmaj7 G", "A": "Fmaj7 G Fmaj7 G Am7 G Fmaj7 Fmaj7", "B": "Abmaj7 Abmaj7 Fmaj7 Fmaj7 Dbmaj7 Dbmaj7 C C", "C": "Am7 D Am7 D Fmaj7 Em7 Dm7 G"}, seed=151)
    a = "E4:1 A4:1 C5:2 | D5:3 B4:1 | A4:1 C5:1 E5:2 | D5:4 | C5:1.5 B4:.5 G4:2 | B4:3 G4:1 | A4:2 E4:2 | C5:4"
    b = "C5:3 G4:1 | Eb5:4 | C5:3 A4:1 | E5:4 | F4:2 Ab4:2 | C5:4 | G4:2 C5:2 | E5:4"
    s.play("harp", s.grid("I A A2 B B2 C", "0.2.4.3.|0.1.3.2.", 45, 0.55, hold=3), gain=0.7, pan=-0.3, reverb=0.5)
    s.play("flute", s.sing("A2", a, 0.65, legato=1.0) + s.sing("B", b, 0.65, legato=1.0), gain=0.75, pan=0.1, reverb=0.55, cut=3500)
    s.play("clarinet", s.sing("A", a, 0.65, legato=1.0) + s.sing("C", "E4:2 G4:2 | F#4:4 | C5:2 B4:2 | A4:4 | A4:2 C5:2 | B4:2 G4:2 | F4:2 A4:2 | B4:4", 0.65, legato=1.0), gain=0.8, pan=-0.05, reverb=0.5)
    s.play("slowstrings", s.pad("B B2 C A2", 48, 4, 0.5), gain=0.6, pan=0.15, reverb=0.55, cut=2800, loose=0.03)
    s.play("vibes", s.sing("B2", "C5:4 | Eb5:4 | C5:4 | A4:4", 0.5), gain=0.4, pan=0.4, reverb=0.7)
    s.play("contrabass", s.grid("A2 B B2 C", "r...", 33, 0.6), gain=0.6, reverb=0.3, cut=1800)
    return s, s.mix(reverb(2.9, 3200, 0.04, 0.85), 0.137)


def zone5c():
    """111-115: entre corrientes de aire. Scherzo en 6/8: cuerdas en pizzicato y las maderas
    persiguiéndose."""
    s = Score("zone5c", 6, 258, "I:4 A:8 A2:8 B:8 C:8 A2:8 D:8 B:8 C:8 A2:8 B:8 A2:8", {
        "I": "Gm Gm Cm D", "A": "Gm Gm Cm D Gm Eb Cm,D Gm", "B": "Bb F Gm D Eb Bb Cm D", "C": "Cm Gm Cm Gm Ab Eb D D", "D": "G G C D Em C D G"}, seed=52)
    a = ("D4:1 G4:1 Bb4:1 D5:2 Bb4:1 | A4:1 Bb4:1 A4:1 G4:3 | C4:1 Eb4:1 G4:1 C5:2 Eb5:1 | D5:3 A4:2 r:1 |"
         "D4:1 G4:1 Bb4:1 D5:2 F5:1 | Eb5:2 Bb4:1 G4:3 | C5:1 Bb4:1 G4:1 F#4:1 A4:1 C5:1 | G4:5 r:1")
    b = ("F5:2 D5:1 Bb4:3 | C5:2 A4:1 F4:3 | Bb4:1 A4:1 G4:1 D5:3 | F#4:2 A4:1 D5:3 | Eb5:2 Bb4:1 G4:3 | D5:2 Bb4:1 F4:3 | G4:1 C5:1 Eb5:1 G5:2 Eb5:1 | D5:5 r:1")
    s.play("pizzicato", s.grid("I A A2 B C D", "r.21.2|r.12.1", 43, 0.75), gain=0.9, pan=-0.2, reverb=0.35)
    s.play("clarinet", s.sing("A A2", a, 0.7) + s.sing("D", "D4:3 G4:3 | B4:3 A4:2 G4:1 | E4:3 G4:3 | F#4:5 r:1 | G4:3 B4:3 | C5:3 G4:3 | A4:3 F#4:3 | G4:5 r:1", 0.7), gain=0.85, pan=0.1, reverb=0.35)
    s.play("flute", s.sing("B", b, 0.65) + [(at + 3, d, k, v * 0.7) for at, d, k, v in s.sing("A2", a, 0.6)], gain=0.65, pan=0.35, reverb=0.4, cut=4500)
    s.play("bassoon", s.sing("C", "C3:1 Eb3:1 G3:1 C4:2 G3:1 | D4:2 Bb3:1 G3:3 | C3:1 Eb3:1 G3:1 Eb4:2 C4:1 | D4:3 Bb3:3 | Ab3:2 C4:1 Eb4:3 | G3:2 Bb3:1 Eb4:3 | D4:1 C4:1 A3:1 F#3:2 A3:1 | D3:5 r:1", 0.85),
           gain=0.9, pan=-0.1, reverb=0.35)
    s.play("strings", s.pad("B D", 55, 3, 0.45) + s.grid("C", "--x--x", 55, 0.6, longest=0.6), gain=0.5, pan=0.25, reverb=0.4, cut=3500)
    s.play("contrabass", s.grid("A2 B C D", "r..f..", 31, 0.7, hold=0.4), gain=0.65, reverb=0.2)
    s.play("orchestra", s.drums("A2 B", {"tamb": "x..o.o"}), gain=0.15, pan=0.4, reverb=0.35, cut=5000)
    s.synth(gust, [(b * 6, 20, 58 + b % 7, 0.7) for b in range(3, s.bars - 4, 9)], gain=0.2, pan=-0.45, reverb=0.4)
    return s, s.mix(reverb(1.5, 3800, 0.025, 0.75), 0.145)


def zone5d():
    """116-120: el nido de águilas y la cumbre. Himno que nace en un violonchelo solo y acaba
    con toda la orquesta."""
    s = Score("zone5d", 4, 76, "I:2 A:8 A2:8 B:8 A3:8 C:8", {
        "I": "Eb Eb", "A": "Eb Bb Cm Ab Eb Gm Ab Bb", "B": "Cm Gm Ab Eb Fm Cm Ab Bb", "C": "Ab Eb Fm Cm Ab Bb Eb Bb"}, seed=152)
    a = "G3:2 Bb3:1 Eb4:1 | D4:2 Bb3:2 | C4:1 Eb4:1 G4:2 | C4:3 Bb3:1 | G3:1 Bb3:1 Eb4:2 | D4:1 F4:1 G4:2 | Ab4:1 G4:1 Eb4:1 C4:1 | D4:4"
    b = "Eb5:2 D5:1 C5:1 | D5:3 Bb4:1 | C5:2 Eb5:2 | Bb4:4 | Ab4:1 C5:1 F5:2 | Eb5:2 C5:2 | C5:1 Ab4:1 Eb4:1 Ab4:1 | Bb4:4"
    s.play("cello", s.sing("A A2 A3", a, 0.8, legato=1.02), gain=0.85, pan=0.15, reverb=0.45, cut=3200)
    s.play("strings", s.sing("B", b, 0.75, legato=1.02) + s.sing("A3", a, 0.75, shift=12, legato=1.02) + s.pad("C", 51, 3, 0.5), gain=0.9, pan=-0.1, reverb=0.5, cut=3600)
    s.play("slowstrings", s.pad("A2 B A3", 46, 3, 0.5), gain=0.6, pan=0.1, reverb=0.5, cut=2600, loose=0.02)
    s.play("horns", s.sing("A3", "Eb4:4 | F4:4 | G4:4 | Eb4:4 | Eb4:4 | D4:4 | C4:4 | F4:4", 0.7) + s.sing("C", "C4:2 Eb4:2 | G4:4 | F4:2 Ab4:2 | G4:4 | Ab4:2 C5:2 | Bb4:3 F4:1 | G4:4 | F4:4", 0.75), gain=0.8, pan=-0.3, reverb=0.5)
    s.play("oboe", s.sing("A2", "Bb4:4 | F4:4 | Eb5:4 | C5:4 | Bb4:4 | D5:4 | C5:4 | Bb4:4", 0.5, legato=1.0), gain=0.5, pan=0.35, reverb=0.5, cut=3300)
    s.play("contrabass", s.grid("A2 B A3 C", "r...f...", 34, 0.75), gain=0.75, reverb=0.25)
    s.play("timpani", s.grid("A3", "r.......|r.....rr", 34, 0.6, longest=1.5), gain=0.5, reverb=0.45)
    s.play("harp", s.grid("B C", "0.1.2.3.", 51, 0.5, hold=2.5), gain=0.45, pan=0.4, reverb=0.45)
    return s, s.mix(reverb(2.4, 3500, 0.035, 0.8), 0.145)


def zone5e():
    """121-124: se acerca la tormenta. Trémolos que crecen, timbales como truenos, metales graves
    y una melodía de violines que intenta pasar por encima."""
    s = Score("zone5e", 4, 126, "I:4 A:8 A2:8 B:8 C:8 A2:8 B2:8 C:8 B2:8", {
        "I": "Cm Cm Ab G", "A": "Cm Cm Ab Ab Fm Fm G G", "B": "Cm Ab Eb Bb Fm Cm D G", "C": "Db Db Cm Cm Db Db G G"}, seed=53)
    a = ("C4:1 D4:1 Eb4:1 G4:1 | F4:1 Eb4:1 D4:2 | C4:1 Eb4:1 Ab4:1 C5:1 | Bb4:1 Ab4:1 G4:2 | F4:1 G4:1 Ab4:1 C5:1 | Bb4:1 Ab4:1 F4:2 | D4:1 F4:1 G4:1 B4:1 | D5:3 r:1")
    b = "G4:3 Eb5:1 | C5:3 Ab4:1 | Bb4:3 G5:1 | F5:3 D5:1 | C5:2 Ab4:1 F4:1 | G4:2 C5:1 Eb5:1 | D5:2 F#4:1 A4:1 | G4:3 r:1"
    s.play("tremolo", s.pad("I A A2 B2 C", 48, 3, 0.6), gain=0.7, pan=-0.3, reverb=0.4, cut=3000)
    s.play("viola", s.sing("A A2", a, 0.8), gain=0.8, pan=0.2, reverb=0.35, cut=3500)
    s.play("strings", s.sing("B B2", b, 0.8, legato=1.02) + s.sing("A2", a, 0.6), gain=0.9, pan=-0.05, reverb=0.45, cut=3800)
    s.play("horns", s.sing("B2", "Eb4:4 | C4:4 | Bb3:4 | D4:4 | Ab3:4 | G3:4 | A3:4 | B3:3 r:1", 0.75) + s.sing("C", "r:4 | Db4:1 F4:1 Ab4:2 | r:4 | C4:1 Eb4:1 G4:2 | r:4 | F4:1 Ab4:1 Db5:2 | B3:2 D4:2 | G4:4", 0.85),
           gain=0.8, pan=0.3, reverb=0.45)
    s.play("trombone", s.grid("C", "X.....x.X.......", 41, 0.8, 3, 0.6), gain=0.6, pan=-0.2, reverb=0.4)
    s.play("contrabass", s.grid("A A2 B B2 C", "r.r.r.r.r.r.f.f.", 33, 0.8, hold=0.6), gain=0.85, reverb=0.2, cut=2500)
    s.play("timpani", s.grid("I C", "r...............|r...........rrrr", 36, 0.8, longest=1) + s.grid("A2 B B2", "r.....r.....r.r.", 36, 0.65, longest=1), gain=0.75, reverb=0.45)
    s.play("orchestra", s.drums("B2 A2", {"snare": "..x...x...x..xxx"}, vel=0.7) + s.drums("C", {"kick": "X..............."}), gain=0.35, pan=0.1, reverb=0.45, cut=4000)
    s.synth(gust, [(b * 4, 14, 50 + b % 6, 0.8) for b in range(0, s.bars - 4, 5)], gain=0.28, pan=0.4, reverb=0.4)
    return s, s.mix(reverb(2.0, 3500, 0.03, 0.8), 0.155)


def boss_condor():
    """Cóndor (125): persecución en las alturas. Orquesta al galope en 12/8, fanfarria de
    trompetas, contracanto de trompas y caja militar."""
    s = Score("boss_condor", 12, 438, "I:4 A:8 A2:8 B:8 C:8 A2:8 B:8 D:8 C:8 A2:8 B:4", {
        "I": "Em Em C D", "A": "Em C D Em Em C Am B", "B": "G D Am Em", "C": "Am Am Em Em F F B B", "D": "Em F Em F G F B B"}, seed=54)
    a = ("E4:3 B4:5 A4:1 G4:2 F#4:1 | G4:3 E5:5 D5:1 C5:3 | D5:3 A4:3 F#4:3 A4:3 | B4:9 r:3 |"
         "E4:3 B4:5 A4:1 G4:2 F#4:1 | G4:3 C5:3 E5:3 G5:3 | A5:3 G5:2 E5:1 C5:3 A4:3 | F#4:3 B4:3 D#5:3 r:3")
    b = "D5:5 B4:1 G4:3 B4:3 | A4:5 F#4:1 D4:3 F#4:3 | C5:3 E5:3 A5:5 G5:1 | G5:6 E5:3 r:3"
    gallop = "r.rr.rr.rf.f"
    s.play("strings", s.grid("I A A2 C D", "0.01.02.01.0", 52, 0.75, hold=0.7), gain=0.75, pan=-0.3, reverb=0.3, cut=3500)
    s.play("contrabass", s.grid("I A A2 B C D", gallop, 28, 0.85, hold=0.6), gain=0.85, reverb=0.15, cut=2500)
    s.play("trumpet", s.sing("A2", a, 0.8) + s.sing("B", b, 0.85), gain=0.8, pan=0.15, reverb=0.4, cut=3800)
    s.play("horns", s.sing("A", a, 0.85) + s.sing("B", "B3:12 | A3:12 | C4:6 E4:6 | E4:9 r:3", 0.7)
           + s.sing("C", "A3:3 C4:3 E4:6 | A4:6 G4:3 E4:3 | B3:3 E4:3 G4:6 | B4:9 r:3 | A3:3 C4:3 F4:6 | A4:6 F4:3 C4:3 | B3:3 D#4:3 F#4:6 | B4:9 r:3", 0.85), gain=0.9, pan=-0.15, reverb=0.45)
    s.play("flute", s.sing("D", "E5:2 F#5:1 G5:3 F#5:2 E5:1 B4:3 | F5:2 E5:1 C5:3 A4:6 | E5:2 F#5:1 G5:3 B4:6 | C5:3 A4:3 F4:6 | G4:3 B4:3 D5:6 | F5:3 C5:3 A4:6 | F#4:3 A4:3 B4:6 | D#5:9 r:3", 0.75),
           gain=0.7, pan=0.3, reverb=0.45, cut=4500)
    s.play("trombone", s.pad("A2 B", 45, 3, 0.6) + s.grid("D", "X.....x..X..", 45, 0.75, 3, 0.5), gain=0.6, pan=0.35, reverb=0.4)
    s.play("orchestra", s.drums("A A2 B D", {"snare": "x.oxo.x.oxoo", "kick": "X.....X....."}, {"snare": "xxxxxxXXXXXX"}, 0.85) + s.drums("B", {"crash": "x...........|............"}, vel=0.5), gain=0.5, reverb=0.35, cut=4500)
    s.play("timpani", s.grid("I C", "r.....r..rrr", 40, 0.85, longest=2) + s.grid("A2 B", "r.....f.....", 40, 0.7, longest=2), gain=0.65, reverb=0.4)
    s.synth(gust, [(b * 12, 60, 55 + b % 7, 0.7) for b in range(0, s.bars - 5, 7)], gain=0.2, pan=-0.4, reverb=0.3)
    return s, s.mix(reverb(1.8, 3800, 0.03, 0.75), 0.165)


# --- VI. El reino del hielo: piano y celesta ------------------------------------------------

def zone6a():
    """126-130: primeras nieves. Nocturno para piano solo en 3/4; luego se posa encima un
    violonchelo."""
    s = Score("zone6a", 3, 80, "I:2 A:8 A2:8 B:8 A3:8 C:8 B2:8 A2:8", {
        "I": "Am", "A": "Am F Dm E Am F Dm,E Am", "B": "C G F C Dm Am Bb E", "C": "F Em Dm Am F C E E"}, seed=61)
    a = ("r:1 E5:1.5 D5:.5 | C5:2 A4:1 | r:1 D5:1.5 C5:.5 | B4:2 r:1 | r:1 E5:1.5 F5:.5 | E5:1 C5:1 A4:1 | F4:1 A4:.5 B4:1.5 | A4:2 r:1")
    b = ("G4:1 C5:1 E5:1 | D5:2 B4:1 | A4:1 C5:1 F5:1 | E5:3 | F5:1.5 E5:.5 D5:1 | C5:2 A4:1 | D5:1 Bb4:1 F4:1 | E4:2 G#4:1")
    s.play("piano", s.sing("A A2 A3", a, 0.62) + s.sing("B B2", b, 0.66) + s.sing("C", "A4:3 | G4:3 | F4:2 A4:1 | E4:3 | C5:3 | G4:2 E4:1 | B4:3 | G#4:2 r:1", 0.55), gain=1.0, pan=0.1, reverb=0.45, loose=0.015)
    s.play("piano", s.grid("I A A2 A3 B B2 C", "r.123.", 41, 0.42, hold=2.5), gain=0.75, pan=-0.2, reverb=0.4, loose=0.015)
    s.play("cello", s.sing("A3", "A3:3 | A3:2 C4:1 | D4:3 | B3:3 | C4:3 | A3:3 | F3:1 A3:1 G#3:1 | A3:3", 0.6, legato=1.02) + s.sing("B2", "E4:3 | D4:3 | C4:3 | G3:3 | A3:3 | E4:3 | D4:3 | B3:3", 0.6, legato=1.02),
           gain=0.65, pan=0.25, reverb=0.6, cut=3000, loose=0.03)
    s.play("celesta", s.sing("C", "r:2 C6:1 | r:2 B5:1 | r:2 A5:1 | r:2 E5:1 | r:2 C6:1 | r:2 G5:1 | r:2 B5:1 | r:3", 0.4), gain=0.35, pan=0.45, reverb=0.8, cut=3500)
    s.synth(gust, [(b * 3, 12, 60 + b % 5, 0.6) for b in range(4, 54, 11)], gain=0.13, pan=-0.45, reverb=0.5)
    return s, s.mix(reverb(2.8, 3000, 0.03, 0.8), 0.125)


def zone6b():
    """131-135: glaciares y el paso helado. Vals de patinadores: piano, pizzicatos que saltan y
    copas de cristal frotadas."""
    s = Score("zone6b", 3, 96, "I:4 A:16 B:16 A2:16 C:16", {
        "I": "Dm Dm A A", "A": "Dm Dm Gm Gm C C F A Dm Dm Gm Gm Em A Dm Dm", "B": "F C Dm Am Bb F Gm A F C Dm Am Bb A Dm Dm", "C": "Bb Bb Gm Gm Dm Dm A A Bb Bb Gm Gm A A Dm Dm"}, seed=161)
    a = ("A4:2 D5:1 | F5:2 E5:1 | D5:2 Bb4:1 | G4:3 | G4:2 C5:1 | E5:2 D5:1 | C5:2 A4:1 | C#5:3 |"
         "A4:2 D5:1 | F5:2 E5:1 | D5:1 G5:1 F5:1 | D5:3 | E5:2 B4:1 | C#5:1 E5:1 C#5:1 | D5:3 | r:3")
    b = ("C5:2 A4:1 | G4:3 | F4:1 A4:1 D5:1 | C5:3 | D5:2 Bb4:1 | A4:2 F4:1 | Bb4:1 A4:1 G4:1 | A4:3 |"
         "C5:2 F5:1 | E5:3 | D5:1 F5:1 D5:1 | C5:2 A4:1 | Bb4:1 D5:1 F5:1 | E5:2 C#5:1 | D5:3 | r:3")
    s.play("piano", s.sing("A A2", a, 0.6) + s.sing("B", b, 0.6), gain=0.9, pan=0.1, reverb=0.4, cut=5000)
    s.play("piano", s.grid("A B A2", "rxx", 41, 0.45, 3, 0.7), gain=0.6, pan=-0.15, reverb=0.35)
    s.play("pizzicato", s.grid("I A2 C", "-01|-20", 57, 0.55), gain=0.5, pan=-0.4, reverb=0.45)
    s.play("glass", s.sing("C", "F5:3 | D5:3 | Bb4:3 | G4:3 | A4:3 | F4:3 | E4:3 | A4:3 | D5:3 | F5:3 | D5:3 | Bb4:3 | C#5:3 | E5:3 | D5:3 | r:3", 0.55), gain=0.55, pan=0.2, reverb=0.7, cut=2600, loose=0.02)
    s.play("cello", s.sing("C", "D3:3 | F3:3 | G3:3 | D3:3 | D3:3 | A3:3 | C#4:3 | A3:3 | Bb3:3 | F3:3 | G3:3 | D3:3 | E3:3 | G3:3 | F3:3 | D3:3", 0.6, legato=1.0), gain=0.65, pan=-0.1, reverb=0.5, cut=2700)
    s.play("slowstrings", s.pad("A2", 53, 3, 0.4), gain=0.4, pan=0.3, reverb=0.55, cut=2500, loose=0.02)
    s.play("contrabass", s.grid("B A2", "r..", 38, 0.6), gain=0.5, reverb=0.3, cut=1500)
    return s, s.mix(reverb(2.6, 3100, 0.035, 0.8), 0.135)


def zone6c():
    """136-140: el lago helado y la aurora. Celesta y caja de música en círculos, cuerdas
    quietas, voces lejanas. Casi no pasa nada."""
    s = Score("zone6c", 4, 70, "I:2 A:8 B:8 A2:8 C:4 B2:8", {
        "I": "Dadd9", "A": "Dadd9 Bm7 Gmaj7 Gmaj7 Dadd9 Bm7 Em7 A", "B": "Gmaj7 A F#m7 Bm7 Gmaj7 D Em7 A", "C": "Bb C Bb C"}, seed=62)
    s.play("musicbox", s.grid("I A A2", "0.2.4.3.1.3.2.4.", 62, 0.5, hold=3), gain=0.65, pan=0.3, reverb=0.6, cut=4000)
    s.play("celesta", s.sing("A2 A", "A4:3 F#4:1 | D5:4 | r:1 B4:1 D5:1 F#5:1 | E5:4 | A4:3 F#4:1 | B4:4 | r:1 G4:1 B4:1 D5:1 | C#5:3 r:1", 0.6)
           + s.sing("B B2", "D5:2 B4:2 | C#5:3 A4:1 | A4:2 C#5:2 | B4:4 | D5:2 F#5:2 | A4:3 F#4:1 | G4:2 B4:2 | A4:4", 0.6), gain=0.95, pan=-0.1, reverb=0.6, cut=4000)
    s.play("slowstrings", s.pad("B A2 C B2", 50, 4, 0.5), gain=0.6, pan=0.1, reverb=0.6, cut=2800, loose=0.03)
    s.play("glass", s.sing("C", "F5:4 | E5:4 | D5:4 | G5:4", 0.4), gain=0.35, pan=-0.4, reverb=0.8, cut=2500)
    s.play("ooh", s.sing("B2", "B3+D4:4 | C#4+E4:4 | A3+C#4:4 | B3+D4:4 | B3+D4:4 | A3+D4:4 | G3+B3:4 | A3+C#4:4", 0.5), gain=0.6, pan=0.2, reverb=0.8, cut=2300, loose=0.05)
    s.play("harp", s.grid("C B2", "0123432101234321", 50, 0.45, hold=3), gain=0.45, pan=-0.35, reverb=0.55)
    s.play("contrabass", s.grid("A A2 B B2 C", "r...", 33, 0.5), gain=0.55, reverb=0.3, cut=1500)
    return s, s.mix(reverb(4.0, 3000, 0.05, 0.8), 0.125)


def zone6d():
    """141-145: grutas azules y niebla helada. Un violonchelo solo que se contesta a sí mismo,
    ecos de piano y hielo que cruje."""
    s = Score("zone6d", 4, 60, "I:2 A:8 B:8 C:4 A2:8 B2:4", {
        "I": "Bm", "A": "Bm G Em F# Bm G F# Bm", "B": "D A Em Bm G D C#dim F#", "C": "G Em C F#"}, seed=162)
    a = "F#3:2 B3:1 C#4:1 | D4:3 B3:1 | G3:1 B3:1 E4:2 | C#4:4 | D4:2 F#4:2 | E4:1 D4:1 B3:2 | A#3:2 C#4:2 | B3:4"
    s.play("cello", s.sing("A A2", a, 0.75, legato=1.03), gain=1.0, pan=0.1, reverb=0.6, cut=3000, loose=0.02)
    s.play("viola", s.sing("A2", "r:2 F#4:2 | r:2 G4:2 | r:2 B4:2 | r:2 A#4:2 | r:2 F#4:2 | r:2 G4:2 | r:2 E4:2 | r:2 D4:2", 0.5, legato=1.0), gain=0.55, pan=-0.4, reverb=0.8, cut=2600)
    s.play("piano", s.sing("B", "A4:1 F#4:1 D4:2 | r:1 E4:1 A4:2 | B4:1 G4:1 E4:2 | r:1 D4:1 F#4:2 | B4:1 G4:1 D4:2 | r:1 F#4:1 A4:2 | G4:1 E4:1 C#4:2 | r:1 A#3:1 C#4:2", 0.5)
           + s.sing("B2", "A4:1 F#4:1 D4:2 | r:1 E4:1 A4:2 | B4:1 G4:1 E4:2 | r:1 D4:1 F#4:2", 0.45), gain=0.95, pan=-0.1, reverb=0.6, effect=s.echo(1, 0.4))
    s.play("piano", s.grid("A2 B C B2", "r...", 26, 0.5) + s.grid("A2 B C B2", "r...", 38, 0.45), gain=0.6, reverb=0.5)
    s.play("slowstrings", s.pad("C B B2", 50, 3, 0.45), gain=0.6, pan=0.25, reverb=0.7, cut=2400, loose=0.04)
    s.play("ooh", s.sing("C", "D4+G4:4 | E4+B4:4 | E4+G4:4 | C#4+F#4:4", 0.5), gain=0.6, pan=0.05, reverb=0.9, cut=2200, loose=0.05)
    s.synth(gust, [(b * 4, 12, 56 + b % 6, 0.7) for b in range(1, s.bars - 3, 8)], gain=0.2, pan=-0.4, reverb=0.5)
    s.synth(chains, [(b * 4 + 1.5, 1, 86, 0.4) for b in (5, 14, 21, 28)], gain=0.08, pan=0.5, reverb=1.2, cut=3000)
    return s, s.mix(reverb(3.8, 2700, 0.05, 0.85), 0.128)


def zone6e():
    """146-149: la ventisca. El piano no para, en 7/8; el violonchelo empuja y el viento golpea."""
    s = Score("zone6e", 7, 236, "I:4 A:8 B:8 A2:8 C:8 B2:8 A2:8 C:8 B2:8 A2:8", {
        "I": "F#m F#m D C#", "A": "F#m F#m D D Bm Bm C# C#", "B": "D E F#m F#m Bm E A C#", "C": "Bm F#m Bm F#m G G C# C#"}, seed=63)
    a = ("C#4:3 F#4:2 A4:2 | G#4:3 F#4:4 | D4:3 F#4:2 B4:2 | A4:3 F#4:4 | D5:3 C#5:2 B4:2 | F#4:3 D4:4 | F4:3 G#4:2 C#5:2 | B4:3 G#4:4")
    s.play("piano", s.grid("I A A2 B B2 C", "0.2.1.2.3.2.1.|0.2.1.2.4.3.2.", 54, 0.6, hold=1.5), gain=0.8, pan=0.2, reverb=0.3, cut=5000)
    s.play("piano", s.grid("A A2 B B2 C", "r..r.f.", 30, 0.7), gain=0.75, pan=-0.15, reverb=0.25)
    s.play("cello", s.sing("A", a, 0.8, shift=-12) + s.sing("B B2", "F#3:3 A3:4 | G#3:3 B3:4 | A3:3 C#4:4 | F#4:5 r:2 | D4:3 B3:4 | E4:3 B3:4 | C#4:3 E4:4 | C#4:5 r:2", 0.85), gain=0.85, pan=-0.05, reverb=0.4, cut=3300)
    s.play("strings", s.sing("A2", a, 0.7) + s.pad("B2", 57, 3, 0.45), gain=0.7, pan=-0.3, reverb=0.45, cut=3300)
    s.play("celesta", s.sing("C", "D5:3 F#5:4 | C#5:7 | B4:3 D5:4 | A4:7 | B4:3 D5:4 | G5:7 | F5:3 C#5:4 | G#4:7", 0.6), gain=0.6, pan=0.35, reverb=0.6, cut=3800)
    s.play("bassdrum", s.grid("A2 B B2", "r..r.r.", 36, 0.75, longest=1), gain=0.65, reverb=0.35)
    s.synth(gust, [(b * 7, 26, 60 + (b * 5) % 9, 0.9) for b in range(0, s.bars - 4, 5)], gain=0.33, pan=0.4, reverb=0.4)
    s.synth(gust, [(b * 7, 20, 55 + (b * 3) % 7, 0.9) for b in range(3, s.bars - 4, 7)], gain=0.28, pan=-0.45, reverb=0.4)
    return s, s.mix(reverb(1.8, 3200, 0.03, 0.8), 0.145)


def boss_yeti():
    """Yeti (150): cinco pasos de gigante por compás. Piano aporreado en lo más grave, tuba,
    coro de hombres, timbales y astillas de celesta."""
    s = Score("boss_yeti", 5, 118, "I:4 A:8 A2:8 B:8 C:4 A2:8 B2:8 C:4 A2:8", {
        "I": "Cm Cm Db Cm", "A": "Cm Cm Db Cm Fm Fm Gb G", "B": "Ab Eb Fm Cm Db Ab G G", "C": "Cm Gb Cm Db"}, seed=64)
    a = ("C3:1 C3:.5 Eb3:.5 G3:2 r:1 | F3:1 Eb3:1 C3:2 r:1 | Db3:1 Db3:.5 F3:.5 Ab3:2 r:1 | G3:1 Eb3:1 C3:2 r:1 |"
         "F3:1 F3:.5 Ab3:.5 C4:2 r:1 | Ab3:1 G3:1 F3:2 r:1 | Gb3:1 Bb3:1 Db4:2 r:1 | D4:1 B3:1 G3:2 r:1")
    b = "C4+Eb4:3 Ab4:2 | G4:5 | Ab3+C4:3 F4:2 | Eb4:5 | Db4+F4:3 Ab4:2 | C4+Eb4:5 | B3+D4:3 G4:2 | D4+G4:4 r:1"
    s.play("piano", s.grid("I A A2 B B2 C", "r.r...r.f.", 24, 1.0, hold=0.8) + s.grid("I A A2 B B2 C", "r.r...r.f.", 36, 0.9, hold=0.8), gain=1.0, pan=-0.1, reverb=0.25)
    s.play("tuba", s.sing("A", a, 0.95), gain=0.8, reverb=0.3)
    s.play("horns", s.sing("A2", a, 0.95), gain=0.9, pan=0.2, reverb=0.4)
    s.play("aah", s.sing("B B2", b, 0.8) + s.grid("A2", "X.........", 48, 0.5, 3, 0.4), gain=0.85, pan=0.05, reverb=0.5, cut=2800, loose=0.02)
    s.play("celesta", s.grid("I C B2", "4.3.2.4.1.", 60, 0.55), gain=0.45, pan=0.4, reverb=0.6, cut=4000)
    s.play("strings", s.grid("B2 C", "0011001100", 48, 0.7, hold=0.7), gain=0.55, pan=-0.35, reverb=0.3, cut=3000)
    s.play("timpani", s.grid("I A A2 B B2", "r.....r.f.", 36, 0.9, longest=1), gain=0.75, reverb=0.4)
    s.play("bassdrum", s.grid("A2 B B2 C", "r.r...r...", 36, 0.9, longest=1), gain=0.8, reverb=0.35)
    s.play("orchestra", s.drums("A2 B2", {"snare": "....x...xx"}), gain=0.3, reverb=0.4, cut=4000)
    s.synth(gust, [(b * 5, 14, 52 + b % 6, 0.8) for b in range(0, s.bars - 4, 9)], gain=0.22, pan=0.4, reverb=0.4)
    return s, s.mix(reverb(2.0, 3000, 0.03, 0.75), 0.16)


# --- VII. Los territorios corrompidos: industrial ----------------------------------------------

def zone7a():
    """151-155: tierra enferma. Máquinas oxidadas a medio gas: bajo distorsionado, chapas, vapor
    y un piano roto que se descompone."""
    s = Score("zone7a", 4, 94, "I:4 A:8 B:8 A2:8 C:4 B2:8 A2:8 C:4", {
        "I": "Em", "A": "Em Em F F Em Em Bb B", "B": "Am Am Em Em F F B B", "C": "Em F Em Bb"}, seed=71)
    kicks = s.drums("A A2 B B2", {"kick": "X..x....X.x....."})
    s.synth(growl, s.grid("I A A2 B B2", "r..r..-.r..rf.-.", 28, 0.9, hold=0.9) + s.grid("C", "r...............", 28, 0.9), gain=0.95, reverb=0.05, effect=distort(3, 2200))
    s.play("honky", s.sing("A A2", "B4:1 G4:.5 E4:.5 r:2 | r:1 G4:.5 F#4:.5 E4:2 | C5:1 A4:.5 F4:.5 r:2 | r:4 | B4:1 G4:.5 E4:.5 r:1 E5:1 | D#5:1 E5:1 B4:2 | Bb4:1 F4:.5 D4:.5 r:2 | B4:1 F#4:1 D#4:1 r:1", 0.7),
           gain=0.7, pan=0.2, reverb=0.5, cut=3200, effect=chain(crush(9000, 5), wobble(0.009, 0.5)))
    s.play("overdrive", s.sing("B2", "A3:2 C4:2 | E4:4 | B3:2 G3:2 | E3:4 | F3:2 A3:2 | C4:4 | B3:2 D#4:2 | F#4:3 r:1", 0.8), gain=0.65, pan=-0.3, reverb=0.35, cut=3000)
    s.play("metalpad", s.pad("B B2 C", 52, 3, 0.55), gain=0.5, pan=-0.2, reverb=0.7, cut=2300)
    s.play("power", kicks + s.drums("A A2 B B2", {"snare": "....X.......X..."}, {"snare": "....X...X.X.XxXX"}), gain=0.85, reverb=0.15, cut=5000, effect=distort(2.2, 5000))
    s.synth(metal, [(st * 4 + b * 4 + p, 1, k, v) for _, st, ln in s.where("I A A2 B2 C") for b in range(ln) for p, k, v in ((1.75, 55, 0.6), (3.5, 48, 0.8)) if b % 2 or p > 2], gain=0.35, pan=0.45, reverb=0.6, cut=3200)
    s.synth(steam, [(b * 4 + 3, 1.6, 76, 0.7) for b in range(1, s.bars, 4)], gain=0.2, pan=-0.45, reverb=0.5, cut=4000)
    return s, s.mix(reverb(1.8, 2600, 0.03, 0.8), 0.155)


def zone7b():
    """156-160: niebla púrpura entre ruinas. Industrial sin máquinas: notas largas que se
    pudren, un clarinete en una cinta mala y chapas muy lejos."""
    s = Score("zone7b", 5, 78, "I:2 A:8 B:8 A2:8 C:8", {
        "I": "Fm", "A": "Fm Fm Gb Gb Fm Fm Bdim C", "B": "Dbm Dbm Fm Fm Ebm Ebm C C", "C": "Fm Gb Fm Gb Bbm Bbm C C"}, seed=171)
    tape = chain(crush(11000, 7), wobble(0.01, 0.4))
    s.play("clarinet", s.sing("A A2", "C4:3 Ab3:2 | F3:5 | Bb3:3 Db4:2 | Gb3:5 | C4:2 F4:3 | Ab4:3 F4:2 | D4:3 B3:2 | G3:5", 0.7), gain=0.8, pan=0.15, reverb=0.6, cut=2600, effect=tape)
    s.play("metalpad", s.pad("I A B A2 C", 53, 3, 0.5), gain=0.55, pan=-0.2, reverb=0.8, cut=2000, effect=wobble(0.006, 0.23), loose=0.04)
    s.synth(growl, s.grid("B A2 C", "r....", 29, 0.8), gain=0.65, reverb=0.1, cut=700, effect=distort(2.5, 1000))
    s.play("overdrive", s.sing("B", "Ab3:5 | E4:3 Db4:2 | C4:5 | Ab3:5 | Gb3:3 Bb3:2 | Eb4:5 | E4:3 C4:2 | G3:5", 0.7), gain=0.5, pan=-0.35, reverb=0.7, cut=2200)
    s.play("honky", s.sing("C", "F4:1 r:1 C5:1 r:2 | r:3 Db5:1 r:1 | Ab4:1 r:1 F4:1 r:2 | r:5 | Bb4:1 r:1 F4:1 r:2 | r:3 Db5:1 r:1 | G4:1 r:1 E4:1 r:2 | r:5", 0.6), gain=0.55, pan=0.35, reverb=0.8, cut=2600, effect=tape)
    s.synth(metal, [(b * 5 + 2, 1, 41 + (b * 3) % 7, 0.7) for b in range(1, s.bars, 3)], gain=0.3, pan=0.45, reverb=1.3, cut=2000)
    s.play("bassdrum", s.grid("B A2 C", "r.........|r.....r...", 36, 0.75, longest=1), gain=0.7, reverb=0.8)
    s.synth(steam, [(b * 5 + 4, 3, 66, 0.6) for b in range(2, s.bars - 1, 6)], gain=0.13, pan=-0.5, reverb=0.8, cut=2600)
    return s, s.mix(reverb(3.4, 2200, 0.05, 0.85), 0.14)


def zone7c():
    """161-165: el volcán. Metal lento en 6/8: guitarras distorsionadas, tambores taiko, yunque y
    un coro que sube de la lava."""
    s = Score("zone7c", 6, 172, "I:4 A:8 A2:8 B:8 C:8 A2:8 B:8 A2:8", {
        "I": "D5", "A": "D5 D5 Eb5 D5 D5 F5 Eb5 C5", "B": "Bb F C Dm Bb F Eb A", "C": "Dm Dm Eb Eb Dm Dm Bb A"}, seed=72)
    riff = "r..rr.|r..f.."
    s.play("distortion", s.grid("I A A2", "X..xx.|X..X..", 38, 0.85, 3, 0.75) + s.grid("B", "X.....", 38, 0.8, 3), gain=0.65, pan=-0.45, reverb=0.15, cut=3000)
    s.play("overdrive", s.grid("A2", "X..xx.|X..X..", 38, 0.85, 3, 0.75) + s.grid("B", "X..x..", 38, 0.8, 3), gain=0.55, pan=0.45, reverb=0.15, cut=2800)
    s.synth(growl, s.grid("A A2 B", riff, 26, 0.9, hold=0.9), gain=0.75, reverb=0.03, cut=1800)
    s.play("aah", s.sing("B", "D4+F4:4 Bb4:2 | C4+A4:6 | E4+G4:4 C5:2 | D4+A4:6 | D4+F4:4 Bb4:2 | A4+C5:6 | G4+Bb4:4 Eb4:2 | C#4+A4:6", 0.8) + s.pad("C", 50, 3, 0.45), gain=0.85, pan=0.05, reverb=0.6, cut=2800, loose=0.02)
    s.play("trombone", s.sing("A2", "D3:3 A3:3 | F3:3 D3:3 | Eb3:3 Bb3:3 | A3:5 r:1 | D3:3 A3:3 | C4:3 A3:3 | Bb3:3 G3:3 | E3:3 G3:3", 0.85)
           + s.sing("C", "r:6 | A3:2 G3:1 F3:3 | r:6 | Bb3:2 A3:1 G3:3 | r:6 | D4:2 C4:1 A3:3 | F3:3 D3:3 | E3:3 C#3:3", 0.85), gain=0.75, pan=-0.1, reverb=0.4)
    s.play("taiko", s.grid("I A A2 B C", "r..r.r|r..rrr", 40, 0.9, longest=1), gain=0.85, reverb=0.35)
    s.play("power", s.drums("A A2 B", {"kick": "X.....", "snare": "...X.."}, {"mid": "xxx...", "low": "...XXX"}), gain=0.6, reverb=0.3, cut=5000)
    s.synth(metal, [((st + b) * 6 + 3, 1, 50, 0.8) for _, st, ln in s.where("A A2 C") for b in range(ln)], gain=0.35, pan=0.3, reverb=0.6, cut=3000)
    return s, s.mix(reverb(1.9, 2600, 0.03, 0.75), 0.165)


def zone7d():
    """166-170: la plaga y el pantano. Algo borbotea: ritmo cojo de 3+3+2, bajo que burbujea,
    fagot pasado de rosca y madera podrida."""
    s = Score("zone7d", 4, 75, "I:2 A:8 B:8 A2:8 C:4 B2:8", {
        "I": "C#m", "A": "C#m C#m D C#m C#m A G# C#m", "B": "F#m F#m C#m C#m D D G# G#", "C": "C#m D C#m G#"}, seed=172)
    a = "C#3:1.5 E3:1.5 G#3:1 | G3:1.5 G#3:.5 E3:2 | D3:1.5 F#3:1.5 A3:1 | G#3:1.5 E3:.5 C#3:2 | C#3:1.5 E3:1.5 G#3:1 | A3:1.5 C#4:.5 E3:2 | D#3:1.5 F#3:1.5 C4:1 | C#4:1.5 G#3:.5 C#3:2"
    s.synth(growl, s.grid("I A A2 B B2", "r..r..r.", 25, 0.9, hold=0.8), gain=0.9, reverb=0.05, cut=1400, effect=distort(2.5, 1800))
    s.play("bassoon", s.sing("A A2", a, 0.85), gain=0.85, pan=0.1, reverb=0.35, cut=2500, effect=distort(2.2, 2500))
    s.play("honky", s.grid("A2 B2", "0..1..2.", 56, 0.5), gain=0.4, pan=-0.35, reverb=0.5, cut=2500, effect=wobble(0.01, 0.5))
    s.play("trombone", s.sing("B B2", "A3:3 F#3:1 | C#4:4 | G#3:3 E3:1 | C#3:4 | F#3:3 A3:1 | D4:4 | C4:2 D#4:2 | G#3:4", 0.8), gain=0.75, pan=-0.1, reverb=0.45)
    s.play("spacevoice", s.pad("C B", 56, 2, 0.45), gain=0.4, pan=0.3, reverb=0.9, cut=2000, effect=wobble(0.009, 0.3))
    s.play("power", s.drums("A A2 B B2", {"kick": "X..x..x.", "snare": "....x..."}), gain=0.6, reverb=0.3, cut=3500, effect=distort(1.8, 3500))
    s.play("woodblock", s.grid("I A A2 C", "..0..1..|.....0.1", 47, 0.6, longest=0.2), gain=0.35, pan=0.45, reverb=0.6, cut=2500)
    s.synth(drop, [(1.2 + 2.8 * i, 0.3, [55, 60, 52, 57, 63][i % 5], 0.7) for i in range(int(s.bars * 4 / 2.8) - 1)], gain=0.3, pan=-0.45, reverb=0.7)
    return s, s.mix(reverb(2.0, 2400, 0.03, 0.8), 0.15)


def zone7e():
    """171-174: la plaga y el abismo. Un vals enfermo: el tiovivo suena en una cinta estropeada,
    entre zumbidos y golpes lejanos."""
    s = Score("zone7e", 3, 92, "I:4 A:16 B:12 A2:16 C:8 B2:12", {
        "I": "Bm", "A": "Bm Bm F# F# Bm Bm C C Em Em Bm Bm C F# Bm Bm", "B": "G G Bm Bm C C F# F# Em C F# F#", "C": "Bm C Bm C Em F# Bm Bm"}, seed=73)
    a = ("F#4:2 D4:1 | B3:1 D4:1 F#4:1 | E4:2 C#4:1 | A#3:3 | F#4:2 D4:1 | B4:2 F#4:1 | G4:1 E4:1 C4:1 | E4:3 |"
         "G4:2 B4:1 | E5:2 B4:1 | D5:2 B4:1 | F#4:3 | G4:1 E4:1 C4:1 | C#4:1 E4:1 A#4:1 | B4:3 | r:3")
    tape = chain(crush(12000, 6), wobble(0.011, 0.45))
    s.play("reedorgan", s.sing("A A2", a, 0.7), gain=0.8, pan=0.1, reverb=0.45, cut=2800, effect=tape)
    s.play("honky", s.grid("I A A2", "r.....", 35, 0.7, hold=0.5) + s.grid("I A A2", "--x-x-", 54, 0.5, 3, 0.6), gain=0.6, pan=-0.3, reverb=0.4, cut=2800, effect=tape)
    s.play("musicbox", s.sing("A2", a, 0.5), gain=0.35, pan=0.4, reverb=0.7, cut=3200, effect=wobble(0.014, 0.6))
    s.play("cello", s.sing("B B2", "D4:3 | B3:3 | F#4:2 E4:1 | D4:3 | E4:3 | G4:2 E4:1 | C#4:3 | A#3:3 | B3:2 G3:1 | C4:3 | F#3:3 | A#3:3", 0.8, legato=1.0), gain=0.85, pan=-0.05, reverb=0.5, cut=2800)
    s.play("ooh", s.pad("B2 C", 54, 3, 0.5), gain=0.65, pan=0.25, reverb=0.8, cut=2300, loose=0.04, effect=wobble(0.008, 0.3))
    s.synth(growl, s.grid("B B2 C", "r..", 28, 0.8), gain=0.6, reverb=0.1, cut=900, effect=distort(2, 1200))
    s.play("bassdrum", s.grid("B B2 C", "r.....|....rr", 36, 0.8, longest=1), gain=0.65, reverb=0.7)
    s.synth(metal, [(b * 3 + 1.5, 1, 43 + b % 4, 0.6) for b in range(5, s.bars, 7)], gain=0.25, pan=-0.5, reverb=1.0, cut=2500)
    s.synth(steam, [(b * 3, 4, 70, 0.6) for b in range(3, s.bars - 2, 11)], gain=0.13, pan=0.5, reverb=0.7, cut=3000)
    return s, s.mix(reverb(2.8, 2300, 0.04, 0.8), 0.14)


def boss_hydra():
    """Hidra (175): tres cabezas en canon. El mismo motivo en 7/8 entra tres veces, por la
    izquierda, la derecha y el centro, sobre una máquina que lo tritura todo."""
    s = Score("boss_hydra", 7, 300, "I:4 A:8 B:8 A2:8 C:8 B:8 A2:8 D:8 C:8 B:8 A2:8 B:8", {
        "I": "C#5", "A": "C#m", "B": "C#m A F#m G# C#m A D G#", "C": "D D C#m C#m D D G# G#", "D": "C#m"}, seed=74)
    motif = "C#4:1 E4:1 G#4:1 E4:1 D4:1 C#4:2 | C#4:1 E4:1 G#4:1 B4:1 A4:1 G#4:2 | E4:1 G#4:1 C#5:1 B4:1 G#4:1 E4:2 | D4:1 E4:1 D4:1 C#4:4"

    def head(parts, delay, shift, vel):
        """Una cabeza: el motivo, que entra `delay` compases tarde."""
        ends = {start: (start + length) * 7 for _, start, length in s.where(parts)}
        out = []
        for start, end in ends.items():
            notes = [n for k in range(0, int((end - start * 7) / 7), 4) for n in s.line(start + k, motif, vel, shift)]
            out += [(at + delay * 7, d, k, v) for at, d, k, v in notes if at + delay * 7 < end]
        return out
    s.synth(pulse(0.3, 3), head("A A2 D", 0, 0, 0.9), gain=0.8, pan=-0.6, reverb=0.25, cut=3000, effect=distort(2.5, 3000))
    s.play("overdrive", head("A A2 D", 1, 0, 0.8), gain=0.7, pan=0.6, reverb=0.25, cut=2800)
    s.play("trombone", head("A2 D", 2, -12, 0.95), gain=0.8, reverb=0.3)
    s.synth(growl, s.grid("I A A2 B C", "r.rr.rf", 25, 0.95, hold=0.85), gain=0.9, reverb=0.03, effect=distort(3, 2000))
    s.play("distortion", s.grid("B", "X..x.x.", 37, 0.85, 3, 0.8), gain=0.6, pan=-0.35, reverb=0.15, cut=3000)
    s.play("aah", s.sing("B", "G#4:7 | A4:5 C#5:2 | C#5:7 | C5:5 G#4:2 | E4+G#4:7 | E4+A4:7 | F#4+A4:7 | D#4+G#4:7", 0.8), gain=0.85, pan=0.05, reverb=0.5, cut=2800, loose=0.02)
    s.play("strings", s.grid("C", "0.10.21", 50, 0.75, hold=0.7), gain=0.6, pan=0.3, reverb=0.3, cut=3000)
    s.play("brass", s.sing("C", "D4:3 F#4:4 | A4:7 | G#4:3 E4:4 | C#4:7 | D4:3 A4:4 | F#4:7 | C4:3 D#4:4 | G#4:7", 0.8), gain=0.7, pan=-0.15, reverb=0.35, cut=3300)
    s.play("power", s.drums("A A2 B", {"kick": "X..X.x.", "snare": "..x...X"}, {"snare": "x.xXXXX"}) + s.drums("C D", {"kick": "X......", "low": "...x.xx"}), gain=0.8, reverb=0.15, cut=5000, effect=distort(2, 5000))
    s.synth(metal, [((st + b) * 7 + 3, 1, 52, 0.8) for _, st, ln in s.where("I A2 B C") for b in range(ln)], gain=0.3, pan=0.45, reverb=0.4, cut=3000)
    return s, s.mix(reverb(1.4, 2800, 0.02, 0.75), 0.17)


# --- VIII. El núcleo enemigo: electrónica ----------------------------------------------------

def zone8a():
    """176-180: la fortaleza. Synthwave en fa sostenido menor a 124: bajo de sierras que rueda y abre el
    filtro, caja con reverb cortada, bombeo del bombo, solista y guitarra distorsionada."""
    s = Score("zone8a", 4, 124, "I:4 X:66", seed=8)
    form = [("I", "F#m F#m D D"), ("A", "F#m F#m D D A A E E"), ("B", "D E F#m F#m D E A C#"),
            ("A2", "F#m F#m D D A A E E"), ("B", "D E F#m F#m D E A C#"), ("X", "Bm Bm F#m F#m G G C# C#"),
            ("A2", "F#m F#m D D Bm Bm C# C#"), ("B", "D E F#m F#m D E A C#"), ("A", "F#m F#m D D A A E E"), ("O", "F#m D")]
    chords = {"F#m": ("F#1", "F#3 A3 C#4"), "D": ("D2", "F#3 A3 D4"), "A": ("A1", "E3 A3 C#4"), "E": ("E1", "E3 G#3 B3"),
              "C#": ("C#2", "F3 G#3 C#4"), "Bm": ("B1", "F#3 B3 D4"), "G": ("G1", "G3 B3 D4")}
    tune = {
        "B": "F#4:1.5 A4:1.5 D5:1 | B4:1.5 G#4:1.5 E4:1 | F#4:3 E4:.5 F#4:.5 | A4:2 C#5:2 |"
             "D5:1.5 C#5:1.5 A4:1 | B4:1.5 C#5:1.5 E5:1 | C#5:3 B4:.5 A4:.5 | G#4:3 r:1",
        "X": "B3:3 C#4:1 | D4:2 F#4:2 | C#4:4 | A3:3 r:1 | G3:3 A3:1 | B3:2 D4:2 | C#4:4 | F4:2 G#4:2",
        "A2": "r:2 C#4:.5 F#4:.5 A4:1 | G#4:.5 F#4:1.5 r:2 | r:2 D4:.5 F#4:.5 A4:1 | F#4:2 r:2 |"
              "r:2 E4:.5 A4:.5 C#5:1 | B4:.5 A4:1.5 r:2 | r:2 G#4:.5 B4:.5 E5:1 | C#5:2 r:2"}
    line, pads, plucks, solo, guitar, drums, kicks, toms = ([] for _ in range(8))
    bar = 0
    for index, (part, prog) in enumerate(form):
        prog = prog.split()
        for i, name in enumerate(prog):
            b = (bar + i) * 4
            root, voicing = midi(chords[name][0]), [midi(x) for x in chords[name][1].split()]
            if part != "X":
                for j in range(16):
                    line.append((b + j / 4, 0.2, root + (12 if j % 4 == 2 or j == 15 else 0), 1.0 if j % 4 == 0 else 0.75))
            else:
                line += [(b, 1.8, root, 0.9), (b + 2.5, 1.2, root, 0.7)]
            pads += [(b, 3.9, k, 0.6) for k in voicing]
            if part[0] in "AI" or part == "O":
                order = [0, 1, 2, 1, 2, 0, 1, 2]
                plucks += [(b + j * 0.75, 0.3, voicing[order[(j + i) % 8]] + 12, 0.7) for j in range(5)]
            if part == "B" and index > 2:
                guitar += [(b, 3.8, root + (12 if root < 40 else 0) + k, 0.8) for k in (0, 7, 12)]
            if part[0] in "ABO" or (part == "I" and i >= 2):
                kicks += [(b + j, 0.5, 36, 1.0) for j in range(4)]
            if part[0] in "ABO":
                drums += [(b + 1, 0.5, 38, 1.0), (b + 3, 0.5, 38, 1.0)]
                hats = range(16) if part == "B" else range(2, 16, 4)
                drums += [(b + j / 4, 0.1, 42, 0.45 if j % 4 == 2 else 0.25) for j in hats]
            if part == "X" and i >= 4:
                kicks += [(b, 0.5, 36, 0.9), (b + 2.5, 0.5, 36, 0.8)]
            if i == len(prog) - 1 and part != "I":
                toms += [(b + 2 + j * 0.25, 0.5, k, 0.7 + 0.04 * j) for j, k in enumerate((50, 50, 48, 48, 45, 45, 41, 41))]
        if part in tune:
            if part == "A2" and prog[4] == "Bm":
                solo += s.line(bar, tune[part].replace("E4:.5 A4:.5 C#5:1", "D4:.5 F#4:.5 B4:1").replace("B4:.5 A4:1.5", "C#5:.5 B4:1.5")
                               .replace("G#4:.5 B4:.5 E5:1", "F4:.5 G#4:.5 C#5:1").replace("C#5:2 r:2", "G#4:2 r:2"), 0.75)
            else:
                solo += s.line(bar, tune[part], 0.85)
        bar += len(prog)
    assert bar == s.bars, bar
    pump = s.pump(kicks, 0.65)
    gate_room = reverb(0.9, 5000, 0.0, 1.0)

    def gated(x):
        """La caja de los ochenta: una sala grande que se corta de golpe."""
        gate = np.zeros(s.n)
        for at, _, key, _ in drums + toms:
            if key != 42:
                i = int(at * s.unit * SR)
                gate[i: i + int(0.21 * SR)] = 1
        soft = np.convolve(gate, np.ones(400) / 400, "same")
        return x + gate_room(x) * soft * 0.9

    s.synth(swept(lambda b: 2.0 + 7.0 * min(1, b / 4) if b < 4 else 7.0 if b < 12 else 11.0), line, gain=1.0, reverb=0.03,
            effect=pump)
    s.play("synthstrings", pads, gain=0.6, reverb=0.5, cut=3500, effect=pump, loose=0)
    s.synth(swept(lambda b: 5.0), plucks, gain=0.4, pan=0.45, reverb=0.5, cut=4500, effect=pump)
    s.synth(hero, solo, gain=0.9, pan=-0.05, reverb=0.4, cut=5000)
    s.play("distortion", guitar, gain=0.6, pan=-0.4, reverb=0.2, cut=3800, loose=0.004)
    s.play("electronic", kicks, gain=1.1, reverb=0.0, loose=0)
    s.play("electronic", [d for d in drums if d[2] == 38] + toms, gain=0.8, reverb=0.05, loose=0, effect=gated, cut=7000)
    s.play("808", [d for d in drums if d[2] == 42], gain=0.16, pan=0.3, reverb=0.05, loose=0, cut=9000)
    return s, s.mix(reverb(1.8, 4000, 0.03, 0.7), 0.17)


def zone8b():
    """181-185: la fundición y el arsenal. Techno de cadena de montaje: bombo a negras, bajo
    ácido que se va abriendo, chapas y una sirena grave."""
    s = Score("zone8b", 4, 130, "I:4 A:16 B:8 X:4 A2:16 B2:8 C:8 X:4", {
        "I": "Am", "A": "Am Am Am Am Am Am C D", "B": "F G Am Am F G E E", "C": "Dm Dm Am Am F F E E", "X": "Am Am E E"}, seed=82)
    kicks = s.drums("I A A2 B B2", {"kick": "X...X...X...X..."})
    pump = s.pump(kicks, 0.5)
    acids = s.sing("A A2 I", "A1:.25 A1:.25 A2:.25 A1:.25 C2:.25 A1:.25 A1:.25 G2:.25 A1:.25 A1:.25 E2:.25 A1:.25 D2:.25 C2:.25 A1:.25 A2:.25", 0.85, legato=0.8) \
        + s.grid("B B2 C", "rrorrror rrorrofo", 33, 0.8, hold=0.8)
    s.synth(acid(lambda b: 500 + 1400 * (0.5 - 0.5 * np.cos(2 * np.pi * b / 16))), acids, gain=0.8, reverb=0.08, cut=3500)
    s.synth(swept(lambda b: 4.0), s.grid("A2 B2", "--x--x--x--x--x-", 57, 0.7, longest=0.25), gain=0.45, pan=0.35, reverb=0.4, cut=3000, effect=chain(s.echo(0.75, 0.4), pump))
    s.play("synthstrings", s.pad("B B2 C X", 52, 3, 0.6), gain=0.6, pan=-0.2, reverb=0.4, cut=2800, effect=pump)
    s.synth(hero, s.sing("B2", "C4:1.5 A3:1.5 F4:1 | D4:1.5 B3:1.5 G4:1 | E4:3 D4:1 | C4:4 | A4:1.5 F4:1.5 C4:1 | B4:1.5 G4:1.5 D4:1 | E4:2 G#4:2 | B4:3 r:1", 0.8)
            + s.sing("C", "A4:3 F4:1 | D4:4 | C5:3 A4:1 | E4:4 | F4:2 A4:2 | C5:4 | B4:2 G#4:2 | E4:4", 0.75), gain=0.8, pan=0.05, reverb=0.4, cut=3800)
    s.play("electronic", kicks, gain=1.0, reverb=0, loose=0)
    s.play("808", s.drums("A A2 B B2", {"clap": "....X.......X...", "hat": "..x...x...x...x."}, {"snare": "........xxxxXXXX"}) + s.drums("C", {"rim": "x..x..x...x.x..."}), gain=0.35, pan=0.1, reverb=0.15, loose=0, cut=7000)
    s.synth(metal, [((st + b) * 4 + p, 1, k, 0.8) for _, st, ln in s.where("I A A2 X") for b in range(ln) for p, k in ((0.75, 57), (2.5, 52), (3.25, 60))], gain=0.35, pan=-0.45, reverb=0.35, cut=3500)
    s.synth(steam, [(st * 4 - 2, 2, 72, 0.8) for _, st, _ in s.sections[1:]], gain=0.25, pan=0.3, reverb=0.4, cut=4000)
    return s, s.mix(reverb(1.1, 3500, 0.02, 0.75), 0.165)


def zone8c():
    """186-190: el reactor. Electro a medio gas: pulsos hipnóticos que se cruzan, coro de
    máquina y un bajo redondo que respira."""
    s = Score("zone8c", 4, 104, "I:4 A:8 B:8 A2:8 X:8 B2:8 A3:8 X2:4", {
        "I": "Ebm", "A": "Ebm Ebm B B Abm Abm Bb Bb", "B": "B Db Ebm Ebm B Db Bb Bb", "X": "Abm Abm Ebm Ebm B B Bb Bb"}, seed=181)
    kicks = s.drums("A A2 A3 B B2", {"kick": "X.....X...X....."})
    pump = s.pump(kicks, 0.45, 7)
    s.synth(swept(lambda b: 3.5 + 3 * (0.5 - 0.5 * np.cos(2 * np.pi * b / 12))), s.grid("A A2 A3 B B2", "r...r.r...r.f...", 27, 0.9, hold=0.85), gain=0.95, reverb=0.03, cut=2200)
    s.synth(soft_pulse(0.5, 0.2), s.grid("I A A2 A3 X X2", "0.1.2.0.1.2.0.1.", 51, 0.6), gain=0.45, pan=-0.45, reverb=0.35, cut=2600, effect=s.echo(0.75, 0.4))
    s.synth(soft_pulse(0.25, 0.2), s.grid("A2 A3 X2 B2", "2...3...1...2.3.", 51, 0.55), gain=0.4, pan=0.45, reverb=0.4, cut=2600, effect=s.echo(1.5, 0.4))
    s.play("aah", s.sing("B B2", "Eb4+F#4:4 | F4+Ab4:4 | F#4+Bb4:4 | Eb4+Bb4:4 | F#4+B4:4 | F4+Ab4:4 | F4+D5:4 | D4+Bb4:4", 0.7), gain=0.75, pan=0.05, reverb=0.5, cut=2600, effect=chain(crush(14000, 8), pump), loose=0.01)
    s.synth(hero, s.sing("B2", "D#4:3 F#4:1 | F4:2 C#4:2 | F#4:3 A#4:1 | D#4:4 | B4:3 F#4:1 | G#4:2 F4:2 | F4:2 D4:2 | A#3:4", 0.75), gain=0.7, pan=-0.1, reverb=0.4, cut=3000)
    s.play("synthstrings", s.pad("X X2 A3", 51, 3, 0.55), gain=0.6, pan=0.15, reverb=0.5, cut=2600, effect=pump)
    s.play("rhodes", s.sing("X", "D#5:2 B4:2 | G#4:4 | A#4:2 F#4:2 | D#4:4 | B4:2 F#4:2 | D#4:4 | F4:2 G#4:2 | D4:4", 0.65), gain=0.8, reverb=0.5, effect=s.echo(1, 0.35))
    s.play("808", kicks + s.drums("A A2 A3 B B2", {"snare": "....X.......X...", "hat": "..x...x...x...x."}), gain=0.75, reverb=0.12, loose=0, cut=5500)
    s.synth(steam, [(st * 4 - 2, 2, 68, 0.7) for _, st, _ in s.sections[1:]], gain=0.2, pan=0.35, reverb=0.4, cut=3000)
    return s, s.mix(reverb(1.7, 3000, 0.03, 0.8), 0.157)


def zone8d():
    """191-195: el hangar y el puente de mando. Electrónica marcial a ritmo de tresillos: bajo
    que trota, metales sintéticos y una llamada de trompas."""
    s = Score("zone8d", 12, 336, "I:4 A:8 B:8 A2:8 C:8 B2:8 A3:8 C2:8", {
        "I": "Gm", "A": "Gm Gm Eb Eb Cm Cm D D", "B": "Eb F Gm Gm Cm Gm D D", "C": "Cm Cm Gm Gm Ab Ab D D"}, seed=182)
    kicks = s.drums("A A2 A3 B B2", {"kick": "X..X..X..X.."})
    pump = s.pump(kicks, 0.5)
    s.synth(swept(lambda b: 6.0), s.grid("A A2 A3 B B2", "r.rr.rr.ro.f", 31, 0.9, hold=0.75) + s.grid("I C C2", "r.....r..f..", 31, 0.9, hold=0.8), gain=0.95, reverb=0.03, cut=2600, effect=pump)
    s.play("brass", s.sing("A2 A3", "G3:3 Bb3:3 D4:6 | r:12 | G3:3 Bb3:3 Eb4:6 | r:12 | G3:3 C4:3 Eb4:6 | r:12 | F#3:3 A3:3 D4:6 | r:12", 0.85), gain=0.75, pan=-0.25, reverb=0.4, cut=3000)
    s.play("horns", s.sing("A2 A3", "r:12 | r:3 D4:3 G4:6 | r:12 | r:3 Bb3:3 G4:6 | r:12 | r:3 C4:3 G4:6 | r:12 | r:3 F#4:3 A4:6", 0.8) + s.sing("C C2", "Eb4:6 C4:6 | G4:12 | D4:6 Bb3:6 | G3:12 | Ab3:6 C4:6 | Eb4:12 | D4:6 F#4:6 | A4:12", 0.8), gain=0.8, pan=0.25, reverb=0.5)
    s.synth(hero, s.sing("B B2", "Bb4:6 G4:3 Eb4:3 | A4:6 F4:3 C4:3 | D4:3 G4:3 Bb4:6 | G4:12 | C5:6 G4:3 Eb4:3 | Bb4:6 G4:3 D4:3 | F#4:6 A4:6 | D4:12", 0.8), gain=0.8, pan=0.05, reverb=0.35, cut=3300)
    s.play("synthstrings", s.pad("I B B2 C C2 A3", 50, 3, 0.55), gain=0.55, pan=-0.1, reverb=0.45, cut=2700, effect=pump)
    s.synth(soft_pulse(0.3, 0.15), s.grid("A A3 C2", "0..1..2..1..", 55, 0.6), gain=0.4, pan=0.4, reverb=0.4, cut=2600, effect=s.echo(3, 0.35))
    s.play("electronic", kicks + s.drums("A A2 A3 B B2", {"snare": "...X.....X..", "hat": "..x..x..x..x"}, {"snare": "...X.xX.xXxX"}), gain=0.8, reverb=0.12, loose=0, cut=5500)
    s.play("taiko", s.grid("I C C2", "r.....r..r..", 41, 0.8, longest=2), gain=0.6, reverb=0.45)
    s.synth(metal, [((st + b) * 12 + 9, 1, 47, 0.8) for _, st, ln in s.where("A2 A3 C") for b in range(1, ln, 2)], gain=0.3, pan=-0.45, reverb=0.5, cut=2600)
    return s, s.mix(reverb(1.6, 3000, 0.025, 0.75), 0.16)


def zone8e():
    """196-200: el último tramo. Drum and bass a 172: batería rota, bajo que gruñe y, por encima,
    cuerdas lentas que avisan de lo que viene."""
    s = Score("zone8e", 4, 172, "I:8 A:16 B:16 X:8 A2:16 C:8 B:16 A2:8", {
        "I": "Bm Bm G G", "A": "Bm Bm G G Em Em F# F#", "B": "G A Bm Bm G A D F#", "C": "Em Em Bm Bm C C F# F#", "X": "G G A A Bm Bm F# F#"}, seed=83)
    breaks = {"kick": "X.........X.....|X.........X..x..", "snare": "....X..x.x..X...|....X..x.x..X..x"}
    kicks = s.drums("A A2 B", {"kick": breaks["kick"]})
    s.synth(growl, s.grid("A A2 B", "r.....r.f...o...|r.....r.....r.f.", 30, 0.9, hold=0.9), gain=0.9, reverb=0.03, cut=2500)
    s.synth(swept(lambda b: 3.0 + 3.0 * (0.5 - 0.5 * np.cos(2 * np.pi * b / 8))), s.grid("I A2 C", "0120212001202120", 54, 0.6, hold=0.8), gain=0.45, pan=0.35, reverb=0.35, cut=3500, effect=s.echo(1.5, 0.35))
    s.play("strings", s.sing("B", "B4:4 | C#5:4 | D5:3 C#5:1 | B4:4 | G4:2 B4:2 | E5:2 C#5:2 | D5:2 A4:2 | A#4:3 F#4:1", 0.8, legato=1.0), gain=0.9, pan=-0.05, reverb=0.45, cut=3800)
    s.play("synthstrings", s.pad("I B X C", 54, 3, 0.55), gain=0.55, pan=-0.3, reverb=0.45, cut=3000, effect=s.pump(kicks, 0.3))
    s.play("piano", s.sing("X", "B4:2 D5:2 | G4:4 | C#5:2 E5:2 | A4:4 | D5:2 F#5:2 | B4:4 | C#5:2 A#4:2 | F#4:4", 0.65), gain=0.8, pan=0.1, reverb=0.5, effect=s.echo(1.5, 0.35))
    s.synth(hero, s.sing("A2", "r:1 F#4:1 B4:1 D5:1 | C#5:2 B4:2 | r:1 G4:1 B4:1 D5:1 | B4:4 | r:1 E4:1 G4:1 B4:1 | E5:2 D5:2 | C#5:2 A#4:2 | F#4:4", 0.8), gain=0.8, pan=0.05, reverb=0.35, cut=3800)
    s.play("electronic", s.drums("A A2 B", {**breaks, "hat": "x.x.x.x.x.x.x.x."}, {"snare": "....X..xx.xxXxXX"}), gain=0.75, pan=0.05, reverb=0.1, loose=0.002, cut=7000)
    s.play("electronic", s.drums("C", {"kick": "X.......X.......", "snare": "............X...", "hat": "..x...x...x...x."}) + s.drums("I X", {"hat": "..o...o...o...o."}), gain=0.45, reverb=0.2, loose=0.002, cut=6000)
    return s, s.mix(reverb(1.5, 3500, 0.025, 0.75), 0.165)


def boss_origin():
    """Merodeador (200, fuera): la nave encima de la plaza. Todo a medio tiempo y enorme: bajo
    que ruge, golpes de orquesta, coro y una alarma."""
    s = Score("boss_origin", 4, 140, "I:4 A:8 A2:8 X:4 B:8 A2:8 C:8 X:4 B2:8 A2:8 C:8", {
        "I": "Fm", "A": "Fm Fm Gb Gb Fm Fm Db C", "B": "Db Eb Fm Fm Bbm Fm Gb C", "C": "Bbm Bbm Fm Fm Gb Gb C C", "X": "Fm Fm Gb C"}, seed=84)
    kicks = s.drums("A A2 B B2", {"kick": "X.....x.........|X.....x...x....."})
    s.synth(growl, s.grid("A A2 B B2", "r.....rr--..r.f.|r..r..r.--..f...", 29, 1.0, hold=0.9), gain=1.0, reverb=0.03, effect=distort(2.5, 2300))
    s.play("aah", s.sing("B B2", "F4+Ab4:3 Db5:1 | G4+Bb4:4 | Ab4+C5:3 F5:1 | C5:4 | Db4+F4:3 Bb4:1 | C4+Ab4:4 | Db4+Gb4:2 Bb4:2 | E4+G4:3 r:1", 0.85)
           + s.sing("A2", "F4:4 | Ab4:4 | Gb4:4 | Bb4:4 | C5:4 | Ab4:4 | F4:4 | E4:3 r:1", 0.7), gain=0.95, pan=-0.1, reverb=0.55, cut=3000, loose=0.02)
    s.play("hit", s.grid("A2 B2 X", "r.....r.........", 41, 0.9, longest=0.8), gain=0.5, pan=0.2, reverb=0.4, cut=3500)
    s.play("brass", s.sing("C", "F4:3 Db4:1 | Bb3:4 | C4:3 Ab3:1 | F3:4 | Bb3:2 Db4:2 | Gb4:4 | E4:2 G4:2 | C5:3 r:1", 0.9) + s.sing("B2", "Ab3:4 | Bb3:4 | C4:4 | C4:4 | Bb3:4 | Ab3:4 | Gb3:4 | G3:3 r:1", 0.7), gain=0.8, pan=0.25, reverb=0.4, cut=3300)
    s.synth(swept(lambda b: 4.5), s.grid("I C B2", "0102010301020103", 53, 0.7, hold=0.7), gain=0.45, pan=-0.4, reverb=0.3, cut=3300, effect=s.echo(0.75, 0.35))
    s.synth(pulse(0.5, 0.5), s.sing("I X", "C5:1 r:1 C5:1 r:1 | C5:1 r:1 C5:1 r:1 | Db5:1 r:1 Db5:1 r:1 | C5:1 r:1 C5:1 r:1", 0.6), gain=0.3, pan=0.35, reverb=0.7, cut=1800)
    s.play("electronic", kicks + s.drums("A A2 B B2", {"snare": "........X.......", "hat": "..x.x.x...x.xxx."}, {"snare": "........X.x.XxXX"}), gain=0.9, reverb=0.2, loose=0, cut=6500)
    s.play("taiko", s.grid("C X", "r..r..r.r.......", 41, 0.95, longest=1), gain=0.8, reverb=0.45)
    s.synth(metal, [(st * 4, 1, 40, 1.0) for _, st, _ in s.sections], gain=0.45, pan=-0.2, reverb=0.8, cut=2500)
    return s, s.mix(reverb(2.0, 3000, 0.03, 0.8), 0.17)


def boss_first_cube():
    """Cubo Invasor (200, dentro): el final. La melodía del primer nivel, la misma, vuelta
    oscura: primero en la consola de siempre y luego con toda la máquina encima."""
    # do mayor → do menor armónica
    dark = re.sub(r"\b([EA])(\d)", r"\1b\2", CUBE_THEME)
    s = Score("boss_first_cube", 4, 160, "I:4 A:8 A2:8 B:8 C:8 A2:8 B2:8 X:8 A3:8 B2:8 C:8 A3:8", {
        "I": "Cm", "A": "Cm G Ab Fm Cm G Fm G", "B": "Ab Bb Gm Cm Ab Bb G G", "C": "Fm Fm Cm Cm Db Db G G", "X": "Ab Ab Fm Fm Db Db G G"}, seed=85)
    b = ("C5:1.5 Eb5:1.5 Ab4:1 | D5:1.5 F5:1.5 Bb4:1 | D5:1.5 Bb4:1.5 G4:1 | C5:3 G4:1 | C5:1.5 Eb5:1.5 G5:1 | F5:1.5 D5:1.5 Bb4:1 | B4:2 D5:2 | G5:3 r:1")
    kicks = s.drums("A2 A3 B B2", {"kick": "X..x..X...X.....|X..x..X...X..x.."})
    pump = s.pump(kicks, 0.4)
    s.synth(pulse(0.25, vibrato=0.006), s.sing("A A2 A3", dark, 0.85), gain=0.85, pan=0.1, reverb=0.2, cut=4000)
    s.synth(hero, s.sing("A3", dark, 0.8, shift=-12) + s.sing("B B2", b, 0.85), gain=0.9, pan=-0.1, reverb=0.35, cut=3800)
    s.synth(swept(lambda bar: 8.0), s.grid("A2 A3 B B2", "rrorrrorrrorrofo", 36, 0.9, hold=0.8) + s.grid("C", "r.....r.....r.f.", 36, 0.9), gain=0.95, reverb=0.03, cut=3500, effect=pump)
    s.synth(triangle, s.grid("I A", "r.o.r.o.r.o.f.o.", 36, 0.9, hold=0.7), gain=0.7, reverb=0)
    s.play("distortion", s.grid("A3 B2", "X.....X.....X...", 36, 0.85, 3, 0.9), gain=0.55, pan=-0.45, reverb=0.15, cut=3000)
    s.play("aah", s.pad("B2 A3", 55, 3, 0.65) + s.sing("X", "C4+Eb4:4 | Ab4:4 | C4+F4:4 | Ab4:4 | Db4+F4:4 | Ab4:4 | B3+D4:4 | G4:4", 0.7), gain=0.75, pan=0.1, reverb=0.55, cut=2800, loose=0.02)
    s.play("strings", s.grid("C A3", "0121012101210121", 55, 0.7, hold=0.7), gain=0.55, pan=0.4, reverb=0.3, cut=3300)
    s.play("brass", s.sing("C", "Ab3:1 C4:1 F4:2 | Ab4:4 | G4:1 Eb4:1 C4:2 | G3:4 | Ab3:1 Db4:1 F4:2 | Ab4:4 | G4:1 F4:1 D4:2 | B3:3 r:1", 0.9), gain=0.8, pan=-0.2, reverb=0.35, cut=3300)
    s.play("musicbox", s.sing("X", "G4:4 | Eb5:2 C5:2 | Ab4:4 | C5:2 F5:2 | F5:2 Db5:2 | Ab4:4 | D5:2 B4:2 | G4:4", 0.6), gain=0.5, pan=0.3, reverb=0.6, cut=3500)
    s.play("electronic", kicks + s.drums("A2 A3 B B2", {"snare": "....X.......X...", "hat": "x.xxx.xxx.xxx.xx"}, {"snare": "....X.x.XxXxXXXX"}), gain=0.8, reverb=0.12, loose=0.002, cut=6500)
    s.synth(chip_drum, s.drums("I A", {"kick": "X...X...X...X...", "snare": "....X.......X..x", "hat": "x.x.x.x.x.x.x.x."}), gain=0.55, reverb=0.1)
    s.play("taiko", s.grid("C X", "r.....r.....r...", 40, 0.9, longest=1), gain=0.7, reverb=0.45)
    return s, s.mix(reverb(1.4, 3300, 0.02, 0.75), 0.175)


SONGS = {f.__name__: f for f in (
    menu,
    zone1a, zone1b, zone1c, zone1d, zone1e,
    zone2a, zone2b, zone2c, zone2d, zone2e,
    zone3a, zone3b, zone3c, zone3d, zone3e,
    zone4a, zone4b, zone4c, zone4d, zone4e,
    zone5a, zone5b, zone5c, zone5d, zone5e,
    zone6a, zone6b, zone6c, zone6d, zone6e,
    zone7a, zone7b, zone7c, zone7d, zone7e,
    zone8a, zone8b, zone8c, zone8d, zone8e,
    boss_charger, boss_devourer, boss_worm, boss_jailer, boss_condor, boss_yeti, boss_hydra, boss_origin,
    boss_first_cube)}


def write_ogg(name, stereo):
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        import imageio_ffmpeg
        ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    path = OUT / f"{name}.tmp.wav"
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(stereo.T, -1, 1) * 32767).astype("<i2").tobytes())
    subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-i", str(path), "-c:a", "libvorbis", "-q:a", "3",
                    str(OUT / f"{name}.ogg")], check=True)
    path.unlink()


def make(name):
    score, audio = SONGS[name]()
    if re.match("zone[1-3]", name):
        starts = [0.0]
        for at in sorted(score.onsets):
            if at - starts[-1] > 0.06:  # menos es un rasgueo
                starts.append(at)
        gaps = np.diff(starts)
        assert min(gaps) > CUBE_STEP - 0.01, f"{name}: más rápido que el cubo ({min(gaps):.2f} s)"
    write_ogg(name, audio)
    # Un cuarto de muestra más para que, al pasarlo a muestras, no caiga en la anterior.
    return name, score.length, round((int(score.loop_start * SR) + 0.25) / SR, 7)


if __name__ == "__main__":
    names = sys.argv[1:] or list(SONGS)
    path = OUT / "loops.json"
    loops = json.loads(path.read_text()) if path.exists() else {}
    # Varios a la vez, sin ocupar todo el equipo.
    with ProcessPoolExecutor(min(len(names), max(1, (os.cpu_count() or 2) // 3))) as pool:
        for job in as_completed([pool.submit(make, name) for name in names]):
            name, length, start = job.result()
            loops[name] = start
            print(f"{name}: {length:.1f} s, vuelve a {start:.1f} s", flush=True)
    path.write_text(json.dumps({k: v for k, v in loops.items() if k in SONGS}, indent=1, sort_keys=True) + "\n")
