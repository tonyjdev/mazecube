extends Node
## Jugador automático para la arena de El Embestidor (ver
## docs/jefe_embestidor_continuar.md). No forma parte del juego.
## Variables de entorno: REACT (segundos de reacción), SECS (duración), SEED,
## BAIT=1 (provoca al jefe desde la fila de una columna), TR=1 (traza cada
## 0,4 s), LEVEL=1 (en el nivel 25 en lugar de la arena: guarda progreso, hay
## que copiar antes progress.cfg), DAMAGE (golpes ya dados al empezar cada combate) y SHOTS=1 (capturas en .godot/shots; necesita ventana).
## victorias = [segundos, muertes, giros]; por_dano = golpes recibidos ->
## fotogramas con 0, 1, 2, 3 y 4 perseguidores; malos debe ser 0.
var react := float(OS.get_environment("REACT"))
var g; var boss; var t := 0.0; var warn_t := -1.0; var lunge_t := -1.0; var last := -1; var wait := 0.0
var st := {"avisos": 0, "cornadas": 0, "aturdido": 0, "golpes": 0, "muertes": {}, "t_golpe": [], "victorias": [], "metas": 0, "max_col_rotas": 0, "malos": 0, "por_dano": {}}
var t0 := 0.0; var stun_t := 0.0; var deaths := 0; var won := false; var shots := OS.get_environment("SHOTS") != ""; var seen := {}
func _ready():
	seed(int(OS.get_environment("SEED")))
	GameState.current_level = 24
	g = load("res://scenes/game.tscn").instantiate(); add_child(g)
	if OS.get_environment("LEVEL") == "": g._load_boss_arena()
	g.cube.died.connect(func(_c):
		var k = ChargerBoss.State.keys()[last]; 
		if boss and boss.board_position().distance_to(cubepos()) > 0.95: k = "PERSEGUIDOR"
		if g.level._holes.has(g.cube.cell) or g.level.is_void(g.cube.roll_target()): k = "AGUJERO"
		st.muertes[k] = st.muertes.get(k, 0) + 1; deaths += 1)
	g.level.boss_hit.connect(func(l):
		st.golpes += 1; st.t_golpe.append(snappedf(t - stun_t, 0.1))
		if l == 0: won = true; st.victorias.append([int(t - t0), deaths, g._run_turns]))
	g.cube.reached_goal.connect(func():
		st.metas += 1
		if shots: shot("META", 2.5)
		await get_tree().create_timer(4).timeout
		won = false; t0 = t; deaths = 0; last = -1; g._restart())
func shot(k, delay := 0.0):
	if seen.has(k): return
	seen[k] = true
	if delay > 0: await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/shots/boss_%s.png" % k)
func free_side(side):
	var h = RollingCube.turned(g.cube.heading, side); var p = g.cube.roll_target() + h
	return g.level.is_walkable(p) and (boss == null or boss.area.has_point(p))
func plan(target, hit):
	var c = g.cube; var s0 = [c.roll_target(), c.heading]; var q = [[s0, 0, 0]]; var vis = {s0: true}
	while not q.is_empty():
		var n = q.pop_front(); var p = n[0][0]; var h = n[0][1]
		for a in [0, 1, -1]:
			var nh = h if a == 0 else RollingCube.turned(h, a)
			var x = p + nh
			var first = n[1] if n[2] > 0 else a
			if x == target: return first
			if not g.level.is_walkable(x):
				if a != 0: continue
				nh = -h; x = p + nh
				if x == target: return first
				if not g.level.is_walkable(x): continue
			if not hit and boss == null or g.level.is_walkable(x):
				var ns = [x, nh]
				if not vis.has(ns): vis[ns] = true; q.append([ns, first, n[2] + 1])
	return 0
func malo(why):
	if st.malos < 5: print("TR MALO %.2f %s" % [t, why])
	st.malos += 1
func _facing(c):
	var o = Vector2(boss.cell - c.roll_target()); var h = Vector2(c.heading)
	return o.dot(h) > 0 and absf(o.cross(h)) < 0.5 and o.length() <= 3.1
