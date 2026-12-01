class_name PackFoilRenderer
extends RefCounted
## Generador procedural de la textura metálica para los sobres de Aetherkin TCG.

const TEX_W: int = 256
const TEX_H: int = 340


static func build_and_apply_pack_texture(owner_node: Node, body_mat: StandardMaterial3D) -> void:
	if body_mat == null:
		return

	var cached: ImageTexture = CardRenderCache.get_pack_foil()
	if cached != null:
		body_mat.albedo_texture = cached
		return

	if DisplayServer.get_name() == "headless" or owner_node == null or not owner_node.is_inside_tree():
		var cpu_tex: ImageTexture = _build_cpu_pack_texture()
		CardRenderCache.set_pack_foil(cpu_tex)
		body_mat.albedo_texture = cpu_tex
		return

	_bake_via_subviewport(owner_node, body_mat)


static func _build_cpu_pack_texture() -> ImageTexture:
	var img: Image = Image.create(TEX_W / 2, TEX_H / 2, false, Image.FORMAT_RGBA8)
	img.fill(Color("#1E2258"))
	img.fill_rect(Rect2i(0, 0, TEX_W / 2, 18), Color("#D4A359"))
	img.fill_rect(Rect2i(14, 34, TEX_W / 2 - 28, TEX_H / 2 - 68), Color("#312E81"))
	img.fill_rect(Rect2i(36, 56, TEX_W / 2 - 72, 48), Color("#F59E0B"))
	return ImageTexture.create_from_image(img)


static func _bake_via_subviewport(owner_node: Node, body_mat: StandardMaterial3D) -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(TEX_W, TEX_H)
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	var canvas: PackFoilCanvas = PackFoilCanvas.new()
	canvas.custom_minimum_size = Vector2(TEX_W, TEX_H)
	canvas.size = Vector2(TEX_W, TEX_H)
	vp.add_child(canvas)
	owner_node.add_child(vp)

	body_mat.albedo_texture = vp.get_texture()

	var tree: SceneTree = owner_node.get_tree()
	if tree == null:
		return
	await tree.process_frame
	await tree.process_frame
	await CardRenderCache.wait_for_readback_slot(tree)

	if is_instance_valid(vp) and is_instance_valid(owner_node):
		var vp_tex: ViewportTexture = vp.get_texture()
		if vp_tex != null:
			var img: Image = vp_tex.get_image()
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				var baked: ImageTexture = ImageTexture.create_from_image(img)
				CardRenderCache.set_pack_foil(baked)
				if is_instance_valid(body_mat):
					body_mat.albedo_texture = baked
		vp.queue_free()


class PackFoilCanvas extends Control:
	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)

		# Degradado imperial índigo -> violeta oscuro
		var steps: int = 16
		var sh: float = h / float(steps)
		for i: int in range(steps):
			var t: float = float(i) / float(steps - 1)
			var col: Color = Color("#1B1F54").lerp(Color("#3B1C63"), t)
			draw_rect(Rect2(0.0, float(i) * sh, w, sh + 1.0), col, true)

		# Rayos diagonales metálicos
		for r: int in range(-4, 12):
			var rx: float = float(r) * 32.0
			draw_line(Vector2(rx, 0.0), Vector2(rx - 140.0, h), Color(0.55, 0.78, 1.0, 0.12), 10.0)

		# Marco dorado interior
		draw_rect(Rect2(10.0, 14.0, w - 20.0, h - 28.0), Color("#E5B84B"), false, 3.0)
		draw_rect(Rect2(16.0, 20.0, w - 32.0, h - 40.0), Color(1.0, 0.92, 0.65, 0.35), false, 1.5)

		# Línea de corte superior (referencia visual junto a la tira dorada)
		for dx: int in range(12, int(w) - 12, 14):
			draw_line(Vector2(float(dx), 10.0), Vector2(float(dx + 7), 10.0), Color("#FEF08A"), 2.0)

		# Emblema central del Vórtice Aetherkin
		var center: Vector2 = Vector2(w * 0.5, h * 0.52)
		draw_circle(center, 66.0, Color(0.08, 0.10, 0.25, 0.72))
		draw_arc(center, 66.0, 0.0, TAU, 40, Color("#F59E0B"), 3.0)
		draw_arc(center, 54.0, 0.0, TAU, 40, Color("#38BDF8"), 2.0)

		var star: PackedVector2Array = PackedVector2Array()
		for k: int in range(16):
			var ang: float = (float(k) / 16.0) * TAU - PI * 0.5
			var rad: float = 48.0 if k % 2 == 0 else 22.0
			star.append(center + Vector2(cos(ang), sin(ang)) * rad)
		draw_colored_polygon(star, Color("#FBBF24"))
		draw_circle(center, 13.0, Color("#38BDF8"))

		# Cabecera de marca y expansión
		var title_box: Rect2 = Rect2(22.0, 32.0, w - 44.0, 56.0)
		draw_rect(title_box, Color(0.05, 0.07, 0.18, 0.85), true)
		draw_rect(title_box, Color("#E5B84B"), false, 2.0)

		_draw_centered(font, Vector2(0.0, 40.0), w, "AETHERKIN TCG", 19, Color("#FEF3C7"))
		_draw_centered(font, Vector2(0.0, 64.0), w, "GÉNESIS PRISMÁTICA", 13, Color("#38BDF8"))

		# Pie informativo del sobre
		var foot_box: Rect2 = Rect2(26.0, h - 68.0, w - 52.0, 36.0)
		draw_rect(foot_box, Color(0.05, 0.07, 0.18, 0.86), true)
		draw_rect(foot_box, Color("#E5B84B"), false, 1.5)
		_draw_centered(font, Vector2(0.0, h - 57.0), w, "5 CARTAS COLECCIONABLES", 11, Color("#F8FAFC"))

	func _draw_centered(font: Font, pos: Vector2, width: float, txt: String, font_size: int, col: Color) -> void:
		var baseline_y: float = pos.y + font.get_ascent(font_size)
		draw_string(font, Vector2(pos.x, baseline_y), txt, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, col)
