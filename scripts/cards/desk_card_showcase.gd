class_name DeskCardShowcase
extends Node3D
## Administra las hasta 5 cartas físicas sobre el tapete del escritorio sincronizadas con CareerData.

const SLOT_X: Array[float] = [-0.24, -0.12, 0.0, 0.12, 0.24]
const TABLE_Y: float = 0.783
const TABLE_Z: float = -0.80

var _spawned_cards: Array[Card3D] = []
var _sample_counter: int = 1


func _ready() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and not events.is_connected("card_removed_from_world_requested", remove_and_free_card_by_uid):
		events.connect("card_removed_from_world_requested", remove_and_free_card_by_uid)
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and career.has_restorable_session():
		restore_from_career()
	else:
		spawn_initial_showcase()


func _exit_tree() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.is_connected("card_removed_from_world_requested", remove_and_free_card_by_uid):
		events.disconnect("card_removed_from_world_requested", remove_and_free_card_by_uid)


func spawn_initial_showcase() -> void:
	_clear_spawned_cards()

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null:
		career.begin_fresh_showcase_session()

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

	var created_instances: Array[CardInstance] = []
	for i: int in range(specs.size()):
		var spec: Dictionary = specs[i]
		var def_id: String = str(spec.get("id", "gpr_001"))
		var card_def: CardDefinition = card_db.get_card_def(def_id) as CardDefinition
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
		created_instances.append(inst)
		_spawn_card_at_slot(card_def, inst, i)

	if career != null:
		career.register_showcase_cards(created_instances)

	_emit_summary("Tapete inicial listo: Inclina bajo la lámpara | Clic para voltear | [B] Álbum y Bóveda")


func restore_from_career() -> void:
	_clear_spawned_cards()

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if card_db == null or career == null or career.inventory == null:
		return

	var mat_entries: Array[InventoryEntry] = career.inventory.get_entries_in_location(InventoryEntry.LOC_PLAYMAT)
	var used_slots: Dictionary = {}
	for entry: InventoryEntry in mat_entries:
		if entry == null or entry.card == null:
			continue
		var card_def: CardDefinition = card_db.get_card_def(entry.card.definition_id) as CardDefinition
		if card_def == null:
			# Definición ausente en la base de datos: igual que en la repisa, se archiva en el Álbum
			# en vez de dejarla para siempre como entrada fantasma del tapete.
			career.stow_card_instance(entry.card)
			continue

		var slot_idx: int = entry.slot_index
		if slot_idx < 0 or slot_idx >= SLOT_X.size() or used_slots.has(slot_idx):
			slot_idx = -1
			for cand: int in range(SLOT_X.size()):
				if not used_slots.has(cand):
					slot_idx = cand
					break
		if slot_idx < 0:
			career.stow_card_instance(entry.card)
			continue

		used_slots[slot_idx] = true
		entry.slot_index = slot_idx
		_spawn_card_at_slot(card_def, entry.card, slot_idx)

	_emit_summary("Sesión restaurada (%d en tapete) | Pulsa [B] para abrir tu Álbum y Bóveda." % _spawned_cards.size())


func reload_from_active_career() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and career.inventory != null and career.inventory.get_total_count() > 0:
		restore_from_career()
	else:
		spawn_initial_showcase()


func deal_random_pack_sample(custom_seed: int = -1) -> void:
	var active_set_id: String = "set_01_origins"
	var career_chk: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career_chk != null:
		var pack_res: Dictionary = career_chk.try_consume_pack_for_opening()
		if not bool(pack_res.get("ok", true)):
			_emit_summary(str(pack_res.get("reason", "Sin sobres sellados en stock.")))
			if DisplayServer.get_name() != "headless":
				var audio_e: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
				if audio_e != null and audio_e.has_method("play_error_buzz"):
					audio_e.play_error_buzz()
			return
		var res_set: String = str(pack_res.get("set_id", "set_01_origins"))
		if not res_set.is_empty():
			active_set_id = res_set

	var stowed: int = stow_all_to_collection()

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return

	var raw_cards: Variant = card_db.get_all_set_cards(active_set_id)
	var set_cards: Array[CardDefinition] = []
	if raw_cards is Array:
		var arr: Array = raw_cards
		for item: Variant in arr:
			if item is CardDefinition:
				set_cards.append(item)

	var pack_cfg: Dictionary = card_db.get_set_pack_config(active_set_id)
	var used_seed: int = custom_seed
	if used_seed < 0:
		_sample_counter += 1
		used_seed = int(Time.get_ticks_usec() & 0x7FFFFFFF) + _sample_counter * 97

	var pack: Array[CardInstance] = PackGenerator.open_pack(set_cards, used_seed, pack_cfg)
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null:
		career.register_opened_pack(pack)

	var use_cascade: bool = DisplayServer.get_name() != "headless"
	for i: int in range(mini(pack.size(), SLOT_X.size())):
		var inst: CardInstance = pack[i]
		var card_def: CardDefinition = card_db.get_card_def(inst.definition_id) as CardDefinition
		if card_def == null:
			continue
		_spawn_card_at_slot(card_def, inst, i)
		if use_cascade and i < _spawned_cards.size():
			var c: Card3D = _spawned_cards[_spawned_cards.size() - 1]
			var target_pos: Vector3 = Vector3(SLOT_X[i], TABLE_Y, TABLE_Z)
			c.position = target_pos + Vector3(0.08, 0.045 + float(i) * 0.012, 0.0)
			c.glide_to_table_slot(target_pos, false, true, float(i) * 0.055)

	if stowed > 0:
		_emit_summary("%d cartas previas guardadas en Álbum/Bóveda | Nuevo sobre repartido (semilla %d)." % [stowed, used_seed])
	else:
		_emit_summary("Sobre repartido (semilla %d) — Haz clic para voltear o [B] abrir Álbum." % used_seed)


