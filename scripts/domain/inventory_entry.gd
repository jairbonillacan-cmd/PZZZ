class_name InventoryEntry
extends RefCounted
## Registro lógico de una CardInstance dentro de la colección (ubicación, ranura, día y favorito).

const LOC_PLAYMAT: String = "playmat"
const LOC_TROPHY_SHELF: String = "trophy_shelf"
const LOC_BINDER: String = "binder"
const LOC_SLAB_VAULT: String = "slab_vault"
const LOC_IN_GRADING: String = "in_grading"
const LOC_LISTED_FOR_SALE: String = "listed_for_sale"

var card: CardInstance = null
var location: String = LOC_BINDER
var slot_index: int = -1
var acquired_day: int = 1
var is_favorite: bool = false


static func create(
	p_card: CardInstance,
	p_location: String = "",
	p_slot_index: int = -1,
	p_acquired_day: int = 1
) -> InventoryEntry:
	var entry: InventoryEntry = InventoryEntry.new()
	entry.card = p_card
	entry.location = p_location if not p_location.is_empty() else entry.get_default_storage_location()
	entry.slot_index = p_slot_index
	entry.acquired_day = maxi(1, p_acquired_day)
	entry.is_favorite = false
	return entry


func get_default_storage_location() -> String:
	if card != null and (card.is_graded or card.protection == "slabbed"):
		return LOC_SLAB_VAULT
	return LOC_BINDER


func is_on_desk() -> bool:
	return location == LOC_PLAYMAT or location == LOC_TROPHY_SHELF


func is_in_storage() -> bool:
	return location == LOC_BINDER or location == LOC_SLAB_VAULT


func get_uid() -> String:
	return card.instance_uid if card != null else ""


func to_dict() -> Dictionary:
	return {
		"card": card.to_dict() if card != null else {},
		"location": location,
		"slot_index": slot_index,
		"acquired_day": acquired_day,
		"is_favorite": is_favorite,
	}


static func from_dict(data: Dictionary) -> InventoryEntry:
	var entry: InventoryEntry = InventoryEntry.new()
	var raw_card: Variant = data.get("card", {})
	if raw_card is Dictionary:
		var card_dict: Dictionary = raw_card
		entry.card = CardInstance.from_dict(card_dict)
	else:
		entry.card = CardInstance.new()

	var loc_str: String = str(data.get("location", ""))
	if loc_str.is_empty():
		loc_str = entry.get_default_storage_location()
	entry.location = loc_str
	entry.slot_index = int(data.get("slot_index", -1))
	entry.acquired_day = maxi(1, int(data.get("acquired_day", 1)))
	entry.is_favorite = bool(data.get("is_favorite", false))
	return entry
