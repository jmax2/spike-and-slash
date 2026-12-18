class_name RunController
extends Node
## Gestisce il girone: 3 partite (stanze) a ondate, punteggio, scelta dei perk e passaggio tra le stanze.
##
## Flusso: [scelta ruolo] -> [scelta perk iniziale] -> partita (ondate) -> riepilogo -> scelta perk -> partita ... -> girone completato.
## Punti: ogni kill vale KILL_POINTS * moltiplicatore base del rally al momento del colpo
## (i perk non cambiano i punti). A fine partita: bonus partita + bonus HP residui.

enum Phase { WAVE, BETWEEN_WAVES, ROOM_CLEAR, PERK_CHOICE, RUN_COMPLETE, ROLE_CHOICE }

## Nemici per ondata, partita per partita. "boss" = ondata del boss (si vince sconfiggendolo).
const ROOMS: Array = [[3, 4], [4, 6], [5, 7, "boss"]]
const BOSS_POINTS := 1000
const START_WITH_ROLE_CHOICE := true   # scelta del ruolo a inizio run
const START_WITH_PERK := true   # scelta di un perk prima della prima partita
const OFFER_COUNT := 3
const KILL_POINTS := 100.0
const ROOM_BONUS := 300
const HP_BONUS_PER_HP := 2
const HEAL_BETWEEN_ROOMS := 25.0
const SPAWN_GAP := 0.8
const WAVE_DELAY := 2.0
const SPEED_STEP := 0.1       # ogni partita i Runner sono il 10% piu' veloci
const RANK_GOLD := 6000
const RANK_SILVER := 4500

var arena := Rect2()
var player: Player
var ball: Ball
var perks: PerkManager
var player_start := Vector2.ZERO

var phase: Phase = Phase.WAVE
var room_index := 0
var wave_index := 0
var total_score := 0
var room_score := 0
var room_scores: Array[int] = []
var summary := {}
var offers: Array = []
var boss: Boss
var roles: Array = []
var role_id := ""
var new_unlocks: Array = []   # ruoli sbloccati da questa run (mostrati a fine run)

var _run_started := false
var _finished := false
var _to_spawn := 0
var _spawn_timer := 0.0
var _delay := 0.0
var _last_rally := 1


func _ready() -> void:
	Events.damage_dealt.connect(_on_damage_dealt)
	Events.target_died.connect(_on_target_died)
	RoleDB.check_unlocks()  # sblocca i ruoli "default" (e quelli gia' meritati)
	roles = RoleDB.all()
	if START_WITH_ROLE_CHOICE and perks != null and not roles.is_empty():
		phase = Phase.ROLE_CHOICE
	else:
		_after_role()


func _exit_tree() -> void:
	Events.damage_dealt.disconnect(_on_damage_dealt)
	Events.target_died.disconnect(_on_target_died)


func _process(delta: float) -> void:
	match phase:
		Phase.WAVE:
			_update_wave(delta)
		Phase.BETWEEN_WAVES:
			_delay -= delta
			if _delay <= 0.0:
				_start_wave()
		_:
			pass


## Ondate per partita (da data/tuning.json, altrimenti ROOMS).
func rooms() -> Array:
	var r: Variant = Tuning.value("rooms", ROOMS)
	return r if (r is Array and not (r as Array).is_empty()) else ROOMS


func room_count() -> int:
	return rooms().size()


func wave_count() -> int:
	return (rooms()[room_index] as Array).size()


## Nemici ancora da affrontare in questa ondata (vivi + non ancora comparsi).
func enemies_left() -> int:
	var n := _to_spawn
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.dead:
			n += 1
	return n


func rank() -> String:
	if total_score >= RANK_GOLD:
		return "ORO"
	if total_score >= RANK_SILVER:
		return "ARGENTO"
	return "BRONZO"


## Chiamata dall'HUD quando il giocatore sceglie un ruolo (indice 0-2). I ruoli bloccati si ignorano.
func pick_role(index: int) -> void:
	if phase != Phase.ROLE_CHOICE or index < 0 or index >= roles.size():
		return
	var r: Dictionary = roles[index]
	if not SaveGame.is_unlocked(str(r["id"])):
		return
	role_id = str(r["id"])
	perks.set_role(r)
	player.hp = player.max_hp()
	SaveGame.set_last_role(role_id)
	_after_role()


