class_name CardFaceRenderer
extends RefCounted
## Compone las texturas del frente y el reverso de las cartas de Dokimon TCG.

const TEX_W: int = CardLayoutMetrics.TEX_WIDTH
const TEX_H: int = CardLayoutMetrics.TEX_HEIGHT
const BACK_ART: Texture2D = preload("res://assets/cards/dokimon_card_back.png")
const BACK_BORDER_COLOR: Color = Color("#132246")

static var _in_flight_fronts: Dictionary = {}
static var _in_flight_front_placeholders: Dictionary = {}
static var _in_flight_backs: Dictionary = {}


static func clear_caches() -> void:
	_in_flight_fronts.clear()
	_in_flight_front_placeholders.clear()
	_in_flight_backs.clear()


static func build_and_apply_textures(
	owner_node: Node,
	card_def: CardDefinition,
	card_inst: CardInstance,
	front_mat: Material,
	back_mat: Material
) -> void:
	var cond: CardCondition = card_inst.condition if (card_inst != null and card_inst.condition != null) else CardCondition.new()
	var front_key: String = CardRenderCache.build_front_key(card_def, card_inst)
	var back_key: String = CardRenderCache.build_back_key(card_def, cond)

	var cached_front: ImageTexture = CardRenderCache.get_front(front_key)
	var cached_back: ImageTexture = CardRenderCache.get_back(back_key)
	if cached_front != null:
		_assign_albedo_texture(front_mat, cached_front)
	if cached_back != null:
		_assign_albedo_texture(back_mat, cached_back)
	if cached_front != null and cached_back != null:
		return

	if DisplayServer.get_name() == "headless" or owner_node == null or not owner_node.is_inside_tree():
		var cpu_textures: Dictionary = build_cpu_preview_textures(card_def, card_inst)
		var f_tex: Variant = cpu_textures.get("front", null)
		var b_tex: Variant = cpu_textures.get("back", null)
		if cached_front == null and f_tex is ImageTexture:
			var f_img_tex: ImageTexture = f_tex
			CardRenderCache.put_front(front_key, f_img_tex)
			_assign_albedo_texture(front_mat, f_img_tex)
		if cached_back == null and b_tex is ImageTexture:
			var b_img_tex: ImageTexture = b_tex
			CardRenderCache.put_back(back_key, b_img_tex)
			_assign_albedo_texture(back_mat, b_img_tex)
		return

	_bake_via_subviewports(
		owner_node,
		card_def,
		card_inst,
		front_mat,
		back_mat,
		front_key,
		back_key,
		cached_front == null,
		cached_back == null
	)


static func apply_front_to_texture_rect(
	owner_node: Node,
	card_def: CardDefinition,
	card_inst: CardInstance,
	target_rect: TextureRect
) -> void:
	if card_def == null or target_rect == null or not is_instance_valid(target_rect):
		return

	var front_key: String = CardRenderCache.build_front_key(card_def, card_inst)
	target_rect.set_meta("preview_key", front_key)

	var cached_front: ImageTexture = CardRenderCache.get_front(front_key)
	if cached_front != null:
		target_rect.texture = cached_front
		return

	if DisplayServer.get_name() == "headless" or owner_node == null or not owner_node.is_inside_tree():
		var img_tex: ImageTexture = build_cpu_front_texture(card_def, card_inst)
		if img_tex != null:
			CardRenderCache.put_front(front_key, img_tex)
			if is_instance_valid(target_rect):
				target_rect.texture = img_tex
		return

	_bake_front_for_ui_rect(owner_node, card_def, card_inst, front_key, target_rect)


static func _bake_front_for_ui_rect(
	owner_node: Node,
	card_def: CardDefinition,
	card_inst: CardInstance,
	front_key: String,
	target_rect: TextureRect
) -> void:
	var tree: SceneTree = owner_node.get_tree() if owner_node != null else null
	if tree == null or tree.root == null:
		return
	if is_instance_valid(target_rect) and target_rect.texture == null:
		var ph: ImageTexture = _get_or_create_in_flight_placeholder(front_key, card_def, card_inst)
		if ph != null:
			target_rect.texture = ph
	if _in_flight_fronts.has(front_key):
		(_in_flight_fronts[front_key] as Array).append({"rect": target_rect, "key": front_key})
		return
	_in_flight_fronts[front_key] = [{"rect": target_rect, "key": front_key}]

	var cond: CardCondition = card_inst.condition if (card_inst != null and card_inst.condition != null) else CardCondition.new()
	var metrics: Dictionary = CardLayoutMetrics.compute(card_def, cond)

	var vp_front: SubViewport = SubViewport.new()
	vp_front.size = Vector2i(TEX_W, TEX_H)
	vp_front.disable_3d = true
	vp_front.transparent_bg = false
	vp_front.msaa_2d = Viewport.MSAA_4X
	vp_front.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	vp_front.render_target_update_mode = SubViewport.UPDATE_ONCE
	var front_canvas: FrontCanvas = FrontCanvas.new()
	front_canvas.setup(card_def, card_inst, metrics)
	vp_front.add_child(front_canvas)
	tree.root.add_child(vp_front)

	await tree.process_frame
	await tree.process_frame

	var baked_tex: ImageTexture = CardRenderCache.get_front(front_key)
	if baked_tex == null and is_instance_valid(vp_front):
		await CardRenderCache.wait_for_readback_slot(tree)
		if is_instance_valid(vp_front):
			var f_vp_tex: ViewportTexture = vp_front.get_texture()
			if f_vp_tex != null:
				var f_img: Image = f_vp_tex.get_image()
				if f_img != null and not f_img.is_empty():
					f_img.generate_mipmaps()
					baked_tex = ImageTexture.create_from_image(f_img)
					CardRenderCache.put_front(front_key, baked_tex)
	if is_instance_valid(vp_front):
		vp_front.queue_free()

	var waiters: Array = _in_flight_fronts.get(front_key, []) as Array
	_in_flight_fronts.erase(front_key)
	_in_flight_front_placeholders.erase(front_key)
	if baked_tex != null:
		_deliver_front_texture(waiters, baked_tex)


