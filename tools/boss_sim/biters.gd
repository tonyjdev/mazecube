extends Node
## Pruebas de los que muerden (ver Biter): la sala de las plantas carnívoras y
## La Hidra (ver docs/jefe_hidra.md). No forma parte del juego. Un jugador
## automático que solo gira. ARENA ("plantas", "hidra" o "nivel": las plantas
## del nivel LEVEL, sin los demás enemigos, SECS segundos junto a cada una),
## REACT (segundos que
## tarda en ver cada aviso), ERR (probabilidad de no atender en cada casilla),
## SECS, SEED, BLIND=1 (no esquiva: se ve si los mordiscos aciertan a quien no
## gira), HUNT=1 (va a por las cabezas clavadas), DAMAGE (golpes ya dados),
## LEVEL=1 (La Hidra, en el nivel 175: guarda progreso, hay que hacer antes una
## copia de progress.cfg) y SHOTS=1 (capturas en .godot/shots; necesita ventana).
## malos = mordiscos en una casilla que no toca, y justos = los que un fotograma
## después del aviso ya no se podían esquivar con 0,45 s de reacción. malos
## debe ser 0. victorias = [segundos, muertes, giros]; a_la_vez = segundos con
## 1, 2, 3... avisos a la vez.
var arena := OS.get_environment("ARENA")
var react := float(OS.get_environment("REACT"))
var err := float(OS.get_environment("ERR"))
var hurt := int(OS.get_environment("DAMAGE"))
var blind := OS.get_environment("BLIND") != ""
var hunt := OS.get_environment("HUNT") != ""
var shots := OS.get_environment("SHOTS") != ""
var g; var t := 0.0; var t0 := 0.0; var deaths := 0; var states := {}; var seen := {}; var goal := Vector2i.ZERO; var goal_left := 0.0
var next_plan := 0.0; var decided := []; var skip := false; var known := {}; var won := false
var st := {"mordiscos": 0, "a_la_vez": {}, "muertes": {}, "golpes": 0, "cabezas": 0, "aperturas": 0, "t_golpe": [], "falladas": 0, "malos": 0, "justos": 0, "perseguidores": 0, "metas": 0, "victorias": []}
var last_hit := 0.0

func _ready():
	seed(int(OS.get_environment("SEED")))
	GameState.current_level = int(OS.get_environment("LEVEL")) - 1 if arena == "nivel" else 174
	g = load("res://scenes/game.tscn").instantiate(); add_child(g)
	if OS.get_environment("LEVEL") == "": g._load_boss_arena(arena)
	g.cube.appeared.connect(func(): shot("INICIO", 0.6))
	g.cube.died.connect(func(_c):
		deaths += 1
		var why = "PERSEGUIDOR" if arena == "hidra" else "CAÍDA" if g.cube._falling else "?"
		for p in biters():
			# La Hidra ya las ha mandado recogerse.
			if p.state == Biter.State.BITE or p.state == Biter.State.RETRACT and p._state_left > 0.55 \
					and Vector2(p._target).distance_to(p.cube_position()) < 1.0: why = "MORDISCO"
		st.muertes[why] = st.muertes.get(why, 0) + 1)
	g.level.enemy_destroyed.connect(func(_e): st.golpes += 1; shot("ROTA", 0.15))
	g.level.boss_hit.connect(func(l):
		st.golpes += 1; st.t_golpe.append(int(t - last_hit)); last_hit = t; shot("NUCLEO", 0.12); shot("NUCLEOB", 0.35)
		if l == 0: won = true; st.victorias.append([int(t - t0), deaths, g._run_turns]))
	g.cube.reached_goal.connect(func():
		st.metas += 1
		if arena == "hidra":
			await get_tree().create_timer(4).timeout
			won = false; t0 = t; last_hit = t; deaths = 0; g._restart())

