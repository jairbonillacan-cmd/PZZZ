class_name PackFoilRenderer
extends RefCounted
## Generador procedural de la textura metálica para los sobres de Dekimon TCG.

const TEX_W: int = 256
const TEX_H: int = 340

static var _in_flight_packs: Dictionary = {}
static var _in_flight_placeholders: Dictionary = {}


static func clear_caches() -> void:
	_in_flight_packs.clear()
	_in_flight_placeholders.clear()


static func build_and_apply_pack_texture(
	owner_node: Node,
	body_mat: StandardMaterial3D,
	set_id: String = "set_01_origins"
) -> void:
	if body_mat == null:
		return

	var key: String = set_id if not set_id.is_empty() else "set_01_origins"
	var cached: ImageTexture = CardRenderCache.get_pack_foil(key)
	if cached != null:
		body_mat.albedo_texture = cached
		return

	if DisplayServer.get_name() == "headless" or owner_node == null or not owner_node.is_inside_tree():
		var cpu_tex: ImageTexture = _build_cpu_pack_texture(key)
		CardRenderCache.set_pack_foil(cpu_tex, key)
		body_mat.albedo_texture = cpu_tex
		return

	_bake_via_subviewport(owner_node, body_mat, key)


static func _get_set_theme(set_id: String) -> Dictionary:
	match set_id:
		"set_02_abyss":
			return {
				"top": Color("#0B162C"),
				"bottom": Color("#1E113A"),
				"stripe": Color(0.22, 0.82, 0.98, 0.14),
				"border": Color("#38BDF8"),
				"accent": Color("#A855F7"),
				"subtitle": "ECLIPSE ABISAL",
				"footer": "5 CARTAS · COSMOS HOLO",
			}
		"set_vintage_1999":
			return {
				"top": Color("#5B1218"),
				"bottom": Color("#2A0B12"),
				"stripe": Color(1.0, 0.82, 0.36, 0.14),
				"border": Color("#F59E0B"),
				"accent": Color("#FDE68A"),
				"subtitle": "ORÍGENES 1999 · 1.ª ED.",
				"footer": "ARCHIVO VINTAGE · 5 CARTAS",
			}
		_:
			return {
				"top": Color("#1B1F54"),
				"bottom": Color("#3B1C63"),
				"stripe": Color(0.55, 0.78, 1.0, 0.12),
				"border": Color("#E5B84B"),
				"accent": Color("#38BDF8"),
				"subtitle": "GÉNESIS PRISMÁTICA",
				"footer": "5 CARTAS COLECCIONABLES",
			}


static func _build_cpu_pack_texture(set_id: String = "set_01_origins") -> ImageTexture:
	var th: Dictionary = _get_set_theme(set_id)
	var img: Image = Image.create(TEX_W / 2, TEX_H / 2, false, Image.FORMAT_RGBA8)
	img.fill(th["top"] as Color)
	img.fill_rect(Rect2i(0, 0, TEX_W / 2, 18), th["border"] as Color)
	img.fill_rect(Rect2i(14, 34, TEX_W / 2 - 28, TEX_H / 2 - 68), th["bottom"] as Color)
	img.fill_rect(Rect2i(36, 56, TEX_W / 2 - 72, 48), th["accent"] as Color)
	return ImageTexture.create_from_image(img)


static func _bake_via_subviewport(owner_node: Node, body_mat: StandardMaterial3D, set_id: String) -> void:
	var tree: SceneTree = owner_node.get_tree() if owner_node != null else null
	if tree == null or tree.root == null:
		var fallback: ImageTexture = _build_cpu_pack_texture(set_id)
		CardRenderCache.set_pack_foil(fallback, set_id)
		body_mat.albedo_texture = fallback
		return

	# Placeholder seguro compartido para evitar duplicar SubViewports cuando nacen varios sobres del mismo set.
	if body_mat.albedo_texture == null:
		var ph_v: Variant = _in_flight_placeholders.get(set_id, null)
		var ph: ImageTexture = ph_v as ImageTexture if ph_v is ImageTexture else _build_cpu_pack_texture(set_id)
		_in_flight_placeholders[set_id] = ph
		body_mat.albedo_texture = ph

	if _in_flight_packs.has(set_id):
		(_in_flight_packs[set_id] as Array).append(body_mat)
		return
	_in_flight_packs[set_id] = [body_mat]

	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(TEX_W, TEX_H)
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	var canvas: PackFoilCanvas = PackFoilCanvas.new()
	canvas.theme_data = _get_set_theme(set_id)
	canvas.custom_minimum_size = Vector2(TEX_W, TEX_H)
	canvas.size = Vector2(TEX_W, TEX_H)
	vp.add_child(canvas)
	tree.root.add_child(vp)

	await tree.process_frame
	await tree.process_frame

	var baked: ImageTexture = CardRenderCache.get_pack_foil(set_id)
	if baked == null and is_instance_valid(vp):
		await CardRenderCache.wait_for_readback_slot(tree)
		if is_instance_valid(vp):
			var vp_tex: ViewportTexture = vp.get_texture()
			if vp_tex != null:
				var img: Image = vp_tex.get_image()
				if img != null and not img.is_empty():
					img.generate_mipmaps()
					baked = ImageTexture.create_from_image(img)
					CardRenderCache.set_pack_foil(baked, set_id)
	if is_instance_valid(vp):
		vp.queue_free()

	var waiters: Array = _in_flight_packs.get(set_id, []) as Array
	_in_flight_packs.erase(set_id)
	_in_flight_placeholders.erase(set_id)
	if baked != null:
		for mat_v: Variant in waiters:
			if mat_v is StandardMaterial3D and is_instance_valid(mat_v):
				(mat_v as StandardMaterial3D).albedo_texture = baked


