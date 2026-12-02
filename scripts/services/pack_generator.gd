class_name PackGenerator
extends RefCounted
## Generador determinista de sobres de 5 cartas a partir de definiciones externas.


static func open_pack(
	set_cards: Array[CardDefinition],
	pack_seed: int,
	pack_config: Dictionary = {}
) -> Array[CardInstance]:
	var result: Array[CardInstance] = []
	if set_cards.is_empty():
		return result

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = absi(pack_seed)

	var commons: Array[CardDefinition] = []
	var uncommons: Array[CardDefinition] = []
	var reverse_pool: Array[CardDefinition] = []
	var hits_by_rarity: Dictionary = {}

	for card: CardDefinition in set_cards:
		if card.rarity == "common":
			commons.append(card)
		elif card.rarity == "uncommon":
			uncommons.append(card)
		else:
			if not hits_by_rarity.has(card.rarity):
				var bucket: Array[CardDefinition] = []
				hits_by_rarity[card.rarity] = bucket
			var existing_bucket: Variant = hits_by_rarity[card.rarity]
			if existing_bucket is Array:
				var arr_bucket: Array = existing_bucket
				arr_bucket.append(card)

		if card.supports_finish("reverse_holo"):
			reverse_pool.append(card)

	if commons.is_empty():
		commons = set_cards.duplicate()
	if uncommons.is_empty():
		uncommons = set_cards.duplicate()
	if reverse_pool.is_empty():
		reverse_pool = set_cards.duplicate()

	var slot_idx: int = 0
	var is_vintage: bool = bool(pack_config.get("vintage_print", false))

	# Slots 1 y 2: Comunes (standard)
	for _i: int in range(2):
		var c_def: CardDefinition = _pick_random_def(commons, rng)
		result.append(_instantiate_card(c_def, "standard", pack_seed, slot_idx, rng, is_vintage))
		slot_idx += 1

	# Slot 3: Infrecuente (standard)
	var u_def: CardDefinition = _pick_random_def(uncommons, rng)
	result.append(_instantiate_card(u_def, "standard", pack_seed, slot_idx, rng, is_vintage))
	slot_idx += 1

	# Slot 4: Reverse Holo garantizado
	var rev_def: CardDefinition = _pick_random_def(reverse_pool, rng)
	var rev_finish: String = "reverse_holo" if rev_def.supports_finish("reverse_holo") else _default_finish(rev_def)
	result.append(_instantiate_card(rev_def, rev_finish, pack_seed, slot_idx, rng, is_vintage))
	slot_idx += 1

	# Slot 5: Hit Slot ponderado
	var hit_def: CardDefinition = _pick_hit_card(hits_by_rarity, set_cards, pack_config, rng)
	var hit_finish: String = _pick_hit_finish(hit_def, rng)
	result.append(_instantiate_card(hit_def, hit_finish, pack_seed, slot_idx, rng, is_vintage))

	return result


static func _instantiate_card(
	card_def: CardDefinition,
	finish: String,
	pack_seed: int,
	slot_idx: int,
	rng: RandomNumberGenerator,
	is_vintage: bool = false
) -> CardInstance:
	var card_seed: int = int(rng.randi() & 0x7FFFFFFF)
	var cond: CardCondition = CardCondition.create_vintage_pack_fresh(card_seed) if is_vintage else CardCondition.create_pack_fresh(card_seed)
	var uid: String = "%s_%d_%d" % [card_def.id, absi(pack_seed), slot_idx]
	return CardInstance.create_new(uid, card_def.id, card_def.set_id, finish, cond)


static func _pick_random_def(pool: Array[CardDefinition], rng: RandomNumberGenerator) -> CardDefinition:
	var idx: int = rng.randi_range(0, pool.size() - 1)
	return pool[idx]


static func _pick_hit_card(
	hits_by_rarity: Dictionary,
	fallback_cards: Array[CardDefinition],
	pack_config: Dictionary,
	rng: RandomNumberGenerator
) -> CardDefinition:
	var raw_weights: Variant = pack_config.get("hit_slot_weights", {})
	var weights: Dictionary = raw_weights if raw_weights is Dictionary else {}
	if weights.is_empty():
		weights = {
			"holo_rare": 52,
			"double_rare_ex": 26,
			"illustration_rare": 15,
			"hyper_rare_gold": 7,
		}

	var available_rarities: Array[String] = []
	var total_weight: float = 0.0
	for rarity_key: Variant in weights.keys():
		var r_name: String = str(rarity_key)
		if hits_by_rarity.has(r_name):
			var w: float = maxf(0.0, float(weights[rarity_key]))
			if w > 0.0:
				available_rarities.append(r_name)
				total_weight += w

	if available_rarities.is_empty() or total_weight <= 0.0:
		return _pick_random_def(fallback_cards, rng)

	var roll: float = rng.randf() * total_weight
	var accum: float = 0.0
	var chosen_rarity: String = available_rarities[0]
	for r_name: String in available_rarities:
		accum += float(weights[r_name])
		if roll <= accum:
			chosen_rarity = r_name
			break

	var raw_bucket: Variant = hits_by_rarity.get(chosen_rarity, [])
	if raw_bucket is Array:
		var bucket: Array = raw_bucket
		if not bucket.is_empty():
			var idx: int = rng.randi_range(0, bucket.size() - 1)
			var chosen: Variant = bucket[idx]
			if chosen is CardDefinition:
				return chosen

	return _pick_random_def(fallback_cards, rng)


static func _pick_hit_finish(card_def: CardDefinition, rng: RandomNumberGenerator = null) -> String:
	var candidates: Array[String] = []
	for preferred: String in ["gold_etched", "cosmos_holo", "full_art_holo", "holo_foil"]:
		if card_def.supports_finish(preferred):
			candidates.append(preferred)
	if candidates.is_empty():
		return _default_finish(card_def)
	if candidates.size() == 1 or rng == null:
		return candidates[0]
	# Si la carta soporta varios acabados especiales (ej. cosmos_holo + holo_foil en ori_003),
	# ponderamos hacia el chase principal (70%) sin volver inobtenibles las variantes secundarias.
	if rng.randf() < 0.70:
		return candidates[0]
	return candidates[rng.randi_range(1, candidates.size() - 1)]


static func _default_finish(card_def: CardDefinition) -> String:
	if card_def.supported_finishes.is_empty():
		return "standard"
	return card_def.supported_finishes[0]
