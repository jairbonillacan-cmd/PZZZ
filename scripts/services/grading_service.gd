class_name GradingService
extends RefCounted
## Motor determinista de evaluación multi-certificadora (PCA, VGS, CGA, LGA) basado en 4 pilares físicos.


static func evaluate_condition(condition: CardCondition, config: Dictionary) -> Dictionary:
	var scale_type: String = str(config.get("scale_type", "integer_10"))
	match scale_type:
		"bgs_subgrades":
			return _evaluate_vgs(condition, config)
		"cgc_crystal":
			return _evaluate_cga(condition, config)
		"tag_1000":
			return _evaluate_lga(condition, config)
	return _evaluate_pca(condition, config)


static func apply_grade_to_card(card: CardInstance, config: Dictionary) -> Dictionary:
	var report: Dictionary = evaluate_condition(card.condition, config)
	card.is_graded = true
	card.protection = "slabbed"
	card.grading_company = str(report.get("company_code", str(config.get("company_code", "PCA"))))
	card.psa_grade = int(report.get("grade", 1))
	card.grade_score = float(report.get("grade_score", float(card.psa_grade)))
	card.score_1000 = int(report.get("score_1000", 0))
	card.is_black_label = bool(report.get("is_black_label", false))
	card.is_pristine = bool(report.get("is_pristine", false))
	card.is_error_certified = bool(report.get("is_error_certified", false))
	card.misprint_tag = str(report.get("misprint_tag", ""))
	card.grade_label = str(report.get("label", ""))
	card.cert_number = str(report.get("cert_number", ""))

	var raw_subs: Variant = report.get("subgrades", {})
	if raw_subs is Dictionary:
		var subs_dict: Dictionary = raw_subs
		card.subgrade_report = subs_dict.duplicate(true)

	return report


static func estimate_value_usd(card: CardInstance, definition: CardDefinition, config: Dictionary) -> float:
	if definition == null:
		return 0.0

	var base_price: float = definition.get_base_price(card.finish)
	if base_price <= 0.0:
		return 0.0

	var raw_mults: Variant = config.get("grade_multipliers", {})
	var mults: Dictionary = raw_mults if raw_mults is Dictionary else {}
	var scale_type: String = str(config.get("scale_type", "integer_10"))

	if card.is_graded and (card.psa_grade > 0 or card.grade_score > 0.0):
		var mult: float = 1.0
		if card.is_black_label:
			mult = float(config.get("black_label_multiplier", 12.0))
		elif card.is_error_certified:
			var err_base: float = float(config.get("error_bonus_multiplier", 3.1))
			var cond_factor: float = clampf(float(card.psa_grade) / 9.0, 0.72, 1.15)
			mult = err_base * cond_factor
		elif scale_type == "tag_1000" and card.score_1000 >= 950:
			if card.score_1000 >= 990:
				var t_p: float = clampf(float(card.score_1000 - 990) / 10.0, 0.0, 1.0)
				mult = lerpf(6.8, float(config.get("pristine_990_multiplier", 7.5)), t_p)
			else:
				var t_g: float = clampf(float(card.score_1000 - 950) / 39.0, 0.0, 1.0)
				mult = lerpf(4.6, 5.6, t_g)
		elif card.is_pristine:
			mult = float(config.get("pristine_10_multiplier", float(mults.get("10", 5.8))))
		else:
			var score_key: String = _format_grade_key(card.grade_score if card.grade_score > 0.0 else float(card.psa_grade))
			if mults.has(score_key):
				mult = float(mults[score_key])
			else:
				mult = float(mults.get(str(card.psa_grade), 1.0))
		return snappedf(base_price * mult, 0.01)

	var eval_report: Dictionary = evaluate_condition(card.condition, config)
	var est_grade: int = int(eval_report.get("grade", 8))
	var raw_mult: float = 1.0
	if est_grade < 9:
		raw_mult = minf(1.0, float(mults.get(str(est_grade), 0.75)))
	return snappedf(base_price * raw_mult, 0.01)


