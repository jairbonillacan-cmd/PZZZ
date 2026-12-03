class_name CareerManager
extends Node
## Autoload (CareerData): coordina Perfil, Inventario, Economía, Envíos de Gradeo, Mercado, Convenciones y Guardado.

var profile: PlayerProfile = null
var inventory: InventoryService = InventoryService.new()
var grading_orders: Array[GradingOrder] = []
var active_listings: Dictionary = {}
var market_cooldown_day_by_uid: Dictionary = {}
var buyer_offers: Array[Dictionary] = []
var daily_prospects: Array[Dictionary] = []
var active_convention: Dictionary = {}
var active_bounties: Array[Dictionary] = []
var daily_auctions: Array[Dictionary] = []
var neighbor_booths: Array[Dictionary] = []

var active_slot: int = 1
var auto_persist_enabled: bool = false
var enforce_costs_in_headless: bool = false

var _has_restorable_session: bool = false
var _active_save_path: String = SaveService.DEFAULT_SAVE_PATH
var _order_seq: int = 1
var _prospects_day: int = 0
var _auctions_day: int = 0
var _auto_save_pending: bool = false


func _ready() -> void:
	var career_cfg: Dictionary = _get_career_config()
	profile = PlayerProfile.create_default(career_cfg)
	inventory = InventoryService.new()
	_clear_dynamic_career_tables()

	if DisplayServer.get_name() == "headless":
		auto_persist_enabled = false
		_has_restorable_session = false
		return

	auto_persist_enabled = true
	active_slot = SaveService.load_active_slot()
	_active_save_path = SaveService.get_slot_path(active_slot)
	if not SaveService.has_save(_active_save_path):
		var best_slot: int = active_slot
		var best_unix: int = -1
		for sum_s: Dictionary in SaveService.list_slot_summaries(career_cfg):
			if bool(sum_s.get("exists", false)):
				var s_unix: int = int(sum_s.get("saved_at_unix", 0))
				if s_unix > best_unix:
					best_unix = s_unix
					best_slot = int(sum_s.get("slot", 1))
		if best_unix >= 0:
			active_slot = best_slot
			_active_save_path = SaveService.get_slot_path(active_slot)
			SaveService.save_active_slot(active_slot)
	if SaveService.has_save(_active_save_path):
		load_from_path(_active_save_path)
	ensure_daily_prospects()
	ensure_bounties_and_auctions()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and auto_persist_enabled and _has_restorable_session:
		save_now()


func should_enforce_costs() -> bool:
	if profile != null and profile.sandbox_free_mode:
		return false
	if DisplayServer.get_name() == "headless":
		return enforce_costs_in_headless
	return true


func set_sandbox_free_mode(enabled: bool) -> void:
	if profile == null:
		return
	profile.sandbox_free_mode = enabled
	_emit_career_changed()
	_auto_save_if_enabled()


func has_restorable_session() -> bool:
	return _has_restorable_session


func begin_fresh_showcase_session() -> void:
	var career_cfg: Dictionary = _get_career_config()
	profile = PlayerProfile.create_default(career_cfg)
	inventory.clear()
	_clear_dynamic_career_tables()
	_has_restorable_session = false
	ensure_daily_prospects()
	ensure_bounties_and_auctions()


func register_showcase_cards(cards: Array[CardInstance]) -> void:
	for i: int in range(cards.size()):
		var inst: CardInstance = cards[i]
		if inst == null:
			continue
		inventory.register_new_card(inst, InventoryEntry.LOC_PLAYMAT, i, profile.current_day)
		profile.record_card_discovered(inst.definition_id, inst.finish)
	if auto_persist_enabled:
		_has_restorable_session = true
	_emit_career_changed()
	_auto_save_if_enabled()


func get_selected_pack_set_id() -> String:
	if profile == null:
		return PlayerProfile.DEFAULT_SET_ID
	if not should_enforce_costs():
		return profile.selected_pack_set_id if not profile.selected_pack_set_id.is_empty() else PlayerProfile.DEFAULT_SET_ID
	return profile.resolve_active_pack_set_id()


func set_selected_pack_set_id(set_id: String) -> void:
	if profile == null or set_id.is_empty():
		return
	profile.selected_pack_set_id = set_id
	_emit_career_changed()
	_auto_save_if_enabled()


func cycle_selected_pack_set() -> String:
	if profile == null:
		return PlayerProfile.DEFAULT_SET_ID
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var set_ids: Array[String] = []
	if card_db != null and card_db.has_method("get_set_ids"):
		var raw_ids: Variant = card_db.get_set_ids()
		if raw_ids is Array:
			for sid_v: Variant in (raw_ids as Array):
				set_ids.append(str(sid_v))
	if set_ids.is_empty():
		set_ids = ["set_01_origins", "set_02_abyss", "set_vintage_1999"]
	var cur: String = profile.selected_pack_set_id
	var idx: int = set_ids.find(cur)
	var next_id: String = set_ids[(idx + 1) % set_ids.size()]
	profile.selected_pack_set_id = next_id
	_emit_career_changed()
	_auto_save_if_enabled()
	return next_id


func get_pack_stock_summary() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var set_ids: Array[String] = ["set_01_origins", "set_02_abyss", "set_vintage_1999"]
	if card_db != null and card_db.has_method("get_set_ids"):
		var raw_ids: Variant = card_db.get_set_ids()
		if raw_ids is Array and not (raw_ids as Array).is_empty():
			set_ids.clear()
			for sid_v: Variant in (raw_ids as Array):
				set_ids.append(str(sid_v))
	for sid: String in set_ids:
		var cnt: int = profile.get_packs_for_set(sid) if profile != null else 0
		var code: String = str(card_db.get_set_code(sid)) if (card_db != null and card_db.has_method("get_set_code")) else sid
		var dname: String = str(card_db.get_set_display_name(sid)) if (card_db != null and card_db.has_method("get_set_display_name")) else sid
		result.append({
			"set_id": sid,
			"code": code,
			"name": dname,
			"count": cnt,
		})
	return result


func try_consume_pack_for_opening() -> Dictionary:
	if profile == null:
		return {"ok": false, "set_id": PlayerProfile.DEFAULT_SET_ID, "reason": "Perfil no inicializado."}
	if not should_enforce_costs():
		var free_set: String = profile.selected_pack_set_id if not profile.selected_pack_set_id.is_empty() else PlayerProfile.DEFAULT_SET_ID
		return {"ok": true, "set_id": free_set, "reason": ""}
	var active_set: String = profile.resolve_active_pack_set_id()
	if not profile.consume_pack_for_set(active_set):
		return {
			"ok": false,
			"set_id": active_set,
			"reason": "Sin sobres sellados en la caja. Compra más en el Portátil / Tienda [M].",
		}
	_emit_career_changed()
	_auto_save_if_enabled()
	return {"ok": true, "set_id": active_set, "reason": ""}


func get_upgrades_catalog() -> Array[Dictionary]:
	return UpgradeService.get_catalog(_get_upgrades_config())


func purchase_upgrade(upgrade_id: String) -> Dictionary:
	var res: Dictionary = UpgradeService.purchase_upgrade(profile, upgrade_id, _get_upgrades_config())
	if bool(res.get("ok", false)):
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null and audio.has_method("play_milestone_fanfare"):
				audio.play_milestone_fanfare()
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func clean_card_surface(card: CardInstance) -> Dictionary:
	if card == null:
		return {"ok": false, "reason": "Carta inválida."}
	if should_enforce_costs() and (profile == null or not profile.has_upgrade("microfiber_kit")):
		return {
			"ok": false,
			"reason": "Necesitas el Paño de Microfibra Pro ($35 en Tienda [M]) para limpiar polvo.",
		}
	var res: Dictionary = GradingService.clean_card_surface(card)
	if bool(res.get("ok", false)):
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func is_card_in_active_convention(uid: String) -> bool:
	if uid.is_empty() or active_convention.is_empty() or not bool(active_convention.get("active", false)):
		return false
	var raw_uids: Variant = active_convention.get("showcase_uids", [])
	if raw_uids is Array:
		for u_v: Variant in (raw_uids as Array):
			if str(u_v) == uid:
				return true
	return false


