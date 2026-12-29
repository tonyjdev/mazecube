"""Cómo se escriben los datos en el panel."""

CAUSES = {
    "fall": "Caída", "spikes": "Pinchos", "rocks": "Rocas", "laser": "Láser", "bomb": "Bomba",
    "boss_hit": "Golpe del jefe", "boss_ray": "Rayo del jefe",
}


def cause(value):
    return CAUSES.get(value, value.replace("_", " ").capitalize())


def share(value):
    return "–" if value is None else f"{round(value * 100)} %"


def decimal(value):
    return "–" if value is None else f"{value:.1f}".removesuffix(".0").replace(".", ",")


def clock(value):
    return "–" if value is None else f"{int(value) // 60}:{int(value) % 60:02d}"


FILTERS = {"cause": cause, "share": share, "decimal": decimal, "clock": clock}
