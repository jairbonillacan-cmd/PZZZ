class_name PriceGuideService
extends RefCounted
## Guía de precios del mercado secundario (lo que muestra la app Coleqtr en el cel).
## Puro y determinista: el mismo día y la misma carta dan siempre el mismo precio, historial y ventas.
##
## Dos valores distintos, como en la vida real:
##   - market_usd: lo que dice la app (Raw = precio NM; gradeada = precio de esa nota). Es la referencia
##     con la que dealers y compradores negocian.
##   - true_value_usd: lo que realmente vale TU copia según su condición (una Raw jugada vale menos que NM).
##     La app no lo sabe: el jugador lo deduce con la lupa. Es lo que pagan los compradores al final.


# ---------------------------------------------------------------------------
# Índice de mercado
# ---------------------------------------------------------------------------

## Multiplicador del día para una variante (definición + acabado). ~1.0 con ondas suaves y repunte
## cuando su elemento está en tendencia ese día.
static func market_index(
	definition: CardDefinition,
	finish: String,
	day: int,
	price_cfg: Dictionary,
	market_cfg: Dictionary
) -> float:
	if definition == null:
		return 1.0
	var raw_idx: Variant = price_cfg.get("index", {})
	var icfg: Dictionary = raw_idx if raw_idx is Dictionary else {}
	var key_hash: int = absi(("%s|%s" % [definition.id, finish]).hash())
	var phase_fast: float = float(key_hash % 1000) / 1000.0 * TAU
	var phase_slow: float = float((key_hash / 1000) % 1000) / 1000.0 * TAU

	var fast_amp: float = float(icfg.get("fast_amplitude", 0.045))
	var fast_per: float = maxf(1.0, float(icfg.get("fast_period_days", 6.0)))
	var slow_amp: float = float(icfg.get("slow_amplitude", 0.06))
	var slow_per: float = maxf(1.0, float(icfg.get("slow_period_days", 23.0)))
	var jitter_amp: float = float(icfg.get("daily_jitter", 0.012))

	var t: float = float(day)
	var noise: float = fast_amp * sin(TAU * t / fast_per + phase_fast) + slow_amp * sin(TAU * t / slow_per + phase_slow)
	var jit_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	jit_rng.seed = absi(key_hash ^ (day * 7919))
	noise += jit_rng.randf_range(-jitter_amp, jitter_amp)

	var idx: float = 1.0 + noise
	var trend: Dictionary = MarketService.get_daily_trend(day, market_cfg)
	if definition.element == str(trend.get("hot_element", "")):
		idx *= float(icfg.get("hot_bump", trend.get("hot_bonus_mult", 1.12)))
	return clampf(idx, float(icfg.get("min", 0.72)), float(icfg.get("max", 1.38)))


static func is_hot_today(definition: CardDefinition, day: int, market_cfg: Dictionary) -> bool:
	if definition == null:
		return false
	var trend: Dictionary = MarketService.get_daily_trend(day, market_cfg)
	return definition.element == str(trend.get("hot_element", ""))


# ---------------------------------------------------------------------------
# Identidad de variante (clave de escaneo)
# ---------------------------------------------------------------------------

## "gpr_007|holo_foil|RAW" o "gpr_007|holo_foil|PCA 10". Lo que distingue un precio en la app.
static func variant_key(card: CardInstance) -> String:
	if card == null or card.definition_id.is_empty():
		return ""
	return "%s|%s|%s" % [card.definition_id, card.finish, grade_tag(card)]


static func grade_tag(card: CardInstance) -> String:
	if card == null or not card.is_graded:
		return "RAW"
	var co: String = card.grading_company.to_upper()
	if card.is_black_label:
		return "%s BL" % co
	var g: float = card.grade_score if card.grade_score > 0.0 else float(card.psa_grade)
	if card.is_error_certified:
		return "%s ERR %s" % [co, format_grade(g)]
	if co == "LGA" and card.score_1000 > 0:
		return "LGA %d" % card.score_1000
	if card.is_pristine:
		return "%s P%s" % [co, format_grade(g)]
	return "%s %s" % [co, format_grade(g)]


