class_name Hud
extends CanvasLayer
## HUD: barra HP, rally, stato della partita, cooldown del richiamo, perk posseduti, marcatore della palla ferma
## e schermate di scelta perk / fine partita / girone / game over.

var ball: Ball
var player: Player
var run: RunController
var menu: PauseMenu
var game_over := false

var _canvas := Control.new()
var _sel := 0              # carta evidenziata nelle scelte (ruolo/perk)
var _phase_seen := -1

const CARD_W := 300.0
const CARD_GAP := 40.0
const CARD_Y := 210.0
const CARD_H := 330.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # deve funzionare anche a gioco in pausa
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.draw.connect(_on_draw)
	Events.player_died.connect(_on_player_died)
	Events.room_cleared.connect(_on_room_cleared)
	if run != null and (run.phase == RunController.Phase.ROLE_CHOICE or run.phase == RunController.Phase.PERK_CHOICE):
		get_tree().paused = true  # scelte iniziali (ruolo, perk)


func _exit_tree() -> void:
	if Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)
	if Events.room_cleared.is_connected(_on_room_cleared):
		Events.room_cleared.disconnect(_on_room_cleared)


func _process(_delta: float) -> void:
	_canvas.queue_redraw()
	if run == null:
		return
	# Con il menu di pausa aperto (o appena chiuso) gli input non arrivano alle schermate sotto.
	if menu != null and (menu.is_open() or Engine.get_process_frames() <= menu.closed_frame + 1):
		return
	if run.phase != _phase_seen:
		_phase_seen = run.phase
		_sel = _initial_selection()
	var finished := game_over or run.phase == RunController.Phase.RUN_COMPLETE
	if finished and Input.is_action_just_pressed("restart"):
		get_tree().paused = false
		get_tree().reload_current_scene()
	elif run.phase == RunController.Phase.ROOM_CLEAR and Input.is_action_just_pressed("continue"):
		run.begin_perk_choice()
		if run.phase != RunController.Phase.PERK_CHOICE:
			get_tree().paused = false  # nessun perk da offrire: si prosegue
	elif run.phase == RunController.Phase.ROLE_CHOICE:
		if Input.is_action_just_pressed("debug_unlock"):
			RoleDB.unlock_all()
		_move_selection(run.roles.size())
		if InputSetup.nav_accept():
			_confirm_role(_sel)
		for i in run.roles.size():
			if Input.is_action_just_pressed("pick_%d" % (i + 1)):
				_confirm_role(i)
				break
	elif run.phase == RunController.Phase.PERK_CHOICE:
		_move_selection(run.offers.size())
		if InputSetup.nav_accept():
			_confirm_perk(_sel)
		for i in run.offers.size():
			if Input.is_action_just_pressed("pick_%d" % (i + 1)):
				_confirm_perk(i)
				break


## Carta evidenziata all'ingresso in una scelta: l'ultimo ruolo usato (se sbloccato), altrimenti la prima.
func _initial_selection() -> int:
	if run.phase == RunController.Phase.ROLE_CHOICE:
		SaveGame.ensure_loaded()
		var last := str(SaveGame.data["last_role"])
		for i in run.roles.size():
			if str(run.roles[i]["id"]) == last and SaveGame.is_unlocked(last):
				return i
		for i in run.roles.size():
			if SaveGame.is_unlocked(str(run.roles[i]["id"])):
				return i
	return 0


func _move_selection(n: int) -> void:
	if n <= 0:
		return
	if InputSetup.nav_left():
		_sel = (_sel - 1 + n) % n
	if InputSetup.nav_right():
		_sel = (_sel + 1) % n


func _confirm_role(i: int) -> void:
	run.pick_role(i)  # i ruoli bloccati vengono ignorati
	if run.phase != RunController.Phase.ROLE_CHOICE and run.phase != RunController.Phase.PERK_CHOICE:
		get_tree().paused = false


func _confirm_perk(i: int) -> void:
	if i < 0 or i >= run.offers.size():
		return
	get_tree().paused = false
	run.pick(i)


func _card_rect(i: int, n: int) -> Rect2:
	var x0 := (_canvas.size.x - (n * CARD_W + (n - 1) * CARD_GAP)) * 0.5
	return Rect2(x0 + i * (CARD_W + CARD_GAP), CARD_Y, CARD_W, CARD_H)


func _card_at(pos: Vector2, n: int) -> int:
	for i in n:
		if _card_rect(i, n).has_point(pos):
			return i
	return -1