static func _evaluate_pca(condition: CardCondition, config: Dictionary) -> Dictionary:
	var company_code: String = str(config.get("company_code", "PCA"))
	var worst_center: float = condition.worst_centering_ratio()
	var centering_sub: float = _score_centering(worst_center)
	var corners_sub: float = clampf(10.0 - condition.corner_wear * 11.0, 1.0, 10.0)
	var edges_sub: float = clampf(10.0 - condition.edge_wear * 11.0, 1.0, 10.0)

	var scratch_stats: Dictionary = _eval_scratches(condition)
	var max_scratch_sev: float = float(scratch_stats["max_sev"])
	var scratch_penalty: float = float(scratch_stats["penalty"])
	var surface_sub: float = clampf(10.0 - (condition.surface_wear * 10.0 + scratch_penalty), 1.0, 10.0)

	var weighted_score: float = _weighted_average(surface_sub, corners_sub, edges_sub, centering_sub, config)
	var raw_grade: int = clampi(roundi(weighted_score), 1, 10)
	var centering_cap: int = _compute_centering_cap(worst_center, config)

	var lowest_sub: float = minf(minf(centering_sub, corners_sub), minf(edges_sub, surface_sub))
	var pillar_cap: int = clampi(int(floor(lowest_sub)) + 1, 1, 10)
	var final_grade: int = clampi(mini(raw_grade, mini(centering_cap, pillar_cap)), 1, 10)

	var raw_gem: Variant = config.get("gem_mint_10_requirements", {})
	var gem_req: Dictionary = raw_gem if raw_gem is Dictionary else {}
	var min_gem_sub: float = float(gem_req.get("min_subgrade", 9.5))
	var max_gem_scratch: float = float(gem_req.get("max_scratch_severity", 0.20))
	var max_gem_center: float = float(gem_req.get("max_centering", 0.55))

	if final_grade == 10:
		if lowest_sub < min_gem_sub or worst_center > max_gem_center or max_scratch_sev >= max_gem_scratch:
			final_grade = 9

	var label: String = _get_grade_label(final_grade, config)
	var cert_number: String = _generate_cert_number(condition.defect_seed, company_code)
	var limiting_factor: String = _describe_limiting_factor(
		final_grade,
		worst_center,
		centering_cap,
		centering_sub,
		corners_sub,
		edges_sub,
		surface_sub,
		max_scratch_sev,
		max_gem_scratch
	)

	return {
		"company_code": company_code,
		"company_name": str(config.get("company_name", "Premier Card Authenticators")),
		"submission_fee_usd": float(config.get("submission_fee_usd", 15.0)),
		"liquidity_tier": str(config.get("liquidity_tier", "Alta — Venta rápida")),
		"grade": final_grade,
		"grade_score": float(final_grade),
		"display_grade": str(final_grade),
		"score_1000": 0,
		"is_black_label": false,
		"is_pristine": false,
		"is_error_certified": false,
		"misprint_tag": "",
		"label": label,
		"cert_number": cert_number,
		"subgrades": {
			"centering": snappedf(centering_sub, 0.1),
			"corners": snappedf(corners_sub, 0.1),
			"edges": snappedf(edges_sub, 0.1),
			"surface": snappedf(surface_sub, 0.1),
		},
		"limiting_factor": limiting_factor,
		"forensic_findings": [],
	}