static func format_grade(g: float) -> String:
	if is_equal_approx(g, roundf(g)):
		return str(int(roundf(g)))
	return "%.1f" % g


## Cotización ligera del día (sin historial 30d ni ventas recientes). Evita trabajo extra en rutas calientes.
static func quote_spot(
	card: CardInstance,
	definition: CardDefinition,
	companies: Dictionary,
	day: int,
	price_cfg: Dictionary,
	market_cfg: Dictionary
) -> Dictionary:
	if card == null or definition == null:
		return {}
	var idx_today: float = market_index(definition, card.finish, day, price_cfg, market_cfg)
	var base_nm: float = definition.get_base_price(card.finish)
	var co_code: String = card.grading_company.to_upper() if (card.is_graded and not card.grading_company.is_empty()) else "PCA"
	var co_cfg: Dictionary = _company_cfg(companies, co_code)

	var static_true: float = GradingService.estimate_value_usd(card, definition, co_cfg)
	var static_market: float = static_true if card.is_graded else base_nm
	var market_today: float = snappedf(static_market * idx_today, 0.01)
	var true_today: float = snappedf(static_true * idx_today, 0.01)
	return {
		"variant_key": variant_key(card),
		"grade_tag": grade_tag(card),
		"name": definition.name,
		"finish": card.finish,
		"rarity": definition.rarity,
		"index": idx_today,
		"market_usd": market_today,
		"raw_nm_usd": snappedf(base_nm * idx_today, 0.01),
		"true_value_usd": true_today,
	}


## Resumen para fila de portafolio (solo calcula hoy, ayer y hace 7 días en vez de 30 días + comps).
static func quote_portfolio_row(
	card: CardInstance,
	definition: CardDefinition,
	companies: Dictionary,
	day: int,
	price_cfg: Dictionary,
	market_cfg: Dictionary
) -> Dictionary:
	if card == null or definition == null:
		return {}
	var idx_today: float = market_index(definition, card.finish, day, price_cfg, market_cfg)
	var idx_prev: float = market_index(definition, card.finish, day - 1, price_cfg, market_cfg)
	var hist_days: int = maxi(7, int(price_cfg.get("history_days", 30)))
	var back_7: int = mini(7, hist_days - 1)
	var idx_7d: float = market_index(definition, card.finish, day - back_7, price_cfg, market_cfg)

	var base_nm: float = definition.get_base_price(card.finish)
	var co_code: String = card.grading_company.to_upper() if (card.is_graded and not card.grading_company.is_empty()) else "PCA"
	var co_cfg: Dictionary = _company_cfg(companies, co_code)
	var static_true: float = GradingService.estimate_value_usd(card, definition, co_cfg)
	var static_market: float = static_true if card.is_graded else base_nm

	var today_v: float = snappedf(static_market * idx_today, 0.01)
	var prev_v: float = snappedf(static_market * idx_prev, 0.01)
	var ref_7: float = snappedf(static_market * idx_7d, 0.01)
	return {
		"name": definition.name,
		"grade_tag": grade_tag(card),
		"finish": card.finish,
		"rarity": definition.rarity,
		"market_usd": today_v,
		"prev_usd": prev_v,
		"change_7d_pct": _pct(today_v, ref_7),
	}


# ---------------------------------------------------------------------------
# Cotización completa (pantalla de carta en la app)
# ---------------------------------------------------------------------------