class PackFoilCanvas extends Control:
	var theme_data: Dictionary = {}

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)
		var col_top: Color = theme_data.get("top", Color("#1B1F54")) as Color
		var col_bot: Color = theme_data.get("bottom", Color("#3B1C63")) as Color
		var col_stripe: Color = theme_data.get("stripe", Color(0.55, 0.78, 1.0, 0.12)) as Color
		var col_border: Color = theme_data.get("border", Color("#E5B84B")) as Color
		var col_accent: Color = theme_data.get("accent", Color("#38BDF8")) as Color
		var subtitle: String = str(theme_data.get("subtitle", "GÉNESIS PRISMÁTICA"))
		var footer: String = str(theme_data.get("footer", "5 CARTAS COLECCIONABLES"))

		# Degradado metálico de la expansión
		var steps: int = 16
		var sh: float = h / float(steps)
		for i: int in range(steps):
			var t: float = float(i) / float(steps - 1)
			var col: Color = col_top.lerp(col_bot, t)
			draw_rect(Rect2(0.0, float(i) * sh, w, sh + 1.0), col, true)

		# Rayos diagonales metálicos cubriendo toda la cara del sobre sin huecos en la esquina inferior derecha
		for r: int in range(0, 14):
			var rx: float = float(r) * 32.0
			draw_line(Vector2(rx, 0.0), Vector2(rx - 140.0, h), col_stripe, 10.0)

		# Marco dorado / metálico interior
		draw_rect(Rect2(10.0, 14.0, w - 20.0, h - 28.0), col_border, false, 3.0)
		draw_rect(Rect2(16.0, 20.0, w - 32.0, h - 40.0), Color(col_border.r, col_border.g, col_border.b, 0.38), false, 1.5)

		# Línea de corte superior (referencia visual junto a la tira dorada)
		for dx: int in range(12, int(w) - 12, 14):
			draw_line(Vector2(float(dx), 10.0), Vector2(float(dx + 7), 10.0), Color("#FEF08A"), 2.0)

		# Emblema central del Vórtice Dekimon
		var center: Vector2 = Vector2(w * 0.5, h * 0.52)
		draw_circle(center, 66.0, Color(0.08, 0.10, 0.25, 0.72))
		draw_arc(center, 66.0, 0.0, TAU, 40, col_border, 3.0)
		draw_arc(center, 54.0, 0.0, TAU, 40, col_accent, 2.0)

		var star: PackedVector2Array = PackedVector2Array()
		for k: int in range(16):
			var ang: float = (float(k) / 16.0) * TAU - PI * 0.5
			var rad: float = 48.0 if k % 2 == 0 else 22.0
			star.append(center + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(star, col_border)
		draw_circle(center, 13.0, col_accent)

		# Cabecera de marca y expansión
		var title_box: Rect2 = Rect2(22.0, 32.0, w - 44.0, 56.0)
		draw_rect(title_box, Color(0.05, 0.07, 0.18, 0.85), true)
		draw_rect(title_box, col_border, false, 2.0)

		_draw_centered(font, Vector2(0.0, 40.0), w, "DEKIMON TCG", 19, Color("#FEF3C7"))
		_draw_centered(font, Vector2(0.0, 64.0), w, subtitle, 12, col_accent)

		# Pie informativo del sobre
		var foot_box: Rect2 = Rect2(26.0, h - 68.0, w - 52.0, 36.0)
		draw_rect(foot_box, Color(0.05, 0.07, 0.18, 0.86), true)
		draw_rect(foot_box, col_border, false, 1.5)
		_draw_centered(font, Vector2(0.0, h - 57.0), w, footer, 10, Color("#F8FAFC"))

	func _draw_centered(font: Font, pos: Vector2, width: float, txt: String, font_size: int, col: Color) -> void:
		var baseline_y: float = pos.y + font.get_ascent(font_size)
		draw_string(font, Vector2(pos.x, baseline_y), txt, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, col)
