class_name InventoryService
extends RefCounted
## Servicio puro de inventario de colección: registro sin duplicados, enrutado Álbum/Bóveda, filtros y valuación.

var _entries_by_uid: Dictionary = {}
var _ordered_uids: Array[String] = []
var _uid_seq: int = 1


func clear() -> void:
	_entries_by_uid.clear()
	_ordered_uids.clear()
	_uid_seq = 1


func generate_unique_uid(prefix: String = "card") -> String:
	var clean_prefix: String = prefix.strip_edges()
	if clean_prefix.is_empty():
		clean_prefix = "card"
	var candidate: String = "%s_%04d" % [clean_prefix, _uid_seq]
	_uid_seq += 1
	while _entries_by_uid.has(candidate):
		candidate = "%s_%04d" % [clean_prefix, _uid_seq]
		_uid_seq += 1
	return candidate


func register_new_card(
	card: CardInstance,
	location: String = "",
	slot_index: int = -1,
	acquired_day: int = 1
) -> InventoryEntry:
	if card == null:
		return null

	if card.instance_uid.is_empty():
		card.instance_uid = generate_unique_uid(card.definition_id)
	elif _entries_by_uid.has(card.instance_uid):
		var existing: InventoryEntry = get_entry(card.instance_uid)
		if existing != null and existing.card != card:
			card.instance_uid = generate_unique_uid(card.instance_uid)

	return upsert_card(card, location, slot_index, acquired_day)


func upsert_card(
	card: CardInstance,
	location: String = "",
	slot_index: int = -1,
	acquired_day: int = 1
) -> InventoryEntry:
	if card == null:
		return null
	if card.instance_uid.is_empty():
		card.instance_uid = generate_unique_uid(card.definition_id)

	var uid: String = card.instance_uid
	var existing: InventoryEntry = get_entry(uid)
	if existing != null:
		existing.card = card
		if not location.is_empty():
			existing.location = location
		elif existing.is_in_storage():
			existing.location = existing.get_default_storage_location()
		var is_desk_loc: bool = (existing.location == InventoryEntry.LOC_PLAYMAT or existing.location == InventoryEntry.LOC_TROPHY_SHELF)
		if is_desk_loc:
			var next_slot: int = slot_index if (not location.is_empty() or slot_index >= 0) else existing.slot_index
			if next_slot >= 0:
				var occupant: InventoryEntry = find_slot_occupant(existing.location, next_slot)
				if occupant != null and occupant != existing:
					occupant.location = occupant.get_default_storage_location()
					occupant.slot_index = -1
			existing.slot_index = next_slot
		else:
			existing.slot_index = -1
		return existing

	var target_loc: String = location
	if target_loc.is_empty():
		target_loc = InventoryEntry.LOC_SLAB_VAULT if (card.is_graded or card.protection == "slabbed") else InventoryEntry.LOC_BINDER
	var clean_slot: int = slot_index if (target_loc == InventoryEntry.LOC_PLAYMAT or target_loc == InventoryEntry.LOC_TROPHY_SHELF) else -1
	if clean_slot >= 0:
		var occupant: InventoryEntry = find_slot_occupant(target_loc, clean_slot)
		if occupant != null:
			occupant.location = occupant.get_default_storage_location()
			occupant.slot_index = -1
	var entry: InventoryEntry = InventoryEntry.create(card, target_loc, clean_slot, acquired_day)
	_entries_by_uid[uid] = entry
	_ordered_uids.append(uid)
	return entry


func has_uid(uid: String) -> bool:
	return _entries_by_uid.has(uid)


func get_entry(uid: String) -> InventoryEntry:
	if not _entries_by_uid.has(uid):
		return null
	var raw: Variant = _entries_by_uid[uid]
	if raw is InventoryEntry:
		return raw
	return null


func get_card(uid: String) -> CardInstance:
	var entry: InventoryEntry = get_entry(uid)
	return entry.card if entry != null else null


func remove_card(uid: String) -> bool:
	if not _entries_by_uid.has(uid):
		return false
	_entries_by_uid.erase(uid)
	_ordered_uids.erase(uid)
	return true


func remove_cards_batch(uids: Array[String]) -> int:
	if uids.is_empty():
		return 0
	var to_remove: Dictionary = {}
	var removed: int = 0
	for uid: String in uids:
		if _entries_by_uid.has(uid):
			_entries_by_uid.erase(uid)
			to_remove[uid] = true
			removed += 1
	if removed == 0:
		return 0
	var kept: Array[String] = []
	kept.resize(_ordered_uids.size() - removed)
	var write_idx: int = 0
	for existing_uid: String in _ordered_uids:
		if not to_remove.has(existing_uid):
			kept[write_idx] = existing_uid
			write_idx += 1
	_ordered_uids = kept
	return removed