static func _evaluate_vgs(condition: CardCondition, config: Dictionary) -> Dictionary:
	var company_code: String = str(config.get("company_code", "VGS"))
	var worst_center: float = condition.worst_centering_ratio()
	var scratch_stats: Dictionary = _eval_scratches(condition)
	var max_scratch_sev: float = float(scratch_stats["max_sev"])
	var scratch_penalty: float = float(scratch_stats["penalty"])

	# Sub-notas estrictas estilo Beckett en pasos de 0.5
	var c_sub: float = _score_vgs_centering(worst_center)
	var cr_sub: float = _score_vgs_wear(condition.corner_wear)
	var ed_sub: float = _score_vgs_wear(condition.edge_wear)
	var sf_sub: float = _score_vgs_surface(condition.surface_wear, max_scratch_sev, scratch_penalty)

	var lowest_sub: float = minf(minf(c_sub, cr_sub), minf(ed_sub, sf_sub))
	var sum_subs: float = c_sub + cr_sub + ed_sub + sf_sub

	var grade_score: float = 9.0
	var is_black_label: bool = false
	var is_pristine: bool = false
	var label: String = "MINT 9"
	var limiting_factor: String = ""

	if lowest_sub >= 10.0 and max_scratch_sev <= 0.02:
		grade_score = 10.0
		is_black_label = true
		is_pristine = true
		label = "OBSIDIAN 10"
		limiting_factor = "Perfección cuádruple 10/10/10/10 (BLACK LABEL VIP)"
	elif sum_subs >= 39.5 and lowest_sub >= 9.5 and max_scratch_sev < 0.12:
		grade_score = 10.0
		is_pristine = true
		label = "PRISTINE 10"
		limiting_factor = "Casi perfecta (3×10 y 1×9.5) — Oro Pristine"
	else:
		var weighted: float = _weighted_average(sf_sub, cr_sub, ed_sub, c_sub, config)
		var capped: float = minf(weighted, lowest_sub + 0.5)
		grade_score = clampf(floor(capped * 2.0 + 0.001) * 0.5, 1.0, 9.5)
		if max_scratch_sev >= 0.20:
			grade_score = minf(grade_score, 9.0)
		label = _vgs_label_for_score(grade_score)
		limiting_factor = _describe_limiting_factor(
			int(floor(grade_score)),
			worst_center,
			_compute_centering_cap(worst_center, config),
			c_sub,
			cr_sub,
			ed_sub,
			sf_sub,
			max_scratch_sev,
			0.18
		)

	var int_grade: int = 10 if grade_score >= 9.99 else clampi(int(floor(grade_score)), 1, 9)
	var cert_number: String = _generate_cert_number(condition.defect_seed, company_code)

	return {
		"company_code": company_code,
		"company_name": str(config.get("company_name", "Vanguard Grading Services")),
		"submission_fee_usd": float(config.get("submission_fee_usd", 28.0)),
		"liquidity_tier": str(config.get("liquidity_tier", "VIP — Alto riesgo / Premio gordo")),
		"grade": int_grade,
		"grade_score": grade_score,
		"display_grade": _format_grade_key(grade_score),
		"score_1000": 0,
		"is_black_label": is_black_label,
		"is_pristine": is_pristine,
		"is_error_certified": false,
		"misprint_tag": "",
		"label": label,
		"cert_number": cert_number,
		"subgrades": {
			"centering": c_sub,
			"corners": cr_sub,
			"edges": ed_sub,
			"surface": sf_sub,
		},
		"limiting_factor": limiting_factor,
		"forensic_findings": [],
	}