static func _get_or_create_in_flight_placeholder(
	front_key: String,
	card_def: CardDefinition,
	card_inst: CardInstance
) -> ImageTexture:
	var existing: Variant = _in_flight_front_placeholders.get(front_key, null)
	if existing is ImageTexture:
		return existing as ImageTexture
	var ph: ImageTexture = build_cpu_front_texture(card_def, card_inst)
	if ph != null and not front_key.is_empty():
		_in_flight_front_placeholders[front_key] = ph
	return ph


static func build_cpu_front_texture(card_def: CardDefinition, card_inst: CardInstance) -> ImageTexture:
	var cond: CardCondition = card_inst.condition if (card_inst != null and card_inst.condition != null) else CardCondition.new()
	var metrics: Dictionary = CardLayoutMetrics.compute(card_def, cond)
	var scale_div: int = 2
	var w: int = maxi(1, TEX_W / scale_div)
	var h: int = maxi(1, TEX_H / scale_div)
	var inv: float = 1.0 / float(scale_div)

	var front_img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var border_col: Color = Color("#F2C14E") if card_def.art_layout == "full_art_gold" else Color("#C8D0DC")
	front_img.fill(border_col)

	var raw_fi: Variant = metrics.get("front_inner_rect", Rect2())
	var fi: Rect2 = raw_fi if raw_fi is Rect2 else Rect2()
	var fi_ri: Rect2i = _scale_rect(fi, inv, w, h)
	if fi_ri.size.x > 0 and fi_ri.size.y > 0:
		front_img.fill_rect(fi_ri, card_def.palette_primary.darkened(0.35))

	var raw_art: Variant = metrics.get("art_rect", fi)
	var art: Rect2 = raw_art if raw_art is Rect2 else fi
	var art_ri: Rect2i = _scale_rect(art, inv, w, h)
	if art_ri.size.x > 0 and art_ri.size.y > 0:
		front_img.fill_rect(art_ri, card_def.palette_secondary)
	return ImageTexture.create_from_image(front_img)


static func build_cpu_preview_textures(card_def: CardDefinition, card_inst: CardInstance) -> Dictionary:
	var cond: CardCondition = card_inst.condition if (card_inst != null and card_inst.condition != null) else CardCondition.new()
	var metrics: Dictionary = CardLayoutMetrics.compute(card_def, cond)
	var scale_div: int = 2
	var w: int = maxi(1, TEX_W / scale_div)
	var h: int = maxi(1, TEX_H / scale_div)
	var inv: float = 1.0 / float(scale_div)

	var back_img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	back_img.fill(BACK_BORDER_COLOR)
	var back_inner: Rect2 = metrics["back_inner_rect"]
	var print_rect: Rect2i = _scale_rect(back_inner, inv, w, h)
	var print_art: Image = BACK_ART.get_image()
	print_art.convert(back_img.get_format())
	print_art.resize(print_rect.size.x, print_rect.size.y, Image.INTERPOLATE_LANCZOS)
	back_img.blit_rect(print_art, Rect2i(Vector2i.ZERO, print_rect.size), print_rect.position)

	return {
		"front": build_cpu_front_texture(card_def, card_inst),
		"back": ImageTexture.create_from_image(back_img),
	}


static func _deliver_front_texture(waiters: Array, tex: ImageTexture) -> void:
	for w_v: Variant in waiters:
		if not (w_v is Dictionary):
			continue
		var w_d: Dictionary = w_v
		var mat_v: Variant = w_d.get("mat", null)
		if mat_v is Material and is_instance_valid(mat_v):
			_assign_albedo_texture(mat_v as Material, tex)
		var rect_v: Variant = w_d.get("rect", null)
		if rect_v is TextureRect and is_instance_valid(rect_v):
			var tr: TextureRect = rect_v as TextureRect
			if str(tr.get_meta("preview_key", "")) == str(w_d.get("key", "")):
				tr.texture = tex