func crack_card_slab(card_uid: String) -> Dictionary:
	if profile == null or inventory == null or card_uid.is_empty():
		return {"ok": false, "damaged": false, "reason": "Slab no encontrado."}
	var entry: InventoryEntry = inventory.get_entry(card_uid)
	if entry == null or entry.card == null:
		return {"ok": false, "damaged": false, "reason": "Slab no encontrado en inventario."}
	if entry.location == InventoryEntry.LOC_IN_GRADING or entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		return {"ok": false, "damaged": false, "reason": "Retira la carta del mercado o envío antes de abrir el Slab."}
	if is_card_in_active_convention(card_uid):
		return {"ok": false, "damaged": false, "reason": "Esta carta está en tu vitrina de Convención activa."}
	if entry.is_favorite:
		return {"ok": false, "damaged": false, "reason": "Carta protegida (★ Favorita): quita la estrella antes de romper el Slab."}

	var has_tool: bool = profile.has_upgrade("slab_cracker_pro")
	var seed_val: int = absi(card_uid.hash()) ^ (profile.current_day * 1013 + entry.card.psa_grade * 71)
	var res: Dictionary = GradingService.crack_slab(entry.card, has_tool, seed_val)
	if bool(res.get("ok", false)):
		if entry.location == InventoryEntry.LOC_SLAB_VAULT:
			entry.location = InventoryEntry.LOC_BINDER
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func try_change_card_protection(card: CardInstance, target_protection: String) -> Dictionary:
	var res: Dictionary = EconomyService.try_apply_protection(profile, card, target_protection, should_enforce_costs())
	if bool(res.get("ok", false)):
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func try_charge_express_grade(company_code: String) -> Dictionary:
	if not should_enforce_costs():
		return {"ok": true, "fee_usd": 0.0, "reason": ""}
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var comp_cfg: Dictionary = card_db.get_grading_config(company_code) if card_db != null else {}
	var econ_cfg: Dictionary = _get_economy_config()
	var base_fee: float = float(comp_cfg.get("submission_fee_usd", 15.0))
	var mult: float = float(econ_cfg.get("express_grading_fee_mult", 2.0))
	var express_fee: float = snappedf(base_fee * mult, 0.01)
	if not profile.try_spend_cash(express_fee, "express_grade", "Gradeo Express %s" % company_code.to_upper()):
		return {
			"ok": false,
			"fee_usd": express_fee,
			"reason": "Gradeo Express %s cuesta $%.2f (tienes $%.2f). Usa [N] Envío en Lote ($%.0f) para ahorrar." % [
				company_code.to_upper(), express_fee, profile.cash_usd, base_fee,
			],
		}
	_emit_career_changed()
	_auto_save_if_enabled()
	return {"ok": true, "fee_usd": express_fee, "reason": ""}


func get_express_grade_fee(company_code: String) -> float:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var comp_cfg: Dictionary = card_db.get_grading_config(company_code) if card_db != null else {}
	var econ_cfg: Dictionary = _get_economy_config()
	var base_fee: float = float(comp_cfg.get("submission_fee_usd", 15.0))
	return snappedf(base_fee * float(econ_cfg.get("express_grading_fee_mult", 2.0)), 0.01)


func purchase_shop_item(item_id: String) -> Dictionary:
	var res: Dictionary = EconomyService.purchase_shop_item(profile, item_id, _get_economy_config())
	if bool(res.get("ok", false)):
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null and audio.has_method("play_cash_register"):
				audio.play_cash_register()
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func register_opened_pack(cards: Array[CardInstance]) -> Array[bool]:
	profile.packs_opened_total += 1
	var new_flags: Array[bool] = []
	for i: int in range(cards.size()):
		var inst: CardInstance = cards[i]
		if inst == null:
			new_flags.append(false)
			continue
		inventory.register_new_card(inst, InventoryEntry.LOC_PLAYMAT, i, profile.current_day)
		var is_new: bool = profile.record_card_discovered(inst.definition_id, inst.finish)
		new_flags.append(is_new)
		# Al abrir sobres el cel queda escaneando sobre la mesa (como en un rip en vivo).
		profile.record_price_scan(PriceGuideService.variant_key(inst))
	if auto_persist_enabled:
		_has_restorable_session = true
	_emit_career_changed()
	_auto_save_if_enabled()
	return new_flags


func get_pack_unit_cost_usd(set_id: String) -> float:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db != null and card_db.has_method("get_set_pack_config"):
		var raw_pcfg: Variant = card_db.get_set_pack_config(set_id)
		if raw_pcfg is Dictionary:
			var msrp: float = float((raw_pcfg as Dictionary).get("pack_msrp_usd", 0.0))
			if msrp > 0.0:
				return msrp
	var econ_cfg: Dictionary = _get_economy_config()
	var items: Array[Dictionary] = EconomyService.get_shop_catalog(econ_cfg)
	for it: Dictionary in items:
		if str(it.get("kind", "")) == "packs" and str(it.get("set_id", "")) == set_id and int(it.get("amount", 0)) == 1:
			return float(it.get("price_usd", 4.99))
	if set_id == "set_vintage_1999":
		return 38.0
	if set_id == "set_02_abyss":
		return 5.99
	return 4.99


func place_card_on_playmat(card: CardInstance, slot_idx: int) -> void:
	if card == null:
		return
	if not inventory.has_uid(card.instance_uid):
		inventory.register_new_card(card, InventoryEntry.LOC_PLAYMAT, slot_idx, profile.current_day)
	else:
		inventory.move_to_slot(card.instance_uid, InventoryEntry.LOC_PLAYMAT, slot_idx)
	profile.record_card_discovered(card.definition_id, card.finish)
	_emit_career_changed()
	_auto_save_if_enabled()


func place_card_on_shelf(card: CardInstance, slot_idx: int) -> void:
	if card == null:
		return
	if not inventory.has_uid(card.instance_uid):
		inventory.register_new_card(card, InventoryEntry.LOC_TROPHY_SHELF, slot_idx, profile.current_day)
	else:
		inventory.move_to_slot(card.instance_uid, InventoryEntry.LOC_TROPHY_SHELF, slot_idx)
	profile.record_card_discovered(card.definition_id, card.finish)
	_emit_career_changed()
	_auto_save_if_enabled()


func stow_card_instance(card: CardInstance) -> String:
	if card == null:
		return ""
	if not inventory.has_uid(card.instance_uid):
		var entry: InventoryEntry = inventory.register_new_card(card, "", -1, profile.current_day)
		profile.record_card_discovered(card.definition_id, card.finish)
		_emit_career_changed()
		_auto_save_if_enabled()
		return entry.location if entry != null else ""
	var dest: String = inventory.move_to_storage(card.instance_uid)
	_emit_career_changed()
	_auto_save_if_enabled()
	return dest


func stow_all_playmat_cards() -> int:
	var moved: int = inventory.stow_all_from_location(InventoryEntry.LOC_PLAYMAT)
	if moved > 0:
		_emit_career_changed()
		_auto_save_if_enabled()
	return moved


func notify_card_mutated(card: CardInstance, was_newly_graded: bool = false) -> void:
	if card == null:
		return
	if not inventory.has_uid(card.instance_uid):
		inventory.register_new_card(card, "", -1, profile.current_day)
	if was_newly_graded:
		profile.cards_graded_total += 1
	inventory.sync_card_graded_state(card.instance_uid)
	profile.record_card_discovered(card.definition_id, card.finish)
	_emit_career_changed()
	_auto_save_if_enabled()