static func _evaluate_cga(condition: CardCondition, config: Dictionary) -> Dictionary:
	var company_code: String = str(config.get("company_code", "CGA"))
	var worst_center: float = condition.worst_centering_ratio()
	var centering_sub: float = _score_centering(worst_center)
	var corners_sub: float = clampf(10.0 - condition.corner_wear * 11.0, 1.0, 10.0)
	var edges_sub: float = clampf(10.0 - condition.edge_wear * 11.0, 1.0, 10.0)

	var scratch_stats: Dictionary = _eval_scratches(condition)
	var max_scratch_sev: float = float(scratch_stats["max_sev"])
	var scratch_penalty: float = float(scratch_stats["penalty"])
	var surface_sub: float = clampf(10.0 - (condition.surface_wear * 10.0 + scratch_penalty), 1.0, 10.0)

	var cert_number: String = _generate_cert_number(condition.defect_seed, company_code)
	var misprint_kind: String = condition.detect_misprint_kind()
	var certifies_misprints: bool = bool(config.get("certifies_misprints", true))

	if certifies_misprints and not misprint_kind.is_empty():
		var stock_min: float = minf(corners_sub, minf(edges_sub, surface_sub))
		var stock_avg: float = corners_sub * 0.30 + edges_sub * 0.30 + surface_sub * 0.40
		var err_grade: int = clampi(mini(roundi(stock_avg), int(floor(stock_min)) + 1), 1, 10)
		if max_scratch_sev >= 0.25:
			err_grade = mini(err_grade, 8)
		var tag: String = CardCondition.get_misprint_display_name(misprint_kind)
		return {
			"company_code": company_code,
			"company_name": str(config.get("company_name", "Crystal Grading Authority")),
			"submission_fee_usd": float(config.get("submission_fee_usd", 10.0)),
			"liquidity_tier": str(config.get("liquidity_tier", "Volumen rápido + Especialista Misprints")),
			"grade": err_grade,
			"grade_score": float(err_grade),
			"display_grade": str(err_grade),
			"score_1000": 0,
			"is_black_label": false,
			"is_pristine": false,
			"is_error_certified": true,
			"misprint_tag": tag,
			"label": "ERROR %d" % err_grade,
			"cert_number": cert_number,
			"subgrades": {
				"centering": snappedf(centering_sub, 0.1),
				"corners": snappedf(corners_sub, 0.1),
				"edges": snappedf(edges_sub, 0.1),
				"surface": snappedf(surface_sub, 0.1),
			},
			"limiting_factor": "Error oficial certificado CGA: %s (sin penalización por corte)" % tag,
			"forensic_findings": [],
		}

	var lowest_sub: float = minf(minf(centering_sub, corners_sub), minf(edges_sub, surface_sub))
	var grade_score: float = 0.0
	var is_pristine: bool = false
	var label: String = ""

	if worst_center <= 0.52 and lowest_sub >= 9.8 and max_scratch_sev < 0.08:
		grade_score = 10.0
		is_pristine = true
		label = "PRISTINE 10"
	elif worst_center <= 0.55 and lowest_sub >= 9.5 and max_scratch_sev < 0.20:
		grade_score = 10.0
		label = "GEM MINT 10"
	elif worst_center <= 0.575 and lowest_sub >= 9.2 and max_scratch_sev < 0.26:
		grade_score = 9.5
		label = "MINT+ 9.5"
	else:
		var weighted: float = _weighted_average(surface_sub, corners_sub, edges_sub, centering_sub, config)
		var centering_cap: int = _compute_centering_cap(worst_center, config)
		var pillar_cap: int = clampi(int(floor(lowest_sub)) + 1, 1, 9)
		var int_g: int = clampi(mini(roundi(weighted), mini(centering_cap, pillar_cap)), 1, 9)
		grade_score = float(int_g)
		label = _vgs_label_for_score(grade_score)

	var final_int: int = 10 if grade_score >= 9.99 else clampi(int(floor(grade_score)), 1, 9)
	var limiting_factor: String = _describe_limiting_factor(
		final_int,
		worst_center,
		_compute_centering_cap(worst_center, config),
		centering_sub,
		corners_sub,
		edges_sub,
		surface_sub,
		max_scratch_sev,
		0.20
	)
	if is_pristine:
		limiting_factor = "Ninguno (Etiqueta Dorada PRISTINE 10)"

	return {
		"company_code": company_code,
		"company_name": str(config.get("company_name", "Crystal Grading Authority")),
		"submission_fee_usd": float(config.get("submission_fee_usd", 10.0)),
		"liquidity_tier": str(config.get("liquidity_tier", "Volumen rápido + Especialista Misprints")),
		"grade": final_int,
		"grade_score": grade_score,
		"display_grade": _format_grade_key(grade_score),
		"score_1000": 0,
		"is_black_label": false,
		"is_pristine": is_pristine,
		"is_error_certified": false,
		"misprint_tag": "",
		"label": label,
		"cert_number": cert_number,
		"subgrades": {
			"centering": snappedf(centering_sub, 0.1),
			"corners": snappedf(corners_sub, 0.1),
			"edges": snappedf(edges_sub, 0.1),
			"surface": snappedf(surface_sub, 0.1),
		},
		"limiting_factor": limiting_factor,
		"forensic_findings": [],
	}


