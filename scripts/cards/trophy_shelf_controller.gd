class_name TrophyShelfController
extends Node3D
## Administra los 3 soportes expositores de la repisa trasera del escritorio.

const SLOT_WORLD_POS: Array[Vector3] = [
	Vector3(-0.22, 0.915, -1.155),
	Vector3(0.0, 0.915, -1.155),
	Vector3(0.22, 0.915, -1.155),
]
const STAND_EULER: Vector3 = Vector3(-0.24, 0.0, 0.0) # ~-14 grados hacia atrás

var _slots: Array[Card3D] = [null, null, null]


func has_card(card: Card3D) -> bool:
	return get_slot_of_card(card) >= 0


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


func place_card_in_shelf(card: Card3D, preferred_slot: int = -1, instant: bool = false) -> Card3D:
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

	if not instant and DisplayServer.get_name() != "headless":
		var audio: Node = get_node_or_null("/root/DeskAudio")
		if audio != null:
			audio.call("play_shelf_place")

	return displaced


func remove_card_from_shelf(card: Card3D) -> int:
	var idx: int = get_slot_of_card(card)
	if idx >= 0:
		_slots[idx] = null
	return idx
