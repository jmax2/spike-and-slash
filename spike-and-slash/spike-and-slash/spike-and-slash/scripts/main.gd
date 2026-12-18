extends Node2D
## Scena principale: costruisce arena, giocatore, palla, perk, girone e HUD.

const ARENA := Rect2(40.0, 40.0, 1200.0, 640.0)
const WALL := 40.0
const PLATFORM_THICKNESS := 14.0
## Piattaforme: [x, y della superficie, larghezza]. Modificabili in data/tuning.json ("platforms").
## La bassa si raggiunge col doppio salto da terra; l'alta solo salendo dalla bassa.
const DEFAULT_PLATFORMS := [[250.0, 550.0, 240.0], [700.0, 430.0, 240.0]]

var platform_rects: Array = []


func _ready() -> void:
	InputSetup.register()
	_build_walls()
	_build_platforms()

	var ball := Ball.new()
	ball.bounds = ARENA
	ball.platforms = platform_rects
	ball.position = Vector2(ARENA.position.x + 400.0, ARENA.end.y - Ball.RADIUS)
	add_child(ball)

	var player := Player.new()
	player.position = Vector2(ARENA.position.x + 150.0, ARENA.end.y - Player.SIZE.y * 0.5)
	player.ball = ball
	add_child(player)

	var perks := PerkManager.new()
	perks.ball = ball
	perks.player = player
	add_child(perks)
	ball.perks = perks
	player.perks = perks

	var run := RunController.new()
	run.arena = ARENA
	run.player = player
	run.ball = ball
	run.perks = perks
	run.player_start = player.position
	add_child(run)

	var playtest := PlaytestLog.new()
	playtest.run = run
	playtest.perks = perks
	add_child(playtest)

	var pause_menu := PauseMenu.new()
	add_child(pause_menu)

	var hud := Hud.new()
	hud.menu = pause_menu
	hud.ball = ball
	hud.player = player
	hud.run = run
	add_child(hud)

	var debug := DebugHud.new()
	debug.ball = ball
	debug.player = player
	add_child(debug)


func _build_walls() -> void:
	_add_wall(Rect2(ARENA.position.x - WALL, ARENA.end.y, ARENA.size.x + WALL * 2.0, WALL))
	_add_wall(Rect2(ARENA.position.x - WALL, ARENA.position.y - WALL, ARENA.size.x + WALL * 2.0, WALL))
	_add_wall(Rect2(ARENA.position.x - WALL, ARENA.position.y, WALL, ARENA.size.y))
	_add_wall(Rect2(ARENA.end.x, ARENA.position.y, WALL, ARENA.size.y))


func _build_platforms() -> void:
	var cfg: Variant = Tuning.value("platforms", DEFAULT_PLATFORMS)
	if not cfg is Array:
		return
	for p in cfg:
		if not (p is Array and (p as Array).size() >= 3):
			continue
		var rect := Rect2(float(p[0]), float(p[1]), float(p[2]), PLATFORM_THICKNESS)
		platform_rects.append(rect)
		var body := StaticBody2D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		body.add_to_group("platforms")
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		shape.one_way_collision = true
		shape.one_way_collision_margin = 4.0
		body.position = rect.get_center()
		body.add_child(shape)
		add_child(body)
	queue_redraw()


func _add_wall(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	body.position = rect.get_center()
	body.add_child(shape)
	add_child(body)


func _draw() -> void:
	draw_rect(ARENA, Color(0.11, 0.12, 0.17))
	draw_rect(Rect2(ARENA.position.x, ARENA.end.y - 6.0, ARENA.size.x, 6.0), Color(0.25, 0.27, 0.35))
	for p in platform_rects:
		var r: Rect2 = p
		draw_rect(r, Color(0.28, 0.32, 0.45))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 4.0)), Color(0.55, 0.62, 0.85))
	draw_rect(ARENA, Color(0.4, 0.43, 0.55), false, 3.0)