static func _evaluate_lga(condition: CardCondition, config: Dictionary) -> Dictionary:
	var company_code: String = str(config.get("company_code", "LGA"))
	var worst_center: float = condition.worst_centering_ratio()
	var centering_exact: float = clampf(10.0 - maxf(0.0, worst_center - 0.50) * 14.0, 1.0, 10.0)
	var corners_exact: float = clampf(10.0 - condition.corner_wear * 11.0, 1.0, 10.0)
	var edges_exact: float = clampf(10.0 - condition.edge_wear * 11.0, 1.0, 10.0)

	var scratch_stats: Dictionary = _eval_scratches(condition)
	var max_scratch_sev: float = float(scratch_stats["max_sev"])
	var scratch_penalty: float = float(scratch_stats["penalty"])
	var surface_exact: float = clampf(10.0 - (condition.surface_wear * 10.0 + scratch_penalty), 1.0, 10.0)

	var weighted_exact: float = _weighted_average(surface_exact, corners_exact, edges_exact, centering_exact, config)
	var lowest_exact: float = minf(minf(centering_exact, corners_exact), minf(edges_exact, surface_exact))
	var capped_exact: float = minf(weighted_exact, lowest_exact + 0.85)
	var score_1000: int = clampi(roundi(capped_exact * 100.0), 100, 1000)

	if worst_center > 0.55 or max_scratch_sev >= 0.20 or lowest_exact < 9.5:
		score_1000 = mini(score_1000, 948)
	if worst_center > 0.60:
		score_1000 = mini(score_1000, 895)
	if worst_center > 0.65:
		score_1000 = mini(score_1000, 795)

	var int_grade: int = 1
	var is_pristine: bool = false
	var tier_name: String = ""
	if score_1000 >= 990:
		int_grade = 10
		is_pristine = true
		tier_name = "PRISTINE 10"
	elif score_1000 >= 950:
		int_grade = 10
		tier_name = "GEM MT 10"
	elif score_1000 >= 900:
		int_grade = 9
		tier_name = "MINT 9"
	else:
		int_grade = clampi(int(score_1000 / 100), 1, 8)
		tier_name = _vgs_label_for_score(float(int_grade))

	var forensic: Array[String] = []
	var cx_l: float = condition.centering_x * 100.0
	var cx_r: float = (1.0 - condition.centering_x) * 100.0
	var cy_t: float = condition.centering_y * 100.0
	var cy_b: float = (1.0 - condition.centering_y) * 100.0
	forensic.append("Láser Centrado H: %.1f/%.1f | V: %.1f/%.1f" % [cx_l, cx_r, cy_t, cy_b])

	if condition.scratches.is_empty():
		forensic.append("Escaneo óptico: 0 micro-rayones detectados")
	else:
		for idx: int in range(condition.scratches.size()):
			var s: Dictionary = condition.scratches[idx]
			var raw_uv: Variant = s.get("uv", Vector2(0.5, 0.5))
			var uv: Vector2 = raw_uv if raw_uv is Vector2 else Vector2(0.5, 0.5)
			var mm_len: float = float(s.get("length", 0.12)) * 112.0
			var sev: float = float(s.get("severity", 0.2))
			forensic.append("Rayón #%d en (%d%%,%d%%) — %.0fmm (sev %.2f)" % [
				idx + 1,
				roundi(uv.x * 100.0),
				roundi(uv.y * 100.0),
				mm_len,
				sev,
			])

	var limiting_factor: String = _describe_limiting_factor(
		int_grade,
		worst_center,
		_compute_centering_cap(worst_center, config),
		centering_exact,
		corners_exact,
		edges_exact,
		surface_exact,
		max_scratch_sev,
		0.20
	)
	if is_pristine:
		limiting_factor = "Precisión láser máxima (%d/1000)" % score_1000

	var cert_number: String = _generate_cert_number(condition.defect_seed, company_code)

	return {
		"company_code": company_code,
		"company_name": str(config.get("company_name", "Laser Grading Authority")),
		"submission_fee_usd": float(config.get("submission_fee_usd", 20.0)),
		"liquidity_tier": str(config.get("liquidity_tier", "Nicho Perfeccionista — Escala 1000 pts")),
		"grade": int_grade,
		"grade_score": float(int_grade),
		"display_grade": "%d/1000" % score_1000,
		"score_1000": score_1000,
		"is_black_label": false,
		"is_pristine": is_pristine,
		"is_error_certified": false,
		"misprint_tag": "",
		"label": "%s • %d" % [tier_name, score_1000],
		"cert_number": cert_number,
		"subgrades": {
			"centering": snappedf(centering_exact, 0.1),
			"corners": snappedf(corners_exact, 0.1),
			"edges": snappedf(edges_exact, 0.1),
			"surface": snappedf(surface_exact, 0.1),
		},
		"limiting_factor": limiting_factor,
		"forensic_findings": forensic,
	}


