class_name SlabLabelRenderer
extends RefCounted
## Renderiza las etiquetas oficiales diferenciadas de PCA, VGS (4 sub-notas / Black Label), CGA (Cristal / Error) y LGA (Láser 1000 pts).

const TEX_W: int = 360
const TEX_H: int = 108


static func build_and_apply_label(
	owner_node: Node,
	card_def: CardDefinition,
	card_inst: CardInstance,
	value_usd: float,
	front_label_mat: StandardMaterial3D
) -> void:
	if front_label_mat == null or card_def == null or card_inst == null:
		return

	if DisplayServer.get_name() == "headless" or owner_node == null or not owner_node.is_inside_tree():
		front_label_mat.albedo_texture = _build_cpu_label_texture(card_inst)
		return

	_bake_via_subviewport(owner_node, card_def, card_inst, value_usd, front_label_mat)


static func _build_cpu_label_texture(card_inst: CardInstance) -> ImageTexture:
	var w: int = TEX_W / 2
	var h: int = TEX_H / 2
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var code: String = card_inst.grading_company.to_upper()
	match code:
		"VGS":
			if card_inst.is_black_label:
				img.fill(Color("#09090B"))
				img.fill_rect(Rect2i(4, 4, w - 8, h - 8), Color("#18181B"))
			else:
				img.fill(Color("#D4A034") if card_inst.grade_score >= 9.5 else Color("#CBD5E1"))
		"CGA":
			img.fill(Color("#059669") if card_inst.is_error_certified else Color("#0E7490"))
			img.fill_rect(Rect2i(6, 6, w - 12, h - 12), Color("#E0F2FE"))
		"LGA":
			img.fill(Color(0.85, 0.95, 1.0, 0.22))
			img.fill_rect(Rect2i(6, 6, w - 12, 3), Color(0.95, 0.99, 1.0, 0.85))
		_:
			var border_col: Color = Color("#D97706") if card_inst.psa_grade >= 10 else Color("#C81E1E")
			img.fill(border_col)
			img.fill_rect(Rect2i(6, 6, w - 12, h - 12), Color("#FAF8F4"))
	return ImageTexture.create_from_image(img)


static func _bake_via_subviewport(
	owner_node: Node,
	card_def: CardDefinition,
	card_inst: CardInstance,
	value_usd: float,
	front_label_mat: StandardMaterial3D
) -> void:
	var is_lga: bool = card_inst.grading_company.to_upper() == "LGA"
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(TEX_W, TEX_H)
	vp.disable_3d = true
	vp.transparent_bg = is_lga
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	var canvas: SlabLabelCanvas = SlabLabelCanvas.new()
	canvas.setup(card_def, card_inst, value_usd)
	vp.add_child(canvas)
	owner_node.add_child(vp)

	front_label_mat.albedo_texture = vp.get_texture()

	var tree: SceneTree = owner_node.get_tree()
	if tree == null:
		return
	await tree.process_frame
	await tree.process_frame

	if is_instance_valid(vp) and is_instance_valid(owner_node):
		var vp_tex: ViewportTexture = vp.get_texture()
		if vp_tex != null:
			var img: Image = vp_tex.get_image()
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				if is_instance_valid(front_label_mat):
					front_label_mat.albedo_texture = ImageTexture.create_from_image(img)
		vp.queue_free()