func toggle_card_favorite(uid: String) -> bool:
	var next_fav: bool = inventory.toggle_favorite(uid)
	_emit_career_changed()
	_auto_save_if_enabled()
	return next_fav


# =============================================================================
# Fase 3: Envíos de Gradeo por Lotes y Ciclo de Días
# =============================================================================

func submit_grading_batch(card_uids: Array[String], company_code: String) -> Dictionary:
	for uid_chk: String in card_uids:
		if is_card_in_active_convention(uid_chk):
			return {"ok": false, "order": null, "reason": "Termina la convención antes de enviar cartas de tu vitrina."}
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var comp_cfg: Dictionary = card_db.get_grading_config(company_code) if card_db != null else {}
	var defs_map: Dictionary = card_db.get_cards_by_id_map() if card_db != null else {}
	var res: Dictionary = GradingSubmissionService.submit_batch(
		profile,
		inventory,
		grading_orders,
		card_uids,
		comp_cfg,
		_get_economy_config(),
		_order_seq,
		defs_map
	)
	if bool(res.get("ok", false)):
		_order_seq += 1
		var order: GradingOrder = res.get("order", null) as GradingOrder
		if order != null:
			for uid: String in order.card_uids:
				_emit_card_removed_from_world(uid)
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null and audio.has_method("play_parcel_tape"):
				audio.play_parcel_tape()
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func get_ready_grading_orders() -> Array[GradingOrder]:
	var result: Array[GradingOrder] = []
	for o: GradingOrder in grading_orders:
		if o != null and o.status == GradingOrder.STATUS_READY:
			result.append(o)
	return result


func get_ready_grading_orders_count() -> int:
	return get_ready_grading_orders().size()


func get_in_transit_grading_orders_count() -> int:
	var cnt: int = 0
	for o: GradingOrder in grading_orders:
		if o != null and o.status == GradingOrder.STATUS_IN_TRANSIT:
			cnt += 1
	return cnt


func unbox_grading_order(order_id: String) -> Array[Dictionary]:
	var target: GradingOrder = null
	for o: GradingOrder in grading_orders:
		if o != null and o.order_id == order_id:
			target = o
			break
	if target == null or target.status != GradingOrder.STATUS_READY:
		return []

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var comp_cfg: Dictionary = card_db.get_grading_config(target.company_code) if card_db != null else {}
	var defs_map: Dictionary = card_db.get_cards_by_id_map() if card_db != null else {}
	var reports: Array[Dictionary] = GradingSubmissionService.unbox_order(
		target,
		profile,
		inventory,
		comp_cfg,
		defs_map
	)
	if not reports.is_empty():
		if profile != null and inventory != null:
			for rep_s: Dictionary in reports:
				if bool(rep_s.get("rejected_authenticity", false)):
					continue
				var u_s: String = str(rep_s.get("uid", ""))
				if not u_s.is_empty():
					var c_s: CardInstance = inventory.get_card(u_s)
					if c_s != null and c_s.is_graded:
						profile.record_price_scan(PriceGuideService.variant_key(c_s))
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null:
				var best_grade: int = 0
				var any_accepted: bool = false
				for rep: Dictionary in reports:
					if bool(rep.get("rejected_authenticity", false)):
						continue
					any_accepted = true
					var g: int = int(rep.get("grade", 8))
					if bool(rep.get("is_black_label", false)) or bool(rep.get("is_error_certified", false)) or g >= 10:
						best_grade = 10
					else:
						best_grade = maxi(best_grade, g)
				if not any_accepted and audio.has_method("play_error_buzz"):
					audio.play_error_buzz()
				elif audio.has_method("play_grade_fanfare"):
					audio.play_grade_fanfare(best_grade)
		_emit_career_changed()
		_auto_save_if_enabled()
	return reports


func advance_day() -> Dictionary:
	if profile == null:
		return {}
	profile.current_day += 1
	var stale_cd_keys: Array[String] = []
	for cd_k: Variant in market_cooldown_day_by_uid.keys():
		if int(market_cooldown_day_by_uid[cd_k]) < profile.current_day:
			stale_cd_keys.append(str(cd_k))
	for sk: String in stale_cd_keys:
		market_cooldown_day_by_uid.erase(sk)
	var arrived: Array[GradingOrder] = GradingSubmissionService.process_arrivals_for_day(profile.current_day, grading_orders)

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var defs_map: Dictionary = card_db.get_cards_by_id_map() if card_db != null else {}
	var companies: Dictionary = card_db.get_all_grading_companies() if card_db != null else {}
	var new_offers: Array[Dictionary] = MarketService.generate_offers_for_listings(
		profile.current_day,
		inventory,
		active_listings,
		buyer_offers,
		defs_map,
		companies,
		_get_market_config(),
		false,
		profile.has_upgrade("wall_display_case"),
		get_price_guide_config(),
		market_cooldown_day_by_uid
	)

	daily_prospects = _build_prospects_for_day(profile.current_day)
	_prospects_day = profile.current_day
	ensure_bounties_and_auctions(true)

	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("day_advanced"):
		events.emit_signal("day_advanced", profile.current_day, profile.get_weekday_name(), arrived.size(), new_offers.size())
	if DisplayServer.get_name() != "headless":
		var audio_d: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio_d != null and audio_d.has_method("play_day_chime"):
			audio_d.play_day_chime()
	_emit_career_changed()
	_auto_save_if_enabled()
	return {
		"day": profile.current_day,
		"weekday": profile.get_weekday_name(),
		"is_weekend": profile.is_weekend(),
		"arrived_orders": arrived.size(),
		"new_offers": new_offers.size(),
	}


# =============================================================================
# Fase 4: Mercado de Compradores y Caza de Cartas Raw
# =============================================================================

func get_daily_market_trend() -> Dictionary:
	return MarketService.get_daily_trend(profile.current_day if profile != null else 1, _get_market_config())


func list_card_for_sale(uid: String, asking_price_usd: float) -> bool:
	if is_card_in_active_convention(uid):
		return false
	var ok: bool = MarketService.list_card_for_sale(inventory, active_listings, uid, asking_price_usd, profile.current_day)
	if not ok:
		return false
	profile.cards_listed_total += 1
	_emit_card_removed_from_world(uid)

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db != null:
		var defs_map: Dictionary = card_db.get_cards_by_id_map()
		var companies: Dictionary = card_db.get_all_grading_companies()
		MarketService.generate_offers_for_listings(
			profile.current_day,
			inventory,
			active_listings,
			buyer_offers,
			defs_map,
			companies,
			_get_market_config(),
			false,
			profile.has_upgrade("wall_display_case"),
			get_price_guide_config(),
			market_cooldown_day_by_uid
		)

	_emit_career_changed()
	_auto_save_if_enabled()
	return true


func unlist_card(uid: String) -> bool:
	var ok: bool = MarketService.unlist_card(inventory, active_listings, buyer_offers, uid)
	if ok:
		_emit_career_changed()
		_auto_save_if_enabled()
	return ok


func accept_buyer_offer(offer_id: String) -> Dictionary:
	var res: Dictionary = MarketService.accept_offer(
		offer_id,
		buyer_offers,
		active_listings,
		profile,
		inventory,
		_get_economy_config()
	)
	if bool(res.get("ok", false)):
		var uid: String = str(res.get("uid", ""))
		if not uid.is_empty():
			_emit_card_removed_from_world(uid)
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null:
				if bool(res.get("counterfeit_dispute", false)) and audio.has_method("play_error_buzz"):
					audio.play_error_buzz()
				elif audio.has_method("play_cash_register"):
					audio.play_cash_register()
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func reject_buyer_offer(offer_id: String) -> bool:
	for i: int in range(buyer_offers.size()):
		if str(buyer_offers[i].get("offer_id", "")) == offer_id:
			var rej_uid: String = str(buyer_offers[i].get("uid", ""))
			buyer_offers.remove_at(i)
			var cur_day: int = profile.current_day if profile != null else 1
			if not rej_uid.is_empty():
				market_cooldown_day_by_uid[rej_uid] = cur_day
				if active_listings.has(rej_uid) and active_listings[rej_uid] is Dictionary:
					var l_dict: Dictionary = active_listings[rej_uid]
					l_dict["rejected_day"] = cur_day
			_emit_career_changed()
			_auto_save_if_enabled()
			return true
	return false


