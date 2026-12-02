extends SceneTree
## Simulación de balance headless: juega N días con varias estrategias y mide cómo evoluciona el dinero.
## Uso:
##   Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://tools/balance_sim.gd -- <dias> <semillas> <salida.csv>
## No escribe partidas: aísla CareerData de las ranuras del jugador antes de tocar nada.
##
## Estrategias:
##   idle       No hace nada con sus 5 sobres iniciales salvo abrirlos y guardarlos (línea base).
##   ripper     Gasta todo en sobres, vende repetidas en lote y el resto a la tienda mayorista.
##   blind      Abre sobres, publica en línea, va a convenciones y acepta/compra sin revisar el cel.
##   dealer     Usa el cel y la lupa: gradea gemas, publica a precio de app, regatea y compra con margen.

const STRATEGIES: Array[String] = ["idle", "ripper", "blind", "dealer"]
const RESERVE_USD: float = 25.0

var _career: CareerManager = null
var _card_db: Node = null
var _days: int = 45
var _seeds: int = 6
var _csv_path: String = "user://balance_sim.csv"
var _pack_seq: int = 0
var _stats: Dictionary = {}
var _run_start_ms: int = 0


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_days = maxi(7, int(args[0]))
	if args.size() > 1:
		_seeds = maxi(1, int(args[1]))
	if args.size() > 2:
		_csv_path = args[2]

	_career = root.get_node_or_null("CareerData") as CareerManager
	_card_db = root.get_node_or_null("CardDatabase")
	if _career == null or _card_db == null:
		push_error("balance_sim: autoloads no disponibles")
		quit(1)
		return
	_career.isolate_from_player_saves()
	_career.enforce_costs_in_headless = true

	var csv: PackedStringArray = PackedStringArray(["strategy,seed,day,cash_usd,collection_usd,net_worth_usd,cards,packs_opened,sold,conventions,rep"])
	var finals: Dictionary = {}
	for strat: String in STRATEGIES:
		finals[strat] = []
		for s: int in range(_seeds):
			var res: Dictionary = _run(strat, s, csv)
			(finals[strat] as Array).append(res)

	var f: FileAccess = FileAccess.open(_csv_path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(csv) + "\n")
		f.close()

	_print_report(finals)
	_print_pack_ev()
	_career.reset_career(false)
	quit(0)


# ---------------------------------------------------------------------------
# Una partida
# ---------------------------------------------------------------------------

func _run(strat: String, seed_idx: int, csv: PackedStringArray) -> Dictionary:
	_run_start_ms = Time.get_ticks_msec()
	_career.reset_career(false)
	_career.ensure_daily_prospects()
	_pack_seq = 100000 * (seed_idx + 1)
	var st: Dictionary = {
		"walkup_paid": 0.0, "walkup_true": 0.0, "walkups": 0,
		"booth_sales": 0.0, "booth_sales_app": 0.0, "booth_sold": 0,
		"grading_fees": 0.0, "graded": 0, "online_sales": 0.0, "wholesale": 0.0,
		"packs_bought_usd": 0.0, "min_cash": 9999999.0,
	}
	_stats = st

	# Día 1 para todos: abrir los 5 sobres iniciales
	_open_all_packs()

	for day: int in range(1, _days + 1):
		match strat:
			"ripper":
				_day_ripper()
			"blind":
				_day_blind()
			"dealer":
				_day_dealer()
			_:
				pass

		var nw: Dictionary = _net_worth()
		st["min_cash"] = minf(float(st["min_cash"]), _career.profile.cash_usd)
		csv.append("%s,%d,%d,%.2f,%.2f,%.2f,%d,%d,%d,%d,%d" % [
			strat, seed_idx, _career.profile.current_day,
			_career.profile.cash_usd, float(nw["collection"]), float(nw["total"]),
			_career.inventory.get_total_count(), _career.profile.packs_opened_total,
			_career.profile.cards_sold_total, _career.profile.conventions_completed, _career.profile.reputation_points,
		])
		if day < _days:
			_career.advance_day()

	var final_nw: Dictionary = _net_worth()
	print("  [%s seed %d] %d ms · cartas %d · sobres %d" % [strat, seed_idx, Time.get_ticks_msec() - _run_start_ms, _career.inventory.get_total_count(), _career.profile.packs_opened_total])
	var out: Dictionary = st.duplicate()
	out["cash"] = _career.profile.cash_usd
	out["net_worth"] = float(final_nw["total"])
	out["collection"] = float(final_nw["collection"])
	out["packs_opened"] = _career.profile.packs_opened_total
	out["conventions"] = _career.profile.conventions_completed
	out["rep"] = _career.profile.reputation_points
	return out


