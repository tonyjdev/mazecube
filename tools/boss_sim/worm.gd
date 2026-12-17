extends Node
## Pruebas de El Gusano de arena (ver docs/jefe_gusano.md). No forma parte del
## juego. Variables de entorno:
## MODE=dodge: desde cada casilla y rumbo, un salto sin girar (tiene que dar) y
##   girando una vez, en cada paso posible desde REACT segundos después del
##   aviso (alguno tiene que salvarse).
## Sin MODE: un jugador automático que solo gira. REACT (segundos que tarda en
##   ver cada aviso y cada cola), SECS, SEED, ERR (probabilidad de no atender
##   en cada casilla), PLAN=1 (va a por la cola desde el aviso, sin esperar a
##   verla; si no, hasta que está fuera solo esquiva), DAMAGE (golpes ya dados), LEVEL=1 (en el nivel 75 en
##   lugar de la arena: guarda progreso, hay que hacer antes una copia de
##   progress.cfg) y SHOTS=1 (capturas en
##   .godot/shots; necesita ventana).
## victorias = [segundos, muertes, giros]; salen = perseguidores que han salido
## según los golpes recibidos; con_perseguidores = parte del combate con alguno
## persiguiendo; malos debe ser 0.
var react := float(OS.get_environment("REACT"))
var err := float(OS.get_environment("ERR"))
var hurt := int(OS.get_environment("DAMAGE"))
var dodge := OS.get_environment("MODE") == "dodge"
var ahead_plan := OS.get_environment("PLAN") != ""
var shots := OS.get_environment("SHOTS") != ""
var g; var boss; var t := 0.0; var t0 := 0.0; var last := -1; var since := 0.0; var deaths := 0; var won := false; var fell := false
var warn_at := 0.0; var land_at := 0.0; var decided := []; var skip := false; var next_plan := 0.0; var seen := {}; var calm := 0.0
var st := {"saltos": 0, "golpes": 0, "t_golpe": [], "muertes": {}, "victorias": [], "metas": 0, "malos": 0, "max_espera": 0.0, "max_hoyos": 0, "tandas": 0, "colas_falladas": 0, "salen": {}}
var known := {}; var chased := 0.0; var fight_time := 0.0
var cases := []; var ci := 0; var ti := 0; var ct := 0.0; var died := false; var asked := -1; var base := 0
var res := {"casos": 0, "sin_girar_no_da": [], "sin_salida": []}; var saved := 0

func _ready():
	seed(int(OS.get_environment("SEED")))
	GameState.current_level = 74
	g = load("res://scenes/game.tscn").instantiate(); add_child(g)
	if OS.get_environment("LEVEL") == "": g._load_boss_arena("gusano")
	g.cube.fell.connect(func(_c): fell = true)
	g.cube.died.connect(func(_c):
		died = true; deaths += 1
		var k = "HOYO" if fell else ("SALTO" if boss and boss.state == WormBoss.State.DIVE else "PERSEGUIDOR")
		st.muertes[k] = st.muertes.get(k, 0) + 1; fell = false)
	g.level.boss_hit.connect(func(l):
		st.golpes += 1; st.t_golpe.append(snappedf(t - since, 0.1))
		shot("GOLPE", 0.5)
		if l == 0: won = true; st.victorias.append([int(t - t0), deaths, g._run_turns]))
	g.cube.reached_goal.connect(func():
		st.metas += 1
		await get_tree().create_timer(4).timeout
		won = false; t0 = t; deaths = 0; last = -1; g._restart())
	g.cube.appeared.connect(func(): shot("INICIO", 0.6))
	if dodge:
		for x in range(4, 17):
			for y in range(1, 10):
				for d in Enemy.DIRS:
					if g.level.is_terrain_walkable(Vector2i(x, y)): cases.append([Vector2i(x, y), d])
		await g.cube.appeared
		start_try()

func malo(why):
	if st.malos < 5: print("TR MALO %.2f %s" % [t, why])
	st.malos += 1

func shot(k, delay := 0.0):
	if not shots or seen.has(k): return
	seen[k] = true
	if delay > 0: await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/shots/gusano_%s.png" % k)