func get_total_count() -> int:
	return _ordered_uids.size()


func get_all_entries() -> Array[InventoryEntry]:
	var result: Array[InventoryEntry] = []
	for uid: String in _ordered_uids:
		var entry: InventoryEntry = get_entry(uid)
		if entry != null and entry.card != null:
			result.append(entry)
	return result


func get_entries_in_location(location: String) -> Array[InventoryEntry]:
	var result: Array[InventoryEntry] = []
	for uid: String in _ordered_uids:
		var entry: InventoryEntry = get_entry(uid)
		if entry != null and entry.card != null and entry.location == location:
			result.append(entry)
	if location == InventoryEntry.LOC_PLAYMAT or location == InventoryEntry.LOC_TROPHY_SHELF:
		result.sort_custom(func(a: InventoryEntry, b: InventoryEntry) -> bool:
			return a.slot_index < b.slot_index
		)
	return result


func find_slot_occupant(location: String, slot_index: int) -> InventoryEntry:
	if slot_index < 0:
		return null
	for uid: String in _ordered_uids:
		var entry: InventoryEntry = get_entry(uid)
		if entry != null and entry.location == location and entry.slot_index == slot_index:
			return entry
	return null


func move_to_storage(uid: String) -> String:
	var entry: InventoryEntry = get_entry(uid)
	if entry == null:
		return ""
	var dest: String = entry.get_default_storage_location()
	entry.location = dest
	entry.slot_index = -1
	return dest


func stow_all_from_location(from_location: String) -> int:
	var moved: int = 0
	for uid: String in _ordered_uids:
		var entry: InventoryEntry = get_entry(uid)
		if entry != null and entry.location == from_location:
			entry.location = entry.get_default_storage_location()
			entry.slot_index = -1
			moved += 1
	return moved


func move_to_slot(uid: String, target_location: String, target_slot: int) -> InventoryEntry:
	var entry: InventoryEntry = get_entry(uid)
	if entry == null:
		return null

	var displaced: InventoryEntry = null
	if target_slot >= 0:
		var occupant: InventoryEntry = find_slot_occupant(target_location, target_slot)
		if occupant != null and occupant != entry:
			occupant.location = occupant.get_default_storage_location()
			occupant.slot_index = -1
			displaced = occupant

	entry.location = target_location
	entry.slot_index = target_slot
	return displaced


func sync_card_graded_state(uid: String) -> void:
	var entry: InventoryEntry = get_entry(uid)
	if entry == null or entry.card == null:
		return
	if entry.location == InventoryEntry.LOC_BINDER and (entry.card.is_graded or entry.card.protection == "slabbed"):
		entry.location = InventoryEntry.LOC_SLAB_VAULT
		entry.slot_index = -1


func toggle_favorite(uid: String) -> bool:
	var entry: InventoryEntry = get_entry(uid)
	if entry == null:
		return false
	entry.is_favorite = not entry.is_favorite
	return entry.is_favorite


func estimate_entry_value(
	entry: InventoryEntry,
	defs_by_id: Dictionary,
	grading_companies: Dictionary,
	default_company: String = "PCA"
) -> float:
	if entry == null or entry.card == null:
		return 0.0
	var card: CardInstance = entry.card
	var raw_def: Variant = defs_by_id.get(card.definition_id, null)
	if not (raw_def is CardDefinition):
		return 0.0
	var card_def: CardDefinition = raw_def

	var co_code: String = default_company
	if card.is_graded and not card.grading_company.is_empty():
		co_code = card.grading_company.to_upper()
	var cfg: Dictionary = _resolve_company_cfg(grading_companies, co_code, default_company)
	return GradingService.estimate_value_usd(card, card_def, cfg)


