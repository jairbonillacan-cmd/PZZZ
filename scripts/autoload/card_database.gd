extends Node
## Autoload encargado de cargar definiciones de expansiones y configuración CGS desde JSON.

const GRADING_CONFIG_PATH: String = "res://data/config/grading_config.json"
const SET_PATHS: Array[String] = [
	"res://data/sets/set_01_origins.json",
]

var _grading_config: Dictionary = {}
var _sets_meta: Dictionary = {}
var _cards_by_id: Dictionary = {}
var _cards_by_set: Dictionary = {}


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	_grading_config.clear()
	_sets_meta.clear()
	_cards_by_id.clear()
	_cards_by_set.clear()

	var loaded_config: Dictionary = _load_json_dict(GRADING_CONFIG_PATH)
	if not loaded_config.is_empty():
		_grading_config = loaded_config

	for path: String in SET_PATHS:
		_load_set_file(path)


func get_grading_config(company_code: String = "") -> Dictionary:
	var raw_companies: Variant = _grading_config.get("companies", null)
	if raw_companies is Dictionary:
		var companies: Dictionary = raw_companies
		var code: String = company_code.strip_edges().to_upper()
		if code.is_empty():
			code = str(_grading_config.get("default_company", "PCA")).to_upper()
		if companies.has(code):
			var raw_cfg: Variant = companies[code]
			if raw_cfg is Dictionary:
				return raw_cfg
		var default_code: String = str(_grading_config.get("default_company", "PCA")).to_upper()
		if companies.has(default_code):
			var raw_def: Variant = companies[default_code]
			if raw_def is Dictionary:
				return raw_def
	return _grading_config


func get_grading_company_order() -> Array[String]:
	var result: Array[String] = []
	var raw_order: Variant = _grading_config.get("company_order", ["PCA", "VGS", "CGA", "LGA"])
	if raw_order is Array:
		var arr: Array = raw_order
		for item: Variant in arr:
			result.append(str(item).to_upper())
	if result.is_empty():
		result = ["PCA", "VGS", "CGA", "LGA"]
	return result


func get_all_grading_companies() -> Dictionary:
	var raw_companies: Variant = _grading_config.get("companies", {})
	if raw_companies is Dictionary:
		return raw_companies
	return {}


func get_card_def(card_id: String) -> CardDefinition:
	if _cards_by_id.has(card_id):
		var found: Variant = _cards_by_id[card_id]
		if found is CardDefinition:
			return found
	return null


func get_all_set_cards(set_id: String) -> Array[CardDefinition]:
	var typed_copy: Array[CardDefinition] = []
	if _cards_by_set.has(set_id):
		var raw_arr: Variant = _cards_by_set[set_id]
		if raw_arr is Array:
			var arr: Array = raw_arr
			for item: Variant in arr:
				if item is CardDefinition:
					typed_copy.append(item)
	return typed_copy


func get_set_pack_config(set_id: String) -> Dictionary:
	if _sets_meta.has(set_id):
		var raw_meta: Variant = _sets_meta[set_id]
		if raw_meta is Dictionary:
			var meta_dict: Dictionary = raw_meta
			var raw_pack_cfg: Variant = meta_dict.get("pack_config", {})
			if raw_pack_cfg is Dictionary:
				return raw_pack_cfg
	return {}


func _load_set_file(path: String) -> void:
	var data: Dictionary = _load_json_dict(path)
	if data.is_empty():
		return

	var set_id: String = str(data.get("set_id", ""))
	if set_id.is_empty():
		push_error("Set sin set_id en: %s" % path)
		return

	_sets_meta[set_id] = data
	var set_cards: Array[CardDefinition] = []

	var raw_cards: Variant = data.get("cards", [])
	if raw_cards is Array:
		var cards_arr: Array = raw_cards
		for item: Variant in cards_arr:
			if item is Dictionary:
				var card_dict: Dictionary = item
				var card_def: CardDefinition = CardDefinition.from_dict(card_dict, set_id)
				_cards_by_id[card_def.id] = card_def
				set_cards.append(card_def)

	_cards_by_set[set_id] = set_cards


func _load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("No se encontró el archivo JSON: %s" % path)
		return {}

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("No se pudo abrir el archivo JSON: %s" % path)
		return {}

	var text: String = file.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("JSON inválido o raíz no es Dictionary en: %s" % path)
		return {}

	var dict_val: Dictionary = parsed
	return dict_val
