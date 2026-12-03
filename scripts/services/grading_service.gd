class_name GradingService
extends RefCounted
## Motor determinista de evaluación multi-certificadora fiel a criterios reales:
## - PCA (estándar entero 1-10, eye appeal, frente 55/45 y reverso 75/25, estricto en esquinas)
## - VGS (4 sub-notas en pasos 0.5, reverso estricto 55/45, escalera +0.5 y ancla doble)
## - CGA (escala moderna con medias notas 9.5 + Pristine 10, tolerancia micro-esquinas, especialista en Misprints)
## - LGA (algoritmo óptico 1000 pts DIG, corte matemático 55.0%, auditoría individual de 4 esquinas y rayones en mm)


static func evaluate_condition(condition: CardCondition, config: Dictionary) -> Dictionary:
	if condition == null:
		return {
			"company_code": str(config.get("company_code", "PCA")),
			"grade": 1,
			"grade_score": 1.0,
			"score_1000": 100,
			"label": "POOR 1",
			"cert_number": "00000000",
			"is_black_label": false,
			"is_pristine": false,
			"is_error_certified": false,
			"misprint_tag": "",
			"rejected_authenticity": false,
			"limiting_factor": "Sin datos de condición",
			"subgrades": {"centering": 1.0, "corners": 1.0, "edges": 1.0, "surface": 1.0},
			"forensic_findings": [],
		}
	if not condition.is_authentic():
		return _build_authenticity_rejection(condition, config)
	var scale_type: String = str(config.get("scale_type", "psa_standard"))
	match scale_type:
		"bgs_subgrades":
			return _evaluate_vgs(condition, config)
		"cgc_crystal":
			return _evaluate_cga(condition, config)
		"tag_1000":
			return _evaluate_lga(condition, config)
	return _evaluate_pca(condition, config)


static func apply_grade_to_card(card: CardInstance, config: Dictionary) -> Dictionary:
	if card == null or card.condition == null:
		return {}
	var report: Dictionary = evaluate_condition(card.condition, config)
	if bool(report.get("rejected_authenticity", false)):
		card.is_graded = false
		card.protection = "raw"
		card.grading_company = ""
		card.psa_grade = 0
		card.grade_score = 0.0
		card.score_1000 = 0
		card.is_black_label = false
		card.is_pristine = false
		card.is_error_certified = false
		card.misprint_tag = ""
		card.grade_label = str(report.get("label", "RECHAZADA"))
		card.cert_number = ""
		card.subgrade_report = {}
		return report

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
	if card == null or definition == null:
		return 0.0
	if card.condition != null and not card.condition.is_authentic():
		return 0.0

	var base_price: float = definition.get_base_price(card.finish)
	if base_price <= 0.0:
		return 0.0

	var raw_mults: Variant = config.get("grade_multipliers", {})
	var mults: Dictionary = raw_mults if raw_mults is Dictionary else {}
	var scale_type: String = str(config.get("scale_type", "psa_standard"))

	if card.is_graded and (card.psa_grade > 0 or card.grade_score > 0.0):
		var mult: float = 1.0
		if card.is_black_label:
			mult = float(config.get("black_label_multiplier", 12.0))
		elif card.is_error_certified:
			var err_base: float = float(config.get("error_bonus_multiplier", 3.1))
			var score_basis: float = card.grade_score if card.grade_score > 0.0 else float(card.psa_grade)
			var cond_factor: float = clampf(score_basis / 9.0, 0.72, 1.15)
			mult = err_base * cond_factor
		elif scale_type == "tag_1000" and card.score_1000 >= 950:
			var lga10_base: float = float(mults.get("10", 4.8))
			if card.score_1000 >= 990:
				var t_p: float = clampf(float(card.score_1000 - 990) / 10.0, 0.0, 1.0)
				mult = lerpf(6.8, float(config.get("pristine_990_multiplier", 7.5)), t_p)
			else:
				var t_g: float = clampf(float(card.score_1000 - 950) / 39.0, 0.0, 1.0)
				mult = lerpf(lga10_base, maxf(lga10_base + 0.8, 5.6), t_g)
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


# =============================================================================
# 1. PCA — Criterio real PSA (enteros 1-10, eye appeal, frente 55/45, reverso 75/25)
# =============================================================================

