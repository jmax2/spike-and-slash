class_name Dummy
extends Node2D
## Bersaglio base: subisce il danno della palla, mostra HP e numeri di danno.
## Si registra nel gruppo "targets"; la palla chiama take_ball_hit() quando lo tocca.
## I nemici (es. Runner) ereditano da qui e impostano dimensioni, HP e colore in _init().

const HIT_COOLDOWN := 0.2   # evita colpi multipli della stessa palla nello stesso passaggio
const RESPAWN_TIME := 1.2
const DEATH_FADE := 0.25

var body_size := Vector2(48.0, 96.0)
var max_hp := 100.0
var body_color := Color(0.85, 0.4, 0.4)
var respawns := true

var hp := 0.0
var dead := false
var _cooldown := 0.0
var _flash := 0.0
var _respawn := 0.0
var _numbers: Array[Dictionary] = []  # {text, pos, age}


func _ready() -> void:
	hp = max_hp
	add_to_group("targets")


func rect_global() -> Rect2:
	return Rect2(global_position - body_size * 0.5, body_size)


## Test cerchio-rettangolo: true se la palla tocca il bersaglio.
func overlaps_circle(center: Vector2, radius: float) -> bool:
	var r := rect_global()
	var closest := Vector2(
		clampf(center.x, r.position.x, r.end.x),
		clampf(center.y, r.position.y, r.end.y)
	)
	return center.distance_squared_to(closest) <= radius * radius


func take_ball_hit(ball: Ball) -> void:
	if dead or _cooldown > 0.0:
		return
	var dmg := ball.current_damage()
	if dmg < 0.5:
		return
	_cooldown = HIT_COOLDOWN
	apply_damage(dmg, ball.rally, ball.bounces)


## Applica danno diretto (usato dalla palla e dagli effetti dei perk, es. esplosioni).
func apply_damage(dmg: float, rally := 0, bounces := 0) -> void:
	if dead:
		return
	_flash = 0.15
	hp = maxf(hp - dmg, 0.0)
	_numbers.append({"text": "%.0f" % dmg, "pos": Vector2(randf_range(-12.0, 12.0), -body_size.y * 0.5 - 8.0), "age": 0.0})
	Events.damage_dealt.emit(self, dmg, rally, bounces)
	if hp <= 0.0:
		dead = true
		_respawn = RESPAWN_TIME if respawns else DEATH_FADE
		Events.target_died.emit(self)
	queue_redraw()


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)

	if dead:
		_respawn -= delta
		if _respawn <= 0.0:
			if respawns:
				dead = false
				hp = max_hp
			else:
				queue_free()
				return

	for n in _numbers:
		n["age"] += delta
		n["pos"].y -= 40.0 * delta
	_numbers = _numbers.filter(func(n: Dictionary) -> bool: return n["age"] < 0.8)
	queue_redraw()


func _draw() -> void:
	if not dead:
		var body := body_color if _flash <= 0.0 else Color(1, 1, 1)
		draw_rect(Rect2(-body_size * 0.5, body_size), body)
		draw_rect(Rect2(-body_size * 0.5, body_size), Color(0, 0, 0, 0.35), false, 2.0)
		var bar := Rect2(-body_size.x * 0.5, -body_size.y * 0.5 - 18.0, body_size.x, 6.0)
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * hp / max_hp, bar.size.y)), Color(0.4, 0.9, 0.4))

	var font := ThemeDB.fallback_font
	for n in _numbers:
		var alpha: float = 1.0 - float(n["age"]) / 0.8
		draw_string(font, n["pos"], n["text"], HORIZONTAL_ALIGNMENT_CENTER, -1.0, 22, Color(1, 0.9, 0.3, alpha))
