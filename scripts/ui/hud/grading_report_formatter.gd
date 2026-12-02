class_name GradingReportFormatter
extends RefCounted
## Convierte el diccionario de reporte de gradeo en los textos del panel oficial según la certificadora.


## Devuelve {title, badge, subgrades, factor, value}.
static func format(report: Dictionary) -> Dictionary:
	var co_code: String = str(report.get("company_code", "PCA"))
	var co_name: String = str(report.get("company_name", "Premier Card Authenticators"))
	var label: String = str(report.get("label", ""))
	var cert: String = str(report.get("cert_number", ""))
	var raw_subs: Variant = report.get("subgrades", {})
	var subs: Dictionary = raw_subs if raw_subs is Dictionary else {}
	var factor: String = str(report.get("limiting_factor", "Ninguno"))
	var raw_val: float = float(report.get("raw_value_usd", 0.0))
	var slab_val: float = float(report.get("estimated_value_usd", 0.0))
	var fee_usd: float = float(report.get("submission_fee_usd", 15.0))
	var liq: String = str(report.get("liquidity_tier", ""))

	if bool(report.get("rejected_authenticity", false)):
		return {
			"title": "RECHAZO DE AUTENTICIDAD %s" % co_code,
			"badge": "%s  •  SIN ENCAPSULAR" % label,
			"subgrades": "Certificación denegada por departamento forense UV.\nLa carta se devuelve suelta (valor de mercado $0.00).",
			"factor": "Motivo: %s" % factor,
			"value": "Tarifa retenida: $%.0f  |  Valor de mercado: $0.00" % fee_usd,
		}

	var factor_lines: String = "Factor: %s" % factor
	var raw_forensic: Variant = report.get("forensic_findings", [])
	if raw_forensic is Array:
		for line: Variant in (raw_forensic as Array):
			factor_lines += "\n• %s" % str(line)
	if not liq.is_empty():
		factor_lines += "\nLiquidez: %s" % liq

	return {
		"title": "REPORTE OFICIAL %s — %s" % [co_code, co_name.to_upper()],
		"badge": "%s  •  Cert #%s" % [label, cert],
		"subgrades": _format_subgrades(co_code, subs, report),
		"factor": factor_lines,
		"value": "Tarifa: $%.0f  |  Raw: $%.2f → Slab: $%.2f" % [fee_usd, raw_val, slab_val],
	}


static func _format_subgrades(co_code: String, subs: Dictionary, report: Dictionary) -> String:
	var sub_c: float = float(subs.get("centering", 10.0))
	var sub_cr: float = float(subs.get("corners", 10.0))
	var sub_ed: float = float(subs.get("edges", 10.0))
	var sub_sf: float = float(subs.get("surface", 10.0))

	match co_code:
		"VGS":
			return "Sub-notas Oficiales VGS:\nCentrado: %s  |  Esquinas: %s\nBordes: %s    |  Superficie: %s" % [
				format_grade_number(sub_c),
				format_grade_number(sub_cr),
				format_grade_number(sub_ed),
				format_grade_number(sub_sf),
			]
		"LGA":
			return "Ranking Algorítmico DIG: %d / 1000 pts\nCTR %d • CRN %d • EDG %d • SRF %d" % [
				int(report.get("score_1000", 0)),
				roundi(sub_c * 100.0),
				roundi(sub_cr * 100.0),
				roundi(sub_ed * 100.0),
				roundi(sub_sf * 100.0),
			]
		"CGA":
			var cga_head: String = "Escala moderna CGA (medias notas, sin sub-notas impresas)"
			if bool(report.get("is_error_certified", false)):
				cga_head = "CGA Especialista en Errores: %s" % str(report.get("misprint_tag", "ERROR"))
			return "%s\nDiagnóstico interno — CTR %.1f | CRN %.1f | EDG %.1f | SRF %.1f" % [
				cga_head, sub_c, sub_cr, sub_ed, sub_sf,
			]
		_:
			return "Escala entera PCA (sin sub-notas impresas • Eye Appeal)\nDiagnóstico interno — CTR %.1f | CRN %.1f | EDG %.1f | SRF %.1f" % [
				sub_c, sub_cr, sub_ed, sub_sf,
			]


static func format_grade_number(val: float) -> String:
	if is_equal_approx(val, roundf(val)):
		return str(int(roundf(val)))
	return "%.1f" % val
