class_name MarketService
extends RefCounted
## Servicio puro de mercado online: tendencias diarias, liquidez por certificadora, ofertas y caza de cartas Raw.


static func get_daily_trend(day: int, market_cfg: Dictionary) -> Dictionary:
	var raw_elems: Variant = market_cfg.get("hot_elements", null)
	var hot_element: String = "fire"
	if raw_elems is Array and not (raw_elems as Array).is_empty():
		var arr: Array = raw_elems
		hot_element = str(arr[absi(day * 3 + 1) % arr.size()])
	else:
		var fallback: PackedStringArray = PackedStringArray(["fire", "water", "grass", "electric", "psychic", "metal", "dragon"])
		hot_element = fallback[absi(day * 3 + 1) % fallback.size()]
	return {
		"hot_element": hot_element,
		"hot_bonus_mult": float(market_cfg.get("hot_bonus_mult", 1.12)),
	}


static func list_card_for_sale(
	inventory: InventoryService,
	listings: Dictionary,
	uid: String,
	asking_price_usd: float,
	day: int
) -> bool:
	if inventory == null or uid.is_empty():
		return false
	var entry: InventoryEntry = inventory.get_entry(uid)
	if entry == null or entry.card == null:
		return false
	if entry.location == InventoryEntry.LOC_IN_GRADING or entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		return false
	if entry.is_favorite:
		return false

	entry.location = InventoryEntry.LOC_LISTED_FOR_SALE
	entry.slot_index = -1
	listings[uid] = {
		"uid": uid,
		"asking_price_usd": snappedf(maxf(0.25, asking_price_usd), 0.01),
		"listed_day": maxi(1, day),
	}
	return true


static func unlist_card(
	inventory: InventoryService,
	listings: Dictionary,
	offers: Array[Dictionary],
	uid: String
) -> bool:
	if inventory == null or uid.is_empty():
		return false
	if listings.has(uid):
		listings.erase(uid)
	for i: int in range(offers.size() - 1, -1, -1):
		if str(offers[i].get("uid", "")) == uid:
			offers.remove_at(i)
	var entry: InventoryEntry = inventory.get_entry(uid)
	if entry != null and entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		inventory.move_to_storage(uid)
		return true
	return false