## Patrimonio = efectivo + lo que realmente vale la colección hoy (valor real por condición × índice del día).
func _net_worth() -> Dictionary:
	var coll: float = 0.0
	var price_cfg: Dictionary = _career.get_price_guide_config()
	var mkt_cfg: Dictionary = _career.call("_get_market_config")
	var day: int = _career.profile.current_day
	for e: InventoryEntry in _career.inventory.get_all_entries():
		if e == null or e.card == null:
			continue
		var cdef: CardDefinition = _card_db.call("get_card_def", e.card.definition_id) as CardDefinition
		coll += _career.estimate_entry_value(e) * PriceGuideService.market_index(cdef, e.card.finish, day, price_cfg, mkt_cfg)
	return {"collection": snappedf(coll, 0.01), "total": snappedf(coll + _career.profile.cash_usd, 0.01)}


# ---------------------------------------------------------------------------
# Estrategias
# ---------------------------------------------------------------------------

func _day_ripper() -> void:
	_buy_packs_with_spare_cash(RESERVE_USD)
	_open_all_packs()
	_career.sell_duplicate_bulk(8.0)
	# Lo demás a la tienda mayorista (82%), excepto una copia de cada variante
	var keep: Dictionary = {}
	for e: InventoryEntry in _career.inventory.get_all_entries():
		if e == null or e.card == null or e.card.is_graded:
			continue
		var key: String = "%s|%s" % [e.card.definition_id, e.card.finish]
		if keep.has(key):
			var r: Dictionary = _career.quick_sell_card_direct(e.get_uid())
			_stats["wholesale"] = float(_stats["wholesale"]) + float(r.get("payout_usd", 0.0))
		else:
			keep[key] = true
	_accept_all_offers(0.0)


func _day_blind() -> void:
	_buy_packs_with_spare_cash(80.0)
	_open_all_packs()
	_career.sell_duplicate_bulk(8.0)
	# Publica sus 3 mejores Raw al valor que cree (sin cel: precio base del set) y acepta todo
	var listed: int = _career.active_listings.size()
	for e: InventoryEntry in _career.query_collection({"tab": "raw", "sort_by": "value_desc"}):
		if listed >= 3:
			break
		if e.location == InventoryEntry.LOC_LISTED_FOR_SALE or e.location == InventoryEntry.LOC_IN_GRADING:
			continue
		var cdef: CardDefinition = _card_db.call("get_card_def", e.card.definition_id) as CardDefinition
		_career.list_card_for_sale(e.get_uid(), maxf(1.0, cdef.get_base_price(e.card.finish)))
		listed += 1
	_accept_all_offers(0.0)
	if _career.profile.is_weekend() and _career.profile.current_day % 7 == 6:
		_run_convention(false)


