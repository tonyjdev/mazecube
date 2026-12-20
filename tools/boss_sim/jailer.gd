extends Node
## Jugador automático para El Carcelero (ver docs/jefe_carcelero.md), solo girando. No forma parte del juego.
## Variables: REACT (segundos en ver cada aviso), SECS, SEED, ERR (probabilidad de no atender en cada
## casilla), DAMAGE (golpes ya dados) y SHOTS=carpeta (capturas; necesita ventana).
## victorias = [segundos, muertes, giros]; lanza = [tandas en la luz, a oscuras]; malos debe ser 0.
var react := float(OS.get_environment("REACT")); var err := float(OS.get_environment("ERR"))
var hurt := int(OS.get_environment("DAMAGE")); var shots := OS.get_environment("SHOTS")
var g; var boss; var t := 0.0; var t0 := 0.0; var last := -1; var since := 0.0; var deaths := 0; var won := false
## Lo que se acerca al jefe despierto: con NEAR=0.95 pasa por su lado y prueba la espada.
var near := float(OS.get_environment("NEAR")) if OS.has_environment("NEAR") else 1.3
## BLIND=1: no esquiva la espada.
var blind := OS.get_environment("BLIND") == "1"
var decided := []; var skip := false; var next_plan := 0.0; var seen := {}; var calm := 0.0; var fell := false
var st := {"bolas": 0, "mazazos": 0, "tajos": 0, "max_hoyos": 0, "golpes": 0, "t_golpe": [], "muertes": {}, "victorias": [], "malos": 0, "lanza": [0, 0], "encendidos": 0, "apagados": 0, "perdidos": 0, "max_espera": 0.0, "max_enemigos": 0}

func _ready():
	seed(int(OS.get_environment("SEED")))
	GameState.read_only = true
	g = load("res://scenes/game.tscn").instantiate(); add_child(g)
	g._load_boss_arena("carcelero")
	g.cube.died.connect(func(_c):
		deaths += 1; set_deferred("fell", false)
		var k = "PERSEGUIDOR"
		if fell: k = "HOYO"
		elif boss and boss._hot_left > 0.0 and boss._blast.any(func(b): return Vector2(b).distance_to(cubepos()) < 0.75): k = "ESPADA" if last == JailerBoss.State.SWORD or last == JailerBoss.State.RECOVER else "MAZAZO" if boss._slam else "BOLA"
		elif boss and boss.board_position().distance_to(cubepos()) < 0.85: k = "CUERPO_" + JailerBoss.State.keys()[boss.state]
		st.muertes[k] = st.muertes.get(k, 0) + 1)
	g.cube.respawned.connect(func(): shot("REAPARECE", 0.6))
	g.cube.fell.connect(func(_c): fell = true)
	g.cube.torch_lit.connect(func(_c): st.encendidos += 1; shot("ENCIENDE", 0.4))
	g.level.boss_hit.connect(func(l):
		st.golpes += 1; st.t_golpe.append(snappedf(t - since, 0.1)); shot("GOLPE", 0.35)
		if l == 0:
			won = true; st.victorias.append([int(t - t0), deaths, g._run_turns]); shot("VICTORIA", 0.2))
	g.cube.reached_goal.connect(func():
		await get_tree().create_timer(3).timeout
		won = false; t0 = t; deaths = 0; last = -1; g._restart())
func cubepos(): var a = g.level.to_local(g.cube.get_trail_anchor()); return Vector2(a.x, a.z)
func shot(k, delay := 0.0):
	if shots == "" or seen.has(k): return
	seen[k] = true
	if delay > 0: await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, k])
func malo(why):
	if st.malos < 5: print("TR MALO %.2f %s" % [t, why])
	st.malos += 1
