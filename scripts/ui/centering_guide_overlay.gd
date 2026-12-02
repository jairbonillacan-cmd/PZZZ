class_name CenteringGuideOverlay
extends Control
## Plantilla translúcida multiprecisión (PCA/VGS/CGA/LGA) escalada al zoom macro y lado frontal/reverso.

var company_code: String = "PCA"
var zoom_ratio: float = 0.0
var pan_offset: Vector2 = Vector2.ZERO
var is_back_side: bool = false
var ratio_hint: String = ""
var is_full_art: bool = false
var current_dist: float = CardInspectionController.DIST_DEFAULT


func configure_overlay(
	p_company_code: String,
	p_zoom_ratio: float,
	p_pan_offset: Vector2,
	p_is_back_side: bool,
	p_ratio_hint: String = "",
	p_is_full_art: bool = false,
	p_dist: float = -1.0
) -> void:
	var norm_co: String = p_company_code.strip_edges().to_upper()
	if norm_co.is_empty():
		norm_co = "PCA"
	company_code = norm_co
	zoom_ratio = clampf(p_zoom_ratio, 0.0, 1.0)
	pan_offset = p_pan_offset
	is_back_side = p_is_back_side
	ratio_hint = p_ratio_hint
	is_full_art = p_is_full_art
	current_dist = p_dist if p_dist > 0.01 else lerpf(CardInspectionController.DIST_DEFAULT, CardInspectionController.DIST_MACRO, zoom_ratio)
	queue_redraw()


static func get_company_tolerance_ratio(co: String, back_side: bool) -> float:
	match co.strip_edges().to_upper():
		"VGS":
			return 0.55 if back_side else 0.512
		"CGA":
			return 0.75 if back_side else 0.55
		"LGA":
			return 0.75 if back_side else 0.55
		_:
			return 0.75 if back_side else 0.55


