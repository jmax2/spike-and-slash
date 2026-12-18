class_name Player
extends CharacterBody2D
## Giocatore: movimento, salto, colpo (alzata a terra / schiacciata in aria), richiamo, HP.
## Le statistiche base sono costanti; i perk le modificano tramite PerkManager.bonus().

const SPEED := 360.0
const JUMP_VELOCITY := -620.0
const GRAVITY := 1500.0

const HIT_RADIUS := 70.0
const HIT_COOLDOWN := 0.25
const RECALL_COOLDOWN := 3.0
const MIN_RECALL_COOLDOWN := 0.5
const POP_VELOCITY := Vector2(180.0, -720.0)  # x viene moltiplicata per la direzione
const SPIKE_SPEED := 950.0

const MAX_HP := 100.0
const INVULN_TIME := 1.0
const KNOCKBACK := Vector2(320.0, -300.0)
const KNOCKBACK_LOCK := 0.2

const COYOTE_TIME := 0.10
const JUMP_BUFFER := 0.12
const HIT_BUFFER := 0.15

# Movimento (valori modificabili in data/tuning.json)
const AIR_JUMPS := 1
const AIR_JUMP_MULT := 0.9
const DASH_SPEED := 760.0
const DASH_TIME := 0.16
const DASH_COOLDOWN := 1.4
const DASH_RECOVERY := 0.3        # dopo lo scatto: lento e senza colpi
const RECOVERY_SPEED_MULT := 0.35

const DROP_TIME := 0.3

const SIZE := Vector2(32.0, 64.0)

var ball: Ball
var perks: PerkManager
var facing := 1
var recall_timer := 0.0
var dash_cooldown := 0.0   # tempo residuo prima di poter scattare di nuovo
var recovering := 0.0      # tempo residuo di recupero dopo lo scatto
var air_jumps_left := 0
var hp := MAX_HP
var invuln := 0.0

var _hit_timer := 0.0
var _hit_buffer := 0.0
var _coyote := 0.0
var _dash_timer := 0.0
var _dash_dir := 1
var _jump_buffer := 0.0
var _drop_timer := 0.0
var _knock_timer := 0.0


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = SIZE
	shape.shape = rect
	add_child(shape)
	collision_mask = 3   # 1 = muri, 2 = piattaforme
	hp = max_hp()


func _perk(stat: String) -> float:
	return perks.bonus(stat) if perks != null else 0.0


func max_hp() -> float:
	return Tuning.num("player_max_hp", MAX_HP) + _perk("max_hp")


func hit_radius() -> float:
	return Tuning.num("hit_radius", HIT_RADIUS) + _perk("hit_radius")


func recall_cooldown() -> float:
	return maxf(RECALL_COOLDOWN * (1.0 + _perk("recall_cooldown_pct") / 100.0), MIN_RECALL_COOLDOWN)


func _physics_process(delta: float) -> void:
	_hit_timer = maxf(_hit_timer - delta, 0.0)
	recall_timer = maxf(recall_timer - delta, 0.0)
	invuln = maxf(invuln - delta, 0.0)
	_knock_timer = maxf(_knock_timer - delta, 0.0)

	dash_cooldown = maxf(dash_cooldown - delta, 0.0)
	# Scendere attraverso una piattaforma: S / freccia giu' mentre ci stai sopra.
	if _drop_timer > 0.0:
		_drop_timer -= delta
		if _drop_timer <= 0.0:
			collision_mask = 3
	elif Input.is_action_just_pressed("move_down") and is_on_floor() and _standing_on_platform():
		_drop_timer = Tuning.num("drop_time", DROP_TIME)
		collision_mask = 1
		position.y += 2.0
		velocity.y = 150.0
	recovering = maxf(recovering - delta, 0.0)

	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0.0:
		facing = 1 if dir > 0.0 else -1

	# Scatto: breve corsa orizzontale (anche in aria, senza gravita'). Dopo si resta lenti e senza colpi.
	if Input.is_action_just_pressed("dash") and _can_dash():
		_dash_dir = (1 if dir > 0.0 else -1) if dir != 0.0 else facing
		facing = _dash_dir
		_dash_timer = Tuning.num("dash_time", DASH_TIME)
		dash_cooldown = Tuning.num("dash_cooldown", DASH_COOLDOWN)
		Events.player_dashed.emit()

	if _dash_timer > 0.0:
		_dash_timer -= delta
		velocity = Vector2(_dash_dir * Tuning.num("dash_speed", DASH_SPEED), 0.0)
		if _dash_timer <= 0.0:
			recovering = Tuning.num("dash_recovery", DASH_RECOVERY)
			velocity.x *= 0.3
	else:
		if _knock_timer <= 0.0:
			var speed := SPEED * (1.0 + _perk("speed_pct") / 100.0)
			if recovering > 0.0:
				speed *= Tuning.num("recovery_speed_mult", RECOVERY_SPEED_MULT)
			velocity.x = dir * speed

		# Salto con "coyote time" (poco dopo aver lasciato il suolo), buffer (premuto poco prima di atterrare)
		# e doppio salto in aria.
		if is_on_floor():
			_coyote = Tuning.num("coyote_time", COYOTE_TIME)
			air_jumps_left = int(Tuning.num("air_jumps", AIR_JUMPS))
		else:
			_coyote = maxf(_coyote - delta, 0.0)
			velocity.y += GRAVITY * delta
		var jump_mult := 1.0 + _perk("jump_pct") / 100.0
		if Input.is_action_just_pressed("jump") and recovering <= 0.0:
			if _coyote <= 0.0 and not is_on_floor() and air_jumps_left > 0:
				air_jumps_left -= 1
				velocity.y = JUMP_VELOCITY * jump_mult * Tuning.num("air_jump_mult", AIR_JUMP_MULT)
				_jump_buffer = 0.0
				Events.player_air_jumped.emit()
			else:
				_jump_buffer = Tuning.num("jump_buffer", JUMP_BUFFER)
		else:
			_jump_buffer = maxf(_jump_buffer - delta, 0.0)
		if _jump_buffer > 0.0 and _coyote > 0.0:
			velocity.y = JUMP_VELOCITY * jump_mult
			_jump_buffer = 0.0
			_coyote = 0.0

	move_and_slide()

	# Colpo con buffer: se premi un attimo prima che la palla sia a portata, il colpo parte appena ci arriva.
	# Durante il recupero dopo lo scatto non si colpisce.
	if Input.is_action_just_pressed("hit"):
		_hit_buffer = Tuning.num("hit_buffer", HIT_BUFFER)
	if recovering > 0.0:
		_hit_buffer = 0.0
	if _hit_buffer > 0.0:
		if _hit_timer <= 0.0 and _try_hit():
			_hit_buffer = 0.0
		else:
			_hit_buffer -= delta
			if _hit_buffer <= 0.0:
				_hit_timer = maxf(_hit_timer, HIT_COOLDOWN)
				Events.hit_missed.emit()
	if Input.is_action_just_pressed("recall"):
		_try_recall()

	queue_redraw()


