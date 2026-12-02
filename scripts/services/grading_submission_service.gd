class_name GradingSubmissionService
extends RefCounted
## Servicio puro de órdenes de gradeo por lote, plazos de retorno en días y unboxing de slabs.


static func compute_batch_quote(
	card_count: int,
	company_cfg: Dictionary,
	economy_cfg: Dictionary
) -> Dictionary:
	var count: int = maxi(0, card_count)
	var unit_fee: float = float(company_cfg.get("submission_fee_usd", 15.0))
	var days: int = maxi(1, int(company_cfg.get("turnaround_days", 5)))
	var subtotal: float = snappedf(unit_fee * float(count), 0.01)
	var bulk_rate: float = float(economy_cfg.get("bulk_5_discount", 0.15))
	var discount: float = snappedf(subtotal * bulk_rate, 0.01) if count >= 5 else 0.0
	var total: float = snappedf(maxf(0.0, subtotal - discount), 0.01)
	return {
		"card_count": count,
		"unit_fee_usd": unit_fee,
		"subtotal_usd": subtotal,
		"discount_usd": discount,
		"bulk_discount_applied": count >= 5,
		"total_fee_usd": total,
		"turnaround_days": days,
	}


static func submit_batch(
	profile: PlayerProfile,
	inventory: InventoryService,
	orders: Array[GradingOrder],
	card_uids: Array[String],
	company_cfg: Dictionary,
	economy_cfg: Dictionary,
	next_seq: int = 1,
	defs_by_id: Dictionary = {}
) -> Dictionary:
	if profile == null or inventory == null or card_uids.is_empty():
		return {"ok": false, "order": null, "reason": "Selecciona al menos 1 carta sin gradear."}

	var valid_uids: Array[String] = []
	for uid: String in card_uids:
		var entry: InventoryEntry = inventory.get_entry(uid)
		if entry == null or entry.card == null:
			continue
		if entry.card.is_graded or entry.card.protection == "slabbed":
			continue
		if entry.location == InventoryEntry.LOC_IN_GRADING or entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
			continue
		if not valid_uids.has(uid):
			valid_uids.append(uid)

	if valid_uids.is_empty():
		return {"ok": false, "order": null, "reason": "Ninguna carta seleccionada es elegible para gradeo."}

	var quote: Dictionary = compute_batch_quote(valid_uids.size(), company_cfg, economy_cfg)
	var total_fee: float = float(quote.get("total_fee_usd", 0.0))
	var company_code: String = str(company_cfg.get("company_code", "PCA")).to_upper()

	if not profile.try_spend_cash(total_fee, "grading_batch", "Envío %s (%d cartas)" % [company_code, valid_uids.size()]):
		return {
			"ok": false,
			"order": null,
			"reason": "Efectivo insuficiente ($%.2f requeridos, tienes $%.2f)." % [total_fee, profile.cash_usd],
		}

	var days: int = int(quote.get("turnaround_days", 5))
	var order_id: String = "%s-%04d" % [company_code, maxi(1, next_seq)]
	var order: GradingOrder = GradingOrder.create(
		order_id,
		company_code,
		valid_uids,
		profile.current_day,
		profile.current_day + days,
		total_fee
	)

	for i: int in range(valid_uids.size()):
		var uid: String = valid_uids[i]
		var entry: InventoryEntry = inventory.get_entry(uid)
		if entry == null or entry.card == null:
			continue
		var wear_seed: int = absi(uid.hash()) ^ (profile.current_day * 997 + i * 31)
		var wear_res: Dictionary = EconomyService.apply_transit_wear_if_unprotected(
			entry.card.condition,
			entry.card.protection,
			wear_seed,
			economy_cfg
		)
		if bool(wear_res.get("damaged", false)):
			var raw_def: Variant = defs_by_id.get(entry.card.definition_id, null)
			var card_name_lbl: String = (raw_def as CardDefinition).name if raw_def is CardDefinition else entry.card.definition_id
			order.transit_incidents.append("%s: %s" % [card_name_lbl, str(wear_res.get("summary", ""))])

		entry.location = InventoryEntry.LOC_IN_GRADING
		entry.slot_index = -1

	orders.append(order)
	return {
		"ok": true,
		"order": order,
		"quote": quote,
		"reason": "Lote %s enviado a %s (%d cartas, regresa Día %d)." % [order_id, company_code, valid_uids.size(), order.due_day],
	}


static func process_arrivals_for_day(current_day: int, orders: Array[GradingOrder]) -> Array[GradingOrder]:
	var arrived: Array[GradingOrder] = []
	for order: GradingOrder in orders:
		if order == null:
			continue
		if order.status == GradingOrder.STATUS_IN_TRANSIT and current_day >= order.due_day:
			order.status = GradingOrder.STATUS_READY
			arrived.append(order)
	return arrived


static func unbox_order(
	order: GradingOrder,
	profile: PlayerProfile,
	inventory: InventoryService,
	company_cfg: Dictionary,
	defs_by_id: Dictionary
) -> Array[Dictionary]:
	var reports: Array[Dictionary] = []
	if order == null or profile == null or inventory == null:
		return reports
	if order.status != GradingOrder.STATUS_READY:
		return reports

	for uid: String in order.card_uids:
		var entry: InventoryEntry = inventory.get_entry(uid)
		if entry == null or entry.card == null:
			continue
		var card: CardInstance = entry.card
		var raw_def: Variant = defs_by_id.get(card.definition_id, null)
		var card_def: CardDefinition = raw_def if raw_def is CardDefinition else null
		var raw_val: float = card_def.get_base_price(card.finish) if card_def != null else 0.0

		var rep: Dictionary = GradingService.apply_grade_to_card(card, company_cfg)
		var rejected_auth: bool = bool(rep.get("rejected_authenticity", false))
		var est_val: float = GradingService.estimate_value_usd(card, card_def, company_cfg)
		rep["uid"] = uid
		rep["card_name"] = card_def.name if card_def != null else card.definition_id
		rep["collector_number"] = card_def.collector_number if card_def != null else ""
		rep["finish"] = card.finish
		rep["raw_value_usd"] = raw_val
		rep["estimated_value_usd"] = est_val
		reports.append(rep)

		if rejected_auth:
			entry.location = InventoryEntry.LOC_BINDER
			entry.slot_index = -1
		else:
			entry.location = InventoryEntry.LOC_SLAB_VAULT
			entry.slot_index = -1
			profile.cards_graded_total += 1
			profile.record_card_discovered(card.definition_id, card.finish)

	order.status = GradingOrder.STATUS_UNBOXED
	return reports