func _process(d):
	t += d
	boss = null
	for e in g.level._enemies:
		if e is ChargerBoss: boss = e
	var c = g.cube
	if boss and boss.damage() < int(OS.get_environment("DAMAGE")): boss.lives = ChargerBoss.MAX_LIVES - int(OS.get_environment("DAMAGE"))
	if boss and boss.state != last:
		if boss.state == 2: st.avisos += 1; warn_t = t
		if boss.state == 8: st.cornadas += 1; lunge_t = t; shot("CORNADA", 0.45); shot("SALTO", 0.75)
		if boss.state == 6: st.aturdido += 1; stun_t = t
		last = boss.state
	if boss:
		st.max_col_rotas = max(st.max_col_rotas, g.level._broken_columns.size())
		if not boss.area.has_point(boss.cell) or g.level.has_column(boss.cell) or (c.is_alive() and g.level.has_column(c.cell)): malo("jefe o cubo en %s, %s" % [boss.cell, c.cell])
	if boss:
		var n = boss.waves.minions.size(); var dm = boss.damage()
		var pd = st.por_dano.get(dm, [0, 0, 0, 0, 0]); pd[n] += 1; st.por_dano[dm] = pd
		for m in boss.waves.minions:
			if not (boss.in_territory(m.cell) or boss.waves.has_burrow(m.cell)): malo("perseguidor fuera en %s" % m.cell)
			if not g.level._enemies.has(m): malo("perseguidor sin registrar")
		if g.level._enemies.size() != n + 1: malo("sobran o faltan enemigos: %s" % [g.level._enemies])
		if shots and n >= 3: shot("OLEADA")
		if shots:
			for q in boss.waves._pending.values():
				if q < 0.8 and q > 0.0: shot("AVISO")
			if not g.level._holes.is_empty(): shot("GRIETAS", 1.0); shot("AGUJEROS", 3.4)
	if shots:
		if boss and boss.state == 6 and boss._state_left < 3.4: shot("STUN")
		if boss and boss.state == 7: shot("HIT")
		if won: shot("WIN", 0.35)
	if c.is_alive() and not c.is_finished and not c.is_appearing() and not c._waiting:
		act(c, d)
	if boss:
		for h in g.level._holes:
			if not boss.in_territory(h) or boss.waves.is_front(h) or g.level._holes.size() > 3: malo("agujero en %s" % h)
		if g.level.is_void(boss.cell): malo("jefe sobre un agujero en %s" % boss.cell)
		st.agujeros = max(st.get("agujeros", 0), g.level._holes.size())
	if OS.get_environment("TR") != "" and boss and int(t * 2.5) != int((t - d) * 2.5): print("TR %.1f cubo %s %s jefe %s %s col=%s cd=%.1f" % [t, c.cell, c.heading, boss.cell, ChargerBoss.State.keys()[boss.state], g.level._columns.keys(), boss._cooldown_left])
	if t >= float(OS.get_environment("SECS")) or (shots and seen.has("META") and st.metas > 1):
		print("RES react=%.2f %s" % [react, st]); get_tree().quit()
