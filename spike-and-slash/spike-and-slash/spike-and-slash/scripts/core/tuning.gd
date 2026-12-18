class_name Tuning
extends RefCounted
## Valori di bilanciamento letti da data/tuning.json.
## Se il file o una chiave mancano si usa il valore di base passato dal chiamante.

const PATH := "res://data/tuning.json"

static var overrides: Dictionary = {}   # solo per i test: vince sul file

static var _data: Dictionary = {}
static var _loaded := false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		_data = parsed
	else:
		push_warning("%s non e' valido, uso i valori di base" % PATH)


static func value(key: String, default: Variant) -> Variant:
	_ensure_loaded()
	if overrides.has(key):
		return overrides[key]
	return _data.get(key, default)


static func num(key: String, default: float) -> float:
	var v: Variant = value(key, default)
	return float(v) if (v is float or v is int) else default
