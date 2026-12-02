class_name BountyAuctionService
extends RefCounted
## Servicio puro de Encargos VIP (contratos con sobrepago +1.42x y bono Vintage) y
## Subastas Nocturnas Relámpago (sobres Vintage 1999, Slabs Cross-Grade y lotes chase).


static func ensure_bounties(
	day: int,
	existing: Array[Dictionary],
	all_cards: Array[CardDefinition],
	_grading_companies: Dictionary
) -> Array[Dictionary]:
	var active: Array[Dictionary] = []
	for b: Dictionary in existing:
		var is_done: bool = bool(b.get("fulfilled", false))
		var exp_day: int = int(b.get("expires_day", day))
		var done_day: int = int(b.get("fulfilled_day", 0))
		if (not is_done and day <= exp_day) or (is_done and done_day == day):
			active.append(b)

	if all_cards.is_empty():
		return active

	var modern_hits: Array[CardDefinition] = []
	var abyss_cards: Array[CardDefinition] = []
	for cdef: CardDefinition in all_cards:
		if cdef == null:
			continue
		if cdef.set_id == "set_02_abyss":
			abyss_cards.append(cdef)
		if cdef.rarity != "common" and cdef.set_id != "set_vintage_1999":
			modern_hits.append(cdef)
	if modern_hits.is_empty():
		modern_hits = all_cards.duplicate()

	var slot_idx: int = 0
	while active.size() < 3:
		var salt: int = day * 977 + active.size() * 131 + slot_idx * 53
		var template_idx: int = (active.size() + day + slot_idx) % 3
		slot_idx += 1
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = absi(salt) ^ 0xB0071E
		var candidate: Dictionary = _build_bounty_template(day, template_idx, modern_hits, abyss_cards, rng)
		var dup: bool = false
		for ex: Dictionary in active:
			if str(ex.get("bounty_id", "")) == str(candidate.get("bounty_id", "")):
				dup = true
				break
		if not dup:
			active.append(candidate)
		if slot_idx > 12:
			break

	return active


static func card_matches_bounty(
	card: CardInstance,
	card_def: CardDefinition,
	bounty: Dictionary
) -> bool:
	if card == null or card_def == null or bounty.is_empty():
		return false
	if bool(bounty.get("fulfilled", false)):
		return false
	if not card.is_graded:
		return false
	if card.condition != null and not card.condition.is_authentic():
		return false

	var req_company: String = str(bounty.get("target_company", "")).to_upper()
	if not req_company.is_empty() and card.grading_company.to_upper() != req_company:
		return false

	var req_set: String = str(bounty.get("target_set_id", ""))
	if not req_set.is_empty() and card.set_id != req_set:
		return false

	var req_card: String = str(bounty.get("target_card_id", ""))
	if not req_card.is_empty() and card.definition_id != req_card:
		return false

	var req_finish: String = str(bounty.get("target_finish", ""))
	if not req_finish.is_empty() and card.finish != req_finish:
		return false

	var req_rarity: String = str(bounty.get("target_rarity", ""))
	if not req_rarity.is_empty() and card_def.rarity != req_rarity:
		return false

	# Rareza mínima: evita cumplir encargos de lujo con comunes gradeadas a 10.
	var min_rank: int = int(bounty.get("min_rarity_rank", 0))
	if min_rank > 0 and rarity_rank(card_def.rarity) < min_rank:
		return false

	var req_error: bool = bool(bounty.get("require_error", false))
	if req_error and not card.is_error_certified:
		return false

	var min_score: float = float(bounty.get("min_grade_score", 9.0))
	var actual_score: float = card.grade_score if card.grade_score > 0.0 else float(card.psa_grade)
	if actual_score + 0.001 < min_score:
		return false

	return true


static func find_matching_slabs_for_bounty(
	bounty: Dictionary,
	inventory: InventoryService,
	defs_by_id: Dictionary,
	include_favorites: bool = false
) -> Array[InventoryEntry]:
	var matches: Array[InventoryEntry] = []
	if bounty.is_empty() or bool(bounty.get("fulfilled", false)) or inventory == null:
		return matches
	for entry: InventoryEntry in inventory.get_all_entries():
		if entry == null or entry.card == null:
			continue
		if not include_favorites and entry.is_favorite:
			continue
		if entry.location == InventoryEntry.LOC_IN_GRADING or entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
			continue
		var raw_def: Variant = defs_by_id.get(entry.card.definition_id, null)
		var cdef: CardDefinition = raw_def if raw_def is CardDefinition else null
		if card_matches_bounty(entry.card, cdef, bounty):
			matches.append(entry)
	return matches