## Mouse nelle scelte: il passaggio evidenzia la carta, il clic la sceglie.
func _input(event: InputEvent) -> void:
	if run == null or (menu != null and menu.is_open()):
		return
	var n := 0
	if run.phase == RunController.Phase.ROLE_CHOICE:
		n = run.roles.size()
	elif run.phase == RunController.Phase.PERK_CHOICE:
		n = run.offers.size()
	if n == 0:
		return
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		var i := _card_at(_canvas.get_local_mouse_position(), n)
		if i < 0:
			return
		_sel = i
		if event is InputEventMouseButton:
			if run.phase == RunController.Phase.ROLE_CHOICE:
				_confirm_role(i)
			else:
				_confirm_perk(i)


func _on_player_died() -> void:
	game_over = true
	get_tree().paused = true
	if run != null:
		run.finish_run(false)


func _on_room_cleared(_room_index: int, _is_last: bool) -> void:
	get_tree().paused = true


func _center(text: String, y: float, font_size: int, color: Color) -> void:
	var size := _canvas.size
	_canvas.draw_string(ThemeDB.fallback_font, Vector2(0.0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, color)


func _on_draw() -> void:
	if ball == null or player == null or run == null:
		return
	var font := ThemeDB.fallback_font

	# Barra HP
	var max_hp := player.max_hp()
	var hp_ratio := clampf(player.hp / max_hp, 0.0, 1.0)
	_canvas.draw_rect(Rect2(60.0, 10.0, 300.0, 20.0), Color(0, 0, 0, 0.6))
	_canvas.draw_rect(Rect2(60.0, 10.0, 300.0 * hp_ratio, 20.0), Color(0.85, 0.3, 0.3))
	_canvas.draw_string(font, Vector2(68.0, 26.0), "HP %d / %d" % [ceili(player.hp), int(max_hp)], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color.WHITE)

	# Stato della partita
	var status := "Partita %d/%d  -  Ondata %d/%d  -  Nemici %d  -  Punti %d" % [
		run.room_index + 1, run.room_count(),
		mini(run.wave_index + 1, run.wave_count()), run.wave_count(),
		run.enemies_left(), run.total_score
	]
	_canvas.draw_string(font, Vector2(380.0, 27.0), status, HORIZONTAL_ALIGNMENT_RIGHT, 860.0, 18, Color(0.9, 0.9, 0.95))

	# Rally (grande, in alto nell'arena)
	if ball.rally > 0:
		var txt := "RALLY %d   x%.2f" % [ball.rally, ball.rally_multiplier()]
		_canvas.draw_string(font, Vector2(340.0, 100.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 600.0, 44, Color(1.0, 0.8, 0.3, 0.85))

	# Ondata in arrivo
	if run.phase == RunController.Phase.BETWEEN_WAVES:
		if run.is_boss_wave(run.wave_index):
			_center("BOSS", 290.0, 60, Color(0.95, 0.4, 0.4))
			_center(Boss.TITLE, 340.0, 28, Color(1, 1, 1, 0.9))
		else:
			_center("ONDATA %d" % (run.wave_index + 1), 300.0, 40, Color(1, 1, 1, 0.8))

	# Barra del boss
	if is_instance_valid(run.boss) and not run.boss.dead:
		var boss_ratio := clampf(run.boss.hp / run.boss.max_hp, 0.0, 1.0)
		var bar_color := Color(0.8, 0.35, 0.45) if run.boss.phase2 else Color(0.6, 0.45, 0.85)
		_canvas.draw_string(font, Vector2(390.0, 54.0), Boss.TITLE, HORIZONTAL_ALIGNMENT_CENTER, 500.0, 14, Color(0.9, 0.9, 0.95))
		_canvas.draw_rect(Rect2(390.0, 60.0, 500.0, 14.0), Color(0, 0, 0, 0.6))
		_canvas.draw_rect(Rect2(390.0, 60.0, 500.0 * boss_ratio, 14.0), bar_color)

	# Suggerimento menu
	_canvas.draw_string(font, Vector2(52.0, 62.0), "Esc: pausa e regole", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(0.6, 0.64, 0.78, 0.8))

	# Scatto
	var dash_total := Tuning.num("dash_cooldown", Player.DASH_COOLDOWN)
	var dash_ratio := 1.0 - player.dash_cooldown / maxf(dash_total, 0.01)
	var dash_color := Color(0.4, 0.8, 0.95) if player.dash_cooldown <= 0.0 else Color(0.5, 0.55, 0.7)
	_canvas.draw_rect(Rect2(400.0, 694.0, 120.0, 12.0), Color(0, 0, 0, 0.6))
	_canvas.draw_rect(Rect2(400.0, 694.0, 120.0 * clampf(dash_ratio, 0.0, 1.0), 12.0), dash_color)
	_canvas.draw_string(font, Vector2(528.0, 705.0), "Scatto (L)", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color(0.8, 0.82, 0.9))

	# Richiamo
	var ready_ratio := 1.0 - player.recall_timer / player.recall_cooldown()
	var recall_color := Color(0.4, 0.9, 0.5) if player.recall_timer <= 0.0 else Color(0.5, 0.55, 0.7)
	_canvas.draw_rect(Rect2(60.0, 694.0, 200.0, 12.0), Color(0, 0, 0, 0.6))
	_canvas.draw_rect(Rect2(60.0, 694.0, 200.0 * clampf(ready_ratio, 0.0, 1.0), 12.0), recall_color)
	_canvas.draw_string(font, Vector2(270.0, 705.0), "Richiamo (K)", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color(0.8, 0.82, 0.9))

	# Ruolo e perk posseduti
	var info := PackedStringArray()
	if run.role_id != "":
		info.append("Ruolo: %s" % str(RoleDB.by_id(run.role_id).get("name", run.role_id)))
	if run.perks != null and not run.perks.owned.is_empty():
		var parts := PackedStringArray()
		for id in run.perks.owned:
			parts.append("%s x%d" % [str(run.perks.perk(str(id)).get("name", id)), int(run.perks.owned[id])])
		info.append("Perk: " + ", ".join(parts))
	if not info.is_empty():
		_canvas.draw_string(font, Vector2(640.0, 705.0), "   -   ".join(info), HORIZONTAL_ALIGNMENT_RIGHT, 600.0, 14, Color(1.0, 0.85, 0.5))

	# Marcatore sulla palla ferma
	if ball.state == Ball.State.REST:
		var t := Time.get_ticks_msec() / 1000.0
		var r := Ball.RADIUS + 8.0 + 4.0 * sin(t * 6.0)
		_canvas.draw_arc(ball.global_position, r, 0.0, TAU, 32, Color(1, 1, 1, 0.55), 2.0)

	if game_over:
		_draw_game_over()
	elif run.phase == RunController.Phase.ROOM_CLEAR:
		_draw_room_clear()
	elif run.phase == RunController.Phase.ROLE_CHOICE:
		_draw_role_choice()
	elif run.phase == RunController.Phase.PERK_CHOICE:
		_draw_perk_choice()
	elif run.phase == RunController.Phase.RUN_COMPLETE:
		_draw_run_complete()


func _dim() -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color(0, 0, 0, 0.7))


func _draw_game_over() -> void:
	_dim()
	_center("GAME OVER", 340.0, 56, Color(0.95, 0.35, 0.35))
	_center("Punti: %d   -   premi R per ricominciare (Esc: menu)" % run.total_score, 390.0, 22, Color.WHITE)
	_draw_new_unlocks(440.0)


func _draw_room_clear() -> void:
	_dim()
	_center("PARTITA %d VINTA" % (run.room_index + 1), 220.0, 48, Color(0.5, 0.95, 0.6))
	var s: Dictionary = run.summary
	_center("Kill (con rally)   +%d" % int(s["kills"]), 300.0, 24, Color.WHITE)
	_center("Bonus partita   +%d" % int(s["clear"]), 335.0, 24, Color.WHITE)
	_center("Bonus HP   +%d" % int(s["hp"]), 370.0, 24, Color.WHITE)
	_center("Totale partita   %d" % int(s["total"]), 420.0, 28, Color(1.0, 0.85, 0.4))
	_center("Totale girone   %d" % run.total_score, 460.0, 28, Color(1.0, 0.85, 0.4))
	_center("premi INVIO per scegliere un potenziamento", 530.0, 22, Color(0.8, 0.82, 0.9))


func _draw_perk_choice() -> void:
	_dim()
	var font := ThemeDB.fallback_font
	var gold := Color(1.0, 0.85, 0.4)
	_center("SCEGLI UN POTENZIAMENTO", 140.0, 40, gold)
	_center("frecce per scegliere, INVIO per confermare   (o tasti 1-3, o clic)", 180.0, 20, Color(0.8, 0.82, 0.9))

	var n := run.offers.size()
	var card_w := CARD_W
	for i in n:
		var perk: Dictionary = run.offers[i]
		var rect := _card_rect(i, n)
		var x := rect.position.x
		var picked := i == _sel
		_canvas.draw_rect(rect, Color(0.2, 0.22, 0.34) if picked else Color(0.13, 0.14, 0.21))
		_canvas.draw_rect(rect, gold if picked else Color(0.45, 0.5, 0.75), false, 4.0 if picked else 2.0)
		_canvas.draw_string(font, Vector2(x, 262.0), "[%d]" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, card_w, 22, gold)
		_canvas.draw_string(font, Vector2(x, 308.0), str(perk["name"]), HORIZONTAL_ALIGNMENT_CENTER, card_w, 24, Color.WHITE)
		_canvas.draw_multiline_string(font, Vector2(x + 18.0, 352.0), str(perk["desc"]), HORIZONTAL_ALIGNMENT_LEFT, card_w - 36.0, 18, -1, Color(0.85, 0.87, 0.95))
		var have := run.perks.stacks(str(perk["id"]))
		var level := "Nuovo" if have == 0 else "Livello %d -> %d" % [have, have + 1]
		_canvas.draw_string(font, Vector2(x, 494.0), "%s   (max %d)" % [level, int(perk.get("max_stacks", 1))], HORIZONTAL_ALIGNMENT_CENTER, card_w, 16, Color(0.6, 0.65, 0.85))


func _draw_run_complete() -> void:
	_dim()
	_center("GIRONE COMPLETATO", 190.0, 52, Color(0.5, 0.95, 0.6))
	var y := 270.0
	for i in run.room_scores.size():
		_center("Partita %d   %d" % [i + 1, run.room_scores[i]], y, 24, Color.WHITE)
		y += 35.0
	_center("Totale   %d" % run.total_score, y + 15.0, 32, Color(1.0, 0.85, 0.4))
	_center("Classifica: %s" % run.rank(), y + 65.0, 36, Color(1.0, 0.85, 0.4))
	var next_y := _draw_new_unlocks(y + 110.0)
	_center("premi R per rigiocare", next_y + 20.0, 22, Color(0.8, 0.82, 0.9))


## Elenca i ruoli sbloccati da questa run. Restituisce la y della riga successiva.
func _draw_new_unlocks(y: float) -> float:
	for id in run.new_unlocks:
		var role_name := str(RoleDB.by_id(str(id)).get("name", id))
		_center("NUOVO RUOLO SBLOCCATO: %s" % role_name, y, 26, Color(0.5, 0.95, 0.6))
		y += 36.0
	return y


func _draw_role_choice() -> void:
	_dim()
	var font := ThemeDB.fallback_font
	var gold := Color(1.0, 0.85, 0.4)
	_center("SCEGLI IL TUO RUOLO", 140.0, 40, gold)
	_center("frecce per scegliere, INVIO per confermare   (o tasti 1-3, o clic)   -   F2: sblocca tutti, solo per prove", 180.0, 20, Color(0.8, 0.82, 0.9))

	var n := run.roles.size()
	var card_w := CARD_W
	for i in n:
		var role: Dictionary = run.roles[i]
		var open := SaveGame.is_unlocked(str(role["id"]))
		var rect := _card_rect(i, n)
		var x := rect.position.x
		var picked := i == _sel
		var text_color := Color.WHITE if open else Color(0.5, 0.52, 0.6)
		var fill := Color(0.13, 0.14, 0.21) if open else Color(0.1, 0.1, 0.14)
		if picked:
			fill = Color(0.2, 0.22, 0.34) if open else Color(0.14, 0.14, 0.2)
		_canvas.draw_rect(rect, fill)
		var border := Color(0.45, 0.5, 0.75) if open else Color(0.3, 0.3, 0.38)
		_canvas.draw_rect(rect, (gold if open else Color(0.7, 0.4, 0.4)) if picked else border, false, 4.0 if picked else 2.0)
		_canvas.draw_string(font, Vector2(x, 262.0), "[%d]" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, card_w, 22, gold if open else text_color)
		_canvas.draw_string(font, Vector2(x, 308.0), str(role["name"]), HORIZONTAL_ALIGNMENT_CENTER, card_w, 26, text_color)
		_canvas.draw_multiline_string(font, Vector2(x + 18.0, 352.0), str(role["desc"]), HORIZONTAL_ALIGNMENT_LEFT, card_w - 36.0, 18, -1, Color(0.85, 0.87, 0.95) if open else text_color)
		if not open:
			_canvas.draw_string(font, Vector2(x + 18.0, 490.0), "BLOCCATO", HORIZONTAL_ALIGNMENT_LEFT, card_w - 36.0, 16, Color(0.95, 0.45, 0.45))
			_canvas.draw_multiline_string(font, Vector2(x + 18.0, 512.0), str(role.get("unlock_text", "")), HORIZONTAL_ALIGNMENT_LEFT, card_w - 36.0, 14, 2, Color(0.8, 0.6, 0.6))

	SaveGame.ensure_loaded()
	var best := str(SaveGame.data["best_rank"])
	var record := "Record: %d   -   Classifica migliore: %s   -   Gironi completati: %d" % [
		int(SaveGame.data["best_score"]), best if best != "" else "-", int(SaveGame.data["runs_completed"])
	]
	_center(record, 580.0, 18, Color(0.7, 0.75, 0.9))