func query_collection(
	filter_opts: Dictionary,
	defs_by_id: Dictionary,
	grading_companies: Dictionary,
	default_company: String = "PCA"
) -> Array[InventoryEntry]:
	var tab: String = str(filter_opts.get("tab", "all")).to_lower()
	var set_filter: String = str(filter_opts.get("set_id", "")).strip_edges()
	var company_filter: String = str(filter_opts.get("company", "")).strip_edges().to_upper()
	var rarity_filter: String = str(filter_opts.get("rarity", "")).strip_edges().to_lower()
	var search_q: String = str(filter_opts.get("search", "")).strip_edges().to_lower()
	var sort_by: String = str(filter_opts.get("sort_by", "value_desc")).to_lower()

	var filtered: Array[InventoryEntry] = []
	var order_index: Dictionary = {}
	var value_cache: Dictionary = {}
	var dupe_uid_set: Dictionary = {}
	if tab == "dupes":
		var dupe_prev: Dictionary = preview_duplicate_bulk_sale(defs_by_id, grading_companies, 999999.0, 1.0)
		var raw_dupes: Variant = dupe_prev.get("sellable_uids", [])
		if raw_dupes is Array:
			for du: Variant in (raw_dupes as Array):
				dupe_uid_set[str(du)] = true

	for idx: int in range(_ordered_uids.size()):
		var uid: String = _ordered_uids[idx]
		order_index[uid] = idx
		var entry: InventoryEntry = get_entry(uid)
		if entry == null or entry.card == null:
			continue
		var card: CardInstance = entry.card
		var raw_def: Variant = defs_by_id.get(card.definition_id, null)
		var card_def: CardDefinition = raw_def if raw_def is CardDefinition else null

		match tab:
			"binder", "raw":
				if card.is_graded or card.protection == "slabbed":
					continue
			"slab_vault":
				if not card.is_graded and card.protection != "slabbed":
					continue
			"active_desk":
				if not entry.is_on_desk():
					continue
			"favorites":
				if not entry.is_favorite:
					continue
			"dupes":
				if not dupe_uid_set.has(uid):
					continue

		if not set_filter.is_empty():
			if card.set_id != set_filter:
				continue

		if not company_filter.is_empty():
			if company_filter == "MISPRINT":
				var has_mp: bool = card.is_error_certified or (card.condition != null and not card.condition.detect_misprint_kind().is_empty())
				if not has_mp:
					continue
			else:
				if not card.is_graded or card.grading_company.to_upper() != company_filter:
					continue

		if not rarity_filter.is_empty():
			if card_def == null or card_def.rarity.to_lower() != rarity_filter:
				continue

		if not search_q.is_empty():
			var hay_name: String = card_def.name.to_lower() if card_def != null else card.definition_id.to_lower()
			var hay_num: String = card_def.collector_number.to_lower() if card_def != null else ""
			var hay_cert: String = card.cert_number.to_lower()
			var hay_lbl: String = card.grade_label.to_lower()
			var hay_fin: String = card.finish.to_lower()
			if (
				not hay_name.contains(search_q)
				and not hay_num.contains(search_q)
				and not hay_cert.contains(search_q)
				and not hay_lbl.contains(search_q)
				and not hay_fin.contains(search_q)
			):
				continue

		value_cache[uid] = estimate_entry_value(entry, defs_by_id, grading_companies, default_company)
		filtered.append(entry)

	filtered.sort_custom(func(a: InventoryEntry, b: InventoryEntry) -> bool:
		var uid_a: String = a.get_uid()
		var uid_b: String = b.get_uid()
		var val_a: float = float(value_cache.get(uid_a, 0.0))
		var val_b: float = float(value_cache.get(uid_b, 0.0))
		var idx_a: int = int(order_index.get(uid_a, 0))
		var idx_b: int = int(order_index.get(uid_b, 0))

		match sort_by:
			"collector_asc":
				if a.card.set_id != b.card.set_id:
					return a.card.set_id < b.card.set_id
				var raw_da: Variant = defs_by_id.get(a.card.definition_id, null)
				var raw_db: Variant = defs_by_id.get(b.card.definition_id, null)
				var na: String = (raw_da as CardDefinition).collector_number if raw_da is CardDefinition else a.card.definition_id
				var nb: String = (raw_db as CardDefinition).collector_number if raw_db is CardDefinition else b.card.definition_id
				if na != nb:
					return na < nb
				return val_a > val_b
			"grade_desc":
				var ga: float = _entry_grade_rank(a)
				var gb: float = _entry_grade_rank(b)
				if not is_equal_approx(ga, gb):
					return ga > gb
				return val_a > val_b
			"recent_desc":
				return idx_a > idx_b
			_:
				if not is_equal_approx(val_a, val_b):
					return val_a > val_b
				return idx_a > idx_b
	)

	return filtered


