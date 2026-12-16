class_name BossMinion
extends Chaser
## Perseguidor que sale de una madriguera durante el combate con un jefe (ver
## BossWaves). Se comporta como los demás, con estas diferencias:
## - No sale de la zona del jefe ni pisa las casillas junto a sus entradas.
## - A los LIFE_TIME segundos deja de perseguir y vuelve a la madriguera más
##   cercana (tocarlo sigue matando).
## - Si golpean al jefe o muere el cubo, huye hacia ella deprisa, parpadeando
##   e inofensivo.
## - No suelta monedas (ver Abilities.enemy_coins): salen sin parar.

const LIFE_TIME := 12.0
const FLEE_STEP_TIME := 0.22

var waves: BossWaves

var _life_left := LIFE_TIME
var _leaving := false
var _fleeing := false
## Madriguera a la que vuelve.
var _burrow := Vector2i.ZERO


## Sale de la madriguera `burrow` (casilla de muro) a la casilla de delante.
func emerge(burrow: Vector2i) -> void:
	_burrow = burrow
	_start_move(waves.front(burrow))


func on_cube_died() -> void:
	super()
	flee()


func flee() -> void:
	_leave()
	_fleeing = true
	lethal = false
	step_time = FLEE_STEP_TIME


func destroy() -> void:
	waves.minions.erase(self)
	super()


func _process(delta: float) -> void:
	if level and not level.are_enemies_frozen():
		_life_left -= delta
		if _life_left <= 0.0 and not _leaving:
			_leave()
	super(delta)


func _leave() -> void:
	_leaving = true
	_set_chasing(false)


func _choose_next() -> Vector2i:
	if not _leaving:
		return super()
	if waves.has_burrow(cell):
		waves.minions.erase(self)
		level.remove_enemy(self)
		return cell
	# La más cercana (el jefe aturdido puede cortar el paso).
	var dist := _distances(cell, _can_enter)
	var best := -1
	for burrow in waves.burrows:
		var steps: int = dist.get(waves.front(burrow), -1)
		if steps >= 0 and (best < 0 or steps < best):
			best = steps
			_burrow = burrow
	if cell == waves.front(_burrow):
		return _burrow
	return _first_step_towards(waves.front(_burrow), _can_enter)


func _passable(target: Vector2i) -> bool:
	if _leaving and target == _burrow and cell == waves.front(_burrow):
		return true
	return waves.boss.in_territory(target) and super(target)


func _animate(delta: float) -> void:
	super(delta)
	_visual.visible = not _fleeing or fmod(_time, 0.16) < 0.1