func counter_buyer_offer(offer_id: String) -> Dictionary:
	var cur_day: int = profile.current_day if profile != null else 1
	var res: Dictionary = MarketService.counter_buyer_offer(offer_id, buyer_offers, active_listings, cur_day, market_cooldown_day_by_uid)
	if bool(res.get("ok", false)):
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null:
				if bool(res.get("accepted", false)) and audio.has_method("play_ui_tick"):
					audio.play_ui_tick()
				elif audio.has_method("play_error_buzz"):
					audio.play_error_buzz()
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func ensure_daily_prospects() -> Array[Dictionary]:
	var cur_day: int = profile.current_day if profile != null else 1
	if _prospects_day != cur_day or daily_prospects.is_empty():
		daily_prospects = _build_prospects_for_day(cur_day)
		_prospects_day = cur_day
	return daily_prospects


func find_prospect(prospect_id: String) -> Dictionary:
	ensure_daily_prospects()
	for p: Dictionary in daily_prospects:
		if str(p.get("prospect_id", "")) == prospect_id:
			return p
	return {}


func purchase_raw_prospect(prospect_id: String) -> Dictionary:
	ensure_daily_prospects()
	var res: Dictionary = MarketService.purchase_raw_prospect(prospect_id, daily_prospects, profile, inventory)
	if bool(res.get("ok", false)):
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null and audio.has_method("play_cash_register"):
				audio.play_cash_register()
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


# =============================================================================
# Encargos VIP y Subastas Nocturnas Relámpago
# =============================================================================

func ensure_bounties_and_auctions(force_refresh_auctions: bool = false) -> void:
	var cur_day: int = profile.current_day if profile != null else 1
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var companies: Dictionary = card_db.get_all_grading_companies() if card_db != null else {}
	var all_cards: Array[CardDefinition] = _get_all_catalog_cards()
	var vintage_cards: Array[CardDefinition] = _get_set_cards("set_vintage_1999")
	active_bounties = BountyAuctionService.ensure_bounties(cur_day, active_bounties, all_cards, companies)
	if force_refresh_auctions or _auctions_day != cur_day or daily_auctions.is_empty():
		daily_auctions = BountyAuctionService.generate_daily_auctions(cur_day, all_cards, vintage_cards, companies)
		_auctions_day = cur_day


func fulfill_vip_bounty(bounty_id: String, card_uid: String) -> Dictionary:
	ensure_bounties_and_auctions()
	if is_card_in_active_convention(card_uid):
		return {"ok": false, "payout_usd": 0.0, "rep_gained": 0, "bonus_packs": 0, "reason": "Esta carta está exhibida en tu vitrina de Convención activa."}
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var defs_map: Dictionary = card_db.get_cards_by_id_map() if card_db != null else {}
	var companies: Dictionary = card_db.get_all_grading_companies() if card_db != null else {}
	var res: Dictionary = BountyAuctionService.fulfill_bounty(
		bounty_id,
		card_uid,
		active_bounties,
		profile,
		inventory,
		defs_map,
		companies
	)
	if bool(res.get("ok", false)):
		_emit_card_removed_from_world(card_uid)
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null and audio.has_method("play_milestone_fanfare"):
				audio.play_milestone_fanfare()
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func bid_on_auction(lot_id: String) -> Dictionary:
	ensure_bounties_and_auctions()
	var res: Dictionary = BountyAuctionService.place_auction_bid(lot_id, daily_auctions, profile, inventory)
	if bool(res.get("ok", false)):
		var st: String = str(res.get("status", ""))
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null:
				if st == "won" and audio.has_method("play_cash_register"):
					audio.play_cash_register()
				elif st == "lost" and audio.has_method("play_error_buzz"):
					audio.play_error_buzz()
				elif audio.has_method("play_ui_tick"):
					audio.play_ui_tick()
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


# =============================================================================
# Fase 5: Convención de Fin de Semana (Card Show)
# =============================================================================

func start_convention(tier_id: String, showcase_uids: Array[String], allow_weekday_pass: bool = true) -> Dictionary:
	if bool(active_convention.get("active", false)):
		return {"ok": false, "session": active_convention, "reason": "Ya hay una convención en curso."}
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var defs_map: Dictionary = card_db.get_cards_by_id_map() if card_db != null else {}
	var companies: Dictionary = card_db.get_all_grading_companies() if card_db != null else {}
	var res: Dictionary = ConventionService.start_session(
		profile,
		inventory,
		tier_id,
		showcase_uids,
		defs_map,
		companies,
		_get_convention_config(),
		allow_weekday_pass
	)
	if bool(res.get("ok", false)):
		var raw_s: Variant = res.get("session", {})
		active_convention = raw_s if raw_s is Dictionary else {}
		var modern_cards: Array[CardDefinition] = _get_modern_cards()
		var vintage_cards: Array[CardDefinition] = _get_set_cards("set_vintage_1999")
		neighbor_booths = ConventionService.generate_neighbor_booths(
			profile.current_day,
			tier_id,
			modern_cards,
			vintage_cards,
			companies
		)
		next_convention_encounter()
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func get_neighbor_booths() -> Array[Dictionary]:
	return neighbor_booths


func buy_from_neighbor_booth(booth_idx: int, item_id: String, haggle_discount: bool = false) -> Dictionary:
	var res: Dictionary = ConventionService.buy_from_neighbor_booth(
		neighbor_booths,
		booth_idx,
		item_id,
		haggle_discount,
		profile,
		inventory
	)
	if bool(res.get("ok", false)):
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null:
				if bool(res.get("bought", false)) and audio.has_method("play_cash_register"):
					audio.play_cash_register()
				elif audio.has_method("play_ui_tick"):
					audio.play_ui_tick()
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func next_convention_encounter() -> Dictionary:
	if active_convention.is_empty():
		return {}
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var defs_map: Dictionary = card_db.get_cards_by_id_map() if card_db != null else {}
	var companies: Dictionary = card_db.get_all_grading_companies() if card_db != null else {}
	var set_cards: Array[CardDefinition] = _get_modern_cards()
	return ConventionService.generate_next_encounter(
		active_convention,
		inventory,
		defs_map,
		companies,
		set_cards,
		_get_market_config(),
		get_price_guide_config()
	)


## El jugador revisó el precio en el cel durante el encuentro actual de la convención.
func mark_convention_phone_checked() -> void:
	if active_convention.is_empty():
		return
	ConventionService.mark_phone_checked(active_convention)
	_emit_career_changed()


func refill_convention_showcase(add_uids: Array[String]) -> Dictionary:
	if active_convention.is_empty() or not bool(active_convention.get("active", false)):
		return {"ok": false, "added": 0, "reason": "No hay convención en curso."}
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var defs_map: Dictionary = card_db.get_cards_by_id_map() if card_db != null else {}
	var companies: Dictionary = card_db.get_all_grading_companies() if card_db != null else {}
	var res: Dictionary = ConventionService.refill_showcase(
		active_convention,
		inventory,
		add_uids,
		defs_map,
		companies,
		_get_convention_config(),
		profile != null and profile.has_upgrade("wall_display_case")
	)
	if bool(res.get("ok", false)):
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func resolve_convention_haggle(action: String) -> Dictionary:
	var res: Dictionary = ConventionService.resolve_haggle_action(active_convention, action, profile, inventory)
	if bool(res.get("sold", false)):
		_refresh_active_convention_hype()
		var rem_uid: String = str(res.get("removed_uid", ""))
		if not rem_uid.is_empty():
			_emit_card_removed_from_world(rem_uid)
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null and audio.has_method("play_cash_register"):
				audio.play_cash_register()
	_emit_career_changed()
	_auto_save_if_enabled()
	return res


