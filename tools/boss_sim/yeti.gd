extends Node
## Jugador automático para la arena del Yeti (ver docs/jefe_yeti.md). No forma
## parte del juego. Variables de entorno: REACT (segundos que tarda en ver cada
## bola y cada bloque), SECS (duración), SEED, ERR (probabilidad de no
## atender en cada casilla), DAMAGE (golpes ya dados), MODE=passive (tramos
## rectos sin girar: cuánto tarda en caerle una bola), TR=1 (traza cada 0,4 s)
## LEVEL=1 (en el nivel 150 en lugar de la arena: guarda progreso, hay que hacer
## antes una copia de progress.cfg) y SHOTS=1 (capturas en .godot/shots; necesita ventana).
## victorias = [segundos, muertes, giros]; malos debe ser 0.
var react := float(OS.get_environment("REACT"))
var err := float(OS.get_environment("ERR"))
var passive := OS.get_environment("MODE") == "passive"
var shots := OS.get_environment("SHOTS") != ""
var g; var boss; var t := 0.0; var t0 := 0.0; var last := -1; var pant_t := 0.0; var deaths := 0
var ball; var ball_t := 0.0; var ball_at := 0.0; var known := {}; var calm := 0.0; var seen := {}; var won := false
var decided := [Vector2i.ZERO, Vector2i.ZERO]; var skip := false; var next_plan := 0.0; var ball_reach := 0
var st := {"bolas": 0, "ultimas": 0, "ultimas_con_bloque": 0, "golpes": 0, "t_golpe": [], "muertes": {}, "victorias": [], "metas": 0, "malos": 0, "max_espera": 0.0, "max_bloques": 0}
var cases := []; var ci := -1; var ct := 0.0; var times := []; var fails := []

func _ready():
	seed(int(OS.get_environment("SEED")))
	GameState.current_level = 149
	g = load("res://scenes/game.tscn").instantiate(); add_child(g)
	if OS.get_environment("LEVEL") == "": g._load_boss_arena("yeti")
	g.cube.died.connect(func(_c):
		var near = boss != null and boss.waves.minions.any(func(m): return m.board_position().distance_to(cubepos()) < 1.0)
		died("PERSEGUIDOR" if near and not (ball_at > 0.0 and absf(t - ball_at) < 0.05) else ("BOLON" if ball_reach > 0 else "BOLA")))
	g.cube.fell.connect(func(_c): died("AGUJERO" if g.level.has_hole(g.cube.roll_target()) else "VACIO"))
	g.level.boss_hit.connect(func(l):
		st.golpes += 1; st.t_golpe.append(snappedf(t - pant_t, 0.1) if last == YetiBoss.State.PANT else -1.0)
		if l == 0: won = true; st.victorias.append([int(t - t0), deaths, g._run_turns]))
	g.cube.reached_goal.connect(func():
		st.metas += 1
		await get_tree().create_timer(4).timeout
		won = false; t0 = t; deaths = 0; last = -1; g._restart())
	if passive:
		for d in [Vector2i.RIGHT, Vector2i.DOWN]:
			for x in range(4, 17):
				for y in range(1, 9):
					if d == Vector2i.DOWN and g.level.is_void(Vector2i(x, 9)): continue
					cases.append([Vector2i(x, y), d])
		await g.cube.appeared
		next_case()
func died(k):
	deaths += 1; st.muertes[k] = st.muertes.get(k, 0) + 1
	if passive and ci < cases.size():
		times.append(snappedf(ct, 0.1)); ct = -999.0
func malo(why):
	if st.malos < 5: print("TR MALO %.2f %s" % [t, why])
	st.malos += 1
func shot(k, delay := 0.0):
	if not shots or seen.has(k): return
	seen[k] = true
	if delay > 0: await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/shots/yeti_%s.png" % k)

