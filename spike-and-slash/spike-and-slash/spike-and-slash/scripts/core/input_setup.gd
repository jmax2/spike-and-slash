class_name InputSetup
extends RefCounted
## Registra le azioni di input da codice, così non serve toccare project.godot.

static func register() -> void:
	_bind("move_left", [KEY_A, KEY_LEFT])
	_bind("move_right", [KEY_D, KEY_RIGHT])
	_bind("jump", [KEY_W, KEY_UP, KEY_SPACE])
	_bind("move_down", [KEY_S, KEY_DOWN])
	_bind("hit", [KEY_J, KEY_X])
	_bind("recall", [KEY_K, KEY_C])
	_bind("dash", [KEY_L, KEY_SHIFT])
	_bind("pause", [KEY_ESCAPE, KEY_P])
	_bind("restart", [KEY_R])
	_bind("continue", [KEY_ENTER, KEY_KP_ENTER])
	_bind("pick_1", [KEY_1, KEY_KP_1])
	_bind("pick_2", [KEY_2, KEY_KP_2])
	_bind("pick_3", [KEY_3, KEY_KP_3])
	_bind("debug_toggle", [KEY_F1])
	_bind("debug_unlock", [KEY_F2])


## Navigazione dei menu: frecce o A/D (sinistra/destra), W/S (su/giu'), INVIO o Spazio per confermare.
static func nav_left() -> bool:
	return Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("move_left")


static func nav_right() -> bool:
	return Input.is_action_just_pressed("ui_right") or Input.is_action_just_pressed("move_right")


static func nav_accept() -> bool:
	return Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("continue")


static func _bind(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action, ev)