func resolve_convention_walkup(action: String) -> Dictionary:
	var res: Dictionary = ConventionService.resolve_walkup_buy(active_convention, action, profile, inventory)
	if bool(res.get("bought", false)) and DisplayServer.get_name() != "headless":
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null and audio.has_method("play_cash_register"):
			audio.play_cash_register()
	_emit_career_changed()
	_auto_save_if_enabled()
	return res


func resolve_convention_trade(accept: bool) -> Dictionary:
	var res: Dictionary = ConventionService.resolve_live_trade(active_convention, accept, profile, inventory)
	if bool(res.get("traded", false)):
		_refresh_active_convention_hype()
		var rem_uid: String = str(res.get("removed_uid", ""))
		if not rem_uid.is_empty():
			_emit_card_removed_from_world(rem_uid)
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null and audio.has_method("play_cash_register"):
				audio.play_cash_register()
	_emit_career_changed()
	_auto_save_if_enabled()
	return res


func _refresh_active_convention_hype() -> void:
	if active_convention.is_empty() or not bool(active_convention.get("active", false)):
		return
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var defs_map: Dictionary = card_db.get_cards_by_id_map() if card_db != null else {}
	var companies: Dictionary = card_db.get_all_grading_companies() if card_db != null else {}
	ConventionService.recompute_session_hype(
		active_convention,
		inventory,
		defs_map,
		companies,
		_get_convention_config(),
		profile != null and profile.has_upgrade("wall_display_case")
	)


func finish_convention(advance_next_day: bool = true) -> Dictionary:
	var summary: Dictionary = ConventionService.finish_session(active_convention, profile)
	active_convention = {}
	neighbor_booths.clear()
	if advance_next_day:
		advance_day()
	else:
		_emit_career_changed()
		_auto_save_if_enabled()
	return summary


# =============================================================================
# Guardado (3 Ranuras), Carga y Consultas de Portafolio
# =============================================================================

func get_slot_summaries() -> Array[Dictionary]:
	return SaveService.list_slot_summaries(_get_career_config())


func switch_save_slot(slot_index: int, start_fresh: bool = false) -> bool:
	var can_persist: bool = auto_persist_enabled and DisplayServer.get_name() != "headless"
	if _auto_save_pending and can_persist and _has_restorable_session:
		save_now()
	var clamped: int = clampi(slot_index, 1, SaveService.MAX_SLOTS)
	var target_path: String = SaveService.get_slot_path(clamped)
	if start_fresh or not SaveService.has_save(target_path):
		active_slot = clamped
		_active_save_path = target_path
		reset_career(start_fresh)
		if can_persist:
			_has_restorable_session = true
			save_now()
			SaveService.save_active_slot(active_slot)
		return true
	var prev_slot: int = active_slot
	var prev_path: String = _active_save_path
	active_slot = clamped
	_active_save_path = target_path
	if not load_from_path(target_path):
		active_slot = prev_slot
		_active_save_path = prev_path
		return false
	if can_persist:
		SaveService.save_active_slot(active_slot)
	return true


## Herramientas de desarrollo (capturas, demos): aísla la sesión para que nunca escriba sobre las ranuras del jugador.
func isolate_from_player_saves(scratch_path: String = "user://_dev_isolated_session.json") -> void:
	auto_persist_enabled = false
	_auto_save_pending = false
	_has_restorable_session = false
	_active_save_path = scratch_path
	SaveService.protect_player_saves = true


func delete_save_slot(slot_index: int) -> bool:
	var clamped: int = clampi(slot_index, 1, SaveService.MAX_SLOTS)
	var path: String = SaveService.get_slot_path(clamped)
	_auto_save_pending = false
	var removed: bool = SaveService.delete_save(path)
	if clamped == active_slot:
		var best_slot: int = -1
		var best_unix: int = -1
		for sum_s: Dictionary in SaveService.list_slot_summaries(_get_career_config()):
			if bool(sum_s.get("exists", false)):
				var s_unix: int = int(sum_s.get("saved_at_unix", 0))
				if s_unix > best_unix:
					best_unix = s_unix
					best_slot = int(sum_s.get("slot", 1))
		if best_slot >= 1:
			active_slot = best_slot
			_active_save_path = SaveService.get_slot_path(active_slot)
			load_from_path(_active_save_path)
		else:
			active_slot = 1
			_active_save_path = SaveService.get_slot_path(active_slot)
			reset_career(false)
		if auto_persist_enabled and DisplayServer.get_name() != "headless":
			SaveService.save_active_slot(active_slot)
	return removed


func save_now() -> bool:
	return save_to_path(_active_save_path)


func save_to_path(path: String) -> bool:
	if profile == null or inventory == null:
		return false
	_auto_save_pending = false
	_prune_old_unboxed_orders()
	var orders_arr: Array[Dictionary] = []
	for o: GradingOrder in grading_orders:
		if o != null:
			orders_arr.append(o.to_dict())
	var extra: Dictionary = {
		"order_seq": _order_seq,
		"grading_orders": orders_arr,
		"active_listings": active_listings,
		"market_cooldown_day_by_uid": market_cooldown_day_by_uid,
		"buyer_offers": buyer_offers,
		"daily_prospects": daily_prospects,
		"prospects_day": _prospects_day,
		"active_bounties": active_bounties,
		"daily_auctions": daily_auctions,
		"auctions_day": _auctions_day,
		"active_convention": active_convention,
		"neighbor_booths": neighbor_booths,
	}
	return SaveService.save_career(profile, inventory, path, extra)


func load_from_path(path: String) -> bool:
	var career_cfg: Dictionary = _get_career_config()
	var res: Dictionary = SaveService.load_career(path, career_cfg)
	if not bool(res.get("ok", false)):
		return false
	_auto_save_pending = false
	var raw_prof: Variant = res.get("profile", null)
	var raw_inv: Variant = res.get("inventory", null)
	if raw_prof is PlayerProfile:
		profile = raw_prof
	if raw_inv is InventoryService:
		inventory = raw_inv

	_clear_dynamic_career_tables()
	var raw_extra: Variant = res.get("extra_state", {})
	if raw_extra is Dictionary:
		var extra: Dictionary = raw_extra
		_order_seq = maxi(1, int(extra.get("order_seq", 1)))
		var raw_orders: Variant = extra.get("grading_orders", [])
		if raw_orders is Array:
			var arr_o: Array = raw_orders
			for item: Variant in arr_o:
				if item is Dictionary:
					grading_orders.append(GradingOrder.from_dict(item as Dictionary))
		var raw_list: Variant = extra.get("active_listings", {})
		if raw_list is Dictionary:
			active_listings = (raw_list as Dictionary).duplicate(true)
		var raw_cd: Variant = extra.get("market_cooldown_day_by_uid", {})
		if raw_cd is Dictionary:
			market_cooldown_day_by_uid = (raw_cd as Dictionary).duplicate(true)
		var raw_off: Variant = extra.get("buyer_offers", [])
		if raw_off is Array:
			var arr_off: Array = raw_off
			for item_o: Variant in arr_off:
				if item_o is Dictionary:
					buyer_offers.append((item_o as Dictionary).duplicate(true))
		var raw_pr: Variant = extra.get("daily_prospects", [])
		if raw_pr is Array:
			var arr_pr: Array = raw_pr
			for item_p: Variant in arr_pr:
				if item_p is Dictionary:
					daily_prospects.append((item_p as Dictionary).duplicate(true))
		_prospects_day = int(extra.get("prospects_day", 0))
		var raw_bn: Variant = extra.get("active_bounties", [])
		if raw_bn is Array:
			for item_b: Variant in (raw_bn as Array):
				if item_b is Dictionary:
					active_bounties.append((item_b as Dictionary).duplicate(true))
		var raw_au: Variant = extra.get("daily_auctions", [])
		if raw_au is Array:
			for item_a: Variant in (raw_au as Array):
				if item_a is Dictionary:
					daily_auctions.append((item_a as Dictionary).duplicate(true))
		_auctions_day = int(extra.get("auctions_day", 0))
		var raw_conv: Variant = extra.get("active_convention", {})
		if raw_conv is Dictionary and bool((raw_conv as Dictionary).get("active", false)):
			active_convention = (raw_conv as Dictionary).duplicate(true)
		var raw_nb: Variant = extra.get("neighbor_booths", [])
		if raw_nb is Array:
			for item_nb: Variant in (raw_nb as Array):
				if item_nb is Dictionary:
					neighbor_booths.append((item_nb as Dictionary).duplicate(true))

	ensure_daily_prospects()
	ensure_bounties_and_auctions()
	_has_restorable_session = true
	_emit_career_changed()
	return true


