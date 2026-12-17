extends Node
## Prueba de la sala de espejos en el juego real (ver tools/mirror_solver.py).
## MOVES: giros (0, 1 o -1) separados por comas, uno por vuelco; al acabarse,
## al azar con SEED. SECS: duración. SHOTS=1: capturas en .godot/shots.
## Escribe cada decisión para compararla con el modelo:
##   RES casilla rumbo giro espejos encendido   y   RES muere | RES meta
var g; var t := 0.0; var moves := []; var i := 0; var shots := OS.get_environment("SHOTS") != ""; var shot_n := 0; var last_shot := 0.0

func _ready():
	seed(int(OS.get_environment("SEED")))
	if OS.get_environment("MOVES") != "":
		moves = Array(OS.get_environment("MOVES").split(",")).map(func(m): return int(m))
	g = load("res://scenes/game.tscn").instantiate(); add_child(g)
	g._load_boss_arena("espejos")
	g.cube.died.connect(func(_c): print("RES muere"))
	g.cube.reached_goal.connect(func():
		print("RES meta %.1f" % t); await get_tree().create_timer(1.0).timeout; get_tree().quit())

func _process(delta):
	t += delta
	if t > float(OS.get_environment("SECS")): get_tree().quit()
	if shots and t - last_shot > 1.0 and not g.level.is_revealing():
		last_shot = t; shot_n += 1
		get_viewport().get_texture().get_image().save_png("res://.godot/shots/espejos_%02d.png" % shot_n)
	var c = g.cube
	# Justo antes de que el cubo decida (ver RollingCube._process).
	if not c.is_alive() or c.is_appearing() or c._rolling or c.is_finished or c._waiting or c._cooldown > 0.0: return
	var move: int = moves[i] if i < moves.size() else [0, 0, 0, 1, -1].pick_random()
	if c.cell == g.level.start_cell and c.heading == g.level.start_heading: move = 0
	i += 1
	c._pending_turn = move
	var bits := ""
	for m in g.level._light_mirrors.values(): bits += "Z" if m.slash else "S"
	print("RES %d,%d %d,%d %d %s %d" % [c.cell.x, c.cell.y, c.heading.x, c.heading.y, move, bits, int(g.level._receivers.values()[0].lit)])