func next_case():
	ci += 1; ct = 0.0
	if ci >= cases.size(): return
	var c = g.cube
	if c._tween: c._tween.kill()
	c._rolling = false; c._clear_pending(); c.cell = cases[ci][0]; c.heading = cases[ci][1]; c.global_position = g.level.cell_to_world(c.cell)
	c._body.transform = Transform3D(Basis.IDENTITY, Vector3(0, .5, 0)); c._cooldown = 0.1; c._grace_left = 0.0
	boss._clear_board(); boss.waves.set_process(false); boss.lives = boss.max_lives() - int(OS.get_environment("DAMAGE")); boss._start_volley()

func _process(d):
	t += d
	boss = g.level.boss
	var c = g.cube
	if passive: run_passive(d); return
	if boss:
		if boss.damage() < int(OS.get_environment("DAMAGE")): boss.lives = boss.max_lives() - int(OS.get_environment("DAMAGE"))
		if boss.state != last:
			if boss.state == YetiBoss.State.PANT:
				pant_t = t; shot("JADEA", 0.6)
			if boss.state == YetiBoss.State.DOWN: shot("TUMBADO", 0.35)
			if boss.state == YetiBoss.State.RETURN: shot("MUERTE", 0.2)
			if boss.state == YetiBoss.State.THROW:
				ball = boss._ball; ball_t = t; ball_at = t + ball._total; st.bolas += 1; ball_reach = ball.reach
				if ball.reach > 0: shot("BOLON", 1.2)
				shot("LANZA", 0.25); shot("VUELA", 0.9)
				if boss._balls_left == 1:
					st.ultimas += 1
					if ball.leaves_block: st.ultimas_con_bloque += 1
			last = boss.state
		calm = calm + d if boss._sees_cube() and boss.state in [YetiBoss.State.RUN, YetiBoss.State.CROSS] else 0.0
		st.max_espera = maxf(st.max_espera, snappedf(calm, 0.1))
		if not (absf(boss._at.y) < 0.001 or (absf(absf(boss._at.x - boss._home.x) - 7.0) < 0.001 and boss._at.y < 6.001)): malo("yeti en %s" % boss._at)
		if boss.state in [YetiBoss.State.THROW, YetiBoss.State.PANT]:
			var e = boss.ledges[boss._ledge]
			if boss._at.clamp(Vector2(e[0]), Vector2(e[1])) != boss._at: malo("yeti fuera de su repisa en %s" % boss._at)
			if boss.state == YetiBoss.State.PANT and boss._ledge != 1: shot("LADO", 0.8)
		if boss.state == YetiBoss.State.STOMP: shot("PISOTON", 0.3); shot("GRIETAS", 2.0); shot("AGUJEROS", 4.0)
		var m = boss.waves.minions.size(); st.max_perseguidores = maxi(st.get("max_perseguidores", 0), m)
		if m > 0: shot("PERSEGUIDOR", 1.0)
		for h in g.level.hole_cells():
			if not boss.in_territory(h) or boss.waves.is_front(h): malo("agujero en %s" % h)
		if g.level.hole_cells().size() > 3: malo("demasiados agujeros")
		st.max_bloques = maxi(st.max_bloques, g.level._ice_blocks.size())
		for b in g.level._ice_blocks:
			if not known.has(b): known[b] = t
			if c.is_alive() and (c.cell == b or c.roll_target() == b): malo("cubo dentro del bloque %s" % b)
			if not boss.in_territory(b): malo("bloque en %s" % b)
		for b in known.keys():
			if not g.level._ice_blocks.has(b): known.erase(b)
		if not g.level._sliding_blocks.is_empty(): shot("DESLIZA")
	elif won: shot("VICTORIA", 0.3)
	if c.is_alive() and not c.is_finished and not c.is_appearing() and not c._waiting: act(c)
	if OS.get_environment("TR") != "" and boss and int(t * 2.5) != int((t - d) * 2.5):
		print("TR %.1f cubo %s %s yeti %.1f %s bola=%s bloques=%s" % [t, c.cell, c.heading, boss._at.x, YetiBoss.State.keys()[boss.state], ball.cell if is_instance_valid(ball) else null, g.level._ice_blocks.keys()])
	if t >= float(OS.get_environment("SECS")) or (shots and st.metas > 0):
		print("RES react=%.2f %s" % [react, st]); get_tree().quit()

