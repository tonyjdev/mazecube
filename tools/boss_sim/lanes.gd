extends Node
## Busca atascos del jefe (ver docs/jefe_embestidor_continuar.md): pone al cubo
## en cada tramo recto de la arena, con distintas columnas en pie y sin girar
## nunca, y mide cuánto tarda en avisar
## (de que embiste o da una cornada). Fallo = más de 30 s. No forma parte
## del juego. DAMAGE (variable de entorno): golpes que ya ha recibido.
## TR=1 traza cada 0,4 s.
var DAMAGE := int(OS.get_environment("DAMAGE"))
var g; var cases := []; var i := -1; var t := 0.0; var worst := 0.0; var fails := []; var boss; var times := []
const COLS = [Vector2i(6,3), Vector2i(14,4), Vector2i(6,6), Vector2i(14,7)]
func _ready():
	g = load("res://scenes/game.tscn").instantiate(); add_child(g); g._load_boss_arena()
	await g.cube.appeared
	boss = g.level._enemies[0]; boss.waves.set_process(false)
	var sets = [COLS, [COLS[0]], [COLS[1]], [COLS[2]], [COLS[3]], [COLS[0], COLS[1]], [COLS[2], COLS[3]], [COLS[0], COLS[3]], [COLS[1], COLS[2]], []]
	for cs in sets:
		for d in [Vector2i.RIGHT, Vector2i.DOWN]:
			for x in range(4, 17):
				for y in range(1, 10):
					var p = Vector2i(x, y); var q = p - d
					if cs.has(p): continue
					if cs.has(q) or not boss.area.has_point(q):
						if d == Vector2i.RIGHT and (y == 1 or y == 9): pass
						cases.append([cs, p, d])
	next()
func next():
	i += 1; t = 0.0
	if i >= cases.size(): return
	var k = cases[i]; var lv = g.level
	for c in COLS:
		if k[0].has(c) and not lv._columns.has(c): lv._walkable.erase(c); lv._broken_columns.erase(c); lv._add_column(c)
		if not k[0].has(c) and lv._columns.has(c): lv.break_column(c, Vector2i.ZERO)
	var c = g.cube
	if c._tween: c._tween.kill()
	c._rolling = false; c._clear_pending(); c.cell = k[1]; c.heading = k[2]; c.global_position = lv.cell_to_world(k[1]); c._body.transform = Transform3D(Basis.IDENTITY, Vector3(0, .5, 0)); c._cooldown = 0.1
	boss.lives = ChargerBoss.MAX_LIVES - DAMAGE
	var b = boss.cell
	if lv._columns.has(b) : boss.cell = boss._home; b = boss.cell
	boss._moving = false; boss._from = b; boss._to = b; boss._place(Vector2(b)); boss._enter(ChargerBoss.State.STALK); boss._cooldown_left = 1.0
func _process(d):
	if i < 0: return
	if i >= cases.size():
		times.sort()
		print("RES casos=%d fallos=%d mediana=%.1f peor=%.1f %s" % [cases.size(), fails.size(), times[times.size() / 2], times[-1], fails.slice(0, 12)]); get_tree().quit(); return
	t += d; g.cube._grace_left = 99.0; boss._regrow_left = 4.0
	if OS.get_environment("TR") != "" and int(t * 2.5) != int((t - d) * 2.5): print("TR caso %d %.1f cubo %s %s jefe %s cd=%.1f" % [i, t, g.cube.cell, g.cube.heading, boss.cell, boss._cooldown_left])
	if boss.state in [2, 8]: times.append(t); boss._enter(ChargerBoss.State.STALK); next()
	elif t > 30.0: fails.append([cases[i][0].size(), cases[i][1], cases[i][2], boss.cell]); next()
