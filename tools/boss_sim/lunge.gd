extends Node
## Comprueba que la cornada de El Embestidor es justa (ver
## docs/jefe_embestidor.md): con el jefe y el cubo en todas las casillas, rumbos
## y momentos del paso en los que la daría, la deja avanzar sin girar (tiene que
## darle) y girando a cada lado REACT segundos después del aviso (al menos uno
## tiene que librarlo). No forma parte del juego. DAMAGE: golpes recibidos.
var DAMAGE := int(OS.get_environment("DAMAGE"))
var REACT := float(OS.get_environment("REACT"))
var g; var boss; var cases := []; var i := 0; var way := 0; var t := -1.0; var hit := false; var asked := false
var st := {"casos": 0, "fallan_recto": 0, "injustos": [], "un_solo_lado": 0, "aviso_min": 9.0, "aviso_max": 0.0}; var safe := 0; var plan := {}
func _ready():
	g = load("res://scenes/game.tscn").instantiate(); add_child(g); g._load_boss_arena()
	await g.cube.appeared
	boss = g.level.boss; boss.waves.set_process(false)
	for bx in range(4, 17):
		for by in range(1, 10):
			var b = Vector2i(bx, by)
			if not boss.in_territory(b) or g.level.has_column(b) or (bx + by) % 2: continue
			for x in range(bx - 3, bx + 4):
				for y in range(by - 3, by + 4):
					var p = Vector2i(x, y)
					if p == b or not boss.area.has_point(p) or not g.level.is_walkable(p): continue
					for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
						for w in [0.02, 0.15, 0.3]: cases.append([b, p, d, w])
	t = 0.0; place()
func place():
	var k = cases[i]; var c = g.cube
	if c._tween: c._tween.kill()
	c._rolling = false; c._clear_pending(); c.cell = k[1]; c.heading = k[2]; c.global_position = g.level.cell_to_world(k[1]); c._body.transform = Transform3D(Basis.IDENTITY, Vector3(0, .5, 0)); c._cooldown = k[3]
	boss.lives = boss.max_lives() - DAMAGE; boss.cell = k[0]; boss._moving = false; boss._from = k[0]; boss._to = k[0]; boss._place(Vector2(k[0])); boss._enter(ChargerBoss.State.STALK)
	boss._cooldown_left = 9.0; plan = boss._lunge_plan(); t = 0.0; hit = false; asked = false
	if not plan.is_empty(): boss._start_lunge(plan)
func _process(d):
	if t < 0.0: return
	g.cube._grace_left = 99.0; boss._regrow_left = 4.0
	while plan.is_empty():
		i += 1; way = 0; safe = 0
		if i >= cases.size(): print("RES ", st); get_tree().quit(); t = -1.0; return
		place()
	t += d
	var a = g.level.to_local(g.cube.get_trail_anchor())
	if boss.touches_cube(Vector2(a.x, a.z)): hit = true
	if way > 0 and not asked and t >= REACT:
		# Gira donde decide entrar en la casilla marcada (o rebotar hacia ella).
		var p = g.cube.roll_target(); var n = p + g.cube.heading
		if n == plan["cell"] or (not g.level.is_walkable(n) and p - g.cube.heading == plan["cell"]): asked = true; g.cube.request_turn(1 if way == 1 else -1)
	if t > plan["warn"] + 0.6:
		if way == 0:
			st.casos += 1; st.aviso_min = minf(st.aviso_min, plan["warn"]); st.aviso_max = maxf(st.aviso_max, plan["warn"])
			if not hit: st.fallan_recto += 1
		elif not hit: safe += 1
		way += 1
		if way == 3:
			if safe == 0 and st.injustos.size() < 10: st.injustos.append(cases[i])
			if safe == 1: st.un_solo_lado += 1
			way = 0; safe = 0; i += 1
			if i >= cases.size(): print("RES ", st); get_tree().quit(); t = -1.0; return
		place()
