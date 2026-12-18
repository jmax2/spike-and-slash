class_name Boss
extends Dummy
## Il Muro Invalicabile, capitano della squadra avversaria (boss del girone).
##
## Schema: cammina verso il giocatore, poi alterna:
##  - MURO (BLOCK):   scudo alzato, la palla fa solo il 20% del danno.
##  - CARICA (WINDUP -> CHARGE -> RECOVER): segnale rosso con freccia, scatto fino al bordo dell'arena,
##    poi resta stordito e subisce il 150% del danno (finestra per punirlo).
##  - SERVIZIO (solo fase 2): lancia due palle a parabola verso il giocatore.
## Sotto il 50% degli HP entra in fase 2: tutto il 30% piu' veloce e compare il servizio.

enum State { WALK, BLOCK, WINDUP, CHARGE, RECOVER, SERVE_WINDUP }

const TITLE := "IL MURO INVALICABILE"
const HP := 260.0
const WALK_SPEED := 70.0
const CHARGE_SPEED := 650.0
const WALK_TIME := 2.2
const BLOCK_TIME := 2.2
const WINDUP_TIME := 0.9
const RECOVER_TIME := 1.1
const SERVE_WINDUP_TIME := 0.7
const SHIELD_FACTOR := 0.2
const STUN_FACTOR := 1.5
const CONTACT_DAMAGE := 15.0
const CHARGE_DAMAGE := 30.0
const PHASE2_RATIO := 0.5
const PHASE2_SPEEDUP := 1.3

var player: Player
var arena := Rect2()
var state: State = State.WALK
var phase2 := false

var _timer := WALK_TIME
var _charge_dir := 1.0
var _last_action := -1


func _init() -> void:
	body_size = Vector2(110.0, 150.0)
	max_hp = HP
	body_color = Color(0.55, 0.4, 0.75)
	respawns = false


func _ready() -> void:
	super()
	add_to_group("enemies")


## Lo scudo e lo stordimento modificano il danno, anche quello degli effetti dei perk.
func apply_damage(dmg: float, rally := 0, bounces := 0) -> void:
	if state == State.BLOCK:
		dmg *= SHIELD_FACTOR
	elif state == State.RECOVER:
		dmg *= STUN_FACTOR
	super(dmg, rally, bounces)


func _process(delta: float) -> void:
	super(delta)
	if dead or player == null or not is_instance_valid(player):
		return

	if not phase2 and hp <= max_hp * PHASE2_RATIO:
		phase2 = true
		body_color = Color(0.8, 0.35, 0.45)

	var dt := delta * (PHASE2_SPEEDUP if phase2 else 1.0)
	_timer -= dt

	match state:
		State.WALK:
			var dx := player.global_position.x - global_position.x
			if absf(dx) > 8.0:
				global_position.x += signf(dx) * WALK_SPEED * dt
			if _timer <= 0.0:
				_choose_action()
		State.BLOCK:
			if _timer <= 0.0:
				_enter(State.WALK, WALK_TIME)
		State.WINDUP:
			if _timer <= 0.0:
				state = State.CHARGE
		State.CHARGE:
			global_position.x += _charge_dir * CHARGE_SPEED * dt
			var half := body_size.x * 0.5
			var left := arena.position.x + half
			var right := arena.end.x - half
			if global_position.x <= left or global_position.x >= right:
				global_position.x = clampf(global_position.x, left, right)
				_enter(State.RECOVER, RECOVER_TIME)
		State.RECOVER:
			if _timer <= 0.0:
				_enter(State.WALK, WALK_TIME)
		State.SERVE_WINDUP:
			if _timer <= 0.0:
				_serve()
				_enter(State.WALK, WALK_TIME * 0.6)

	var player_rect := Rect2(player.global_position - Player.SIZE * 0.5, Player.SIZE)
	if player_rect.intersects(rect_global()):
		if state == State.CHARGE:
			player.take_damage(Tuning.num("boss_charge_damage", CHARGE_DAMAGE), global_position.x, "boss_charge")
		else:
			player.take_damage(Tuning.num("boss_contact_damage", CONTACT_DAMAGE), global_position.x, "boss")


func _enter(new_state: State, time: float) -> void:
	state = new_state
	_timer = time


func _choose_action() -> void:
	var options: Array[int] = [State.BLOCK, State.WINDUP]
	if phase2:
		options.append(State.SERVE_WINDUP)
	options.erase(_last_action)  # mai la stessa mossa due volte di fila
	var pick: int = options[randi() % options.size()]
	_last_action = pick
	match pick:
		State.BLOCK:
			_enter(State.BLOCK, BLOCK_TIME)
		State.WINDUP:
			_charge_dir = signf(player.global_position.x - global_position.x)
			if _charge_dir == 0.0:
				_charge_dir = 1.0
			_enter(State.WINDUP, WINDUP_TIME)
		State.SERVE_WINDUP:
			_enter(State.SERVE_WINDUP, SERVE_WINDUP_TIME)


## Due palle verso il giocatore con tempi di volo diversi: arrivano una dopo l'altra.
func _serve() -> void:
	for flight_time in [0.9, 1.3]:
		var p := Projectile.new()
		p.position = global_position + Vector2(0.0, -body_size.y * 0.25)
		p.player = player
		p.arena = arena
		var d := player.global_position - p.position
		var t: float = flight_time
		p.velocity = Vector2(d.x / t, (d.y - 0.5 * Projectile.GRAVITY * t * t) / t)
		get_parent().add_child(p)


func _draw() -> void:
	super()
	if dead:
		return
	var font := ThemeDB.fallback_font
	var r := Rect2(-body_size * 0.5, body_size)
	var label_pos := Vector2(-80.0, -body_size.y * 0.5 - 28.0)
	match state:
		State.BLOCK:
			draw_rect(r.grow(6.0), Color(0.4, 0.75, 1.0, 0.35))
			draw_rect(r.grow(6.0), Color(0.5, 0.85, 1.0), false, 4.0)
			draw_string(font, label_pos, "MURO!", HORIZONTAL_ALIGNMENT_CENTER, 160.0, 18, Color(0.6, 0.9, 1.0))
		State.WINDUP, State.SERVE_WINDUP:
			var pulse := 0.35 + 0.35 * (0.5 + 0.5 * sin(_timer * 30.0))
			draw_rect(r, Color(1.0, 0.2, 0.2, pulse))
			draw_string(font, label_pos, "ATTENZIONE!", HORIZONTAL_ALIGNMENT_CENTER, 160.0, 18, Color(1.0, 0.4, 0.4))
			if state == State.WINDUP:
				var x0 := _charge_dir * (body_size.x * 0.5 + 12.0)
				var x1 := _charge_dir * (body_size.x * 0.5 + 70.0)
				draw_line(Vector2(x0, 0.0), Vector2(x1, 0.0), Color(1.0, 0.4, 0.4), 6.0)
				draw_line(Vector2(x1, 0.0), Vector2(x1 - _charge_dir * 18.0, -14.0), Color(1.0, 0.4, 0.4), 6.0)
				draw_line(Vector2(x1, 0.0), Vector2(x1 - _charge_dir * 18.0, 14.0), Color(1.0, 0.4, 0.4), 6.0)
		State.RECOVER:
			draw_string(font, label_pos, "STORDITO!", HORIZONTAL_ALIGNMENT_CENTER, 160.0, 18, Color(1.0, 0.9, 0.3))
		_:
			pass