func compute_projected_card_height(viewport_h: float, fov_deg: float = 62.0) -> float:
	var denom: float = maxf(0.001, 2.0 * current_dist * tan(deg_to_rad(clampf(fov_deg, 25.0, 110.0) * 0.5)))
	return (CardMeshBuilder.CARD_HEIGHT / denom) * viewport_h


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var active_fov: float = 62.0
	var vp: Viewport = get_viewport()
	if vp != null:
		var cam: Camera3D = vp.get_camera_3d()
		if cam != null:
			active_fov = cam.fov
	var denom: float = maxf(0.001, 2.0 * current_dist * tan(deg_to_rad(clampf(active_fov, 25.0, 110.0) * 0.5)))
	var px_per_meter: float = size.y / denom
	var pan_px_scale: float = clampf(zoom_ratio / 0.4, 0.0, 1.0) * px_per_meter
	var cx: float = size.x * 0.5 - pan_offset.x * pan_px_scale
	var cy: float = size.y * 0.5 + pan_offset.y * pan_px_scale

	# Escala óptica real (1/dist + FOV activo) sincronizada con carta 3D / slab
	var outer_h: float = CardMeshBuilder.CARD_HEIGHT * px_per_meter
	var outer_w: float = outer_h * (CardMeshBuilder.CARD_WIDTH / CardMeshBuilder.CARD_HEIGHT)
	var outer_rect: Rect2 = Rect2(cx - outer_w * 0.5, cy - outer_h * 0.5, outer_w, outer_h)

	# Borde ideal 50/50 (17px en full-art / 24px en estándar sobre 512x714)
	var border_px: float = 17.0 if is_full_art else 24.0
	var border_x: float = outer_w * (border_px / 512.0)
	var border_y: float = outer_h * (border_px / 714.0)
	var ideal_inner: Rect2 = Rect2(
		outer_rect.position.x + border_x,
		outer_rect.position.y + border_y,
		outer_rect.size.x - border_x * 2.0,
		outer_rect.size.y - border_y * 2.0
	)

	# Tolerancia adaptada por certificadora y cara (alineada a grading_config.json)
	var tol_ratio: float = get_company_tolerance_ratio(company_code, is_back_side)
	var col_outer: Color = Color(0.22, 0.85, 1.0, 0.68)
	var col_ideal: Color = Color(0.98, 0.84, 0.32, 0.78)
	var col_tol: Color = Color(1.0, 0.42, 0.42, 0.58)
	var caption: String = ""

	match company_code:
		"VGS":
			col_ideal = Color(0.99, 0.82, 0.25, 0.86)
			col_tol = Color(0.96, 0.62, 0.16, 0.74)
			caption = "GUÍA VGS (%s)  |  Dorado: 50/50 Black Label  |  Ámbar: Límite Sub-10 (%s)" % [
				"REVERSO" if is_back_side else "FRENTE",
				"55/45" if is_back_side else "51/49",
			]
		"CGA":
			col_ideal = Color(0.98, 0.84, 0.32, 0.85)
			col_tol = Color(0.20, 0.85, 0.60, 0.68)
			caption = "GUÍA CGA (%s)  |  Dorado: Pristine 50/50  |  Esmeralda: Gem Mint (%s)" % [
				"REVERSO" if is_back_side else "FRENTE",
				"75/25" if is_back_side else "55/45",
			]
		"LGA":
			col_outer = Color(0.30, 0.92, 1.0, 0.80)
			col_ideal = Color(0.98, 0.88, 0.42, 0.86)
			col_tol = Color(0.38, 0.75, 1.0, 0.72)
			caption = "RETÍCULA LÁSER LGA (%s)  |  Dorado: Pristine 990+ (%s)  |  Cian: Gem 10 (%s)" % [
				"REVERSO" if is_back_side else "FRENTE",
				"55/45" if is_back_side else "51.5/48.5",
				"75/25" if is_back_side else "55/45",
			]
		_:
			caption = "GUÍA PCA (%s)  |  Dorado: 50/50  |  Rojo: Límite GEM MT 10 (%s)" % [
				"REVERSO" if is_back_side else "FRENTE",
				"75/25" if is_back_side else "55/45",
			]

	var margin_scale: float = clampf(1.0 - (tol_ratio - 0.50) * 2.0, 0.30, 1.0)
	var tol_x: float = border_x * margin_scale
	var tol_y: float = border_y * margin_scale
	var tol_rect: Rect2 = Rect2(
		outer_rect.position.x + tol_x,
		outer_rect.position.y + tol_y,
		outer_rect.size.x - tol_x * 2.0,
		outer_rect.size.y - tol_y * 2.0
	)

	draw_rect(outer_rect, col_outer, false, 2.0)
	draw_rect(ideal_inner, col_ideal, false, 1.6)
	draw_rect(tol_rect, col_tol, false, 1.4)
	if company_code == "LGA":
		var pr_ratio: float = 0.55 if is_back_side else 0.515
		var pr_scale: float = clampf(1.0 - (pr_ratio - 0.50) * 2.0, 0.30, 1.0)
		var pr_x: float = border_x * pr_scale
		var pr_y: float = border_y * pr_scale
		var pr_rect: Rect2 = Rect2(
			outer_rect.position.x + pr_x,
			outer_rect.position.y + pr_y,
			outer_rect.size.x - pr_x * 2.0,
			outer_rect.size.y - pr_y * 2.0
		)
		draw_rect(pr_rect, Color(0.98, 0.88, 0.42, 0.65), false, 1.2)

	# Ejes centrales de alineación + marcas graduadas LGA
	draw_line(Vector2(cx, outer_rect.position.y - 16.0), Vector2(cx, outer_rect.position.y + 18.0), col_outer, 1.5)
	draw_line(Vector2(cx, outer_rect.end.y - 18.0), Vector2(cx, outer_rect.end.y + 16.0), col_outer, 1.5)
	draw_line(Vector2(outer_rect.position.x - 16.0, cy), Vector2(outer_rect.position.x + 18.0, cy), col_outer, 1.5)
	draw_line(Vector2(outer_rect.end.x - 18.0, cy), Vector2(outer_rect.end.x + 16.0, cy), col_outer, 1.5)

	if company_code == "LGA":
		for tick_i: int in range(1, 5):
			var frac: float = float(tick_i) * 0.2
			var tx: float = outer_rect.position.x + outer_rect.size.x * frac
			var ty_tick: float = outer_rect.position.y + outer_rect.size.y * frac
			draw_line(Vector2(tx, outer_rect.position.y - 5.0), Vector2(tx, outer_rect.position.y + 5.0), col_tol, 1.2)
			draw_line(Vector2(outer_rect.position.x - 5.0, ty_tick), Vector2(outer_rect.position.x + 5.0, ty_tick), col_tol, 1.2)

	var ty: float = maxf(26.0, outer_rect.position.y - 24.0) + font.get_ascent(13)
	draw_string(font, Vector2(size.x * 0.5 - 320.0, ty), caption, HORIZONTAL_ALIGNMENT_CENTER, 640.0, 13, Color(1.0, 0.96, 0.84, 0.92))

	if not ratio_hint.is_empty():
		var by_pos: float = minf(size.y - 110.0, outer_rect.end.y + 14.0) + font.get_ascent(13)
		draw_string(font, Vector2(size.x * 0.5 - 360.0, by_pos), ratio_hint, HORIZONTAL_ALIGNMENT_CENTER, 720.0, 13, Color(0.58, 0.95, 0.78, 0.95))
