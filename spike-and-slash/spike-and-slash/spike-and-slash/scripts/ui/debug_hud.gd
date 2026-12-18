class_name DebugHud
extends CanvasLayer
## HUD di debug (F1 per mostrarlo/nasconderlo): stato della palla, rimbalzi, danno corrente e log eventi.

const MAX_LOG := 8

var ball: Ball
var player: Player

var _label := Label.new()
var _log: Array[String] = []


func _ready() -> void:
	visible = false
	_label.position = Vector2(60.0, 80.0)
	_label.add_theme_font_size_override("font_size", 16)
	add_child(_label)

	Events.ball_hit.connect(_on_ball_hit)
	Events.ball_bounced.connect(_on_ball_bounced)
	Events.damage_dealt.connect(_on_damage_dealt)
	Events.target_died.connect(_on_target_died)
	Events.ball_grounded.connect(_on_ball_grounded)
	Events.ball_rest.connect(_on_ball_rest)


func _exit_tree() -> void:
	Events.ball_hit.disconnect(_on_ball_hit)
	Events.ball_bounced.disconnect(_on_ball_bounced)
	Events.damage_dealt.disconnect(_on_damage_dealt)
	Events.target_died.disconnect(_on_target_died)
	Events.ball_grounded.disconnect(_on_ball_grounded)
	Events.ball_rest.disconnect(_on_ball_rest)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("debug_toggle"):
		visible = not visible
	if not visible or ball == null or player == null:
		return
	var lines: Array[String] = [
		"Stato: %s   Rally: %d   Rimbalzi: %d   Danno ora: %.1f" % [
			Ball.State.keys()[ball.state], ball.rally, ball.bounces, ball.current_damage()
		],
		"",
	]
	lines.append_array(_log)
	_label.text = "\n".join(lines)


func _on_ball_hit(kind: String, rally: int) -> void:
	_push("colpo %s (rally %d)" % [kind, rally])


func _on_ball_bounced(surface: String, n: int) -> void:
	_push("rimbalzo %s (n=%d)" % [surface, n])


func _on_damage_dealt(_t: Node, amount: float, rally: int, bounces: int) -> void:
	_push("DANNO %.1f (rally %d, rimbalzi %d)" % [amount, rally, bounces])


func _on_target_died(_t: Node) -> void:
	_push("bersaglio distrutto")


func _on_ball_grounded() -> void:
	_push("palla a terra: rally azzerato")


func _on_ball_rest() -> void:
	_push("palla ferma")


func _push(text: String) -> void:
	_log.append(text)
	if _log.size() > MAX_LOG:
		_log.pop_front()