func compute_portfolio_stats(
	defs_by_id: Dictionary,
	grading_companies: Dictionary,
	default_company: String = "PCA"
) -> Dictionary:
	var total_cards: int = 0
	var raw_count: int = 0
	var slab_count: int = 0
	var playmat_count: int = 0
	var shelf_count: int = 0
	var binder_count: int = 0
	var vault_count: int = 0
	var total_val: float = 0.0
	var slabs_val: float = 0.0
	var raw_val: float = 0.0

	for uid: String in _ordered_uids:
		var entry: InventoryEntry = get_entry(uid)
		if entry == null or entry.card == null:
			continue
		total_cards += 1
		var val: float = estimate_entry_value(entry, defs_by_id, grading_companies, default_company)
		total_val += val

		var is_slab: bool = entry.card.is_graded or entry.card.protection == "slabbed"
		if is_slab:
			slab_count += 1
			slabs_val += val
		else:
			raw_count += 1
			raw_val += val

		match entry.location:
			InventoryEntry.LOC_PLAYMAT:
				playmat_count += 1
			InventoryEntry.LOC_TROPHY_SHELF:
				shelf_count += 1
			InventoryEntry.LOC_BINDER:
				binder_count += 1
			InventoryEntry.LOC_SLAB_VAULT:
				vault_count += 1

	return {
		"total_cards": total_cards,
		"raw_count": raw_count,
		"slab_count": slab_count,
		"playmat_count": playmat_count,
		"shelf_count": shelf_count,
		"binder_count": binder_count,
		"vault_count": vault_count,
		"total_value_usd": snappedf(total_val, 0.01),
		"slabs_value_usd": snappedf(slabs_val, 0.01),
		"raw_value_usd": snappedf(raw_val, 0.01),
	}


func to_dict() -> Dictionary:
	var serialized: Array[Dictionary] = []
	for uid: String in _ordered_uids:
		var entry: InventoryEntry = get_entry(uid)
		if entry != null and entry.card != null:
			serialized.append(entry.to_dict())
	return {
		"uid_seq": _uid_seq,
		"entries": serialized,
	}


func load_from_dict(data: Dictionary) -> void:
	clear()
	_uid_seq = maxi(1, int(data.get("uid_seq", 1)))
	var raw_entries: Variant = data.get("entries", [])
	if raw_entries is Array:
		var arr: Array = raw_entries
		for item_var: Variant in arr:
			if item_var is Dictionary:
				var entry_dict: Dictionary = item_var
				var entry: InventoryEntry = InventoryEntry.from_dict(entry_dict)
				if entry.card == null:
					continue
				if entry.card.instance_uid.is_empty() or _entries_by_uid.has(entry.card.instance_uid):
					entry.card.instance_uid = generate_unique_uid(entry.card.definition_id)
				var uid: String = entry.card.instance_uid
				_entries_by_uid[uid] = entry
				_ordered_uids.append(uid)


func get_variant_copy_counts() -> Dictionary:
	var counts: Dictionary = {}
	for uid: String in _ordered_uids:
		var entry: InventoryEntry = get_entry(uid)
		if entry == null or entry.card == null:
			continue
		var vkey: String = "%s|%s" % [entry.card.definition_id, entry.card.finish]
		counts[vkey] = int(counts.get(vkey, 0)) + 1
	return counts


func count_variant_copies(definition_id: String, finish: String) -> int:
	var count: int = 0
	for uid: String in _ordered_uids:
		var entry: InventoryEntry = get_entry(uid)
		if entry != null and entry.card != null and entry.card.definition_id == definition_id and entry.card.finish == finish:
			count += 1
	return count