func run_passive(d):
	if ci < 0 or boss == null: return
	if ci >= cases.size():
		times.sort()
		print("RES casos=%d sin_bola=%d mediana=%.1f peor=%.1f %s" % [cases.size(), fails.size(), times[times.size() / 2], times[-1], fails]); get_tree().quit(); return
	if ct < 0.0:
		if g.cube.is_alive() and not g.cube.is_appearing() and not g.cube._waiting: next_case()
		return
	ct += d
	if ct > 30.0: fails.append(cases[ci]); next_case()

## Un paso del cubo: [casilla, rumbo, bloque golpeado o null]; vacío si cae.
func step(p, h, a, time):
	var lv = g.level
	if a != 0:
		var n = RollingCube.turned(h, a)
		if not lv.is_walkable(p + n) and not lv.is_void(p + n) and not lv.has_ice_block(p + n): return []
		h = n
	var hit = null
	if not lv.is_walkable(p + h) and not lv.is_void(p + h):
		if lv.has_ice_block(p + h): hit = [p + h, h]
		h = -h
	if lv.is_void(p + h): return []
	var q = p + h if lv.is_walkable(p + h) else p
	# La bola que ya ha visto: no estar en su casilla cuando caiga.
	if is_instance_valid(ball) and t - ball_t >= react and boss and boss._square_distance(q, ball.cell) <= ball.reach and time <= ball_at + 0.15 and time + 0.65 >= ball_at: return []
	if lv.has_hole(q): return []
	if boss:
		for m in boss.waves.minions:
			if m.lethal and m.board_position().distance_to(Vector2(q)) < 1.7 - minf((time - t) * 0.3, 0.8): return []
	return [q, h, hit]

func cubepos():
	var a = g.level.to_local(g.cube.get_trail_anchor()); return Vector2(a.x, a.z)

func act(c):
	var key = [c.roll_target(), c.heading]
	if key != decided: decided = key; skip = randf() < err
	if skip or t < next_plan: return
	next_plan = t + 0.1
	var first = plan(c)
	c.cancel_turn()
	if first != 0: c.request_turn(first)

func good_hit(hit):
	return boss and boss.state in [YetiBoss.State.RUN, YetiBoss.State.THROW, YetiBoss.State.PANT] and hit[1] == -boss._inward \
		and absf((Vector2(hit[0]) - boss._at).dot(Vector2(boss._side()))) <= 1.4 and t - known.get(hit[0], t) >= react

func plan(c):
	var s0 = [c.roll_target(), c.heading]; var wait = c.time_to_next_step()
	var q = [[s0, 0, 0]]; var vis = {s0: true}; var deep = 0; var best = 0; var best_v = -1.0
	var center = Vector2(boss._home.x if boss else 10, 4)
	while not q.is_empty():
		var n = q.pop_front()
		if n[2] > (12 if boss and boss.area.has_point(c.cell) else 60): break
		for a in [0, 1, -1]:
			var r = step(n[0][0], n[0][1], a, t + wait + 0.4 * n[2])
			if r.is_empty(): continue
			var first = n[1] if n[2] > 0 else a
			if r[2] != null and good_hit(r[2]): return first
			if boss == null and r[0] == g.level.goal_cell: return first
			if boss and not boss.area.has_point(c.cell) and boss.in_territory(r[0]): return first
			if n[2] == 5 and boss:
				var v = n[2] * 10 - Vector2(r[0]).distance_to(center)
				if v > best_v: best_v = v; best = first
			var ns = [r[0], r[1]]
			if not vis.has(ns): vis[ns] = true; q.append([ns, first, n[2] + 1])
			if n[2] > deep:
				deep = n[2]
				if best_v < 0.0: best = first
	return best
