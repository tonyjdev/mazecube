extends Node
## Pruebas de El Primer Cubo (ver docs/jefe_primer_cubo.md). No forma parte del
## juego. Un jugador automático que solo gira. REACT (segundos que tarda en ver
## cada aviso), ERR (probabilidad de no atender en cada casilla), SECS, SEED y
## SHOTS=1 (capturas en .godot/shots; necesita ventana). malos = trozos o golpes
## fuera de sitio o encima de otro; justos = avisos que un fotograma después ya
## no se podían esquivar. victorias = [segundos, muertes, giros]; sin_ataque = lo
## más que ha tardado en volver a atacar. enlaces = rayos entre dos cubos:
## empezados, cortados de un golpe y divisiones. SMALL=1: empieza con los
## cuatro pequeños; NOHIT=1: no va a por los que se unen.
var arena := "primer_cubo"; var whole := false ## Sigue una partida del nivel 200 (ver origin.gd).
var react := float(OS.get_environment("REACT")); var err := float(OS.get_environment("ERR"))
var shots := OS.get_environment("SHOTS") != ""
var g; var t := 0.0; var t0 := 0.0; var deaths := 0; var seen := {}; var states := {}; var last_hit := 0.0; var last_warn := 0.0
var next_plan := 0.0; var decided := []; var skip := false; var close := "?"; var solapes := 0; var over := {}; var etapas := {}; var etapa := 0
var linked := false; var splits := 0
var st := {"enlaces": [0, 0, 0], "max_vidas_mal": 0, "avisos": {}, "clavados": {}, "t_golpe": [], "muertes": {}, "malos": 0, "justos": 0, "sin_ataque": 0.0, "max_hoyos": 0, "metas": 0, "perseguidores": 0, "max_perseguidores": 0, "cabezas": 0, "max_cubos": 0, "victorias": []}

func _ready():
	seed(int(OS.get_environment("SEED")))
	whole = g != null
	if not whole:
		GameState.current_level = 199
		g = load("res://scenes/game.tscn").instantiate(); add_child(g)
		g._load_boss_arena(arena)
	g.cube.died.connect(func(_c):
		deaths += 1
		if etapas.has(etapa): etapas[etapa][2] += 1
		st.muertes[close] = st.muertes.get(close, 0) + 1)
	g.cube.fell.connect(func(_c): deaths += 1; st.muertes["HOYO"] = st.muertes.get("HOYO", 0) + 1)
	g.level.boss_hit.connect(func(l):
		st.t_golpe.append(int(t - last_hit)); last_hit = t; shot("CHISPA%d" % l, 0.1); shot("GOLPE%d" % l, 0.25); shot("GOLPEB%d" % l, 0.7)
		if l == 0: st.victorias.append([int(t - t0), deaths, g._run_turns]))
	g.cube.reached_goal.connect(func():
		st.metas += 1
		if whole:
			print("RES nivel 200: %d s dentro, %d muertes, %d giros, cubito %s, monedas %d, estrellas %s" % [t, g._run_deaths, g._run_turns, g._run_collected, g._run_coins, GameState.best_stars(199)])
			await get_tree().create_timer(4).timeout
			shot("FIN"); print("INT %s menu=%s" % [get("run"), g.complete_menu.visible])
			await get_tree().create_timer(1).timeout
			get_tree().quit(); return
		await get_tree().create_timer(4).timeout
		t0 = t; last_hit = t; deaths = 0; g._restart())

## Explica cada «malo» una vez.
func malo(p, k, o):
	var id = [p, k, p.state]
	if seen.has(id): return
	seen[id] = true
	print("MALO t=%.2f casilla %s hoyo=%s: %s" % [t, k, g.level.has_hole(k), [p, o].map(func(x): return "-" if x == null else "%d %s/%s de %s a %s meta %s (%.2f)" % [x.size, FirstCubePiece.State.keys()[x.state], FirstCubePiece.Move.keys()[x._move], x.cell, x._to, x._goal, x._state_left])])

func shot(k, delay := 0.0):
	if not shots or seen.has(k): return
	seen[k] = true
	if delay > 0: await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/shots/primero_%s.png" % k)