static func _bake_via_subviewports(
	owner_node: Node,
	card_def: CardDefinition,
	card_inst: CardInstance,
	front_mat: Material,
	back_mat: Material,
	front_key: String,
	back_key: String,
	need_front: bool,
	need_back: bool
) -> void:
	var tree: SceneTree = owner_node.get_tree() if owner_node != null else null
	if tree == null or tree.root == null:
		return
	var cond: CardCondition = card_inst.condition if (card_inst != null and card_inst.condition != null) else CardCondition.new()
	var metrics: Dictionary = CardLayoutMetrics.compute(card_def, cond)

	var vp_front: SubViewport = null
	var spawn_front: bool = false
	if need_front:
		_assign_albedo_texture(front_mat, _get_or_create_in_flight_placeholder(front_key, card_def, card_inst))
		if _in_flight_fronts.has(front_key):
			(_in_flight_fronts[front_key] as Array).append({"mat": front_mat})
		else:
			_in_flight_fronts[front_key] = [{"mat": front_mat}]
			spawn_front = true
			vp_front = SubViewport.new()
			vp_front.size = Vector2i(TEX_W, TEX_H)
			vp_front.disable_3d = true
			vp_front.transparent_bg = false
			vp_front.msaa_2d = Viewport.MSAA_4X
			vp_front.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
			vp_front.render_target_update_mode = SubViewport.UPDATE_ONCE
			var front_canvas: FrontCanvas = FrontCanvas.new()
			front_canvas.setup(card_def, card_inst, metrics)
			vp_front.add_child(front_canvas)
			tree.root.add_child(vp_front)

	var vp_back: SubViewport = null
	var spawn_back: bool = false
	if need_back:
		_assign_albedo_texture(back_mat, BACK_ART)
		if _in_flight_backs.has(back_key):
			(_in_flight_backs[back_key] as Array).append(back_mat)
		else:
			_in_flight_backs[back_key] = [back_mat]
			spawn_back = true
			vp_back = SubViewport.new()
			vp_back.size = Vector2i(TEX_W, TEX_H)
			vp_back.disable_3d = true
			vp_back.transparent_bg = false
			vp_back.msaa_2d = Viewport.MSAA_4X
			vp_back.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
			vp_back.render_target_update_mode = SubViewport.UPDATE_ONCE
			var back_canvas: BackCanvas = BackCanvas.new()
			var back_inner: Rect2 = metrics["back_inner_rect"]
			back_canvas.setup(back_inner)
			vp_back.add_child(back_canvas)
			tree.root.add_child(vp_back)

	if not spawn_front and not spawn_back:
		return

	await tree.process_frame
	await tree.process_frame

	if spawn_front:
		var baked_f: ImageTexture = CardRenderCache.get_front(front_key)
		if baked_f == null and vp_front != null and is_instance_valid(vp_front):
			await CardRenderCache.wait_for_readback_slot(tree)
			if is_instance_valid(vp_front):
				var f_vp_tex: ViewportTexture = vp_front.get_texture()
				if f_vp_tex != null:
					var f_img: Image = f_vp_tex.get_image()
					if f_img != null and not f_img.is_empty():
						f_img.generate_mipmaps()
						baked_f = ImageTexture.create_from_image(f_img)
						CardRenderCache.put_front(front_key, baked_f)
		if vp_front != null and is_instance_valid(vp_front):
			vp_front.queue_free()
		var f_waiters: Array = _in_flight_fronts.get(front_key, []) as Array
		_in_flight_fronts.erase(front_key)
		_in_flight_front_placeholders.erase(front_key)
		if baked_f != null:
			_deliver_front_texture(f_waiters, baked_f)

	if spawn_back:
		var baked_b: ImageTexture = CardRenderCache.get_back(back_key)
		if baked_b == null and vp_back != null and is_instance_valid(vp_back):
			await CardRenderCache.wait_for_readback_slot(tree)
			if is_instance_valid(vp_back):
				var b_vp_tex: ViewportTexture = vp_back.get_texture()
				if b_vp_tex != null:
					var b_img: Image = b_vp_tex.get_image()
					if b_img != null and not b_img.is_empty():
						b_img.generate_mipmaps()
						baked_b = ImageTexture.create_from_image(b_img)
						CardRenderCache.put_back(back_key, baked_b)
		if vp_back != null and is_instance_valid(vp_back):
			vp_back.queue_free()
		var b_waiters: Array = _in_flight_backs.get(back_key, []) as Array
		_in_flight_backs.erase(back_key)
		if baked_b != null:
			for bm_v: Variant in b_waiters:
				if bm_v is Material and is_instance_valid(bm_v):
					_assign_albedo_texture(bm_v as Material, baked_b)


static func _assign_albedo_texture(mat: Material, tex: Texture2D) -> void:
	if mat == null or tex == null:
		return
	if mat is ShaderMaterial:
		var smat: ShaderMaterial = mat
		smat.set_shader_parameter("albedo_tex", tex)
	elif mat is StandardMaterial3D:
		var std_mat: StandardMaterial3D = mat
		std_mat.albedo_texture = tex


static func _scale_rect(rect: Rect2, scale: float, max_w: int, max_h: int) -> Rect2i:
	var x0: int = clampi(roundi(rect.position.x * scale), 0, max_w)
	var y0: int = clampi(roundi(rect.position.y * scale), 0, max_h)
	var x1: int = clampi(roundi((rect.position.x + rect.size.x) * scale), 0, max_w)
	var y1: int = clampi(roundi((rect.position.y + rect.size.y) * scale), 0, max_h)
	return Rect2i(x0, y0, maxi(0, x1 - x0), maxi(0, y1 - y0))


static func _element_color(element: String) -> Color:
	match element:
		"fire":
			return Color("#D94826")
		"water":
			return Color("#2274C8")
		"grass":
			return Color("#2B8E51")
		"electric":
			return Color("#E2A914")
		"psychic":
			return Color("#7E4BE0")
		"metal":
			return Color("#6B7A8C")
		"dragon":
			return Color("#A46D1B")
	return Color("#8C96A5")


static func _element_short(element: String) -> String:
	match element:
		"fire":
			return "FUE"
		"water":
			return "AGU"
		"grass":
			return "PLA"
		"electric":
			return "ELE"
		"psychic":
			return "PSI"
		"metal":
			return "MET"
		"dragon":
			return "DRA"
		"fighting":
			return "LUC"
		"darkness":
			return "OSC"
		"none", "":
			return "—"
	return "INC"


static func _set_badge_for_def(card_def: CardDefinition) -> String:
	if card_def == null:
		return "GPR"
	match card_def.set_id:
		"set_02_abyss":
			return "EAB"
		"set_vintage_1999":
			return "ORI 1ST"
	return "GPR"


static func _rarity_symbol(rarity: String) -> String:
	match rarity:
		"common":
			return "●"
		"uncommon":
			return "◆"
		"holo_rare":
			return "★"
		"double_rare_ex":
			return "★★ EX"
		"illustration_rare":
			return "★ IR"
		"hyper_rare_gold":
			return "★★★ HR"
	return "●"


static func _draw_text_top(
	canvas: Control,
	font: Font,
	top_pos: Vector2,
	text: String,
	font_size: int,
	color: Color,
	alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	width: float = -1.0
) -> void:
	var baseline_y: float = top_pos.y + font.get_ascent(font_size)
	canvas.draw_string(font, Vector2(top_pos.x, baseline_y), text, alignment, width, font_size, color)


