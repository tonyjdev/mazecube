#!/usr/bin/env python3
"""Sintetiza los efectos de sonido de Maze Cube en audio/sfx/*.wav.

Los sonidos se generan aquí a partir de ondas simples, ruido y envolventes.
WAV mono de 16 bits a 22 050 Hz.

Los de RECORDED no: son grabaciones de otros autores (docs/sonidos.md) y save()
los deja como están.

Uso (desde la raíz del repositorio): python3 tools/make_sfx.py [devorador|condor|cumbres]
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "audio" / "sfx"
rng = random.Random(1107)
# Hechos con grabaciones: no se sobrescriben (ver docs/sonidos.md).
RECORDED = {"door", "chest", "bomb_explode", "geyser_warn", "geyser_burst", "geyser_launch", "rock_crumble",
            "rockfall_hit", "ice_break", "snow_land", "thunder", "thunder_far", "tree_shake", "fruit_drop", "birds",
            "stomp", "reject", "reverse", "explode", "bars", "crack", "break", "creak", "collapse",
            "mortar", "key", "torch_pick", "torch_light", "torch_out", "splat", "plant_warn", "plant_bite",
            "charger_roar", "charger_snort", "charger_rush", "charger_growl", "charger_hurt",
            "devourer_wake", "devourer_warn", "devourer_bite", "devourer_crouch", "devourer_jump", "devourer_slam",
            "devourer_eat", "devourer_hurt", "worm_roar", "worm_rumble", "worm_leap", "worm_land", "worm_hurt",
            "jailer_wake", "jailer_whirl", "jailer_hit", "jailer_slam", "jailer_dazed", "jailer_hurt", "jailer_draw",
            "jailer_sword", "jailer_snuff", "jailer_break",
            "condor_wake", "condor_warn", "condor_swoop", "condor_dive", "condor_peck", "condor_flap", "condor_land",
            "condor_caw", "condor_hurt", "yeti_roar", "yeti_hurt",
            "hydra_wake", "hydra_warn", "hydra_bite", "hydra_open", "hydra_hurt", "origin_wake", "origin_warn",
            "origin_beam", "origin_spawn", "origin_alert", "arc_warn", "arc", "tower_hit", "tower_break",
            "origin_fall", "origin_crash", "origin_rumble", "origin_lock", "origin_door",
            "cube_wake", "cube_warn", "cube_land", "cube_aim", "cube_dash", "cube_hurt", "cube_split",
            "escape_alarm", "finale_blast", "finale_crack", "finale_boom",
            "alert", "burrow"}


def silence(seconds):
    return [0.0] * int(seconds * RATE)


def mix(*tracks):
    length = max(len(t) for t in tracks)
    out = [0.0] * length
    for t in tracks:
        for i, v in enumerate(t):
            out[i] += v
    return out


def offset(track, seconds):
    return silence(seconds) + track


def tone(freq, seconds, wave_shape="sine", attack=0.005, decay=None, volume=1.0, sweep_to=None,
         vibrato=0.0):
    """Nota con envolvente: ataque lineal y caída exponencial (decay = tiempo
    en que baja a ~37%) o mantenida hasta el final con un pequeño desvanecido."""
    n = int(seconds * RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        f = freq if sweep_to is None else freq + (sweep_to - freq) * (i / n)
        if vibrato:
            f *= 1.0 + vibrato * math.sin(2 * math.pi * 7 * t)
        phase += 2 * math.pi * f / RATE
        if wave_shape == "sine":
            v = math.sin(phase)
        elif wave_shape == "square":
            v = 0.6 if math.sin(phase) >= 0 else -0.6
        elif wave_shape == "triangle":
            v = 2 / math.pi * math.asin(math.sin(phase))
        else:
            v = math.sin(phase) + 0.4 * math.sin(2 * phase) + 0.2 * math.sin(3 * phase)
            v *= 0.6
        env = min(1.0, t / attack) if attack > 0 else 1.0
        if decay:
            env *= math.exp(-t / decay)
        else:
            env *= min(1.0, (seconds - t) / 0.03)
        out.append(v * env * volume)
    return out


def noise(seconds, decay=0.1, volume=1.0, lowpass=0.5, attack=0.002):
    """Ruido blanco filtrado (paso bajo de un polo: 1 = sin filtrar)."""
    n = int(seconds * RATE)
    out, last = [], 0.0
    for i in range(n):
        t = i / RATE
        last += lowpass * (rng.uniform(-1, 1) - last)
        env = min(1.0, t / attack) * math.exp(-t / decay)
        out.append(last * env * volume)
    return out


def normalize(track, peak=0.85):
    top = max(abs(v) for v in track) or 1.0
    return [v * peak / top for v in track]


def save(name, track, peak=0.85):
    if name in RECORDED:
        return
    OUT.mkdir(parents=True, exist_ok=True)
    data = normalize(track, peak)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 32767)) for v in data))


def save_soft(name, track, peak=0.85, fade=0.12):
    """Como save(), pero apaga el final poco a poco: cortado en seco, chasquea."""
    n = min(int(fade * RATE), len(track))
    start = len(track) - n
    save(name, [v if i < start else v * (len(track) - 1 - i) / n for i, v in enumerate(track)], peak)


def iron(freq, seconds, decay, volume=1.0):
    """Hierro grueso: parciales graves que no son armónicos y se apagan antes cuanto más altos."""
    return [v * volume for v in mix(*[tone(freq * k, seconds, "triangle", attack=0.002, decay=decay / (1 + i * 0.6), volume=1.0 / (1 + i))
                                      for i, k in enumerate((1.0, 1.58, 2.24, 2.92))])]


def chain(count, gap, volume=0.5, freq=230):
    """Eslabones que chocan, uno tras otro."""
    return mix(*[offset(mix(iron(freq * (1 + 0.13 * (k * 5 % 4)), 0.12, 0.03, volume),
                            noise(0.03, decay=0.008, lowpass=0.35, volume=volume * 0.7)), k * gap + (k % 3) * gap * 0.18)
                 for k in range(count)])


def make_jailer():
    """El Carcelero: hierro, cadenas y voz hueca dentro del yelmo. Nada agudo."""
    # Despierta: las cadenas se arrastran y un bramido hueco llena la sala.
    save_soft("jailer_wake", mix(chain(9, 0.11, 0.45), offset(mix(
        tone(58, 1.2, "rich", attack=0.2, decay=0.6, sweep_to=84, vibrato=0.04),
        tone(87, 1.2, "triangle", attack=0.25, decay=0.55, sweep_to=118, vibrato=0.06, volume=0.6),
        noise(1.2, decay=0.6, lowpass=0.09, attack=0.25, volume=1.8)), 0.35)), peak=0.75)
    # Voltea la bola: soplidos cada vez más rápidos y la cadena tensa.
    whirl, at = [chain(8, 0.1, 0.22)], 0.0
    for k in range(4):
        whirl.append(offset(noise(0.34, decay=0.11, lowpass=0.13, attack=0.1, volume=1.5 + k * 0.35), at))
        whirl.append(offset(tone(78 + k * 9, 0.28, "rich", attack=0.1, decay=0.09, volume=0.4), at))
        at += 0.27 - k * 0.03
    save_soft("jailer_whirl", mix(*whirl), peak=0.55)
    # El mazazo: voltea despacio, más hondo, y coge aire dentro del yelmo.
    heavy = [chain(11, 0.15, 0.25, 170), tone(44, 1.7, "rich", attack=1.2, sweep_to=82, volume=0.7)]
    for k in range(4):
        heavy.append(offset(noise(0.5, decay=0.16, lowpass=0.09, attack=0.16, volume=2.0 + k * 0.6), k * 0.4))
        heavy.append(offset(tone(54 + k * 8, 0.45, "rich", attack=0.15, decay=0.14, volume=0.5), k * 0.4))
    save_soft("jailer_slam_warn", mix(*heavy), peak=0.7)
    # La suelta: la cadena corre detrás.
    save_soft("jailer_throw", mix(noise(0.32, decay=0.12, lowpass=0.18, attack=0.05, volume=1.4), chain(5, 0.045, 0.35),
                                  tone(120, 0.28, "rich", attack=0.03, decay=0.1, sweep_to=70, volume=0.4)), peak=0.55)

    def rubble(count, gap, start):
        return [offset(noise(0.12, decay=0.032, lowpass=0.26, volume=0.8 * (1 - k / count)), start + k * gap + (k % 3) * 0.018)
                for k in range(count)]
    # Cae y rompe la baldosa: porrazo, hierro y cascotes al pozo.
    save_soft("jailer_hit", mix(tone(92, 0.4, decay=0.1, sweep_to=38, volume=1.3), iron(132, 0.35, 0.08, 0.5),
                                noise(0.14, decay=0.035, lowpass=0.3, volume=1.0), *rubble(6, 0.065, 0.08)), peak=0.75)
    # El mazazo hunde nueve: más hondo y una caída larga de piedra.
    save_soft("jailer_slam", mix(tone(70, 0.9, decay=0.24, sweep_to=28, volume=1.6), iron(98, 0.7, 0.16, 0.55),
                                 noise(0.3, decay=0.08, lowpass=0.24, volume=1.3), noise(1.2, decay=0.45, lowpass=0.07, attack=0.06, volume=1.8),
                                 *rubble(13, 0.075, 0.1)), peak=0.9)
    # Deslumbrado: gruñido de sorpresa que cae y la armadura que se tambalea.
    save_soft("jailer_dazed", mix(tone(165, 0.55, "rich", attack=0.03, decay=0.25, sweep_to=82, vibrato=0.1, volume=0.9),
                                  noise(0.5, decay=0.2, lowpass=0.12, attack=0.04, volume=0.8),
                                  *[offset(iron(170 - k * 12, 0.2, 0.045, 0.45 - k * 0.07), 0.2 + k * 0.17) for k in range(4)]), peak=0.65)
    # Lo golpean: peto abollado, quejido hueco y la llave que cae.
    save_soft("jailer_hurt", mix(iron(118, 0.6, 0.15, 1.0), tone(80, 0.3, decay=0.08, sweep_to=42, volume=1.1),
                                 noise(0.1, decay=0.025, lowpass=0.35, volume=0.8),
                                 offset(tone(185, 0.6, "rich", attack=0.03, decay=0.26, sweep_to=68, vibrato=0.08, volume=0.7), 0.06),
                                 *[offset(iron(390, 0.16, 0.035, v), t) for t, v in ((0.62, 0.3), (0.76, 0.2), (0.84, 0.12))]), peak=0.75)
    # Va a apagar un hachero: gruñido bajo mientras levanta la bola.
    save_soft("jailer_snuff", mix(tone(66, 0.8, "rich", attack=0.2, decay=0.5, sweep_to=98, vibrato=0.08),
                                  noise(0.8, decay=0.45, lowpass=0.1, attack=0.25, volume=1.3), chain(5, 0.13, 0.22)), peak=0.55)
    # Cae derrotado: la armadura vacía se desarma pieza a pieza.
    fall = [tone(72, 0.8, decay=0.2, sweep_to=32, volume=1.2), noise(0.3, decay=0.08, lowpass=0.28, volume=1.0),
            tone(150, 1.1, "rich", attack=0.04, decay=0.5, sweep_to=44, vibrato=0.06, volume=0.6)]
    for k in range(8):
        fall.append(offset(iron(205 - k * 13, 0.35, 0.08, 0.7 - k * 0.06), 0.12 + k * 0.13 + (k % 2) * 0.05))
    save_soft("jailer_break", mix(*fall), peak=0.85)
    # Un paso: bota de hierro en la losa, corto y seco.
    save_soft("jailer_step", mix(tone(105, 0.07, attack=0.001, decay=0.014, sweep_to=60), iron(165, 0.05, 0.008, 0.3),
                                 noise(0.03, decay=0.006, lowpass=0.3, attack=0.001, volume=0.8)), peak=0.5, fade=0.02)
    # Espada: la hoja roza el hierro al alzarla, y el tajo, un soplo que acaba en la losa.
    save_soft("jailer_draw", mix(noise(0.38, decay=0.2, lowpass=0.28, attack=0.12, volume=1.1), iron(300, 0.4, 0.1, 0.35),
                                 tone(95, 0.36, "rich", attack=0.08, sweep_to=150, volume=0.45)), peak=0.5)
    save_soft("jailer_sword", mix(noise(0.16, decay=0.06, lowpass=0.22, attack=0.04, volume=1.6),
                                  offset(mix(iron(215, 0.3, 0.06, 0.7), tone(110, 0.14, decay=0.035, sweep_to=55),
                                             noise(0.06, decay=0.014, lowpass=0.4, volume=0.7)), 0.07)), peak=0.65)


def make_devourer():
    """El Devorador: mandíbulas que chascan, tierra que cruje y golpes hondos. Nada agudo.
    Vuelve a sembrar el ruido, así que sale igual tanto si se generan todos los sonidos como
    si solo estos (python3 tools/make_sfx.py devorador)."""
    rng.seed(2050)

    def clacks(count, gap, volume=0.6, freq=170):
        """Mandíbulas que chocan, una tras otra."""
        out = []
        for k in range(count):
            out.append(offset(mix(tone(freq, 0.07, "triangle", decay=0.018, sweep_to=freq * 0.6, volume=volume),
                                  noise(0.04, decay=0.01, lowpass=0.4, volume=volume * 0.7)), k * gap))
        return mix(*out)

    # Despierta: bramido grave con chasquidos de mandíbulas.
    save_soft("devourer_wake", mix(tone(60, 1.1, "rich", attack=0.2, decay=0.55, sweep_to=92, vibrato=0.07),
                                   noise(1.1, decay=0.5, lowpass=0.08, attack=0.2, volume=1.8),
                                   offset(clacks(6, 0.12, 0.5), 0.3)), peak=0.75)
    # Aviso del mordisco: abre las mandíbulas y las hace chascar deprisa, gruñendo.
    save_soft("devourer_warn", mix(clacks(8, 0.09, 0.55, 150),
                                   tone(78, 0.8, "rich", attack=0.1, sweep_to=120, vibrato=0.12, volume=0.8),
                                   noise(0.8, decay=0.5, lowpass=0.1, attack=0.1, volume=1.0)), peak=0.65)
    # Muerde el suelo: tierra arrancada a bocados.
    crunch = [noise(0.45, decay=0.2, lowpass=0.2, volume=1.2)]
    for k in range(5):
        crunch.append(offset(mix(tone(95, 0.1, decay=0.03, sweep_to=50, volume=0.9),
                                 noise(0.07, decay=0.02, lowpass=0.35, volume=0.9)), k * 0.075))
    save_soft("devourer_bite", mix(*crunch), peak=0.75)
    # Se agacha para el pisotón: la tierra retumba y sube.
    save_soft("devourer_crouch", mix(tone(50, 0.75, "rich", attack=0.4, sweep_to=80, volume=0.9),
                                     noise(0.75, decay=0.6, lowpass=0.07, attack=0.45, volume=2.0)), peak=0.6)
    # Salta: soplido corto que sube.
    save_soft("devourer_jump", mix(noise(0.3, decay=0.12, lowpass=0.15, attack=0.05, volume=1.4),
                                   tone(80, 0.25, "triangle", attack=0.02, decay=0.1, sweep_to=140, volume=0.5)),
              peak=0.55)
    # Cae: porrazo muy hondo y tierra que salta.
    save_soft("devourer_slam", mix(tone(70, 0.6, decay=0.16, sweep_to=30, volume=1.4),
                                   noise(0.25, decay=0.07, lowpass=0.25, volume=1.2),
                                   offset(noise(0.7, decay=0.25, lowpass=0.2, attack=0.04, volume=0.6), 0.05)),
              peak=0.85)
    # Come: masca la fruta con bocados blandos.
    munch = []
    for k in range(7):
        munch.append(offset(mix(tone(115 - (k % 2) * 15, 0.12, "triangle", decay=0.035, sweep_to=70, volume=0.7),
                                noise(0.1, decay=0.03, lowpass=0.22, volume=0.8)), k * 0.2 + (k % 3) * 0.02))
    save_soft("devourer_eat", mix(*munch), peak=0.55)
    # Le arrancan una placa: crujido de caparazón y quejido grave que cae.
    save_soft("devourer_hurt", mix(tone(150, 0.12, "triangle", decay=0.03, sweep_to=70, volume=1.0),
                                   noise(0.12, decay=0.03, lowpass=0.45, volume=1.0),
                                   offset(tone(180, 0.6, "rich", attack=0.03, decay=0.28, sweep_to=65, vibrato=0.1,
                                               volume=0.9), 0.05)), peak=0.75)
    # Árbol sacudido: crujido de madera y hojas que se agitan.
    rustle = [noise(0.9, decay=0.35, lowpass=0.3, attack=0.05, volume=0.8),
              tone(120, 0.35, "triangle", attack=0.02, decay=0.12, sweep_to=90, volume=0.5)]
    for k in range(6):
        rustle.append(offset(noise(0.08, decay=0.03, lowpass=0.5, volume=0.5), 0.1 + k * 0.11))
    save_soft("tree_shake", mix(*rustle), peak=0.5)
    # La fruta cae al suelo: golpe blando.
    save_soft("fruit_drop", mix(tone(140, 0.2, decay=0.05, sweep_to=80, volume=0.9),
                                noise(0.1, decay=0.025, lowpass=0.3, volume=0.6)), peak=0.55)


def make_condor():
    """El Cóndor de tormenta: graznidos roncos, aleteos, viento y truenos. Nada agudo.
    Vuelve a sembrar el ruido (python3 tools/make_sfx.py condor)."""
    rng.seed(1250)

    def flap(volume=1.0):
        """Un aletazo: soplido grave y corto."""
        return mix(noise(0.16, decay=0.05, lowpass=0.12, attack=0.02, volume=volume * 1.4),
                   tone(70, 0.12, "triangle", attack=0.01, decay=0.04, sweep_to=50, volume=volume * 0.4))

    def flaps(count, gap, volume=1.0):
        return mix(*[offset(flap(volume * (1.0 - 0.08 * k)), k * gap) for k in range(count)])

    def caw(freq, seconds, volume=1.0):
        """Graznido ronco: nota áspera que cae, con ruido encima."""
        return mix(tone(freq, seconds, "rich", attack=0.03, decay=seconds * 0.45, sweep_to=freq * 0.7, vibrato=0.09,
                        volume=volume),
                   tone(freq * 0.5, seconds, "square", attack=0.03, decay=seconds * 0.4, sweep_to=freq * 0.35,
                        volume=volume * 0.25),
                   noise(seconds, decay=seconds * 0.4, lowpass=0.18, attack=0.03, volume=volume * 0.9))

    # Despierta: dos graznidos roncos y unos aletazos.
    save_soft("condor_wake", mix(caw(190, 0.55), offset(caw(170, 0.7), 0.45), offset(flaps(4, 0.22, 0.8), 0.2)),
              peak=0.7)
    # Aviso de la pasada: el viento crece mientras toma impulso, con aletazos.
    wind = [v * min(1.0, i / (0.9 * RATE)) for i, v in enumerate(noise(1.1, decay=5.0, lowpass=0.06, volume=1.6))]
    save_soft("condor_warn", mix(wind, flaps(3, 0.25, 0.7)), peak=0.6)
    # Pasada rasante: ráfaga que llega y se va, con un zumbido grave que baja.
    gust = noise(1.0, decay=0.35, lowpass=0.1, attack=0.25, volume=1.8)
    save_soft("condor_swoop", mix(gust, tone(120, 0.9, "triangle", attack=0.2, decay=0.4, sweep_to=65, volume=0.6)),
              peak=0.7)
    # Se posa: aletazos que frenan y un graznido corto.
    save_soft("condor_land", mix(flaps(4, 0.12, 0.9), offset(caw(150, 0.3, 0.6), 0.45)), peak=0.6)
    # Vuela al risco: aletazos largos.
    save_soft("condor_flap", flaps(5, 0.2, 0.9), peak=0.55)
    # Se lanza a picar: graznido corto y aire.
    save_soft("condor_dive", mix(caw(200, 0.3, 0.8), noise(0.5, decay=0.25, lowpass=0.1, attack=0.1, volume=1.0)),
              peak=0.6)
    # Pica el suelo: golpe seco de pico contra la piedra.
    save_soft("condor_peck", mix(tone(170, 0.15, "triangle", decay=0.03, sweep_to=90, volume=1.1),
                                 noise(0.08, decay=0.015, lowpass=0.4, volume=0.9),
                                 offset(tone(110, 0.2, decay=0.05, sweep_to=70, volume=0.5), 0.02)), peak=0.7)
    # Ve llegar al cubo y se va: graznido de alarma y aletazos.
    save_soft("condor_caw", mix(caw(210, 0.35), offset(caw(195, 0.35, 0.8), 0.25), offset(flaps(3, 0.15), 0.3)),
              peak=0.65)
    # Le arrancan una pluma: graznido que cae y plumas que se sacuden.
    save_soft("condor_hurt", mix(caw(230, 0.8, 1.1), offset(noise(0.4, decay=0.12, lowpass=0.3, volume=0.6), 0.05),
                                 offset(tone(90, 0.3, decay=0.08, sweep_to=50, volume=0.8), 0.0)), peak=0.75)
    # Rayo: chasquido sordo y retumbo largo.
    crack = mix(noise(0.12, decay=0.03, lowpass=0.35, volume=1.2),
                offset(noise(0.1, decay=0.03, lowpass=0.3, volume=0.9), 0.05))
    rumble = noise(1.6, decay=0.6, lowpass=0.03, attack=0.05, volume=3.5)
    save_soft("thunder", mix(crack, rumble, tone(45, 1.2, attack=0.02, decay=0.4, sweep_to=35, volume=0.7)),
              peak=0.8, fade=0.4)
    # Trueno lejano de los relámpagos: solo el retumbo, suave y largo.
    far = [v * min(1.0, i / (0.3 * RATE)) for i, v in enumerate(noise(2.2, decay=0.9, lowpass=0.02, volume=3.5))]
    save_soft("thunder_far", far, peak=0.6, fade=0.6)


def make_peaks():
    """Zona V: géiser que lanza al cubo y roca que se desmorona. Graves.
    (python3 tools/make_sfx.py cumbres)."""
    rng.seed(1010)
    # Géiser: borboteo grave que avisa, chorro que sale silbando y salpicón al lanzar.
    bubbles = [noise(0.9, decay=0.6, lowpass=0.05, attack=0.1, volume=1.0)]
    for k in range(9):
        f = 95 + (k * 37) % 60
        bubbles.append(offset(tone(f, 0.09, decay=0.03, sweep_to=f * 1.5, volume=0.6), k * 0.09 + (k % 3) * 0.02))
    save_soft("geyser_warn", mix(*bubbles), peak=0.55)
    burst = [v * min(1.0, i / (0.08 * RATE)) for i, v in enumerate(noise(1.8, decay=1.2, lowpass=0.18, volume=1.6))]
    save_soft("geyser_burst", mix(burst, noise(1.8, decay=1.0, lowpass=0.05, volume=1.4),
                                  tone(70, 1.2, "triangle", attack=0.05, decay=0.5, volume=0.4)), peak=0.6, fade=0.5)
    save_soft("geyser_launch", mix(noise(0.5, decay=0.15, lowpass=0.25, attack=0.01, volume=1.4),
                                   tone(110, 0.3, "triangle", attack=0.01, decay=0.1, sweep_to=170, volume=0.5)),
              peak=0.6)
    # Roca que se desmorona: crujido seco y piedras que caen.
    rocks = [noise(0.18, decay=0.05, lowpass=0.3, volume=1.0),
             tone(120, 0.2, "triangle", decay=0.05, sweep_to=60, volume=0.7)]
    for k in range(5):
        rocks.append(offset(mix(tone(150 - k * 12, 0.08, "triangle", decay=0.02, sweep_to=80, volume=0.5),
                                noise(0.05, decay=0.015, lowpass=0.35, volume=0.5)), 0.12 + k * 0.07 + (k % 2) * 0.02))
    rocks.append(offset(noise(0.6, decay=0.25, lowpass=0.08, volume=1.0), 0.15))
    save_soft("rock_crumble", mix(*rocks), peak=0.65)
    # Desprendimiento: piedrecitas que ruedan y retumbo lejano de aviso; golpe sordo y pesado al caer.
    trickle = [noise(1.1, decay=0.7, lowpass=0.04, attack=0.15, volume=1.1),
               tone(48, 1.1, "triangle", attack=0.2, decay=0.6, volume=0.5)]
    for k in range(7):
        trickle.append(offset(mix(tone(130 - (k * 17) % 40, 0.06, "triangle", decay=0.015, sweep_to=85, volume=0.45),
                                  noise(0.04, decay=0.01, lowpass=0.3, volume=0.4)), 0.1 + k * 0.13 + (k % 3) * 0.03))
    save_soft("rockfall_warn", mix(*trickle), peak=0.5, fade=0.3)
    thud = [tone(65, 0.55, "triangle", decay=0.18, sweep_to=38, volume=1.2),
            noise(0.4, decay=0.12, lowpass=0.12, volume=1.2),
            noise(0.08, decay=0.02, lowpass=0.4, volume=0.6)]
    for k in range(4):
        thud.append(offset(noise(0.06, decay=0.015, lowpass=0.3, volume=0.45 - k * 0.08), 0.12 + k * 0.08))
    save_soft("rockfall_hit", mix(*thud), peak=0.7)


def make_arcs():
    """Descargas de las torres del Merodeador y entre los trozos del Cubo
    Invasor. Graves. (python3 tools/make_sfx.py descargas)."""
    rng.seed(1200)
    # Se carga: zumbido grave que sube, con chasquidos cada vez más seguidos.
    charge = [tone(82, 1.0, "square", attack=0.25, sweep_to=165, volume=0.4),
              tone(164, 1.0, "rich", attack=0.3, sweep_to=330, vibrato=0.05, volume=0.5)]
    for k in range(9):
        charge.append(offset(noise(0.03, decay=0.007, lowpass=0.35, volume=0.5 + k * 0.05), 0.95 * (k / 9) ** 0.6))
    save_soft("arc_warn", mix(*charge), peak=0.5)
    # Salta: chasquido, golpe de corriente que cae y crepitar.
    zap = [noise(0.12, decay=0.03, lowpass=0.5, volume=1.2),
           tone(392, 0.4, "square", attack=0.002, decay=0.1, sweep_to=82, volume=0.5),
           tone(110, 0.5, "rich", attack=0.002, decay=0.16, sweep_to=49, volume=0.9)]
    for k in range(10):
        zap.append(offset(noise(0.04, decay=0.009, lowpass=0.4, volume=rng.uniform(0.4, 0.9)), rng.uniform(0.03, 0.45)))
    save_soft("arc", mix(*zap), peak=0.65)


def make_finale():
    """Final del juego: la estructura de El Origen se rompe y explota. Graves.
    (python3 tools/make_sfx.py final)."""
    rng.seed(2000)
    # Chasquido de rotura: crujido metálico grave y un trozo que se suelta.
    save_soft("finale_crack", mix(noise(0.25, decay=0.08, lowpass=0.25, volume=1.0),
                                  iron(70, 0.7, 0.25, volume=0.8),
                                  offset(noise(0.5, decay=0.25, lowpass=0.06, volume=0.9), 0.08)), peak=0.7, fade=0.3)
    # Explosión pequeña: golpe sordo con algo de fuego.
    save_soft("finale_blast", mix(noise(0.7, decay=0.22, lowpass=0.12, attack=0.003, volume=1.3),
                                  tone(60, 0.6, "triangle", decay=0.2, sweep_to=35, volume=0.9),
                                  noise(0.12, decay=0.03, lowpass=0.35, volume=0.5)), peak=0.75, fade=0.3)
    # Gran explosión: estallido, bola de fuego que ruge y retumbo largo que se apaga.
    boom = [noise(4.5, decay=1.6, lowpass=0.08, attack=0.004, volume=1.6),
            noise(1.2, decay=0.35, lowpass=0.2, volume=1.0),
            tone(48, 3.5, "triangle", attack=0.01, decay=1.4, sweep_to=26, volume=1.3),
            tone(72, 1.5, "triangle", decay=0.5, sweep_to=40, volume=0.6)]
    for k in range(8):
        boom.append(offset(noise(0.3, decay=0.1, lowpass=0.15, volume=0.5 - k * 0.04), 0.3 + k * 0.33 + (k % 3) * 0.07))
    save_soft("finale_boom", mix(*boom), peak=0.9, fade=1.2)


def main():
    # Vuelco del cubo: golpe sordo y corto sobre el suelo.
    save("roll", mix(tone(95, 0.12, decay=0.03, sweep_to=70), noise(0.06, decay=0.012, lowpass=0.25, volume=0.5)),
         peak=0.5)
    # Rebote contra una pared: golpe de madera.
    save("bounce", mix(tone(210, 0.15, decay=0.035, sweep_to=160), tone(420, 0.1, decay=0.02, volume=0.5),
                       noise(0.05, decay=0.01, lowpass=0.5, volume=0.6)), peak=0.7)
    # Giro descartado: dos pitidos suaves que bajan.
    save("reject", mix(tone(620, 0.07, "triangle", decay=0.05),
                       offset(tone(440, 0.09, "triangle", decay=0.06), 0.07)), peak=0.45)
    # Llave cogida: campanitas en arpegio.
    save("key", mix(*[offset(tone(f, 0.5, "bell", decay=0.18), i * 0.07)
                      for i, f in enumerate((1046.5, 1318.5, 1568.0, 2093.0))]), peak=0.6)
    # Puerta: suena la grabación (RECORDED), pero se queda para no alterar el
    # azar de los sonidos siguientes.
    save("door", mix(tone(900, 0.05, "square", decay=0.012, volume=0.5),
                     offset(noise(0.6, decay=0.35, lowpass=0.08), 0.04),
                     offset(tone(120, 0.6, decay=0.3, sweep_to=55), 0.04)), peak=0.7)
    # Golpe a un muro destructible: crujido de piedra.
    save("crack", mix(noise(0.18, decay=0.05, lowpass=0.6), tone(140, 0.15, decay=0.04, sweep_to=90)), peak=0.75)
    # Muro roto: derrumbe (varios golpes de piedra que se apagan).
    rubble = [noise(0.5, decay=0.18, lowpass=0.3), tone(80, 0.5, decay=0.15, sweep_to=45)]
    for i in range(9):
        rubble.append(offset(noise(0.12, decay=0.03, lowpass=0.5, volume=0.6 - i * 0.05), 0.05 + i * 0.06))
    save("break", mix(*rubble), peak=0.85)
    # Botón pulsado: clic doble.
    save("button", mix(tone(1400, 0.03, "square", decay=0.008), noise(0.02, decay=0.004, lowpass=0.9),
                       offset(tone(900, 0.04, "square", decay=0.01), 0.06)), peak=0.55)
    # Barrotes moviéndose: metal que se desliza y resuena.
    save("bars", mix(noise(0.4, decay=0.2, lowpass=0.6, volume=0.5),
                     tone(1530, 0.5, decay=0.15, volume=0.4), tone(2290, 0.5, decay=0.1, volume=0.3),
                     tone(980, 0.5, decay=0.2, volume=0.3)), peak=0.5)
    # Power up de velocidad: barrido hacia arriba con vibrato.
    save("powerup", mix(tone(350, 0.35, "square", sweep_to=1250, vibrato=0.03, volume=0.6),
                        offset(tone(1250, 0.15, "triangle", decay=0.08), 0.33)), peak=0.5)
    # Media vuelta: soplido de humo.
    whoosh = []
    last = 0.0
    n = int(0.35 * RATE)
    for i in range(n):
        t = i / n
        cutoff = 0.05 + 0.25 * math.sin(math.pi * t)
        last += cutoff * (rng.uniform(-1, 1) - last)
        whoosh.append(last * math.sin(math.pi * t))
    save("reverse", whoosh, peak=0.55)
    # Explosión del cubo: estallido con retumbo grave.
    save("explode", mix(noise(1.0, decay=0.25, lowpass=0.35), tone(70, 1.0, decay=0.3, sweep_to=35),
                        noise(0.08, decay=0.02, lowpass=1.0, volume=0.6)), peak=0.9)
    # Meta: fanfarria corta.
    notes = [(523.25, 0.0), (659.25, 0.11), (783.99, 0.22), (1046.5, 0.33)]
    fanfare = [offset(tone(f, 0.16 if i < 3 else 0.6, "triangle", decay=0.12 if i < 3 else 0.3), t)
               for i, (f, t) in enumerate(notes)]
    fanfare.append(offset(tone(1318.5, 0.6, "triangle", decay=0.3, volume=0.5), 0.33))
    save("goal", mix(*fanfare), peak=0.6)
    # Perseguidor que te ha visto: alarma de dos notas.
    save("alert", mix(tone(880, 0.1, "square", decay=0.06), offset(tone(1175, 0.14, "square", decay=0.08), 0.1)),
         peak=0.45)
    # Interfaz: clic de botón.
    save("click", mix(tone(1800, 0.03, "sine", decay=0.008), noise(0.015, decay=0.003, lowpass=0.8, volume=0.4)),
         peak=0.4)
    # Caída al vacío: silbido que baja de tono con un soplo de aire.
    save("fall", mix(tone(1100, 0.7, "triangle", attack=0.02, decay=0.45, sweep_to=180, vibrato=0.015),
                     noise(0.7, decay=0.4, lowpass=0.12, volume=0.35, attack=0.05)), peak=0.45)
    # Puente colgante que pierde estabilidad: crujido de madera (tono grave
    # que tiembla y baja, con roce).
    save("creak", mix(tone(190, 0.32, "bell", attack=0.03, decay=0.14, sweep_to=150, vibrato=0.06),
                      noise(0.3, decay=0.1, lowpass=0.2, volume=0.35, attack=0.02)), peak=0.45)
    # Puente que se cae: chasquido de madera y tablones que se alejan.
    snap = [noise(0.06, decay=0.015, lowpass=0.9), tone(260, 0.2, decay=0.05, sweep_to=140, volume=0.8)]
    for i in range(7):
        snap.append(offset(mix(tone(320 - i * 25, 0.12, "bell", decay=0.04, volume=0.55 - i * 0.06),
                               noise(0.08, decay=0.02, lowpass=0.4, volume=0.4 - i * 0.04)), 0.08 + i * 0.09))
    save("collapse", mix(*snap), peak=0.8)
    # Dash: arrastre rápido (ruido que sube y se corta) con un golpe seco al
    # final.
    drag = []
    last = 0.0
    n = int(0.16 * RATE)
    for i in range(n):
        t = i / n
        cutoff = 0.1 + 0.5 * t
        last += cutoff * (rng.uniform(-1, 1) - last)
        drag.append(last * (t ** 0.5) * (1.0 - t ** 4))
    save("dash", mix(drag, offset(tone(150, 0.1, decay=0.025, sweep_to=100, volume=0.7), 0.13)), peak=0.6)
    # Pisotón: golpe grave y fuerte contra el suelo con retumbo y polvo.
    save("stomp", mix(tone(65, 0.55, decay=0.18, sweep_to=38), tone(130, 0.2, decay=0.05, sweep_to=70, volume=0.6),
                      noise(0.45, decay=0.14, lowpass=0.2, volume=0.8), noise(0.05, decay=0.01, lowpass=0.9, volume=0.5)),
         peak=0.9)
    # Perseguidor reventado (criatura orgánica): golpe húmedo y grave,
    # salpicadura y burbujas que suben de tono, como una explosión en agua.
    splash = [tone(85, 0.3, decay=0.09, sweep_to=50), noise(0.35, decay=0.1, lowpass=0.18, volume=0.9),
              noise(0.04, decay=0.01, lowpass=0.6, volume=0.5)]
    for i in range(14):
        f = rng.uniform(280, 900)
        splash.append(offset(tone(f, 0.05, decay=0.025, sweep_to=f * rng.uniform(1.6, 2.4),
                                  volume=rng.uniform(0.25, 0.5)), 0.03 + rng.uniform(0, 0.38)))
    for i in range(6):
        splash.append(offset(noise(0.06, decay=0.02, lowpass=0.12, volume=0.4), 0.08 + i * 0.06))
    save("splat", mix(*splash), peak=0.75)
    # Enemigo sintético roto (patrullero y obstáculo): chasquido de rotura y
    # esquirlas de cristal y metal que tintinean al caer.
    shards = [noise(0.05, decay=0.012, lowpass=1.0), tone(1900, 0.2, "bell", decay=0.07, volume=0.5),
              tone(2650, 0.25, "bell", decay=0.09, volume=0.4), tone(180, 0.1, decay=0.03, sweep_to=110, volume=0.5)]
    for i in range(16):
        start = 0.02 + rng.uniform(0, 0.5) ** 1.4
        f = rng.uniform(2200, 6200)
        shards.append(offset(mix(tone(f, 0.12, "bell", decay=0.035, volume=rng.uniform(0.15, 0.4)),
                                 noise(0.015, decay=0.004, lowpass=1.0, volume=0.25)), start))
    save("shatter", mix(*shards), peak=0.7)
    # Teletransporte (al final para no cambiar el azar de los anteriores).
    # Ida: zumbido que sube de tono con trémolo y destellos que se apagan,
    # como si el cubo se deshiciera en luz.
    hum = []
    n = int(1.0 * RATE)
    phase = 0.0
    for i in range(n):
        t = i / n
        f = 180 + 700 * t ** 1.6
        phase += 2 * math.pi * f / RATE
        trem = 0.6 + 0.4 * math.sin(2 * math.pi * (6 + 18 * t) * i / RATE)
        env = min(1.0, t / 0.08) * (1.0 - t ** 3)
        hum.append((math.sin(phase) + 0.3 * math.sin(2 * phase)) * trem * env * 0.6)
    sparkle = [offset(tone(rng.uniform(1800, 4200), 0.18, "bell", decay=0.06, volume=rng.uniform(0.15, 0.3)),
                      0.15 + i * 0.07 + rng.uniform(0, 0.04)) for i in range(11)]
    save("teleport", mix(hum, *sparkle, noise(1.0, decay=0.5, lowpass=0.05, volume=0.25, attack=0.4)), peak=0.6)
    # Llegada: barrido que baja y se asienta en una nota clara con eco.
    arrive = [tone(1400, 0.45, "sine", attack=0.02, decay=0.2, sweep_to=520, volume=0.6),
              offset(tone(523.25, 0.7, "bell", decay=0.3, volume=0.7), 0.25),
              offset(tone(784.0, 0.6, "bell", decay=0.25, volume=0.4), 0.3),
              offset(tone(523.25, 0.5, "bell", decay=0.2, volume=0.25), 0.5),
              noise(0.4, decay=0.15, lowpass=0.08, volume=0.3, attack=0.05)]
    save("teleport_in", mix(*arrive), peak=0.55)
    # Pinchos (al final para no cambiar el azar de los anteriores): las
    # lanzas salen de golpe con un siseo metálico corto y chocan contra el
    # tope con un tañido de acero (parciales inarmónicos que se apagan
    # deprisa) y un golpe seco del mecanismo.
    swish = []
    last = 0.0
    n = int(0.07 * RATE)
    for i in range(n):
        t = i / n
        last += 0.85 * (rng.uniform(-1, 1) - last)
        swish.append(last * t ** 1.5)
    clang = [offset(tone(f, 0.45, "sine", attack=0.001, decay=d, volume=v), 0.065)
             for f, d, v in ((1870, 0.16, 0.55), (2960, 0.11, 0.45), (4410, 0.07, 0.35),
                             (6120, 0.05, 0.25), (1245, 0.2, 0.3))]
    for k in range(3):
        clang.append(offset(tone(rng.uniform(2500, 5200), 0.2, "sine", attack=0.001, decay=0.04,
                                 volume=0.2), 0.066 + k * 0.006))
    thud = offset(mix(tone(150, 0.12, decay=0.03, sweep_to=90, volume=0.7),
                      noise(0.04, decay=0.008, lowpass=0.7, volume=0.6)), 0.06)
    save("spikes", mix([v * 0.5 for v in swish], *clang, thud), peak=0.7)
    # Cañón láser (al final para no cambiar el azar de los anteriores).
    # Aviso: un pitido muy corto y agudo por cada parpadeo de las luces (el
    # silencio entre pitidos lo deja el propio parpadeo).
    save("laser_beep", mix(tone(2350, 0.045, "triangle", attack=0.002, volume=0.8),
                           tone(4700, 0.045, "sine", attack=0.002, volume=0.15)), peak=0.35)
    # Disparo: «piu» que baja de tono deprisa, con un armónico y un soplo.
    zap = [tone(2600, 0.2, "square", attack=0.001, decay=0.07, sweep_to=320, volume=0.5),
           tone(5200, 0.12, "sine", attack=0.001, decay=0.04, sweep_to=900, volume=0.35),
           noise(0.08, decay=0.02, lowpass=0.9, volume=0.25)]
    save("laser", mix(*zap), peak=0.55)
    # Choque: chisporroteo de chasquidos agudos que se apagan.
    crackle = [noise(0.05, decay=0.012, lowpass=0.95, volume=0.7)]
    for k in range(9):
        start = 0.008 + k * 0.022 + rng.uniform(0, 0.012)
        crackle.append(offset(noise(0.03, decay=0.005, lowpass=0.95, volume=0.65 - k * 0.06), start))
        crackle.append(offset(tone(rng.uniform(3000, 6500), 0.03, "sine", attack=0.001, decay=0.006,
                                   volume=0.3 - k * 0.025), start))
    save("laser_hit", mix(*crackle), peak=0.45)
    # Cañón de bombas (al final para no cambiar el azar de los anteriores).
    # Disparo: estampido grave y hueco de mortero con un soplo de pólvora.
    boom = [tone(70, 0.5, decay=0.14, sweep_to=42, volume=1.0),
            tone(140, 0.25, decay=0.06, sweep_to=80, volume=0.5),
            noise(0.35, decay=0.09, lowpass=0.12, volume=0.9),
            noise(0.05, decay=0.012, lowpass=0.7, volume=0.5)]
    save("mortar", mix(*boom), peak=0.8)
    # Bote de la bomba: golpe metálico pesado y apagado contra el suelo.
    save("bomb_bounce", mix(tone(110, 0.18, decay=0.045, sweep_to=75, volume=0.9),
                            tone(620, 0.12, "bell", attack=0.001, decay=0.03, volume=0.2),
                            noise(0.06, decay=0.015, lowpass=0.35, volume=0.6)), peak=0.6)
    # Mecha: siseo chisporroteante que dura lo que la cuenta atrás más corta.
    fizz = [noise(2.0, decay=4.0, lowpass=0.9, volume=0.25, attack=0.05)]
    for k in range(60):
        start = rng.uniform(0.0, 1.95)
        fizz.append(offset(noise(0.012, decay=0.003, lowpass=1.0, volume=rng.uniform(0.3, 0.7)), start))
    fuse = mix(*fizz)
    fade = int(0.3 * RATE)
    for i in range(fade):
        fuse[-fade + i] *= 1.0 - i / fade
    save("bomb_fuse", fuse, peak=0.3)
    # Explosión: estallido muy grave y retumbante, con un rugido sordo que se
    # apaga despacio y restos que crepitan apagados.
    # (Con armónicos: el altavoz del móvil no da los graves de verdad, pero así
    # el oído los sigue notando.)
    blast = [tone(42, 1.4, "rich", decay=0.45, sweep_to=22, volume=1.0),
             tone(65, 0.7, "rich", decay=0.18, sweep_to=32, volume=0.7),
             noise(1.6, decay=0.5, lowpass=0.03, volume=1.2),
             noise(0.3, decay=0.06, lowpass=0.18, volume=0.5),
             noise(0.04, decay=0.01, lowpass=0.5, volume=0.4)]
    for k in range(14):
        start = 0.1 + rng.uniform(0, 0.8) ** 1.3
        blast.append(offset(noise(0.02, decay=0.005, lowpass=0.35, volume=rng.uniform(0.08, 0.18)), start))
    save("bomb_explode", mix(*blast), peak=0.9)
    # Cubito dorado cogido: destello brillante, arpegio de campanas que sube y
    # un brillo agudo que tintinea.
    sparkle = [offset(tone(f, 0.9, "bell", decay=0.3, volume=0.8), i * 0.05)
               for i, f in enumerate((1318.5, 1568.0, 1975.5, 2637.0))]
    sparkle.append(tone(660, 0.5, "triangle", decay=0.15, sweep_to=1320, volume=0.4))
    for k in range(10):
        sparkle.append(offset(tone(rng.uniform(3000, 4200), 0.12, decay=0.03, volume=0.25), 0.1 + k * 0.045))
    save("collect", mix(*sparkle), peak=0.6)
    # Estrella conseguida en la pantalla final: campanada clara con un brillo
    # (el juego sube el tono de una estrella a la siguiente).
    save("star", mix(tone(880, 0.9, "bell", decay=0.32), tone(1760, 0.6, "bell", decay=0.18, volume=0.5),
                     tone(2640, 0.3, decay=0.06, volume=0.25),
                     noise(0.05, decay=0.012, lowpass=0.9, volume=0.25)), peak=0.6)
    # Estrella no conseguida: golpe apagado y grave.
    save("star_miss", mix(tone(180, 0.25, "triangle", decay=0.07, sweep_to=120),
                          noise(0.08, decay=0.02, lowpass=0.15, volume=0.4)), peak=0.45)
    # Pasar página en la enciclopedia: roce de papel que sube y se apaga, con
    # un pequeño golpe de la hoja al caer.
    page = [noise(0.22, decay=0.07, lowpass=0.55, attack=0.06, volume=0.7),
            noise(0.16, decay=0.05, lowpass=0.2, attack=0.03, volume=0.5),
            offset(noise(0.05, decay=0.012, lowpass=0.12, volume=0.5), 0.17)]
    save("page", mix(*page), peak=0.4)
    # Inmunidad activada: chispazo eléctrico que sube, con un golpe de
    # corriente y crepitar.
    zap = [tone(180, 0.45, "square", attack=0.01, decay=0.18, sweep_to=720, volume=0.5),
           tone(360, 0.35, "rich", attack=0.01, decay=0.12, sweep_to=1440, volume=0.4),
           noise(0.25, decay=0.06, lowpass=0.8, volume=0.6)]
    for k in range(12):
        zap.append(offset(noise(0.015, decay=0.004, lowpass=0.9, volume=rng.uniform(0.2, 0.5)),
                          rng.uniform(0.0, 0.35)))
    save("immunity", mix(*zap), peak=0.55)
    # Zumbido de la inmunidad (en bucle mientras dura): zumbido eléctrico
    # grave con armónicos, un pitido agudo que ondula y chasquidos sueltos.
    # Todas las frecuencias dan un número entero de ciclos en el bucle, así
    # que empalma sin saltos.
    hum_len = 2.0
    n = int(hum_len * RATE)
    hum = []
    for i in range(n):
        t = i / RATE
        buzz = sum(math.sin(2 * math.pi * 110 * h * t) / h ** 0.8 for h in (1, 2, 3, 4, 5, 7, 9))
        buzz *= 0.75 + 0.25 * math.sin(2 * math.pi * 8 * t)
        whine = 0.18 * math.sin(2 * math.pi * 1320 * t + 2.5 * math.sin(2 * math.pi * 3 * t))
        hum.append(0.5 * buzz + whine)
    for k in range(40):
        start = rng.randrange(n)
        tick = noise(0.012, decay=0.003, lowpass=0.9, volume=rng.uniform(0.4, 1.0))
        for j, v in enumerate(tick):
            hum[(start + j) % n] += v
    save("immunity_hum", hum, peak=0.45)
    # Moneda cogida: «cling» corto de dos campanitas agudas.
    save("coin", mix(tone(1975.5, 0.22, "bell", decay=0.07, volume=0.8),
                     offset(tone(2637.0, 0.3, "bell", decay=0.1, volume=0.9), 0.055)), peak=0.45)
    # Cofre abierto: golpe de madera, crujido de la tapa y lluvia de brillos.
    chest = [tone(110, 0.25, "triangle", decay=0.06, sweep_to=70, volume=0.9),
             noise(0.12, decay=0.03, lowpass=0.12, volume=0.8),
             offset(tone(320, 0.18, "square", attack=0.02, decay=0.07, sweep_to=520, volume=0.18), 0.03)]
    for k, f in enumerate((1046.5, 1318.5, 1568.0, 2093.0)):
        chest.append(offset(tone(f, 0.6, "bell", decay=0.2, volume=0.55), 0.12 + k * 0.06))
    for k in range(8):
        chest.append(offset(tone(rng.uniform(2800, 4000), 0.1, decay=0.025, volume=0.2), 0.2 + k * 0.05))
    save("chest", mix(*chest), peak=0.6)
    # Casilla de inicio activada: acorde que sube suave (do-mi-sol) con brillo.
    chime = [offset(tone(f, 0.7, "bell", decay=0.25, volume=0.6), i * 0.07)
             for i, f in enumerate((523.25, 659.25, 783.99, 1046.5))]
    chime.append(tone(392, 0.5, "triangle", attack=0.03, decay=0.2, sweep_to=784, volume=0.25))
    save("checkpoint", mix(*chime), peak=0.5)
    # Rugido del Yeti: dos voces graves y roncas que suben y caen, con aire.
    save("yeti_roar", mix(tone(95, 0.75, "rich", attack=0.08, decay=0.45, sweep_to=62, vibrato=0.09),
                          tone(143, 0.65, "square", attack=0.08, decay=0.3, sweep_to=88, vibrato=0.12, volume=0.35),
                          noise(0.75, decay=0.3, lowpass=0.2, attack=0.08, volume=1.4)), peak=0.7)
    # Quejido del Yeti al derribarlo: golpe sordo y voz que cae.
    save("yeti_hurt", mix(tone(70, 0.3, decay=0.09, sweep_to=40), noise(0.15, decay=0.04, lowpass=0.25, volume=0.8),
                          offset(tone(330, 0.5, "rich", attack=0.02, decay=0.25, sweep_to=120, vibrato=0.06,
                                      volume=0.8), 0.04)), peak=0.75)
    # Bola de nieve lanzada: soplido suave. Al caer: golpe mullido y crujido.
    save("snow_throw", noise(0.35, decay=0.12, lowpass=0.3, attack=0.08), peak=0.5)
    crunch = [tone(105, 0.2, decay=0.05, sweep_to=55), noise(0.22, decay=0.06, lowpass=0.25, volume=0.9)]
    for k in range(6):
        crunch.append(offset(noise(0.03, decay=0.008, lowpass=0.7, volume=0.35), 0.03 + k * 0.025))
    save("snow_land", mix(*crunch), peak=0.7)
    # Bloque de hielo lanzado: choque de cristal y deslizamiento agudo.
    save("ice_slide", mix(tone(1150, 0.12, "bell", decay=0.04, volume=0.7), tone(240, 0.1, decay=0.03),
                          offset(noise(0.45, decay=0.2, lowpass=0.75, attack=0.04, volume=0.45), 0.03),
                          offset(tone(2100, 0.4, "triangle", attack=0.05, decay=0.18, sweep_to=2600, volume=0.12),
                                 0.03)), peak=0.5)
    # Bloque de hielo roto: chasquido y esquirlas que tintinean.
    ice = [noise(0.12, decay=0.025, lowpass=0.9), tone(420, 0.08, decay=0.02, volume=0.6)]
    for k in range(9):
        ice.append(offset(tone(rng.uniform(1800, 4200), 0.18, "bell", decay=0.04, volume=0.3), 0.02 + k * 0.028))
    save("ice_break", mix(*ice), peak=0.55)
    # Pajaritos que dan vueltas sobre un jefe golpeado: silbidos suaves de dos
    # notas ("pi-ío"), cada vez más flojos. Ondas puras, sin agudos y apagándose
    # del todo, para que no chirríen ni chasqueen.
    chirps = []
    for k, f in enumerate((1320.0, 1568.0, 1175.0, 1397.0, 1245.0, 1480.0)):
        at, volume = k * 0.34, 1.0 - k * 0.14
        chirps.append(offset(tone(f, 0.16, attack=0.02, decay=0.035, sweep_to=f * 1.12, volume=0.7 * volume), at))
        chirps.append(offset(tone(f * 1.19, 0.3, attack=0.025, decay=0.06, sweep_to=f * 0.95, volume=volume),
                             at + 0.11))
    save("birds", mix(*chirps), peak=0.35)
    # El Embestidor despierta: bramido grave que sube y cae.
    save("charger_roar", mix(tone(70, 0.35, "rich", attack=0.1, sweep_to=125, vibrato=0.05),
                             offset(tone(125, 0.6, "rich", decay=0.3, sweep_to=58, vibrato=0.07), 0.33),
                             noise(0.9, decay=0.4, lowpass=0.12, attack=0.1, volume=1.2)), peak=0.7)
    # Aviso de embestida: dos resoplidos y la pezuña rascando el suelo.
    snort = [offset(noise(0.3, decay=0.1, lowpass=0.3, attack=0.03), k * 0.32) for k in range(2)]
    snort += [offset(tone(105, 0.28, "rich", attack=0.03, decay=0.1, sweep_to=80, volume=0.6), k * 0.32)
              for k in range(2)]
    snort += [offset(noise(0.12, decay=0.035, lowpass=0.55, attack=0.02, volume=0.5), 0.16 + k * 0.32)
              for k in range(2)]
    save("charger_snort", mix(*snort), peak=0.7)
    # Embestida: galope que se acelera sobre un soplido grave.
    rush, at = [noise(0.7, decay=0.4, lowpass=0.14, attack=0.1)], 0.0
    for k in range(7):
        rush.append(offset(tone(95, 0.12, decay=0.035, sweep_to=50, volume=0.9), at))
        at += 0.12 - k * 0.01
    save("charger_rush", mix(*rush), peak=0.65)
    # Golpe al Embestidor: porrazo blando y quejido que cae.
    save("charger_hurt", mix(tone(90, 0.25, decay=0.07, sweep_to=45), noise(0.12, decay=0.03, lowpass=0.3, volume=0.7),
                             offset(tone(240, 0.45, "rich", attack=0.02, decay=0.2, sweep_to=95, vibrato=0.05,
                                         volume=0.8), 0.04)), peak=0.75)
    # Aviso de la cornada: gruñido corto que sube.
    save("charger_growl", mix(tone(85, 0.42, "rich", attack=0.04, sweep_to=190, vibrato=0.1),
                              tone(128, 0.42, "square", attack=0.06, sweep_to=285, vibrato=0.1, volume=0.2),
                              noise(0.42, decay=0.3, lowpass=0.18, attack=0.05, volume=0.9)), peak=0.65)
    # El Gusano de arena despierta: ronquido muy grave que crece y se apaga.
    save("worm_roar", mix(tone(52, 1.1, "rich", attack=0.25, decay=0.6, sweep_to=88, vibrato=0.06),
                          offset(tone(104, 0.7, "triangle", attack=0.15, decay=0.35, sweep_to=62, vibrato=0.1,
                                      volume=0.6), 0.25),
                          noise(1.1, decay=0.6, lowpass=0.08, attack=0.25, volume=2.0)), peak=0.75)
    # Aviso del salto: la tierra retumba, cada vez más fuerte.
    rumble = [noise(0.8, lowpass=0.06, attack=0.6, volume=2.4), tone(46, 0.8, "rich", attack=0.5, sweep_to=74, volume=0.7)]
    for k in range(7):
        rumble.append(offset(tone(68, 0.12, decay=0.035, sweep_to=44, volume=0.4 + k * 0.1), k * 0.105))
    save("worm_rumble", mix(*rumble), peak=0.65)
    # Sale disparado: reventón de arena y soplido que pasa por encima.
    save("worm_leap", mix(noise(0.2, decay=0.06, lowpass=0.35, volume=1.0), tone(120, 0.18, decay=0.05, sweep_to=55),
                          offset(noise(0.5, decay=0.2, lowpass=0.18, attack=0.12, volume=1.4), 0.05),
                          tone(90, 0.5, "rich", attack=0.05, decay=0.25, sweep_to=150, volume=0.35)), peak=0.65)
    # Cae de cabeza: porrazo hondo y arena que se asienta.
    save("worm_land", mix(tone(82, 0.4, decay=0.12, sweep_to=34, volume=1.2),
                          noise(0.18, decay=0.05, lowpass=0.22, volume=1.0),
                          offset(noise(0.55, decay=0.2, lowpass=0.3, attack=0.05, volume=0.45), 0.06)), peak=0.8)
    # Golpe en la cola: chasquido blando y quejido grave que cae.
    save("worm_hurt", mix(tone(130, 0.14, decay=0.04, sweep_to=60), noise(0.1, decay=0.025, lowpass=0.3, volume=0.8),
                          offset(tone(210, 0.6, "rich", attack=0.03, decay=0.28, sweep_to=70, vibrato=0.1,
                                      volume=0.9), 0.04)), peak=0.75)
    # La planta carnívora se echa atrás: tallo que cruje y hojas que se rozan.
    creak = [noise(0.5, decay=0.3, lowpass=0.25, attack=0.2, volume=0.7)]
    for k in range(6):
        creak.append(offset(tone(150 + k * 14, 0.09, "triangle", attack=0.01, decay=0.03, sweep_to=110 + k * 14,
                                 volume=0.6), k * 0.07))
    save("plant_warn", mix(*creak), peak=0.5)
    # Muerde: mandíbulas que se cierran de golpe contra el suelo.
    save("plant_bite", mix(tone(190, 0.1, "triangle", decay=0.025, sweep_to=90), noise(0.05, decay=0.012, lowpass=0.5),
                           offset(tone(85, 0.2, decay=0.06, sweep_to=45), 0.02),
                           offset(noise(0.12, decay=0.04, lowpass=0.2, volume=0.6), 0.02)), peak=0.65)
    # La Hidra despierta: zumbido de máquina que arranca, en dos escalones.
    save("hydra_wake", mix(tone(48, 1.2, "square", attack=0.3, decay=0.7, sweep_to=96, volume=0.6),
                           tone(72, 1.2, "triangle", attack=0.3, decay=0.7, sweep_to=144, volume=0.7),
                           offset(tone(192, 0.5, "triangle", attack=0.02, decay=0.2, volume=0.5), 0.55),
                           offset(tone(144, 0.5, "triangle", attack=0.02, decay=0.2, volume=0.5), 0.35)), peak=0.65)
    # La luz corre por el cable: notas graves que suben por escalones.
    run = [offset(tone(f, 0.1, "square", attack=0.004, decay=0.035, volume=0.5), k * 0.085)
           for k, f in enumerate((110, 131, 165, 196, 220))]
    run.append(tone(55, 0.5, "triangle", attack=0.05, decay=0.25, volume=0.8))
    save("hydra_warn", mix(*run), peak=0.5)
    # Muerde: choque metálico sordo contra el suelo.
    save("hydra_bite", mix(tone(130, 0.22, "square", decay=0.05, sweep_to=52, volume=0.7),
                           tone(311, 0.2, "triangle", decay=0.045, volume=0.4), tone(440, 0.15, "triangle", decay=0.03, volume=0.25),
                           noise(0.09, decay=0.02, lowpass=0.4, volume=0.9)), peak=0.7)
    # Revienta una cabeza: golpe hondo y la máquina que se apaga.
    save("hydra_hurt", mix(tone(90, 0.3, decay=0.08, sweep_to=40), noise(0.2, decay=0.05, lowpass=0.35, volume=0.9),
                           offset(tone(220, 0.6, "square", attack=0.01, decay=0.25, sweep_to=55, vibrato=0.05, volume=0.45), 0.05)),
         peak=0.75)
    # El núcleo se abre: acorde grave que asoma.
    save("hydra_open", mix(*[offset(tone(f, 0.6, "triangle", attack=0.04, decay=0.25, volume=0.6), k * 0.06)
                             for k, f in enumerate((110, 165, 220, 330))]), peak=0.5)
    # --- Jefes finales (ver docs/jefe_origen.md). Máquinas enormes: graves, con
    # armónicos medios (el altavoz del móvil no da los graves) y sin agudos.
    # El Origen despierta: tres voces desafinadas que crecen y se quedan.
    save_soft("origin_wake", mix(tone(55, 2.0, "square", attack=0.7, decay=1.2, sweep_to=82, volume=0.5),
                            tone(110.7, 2.0, "rich", attack=0.8, decay=1.2, sweep_to=165, volume=0.6),
                            tone(164, 2.0, "triangle", attack=0.9, decay=1.2, sweep_to=246, vibrato=0.02, volume=0.6),
                            noise(2.0, decay=1.2, lowpass=0.06, attack=0.8, volume=1.6)), peak=0.7)
    # Aviso del rayo: carga que sube, con pulsos cada vez más seguidos.
    charge, at = [tone(92, 1.25, "rich", attack=0.9, sweep_to=277, volume=0.7)], 0.0
    for k in range(9):
        charge.append(offset(tone(150 + k * 22, 0.1, "triangle", attack=0.008, decay=0.04, volume=0.4 + k * 0.06), at))
        at += 0.2 - k * 0.013
    save_soft("origin_warn", mix(*charge), peak=0.55)
    # Rayo: descarga ancha que cae y deja el suelo zumbando.
    save_soft("origin_beam", mix(tone(520, 0.5, "rich", attack=0.004, decay=0.16, sweep_to=70, volume=0.9),
                            tone(98, 0.8, "square", attack=0.01, decay=0.3, sweep_to=62, vibrato=0.05, volume=0.5),
                            noise(0.5, decay=0.14, lowpass=0.3, volume=1.1)), peak=0.75)
    # Baja un enemigo: dos notas huecas que descienden.
    save_soft("origin_spawn", mix(tone(392, 0.22, "triangle", attack=0.015, decay=0.09, sweep_to=330),
                             offset(tone(294, 0.34, "triangle", attack=0.015, decay=0.13, sweep_to=220), 0.13),
                             tone(147, 0.45, "rich", attack=0.03, decay=0.18, sweep_to=110, volume=0.4)), peak=0.45)
    # Un centinela ha visto al cubo: dos golpes de voz, el segundo más alto.
    save_soft("origin_alert", mix(tone(277, 0.1, "square", attack=0.006, decay=0.05, volume=0.5),
                             offset(tone(415, 0.2, "square", attack=0.006, decay=0.07, volume=0.5), 0.1),
                             offset(tone(207, 0.2, "triangle", attack=0.006, decay=0.08), 0.1)), peak=0.4)
    # Golpe a una torre de energía: plancha de metal gruesa que resuena.
    plate = [noise(0.08, decay=0.018, lowpass=0.45, volume=0.9), tone(105, 0.2, decay=0.06, sweep_to=60)]
    plate += [tone(f, 0.6, decay=d, volume=v) for f, d, v in ((233, 0.2, 0.6), (371, 0.15, 0.45), (628, 0.08, 0.25))]
    save_soft("tower_hit", mix(*plate), peak=0.7)
    # Torre rota: estallido, pedazos de metal y la energía que se va.
    tower = [noise(0.5, decay=0.14, lowpass=0.35, volume=1.2), tone(95, 0.5, decay=0.14, sweep_to=38, volume=1.1),
             offset(tone(415, 0.9, "rich", attack=0.02, decay=0.4, sweep_to=58, volume=0.6), 0.08)]
    for k in range(7):
        tower.append(offset(tone(rng.uniform(210, 560), 0.2, decay=0.05, volume=0.35), 0.12 + k * 0.07))
    save_soft("tower_break", mix(*tower), peak=0.8)
    # El Origen se queda sin energía, tiembla y cae (FALL_WAIT + FALL_TIME).
    fall = [tone(196, 2.5, "rich", attack=0.1, sweep_to=41, vibrato=0.05, volume=0.8),
            tone(131, 2.5, "square", attack=0.2, sweep_to=30, vibrato=0.03, volume=0.35),
            offset(noise(1.3, lowpass=0.14, attack=1.1, decay=3.0, volume=1.6), 1.2)]
    for k in range(6):
        fall.append(offset(tone(330 - k * 30, 0.14, "square", decay=0.04, volume=0.3), k * 0.21))
    save_soft("origin_fall", mix(*fall), peak=0.65)
    # Se estrella contra el suelo: impacto, metal que se dobla y cascotes.
    crash = [tone(88, 0.8, "rich", decay=0.2, sweep_to=30, volume=1.3), noise(0.35, decay=0.08, lowpass=0.35, volume=1.3),
             offset(noise(1.0, decay=0.35, lowpass=0.14, attack=0.04, volume=1.2), 0.05),
             tone(174, 1.2, decay=0.35, sweep_to=165, volume=0.4), tone(283, 1.0, decay=0.22, sweep_to=270, volume=0.3)]
    for k in range(6):
        crash.append(offset(noise(0.09, decay=0.025, lowpass=0.35, volume=0.6 - k * 0.07), 0.25 + k * 0.1))
    save_soft("origin_crash", mix(*crash), peak=0.85)
    # Retumbo de algo enorme que se mueve. Se repite cada 1,1 s: entra y sale
    # despacio para que se enlace.
    n = int(1.7 * RATE)
    bed = mix(noise(1.7, decay=50.0, lowpass=0.07, volume=2.6), noise(1.7, decay=50.0, lowpass=0.25, volume=0.3),
              tone(49, 1.7, "rich", volume=0.5), tone(98.5, 1.7, "triangle", vibrato=0.02, volume=0.35))
    save("origin_rumble", [v * math.sin(math.pi * i / n) ** 2 for i, v in enumerate(bed)], peak=0.6)
    # La estructura encaja: cerrojo enorme y resonancia de campana hundida.
    lock = [tone(98, 0.7, "rich", decay=0.2, sweep_to=44, volume=1.2), noise(0.12, decay=0.03, lowpass=0.4, volume=1.1),
            offset(tone(140, 0.3, "square", decay=0.05, sweep_to=70, volume=0.6), 0.22),
            offset(noise(0.1, decay=0.025, lowpass=0.35, volume=0.8), 0.22)]
    lock += [tone(f, 1.6, attack=0.01, decay=d, volume=v) for f, d, v in ((131, 0.6, 0.5), (196.5, 0.5, 0.4), (311, 0.3, 0.25))]
    save_soft("origin_lock", mix(*lock), peak=0.85)
    # Puerta pesada: arrastre y tope.
    save_soft("origin_door", mix(noise(0.6, lowpass=0.2, attack=0.15, decay=1.0, volume=0.9),
                            tone(123, 0.6, "square", attack=0.1, sweep_to=87, vibrato=0.06, volume=0.3),
                            offset(tone(92, 0.5, "rich", decay=0.12, sweep_to=42, volume=1.3), 0.55),
                            offset(noise(0.15, decay=0.04, lowpass=0.35, volume=1.2), 0.55),
                            offset(tone(247, 0.6, decay=0.16, volume=0.3), 0.55)), peak=0.75)
    # El Primer Cubo despierta: voz de dos notas, la misma que abre el juego
    # (do-sol), hundida.
    save_soft("cube_wake", mix(tone(65.4, 1.5, "square", attack=0.05, decay=0.7, volume=0.5),
                          tone(130.8, 1.5, "rich", attack=0.05, decay=0.6, volume=0.8),
                          offset(tone(98, 1.3, "rich", attack=0.04, decay=0.6, volume=0.9), 0.45),
                          offset(tone(196, 1.3, "triangle", attack=0.04, decay=0.55, volume=0.8), 0.45),
                          noise(0.4, decay=0.1, lowpass=0.2, volume=0.9)), peak=0.75)
    # Avisos: se tensa para saltar, y apunta para lanzarse en línea recta.
    save_soft("cube_warn", mix(tone(140, 0.55, "rich", attack=0.12, sweep_to=233, volume=0.8),
                          tone(70, 0.55, "square", attack=0.12, sweep_to=117, volume=0.4),
                          *[offset(noise(0.05, decay=0.012, lowpass=0.3, volume=0.6), k * 0.13) for k in range(4)]),
         peak=0.55)
    save_soft("cube_aim", mix(*[offset(tone(330, 0.14, "square", attack=0.006, decay=0.05, volume=0.7), k * 0.15) for k in range(3)],
                         *[offset(tone(165, 0.14, "triangle", attack=0.006, decay=0.06), k * 0.15) for k in range(3)]),
         peak=0.5)
    # Se lanza: arrastre de metal que acelera.
    save_soft("cube_dash", mix(noise(0.45, decay=0.25, lowpass=0.28, attack=0.08, volume=1.2),
                          tone(110, 0.45, "rich", attack=0.03, decay=0.3, sweep_to=294, volume=0.6)), peak=0.6)
    # Cae o da un pisotón: bloque macizo contra el suelo.
    save_soft("cube_land", mix(tone(118, 0.4, "rich", decay=0.08, sweep_to=44, volume=1.2),
                          noise(0.14, decay=0.035, lowpass=0.35, volume=1.0), tone(207, 0.3, decay=0.07, volume=0.35)),
         peak=0.75)
    # Lo dañan: crujido de piedra y metal, y quejido que cae.
    save_soft("cube_hurt", mix(noise(0.16, decay=0.04, lowpass=0.5, volume=1.1), tone(150, 0.2, decay=0.05, sweep_to=70),
                          offset(tone(330, 0.5, "rich", attack=0.012, decay=0.2, sweep_to=110, vibrato=0.07, volume=0.7), 0.03),
                          offset(tone(494, 0.25, "triangle", decay=0.08, sweep_to=370, volume=0.3), 0.02)), peak=0.75)
    # Se parte: grieta, dos bloques que se separan y cascotes.
    split = [noise(0.25, decay=0.05, lowpass=0.55, volume=1.2), tone(110, 0.6, "rich", decay=0.14, sweep_to=36, volume=1.1),
             offset(tone(196, 0.7, "rich", attack=0.02, decay=0.25, sweep_to=73, volume=0.5), 0.1)]
    for k in range(8):
        split.append(offset(noise(0.1, decay=0.028, lowpass=0.4, volume=0.75 - k * 0.07), 0.1 + k * 0.075))
    save_soft("cube_split", mix(*split), peak=0.85)
    # Empieza la huida: sirena grave, dos oleadas que suben y bajan.
    siren = [noise(2.6, decay=1.5, lowpass=0.07, attack=0.3, volume=1.8)]
    for k in range(2):
        siren.append(offset(tone(147, 0.65, "rich", attack=0.12, sweep_to=294, volume=0.8), k * 1.25))
        siren.append(offset(tone(294, 0.65, "rich", attack=0.03, decay=0.4, sweep_to=139, volume=0.8), 0.6 + k * 1.25))
    save_soft("escape_alarm", mix(*siren), peak=0.65)
    # Antorchas: se coge (soplo de fuego corto), prende otra (llamarada con
    # chisporroteo) y se gasta (siseo que se apaga).
    save_soft("torch_pick", mix(noise(0.35, decay=0.11, lowpass=0.16, attack=0.05, volume=1.6),
                          tone(196, 0.3, "triangle", attack=0.02, decay=0.1, sweep_to=262, volume=0.45)), peak=0.5)
    embers = [noise(0.9, decay=0.26, lowpass=0.13, attack=0.07, volume=2.0),
              tone(98, 0.7, "rich", attack=0.05, decay=0.22, sweep_to=147, volume=0.5)]
    for k in range(7):
        embers.append(offset(noise(0.03, decay=0.007, lowpass=0.45, volume=0.8 - k * 0.08), 0.2 + k * 0.085 + (k % 3) * 0.02))
    save_soft("torch_light", mix(*embers), peak=0.65)
    save_soft("torch_out", mix(noise(0.7, decay=0.22, lowpass=0.3, attack=0.02, volume=1.0),
                         tone(165, 0.5, "triangle", decay=0.16, sweep_to=82, volume=0.5)), peak=0.45)
    make_jailer()
    make_devourer()
    make_condor()
    make_peaks()
    make_arcs()
    print("Sonidos generados en", OUT)


if __name__ == "__main__":
    import sys
    if sys.argv[1:] == ["devorador"]:
        make_devourer()
    elif sys.argv[1:] == ["condor"]:
        make_condor()
    elif sys.argv[1:] == ["final"]:
        make_finale()
    elif sys.argv[1:] == ["descargas"]:
        make_arcs()
    elif sys.argv[1:] == ["cumbres"]:
        make_peaks()
    else:
        main()