func _process(d):
	t += d
	boss = g.level.boss
	if dodge: run_dodge(d); return
	var c = g.cube
	if boss:
		if boss.damage() < hurt: boss.lives = boss.max_lives() - hurt
		if boss.state != last:
			since = t
			match boss.state:
				WormBoss.State.PROWL: shot("BULTO", 1.0)
				WormBoss.State.WARN:
					st.saltos += 1; warn_at = t; land_at = t + boss._state_left; shot("AVISO", 0.6)
					if not boss.in_territory(boss._target): malo("salto a %s" % boss._target)
				WormBoss.State.LEAP: shot("SALTO", 0.1); shot("SALTO2", 0.3); shot("SALTO3", 0.5)
				WormBoss.State.DIVE: shot("CAE", 0.2)
				WormBoss.State.SINK:
					if last == WormBoss.State.STUCK: st.colas_falladas += 1
				WormBoss.State.STUCK:
					st.tandas += 1
					shot("COLA", 0.5)
					if c.is_alive() and c.cell == boss.cell and not c.is_appearing(): malo("cubo dentro de la cola")
			last = boss.state
		if not Rect2(Vector2(boss.area.position), Vector2(boss.area.size) - Vector2.ONE).grow(0.01).has_point(boss._at): malo("fuera de la zona %s" % boss._at)
		var holes = g.level.hole_cells(); st.max_hoyos = maxi(st.max_hoyos, holes.size())
		if holes.size() >= 2: shot("HOYOS", 1.5)
		for h in holes:
			if not boss.in_territory(h): malo("hoyo en %s" % h)
			for h2 in holes:
				if h != h2 and maxi(absi(h.x - h2.x), absi(h.y - h2.y)) < 2: malo("hoyos juntos %s %s" % [h, h2])
		var m = boss.waves.minions.size(); st.max_perseguidores = maxi(st.get("max_perseguidores", 0), m)
		if m > 0: shot("PERSEGUIDOR", 1.0)
		for k in boss.waves.minions:
			if not known.has(k.get_instance_id()):
				known[k.get_instance_id()] = true
				var dmg = boss.damage(); st.salen[dmg] = st.salen.get(dmg, 0) + 1
		if boss.state != WormBoss.State.SLEEP:
			fight_time += d
			if boss.waves.minions.any(func(k): return k.lethal): chased += d
			st.con_perseguidores = "%d %%" % (100.0 * chased / fight_time)
		calm = calm + d if boss._sees_cube() and boss.state == WormBoss.State.PROWL else 0.0
		st.max_espera = maxf(st.max_espera, snappedf(calm, 0.1))
	elif won: shot("VICTORIA", 0.2)
	if c.is_alive() and not c.is_finished and not c.is_appearing() and not c._waiting and not c.is_teleporting(): act(c)
	if t >= float(OS.get_environment("SECS")) or (shots and st.metas > 0):
		print("RES react=%.2f %s" % [react, st]); get_tree().quit()

## Un paso del cubo: [casilla, rumbo, golpea la cola]; vacío si no se puede o muere.
func step(p, h, a, time):
	var lv = g.level
	var tail = boss.cell if boss and boss.state == WormBoss.State.STUCK and t - since >= react else null
	# La cola que habrá tras el último salto, desde que cae hasta que se esconde.
	if ahead_plan and boss and boss._jumps_left == 1 and t - warn_at >= react:
		if boss.state in [WormBoss.State.WARN, WormBoss.State.LEAP, WormBoss.State.DIVE] and time > land_at:
			tail = boss._target
		if tail != null:
			var out = land_at + WormBoss.DIVE_TIME
			if time > out + boss.phase()["stuck"]: tail = null
			elif p + h == tail and a == 0 and time > out + 0.02: return [p, -h, true]
	if a != 0:
		var n = RollingCube.turned(h, a)
		if ahead_plan and p + n == tail and time > land_at + WormBoss.DIVE_TIME + 0.02: return [p, -n, true]
		if not lv.is_walkable(p + n) and not lv.is_void(p + n) and p + n != tail: return []
		h = n
	var hit = false
	if lv.is_void(p + h) or lv.has_hole(p + h): return []
	if not lv.is_walkable(p + h) or p + h == tail:
		hit = tail != null and p + h == tail and not (ahead_plan and time <= land_at + WormBoss.DIVE_TIME + 0.02)
		h = -h
	if lv.is_void(p + h) or lv.has_hole(p + h): return []
	var q = p + h if lv.is_walkable(p + h) and p + h != tail else p
	if boss and boss.state in [WormBoss.State.WARN, WormBoss.State.LEAP] and t - warn_at >= react and q == boss._target \
			and time <= land_at + 0.5 and time + 0.7 >= land_at: return []
	if boss:
		for m in boss.waves.minions:
			if m.lethal and m.board_position().distance_to(Vector2(q)) < 1.7 - minf((time - t) * 0.3, 0.8): return []
	if lv.is_teleport(q) and q != p: q = lv.teleport_partner(q)
	return [q, h, hit]

