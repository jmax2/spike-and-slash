class_name Ball
extends Node2D
## Palla con fisica manuale dentro i confini dell'arena e macchina a stati.
##
## Stati:
##   REST      ferma, in attesa di essere colpita
##   IN_FLIGHT colpita e non ancora scesa a terra: il rally è vivo
##   GROUND    ha toccato il pavimento: il rally è finito, rimbalza/rotola fino a fermarsi
##
## Danno = BASE_DAMAGE * moltiplicatore_rally * BOUNCE_DECAY ^ rimbalzi

enum State { REST, IN_FLIGHT, GROUND }

const RADIUS := 16.0
const GRAVITY := 1400.0
const WALL_RESTITUTION := 0.78
const FLOOR_RESTITUTION := 0.6
const FLOOR_FRICTION := 0.85      # moltiplica la velocità x a ogni rimbalzo sul pavimento
const ROLL_DECEL := 260.0         # decelerazione quando rotola
const MIN_BOUNCE_SPEED := 140.0   # sotto questa velocità d'impatto non rimbalza più
const REST_SPEED := 30.0
const PLATFORM_RESTITUTION := 0.7
const PLATFORM_FRICTION := 0.9

const BASE_DAMAGE := 10.0
const RALLY_STEP := 0.25
const BOUNCE_DECAY := 0.6

const COLOR_REST := Color(0.55, 0.62, 0.75)
const COLOR_FLIGHT := Color(1.0, 0.75, 0.25)
const COLOR_GROUND := Color(0.45, 0.55, 0.9)

var bounds := Rect2(0, 0, 1280, 720)
var velocity := Vector2.ZERO
var state: State = State.REST
var rally := 0
var bounces := 0
var perks: PerkManager
var platforms: Array = []   # Rect2: position = angolo in alto a sinistra della superficie, size.x = larghezza


func _physics_process(delta: float) -> void:
	if state == State.REST:
		return

	velocity.y += GRAVITY * delta
	var prev_y := position.y
	position += velocity * delta
	_collide_platforms(prev_y)
	_collide_bounds()
	_check_targets()

	if state == State.GROUND and _on_support():
		velocity.x = move_toward(velocity.x, 0.0, ROLL_DECEL * delta)
		if absf(velocity.x) < REST_SPEED and velocity.y == 0.0:
			velocity = Vector2.ZERO
			_set_state(State.REST)
			Events.ball_rest.emit()


func hit(new_velocity: Vector2, kind: String) -> void:
	if state == State.IN_FLIGHT:
		rally += 1
	else:
		rally = 1
	bounces = 0
	velocity = new_velocity
	_set_state(State.IN_FLIGHT)
	Events.rally_changed.emit(rally)
	Events.ball_hit.emit(kind, rally)


func recall_to(x: float) -> void:
	position = Vector2(clampf(x, bounds.position.x + RADIUS, bounds.end.x - RADIUS), floor_y())
	velocity = Vector2.ZERO
	bounces = 0
	if rally != 0:
		rally = 0
		Events.rally_changed.emit(rally)
	_set_state(State.REST)


func floor_y() -> float:
	return bounds.end.y - RADIUS


func _perk(stat: String) -> float:
	return perks.bonus(stat) if perks != null else 0.0


func rally_multiplier() -> float:
	return 1.0 + (RALLY_STEP + _perk("rally_step")) * maxf(rally - 1, 0.0)


func bounce_decay() -> float:
	return clampf(BOUNCE_DECAY + _perk("bounce_decay"), 0.1, 0.95)


func current_damage() -> float:
	if state == State.REST:
		return 0.0
	return BASE_DAMAGE * rally_multiplier() * pow(bounce_decay(), bounces) * (1.0 + _perk("damage_pct") / 100.0)


func _check_targets() -> void:
	if current_damage() <= 0.0:
		return
	for t in get_tree().get_nodes_in_group("targets"):
		if t.overlaps_circle(global_position, RADIUS):
			t.take_ball_hit(self)


func _on_floor() -> bool:
	return position.y >= floor_y() - 0.5


## Poggia sul pavimento o su una piattaforma.
func _on_support() -> bool:
	if _on_floor():
		return true
	for p in platforms:
		var r: Rect2 = p
		if absf(position.y - (r.position.y - RADIUS)) < 0.5 and position.x >= r.position.x and position.x <= r.end.x:
			return true
	return false


## Le piattaforme si attraversano dal basso e sono solide dall'alto. Un rimbalzo su una piattaforma
## riduce il danno come gli altri rimbalzi ma NON azzera il rally; se la palla si ferma li' il rally finisce.
func _collide_platforms(prev_y: float) -> void:
	if velocity.y <= 0.0:
		return
	for p in platforms:
		var r: Rect2 = p
		var top := r.position.y - RADIUS
		if prev_y <= top + 0.5 and position.y >= top and position.x >= r.position.x and position.x <= r.end.x:
			position.y = top
			var impact := velocity.y
			if impact > MIN_BOUNCE_SPEED:
				velocity.y = -impact * PLATFORM_RESTITUTION
				velocity.x *= PLATFORM_FRICTION
				_register_bounce("platform")
			else:
				velocity.y = 0.0
				_touch_ground()
			return


func _collide_bounds() -> void:
	var left := bounds.position.x + RADIUS
	var right := bounds.end.x - RADIUS
	var top := bounds.position.y + RADIUS

	if position.x < left:
		position.x = left
		velocity.x = absf(velocity.x) * WALL_RESTITUTION
		_register_bounce("wall")
	elif position.x > right:
		position.x = right
		velocity.x = -absf(velocity.x) * WALL_RESTITUTION
		_register_bounce("wall")

	if position.y < top:
		position.y = top
		velocity.y = absf(velocity.y) * WALL_RESTITUTION
		_register_bounce("ceiling")

	if position.y > floor_y():
		position.y = floor_y()
		var impact := absf(velocity.y)
		if impact > MIN_BOUNCE_SPEED:
			velocity.y = -impact * FLOOR_RESTITUTION
			velocity.x *= FLOOR_FRICTION
			_register_bounce("floor")
		else:
			velocity.y = 0.0
		_touch_ground()


func _touch_ground() -> void:
	if state == State.GROUND:
		return
	if rally != 0:
		rally = 0
		Events.rally_changed.emit(rally)
	_set_state(State.GROUND)
	Events.ball_grounded.emit()


func _register_bounce(surface: String) -> void:
	bounces += 1
	Events.ball_bounced.emit(surface, bounces)


func _set_state(new_state: State) -> void:
	if new_state == state:
		return
	var old := state
	state = new_state
	queue_redraw()
	Events.ball_state_changed.emit(old, new_state)


func _draw() -> void:
	var color := COLOR_REST
	if state == State.IN_FLIGHT:
		color = COLOR_FLIGHT
	elif state == State.GROUND:
		color = COLOR_GROUND
	draw_circle(Vector2.ZERO, RADIUS, color)
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 32, Color(0, 0, 0, 0.35), 2.0)
	draw_line(Vector2(-RADIUS, 0), Vector2(RADIUS, 0), Color(0, 0, 0, 0.25), 2.0)