static func quote(
	card: CardInstance,
	definition: CardDefinition,
	companies: Dictionary,
	day: int,
	price_cfg: Dictionary,
	market_cfg: Dictionary
) -> Dictionary:
	if card == null or definition == null:
		return {}
	var idx_today: float = market_index(definition, card.finish, day, price_cfg, market_cfg)
	var base_nm: float = definition.get_base_price(card.finish)
	var co_code: String = card.grading_company.to_upper() if (card.is_graded and not card.grading_company.is_empty()) else "PCA"
	var co_cfg: Dictionary = _company_cfg(companies, co_code)

	var static_true: float = GradingService.estimate_value_usd(card, definition, co_cfg)
	var static_market: float = static_true if card.is_graded else base_nm
	var market_today: float = snappedf(static_market * idx_today, 0.01)
	var true_today: float = snappedf(static_true * idx_today, 0.01)

	var hist_days: int = maxi(7, int(price_cfg.get("history_days", 30)))
	var history: Array[float] = []
	for d: int in range(day - hist_days + 1, day + 1):
		history.append(snappedf(static_market * market_index(definition, card.finish, d, price_cfg, market_cfg), 0.01))

	var low: float = history[0]
	var high: float = history[0]
	for v: float in history:
		low = minf(low, v)
		high = maxf(high, v)
	var ref_7: float = history[maxi(0, history.size() - 8)]
	var ref_30: float = history[0]

	var graded_lines: Array[Dictionary] = []
	var raw_lines: Variant = price_cfg.get("graded_lines", [])
	if raw_lines is Array:
		for line_v: Variant in (raw_lines as Array):
			if not (line_v is Dictionary):
				continue
			var line: Dictionary = line_v
			var lco: String = str(line.get("company", "PCA")).to_upper()
			var lgrade: String = str(line.get("grade", "10"))
			var mults_v: Variant = _company_cfg(companies, lco).get("grade_multipliers", {})
			var mults: Dictionary = mults_v if mults_v is Dictionary else {}
			var mult: float = float(mults.get(lgrade, 0.0))
			if mult <= 0.0:
				continue
			var card_co: String = card.grading_company.to_upper() if card.is_graded else ""
			var card_g: float = card.grade_score if card.grade_score > 0.0 else float(card.psa_grade)
			var is_match: bool = (
				card.is_graded
				and card_co == lco
				and not card.is_black_label
				and not card.is_error_certified
				and not card.is_pristine
				and format_grade(card_g) == lgrade
			)
			graded_lines.append({
				"label": "%s %s" % [lco, lgrade],
				"usd": snappedf(base_nm * mult * idx_today, 0.01),
				"is_this": is_match,
			})

	return {
		"variant_key": variant_key(card),
		"grade_tag": grade_tag(card),
		"name": definition.name,
		"set_id": definition.set_id,
		"collector_number": definition.collector_number,
		"rarity": definition.rarity,
		"finish": card.finish,
		"element": definition.element,
		"is_graded": card.is_graded,
		"is_hot": is_hot_today(definition, day, market_cfg),
		"day": day,
		"index": idx_today,
		"market_usd": market_today,
		"raw_nm_usd": snappedf(base_nm * idx_today, 0.01),
		"true_value_usd": true_today,
		"history": history,
		"low_usd": low,
		"high_usd": high,
		"change_7d_pct": _pct(market_today, ref_7),
		"change_30d_pct": _pct(market_today, ref_30),
		"graded": graded_lines,
		"recent_sales": recent_sales(card, definition, static_market, day, price_cfg, market_cfg),
		"dealer": dealer_prices(market_today, price_cfg),
	}


