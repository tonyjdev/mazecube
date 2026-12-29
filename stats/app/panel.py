"""Cómo se escriben los datos en el panel."""

CAUSES = {
    "fall": "Caída", "spikes": "Pinchos", "rocks": "Rocas", "laser": "Láser", "bomb": "Bomba",
    "snowball": "Bola de nieve", "beam": "Rayo de luz o de cristal",
    # Enemigos: el nombre de su clase en el juego (Enemy.kind).
    "chaser": "Perseguidor", "patroller": "Patrulla", "blocker": "Bloqueador", "turret": "Torreta",
    "planter": "Pisoteador", "carnivorous_plant": "Planta carnívora", "boss_minion": "Perseguidor del jefe",
    "charger_boss": "Embestidor", "yeti_boss": "Yeti", "devourer_boss": "Devorador", "condor_boss": "Cóndor",
    "worm_boss": "Gusano de arena", "jailer_boss": "Carcelero", "hydra_boss": "Hidra", "hydra_head": "Hidra",
    "origin_boss": "Merodeador", "origin_sentinel": "Centinela", "origin_shard": "Fragmento", "origin_ram": "Ariete",
    "first_cube_boss": "Cubo Invasor", "first_cube_piece": "Cubo Invasor (pieza)",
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