func preview_duplicate_bulk_sale(
	defs_by_id: Dictionary,
	grading_companies: Dictionary,
	max_unit_value_usd: float = 8.0,
	payout_rate: float = 0.82,
	only_uids: Array[String] = [],
	default_company: String = "PCA"
) -> Dictionary:
	var groups: Dictionary = {}
	for uid: String in _ordered_uids:
		var entry: InventoryEntry = get_entry(uid)
		if entry == null or entry.card == null:
			continue
		var vkey: String = "%s|%s" % [entry.card.definition_id, entry.card.finish]
		if not groups.has(vkey):
			var fresh_list: Array[InventoryEntry] = []
			groups[vkey] = fresh_list
		var g_arr: Array[InventoryEntry] = groups[vkey]
		g_arr.append(entry)

	var only_map: Dictionary = {}
	for u_f: String in only_uids:
		only_map[u_f] = true

	var sellable_uids: Array[String] = []
	var raw_sum: float = 0.0

	var group_keys: Array[String] = []
	for gk: Variant in groups.keys():
		group_keys.append(str(gk))
	group_keys.sort()

	for vkey: String in group_keys:
		var raw_g: Variant = groups[vkey]
		if not (raw_g is Array):
			continue
		var g_list: Array[InventoryEntry] = raw_g
		if g_list.size() < 2:
			continue

		# Ordena de mejor a peor calidad y protege SIEMPRE la copia índice 0 para el Set Dex / mejor candidata
		g_list.sort_custom(func(a: InventoryEntry, b: InventoryEntry) -> bool:
			var sa: float = _card_keeper_score(a)
			var sb: float = _card_keeper_score(b)
			if not is_equal_approx(sa, sb):
				return sa > sb
			return a.get_uid() < b.get_uid()
		)

		for idx: int in range(1, g_list.size()):
			var e: InventoryEntry = g_list[idx]
			if e == null or e.card == null:
				continue
			if e.card.is_graded or e.card.protection == "slabbed":
				continue
			if e.is_favorite:
				continue
			if (
				e.location == InventoryEntry.LOC_LISTED_FOR_SALE
				or e.location == InventoryEntry.LOC_IN_GRADING
				or e.location == InventoryEntry.LOC_TROPHY_SHELF
			):
				continue
			if e.card.condition != null and not e.card.condition.is_authentic():
				continue
			if e.card.is_error_certified or (e.card.condition != null and not e.card.condition.detect_misprint_kind().is_empty()):
				continue
			if not only_map.is_empty() and not only_map.has(e.get_uid()):
				continue
			var unit_val: float = estimate_entry_value(e, defs_by_id, grading_companies, default_company)
			if unit_val <= 0.0 or unit_val > max_unit_value_usd + 0.0001:
				continue
			sellable_uids.append(e.get_uid())
			raw_sum += unit_val

	return {
		"count": sellable_uids.size(),
		"sellable_uids": sellable_uids,
		"raw_total_usd": snappedf(raw_sum, 0.01),
		"payout_usd": snappedf(raw_sum * payout_rate, 0.01),
		"payout_rate": payout_rate,
	}


func _card_keeper_score(entry: InventoryEntry) -> float:
	if entry == null or entry.card == null:
		return -1000.0
	var score: float = 0.0
	var card: CardInstance = entry.card
	if card.is_graded or card.protection == "slabbed":
		score += 2000.0 + _entry_grade_rank(entry) * 10.0
	if entry.is_favorite:
		score += 1500.0
	if card.is_error_certified or (card.condition != null and not card.condition.detect_misprint_kind().is_empty()):
		score += 1600.0
	if entry.location == InventoryEntry.LOC_TROPHY_SHELF:
		score += 1200.0
	if entry.location == InventoryEntry.LOC_IN_GRADING or entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		score += 1000.0
	if card.condition != null:
		var cond: CardCondition = card.condition
		if not cond.is_authentic():
			score -= 500.0
		var wear_pen: float = (
			cond.corner_wear * 3.0
			+ cond.edge_wear * 3.0
			+ cond.get_effective_surface_wear() * 2.5
			+ absf(cond.centering_x - 0.50) * 4.0
			+ absf(cond.centering_y - 0.50) * 4.0
			+ float(cond.scratches.size()) * 0.5
		)
		score += 10.0 - wear_pen
	if card.protection == "toploader":
		score += 0.4
	elif card.protection == "sleeved":
		score += 0.2
	return score


func _entry_grade_rank(entry: InventoryEntry) -> float:
	if entry == null or entry.card == null or not entry.card.is_graded:
		return -1.0
	var card: CardInstance = entry.card
	var base_score: float = card.grade_score if card.grade_score > 0.0 else float(card.psa_grade)
	var bonus: float = 0.0
	if card.is_black_label:
		bonus = 1.0
	elif card.is_pristine:
		bonus = 0.6
	elif card.score_1000 > 0:
		bonus = float(card.score_1000) / 10000.0
	return base_score + bonus


func _resolve_company_cfg(grading_companies: Dictionary, company_code: String, default_company: String) -> Dictionary:
	if grading_companies.has(company_code):
		var raw: Variant = grading_companies[company_code]
		if raw is Dictionary:
			return raw
	if grading_companies.has(default_company):
		var raw_def: Variant = grading_companies[default_company]
		if raw_def is Dictionary:
			return raw_def
	return grading_companies