func act(c):
	var key = [c.roll_target(), c.heading]
	if key != decided: decided = key; skip = randf() < err
	if skip or t < next_plan: return
	next_plan = t + 0.1
	var first = plan(c)
	c.cancel_turn()
	if first != 0: c.request_turn(first)

func plan(c):
	var s0 = [c.roll_target(), c.heading]; var wait = c.time_to_next_step()
	var q = [[s0, 0, 0]]; var vis = {s0 + [0] if ahead_plan else s0: true}; var deep = 0; var best = 0; var best_v = -1.0
	while not q.is_empty():
		var n = q.pop_front()
		if n[2] > (14 if boss and boss.area.has_point(c.cell) else 60): break
		for a in [0, 1, -1]:
			var r = step(n[0][0], n[0][1], a, t + wait + 0.4 * n[2])
			if r.is_empty(): continue
			var first = n[1] if n[2] > 0 else a
			if r[2]: return first
			if boss == null and r[0] == g.level.goal_cell: return first
			if boss and not boss.area.has_point(c.cell) and boss.in_territory(r[0]): return first
			if n[2] == 5 and boss:
				var v = 50 - Vector2(r[0]).distance_to(Vector2(boss.area.get_center()))
				if v > best_v: best_v = v; best = first
			var ns = [r[0], r[1]]; var key = ns + [n[2] + 1] if ahead_plan else ns
			if not vis.has(key): vis[key] = true; q.append([ns, first, n[2] + 1])
			if n[2] > deep:
				deep = n[2]
				if best_v < 0.0: best = first
	return best

# dodge: ti = 0 sin girar; después, giro a un lado u otro en cada paso posible.
func start_try():
	var c = g.cube
	if c._tween: c._tween.kill()
	c._rolling = false; c._clear_pending(); c.cell = cases[ci][0]; c.heading = cases[ci][1]; c.global_position = g.level.cell_to_world(c.cell)
	c._body.transform = Transform3D(Basis.IDENTITY, Vector3(0, .5, 0)); c._cooldown = 0.0; c._grace_left = 0.0
	boss = g.level.boss
	boss.lives = boss.max_lives() - hurt; boss._go_home = false; boss._prowl(); boss._rest_left = 0.0
	# El bulto, lejos: solo cuenta el salto.
	boss._move_to(Vector2(16 if c.cell.x < 10 else 4, 9 if c.cell.y < 5 else 1))
	boss._searching = 99.0; boss._jumps_left = 1; boss.waves.set_process(false)
	ct = 0.0; died = false; asked = -1; base = 0

func run_dodge(d):
	if ci >= cases.size() or boss == null or (cases.is_empty()): return
	if g.cube.is_appearing() or g.cube._waiting:
		return
	if died:
		died = false; end_try(false); return
	ct += d
	if boss.state == WormBoss.State.WARN and asked < 0: asked = 0; ct = 0.0
	if asked == 0 and ti > 0 and ct >= react + 0.4 * ((ti - 1) / 2):
		asked = 1; g.cube.request_turn(1 if ti % 2 == 1 else -1)
	if boss.state == WormBoss.State.STUCK: end_try(true)
	elif ct > 6.0: res.sin_girar_no_da.append([cases[ci], "sin salto"]); ti = 99; end_try(true)

func end_try(alive):
	if ti == 0:
		res.casos += 1; saved = 0
		if alive: res.sin_girar_no_da.append(cases[ci])
	elif alive: saved += 1
	ti += 1
	if ti > 6 or (saved > 0):
		if saved == 0 and ti <= 7: res.sin_salida.append(cases[ci])
		ti = 0; ci += 1
		if ci >= cases.size():
			print("RES casos=%d sin_girar_no_da=%d %s sin_salida=%d %s" % [res.casos, res.sin_girar_no_da.size(), res.sin_girar_no_da.slice(0, 6), res.sin_salida.size(), res.sin_salida.slice(0, 6)]); get_tree().quit(); return
	if alive: start_try()
	else:
		if g.cube._waiting or g.cube.is_appearing() or not g.cube.is_alive(): await g.cube.appeared
		start_try()