func reset_career(delete_disk_save: bool = false) -> void:
	_auto_save_pending = false
	var career_cfg: Dictionary = _get_career_config()
	profile = PlayerProfile.create_default(career_cfg)
	inventory.clear()
	_clear_dynamic_career_tables()
	_has_restorable_session = false
	if delete_disk_save:
		SaveService.delete_save(_active_save_path)
	ensure_daily_prospects()
	ensure_bounties_and_auctions()
	_emit_career_changed()


func get_portfolio_stats() -> Dictionary:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return {
			"total_cards": inventory.get_total_count(),
			"raw_count": 0,
			"slab_count": 0,
			"playmat_count": 0,
			"shelf_count": 0,
			"binder_count": 0,
			"vault_count": 0,
			"total_value_usd": 0.0,
			"slabs_value_usd": 0.0,
			"raw_value_usd": 0.0,
		}
	var defs_map: Dictionary = card_db.get_cards_by_id_map()
	var companies: Dictionary = card_db.get_all_grading_companies()
	return inventory.compute_portfolio_stats(defs_map, companies, "PCA")


func get_set_dex_progress(set_id: String = "set_01_origins") -> Dictionary:
	if profile == null:
		return {
			"discovered_species": 0,
			"total_species": 0,
			"discovered_variants": 0,
			"total_variants": 0,
			"completion_pct": 0.0,
		}
	return profile.get_set_dex_progress(_get_set_cards(set_id))


func query_collection(filter_opts: Dictionary) -> Array[InventoryEntry]:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return inventory.get_all_entries()
	var defs_map: Dictionary = card_db.get_cards_by_id_map()
	var companies: Dictionary = card_db.get_all_grading_companies()
	return inventory.query_collection(filter_opts, defs_map, companies, "PCA")


func estimate_entry_value(entry: InventoryEntry) -> float:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return 0.0
	var defs_map: Dictionary = card_db.get_cards_by_id_map()
	var companies: Dictionary = card_db.get_all_grading_companies()
	return inventory.estimate_entry_value(entry, defs_map, companies, "PCA")


func get_milestones_status() -> Array[Dictionary]:
	return MilestoneService.evaluate_milestones(
		profile,
		inventory,
		_get_set_cards("set_01_origins"),
		_get_milestones_config(),
		_get_all_sets_cards_map()
	)


func get_claimable_milestones_count() -> int:
	var cnt: int = 0
	for m: Dictionary in get_milestones_status():
		if bool(m.get("can_claim", false)):
			cnt += 1
	return cnt


func get_next_pinned_milestone() -> Dictionary:
	var all_m: Array[Dictionary] = get_milestones_status()
	for m: Dictionary in all_m:
		if bool(m.get("can_claim", false)):
			return m
	# Primer día guiado: las metas tutorial se fijan en orden hasta reclamarlas todas.
	for m: Dictionary in all_m:
		if bool(m.get("is_tutorial", false)) and not bool(m.get("is_claimed", false)):
			return m
	var best: Dictionary = {}
	var best_ratio: float = -1.0
	for m: Dictionary in all_m:
		if bool(m.get("is_claimed", false)):
			continue
		var r: float = float(m.get("progress_ratio", 0.0))
		if r > best_ratio:
			best_ratio = r
			best = m
	return best


func get_variant_copy_counts() -> Dictionary:
	if inventory == null:
		return {}
	return inventory.get_variant_copy_counts()


func count_variant_copies(definition_id: String, finish: String) -> int:
	if inventory == null:
		return 0
	return inventory.count_variant_copies(definition_id, finish)


func preview_duplicate_bulk(max_unit_value_usd: float = 8.0, only_uids: Array[String] = []) -> Dictionary:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null or inventory == null or profile == null:
		return {"count": 0, "sellable_uids": [], "raw_total_usd": 0.0, "payout_usd": 0.0, "payout_rate": 0.82}
	var defs_map: Dictionary = card_db.get_cards_by_id_map()
	var companies: Dictionary = card_db.get_all_grading_companies()
	var rate: float = 0.87 if profile.has_upgrade("wall_display_case") else 0.82
	var filtered_uids: Array[String] = only_uids
	if not active_convention.is_empty() and bool(active_convention.get("active", false)):
		var allowed: Array[String] = []
		if only_uids.is_empty():
			for e: InventoryEntry in inventory.get_all_entries():
				if e != null and not is_card_in_active_convention(e.get_uid()):
					allowed.append(e.get_uid())
		else:
			for u: String in only_uids:
				if not is_card_in_active_convention(u):
					allowed.append(u)
		if allowed.is_empty():
			return {"count": 0, "sellable_uids": [], "raw_total_usd": 0.0, "payout_usd": 0.0, "payout_rate": rate}
		filtered_uids = allowed
	return inventory.preview_duplicate_bulk_sale(defs_map, companies, max_unit_value_usd, rate, filtered_uids, "PCA")


func sell_duplicate_bulk(max_unit_value_usd: float = 8.0, only_uids: Array[String] = []) -> Dictionary:
	var prev: Dictionary = preview_duplicate_bulk(max_unit_value_usd, only_uids)
	var raw_uids: Variant = prev.get("sellable_uids", [])
	var uids: Array[String] = []
	if raw_uids is Array:
		for u_v: Variant in (raw_uids as Array):
			uids.append(str(u_v))
	if uids.is_empty():
		return {
			"ok": false,
			"count": 0,
			"payout_usd": 0.0,
			"sold_uids": [],
			"reason": "Sin copias repetidas elegibles (se conserva siempre 1 copia para tu Set Dex).",
		}

	var payout: float = float(prev.get("payout_usd", 0.0))
	inventory.remove_cards_batch(uids)
	for uid: String in uids:
		_emit_card_removed_from_world(uid)

	profile.add_cash(payout, "bulk_dupes_sale", "Liquidación Bulk (%d repes)" % uids.size())
	profile.cards_sold_total += uids.size()
	if DisplayServer.get_name() != "headless":
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null and audio.has_method("play_cash_register"):
			audio.play_cash_register()
	_emit_career_changed()
	_auto_save_if_enabled()
	return {
		"ok": true,
		"count": uids.size(),
		"payout_usd": payout,
		"sold_uids": uids,
		"reason": "¡Vendidas %d repetidas en lote por +$%.2f!" % [uids.size(), payout],
	}


