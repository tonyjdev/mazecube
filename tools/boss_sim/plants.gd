extends Node
## Pruebas de las plantas carnívoras (ver CarnivorousPlant). No forma parte del
## juego. Un jugador automático da vueltas por la arena "plantas" solo girando.
## REACT (segundos que tarda en ver cada aviso), SECS, SEED, BLIND=1 (no
## esquiva: se ve si los mordiscos aciertan a quien no gira), HUNT=1 (va a por
## las cabezas clavadas) y SHOTS=1 (capturas en .godot/shots; necesita ventana).
## malos (mordiscos que no se podían esquivar o fuera de su alcance) debe ser 0.
var react := float(OS.get_environment("REACT"))
var blind := OS.get_environment("BLIND") != ""
var hunt := OS.get_environment("HUNT") != ""
var shots := OS.get_environment("SHOTS") != ""
var g; var t := 0.0; var states := {}; var seen := {}; var goal := Vector2i.ZERO; var goal_left := 0.0; var next_plan := 0.0
var st := {"mordiscos": 0, "dos_a_la_vez": 0, "aciertos": 0, "destruidas": 0, "muertes": 0, "malos": 0, "metas": 0}

func _ready():
	seed(int(OS.get_environment("SEED")))
	g = load("res://scenes/game.tscn").instantiate(); add_child(g)
	g._load_boss_arena("plantas")
	g.cube.died.connect(func(_c):
		st.muertes += 1
		for p in plants():
			if p.state == CarnivorousPlant.State.BITE: st.aciertos += 1)
	g.level.enemy_destroyed.connect(func(_e): st.destruidas += 1; shot("ROTA", 0.15))
	g.cube.reached_goal.connect(func(): st.metas += 1)

func plants(): return g.level._enemies.filter(func(e): return e is CarnivorousPlant)

func shot(k, delay := 0.0):
	if not shots or seen.has(k): return
	seen[k] = true
	if delay > 0: await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/shots/planta_%s.png" % k)

func _process(d):
	t += d
	var biting = 0
	for p in plants():
		if not p.is_appearing() and p.board_position().distance_to(Vector2(g.cube.cell)) < 3: shot("ATENTA", 0.2)
		if p.state == CarnivorousPlant.State.WARN: biting += 1
		if states.get(p, 0) != p.state:
			states[p] = p.state
			match p.state:
				CarnivorousPlant.State.WARN:
					st.mordiscos += 1; shot("AVISO", 0.7); shot("LANZA", 1.25)
					if not p._reach.has(p._target) or not p._can_dodge(p._target, p._state_left): st.malos += 1
				CarnivorousPlant.State.STUCK: shot("CLAVADA", 0.4)
	if biting > 1: st.dos_a_la_vez += d
	var c = g.cube
	if c.is_alive() and not c.is_finished and not c.is_appearing() and not c._waiting and t >= next_plan:
		next_plan = t + 0.1; c.cancel_turn()
		var a = plan(c)
		if a != 0: c.request_turn(a)
	if t >= float(OS.get_environment("SECS")):
		st.dos_a_la_vez = snappedf(st.dos_a_la_vez, 0.1)
		print("RES react=%.2f %s" % [react, st]); get_tree().quit()

## [casilla, rumbo, golpea una cabeza]; vacío si no se puede o muere.
func step(p, h, a, time, strikes):
	var lv = g.level
	if a != 0:
		h = RollingCube.turned(h, a)
		if not lv.is_walkable(p + h) and not lv.stunned_enemy_at(p + h): return []
	var hit = false
	if not lv.is_walkable(p + h):
		hit = lv.stunned_enemy_at(p + h) != null; h = -h
	var q = p + h if lv.is_walkable(p + h) else p
	if q == lv.goal_cell: return []
	for s in strikes:
		var target = Vector2i(int(s.x), int(s.y))
		if (q == target or p == target) and time < s.z + 0.45 and time + 0.45 > s.z: return []
	return [q, h, hit]

func plan(c):
	var strikes = []
	if not blind:
		for p in plants():
			if p.state == CarnivorousPlant.State.WARN and p._state_left < CarnivorousPlant.WARN_TIME - react: strikes.append(p.pending_strike())
			elif p.state == CarnivorousPlant.State.BITE: strikes.append(Vector3(p._target.x, p._target.y, 0))
	if c.cell == goal or goal_left < t:
		var cells = g.level._walkable.keys(); goal_left = t + 15.0
		goal = cells[randi() % cells.size()]
	var q = [[c.roll_target(), c.heading, 0, 0]]; var vis = {}; var deep = -1; var best = 0; var wait = c.time_to_next_step()
	while not q.is_empty():
		var n = q.pop_front()
		if n[3] > 70: break
		for a in [0, 1, -1]:
			var r = step(n[0], n[1], a, wait + 0.4 * n[3], strikes)
			if r.is_empty(): continue
			var first = n[2] if n[3] > 0 else a
			if r[2] and hunt and n[3] < 6 or r[0] == goal and n[3] >= 5: return first
			var key = [r[0], r[1], mini(n[3] + 1, 6)]
			if not vis.has(key): vis[key] = true; q.append([r[0], r[1], first, n[3] + 1])
			if n[3] > deep: deep = n[3]; best = first
	return best
