class_name TrophyShelfController
extends Node3D
## Administra los 3 soportes expositores de la repisa trasera sincronizados con CareerData.

const SLOT_WORLD_POS: Array[Vector3] = [
	Vector3(-0.22, 0.915, -1.155),
	Vector3(0.0, 0.915, -1.155),
	Vector3(0.22, 0.915, -1.155),
]
const STAND_EULER: Vector3 = Vector3(-0.24, 0.0, 0.0) # ~-14 grados hacia atrás

var _slots: Array[Card3D] = [null, null, null]


func _ready() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and not events.is_connected("card_removed_from_world_requested", remove_and_free_card_by_uid):
		events.connect("card_removed_from_world_requested", remove_and_free_card_by_uid)
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and career.has_restorable_session():
		restore_from_career()


func _exit_tree() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.is_connected("card_removed_from_world_requested", remove_and_free_card_by_uid):
		events.disconnect("card_removed_from_world_requested", remove_and_free_card_by_uid)


func restore_from_career() -> void:
	_clear_all_shelf_nodes()
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if card_db == null or career == null or career.inventory == null:
		return

	var shelf_entries: Array[InventoryEntry] = career.inventory.get_entries_in_location(InventoryEntry.LOC_TROPHY_SHELF)
	var used_slots: Dictionary = {}
	for entry: InventoryEntry in shelf_entries:
		if entry == null or entry.card == null:
			continue
		var slot_idx: int = entry.slot_index
		if slot_idx < 0 or slot_idx >= _slots.size() or used_slots.has(slot_idx):
			slot_idx = -1
			for cand: int in range(_slots.size()):
				if not used_slots.has(cand):
					slot_idx = cand
					break
		var card_def: CardDefinition = card_db.get_card_def(entry.card.definition_id) as CardDefinition
		if slot_idx < 0 or card_def == null:
			career.stow_card_instance(entry.card)
			continue
		used_slots[slot_idx] = true
		entry.slot_index = slot_idx
		var card_node: Card3D = Card3D.new()
		card_node.name = "ShelfCard_%s" % entry.card.instance_uid
		card_node.setup(card_def, entry.card)
		place_card_in_shelf(card_node, slot_idx, true, false)


func has_card(card: Card3D) -> bool:
	return get_slot_of_card(card) >= 0


func find_card_by_uid(uid: String) -> Card3D:
	if uid.is_empty():
		return null
	for c: Card3D in _slots:
		if c != null and is_instance_valid(c) and c.card_inst != null and c.card_inst.instance_uid == uid:
			return c
	return null


func remove_and_free_card_by_uid(uid: String) -> bool:
	var found: Card3D = find_card_by_uid(uid)
	if found == null:
		return false
	remove_card_from_shelf(found)
	if found.get_parent() != null:
		found.get_parent().remove_child(found)
	if DisplayServer.get_name() == "headless":
		found.free()
	else:
		found.queue_free()
	return true


func get_slot_of_card(card: Card3D) -> int:
	if card == null:
		return -1
	for i: int in range(_slots.size()):
		if _slots[i] == card:
			return i
	return -1


func get_slot_card(slot_idx: int) -> Card3D:
	if slot_idx >= 0 and slot_idx < _slots.size():
		return _slots[slot_idx]
	return null


func get_displayed_cards() -> Array[Card3D]:
	var result: Array[Card3D] = []
	for c: Card3D in _slots:
		if c != null and is_instance_valid(c):
			result.append(c)
	return result


func get_stand_transform(slot_idx: int, is_slabbed: bool) -> Transform3D:
	var idx: int = clampi(slot_idx, 0, SLOT_WORLD_POS.size() - 1)
	var pos: Vector3 = SLOT_WORLD_POS[idx]
	if is_slabbed:
		pos.y += 0.008
	return Transform3D(Basis.from_euler(STAND_EULER), pos)


func place_card_in_shelf(
	card: Card3D,
	preferred_slot: int = -1,
	instant: bool = false,
	sync_career: bool = true
) -> Card3D:
	if card == null or not is_instance_valid(card):
		return null

	var old_slot: int = get_slot_of_card(card)
	if old_slot >= 0:
		_slots[old_slot] = null

	var chosen_slot: int = -1
	if preferred_slot >= 0 and preferred_slot < _slots.size():
		if _slots[preferred_slot] == null or not is_instance_valid(_slots[preferred_slot]):
			chosen_slot = preferred_slot

	if chosen_slot < 0:
		for i: int in range(_slots.size()):
			if _slots[i] == null or not is_instance_valid(_slots[i]):
				chosen_slot = i
				break

	var displaced: Card3D = null
	if chosen_slot < 0:
		chosen_slot = clampi(preferred_slot, 0, _slots.size() - 1) if preferred_slot >= 0 else 0
		displaced = _slots[chosen_slot]

	_slots[chosen_slot] = card

	if card.get_parent() == null:
		add_child(card)
	elif card.get_parent() != self:
		card.reparent(self, true)

	var is_slabbed: bool = (card.card_inst != null and (card.card_inst.is_graded or card.card_inst.protection == "slabbed"))
	card.stand_on_shelf(get_stand_transform(chosen_slot, is_slabbed), instant)

	if sync_career and card.card_inst != null:
		var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
		if career != null:
			career.place_card_on_shelf(card.card_inst, chosen_slot)

	if not instant and DisplayServer.get_name() != "headless":
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null:
			audio.play_shelf_place()

	return displaced


func spawn_inventory_card_to_shelf(
	inst: CardInstance,
	preferred_slot: int = -1,
	instant: bool = false,
	showcase: DeskCardShowcase = null
) -> Card3D:
	if inst == null:
		return null
	var existing_shelf: Card3D = find_card_by_uid(inst.instance_uid)
	if existing_shelf != null:
		return existing_shelf

	var card_node: Card3D = null
	if showcase != null:
		card_node = showcase.find_card_by_uid(inst.instance_uid)
		if card_node != null:
			showcase.remove_card_from_showcase(card_node)

	if card_node == null:
		var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
		if card_db == null:
			return null
		var card_def: CardDefinition = card_db.get_card_def(inst.definition_id) as CardDefinition
		if card_def == null:
			return null
		card_node = Card3D.new()
		card_node.name = "ShelfCard_%s" % inst.instance_uid
		card_node.setup(card_def, inst)

	var displaced: Card3D = place_card_in_shelf(card_node, preferred_slot, instant, true)
	if displaced != null and is_instance_valid(displaced):
		var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
		if career != null and displaced.card_inst != null:
			career.stow_card_instance(displaced.card_inst)
		if displaced.get_parent() != null:
			displaced.get_parent().remove_child(displaced)
		if DisplayServer.get_name() == "headless":
			displaced.free()
		else:
			displaced.queue_free()

	return card_node


func remove_card_from_shelf(card: Card3D) -> int:
	var idx: int = get_slot_of_card(card)
	if idx >= 0:
		_slots[idx] = null
	return idx


func _clear_all_shelf_nodes() -> void:
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for i: int in range(_slots.size()):
		var c: Card3D = _slots[i]
		_slots[i] = null
		if c != null and is_instance_valid(c):
			if c.get_parent() != null:
				c.get_parent().remove_child(c)
			if is_headless:
				c.free()
			else:
				c.queue_free()