func quick_sell_card_direct(uid: String) -> Dictionary:
	if inventory == null or profile == null or uid.is_empty():
		return {"ok": false, "payout_usd": 0.0, "reason": "Carta inválida."}
	var entry: InventoryEntry = inventory.get_entry(uid)
	if entry == null or entry.card == null:
		return {"ok": false, "payout_usd": 0.0, "reason": "Carta no encontrada en tu colección."}
	if entry.location == InventoryEntry.LOC_IN_GRADING:
		return {"ok": false, "payout_usd": 0.0, "reason": "No puedes vender una carta en tránsito de gradeo."}
	if entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		return {"ok": false, "payout_usd": 0.0, "reason": "Retira la publicación del mercado primero."}
	if is_card_in_active_convention(uid):
		return {"ok": false, "payout_usd": 0.0, "reason": "Esta carta está en tu vitrina de Convención activa."}
	if entry.is_favorite:
		return {"ok": false, "payout_usd": 0.0, "reason": "Carta protegida (★ Favorita): quita la estrella antes de venderla."}
	if entry.card.condition != null and not entry.card.condition.is_authentic():
		return {"ok": false, "payout_usd": 0.0, "reason": "Mayorista rechazó la carta tras revisión UV (no auténtica)."}

	var val_usd: float = estimate_entry_value(entry)
	if val_usd <= 0.0:
		return {"ok": false, "payout_usd": 0.0, "reason": "Carta sin valor comercial directo."}

	var rate: float = 0.87 if profile.has_upgrade("wall_display_case") else 0.82
	var payout: float = snappedf(maxf(0.05, val_usd * rate), 0.01)
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var cdef: CardDefinition = card_db.get_card_def(entry.card.definition_id) as CardDefinition if card_db != null else null
	var cname: String = cdef.name if cdef != null else entry.card.definition_id

	inventory.remove_card(uid)
	_emit_card_removed_from_world(uid)
	profile.add_cash(payout, "quick_bulk_sale", "Venta Directa: %s" % cname)
	profile.cards_sold_total += 1
	if DisplayServer.get_name() != "headless":
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null and audio.has_method("play_cash_register"):
			audio.play_cash_register()
	_emit_career_changed()
	_auto_save_if_enabled()
	return {
		"ok": true,
		"uid": uid,
		"payout_usd": payout,
		"reason": "Venta directa de %s por +$%.2f (%d%% mayorista)." % [cname, payout, roundi(rate * 100.0)],
	}


func auto_sleeve_hits(min_value_usd: float = 4.0, only_playmat: bool = false) -> Dictionary:
	if inventory == null or profile == null:
		return {"ok": false, "count": 0, "sleeved_uids": [], "reason": "Estado inválido."}
	var entries: Array[InventoryEntry] = (
		inventory.get_entries_in_location(InventoryEntry.LOC_PLAYMAT)
		if only_playmat else
		inventory.get_all_entries()
	)
	var sleeved_uids: Array[String] = []
	var out_of_stock: bool = false
	for e: InventoryEntry in entries:
		if e == null or e.card == null:
			continue
		if not only_playmat and e.location != InventoryEntry.LOC_PLAYMAT and e.location != InventoryEntry.LOC_BINDER:
			continue
		if e.card.is_graded or e.card.protection != "raw":
			continue
		var val_usd: float = estimate_entry_value(e)
		if val_usd < min_value_usd:
			continue
		var res: Dictionary = EconomyService.try_apply_protection(profile, e.card, "sleeved", should_enforce_costs())
		if bool(res.get("ok", false)):
			sleeved_uids.append(e.get_uid())
		else:
			out_of_stock = true
			break
	if not sleeved_uids.is_empty():
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null and audio.has_method("play_sleeve_slide"):
				audio.play_sleeve_slide(false)
		_emit_career_changed()
		_auto_save_if_enabled()
		var msg: String = "¡%d hit(s) enfundado(s) automáticamente!" % sleeved_uids.size()
		if out_of_stock:
			msg += " (Sin más fundas en stock)"
		return {"ok": true, "count": sleeved_uids.size(), "sleeved_uids": sleeved_uids, "reason": msg}
	var err_msg: String = "Sin Penny Sleeves en stock." if out_of_stock else "No hay hits Raw (>= $%.0f) sin funda." % min_value_usd
	return {"ok": false, "count": 0, "sleeved_uids": [], "reason": err_msg}


func claim_milestone(milestone_id: String) -> Dictionary:
	var res: Dictionary = MilestoneService.claim_milestone(
		milestone_id,
		profile,
		inventory,
		_get_set_cards("set_01_origins"),
		_get_milestones_config(),
		_get_all_sets_cards_map()
	)
	if bool(res.get("ok", false)):
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null and audio.has_method("play_milestone_fanfare"):
				audio.play_milestone_fanfare()
		_emit_career_changed()
		_auto_save_if_enabled()
	return res


func get_net_worth_breakdown() -> Dictionary:
	var stats: Dictionary = get_portfolio_stats()
	var cash: float = profile.cash_usd if profile != null else 0.0
	var slabs_val: float = float(stats.get("slabs_value_usd", 0.0))
	var raw_val: float = float(stats.get("raw_value_usd", 0.0))
	return {
		"cash_usd": snappedf(cash, 0.01),
		"slabs_value_usd": snappedf(slabs_val, 0.01),
		"raw_value_usd": snappedf(raw_val, 0.01),
		"net_worth_usd": snappedf(cash + slabs_val + raw_val, 0.01),
	}


func _get_milestones_config() -> Dictionary:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db != null and card_db.has_method("get_milestones_config"):
		var raw_cfg: Variant = card_db.get_milestones_config()
		if raw_cfg is Dictionary:
			return raw_cfg
	return {}


func _build_prospects_for_day(day: int) -> Array[Dictionary]:
	return MarketService.generate_daily_raw_prospects(day, _get_modern_cards(), _get_market_config())


func _get_modern_cards() -> Array[CardDefinition]:
	var result: Array[CardDefinition] = []
	for sid: String in ["set_01_origins", "set_02_abyss"]:
		for cdef: CardDefinition in _get_set_cards(sid):
			result.append(cdef)
	return result


func _get_all_catalog_cards() -> Array[CardDefinition]:
	var result: Array[CardDefinition] = []
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return result
	var defs_map: Dictionary = card_db.get_cards_by_id_map()
	for key_var: Variant in defs_map.keys():
		var val: Variant = defs_map[key_var]
		if val is CardDefinition:
			result.append(val)
	return result


func _get_upgrades_config() -> Dictionary:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db != null and card_db.has_method("get_upgrades_config"):
		var raw_cfg: Variant = card_db.get_upgrades_config()
		if raw_cfg is Dictionary:
			return raw_cfg
	return {}


## set_id -> cartas, para metas de Set Dex de cualquier expansión.
func _get_all_sets_cards_map() -> Dictionary:
	var out: Dictionary = {}
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return out
	for sid: String in card_db.get_set_ids():
		out[sid] = _get_set_cards(sid)
	return out


func _get_set_cards(set_id: String) -> Array[CardDefinition]:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var result: Array[CardDefinition] = []
	if card_db == null:
		return result
	var raw_cards: Variant = card_db.get_all_set_cards(set_id)
	if raw_cards is Array:
		var arr: Array = raw_cards
		for item: Variant in arr:
			if item is CardDefinition:
				result.append(item)
	return result


func _clear_dynamic_career_tables() -> void:
	grading_orders.clear()
	active_listings.clear()
	market_cooldown_day_by_uid.clear()
	buyer_offers.clear()
	daily_prospects.clear()
	active_convention.clear()
	active_bounties.clear()
	daily_auctions.clear()
	neighbor_booths.clear()
	_order_seq = 1
	_prospects_day = 0
	_auctions_day = 0


func _get_career_config() -> Dictionary:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db != null and card_db.has_method("get_career_config"):
		var raw_cfg: Variant = card_db.get_career_config()
		if raw_cfg is Dictionary:
			return raw_cfg
	return {}


func _get_economy_config() -> Dictionary:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db != null and card_db.has_method("get_economy_config"):
		var raw_cfg: Variant = card_db.get_economy_config()
		if raw_cfg is Dictionary:
			return raw_cfg
	return {}


func _get_market_config() -> Dictionary:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db != null and card_db.has_method("get_market_config"):
		var raw_cfg: Variant = card_db.get_market_config()
		if raw_cfg is Dictionary:
			return raw_cfg
	return {}