static func _evaluate_pca(condition: CardCondition, config: Dictionary) -> Dictionary:
	var company_code: String = str(config.get("company_code", "PCA"))
	var raw_strict: Variant = config.get("strictness", {})
	var strict: Dictionary = raw_strict if raw_strict is Dictionary else {}
	var raw_gem: Variant = config.get("gem_mint_10_requirements", {})
	var gem_req: Dictionary = raw_gem if raw_gem is Dictionary else {}

	var worst_front: float = condition.worst_centering_ratio()
	var worst_back: float = condition.worst_back_centering_ratio()
	var max_single_corner: float = condition.max_single_corner_wear()

	var corner_w_single: float = float(strict.get("single_corner_weight", 0.55))
	var corner_slope: float = float(strict.get("corner_wear_slope", 12.2))
	var edge_slope: float = float(strict.get("edge_wear_slope", 11.5))
	var surface_slope: float = float(strict.get("surface_wear_slope", 10.0))
	var art_focus_mult: float = float(strict.get("art_scratch_focus_mult", 1.20))
	var misprint_pen_cfg: float = float(strict.get("misprint_penalty", 2.2))

	var centering_front_sub: float = _score_centering(worst_front)
	var centering_back_sub: float = _score_lenient_back_centering(worst_back)
	var centering_sub: float = minf(centering_front_sub, centering_back_sub)

	var eff_corner: float = condition.corner_wear * (1.0 - corner_w_single) + max_single_corner * corner_w_single
	var corners_sub: float = clampf(10.0 - eff_corner * corner_slope, 1.0, 10.0)
	var edges_sub: float = clampf(10.0 - condition.edge_wear * edge_slope, 1.0, 10.0)

	# Eye Appeal PSA: los rayones sobre la ventana central del arte penalizan más que fuera del foco
	var scratch_stats: Dictionary = _eval_scratches_eye_appeal(condition, art_focus_mult, 0.85)
	var max_scratch_sev: float = float(scratch_stats["max_sev"])
	var scratch_penalty: float = float(scratch_stats["penalty"])

	# PSA no certifica holo_shift/ink_error como bonus: los penaliza como defecto de impresión
	var print_defect_pen: float = 0.0
	if condition.misprint_type == "holo_shift" or condition.misprint_type == "ink_error":
		print_defect_pen = misprint_pen_cfg

	var eff_surface: float = condition.get_effective_surface_wear()
	var surface_sub: float = clampf(10.0 - (eff_surface * surface_slope + scratch_penalty + print_defect_pen), 1.0, 10.0)

	var weighted_score: float = _weighted_average(surface_sub, corners_sub, edges_sub, centering_sub, config)
	var raw_grade: int = clampi(roundi(weighted_score), 1, 10)
	var front_cap: int = _compute_centering_cap(worst_front, config)
	var back_cap: int = _compute_back_centering_cap(worst_back, config)
	var centering_cap: int = mini(front_cap, back_cap)

	var lowest_sub: float = minf(minf(centering_sub, corners_sub), minf(edges_sub, surface_sub))
	var pillar_cap: int = clampi(int(floor(lowest_sub)) + 1, 1, 10)
	var final_grade: int = clampi(mini(raw_grade, mini(centering_cap, pillar_cap)), 1, 10)

	if print_defect_pen > 0.0:
		final_grade = mini(final_grade, 8)

	var min_gem_sub: float = float(gem_req.get("min_subgrade", 9.5))
	var max_gem_corner: float = float(gem_req.get("max_single_corner_wear", 0.040))
	var max_gem_scratch: float = float(gem_req.get("max_scratch_severity", 0.18))
	var max_gem_front: float = float(gem_req.get("max_centering", 0.55))
	var max_gem_back: float = float(gem_req.get("max_back_centering", 0.75))

	var corner_blocked_gem: bool = false
	if final_grade == 10:
		if (
			lowest_sub < min_gem_sub
			or worst_front > max_gem_front
			or worst_back > max_gem_back
			or max_single_corner > max_gem_corner
			or max_scratch_sev >= max_gem_scratch
			or print_defect_pen > 0.0
		):
			if max_single_corner > max_gem_corner and worst_front <= max_gem_front and worst_back <= max_gem_back and max_scratch_sev < max_gem_scratch:
				corner_blocked_gem = true
			final_grade = 9

	var label: String = _get_grade_label(final_grade, config)
	var cert_number: String = _generate_cert_number(condition.defect_seed, company_code)
	var limiting_factor: String = ""
	if print_defect_pen > 0.0:
		limiting_factor = "Defecto de impresión (%s) penalizado en PCA" % CardCondition.get_misprint_display_name(condition.misprint_type)
	elif corner_blocked_gem:
		limiting_factor = "Blanqueamiento puntual en esquina %s (PCA exige 4 esquinas limpias)" % condition.worst_corner_name()
	elif back_cap < front_cap and final_grade < 10:
		var bp: int = roundi(worst_back * 100.0)
		limiting_factor = "Centrado trasero (%d/%d excede límite PCA)" % [bp, 100 - bp]
	else:
		limiting_factor = _describe_limiting_factor(
			final_grade,
			worst_front,
			centering_cap,
			centering_sub,
			corners_sub,
			edges_sub,
			surface_sub,
			max_scratch_sev,
			max_gem_scratch
		)

	var fp: int = roundi(worst_front * 100.0)
	var bp_disp: int = roundi(worst_back * 100.0)
	var notes: Array[String] = [
		"Centrado Frente %d/%d (≤55/45) • Reverso %d/%d (≤75/25)" % [fp, 100 - fp, bp_disp, 100 - bp_disp],
		"Escala entera PCA 1–10 sin medias notas (9.5 no existe en PCA)",
	]

	return {
		"company_code": company_code,
		"company_name": str(config.get("company_name", "Premier Card Authenticators")),
		"submission_fee_usd": float(config.get("submission_fee_usd", 15.0)),
		"liquidity_tier": str(config.get("liquidity_tier", "Alta — Venta rápida")),
		"prints_subgrades": bool(config.get("prints_subgrades", false)),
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
		"forensic_findings": notes,
	}


# =============================================================================
# 2. VGS — Criterio real BGS / Beckett (4 sub-notas 0.5, escalera +0.5 y ancla doble)
# =============================================================================

static func _evaluate_vgs(condition: CardCondition, config: Dictionary) -> Dictionary:
	var company_code: String = str(config.get("company_code", "VGS"))
	var raw_thresh: Variant = config.get("centering_thresholds", {})
	var thresh: Dictionary = raw_thresh if raw_thresh is Dictionary else {}
	var raw_strict: Variant = config.get("strictness", {})
	var strict: Dictionary = raw_strict if raw_strict is Dictionary else {}

	var worst_front: float = condition.worst_centering_ratio()
	var worst_back: float = condition.worst_back_centering_ratio()
	var scratch_stats: Dictionary = _eval_scratches(condition)
	var max_scratch_sev: float = float(scratch_stats["max_sev"])
	var scratch_penalty: float = float(scratch_stats["penalty"])

	var single_c_w: float = float(strict.get("single_corner_weight", 0.55))
	var misprint_pen: float = float(strict.get("misprint_penalty", 2.5)) if (condition.misprint_type == "holo_shift" or condition.misprint_type == "ink_error") else 0.0

	# Sub-notas estrictas estilo Beckett en pasos exactos de 0.5 (frente Y reverso cuentan ambos)
	var c_front_sub: float = _score_vgs_front_centering(worst_front, thresh)
	var c_back_sub: float = _score_vgs_back_centering(worst_back, thresh)
	var c_sub: float = minf(c_front_sub, c_back_sub)

	var eff_corner: float = condition.corner_wear * (1.0 - single_c_w) + condition.max_single_corner_wear() * single_c_w
	var cr_sub: float = _score_vgs_corners(eff_corner)
	var ed_sub: float = _score_vgs_edges(condition.edge_wear)
	var sf_sub: float = _score_vgs_surface(condition.get_effective_surface_wear(), max_scratch_sev, scratch_penalty, misprint_pen)

	var combined: Dictionary = _combine_vgs_subgrades(c_sub, cr_sub, ed_sub, sf_sub, config)
	var grade_score: float = float(combined["grade_score"])
	var is_black_label: bool = bool(combined["is_black_label"])
	var is_pristine: bool = bool(combined["is_pristine"])
	var label: String = str(combined["label"])
	var rule_note: String = str(combined["rule_note"])

	var limiting_factor: String = ""
	if is_black_label:
		limiting_factor = "Perfección cuádruple 10/10/10/10 (BLACK LABEL VIP)"
	elif is_pristine:
		limiting_factor = "Casi perfecta (3×10 y 1×9.5) — Oro Pristine"
	elif misprint_pen > 0.0:
		limiting_factor = "Defecto de imprenta (%s) penalizado en Superficie VGS" % CardCondition.get_misprint_display_name(condition.misprint_type)
	elif c_back_sub < c_front_sub and c_sub <= minf(cr_sub, minf(ed_sub, sf_sub)):
		var bp: int = roundi(worst_back * 100.0)
		limiting_factor = "Centrado trasero (%d/%d baja sub-nota VGS a %s)" % [bp, 100 - bp, _format_grade_key(c_sub)]
	else:
		limiting_factor = _describe_limiting_factor(
			int(floor(grade_score)),
			worst_front,
			_compute_centering_cap(worst_front, config),
			c_sub,
			cr_sub,
			ed_sub,
			sf_sub,
			max_scratch_sev,
			0.12
		)

	var int_grade: int = 10 if grade_score >= 9.99 else clampi(int(floor(grade_score)), 1, 9)
	var cert_number: String = _generate_cert_number(condition.defect_seed, company_code)

	var fp: int = roundi(worst_front * 100.0)
	var bp_disp: int = roundi(worst_back * 100.0)
	var notes: Array[String] = [
		rule_note,
		"VGS evalúa Frente %d/%d y Reverso %d/%d (exige ≤55/45 atrás para 10)" % [fp, 100 - fp, bp_disp, 100 - bp_disp],
	]

	return {
		"company_code": company_code,
		"company_name": str(config.get("company_name", "Vanguard Grading Services")),
		"submission_fee_usd": float(config.get("submission_fee_usd", 28.0)),
		"liquidity_tier": str(config.get("liquidity_tier", "VIP — Alto riesgo / Premio gordo")),
		"prints_subgrades": bool(config.get("prints_subgrades", true)),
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
		"forensic_findings": notes,
	}