func _day_dealer() -> void:
	_unbox_ready()
	_buy_packs_with_spare_cash(120.0)
	_hunt_raw_prospects()
	_open_all_packs()
	_career.sell_duplicate_bulk(4.0)
	if _career.profile.toploaders < 4 and _career.profile.cash_usd > 60.0:
		_career.purchase_shop_item("toploaders_10")

	# Gradear Raw cuyo valor gradeado esperado supera con holgura la tarifa
	var to_grade: Array[String] = []
	for e: InventoryEntry in _career.query_collection({"tab": "raw", "sort_by": "value_desc"}):
		if to_grade.size() >= 5:
			break
		if e.location == InventoryEntry.LOC_LISTED_FOR_SALE or e.location == InventoryEntry.LOC_IN_GRADING:
			continue
		var cfg: Dictionary = _card_db.call("get_grading_config", "PCA")
		var report: Dictionary = GradingService.evaluate_condition(e.card.condition, cfg)
		var est_grade: int = int(report.get("grade", 0))
		var q: Dictionary = _career.scan_card_price(e.card)
		var graded_v: Variant = q.get("graded", [])
		var p10: float = 0.0
		var p9: float = 0.0
		if graded_v is Array:
			for g: Variant in (graded_v as Array):
				if g is Dictionary and str((g as Dictionary).get("label", "")) == "PCA 10":
					p10 = float((g as Dictionary).get("usd", 0.0))
				elif g is Dictionary and str((g as Dictionary).get("label", "")) == "PCA 9":
					p9 = float((g as Dictionary).get("usd", 0.0))
		var exp_slab: float = p10 if est_grade >= 10 else (p9 if est_grade == 9 else 0.0)
		if exp_slab - float(q.get("true_value_usd", 0.0)) > 15.0 + 15.0:
			_career.try_change_card_protection(e.card, "toploader")
			to_grade.append(e.get_uid())
	if to_grade.size() >= 1 and _career.profile.cash_usd > RESERVE_USD + 15.0 * to_grade.size():
		var sub: Dictionary = _career.submit_grading_batch(to_grade, "PCA")
		if bool(sub.get("ok", false)):
			_stats["grading_fees"] = float(_stats["grading_fees"]) + float((sub["quote"] as Dictionary).get("total_fee_usd", 0.0))
			_stats["graded"] = int(_stats["graded"]) + to_grade.size()

	# Publicar slabs y Raw valiosas a precio de app; aceptar ofertas >= 92% de la app
	var listed: int = _career.active_listings.size()
	for e: InventoryEntry in _career.query_collection({"tab": "all", "sort_by": "value_desc"}):
		if listed >= 6:
			break
		if e.location == InventoryEntry.LOC_LISTED_FOR_SALE or e.location == InventoryEntry.LOC_IN_GRADING:
			continue
		var qv: Dictionary = _career.scan_card_price(e.card)
		var app: float = float(qv.get("market_usd", 0.0)) if e.card.is_graded else float(qv.get("true_value_usd", 0.0))
		if app < 5.0:
			continue
		_career.list_card_for_sale(e.get_uid(), app)
		listed += 1
	_accept_offers_vs_app(0.92)
	if _career.profile.current_day % 7 == 6:
		_run_convention(true)



## Caza Raw del mercado: el dealer revisa con lupa/UV y solo compra si gradeada deja margen tras tarifa y comisión.
func _hunt_raw_prospects() -> void:
	var pca_cfg: Dictionary = _card_db.call("get_grading_config", "PCA")
	var econ_cfg: Dictionary = _card_db.call("get_economy_config")
	var fee_pct: float = float(econ_cfg.get("marketplace_fee_pct", 0.0))
	for pr: Dictionary in _career.ensure_daily_prospects():
		if bool(pr.get("purchased", false)):
			continue
		var inst: CardInstance = CardInstance.from_dict(pr.get("card_dict", {}) as Dictionary)
		if inst.condition != null and not inst.condition.is_authentic():
			continue
		var cdef: CardDefinition = _card_db.call("get_card_def", inst.definition_id) as CardDefinition
		var probe: CardInstance = CardInstance.from_dict(inst.to_dict())
		GradingService.apply_grade_to_card(probe, pca_cfg)
		var graded_val: float = GradingService.estimate_value_usd(probe, cdef, pca_cfg)
		var ask: float = float(pr.get("asking_price_usd", 0.0))
		var profit: float = graded_val * (1.0 - fee_pct) - 15.0 - ask
		if profit > 6.0 and _career.profile.cash_usd > ask + RESERVE_USD + 15.0:
			var r: Dictionary = _career.purchase_raw_prospect(str(pr.get("prospect_id", "")))
			if bool(r.get("ok", false)):
				_stats["hunts"] = int(_stats.get("hunts", 0)) + 1
				_stats["hunt_spent"] = float(_stats.get("hunt_spent", 0.0)) + ask

# ---------------------------------------------------------------------------
# Convención
# ---------------------------------------------------------------------------