static func rarity_rank(rarity: String) -> int:
	match rarity:
		"uncommon":
			return 1
		"holo_rare":
			return 2
		"double_rare_ex":
			return 3
		"illustration_rare":
			return 4
		"hyper_rare_gold":
			return 5
	return 0


static func estimate_bounty_payout(
	card: CardInstance,
	card_def: CardDefinition,
	bounty: Dictionary,
	grading_companies: Dictionary,
	has_wall_case: bool = false
) -> float:
	if card == null or card_def == null:
		return float(bounty.get("min_payout_usd", 25.0))
	var co: String = card.grading_company.to_upper()
	var cfg_var: Variant = grading_companies.get(co, {})
	var cfg: Dictionary = cfg_var if cfg_var is Dictionary else {}
	var base_val: float = GradingService.estimate_value_usd(card, card_def, cfg)
	var mult: float = float(bounty.get("payout_mult", 1.42))
	var floor_usd: float = float(bounty.get("min_payout_usd", 25.0))
	var total: float = maxf(floor_usd, base_val * mult)
	if has_wall_case:
		total *= 1.05
	return snappedf(total, 0.01)


static func fulfill_bounty(
	bounty_id: String,
	card_uid: String,
	bounties: Array[Dictionary],
	profile: PlayerProfile,
	inventory: InventoryService,
	defs_by_id: Dictionary,
	grading_companies: Dictionary
) -> Dictionary:
	if profile == null or inventory == null:
		return {"ok": false, "payout_usd": 0.0, "rep_gained": 0, "bonus_packs": 0, "reason": "Estado inválido."}

	var target_bounty: Dictionary = {}
	for b: Dictionary in bounties:
		if str(b.get("bounty_id", "")) == bounty_id:
			target_bounty = b
			break
	if target_bounty.is_empty():
		return {"ok": false, "payout_usd": 0.0, "rep_gained": 0, "bonus_packs": 0, "reason": "Encargo VIP no encontrado."}
	if bool(target_bounty.get("fulfilled", false)):
		return {"ok": false, "payout_usd": 0.0, "rep_gained": 0, "bonus_packs": 0, "reason": "Este encargo ya fue completado."}

	var entry: InventoryEntry = inventory.get_entry(card_uid)
	if entry == null or entry.card == null:
		return {"ok": false, "payout_usd": 0.0, "rep_gained": 0, "bonus_packs": 0, "reason": "Slab no encontrado en inventario."}
	if entry.location == InventoryEntry.LOC_IN_GRADING or entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		return {"ok": false, "payout_usd": 0.0, "rep_gained": 0, "bonus_packs": 0, "reason": "Retira la carta del mercado o envío antes de entregarla."}
	if entry.is_favorite:
		return {"ok": false, "payout_usd": 0.0, "rep_gained": 0, "bonus_packs": 0, "reason": "Carta protegida (★ Favorita): quita la estrella antes de entregarla."}

	var raw_def: Variant = defs_by_id.get(entry.card.definition_id, null)
	var card_def: CardDefinition = raw_def if raw_def is CardDefinition else null
	if not card_matches_bounty(entry.card, card_def, target_bounty):
		return {"ok": false, "payout_usd": 0.0, "rep_gained": 0, "bonus_packs": 0, "reason": "Este Slab no cumple los requisitos del Encargo VIP."}

	var payout: float = estimate_bounty_payout(
		entry.card,
		card_def,
		target_bounty,
		grading_companies,
		profile.has_upgrade("wall_display_case")
	)
	var rep_gain: int = maxi(1, int(target_bounty.get("rep_reward", 5)))
	var bonus_packs: int = maxi(0, int(target_bounty.get("bonus_vintage_pack", 0)))

	inventory.remove_card(card_uid)
	var client_name: String = str(target_bounty.get("client_name", "Cliente VIP"))
	profile.add_cash(payout, "vip_bounty", "Encargo VIP: %s (%s)" % [card_def.name, client_name])
	profile.cards_sold_total += 1
	profile.reputation_points += rep_gain
	if bonus_packs > 0:
		profile.add_packs_for_set("set_vintage_1999", bonus_packs)
	target_bounty["fulfilled"] = true
	target_bounty["fulfilled_day"] = profile.current_day

	var bonus_note: String = " + %d Sobre Orígenes 1999!" % bonus_packs if bonus_packs > 0 else ""
	return {
		"ok": true,
		"payout_usd": payout,
		"rep_gained": rep_gain,
		"bonus_packs": bonus_packs,
		"reason": "¡Encargo VIP completado! +$%.2f, +%d Rep%s" % [payout, rep_gain, bonus_note],
	}


