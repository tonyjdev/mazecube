extends Node
## Pruebas de El Guardián de cristal (ver docs/jefe_guardian.md). No forma
## parte del juego. Variables de entorno:
## MODE=dodge: desde cada casilla y rumbo, un disparo sin girar (tiene que dar)
##   y girando en cada paso posible desde REACT segundos después del aviso
##   (alguno tiene que salvarse).
## Sin MODE: un jugador automático que solo gira. REACT (segundos que tarda en
##   ver cada rayo), SECS (duración), SEED, ERR (probabilidad de no atender en
##   cada casilla), DAMAGE (golpes ya dados), TR=1 (traza cada 0,4 s) y SHOTS=1
##   (capturas en .godot/shots; necesita ventana).
## victorias = [segundos, muertes, giros]; malos debe ser 0.
const DEPTH := 16
var react := float(OS.get_environment("REACT"))
var err := float(OS.get_environment("ERR"))
var hurt := int(OS.get_environment("DAMAGE"))
var dodge := OS.get_environment("MODE") == "dodge"
var shots := OS.get_environment("SHOTS") != ""
var g; var boss; var t := 0.0; var t0 := 0.0; var last := -1; var deaths := 0; var won := false; var last_hit := 0.0
var beam_t := 0.0; var decided := []; var skip := false; var seen := {}; var calm := 0.0
var st := {"disparos": 0, "con_rebote": 0, "golpes": 0, "entre_golpes": [], "muertes": {}, "dobles": 0, "giratorios": 0, "max_perseguidores": 0, "activados": 0, "victorias": [], "metas": 0, "malos": 0, "max_espera": 0.0}
# dodge
var cases := []; var ci := -1; var ct := 0.0; var tries := []; var ti := 0; var died := false; var turned := false
var res := {"casos": 0, "sin_girar_no_da": [], "sin_salida": [], "salidas_min": 99}; var saved := 0; var step_n := 0

func _ready():
	seed(int(OS.get_environment("SEED")))
	g = load("res://scenes/game.tscn").instantiate(); add_child(g)
	g._load_boss_arena("guardian")
	g.cube.died.connect(func(_c):
		died = true; deaths += 1
		# Al morir el cubo los rayos ya se están apagando.
		var at = g.level.to_local(g.cube.get_trail_anchor()); var p = Vector2(at.x, at.z)
		var k = "PERSEGUIDOR"
		for n in g.level.get_children():
			if n is CrystalBeam and (n.is_firing() or (n._phase == CrystalBeam.Phase.FADE and n._time < 0.02)) and Level._near_line(n.points, p, 0.45): k = "RAYO"
			if n is CrystalSweep and n._time >= CrystalSweep.WARN_TIME and n._left > CrystalSweep.FADE_TIME - 0.02 and Level._near_line(n.path(n.angle()), p, 0.5): k = "GIRATORIO"
		st.muertes[k] = st.muertes.get(k, 0) + 1)
	g.level.boss_hit.connect(func(l):
		st.golpes += 1; st.entre_golpes.append(int(t - last_hit)); last_hit = t
		if l == 0: won = true; st.victorias.append([int(t - t0), deaths, g._run_turns]))
	g.cube.reached_goal.connect(func():
		st.metas += 1
		await get_tree().create_timer(4).timeout
		won = false; t0 = t; last_hit = t; deaths = 0; last = -1; g._restart())
	if dodge:
		for x in range(4, 17):
			for y in range(1, 10):
				for d in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
					if g.level.is_terrain_walkable(Vector2i(x, y)): cases.append([Vector2i(x, y), d])
		for n in 4:
			for a in [-1, 1]: tries.append([n, a])
		await g.cube.appeared
		ti = tries.size(); next_try()

func malo(why):
	if st.malos < 5: print("TR MALO %.2f %s" % [t, why])
	st.malos += 1

func shot(k, delay := 0.0):
	if not shots or seen.has(k): return
	seen[k] = true
	if delay > 0: await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/shots/guardian_%s.png" % k)

# --- Esquivar -----------------------------------------------------------------
func next_try():
	# ti: -1 sin girar; después, cada [paso, giro] de tries.
	if ti >= tries.size():
		if ci >= 0 and boss.in_territory(cases[ci][0]):
			res.casos += 1; res.salidas_min = mini(res.salidas_min, saved)
			if saved == 0: res.sin_salida.append(cases[ci])
		ci += 1; ti = -1; saved = 0
	if ci >= cases.size():
		print("RES react=%.2f golpes=%d %s" % [react, hurt, res]); get_tree().quit(); return
	var c = g.cube
	if c._tween: c._tween.kill()
	if is_instance_valid(c._explosion): c._explosion.queue_free()
	c._dead = false; c._explosion = null; c._body.visible = true; c._waiting = false; c._appear_time = -1.0; c._grace_after_appear = false
	c._rolling = false; c._clear_pending(); c.cell = cases[ci][0]; c.heading = cases[ci][1]; c.global_position = g.level.cell_to_world(c.cell)
	c._body.transform = Transform3D(Basis.IDENTITY, Vector3(0, .5, 0)); c._cooldown = 0.0; c._grace_left = 0.0
	seed(int(OS.get_environment("SEED")) * 1000 + ci); boss._drop_beams(); boss._shots = 0; boss.waves.set_process(false); boss.lives = boss.max_lives() - hurt; boss._enter(GuardianBoss.State.SEEK)
	for m in g.level.mirrors(): m.reset()
	ct = 0.0; died = false; turned = false; step_n = 0