# =============================================================================
# 3. CGA — Criterio real CGC moderno (Pristine 10, medias notas 9.5, Misprints)
# =============================================================================

static func _evaluate_cga(condition: CardCondition, config: Dictionary) -> Dictionary:
	var company_code: String = str(config.get("company_code", "CGA"))
	var raw_thresh: Variant = config.get("centering_thresholds", {})
	var thresh: Dictionary = raw_thresh if raw_thresh is Dictionary else {}
	var raw_strict: Variant = config.get("strictness", {})
	var strict: Dictionary = raw_strict if raw_strict is Dictionary else {}

	var worst_front: float = condition.worst_centering_ratio()
	var worst_back: float = condition.worst_back_centering_ratio()

	var corner_w_single: float = float(strict.get("single_corner_weight", 0.25))
	var corner_slope: float = float(strict.get("corner_wear_slope", 8.8))
	var edge_slope: float = float(strict.get("edge_wear_slope", 9.2))
	var surface_slope: float = float(strict.get("surface_wear_slope", 10.5))

	var eff_corner: float = condition.corner_wear * (1.0 - corner_w_single) + condition.max_single_corner_wear() * corner_w_single
	var centering_sub: float = minf(_score_centering(worst_front), _score_lenient_back_centering(worst_back))
	var corners_sub: float = clampf(10.0 - eff_corner * corner_slope, 1.0, 10.0)
	var edges_sub: float = clampf(10.0 - condition.edge_wear * edge_slope, 1.0, 10.0)

	var scratch_stats: Dictionary = _eval_scratches(condition)
	var max_scratch_sev: float = float(scratch_stats["max_sev"])
	var scratch_penalty: float = float(scratch_stats["penalty"])
	var surface_sub: float = clampf(10.0 - (condition.get_effective_surface_wear() * surface_slope + scratch_penalty), 1.0, 10.0)

	var cert_number: String = _generate_cert_number(condition.defect_seed, company_code)
	var misprint_kind: String = condition.detect_misprint_kind()
	var certifies_misprints: bool = bool(config.get("certifies_misprints", true))

	# Especialidad oficial CGC: certifica Factory Miscut, Holo Shift e Ink Error sin penalizar el error de fábrica
	if certifies_misprints and not misprint_kind.is_empty():
		var stock_min: float = minf(corners_sub, minf(edges_sub, surface_sub))
		var stock_avg: float = corners_sub * 0.30 + edges_sub * 0.30 + surface_sub * 0.40
		var err_score: float = 10.0
		if stock_min >= 9.65 and max_scratch_sev < 0.14:
			err_score = 10.0
		elif stock_min >= 9.25 and max_scratch_sev < 0.22:
			err_score = 9.5
		else:
			err_score = clampf(snappedf(minf(stock_avg, stock_min + 0.5), 0.5), 1.0, 9.0)
		if max_scratch_sev >= 0.25:
			err_score = minf(err_score, 8.0)
		var err_int: int = 10 if err_score >= 9.99 else clampi(int(floor(err_score)), 1, 9)
		var tag: String = CardCondition.get_misprint_display_name(misprint_kind)
		return {
			"company_code": company_code,
			"company_name": str(config.get("company_name", "Crystal Grading Authority")),
			"submission_fee_usd": float(config.get("submission_fee_usd", 10.0)),
			"liquidity_tier": str(config.get("liquidity_tier", "Volumen rápido + Especialista Misprints")),
			"prints_subgrades": bool(config.get("prints_subgrades", false)),
			"grade": err_int,
			"grade_score": err_score,
			"display_grade": _format_grade_key(err_score),
			"score_1000": 0,
			"is_black_label": false,
			"is_pristine": false,
			"is_error_certified": true,
			"misprint_tag": tag,
			"label": "ERROR %s" % _format_grade_key(err_score),
			"cert_number": cert_number,
			"subgrades": {
				"centering": snappedf(centering_sub, 0.1),
				"corners": snappedf(corners_sub, 0.1),
				"edges": snappedf(edges_sub, 0.1),
				"surface": snappedf(surface_sub, 0.1),
			},
			"limiting_factor": "Error oficial certificado CGA: %s (sin castigo por defecto de imprenta)" % tag,
			"forensic_findings": [
				"Designación oficial ERROR: %s" % tag,
				"Stock físico evaluado de forma independiente al error de fábrica",
			],
		}

	var min_stock: float = minf(corners_sub, minf(edges_sub, surface_sub))
	var max_p_front: float = float(thresh.get("pristine_10_max_centering", 0.512))
	var max_p_back: float = float(thresh.get("pristine_10_max_back_centering", 0.55))
	var max_g10_front: float = float(thresh.get("grade_10_max_centering", 0.55))
	var max_g10_back: float = float(thresh.get("grade_10_max_back_centering", 0.75))
	var max_g95_front: float = float(thresh.get("grade_9_5_max_centering", 0.575))
	var max_g95_back: float = float(thresh.get("grade_9_5_max_back_centering", 0.78))

	var grade_score: float = 0.0
	var is_pristine: bool = false
	var label: String = ""

	if worst_front <= max_p_front and worst_back <= max_p_back and min_stock >= 9.85 and max_scratch_sev <= 0.03:
		grade_score = 10.0
		is_pristine = true
		label = "PRISTINE 10"
	elif worst_front <= max_g10_front and worst_back <= max_g10_back and min_stock >= 9.45 and max_scratch_sev < 0.16:
		grade_score = 10.0
		label = "GEM MINT 10"
	elif worst_front <= max_g95_front and worst_back <= max_g95_back and min_stock >= 9.15 and max_scratch_sev < 0.22:
		grade_score = 9.5
		label = "MINT+ 9.5"
	else:
		var weighted: float = _weighted_average(surface_sub, corners_sub, edges_sub, centering_sub, config)
		var cga_center_cap: float = _compute_cga_centering_cap(worst_front, worst_back, thresh)
		var stock_cap: float = clampf(snappedf(min_stock + 0.5, 0.5), 1.0, 9.0)
		var capped: float = minf(weighted, minf(cga_center_cap, stock_cap))
		if capped >= 7.0:
			grade_score = clampf(snappedf(capped, 0.5), 7.0, 9.0)
		else:
			grade_score = float(clampi(roundi(capped), 1, 6))
		label = _vgs_label_for_score(grade_score)

	var final_int: int = 10 if grade_score >= 9.99 else clampi(int(floor(grade_score)), 1, 9)
	var limiting_factor: String = _describe_limiting_factor(
		final_int,
		worst_front,
		int(floor(_compute_cga_centering_cap(worst_front, worst_back, thresh))),
		centering_sub,
		corners_sub,
		edges_sub,
		surface_sub,
		max_scratch_sev,
		0.16
	)
	if is_pristine:
		limiting_factor = "Ninguno (Etiqueta Dorada PRISTINE 10)"
	elif grade_score >= 9.99 and worst_back > max_p_back:
		var bp_cga: int = roundi(worst_back * 100.0)
		limiting_factor = "GEM MINT 10 logrado (reverso %d/%d impide PRISTINE 10 ≤55/45)" % [bp_cga, 100 - bp_cga]

	var fp_cga: int = roundi(worst_front * 100.0)
	var bp_cga_disp: int = roundi(worst_back * 100.0)
	var notes: Array[String] = [
		"Escala moderna CGA: Pristine 10 (≤51/49 y ≤55/45 atrás) • Gem Mint 10 • Mint+ 9.5",
		"Medición Frente %d/%d • Reverso %d/%d (tolerante en micro-esquinas de fábrica)" % [fp_cga, 100 - fp_cga, bp_cga_disp, 100 - bp_cga_disp],
	]

	return {
		"company_code": company_code,
		"company_name": str(config.get("company_name", "Crystal Grading Authority")),
		"submission_fee_usd": float(config.get("submission_fee_usd", 10.0)),
		"liquidity_tier": str(config.get("liquidity_tier", "Volumen rápido + Especialista Misprints")),
		"prints_subgrades": bool(config.get("prints_subgrades", false)),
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
		"forensic_findings": notes,
	}