func act(c, d):
	if won or boss == null:
		var a = plan(g.level.goal_cell, false); c.cancel_turn()
		if a != 0: c.request_turn(a)
		return
	if not boss.area.has_point(c.cell):
		var a = plan(Vector2i(boss.area.position.x, 9), false); c.cancel_turn()
		if a != 0: c.request_turn(a)
		return
	if avoid_hole(c): return
	if boss.state == 8 and t - lunge_t >= react and (c.roll_target() + c.heading == boss._charge_end or not g.level.is_walkable(c.roll_target() + c.heading)):
		var s = 1 if randf() < 0.5 else -1
		for k in [s, -s]:
			if free_side(k) and c.roll_target() + RollingCube.turned(c.heading, k) != boss.cell: c.request_turn(k); return
	if boss.state not in [2, 3, 8, 9] and avoid(c): return
	if boss.state == 6:
		if t - stun_t < react: return
		var a = plan(boss.cell, true); c.cancel_turn()
		if a != 0: c.request_turn(a)
	elif boss.state in [0, 1, 4] and _facing(c):
		var h1 = RollingCube.turned(c.heading, 1)
		c.request_turn(1 if free_side(1) and (c.roll_target() + h1 - boss.cell).length() > 1.1 else -1)
	elif (boss.state == 3 or boss.state == 2) and warn_t < 0:
		var p = c.roll_target(); var side = p - boss.cell; var hz = boss._charge_dir.x != 0
		var nxt = p + c.heading; var back = (nxt - boss.cell).y if hz else (nxt - boss.cell).x
		if (side.y if hz else side.x) != 0 and (not g.level.is_walkable(nxt) or back == 0):
			var s = 1 if randf() < 0.5 else -1
			for k in [s, -s]:
				var q = p + RollingCube.turned(c.heading, k) - boss.cell
				if free_side(k) and (q.y if hz else q.x) != 0: c.request_turn(k); break
	elif boss.state == 2:
		if warn_t > 0 and t - warn_t >= react:
			warn_t = -1.0
			var s = 1 if randf() < 0.5 else -1
			c.request_turn(s if free_side(s) else -s)
	elif OS.get_environment("BAIT") != "" and boss.state in [0, 1] and not g.level._columns.is_empty():
		var p = c.roll_target(); var best = null
		for k in g.level._columns:
			if not boss.area.has_point(Vector2i(boss._home.x, k.y)): continue
			if best == null or absi(k.y - p.y) < absi(best.y - p.y): best = k
		if p.y == best.y and absi(p.x - best.x) >= 1:
			if c.heading.x == 0:
				var s = 1 if randf() < 0.5 else -1
				c.request_turn(s if free_side(s) else -s)
			else: c.cancel_turn()
		else:
			var a = plan(Vector2i(boss._home.x, best.y), false); c.cancel_turn()
			if a != 0: c.request_turn(a)
	else:
		wait -= d
		if wait <= 0.0:
			wait = randf_range(0.8, 2.5)
			var s = 1 if randf() < 0.5 else -1
			c.request_turn(s if free_side(s) else -s)

## Agujero o grieta a tres casillas o menos: gira hacia un lado sin ellos
func avoid_hole(c):
	var p = c.roll_target(); var bad = false
	for i in range(1, 4):
		if g.level._holes.has(p + c.heading * i): bad = true
		elif not g.level.is_walkable(p + c.heading * i): break
	if not bad: return false
	for s in ([1, -1] if randf() < 0.5 else [-1, 1]):
		var h = RollingCube.turned(c.heading, s)
		if free_side(s) and not g.level._holes.has(p + h) and (p + h - boss.cell).length() > 1.1:
			c.cancel_turn(); c.request_turn(s); return true
	return false
func cubepos():
	var a = g.level.to_local(g.cube.get_trail_anchor()); return Vector2(a.x, a.z)
## Riesgo de que el cubo, yendo hacia h desde su próxima casilla, tropiece con un perseguidor
func risk(h):
	var p = g.cube.roll_target(); var r = 0.0
	for i in range(1, 4):
		if not g.level.is_walkable(p + h): h = -h
		p += h
		for m in boss.waves.minions:
			if m.lethal: r += maxf(0.0, 2.6 - m.board_position().distance_to(Vector2(p))) / i
	return r
func avoid(c):
	if boss == null or boss.waves.minions.is_empty(): return false
	var r0 = risk(c.heading)
	if r0 < 0.6: return false
	var best = 0; var br = r0 - 0.2
	for s in [1, -1]:
		if free_side(s):
			var h = RollingCube.turned(c.heading, s); var r = risk(h)
			if (c.roll_target() + h - boss.cell).length() < 2.2: r += 2.0
			if r < br: br = r; best = s
	c.cancel_turn()
	if best != 0: c.request_turn(best)
	return true