## ARENA=nivel: deja el cubo en una casilla al alcance de la planta que toca.
var turn_left := 0.0; var plant_index := -1; var near := []; var by_plant := []; var plants := []
func next_plant():
	for e in g.level._enemies: if not e is Biter: e.queue_free()
	g.level._enemies.assign(biters()); g.level._spawners.clear()
	if plants.is_empty(): plants = biters()
	# Solo cuentan las plantas.
	g.level._spikes.clear(); g.level._cannons.clear(); g.level._mortars.clear()
	plant_index += 1; turn_left = float(OS.get_environment("SECS"))
	if plant_index >= plants.size():
		print("RES nivel %s react=%.2f mordiscos por planta %s muertes %s malos %d justos %d" % [OS.get_environment("LEVEL"), react, by_plant, st.muertes, st.malos, st.justos])
		get_tree().quit(); return
	by_plant.append(0)
	if not is_instance_valid(plants[plant_index]): turn_left = 0.0; return
	near = plants[plant_index]._reach.keys().filter(func(c): return g.level.is_walkable(c) and c != g.level.goal_cell)
	put_cube()

func put_cube():
	var c = g.cube
	for k in 200:
		c.cell = near[randi() % near.size()]; c.heading = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT][randi() % 4]
		if g.level.is_walkable(c.cell + c.heading) and not g.level.is_void(c.cell + c.heading): break
	if c._tween and c._tween.is_valid(): c._tween.kill()
	c._rolling = false; c._clear_pending(); c._cooldown = 0.3; c._grace_left = 0.0; decided = []; next_plan = 0.0
	c.global_position = g.level.cell_to_world(c.cell); goal = c.cell
	for p in biters(): p.state = Biter.State.REST; p._state_left = 1.0

func biters(): return g.level._enemies.filter(func(e): return e is Biter)

func shot(k, delay := 0.0):
	if not shots or seen.has(k): return
	seen[k] = true
	if delay > 0: await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/shots/%s_%s.png" % [arena, k])

func _process(d):
	t += d
	var boss = g.level.boss
	if boss:
		if boss.damage() < hurt: boss.lives = boss.max_lives() - hurt
		shot("DORMIDA", 3.0)
		if boss.state == HydraBoss.State.OPEN: shot("ABIERTA", 0.5)
		for m in boss.waves.minions:
			if not known.has(m.get_instance_id()): known[m.get_instance_id()] = true; st.perseguidores += 1
		if states.get(boss, 0) != boss.state:
			states[boss] = boss.state
			if boss.state == HydraBoss.State.OPEN: st.aperturas += 1
		st.max_perseguidores = maxi(st.get("max_perseguidores", 0), boss.waves.minions.size())
	if arena == "nivel" and g.cube.is_alive() and not g.cube.is_appearing() and not g.cube._waiting:
		turn_left -= d
		if plant_index < 0 or turn_left <= 0.0: next_plant()
		elif not near.is_empty() and Vector2(g.cube.cell).distance_to(Vector2(near[0])) > 12: put_cube()
	var biting = 0
	for p in biters():
		if p is HydraHead:
			if p.get_meta("out", false) and not p.awake: st.cabezas += 1
			p.set_meta("out", p.awake)
		if not p.is_appearing() and p.board_position().distance_to(Vector2(g.cube.cell)) < 3: shot("ATENTA", 0.2)
		if p.state == Biter.State.WARN: biting += 1
		if states.get(p, 0) != p.state:
			match p.state:
				Biter.State.WARN:
					if arena == "nivel" and plant_index >= 0: by_plant[mini(plant_index, by_plant.size() - 1)] += 1
					st.mordiscos += 1; shot("AVISO%d" % hurt, 0.4); shot("AVISOB%d" % hurt, 0.9); shot("LANZA%d" % hurt, 1.25)
					if not p._can_dodge(p._target, p._state_left): st.justos += 1
					if boss and not boss.in_territory(p._target) or p is CarnivorousPlant and not p._reach.has(p._target): st.malos += 1
				Biter.State.STUCK: shot("CLAVADA%d" % hurt, 0.4)
				Biter.State.RETRACT:
					if states.get(p, 0) == Biter.State.STUCK and p.awake if p is HydraHead else false: st.falladas += 1
			states[p] = p.state
	if biting > 0: st.a_la_vez[biting] = snappedf(st.a_la_vez.get(biting, 0.0) + d, 0.01)
	if biting >= 2: shot("VARIAS%d" % hurt, 0.3)
	var c = g.cube
	if arena == "nivel":
		for p in biters():
			if p.state == Biter.State.STUCK: p._state_left = minf(p._state_left, 0.3)
	if c.is_alive() and not c.is_finished and not c.is_appearing() and not c._waiting and t >= next_plan:
		next_plan = t + 0.1
		var key = [c.roll_target(), c.heading]
		if key != decided: decided = key; skip = randf() < err
		if not skip:
			c.cancel_turn()
			var a = plan(c)
			if a != 0: c.request_turn(a)
	if arena != "nivel" and t >= float(OS.get_environment("SECS")):
		print("RES react=%.2f %s" % [react, st]); get_tree().quit()

