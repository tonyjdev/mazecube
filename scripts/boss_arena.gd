class_name BossArena
extends RefCounted
## Arenas de pruebas de los jefes (ver docs/jefe_embestidor.md,
## docs/jefe_yeti.md y docs/jefe_guardian.md). No están en Levels.LIST: solo se abren en builds de
## depuración (también la sala de espejos y la de las plantas, que no tienen jefe), con su tecla (KEYS) durante cualquier nivel (otra vez la misma
## vuelve a él) o al entrar en un nivel si existe user://boss_arena.txt. Dentro
## va el nombre de la arena; vacío, la de El Embestidor. En el móvil (ver
## Benchmark):
##   adb shell "run-as com.tonyjdev.mazecube sh -c 'echo yeti > files/boss_arena.txt'"
##
## Se pueden completar, pero no dan recompensa ni tocan el progreso guardado
## (ver Game._on_reached_goal).

const REQUEST := "user://boss_arena.txt"
const DEFAULT := "embestidor"
const KEYS := {KEY_F9: "embestidor", KEY_F10: "yeti", KEY_F11: "guardian", KEY_F12: "espejos",
	KEY_F8: "gusano", KEY_F7: "plantas", KEY_F6: "hidra", KEY_F5: "origen",
	KEY_F4: "primer_cubo", KEY_F3: "origen_dentro", KEY_F2: "antorchas"}