## Ventas recientes ("comps") deterministas: fecha, plataforma, condición/nota y precio.
static func recent_sales(
	card: CardInstance,
	definition: CardDefinition,
	static_market: float,
	day: int,
	price_cfg: Dictionary,
	market_cfg: Dictionary
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw_c: Variant = price_cfg.get("comps", {})
	var ccfg: Dictionary = raw_c if raw_c is Dictionary else {}
	var count: int = maxi(1, int(ccfg.get("count", 6)))
	var max_age: int = maxi(1, int(ccfg.get("max_age_days", 12)))
	var jitter: float = float(ccfg.get("jitter", 0.11))
	var raw_venues: Variant = ccfg.get("venues", ["Mercado"])
	var venues: Array = raw_venues if raw_venues is Array else ["Mercado"]
	var raw_conds: Variant = ccfg.get("raw_conditions", [])
	var conds: Array = raw_conds if raw_conds is Array else []

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = absi(("%s|%d" % [variant_key(card), day]).hash())
	for i: int in range(count):
		var age: int = rng.randi_range(0, max_age)
		var sale_day: int = day - age
		var px: float = static_market * market_index(definition, card.finish, sale_day, price_cfg, market_cfg)
		var cond_label: String = grade_tag(card)
		if not card.is_graded and not conds.is_empty():
			var picked: Dictionary = _weighted_pick(conds, rng)
			cond_label = str(picked.get("label", "NM"))
			px *= float(picked.get("factor", 1.0))
		px *= 1.0 + rng.randf_range(-jitter, jitter)
		out.append({
			"days_ago": age,
			"venue": str(venues[rng.randi_range(0, venues.size() - 1)]) if not venues.is_empty() else "Mercado",
			"condition": cond_label,
			"usd": snappedf(maxf(0.05, px), 0.01),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["days_ago"]) < int(b["days_ago"]))
	return out


# ---------------------------------------------------------------------------
# Matemática de dealer
# ---------------------------------------------------------------------------

## Lo que paga / cobra un dealer frente al precio de la app.
static func dealer_prices(market_usd: float, price_cfg: Dictionary) -> Dictionary:
	var raw_d: Variant = price_cfg.get("dealer", {})
	var dcfg: Dictionary = raw_d if raw_d is Dictionary else {}
	var is_bulk: bool = market_usd < float(dcfg.get("bulk_cutoff_usd", 2.0))
	var cash_pct: float = float(dcfg.get("bulk_buy_pct", 0.5)) if is_bulk else float(dcfg.get("buy_cash_pct", 0.70))
	var trade_pct: float = float(dcfg.get("buy_trade_pct", 0.85))
	var sticker_pct: float = float(dcfg.get("sticker_pct", 1.05))
	return {
		"is_bulk": is_bulk,
		"cash_pct": cash_pct,
		"trade_pct": trade_pct,
		"buy_cash_usd": snappedf(market_usd * cash_pct, 0.01),
		"buy_trade_usd": snappedf(market_usd * trade_pct, 0.01),
		"sticker_usd": snappedf(market_usd * sticker_pct, 0.01),
	}


static func offer_steps(price_cfg: Dictionary) -> Array[float]:
	var out: Array[float] = []
	var raw_d: Variant = price_cfg.get("dealer", {})
	var dcfg: Dictionary = raw_d if raw_d is Dictionary else {}
	var raw_steps: Variant = dcfg.get("offer_steps", [0.6, 0.7, 0.8])
	if raw_steps is Array:
		for s: Variant in (raw_steps as Array):
			out.append(float(s))
	if out.is_empty():
		out = [0.6, 0.7, 0.8]
	return out


# ---------------------------------------------------------------------------
# Auxiliares
# ---------------------------------------------------------------------------

static func _pct(cur: float, ref: float) -> float:
	if ref <= 0.0:
		return 0.0
	return snappedf((cur / ref - 1.0) * 100.0, 0.1)


static func _company_cfg(companies: Dictionary, code: String) -> Dictionary:
	if companies.has(code) and companies[code] is Dictionary:
		return companies[code]
	if companies.has("PCA") and companies["PCA"] is Dictionary:
		return companies["PCA"]
	return {}


static func _weighted_pick(items: Array, rng: RandomNumberGenerator) -> Dictionary:
	var total: float = 0.0
	for it: Variant in items:
		if it is Dictionary:
			total += maxf(0.0, float((it as Dictionary).get("weight", 1.0)))
	var roll: float = rng.randf() * maxf(total, 0.0001)
	var acc: float = 0.0
	for it: Variant in items:
		if it is Dictionary:
			var d: Dictionary = it
			acc += maxf(0.0, float(d.get("weight", 1.0)))
			if roll <= acc:
				return d
	var last: Variant = items[items.size() - 1]
	return last if last is Dictionary else {}