func run_dodge(d):
	if boss == null or ci < 0 or ci >= cases.size(): return
	var c = g.cube
	if not boss.in_territory(cases[ci][0]): ti = tries.size(); next_try(); return
	ct += d
	# Pide el giro justo tras empezar el paso step_n contado desde que reacciona.
	if not died and ti >= 0 and not turned and ct >= react + tries[ti][0] * 0.4:
		turned = true; c.request_turn(tries[ti][1])
	if died or ct > boss.phase()["warn"] + 0.45:
		if ti == -1 and not died: res.sin_girar_no_da.append(cases[ci])
		if ti >= 0 and not died: saved += 1
		ti += 1; next_try()

# --- Jugador automático -------------------------------------------------------
func _process(d):
	t += d
	boss = g.level.boss
	var c = g.cube
	if dodge: run_dodge(d); return
	if boss:
		if boss.damage() < hurt: boss.lives = boss.max_lives() - hurt
		if boss.state != last:
			if boss.state == GuardianBoss.State.WARN:
				beam_t = t; st.disparos += 1
				if boss._reflectors: st.con_rebote += 1
				if boss._beams.size() > 1: st.dobles += 1; shot("DOBLE", 0.9)
				shot("AVISO_REBOTE" if boss._reflectors else "AVISO", 1.0)
			if boss.state == GuardianBoss.State.FIRE: shot("DISPARO", 0.08)
			if boss.state == GuardianBoss.State.DOWN: shot("REBOTE", 0.06); shot("GOLPEADO", 0.8)
			if boss.state == GuardianBoss.State.SLEEP: shot("DORMIDO", 0.2)
			if boss.state == GuardianBoss.State.SWEEP: beam_t = t; st.giratorios += 1; shot("GIRO_AVISO", 0.7); shot("GIRO", 2.5)
			last = boss.state
		calm = calm + d if boss._sees_cube() and boss.state == GuardianBoss.State.SEEK else 0.0
		st.max_espera = maxf(st.max_espera, snappedf(calm, 0.1))
		var mn = boss.waves.minions.size(); st.max_perseguidores = maxi(st.max_perseguidores, mn)
		if mn > 0: shot("PERSEGUIDOR", 1.0)
		var act_n := 0
		for m in g.level.mirrors():
			if m.state == Mirror.State.ACTIVE: act_n += 1; shot("ESPEJO", 0.5)
			if c.is_alive() and c.cell == m.cell: malo("cubo en el espejo %s" % m.cell)
			if m._held and boss.state not in [GuardianBoss.State.WARN, GuardianBoss.State.FIRE]: malo("espejo sujeto")
		if act_n > seen.get("n", 0): st.activados += 1
		seen["n"] = act_n
		if c.is_alive() and c.cell == boss.home(): malo("cubo en el Guardián")
	elif won: shot("VICTORIA", 0.25)
	if c.is_alive() and not c.is_finished and not c.is_appearing() and not c._waiting: act(c)
	if OS.get_environment("TR") != "" and boss and int(t * 2.5) != int((t - d) * 2.5):
		print("TR %.1f cubo %s %s %s espejos=%s" % [t, c.cell, c.heading, GuardianBoss.State.keys()[boss.state], g.level.mirrors().map(func(m): return snappedf(m.time_left, 0.1) if m.state == Mirror.State.ACTIVE else 0)])
	if t >= float(OS.get_environment("SECS")) or (shots and st.metas > 0):
		print("RES react=%.2f %s" % [react, st]); get_tree().quit()

## Un paso del cubo: [casilla, rumbo, espejo golpeado o null]; vacío si el giro
## no se puede.
func step(p, h, a):
	var lv = g.level
	if a != 0:
		var n = RollingCube.turned(h, a)
		if not lv.is_walkable(p + n) and not (lv.has_mirror(p + n) and lv.mirror_at(p + n).can_bump()): return []
		h = n
	var hit = null
	if not lv.is_walkable(p + h):
		hit = lv.mirror_at(p + h)
		h = -h
	return [p + h if lv.is_walkable(p + h) else p, h, hit]