static func generate_daily_auctions(
	day: int,
	all_cards: Array[CardDefinition],
	vintage_cards: Array[CardDefinition],
	grading_companies: Dictionary
) -> Array[Dictionary]:
	var lots: Array[Dictionary] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = absi(day * 15401 + 887) ^ 0xA0C710

	var rivals: Array[String] = [
		"Sra. Valdivia (Inversora)",
		"Kenji Takahashi (Coleccionista)",
		"Club Obsidiana",
		"Estudio Midas",
	]

	# Lote 0: Sobre Sellado Descatalogado Orígenes 1999 (1.ª Edición)
	var v_start: float = snappedf(rng.randf_range(26.0, 32.0), 1.0)
	var v_max: float = snappedf(rng.randf_range(36.0, 48.0), 1.0)
	lots.append({
		"lot_id": "auc_d%d_0" % day,
		"day": day,
		"kind": "sealed_vintage_pack",
		"title": "Sobre Sellado Orígenes 1999 (1.ª Ed.)",
		"subtitle": "Descatalogado (Out-of-Print) • 5 cartas vintage • Posible Aetherion Alfa 1999",
		"set_id": "set_vintage_1999",
		"card_name": "Sobre Orígenes 1999 (1.ª Ed.)",
		"current_bid_usd": v_start,
		"bid_step_usd": 3.0,
		"rival_max_usd": v_max,
		"rounds_left": 4,
		"leader": "opening",
		"rival_name": rivals[day % rivals.size()],
		"status": "open",
		"estimated_value_usd": 38.0,
		"card_dict": {},
	})

	# Lote 1: Oportunidad real de Cross-Grade (VGS 9.0 con frente 51/49 y reverso 71/29 → candidato PCA 10!)
	var cg_pool: Array[CardDefinition] = []
	for cdef: CardDefinition in all_cards:
		if cdef != null and (cdef.rarity == "double_rare_ex" or cdef.rarity == "illustration_rare" or cdef.rarity == "hyper_rare_gold"):
			cg_pool.append(cdef)
	if cg_pool.is_empty():
		for cdef_h: CardDefinition in all_cards:
			if cdef_h != null and cdef_h.rarity == "holo_rare":
				cg_pool.append(cdef_h)
	if cg_pool.is_empty():
		cg_pool = all_cards.duplicate()
	if not cg_pool.is_empty():
		var cg_def: CardDefinition = cg_pool[rng.randi_range(0, cg_pool.size() - 1)]
		var cg_fin: String = _best_finish_for_def(cg_def)
		var cg_seed: int = int(rng.randi() & 0x7FFFFFFF)
		# Frente ultra-limpio (51/49, esquinas/bordes/superficie 0.004) + reverso 71/29 -> VGS da 9.0, ¡PCA daría 10!
		var cg_cond: CardCondition = CardCondition.create_from_params(cg_seed, 0.51, 0.50, 0.004, 0.004, 0.004, [], "", 0.71, 0.50)
		var cg_inst: CardInstance = CardInstance.create_new("auc_cg_d%d_%s" % [day, cg_def.id], cg_def.id, cg_def.set_id, cg_fin, cg_cond)
		var raw_vgs: Variant = grading_companies.get("VGS", {})
		var vgs_cfg: Dictionary = raw_vgs if raw_vgs is Dictionary else {}
		GradingService.apply_grade_to_card(cg_inst, vgs_cfg)
		var vgs_val: float = maxf(2.0, GradingService.estimate_value_usd(cg_inst, cg_def, vgs_cfg))
		var cg_start: float = snappedf(maxf(2.0, vgs_val * 0.72), 1.0)
		var cg_max: float = snappedf(maxf(cg_start + 3.0, vgs_val * 0.96), 1.0)
		var cg_step: float = maxf(1.0, snappedf(vgs_val * 0.08, 1.0))
		lots.append({
			"lot_id": "auc_d%d_1" % day,
			"day": day,
			"kind": "cross_grade_slab",
			"title": "%s — %s %s (Candidata Cross-Grade)" % [cg_def.name, cg_inst.grading_company, cg_inst.grade_label],
			"subtitle": "Frente impecable pero castigada atrás en VGS • ¡Ideal para Crack & Resubmit a PCA!",
			"set_id": cg_def.set_id,
			"card_name": cg_def.name,
			"current_bid_usd": cg_start,
			"bid_step_usd": cg_step,
			"rival_max_usd": cg_max,
			"rounds_left": 4,
			"leader": "opening",
			"rival_name": rivals[(day + 1) % rivals.size()],
			"status": "open",
			"estimated_value_usd": vgs_val,
			"card_dict": cg_inst.to_dict(),
		})

	# Lote 2: Carta Raw de Archivo (Vintage 1999 o Eclipse Abisal Cosmos Holo de alto valor, a veces con polvo limpiable)
	var chase_pool: Array[CardDefinition] = []
	for vdef: CardDefinition in vintage_cards:
		if vdef != null and (vdef.rarity == "holo_rare" or vdef.rarity == "double_rare_ex" or vdef.rarity == "illustration_rare" or vdef.rarity == "hyper_rare_gold"):
			chase_pool.append(vdef)
	for cdef: CardDefinition in all_cards:
		if cdef != null and cdef.set_id == "set_02_abyss" and cdef.supports_finish("cosmos_holo") and cdef.get_base_price("cosmos_holo") >= 3.0:
			chase_pool.append(cdef)
	if chase_pool.is_empty():
		chase_pool = all_cards.duplicate()
	if not chase_pool.is_empty():
		var ch_def: CardDefinition = chase_pool[rng.randi_range(0, chase_pool.size() - 1)]
		var ch_fin: String = _best_finish_for_def(ch_def)
		var ch_seed: int = int(rng.randi() & 0x7FFFFFFF)
		var ch_cond: CardCondition = CardCondition.create_from_params(ch_seed, 0.515, 0.508, 0.012, 0.012, 0.010, [], "", 0.54, 0.51)
		ch_cond.surface_dust = 0.075
		var ch_inst: CardInstance = CardInstance.create_new("auc_raw_d%d_%s" % [day, ch_def.id], ch_def.id, ch_def.set_id, ch_fin, ch_cond)
		var base_raw: float = maxf(2.0, ch_def.get_base_price(ch_fin))
		var ch_start: float = snappedf(maxf(2.0, base_raw * 0.65), 1.0)
		var ch_max: float = snappedf(maxf(ch_start + 3.0, base_raw * 0.92), 1.0)
		var ch_step: float = maxf(1.0, snappedf(base_raw * 0.07, 1.0))
		lots.append({
			"lot_id": "auc_d%d_2" % day,
			"day": day,
			"kind": "raw_chase",
			"title": "%s (%s) — Lote de Bóveda Privada" % [ch_def.name, ch_fin.to_upper().replace("_", " ")],
			"subtitle": "Raw sin gradear con polvo leve de álbum • Gran potencial tras limpieza",
			"set_id": ch_def.set_id,
			"card_name": ch_def.name,
			"current_bid_usd": ch_start,
			"bid_step_usd": ch_step,
			"rival_max_usd": ch_max,
			"rounds_left": 4,
			"leader": "opening",
			"rival_name": rivals[(day + 2) % rivals.size()],
			"status": "open",
			"estimated_value_usd": base_raw,
			"card_dict": ch_inst.to_dict(),
		})

	return lots


