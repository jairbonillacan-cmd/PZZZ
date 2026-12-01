class_name CardDefinition
extends RefCounted
## Definición estática e inmutable de una carta cargada desde JSON.

var id: String = ""
var collector_number: String = ""
var set_id: String = ""
var name: String = ""
var title: String = ""
var element: String = "colorless"
var stage: String = "Basic"
var hp: int = 50
var rarity: String = "common"
var art_layout: String = "standard_frame"
var palette_primary: Color = Color.WHITE
var palette_secondary: Color = Color.GRAY
var supported_finishes: Array[String] = []
var attacks: Array[Dictionary] = []
var weakness: String = "none"
var retreat_cost: int = 1
var illustrator: String = ""
var flavor_text: String = ""
var market_prices_usd: Dictionary = {}


static func from_dict(data: Dictionary, parent_set_id: String = "") -> CardDefinition:
	var card: CardDefinition = CardDefinition.new()
	card.id = str(data.get("id", ""))
	card.collector_number = str(data.get("collector_number", ""))
	card.set_id = parent_set_id
	card.name = str(data.get("name", "Unknown"))
	card.title = str(data.get("title", ""))
	card.element = str(data.get("element", "colorless"))
	card.stage = str(data.get("stage", "Basic"))
	card.hp = int(data.get("hp", 50))
	card.rarity = str(data.get("rarity", "common"))
	card.art_layout = str(data.get("art_layout", "standard_frame"))
	card.palette_primary = Color.from_string(str(data.get("palette_primary", "#FFFFFF")), Color.WHITE)
	card.palette_secondary = Color.from_string(str(data.get("palette_secondary", "#CCCCCC")), Color.GRAY)

	var raw_finishes: Variant = data.get("supported_finishes", [])
	if raw_finishes is Array:
		var finishes_arr: Array = raw_finishes
		for item: Variant in finishes_arr:
			card.supported_finishes.append(str(item))

	var raw_attacks: Variant = data.get("attacks", [])
	if raw_attacks is Array:
		var attacks_arr: Array = raw_attacks
		for item: Variant in attacks_arr:
			if item is Dictionary:
				var atk_dict: Dictionary = item
				card.attacks.append(atk_dict.duplicate(true))

	card.weakness = str(data.get("weakness", "none"))
	card.retreat_cost = int(data.get("retreat_cost", 1))
	card.illustrator = str(data.get("illustrator", ""))
	card.flavor_text = str(data.get("flavor_text", ""))

	var raw_prices: Variant = data.get("market_prices_usd", {})
	if raw_prices is Dictionary:
		var prices_dict: Dictionary = raw_prices
		for key: Variant in prices_dict.keys():
			card.market_prices_usd[str(key)] = float(prices_dict[key])

	return card


func get_base_price(finish: String) -> float:
	if market_prices_usd.has(finish):
		return float(market_prices_usd[finish])
	if market_prices_usd.is_empty():
		return 0.0
	var first_key: Variant = market_prices_usd.keys()[0]
	return float(market_prices_usd[first_key])


func supports_finish(finish: String) -> bool:
	return supported_finishes.has(finish)