static func _eval_scratches(condition: CardCondition) -> Dictionary:
	var max_sev: float = 0.0
	var penalty: float = 0.0
	for scratch: Dictionary in condition.scratches:
		var sev: float = float(scratch.get("severity", 0.0))
		max_sev = maxf(max_sev, sev)
		penalty += sev * 3.5
	return {"max_sev": max_sev, "penalty": penalty}


static func _weighted_average(
	surface_sub: float,
	corners_sub: float,
	edges_sub: float,
	centering_sub: float,
	config: Dictionary
) -> float:
	var raw_weights: Variant = config.get("subgrade_weights", {})
	var weights: Dictionary = raw_weights if raw_weights is Dictionary else {}
	var w_surface: float = float(weights.get("surface", 0.35))
	var w_corners: float = float(weights.get("corners", 0.25))
	var w_edges: float = float(weights.get("edges", 0.20))
	var w_centering: float = float(weights.get("centering", 0.20))
	return surface_sub * w_surface + corners_sub * w_corners + edges_sub * w_edges + centering_sub * w_centering


static func _compute_centering_cap(worst_center: float, config: Dictionary) -> int:
	var raw_thresh: Variant = config.get("centering_thresholds", {})
	var thresh: Dictionary = raw_thresh if raw_thresh is Dictionary else {}
	var max_c10: float = float(thresh.get("grade_10_max_centering", 0.55))
	var max_c9: float = float(thresh.get("grade_9_max_centering", 0.60))
	var max_c8: float = float(thresh.get("grade_8_max_centering", 0.65))
	var max_c7: float = float(thresh.get("grade_7_max_centering", 0.70))
	var max_c6: float = float(thresh.get("grade_6_max_centering", 0.78))

	if worst_center > max_c6:
		return 5
	if worst_center > max_c7:
		return 6
	if worst_center > max_c8:
		return 7
	if worst_center > max_c9:
		return 8
	if worst_center > max_c10:
		return 9
	return 10


static func _score_centering(worst_ratio: float) -> float:
	if worst_ratio <= 0.55:
		return clampf(10.0 - (worst_ratio - 0.50) * 10.0, 9.5, 10.0)
	if worst_ratio <= 0.60:
		return 9.5 - ((worst_ratio - 0.55) / 0.05) * 1.0
	if worst_ratio <= 0.65:
		return 8.5 - ((worst_ratio - 0.60) / 0.05) * 1.0
	if worst_ratio <= 0.70:
		return 7.5 - ((worst_ratio - 0.65) / 0.05) * 1.0
	return maxf(1.0, 6.5 - ((worst_ratio - 0.70) / 0.15) * 5.5)


