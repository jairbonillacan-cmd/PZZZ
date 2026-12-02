extends Node
## Autoload encargado de cargar definiciones de expansiones y configuración CGS desde JSON.

const GRADING_CONFIG_PATH: String = "res://data/config/grading_config.json"
const CAREER_CONFIG_PATH: String = "res://data/config/career_config.json"
const ECONOMY_CONFIG_PATH: String = "res://data/config/economy_config.json"
const MARKET_CONFIG_PATH: String = "res://data/config/market_config.json"
const CONVENTION_CONFIG_PATH: String = "res://data/config/convention_config.json"
const MILESTONES_CONFIG_PATH: String = "res://data/config/milestones_config.json"
const UPGRADES_CONFIG_PATH: String = "res://data/config/upgrades_config.json"
const PRICE_GUIDE_CONFIG_PATH: String = "res://data/config/price_guide_config.json"
const SET_PATHS: Array[String] = [
	"res://data/sets/set_01_origins.json",
	"res://data/sets/set_02_abyss.json",
	"res://data/sets/set_vintage_1999.json",
]

var _grading_config: Dictionary = {}
var _career_config: Dictionary = {}
var _economy_config: Dictionary = {}
var _market_config: Dictionary = {}
var _convention_config: Dictionary = {}
var _milestones_config: Dictionary = {}
var _upgrades_config: Dictionary = {}
var _price_guide_config: Dictionary = {}
var _set_order: Array[String] = []
var _sets_meta: Dictionary = {}
var _cards_by_id: Dictionary = {}
var _cards_by_set: Dictionary = {}


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	_grading_config.clear()
	_career_config.clear()
	_economy_config.clear()
	_market_config.clear()
	_convention_config.clear()
	_milestones_config.clear()
	_upgrades_config.clear()
	_price_guide_config.clear()
	_set_order.clear()
	_sets_meta.clear()
	_cards_by_id.clear()
	_cards_by_set.clear()

	var loaded_config: Dictionary = _load_json_dict(GRADING_CONFIG_PATH)
	if not loaded_config.is_empty():
		_grading_config = loaded_config

	var loaded_career: Dictionary = _load_json_dict(CAREER_CONFIG_PATH)
	if not loaded_career.is_empty():
		_career_config = loaded_career

	var loaded_econ: Dictionary = _load_json_dict(ECONOMY_CONFIG_PATH)
	if not loaded_econ.is_empty():
		_economy_config = loaded_econ

	var loaded_mkt: Dictionary = _load_json_dict(MARKET_CONFIG_PATH)
	if not loaded_mkt.is_empty():
		_market_config = loaded_mkt

	var loaded_conv: Dictionary = _load_json_dict(CONVENTION_CONFIG_PATH)
	if not loaded_conv.is_empty():
		_convention_config = loaded_conv

	var loaded_miles: Dictionary = _load_json_dict(MILESTONES_CONFIG_PATH)
	if not loaded_miles.is_empty():
		_milestones_config = loaded_miles

	var loaded_upg: Dictionary = _load_json_dict(UPGRADES_CONFIG_PATH)
	if not loaded_upg.is_empty():
		_upgrades_config = loaded_upg

	var loaded_price: Dictionary = _load_json_dict(PRICE_GUIDE_CONFIG_PATH)
	if not loaded_price.is_empty():
		_price_guide_config = loaded_price

	for path: String in SET_PATHS:
		_load_set_file(path)


func get_career_config() -> Dictionary:
	return _career_config.duplicate(true)


func get_economy_config() -> Dictionary:
	return _economy_config.duplicate(true)


func get_market_config() -> Dictionary:
	return _market_config.duplicate(true)


func get_convention_config() -> Dictionary:
	return _convention_config.duplicate(true)


func get_milestones_config() -> Dictionary:
	return _milestones_config.duplicate(true)


func get_upgrades_config() -> Dictionary:
	return _upgrades_config.duplicate(true)


func get_price_guide_config() -> Dictionary:
	return _price_guide_config.duplicate(true)


func get_set_ids() -> Array[String]:
	var copy: Array[String] = []
	for sid: String in _set_order:
		copy.append(sid)
	return copy


func get_set_meta(set_id: String) -> Dictionary:
	if _sets_meta.has(set_id):
		var raw_meta: Variant = _sets_meta[set_id]
		if raw_meta is Dictionary:
			var meta_d: Dictionary = raw_meta
			return meta_d.duplicate(true)
	return {}


func get_set_display_name(set_id: String) -> String:
	if _sets_meta.has(set_id):
		var raw_meta: Variant = _sets_meta[set_id]
		if raw_meta is Dictionary:
			var meta_d: Dictionary = raw_meta
			return str(meta_d.get("name", set_id))
	return set_id


func get_set_code(set_id: String) -> String:
	if _sets_meta.has(set_id):
		var raw_meta: Variant = _sets_meta[set_id]
		if raw_meta is Dictionary:
			var meta_d: Dictionary = raw_meta
			return str(meta_d.get("code", "GPR"))
	return "GPR"


func get_cards_by_id_map() -> Dictionary:
	return _cards_by_id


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
	if not _set_order.has(set_id):
		_set_order.append(set_id)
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