static func generate_offers_for_listings(
	day: int,
	inventory: InventoryService,
	listings: Dictionary,
	existing_offers: Array[Dictionary],
	defs_by_id: Dictionary,
	grading_companies: Dictionary,
	market_cfg: Dictionary,
	force_immediate: bool = false,
	wall_case_bonus: bool = false,
	price_cfg: Dictionary = {},
	cooldown_day_by_uid: Dictionary = {}
) -> Array[Dictionary]:
	var created: Array[Dictionary] = []
	if inventory == null or listings.is_empty():
		return created

	var trend: Dictionary = get_daily_trend(day, market_cfg)
	var hot_elem: String = str(trend.get("hot_element", ""))
	var hot_mult: float = float(trend.get("hot_bonus_mult", 1.12))

	var raw_archs: Variant = market_cfg.get("buyer_archetypes", {})
	var archs: Dictionary = raw_archs if raw_archs is Dictionary else {}

	var existing_uids: Dictionary = {}
	for off: Dictionary in existing_offers:
		existing_uids[str(off.get("uid", ""))] = true

	var listing_keys: Array[String] = []
	for k: Variant in listings.keys():
		listing_keys.append(str(k))
	listing_keys.sort()

	for uid: String in listing_keys:
		if existing_uids.has(uid):
			continue
		var entry: InventoryEntry = inventory.get_entry(uid)
		if entry == null or entry.card == null:
			listings.erase(uid)
			continue
		var card: CardInstance = entry.card
		var raw_def: Variant = defs_by_id.get(card.definition_id, null)
		var card_def: CardDefinition = raw_def if raw_def is CardDefinition else null
		if card_def == null:
			continue

		var raw_list_data: Variant = listings[uid]
		if not (raw_list_data is Dictionary):
			continue
		var list_data: Dictionary = raw_list_data
		if not force_immediate and (int(list_data.get("rejected_day", -1)) == day or int(cooldown_day_by_uid.get(uid, -1)) == day):
			continue
		var asking: float = float(list_data.get("asking_price_usd", 1.0))

		var market_val: float = inventory.estimate_entry_value(entry, defs_by_id, grading_companies, "PCA")
		if not price_cfg.is_empty():
			var mkt_idx: float = PriceGuideService.market_index(card_def, card.finish, day, price_cfg, market_cfg)
			market_val = snappedf(market_val * mkt_idx, 0.01)
		elif card_def.element == hot_elem:
			market_val = snappedf(market_val * hot_mult, 0.01)
		if wall_case_bonus and market_val > 0.0:
			market_val = snappedf(market_val * 1.05, 0.01)
		# Si el jugador lista una carta falsa/alterada sin certificar, compradores ingenuos pujan con valor base aparente
		if market_val <= 0.0 and card.condition != null and not card.condition.is_authentic():
			market_val = maxf(1.0, card_def.get_base_price(card.finish))

		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = absi(uid.hash()) ^ (day * 4099 + 17)

		var chosen_arch_id: String = _pick_buyer_archetype_for_card(card, market_val)
		var raw_arch: Variant = archs.get(chosen_arch_id, {})
		var arch: Dictionary = raw_arch if raw_arch is Dictionary else {}

		var liq_chance: float = float(arch.get("liquidity_chance", 0.80))
		var price_ratio: float = asking / maxf(market_val, 0.25)
		if price_ratio > 1.25:
			liq_chance *= 0.45
		elif price_ratio <= 0.96:
			liq_chance = minf(0.99, liq_chance + 0.14)

		if not force_immediate and rng.randf() > liq_chance:
			continue

		var offer_mult: float = rng.randf_range(
			float(arch.get("offer_mult_min", 0.94)),
			float(arch.get("offer_mult_max", 1.04))
		)
		var reason_note: String = "Oferta de mercado estándar."

		if card.is_graded:
			var co: String = card.grading_company.to_upper()
			if co == "VGS" and card.is_black_label:
				offer_mult = rng.randf_range(1.04, 1.18)
				reason_note = "¡Caza VIP por VGS OBSIDIAN BLACK LABEL 10!"
			elif co == "VGS" and is_equal_approx(card.grade_score, 9.5) and chosen_arch_id == "casual_collector":
				offer_mult *= float(arch.get("vgs_95_discount", 0.88))
				reason_note = "Comprador casual prefiere PCA 10 sobre VGS 9.5."
			elif co == "CGA" and card.is_error_certified:
				offer_mult = rng.randf_range(
					float(arch.get("error_premium_min", 1.08)),
					float(arch.get("error_premium_max", 1.25))
				)
				reason_note = "Prima de coleccionista por CGA %s certificado." % card.misprint_tag
			elif co == "LGA" and card.score_1000 >= 950:
				var pts_above: int = card.score_1000 - 950
				var per_pt: float = float(arch.get("score_950_per_pt_bonus", 0.0035))
				offer_mult = maxf(offer_mult, 1.00 + float(pts_above) * per_pt)
				reason_note = "Bono forense LGA por ranking %d / 1000 pts." % card.score_1000
			elif co == "PCA" and card.psa_grade >= 9:
				reason_note = "Alta liquidez PCA — compra directa rápida."

		var offer_usd: float = snappedf(maxf(0.05, minf(asking * 1.15, market_val * offer_mult)), 0.01)
		var buyer_name: String = _pick_name(arch, rng)
		var offer_dict: Dictionary = {
			"offer_id": "off_%d_%s" % [day, uid],
			"uid": uid,
			"card_name": card_def.name,
			"buyer_name": buyer_name,
			"archetype_id": chosen_arch_id,
			"archetype_label": str(arch.get("display_name", "Comprador")),
			"archetype_badge": str(arch.get("badge", "MERCADO")),
			"offered_usd": offer_usd,
			"asking_usd": asking,
			"market_val_usd": market_val,
			"reason_note": reason_note,
			"day_created": day,
		}
		existing_offers.append(offer_dict)
		created.append(offer_dict)

	return created