static func _score_vgs_centering(worst_ratio: float) -> float:
	if worst_ratio <= 0.512:
		return 10.0
	if worst_ratio <= 0.535:
		return 9.5
	if worst_ratio <= 0.575:
		return 9.0
	if worst_ratio <= 0.615:
		return 8.5
	if worst_ratio <= 0.655:
		return 8.0
	return clampf(snappedf(_score_centering(worst_ratio), 0.5), 1.0, 7.5)


static func _score_vgs_wear(wear: float) -> float:
	if wear <= 0.008:
		return 10.0
	if wear <= 0.035:
		return 9.5
	return clampf(snappedf(10.0 - wear * 11.5, 0.5), 1.0, 9.0)


static func _score_vgs_surface(wear: float, max_scratch_sev: float, scratch_penalty: float) -> float:
	if wear <= 0.008 and max_scratch_sev <= 0.02:
		return 10.0
	if wear <= 0.035 and max_scratch_sev < 0.18:
		return 9.5
	return clampf(snappedf(10.0 - (wear * 10.5 + scratch_penalty), 0.5), 1.0, 9.0)


static func _vgs_label_for_score(score: float) -> String:
	if score >= 9.99:
		return "PRISTINE 10"
	if score >= 9.49:
		return "GEM MINT 9.5"
	if score >= 8.99:
		return "MINT 9"
	if score >= 8.49:
		return "NM-MT+ 8.5"
	if score >= 7.99:
		return "NM-MT 8"
	if score >= 7.49:
		return "NM+ 7.5"
	if score >= 6.99:
		return "NM 7"
	return "GRADE %s" % _format_grade_key(score)


static func _format_grade_key(score: float) -> String:
	var rounded: float = snappedf(score, 0.5)
	if is_equal_approx(rounded, roundf(rounded)):
		return str(int(roundf(rounded)))
	return "%.1f" % rounded


static func _get_grade_label(grade: int, config: Dictionary) -> String:
	var raw_labels: Variant = config.get("grade_labels", {})
	if raw_labels is Dictionary:
		var labels: Dictionary = raw_labels
		var key: String = str(grade)
		if labels.has(key):
			return str(labels[key])
	return "GRADE %d" % grade


static func _generate_cert_number(defect_seed: int, company_code: String = "PCA") -> String:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var company_salt: int = absi(company_code.hash()) & 0xFFFFFF
	rng.seed = int(defect_seed) ^ 0x5A17C9 ^ company_salt
	var num: int = 10000000 + (rng.randi() % 90000000)
	return str(num)


static func _describe_limiting_factor(
	final_grade: int,
	worst_center: float,
	centering_cap: int,
	centering_sub: float,
	corners_sub: float,
	edges_sub: float,
	surface_sub: float,
	max_scratch_sev: float,
	max_gem_scratch: float
) -> String:
	if final_grade >= 10:
		return "Ninguno (Calidad GEM MT)"

	var major_pct: int = roundi(worst_center * 100.0)
	var minor_pct: int = 100 - major_pct

	if centering_cap < 10 and centering_sub <= minf(corners_sub, minf(edges_sub, surface_sub)) + 0.5:
		return "Centrado frontal (%d/%d)" % [major_pct, minor_pct]

	var min_val: float = minf(minf(centering_sub, corners_sub), minf(edges_sub, surface_sub))
	if is_equal_approx(min_val, surface_sub) or max_scratch_sev >= max_gem_scratch:
		if max_scratch_sev >= max_gem_scratch:
			return "Rayón superficial visible bajo luz"
		return "Desgaste superficial"
	if is_equal_approx(min_val, corners_sub):
		return "Blanqueamiento en esquinas"
	if is_equal_approx(min_val, edges_sub):
		return "Desgaste en bordes"
	return "Centrado frontal (%d/%d)" % [major_pct, minor_pct]
