extends Node
## Pruebas de El Origen (ver docs/jefe_origen.md). No forma parte del juego. Un
## jugador automático que va a por las torres girando y, con STOMP=1, usa el
## pisotón si tiene un enemigo cerca. REACT (segundos que tarda en ver cada
## aviso), ERR (probabilidad de no atender en cada casilla), SECS, SEED, DAMAGE
## (torres ya rotas) y SHOTS=1 (capturas en .godot/shots; necesita ventana).
## malos = rayos fuera de sitio o enemigos en un muro; justos = rayos que un
## fotograma después del aviso ya no se podían esquivar. malos debe ser 0.
## descargas = las que lanzan las torres; las suyas también cuentan en malos y
## justos. victorias = [segundos, muertes, giros]. Con LEVEL=1 juega el nivel 200: al
## entrar en El Origen sigue interior.gd con la misma partida.
var react := float(OS.get_environment("REACT")); var err := float(OS.get_environment("ERR"))
var hurt := int(OS.get_environment("DAMAGE")); var use_stomp := OS.get_environment("STOMP") != "0"
var shots := OS.get_environment("SHOTS") != ""
var g; var t := 0.0; var t0 := 0.0; var deaths := 0; var seen := {}; var known := {}; var last := -1
var next_plan := 0.0; var decided := []; var skip := false; var pre := false
var arcs := {}; var arc_hit := false
var st := {"rayos": 0, "descargas": 0, "cortadas": 0, "enemigos": {}, "max_a_la_vez": 0, "muertes": {}, "destruidos": 0, "pisotones": 0, "t_torre": [], "malos": 0, "justos": 0, "entradas": 0, "acoples": [], "victorias": []}
var last_tower := 0.0; var whole := OS.get_environment("LEVEL") != ""

func _ready():
	seed(int(OS.get_environment("SEED")))
	GameState.current_level = 199
	g = load("res://scenes/game.tscn").instantiate(); add_child(g)
	if not whole: g._load_boss_arena("origen")
	g.cube.fell.connect(func(_c): deaths += 1; st.muertes["CAIDA"] = st.muertes.get("CAIDA", 0) + 1)
	g.cube.strength_recharge_time = 2.0
	g.cube.died.connect(func(_c):
		deaths += 1
		var b = g.level.boss; var why = "RAYO" if striking else "DESCARGA" if arc_hit else "?"
		if why == "?" and b:
			var best = 2.0
			for m in near_minions:
				if m[1] < best: best = m[1]; why = m[0]
		st.muertes[why] = st.muertes.get(why, 0) + 1)
	g.cube.appeared.connect(func(): shot("INICIO", 0.3); shot("CAMINO", 2.5); shot("CAMINO2", 6.0); shot("CAMINO3", 10.0))
	g.level.enemy_destroyed.connect(func(_e): st.destruidos += 1)
	g.level.boss_hit.connect(func(l):
		if pre: return
		st.t_torre.append(int(t - last_tower)); last_tower = t; shot("GOLPE%d" % l, 0.9)
		if l == 0:
			st.victorias.append([int(t - t0), deaths, g._run_turns]); shot("CAE", 1.2); shot("CAE2", 2.2); shot("CAIDO", 3.2); shot("VUELVE", 5.0))
	g.cube.reached_goal.connect(func():
		st.entradas += 1
		if whole:
			print("RES exterior: %d s, %d muertes, %d giros, cubito %s, %s" % [t, g._run_deaths, g._run_turns, g._run_collected, st])
			set_process(false)
			while not g._inside: await get_tree().process_frame
			var next = load("res://tools/boss_sim/interior.gd").new(); next.g = g; add_child(next)
			return
		await get_tree().create_timer(4).timeout
		t0 = t; last_tower = t; deaths = 0; pre = false; g._restart())

func shot(k, delay := 0.0):
	if not shots or seen.has(k): return
	seen[k] = true
	if delay > 0: await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/shots/origen_%s.png" % k)