static func counter_buyer_offer(
	offer_id: String,
	offers: Array[Dictionary],
	listings: Dictionary,
	current_day: int,
	cooldown_day_by_uid: Dictionary = {}
) -> Dictionary:
	var found_idx: int = -1
	for i: int in range(offers.size()):
		if str(offers[i].get("offer_id", "")) == offer_id:
			found_idx = i
			break
	if found_idx < 0:
		return {"ok": false, "accepted": false, "walked_away": false, "reason": "Oferta no encontrada."}
	var offer: Dictionary = offers[found_idx]
	if bool(offer.get("countered", false)):
		return {"ok": false, "accepted": false, "walked_away": false, "reason": "Ya enviaste una contraoferta a este comprador."}

	var buyer_lbl: String = str(offer.get("buyer_name", "Comprador"))
	var prev_usd: float = float(offer.get("offered_usd", 0.0))
	var new_usd: float = snappedf(maxf(prev_usd + 0.05, prev_usd * 1.10), 0.01)
	var offer_day: int = int(offer.get("day_created", current_day))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = absi(offer_id.hash()) ^ (offer_day * 7919 + 41)
	if rng.randf() < 0.65:
		offer["offered_usd"] = new_usd
		offer["countered"] = true
		offer["reason_note"] = "¡Aceptó tu contraoferta +10%% ($%.2f)!" % new_usd
		return {
			"ok": true,
			"accepted": true,
			"walked_away": false,
			"new_offer_usd": new_usd,
			"reason": "¡%s aceptó tu contraoferta +10%% ($%.2f)! Ahora puedes aceptarla y cobrar." % [buyer_lbl, new_usd],
		}

	var uid: String = str(offer.get("uid", ""))
	offers.remove_at(found_idx)
	if not uid.is_empty():
		cooldown_day_by_uid[uid] = current_day
		if listings.has(uid) and listings[uid] is Dictionary:
			(listings[uid] as Dictionary)["rejected_day"] = current_day
	return {
		"ok": true,
		"accepted": false,
		"walked_away": true,
		"new_offer_usd": prev_usd,
		"reason": "%s rechazó tu contraoferta +10%% y se retiró. Tu carta sigue publicada." % buyer_lbl,
	}