func _process(d):
	t += d
	var boss = g.level.boss; var c = g.cube
	if boss and OS.get_environment("SMALL") != "" and boss.awake and boss.pieces.any(func(p): return p.size > 1):
		for p in boss.pieces.duplicate():
			if p.size > 1:
				p.state = FirstCubePiece.State.STUCK; p.take_hit()
	if boss:
		st.max_hoyos = maxi(st.max_hoyos, g.level.hole_cells().size())
		close = "?"
		if boss.touches_cube(boss.cube_position()): close = "ENLACE"
		if boss._linked != linked:
			linked = boss._linked
			if linked:
				st.enlaces[0] += 1; last_warn = t; shot("ENLACE_AVISO", 1.2); shot("ENLACE", 2.2); shot("ENLACEB", 3.6)
				if not boss._can_dodge_all(FirstCubeBoss._link_strikes(boss._link_cells, boss._link_left - FirstCubeBoss.LINK_TIME, boss._link_left - FirstCubeBoss.LINK_TIME + FirstCubeBoss.LINK_DODGE)): st.justos += 1
				for k in boss._link_cells:
					if not boss.in_territory(k) or not g.level.is_terrain_walkable(k): st.malos += 1
			elif boss._link_left > 0.0 and c.is_alive(): st.enlaces[1] += 1
		if boss._splits > splits: st.enlaces[2] += boss._splits - splits; shot("DIVIDE", 0.5)
		splits = boss._splits
		var sum = 0
		for p in boss.pieces: sum += p.hits + [0, 0, 4, 12][p.size]
		if sum != boss.lives or boss.pieces.filter(func(p): return p.size == 1).size() > 4: st.max_vidas_mal += 1
		st.max_perseguidores = maxi(st.max_perseguidores, boss.waves.minions.size()); st.max_cubos = maxi(st.max_cubos, boss.pieces.size())
		for m in boss.waves.minions:
			if not seen.has(m.get_instance_id()): seen[m.get_instance_id()] = true; st.perseguidores += 1
			if m.lethal and m.board_position().distance_to(m.cube_position()) < 1.0: close = "PERSEGUIDOR"
			over[m] = over.get(m, 0.0) + d if g.level.solid_enemy_at(m.cell, m) else 0.0
			if over[m] > 0.45 and over[m] - d <= 0.45: solapes += 1
		if boss._stage() == 5: shot("ULTIMO", 5.0); shot("ULTIMOB", 8.0)
		var e = boss._stage()
		if boss.is_fighting():
			var v = etapas.get(e, [0.0, 0.0, 0, 0.0]); etapas[e] = v
			v[0] += d; v[1] += d * boss.waves.minions.size(); v[3] += d * boss.heads.size()
		etapa = e
		for h in boss.heads:
			if not seen.has(h.get_instance_id()): seen[h.get_instance_id()] = true; st.cabezas += 1
			if states.get(h) != h.state:
				states[h] = h.state
				if h.state == Biter.State.WARN: shot("HIDRA", 0.5)
				if h.state == Biter.State.STUCK: shot("HIDRAB", 0.3)
			if h.state == Biter.State.BITE and h.touches_cube(h.cube_position()): close = "HIDRA"
		if boss.pieces.size() == 4: shot("CUATRO", 4.0); shot("CUATROB", 7.0); shot("CUATROC", 10.0)
		for p in boss.pieces:
			if p.touches_cube(p.cube_position()) or p.center().distance_to(p.cube_position()) < p.size * 0.5 + 1.1: close = "%d_%s" % [p.size, FirstCubePiece.State.keys()[p.state]]
			if not p._airborne():
				for k in p.solid_cells():
					if not boss.in_territory(k) or not g.level.has_floor(k): st.malos += 1; malo(p, k, null)
					for o in boss.pieces:
						if o != p and o.solid_cells().has(k): st.malos += 1; malo(p, k, o)
			if states.get(p) != p.state:
				states[p] = p.state
				if p.state == FirstCubePiece.State.WARN:
					var m = "%d_%s" % [p.size, FirstCubePiece.Move.keys()[p._move]]
					st.avisos[m] = st.avisos.get(m, 0) + 1; last_warn = t
					shot("AVISO_" + m, p._warn_total * 0.6); shot("MUEVE_" + m, p._warn_total - 0.2)
					if p._move != FirstCubePiece.Move.THROW and not p._can_dodge_all(p.pending_strikes()): st.justos += 1
				elif p.state == FirstCubePiece.State.STUCK:
					st.clavados[p.size] = st.clavados.get(p.size, 0) + 1; shot("CLAVADO%d" % p.size, 0.5)
				elif p.state == FirstCubePiece.State.STALK: shot("ACECHA", 0.2)
		if boss.is_fighting(): st.sin_ataque = snappedf(maxf(st.sin_ataque, t - last_warn), 0.1)
		else: last_warn = t
	if c.is_alive() and not c.is_finished and not c.is_appearing() and not c._waiting and t >= next_plan:
		next_plan = t + 0.1
		var key = [c.roll_target(), c.heading]
		if key != decided: decided = key; skip = randf() < err
		if not skip:
			c.cancel_turn()
			var a = plan(c)
			if a != 0: c.request_turn(a)
	if t >= float(OS.get_environment("SECS")):
		for e in etapas: print("ETAPA %d: %d s, centinelas %.1f, cabezas %.1f, muertes %d" % [e, etapas[e][0], etapas[e][1] / etapas[e][0], etapas[e][3] / etapas[e][0], etapas[e][2]])
		print("RES react=%.2f solapes=%d %s" % [react, solapes, st]); get_tree().quit()