func get_spawned_cards() -> Array[Card3D]:
	return _spawned_cards.duplicate()


func clear_cards() -> void:
	_clear_spawned_cards()


func stow_all_to_collection() -> int:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var moved: int = 0
	for card: Card3D in _spawned_cards:
		if is_instance_valid(card) and card.card_inst != null:
			if career != null and not career.inventory.has_uid(card.card_inst.instance_uid):
				career.inventory.register_new_card(card.card_inst, InventoryEntry.LOC_PLAYMAT, -1, career.profile.current_day)
			moved += 1
	if career != null and moved > 0:
		career.stow_all_playmat_cards()
	_clear_spawned_cards()
	if moved > 0:
		_emit_summary("%d cartas archivadas de forma segura en tu Álbum / Bóveda." % moved)
	return moved


func stow_single_card_to_collection(card: Card3D) -> bool:
	if card == null or not is_instance_valid(card):
		return false
	_spawned_cards.erase(card)
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and card.card_inst != null:
		career.stow_card_instance(card.card_inst)
	if card.get_parent() != null:
		card.get_parent().remove_child(card)
	if DisplayServer.get_name() == "headless":
		card.free()
	else:
		card.queue_free()
	return true


func find_card_by_uid(uid: String) -> Card3D:
	if uid.is_empty():
		return null
	for c: Card3D in _spawned_cards:
		if is_instance_valid(c) and c.card_inst != null and c.card_inst.instance_uid == uid:
			return c
	return null


func remove_and_free_card_by_uid(uid: String) -> bool:
	var found: Card3D = find_card_by_uid(uid)
	if found == null:
		return false
	_spawned_cards.erase(found)
	if found.get_parent() != null:
		found.get_parent().remove_child(found)
	if DisplayServer.get_name() == "headless":
		found.free()
	else:
		found.queue_free()
	return true


func spawn_inventory_card_to_mat(inst: CardInstance, preferred_slot: int = -1, instant: bool = false) -> Card3D:
	if inst == null:
		return null
	var existing: Card3D = find_card_by_uid(inst.instance_uid)
	if existing != null:
		return existing

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return null
	var card_def: CardDefinition = card_db.get_card_def(inst.definition_id) as CardDefinition
	if card_def == null:
		return null

	var slot_idx: int = preferred_slot
	if slot_idx < 0 or slot_idx >= SLOT_X.size():
		slot_idx = find_free_slot_index()

	var occupant: Card3D = _find_card_at_slot(slot_idx)
	if occupant != null:
		stow_single_card_to_collection(occupant)

	var card_node: Card3D = Card3D.new()
	card_node.name = "CardSlot_%d" % slot_idx
	card_node.setup(card_def, inst)
	add_child(card_node)
	var target_pos: Vector3 = Vector3(SLOT_X[slot_idx], TABLE_Y, TABLE_Z)
	if instant or DisplayServer.get_name() == "headless":
		card_node.lay_on_table(target_pos, true)
	else:
		card_node.position = target_pos + Vector3(0.10, 0.08, 0.05)
		card_node.glide_to_table_slot(target_pos, false, true)
	_spawned_cards.append(card_node)

	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null:
		career.place_card_on_playmat(inst, slot_idx)
	_emit_summary("Carta colocada en el tapete: %s" % card_node.get_summary_text())
	return card_node


func accept_revealed_card(card: Card3D, slot_idx: int, instant: bool = false) -> void:
	if card == null or not is_instance_valid(card):
		return
	var clamped_idx: int = clampi(slot_idx, 0, SLOT_X.size() - 1)
	var occupant: Card3D = _find_card_at_slot(clamped_idx)
	if occupant != null and occupant != card:
		stow_single_card_to_collection(occupant)

	card.name = "CardSlot_%d" % clamped_idx
	if card.get_parent() == null:
		add_child(card)
	elif card.get_parent() != self:
		card.reparent(self, true)
	if not _spawned_cards.has(card):
		_spawned_cards.append(card)
	card.visible = true
	card.glide_to_table_slot(Vector3(SLOT_X[clamped_idx], TABLE_Y, TABLE_Z), instant)

	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and card.card_inst != null:
		career.place_card_on_playmat(card.card_inst, clamped_idx)


func remove_card_from_showcase(card: Card3D) -> void:
	_spawned_cards.erase(card)


func find_free_slot_index() -> int:
	for i: int in range(SLOT_X.size()):
		if _find_card_at_slot(i) == null:
			return i
	return 0


func find_free_slot_position() -> Vector3:
	var idx: int = find_free_slot_index()
	return Vector3(SLOT_X[idx], TABLE_Y, TABLE_Z)


func _find_card_at_slot(slot_idx: int) -> Card3D:
	if slot_idx < 0 or slot_idx >= SLOT_X.size():
		return null
	for c: Card3D in _spawned_cards:
		if is_instance_valid(c) and absf(c.rest_position.x - SLOT_X[slot_idx]) < 0.04:
			return c
	return null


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
			if card.get_parent() != null:
				card.get_parent().remove_child(card)
			if is_headless:
				card.free()
			else:
				card.queue_free()
	_spawned_cards.clear()


func _emit_summary(text: String) -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("card_summary_changed", text)