func act(c):
	var key = [c.roll_target(), c.heading]
	if key != decided: decided = key; skip = randf() < err
	elif Engine.get_process_frames() % 6 != 0: return
	if skip: return
	var first = plan(c)
	c.cancel_turn()
	if first != 0: c.request_turn(first)

## El cubo, yendo de `a` a `b` entre t1 y t1 + 0,4, está en el rayo mientras dispara.
func burnt(a, b, t1):
	if boss == null: return false
	for m in boss.waves.minions:
		if m.lethal and m.board_position().distance_to(Vector2(b)) < 1.7 - minf((t1 - t) * 0.3, 0.8): return true
	if t - beam_t < react: return false
	if is_instance_valid(boss._sweep):
		for i in 9:
			var s = t1 + i * 0.05 - t
			if boss._sweep.burns_in(s) and Level._near_line(boss._sweep.path(boss._sweep.angle_in(s)), \
				Vector2(a).lerp(Vector2(b), clampf(i * 0.05 / 0.35, 0.0, 1.0)), 0.5): return true
		return false
	var fire = beam_t + boss.phase()["warn"]
	if boss.state not in [GuardianBoss.State.WARN, GuardianBoss.State.FIRE]: return false
	for i in 9:
		var s = t1 + i * 0.05
		if s > fire - 0.06 and s < fire + 0.31:
			var f = clampf(i * 0.05 / 0.35, 0.0, 1.0)
			for beam in boss._beams:
				if is_instance_valid(beam) and Level._near_line(beam.points, Vector2(a).lerp(Vector2(b), f), 0.46): return true
	return false

## Cuándo elegirá el siguiente carril.
func next_aim():
	match boss.state:
		GuardianBoss.State.WARN: return t + boss._state_left + CrystalBeam.FIRE_TIME + boss.phase()["rest"]
		GuardianBoss.State.FIRE: return t + boss._state_left + boss.phase()["rest"]
		GuardianBoss.State.SWEEP: return t + boss._state_left + boss.phase()["rest"]
		GuardianBoss.State.SEEK: return t
	return t + maxf(boss._state_left, 0.0)

func plan(c):
	var s0 = [c.roll_target(), c.heading]; var wait = c.time_to_next_step()
	var fighting = boss and boss.area.has_point(c.cell)
	var want_bump = true; var feeds = {}
	if fighting:
		var aim = next_aim()
		for m in g.level.mirrors():
			if m.state == Mirror.State.ACTIVE and m.time_left > aim - t + 0.2 and not m._held:
				want_bump = false
				for f in m.feed_cells(boss.area): feeds[f] = m.incoming
		# Si el disparo en marcha ya va a darle, solo hay que apartarse.
		if boss._reflectors: want_bump = false
		var q = [[s0, 0, 0]]; var vis = {}; var best = 0; var deep = -1; var fallback = 0; var best_v = -999.0
		while not q.is_empty():
			var n = q.pop_front(); var t1 = t + wait + 0.4 * n[2]
			if n[2] >= DEPTH: break
			for a in [0, 1, -1]:
				var r = step(n[0][0], n[0][1], a)
				if r.is_empty() or burnt(n[0][0], r[0], t1): continue
				var first = n[1] if n[2] > 0 else a
				if n[2] > deep: deep = n[2]; fallback = first
				var safe = t1 > beam_t + boss.phase()["warn"] + 0.3 or boss.state != GuardianBoss.State.WARN
				if want_bump and r[2] != null and r[2].can_bump() and safe: return first
				# En el carril, avanzando por él, justo cuando elija.
				if not feeds.is_empty() and t1 <= aim and t1 + 0.4 > aim and feeds.has(r[0]) and boss.in_territory(r[0]) \
						and (r[1] == feeds[r[0]] or r[1] == -feeds[r[0]]): return first
				if n[2] == 5:
					var v = -Vector2(r[0]).distance_to(Vector2(boss.home()))
					if v > best_v: best_v = v; best = first
				var ns = [[r[0], r[1]], first, n[2] + 1]
				var key = [r[0], r[1], n[2] + 1]
				if not vis.has(key): vis[key] = true; q.append(ns)
		return best if best_v > -999.0 else fallback
	var q2 = [[s0, 0, 0]]; var vis2 = {s0: true}
	while not q2.is_empty():
		var n = q2.pop_front()
		for a in [0, 1, -1]:
			var r = step(n[0][0], n[0][1], a)
			if r.is_empty(): continue
			var first = n[1] if n[2] > 0 else a
			if boss == null and r[0] == g.level.goal_cell: return first
			if boss and boss.in_territory(r[0]): return first
			var ns = [r[0], r[1]]
			if not vis2.has(ns): vis2[ns] = true; q2.append([ns, first, n[2] + 1])
	return 0