## [casilla, rumbo, golpea]; vacío si no se puede o muere.
func step(p, h, a, time, strikes, small, foes):
	var lv = g.level
	if a != 0:
		h = RollingCube.turned(h, a)
		if not lv.is_walkable(p + h) and not lv.stunned_enemy_at(p + h): return []
	if lv.is_void(p + h): return []
	var hit = false
	if not lv.is_walkable(p + h):
		var target = lv.stunned_enemy_at(p + h)
		hit = target != null and not (OS.get_environment("NOHIT") != "" and target is FirstCubePiece and target.state == FirstCubePiece.State.LINK) and time < target._state_left - 0.05; h = -h
		if lv.is_void(p + h): return []
	var q = p + h if lv.is_walkable(p + h) else p
	if lv.has_hole(q) and time > 0.3: return []
	for s in strikes:
		if (q.x == int(s.x) and q.y == int(s.y) or p.x == int(s.x) and p.y == int(s.y)) and time < s.z + 0.45 and time + 0.45 > s.z: return []
	if time < 2.0:
		for f in small:
			if Vector2(q).distance_to(f) < 2.0 - minf(time * 0.3, 0.8): return []
		for f in foes:
			if Vector2(q).distance_to(f) < 1.7 - minf(time * 0.3, 0.8): return []
	return [q, h, hit]

func plan(c):
	var lv = g.level; var boss = lv.boss; var strikes = []; var small = []; var foes = []
	if boss:
		for p in boss.pieces:
			if p.state == FirstCubePiece.State.DASH or p.state == FirstCubePiece.State.WARN and p._state_left < p._warn_total - react: strikes.append_array(p.pending_strikes())
			if p.size == 1 and p.state in [FirstCubePiece.State.STALK, FirstCubePiece.State.DASH]: small.append(p.board_position())
		if boss._linked and boss._link_left < FirstCubeBoss.LINK_TOTAL - react: strikes.append_array(boss.pending_strikes())
		for h in boss.heads:
			if h.state == Biter.State.BITE or h.state == Biter.State.WARN and h._state_left < h._warn_total - react: strikes.append_array(h.pending_strikes())
		for m in boss.waves.minions:
			if m.lethal: foes.append(m.board_position())
	var q = [[c.roll_target(), c.heading, 0, 0]]; var head = 0; var vis = {}; var deep = -1; var best = 0; var wait = c.time_to_next_step()
	while head < q.size():
		var n = q[head]; head += 1
		if n[3] > 30: break
		for a in [0, 1, -1]:
			var r = step(n[0], n[1], a, wait + 0.4 * n[3], strikes, small, foes)
			if r.is_empty(): continue
			var first = n[2] if n[3] > 0 else a
			if r[2] or not boss and r[0] == lv.goal_cell: return first
			if boss and not boss.area.has_point(c.cell) and boss.in_territory(r[0]): return first
			var key = [r[0], r[1], mini(n[3] + 1, 8)]
			if not vis.has(key): vis[key] = true; q.append([r[0], r[1], first, n[3] + 1])
			if n[3] > deep: deep = n[3]; best = first
	return best