func _process(d):
	t += d
	boss = g.level.boss; var c = g.cube
	if boss:
		if boss.damage() < hurt: boss.lives = boss.max_lives() - hurt
		if boss.state != last:
			match boss.state:
				JailerBoss.State.SLEEP: shot("DORMIDO", 0.3)
				JailerBoss.State.STALK: shot("ACECHA", 0.8)
				JailerBoss.State.THROW:
					since = t
					if boss._slam: st.mazazos += 1; shot("MAZAZO1", 1.0); shot("MAZAZO2", 1.7); shot("MAZAZO3", 2.6)
					else: st.bolas += 1; shot("AVISO", 0.5); shot("VUELA", 0.95); shot("HOYO", 2.0)
					if not boss.in_territory(boss._target): malo("bola a %s" % boss._target)
				JailerBoss.State.SWORD:
					since = t; st.tajos += 1; shot("ESPADA1", 0.55); shot("ESPADA2", boss._state_left + 0.1)
					if (boss._target - boss.cell).length_squared() != 1: malo("tajo a %s" % boss._target)
				JailerBoss.State.SNUFF: shot("APAGA", 0.8)
				JailerBoss.State.STUN:
					st.lanza[0] += 1; since = t; shot("DESLUMBRADO", 0.6)
				JailerBoss.State.DAZE: st.lanza[1] += 1
				JailerBoss.State.RETREAT: shot("RETIRADA", 0.8)
			if last == JailerBoss.State.STUN and boss.state == JailerBoss.State.STALK: st.perdidos += 1
			if last == JailerBoss.State.SNUFF and boss.state == JailerBoss.State.STALK: st.apagados += 1
			last = boss.state
		if boss.state != JailerBoss.State.SLEEP and boss.state != JailerBoss.State.RETURN and not boss.in_territory(boss.cell): malo("jefe en %s" % boss.cell)
		if c.is_alive() and not c.is_appearing() and boss.solid and c.cell == boss.cell: malo("cubo dentro")
		st.max_hoyos = maxi(st.max_hoyos, g.level.holes_of(boss))
		for h in g.level.hole_cells():
			if not boss.in_territory(h) or boss.waves.is_front(h): malo("hoyo en %s" % h)
		calm = calm + d if boss._sees_cube() and boss.state == JailerBoss.State.STALK else 0.0
		st.max_espera = maxf(st.max_espera, snappedf(calm, 0.1))
		st.max_enemigos = maxi(st.max_enemigos, boss.waves.minions.size())
	if c.is_alive() and not c.is_finished and not c.is_appearing() and not c._waiting: act(c)
	if t >= float(OS.get_environment("SECS")) or (shots != "" and st.victorias.size() > 0 and t - t0 > st.victorias[0][0] + 3):
		print("RES react=%.2f daño=%d %s" % [react, hurt, st]); get_tree().quit()
func act(c):
	var key = [c.roll_target(), c.heading]
	if key != decided: decided = key; skip = randf() < err
	if skip or t < next_plan: return
	next_plan = t + 0.1
	var first = plan(c)
	c.cancel_turn()
	if first != 0: c.request_turn(first)
func blocked(p, stun): return (not g.level.is_walkable(p) and not g.level.is_void(p)) or p == stun
## Busca el primer giro hacia lo que toca: golpear, coger una antorcha, encender o esperar cerca de la luz.
func plan(c):
	var lv = g.level; var stun = boss.cell if boss and boss.state == JailerBoss.State.STUN and t - since >= react else null
	var lit = lv.lit_torches(); var fight = boss and boss.area.has_point(c.cell)
	var q = [[c.roll_target(), c.heading, 0, 0]]; var vis = {}; var best = 0; var best_v = -INF
	while not q.is_empty():
		var n = q.pop_front()
		if n[3] > (16 if fight else 60): break
		var time = t + c.time_to_next_step() + 0.4 * n[3]
		for a in [0, 1, -1]:
			var p = n[0]; var h = n[1]; var first = n[2] if n[3] > 0 else a
			if a != 0:
				h = RollingCube.turned(h, a)
				if blocked(p + h, stun) and p + h != stun: continue
			if p + h == stun: return first
			if blocked(p + h, stun):
				if boss and stun == null and lit.is_empty() and c.torch_uses > 0 and lv.has_unlit_torch(p + h): return first
				h = -h
			var x = p + h
			if blocked(x, stun): x = p
			if danger(p, x, time): continue
			if boss == null and x == lv.goal_cell: return first
			if boss and not fight and boss.in_territory(x): return first
			if boss and c.torch_uses == 0 and lv.has_torch(x) and fight: return first
			if n[3] == 5 and boss:
				# Cerca del jefe, pero no encima (con NEAR < 1, a su lado).
				var v = -absf(Vector2(x - boss.cell).length() - (4.0 if near > 1.0 else 1.0))
				if v > best_v: best_v = v; best = first
			var k = [x, h, n[3]]
			if not vis.has(k): vis[k] = true; q.append([x, h, first, n[3] + 1])
	if best_v == -INF:
		for a in [1, -1]:
			if not blocked(c.roll_target() + RollingCube.turned(c.heading, a), stun): return a
	return best
func danger(p, x, time):
	if g.level.is_void(x) or g.level.has_hole(x): return true
	if boss == null: return false
	if (boss.state == JailerBoss.State.THROW or (boss.state == JailerBoss.State.SWORD and not blind)) and t - since >= react:
		var land = t + boss._state_left
		if (boss._blast.has(x) or boss._blast.has(p) and time < land + 0.2) and time + 0.4 > land: return true
	if boss.lethal and time - t < 1.6 and minf(Vector2(x).distance_to(boss.board_position()), Vector2(x).distance_to(Vector2(boss._to))) < near: return true
	for m in boss.waves.minions:
		if m.lethal and m.board_position().distance_to(Vector2(x)) < 1.7 - minf((time - t) * 0.3, 0.8): return true
	return false