static func _draw_element_emblem(canvas: Control, center: Vector2, radius: float, element: String) -> void:
	var base_col: Color = _element_color(element)
	canvas.draw_circle(center, radius, Color("#0F172A"))
	canvas.draw_circle(center, radius - 2.0, base_col)
	canvas.draw_circle(center - Vector2(radius * 0.25, radius * 0.25), radius * 0.35, base_col.lightened(0.45))

	var inner_col: Color = Color(1.0, 1.0, 1.0, 0.92)
	match element:
		"fire":
			var pts: PackedVector2Array = PackedVector2Array([
				center + Vector2(0.0, -radius * 0.55),
				center + Vector2(radius * 0.42, radius * 0.15),
				center + Vector2(0.0, radius * 0.52),
				center + Vector2(-radius * 0.42, radius * 0.15),
			])
			canvas.draw_colored_polygon(pts, inner_col)
		"electric":
			var pts: PackedVector2Array = PackedVector2Array([
				center + Vector2(radius * 0.15, -radius * 0.58),
				center + Vector2(-radius * 0.32, 0.05 * radius),
				center + Vector2(radius * 0.05, 0.05 * radius),
				center + Vector2(-radius * 0.15, radius * 0.58),
				center + Vector2(radius * 0.34, -0.05 * radius),
				center + Vector2(-radius * 0.04, -0.05 * radius),
			])
			canvas.draw_colored_polygon(pts, inner_col)
		"water":
			var pts: PackedVector2Array = PackedVector2Array([
				center + Vector2(0.0, -radius * 0.56),
				center + Vector2(radius * 0.42, radius * 0.18),
				center + Vector2(0.0, radius * 0.52),
				center + Vector2(-radius * 0.42, radius * 0.18),
			])
			canvas.draw_colored_polygon(pts, inner_col)
		_:
			canvas.draw_circle(center, radius * 0.34, inner_col)


