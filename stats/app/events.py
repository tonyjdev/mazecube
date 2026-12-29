"""Qué se acepta del juego. Lo que no está aquí se rechaza: así no se guarda nada que no diga la política."""
import re

MAX_EVENTS = 500
LEVELS = 200


def integer(low, high):
    return lambda v: type(v) is int and low <= v <= high


def number(low, high):
    return lambda v: type(v) in (int, float) and low <= v <= high


def boolean(v):
    return type(v) is bool


def one_of(*options):
    return lambda v: isinstance(v, str) and v in options


def text(limit):
    return lambda v: isinstance(v, str) and 0 < len(v) <= limit and v.isprintable()


def matching(pattern):
    compiled = re.compile(pattern)
    return lambda v: isinstance(v, str) and compiled.fullmatch(v) is not None


SECONDS = integer(0, 86_400)
COUNT = integer(0, 100_000)
LEVEL = integer(1, LEVELS)
# Solo el nivel de API, sin la compilación exacta del sistema.
ANDROID = matching(r"\d{1,3}")

EVENTS = {
    "level_start": {"level": LEVEL, "first": boolean},
    "level_complete": {"level": LEVEL, "first": boolean, "seconds": SECONDS, "turns": COUNT,
                       "deaths": COUNT, "restarts": COUNT, "stars": integer(0, 3)},
    "level_quit": {"level": LEVEL, "completed": boolean, "seconds": SECONDS, "deaths": COUNT,
                   "restarts": COUNT, "how": one_of("menu", "closed")},
    "death": {"level": LEVEL, "part": one_of("outside", "inside"),
              "cause": matching(r"[a-z][a-z0-9_]{0,31}"), "x": integer(-200, 200), "y": integer(-200, 200)},
    "session": {"model": text(80), "android": ANDROID, "locale": matching(r"[a-z]{2}"),
                "quality": integer(0, 5), "fps": number(0, 300)},
    "error": {"message": text(300), "file": text(120), "line": integer(0, 100_000),
              "model": text(80), "android": ANDROID},
}

HEADER = {
    "batch": matching(r"[0-9a-f]{32}"),
    "version": matching(r"\d{1,3}\.\d{1,3}\.\d{1,3}"),
    "code": integer(0, 10_000_000),
    "edition": one_of("demo", "full"),
    "channel": one_of("play", "prueba"),
}


def valid(fields, data):
    return data.keys() == fields.keys() and all(check(data[name]) for name, check in fields.items())


def parse(body):
    """Devuelve (cabecera, eventos válidos, rechazados), o None si el envío entero no vale."""
    if not isinstance(body, dict) or not isinstance(body.get("events"), list):
        return None
    header = {k: v for k, v in body.items() if k != "events"}
    if not valid(HEADER, header) or not 0 < len(body["events"]) <= MAX_EVENTS:
        return None
    good = []
    for event in body["events"]:
        if not isinstance(event, dict) or not isinstance(event.get("type"), str):
            continue
        data = {k: v for k, v in event.items() if k != "type"}
        if event["type"] in EVENTS and valid(EVENTS[event["type"]], data):
            good.append((event["type"], data))
    return header, good, len(body["events"]) - len(good)
