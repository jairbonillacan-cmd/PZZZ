class_name ConventionService
extends RefCounted
## Servicio puro de Convenciones de Fin de Semana (Card Show): vitrina, hype, regateo, compra y trueque en vivo.


static func get_tier_config(tier_id: String, conv_cfg: Dictionary) -> Dictionary:
	var raw_tiers: Variant = conv_cfg.get("tiers", {})
	if raw_tiers is Dictionary:
		var tiers: Dictionary = raw_tiers
		if tiers.has(tier_id):
			var raw_t: Variant = tiers[tier_id]
			if raw_t is Dictionary:
				return (raw_t as Dictionary).duplicate(true)
	return {
		"id": "local_meetup",
		"name": "Bazar Local de Cartas",
		"table_fee_usd": 25.0,
		"encounters": 6,
		"min_reputation": 0,
		"budget_mult": 1.0,
		"vip_weight_mult": 0.7,
		"rep_reward_base": 4,
	}


static func get_all_tiers(conv_cfg: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for tid: String in ["local_meetup", "regional_expo", "national_championship"]:
		var t: Dictionary = get_tier_config(tid, conv_cfg)
		if not t.is_empty():
			result.append(t)
	return result


static func can_enter_convention(
	profile: PlayerProfile,
	tier_id: String,
	conv_cfg: Dictionary,
	allow_weekday_pass: bool = true
) -> Dictionary:
	if profile == null:
		return {"ok": false, "total_fee_usd": 0.0, "is_weekday_pass": false, "reason": "Perfil inválido."}

	var tier: Dictionary = get_tier_config(tier_id, conv_cfg)
	var min_rep: int = int(tier.get("min_reputation", 0))
	if profile.reputation_points < min_rep and not profile.sandbox_free_mode:
		return {
			"ok": false,
			"total_fee_usd": float(tier.get("table_fee_usd", 25.0)),
			"is_weekday_pass": false,
			"reason": "Requiere %d puntos de reputación (tienes %d)." % [min_rep, profile.reputation_points],
		}

	var is_wknd: bool = profile.is_weekend()
	var base_fee: float = float(tier.get("table_fee_usd", 25.0))
	var surcharge: float = 0.0
	if not is_wknd:
		if not allow_weekday_pass:
			return {
				"ok": false,
				"total_fee_usd": base_fee,
				"is_weekday_pass": false,
				"reason": "Las convenciones regulares son Sábado y Domingo (actualmente %s)." % profile.get_weekday_name(),
			}
		surcharge = float(conv_cfg.get("weekday_pass_surcharge_usd", 20.0))

	var total_fee: float = snappedf(base_fee + surcharge, 0.01)
	if not profile.sandbox_free_mode and profile.cash_usd + 0.0001 < total_fee:
		return {
			"ok": false,
			"total_fee_usd": total_fee,
			"is_weekday_pass": not is_wknd,
			"reason": "Efectivo insuficiente para mesa ($%.2f requeridos)." % total_fee,
		}

	return {
		"ok": true,
		"total_fee_usd": total_fee,
		"is_weekday_pass": not is_wknd,
		"reason": "",
	}


static func compute_booth_hype(
	showcase_entries: Array[InventoryEntry],
	defs_by_id: Dictionary,
	grading_companies: Dictionary,
	has_wall_display_case: bool = false
) -> Dictionary:
	var hype_score: float = 12.0 if has_wall_display_case else 0.0
	var slab_count: int = 0
	for entry: InventoryEntry in showcase_entries:
		if entry == null or entry.card == null:
			continue
		var c: CardInstance = entry.card
		if c.is_graded:
			slab_count += 1
			if c.is_black_label:
				hype_score += 32.0
			elif c.is_pristine or c.score_1000 >= 990:
				hype_score += 22.0
			elif c.is_error_certified or c.psa_grade >= 10:
				hype_score += 14.0
			elif c.grade_score >= 9.0:
				hype_score += 7.0
			else:
				hype_score += 3.0
		else:
			var raw_def: Variant = defs_by_id.get(c.definition_id, null)
			if raw_def is CardDefinition:
				var cdef: CardDefinition = raw_def
				if cdef.rarity == "hyper_rare_gold" or cdef.rarity == "illustration_rare":
					hype_score += 8.0
				else:
					hype_score += 2.0

	var clamped_hype: float = clampf(hype_score, 0.0, 100.0)
	var budget_bonus: float = 1.0 + (clamped_hype / 100.0) * 0.22
	var vip_bonus: float = (clamped_hype / 100.0) * 0.35
	return {
		"hype_score": roundi(clamped_hype),
		"slab_count": slab_count,
		"budget_bonus_mult": snappedf(budget_bonus, 0.01),
		"vip_bonus": snappedf(vip_bonus, 0.02),
		"company_count": grading_companies.size(),
	}


static func start_session(
	profile: PlayerProfile,
	inventory: InventoryService,
	tier_id: String,
	showcase_uids: Array[String],
	defs_by_id: Dictionary,
	grading_companies: Dictionary,
	conv_cfg: Dictionary,
	allow_weekday_pass: bool = true
) -> Dictionary:
	var check: Dictionary = can_enter_convention(profile, tier_id, conv_cfg, allow_weekday_pass)
	if not bool(check.get("ok", false)):
		return {"ok": false, "session": {}, "reason": str(check.get("reason", "No se pudo abrir mesa."))}
	if inventory == null:
		return {"ok": false, "session": {}, "reason": "Inventario no disponible."}

	var max_slots: int = int(conv_cfg.get("max_showcase_cards", 8))
	var valid_uids: Array[String] = []
	var entries: Array[InventoryEntry] = []
	for uid: String in showcase_uids:
		if valid_uids.size() >= max_slots:
			break
		var e: InventoryEntry = inventory.get_entry(uid)
		if _is_valid_showcase_entry(e, false) and not valid_uids.has(uid):
			valid_uids.append(uid)
			entries.append(e)

	if valid_uids.is_empty():
		return {"ok": false, "session": {}, "reason": "Coloca al menos 1 carta o slab en tu vitrina."}

	var tier: Dictionary = get_tier_config(tier_id, conv_cfg)
	var total_fee: float = float(check.get("total_fee_usd", 25.0))
	var tier_name: String = str(tier.get("name", tier_id))
	if not profile.try_spend_cash(total_fee, "convention_fee", "Mesa en %s" % tier_name):
		return {"ok": false, "session": {}, "reason": "Efectivo insuficiente para pagar la mesa."}

	var hype: Dictionary = compute_booth_hype(entries, defs_by_id, grading_companies, profile.has_upgrade("wall_display_case"))
	var raw_ew: Variant = conv_cfg.get("encounter_weights", {})
	var enc_weights: Dictionary = (raw_ew as Dictionary).duplicate(true) if raw_ew is Dictionary else {}
	var session: Dictionary = {
		"active": true,
		"tier_id": tier_id,
		"tier_name": tier_name,
		"day": profile.current_day,
		"table_fee_usd": total_fee,
		"total_encounters": int(tier.get("encounters", 6)),
		"current_turn": 0,
		"tier_budget_mult": float(tier.get("budget_mult", 1.0)),
		"vip_weight_mult": float(tier.get("vip_weight_mult", 1.0)),
		"budget_mult": float(tier.get("budget_mult", 1.0)) * float(hype.get("budget_bonus_mult", 1.0)),
		"hype": hype,
		"encounter_weights": enc_weights,
		"showcase_uids": valid_uids,
		"gross_sales_usd": 0.0,
		"spent_on_buys_usd": 0.0,
		"trade_cash_delta_usd": 0.0,
		"sales_count": 0,
		"buys_count": 0,
		"trades_count": 0,
		"rep_gained": int(tier.get("rep_reward_base", 4)),
		"current_encounter": {},
	}
	return {"ok": true, "session": session, "reason": "¡Mesa abierta en %s!" % tier_name}


static func _is_valid_showcase_entry(e: InventoryEntry, require_authentic: bool = false) -> bool:
	if e == null or e.card == null:
		return false
	if e.location == InventoryEntry.LOC_IN_GRADING or e.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		return false
	if e.is_favorite:
		return false
	if require_authentic and e.card.condition != null and not e.card.condition.is_authentic():
		return false
	return true


static func recompute_session_hype(
	session: Dictionary,
	inventory: InventoryService,
	defs_by_id: Dictionary,
	grading_companies: Dictionary,
	conv_cfg: Dictionary,
	has_wall_display_case: bool = false
) -> Dictionary:
	if session.is_empty() or inventory == null:
		return {}
	var live_uids: Array[String] = []
	var entries: Array[InventoryEntry] = []
	var raw_existing: Variant = session.get("showcase_uids", [])
	if raw_existing is Array:
		for u_v: Variant in (raw_existing as Array):
			var uid: String = str(u_v)
			var e: InventoryEntry = inventory.get_entry(uid)
			if _is_valid_showcase_entry(e, false) and not live_uids.has(uid):
				live_uids.append(uid)
				entries.append(e)
	var hype: Dictionary = compute_booth_hype(entries, defs_by_id, grading_companies, has_wall_display_case)
	var tier_id: String = str(session.get("tier_id", "local_meetup"))
	var tier: Dictionary = get_tier_config(tier_id, conv_cfg)
	var tier_bmult: float = float(session.get("tier_budget_mult", float(tier.get("budget_mult", 1.0))))
	session["showcase_uids"] = live_uids
	session["hype"] = hype
	session["budget_mult"] = tier_bmult * float(hype.get("budget_bonus_mult", 1.0))
	return hype


static func refill_showcase(
	session: Dictionary,
	inventory: InventoryService,
	add_uids: Array[String],
	defs_by_id: Dictionary,
	grading_companies: Dictionary,
	conv_cfg: Dictionary,
	has_wall_display_case: bool = false
) -> Dictionary:
	if session.is_empty() or not bool(session.get("active", false)):
		return {"ok": false, "added": 0, "reason": "No hay una convención activa."}
	if inventory == null:
		return {"ok": false, "added": 0, "reason": "Inventario no disponible."}
	var max_slots: int = int(conv_cfg.get("max_showcase_cards", 8))
	var live_uids: Array[String] = []
	var entries: Array[InventoryEntry] = []
	var raw_existing: Variant = session.get("showcase_uids", [])
	if raw_existing is Array:
		for u_v: Variant in (raw_existing as Array):
			var uid: String = str(u_v)
			var e: InventoryEntry = inventory.get_entry(uid)
			if _is_valid_showcase_entry(e, false) and not live_uids.has(uid):
				live_uids.append(uid)
				entries.append(e)

	var added_cnt: int = 0
	for new_uid: String in add_uids:
		if live_uids.size() >= max_slots:
			break
		if live_uids.has(new_uid):
			continue
		var e_add: InventoryEntry = inventory.get_entry(new_uid)
		if _is_valid_showcase_entry(e_add, true):
			live_uids.append(new_uid)
			entries.append(e_add)
			added_cnt += 1

	if added_cnt <= 0:
		return {
			"ok": false,
			"added": 0,
			"showcase_uids": live_uids,
			"hype": session.get("hype", {}),
			"reason": "La vitrina ya está llena (%d/%d) o no se seleccionaron cartas válidas." % [live_uids.size(), max_slots],
		}

	var hype: Dictionary = compute_booth_hype(entries, defs_by_id, grading_companies, has_wall_display_case)
	var tier_id: String = str(session.get("tier_id", "local_meetup"))
	var tier: Dictionary = get_tier_config(tier_id, conv_cfg)
	var tier_bmult: float = float(session.get("tier_budget_mult", float(tier.get("budget_mult", 1.0))))
	session["showcase_uids"] = live_uids
	session["hype"] = hype
	session["budget_mult"] = tier_bmult * float(hype.get("budget_bonus_mult", 1.0))
	return {
		"ok": true,
		"added": added_cnt,
		"showcase_uids": live_uids,
		"hype": hype,
		"reason": "Vitrina rellenada (+%d carta%s · %d/%d · Hype %d/100)." % [
			added_cnt,
			"" if added_cnt == 1 else "s",
			live_uids.size(),
			max_slots,
			int(hype.get("hype_score", 0)),
		],
	}


static func generate_next_encounter(
	session: Dictionary,
	inventory: InventoryService,
	defs_by_id: Dictionary,
	grading_companies: Dictionary,
	set_cards: Array[CardDefinition],
	market_cfg: Dictionary,
	price_cfg: Dictionary = {}
) -> Dictionary:
	if session.is_empty() or not bool(session.get("active", false)):
		return {}

	var turn_idx: int = int(session.get("current_turn", 0))
	var total_turns: int = int(session.get("total_encounters", 6))
	if turn_idx >= total_turns:
		session["current_encounter"] = {}
		return {}

	var day: int = int(session.get("day", 1))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = absi(day * 13007 + turn_idx * 3571 + str(session.get("tier_id", "")).hash())

	var live_showcase_uids: Array[String] = []
	var raw_uids: Variant = session.get("showcase_uids", [])
	if raw_uids is Array and inventory != null:
		var arr: Array = raw_uids
		for item: Variant in arr:
			var uid: String = str(item)
			if _is_valid_showcase_entry(inventory.get_entry(uid), false):
				live_showcase_uids.append(uid)
	session["showcase_uids"] = live_showcase_uids

	# Determinar tipo de encuentro asegurando variedad (compra/regateo, vendedor walk-up, trueque en vivo)
	var enc_type: String = "walkup_sell"
	if not live_showcase_uids.is_empty():
		if turn_idx == 0:
			enc_type = "buy_haggle"
		elif turn_idx == 2:
			enc_type = "walkup_sell"
		elif turn_idx == 4:
			enc_type = "live_trade"
		else:
			var raw_ew: Variant = session.get("encounter_weights", {})
			var ew: Dictionary = raw_ew if raw_ew is Dictionary else {}
			var w_buy: float = maxf(0.0, float(ew.get("buy_haggle", 0.50)))
			var w_walk: float = maxf(0.0, float(ew.get("walkup_sell", 0.28)))
			var w_trade: float = maxf(0.0, float(ew.get("live_trade", 0.22)))
			var w_tot: float = maxf(0.001, w_buy + w_walk + w_trade)
			var r: float = rng.randf() * w_tot
			if r < w_buy:
				enc_type = "buy_haggle"
			elif r < w_buy + w_walk:
				enc_type = "walkup_sell"
			else:
				enc_type = "live_trade"

	var budget_mult: float = float(session.get("budget_mult", 1.0))
	var encounter: Dictionary = {}

	if enc_type == "buy_haggle":
		var target_uid: String = live_showcase_uids[rng.randi_range(0, live_showcase_uids.size() - 1)]
		var entry: InventoryEntry = inventory.get_entry(target_uid)
		var card: CardInstance = entry.card
		var raw_def: Variant = defs_by_id.get(card.definition_id, null)
		var cdef: CardDefinition = raw_def if raw_def is CardDefinition else null
		var market_val: float = inventory.estimate_entry_value(entry, defs_by_id, grading_companies, "PCA")

		var vip_w_mult: float = float(session.get("vip_weight_mult", 1.0))
		var raw_hype_e: Variant = session.get("hype", {})
		var hype_vip_b: float = float((raw_hype_e as Dictionary).get("vip_bonus", 0.0)) if raw_hype_e is Dictionary else 0.0
		var arch_id: String = _choose_booth_archetype(card, market_val, vip_w_mult, hype_vip_b, rng)
		var arch_label: String = _archetype_label(arch_id, market_cfg)
		var visitor_name: String = _visitor_name(arch_id, market_cfg, rng)
		var open_mult: float = rng.randf_range(0.86, 1.02) * budget_mult
		if arch_id == "vip_whale":
			open_mult = maxf(open_mult, 0.96 * budget_mult)
		if card.is_graded and card.is_black_label:
			open_mult = maxf(open_mult, 1.04)
		elif card.is_graded and card.is_error_certified:
			open_mult = maxf(open_mult, 1.06)

		var open_offer: float = snappedf(maxf(0.05, market_val * open_mult), 0.01)
		var max_willing: float = snappedf(maxf(open_offer, market_val * rng.randf_range(1.08, 1.24) * budget_mult), 0.01)
		var label_txt: String = "%s %s" % [card.grading_company, card.grade_label] if card.is_graded else card.finish.to_upper().replace("_", " ")

		# Modo dealer: el comprador saca su cel y negocia contra el precio de la app (a veces enseña uno más bajo).
		var app_price: float = market_val
		var claimed_app: float = market_val
		var speech_txt: String = "¡Me encanta tu %s (%s)! ¿Te sirven $%.2f en efectivo ahora mismo?" % [
			cdef.name if cdef != null else card.definition_id, label_txt, open_offer,
		]
		if not price_cfg.is_empty() and cdef != null:
			var ccfg: Dictionary = _price_conv_cfg(price_cfg)
			var q: Dictionary = PriceGuideService.quote_spot(card, cdef, grading_companies, day, price_cfg, market_cfg)
			app_price = float(q.get("market_usd", market_val))
			var true_val: float = float(q.get("true_value_usd", app_price))
			# Las Raw las revisa en la mano: su ancla mezcla el precio NM de la app con la condición real.
			var anchor: float = app_price if card.is_graded else lerpf(app_price, true_val, 0.7)
			var bonus_mult: float = 1.04 if (card.is_graded and (card.is_black_label or card.is_error_certified)) else 1.0
			# El hype de la mesa sube sobre todo el techo del comprador (margen para regatear), no su primera oferta:
			# aceptar a la primera debe dejar dinero en la mesa.
			var budget_extra: float = maxf(0.0, budget_mult - 1.0)
			var open_budget: float = 1.0 + budget_extra * float(ccfg.get("buyer_budget_open_weight", 0.25))
			var max_budget: float = 1.0 + budget_extra * float(ccfg.get("buyer_budget_max_weight", 0.6))
			var lowballer: bool = rng.randf() < 0.35
			claimed_app = snappedf(maxf(0.05, app_price * (rng.randf_range(0.78, 0.9) if lowballer else 1.0)), 0.01)
			open_offer = snappedf(maxf(0.05, anchor * rng.randf_range(float(ccfg.get("buyer_open_min", 0.84)), float(ccfg.get("buyer_open_max", 0.98))) * open_budget * bonus_mult), 0.01)
			if lowballer:
				open_offer = minf(open_offer, snappedf(maxf(0.05, claimed_app * rng.randf_range(0.88, 0.97)), 0.01))
			max_willing = snappedf(maxf(open_offer, anchor * rng.randf_range(float(ccfg.get("buyer_max_min", 1.02)), float(ccfg.get("buyer_max_max", 1.16))) * max_budget * bonus_mult), 0.01)
			market_val = app_price
			speech_txt = "Mira, en %s tu %s (%s) sale a $%.2f. Te doy $%.2f en efectivo." % [
				str(price_cfg.get("app_name", "Coleqtr")),
				cdef.name,
				label_txt,
				claimed_app,
				open_offer,
			]

		encounter = {
			"type": "buy_haggle",
			"turn": turn_idx + 1,
			"visitor_name": visitor_name,
			"archetype_id": arch_id,
			"archetype_label": arch_label,
			"target_uid": target_uid,
			"card_name": cdef.name if cdef != null else card.definition_id,
			"card_badge": label_txt,
			"market_val_usd": market_val,
			"current_offer_usd": open_offer,
			"max_willing_usd": max_willing,
			"app_price_usd": app_price,
			"claimed_app_usd": claimed_app,
			"phone_checked": false,
			"patience": 100,
			"speech": speech_txt,
			"resolved": false,
		}
	elif enc_type == "walkup_sell":
		var raw_prospect: Dictionary = _build_convention_raw_card(day, turn_idx, set_cards, rng)
		var c_dict: Dictionary = raw_prospect["card_dict"]
		var ask_usd: float = float(raw_prospect["asking_price_usd"])
		var min_accept: float = snappedf(ask_usd * 0.82, 0.01)
		var counter_window: float = float(_price_conv_cfg(price_cfg).get("seller_counter_window", 0.88))
		var w_app: float = ask_usd
		var w_speech: String = "Traigo esta %s sin gradear. Te la dejo en $%.2f, puedes revisarla con tu lupa." % [
			str(raw_prospect["card_name"]),
			ask_usd,
		]
		var w_def_v: Variant = defs_by_id.get(str(c_dict.get("definition_id", "")), null)
		var w_def: CardDefinition = w_def_v if w_def_v is CardDefinition else null
		if not price_cfg.is_empty() and w_def != null:
			# Modo dealer: el vendedor pide cerca del precio NM de la app; su mínimo depende de la condición real.
			var ccfg_w: Dictionary = _price_conv_cfg(price_cfg)
			var w_inst: CardInstance = CardInstance.from_dict(c_dict)
			var wq: Dictionary = PriceGuideService.quote_spot(w_inst, w_def, grading_companies, day, price_cfg, market_cfg)
			w_app = maxf(0.25, float(wq.get("market_usd", ask_usd)))
			var w_true: float = float(wq.get("true_value_usd", w_app))
			var cond_ratio: float = clampf(w_true / w_app, 0.3, 1.0)
			var cond_w: float = float(ccfg_w.get("seller_condition_weight", 0.6))
			ask_usd = snappedf(maxf(0.25, w_app * rng.randf_range(float(ccfg_w.get("seller_ask_min", 0.86)), float(ccfg_w.get("seller_ask_max", 1.02)))), 0.01)
			min_accept = snappedf(maxf(0.15, w_app * rng.randf_range(float(ccfg_w.get("seller_floor_min", 0.56)), float(ccfg_w.get("seller_floor_max", 0.8))) * lerpf(1.0, cond_ratio, cond_w)), 0.01)
			min_accept = minf(min_accept, ask_usd)
			w_speech = "Traigo esta %s sin gradear. En %s sale a $%.2f... te la dejo en $%.2f. Revísala si quieres." % [
				str(raw_prospect["card_name"]),
				str(price_cfg.get("app_name", "Coleqtr")),
				w_app,
				ask_usd,
			]
		encounter = {
			"type": "walkup_sell",
			"turn": turn_idx + 1,
			"visitor_name": str(raw_prospect["seller_name"]),
			"archetype_id": "walkup_seller",
			"archetype_label": "Asistente Vendedor",
			"card_name": str(raw_prospect["card_name"]),
			"card_badge": str(raw_prospect["finish"]).to_upper().replace("_", " "),
			"asking_price_usd": ask_usd,
			"min_accept_usd": min_accept,
			"app_price_usd": w_app,
			"phone_checked": false,
			"countered": false,
			"counter_window": counter_window,
			"card_dict": c_dict,
			"patience": 100,
			"speech": w_speech,
			"resolved": false,
		}
	else:
		# Trueque en vivo: carta raw del visitante + diferencia en efectivo por un slab/carta tuya
		var target_uid: String = live_showcase_uids[rng.randi_range(0, live_showcase_uids.size() - 1)]
		var entry: InventoryEntry = inventory.get_entry(target_uid)
		var card: CardInstance = entry.card
		var raw_def: Variant = defs_by_id.get(card.definition_id, null)
		var cdef: CardDefinition = raw_def if raw_def is CardDefinition else null
		var my_val: float = inventory.estimate_entry_value(entry, defs_by_id, grading_companies, "PCA")
		if not price_cfg.is_empty() and cdef != null:
			var mq: Dictionary = PriceGuideService.quote_spot(card, cdef, grading_companies, day, price_cfg, market_cfg)
			var m_app: float = float(mq.get("market_usd", my_val))
			var m_true: float = float(mq.get("true_value_usd", m_app))
			my_val = m_app if card.is_graded else lerpf(m_app, m_true, 0.7)

		var offer_raw: Dictionary = _build_convention_trade_raw_card(day, turn_idx + 50, set_cards, my_val, rng)
		var their_raw_val: float = float(offer_raw["base_raw_usd"])
		if not price_cfg.is_empty():
			var t_dict: Dictionary = offer_raw["card_dict"]
			var t_def_v: Variant = defs_by_id.get(str(t_dict.get("definition_id", "")), null)
			if t_def_v is CardDefinition:
				var t_inst: CardInstance = CardInstance.from_dict(t_dict)
				their_raw_val = float(PriceGuideService.quote_spot(t_inst, t_def_v as CardDefinition, grading_companies, day, price_cfg, market_cfg).get("market_usd", their_raw_val))
		var cash_topup: float = snappedf(maxf(0.0, my_val * rng.randf_range(0.92, 1.12) - their_raw_val * 0.90), 0.01)
		var badge_mine: String = "%s %s" % [card.grading_company, card.grade_label] if card.is_graded else card.finish.to_upper().replace("_", " ")

		encounter = {
			"type": "live_trade",
			"turn": turn_idx + 1,
			"visitor_name": "Coleccionista de Trueque #%d" % (turn_idx + 1),
			"archetype_id": "trader",
			"archetype_label": "Trader en Vivo",
			"target_uid": target_uid,
			"my_card_name": cdef.name if cdef != null else card.definition_id,
			"my_card_badge": badge_mine,
			"my_val_usd": my_val,
			"offered_card_name": str(offer_raw["card_name"]),
			"offered_card_finish": str(offer_raw["finish"]),
			"offered_card_base_usd": their_raw_val,
			"card_dict": offer_raw["card_dict"],
			"cash_topup_usd": cash_topup,
			"phone_checked": false,
			"patience": 100,
			"speech": "¿Cambias tu %s (%s) por mi %s Raw + $%.2f en efectivo? Revísala bajo la luz." % [
				cdef.name if cdef != null else card.definition_id,
				badge_mine,
				str(offer_raw["card_name"]),
				cash_topup,
			],
			"resolved": false,
		}

	session["current_encounter"] = encounter
	return encounter


static func resolve_haggle_action(
	session: Dictionary,
	action: String,
	profile: PlayerProfile,
	inventory: InventoryService
) -> Dictionary:
	var raw_enc: Variant = session.get("current_encounter", {})
	if not (raw_enc is Dictionary) or (raw_enc as Dictionary).is_empty():
		return {"ok": false, "turn_ended": true, "message": "Sin cliente activo."}
	var enc: Dictionary = raw_enc
	if str(enc.get("type", "")) != "buy_haggle" or bool(enc.get("resolved", false)):
		return {"ok": false, "turn_ended": true, "message": "Encuentro ya resuelto."}

	var target_uid: String = str(enc.get("target_uid", ""))
	var cur_offer: float = float(enc.get("current_offer_usd", 0.0))
	var max_willing: float = float(enc.get("max_willing_usd", cur_offer))
	var patience: int = int(enc.get("patience", 100))

	if action == "decline":
		enc["resolved"] = true
		session["current_turn"] = int(session.get("current_turn", 0)) + 1
		return {"ok": true, "turn_ended": true, "sold": false, "message": "Declinaste la oferta. Siguiente visitante."}

	if action == "accept":
		return _finalize_booth_sale(session, enc, target_uid, cur_offer, profile, inventory)

	var raise_mult: float = 1.08 if action == "counter_mild" else 1.18
	var asked: float = snappedf(cur_offer * raise_mult, 0.01)
	var pat_drop: int = 38 if action == "counter_mild" else 65
	if action == "counter_app":
		# "Mira mi cel": pedir exactamente el precio de la app. Molesta menos que un +18% a ciegas.
		asked = snappedf(maxf(cur_offer, float(enc.get("app_price_usd", cur_offer))), 0.01)
		pat_drop = 30
	if asked <= max_willing + 0.01:
		return _finalize_booth_sale(session, enc, target_uid, asked, profile, inventory)

	patience = maxi(0, patience - pat_drop)
	enc["patience"] = patience
	if patience <= 0:
		enc["resolved"] = true
		session["current_turn"] = int(session.get("current_turn", 0)) + 1
		return {
			"ok": true,
			"turn_ended": true,
			"sold": false,
			"message": "%s perdió la paciencia ante $%.2f y se fue a otra mesa." % [str(enc.get("visitor_name", "El cliente")), asked],
		}

	var bumped_offer: float = snappedf(minf(max_willing, lerpf(cur_offer, max_willing, 0.60)), 0.01)
	enc["current_offer_usd"] = bumped_offer
	enc["speech"] = "Es demasiado alto... puedo subir hasta $%.2f como máximo, ¿trato hecho?" % bumped_offer
	return {
		"ok": true,
		"turn_ended": false,
		"sold": false,
		"message": "Contraoferta parcial: subió a $%.2f (paciencia %d%%)." % [bumped_offer, patience],
	}


static func resolve_walkup_buy(
	session: Dictionary,
	action: String,
	profile: PlayerProfile,
	inventory: InventoryService
) -> Dictionary:
	var raw_enc: Variant = session.get("current_encounter", {})
	if not (raw_enc is Dictionary) or (raw_enc as Dictionary).is_empty():
		return {"ok": false, "turn_ended": true, "message": "Sin vendedor activo."}
	var enc: Dictionary = raw_enc
	if str(enc.get("type", "")) != "walkup_sell" or bool(enc.get("resolved", false)):
		return {"ok": false, "turn_ended": true, "message": "Encuentro ya resuelto."}

	if action == "pass":
		enc["resolved"] = true
		session["current_turn"] = int(session.get("current_turn", 0)) + 1
		return {"ok": true, "turn_ended": true, "bought": false, "message": "Pasaste de esta compra."}

	var price: float = float(enc.get("asking_price_usd", 0.0))
	if action.begins_with("offer:"):
		# Oferta de dealer como % del precio de la app ("te doy 70% de Coleqtr").
		var pct: float = clampf(float(action.substr(6)), 0.05, 1.5)
		var app_px: float = float(enc.get("app_price_usd", price))
		var offer_usd: float = snappedf(maxf(0.25, app_px * pct), 0.01)
		var floor_usd: float = float(enc.get("min_accept_usd", price * 0.82))
		if offer_usd >= floor_usd - 0.01:
			price = minf(offer_usd, price)
		else:
			var window: float = float(enc.get("counter_window", 0.88))
			if offer_usd >= floor_usd * window and not bool(enc.get("countered", false)):
				enc["countered"] = true
				enc["asking_price_usd"] = floor_usd
				enc["patience"] = maxi(0, int(enc.get("patience", 100)) - 40)
				enc["speech"] = "Mmm, $%.2f es muy poco. Lo menos que acepto es $%.2f, ¿va?" % [offer_usd, floor_usd]
				return {"ok": true, "turn_ended": false, "bought": false, "message": "El vendedor contraofertó $%.2f." % floor_usd}
			enc["resolved"] = true
			session["current_turn"] = int(session.get("current_turn", 0)) + 1
			return {"ok": true, "turn_ended": true, "bought": false, "message": "\"$%.2f? Ni loco.\" El vendedor se fue a otra mesa." % offer_usd}
	if action == "haggle_15":
		var counter_usd: float = snappedf(price * 0.85, 0.01)
		var min_acc: float = float(enc.get("min_accept_usd", price * 0.82))
		if counter_usd >= min_acc - 0.01:
			price = counter_usd
		else:
			enc["resolved"] = true
			session["current_turn"] = int(session.get("current_turn", 0)) + 1
			return {"ok": true, "turn_ended": true, "bought": false, "message": "El vendedor rechazó tu oferta baja y siguió caminando."}

	var c_name: String = str(enc.get("card_name", "Carta"))
	if not profile.try_spend_cash(price, "convention_buy", "Compra en convención: %s" % c_name):
		return {"ok": false, "turn_ended": false, "bought": false, "message": "Efectivo insuficiente ($%.2f)." % price}

	var raw_cd: Variant = enc.get("card_dict", {})
	var inst: CardInstance = CardInstance.from_dict(raw_cd as Dictionary if raw_cd is Dictionary else {})
	inventory.register_new_card(inst, InventoryEntry.LOC_BINDER, -1, profile.current_day)
	profile.record_card_discovered(inst.definition_id, inst.finish)

	session["spent_on_buys_usd"] = snappedf(float(session.get("spent_on_buys_usd", 0.0)) + price, 0.01)
	session["buys_count"] = int(session.get("buys_count", 0)) + 1
	enc["resolved"] = true
	session["current_turn"] = int(session.get("current_turn", 0)) + 1
	return {
		"ok": true,
		"turn_ended": true,
		"bought": true,
		"card": inst,
		"message": "¡Compraste %s por $%.2f! Guardada en tu Álbum." % [c_name, price],
	}


static func resolve_live_trade(
	session: Dictionary,
	accept: bool,
	profile: PlayerProfile,
	inventory: InventoryService
) -> Dictionary:
	var raw_enc: Variant = session.get("current_encounter", {})
	if not (raw_enc is Dictionary) or (raw_enc as Dictionary).is_empty():
		return {"ok": false, "turn_ended": true, "message": "Sin trueque activo."}
	var enc: Dictionary = raw_enc
	if str(enc.get("type", "")) != "live_trade" or bool(enc.get("resolved", false)):
		return {"ok": false, "turn_ended": true, "message": "Encuentro ya resuelto."}

	if not accept:
		enc["resolved"] = true
		session["current_turn"] = int(session.get("current_turn", 0)) + 1
		return {"ok": true, "turn_ended": true, "traded": false, "message": "Rechazaste el trueque."}

	var target_uid: String = str(enc.get("target_uid", ""))
	var target_entry: InventoryEntry = inventory.get_entry(target_uid) if inventory != null else null
	if target_entry == null or target_entry.card == null:
		enc["resolved"] = true
		session["current_turn"] = int(session.get("current_turn", 0)) + 1
		return {"ok": false, "turn_ended": true, "traded": false, "message": "Tu carta ya no estaba disponible."}
	if target_entry.is_favorite or target_entry.location == InventoryEntry.LOC_IN_GRADING or target_entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		return {"ok": false, "turn_ended": false, "traded": false, "message": "Tu carta está protegida (★ Favorita o bloqueada) y no puede intercambiarse."}

	if target_entry.card.condition != null and not target_entry.card.condition.is_authentic():
		profile.reputation_points = maxi(0, profile.reputation_points - 3)
		enc["resolved"] = true
		session["current_turn"] = int(session.get("current_turn", 0)) + 1
		return {
			"ok": true,
			"turn_ended": true,
			"traded": false,
			"counterfeit_dispute": true,
			"message": "¡El trader detectó que tu carta no es auténtica! Trueque cancelado (-3 Reputación).",
		}

	var cash_topup: float = float(enc.get("cash_topup_usd", 0.0))
	var raw_cd: Variant = enc.get("card_dict", {})
	var received_inst: CardInstance = CardInstance.from_dict(raw_cd as Dictionary if raw_cd is Dictionary else {})

	inventory.remove_card(target_uid)
	_remove_uid_from_showcase(session, target_uid)
	inventory.register_new_card(received_inst, InventoryEntry.LOC_BINDER, -1, profile.current_day)
	profile.record_card_discovered(received_inst.definition_id, received_inst.finish)

	if cash_topup > 0.0:
		profile.add_cash(cash_topup, "convention_trade", "Trueque en vivo (+efectivo)")
		session["trade_cash_delta_usd"] = snappedf(float(session.get("trade_cash_delta_usd", 0.0)) + cash_topup, 0.01)

	session["trades_count"] = int(session.get("trades_count", 0)) + 1
	session["rep_gained"] = int(session.get("rep_gained", 0)) + 2
	enc["resolved"] = true
	session["current_turn"] = int(session.get("current_turn", 0)) + 1
	return {
		"ok": true,
		"turn_ended": true,
		"traded": true,
		"removed_uid": target_uid,
		"received_card": received_inst,
		"message": "¡Trueque cerrado! Recibiste %s + $%.2f." % [str(enc.get("offered_card_name", "Carta")), cash_topup],
	}


static func finish_session(session: Dictionary, profile: PlayerProfile) -> Dictionary:
	if session.is_empty() or not bool(session.get("active", false)):
		return {}
	session["active"] = false
	var rep_gain: int = int(session.get("rep_gained", 0))
	if profile != null:
		profile.conventions_completed += 1
		profile.reputation_points += rep_gain

	var fee: float = float(session.get("table_fee_usd", 0.0))
	var gross: float = float(session.get("gross_sales_usd", 0.0))
	var spent: float = float(session.get("spent_on_buys_usd", 0.0))
	var trade_cash: float = float(session.get("trade_cash_delta_usd", 0.0))
	var net: float = snappedf(gross + trade_cash - fee - spent, 0.01)
	return {
		"tier_name": str(session.get("tier_name", "Convención")),
		"table_fee_usd": fee,
		"gross_sales_usd": gross,
		"trade_cash_delta_usd": trade_cash,
		"spent_on_buys_usd": spent,
		"net_profit_usd": net,
		"sales_count": int(session.get("sales_count", 0)),
		"buys_count": int(session.get("buys_count", 0)),
		"trades_count": int(session.get("trades_count", 0)),
		"rep_gained": rep_gain,
	}


static func _finalize_booth_sale(
	session: Dictionary,
	enc: Dictionary,
	target_uid: String,
	price_usd: float,
	profile: PlayerProfile,
	inventory: InventoryService
) -> Dictionary:
	var target_entry: InventoryEntry = inventory.get_entry(target_uid) if inventory != null else null
	if target_entry == null or target_entry.card == null:
		enc["resolved"] = true
		session["current_turn"] = int(session.get("current_turn", 0)) + 1
		return {"ok": false, "turn_ended": true, "sold": false, "message": "La carta ya fue vendida."}
	if target_entry.is_favorite or target_entry.location == InventoryEntry.LOC_IN_GRADING or target_entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		return {"ok": false, "turn_ended": false, "sold": false, "message": "Tu carta está protegida (★ Favorita o bloqueada) y no puede venderse."}

	if target_entry.card.condition != null and not target_entry.card.condition.is_authentic():
		profile.reputation_points = maxi(0, profile.reputation_points - 3)
		enc["resolved"] = true
		session["current_turn"] = int(session.get("current_turn", 0)) + 1
		return {
			"ok": true,
			"turn_ended": true,
			"sold": false,
			"counterfeit_dispute": true,
			"message": "¡%s detectó que %s no es auténtica bajo la luz! Venta cancelada (-3 Reputación)." % [
				str(enc.get("visitor_name", "El cliente")),
				str(enc.get("card_name", target_uid)),
			],
		}

	inventory.remove_card(target_uid)
	_remove_uid_from_showcase(session, target_uid)
	var card_lbl: String = str(enc.get("card_name", target_uid))
	var buyer_lbl: String = str(enc.get("visitor_name", "Visitante"))
	profile.add_cash(price_usd, "convention_sale", "Venta Convención: %s a %s" % [card_lbl, buyer_lbl])
	profile.cards_sold_total += 1

	session["gross_sales_usd"] = snappedf(float(session.get("gross_sales_usd", 0.0)) + price_usd, 0.01)
	session["sales_count"] = int(session.get("sales_count", 0)) + 1
	session["rep_gained"] = int(session.get("rep_gained", 0)) + 2
	enc["resolved"] = true
	session["current_turn"] = int(session.get("current_turn", 0)) + 1
	return {
		"ok": true,
		"turn_ended": true,
		"sold": true,
		"removed_uid": target_uid,
		"sale_usd": price_usd,
		"message": "¡Trato cerrado! Vendiste %s por $%.2f a %s." % [card_lbl, price_usd, buyer_lbl],
	}


## Marca que el jugador revisó el precio en su cel para el encuentro actual (desbloquea la info de mercado).
static func mark_phone_checked(session: Dictionary) -> Dictionary:
	var raw_enc: Variant = session.get("current_encounter", {})
	if not (raw_enc is Dictionary) or (raw_enc as Dictionary).is_empty():
		return {}
	var enc: Dictionary = raw_enc
	enc["phone_checked"] = true
	return enc


static func _price_conv_cfg(price_cfg: Dictionary) -> Dictionary:
	var raw: Variant = price_cfg.get("convention", {})
	return raw if raw is Dictionary else {}


static func _remove_uid_from_showcase(session: Dictionary, uid: String) -> void:
	var raw_uids: Variant = session.get("showcase_uids", [])
	if raw_uids is Array:
		var arr: Array = raw_uids
		arr.erase(uid)


static func _choose_booth_archetype(
	card: CardInstance,
	market_val: float,
	vip_weight_mult: float = 1.0,
	hype_vip_bonus: float = 0.0,
	rng: RandomNumberGenerator = null
) -> String:
	if card.is_graded:
		var co: String = card.grading_company.to_upper()
		if co == "VGS" and (card.is_black_label or card.is_pristine or market_val >= 200.0):
			return "vip_whale"
		if co == "CGA":
			return "error_hunter"
		if co == "LGA":
			return "forensic_purist"
	# En Expo Regional / Nacional (vip_weight_mult > 0.7) y mesas con buen Hype, los visitantes VIP también
	# se acercan a slabs/hits de valor alto (PCA 9-10, raw chase) en lugar de quedar siempre en "casual_collector".
	if rng != null and (card.is_graded or market_val >= 25.0):
		var vip_chance: float = clampf((vip_weight_mult - 0.70) * 0.28 + hype_vip_bonus * 0.30, 0.0, 0.65)
		if vip_chance > 0.0 and rng.randf() < vip_chance:
			return "vip_whale"
	return "casual_collector"


static func _archetype_label(arch_id: String, market_cfg: Dictionary) -> String:
	var raw_a: Variant = market_cfg.get("buyer_archetypes", {})
	if raw_a is Dictionary:
		var d: Dictionary = raw_a
		if d.has(arch_id) and d[arch_id] is Dictionary:
			return str((d[arch_id] as Dictionary).get("display_name", "Visitante"))
	return "Visitante"


static func _visitor_name(arch_id: String, market_cfg: Dictionary, rng: RandomNumberGenerator) -> String:
	var raw_a: Variant = market_cfg.get("buyer_archetypes", {})
	if raw_a is Dictionary:
		var d: Dictionary = raw_a
		if d.has(arch_id) and d[arch_id] is Dictionary:
			var raw_names: Variant = (d[arch_id] as Dictionary).get("names", [])
			if raw_names is Array and not (raw_names as Array).is_empty():
				var arr: Array = raw_names
				return str(arr[rng.randi_range(0, arr.size() - 1)])
	return "Visitante de Convención"


static func _build_convention_raw_card(
	day: int,
	salt: int,
	set_cards: Array[CardDefinition],
	rng: RandomNumberGenerator
) -> Dictionary:
	var pool: Array[CardDefinition] = []
	for cdef: CardDefinition in set_cards:
		if cdef != null and cdef.rarity != "common":
			pool.append(cdef)
	if pool.is_empty():
		pool = set_cards.duplicate()
	if pool.is_empty():
		return {
			"seller_name": "Asistente #%d" % (salt + 1),
			"card_name": "Carta",
			"finish": "standard",
			"base_raw_usd": 1.0,
			"asking_price_usd": 1.0,
			"card_dict": {},
		}
	# En un card show la gente trae sus "hits" a vender, no infrecuentes de centavos: el pool se pondera por rareza.
	var weights: Dictionary = {"uncommon": 1.0, "holo_rare": 4.0, "double_rare_ex": 3.0, "illustration_rare": 1.2, "hyper_rare_gold": 0.4}
	var total_w: float = 0.0
	for cdef_w: CardDefinition in pool:
		total_w += float(weights.get(cdef_w.rarity, 1.0))
	var roll_w: float = rng.randf() * total_w
	var chosen: CardDefinition = pool[pool.size() - 1]
	for cdef_p: CardDefinition in pool:
		roll_w -= float(weights.get(cdef_p.rarity, 1.0))
		if roll_w <= 0.0:
			chosen = cdef_p
			break
	var finish: String = chosen.supported_finishes[rng.randi_range(0, chosen.supported_finishes.size() - 1)] if not chosen.supported_finishes.is_empty() else "standard"
	var seed_val: int = int(rng.randi() & 0x7FFFFFFF)

	var cond: CardCondition = null
	var ask_mult: float = rng.randf_range(0.68, 0.90)
	var kind_roll: float = rng.randf()
	if kind_roll < 0.26:
		cond = CardCondition.create_from_params(seed_val, 0.504, 0.502, 0.005, 0.005, 0.004, [], "", 0.506, 0.504)
		ask_mult = rng.randf_range(0.76, 0.94)
	elif kind_roll < 0.40:
		cond = CardCondition.create_from_params(seed_val, 0.72, 0.50, 0.015, 0.015, 0.01, [], "factory_miscut", 0.50, 0.50)
		ask_mult = rng.randf_range(0.68, 0.85)
	else:
		# Cartas jugadas / usadas que traen los asistentes en la convención (PCA 4-8)
		cond = CardCondition.create_used_condition(seed_val, "mixed")
		ask_mult = rng.randf_range(0.42, 0.68)

	var uid: String = "conv_raw_d%d_%d_%s" % [day, salt, chosen.id]
	var inst: CardInstance = CardInstance.create_new(uid, chosen.id, chosen.set_id, finish, cond)
	var base_raw: float = maxf(1.0, chosen.get_base_price(finish))
	var ask_usd: float = snappedf(maxf(0.75, base_raw * ask_mult), 0.01)
	return {
		"seller_name": "Asistente #%d" % (salt + 1),
		"card_name": chosen.name,
		"finish": finish,
		"base_raw_usd": base_raw,
		"asking_price_usd": ask_usd,
		"card_dict": inst.to_dict(),
	}


static func _build_convention_trade_raw_card(
	day: int,
	salt: int,
	set_cards: Array[CardDefinition],
	max_target_usd: float,
	rng: RandomNumberGenerator
) -> Dictionary:
	var cap_usd: float = maxf(0.10, max_target_usd * 1.10)
	var eligible: Array[Dictionary] = []
	var cheapest: Dictionary = {}
	var cheapest_price: float = INF
	for cdef: CardDefinition in set_cards:
		if cdef == null:
			continue
		var finishes: Array[String] = cdef.supported_finishes if not cdef.supported_finishes.is_empty() else ["standard"]
		for fin: String in finishes:
			var px: float = maxf(0.05, cdef.get_base_price(fin))
			if px < cheapest_price:
				cheapest_price = px
				cheapest = {"def": cdef, "finish": fin, "price": px}
			if px <= cap_usd:
				eligible.append({"def": cdef, "finish": fin, "price": px})

	if eligible.is_empty():
		if cheapest.is_empty():
			return _build_convention_raw_card(day, salt, set_cards, rng)
		eligible.append(cheapest)

	# Preferir cartas de valor proporcional a la carta del jugador para trueques realistas (sin regalar chases por comunes)
	var preferred: Array[Dictionary] = []
	var floor_pref: float = max_target_usd * 0.15
	for cand: Dictionary in eligible:
		if float(cand["price"]) >= floor_pref:
			preferred.append(cand)
	var pool_pick: Array[Dictionary] = preferred if not preferred.is_empty() else eligible
	var picked: Dictionary = pool_pick[rng.randi_range(0, pool_pick.size() - 1)]
	var chosen: CardDefinition = picked["def"] as CardDefinition
	var finish: String = str(picked["finish"])
	var seed_val: int = int(rng.randi() & 0x7FFFFFFF)
	var cond: CardCondition = null
	var kind_roll: float = rng.randf()
	if kind_roll < 0.28:
		cond = CardCondition.create_from_params(seed_val, 0.506, 0.504, 0.006, 0.006, 0.005, [], "", 0.508, 0.505)
	elif kind_roll < 0.42:
		cond = CardCondition.create_from_params(seed_val, 0.72, 0.50, 0.015, 0.015, 0.01, [], "factory_miscut", 0.50, 0.50)
	else:
		cond = CardCondition.create_used_condition(seed_val, "mixed")
	var uid: String = "conv_trade_d%d_%d_%s" % [day, salt, chosen.id]
	var inst: CardInstance = CardInstance.create_new(uid, chosen.id, chosen.set_id, finish, cond)
	var base_raw: float = maxf(0.05, chosen.get_base_price(finish))
	return {
		"seller_name": "Asistente #%d" % (salt + 1),
		"card_name": chosen.name,
		"finish": finish,
		"base_raw_usd": base_raw,
		"asking_price_usd": snappedf(base_raw * 0.85, 0.01),
		"card_dict": inst.to_dict(),
	}


static func _best_finish_for_def(cdef: CardDefinition) -> String:
	if cdef == null or cdef.supported_finishes.is_empty():
		return "standard"
	var best_fin: String = cdef.supported_finishes[0]
	var best_p: float = cdef.get_base_price(best_fin)
	for fin: String in cdef.supported_finishes:
		var p: float = cdef.get_base_price(fin)
		if p > best_p:
			best_p = p
			best_fin = fin
	return best_fin


static func generate_neighbor_booths(
	day: int,
	tier_id: String,
	modern_cards: Array[CardDefinition],
	vintage_cards: Array[CardDefinition],
	grading_companies: Dictionary
) -> Array[Dictionary]:
	var booths: Array[Dictionary] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = absi(day * 19301 + tier_id.hash()) ^ 0x4E1B07

	var eab_pool: Array[CardDefinition] = []
	var hits_pool: Array[CardDefinition] = []
	for cdef: CardDefinition in modern_cards:
		if cdef == null:
			continue
		if cdef.set_id == "set_02_abyss" and cdef.supports_finish("cosmos_holo"):
			eab_pool.append(cdef)
		if cdef.rarity == "holo_rare" or cdef.rarity == "double_rare_ex" or cdef.rarity == "illustration_rare" or cdef.rarity == "hyper_rare_gold":
			hits_pool.append(cdef)
	if hits_pool.is_empty():
		for cdef2: CardDefinition in modern_cards:
			if cdef2 != null and cdef2.rarity != "common":
				hits_pool.append(cdef2)
	if hits_pool.is_empty():
		hits_pool = modern_cards.duplicate()
	if eab_pool.is_empty():
		for cdef3: CardDefinition in modern_cards:
			if cdef3 != null and cdef3.set_id == "set_02_abyss" and cdef3.rarity != "common":
				eab_pool.append(cdef3)
	if eab_pool.is_empty():
		eab_pool = hits_pool.duplicate()
	var v_pool: Array[CardDefinition] = []
	for vdef: CardDefinition in vintage_cards:
		if vdef != null and vdef.rarity != "common":
			v_pool.append(vdef)
	if v_pool.is_empty():
		v_pool = vintage_cards.duplicate() if not vintage_cards.is_empty() else hits_pool.duplicate()

	# Stand 0: Archivo Vintage 1999 (Don Héctor)
	var b0_items: Array[Dictionary] = []
	b0_items.append({
		"item_id": "nb0_pack_1999",
		"kind": "sealed_pack",
		"set_id": "set_vintage_1999",
		"title": "Sobre Sellado Orígenes 1999 (1.ª Ed.)",
		"subtitle": "Out-of-Print • Guardado en caja acrílica desde 1999",
		"badge": "VINTAGE 1999",
		"asking_price_usd": snappedf(rng.randf_range(33.0, 41.0), 1.0),
		"haggled": false,
		"sold": false,
		"card_name": "Sobre Orígenes 1999",
		"card_dict": {},
	})
	if not v_pool.is_empty():
		var v_def: CardDefinition = v_pool[rng.randi_range(0, v_pool.size() - 1)]
		var v_fin: String = _best_finish_for_def(v_def)
		var v_cond: CardCondition = CardCondition.create_from_params(int(rng.randi() & 0x7FFFFFFF), 0.518, 0.512, 0.014, 0.015, 0.012, [], "", 0.56, 0.52)
		v_cond.surface_dust = 0.08
		var v_inst: CardInstance = CardInstance.create_new("nb0_vraw_d%d_%s" % [day, v_def.id], v_def.id, v_def.set_id, v_fin, v_cond)
		var v_ask: float = snappedf(maxf(1.0, v_def.get_base_price(v_fin) * rng.randf_range(0.76, 0.94)), 0.01)
		b0_items.append({
			"item_id": "nb0_vintage_raw",
			"kind": "card",
			"set_id": v_def.set_id,
			"title": "%s (%s)" % [v_def.name, v_fin.to_upper().replace("_", " ")],
			"subtitle": "Carta 1.ª Ed. 1999 con polvo leve de álbum",
			"badge": "RAW 1999",
			"asking_price_usd": v_ask,
			"haggled": false,
			"sold": false,
			"card_name": v_def.name,
			"card_dict": v_inst.to_dict(),
		})
	booths.append({
		"booth_index": 0,
		"vendor_name": "Don Héctor — Archivo 1999",
		"specialty": "Sobres Vintage Descatalogados y Primera Edición",
		"accent_hex": "#F59E0B",
		"items": b0_items,
	})

	# Stand 1: Cross-Grade Lab (Kira) — Slab VGS 9.0 ideal para Crack & Resubmit + Eclipse Abisal Cosmos
	var b1_items: Array[Dictionary] = []
	if not hits_pool.is_empty():
		var cg_def: CardDefinition = hits_pool[rng.randi_range(0, hits_pool.size() - 1)]
		var cg_fin: String = _best_finish_for_def(cg_def)
		var cg_cond: CardCondition = CardCondition.create_from_params(int(rng.randi() & 0x7FFFFFFF), 0.508, 0.504, 0.004, 0.004, 0.004, [], "", 0.71, 0.50)
		var cg_inst: CardInstance = CardInstance.create_new("nb1_cg_d%d_%s" % [day, cg_def.id], cg_def.id, cg_def.set_id, cg_fin, cg_cond)
		var raw_vgs: Variant = grading_companies.get("VGS", {})
		var vgs_cfg: Dictionary = raw_vgs if raw_vgs is Dictionary else {}
		GradingService.apply_grade_to_card(cg_inst, vgs_cfg)
		var cg_ask: float = snappedf(maxf(2.0, GradingService.estimate_value_usd(cg_inst, cg_def, vgs_cfg) * 0.86), 0.01)
		b1_items.append({
			"item_id": "nb1_cross_slab",
			"kind": "card",
			"set_id": cg_def.set_id,
			"title": "%s — %s %s" % [cg_def.name, cg_inst.grading_company, cg_inst.grade_label],
			"subtitle": "Slab VGS con frente perfecto • Revisa centrado para Cross-Grade",
			"badge": "CROSS-GRADE",
			"asking_price_usd": cg_ask,
			"haggled": false,
			"sold": false,
			"card_name": cg_def.name,
			"card_dict": cg_inst.to_dict(),
		})
	if not eab_pool.is_empty():
		var ab_def: CardDefinition = eab_pool[rng.randi_range(0, eab_pool.size() - 1)]
		var ab_fin: String = "cosmos_holo" if ab_def.supports_finish("cosmos_holo") else _best_finish_for_def(ab_def)
		var ab_cond: CardCondition = CardCondition.create_from_params(int(rng.randi() & 0x7FFFFFFF), 0.506, 0.505, 0.006, 0.006, 0.005, [], "", 0.52, 0.51)
		var ab_inst: CardInstance = CardInstance.create_new("nb1_eab_d%d_%s" % [day, ab_def.id], ab_def.id, ab_def.set_id, ab_fin, ab_cond)
		var ab_ask: float = snappedf(maxf(1.0, ab_def.get_base_price(ab_fin) * 0.88), 0.01)
		b1_items.append({
			"item_id": "nb1_eab_raw",
			"kind": "card",
			"set_id": ab_def.set_id,
			"title": "%s (%s)" % [ab_def.name, ab_fin.to_upper().replace("_", " ")],
			"subtitle": "Eclipse Abisal seleccionada a mano • Alta claridad",
			"badge": "EAB COSMOS" if ab_fin == "cosmos_holo" else "ECLIPSE ABISAL",
			"asking_price_usd": ab_ask,
			"haggled": false,
			"sold": false,
			"card_name": ab_def.name,
			"card_dict": ab_inst.to_dict(),
		})
	booths.append({
		"booth_index": 1,
		"vendor_name": "Kira — Cross-Grade Lab",
		"specialty": "Slabs Subvalorados y Eclipse Abisal Cosmos Holo",
		"accent_hex": "#38BDF8",
		"items": b1_items,
	})

	# Stand 2: Gangas del Pasillo (Rico) — 1 ganga genuina + 1 trampa UV (falsa o tinta alterada!) + sobre EAB
	var b2_items: Array[Dictionary] = []
	if not hits_pool.is_empty():
		var gem_def: CardDefinition = hits_pool[rng.randi_range(0, hits_pool.size() - 1)]
		var gem_fin: String = _best_finish_for_def(gem_def)
		var gem_cond: CardCondition = CardCondition.create_from_params(int(rng.randi() & 0x7FFFFFFF), 0.504, 0.503, 0.005, 0.005, 0.004, [], "", 0.508, 0.505)
		var gem_inst: CardInstance = CardInstance.create_new("nb2_gem_d%d_%s" % [day, gem_def.id], gem_def.id, gem_def.set_id, gem_fin, gem_cond)
		b2_items.append({
			"item_id": "nb2_hidden_gem",
			"kind": "card",
			"set_id": gem_def.set_id,
			"title": "%s (%s) — Lote Rápido" % [gem_def.name, gem_fin.to_upper().replace("_", " ")],
			"subtitle": "Inspecciona con lupa y luz UV [U] antes de comprar",
			"badge": "GANGA RAW",
			"asking_price_usd": snappedf(maxf(0.50, gem_def.get_base_price(gem_fin) * 0.74), 0.01),
			"haggled": false,
			"sold": false,
			"card_name": gem_def.name,
			"card_dict": gem_inst.to_dict(),
		})

		var trap_def: CardDefinition = hits_pool[(rng.randi_range(0, hits_pool.size() - 1) + 1) % hits_pool.size()]
		var trap_fin: String = _best_finish_for_def(trap_def)
		var trap_cond: CardCondition = CardCondition.create_from_params(int(rng.randi() & 0x7FFFFFFF), 0.503, 0.502, 0.004, 0.004, 0.004, [], "", 0.505, 0.504)
		trap_cond.authenticity_flag = "counterfeit" if (day % 2 == 0) else "altered_ink"
		var trap_inst: CardInstance = CardInstance.create_new("nb2_trap_d%d_%s" % [day, trap_def.id], trap_def.id, trap_def.set_id, trap_fin, trap_cond)
		b2_items.append({
			"item_id": "nb2_shady_deal",
			"kind": "card",
			"set_id": trap_def.set_id,
			"title": "%s (%s) — ¡Oferta Sin Garantía!" % [trap_def.name, trap_fin.to_upper().replace("_", " ")],
			"subtitle": "Precio sospechosamente bajo • Revisa con luz UV [U]",
			"badge": "LIQUIDACIÓN",
			"asking_price_usd": snappedf(maxf(0.50, trap_def.get_base_price(trap_fin) * 0.55), 0.01),
			"haggled": false,
			"sold": false,
			"card_name": trap_def.name,
			"card_dict": trap_inst.to_dict(),
		})
	b2_items.append({
		"item_id": "nb2_pack_eab",
		"kind": "sealed_pack",
		"set_id": "set_02_abyss",
		"title": "Sobre Eclipse Abisal (Precio Expo)",
		"subtitle": "Descuento de pasillo en sobre sellado Set 02",
		"badge": "SOBRE EAB",
		"asking_price_usd": 5.25,
		"haggled": false,
		"sold": false,
		"card_name": "Sobre Eclipse Abisal",
		"card_dict": {},
	})
	booths.append({
		"booth_index": 2,
		"vendor_name": "Rico — Gangas del Pasillo",
		"specialty": "Liquidaciones Raw (¡Usa Lámpara UV [U]!)",
		"accent_hex": "#A855F7",
		"items": b2_items,
	})

	return booths


static func buy_from_neighbor_booth(
	booths: Array[Dictionary],
	booth_idx: int,
	item_id: String,
	haggle_discount: bool,
	profile: PlayerProfile,
	inventory: InventoryService
) -> Dictionary:
	if profile == null or inventory == null or booth_idx < 0 or booth_idx >= booths.size():
		return {"ok": false, "bought": false, "haggled": false, "reason": "Stand vecino inválido."}

	var booth: Dictionary = booths[booth_idx]
	var raw_items: Variant = booth.get("items", [])
	if not (raw_items is Array):
		return {"ok": false, "bought": false, "haggled": false, "reason": "Sin artículos en este stand."}
	var items_arr: Array = raw_items

	var target_item: Dictionary = {}
	for it_var: Variant in items_arr:
		if it_var is Dictionary and str((it_var as Dictionary).get("item_id", "")) == item_id:
			target_item = it_var
			break
	if target_item.is_empty():
		return {"ok": false, "bought": false, "haggled": false, "reason": "Artículo no encontrado."}
	if bool(target_item.get("sold", false)):
		return {"ok": false, "bought": false, "haggled": false, "reason": "Este artículo ya fue vendido."}

	if haggle_discount:
		if bool(target_item.get("haggled", false)):
			return {"ok": false, "bought": false, "haggled": false, "reason": "Ya negociaste el precio de este artículo."}
		target_item["haggled"] = true
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = absi(item_id.hash() ^ (profile.current_day * 401 + booth_idx * 97))
		var success_chance: float = 0.88 if profile.reputation_points >= 15 else 0.72
		if rng.randf() <= success_chance:
			var old_p: float = float(target_item.get("asking_price_usd", 1.0))
			var new_p: float = snappedf(maxf(1.0, old_p * 0.90), 0.01)
			target_item["asking_price_usd"] = new_p
			return {
				"ok": true,
				"bought": false,
				"haggled": true,
				"new_price_usd": new_p,
				"reason": "¡Regateo exitoso (-10%%)! Nuevo precio: $%.2f." % new_p,
			}
		return {
			"ok": true,
			"bought": false,
			"haggled": false,
			"reason": "El vendedor mantuvo su precio firme de $%.2f." % float(target_item.get("asking_price_usd", 0.0)),
		}

	var price: float = float(target_item.get("asking_price_usd", 0.0))
	var title: String = str(target_item.get("title", "Artículo"))
	if not profile.try_spend_cash(price, "neighbor_booth_buy", "Stand Vecino: %s" % title):
		return {"ok": false, "bought": false, "haggled": false, "reason": "Efectivo insuficiente ($%.2f requeridos)." % price}

	target_item["sold"] = true
	var kind: String = str(target_item.get("kind", "card"))
	if kind == "sealed_pack":
		var sid: String = str(target_item.get("set_id", "set_vintage_1999"))
		profile.add_packs_for_set(sid, 1)
		return {
			"ok": true,
			"bought": true,
			"haggled": false,
			"reason": "¡Compraste %s por $%.2f! Añadido a tus sobres sellados." % [title, price],
		}

	var raw_cd: Variant = target_item.get("card_dict", {})
	var cd: Dictionary = raw_cd if raw_cd is Dictionary else {}
	var inst: CardInstance = CardInstance.from_dict(cd)
	var loc: String = InventoryEntry.LOC_SLAB_VAULT if inst.is_graded else InventoryEntry.LOC_BINDER
	inventory.register_new_card(inst, loc, -1, profile.current_day)
	profile.record_card_discovered(inst.definition_id, inst.finish)
	return {
		"ok": true,
		"bought": true,
		"haggled": false,
		"card": inst,
		"reason": "¡Compraste %s por $%.2f! Guardada en tu colección." % [str(target_item.get("card_name", title)), price],
	}