class FrontCanvas extends Control:
	var _def: CardDefinition = null
	var _inst: CardInstance = null
	var _metrics: Dictionary = {}

	func setup(card_def: CardDefinition, card_inst: CardInstance, metrics: Dictionary) -> void:
		_def = card_def
		_inst = card_inst
		_metrics = metrics
		custom_minimum_size = Vector2(TEX_W, TEX_H)
		size = Vector2(TEX_W, TEX_H)

	func _draw() -> void:
		if _def == null:
			return

		var font: Font = ThemeDB.fallback_font
		var is_full: bool = bool(_metrics.get("is_full_art", false))
		var is_gold: bool = (_def.art_layout == "full_art_gold")
		var is_ex: bool = (_def.art_layout == "ex_dynamic_frame")
		var is_vintage: bool = (_def.set_id == "set_vintage_1999")
		var is_abyss: bool = (_def.set_id == "set_02_abyss")
		var raw_inner: Variant = _metrics.get("front_inner_rect", Rect2(24, 24, 464, 666))
		var inner: Rect2 = raw_inner if raw_inner is Rect2 else Rect2(24, 24, 464, 666)
		var raw_header: Variant = _metrics.get("header_rect", Rect2())
		var header_rect: Rect2 = raw_header if raw_header is Rect2 else Rect2()
		var raw_art: Variant = _metrics.get("art_rect", Rect2())
		var art_rect: Rect2 = raw_art if raw_art is Rect2 else Rect2()
		var raw_body: Variant = _metrics.get("body_rect", Rect2())
		var body_rect: Rect2 = raw_body if raw_body is Rect2 else Rect2()
		var raw_footer: Variant = _metrics.get("footer_rect", Rect2())
		var footer_rect: Rect2 = raw_footer if raw_footer is Rect2 else Rect2()

		var outer_col: Color = Color("#E7B842") if is_gold else (Color("#D9B25F") if is_vintage else (Color("#8B9BB4") if is_abyss else Color("#C8D0DC")))
		var elem_col: Color = CardFaceRenderer._element_color(_def.element)

		# 1. Borde exterior completo de la carta
		draw_rect(Rect2(0.0, 0.0, float(TEX_W), float(TEX_H)), outer_col, true)
		draw_rect(Rect2(1.0, 1.0, float(TEX_W) - 2.0, float(TEX_H) - 2.0), outer_col.darkened(0.22), false, 2.0)

		# 2. Fondo del área interior desplazada según centering_x / centering_y
		if is_full:
			_draw_creature_scene(inner, _def, true)
			var panel_bg: Color = Color(0.07, 0.08, 0.13, 0.72) if not is_gold else Color(0.16, 0.11, 0.04, 0.76)
			draw_rect(Rect2(header_rect.position.x - 6.0, header_rect.position.y - 4.0, header_rect.size.x + 12.0, header_rect.size.y + 8.0), panel_bg, true)
			draw_rect(Rect2(body_rect.position.x - 6.0, body_rect.position.y - 8.0, body_rect.size.x + 12.0, body_rect.size.y + 12.0), panel_bg, true)
			draw_rect(Rect2(footer_rect.position.x - 6.0, footer_rect.position.y - 4.0, footer_rect.size.x + 12.0, footer_rect.size.y + 8.0), panel_bg, true)
		else:
			var body_bg: Color = elem_col.lerp(Color("#1A202C"), 0.25)
			draw_rect(inner, body_bg, true)
			# Textura sutil en bandas diagonales para el cuerpo de carta
			var band_col: Color = Color(1.0, 1.0, 1.0, 0.05)
			for i: int in range(-4, 14):
				var bx: float = inner.position.x + float(i) * 44.0
				draw_line(Vector2(bx, inner.position.y), Vector2(bx - 120.0, inner.position.y + inner.size.y), band_col, 14.0)

			# Marco biselado de ilustración
			var frame_outer: Rect2 = art_rect.grow(5.0)
			draw_rect(frame_outer, Color("#D8DEE9") if not is_ex else Color("#F59E0B"), true)
			_draw_creature_scene(art_rect, _def, false)
			draw_rect(art_rect, Color("#1E293B"), false, 2.5)

			if is_ex:
				# Destellos dinámicos EX atravesando las esquinas del marco
				var slash_col: Color = Color("#FDE047")
				draw_line(art_rect.position + Vector2(-8.0, 18.0), art_rect.position + Vector2(46.0, -8.0), slash_col, 5.0)
				draw_line(art_rect.end + Vector2(8.0, -18.0), art_rect.end + Vector2(-46.0, 8.0), slash_col, 5.0)

			# Cinta de especie debajo del marco de arte
			var title_bar: Rect2 = Rect2(art_rect.position.x + 8.0, art_rect.position.y + art_rect.size.y + 7.0, art_rect.size.x - 16.0, 20.0)
			draw_rect(title_bar, Color(0.95, 0.96, 0.98, 0.88), true)
			CardFaceRenderer._draw_text_top(
				self,
				font,
				Vector2(title_bar.position.x, title_bar.position.y + 3.0),
				"%s  •  N.º %s" % [_def.title, _def.collector_number],
				12,
				Color("#1E293B"),
				HORIZONTAL_ALIGNMENT_CENTER,
				title_bar.size.x
			)

		# Re-dibujar borde limpio alrededor de inner para asegurar nitidez contra el corte exterior
		_redraw_outer_border_mask(inner, outer_col)
		draw_rect(inner, Color("#111827") if not is_gold else Color("#FFF3C4"), false, 2.5)

		# 3. Cabecera: Etapa + Nombre + HP + Emblema Elemental
		var text_col: Color = Color("#F8FAFC")
		var stage_rect: Rect2 = Rect2(header_rect.position.x, header_rect.position.y + 10.0, 78.0, 24.0)
		draw_rect(stage_rect, Color("#0F172A"), true)
		draw_rect(stage_rect, Color("#94A3B8"), false, 1.5)
		CardFaceRenderer._draw_text_top(
			self,
			font,
			Vector2(stage_rect.position.x, stage_rect.position.y + 4.0),
			_def.stage.to_upper(),
			11,
			Color("#E2E8F0"),
			HORIZONTAL_ALIGNMENT_CENTER,
			stage_rect.size.x
		)

		var hp_str: String = "PS %d" % _def.hp
		var hp_w: float = font.get_string_size(hp_str, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20).x
		var max_name_w: float = maxf(80.0, header_rect.size.x - 88.0 - 42.0 - hp_w - 10.0)
		var name_sz: int = 24
		while name_sz > 14 and font.get_string_size(_def.name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, name_sz).x > max_name_w:
			name_sz -= 1
		CardFaceRenderer._draw_text_top(
			self,
			font,
			Vector2(header_rect.position.x + 88.0, header_rect.position.y + 6.0 + float(24 - name_sz) * 0.45),
			_def.name,
			name_sz,
			text_col,
			HORIZONTAL_ALIGNMENT_LEFT,
			max_name_w
		)

		CardFaceRenderer._draw_text_top(
			self,
			font,
			Vector2(header_rect.position.x, header_rect.position.y + 9.0),
			hp_str,
			20,
			Color("#FEF08A") if is_gold or is_ex else text_col,
			HORIZONTAL_ALIGNMENT_RIGHT,
			header_rect.size.x - 42.0
		)
		CardFaceRenderer._draw_element_emblem(
			self,
			Vector2(header_rect.position.x + header_rect.size.x - 18.0, header_rect.position.y + 22.0),
			16.0,
			_def.element
		)

		# 4. Caja de Ataques
		if not is_full:
			draw_rect(body_rect, Color(0.97, 0.98, 1.0, 0.90), true)
			draw_rect(body_rect, Color("#CBD5E1"), false, 2.0)

		var atk_text_col: Color = text_col if is_full else Color("#0F172A")
		var atk_sub_col: Color = Color("#CBD5E1") if is_full else Color("#475569")
		var cur_y: float = body_rect.position.y + 16.0

		for atk: Dictionary in _def.attacks:
			var raw_costs: Variant = atk.get("energy_cost", [])
			var cost_x: float = body_rect.position.x + 22.0
			if raw_costs is Array:
				var cost_arr: Array = raw_costs
				for c_item: Variant in cost_arr:
					CardFaceRenderer._draw_element_emblem(self, Vector2(cost_x, cur_y + 12.0), 10.0, str(c_item))
					cost_x += 24.0

			var atk_name: String = str(atk.get("name", ""))
			var atk_dmg: int = int(atk.get("damage", 0))
			var atk_desc: String = str(atk.get("description", ""))

			CardFaceRenderer._draw_text_top(
				self,
				font,
				Vector2(maxf(cost_x + 6.0, body_rect.position.x + 104.0), cur_y + 1.0),
				atk_name,
				18,
				atk_text_col
			)
			CardFaceRenderer._draw_text_top(
				self,
				font,
				Vector2(body_rect.position.x, cur_y),
				str(atk_dmg),
				22,
				atk_text_col,
				HORIZONTAL_ALIGNMENT_RIGHT,
				body_rect.size.x - 14.0
			)

			var desc_y: float = cur_y + 30.0
			draw_multiline_string(
				font,
				Vector2(body_rect.position.x + 14.0, desc_y + font.get_ascent(13)),
				atk_desc,
				HORIZONTAL_ALIGNMENT_LEFT,
				body_rect.size.x - 28.0,
				13,
				3,
				atk_sub_col
			)
			cur_y += 92.0

		# Texto de lore / flavor en el resto de la caja
		if cur_y < body_rect.position.y + body_rect.size.y - 42.0:
			var flavor_box: Rect2 = Rect2(
				body_rect.position.x + 10.0,
				body_rect.position.y + body_rect.size.y - 52.0,
				body_rect.size.x - 20.0,
				44.0
			)
			draw_rect(flavor_box, Color(0.0, 0.0, 0.0, 0.16 if not is_full else 0.30), true)
			draw_multiline_string(
				font,
				Vector2(flavor_box.position.x + 8.0, flavor_box.position.y + 6.0 + font.get_ascent(11)),
				_def.flavor_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				flavor_box.size.x - 16.0,
				11,
				2,
				atk_sub_col
			)

		# 5. Pie de carta: Debilidad, Retirada, Ilustrador, Número y Rareza
		var foot_col: Color = Color("#F1F5F9")
		var weak_txt: String = "Debilidad: %s   |   Retirada: %d" % [
			CardFaceRenderer._element_short(_def.weakness),
			_def.retreat_cost
		]
		draw_rect(Rect2(footer_rect.position.x, footer_rect.position.y, footer_rect.size.x, 26.0), Color(0.06, 0.09, 0.16, 0.72), true)
		CardFaceRenderer._draw_text_top(
			self,
			font,
			Vector2(footer_rect.position.x + 10.0, footer_rect.position.y + 5.0),
			weak_txt,
			12,
			foot_col
		)

		var finish_tag: String = _inst.finish.to_upper().replace("_", " ") if _inst != null else "STANDARD"
		CardFaceRenderer._draw_text_top(
			self,
			font,
			Vector2(footer_rect.position.x + 4.0, footer_rect.position.y + 34.0),
			"Ilus. %s   •   %s" % [_def.illustrator, finish_tag],
			11,
			Color("#E2E8F0")
		)
		var set_badge: String = CardFaceRenderer._set_badge_for_def(_def)
		CardFaceRenderer._draw_text_top(
			self,
			font,
			Vector2(footer_rect.position.x + 4.0, footer_rect.position.y + 50.0),
			"%s %s   %s" % [_def.collector_number, set_badge, CardFaceRenderer._rarity_symbol(_def.rarity)],
			13,
			Color("#FDE047") if is_gold or is_vintage or _def.rarity != "common" else foot_col
		)
		if is_vintage:
			var stamp_rect: Rect2 = Rect2(footer_rect.end.x - 102.0, footer_rect.position.y + 34.0, 98.0, 26.0)
			draw_rect(stamp_rect, Color("#1C1408"), true)
			draw_rect(stamp_rect, Color("#F5C84B"), false, 2.0)
			CardFaceRenderer._draw_text_top(
				self,
				font,
				Vector2(stamp_rect.position.x, stamp_rect.position.y + 5.0),
				"1.ª ED. 1999",
				11,
				Color("#FDE047"),
				HORIZONTAL_ALIGNMENT_CENTER,
				stamp_rect.size.x
			)

	func _redraw_outer_border_mask(inner: Rect2, outer_col: Color) -> void:
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)
		draw_rect(Rect2(0.0, 0.0, w, inner.position.y), outer_col, true)
		draw_rect(Rect2(0.0, inner.end.y, w, h - inner.end.y), outer_col, true)
		draw_rect(Rect2(0.0, inner.position.y, inner.position.x, inner.size.y), outer_col, true)
		draw_rect(Rect2(inner.end.x, inner.position.y, w - inner.end.x, inner.size.y), outer_col, true)
		draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), outer_col.darkened(0.22), false, 2.0)

	func _draw_creature_scene(rect: Rect2, card_def: CardDefinition, full_bleed: bool) -> void:
		var seed_val: int = absi(card_def.id.hash())
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_val

		var c1: Color = card_def.palette_primary
		var c2: Color = card_def.palette_secondary

		# Degradado vertical de fondo en bandas horizontales
		var steps: int = 16
		var step_h: float = rect.size.y / float(steps)
		for i: int in range(steps):
			var t: float = float(i) / float(steps - 1)
			var col: Color = c1.darkened(0.28).lerp(c2.darkened(0.1), t)
			draw_rect(Rect2(rect.position.x, rect.position.y + float(i) * step_h, rect.size.x, step_h + 1.0), col, true)

		var center: Vector2 = rect.position + Vector2(rect.size.x * 0.5, rect.size.y * (0.38 if full_bleed else 0.51))
		var base_r: float = minf(rect.size.x, rect.size.y) * (0.28 if full_bleed else 0.30)

		# Rayos astrales de energía recortados al cuadro de arte (sin invadir marco ni cabecera)
		var ray_count: int = 12
		var clip_rect: Rect2 = rect.grow(-2.0)
		for r_i: int in range(ray_count):
			var ang: float = (float(r_i) / float(ray_count)) * TAU + rng.randf_range(-0.1, 0.1)
			var dir: Vector2 = Vector2(cos(ang), sin(ang))
			var max_len: float = base_r * 1.9
			if not full_bleed:
				if dir.x > 0.0001:
					max_len = minf(max_len, (clip_rect.end.x - center.x) / dir.x)
				elif dir.x < -0.0001:
					max_len = minf(max_len, (clip_rect.position.x - center.x) / dir.x)
				if dir.y > 0.0001:
					max_len = minf(max_len, (clip_rect.end.y - center.y) / dir.y)
				elif dir.y < -0.0001:
					max_len = minf(max_len, (clip_rect.position.y - center.y) / dir.y)
			var p_end: Vector2 = center + dir * maxf(4.0, max_len)
			draw_line(center, p_end, Color(c2.r, c2.g, c2.b, 0.22), 8.0)

		# Halo prismático detrás de la criatura
		draw_circle(center, base_r * 1.15, Color(c2.r, c2.g, c2.b, 0.24))
		draw_arc(center, base_r * 1.28, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.32), 2.5)

		# Silueta propia por elemento, con variaciones deterministas por ID y tamaño por etapa
		_draw_creature_body(center, base_r * _stage_scale(card_def.stage), card_def, rng)

		# Partículas luminosas deterministas
		for _p: int in range(18):
			var px: float = rect.position.x + rng.randf_range(16.0, rect.size.x - 16.0)
			var py: float = rect.position.y + rng.randf_range(16.0, rect.size.y - 16.0)
			var pr: float = rng.randf_range(2.0, 5.5)
			draw_circle(Vector2(px, py), pr, Color(1.0, 0.98, 0.88, rng.randf_range(0.35, 0.8)))


	# -----------------------------------------------------------------------
	# Criaturas procedurales: un arquetipo de silueta por elemento
	# -----------------------------------------------------------------------

	func _stage_scale(stage: String) -> float:
		var s: String = stage.to_lower()
		if s.contains("apex"):
			return 1.12
		if s.contains("ex") or s.contains("stage 2"):
			return 1.06
		if s.contains("stage 1"):
			return 0.97
		return 0.86

	func _ellipse(c: Vector2, rx: float, ry: float, rot: float = 0.0, n: int = 28) -> PackedVector2Array:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(n):
			var a: float = TAU * float(i) / float(n)
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
		return pts

	func _shape(pts: PackedVector2Array, fill: Color, outline: Color = Color("#0F172A"), width: float = 3.0) -> void:
		if pts.size() < 3:
			return
		draw_colored_polygon(pts, fill)
		if width <= 0.0 or outline.a <= 0.0:
			return
		var closed: PackedVector2Array = pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, outline, width, true)

	func _tri(a: Vector2, b: Vector2, c: Vector2, fill: Color) -> void:
		_shape(PackedVector2Array([a, b, c]), fill)

	func _draw_eyes(c: Vector2, r: float, rng: RandomNumberGenerator, style: String = "round") -> void:
		var eye_dx: float = r * rng.randf_range(0.18, 0.26)
		var eye_y: float = c.y - r * rng.randf_range(0.08, 0.2)
		var er: float = r * rng.randf_range(0.085, 0.12)
		var ink: Color = Color("#0F172A")
		for sx: float in [-1.0, 1.0]:
			var ep: Vector2 = Vector2(c.x + eye_dx * sx, eye_y)
			if style == "visor":
				draw_rect(Rect2(ep - Vector2(er * 1.3, er * 0.45), Vector2(er * 2.6, er * 0.9)), Color("#67E8F9"), true)
				continue
			if style == "sharp":
				_tri(ep + Vector2(-er * 1.2, -er * 0.2 * sx), ep + Vector2(er * 1.2, er * 0.2 * sx), ep + Vector2(0.0, er), ink)
				continue
			draw_circle(ep, er, ink)
			draw_circle(ep + Vector2(-er * 0.3, -er * 0.3), er * 0.42, Color.WHITE)

	func _draw_creature_body(c: Vector2, r: float, card_def: CardDefinition, rng: RandomNumberGenerator) -> void:
		var body: Color = card_def.palette_primary.lightened(0.15)
		var accent: Color = card_def.palette_secondary.lightened(0.35)
		var deep: Color = card_def.palette_primary.darkened(0.25)
		var squash: float = rng.randf_range(0.86, 1.12)
		var is_big: bool = _stage_scale(card_def.stage) >= 1.06
		# Rasgo distintivo por carta (dos criaturas del mismo elemento no deben verse iguales)
		var marking: int = absi(card_def.id.hash() / 7) % 5
		if card_def.element != "dragon" and marking == 4:
			# Cresta trasera
			for k: int in range(4):
				var a: float = -PI * 0.5 + (float(k) - 1.5) * 0.32
				var tip: Vector2 = c + Vector2(cos(a), sin(a)) * r * 1.02
				_tri(c + Vector2(cos(a - 0.14), sin(a - 0.14)) * r * 0.55, tip, c + Vector2(cos(a + 0.14), sin(a + 0.14)) * r * 0.55, deep)

		if is_big:
			# Aura de las cartas poderosas (Stage 2, EX, Apex)
			for k: int in range(3):
				draw_arc(c, r * (1.32 + 0.1 * float(k)), 0.0, TAU, 40, Color(accent.r, accent.g, accent.b, 0.22 - 0.06 * float(k)), 3.0, true)

		match card_def.element:
			"fire":
				# Zorro de brasa: orejas, cola de llama
				var tail_dir: float = 1.0 if rng.randf() < 0.5 else -1.0
				for i: int in range(3):
					var off: float = float(i) * 0.18
					_tri(c + Vector2(r * 0.55 * tail_dir, r * 0.35), c + Vector2(r * (1.25 - off) * tail_dir, r * (-0.55 + off)), c + Vector2(r * 0.85 * tail_dir, r * 0.55), accent if i % 2 == 0 else deep)
				var ear: float = rng.randf_range(0.45, 0.7)
				_tri(c + Vector2(-r * 0.55, -r * 0.35), c + Vector2(-r * 0.35, -r * (0.75 + ear)), c + Vector2(-r * 0.08, -r * 0.55), body)
				_tri(c + Vector2(r * 0.55, -r * 0.35), c + Vector2(r * 0.35, -r * (0.75 + ear)), c + Vector2(r * 0.08, -r * 0.55), body)
				_shape(_ellipse(c, r * 0.72, r * 0.68 * squash), body)
				draw_circle(c + Vector2(0.0, r * 0.25), r * 0.3, accent)
				_draw_eyes(c, r, rng, "sharp" if is_big else "round")
			"water":
				# Pez/foca: aletas laterales y cola
				_tri(c + Vector2(-r * 0.6, 0.0), c + Vector2(-r * 1.15, -r * 0.35), c + Vector2(-r * 1.05, r * 0.4), accent)
				_tri(c + Vector2(r * 0.6, 0.0), c + Vector2(r * 1.15, -r * 0.35), c + Vector2(r * 1.05, r * 0.4), accent)
				_tri(c + Vector2(0.0, -r * 0.6), c + Vector2(-r * 0.25, -r * 1.05), c + Vector2(r * 0.3, -r * 0.62), deep)
				_shape(_ellipse(c, r * 0.8 * squash, r * 0.62), body)
				_shape(_ellipse(c + Vector2(0.0, r * 0.2), r * 0.45, r * 0.25), accent, Color(0, 0, 0, 0), 0.0)
				for b: int in range(3):
					draw_arc(c + Vector2(r * (0.95 + 0.2 * float(b)), -r * (0.7 + 0.25 * float(b))), r * (0.08 + 0.03 * float(b)), 0.0, TAU, 16, Color(1, 1, 1, 0.7), 2.0, true)
				_draw_eyes(c, r, rng)
			"grass":
				# Bulbo con hojas y brote
				var leaves: int = 2 + rng.randi_range(0, 2)
				for i: int in range(leaves):
					var a: float = -PI * 0.5 + (float(i) - float(leaves - 1) * 0.5) * 0.6
					var lc: Vector2 = c + Vector2(cos(a), sin(a)) * r * 0.85
					_shape(_ellipse(lc, r * 0.42, r * 0.17, a, 18), accent if i % 2 == 0 else deep)
				_shape(_ellipse(c + Vector2(0.0, r * 0.08), r * 0.74 * squash, r * 0.66), body)
				draw_line(c + Vector2(0.0, -r * 0.55), c + Vector2(r * 0.1, -r * 0.95), deep, 4.0, true)
				_shape(_ellipse(c + Vector2(r * 0.22, -r * 1.0), r * 0.16, r * 0.08, -0.5, 14), accent)
				_draw_eyes(c, r, rng)
			"electric":
				# Cuerpo anguloso con antenas en zigzag
				for sx: float in [-1.0, 1.0]:
					var zz: PackedVector2Array = PackedVector2Array([
						c + Vector2(r * 0.25 * sx, -r * 0.55),
						c + Vector2(r * 0.45 * sx, -r * 0.85),
						c + Vector2(r * 0.3 * sx, -r * 0.95),
						c + Vector2(r * 0.6 * sx, -r * 1.3),
					])
					draw_polyline(zz, Color("#0F172A"), 6.0, true)
					draw_polyline(zz, accent, 3.0, true)
				var dia: PackedVector2Array = PackedVector2Array([
					c + Vector2(0.0, -r * 0.75), c + Vector2(r * 0.78 * squash, -r * 0.05),
					c + Vector2(r * 0.45, r * 0.7), c + Vector2(-r * 0.45, r * 0.7),
					c + Vector2(-r * 0.78 * squash, -r * 0.05),
				])
				_shape(dia, body)
				var bolt: PackedVector2Array = PackedVector2Array([
					c + Vector2(r * 0.05, r * 0.05), c + Vector2(-r * 0.12, r * 0.35), c + Vector2(r * 0.02, r * 0.32),
					c + Vector2(-r * 0.08, r * 0.6), c + Vector2(r * 0.16, r * 0.25), c + Vector2(r * 0.02, r * 0.28),
				])
				_shape(bolt, accent, Color(0, 0, 0, 0), 0.0)
				_draw_eyes(c, r, rng, "sharp")
			"psychic":
				# Polilla/orbe: alas grandes y tercer ojo
				for sx: float in [-1.0, 1.0]:
					_shape(_ellipse(c + Vector2(r * 0.72 * sx, -r * 0.2), r * 0.62, r * 0.4, 0.5 * sx, 22), Color(accent.r, accent.g, accent.b, 0.85))
					_shape(_ellipse(c + Vector2(r * 0.6 * sx, r * 0.35), r * 0.38, r * 0.24, -0.4 * sx, 18), Color(accent.r, accent.g, accent.b, 0.7))
				_shape(_ellipse(c, r * 0.5, r * 0.66 * squash), body)
				draw_circle(c + Vector2(0.0, -r * 0.42), r * 0.1, accent.lightened(0.4))
				draw_circle(c + Vector2(0.0, -r * 0.42), r * 0.05, Color("#0F172A"))
				_draw_eyes(c, r * 0.9, rng)
			"metal":
				# Robot/escudo: caja redondeada, tornillos y visor
				var box: PackedVector2Array = PackedVector2Array()
				var hw: float = r * 0.72 * squash
				var hh: float = r * 0.66
				var cr: float = r * 0.18
				for corner: Vector2 in [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
					var cc: Vector2 = c + Vector2((hw - cr) * corner.x, (hh - cr) * corner.y)
					var start: float = atan2(corner.y, corner.x) - PI * 0.25
					for s: int in range(5):
						var a: float = start + PI * 0.5 * float(s) / 4.0
						box.append(cc + Vector2(cos(a), sin(a)) * cr)
				_shape(box, body)
				draw_line(c + Vector2(0.0, -hh), c + Vector2(0.0, -hh - r * 0.35), Color("#0F172A"), 4.0, true)
				draw_circle(c + Vector2(0.0, -hh - r * 0.38), r * 0.08, accent)
				for bolt_pos: Vector2 in [Vector2(-0.55, 0.45), Vector2(0.55, 0.45), Vector2(-0.55, -0.45), Vector2(0.55, -0.45)]:
					draw_circle(c + Vector2(bolt_pos.x * hw, bolt_pos.y * hh), r * 0.05, deep)
				_draw_eyes(c, r, rng, "visor")
			_:
				# Dragón (y por defecto): cuerpo estrellado con cuernos y alas
				for sx: float in [-1.0, 1.0]:
					_tri(c + Vector2(r * 0.4 * sx, -r * 0.1), c + Vector2(r * 1.3 * sx, -r * 0.85), c + Vector2(r * 1.05 * sx, r * 0.3), deep)
					_tri(c + Vector2(r * 0.25 * sx, -r * 0.55), c + Vector2(r * 0.45 * sx, -r * 1.15), c + Vector2(r * 0.05 * sx, -r * 0.6), accent)
				var poly: PackedVector2Array = PackedVector2Array()
				var spikes: int = 6 + rng.randi_range(0, 4)
				for k: int in range(spikes * 2):
					var a2: float = (float(k) / float(spikes * 2)) * TAU - PI * 0.5
					var rad: float = r * (0.85 if k % 2 == 0 else 0.6)
					poly.append(c + Vector2(cos(a2), sin(a2) * 0.92 * squash) * rad)
				_shape(poly, body)
				draw_circle(c + Vector2(0.0, r * 0.15), r * 0.32, accent)
				_draw_eyes(c, r, rng, "sharp")

		# Marcas en la parte baja del cuerpo (debajo de los ojos)
		var mark_col: Color = Color(deep.r, deep.g, deep.b, 0.75)
		match marking:
			0:
				for k: int in range(3 + rng.randi_range(0, 2)):
					var sp: Vector2 = c + Vector2(rng.randf_range(-0.38, 0.38), rng.randf_range(0.18, 0.48)) * r
					draw_circle(sp, r * rng.randf_range(0.05, 0.09), mark_col)
			1:
				for k: int in range(3):
					var yy: float = c.y + r * (0.2 + 0.12 * float(k))
					draw_line(Vector2(c.x - r * 0.3, yy), Vector2(c.x + r * 0.3, yy), mark_col, 3.0, true)
			2:
				for sx: float in [-1.0, 1.0]:
					draw_circle(c + Vector2(r * 0.36 * sx, r * 0.08), r * 0.09, Color(1.0, 0.45, 0.55, 0.55))
			3:
				draw_arc(c + Vector2(0.0, r * 0.16), r * 0.14, 0.15 * PI, 0.85 * PI, 12, Color("#0F172A"), 2.5, true)


class BackCanvas extends Control:
	var _print_rect: Rect2 = Rect2()

	func setup(print_rect: Rect2) -> void:
		_print_rect = print_rect
		custom_minimum_size = Vector2(TEX_W, TEX_H)
		size = Vector2(TEX_W, TEX_H)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), BACK_BORDER_COLOR)
		draw_texture_rect(BACK_ART, _print_rect, false)
