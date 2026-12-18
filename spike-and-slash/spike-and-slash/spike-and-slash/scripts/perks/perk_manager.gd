class_name PerkManager
extends Node
## Perk guidati dai dati (data/perks.json).
##
## Due tipi di effetto, combinabili nello stesso perk:
##  - "stats":   modificatori numerici. Il valore e' moltiplicato per i livelli (stack) del perk e sommato.
##               Il gioco li legge con bonus("nome_statistica").
##  - "trigger": effetto lanciato da un evento di Events (ball_hit, ball_bounced, target_died),
##               con "filter" opzionale e "effect" ("burst" o "heal") con i suoi "params".
##               I params sono moltiplicati per i livelli del perk.
##
## Per aggiungere un perk basta una nuova voce nel JSON, a meno che serva un nuovo effetto o una nuova statistica.

const DATA_PATH := "res://data/perks.json"

var ball: Ball
var player: Player
var owned: Dictionary = {}   # id -> livelli (stack)
var role: Dictionary = {}    # ruolo scelto (data/roles.json): le sue "stats" si sommano a quelle dei perk

var _perks: Array = []
var _by_id: Dictionary = {}
var _loaded := false
var _last_hit := ""


func _ready() -> void:
	_ensure_loaded()
	Events.ball_hit.connect(_on_ball_hit)
	Events.ball_bounced.connect(_on_ball_bounced)
	Events.target_died.connect(_on_target_died)


func _exit_tree() -> void:
	Events.ball_hit.disconnect(_on_ball_hit)
	Events.ball_bounced.disconnect(_on_ball_bounced)
	Events.target_died.disconnect(_on_target_died)


func set_role(new_role: Dictionary) -> void:
	role = new_role


## Somma del valore di una statistica su ruolo e perk posseduti.
func bonus(stat: String) -> float:
	_ensure_loaded()
	var total := 0.0
	var role_stats: Dictionary = role.get("stats", {})
	if role_stats.has(stat):
		total += float(role_stats[stat])
	for id in owned:
		var stats: Dictionary = (_by_id[id] as Dictionary).get("stats", {})
		if stats.has(stat):
			total += float(stats[stat]) * int(owned[id])
	return total


func stacks(id: String) -> int:
	return int(owned.get(id, 0))


func perk(id: String) -> Dictionary:
	_ensure_loaded()
	return _by_id.get(id, {})


func add(id: String) -> void:
	_ensure_loaded()
	if not _by_id.has(id):
		push_warning("Perk sconosciuto: %s" % id)
		return
	var data: Dictionary = _by_id[id]
	var n := stacks(id)
	if n >= int(data.get("max_stacks", 1)):
		return
	owned[id] = n + 1
	var stats: Dictionary = data.get("stats", {})
	if stats.has("max_hp") and player != null:
		player.hp += float(stats["max_hp"])
		Events.player_hp_changed.emit(player.hp, player.max_hp())
	Events.perk_picked.emit(id)


## Estrae fino a "count" perk diversi che non hanno ancora raggiunto il livello massimo.
func roll_offers(count: int) -> Array:
	_ensure_loaded()
	var pool: Array = []
	for p in _perks:
		if stacks(str(p["id"])) < int(p.get("max_stacks", 1)):
			pool.append(p)
	pool.shuffle()
	return pool.slice(0, count)


func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Array:
		_perks = parsed
	else:
		push_error("%s non e' valido: atteso un array JSON" % DATA_PATH)
	for p in _perks:
		_by_id[str(p["id"])] = p


func _on_ball_hit(kind: String, rally: int) -> void:
	_last_hit = kind
	_run_triggers("ball_hit", {"kind": kind, "rally": rally, "last_hit": kind})


func _on_ball_bounced(surface: String, bounces: int) -> void:
	_run_triggers("ball_bounced", {"surface": surface, "bounces": bounces, "last_hit": _last_hit})


func _on_target_died(target: Node) -> void:
	if target.is_in_group("enemies"):
		_run_triggers("target_died", {})


func _run_triggers(event: String, ctx: Dictionary) -> void:
	for id in owned.keys():
		var data: Dictionary = _by_id[id]
		if not data.has("trigger"):
			continue
		var trig: Dictionary = data["trigger"]
		if str(trig.get("event", "")) != event:
			continue
		if not _matches(trig.get("filter", {}), ctx):
			continue
		_apply_effect(trig, int(owned[id]))


func _matches(filter: Dictionary, ctx: Dictionary) -> bool:
	for key in filter:
		if not ctx.has(key) or ctx[key] != filter[key]:
			return false
	return true


func _apply_effect(trig: Dictionary, levels: int) -> void:
	var params: Dictionary = trig.get("params", {})
	match str(trig.get("effect", "")):
		"burst":
			_burst(float(params.get("radius", 100.0)), float(params.get("damage", 5.0)) * levels)
		"heal":
			_heal(float(params.get("amount", 2.0)) * levels)
		_:
			push_warning("Effetto sconosciuto: %s" % str(trig.get("effect", "")))


func _burst(radius: float, damage: float) -> void:
	if ball == null:
		return
	var center := ball.global_position
	for t in get_tree().get_nodes_in_group("targets"):
		if not t.dead and t.overlaps_circle(center, radius):
			t.apply_damage(damage, ball.rally, ball.bounces)
	var fx := BurstFx.new()
	fx.radius = radius
	fx.position = center
	ball.get_parent().add_child(fx)


func _heal(amount: float) -> void:
	if player == null:
		return
	player.hp = minf(player.hp + amount, player.max_hp())
	Events.player_hp_changed.emit(player.hp, player.max_hp())