static func accept_offer(
	offer_id: String,
	offers: Array[Dictionary],
	listings: Dictionary,
	profile: PlayerProfile,
	inventory: InventoryService,
	economy_cfg: Dictionary
) -> Dictionary:
	if profile == null or inventory == null:
		return {"ok": false, "payout_usd": 0.0, "damaged_in_mail": false, "reason": "Estado inválido."}

	var found_idx: int = -1
	for i: int in range(offers.size()):
		if str(offers[i].get("offer_id", "")) == offer_id:
			found_idx = i
			break
	if found_idx < 0:
		return {"ok": false, "payout_usd": 0.0, "damaged_in_mail": false, "reason": "Oferta no encontrada."}

	var offer: Dictionary = offers[found_idx]
	var uid: String = str(offer.get("uid", ""))
	var entry: InventoryEntry = inventory.get_entry(uid)
	if entry == null or entry.card == null:
		offers.remove_at(found_idx)
		listings.erase(uid)
		return {"ok": false, "payout_usd": 0.0, "damaged_in_mail": false, "reason": "La carta ya no está en tu inventario."}
	if entry.is_favorite:
		return {"ok": false, "payout_usd": 0.0, "damaged_in_mail": false, "reason": "Carta protegida (★ Favorita): quita la estrella antes de venderla."}

	var buyer_lbl: String = str(offer.get("buyer_name", "Comprador"))
	var card_lbl: String = str(offer.get("card_name", uid))

	# Disputa forense si el jugador intenta vender una falsificación o carta alterada con tinta
	if entry.card.condition != null and not entry.card.condition.is_authentic():
		offers.remove_at(found_idx)
		for j: int in range(offers.size() - 1, -1, -1):
			if str(offers[j].get("uid", "")) == uid:
				offers.remove_at(j)
		listings.erase(uid)
		inventory.remove_card(uid)
		profile.reputation_points = maxi(0, profile.reputation_points - 4)
		var flag_lbl: String = "FALSIFICACIÓN" if entry.card.condition.authenticity_flag == "counterfeit" else "TINTA ALTERADA"
		return {
			"ok": true,
			"uid": uid,
			"payout_usd": 0.0,
			"damaged_in_mail": false,
			"counterfeit_dispute": true,
			"reason": "¡DISPUTA DE AUTENTICIDAD! %s detectó %s en %s: venta anulada, carta confiscada, $0.00 pagados y -4 Reputación." % [buyer_lbl, flag_lbl, card_lbl],
		}

	var gross: float = float(offer.get("offered_usd", 0.0))
	var fees: Dictionary = marketplace_net(gross, economy_cfg)
	var payout: float = float(fees["net_usd"])
	var pen_rate: float = float(economy_cfg.get("raw_unprotected_sale_penalty", 0.15))
	var damaged_in_mail: bool = false
	if not entry.card.is_graded and entry.card.protection == "raw":
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = absi(offer_id.hash()) ^ 0x119B
		if rng.randf() < 0.45:
			damaged_in_mail = true
			payout = snappedf(payout * (1.0 - pen_rate), 0.01)

	offers.remove_at(found_idx)
	for j: int in range(offers.size() - 1, -1, -1):
		if str(offers[j].get("uid", "")) == uid:
			offers.remove_at(j)
	listings.erase(uid)
	inventory.remove_card(uid)

	profile.add_cash(payout, "card_sale", "Venta %s a %s" % [card_lbl, buyer_lbl])
	profile.cards_sold_total += 1
	profile.reputation_points += 1 if not damaged_in_mail else 0

	var msg: String = "Vendida %s a %s: $%.2f ($%.2f − $%.2f de comisión)." % [card_lbl, buyer_lbl, payout, gross, float(fees["fee_usd"])]
	if damaged_in_mail:
		msg = "Vendida %s por $%.2f (-%d%% reclamo por envío sin funda/toploader)." % [card_lbl, payout, roundi(pen_rate * 100.0)]

	return {
		"ok": true,
		"uid": uid,
		"payout_usd": payout,
		"gross_usd": gross,
		"fee_usd": float(fees["fee_usd"]),
		"damaged_in_mail": damaged_in_mail,
		"reason": msg,
	}


## Comisión del marketplace en línea (porcentaje + cargo fijo por envío), como las plataformas reales.
static func marketplace_net(gross_usd: float, economy_cfg: Dictionary) -> Dictionary:
	var pct: float = clampf(float(economy_cfg.get("marketplace_fee_pct", 0.0)), 0.0, 0.5)
	var flat: float = maxf(0.0, float(economy_cfg.get("marketplace_fee_flat_usd", 0.0)))
	var fee: float = snappedf(minf(gross_usd, gross_usd * pct + flat), 0.01)
	return {"gross_usd": gross_usd, "fee_usd": fee, "net_usd": snappedf(maxf(0.0, gross_usd - fee), 0.01)}