## Chiamata dai nemici. Ignorata durante l'invulnerabilita' o se gia' morto.
func take_damage(amount: float, from_x: float, source: String = "") -> void:
	if invuln > 0.0 or hp <= 0.0:
		return
	var applied := minf(amount, hp)
	hp = maxf(hp - amount, 0.0)
	invuln = Tuning.num("player_invuln_time", INVULN_TIME) + _perk("invuln_time")
	var away := 1.0 if global_position.x >= from_x else -1.0
	velocity = Vector2(KNOCKBACK.x * away, KNOCKBACK.y)
	_knock_timer = KNOCKBACK_LOCK
	_dash_timer = 0.0
	Events.player_damaged.emit(applied, source)
	Events.player_hp_changed.emit(hp, max_hp())
	if hp <= 0.0:
		Events.player_died.emit()


## Prova a colpire la palla. Restituisce true se l'ha colpita.
func _try_hit() -> bool:
	if ball == null:
		return false
	if global_position.distance_to(ball.global_position) > hit_radius() + Ball.RADIUS:
		return false
	_hit_timer = HIT_COOLDOWN
	if is_on_floor():
		ball.hit(Vector2(POP_VELOCITY.x * facing, POP_VELOCITY.y), "pop")
	else:
		var aim := Vector2(facing, 1.1).normalized()
		ball.hit(aim * SPIKE_SPEED * (1.0 + _perk("spike_speed_pct") / 100.0), "spike")
	return true


func _standing_on_platform() -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i).get_collider()
		if c is Node and (c as Node).is_in_group("platforms"):
			return true
	return false


func _can_dash() -> bool:
	return dash_cooldown <= 0.0 and recovering <= 0.0 and _dash_timer <= 0.0 and _knock_timer <= 0.0


func _try_recall() -> void:
	if ball == null or recall_timer > 0.0:
		return
	recall_timer = recall_cooldown()
	ball.recall_to(global_position.x + facing * 50.0)


func _draw() -> void:
	var blink := invuln > 0.0 and int(invuln * 20.0) % 2 == 0
	var alpha := 0.35 if blink else 1.0
	var body := Color(0.3, 0.8, 0.6, alpha)
	if _dash_timer > 0.0:
		body = Color(0.7, 1.0, 0.9, alpha)
		for i in 3:
			draw_rect(Rect2(-SIZE * 0.5 - Vector2(_dash_dir * 16.0 * (i + 1), 0.0), SIZE), Color(0.3, 0.8, 0.6, 0.18))
	elif recovering > 0.0:
		body = Color(0.75, 0.7, 0.35, alpha)   # esposto: lento e senza colpi
	draw_rect(Rect2(-SIZE * 0.5, SIZE), body)
	draw_rect(Rect2(facing * 10.0 - 4.0, -20.0, 8.0, 8.0), Color(0.05, 0.1, 0.1, alpha))
	if _hit_timer > 0.0:
		var ring := _hit_timer / HIT_COOLDOWN
		draw_arc(Vector2.ZERO, hit_radius(), 0.0, TAU, 48, Color(1, 1, 1, ring * 0.5), 2.0)
