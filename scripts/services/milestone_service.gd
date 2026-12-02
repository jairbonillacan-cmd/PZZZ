class_name MilestoneService
extends RefCounted
## Servicio puro de metas de carrera y contratos de coleccionista con recompensas reclamables una vez.


static func evaluate_milestones(
	profile: PlayerProfile,
	inventory: InventoryService,
	set_cards: Array[CardDefinition],
	milestones_cfg: Dictionary,
	extra_sets: Dictionary = {}
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if profile == null:
		return results

	var dex_stats: Dictionary = profile.get_set_dex_progress(set_cards)
	var discovered_species: int = int(dex_stats.get("discovered_species", 0))
	var grail_count: int = _count_grail_slabs(inventory)

	var raw_list: Variant = milestones_cfg.get("milestones", [])
	if not (raw_list is Array):
		return results
	var arr: Array = raw_list

	for item_var: Variant in arr:
		if not (item_var is Dictionary):
			continue
		var item: Dictionary = item_var
		var mid: String = str(item.get("id", ""))
		var metric: String = str(item.get("metric", ""))
		var target: int = maxi(1, int(item.get("target", 1)))
		# Metas de Set Dex de otras expansiones: "set_id" en la meta cuenta solo las especies de ese set.
		var species_for_item: int = discovered_species
		var item_set: String = str(item.get("set_id", ""))
		if not item_set.is_empty():
			species_for_item = 0
			var raw_other: Variant = extra_sets.get(item_set, null)
			if raw_other is Array:
				var other_cards: Array[CardDefinition] = []
				for c_v: Variant in (raw_other as Array):
					if c_v is CardDefinition:
						other_cards.append(c_v)
				species_for_item = int(profile.get_set_dex_progress(other_cards).get("discovered_species", 0))
		var cur_val: int = _read_metric_value(metric, profile, species_for_item, grail_count)
		var is_done: bool = cur_val >= target
		var is_claimed: bool = profile.has_claimed_milestone(mid)
		var pct: float = clampf(float(cur_val) / float(target), 0.0, 1.0)

		results.append({
			"id": mid,
			"title": str(item.get("title", mid)),
			"description": str(item.get("description", "")),
			"metric": metric,
			"current_value": cur_val,
			"target": target,
			"progress_ratio": pct,
			"is_completed": is_done,
			"is_claimed": is_claimed,
			"can_claim": is_done and not is_claimed,
			"reward_cash_usd": snappedf(float(item.get("reward_cash_usd", 0.0)), 0.01),
			"reward_rep": maxi(0, int(item.get("reward_rep", 0))),
			"reward_packs": maxi(0, int(item.get("reward_packs", 0))),
			"hint": str(item.get("hint", "")),
			"is_tutorial": bool(item.get("tutorial", false)),
		})

	return results


static func claim_milestone(
	milestone_id: String,
	profile: PlayerProfile,
	inventory: InventoryService,
	set_cards: Array[CardDefinition],
	milestones_cfg: Dictionary,
	extra_sets: Dictionary = {}
) -> Dictionary:
	if profile == null or milestone_id.is_empty():
		return {"ok": false, "reason": "Meta inválida."}

	var evaluated: Array[Dictionary] = evaluate_milestones(profile, inventory, set_cards, milestones_cfg, extra_sets)
	for m: Dictionary in evaluated:
		if str(m.get("id", "")) != milestone_id:
			continue
		if bool(m.get("is_claimed", false)):
			return {"ok": false, "reason": "Esta meta ya fue reclamada."}
		if not bool(m.get("is_completed", false)):
			return {"ok": false, "reason": "Todavía no cumples el objetivo de esta meta."}

		var title: String = str(m.get("title", milestone_id))
		var cash_rew: float = float(m.get("reward_cash_usd", 0.0))
		var rep_rew: int = int(m.get("reward_rep", 0))
		var packs_rew: int = int(m.get("reward_packs", 0))

		profile.claimed_milestones.append(milestone_id)
		if cash_rew > 0.0:
			profile.add_cash(cash_rew, "milestone", "Meta: %s" % title)
		profile.reputation_points += rep_rew
		if packs_rew > 0:
			profile.add_packs_for_set(PlayerProfile.DEFAULT_SET_ID, packs_rew)

		var parts: Array[String] = []
		if cash_rew > 0.0:
			parts.append("+$%.2f" % cash_rew)
		if rep_rew > 0:
			parts.append("+%d Rep" % rep_rew)
		if packs_rew > 0:
			parts.append("+%d Sobres" % packs_rew)

		return {
			"ok": true,
			"id": milestone_id,
			"title": title,
			"cash_usd": cash_rew,
			"rep": rep_rew,
			"packs": packs_rew,
			"reason": "¡Meta completada (%s): %s!" % [title, ", ".join(parts)],
		}

	return {"ok": false, "reason": "Meta no encontrada."}


static func _read_metric_value(
	metric: String,
	profile: PlayerProfile,
	discovered_species: int,
	grail_count: int
) -> int:
	match metric:
		"cards_graded_total":
			return profile.cards_graded_total
		"packs_opened_total":
			return profile.packs_opened_total
		"cards_sold_total":
			return profile.cards_sold_total
		"conventions_completed":
			return profile.conventions_completed
		"reputation_points":
			return profile.reputation_points
		"discovered_species":
			return discovered_species
		"has_grail_slab":
			return grail_count
		"price_checks_total":
			return profile.price_checks_total
		"cards_listed_total":
			return profile.cards_listed_total
	return 0


static func _count_grail_slabs(inventory: InventoryService) -> int:
	if inventory == null:
		return 0
	var count: int = 0
	for entry: InventoryEntry in inventory.get_all_entries():
		if entry == null or entry.card == null or not entry.card.is_graded:
			continue
		var c: CardInstance = entry.card
		if c.is_black_label or c.is_pristine or (c.is_error_certified and c.psa_grade >= 10) or c.score_1000 >= 990:
			count += 1
	return count
