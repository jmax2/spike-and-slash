class_name BurstFx
extends Node2D
## Effetto visivo dell'esplosione (cerchio che si espande e svanisce).

const LIFE := 0.35

var radius := 100.0
var _age := 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := _age / LIFE
	var r := radius * (0.4 + 0.6 * t)
	draw_circle(Vector2.ZERO, r, Color(1.0, 0.55, 0.2, 0.35 * (1.0 - t)))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(1.0, 0.8, 0.3, 1.0 - t), 3.0)
