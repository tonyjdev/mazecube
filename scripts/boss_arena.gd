class_name BossArena
extends RefCounted
## Arena de pruebas de El Embestidor (ver docs/jefe_embestidor.md). No está en
## Levels.LIST: solo se abre en builds de depuración, con F9 durante cualquier
## nivel (F9 otra vez vuelve a él) o al entrar en un nivel si existe
## user://boss_arena.txt (para el móvil; ver Benchmark para cómo crearlo):
##   adb shell "run-as com.tonyjdev.mazecube touch files/boss_arena.txt"
##
## Se puede completar, pero no da recompensa ni toca el progreso guardado (ver
## Game._on_reached_goal).

const REQUEST := "user://boss_arena.txt"
const STAR_TURNS := 100
const DATA := {
	"name": "El Embestidor",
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
	"boss": {"area": Rect2i(4, 1, 13, 9), "opens": "c",
		"burrows": [Vector2i(8, 0), Vector2i(17, 5), Vector2i(12, 10), Vector2i(3, 5)]},
	"collectible": Vector2i(2, 1),
	"checkpoints": [Vector2i(2, 9)],
	"theme": {"floor": "grass_flowers", "wall": "stone_bricks"},
	"whole_board": true,
}


static func requested() -> bool:
	return OS.is_debug_build() and FileAccess.file_exists(REQUEST)
