extends "res://tools/boss_sim/first.gd"
## Pruebas del interior de El Origen (ver docs/jefe_origen.md): el jugador
## automático de first.gd cruza las zonas, pelea con El Primer Cubo y huye. Con
## WAY=1 solo hace el camino hasta la sala, una y otra vez (llegadas = [segundos,
## muertes, enemigos]). STOMP=1: usa el pisotón en el camino. Con HURT=1 el jefe cae solo al llegar, para probar la huida. INT: muertes por
## sitio, enemigos (y cuántos caen más adelante que el cubo), huidas [segundos, muertes] y malos (enemigos fuera de su
## zona, puerta o derrumbe que no están como deben), que debe ser 0.
var easy := OS.get_environment("HURT") == "1"
var run := {"muertes": {}, "enemigos": 0, "por_zona": {}, "delante": 0, "max_enemigos": 0, "puerta": 0, "huidas": [], "llegadas": [], "malos": {}}
var known := {}; var place := ""; var esc0 := 0.0; var esc_deaths := 0; var was_escaping := false; var born := 0.0; var margin := INF; var margins := []; var way_deaths := 0; var way_from := 0

func _ready():
	arena = "origen_dentro"
	super()
	g.cube.died.connect(_dead.bind("golpe")); g.cube.fell.connect(_dead.bind("caida"))
	g.cube.reached_goal.connect(func():
		run.huidas.append([snappedf(t - esc0, 0.1), esc_deaths]); margins.append(snappedf(margin, 0.1)); born = t; place = ""; seen.erase("llegada"))

func _dead(_c, how):
	var k = "%s_%s" % [where(), how]
	way_deaths += 1
	run.muertes[k] = run.muertes.get(k, 0) + 1
	if g.level.interior.escaping and how == "golpe": esc_deaths += 1

func where():
	var lv = g.level; var c = g.cube.cell
	if lv.interior.escaping: return "huida"
	for i in lv.interior._zones.size():
		if lv.interior.settings.zones[i].area.has_point(c): return "zona%d" % (i + 1)
	return "jefe" if lv.boss and lv.boss.area.has_point(c) else "paso"

func bad(k): run.malos[k] = run.malos.get(k, 0) + 1

func _process(d):
	var lv = g.level; var it = lv.interior; var c = g.cube
	if it and not lv.is_revealing():
		run.max_enemigos = maxi(run.max_enemigos, it.minions.size())
		for m in it.minions:
			if not is_instance_valid(m) or m.level == null: continue
			if not known.has(m.get_instance_id()): known[m.get_instance_id()] = true; run.enemigos += 1; run.delante += int(m.cell.x > c.cell.x); run.por_zona[where()] = run.por_zona.get(where(), 0) + 1
			if not it.allows(m.cell): bad("enemigo")
		var w = where()
		if w != place:
			place = w; shot("INT_" + w, 1.5); shot("INTB_" + w, 4.0)
			if w == "jefe" and not seen.has("llegada"): seen["llegada"] = true; run.llegadas.append(int(t - born))
		if w == "jefe" and not it.escaping and not lv.bars_closed(Vector2i(77, 7)): bad("puerta")
		if lv.boss and not lv.bars_closed(Vector2i(63, 10)): bad("salida")
		if w == "paso" and c.cell.x > 66 and c.cell.x < 77: shot("PUENTE")
		if easy and lv.boss and lv.boss.awake and lv.boss.pieces[0].state == FirstCubePiece.State.REST:
			while lv.boss: lv.boss.pieces[0].state = FirstCubePiece.State.STUCK; lv.boss.pieces[0].take_hit()
		if it.escaping:
			if not was_escaping: esc0 = t; esc_deaths = 0; margin = INF; shot("HUIDA1", 1.0); shot("HUIDA2", 4.0); shot("HUIDA3", 8.0); shot("HUIDA4", 13.0)
			if c.is_alive() and not c.is_appearing() and not c.is_finished:
				margin = minf(margin, it.fall_time(c.cell))
				if not lv.has_floor(c.cell) and not c._rolling: bad("sin_suelo")
		was_escaping = it.escaping
		if lv.boss and lv.boss.pieces.size() > 0 and lv.boss.pieces[0]._move == FirstCubePiece.Move.ARRIVE and lv.boss.pieces[0].state == FirstCubePiece.State.WARN: shot("LLEGA1", 1.0); shot("LLEGA2", 2.3)
	if t + d >= float(OS.get_environment("SECS")): print("INT %s margenes=%s" % [run, margins])
	if OS.get_environment("STOMP") == "1" and it and not it.escaping and c.is_alive() and not c.is_appearing() and c._strength >= 1.0:
		for m in it.minions:
			if is_instance_valid(m) and m.level and m.can_hurt() and m.board_position().distance_to(m.cube_position()) < 2.3: c.request_stomp(); break
	if OS.get_environment("WAY") != "" and lv.boss and where() == "jefe":
		run.llegadas.append([snappedf(t - born, 0.1), way_deaths, run.enemigos - way_from]); way_from = run.enemigos; born = t; way_deaths = 0; place = ""; g._restart()
	super(d)

func plan(c):
	var lv = g.level; var it = lv.interior
	if lv.boss and lv.boss.area.has_point(c.cell): return super(c)
	var goal = lv.goal_cell if it.escaping else Vector2i(80, 7)
	var dist = {goal: 0}; var open = [goal]; var i = 0
	while i < open.size():
		var p = open[i]; i += 1
		for v in Enemy.DIRS:
			if not dist.has(p + v) and lv.is_terrain_walkable(p + v): dist[p + v] = dist[p] + 1; open.append(p + v)
	var foes = []
	for m in it.minions:
		if is_instance_valid(m) and m.level and m.lethal:
			var lane = m.heading if m is OriginRam and (m.state == OriginRam.State.CHARGE or m.state == OriginRam.State.WARN and m._state_left < 0.9 - react) else Vector2i.ZERO
			foes.append([m.board_position(), lane])
	# [casilla, rumbo, primer giro, pasos]: lo más cerca de la meta que se llega vivo.
	var q = [[c.roll_target(), c.heading, 0, 0]]; var head = 0; var vis = {}; var best = 0; var score = INF; var wait = c.time_to_next_step()
	while head < q.size():
		var n = q[head]; head += 1
		if n[3] >= 16: continue
		for a in [0, 1, -1]:
			var h = n[1]; var p = n[0]; var time = wait + 0.4 * n[3]
			if a != 0:
				h = RollingCube.turned(h, a)
				if not lv.is_walkable(p + h): continue
			if lv.is_void(p + h): continue
			if not lv.is_walkable(p + h): h = -h
			var r = p + h if lv.is_walkable(p + h) else p
			if lv.is_void(p + h): continue
			if it.escaping and it.fall_time(r) < time + 0.9: continue
			var ok = true
			if time < 2.5:
				for f in foes:
					if f[0].distance_to(Vector2(r)) < 1.7 - minf(time * 0.3, 0.8): ok = false
					if f[1] != Vector2i.ZERO:
						var away = Vector2(r) - f[0]
						if absf(away.dot(Vector2(f[1].y, f[1].x))) < 0.6 and away.dot(Vector2(f[1])) > 0: ok = false
			if not ok: continue
			var first = n[2] if n[3] > 0 else a
			if r == goal: return first
			var key = [r, h, mini(n[3] + 1, 7)]
			if vis.has(key): continue
			vis[key] = true; q.append([r, h, first, n[3] + 1])
			var s = dist.get(r, 999) * 1.5 - n[3] + (0 if first == 0 else 0.01)
			if s < score: score = s; best = first
	return best