func _after_role() -> void:
	if START_WITH_PERK and perks != null:
		begin_perk_choice()
	else:
		_run_started = true
		_start_wave()


## Registra la fine del girone nel salvataggio e sblocca i ruoli meritati.
## completed=false se il giocatore e' morto.
func finish_run(completed: bool) -> void:
	if _finished:
		return
	_finished = true
	SaveGame.record_run(total_score, rank() if completed else "", completed)
	new_unlocks = RoleDB.check_unlocks()
	Events.run_finished.emit(completed)


## Estrae le carte da offrire. Se non ce ne sono (tutti i perk al massimo) si prosegue subito.
func begin_perk_choice() -> void:
	offers = perks.roll_offers(OFFER_COUNT) if perks != null else []
	if offers.is_empty():
		_advance()
	else:
		phase = Phase.PERK_CHOICE


## Chiamata dall'HUD quando il giocatore sceglie una carta (indice 0-2).
func pick(index: int) -> void:
	if phase != Phase.PERK_CHOICE or index < 0 or index >= offers.size():
		return
	perks.add(str((offers[index] as Dictionary)["id"]))
	offers = []
	_advance()


func _advance() -> void:
	if not _run_started:
		_run_started = true
		_start_wave()
	else:
		next_room()


func next_room() -> void:
	room_index += 1
	wave_index = 0
	room_score = 0
	player.global_position = player_start
	player.velocity = Vector2.ZERO
	player.hp = minf(player.hp + Tuning.num("heal_between_rooms", HEAL_BETWEEN_ROOMS), player.max_hp())
	player.invuln = 1.0
	Events.player_hp_changed.emit(player.hp, player.max_hp())
	ball.recall_to(player_start.x + 150.0)
	_start_wave()


func is_boss_wave(index: int) -> bool:
	return (rooms()[room_index] as Array)[index] is String


func _start_wave() -> void:
	if is_boss_wave(wave_index):
		_to_spawn = 0
		_spawn_boss()
	else:
		_to_spawn = int((rooms()[room_index] as Array)[wave_index])
		_spawn_timer = 0.5
	phase = Phase.WAVE


func _spawn_boss() -> void:
	var b := Boss.new()
	b.player = player
	b.arena = arena
	b.position = Vector2(arena.end.x - 120.0, arena.end.y - b.body_size.y * 0.5)
	get_parent().add_child(b)
	boss = b


func _update_wave(delta: float) -> void:
	if _to_spawn > 0:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_runner()
			_to_spawn -= 1
			_spawn_timer = SPAWN_GAP
	elif enemies_left() == 0:
		_wave_cleared()


func _wave_cleared() -> void:
	wave_index += 1
	if wave_index >= wave_count():
		_room_cleared()
	else:
		phase = Phase.BETWEEN_WAVES
		_delay = WAVE_DELAY


func _room_cleared() -> void:
	for p in get_tree().get_nodes_in_group("projectiles"):
		p.queue_free()
	var hp_bonus := int(player.hp) * HP_BONUS_PER_HP
	total_score += ROOM_BONUS + hp_bonus
	var room_total := room_score + ROOM_BONUS + hp_bonus
	summary = {"kills": room_score, "clear": ROOM_BONUS, "hp": hp_bonus, "total": room_total}
	room_scores.append(room_total)
	var last := room_index >= room_count() - 1
	if last:
		finish_run(true)
	phase = Phase.RUN_COMPLETE if last else Phase.ROOM_CLEAR
	Events.room_cleared.emit(room_index, last)


func _spawn_runner() -> void:
	var r := Runner.new()
	r.player = player
	r.speed_mult = 1.0 + SPEED_STEP * room_index
	var from_left := randf() < 0.5
	var x := arena.position.x + 30.0 if from_left else arena.end.x - 30.0
	r.position = Vector2(x, arena.end.y - r.body_size.y * 0.5)
	get_parent().add_child(r)


func _on_damage_dealt(_target: Node, _amount: float, rally: int, _bounces: int) -> void:
	_last_rally = rally


func _on_target_died(target: Node) -> void:
	if not target.is_in_group("enemies"):
		return
	var mult := 1.0 + Ball.RALLY_STEP * maxf(float(_last_rally - 1), 0.0)
	var points := roundi(KILL_POINTS * mult)
	if target is Boss:
		points = BOSS_POINTS
	room_score += points
	total_score += points