func _run_convention(use_phone: bool) -> void:
	var uids: Array[String] = []
	for e: InventoryEntry in _career.query_collection({"tab": "all", "sort_by": "value_desc"}):
		if uids.size() >= 8:
			break
		if e.location == InventoryEntry.LOC_IN_GRADING or e.location == InventoryEntry.LOC_LISTED_FOR_SALE:
			continue
		uids.append(e.get_uid())
	if uids.is_empty():
		return
	var tier: String = "regional_expo" if (_career.profile.reputation_points >= 5 and _career.profile.cash_usd > 150.0) else "local_meetup"
	var st: Dictionary = _career.start_convention(tier, uids, false)
	if not bool(st.get("ok", false)):
		return
	var guard: int = 0
	while guard < 60:
		guard += 1
		var enc: Dictionary = _career.active_convention.get("current_encounter", {}) as Dictionary
		if enc.is_empty():
			break
		if bool(enc.get("resolved", false)):
			_career.next_convention_encounter()
			continue
		if use_phone:
			_career.mark_convention_phone_checked()
			_dealer_encounter(enc)
		else:
			_blind_encounter(enc)
	_career.finish_convention(false)


func _blind_encounter(enc: Dictionary) -> void:
	match str(enc.get("type", "")):
		"buy_haggle":
			var r: Dictionary = _career.resolve_convention_haggle("accept")
			_track_booth_sale(r, enc)
		"walkup_sell":
			var ask: float = float(enc.get("asking_price_usd", 0.0))
			if _career.profile.cash_usd >= ask + RESERVE_USD:
				_track_walkup(enc, ask, _career.resolve_convention_walkup("buy"))
			else:
				_career.resolve_convention_walkup("pass")
		_:
			_career.resolve_convention_trade(true)


func _dealer_encounter(enc: Dictionary) -> void:
	match str(enc.get("type", "")):
		"buy_haggle":
			var app: float = float(enc.get("app_price_usd", 0.0))
			var offer: float = float(enc.get("current_offer_usd", 0.0))
			var r: Dictionary = {}
			if offer >= app * 0.97:
				r = _career.resolve_convention_haggle("accept")
			else:
				r = _career.resolve_convention_haggle("counter_app")
				if not bool(r.get("turn_ended", true)):
					var cur: Dictionary = _career.active_convention.get("current_encounter", {}) as Dictionary
					var bumped: float = float(cur.get("current_offer_usd", 0.0))
					r = _career.resolve_convention_haggle("accept" if bumped >= app * 0.85 else "decline")
			_track_booth_sale(r, enc)
		"walkup_sell":
			var cd: Dictionary = enc.get("card_dict", {}) as Dictionary
			var true_v: float = float(_career.quote_card(CardInstance.from_dict(cd)).get("true_value_usd", 0.0))
			var app_w: float = float(enc.get("app_price_usd", 0.0))
			var max_pay: float = true_v * 0.75
			var chosen: float = -1.0
			for pct: float in PriceGuideService.offer_steps(_career.get_price_guide_config()):
				if app_w * pct <= max_pay:
					chosen = pct
			if chosen < 0.0 or _career.profile.cash_usd < app_w * chosen + RESERVE_USD:
				_career.resolve_convention_walkup("pass")
				return
			var r_w: Dictionary = _career.resolve_convention_walkup("offer:%.2f" % chosen)
			if bool(r_w.get("bought", false)):
				_track_walkup(enc, snappedf(app_w * chosen, 0.01), r_w)
			elif not bool(r_w.get("turn_ended", true)):
				var cur_w: Dictionary = _career.active_convention.get("current_encounter", {}) as Dictionary
				var floor_usd: float = float(cur_w.get("asking_price_usd", 0.0))
				if floor_usd <= max_pay and _career.profile.cash_usd >= floor_usd + RESERVE_USD:
					_track_walkup(cur_w, floor_usd, _career.resolve_convention_walkup("buy"))
				else:
					_career.resolve_convention_walkup("pass")
		_:
			var my_v: float = float(enc.get("my_val_usd", 0.0))
			var cd_t: Dictionary = enc.get("card_dict", {}) as Dictionary
			var their_true: float = float(_career.quote_card(CardInstance.from_dict(cd_t)).get("true_value_usd", 0.0))
			_career.resolve_convention_trade(their_true + float(enc.get("cash_topup_usd", 0.0)) >= my_v * 1.05)


