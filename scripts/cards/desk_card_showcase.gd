class_name DeskCardShowcase
extends Node3D
## Administra la muestra interactiva de 5 cartas físicas sobre el tapete del escritorio.

const SLOT_X: Array[float] = [-0.24, -0.12, 0.0, 0.12, 0.24]
const TABLE_Y: float = 0.783
const TABLE_Z: float = -0.80

var _spawned_cards: Array[Card3D] = []
var _sample_counter: int = 1


func _ready() -> void:
	spawn_initial_showcase()


func spawn_initial_showcase() -> void:
	_clear_spawned_cards()

	var card_db: Node = get_node_or_null("/root/CardDatabase")
	if card_db == null:
		return

	var specs: Array[Dictionary] = [
		{"id": "gpr_001", "finish": "standard", "cx": 0.50, "cy": 0.50, "corners": 0.0, "edges": 0.0, "surface": 0.0, "seed": 1001, "scratches": []},
		{"id": "gpr_005", "finish": "reverse_holo", "cx": 0.65, "cy": 0.50, "corners": 0.24, "edges": 0.18, "surface": 0.04, "seed": 1002, "scratches": []},
		{
			"id": "gpr_008",
			"finish": "holo_foil",
			"cx": 0.51,
			"cy": 0.49,
			"corners": 0.02,
			"edges": 0.02,
			"surface": 0.03,
			"seed": 1003,
			"scratches": [
				{"uv": Vector2(0.50, 0.36), "angle": 0.28, "length": 0.26, "severity": 0.55},
				{"uv": Vector2(0.38, 0.58), "angle": -0.65, "length": 0.18, "severity": 0.40},
			],
		},
		{"id": "gpr_009", "finish": "full_art_holo", "cx": 0.51, "cy": 0.49, "corners": 0.01, "edges": 0.01, "surface": 0.0, "seed": 1004, "scratches": []},
		{"id": "gpr_010", "finish": "gold_etched", "cx": 0.50, "cy": 0.50, "corners": 0.0, "edges": 0.0, "surface": 0.0, "seed": 1005, "scratches": []},
	]

	for i: int in range(specs.size()):
		var spec: Dictionary = specs[i]
		var def_id: String = str(spec.get("id", "gpr_001"))
		var card_def: CardDefinition = card_db.call("get_card_def", def_id) as CardDefinition
		if card_def == null:
			continue

		var raw_scratches: Variant = spec.get("scratches", [])
		var scratch_list: Array[Dictionary] = []
		if raw_scratches is Array:
			var s_arr: Array = raw_scratches
			for s_item: Variant in s_arr:
				if s_item is Dictionary:
					var sd: Dictionary = s_item
					scratch_list.append(sd)

		var cond: CardCondition = CardCondition.create_from_params(
			int(spec.get("seed", 1000 + i)),
			float(spec.get("cx", 0.50)),
			float(spec.get("cy", 0.50)),
			float(spec.get("corners", 0.0)),
			float(spec.get("edges", 0.0)),
			float(spec.get("surface", 0.0)),
			scratch_list
		)
		var inst: CardInstance = CardInstance.create_new(
			"showcase_%d_%s" % [i, def_id],
			def_id,
			card_def.set_id,
			str(spec.get("finish", "standard")),
			cond
		)
		_spawn_card_at_slot(card_def, inst, i)

	_emit_summary("Muestra Día 3: Pasa el mouse para inclinar bajo la luz | Haz clic para voltear.")


func deal_random_pack_sample(custom_seed: int = -1) -> void:
	_clear_spawned_cards()

	var card_db: Node = get_node_or_null("/root/CardDatabase")
	if card_db == null:
		return

	var raw_cards: Variant = card_db.call("get_all_set_cards", "set_01_origins")
	var set_cards: Array[CardDefinition] = []
	if raw_cards is Array:
		var arr: Array = raw_cards
		for item: Variant in arr:
			if item is CardDefinition:
				set_cards.append(item)

	var pack_cfg: Dictionary = card_db.call("get_set_pack_config", "set_01_origins")
	var used_seed: int = custom_seed
	if used_seed < 0:
		_sample_counter += 1
		used_seed = int(Time.get_ticks_usec() & 0x7FFFFFFF) + _sample_counter * 97

	var pack: Array[CardInstance] = PackGenerator.open_pack(set_cards, used_seed, pack_cfg)
	var use_cascade: bool = DisplayServer.get_name() != "headless"
	for i: int in range(mini(pack.size(), SLOT_X.size())):
		var inst: CardInstance = pack[i]
		var card_def: CardDefinition = card_db.call("get_card_def", inst.definition_id) as CardDefinition
		if card_def == null:
			continue
		_spawn_card_at_slot(card_def, inst, i)
		if use_cascade and i < _spawned_cards.size():
			var c: Card3D = _spawned_cards[_spawned_cards.size() - 1]
			var target_pos: Vector3 = Vector3(SLOT_X[i], TABLE_Y, TABLE_Z)
			c.position = target_pos + Vector3(0.08, 0.045 + float(i) * 0.012, 0.0)
			c.glide_to_table_slot(target_pos, false, true, float(i) * 0.055)

	_emit_summary("Sobre repartido (semilla %d) — Haz clic para voltear o [R] para otro sobre." % used_seed)


func get_spawned_cards() -> Array[Card3D]:
	return _spawned_cards.duplicate()


func clear_cards() -> void:
	_clear_spawned_cards()


func accept_revealed_card(card: Card3D, slot_idx: int, instant: bool = false) -> void:
	if card == null or not is_instance_valid(card):
		return
	var clamped_idx: int = clampi(slot_idx, 0, SLOT_X.size() - 1)
	card.name = "CardSlot_%d" % clamped_idx
	if card.get_parent() == null:
		add_child(card)
	elif card.get_parent() != self:
		card.reparent(self, true)
	if not _spawned_cards.has(card):
		_spawned_cards.append(card)
	card.visible = true
	card.glide_to_table_slot(Vector3(SLOT_X[clamped_idx], TABLE_Y, TABLE_Z), instant)


func remove_card_from_showcase(card: Card3D) -> void:
	_spawned_cards.erase(card)


func find_free_slot_index() -> int:
	for i: int in range(SLOT_X.size()):
		var occupied: bool = false
		for c: Card3D in _spawned_cards:
			if is_instance_valid(c) and absf(c.rest_position.x - SLOT_X[i]) < 0.04:
				occupied = true
				break
		if not occupied:
			return i
	return 0


func find_free_slot_position() -> Vector3:
	var idx: int = find_free_slot_index()
	return Vector3(SLOT_X[idx], TABLE_Y, TABLE_Z)


func _spawn_card_at_slot(card_def: CardDefinition, inst: CardInstance, slot_idx: int) -> void:
	var card_node: Card3D = Card3D.new()
	card_node.name = "CardSlot_%d" % slot_idx
	card_node.setup(card_def, inst)
	add_child(card_node)
	card_node.lay_on_table(Vector3(SLOT_X[slot_idx], TABLE_Y, TABLE_Z), true)
	_spawned_cards.append(card_node)


func _clear_spawned_cards() -> void:
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for card: Card3D in _spawned_cards:
		if is_instance_valid(card):
			if card.get_parent() == self:
				remove_child(card)
			if is_headless:
				card.free()
			else:
				card.queue_free()
	_spawned_cards.clear()


func _emit_summary(text: String) -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("card_summary_changed", text)