static func place_auction_bid(
	lot_id: String,
	auctions: Array[Dictionary],
	profile: PlayerProfile,
	inventory: InventoryService
) -> Dictionary:
	if profile == null or inventory == null:
		return {"ok": false, "status": "error", "reason": "Estado inválido."}

	var lot: Dictionary = {}
	for item: Dictionary in auctions:
		if str(item.get("lot_id", "")) == lot_id:
			lot = item
			break
	if lot.is_empty():
		return {"ok": false, "status": "error", "reason": "Lote de subasta no encontrado."}
	if str(lot.get("status", "open")) != "open":
		return {"ok": false, "status": str(lot.get("status", "closed")), "reason": "Esta subasta ya cerró."}

	var cur_bid: float = float(lot.get("current_bid_usd", 10.0))
	var step: float = maxf(1.0, float(lot.get("bid_step_usd", 3.0)))
	var leader: String = str(lot.get("leader", "opening"))
	var my_bid: float = cur_bid if leader == "opening" else snappedf(cur_bid + step, 0.01)

	if not profile.sandbox_free_mode and profile.cash_usd + 0.0001 < my_bid:
		return {
			"ok": false,
			"status": "open",
			"reason": "Efectivo insuficiente para pujar $%.2f (tienes $%.2f)." % [my_bid, profile.cash_usd],
		}

	var rival_max: float = float(lot.get("rival_max_usd", my_bid))
	var rounds_left: int = maxi(0, int(lot.get("rounds_left", 1)) - 1)
	lot["rounds_left"] = rounds_left
	var rival_name: String = str(lot.get("rival_name", "Rival"))

	if my_bid >= rival_max - 0.01 or (rounds_left <= 0 and my_bid >= rival_max * 0.90):
		var title: String = str(lot.get("title", "Lote"))
		if not profile.try_spend_cash(my_bid, "auction_win", "Subasta Nocturna: %s" % title):
			return {"ok": false, "status": "open", "reason": "Efectivo insuficiente al cerrar martillo."}

		lot["current_bid_usd"] = my_bid
		lot["leader"] = "player"
		lot["status"] = "won"

		var kind: String = str(lot.get("kind", ""))
		if kind == "sealed_vintage_pack":
			var sid: String = str(lot.get("set_id", "set_vintage_1999"))
			profile.add_packs_for_set(sid, 1)
			return {
				"ok": true,
				"status": "won",
				"paid_usd": my_bid,
				"reason": "¡MARTILLO GANADO ($%.2f)! Recibiste 1 Sobre Sellado Orígenes 1999 (1.ª Ed.)." % my_bid,
			}

		var raw_cd: Variant = lot.get("card_dict", {})
		var cd: Dictionary = raw_cd if raw_cd is Dictionary else {}
		var inst: CardInstance = CardInstance.from_dict(cd)
		var loc: String = InventoryEntry.LOC_SLAB_VAULT if inst.is_graded else InventoryEntry.LOC_BINDER
		inventory.register_new_card(inst, loc, -1, profile.current_day)
		profile.record_card_discovered(inst.definition_id, inst.finish)
		return {
			"ok": true,
			"status": "won",
			"paid_usd": my_bid,
			"card": inst,
			"reason": "¡MARTILLO GANADO ($%.2f)! %s enviada a tu colección." % [my_bid, str(lot.get("card_name", "Carta"))],
		}

	if rounds_left <= 0:
		var final_rival: float = snappedf(minf(rival_max, my_bid + step), 0.01)
		lot["current_bid_usd"] = final_rival
		lot["leader"] = "rival"
		lot["status"] = "lost"
		return {
			"ok": true,
			"status": "lost",
			"paid_usd": 0.0,
			"reason": "%s se llevó el lote en el último segundo por $%.2f." % [rival_name, final_rival],
		}

	var counter_bid: float = snappedf(minf(rival_max, my_bid + step), 0.01)
	lot["current_bid_usd"] = counter_bid
	lot["leader"] = "rival"
	return {
		"ok": true,
		"status": "open",
		"paid_usd": 0.0,
		"current_bid_usd": counter_bid,
		"next_bid_usd": snappedf(counter_bid + step, 0.01),
		"reason": "%s contraofertó $%.2f. Te quedan %d rondas antes del martillo." % [rival_name, counter_bid, rounds_left],
	}