class SlabLabelCanvas extends Control:
	var _def: CardDefinition = null
	var _inst: CardInstance = null
	var _val_usd: float = 0.0

	func setup(card_def: CardDefinition, card_inst: CardInstance, value_usd: float) -> void:
		_def = card_def
		_inst = card_inst
		_val_usd = value_usd
		custom_minimum_size = Vector2(TEX_W, TEX_H)
		size = Vector2(TEX_W, TEX_H)

	func _draw() -> void:
		if _def == null or _inst == null:
			return
		var code: String = _inst.grading_company.to_upper()
		match code:
			"VGS":
				_draw_vgs_label()
			"CGA":
				_draw_cga_label()
			"LGA":
				_draw_lga_label()
			_:
				_draw_pca_label()

	func _draw_pca_label() -> void:
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)
		var is_gem_10: bool = (_inst.psa_grade >= 10)

		var outer_col: Color = Color("#C81E1E")
		var trim_col: Color = Color("#D97706") if is_gem_10 else Color("#991B1B")

		draw_rect(Rect2(0.0, 0.0, w, h), outer_col, true)
		draw_rect(Rect2(4.0, 4.0, w - 8.0, h - 8.0), trim_col, false, 2.5)

		var inner: Rect2 = Rect2(8.0, 8.0, w - 16.0, h - 16.0)
		draw_rect(inner, Color("#FAF8F4"), true)
		draw_rect(inner, Color("#CBD5E1"), false, 1.0)

		var top_band: Rect2 = Rect2(inner.position.x, inner.position.y, inner.size.x, 18.0)
		draw_rect(top_band, Color("#0F172A"), true)
		_draw_top(font, Vector2(top_band.position.x + 8.0, top_band.position.y + 3.0), "PCA • PREMIER CARD AUTHENTICATORS", 9, Color("#FDE047") if is_gem_10 else Color("#F8FAFC"))
		_draw_top(font, Vector2(top_band.position.x, top_band.position.y + 3.0), "$%.2f" % _val_usd, 10, Color("#86EFAC"), HORIZONTAL_ALIGNMENT_RIGHT, top_band.size.x - 8.0)

		var left_x: float = inner.position.x + 10.0
		_draw_top(font, Vector2(left_x, inner.position.y + 23.0), "AETHERKIN GPR  #%s" % _def.collector_number, 10, Color("#475569"))
		_draw_top(font, Vector2(left_x, inner.position.y + 37.0), _def.name.to_upper(), 14, Color("#0F172A"))
		_draw_top(font, Vector2(left_x, inner.position.y + 55.0), _inst.finish.to_upper().replace("_", " "), 10, Color("#334155"))

		_draw_barcode(font, left_x, inner.position.y + 70.0, Color("#0F172A"))

		var grade_box: Rect2 = Rect2(inner.end.x - 94.0, inner.position.y + 22.0, 86.0, 64.0)
		draw_rect(grade_box, Color("#111827") if is_gem_10 else Color("#FFFFFF"), true)
		draw_rect(grade_box, trim_col if is_gem_10 else outer_col, false, 2.5)

		var title_only: String = _inst.grade_label.replace(" %d" % _inst.psa_grade, "")
		_draw_top(font, Vector2(grade_box.position.x, grade_box.position.y + 6.0), title_only, 11, Color("#FDE047") if is_gem_10 else outer_col, HORIZONTAL_ALIGNMENT_CENTER, grade_box.size.x)
		_draw_top(font, Vector2(grade_box.position.x, grade_box.position.y + 20.0), str(_inst.psa_grade), 32, Color("#FFFFFF") if is_gem_10 else Color("#0F172A"), HORIZONTAL_ALIGNMENT_CENTER, grade_box.size.x)

	func _draw_vgs_label() -> void:
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)
		var is_black: bool = _inst.is_black_label
		var is_gold: bool = (not is_black) and (_inst.grade_score >= 9.49 or _inst.psa_grade >= 10)

		var bg_col: Color = Color("#09090B") if is_black else (Color("#D6A73E") if is_gold else Color("#CBD5E1"))
		var accent_col: Color = Color("#FBBF24") if is_black else (Color("#78350F") if is_gold else Color("#1E293B"))
		var text_main: Color = Color("#FEF08A") if is_black else Color("#0F172A")
		var text_sub: Color = Color("#D4D4D8") if is_black else Color("#1E293B")

		draw_rect(Rect2(0.0, 0.0, w, h), bg_col, true)
		draw_rect(Rect2(3.0, 3.0, w - 6.0, h - 6.0), accent_col, false, 3.0)
		draw_rect(Rect2(8.0, 8.0, w - 16.0, h - 16.0), accent_col, false, 1.0)

		# Cabecera VGS
		var header_txt: String = "VGS • BLACK LABEL OBSIDIAN" if is_black else "VGS • VANGUARD GRADING SERVICES"
		_draw_top(font, Vector2(14.0, 12.0), header_txt, 10, accent_col if is_black else Color("#0F172A"))
		_draw_top(font, Vector2(14.0, 12.0), "$%.2f" % _val_usd, 10, Color("#86EFAC") if is_black else Color("#065F46"), HORIZONTAL_ALIGNMENT_RIGHT, w - 28.0)

		# Info carta izquierda
		_draw_top(font, Vector2(14.0, 29.0), _def.name.to_upper(), 13, text_main)
		_draw_top(font, Vector2(14.0, 46.0), "#%s  %s" % [_def.collector_number, _inst.finish.to_upper().replace("_", " ")], 9, text_sub)
		_draw_top(font, Vector2(14.0, 62.0), "CERT #%s" % _inst.cert_number, 9, text_sub)

		# Cuadrícula 2x2 oficial de 4 sub-notas (estilo BGS)
		var subs: Dictionary = _inst.subgrade_report
		var sc: String = _fmt_sub(float(subs.get("centering", 10.0)))
		var scr: String = _fmt_sub(float(subs.get("corners", 10.0)))
		var se: String = _fmt_sub(float(subs.get("edges", 10.0)))
		var ssf: String = _fmt_sub(float(subs.get("surface", 10.0)))

		var grid_rect: Rect2 = Rect2(14.0, 74.0, 236.0, 22.0)
		draw_rect(grid_rect, Color(0.0, 0.0, 0.0, 0.35 if is_black else 0.14), true)
		draw_rect(grid_rect, accent_col, false, 1.0)
		var sub_line: String = "CTR %s   CRN %s   EDG %s   SRF %s" % [sc, scr, se, ssf]
		_draw_top(font, Vector2(grid_rect.position.x + 6.0, grid_rect.position.y + 5.0), sub_line, 9, text_main)

		# Caja derecha de grado
		var g_box: Rect2 = Rect2(w - 98.0, 26.0, 84.0, 70.0)
		draw_rect(g_box, Color("#000000") if is_black else Color(1.0, 1.0, 1.0, 0.45), true)
		draw_rect(g_box, accent_col, false, 2.5)
		var top_lbl: String = "OBSIDIAN" if is_black else ("PRISTINE" if _inst.is_pristine else "GEM MINT" if _inst.grade_score >= 9.49 else "VGS")
		var num_str: String = _fmt_sub(_inst.grade_score if _inst.grade_score > 0.0 else float(_inst.psa_grade))
		_draw_top(font, Vector2(g_box.position.x, g_box.position.y + 7.0), top_lbl, 10, accent_col if is_black else Color("#0F172A"), HORIZONTAL_ALIGNMENT_CENTER, g_box.size.x)
		_draw_top(font, Vector2(g_box.position.x, g_box.position.y + 23.0), num_str, 30, text_main, HORIZONTAL_ALIGNMENT_CENTER, g_box.size.x)

	func _draw_cga_label() -> void:
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)
		var is_err: bool = _inst.is_error_certified
		var is_prist: bool = _inst.is_pristine

		var bg_top: Color = Color("#0F172A") if is_prist else (Color("#064E3B") if is_err else Color("#0C4A6E"))
		var bg_bot: Color = Color("#1E293B") if is_prist else (Color("#065F46") if is_err else Color("#0284C7"))
		var border_col: Color = Color("#FBBF24") if (is_prist or is_err) else Color("#38BDF8")

		draw_rect(Rect2(0.0, 0.0, w, h * 0.52), bg_top, true)
		draw_rect(Rect2(0.0, h * 0.52, w, h * 0.48), bg_bot, true)
		draw_rect(Rect2(3.0, 3.0, w - 6.0, h - 6.0), border_col, false, 3.0)

		var inner_card: Rect2 = Rect2(10.0, 26.0, w - 108.0, 72.0)
		draw_rect(inner_card, Color("#111827") if is_prist else Color("#F0F9FF"), true)

		var title_txt: String = "CGA • CRYSTAL GRADING AUTHORITY"
		if is_err:
			title_txt = "CGA • ERROR CERTIFICADO (%s)" % _inst.misprint_tag
		_draw_top(font, Vector2(12.0, 7.0), title_txt, 10, Color("#FDE047") if (is_prist or is_err) else Color("#E0F2FE"))
		_draw_top(font, Vector2(12.0, 7.0), "$%.2f" % _val_usd, 10, Color("#86EFAC"), HORIZONTAL_ALIGNMENT_RIGHT, w - 24.0)

		var txt_col: Color = Color("#FEF08A") if is_prist else Color("#0F172A")
		var sub_col: Color = Color("#CBD5E1") if is_prist else Color("#334155")
		_draw_top(font, Vector2(inner_card.position.x + 8.0, inner_card.position.y + 6.0), _def.name.to_upper(), 13, txt_col)
		_draw_top(font, Vector2(inner_card.position.x + 8.0, inner_card.position.y + 24.0), "AETHERKIN #%s • %s" % [_def.collector_number, _inst.finish.to_upper().replace("_", " ")], 9, sub_col)
		if is_err:
			var err_pill: Rect2 = Rect2(inner_card.position.x + 8.0, inner_card.position.y + 42.0, 152.0, 20.0)
			draw_rect(err_pill, Color("#D97706"), true)
			_draw_top(font, Vector2(err_pill.position.x + 6.0, err_pill.position.y + 4.0), "MISPRINT: %s" % _inst.misprint_tag, 9, Color("#FFFFFF"))
		else:
			_draw_top(font, Vector2(inner_card.position.x + 8.0, inner_card.position.y + 46.0), "CERT #%s" % _inst.cert_number, 10, sub_col)

		var g_box: Rect2 = Rect2(w - 92.0, 26.0, 82.0, 72.0)
		draw_rect(g_box, Color("#09090B") if is_prist else Color("#FFFFFF"), true)
		draw_rect(g_box, border_col, false, 2.5)
		var g_title: String = "PRISTINE" if is_prist else ("ERROR" if is_err else "CRYSTAL")
		var g_num: String = _fmt_sub(_inst.grade_score if _inst.grade_score > 0.0 else float(_inst.psa_grade))
		_draw_top(font, Vector2(g_box.position.x, g_box.position.y + 7.0), g_title, 10, Color("#FBBF24") if is_prist else (Color("#059669") if is_err else Color("#0284C7")), HORIZONTAL_ALIGNMENT_CENTER, g_box.size.x)
		_draw_top(font, Vector2(g_box.position.x, g_box.position.y + 24.0), g_num, 30, Color("#FDE047") if is_prist else Color("#0F172A"), HORIZONTAL_ALIGNMENT_CENTER, g_box.size.x)

	func _draw_lga_label() -> void:
		# Fondo 100% transparente — grabado láser blanco/hielo directamente sobre el acrílico transparente
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)
		var frost_glass: Color = Color(0.75, 0.90, 1.0, 0.16)
		var etch_white: Color = Color(0.96, 0.99, 1.0, 0.96)
		var etch_cyan: Color = Color(0.42, 0.88, 1.0, 0.92)

		draw_rect(Rect2(2.0, 2.0, w - 4.0, h - 4.0), frost_glass, true)
		draw_rect(Rect2(3.0, 3.0, w - 6.0, h - 6.0), etch_cyan, false, 2.0)
		draw_line(Vector2(10.0, 24.0), Vector2(w - 10.0, 24.0), Color(0.75, 0.94, 1.0, 0.55), 1.2)

		_draw_top(font, Vector2(12.0, 6.0), "LGA // LASER GRADING AUTHORITY", 10, etch_cyan)
		_draw_top(font, Vector2(12.0, 6.0), "CERT #%s" % _inst.cert_number, 10, etch_white, HORIZONTAL_ALIGNMENT_RIGHT, w - 24.0)

		# Matriz QR / Data-Matrix láser procedural a la izquierda
		var qr_x: float = 14.0
		var qr_y: float = 34.0
		draw_rect(Rect2(qr_x, qr_y, 52.0, 52.0), etch_white, false, 1.5)
		var hval: int = absi(_inst.cert_number.hash())
		for r: int in range(6):
			for c: int in range(6):
				if ((hval >> ((r * 6 + c) % 24)) & 1) == 1:
					draw_rect(Rect2(qr_x + 4.0 + float(c) * 7.4, qr_y + 4.0 + float(r) * 7.4, 5.5, 5.5), etch_white, true)

		# Datos forenses grabados en el centro
		_draw_top(font, Vector2(76.0, 33.0), _def.name.to_upper(), 13, etch_white)
		_draw_top(font, Vector2(76.0, 50.0), "GPR #%s • %s" % [_def.collector_number, _inst.finish.to_upper().replace("_", " ")], 9, etch_cyan)
		var cond: CardCondition = _inst.condition
		var cx_p: int = roundi(cond.centering_x * 100.0) if cond != null else 50
		var cy_p: int = roundi(cond.centering_y * 100.0) if cond != null else 50
		_draw_top(font, Vector2(76.0, 66.0), "LASER CTR %d/%d • V %d/%d" % [cx_p, 100 - cx_p, cy_p, 100 - cy_p], 9, etch_white)
		_draw_top(font, Vector2(76.0, 81.0), "VAL EST: $%.2f" % _val_usd, 9, Color("#86EFAC"))

		# Bloque láser derecho de 1000 puntos
		var s_box: Rect2 = Rect2(w - 104.0, 30.0, 92.0, 68.0)
		draw_rect(s_box, Color(0.04, 0.10, 0.18, 0.42), true)
		draw_rect(s_box, etch_cyan, false, 2.0)
		var tier_lbl: String = "PRISTINE 10" if _inst.is_pristine else ("GEM MT 10" if _inst.psa_grade >= 10 else "GRADE %d" % _inst.psa_grade)
		_draw_top(font, Vector2(s_box.position.x, s_box.position.y + 6.0), tier_lbl, 9, etch_cyan, HORIZONTAL_ALIGNMENT_CENTER, s_box.size.x)
		_draw_top(font, Vector2(s_box.position.x, s_box.position.y + 20.0), str(_inst.score_1000), 28, etch_white, HORIZONTAL_ALIGNMENT_CENTER, s_box.size.x)
		_draw_top(font, Vector2(s_box.position.x, s_box.position.y + 52.0), "/ 1000 PTS", 9, etch_cyan, HORIZONTAL_ALIGNMENT_CENTER, s_box.size.x)

	func _draw_barcode(font: Font, start_x: float, bar_y: float, bar_col: Color) -> void:
		var seed_hash: int = absi(_inst.cert_number.hash())
		var bx: float = start_x
		for k: int in range(28):
			var bw: float = 2.0 if ((seed_hash >> (k % 16)) & 1) == 0 else 3.5
			if k % 2 == 0:
				draw_rect(Rect2(bx, bar_y, bw, 14.0), bar_col, true)
			bx += bw + 1.5
		_draw_top(font, Vector2(bx + 8.0, bar_y + 1.0), "CERT #%s" % _inst.cert_number, 10, bar_col)

	func _fmt_sub(v: float) -> String:
		if is_equal_approx(v, roundf(v)):
			return str(int(roundf(v)))
		return "%.1f" % v

	func _draw_top(
		font: Font,
		pos: Vector2,
		txt: String,
		font_size: int,
		col: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
		width: float = -1.0
	) -> void:
		var baseline_y: float = pos.y + font.get_ascent(font_size)
		draw_string(font, Vector2(pos.x, baseline_y), txt, align, width, font_size, col)
