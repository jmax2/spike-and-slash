class_name SaveGame
extends RefCounted
## Salvataggio su file (user://save.json): ruoli sbloccati, record e statistiche.
## Si carica una volta alla prima lettura. Un file mancante o rovinato riparte dai valori di base.

const VERSION := 1
const RANKS := ["BRONZO", "ARGENTO", "ORO"]

static var path := "user://save.json"
static var data: Dictionary = {}

static var _loaded := false


static func _defaults() -> Dictionary:
	return {
		"version": VERSION,
		"unlocked_roles": [],
		"runs_completed": 0,
		"best_score": 0,
		"best_rank": "",
		"last_role": "",
	}


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	data = _defaults()
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_warning("Salvataggio non valido, riparto da zero: %s" % path)
		return
	for key in data:
		if not parsed.has(key):
			continue
		var v: Variant = parsed[key]
		match typeof(data[key]):
			TYPE_INT:
				if v is float or v is int:
					data[key] = int(v)
			TYPE_STRING:
				if v is String:
					data[key] = v
			TYPE_ARRAY:
				if v is Array:
					data[key] = v


## Rilegge il file da zero (usato dai test).
static func reload_from_disk() -> void:
	_loaded = false
	ensure_loaded()


static func save() -> void:
	ensure_loaded()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Impossibile scrivere il salvataggio: %s" % path)
		return
	f.store_string(JSON.stringify(data, "\t"))


static func is_unlocked(role_id: String) -> bool:
	ensure_loaded()
	return (data["unlocked_roles"] as Array).has(role_id)


static func unlock(role_id: String) -> void:
	ensure_loaded()
	if is_unlocked(role_id):
		return
	(data["unlocked_roles"] as Array).append(role_id)
	save()


static func set_last_role(role_id: String) -> void:
	ensure_loaded()
	data["last_role"] = role_id
	save()


## Registra la fine di un girone (completed=false se il giocatore e' morto).
static func record_run(score: int, rank_name: String, completed: bool) -> void:
	ensure_loaded()
	data["best_score"] = maxi(int(data["best_score"]), score)
	if completed:
		data["runs_completed"] = int(data["runs_completed"]) + 1
		if RANKS.find(rank_name) > RANKS.find(str(data["best_rank"])):
			data["best_rank"] = rank_name
	save()