## [casilla, rumbo, golpea una cabeza]; vacío si no se puede o muere.
func step(p, h, a, time, strikes):
	var lv = g.level
	if a != 0:
		h = RollingCube.turned(h, a)
		if not lv.is_walkable(p + h) and not lv.stunned_enemy_at(p + h): return []
	var hit = false
	if not lv.is_walkable(p + h):
		var target = lv.stunned_enemy_at(p + h)
		hit = target != null and time < target._state_left - 0.05; h = -h
	var q = p + h if lv.is_walkable(p + h) else p
	if q == lv.goal_cell and arena != "hidra": return []
	for s in strikes:
		var target = Vector2i(int(s.x), int(s.y))
		if (q == target or p == target) and time < s.z + 0.45 and time + 0.45 > s.z: return []
	if lv.is_void(q if q != p else p + h) or lv.is_void(p + h): return []
	if lv.boss:
		for m in lv.boss.waves.minions:
			if m.lethal and m.board_position().distance_to(Vector2(q)) < 1.7 - minf(time * 0.3, 0.8): return []
	return [q, h, hit]

func plan(c):
	var strikes = []; var lv = g.level
	if not blind:
		for p in biters():
			if p.state == Biter.State.WARN and p._state_left < p._warn_total - react: strikes.append(p.pending_strike())
			elif p.state == Biter.State.BITE: strikes.append(Vector3(p._target.x, p._target.y, 0))
	if arena == "hidra":
		if lv.boss and lv.boss.area.has_point(c.cell):
			if c.cell == goal or goal_left < t or not lv.boss.in_territory(goal):
				goal_left = t + 4.0
				goal = lv.boss.area.position + Vector2i(randi() % lv.boss.area.size.x, randi() % lv.boss.area.size.y)
		elif lv.boss: goal = lv.boss.area.position + Vector2i(1, 8)
		else: goal = lv.goal_cell
	elif c.cell == goal or goal_left < t:
		var cells = near if arena == "nivel" and near else lv._walkable.keys(); goal_left = t + (5.0 if arena == "nivel" else 15.0)
		goal = cells[randi() % cells.size()]
	var q = [[c.roll_target(), c.heading, 0, 0]]; var vis = {}; var deep = -1; var best = 0; var found = 99; var wait = c.time_to_next_step()
	while not q.is_empty():
		var n = q.pop_front()
		if n[3] > 70: break
		if found < 99 and n[3] > 6: return found
		for a in [0, 1, -1]:
			var r = step(n[0], n[1], a, wait + 0.4 * n[3], strikes)
			if r.is_empty(): continue
			var first = n[2] if n[3] > 0 else a
			if r[2] and hunt and n[3] < 12: return first
			if r[0] == goal and n[3] >= (0 if not lv.boss and arena == "hidra" else 5) and found == 99: found = first
			var key = [r[0], r[1], mini(n[3] + 1, 8)]
			if not vis.has(key): vis[key] = true; q.append([r[0], r[1], first, n[3] + 1])
			if n[3] > deep: deep = n[3]; best = first
	return found if found < 99 else best