var near_minions := []; var striking := false; var fallen := -1; var dock_at := 0.0
func _process(d):
	t += d
	var boss = g.level.boss; var c = g.cube
	if boss:
		if boss.damage() < hurt and not g.level._revealing and not c.is_appearing() and not c._waiting:
			pre = true
			while boss.damage() < hurt:
				boss.towers[0].hits = 1; boss.towers[0]._shield_left = 0.0; boss.towers[0].take_hit()
			pre = false
		arc_hit = false
		for w in boss.towers:
			if w.touches_cube(boss.cube_position()): arc_hit = true
			if w._arc != arcs.get(w, 0):
				if w._arc == OriginTower.Arc.WARN:
					st.descargas += 1; shot("DESCARGA_AVISO%d" % boss.damage(), 0.9)
					if not w._can_dodge_all(w.pending_strikes()): st.justos += 1
					for k in w._arc_cells:
						if not boss.in_territory(k) or not g.level.is_terrain_walkable(k): st.malos += 1
				elif w._arc == OriginTower.Arc.STRIKE: shot("DESCARGA%d" % boss.damage(), 0.12)
				elif arcs.get(w, 0) == OriginTower.Arc.WARN: st.cortadas += 1
				arcs[w] = w._arc
		near_minions = []; striking = boss.state == OriginBoss.State.STRIKE and Vector2(boss._target).distance_to(boss.cube_position()) < 1.1
		for m in boss.minions:
			if not is_instance_valid(m) or m.level == null: continue
			var kind = "centinela" if m is OriginSentinel else "ariete" if m is OriginRam else "fragmento"
			near_minions.append([kind, m.board_position().distance_to(boss.cube_position())])
			if not known.has(m.get_instance_id()): known[m.get_instance_id()] = true; st.enemigos[kind] = st.enemigos.get(kind, 0) + 1
			if not g.level.is_terrain_walkable(m.cell) or not boss.in_territory(m.cell): st.malos += 1
			if m is OriginRam and m.state == OriginRam.State.WARN: shot("ARIETE", 0.4)
		st.max_a_la_vez = maxi(st.max_a_la_vez, near_minions.size())
		if boss.state != last:
			last = boss.state
			if last == OriginBoss.State.WARN:
				st.rayos += 1; shot("AVISO%d" % boss.damage(), 1.0)
				if not boss.in_territory(boss._target) or not g.level.is_terrain_walkable(boss._target): st.malos += 1
				if not boss._can_dodge(boss._target, boss._state_left): st.justos += 1
			elif last == OriginBoss.State.STRIKE: shot("RAYO%d" % boss.damage(), 0.2)
			elif last == OriginBoss.State.DROP: shot("SUELTA%d" % boss.damage(), 0.5); shot("SUELTAB%d" % boss.damage(), 1.6)
			elif last == OriginBoss.State.FOLLOW: shot("SIGUE%d" % boss.damage(), 1.0)
	if c.is_alive() and not c.is_finished and not c.is_appearing() and not c._waiting and t >= next_plan:
		next_plan = t + 0.1
		var key = [c.roll_target(), c.heading]
		if key != decided: decided = key; skip = randf() < err
		if not skip:
			if use_stomp and boss and c._strength >= 1.0:
				for m in boss.minions:
					if is_instance_valid(m) and m.level and m.can_hurt() and m.board_position().distance_to(boss.cube_position()) < 2.6:
						st.pisotones += 1; c.request_stomp(); break
			c.cancel_turn()
			var a = plan(c)
			if a != 0: c.request_turn(a)
	for o in g.level.get_children():
		if o is OriginBoss and o.state != fallen:
			fallen = o.state
			if fallen == OriginBoss.State.DOCK: dock_at = t; shot("ACOPLE1", 1.6); shot("ACOPLE2", 3.0)
			elif fallen == OriginBoss.State.LOCK: shot("ACOPLE3", 0.5)
			elif fallen == OriginBoss.State.OPEN: st.acoples.append(snappedf(t - dock_at, 0.1)); shot("ABIERTA", 0.8)
		if o is OriginBoss and g.level.bars_closed(Vector2i(18, 5)) == (o.state == OriginBoss.State.OPEN): st.malos += 1
		if o is OriginBoss and g.level.rumbling != (o.state in [OriginBoss.State.DOCK, OriginBoss.State.LOCK]): st.malos += 1
	if t >= float(OS.get_environment("SECS")):
		print("RES react=%.2f %s" % [react, st]); get_tree().quit()

## [casilla, rumbo, golpea una torre]; vacío si no se puede o muere.
func step(p, h, a, time, strikes, foes):
	var lv = g.level
	if a != 0:
		h = RollingCube.turned(h, a)
		if not lv.is_walkable(p + h) and not lv.stunned_enemy_at(p + h): return []
	if lv.is_void(p + h): return []
	var hit = false
	if not lv.is_walkable(p + h): hit = lv.stunned_enemy_at(p + h) is OriginTower; h = -h
	var q = p + h if lv.is_walkable(p + h) else p
	for s in strikes:
		var target = Vector2i(int(s.x), int(s.y))
		if (q == target or p == target) and time < s.z + 0.5 and time + 0.45 > s.z: return []
	if time < 2.5:
		for f in foes:
			if f[0].distance_to(Vector2(q)) < f[1] - minf(time * 0.3, 0.8): return []
			if f[2] != Vector2i.ZERO:
				var away = Vector2(q) - f[0]
				if absf(away.dot(Vector2(f[2].y, f[2].x))) < 0.6 and away.dot(Vector2(f[2])) > 0: return []
	return [q, h, hit]

func plan(c):
	var lv = g.level; var boss = lv.boss; var strikes = []; var foes = []
	if boss:
		if boss.state == OriginBoss.State.STRIKE or boss.state == OriginBoss.State.WARN and boss._state_left < boss._warn_total - react:
			strikes.append(boss.pending_strike())
		for w in boss.towers:
			if w._arc == OriginTower.Arc.STRIKE or w._arc == OriginTower.Arc.WARN and w._arc_left < w._arc_total - react: strikes.append_array(w.pending_strikes())
		for m in boss.minions:
			if is_instance_valid(m) and m.level and m.lethal:
				var lane = m.heading if m is OriginRam and (m.state == OriginRam.State.CHARGE or m.state == OriginRam.State.WARN and m._state_left < 0.9 - react) else Vector2i.ZERO
				foes.append([m.board_position(), 1.7, lane])
	var q = [[c.roll_target(), c.heading, 0, 0]]; var head = 0; var vis = {}; var deep = -1; var best = 0; var wait = c.time_to_next_step()
	while head < q.size():
		var n = q[head]; head += 1
		for a in [0, 1, -1]:
			var r = step(n[0], n[1], a, wait + 0.4 * n[3], strikes, foes)
			if r.is_empty(): continue
			var first = n[2] if n[3] > 0 else a
			if r[2] or not boss and (r[0] == lv.goal_cell or lv.bars_closed(Vector2i(18, 5)) and r[0].distance_to(Vector2i(18, 7)) < 1.5): return first
			var key = [r[0], r[1], mini(n[3] + 1, 7)]
			if not vis.has(key): vis[key] = true; q.append([r[0], r[1], first, n[3] + 1])
			if n[3] > deep: deep = n[3]; best = first
	return best
