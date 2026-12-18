class_name Projectile
extends Node2D
## Palla lanciata dal boss: traiettoria a parabola, danno al contatto con il giocatore.
## Si schiva saltando o spostandosi. Scompare uscendo dall'arena.

const GRAVITY := 900.0
const RADIUS := 14.0
const DAMAGE := 15.0

var velocity := Vector2.ZERO
var player: Player
var arena := Rect2()


func _ready() -> void:
	add_to_group("projectiles")


func _process(delta: float) -> void:
	velocity.y += GRAVITY * delta
	position += velocity * delta

	if player != null and is_instance_valid(player):
		var r := Rect2(player.global_position - Player.SIZE * 0.5, Player.SIZE)
		var closest := Vector2(
			clampf(position.x, r.position.x, r.end.x),
			clampf(position.y, r.position.y, r.end.y)
		)
		if position.distance_squared_to(closest) <= RADIUS * RADIUS:
			player.take_damage(Tuning.num("projectile_damage", DAMAGE), position.x, "projectile")
			queue_free()
			return

	if position.y > arena.end.y or position.x < arena.position.x or position.x > arena.end.x:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS, Color(1.0, 0.45, 0.2))
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 24, Color(0.3, 0.1, 0.0), 2.0)
	draw_line(Vector2(-RADIUS, 0.0), Vector2(RADIUS, 0.0), Color(0.3, 0.1, 0.0, 0.6), 2.0)