func _get_convention_config() -> Dictionary:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db != null and card_db.has_method("get_convention_config"):
		var raw_cfg: Variant = card_db.get_convention_config()
		if raw_cfg is Dictionary:
			return raw_cfg
	return {}


# ---------------------------------------------------------------------------
# Coleqtr (app de precios en el cel)
# ---------------------------------------------------------------------------

func get_price_guide_config() -> Dictionary:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db != null and card_db.has_method("get_price_guide_config"):
		var raw_cfg: Variant = card_db.get_price_guide_config()
		if raw_cfg is Dictionary:
			return raw_cfg
	return {}


func get_price_app_name() -> String:
	return str(get_price_guide_config().get("app_name", "Coleqtr"))


## Cotización completa de la app para una carta (no la registra en el portafolio).
func quote_card(card: CardInstance) -> Dictionary:
	if card == null:
		return {}
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return {}
	var cdef: CardDefinition = card_db.get_card_def(card.definition_id) as CardDefinition
	var companies: Dictionary = card_db.get_all_grading_companies()
	var day: int = profile.current_day if profile != null else 1
	return PriceGuideService.quote(card, cdef, companies, day, get_price_guide_config(), _get_market_config())


## Cotización ligera del día (sin historial 30d ni comps), ideal para tooltips y telemetría.
func quote_card_spot(card: CardInstance) -> Dictionary:
	if card == null:
		return {}
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return {}
	var cdef: CardDefinition = card_db.get_card_def(card.definition_id) as CardDefinition
	var companies: Dictionary = card_db.get_all_grading_companies()
	var day: int = profile.current_day if profile != null else 1
	return PriceGuideService.quote_spot(card, cdef, companies, day, get_price_guide_config(), _get_market_config())


## Escanea con el cel: devuelve la cotización y añade la variante al portafolio de la app.
func scan_card_price(card: CardInstance) -> Dictionary:
	var q: Dictionary = quote_card(card)
	if q.is_empty() or profile == null:
		return q
	var key: String = str(q.get("variant_key", ""))
	var first_time: bool = profile.record_price_scan(key)
	var prev_checks: int = profile.price_checks_total
	profile.price_checks_total += 1
	q["first_scan"] = first_time
	var events: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
	if events != null:
		events.price_scanned.emit(key, q)
	if first_time or prev_checks == 0:
		_emit_career_changed()
		_auto_save_if_enabled()
	return q


func is_card_price_known(card: CardInstance) -> bool:
	return card != null and profile != null and profile.has_price_scan(PriceGuideService.variant_key(card))


## Precio de la app hoy si la variante ya está en el portafolio; -1.0 si nunca se escaneó.
func get_known_app_price(card: CardInstance) -> float:
	if not is_card_price_known(card):
		return -1.0
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return -1.0
	var cdef: CardDefinition = card_db.get_card_def(card.definition_id) as CardDefinition
	if cdef == null:
		return -1.0
	var companies: Dictionary = card_db.get_all_grading_companies()
	var day: int = profile.current_day if profile != null else 1
	var q: Dictionary = PriceGuideService.quote_spot(card, cdef, companies, day, get_price_guide_config(), _get_market_config())
	return float(q.get("market_usd", -1.0))


## Resumen del portafolio de la app: solo cuenta lo que el jugador ha escaneado.
func get_price_portfolio() -> Dictionary:
	var total_today: float = 0.0
	var total_yesterday: float = 0.0
	var scanned: int = 0
	var items: Array[Dictionary] = []
	var all_entries: Array[InventoryEntry] = inventory.get_all_entries() if inventory != null else []
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var companies: Dictionary = card_db.get_all_grading_companies() if card_db != null else {}
	var price_cfg: Dictionary = get_price_guide_config()
	var mkt_cfg: Dictionary = _get_market_config()
	var day: int = profile.current_day if profile != null else 1
	for e: InventoryEntry in all_entries:
		if e == null or e.card == null or not is_card_price_known(e.card):
			continue
		var cdef: CardDefinition = card_db.get_card_def(e.card.definition_id) as CardDefinition if card_db != null else null
		if cdef == null:
			continue
		var q: Dictionary = PriceGuideService.quote_portfolio_row(e.card, cdef, companies, day, price_cfg, mkt_cfg)
		var today_v: float = float(q.get("market_usd", 0.0))
		var prev_v: float = float(q.get("prev_usd", today_v))
		total_today += today_v
		total_yesterday += prev_v
		scanned += 1
		items.append({
			"uid": e.get_uid(),
			"name": str(q.get("name", "")),
			"grade_tag": str(q.get("grade_tag", "RAW")),
			"finish": str(q.get("finish", "")),
			"rarity": str(q.get("rarity", "")),
			"market_usd": today_v,
			"change_7d_pct": float(q.get("change_7d_pct", 0.0)),
		})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["market_usd"]) > float(b["market_usd"]))
	return {
		"app_name": str(price_cfg.get("app_name", "Coleqtr")),
		"scanned_count": scanned,
		"total_count": all_entries.size(),
		"total_usd": snappedf(total_today, 0.01),
		"change_1d_usd": snappedf(total_today - total_yesterday, 0.01),
		"items": items,
	}


## Mayores movimientos de 7 días entre todas las cartas Raw de los sets (pestaña Tendencias).
func get_price_movers(limit: int = 5) -> Dictionary:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return {"up": [], "down": []}
	var price_cfg: Dictionary = get_price_guide_config()
	var mkt_cfg: Dictionary = _get_market_config()
	var day: int = profile.current_day if profile != null else 1
	var rows: Array[Dictionary] = []
	for sid: String in card_db.get_set_ids():
		for cdef: CardDefinition in card_db.get_all_set_cards(sid):
			for fin: String in cdef.supported_finishes:
				var base: float = cdef.get_base_price(fin)
				if base <= 0.0:
					continue
				var now_i: float = PriceGuideService.market_index(cdef, fin, day, price_cfg, mkt_cfg)
				var ago_i: float = PriceGuideService.market_index(cdef, fin, day - 7, price_cfg, mkt_cfg)
				rows.append({
					"name": cdef.name,
					"finish": fin,
					"rarity": cdef.rarity,
					"market_usd": snappedf(base * now_i, 0.01),
					"change_7d_pct": snappedf((now_i / maxf(ago_i, 0.001) - 1.0) * 100.0, 0.1),
				})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["change_7d_pct"]) > float(b["change_7d_pct"]))
	var up: Array[Dictionary] = []
	var down: Array[Dictionary] = []
	for i: int in range(mini(limit, rows.size())):
		up.append(rows[i])
	for i: int in range(mini(limit, rows.size())):
		down.append(rows[rows.size() - 1 - i])
	return {"up": up, "down": down, "trend": get_daily_market_trend()}


func _prune_old_unboxed_orders(max_unboxed: int = 20) -> void:
	var unboxed_indices: Array[int] = []
	for i: int in range(grading_orders.size()):
		var o: GradingOrder = grading_orders[i]
		if o != null and o.status == GradingOrder.STATUS_UNBOXED:
			unboxed_indices.append(i)
	var excess: int = unboxed_indices.size() - max_unboxed
	if excess <= 0:
		return
	for k: int in range(excess - 1, -1, -1):
		grading_orders.remove_at(unboxed_indices[k])


func _auto_save_if_enabled() -> void:
	if auto_persist_enabled and DisplayServer.get_name() != "headless":
		if not _auto_save_pending:
			_auto_save_pending = true
			call_deferred("_flush_deferred_auto_save")


func _flush_deferred_auto_save() -> void:
	if not _auto_save_pending:
		return
	_auto_save_pending = false
	if auto_persist_enabled and DisplayServer.get_name() != "headless":
		save_now()


func _emit_career_changed() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("career_state_changed"):
		events.emit_signal("career_state_changed")


func _emit_card_removed_from_world(uid: String) -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("card_removed_from_world_requested"):
		events.emit_signal("card_removed_from_world_requested", uid)