static func generate_daily_raw_prospects(
	day: int,
	set_cards: Array[CardDefinition],
	market_cfg: Dictionary
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if set_cards.is_empty():
		return result

	var count: int = maxi(1, int(market_cfg.get("daily_prospect_count", 4)))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = absi(day * 7919 + 4201)

	var sellers: Array[String] = [
		"Vendedor Local (Lote ático)",
		"Coleccionista Apurado",
		"Tienda de Barrio",
		"Intercambio Universitario",
		"Hallazgo de Mercado",
	]

	var valuable_pool: Array[CardDefinition] = []
	for cdef: CardDefinition in set_cards:
		if cdef != null and cdef.rarity != "common":
			valuable_pool.append(cdef)
	if valuable_pool.is_empty():
		valuable_pool = set_cards.duplicate()

	for i: int in range(count):
		var cdef: CardDefinition = valuable_pool[rng.randi_range(0, valuable_pool.size() - 1)]
		var finish: String = cdef.supported_finishes[rng.randi_range(0, cdef.supported_finishes.size() - 1)] if not cdef.supported_finishes.is_empty() else "standard"
		var card_seed: int = int(rng.randi() & 0x7FFFFFFF)

		# Selección estratificada desde market_config.prospect_profile_weights (0=gema, 1=misprint, 2=trampa, 3=estándar)
		var roll_kind: int = _pick_prospect_profile_kind(market_cfg, rng, i, count)
		var cond: CardCondition = null
		var pitch: String = "Recién sacada de carpeta, mírala bien bajo la lámpara."
		var price_mult: float = rng.randf_range(0.74, 0.96)

		if roll_kind == 0:
			# Candidata secreta a 10 / Black Label (en días impares trae polvo limpiable con Microfibra!)
			cond = CardCondition.create_from_params(card_seed, 0.505, 0.502, 0.004, 0.005, 0.004, [], "", 0.508, 0.505)
			if day % 2 == 1:
				cond.surface_dust = 0.065
			pitch = "La guardé en carpeta desde que salió del sobre, parece muy limpia."
			price_mult = rng.randf_range(0.84, 1.05)
		elif roll_kind == 1:
			# Error de fábrica oculto (oro para CGA ERROR!)
			var mp_kind: String = "factory_miscut" if rng.randf() < 0.6 else "holo_shift"
			var cx_mp: float = 0.72 if mp_kind == "factory_miscut" else 0.51
			cond = CardCondition.create_from_params(card_seed, cx_mp, 0.50, 0.015, 0.015, 0.012, [], mp_kind, 0.50, 0.50)
			pitch = "Salió rara de imprenta, te la dejo más barata porque no sé si sirve."
			price_mult = rng.randf_range(0.65, 0.82)
		elif roll_kind == 2:
			# Trampa forense rotativa: día % 3 == 1 falsificación UV, == 2 tinta alterada UV, == 0 rayón/reverso
			var trap_mode: int = day % 3
			if trap_mode == 1:
				cond = CardCondition.create_from_params(card_seed, 0.502, 0.501, 0.003, 0.003, 0.003, [], "", 0.502, 0.501)
				cond.authenticity_flag = "counterfeit"
				pitch = "¡Ganga increíble sin usar! Solo efectivo, sin devoluciones."
				price_mult = rng.randf_range(0.55, 0.72)
			elif trap_mode == 2:
				cond = CardCondition.create_from_params(card_seed, 0.508, 0.504, 0.006, 0.005, 0.006, [], "", 0.515, 0.508)
				cond.authenticity_flag = "altered_ink"
				pitch = "¡Bordes impecables recién restaurados! Lista para sacar un 10."
				price_mult = rng.randf_range(0.75, 0.92)
			else:
				var trap_scratches: Array[Dictionary] = [
					{"uv": Vector2(0.48, 0.42), "angle": 0.45, "length": 0.24, "severity": 0.48},
				]
				cond = CardCondition.create_from_params(card_seed, 0.51, 0.50, 0.03, 0.04, 0.08, trap_scratches, "", 0.73, 0.50)
				pitch = "¡Estado impecable de colección! Precio firme."
				price_mult = rng.randf_range(0.95, 1.14)
		else:
			if (day + i) % 2 == 0:
				cond = CardCondition.create_used_condition(card_seed, "mixed")
				pitch = "Carta jugada sin funda en liga local; bordes con uso pero buen precio."
				price_mult = rng.randf_range(0.42, 0.66)
			else:
				cond = CardCondition.create_pack_fresh(card_seed)

		var uid: String = "prospect_d%d_%d_%s" % [day, i, cdef.id]
		var inst: CardInstance = CardInstance.create_new(uid, cdef.id, cdef.set_id, finish, cond)
		var base_raw: float = maxf(0.50, cdef.get_base_price(finish))
		var ask_usd: float = snappedf(maxf(0.50, base_raw * price_mult), 0.01)

		result.append({
			"prospect_id": "pr_%d_%d" % [day, i],
			"seller_name": sellers[(day + i) % sellers.size()],
			"pitch": pitch,
			"card_name": cdef.name,
			"collector_number": cdef.collector_number,
			"finish": finish,
			"base_raw_usd": base_raw,
			"asking_price_usd": ask_usd,
			"purchased": false,
			"card_dict": inst.to_dict(),
		})

	return result


static func _pick_prospect_profile_kind(market_cfg: Dictionary, rng: RandomNumberGenerator, slot_idx: int, total_slots: int) -> int:
	var raw_w: Variant = market_cfg.get("prospect_profile_weights", null)
	if not (raw_w is Dictionary) or (raw_w as Dictionary).is_empty():
		return slot_idx % 4
	var wd: Dictionary = raw_w
	var w_gem: float = maxf(0.0, float(wd.get("hidden_gem", 0.24)))
	var w_mp: float = maxf(0.0, float(wd.get("hidden_misprint", 0.16)))
	var w_trap: float = maxf(0.0, float(wd.get("hidden_trap", 0.32)))
	var w_std: float = maxf(0.0, float(wd.get("standard_clean", 0.28)))
	var total: float = w_gem + w_mp + w_trap + w_std
	if total <= 0.0001:
		return slot_idx % 4
	# Muestreo estratificado: mantiene exactamente las probabilidades marginales de prospect_profile_weights
	# (incluyendo 0.0 exacto cuando se desactiva un perfil) sin días enteros sin gemas ni misprints por varianza.
	var strata: int = maxi(1, total_slots)
	var u: float = (float(slot_idx % strata) + rng.randf()) / float(strata)
	var roll: float = u * total
	if roll < w_gem:
		return 0
	if roll < w_gem + w_mp:
		return 1
	if roll < w_gem + w_mp + w_trap:
		return 2
	return 3


static func purchase_raw_prospect(
	prospect_id: String,
	prospects: Array[Dictionary],
	profile: PlayerProfile,
	inventory: InventoryService
) -> Dictionary:
	if profile == null or inventory == null:
		return {"ok": false, "card": null, "reason": "Estado inválido."}

	for item: Dictionary in prospects:
		if str(item.get("prospect_id", "")) != prospect_id:
			continue
		if bool(item.get("purchased", false)):
			return {"ok": false, "card": null, "reason": "Esta carta ya fue comprada."}

		var ask: float = float(item.get("asking_price_usd", 0.0))
		var c_name: String = str(item.get("card_name", "Carta"))
		if not profile.try_spend_cash(ask, "raw_purchase", "Compra Raw: %s" % c_name):
			return {
				"ok": false,
				"card": null,
				"reason": "Efectivo insuficiente ($%.2f requeridos)." % ask,
			}

		var raw_cd: Variant = item.get("card_dict", {})
		var cd: Dictionary = raw_cd if raw_cd is Dictionary else {}
		var inst: CardInstance = CardInstance.from_dict(cd)
		inventory.register_new_card(inst, InventoryEntry.LOC_BINDER, -1, profile.current_day)
		profile.record_card_discovered(inst.definition_id, inst.finish)
		item["purchased"] = true
		return {
			"ok": true,
			"card": inst,
			"reason": "Compraste %s por $%.2f." % [c_name, ask],
		}

	return {"ok": false, "card": null, "reason": "Oferta de vendedor no encontrada."}


static func _pick_buyer_archetype_for_card(card: CardInstance, market_val: float) -> String:
	if not card.is_graded:
		return "casual_collector"
	var co: String = card.grading_company.to_upper()
	if co == "VGS" and (card.is_black_label or card.is_pristine or market_val >= 220.0):
		return "vip_whale"
	if co == "CGA":
		if card.is_error_certified or not card.is_pristine:
			return "error_hunter"
		return "vip_whale"
	if co == "LGA":
		return "forensic_purist"
	if co == "PCA":
		if market_val >= 950.0:
			return "vip_whale"
		return "casual_collector"
	return "casual_collector"


static func _pick_name(arch: Dictionary, rng: RandomNumberGenerator) -> String:
	var raw_names: Variant = arch.get("names", [])
	if raw_names is Array:
		var arr: Array = raw_names
		if not arr.is_empty():
			return str(arr[rng.randi_range(0, arr.size() - 1)])
	return "Coleccionista"