# =============================================================================
# 4. LGA — Criterio real TAG (Escaneo fotométrico 1000 pts DIG, corte exacto)
# =============================================================================

static func _score_lga_centering_axis(
	ratio: float,
	t_prist: float,
	t_10: float,
	t_9: float,
	t_8: float,
	t_7: float
) -> float:
	if ratio <= 0.50:
		return 10.0
	if ratio <= t_prist:
		return lerpf(10.0, 9.90, (ratio - 0.50) / maxf(t_prist - 0.50, 0.001))
	if ratio <= t_10:
		return lerpf(9.90, 9.52, (ratio - t_prist) / maxf(t_10 - t_prist, 0.001))
	if ratio <= t_9:
		return lerpf(9.45, 8.92, (ratio - t_10) / maxf(t_9 - t_10, 0.001))
	if ratio <= t_8:
		return lerpf(8.85, 7.92, (ratio - t_9) / maxf(t_8 - t_9, 0.001))
	if ratio <= t_7:
		return lerpf(7.85, 6.92, (ratio - t_8) / maxf(t_7 - t_8, 0.001))
	return clampf(6.85 - (ratio - t_7) * 28.0, 1.0, 6.85)


static func _evaluate_lga(condition: CardCondition, config: Dictionary) -> Dictionary:
	var company_code: String = str(config.get("company_code", "LGA"))
	var raw_thresh: Variant = config.get("centering_thresholds", {})
	var thresh: Dictionary = raw_thresh if raw_thresh is Dictionary else {}
	var raw_bands: Variant = config.get("score_bands", {})
	var bands: Dictionary = raw_bands if raw_bands is Dictionary else {}
	var raw_strict: Variant = config.get("strictness", {})
	var strict: Dictionary = raw_strict if raw_strict is Dictionary else {}

	var worst_front: float = condition.worst_centering_ratio()
	var worst_back: float = condition.worst_back_centering_ratio()
	var max_single_corner: float = condition.max_single_corner_wear()

	var corner_w_single: float = float(strict.get("single_corner_weight", 0.45))
	var corner_slope: float = float(strict.get("corner_wear_slope", 11.2))
	var edge_slope: float = float(strict.get("edge_wear_slope", 11.0))
	var surface_slope: float = float(strict.get("surface_wear_slope", 10.2))
	var misprint_pen: float = float(strict.get("misprint_penalty", 2.0)) if (condition.misprint_type == "holo_shift" or condition.misprint_type == "ink_error") else 0.0

	# Cortes algorítmicos estrictos de TAG (cero margen de "ojo humano") alineados con grading_config.json
	var p990_f: float = float(thresh.get("pristine_990_max_front", 0.515))
	var p990_b: float = float(thresh.get("pristine_990_max_back", 0.55))
	var g10_f: float = float(thresh.get("grade_10_max_centering", 0.55))
	var g10_b: float = float(thresh.get("grade_10_max_back_centering", 0.75))
	var g9_f: float = float(thresh.get("grade_9_max_centering", 0.60))
	var g9_b: float = float(thresh.get("grade_9_max_back_centering", 0.80))
	var g85_f: float = float(thresh.get("grade_8_5_max_centering", 0.625))
	var g8_f: float = float(thresh.get("grade_8_max_centering", 0.65))
	var g75_f: float = float(thresh.get("grade_7_5_max_centering", 0.675))
	var g7_f: float = float(thresh.get("grade_7_max_centering", 0.70))
	var g6_f: float = float(thresh.get("grade_6_max_centering", 0.78))

	# Centrado algorítmico continuo por tramos alineado a los umbrales de grading_config.json
	var front_ctr: float = _score_lga_centering_axis(worst_front, p990_f, g10_f, g9_f, g8_f, g7_f)
	var back_ctr: float = _score_lga_centering_axis(worst_back, p990_b, g10_b, g9_b, minf(0.90, g9_b + 0.06), minf(0.95, g9_b + 0.12))
	var centering_exact: float = minf(front_ctr, back_ctr)

	# Escaneo individual de simetría de 4 esquinas (TL, TR, BL, BR)
	var eff_corner: float = condition.corner_wear * (1.0 - corner_w_single) + max_single_corner * corner_w_single
	var corners_exact: float = clampf(10.0 - eff_corner * corner_slope, 1.0, 10.0)
	var edges_exact: float = clampf(10.0 - condition.edge_wear * edge_slope, 1.0, 10.0)

	# Topografía estereoscópica de rayones en milímetros × profundidad
	var max_scratch_sev: float = 0.0
	var scratch_mm_penalty: float = 0.0
	for s: Dictionary in condition.scratches:
		var mm_len: float = float(s.get("length", 0.12)) * 112.0
		var sev: float = float(s.get("severity", 0.0))
		max_scratch_sev = maxf(max_scratch_sev, sev)
		scratch_mm_penalty += mm_len * sev * 0.16

	var surface_exact: float = clampf(10.0 - (condition.get_effective_surface_wear() * surface_slope + scratch_mm_penalty + misprint_pen), 1.0, 10.0)

	var weighted_exact: float = _weighted_average(surface_exact, corners_exact, edges_exact, centering_exact, config)
	var lowest_exact: float = minf(minf(centering_exact, corners_exact), minf(edges_exact, surface_exact))
	var capped_exact: float = minf(weighted_exact, lowest_exact + 0.85)
	var score_1000: int = clampi(roundi(capped_exact * 100.0), 100, 1000)

	# Tabla oficial de conversión 1000 pts -> nota LGA (sin 9.5; medias notas desde 8.5 hacia abajo)
	var b_prist: int = int(bands.get("pristine_10", 990))
	var b_gem: int = int(bands.get("gem_mint_10", 950))
	var b_mint: int = int(bands.get("mint_9", 890))
	var b_85: int = int(bands.get("nm_mt_plus_8_5", 840))
	var b_8: int = int(bands.get("nm_mt_8", 790))
	var b_75: int = int(bands.get("nm_plus_7_5", 740))
	var b_7: int = int(bands.get("nm_7", 690))
	var b_6: int = int(bands.get("ex_mt_6", 590))

	if worst_front > p990_f or worst_back > p990_b or max_scratch_sev > 0.02 or lowest_exact < 9.85 or misprint_pen > 0.0:
		score_1000 = mini(score_1000, b_prist - 1)
	if worst_front > g10_f or worst_back > g10_b or max_scratch_sev >= 0.18 or lowest_exact < 9.48 or misprint_pen > 0.0:
		score_1000 = mini(score_1000, b_gem - 1)
	if worst_front > g9_f or worst_back > g9_b or misprint_pen > 0.0:
		score_1000 = mini(score_1000, b_mint - 1)
	if worst_front > g85_f:
		score_1000 = mini(score_1000, b_85 - 1)
	if worst_front > g8_f:
		score_1000 = mini(score_1000, b_8 - 1)
	if worst_front > g75_f:
		score_1000 = mini(score_1000, b_75 - 1)
	if worst_front > g7_f:
		score_1000 = mini(score_1000, b_7 - 1)
	if worst_front > g6_f:
		score_1000 = mini(score_1000, b_6 - 1)

	var int_grade: int = 1
	var grade_score: float = 1.0
	var is_pristine: bool = false
	var tier_name: String = ""
	if score_1000 >= b_prist:
		int_grade = 10
		grade_score = 10.0
		is_pristine = true
		tier_name = "PRISTINE 10"
	elif score_1000 >= b_gem:
		int_grade = 10
		grade_score = 10.0
		tier_name = "GEM MT 10"
	elif score_1000 >= b_mint:
		int_grade = 9
		grade_score = 9.0
		tier_name = "MINT 9"
	elif score_1000 >= b_85:
		int_grade = 8
		grade_score = 8.5
		tier_name = "NM-MT+ 8.5"
	elif score_1000 >= b_8:
		int_grade = 8
		grade_score = 8.0
		tier_name = "NM-MT 8"
	elif score_1000 >= b_75:
		int_grade = 7
		grade_score = 7.5
		tier_name = "NM+ 7.5"
	elif score_1000 >= b_7:
		int_grade = 7
		grade_score = 7.0
		tier_name = "NM 7"
	elif score_1000 >= b_6:
		int_grade = 6
		grade_score = 6.0
		tier_name = _vgs_label_for_score(6.0)
	else:
		# Escalera continua bajo ex_mt_6 (~98 pts por nota): 492–589 -> 5, 394–491 -> 4, ..., 100–197 -> 1
		int_grade = clampi(5 - int((b_6 - 1 - score_1000) / 98), 1, 5)
		grade_score = float(int_grade)
		tier_name = _vgs_label_for_score(grade_score)

	# Reporte forense DIG detallado
	var forensic: Array[String] = []
	var cx_l: float = condition.centering_x * 100.0
	var cx_r: float = (1.0 - condition.centering_x) * 100.0
	var cy_t: float = condition.centering_y * 100.0
	var cy_b: float = (1.0 - condition.centering_y) * 100.0
	var bx_l: float = condition.back_centering_x * 100.0
	var bx_r: float = (1.0 - condition.back_centering_x) * 100.0
	forensic.append("DIG Centrado Frente %.1f/%.1f (V %.1f/%.1f) | Reverso %.1f/%.1f" % [cx_l, cx_r, cy_t, cy_b, bx_l, bx_r])

	var worst_c_pts: int = clampi(roundi((10.0 - max_single_corner * corner_slope) * 100.0), 100, 1000)
	forensic.append("Simetría Esquinas: peor %s (%d/1000)" % [condition.worst_corner_name(), worst_c_pts])

	if condition.scratches.is_empty():
		forensic.append("Escaneo óptico: 0 micro-rayones detectados")
	else:
		for idx: int in range(condition.scratches.size()):
			var s: Dictionary = condition.scratches[idx]
			var raw_uv: Variant = s.get("uv", Vector2(0.5, 0.5))
			var uv: Vector2 = raw_uv if raw_uv is Vector2 else Vector2(0.5, 0.5)
			var mm_len: float = float(s.get("length", 0.12)) * 112.0
			var sev: float = float(s.get("severity", 0.2))
			var pt_loss: int = roundi(mm_len * sev * 16.0)
			forensic.append("Rayón #%d en (%d%%,%d%%) — %.0fmm (sev %.2f, -%d pts)" % [
				idx + 1,
				roundi(uv.x * 100.0),
				roundi(uv.y * 100.0),
				mm_len,
				sev,
				pt_loss,
			])

	var limiting_factor: String = _describe_limiting_factor(
		int_grade,
		worst_front,
		_compute_centering_cap(worst_front, config),
		centering_exact,
		corners_exact,
		edges_exact,
		surface_exact,
		max_scratch_sev,
		0.18
	)
	if is_pristine:
		limiting_factor = "Precisión láser máxima (%d/1000)" % score_1000
	elif misprint_pen > 0.0:
		limiting_factor = "Anomalía de impresión (%s) deducida algorítmicamente" % CardCondition.get_misprint_display_name(condition.misprint_type)

	var cert_number: String = _generate_cert_number(condition.defect_seed, company_code)

	return {
		"company_code": company_code,
		"company_name": str(config.get("company_name", "Laser Grading Authority")),
		"submission_fee_usd": float(config.get("submission_fee_usd", 20.0)),
		"liquidity_tier": str(config.get("liquidity_tier", "Nicho Perfeccionista — Escala 1000 pts")),
		"prints_subgrades": bool(config.get("prints_subgrades", false)),
		"grade": int_grade,
		"grade_score": grade_score,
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


# =============================================================================
# Helpers internos de evaluación real
# =============================================================================

static func _combine_vgs_subgrades(
	c_sub: float,
	cr_sub: float,
	ed_sub: float,
	sf_sub: float,
	config: Dictionary
) -> Dictionary:
	var arr: Array[float] = [c_sub, cr_sub, ed_sub, sf_sub]
	arr.sort()
	var s0: float = arr[0]
	var s1: float = arr[1]
	var s2: float = arr[2]
	var s3: float = arr[3]

	if s0 >= 10.0:
		return {
			"grade_score": 10.0,
			"is_black_label": true,
			"is_pristine": true,
			"label": "OBSIDIAN 10",
			"rule_note": "Regla VGS: 4 sub-notas en 10 → OBSIDIAN BLACK LABEL 10",
		}
	if s0 >= 9.5 and s1 >= 10.0 and s2 >= 10.0 and s3 >= 10.0:
		return {
			"grade_score": 10.0,
			"is_black_label": false,
			"is_pristine": true,
			"label": "PRISTINE 10",
			"rule_note": "Regla VGS: 3×10 + 1×9.5 → PRISTINE 10 (Placa Oro)",
		}
	if s0 >= 9.5:
		return {
			"grade_score": 9.5,
			"is_black_label": false,
			"is_pristine": false,
			"label": "GEM MINT 9.5",
			"rule_note": "Regla VGS: sub-nota mínima 9.5 (con ≥2 en 9.5) → GEM MINT 9.5",
		}

	var weighted: float = _weighted_average(sf_sub, cr_sub, ed_sub, c_sub, config)
	var cap: float = s0 + 0.5
	var rule_note: String = ""

	if is_equal_approx(s0, s1):
		# Ancla Doble Beckett: dos sub-notas empatadas en el mínimo anclan la nota final
		if s0 <= 8.0 and s2 >= s0 + 1.5 and s3 >= s0 + 1.5:
			cap = s0 + 0.5
			rule_note = "Regla Ancla Doble VGS: dos sub-notas en %s limitan el techo a %s" % [_format_grade_key(s0), _format_grade_key(cap)]
		else:
			cap = s0
			rule_note = "Regla Ancla Doble VGS: dos sub-notas en %s fijan la nota final en %s" % [_format_grade_key(s0), _format_grade_key(cap)]
	else:
		# Sub-nota única más baja: regla estándar +0.5 (o excepción +1.0 si las otras 3 superan por ≥2.0)
		var top3_avg: float = (s1 + s2 + s3) / 3.0
		if s0 <= 8.0 and s1 >= s0 + 1.5 and top3_avg >= s0 + 2.0:
			cap = s0 + 1.0
			rule_note = "Excepción VGS +1.0: única sub-nota baja (%s) compensada por 3 pilares altos" % _format_grade_key(s0)
		else:
			cap = s0 + 0.5
			rule_note = "Regla VGS +0.5: techo fijado en sub-nota mínima (%s) + 0.5" % _format_grade_key(s0)

	var final_score: float = clampf(minf(snappedf(weighted, 0.5), cap), 1.0, 9.5)
	return {
		"grade_score": final_score,
		"is_black_label": false,
		"is_pristine": false,
		"label": _vgs_label_for_score(final_score),
		"rule_note": rule_note,
	}


static func _eval_scratches(condition: CardCondition) -> Dictionary:
	var max_sev: float = 0.0
	var penalty: float = 0.0
	for scratch: Dictionary in condition.scratches:
		var sev: float = float(scratch.get("severity", 0.0))
		max_sev = maxf(max_sev, sev)
		penalty += sev * 3.5
	return {"max_sev": max_sev, "penalty": penalty}


static func _eval_scratches_eye_appeal(
	condition: CardCondition,
	art_mult: float,
	margin_mult: float
) -> Dictionary:
	var max_sev: float = 0.0
	var penalty: float = 0.0
	for scratch: Dictionary in condition.scratches:
		var sev: float = float(scratch.get("severity", 0.0))
		var raw_uv: Variant = scratch.get("uv", Vector2(0.5, 0.5))
		var uv: Vector2 = raw_uv if raw_uv is Vector2 else Vector2(0.5, 0.5)
		var in_art_box: bool = (uv.x >= 0.12 and uv.x <= 0.88 and uv.y >= 0.10 and uv.y <= 0.56)
		var zone_w: float = art_mult if in_art_box else margin_mult
		max_sev = maxf(max_sev, sev)
		penalty += sev * 3.5 * zone_w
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


static func _compute_back_centering_cap(worst_back: float, config: Dictionary) -> int:
	var raw_thresh: Variant = config.get("centering_thresholds", {})
	var thresh: Dictionary = raw_thresh if raw_thresh is Dictionary else {}
	var max_b10: float = float(thresh.get("grade_10_max_back_centering", 0.75))
	var max_b9: float = float(thresh.get("grade_9_max_back_centering", 0.80))
	var max_b8: float = float(thresh.get("grade_8_max_back_centering", 0.85))
	var max_b7: float = float(thresh.get("grade_7_max_back_centering", 0.90))

	if worst_back > max_b7:
		return 6
	if worst_back > max_b8:
		return 7
	if worst_back > max_b9:
		return 8
	if worst_back > max_b10:
		return 9
	return 10


static func _compute_cga_centering_cap(worst_front: float, worst_back: float, thresh: Dictionary) -> float:
	var f_cap: float = 10.0
	if worst_front > float(thresh.get("grade_6_max_centering", 0.78)):
		f_cap = 5.0
	elif worst_front > float(thresh.get("grade_7_max_centering", 0.70)):
		f_cap = 6.0
	elif worst_front > float(thresh.get("grade_7_5_max_centering", 0.675)):
		f_cap = 7.0
	elif worst_front > float(thresh.get("grade_8_max_centering", 0.65)):
		f_cap = 7.5
	elif worst_front > float(thresh.get("grade_8_5_max_centering", 0.625)):
		f_cap = 8.0
	elif worst_front > float(thresh.get("grade_9_max_centering", 0.60)):
		f_cap = 8.5
	elif worst_front > float(thresh.get("grade_9_5_max_centering", 0.575)):
		f_cap = 9.0
	elif worst_front > float(thresh.get("grade_10_max_centering", 0.55)):
		f_cap = 9.5

	var b_cap: float = 10.0
	if worst_back > 0.88:
		b_cap = 7.0
	elif worst_back > 0.83:
		b_cap = 8.0
	elif worst_back > float(thresh.get("grade_9_5_max_back_centering", 0.78)):
		b_cap = 9.0
	elif worst_back > float(thresh.get("grade_10_max_back_centering", 0.75)):
		b_cap = 9.5

	return minf(f_cap, b_cap)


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


static func _score_lenient_back_centering(worst_back: float) -> float:
	# En PSA y CGC estándar, hasta 75/25 en el reverso sigue entrando en rango Gem Mint (>= 9.5)
	if worst_back <= 0.75:
		return clampf(10.0 - maxf(0.0, worst_back - 0.55) * 2.4, 9.5, 10.0)
	if worst_back <= 0.80:
		return 9.5 - ((worst_back - 0.75) / 0.05) * 1.0
	if worst_back <= 0.85:
		return 8.5 - ((worst_back - 0.80) / 0.05) * 1.0
	return maxf(4.0, 7.5 - ((worst_back - 0.85) / 0.10) * 3.0)


static func _score_vgs_front_centering(worst_ratio: float, thresh: Dictionary) -> float:
	if worst_ratio <= float(thresh.get("sub_10_max_front", 0.512)):
		return 10.0
	if worst_ratio <= float(thresh.get("sub_9_5_max_front", 0.535)):
		return 9.5
	if worst_ratio <= float(thresh.get("sub_9_max_front", 0.565)):
		return 9.0
	if worst_ratio <= float(thresh.get("sub_8_5_max_front", 0.60)):
		return 8.5
	if worst_ratio <= float(thresh.get("sub_8_max_front", 0.64)):
		return 8.0
	if worst_ratio <= float(thresh.get("sub_7_5_max_front", 0.67)):
		return 7.5
	if worst_ratio <= float(thresh.get("sub_7_max_front", 0.70)):
		return 7.0
	return clampf(snappedf(6.5 - (worst_ratio - 0.70) * 20.0, 0.5), 1.0, 6.5)


static func _score_vgs_back_centering(worst_back: float, thresh: Dictionary) -> float:
	if worst_back <= float(thresh.get("sub_10_max_back", 0.55)):
		return 10.0
	if worst_back <= float(thresh.get("sub_9_5_max_back", 0.62)):
		return 9.5
	if worst_back <= float(thresh.get("sub_9_max_back", 0.68)):
		return 9.0
	if worst_back <= float(thresh.get("sub_8_5_max_back", 0.74)):
		return 8.5
	if worst_back <= float(thresh.get("sub_8_max_back", 0.80)):
		return 8.0
	return clampf(snappedf(7.5 - (worst_back - 0.80) * 18.0, 0.5), 1.0, 7.5)


static func _score_vgs_corners(eff_wear: float) -> float:
	if eff_wear <= 0.008:
		return 10.0
	if eff_wear <= 0.032:
		return 9.5
	if eff_wear <= 0.068:
		return 9.0
	if eff_wear <= 0.155:
		return 8.5
	if eff_wear <= 0.210:
		return 8.0
	return clampf(snappedf(10.0 - eff_wear * 11.5, 0.5), 1.0, 7.5)


static func _score_vgs_edges(wear: float) -> float:
	if wear <= 0.008:
		return 10.0
	if wear <= 0.035:
		return 9.5
	if wear <= 0.072:
		return 9.0
	if wear <= 0.145:
		return 8.5
	if wear <= 0.195:
		return 8.0
	return clampf(snappedf(10.0 - wear * 11.5, 0.5), 1.0, 7.5)


static func _score_vgs_surface(
	wear: float,
	max_scratch_sev: float,
	scratch_penalty: float,
	misprint_pen: float
) -> float:
	if wear <= 0.008 and max_scratch_sev <= 0.02 and misprint_pen <= 0.0:
		return 10.0
	if wear <= 0.030 and max_scratch_sev < 0.12 and misprint_pen <= 0.0:
		return 9.5
	return clampf(snappedf(10.0 - (wear * 11.0 + scratch_penalty * 1.15 + misprint_pen), 0.5), 1.0, 9.0)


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
	if score >= 6.49:
		return "EX-MT+ 6.5"
	if score >= 5.99:
		return "EX-MT 6"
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


static func crack_slab(
	card: CardInstance,
	has_precision_tool: bool,
	rng_seed: int
) -> Dictionary:
	if card == null or card.condition == null:
		return {"ok": false, "damaged": false, "reason": "Carta inválida."}
	if not card.is_graded and card.protection != "slabbed":
		return {"ok": false, "damaged": false, "reason": "Esta carta no está encapsulada en un Slab."}

	var prev_company: String = card.grading_company
	var prev_label: String = card.grade_label

	card.is_graded = false
	card.protection = "raw"
	card.grading_company = ""
	card.psa_grade = 0
	card.grade_score = 0.0
	card.score_1000 = 0
	card.is_black_label = false
	card.is_pristine = false
	card.is_error_certified = false
	card.misprint_tag = ""
	card.grade_label = ""
	card.cert_number = ""
	card.subgrade_report = {}

	var damaged: bool = false
	if not has_precision_tool:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = absi(rng_seed) ^ 0xC4AC75
		if rng.randf() < 0.25:
			damaged = true
			var c_add: float = rng.randf_range(0.012, 0.028)
			var e_add: float = rng.randf_range(0.016, 0.036)
			card.condition.corner_wear = clampf(card.condition.corner_wear + c_add, 0.0, 1.0)
			card.condition.edge_wear = clampf(card.condition.edge_wear + e_add, 0.0, 1.0)
			var updated: PackedFloat32Array = card.condition.corner_wear_per_corner.duplicate()
			while updated.size() < 4:
				updated.append(card.condition.corner_wear)
			var hit_idx: int = rng.randi_range(0, 3)
			updated[hit_idx] = clampf(updated[hit_idx] + c_add * 1.4, 0.0, 1.0)
			card.condition.corner_wear_per_corner = updated

	var msg: String = ""
	if has_precision_tool:
		msg = "Slab %s (%s) abierto con Cortador de Precisión: 0%% daño. Lista para re-gradear." % [prev_company, prev_label]
	elif damaged:
		msg = "Slab %s abierto a mano: ligero roce en borde/esquina al extraer la carta." % prev_company
	else:
		msg = "Slab %s (%s) abierto limpiamente sin daños. Lista para re-gradear." % [prev_company, prev_label]

	return {
		"ok": true,
		"damaged": damaged,
		"prev_company": prev_company,
		"prev_label": prev_label,
		"reason": msg,
	}


static func clean_card_surface(card: CardInstance) -> Dictionary:
	if card == null or card.condition == null:
		return {"ok": false, "removed_dust": 0.0, "reason": "Carta inválida."}
	if card.is_graded or card.protection == "slabbed":
		return {"ok": false, "removed_dust": 0.0, "reason": "No puedes limpiar una carta dentro de un Slab."}
	if card.condition.surface_dust <= 0.001:
		return {"ok": false, "removed_dust": 0.0, "reason": "La superficie ya está libre de polvo."}

	var removed: float = card.condition.surface_dust
	card.condition.surface_dust = 0.0
	return {
		"ok": true,
		"removed_dust": removed,
		"reason": "Superficie limpiada con microfibra (-%.1f%% polvo superficial)." % (removed * 100.0),
	}


static func _build_authenticity_rejection(condition: CardCondition, config: Dictionary) -> Dictionary:
	var company_code: String = str(config.get("company_code", "PCA"))
	var flag: String = condition.authenticity_flag
	var is_fake: bool = (flag == "counterfeit")
	var lbl: String = "NO AUTÉNTICA — FALSIFICACIÓN" if is_fake else "RECHAZADA — TINTA ALTERADA"
	var reason: String = (
		"Falsificación detectada: ausencia de sello de seguridad UV y cartulina con blanqueador óptico"
		if is_fake else
		"Carta alterada con tinta/plumón en bordes detectada bajo espectroscopia UV"
	)
	return {
		"rejected_authenticity": true,
		"authenticity_flag": flag,
		"company_code": company_code,
		"company_name": str(config.get("company_name", "Certificadora")),
		"submission_fee_usd": float(config.get("submission_fee_usd", 15.0)),
		"liquidity_tier": "Rechazada (sin encapsular)",
		"prints_subgrades": false,
		"grade": 0,
		"grade_score": 0.0,
		"display_grade": "RECHAZADA",
		"score_1000": 0,
		"is_black_label": false,
		"is_pristine": false,
		"is_error_certified": false,
		"misprint_tag": "",
		"label": lbl,
		"cert_number": "",
		"subgrades": {
			"centering": 0.0,
			"corners": 0.0,
			"edges": 0.0,
			"surface": 0.0,
		},
		"limiting_factor": reason,
		"forensic_findings": [
			"RECHAZO DE AUTENTICIDAD (%s): devuelta sin encapsular ($0.00 valor de mercado)." % company_code,
			reason,
		],
	}


static func build_loupe_observation(
	card: CardInstance,
	uv_active: bool = false,
	has_uv_pro: bool = false
) -> Dictionary:
	if card == null or card.condition == null:
		return {
			"front_ratio_str": "50/50",
			"back_ratio_str": "50/50",
			"centering_verdict": "Sin datos de condición.",
			"surface_verdict": "",
			"misprint_kind": "",
			"scratch_count": 0,
			"surface_dust": 0.0,
			"has_dust": false,
			"uv_verdict": "",
			"authenticity_alert": "",
		}

	var cond: CardCondition = card.condition
	var fx: int = roundi(maxf(cond.centering_x, 1.0 - cond.centering_x) * 100.0)
	var fy: int = roundi(maxf(cond.centering_y, 1.0 - cond.centering_y) * 100.0)
	var bx: int = roundi(maxf(cond.back_centering_x, 1.0 - cond.back_centering_x) * 100.0)
	var by: int = roundi(maxf(cond.back_centering_y, 1.0 - cond.back_centering_y) * 100.0)
	var worst_f: float = cond.worst_centering_ratio()
	var worst_b: float = cond.worst_back_centering_ratio()
	var mp: String = cond.detect_misprint_kind()

	var front_str: String = "%d/%d H • %d/%d V" % [fx, 100 - fx, fy, 100 - fy]
	var back_str: String = "%d/%d H • %d/%d V" % [bx, 100 - bx, by, 100 - by]

	var eligible_10: Array[String] = []
	if mp == "factory_miscut" or mp == "holo_shift" or mp == "ink_error":
		eligible_10.append("CGA ERROR 10")
	else:
		if worst_f <= 0.512 and worst_b <= 0.55:
			eligible_10.append("VGS Sub-10")
		elif worst_f <= 0.535 and worst_b <= 0.62:
			eligible_10.append("VGS 9.5")
		if worst_f <= 0.55 and worst_b <= 0.75:
			eligible_10.append("LGA 10")
			eligible_10.append("PCA 10")
			eligible_10.append("CGA 10")

	var ctr_verdict: String = "Apto centrado: %s" % ", ".join(eligible_10) if not eligible_10.is_empty() else "Centrado fuera de rango 10 (máx. 8–9)"

	var worst_corner: float = cond.max_single_corner_wear()
	var corner_txt: String = "Esquinas limpias"
	if worst_corner >= 0.08:
		corner_txt = "Blanqueo visible en esquinas"
	elif worst_corner >= 0.038:
		corner_txt = "Micro-punto en esquina (PCA baja a 9)"

	var edge_txt: String = "Bordes limpios" if cond.edge_wear < 0.035 else ("Leve roce en borde" if cond.edge_wear < 0.09 else "Desgaste visible en bordes")

	var sc_cnt: int = cond.scratches.size()
	var pl_cnt: int = 0
	for s_it: Dictionary in cond.scratches:
		if CardCondition.is_axis_aligned_print_line(s_it):
			pl_cnt += 1
	var sc_txt: String = "0 rayones"
	if sc_cnt > 0:
		if pl_cnt == sc_cnt:
			sc_txt = "%d print line(s) de imprenta (rayón fino)" % sc_cnt
		else:
			sc_txt = "%d rayón(es) bajo luz" % sc_cnt
	if cond.surface_dust >= 0.01:
		sc_txt += " • POLVO LIMPIABLE (%.0f%%)" % (cond.surface_dust * 100.0)
	if mp == "factory_miscut":
		sc_txt += " • CORTE DESPLAZADO (Misprint CGA)"
	elif mp == "holo_shift":
		sc_txt += " • HOLO CORRIDO (Misprint CGA)"
	elif mp == "ink_error":
		sc_txt += " • ERROR DE TINTA (Misprint CGA)"

	var uv_verdict: String = "Enciende Luz UV [U] para autenticar sello y bordes."
	var auth_alert: String = ""
	if uv_active:
		if has_uv_pro:
			if cond.authenticity_flag == "counterfeit":
				uv_verdict = "ESCÁNER UV PRO: ¡FALSIFICACIÓN! Sin anillo UV + trama bootleg."
				auth_alert = "counterfeit"
			elif cond.authenticity_flag == "altered_ink":
				uv_verdict = "ESCÁNER UV PRO: ¡TINTA ALTERADA! Fluorescencia de plumón en bordes."
				auth_alert = "altered_ink"
			else:
				uv_verdict = "ESCÁNER UV PRO: Sello UV Dekimon auténtico verificado ✓"
		else:
			uv_verdict = "Luz UV [U] activa: gira la carta y revisa el anillo cian y bordes magenta."

	return {
		"front_ratio_str": front_str,
		"back_ratio_str": back_str,
		"centering_verdict": ctr_verdict,
		"surface_verdict": "%s • %s • %s" % [corner_txt, edge_txt, sc_txt],
		"misprint_kind": mp,
		"scratch_count": sc_cnt,
		"surface_dust": cond.surface_dust,
		"has_dust": cond.surface_dust >= 0.01,
		"uv_verdict": uv_verdict,
		"authenticity_alert": auth_alert,
	}
