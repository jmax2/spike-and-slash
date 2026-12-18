class_name PlaytestLog
extends Node
## Registro di playtest: una riga per girone in user://playtest.csv.
## Serve a capire dove si perde (nemici, palla mancata, boss) con numeri e non a sensazione.
## Si scrive a fine girone (completato o morto) o quando si esce/riavvia a meta' ("abbandonato").

const HEADER := "data,ruolo,esito,partita,ondata,punti,classifica,tempo_s,colpi,mancati,rally_max,kill,danni_totali,danni_runner,danni_boss,danni_proiettili,causa_morte,perk"

static var path := "user://playtest.csv"

var run: RunController
var perks: PerkManager

var _time := 0.0
var _hits := 0
var _whiffs := 0
var _max_rally := 0
var _kills := 0
var _dmg := {"runner": 0.0, "boss": 0.0, "projectile": 0.0}
var _dmg_total := 0.0
var _last_source := ""
var _written := false


func _ready() -> void:
	Events.ball_hit.connect(_on_ball_hit)
	Events.hit_missed.connect(_on_missed)
	Events.player_damaged.connect(_on_damaged)
	Events.target_died.connect(_on_target_died)
	Events.run_finished.connect(_on_run_finished)


func _exit_tree() -> void:
	Events.ball_hit.disconnect(_on_ball_hit)
	Events.hit_missed.disconnect(_on_missed)
	Events.player_damaged.disconnect(_on_damaged)
	Events.target_died.disconnect(_on_target_died)
	Events.run_finished.disconnect(_on_run_finished)
	# Uscita a meta' girone (R o chiusura finestra): registra solo se si e' giocato davvero.
	if not _written and (_hits > 0 or _whiffs > 0):
		_write("abbandonato")


func _process(delta: float) -> void:
	if run != null and run.phase in [RunController.Phase.WAVE, RunController.Phase.BETWEEN_WAVES]:
		_time += delta


func _on_ball_hit(_kind: String, rally: int) -> void:
	_hits += 1
	_max_rally = maxi(_max_rally, rally)


func _on_missed() -> void:
	_whiffs += 1


func _on_damaged(amount: float, source: String) -> void:
	_dmg_total += amount
	_last_source = source
	var key := "boss" if source.begins_with("boss") else source
	if _dmg.has(key):
		_dmg[key] += amount


func _on_target_died(target: Node) -> void:
	if target.is_in_group("enemies"):
		_kills += 1


func _on_run_finished(completed: bool) -> void:
	_write("completato" if completed else "morto")


func _write(result: String) -> void:
	if _written:
		return
	_written = true
	var is_new := not FileAccess.file_exists(path)
	var f := FileAccess.open(path, FileAccess.READ_WRITE if not is_new else FileAccess.WRITE)
	if f == null:
		push_warning("Impossibile scrivere il log di playtest: %s" % path)
		return
	f.seek_end()
	if is_new:
		f.store_line(HEADER)
	var perk_names: Array = []
	if perks != null:
		for id in perks.owned:
			perk_names.append("%s x%d" % [id, int(perks.owned[id])])
	var cols := [
		Time.get_datetime_string_from_system(false, true),
		run.role_id if run != null else "",
		result,
		(run.room_index + 1) if run != null else 0,
		(run.wave_index + 1) if run != null else 0,
		run.total_score if run != null else 0,
		run.rank() if (run != null and result == "completato") else "",
		snappedf(_time, 0.1),
		_hits,
		_whiffs,
		_max_rally,
		_kills,
		roundi(_dmg_total),
		roundi(_dmg["runner"]),
		roundi(_dmg["boss"]),
		roundi(_dmg["projectile"]),
		_last_source if result == "morto" else "",
		" ".join(perk_names),
	]
	var parts: PackedStringArray = []
	for c in cols:
		parts.append(str(c))
	f.store_line(",".join(parts))
