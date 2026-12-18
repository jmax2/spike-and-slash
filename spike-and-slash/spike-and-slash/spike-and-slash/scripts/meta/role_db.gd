class_name RoleDB
extends RefCounted
## Ruoli giocabili (data/roles.json) e regole di sblocco.
##
## Ogni ruolo ha "stats" (le stesse statistiche dei perk, vedi PerkManager) e una condizione "unlock":
##   {"type": "default"}                        sempre disponibile
##   {"type": "runs_completed", "value": N}     almeno N gironi completati
##   {"type": "best_rank", "value": "ARGENTO"}  miglior classifica almeno questa

const DATA_PATH := "res://data/roles.json"

static var _roles: Array = []
static var _loaded := false


static func all() -> Array:
	_ensure_loaded()
	return _roles


static func by_id(id: String) -> Dictionary:
	for r in all():
		if str(r["id"]) == id:
			return r
	return {}


## Sblocca i ruoli le cui condizioni sono soddisfatte. Restituisce gli id sbloccati adesso.
static func check_unlocks() -> Array:
	var out: Array = []
	for r in all():
		var id := str(r["id"])
		if SaveGame.is_unlocked(id):
			continue
		if _condition_met(r.get("unlock", {})):
			SaveGame.unlock(id)
			out.append(id)
	return out


## Solo per debug (F2 nella schermata dei ruoli).
static func unlock_all() -> void:
	for r in all():
		SaveGame.unlock(str(r["id"]))


static func _condition_met(cond: Dictionary) -> bool:
	SaveGame.ensure_loaded()
	match str(cond.get("type", "default")):
		"default":
			return true
		"runs_completed":
			return int(SaveGame.data["runs_completed"]) >= int(cond.get("value", 1))
		"best_rank":
			var needed: int = SaveGame.RANKS.find(str(cond.get("value", "ORO")))
			var have: int = SaveGame.RANKS.find(str(SaveGame.data["best_rank"]))
			return needed >= 0 and have >= needed
		_:
			push_warning("Condizione di sblocco sconosciuta: %s" % str(cond.get("type", "")))
			return false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Array:
		_roles = parsed
	else:
		push_error("%s non e' valido: atteso un array JSON" % DATA_PATH)