static func _build_bounty_template(
	day: int,
	template_idx: int,
	modern_hits: Array[CardDefinition],
	abyss_cards: Array[CardDefinition],
	rng: RandomNumberGenerator
) -> Dictionary:
	var clients: Array[String] = [
		"Colección Privada Akihabara",
		"Fondo de Inversión Prisma",
		"Galería Dekimon Ginebra",
		"Curador Víctor Salgado",
	]
	var client: String = clients[rng.randi_range(0, clients.size() - 1)]
	var exp_day: int = day + 4

	if template_idx == 0:
		var chosen: CardDefinition = modern_hits[rng.randi_range(0, modern_hits.size() - 1)]
		var co: String = "PCA" if rng.randf() < 0.6 else "CGA"
		var min_g: float = 9.0 if rng.randf() < 0.65 else (10.0 if co == "PCA" else 9.5)
		# Piso proporcional a la carta: su valor PCA 9 con sobreprecio VIP + la tarifa de gradeo.
		var best_base: float = 0.0
		for fin_b: String in chosen.supported_finishes:
			best_base = maxf(best_base, chosen.get_base_price(fin_b))
		var t0_floor: float = snappedf(maxf(8.0, best_base * 1.25 * 1.42 + 15.0), 1.0)
		return {
			"bounty_id": "vip_d%d_t0_%s" % [day, chosen.id],
			"client_name": client,
			"title": "Se busca %s (%s %.1f+)" % [chosen.name, co, min_g],
			"description": "Entrega cualquier %s certificado por %s con nota %.1f o superior. Pago 1.42× valor + Reputación." % [chosen.name, co, min_g],
			"target_set_id": chosen.set_id,
			"target_card_id": chosen.id,
			"target_rarity": "",
			"target_finish": "",
			"target_company": co,
			"min_grade_score": min_g,
			"require_error": false,
			"payout_mult": 1.42,
			"min_payout_usd": t0_floor,
			"rep_reward": 5,
			"bonus_vintage_pack": 0,
			"created_day": day,
			"expires_day": exp_day,
			"fulfilled": false,
		}

	if template_idx == 1:
		var use_cosmos: bool = (not abyss_cards.is_empty()) and (rng.randf() < 0.55)
		if use_cosmos:
			return {
				"bounty_id": "vip_d%d_t1_cosmos" % day,
				"client_name": client,
				"title": "Encargo Eclipse Abisal: Slab Cosmos Holo 9+",
				"description": "Entrega una Holo Rara o superior Cosmos Holo de Eclipse Abisal certificada con nota 9.0+ (cualquier empresa).",
				"min_rarity_rank": 2,
				"target_set_id": "set_02_abyss",
				"target_card_id": "",
				"target_rarity": "",
				"target_finish": "cosmos_holo",
				"target_company": "",
				"min_grade_score": 9.0,
				"require_error": false,
				"payout_mult": 1.42,
				"min_payout_usd": 22.0,
				"rep_reward": 6,
				"bonus_vintage_pack": 0,
				"created_day": day,
				"expires_day": exp_day,
				"fulfilled": false,
			}
		return {
			"bounty_id": "vip_d%d_t1_lga" % day,
			"client_name": client,
			"title": "Purista Forense: Cualquier Slab LGA 9+",
			"description": "Entrega un Slab LGA 9.0+ (890+/1000 pts DIG) de una Holo Rara o superior.",
			"min_rarity_rank": 2,
			"target_set_id": "",
			"target_card_id": "",
			"target_rarity": "",
			"target_finish": "",
			"target_company": "LGA",
			"min_grade_score": 9.0,
			"require_error": false,
			"payout_mult": 1.42,
			"min_payout_usd": 20.0,
			"rep_reward": 6,
			"bonus_vintage_pack": 0,
			"created_day": day,
			"expires_day": exp_day,
			"fulfilled": false,
		}

	# Template 2: Contrato VIP de Alto Nivel con BONO DE SOBRE VINTAGE 1999!
	var high_co: String = "" if rng.randf() < 0.5 else "PCA"
	var co_txt: String = "cualquier empresa" if high_co.is_empty() else high_co
	return {
		"bounty_id": "vip_d%d_t2_grail" % day,
		"client_name": client,
		"title": "Bóveda VIP: Slab Grado 10 (%s) + Bono 1999" % co_txt,
		"description": "Entrega un Slab grado 10 (%s) de una Doble Rara o superior. Recompensa 1.45× efectivo + 8 Rep + 1 Sobre Orígenes 1999!" % co_txt,
		"min_rarity_rank": 3,
		"target_set_id": "",
		"target_card_id": "",
		"target_rarity": "",
		"target_finish": "",
		"target_company": high_co,
		"min_grade_score": 10.0,
		"require_error": false,
		"payout_mult": 1.45,
		"min_payout_usd": 40.0,
		"rep_reward": 8,
		"bonus_vintage_pack": 1,
		"created_day": day,
		"expires_day": exp_day,
		"fulfilled": false,
	}


static func _best_finish_for_def(cdef: CardDefinition) -> String:
	for pref: String in ["cosmos_holo", "gold_etched", "full_art_holo", "holo_foil", "reverse_holo"]:
		if cdef.supports_finish(pref):
			return pref
	return cdef.supported_finishes[0] if not cdef.supported_finishes.is_empty() else "standard"