const ARENAS := {
	"embestidor": {
		"star_turns": 100,
		"start_heading": Vector2i(0, 1),
		"layout": [
			"#####################",
			"##...............C..#",
			"####.............##.#",
			"####..I..........##.#",
			"####..........I..##.#",
			"#A##......J......##B#",
			"#.##..I..........####",
			"#.##..........I..####",
			"#.##.............####",
			"#................####",
			"#####################",
		],
		"boss": {"name": "El Embestidor", "area": Rect2i(4, 1, 13, 9), "opens": "c",
			"burrows": [Vector2i(8, 0), Vector2i(17, 5), Vector2i(12, 10), Vector2i(3, 5)]},
		"collectible": Vector2i(2, 1),
		"checkpoints": [Vector2i(2, 9)],
		"theme": {"floor": "grass_flowers", "wall": "stone_bricks"},
		"whole_board": true,
	},
	"yeti": {
		"star_turns": 100,
		"start_heading": Vector2i(0, 1),
		"layout": [
			"~~~###############~~~",
			"~~~#.............#~~~",
			"~~~#.............#~~~",
			"~~~#.............#~~~",
			"####.............####",
			"#A##.............##B#",
			"#.##.............##.#",
			"#.##.............##.#",
			"#................C..#",
			"######~~~#.#~~~######",
			"~~~~~~~~~###~~~~~~~~~",
		],
		"boss": {"name": "El Yeti", "type": "yeti", "area": Rect2i(4, 1, 13, 8), "opens": "c", "home": Vector2i(10, 0),
			"ledges": [[Vector2i(3, 2), Vector2i(3, 6)], [Vector2i(5, 0), Vector2i(15, 0)],
				[Vector2i(17, 2), Vector2i(17, 6)]],
			"burrows": [Vector2i(3, 3), Vector2i(17, 3)]},
		"collectible": Vector2i(10, 9),
		"checkpoints": [Vector2i(2, 8)],
		"theme": {"floor": "snow", "wall": "ice"},
		"whole_board": true,
	},
	# No mover los espejos sin pasar tools/boss_sim/guardian_geometry.py.
	"guardian": {
		"star_turns": 100,
		"start_heading": Vector2i(0, 1),
		"layout": [
			"#####################",
			"##...............C..#",
			"####.............##.#",
			"####.............##.#",
			"####......N......##.#",
			"#A##..N...K...N..##B#",
			"#.##......N......####",
			"#.##.............####",
			"#.##.............####",
			"#................####",
			"#####################",
		],
		"boss": {"name": "El Guardián de cristal", "type": "guardian", "area": Rect2i(4, 1, 13, 9), "opens": "c",
			"burrows": [Vector2i(3, 5), Vector2i(17, 7)]},
		"collectible": Vector2i(2, 1),
		"checkpoints": [Vector2i(2, 9)],
		"theme": {"floor": "stone", "wall": "crystal"},
		"whole_board": true,
	},
	"gusano": {
		"star_turns": 100,
		"start_heading": Vector2i(0, 1),
		"layout": [
			"#####################",
			"##...............C..#",
			"####.............##.#",
			"####.............##.#",
			"####.............##.#",
			"#A##......J......##B#",
			"#.##.............####",
			"#.##.............####",
			"#.##.............####",
			"#................####",
			"#####################",
		],
		"boss": {"name": "El Gusano de arena", "type": "worm", "area": Rect2i(4, 1, 13, 9), "opens": "c",
			"burrows": [Vector2i(8, 0), Vector2i(17, 5), Vector2i(12, 10), Vector2i(3, 5)]},
		"collectible": Vector2i(2, 1),
		"checkpoints": [Vector2i(2, 9)],
		"theme": {"floor": "sand", "wall": "sandstone"},
		"whole_board": true,
	},
	"hidra": {
		"star_turns": 100,
		"start_heading": Vector2i(0, 1),
		"layout": [
			"#####################",
			"##...............C..#",
			"####.............##.#",
			"####.............##.#",
			"####.............##.#",
			"#A##......J......##B#",
			"#.##.............####",
			"#.##.............####",
			"#.##.............####",
			"#................####",
			"#####################",
		],
		"boss": {"name": "La Hidra", "type": "hydra", "area": Rect2i(4, 1, 13, 9), "opens": "c",
			"hatches": [Vector2i(10, 0), Vector2i(6, 10), Vector2i(14, 10), Vector2i(3, 3), Vector2i(17, 6),
				Vector2i(5, 0), Vector2i(15, 0)],
			"burrows": [Vector2i(8, 0), Vector2i(17, 3), Vector2i(10, 10), Vector2i(3, 6)]},
		"collectible": Vector2i(2, 1),
		"checkpoints": [Vector2i(2, 9)],
		"theme": {"floor": "corrupted", "wall": "obsidian"},
		"whole_board": true,
	},
	# El exterior y el interior del último nivel, por separado: en la arena, la
	# entrada de El Origen hace de meta.
	"origen": Levels.ORIGIN_OUTSIDE,
	"primer_cubo": {
		"star_turns": 200,
		"start_heading": Vector2i(0, -1),
		"layout": [
			"#########################",
			"#.....................###",
			"#.....................###",
			"#.....................CB#",
			"#.....................###",
			"#.....................###",
			"#.....................###",
			"#.....................###",
			"#.....................###",
			"#.....................###",
			"#.....................###",
			"#.....................###",
			"#.....................###",
			"###########.#############",
			"###########A#############",
			"#########################",
		],
		"boss": {"name": "El Primer Cubo", "type": "first_cube", "area": Rect2i(1, 1, 21, 12), "opens": "c",
			"home": Vector2i(11, 5),
			"burrows": [Vector2i(5, 0), Vector2i(17, 0), Vector2i(0, 7), Vector2i(22, 9), Vector2i(5, 13),
				Vector2i(17, 13)]},
		"theme": {"floor": "metal", "wall": "obsidian"},
		"background": Color(0.07, 0.04, 0.12),
		"whole_board": true,
	},
	"origen_dentro": Levels.ORIGIN_INSIDE,
	# Sala de las plantas carnívoras (ver CarnivorousPlant): una sola, dos que
	# se cruzan y otra junto a la meta.
	"plantas": {
		"star_turns": 30,
		"start_heading": Vector2i(1, 0),
		"layout": [
			"#####################",
			"#A..#########.......#",
			"###.#.......#.......#",
			"###.#.......#...V...#",
			"###.#.......#.......#",
			"###.....V...........#",
			"#...#.......#.......#",
			"#.###.......####.####",
			"#.###.......#.......#",
			"#.###########.V.....#",
			"#.###########.......#",
			"#.###########.......#",
			"#.......#####.....V.#",
			"#############.......#",
			"#B..................#",
			"#####################",
		],
		"collectible": Vector2i(7, 12),
		"theme": {"floor": "grass_flowers", "wall": "mossy_stone"},
		"whole_board": false,
	},
	# Primer nivel con antorchas (ver Darkness y WallTorch). Enseña los hacheros sin
	# decir nada: el cubo rebota entre el bloque que tapa la llave y el hachero de
	# enfrente, y lo enciende solo mientras lo rompe.
	"antorchas": {
		"star_turns": 18,
		"start_heading": Vector2i(1, 0),
		"layout": [
			"#########W#############",
			"#A..a.........#########",
			"#########.###.#########",
			"#########.###Y#########",
			"#########3#W#.#######W#",
			"#B......#.#...#...a...#",
			"#.#####.#.#.###.###.#.#",
			"#.....#.#y#.#.....#...#",
			"###.###.###.###.#.#.#.#",
			"#...#.....#.....#.#.#.#",
			"#.###.###.#######.#.#.#",
			"#...#.......#.....#...#",
			"#.#.#######.#.#######.#",
			"#.........#...........#",
			"###########W#########W#",
		],
		"dark": {"ambient": 0.05},
		"collectible": Vector2i(13, 7),
		"theme": {"floor": "stone", "wall": "mossy_stone"},
		"background": Color(0.02, 0.02, 0.04),
		"sky_reflections": false,
		"whole_board": false,
	},
	# Sala de los espejos y los rayos fijos (ver LightBeam). Al cambiarla,
	# pasar python3 tools/mirror_solver.py.
	"espejos": {
		"star_turns": 14,
		"start_heading": Vector2i(0, -1),
		"layout": [
			"#######E###X####",
			"#...#..S...S####",
			"###.#.#.###.####",
			"#.........#.C.B#",
			"#.###.#.###.####",
			"#.....#.....####",
			"#.#####.#.######",
			"#.......#.#.####",
			"###.#.#.#.#.####",
			"#A....#.#...####",
			"################",
		],
		"light_opens": "c",
		"collectible": Vector2i(11, 7),
		"theme": {"floor": "stone", "wall": "crystal"},
		"whole_board": true,
	},
}


## Arena que pide REQUEST ("" si no hay que abrir ninguna).
static func requested() -> String:
	if not OS.is_debug_build() or not FileAccess.file_exists(REQUEST):
		return ""
	var arena := FileAccess.get_file_as_string(REQUEST).strip_edges()
	return arena if ARENAS.has(arena) else DEFAULT