func _track_booth_sale(r: Dictionary, enc: Dictionary) -> void:
	if bool(r.get("sold", false)):
		_stats["booth_sales"] = float(_stats["booth_sales"]) + float(r.get("sale_usd", 0.0))
		_stats["booth_sales_app"] = float(_stats["booth_sales_app"]) + float(enc.get("app_price_usd", 0.0))
		_stats["booth_sold"] = int(_stats["booth_sold"]) + 1


func _track_walkup(enc: Dictionary, paid: float, r: Dictionary) -> void:
	if not bool(r.get("bought", false)):
		return
	var cd: Dictionary = enc.get("card_dict", {}) as Dictionary
	var true_v: float = float(_career.quote_card(CardInstance.from_dict(cd)).get("true_value_usd", 0.0))
	_stats["walkup_paid"] = float(_stats["walkup_paid"]) + paid
	_stats["walkup_true"] = float(_stats["walkup_true"]) + true_v
	_stats["walkups"] = int(_stats["walkups"]) + 1


# ---------------------------------------------------------------------------
# Auxiliares
# ---------------------------------------------------------------------------

func _open_all_packs() -> void:
	var guard: int = 0
	while guard < 200:
		guard += 1
		var res: Dictionary = _career.try_consume_pack_for_opening()
		if not bool(res.get("ok", false)):
			return
		if not _career.should_enforce_costs() or _career.profile.sealed_packs < 0:
			return
		var set_id: String = str(res.get("set_id", "set_01_origins"))
		var set_cards: Array[CardDefinition] = _card_db.call("get_all_set_cards", set_id)
		var pack_cfg: Dictionary = _card_db.call("get_set_pack_config", set_id)
		_pack_seq += 1
		_career.register_opened_pack(PackGenerator.open_pack(set_cards, _pack_seq, pack_cfg))
		_career.stow_all_playmat_cards()


func _buy_packs_with_spare_cash(reserve: float) -> void:
	var guard: int = 0
	while guard < 50:
		guard += 1
		var spare: float = _career.profile.cash_usd - reserve
		var item: String = "bundle_6_packs" if spare >= 26.95 else ("single_pack" if spare >= 4.99 else "")
		if item.is_empty():
			return
		var r: Dictionary = _career.purchase_shop_item(item)
		if not bool(r.get("ok", false)):
			return
		_stats["packs_bought_usd"] = float(_stats["packs_bought_usd"]) + float((r["item"] as Dictionary).get("price_usd", 0.0))


func _accept_all_offers(_min_ratio: float) -> void:
	var ids: Array[String] = []
	for off: Dictionary in _career.buyer_offers:
		ids.append(str(off.get("offer_id", "")))
	for oid: String in ids:
		var r: Dictionary = _career.accept_buyer_offer(oid)
		_stats["online_sales"] = float(_stats["online_sales"]) + float(r.get("payout_usd", 0.0))


func _accept_offers_vs_app(min_ratio: float) -> void:
	var ids: Array[String] = []
	for off: Dictionary in _career.buyer_offers:
		var e: InventoryEntry = _career.inventory.get_entry(str(off.get("uid", "")))
		if e == null:
			continue
		var q: Dictionary = _career.quote_card(e.card)
		var ref: float = float(q.get("market_usd", 0.0)) if e.card.is_graded else float(q.get("true_value_usd", 0.0))
		if float(off.get("offered_usd", 0.0)) >= ref * min_ratio:
			ids.append(str(off.get("offer_id", "")))
	for oid: String in ids:
		var r: Dictionary = _career.accept_buyer_offer(oid)
		_stats["online_sales"] = float(_stats["online_sales"]) + float(r.get("payout_usd", 0.0))


func _unbox_ready() -> void:
	for o: GradingOrder in _career.get_ready_grading_orders():
		_career.unbox_grading_order(o.order_id)


# ---------------------------------------------------------------------------
# Reporte
# ---------------------------------------------------------------------------

func _print_report(finals: Dictionary) -> void:
	print("\n=== BALANCE: %d días × %d semillas (día 1 = $%.0f + 5 sobres) ===" % [_days, _seeds, 180.0])
	print("estrategia | efectivo final (prom / mín-máx) | patrimonio final (prom / mín-máx) | caja mínima | sobres | convenciones")
	for strat: String in STRATEGIES:
		var arr: Array = finals[strat]
		var cash: Array[float] = []
		var nw: Array[float] = []
		var min_c: float = 9999999.0
		var packs: float = 0.0
		var convs: float = 0.0
		for r: Variant in arr:
			var d: Dictionary = r
			cash.append(float(d["cash"]))
			nw.append(float(d["net_worth"]))
			min_c = minf(min_c, float(d["min_cash"]))
			packs += float(d["packs_opened"])
			convs += float(d["conventions"])
		print("%-7s | $%8.2f (%.0f–%.0f) | $%8.2f (%.0f–%.0f) | $%.2f | %.1f | %.1f" % [
			strat, _avg(cash), _min(cash), _max(cash), _avg(nw), _min(nw), _max(nw), min_c, packs / arr.size(), convs / arr.size(),
		])

	print("\n--- Detalle de mecánicas (promedio por partida) ---")
	for strat: String in ["blind", "dealer"]:
		var arr2: Array = finals[strat]
		var wp: float = 0.0
		var wt: float = 0.0
		var wn: float = 0.0
		var bs: float = 0.0
		var ba: float = 0.0
		var bn: float = 0.0
		var gf: float = 0.0
		var gn: float = 0.0
		var on: float = 0.0
		for r2: Variant in arr2:
			var d2: Dictionary = r2
			wp += float(d2["walkup_paid"])
			wt += float(d2["walkup_true"])
			wn += float(d2["walkups"])
			bs += float(d2["booth_sales"])
			ba += float(d2["booth_sales_app"])
			bn += float(d2["booth_sold"])
			gf += float(d2["grading_fees"])
			gn += float(d2["graded"])
			on += float(d2["online_sales"])
		var n: float = float(arr2.size())
		print("%s: caza raw %.1f compras ($%.2f)" % [strat, _sum_key(arr2, "hunts") / n, _sum_key(arr2, "hunt_spent") / n])
		print("%s: compras a visitantes %.1f (pagado $%.2f vs valor real $%.2f → margen %s$%.2f) | ventas en mesa %.1f ($%.2f, %.0f%% de la app) | gradeadas %.1f (tarifas $%.2f) | ventas online $%.2f" % [
			strat, wn / n, wp / n, wt / n, "+" if wt >= wp else "−", absf(wt - wp) / n,
			bn / n, bs / n, (bs / maxf(ba, 0.01)) * 100.0, gn / n, gf / n, on / n,
		])


## Valor esperado de un sobre (valor real del día 1) frente a su precio en tienda.
func _print_pack_ev() -> void:
	_career.reset_career(false)
	for set_id: String in ["set_01_origins", "set_02_abyss", "set_vintage_1999"]:
		var set_cards: Array[CardDefinition] = _card_db.call("get_all_set_cards", set_id)
		var pack_cfg: Dictionary = _card_db.call("get_set_pack_config", set_id)
		var vals: Array[float] = []
		for i: int in range(400):
			var total: float = 0.0
			for c: CardInstance in PackGenerator.open_pack(set_cards, 900000 + i, pack_cfg):
				total += float(_career.quote_card(c).get("true_value_usd", 0.0))
			vals.append(total)
		vals.sort()
		var price: float = _career.get_pack_unit_cost_usd(set_id)
		var above: int = 0
		for v: float in vals:
			if v >= price:
				above += 1
		print("EV sobre %s: prom $%.2f · mediana $%.2f · p90 $%.2f · precio $%.2f · %d%% de sobres valen más que su precio" % [
			set_id, _avg(vals), vals[vals.size() / 2], vals[int(vals.size() * 0.9)], price, roundi(100.0 * above / vals.size()),
		])


func _sum_key(arr: Array, key: String) -> float:
	var s: float = 0.0
	for r: Variant in arr:
		s += float((r as Dictionary).get(key, 0.0))
	return s


func _avg(a: Array[float]) -> float:
	var s: float = 0.0
	for v: float in a:
		s += v
	return s / maxf(1.0, float(a.size()))


func _min(a: Array[float]) -> float:
	var m: float = 9999999.0
	for v: float in a:
		m = minf(m, v)
	return m


func _max(a: Array[float]) -> float:
	var m: float = -9999999.0
	for v: float in a:
		m = maxf(m, v)
	return m
