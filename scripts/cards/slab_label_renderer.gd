class_name SlabLabelRenderer
extends RefCounted
## Renderizador de etiquetas de alta resolución (1280×384, frente y reverso) y mapas de máscara
## metálica/holográfica (R=holo lighthouse, G=metal cepillado/oro, B=obsidiana mate) para
## PCA, VGS, CGA y LGA.

const TEX_W: int = 1280
const TEX_H: int = 384

const SIDE_FRONT: int = 0
const SIDE_BACK: int = 1

const MODE_ALBEDO: int = 0
const MODE_MASK: int = 1

# Tabla auténtica de patrones Code-128 (3 barras + 3 espacios = 11 módulos por símbolo)
const CODE128_PATTERNS: Array[String] = [
	"212222",
	"222122",
	"222221",
	"121223",
	"121322",
	"131222",
	"122213",
	"122312",
	"132212",
	"221213",
	"221312",
	"231212",
	"112232",
	"122132",
	"122231",
	"113222",
]


static func build_and_apply_labels(
	owner_node: Node,
	card_def: CardDefinition,
	card_inst: CardInstance,
	value_usd: float,
	front_label_mat: ShaderMaterial,
	back_label_mat: ShaderMaterial
) -> void:
	if card_def == null or card_inst == null:
		return
	if front_label_mat == null and back_label_mat == null:
		return

	var cache_key: String = CardRenderCache.build_slab_key(card_def, card_inst)
	var cached: Dictionary = CardRenderCache.get_slab_bundle(cache_key)
	if not cached.is_empty():
		_apply_bundle_to_mats(cached, front_label_mat, back_label_mat)
		return

	if DisplayServer.get_name() == "headless" or owner_node == null or not owner_node.is_inside_tree():
		var cpu_bundle: Dictionary = _build_cpu_label_bundle(card_inst)
		CardRenderCache.put_slab_bundle(cache_key, cpu_bundle)
		_apply_bundle_to_mats(cpu_bundle, front_label_mat, back_label_mat)
		return

	_bake_via_subviewports(
		owner_node,
		card_def,
		card_inst,
		value_usd,
		front_label_mat,
		back_label_mat,
		cache_key
	)


static func _apply_bundle_to_mats(
	bundle: Dictionary,
	front_mat: ShaderMaterial,
	back_mat: ShaderMaterial
) -> void:
	if front_mat != null and is_instance_valid(front_mat):
		var fa: Variant = bundle.get("front_albedo", null)
		var fm: Variant = bundle.get("front_mask", null)
		if fa is Texture2D:
			front_mat.set_shader_parameter("albedo_tex", fa)
		if fm is Texture2D:
			front_mat.set_shader_parameter("foil_mask_tex", fm)
	if back_mat != null and is_instance_valid(back_mat):
		var ba: Variant = bundle.get("back_albedo", null)
		var bm: Variant = bundle.get("back_mask", null)
		if ba is Texture2D:
			back_mat.set_shader_parameter("albedo_tex", ba)
		if bm is Texture2D:
			back_mat.set_shader_parameter("foil_mask_tex", bm)


static func _build_cpu_label_bundle(card_inst: CardInstance) -> Dictionary:
	var w: int = 256
	var h: int = 76
	var front_img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var back_img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var front_mask_img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var back_mask_img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	front_mask_img.fill(Color(0.0, 0.0, 0.0, 1.0))
	back_mask_img.fill(Color(0.0, 0.0, 0.0, 1.0))

	var code: String = card_inst.grading_company.to_upper()
	match code:
		"VGS":
			if card_inst.is_black_label:
				front_img.fill(Color("#0A0A0D"))
				front_img.fill_rect(Rect2i(4, 4, w - 8, h - 8), Color("#0A0A0D"))
				back_img.fill(Color("#0A0A0D"))
				front_mask_img.fill(Color(0.0, 0.0, 0.96, 1.0))
				back_mask_img.fill(Color(0.0, 0.0, 0.96, 1.0))
			elif card_inst.grade_score >= 9.49:
				front_img.fill(Color("#D6AE48"))
				back_img.fill(Color("#1F222A"))
				front_mask_img.fill(Color(0.0, 0.92, 0.0, 1.0))
				back_mask_img.fill(Color(0.0, 0.45, 0.0, 1.0))
			elif card_inst.grade_score >= 8.49:
				front_img.fill(Color("#CFD5DE"))
				back_img.fill(Color("#23262E"))
				front_mask_img.fill(Color(0.0, 0.86, 0.0, 1.0))
			else:
				front_img.fill(Color("#ECEEF2"))
				back_img.fill(Color("#2B2F38"))
		"CGA":
			if card_inst.is_pristine:
				front_img.fill(Color("#090A0D"))
				back_img.fill(Color("#090A0D"))
				front_mask_img.fill(Color(0.0, 0.0, 0.92, 1.0))
				back_mask_img.fill(Color(0.0, 0.0, 0.88, 1.0))
			else:
				front_img.fill(Color("#0B0D11"))
				front_img.fill_rect(Rect2i(180, 4, w - 184, h - 8), Color("#FAFAFA"))
				back_img.fill(Color("#0B0D11"))
				back_mask_img.fill(Color(0.0, 0.0, 0.72, 1.0))
		"LGA":
			front_img.fill(Color(0.0, 0.0, 0.0, 0.0))
			front_img.fill_rect(Rect2i(6, 6, w - 12, 3), Color(0.96, 0.985, 1.0, 0.95))
			back_img.fill(Color(0.0, 0.0, 0.0, 0.0))
			back_img.fill_rect(Rect2i(6, 6, w - 12, 3), Color(0.96, 0.985, 1.0, 0.95))
		_:
			front_img.fill(Color("#C8161D"))
			front_img.fill_rect(Rect2i(6, 6, w - 12, h - 12), Color("#FAF9F6"))
			back_img.fill(Color("#C8161D"))
			back_img.fill_rect(Rect2i(5, 5, w - 10, h - 10), Color("#FAF9F6"))
			front_mask_img.fill_rect(Rect2i(110, 64, 36, 10), Color(1.0, 0.0, 0.0, 1.0))

	return {
		"front_albedo": ImageTexture.create_from_image(front_img),
		"front_mask": ImageTexture.create_from_image(front_mask_img),
		"back_albedo": ImageTexture.create_from_image(back_img),
		"back_mask": ImageTexture.create_from_image(back_mask_img),
	}


static func _bake_via_subviewports(
	owner_node: Node,
	card_def: CardDefinition,
	card_inst: CardInstance,
	value_usd: float,
	front_mat: ShaderMaterial,
	back_mat: ShaderMaterial,
	cache_key: String
) -> void:
	var is_lga: bool = card_inst.grading_company.to_upper() == "LGA"

	var vp_fa: SubViewport = _spawn_label_vp(owner_node, card_def, card_inst, value_usd, SIDE_FRONT, MODE_ALBEDO, is_lga)
	var vp_ba: SubViewport = _spawn_label_vp(owner_node, card_def, card_inst, value_usd, SIDE_BACK, MODE_ALBEDO, is_lga)
	var vp_fm: SubViewport = null
	var vp_bm: SubViewport = null
	if not is_lga:
		vp_fm = _spawn_label_vp(owner_node, card_def, card_inst, value_usd, SIDE_FRONT, MODE_MASK, false)
		vp_bm = _spawn_label_vp(owner_node, card_def, card_inst, value_usd, SIDE_BACK, MODE_MASK, false)

	# Vista previa instantánea con las texturas vivas mientras se completan las lecturas a memoria
	if front_mat != null and is_instance_valid(front_mat):
		front_mat.set_shader_parameter("albedo_tex", vp_fa.get_texture())
		if vp_fm != null:
			front_mat.set_shader_parameter("foil_mask_tex", vp_fm.get_texture())
	if back_mat != null and is_instance_valid(back_mat):
		back_mat.set_shader_parameter("albedo_tex", vp_ba.get_texture())
		if vp_bm != null:
			back_mat.set_shader_parameter("foil_mask_tex", vp_bm.get_texture())

	var tree: SceneTree = owner_node.get_tree()
	if tree == null:
		return
	await tree.process_frame
	await tree.process_frame

	var tex_fa: ImageTexture = await _readback_vp_texture(vp_fa, tree)
	var tex_ba: ImageTexture = await _readback_vp_texture(vp_ba, tree)
	var tex_fm: ImageTexture = null
	var tex_bm: ImageTexture = null

	if is_lga:
		var black_img: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
		black_img.fill(Color(0.0, 0.0, 0.0, 1.0))
		tex_fm = ImageTexture.create_from_image(black_img)
		tex_bm = tex_fm
	else:
		tex_fm = await _readback_vp_texture(vp_fm, tree)
		tex_bm = await _readback_vp_texture(vp_bm, tree)

	var bundle: Dictionary = {}
	if tex_fa != null:
		bundle["front_albedo"] = tex_fa
	if tex_fm != null:
		bundle["front_mask"] = tex_fm
	if tex_ba != null:
		bundle["back_albedo"] = tex_ba
	if tex_bm != null:
		bundle["back_mask"] = tex_bm

	if not bundle.is_empty():
		CardRenderCache.put_slab_bundle(cache_key, bundle)
		_apply_bundle_to_mats(bundle, front_mat, back_mat)

	for vp_item: SubViewport in [vp_fa, vp_ba, vp_fm, vp_bm]:
		if vp_item != null and is_instance_valid(vp_item):
			vp_item.queue_free()


static func _spawn_label_vp(
	owner_node: Node,
	card_def: CardDefinition,
	card_inst: CardInstance,
	value_usd: float,
	side: int,
	draw_mode: int,
	transparent: bool
) -> SubViewport:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(TEX_W, TEX_H)
	vp.disable_3d = true
	vp.transparent_bg = transparent
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	var canvas: SlabLabelCanvas = SlabLabelCanvas.new()
	canvas.setup(card_def, card_inst, value_usd, side, draw_mode)
	vp.add_child(canvas)
	owner_node.add_child(vp)
	return vp


static func _readback_vp_texture(vp: SubViewport, tree: SceneTree) -> ImageTexture:
	if vp == null or not is_instance_valid(vp):
		return null
	await CardRenderCache.wait_for_readback_slot(tree)
	if not is_instance_valid(vp):
		return null
	var vp_tex: ViewportTexture = vp.get_texture()
	if vp_tex == null:
		return null
	var img: Image = vp_tex.get_image()
	if img == null or img.is_empty():
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


class SlabLabelCanvas extends Control:
	var _def: CardDefinition = null
	var _inst: CardInstance = null
	var _val_usd: float = 0.0
	var _side: int = SIDE_FRONT
	var _draw_mode: int = MODE_ALBEDO

	func setup(
		card_def: CardDefinition,
		card_inst: CardInstance,
		value_usd: float,
		side: int,
		draw_mode: int
	) -> void:
		_def = card_def
		_inst = card_inst
		_val_usd = value_usd
		_side = side
		_draw_mode = draw_mode
		custom_minimum_size = Vector2(TEX_W, TEX_H)
		size = Vector2(TEX_W, TEX_H)

	func _draw() -> void:
		if _def == null or _inst == null:
			return
		var code: String = _inst.grading_company.to_upper()
		match code:
			"VGS":
				if _side == SIDE_FRONT:
					_draw_vgs_front()
				else:
					_draw_vgs_back()
			"CGA":
				if _side == SIDE_FRONT:
					_draw_cga_front()
				else:
					_draw_cga_back()
			"LGA":
				if _side == SIDE_FRONT:
					_draw_lga_front()
				else:
					_draw_lga_back()
			_:
				if _side == SIDE_FRONT:
					_draw_pca_front()
				else:
					_draw_pca_back()

	# =========================================================================
	# 1. PCA (inspirado 1:1 en PSA moderno)
	# =========================================================================

	func _draw_pca_front() -> void:
		var is_mask: bool = (_draw_mode == MODE_MASK)
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)

		if is_mask:
			draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.0, 1.0), true)
			# Sello holográfico de seguridad (lighthouse foil) en el centro del borde inferior
			var seal_rect: Rect2 = Rect2(552.0, 336.0, 176.0, 42.0)
			_draw_chamfered_rect(seal_rect, 10.0, Color(1.0, 0.0, 0.0, 1.0), true)
			# Mantener nítido el micro-texto oscuro dentro del emblema holográfico
			_draw_bold_text(font, Vector2(seal_rect.position.x, seal_rect.position.y + 8.0), "PCA • AUTH", 21, Color(0.0, 0.0, 0.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER, seal_rect.size.x, 1)
			return

		var crimson: Color = Color("#C8161D")
		var crimson_dark: Color = Color("#9F1218")
		var paper: Color = Color("#FAF9F6")
		var ink_black: Color = Color("#0D1117")
		var ink_sub: Color = Color("#2B3442")

		# Borde exterior grueso rojo carmesí + fondo papel blanco mate
		draw_rect(Rect2(0.0, 0.0, w, h), crimson, true)
		var outer_paper: Rect2 = Rect2(20.0, 20.0, w - 40.0, h - 40.0)
		_draw_chamfered_rect(outer_paper, 10.0, paper, true)

		# Micro-trama de seguridad tipo guilloché muy tenue en el papel
		for ly: int in range(36, int(h) - 36, 12):
			draw_line(Vector2(34.0, float(ly)), Vector2(w - 34.0, float(ly)), Color(0.86, 0.84, 0.80, 0.28), 1.0)

		# Doble borde rojo interior fino con esquinas cortadas/biseladas
		var inner_frame: Rect2 = Rect2(30.0, 30.0, w - 60.0, h - 60.0)
		_draw_chamfered_rect(inner_frame, 14.0, crimson, false, 3.5)

		# Sello de seguridad holográfico (lighthouse foil) centrado en el borde inferior
		var seal_rect: Rect2 = Rect2(552.0, 336.0, 176.0, 42.0)
		_draw_chamfered_rect(seal_rect, 10.0, Color("#8898AC"), true)
		_draw_chamfered_rect(seal_rect, 10.0, Color("#475569"), false, 2.5)
		# Rayos finos tipo faro (lighthouse) dentro del sello plateado
		var scx: float = seal_rect.position.x + seal_rect.size.x * 0.5
		for ray_i: int in range(-4, 5):
			var rx: float = scx + float(ray_i) * 18.0
			draw_line(Vector2(rx - 8.0, seal_rect.position.y + 4.0), Vector2(rx + 8.0, seal_rect.end.y - 4.0), Color("#CBD5E1"), 1.6)
		_draw_bold_text(font, Vector2(seal_rect.position.x, seal_rect.position.y + 8.0), "PCA • AUTH", 21, Color("#0F172A"), HORIZONTAL_ALIGNMENT_CENTER, seal_rect.size.x, 1)

		# Bloque izquierdo superior: Año + Set, Nombre en negrita, Variante/Acabado + #
		var lx: float = 56.0
		var left_max_w: float = 770.0
		_draw_bold_text(font, Vector2(lx, 48.0), "2026 AETHERKIN GPR", 30, ink_sub, HORIZONTAL_ALIGNMENT_LEFT, left_max_w, 1)

		var card_title: String = _def.name.to_upper()
		var name_sz: int = _fit_font_size(font, card_title, left_max_w, 46, 26)
		_draw_bold_text(font, Vector2(lx, 90.0), card_title, name_sz, ink_black, HORIZONTAL_ALIGNMENT_LEFT, left_max_w, 3)

		var finish_pretty: String = _format_finish_label(_def, _inst)
		var sub_line: String = "%s   #%s" % [finish_pretty, _def.collector_number]
		var sub_sz: int = _fit_font_size(font, sub_line, left_max_w, 28, 18)
		_draw_bold_text(font, Vector2(lx, 148.0), sub_line, sub_sz, ink_sub, HORIZONTAL_ALIGNMENT_LEFT, left_max_w, 1)

		# Bloque izquierdo inferior: Código de barras Code-128 nítido + número de certificado 8 dígitos debajo
		var bar_rect: Rect2 = Rect2(lx, 200.0, 444.0, 76.0)
		_draw_code128_barcode(bar_rect, _inst.cert_number + "PCA", ink_black)
		_draw_bold_text(font, Vector2(bar_rect.position.x, 284.0), _inst.cert_number, 30, ink_black, HORIZONTAL_ALIGNMENT_CENTER, bar_rect.size.x, 2)

		# Bloque derecho: Logo compacto PCA arriba, descriptor de grado y número gigante en negrita
		var rx: float = 860.0
		var rw: float = 362.0

		# Emblema compacto PCA
		var badge_w: float = 152.0
		var badge_rect: Rect2 = Rect2(rx + (rw - badge_w) * 0.5, 44.0, badge_w, 44.0)
		draw_rect(badge_rect, crimson, true)
		draw_rect(Rect2(badge_rect.position + Vector2(3.0, 3.0), badge_rect.size - Vector2(6.0, 6.0)), Color("#FAF9F6"), false, 2.0)
		_draw_bold_text(font, Vector2(badge_rect.position.x, badge_rect.position.y + 7.0), "PCA", 28, Color("#FFFFFF"), HORIZONTAL_ALIGNMENT_CENTER, badge_rect.size.x, 2)

		# Descriptor de grado (GEM MT, MINT, NM-MT)
		var grade_title: String = _extract_pca_descriptor()
		var gt_sz: int = _fit_font_size(font, grade_title, rw - 16.0, 40, 24)
		_draw_bold_text(font, Vector2(rx, 102.0), grade_title, gt_sz, crimson_dark if _inst.psa_grade >= 10 else ink_black, HORIZONTAL_ALIGNMENT_CENTER, rw, 2)

		# Número gigante de nota
		var grade_num: String = str(_inst.psa_grade)
		_draw_bold_text(font, Vector2(rx, 146.0), grade_num, 158, ink_black, HORIZONTAL_ALIGNMENT_CENTER, rw, 6)

	func _draw_pca_back() -> void:
		var is_mask: bool = (_draw_mode == MODE_MASK)
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)

		if is_mask:
			draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.0, 1.0), true)
			# Banda holográfica de seguridad trasera PCA
			draw_rect(Rect2(60.0, 198.0, 740.0, 22.0), Color(0.92, 0.0, 0.0, 1.0), true)
			return

		var crimson: Color = Color("#C8161D")
		var paper: Color = Color("#FAF9F6")
		var ink_black: Color = Color("#0D1117")
		var ink_sub: Color = Color("#334155")

		draw_rect(Rect2(0.0, 0.0, w, h), crimson, true)
		_draw_chamfered_rect(Rect2(14.0, 14.0, w - 28.0, h - 28.0), 8.0, paper, true)
		_draw_chamfered_rect(Rect2(24.0, 24.0, w - 48.0, h - 48.0), 12.0, crimson, false, 3.0)

		# Marca de agua diagonal repetida muy tenue
		var wm_col: Color = Color(0.80, 0.65, 0.65, 0.24)
		draw_set_transform(Vector2(640.0, 192.0), deg_to_rad(-18.0), Vector2.ONE)
		for wy: int in range(-220, 240, 58):
			_draw_bold_text(font, Vector2(-680.0, float(wy)), "PCA   PCA   PCA   PCA   PCA   PCA   PCA   PCA", 22, wm_col, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 1)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Logo PCA centrado en la columna izquierda/central
		var center_w: float = 780.0
		var center_x: float = 52.0
		var logo_rect: Rect2 = Rect2(center_x + (center_w - 230.0) * 0.5, 48.0, 230.0, 74.0)
		draw_rect(logo_rect, crimson, true)
		draw_rect(Rect2(logo_rect.position + Vector2(5.0, 5.0), logo_rect.size - Vector2(10.0, 10.0)), paper, false, 2.5)
		_draw_bold_text(font, Vector2(logo_rect.position.x, logo_rect.position.y + 12.0), "PCA", 48, Color("#FFFFFF"), HORIZONTAL_ALIGNMENT_CENTER, logo_rect.size.x, 3)

		_draw_bold_text(font, Vector2(center_x, 138.0), "PREMIER CARD AUTHENTICATORS", 24, ink_black, HORIZONTAL_ALIGNMENT_CENTER, center_w, 2)
		_draw_bold_text(font, Vector2(center_x, 168.0), "SONIC-SEALED ARCHIVAL CERTIFICATION", 17, ink_sub, HORIZONTAL_ALIGNMENT_CENTER, center_w, 1)

		# Franja plateada holográfica de seguridad
		var holo_bar: Rect2 = Rect2(60.0, 198.0, 740.0, 22.0)
		draw_rect(holo_bar, Color("#D6DCE4"), true)
		draw_rect(holo_bar, Color("#94A3B8"), false, 1.5)
		_draw_bold_text(font, Vector2(holo_bar.position.x, holo_bar.position.y + 2.0), "AUTHENTICATED  •  PCA SECURITY FOIL  •  AUTHENTICATED", 15, Color("#334155"), HORIZONTAL_ALIGNMENT_CENTER, holo_bar.size.x, 1)

		# Código de barras horizontal inferior + cert
		var back_bar: Rect2 = Rect2(140.0, 236.0, 580.0, 66.0)
		_draw_code128_barcode(back_bar, _inst.cert_number + "PCAB", ink_black)
		_draw_bold_text(font, Vector2(back_bar.position.x, 310.0), "CERT # %s" % _inst.cert_number, 24, ink_black, HORIZONTAL_ALIGNMENT_CENTER, back_bar.size.x, 1)

		# QR nítido a la derecha
		var qr_rect: Rect2 = Rect2(948.0, 54.0, 226.0, 226.0)
		draw_rect(Rect2(qr_rect.position - Vector2(8.0, 8.0), qr_rect.size + Vector2(16.0, 16.0)), Color("#FFFFFF"), true)
		draw_rect(Rect2(qr_rect.position - Vector2(8.0, 8.0), qr_rect.size + Vector2(16.0, 16.0)), crimson, false, 2.5)
		_draw_qr_21x21(qr_rect, "PCA:" + _inst.cert_number, ink_black, Color("#FFFFFF"), true)
		_draw_bold_text(font, Vector2(qr_rect.position.x - 16.0, 298.0), "SCAN TO VERIFY", 20, ink_black, HORIZONTAL_ALIGNMENT_CENTER, qr_rect.size.x + 32.0, 1)
		_draw_bold_text(font, Vector2(qr_rect.position.x - 16.0, 324.0), "PCA.CERT/%s" % _inst.cert_number, 17, ink_sub, HORIZONTAL_ALIGNMENT_CENTER, qr_rect.size.x + 32.0, 1)

	# =========================================================================
	# 2. VGS (inspirado 1:1 en BGS / Beckett — 4 niveles metálicos + 4 sub-notas)
	# =========================================================================

	func _draw_vgs_front() -> void:
		var is_mask: bool = (_draw_mode == MODE_MASK)
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)

		var is_black: bool = _inst.is_black_label
		var score: float = _inst.grade_score if _inst.grade_score > 0.0 else float(_inst.psa_grade)
		var is_gold: bool = (not is_black) and (score >= 9.49 or _inst.psa_grade >= 10)
		var is_silver: bool = (not is_black) and (not is_gold) and score >= 8.49

		var bg_top: Color = Color("#090A0D")
		var bg_bot: Color = Color("#0D0E12")
		var border_col: Color = Color("#E7C055")
		var text_primary: Color = Color("#F0CB63")
		var text_secondary: Color = Color("#D8B552")
		var box_fill: Color = Color("#050507")
		var line_col: Color = Color(0.91, 0.75, 0.33, 0.72)

		var mask_bg: Color = Color(0.0, 0.0, 0.96, 1.0)
		var mask_fg: Color = Color(0.0, 1.0, 0.0, 1.0)
		var mask_box: Color = Color(0.0, 0.0, 0.98, 1.0)

		if is_gold:
			bg_top = Color("#C89B32")
			bg_bot = Color("#9F7318")
			border_col = Color("#090A0D")
			text_primary = Color("#08090C")
			text_secondary = Color("#161920")
			box_fill = Color("#D4A940")
			line_col = Color(0.06, 0.07, 0.09, 0.62)
			mask_bg = Color(0.0, 0.90, 0.0, 1.0)
			mask_fg = Color(0.0, 0.0, 0.0, 1.0)
			mask_box = Color(0.0, 0.95, 0.0, 1.0)
		elif is_silver:
			bg_top = Color("#BFC6D1")
			bg_bot = Color("#99A3B2")
			border_col = Color("#090B10")
			text_primary = Color("#080A0E")
			text_secondary = Color("#1B212C")
			box_fill = Color("#CBD2DC")
			line_col = Color(0.07, 0.09, 0.12, 0.56)
			mask_bg = Color(0.0, 0.85, 0.0, 1.0)
			mask_fg = Color(0.0, 0.0, 0.0, 1.0)
			mask_box = Color(0.0, 0.90, 0.0, 1.0)
		elif not is_black:
			# Nota < 8.5: etiqueta blanca/gris sobria
			bg_top = Color("#F1F3F6")
			bg_bot = Color("#E2E6EC")
			border_col = Color("#1E2430")
			text_primary = Color("#11151C")
			text_secondary = Color("#334155")
			box_fill = Color("#FFFFFF")
			line_col = Color(0.18, 0.22, 0.28, 0.42)
			mask_bg = Color(0.0, 0.14, 0.0, 1.0)
			mask_fg = Color(0.0, 0.0, 0.0, 1.0)
			mask_box = Color(0.0, 0.10, 0.0, 1.0)

		var c_border: Color = mask_fg if is_mask else border_col
		var c_primary: Color = mask_fg if is_mask else text_primary
		var c_secondary: Color = mask_fg if is_mask else text_secondary
		var c_line: Color = mask_fg if is_mask else line_col

		# Fondo metálico con leve gradiente vertical para realzar volumen bajo lámpara
		if is_mask:
			draw_rect(Rect2(0.0, 0.0, w, h), mask_bg, true)
		else:
			_draw_vertical_gradient(Rect2(0.0, 0.0, w, h), bg_top, bg_bot, 24)

		# Doble marco perimetral sobrio estilo Beckett
		draw_rect(Rect2(10.0, 10.0, w - 20.0, h - 20.0), c_border, false, 6.0)
		draw_rect(Rect2(22.0, 22.0, w - 44.0, h - 44.0), c_border, false, 2.0)

		# Bloque izquierdo: Año/Set, Nombre de criatura, Acabado + Cert, y 4 Sub-notas en 2 columnas
		var lx: float = 48.0
		var lw: float = 812.0

		_draw_bold_text(font, Vector2(lx, 38.0), "2026 AETHERKIN TCG  •  GPR", 25, c_secondary, HORIZONTAL_ALIGNMENT_LEFT, 540.0, 1)
		_draw_bold_text(font, Vector2(lx, 38.0), "#%s" % _def.collector_number, 26, c_primary, HORIZONTAL_ALIGNMENT_RIGHT, lw, 2)

		var cname: String = _def.name.to_upper()
		var name_sz: int = _fit_font_size(font, cname, lw, 46, 26)
		_draw_bold_text(font, Vector2(lx, 74.0), cname, name_sz, c_primary, HORIZONTAL_ALIGNMENT_LEFT, lw, 3)

		var finish_str: String = _format_finish_label(_def, _inst)
		var f_sz: int = _fit_font_size(font, finish_str, 520.0, 24, 17)
		_draw_bold_text(font, Vector2(lx, 130.0), finish_str, f_sz, c_secondary, HORIZONTAL_ALIGNMENT_LEFT, 520.0, 1)
		_draw_bold_text(font, Vector2(lx, 130.0), "CERT # %s" % _inst.cert_number, 23, c_secondary, HORIZONTAL_ALIGNMENT_RIGHT, lw, 1)

		# Regla divisoria horizontal sobre las 4 sub-notas
		draw_line(Vector2(lx, 168.0), Vector2(lx + lw, 168.0), c_line, 2.5)

		# 4 sub-notas reales en 2 columnas estructuradas (CENTERING, CORNERS, EDGES, SURFACE)
		var subs: Dictionary = _inst.subgrade_report
		var v_ctr: String = _fmt_sub(float(subs.get("centering", 10.0)))
		var v_crn: String = _fmt_sub(float(subs.get("corners", 10.0)))
		var v_edg: String = _fmt_sub(float(subs.get("edges", 10.0)))
		var v_srf: String = _fmt_sub(float(subs.get("surface", 10.0)))

		var col1_x: float = lx
		var col_w: float = 384.0
		var col2_x: float = lx + col_w + 44.0
		draw_line(Vector2(lx + col_w + 22.0, 184.0), Vector2(lx + col_w + 22.0, 336.0), c_line, 2.0)

		_draw_vgs_sub_row(font, col1_x, 192.0, col_w, "CENTERING", v_ctr, c_secondary, c_primary)
		_draw_vgs_sub_row(font, col1_x, 268.0, col_w, "EDGES", v_edg, c_secondary, c_primary)
		_draw_vgs_sub_row(font, col2_x, 192.0, col_w, "CORNERS", v_crn, c_secondary, c_primary)
		_draw_vgs_sub_row(font, col2_x, 268.0, col_w, "SURFACE", v_srf, c_secondary, c_primary)

		# Caja cuadrada derecha destacada: logo VGS + tier + nota gigante
		var g_box: Rect2 = Rect2(898.0, 38.0, 338.0, 308.0)
		draw_rect(g_box, mask_box if is_mask else box_fill, true)
		draw_rect(g_box, c_border, false, 5.0)
		draw_rect(Rect2(g_box.position + Vector2(8.0, 8.0), g_box.size - Vector2(16.0, 16.0)), c_border, false, 1.8)

		_draw_bold_text(font, Vector2(g_box.position.x, g_box.position.y + 18.0), "VGS", 38, c_primary, HORIZONTAL_ALIGNMENT_CENTER, g_box.size.x, 3)
		draw_line(Vector2(g_box.position.x + 28.0, g_box.position.y + 66.0), Vector2(g_box.end.x - 28.0, g_box.position.y + 66.0), c_line, 2.0)

		var tier_txt: String = "BLACK LABEL" if is_black else ("PRISTINE" if _inst.is_pristine else ("GEM MINT" if score >= 9.49 else _extract_vgs_descriptor(score)))
		var t_sz: int = _fit_font_size(font, tier_txt, g_box.size.x - 32.0, 29, 18)
		_draw_bold_text(font, Vector2(g_box.position.x, g_box.position.y + 78.0), tier_txt, t_sz, c_primary, HORIZONTAL_ALIGNMENT_CENTER, g_box.size.x, 2)

		var num_str: String = _fmt_sub(score)
		var num_sz: int = 152 if num_str.length() <= 2 else 122
		var num_y: float = g_box.position.y + (120.0 if num_str.length() <= 2 else 138.0)
		_draw_bold_text(font, Vector2(g_box.position.x, num_y), num_str, num_sz, c_primary, HORIZONTAL_ALIGNMENT_CENTER, g_box.size.x, 6)

	func _draw_vgs_sub_row(
		font: Font,
		x: float,
		y: float,
		w: float,
		label_txt: String,
		val_txt: String,
		lbl_col: Color,
		val_col: Color
	) -> void:
		_draw_bold_text(font, Vector2(x, y + 8.0), label_txt, 28, lbl_col, HORIZONTAL_ALIGNMENT_LEFT, w - 108.0, 2)
		_draw_bold_text(font, Vector2(x, y), val_txt, 42, val_col, HORIZONTAL_ALIGNMENT_RIGHT, w, 3)

	func _draw_vgs_back() -> void:
		var is_mask: bool = (_draw_mode == MODE_MASK)
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)
		var is_black: bool = _inst.is_black_label

		var bg_col: Color = Color("#090A0D") if is_black else Color("#232730")
		var trim_col: Color = Color("#E7C055") if is_black else Color("#CBD2DC")
		var sub_col: Color = Color("#C8A84E") if is_black else Color("#94A3B8")

		if is_mask:
			var m_bg: Color = Color(0.0, 0.0, 0.96, 1.0) if is_black else Color(0.0, 0.30, 0.0, 1.0)
			var m_metal: Color = Color(0.0, 1.0, 0.0, 1.0)
			var m_seal_c: Vector2 = Vector2(174.0, 192.0)
			draw_rect(Rect2(0.0, 0.0, w, h), m_bg, true)
			draw_rect(Rect2(12.0, 12.0, w - 24.0, h - 24.0), m_metal, false, 6.0)
			draw_rect(Rect2(24.0, 24.0, w - 48.0, h - 48.0), m_metal, false, 2.0)
			# Solo los aros y tipografía del sello VGS son oro/plata metálicos; el interior queda oscuro mate
			draw_arc(m_seal_c, 102.0, 0.0, TAU, 48, m_metal, 5.0, true)
			draw_arc(m_seal_c, 86.0, 0.0, TAU, 48, m_metal, 2.2, true)
			_draw_bold_text(font, Vector2(m_seal_c.x - 90.0, m_seal_c.y - 44.0), "VGS", 46, m_metal, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 3)
			_draw_bold_text(font, Vector2(m_seal_c.x - 90.0, m_seal_c.y + 12.0), "AUTHENTIC", 20, m_metal, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 1)
			return

		draw_rect(Rect2(0.0, 0.0, w, h), bg_col, true)
		draw_rect(Rect2(12.0, 12.0, w - 24.0, h - 24.0), trim_col, false, 5.0)
		draw_rect(Rect2(24.0, 24.0, w - 48.0, h - 48.0), trim_col, false, 1.8)

		# Sello de autenticidad circular VGS a la izquierda
		var seal_c: Vector2 = Vector2(174.0, 192.0)
		draw_circle(seal_c, 102.0, Color("#12141A") if is_black else Color("#181C24"))
		draw_arc(seal_c, 102.0, 0.0, TAU, 48, trim_col, 4.5, true)
		draw_arc(seal_c, 86.0, 0.0, TAU, 48, trim_col, 2.0, true)
		_draw_bold_text(font, Vector2(seal_c.x - 90.0, seal_c.y - 44.0), "VGS", 46, trim_col, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 3)
		_draw_bold_text(font, Vector2(seal_c.x - 90.0, seal_c.y + 12.0), "AUTHENTIC", 20, trim_col, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 1)
		_draw_bold_text(font, Vector2(seal_c.x - 90.0, seal_c.y + 38.0), "SEALED", 16, sub_col, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 1)

		# Centro: Branding + código de barras horizontal en placa nítida
		_draw_bold_text(font, Vector2(316.0, 48.0), "VANGUARD GRADING SERVICES", 30, trim_col, HORIZONTAL_ALIGNMENT_CENTER, 620.0, 2)
		_draw_bold_text(font, Vector2(316.0, 88.0), "OBSIDIAN ARCHIVE EDITION" if is_black else "PRECISION SUBGRADE CERTIFICATION", 19, sub_col, HORIZONTAL_ALIGNMENT_CENTER, 620.0, 1)

		var bar_plate: Rect2 = Rect2(332.0, 128.0, 588.0, 114.0)
		draw_rect(bar_plate, Color("#F8FAFC"), true)
		draw_rect(bar_plate, trim_col, false, 2.5)
		_draw_code128_barcode(Rect2(bar_plate.position + Vector2(22.0, 16.0), bar_plate.size - Vector2(44.0, 32.0)), _inst.cert_number + "VGSB", Color("#090A0D"))

		_draw_bold_text(font, Vector2(316.0, 260.0), "CERT # %s" % _inst.cert_number, 32, trim_col, HORIZONTAL_ALIGNMENT_CENTER, 620.0, 2)
		_draw_bold_text(font, Vector2(316.0, 304.0), "VGS.VERIFY/%s" % _inst.cert_number, 20, sub_col, HORIZONTAL_ALIGNMENT_CENTER, 620.0, 1)

		# Derecha: QR de verificación
		var qr_plate: Rect2 = Rect2(972.0, 62.0, 226.0, 226.0)
		draw_rect(qr_plate, Color("#F8FAFC"), true)
		draw_rect(qr_plate, trim_col, false, 3.0)
		_draw_qr_21x21(Rect2(qr_plate.position + Vector2(12.0, 12.0), qr_plate.size - Vector2(24.0, 24.0)), "VGS:" + _inst.cert_number, Color("#090A0D"), Color("#F8FAFC"), true)
		_draw_bold_text(font, Vector2(qr_plate.position.x - 10.0, 304.0), "VERIFY RECORD", 19, trim_col, HORIZONTAL_ALIGNMENT_CENTER, qr_plate.size.x + 20.0, 1)

	# =========================================================================
	# 3. CGA (inspirado 1:1 en CGC moderno — Bicolor Negro/Blanco + Pristine 10 Oro)
	# =========================================================================

	func _draw_cga_front() -> void:
		var is_mask: bool = (_draw_mode == MODE_MASK)
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)

		var is_prist: bool = _inst.is_pristine
		var is_err: bool = _inst.is_error_certified
		var score: float = _inst.grade_score if _inst.grade_score > 0.0 else float(_inst.psa_grade)

		if is_prist:
			_draw_cga_pristine_front(font, w, h, is_mask)
			return

		# Diseño moderno bicolor: izquierda negro profundo + borde plateado, derecha bloque blanco limpio
		var left_rect: Rect2 = Rect2(0.0, 0.0, 896.0, h)
		var right_rect: Rect2 = Rect2(896.0, 0.0, w - 896.0, h)

		if is_mask:
			draw_rect(left_rect, Color(0.0, 0.0, 0.78, 1.0), true)
			draw_rect(right_rect, Color(0.0, 0.0, 0.0, 1.0), true)
			# Borde plateado metálico fino y emblema CGA
			draw_rect(Rect2(12.0, 12.0, left_rect.size.x - 20.0, h - 24.0), Color(0.0, 0.88, 0.0, 1.0), false, 5.0)
			draw_rect(Rect2(44.0, 38.0, 114.0, 44.0), Color(0.0, 0.90, 0.0, 1.0), false, 3.0)
			if is_err:
				draw_rect(Rect2(44.0, 232.0, 420.0, 56.0), Color(0.0, 0.85, 0.0, 1.0), false, 4.0)
			return

		var deep_black: Color = Color("#0B0D12")
		var silver: Color = Color("#D2DAE4")
		var white: Color = Color("#FFFFFF")
		var text_muted: Color = Color("#CBD5E1")

		draw_rect(left_rect, deep_black, true)
		draw_rect(Rect2(12.0, 12.0, left_rect.size.x - 20.0, h - 24.0), silver, false, 4.0)

		# Logo CGA compacto en borde plateado + Año/Set
		var badge: Rect2 = Rect2(44.0, 38.0, 114.0, 44.0)
		draw_rect(badge, Color("#141923"), true)
		draw_rect(badge, silver, false, 2.5)
		_draw_bold_text(font, Vector2(badge.position.x, badge.position.y + 6.0), "CGA", 28, white, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 2)

		_draw_bold_text(font, Vector2(178.0, 46.0), "2026 AETHERKIN TCG  •  GPR", 26, text_muted, HORIZONTAL_ALIGNMENT_LEFT, 680.0, 1)

		var cname: String = _def.name.to_upper()
		var name_sz: int = _fit_font_size(font, cname, 810.0, 48, 28)
		_draw_bold_text(font, Vector2(44.0, 102.0), cname, name_sz, white, HORIZONTAL_ALIGNMENT_LEFT, 810.0, 3)

		var fin_str: String = "%s   •   #%s" % [_format_finish_label(_def, _inst), _def.collector_number]
		var fin_sz: int = _fit_font_size(font, fin_str, 810.0, 27, 18)
		_draw_bold_text(font, Vector2(44.0, 166.0), fin_str, fin_sz, text_muted, HORIZONTAL_ALIGNMENT_LEFT, 810.0, 1)

		if is_err:
			var err_badge: Rect2 = Rect2(44.0, 232.0, 430.0, 56.0)
			draw_rect(err_badge, Color("#065F46"), true)
			draw_rect(err_badge, Color("#F2C44E"), false, 3.0)
			var err_txt: String = "ERROR  •  %s" % (_inst.misprint_tag if not _inst.misprint_tag.is_empty() else "MISPRINT")
			var err_sz: int = _fit_font_size(font, err_txt, err_badge.size.x - 24.0, 24, 16)
			_draw_bold_text(font, Vector2(err_badge.position.x + 12.0, err_badge.position.y + 13.0), err_txt, err_sz, Color("#ECFDF5"), HORIZONTAL_ALIGNMENT_CENTER, err_badge.size.x - 24.0, 2)
			_draw_bold_text(font, Vector2(494.0, 244.0), "CERT # %s" % _inst.cert_number, 25, white, HORIZONTAL_ALIGNMENT_LEFT, 360.0, 1)
			_draw_bold_text(font, Vector2(44.0, 306.0), "CERTIFIED FACTORY ERROR  •  CRYSTAL GRADING AUTHORITY", 18, Color("#94A3B8"), HORIZONTAL_ALIGNMENT_LEFT, 810.0, 1)
		else:
			draw_line(Vector2(44.0, 224.0), Vector2(852.0, 224.0), Color(0.82, 0.86, 0.90, 0.35), 2.0)
			_draw_bold_text(font, Vector2(44.0, 244.0), "CERT # %s" % _inst.cert_number, 28, white, HORIZONTAL_ALIGNMENT_LEFT, 520.0, 2)
			_draw_bold_text(font, Vector2(44.0, 294.0), "CRYSTAL GRADING AUTHORITY  •  OPTICAL CERTIFIED", 19, Color("#94A3B8"), HORIZONTAL_ALIGNMENT_LEFT, 810.0, 1)

		# Lado derecho: bloque blanco limpio con borde fino negro y nota gigante en negro
		draw_rect(right_rect, Color("#FAFAFA"), true)
		var r_frame: Rect2 = Rect2(right_rect.position.x + 12.0, 12.0, right_rect.size.x - 24.0, h - 24.0)
		draw_rect(r_frame, Color("#0F172A"), false, 4.0)

		var desc: String = "ERROR" if is_err else ("GEM MINT" if score >= 9.99 else ("MINT+" if score >= 9.49 else _extract_vgs_descriptor(score)))
		var desc_col: Color = Color("#047857") if is_err else Color("#0B0D12")
		var d_sz: int = _fit_font_size(font, desc, r_frame.size.x - 24.0, 34, 20)
		_draw_bold_text(font, Vector2(r_frame.position.x, 38.0), desc, d_sz, desc_col, HORIZONTAL_ALIGNMENT_CENTER, r_frame.size.x, 3)
		draw_line(Vector2(r_frame.position.x + 26.0, 88.0), Vector2(r_frame.end.x - 26.0, 88.0), Color("#0F172A"), 2.5)

		var g_num: String = _fmt_sub(score)
		var g_sz: int = 172 if g_num.length() <= 2 else 134
		var g_y: float = 104.0 if g_num.length() <= 2 else 128.0
		_draw_bold_text(font, Vector2(r_frame.position.x, g_y), g_num, g_sz, Color("#090A0D"), HORIZONTAL_ALIGNMENT_CENTER, r_frame.size.x, 6)

		_draw_bold_text(font, Vector2(r_frame.position.x, 310.0), "CGA CERTIFIED", 20, Color("#334155"), HORIZONTAL_ALIGNMENT_CENTER, r_frame.size.x, 1)

	func _draw_cga_pristine_front(font: Font, w: float, h: float, is_mask: bool) -> void:
		var bg: Color = Color(0.0, 0.0, 0.94, 1.0) if is_mask else Color("#08090C")
		var gold: Color = Color(0.0, 1.0, 0.0, 1.0) if is_mask else Color("#F0C858")
		var gold_soft: Color = Color(0.0, 0.90, 0.0, 1.0) if is_mask else Color("#D8AE42")
		var text_ivory: Color = Color(0.0, 0.25, 0.0, 1.0) if is_mask else Color("#FFFDF4")

		draw_rect(Rect2(0.0, 0.0, w, h), bg, true)
		# Borde doble dorado metálico de lujo
		draw_rect(Rect2(10.0, 10.0, w - 20.0, h - 20.0), gold, false, 6.0)
		draw_rect(Rect2(22.0, 22.0, w - 44.0, h - 44.0), gold_soft, false, 2.5)

		# Columna izquierda
		var badge: Rect2 = Rect2(48.0, 44.0, 120.0, 46.0)
		draw_rect(badge, Color(0.0, 0.0, 0.98, 1.0) if is_mask else Color("#121318"), true)
		draw_rect(badge, gold, false, 3.0)
		_draw_bold_text(font, Vector2(badge.position.x, badge.position.y + 7.0), "CGA", 29, gold, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 2)

		_draw_bold_text(font, Vector2(186.0, 52.0), "2026 AETHERKIN TCG  •  GPR", 26, gold_soft, HORIZONTAL_ALIGNMENT_LEFT, 680.0, 1)

		var cname: String = _def.name.to_upper()
		var name_sz: int = _fit_font_size(font, cname, 800.0, 48, 28)
		_draw_bold_text(font, Vector2(48.0, 108.0), cname, name_sz, text_ivory, HORIZONTAL_ALIGNMENT_LEFT, 800.0, 3)

		var fin_str: String = "%s   •   #%s" % [_format_finish_label(_def, _inst), _def.collector_number]
		var fin_sz: int = _fit_font_size(font, fin_str, 800.0, 27, 18)
		_draw_bold_text(font, Vector2(48.0, 172.0), fin_str, fin_sz, gold, HORIZONTAL_ALIGNMENT_LEFT, 800.0, 1)

		draw_line(Vector2(48.0, 224.0), Vector2(856.0, 224.0), gold_soft, 2.2)
		_draw_bold_text(font, Vector2(48.0, 242.0), "CERT # %s" % _inst.cert_number, 28, text_ivory, HORIZONTAL_ALIGNMENT_LEFT, 430.0, 2)
		_draw_bold_text(font, Vector2(48.0, 294.0), "GOLD LABEL  •  CRYSTAL GRADING AUTHORITY", 21, gold_soft, HORIZONTAL_ALIGNMENT_LEFT, 800.0, 1)

		# Panel derecho dorado metálico sobre negro obsidiana
		var p_box: Rect2 = Rect2(896.0, 34.0, 348.0, 316.0)
		draw_rect(p_box, Color(0.0, 0.0, 0.98, 1.0) if is_mask else Color("#050608"), true)
		draw_rect(p_box, gold, false, 5.0)
		draw_rect(Rect2(p_box.position + Vector2(9.0, 9.0), p_box.size - Vector2(18.0, 18.0)), gold_soft, false, 1.8)

		# Banda superior PRISTINE en dorado metálico
		_draw_bold_text(font, Vector2(p_box.position.x, p_box.position.y + 18.0), "PRISTINE", 42, gold, HORIZONTAL_ALIGNMENT_CENTER, p_box.size.x, 3)
		draw_line(Vector2(p_box.position.x + 28.0, p_box.position.y + 74.0), Vector2(p_box.end.x - 28.0, p_box.position.y + 74.0), gold, 2.5)

		# Número 10 gigante en dorado metálico reflectante con aire limpio sobre el pie
		_draw_bold_text(font, Vector2(p_box.position.x, p_box.position.y + 88.0), "10", 154, gold, HORIZONTAL_ALIGNMENT_CENTER, p_box.size.x, 6)

		_draw_bold_text(font, Vector2(p_box.position.x, p_box.position.y + 276.0), "★  CGA PRISTINE  ★", 19, gold_soft, HORIZONTAL_ALIGNMENT_CENTER, p_box.size.x, 1)

	func _draw_cga_back() -> void:
		var is_mask: bool = (_draw_mode == MODE_MASK)
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)
		var is_prist: bool = _inst.is_pristine

		var trim_col: Color = Color("#F0C858") if is_prist else Color("#CBD5E1")
		var sub_col: Color = Color("#D4AD46") if is_prist else Color("#94A3B8")

		if is_mask:
			draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.80, 1.0), true)
			draw_rect(Rect2(12.0, 12.0, w - 24.0, h - 24.0), Color(0.0, 0.92, 0.0, 1.0), false, 5.0)
			# Sello holográfico discreto CGA en canal R, preservando nítidos el rombo y el texto CGA
			var m_seal: Rect2 = Rect2(60.0, 182.0, 132.0, 132.0)
			var m_sc: Vector2 = m_seal.get_center()
			draw_rect(m_seal, Color(1.0, 0.0, 0.0, 1.0), true)
			var m_diamond: PackedVector2Array = PackedVector2Array([
				m_sc + Vector2(0.0, -48.0),
				m_sc + Vector2(48.0, 0.0),
				m_sc + Vector2(0.0, 48.0),
				m_sc + Vector2(-48.0, 0.0),
			])
			draw_polyline(m_diamond + PackedVector2Array([m_diamond[0]]), Color(0.0, 0.0, 0.0, 1.0), 3.0, true)
			_draw_bold_text(font, Vector2(m_seal.position.x, m_sc.y - 12.0), "CGA", 24, Color(0.0, 0.0, 0.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER, m_seal.size.x, 2)
			return

		draw_rect(Rect2(0.0, 0.0, w, h), Color("#0A0C10"), true)
		draw_rect(Rect2(12.0, 12.0, w - 24.0, h - 24.0), trim_col, false, 4.5)

		# Izquierda: Logo CGA + sello holográfico discreto
		_draw_bold_text(font, Vector2(56.0, 44.0), "CGA", 56, trim_col, HORIZONTAL_ALIGNMENT_LEFT, 240.0, 3)
		_draw_bold_text(font, Vector2(56.0, 114.0), "CRYSTAL GRADING", 20, sub_col, HORIZONTAL_ALIGNMENT_LEFT, 260.0, 1)
		_draw_bold_text(font, Vector2(56.0, 140.0), "AUTHORITY", 20, sub_col, HORIZONTAL_ALIGNMENT_LEFT, 260.0, 1)

		var holo_seal: Rect2 = Rect2(60.0, 182.0, 132.0, 132.0)
		draw_rect(holo_seal, Color("#7F8EA2"), true)
		draw_rect(holo_seal, trim_col, false, 2.5)
		var sc: Vector2 = holo_seal.get_center()
		var diamond: PackedVector2Array = PackedVector2Array([
			sc + Vector2(0.0, -48.0),
			sc + Vector2(48.0, 0.0),
			sc + Vector2(0.0, 48.0),
			sc + Vector2(-48.0, 0.0),
		])
		draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color("#0F172A"), 3.0, true)
		_draw_bold_text(font, Vector2(holo_seal.position.x, sc.y - 12.0), "CGA", 24, Color("#0F172A"), HORIZONTAL_ALIGNMENT_CENTER, holo_seal.size.x, 2)

		# Centro: Código de barras sobre placa blanca nítida + número cert
		_draw_bold_text(font, Vector2(316.0, 50.0), "OPTICAL AUTHENTICATION", 26, trim_col, HORIZONTAL_ALIGNMENT_CENTER, 608.0, 2)
		var bar_plate: Rect2 = Rect2(332.0, 108.0, 576.0, 114.0)
		draw_rect(bar_plate, Color("#FFFFFF"), true)
		draw_rect(bar_plate, trim_col, false, 2.0)
		_draw_code128_barcode(Rect2(bar_plate.position + Vector2(22.0, 16.0), bar_plate.size - Vector2(44.0, 32.0)), _inst.cert_number + "CGAB", Color("#090A0D"))

		_draw_bold_text(font, Vector2(316.0, 244.0), "CERT # %s" % _inst.cert_number, 32, Color("#F8FAFC"), HORIZONTAL_ALIGNMENT_CENTER, 608.0, 2)
		_draw_bold_text(font, Vector2(316.0, 294.0), "CGA.VERIFY/%s" % _inst.cert_number, 20, sub_col, HORIZONTAL_ALIGNMENT_CENTER, 608.0, 1)

		# Derecha: QR
		var qr_plate: Rect2 = Rect2(972.0, 60.0, 228.0, 228.0)
		draw_rect(qr_plate, Color("#FFFFFF"), true)
		draw_rect(qr_plate, trim_col, false, 2.5)
		_draw_qr_21x21(Rect2(qr_plate.position + Vector2(12.0, 12.0), qr_plate.size - Vector2(24.0, 24.0)), "CGA:" + _inst.cert_number, Color("#090A0D"), Color("#FFFFFF"), true)
		_draw_bold_text(font, Vector2(qr_plate.position.x - 10.0, 304.0), "SCAN VERIFY", 20, trim_col, HORIZONTAL_ALIGNMENT_CENTER, qr_plate.size.x + 20.0, 1)

	# =========================================================================
	# 4. LGA (inspirado 1:1 en TAG — Cero papel, grabado láser blanco esmerilado)
	# =========================================================================

	func _draw_lga_front() -> void:
		# Fondo 100% transparente — solo líneas, tipografía y QR grabados con láser blanco esmerilado
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)

		var etch_bright: Color = Color(0.98, 0.995, 1.0, 0.98)
		var etch_mid: Color = Color(0.96, 0.99, 1.0, 0.92)
		var etch_hair: Color = Color(0.94, 0.98, 1.0, 0.78)

		# Marco técnico de precisión con marcas de esquina láser
		draw_rect(Rect2(16.0, 16.0, w - 32.0, h - 32.0), etch_hair, false, 2.2)
		_draw_corner_ticks(Rect2(16.0, 16.0, w - 32.0, h - 32.0), 22.0, etch_bright, 4.5)

		# Columna izquierda (retícula técnica minimalista)
		var lx: float = 46.0
		var lw: float = 594.0

		_draw_bold_text(font, Vector2(lx, 40.0), "AETHERKIN TCG  //  GPR", 24, etch_mid, HORIZONTAL_ALIGNMENT_LEFT, 480.0, 1)
		var lga_tag: Rect2 = Rect2(lx + lw - 96.0, 34.0, 96.0, 36.0)
		draw_rect(lga_tag, etch_bright, false, 2.2)
		_draw_bold_text(font, Vector2(lga_tag.position.x, lga_tag.position.y + 4.0), "LGA", 23, etch_bright, HORIZONTAL_ALIGNMENT_CENTER, lga_tag.size.x, 2)

		draw_line(Vector2(lx, 84.0), Vector2(lx + lw, 84.0), etch_hair, 1.8)

		var cname: String = _def.name.to_upper()
		var name_sz: int = _fit_font_size(font, cname, lw, 46, 26)
		_draw_bold_text(font, Vector2(lx, 102.0), cname, name_sz, etch_bright, HORIZONTAL_ALIGNMENT_LEFT, lw, 3)

		var fin_str: String = "%s   //   #%s" % [_format_finish_label(_def, _inst), _def.collector_number]
		var fin_sz: int = _fit_font_size(font, fin_str, lw, 25, 17)
		_draw_bold_text(font, Vector2(lx, 166.0), fin_str, fin_sz, etch_mid, HORIZONTAL_ALIGNMENT_LEFT, lw, 1)

		draw_line(Vector2(lx, 214.0), Vector2(lx + lw, 214.0), etch_hair, 1.8)

		var cond: CardCondition = _inst.condition
		var cf_p: int = roundi(cond.worst_centering_ratio() * 100.0) if cond != null else 50
		var cb_p: int = roundi(cond.worst_back_centering_ratio() * 100.0) if cond != null else 50
		_draw_bold_text(font, Vector2(lx, 232.0), "CERT  # %s" % _inst.cert_number, 26, etch_bright, HORIZONTAL_ALIGNMENT_LEFT, lw, 2)
		_draw_bold_text(font, Vector2(lx, 274.0), "CTR  F %d/%d  •  B %d/%d" % [cf_p, 100 - cf_p, cb_p, 100 - cb_p], 21, etch_mid, HORIZONTAL_ALIGNMENT_LEFT, lw, 1)
		_draw_bold_text(font, Vector2(lx, 312.0), "LASER OPTICAL IMAGING  //  RANKED", 18, etch_hair, HORIZONTAL_ALIGNMENT_LEFT, lw, 1)

		# Línea vertical fina + Código QR grabado al láser
		draw_line(Vector2(664.0, 32.0), Vector2(664.0, h - 32.0), etch_hair, 2.2)

		var qr_rect: Rect2 = Rect2(688.0, 56.0, 212.0, 212.0)
		draw_rect(Rect2(qr_rect.position - Vector2(6.0, 6.0), qr_rect.size + Vector2(12.0, 12.0)), etch_hair, false, 2.0)
		_draw_qr_21x21(qr_rect, "LGA:" + _inst.cert_number, etch_bright, Color(0.0, 0.0, 0.0, 0.0), false)
		_draw_bold_text(font, Vector2(674.0, 290.0), "FORENSIC REPORT", 19, etch_mid, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 1)
		_draw_bold_text(font, Vector2(674.0, 318.0), "SCAN LASER QR", 17, etch_hair, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 1)

		# Línea vertical fina + Bloque de puntuación principal y puntaje forense sobre 1000
		draw_line(Vector2(924.0, 32.0), Vector2(924.0, h - 32.0), etch_hair, 2.2)

		var rx: float = 940.0
		var rw: float = 304.0
		var lga_score_f: float = _inst.grade_score if _inst.grade_score > 0.0 else float(_inst.psa_grade)
		var tier_lbl: String = "PRISTINE 10" if _inst.is_pristine else ("GEM MINT 10" if lga_score_f >= 9.99 else ("MINT 9" if lga_score_f >= 8.99 else "%s %s" % [_extract_vgs_descriptor(lga_score_f), _fmt_sub(lga_score_f)]))
		var tier_sz: int = _fit_font_size(font, tier_lbl, rw - 8.0, 34, 22)
		_draw_bold_text(font, Vector2(rx, 44.0), tier_lbl, tier_sz, etch_bright, HORIZONTAL_ALIGNMENT_CENTER, rw, 3)
		draw_line(Vector2(rx + 18.0, 96.0), Vector2(rx + rw - 18.0, 96.0), etch_hair, 2.0)

		var score_val: int = _inst.score_1000 if _inst.score_1000 > 0 else (_inst.psa_grade * 100)
		var score_str: String = str(score_val)
		var sc_sz: int = 124 if score_str.length() <= 3 else 104
		_draw_bold_text(font, Vector2(rx, 108.0), score_str, sc_sz, etch_bright, HORIZONTAL_ALIGNMENT_CENTER, rw, 5)
		_draw_bold_text(font, Vector2(rx, 250.0), "/ 1000", 38, etch_mid, HORIZONTAL_ALIGNMENT_CENTER, rw, 2)
		_draw_bold_text(font, Vector2(rx, 306.0), "SCORE %d / 1000" % score_val, 20, etch_mid, HORIZONTAL_ALIGNMENT_CENTER, rw, 1)

	func _draw_lga_back() -> void:
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)

		var etch_bright: Color = Color(0.98, 0.995, 1.0, 0.98)
		var etch_mid: Color = Color(0.96, 0.99, 1.0, 0.92)
		var etch_hair: Color = Color(0.94, 0.98, 1.0, 0.78)

		draw_rect(Rect2(16.0, 16.0, w - 32.0, h - 32.0), etch_hair, false, 2.2)
		_draw_corner_ticks(Rect2(16.0, 16.0, w - 32.0, h - 32.0), 22.0, etch_bright, 4.5)

		# Izquierda: Wordmark minimalista LGA grabado al láser
		_draw_bold_text(font, Vector2(52.0, 86.0), "LGA", 96, etch_bright, HORIZONTAL_ALIGNMENT_CENTER, 326.0, 5)
		draw_line(Vector2(76.0, 206.0), Vector2(354.0, 206.0), etch_hair, 2.0)
		_draw_bold_text(font, Vector2(52.0, 224.0), "LASER GRADING", 22, etch_mid, HORIZONTAL_ALIGNMENT_CENTER, 326.0, 1)
		_draw_bold_text(font, Vector2(52.0, 254.0), "AUTHORITY", 22, etch_mid, HORIZONTAL_ALIGNMENT_CENTER, 326.0, 1)

		draw_line(Vector2(414.0, 34.0), Vector2(414.0, h - 34.0), etch_hair, 2.2)

		# Derecha: Enlace digital de reporte forense + barra de código técnica grabada
		var rx: float = 454.0
		var rw: float = 774.0
		_draw_bold_text(font, Vector2(rx, 50.0), "DIGITAL FORENSIC REPORT  //  1000-PT ARCHIVE", 21, etch_mid, HORIZONTAL_ALIGNMENT_LEFT, rw, 1)

		var verify_url: String = "LGA.VERIFY/%s" % _inst.cert_number
		var url_sz: int = _fit_font_size(font, verify_url, rw, 42, 26)
		_draw_bold_text(font, Vector2(rx, 88.0), verify_url, url_sz, etch_bright, HORIZONTAL_ALIGNMENT_LEFT, rw, 3)

		var bar_rect: Rect2 = Rect2(rx, 166.0, 744.0, 96.0)
		_draw_code128_barcode(bar_rect, _inst.cert_number + "LGAB", etch_bright)

		_draw_bold_text(font, Vector2(rx, 282.0), "CERT #%s   •   PATENTED LASER-ETCHED SLAB" % _inst.cert_number, 22, etch_mid, HORIZONTAL_ALIGNMENT_LEFT, rw, 1)

	# =========================================================================
	# Helpers gráficos de alta precisión (Code-128, QR 21×21, biseles, tipografía)
	# =========================================================================

	func _draw_code128_barcode(rect: Rect2, seed_str: String, bar_col: Color) -> void:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(absi(seed_str.hash())) ^ 0x4C128A

		# Start Code B (11 mods) + 10 símbolos (110 mods) + Stop (13 mods) = 134 módulos exactos
		var widths: PackedInt32Array = PackedInt32Array([2, 1, 1, 2, 1, 4])
		for _s: int in range(10):
			var pat: String = CODE128_PATTERNS[rng.randi() % CODE128_PATTERNS.size()]
			for ch_i: int in range(pat.length()):
				widths.append(int(pat.unicode_at(ch_i)) - 48)
		for stop_w: int in [2, 3, 3, 1, 1, 1, 2]:
			widths.append(stop_w)

		var total_mods: int = 0
		for w_val: int in widths:
			total_mods += w_val
		if total_mods <= 0:
			return

		var mod_px: float = rect.size.x / float(total_mods)
		var cursor_mod: int = 0
		for idx: int in range(widths.size()):
			var mw: int = widths[idx]
			if idx % 2 == 0:
				var x0: float = floorf(rect.position.x + float(cursor_mod) * mod_px)
				var x1: float = ceilf(rect.position.x + float(cursor_mod + mw) * mod_px)
				var bw: float = maxf(1.0, x1 - x0)
				draw_rect(Rect2(x0, rect.position.y, bw, rect.size.y), bar_col, true)
			cursor_mod += mw

	func _draw_qr_21x21(
		rect: Rect2,
		seed_str: String,
		fg_col: Color,
		bg_col: Color,
		draw_bg: bool
	) -> void:
		if draw_bg:
			draw_rect(rect, bg_col, true)

		var grid_n: int = 21
		var cell_w: float = rect.size.x / float(grid_n)
		var cell_h: float = rect.size.y / float(grid_n)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(absi(seed_str.hash())) ^ 0x219F7B

		for row: int in range(grid_n):
			for col: int in range(grid_n):
				var is_dark: bool = false
				var in_tl: bool = (row <= 7 and col <= 7)
				var in_tr: bool = (row <= 7 and col >= 13)
				var in_bl: bool = (row >= 13 and col <= 7)

				if in_tl:
					is_dark = _qr_finder_pixel(row, col)
				elif in_tr:
					is_dark = _qr_finder_pixel(row, col - 14)
				elif in_bl:
					is_dark = _qr_finder_pixel(row - 14, col)
				elif row == 6 or col == 6:
					is_dark = ((row + col) % 2 == 0)
				elif row == 13 and col == 8:
					is_dark = true
				else:
					is_dark = (rng.randi() % 100) < 49

				if is_dark:
					var x0: float = floorf(rect.position.x + float(col) * cell_w)
					var y0: float = floorf(rect.position.y + float(row) * cell_h)
					var x1: float = ceilf(rect.position.x + float(col + 1) * cell_w)
					var y1: float = ceilf(rect.position.y + float(row + 1) * cell_h)
					draw_rect(Rect2(x0, y0, maxf(1.0, x1 - x0), maxf(1.0, y1 - y0)), fg_col, true)

	func _qr_finder_pixel(r: int, c: int) -> bool:
		if r < 0 or r > 6 or c < 0 or c > 6:
			return false
		if r == 0 or r == 6 or c == 0 or c == 6:
			return true
		if r >= 2 and r <= 4 and c >= 2 and c <= 4:
			return true
		return false

	func _draw_chamfered_rect(
		rect: Rect2,
		chamfer: float,
		col: Color,
		filled: bool,
		line_width: float = 2.0
	) -> void:
		var x0: float = rect.position.x
		var y0: float = rect.position.y
		var x1: float = rect.end.x
		var y1: float = rect.end.y
		var c: float = minf(chamfer, minf(rect.size.x, rect.size.y) * 0.4)
		var poly: PackedVector2Array = PackedVector2Array([
			Vector2(x0 + c, y0),
			Vector2(x1 - c, y0),
			Vector2(x1, y0 + c),
			Vector2(x1, y1 - c),
			Vector2(x1 - c, y1),
			Vector2(x0 + c, y1),
			Vector2(x0, y1 - c),
			Vector2(x0, y0 + c),
		])
		if filled:
			draw_colored_polygon(poly, col)
		else:
			var closed: PackedVector2Array = poly.duplicate()
			closed.append(poly[0])
			draw_polyline(closed, col, line_width, true)

	func _draw_corner_ticks(rect: Rect2, arm: float, col: Color, width: float) -> void:
		var x0: float = rect.position.x
		var y0: float = rect.position.y
		var x1: float = rect.end.x
		var y1: float = rect.end.y
		draw_line(Vector2(x0, y0), Vector2(x0 + arm, y0), col, width)
		draw_line(Vector2(x0, y0), Vector2(x0, y0 + arm), col, width)
		draw_line(Vector2(x1 - arm, y0), Vector2(x1, y0), col, width)
		draw_line(Vector2(x1, y0), Vector2(x1, y0 + arm), col, width)
		draw_line(Vector2(x0, y1), Vector2(x0 + arm, y1), col, width)
		draw_line(Vector2(x0, y1 - arm), Vector2(x0, y1), col, width)
		draw_line(Vector2(x1 - arm, y1), Vector2(x1, y1), col, width)
		draw_line(Vector2(x1, y1 - arm), Vector2(x1, y1), col, width)

	func _draw_vertical_gradient(rect: Rect2, top_col: Color, bot_col: Color, bands: int) -> void:
		var step_h: float = rect.size.y / float(bands)
		for i: int in range(bands):
			var t: float = float(i) / float(maxi(1, bands - 1))
			var col: Color = top_col.lerp(bot_col, t)
			draw_rect(Rect2(rect.position.x, rect.position.y + float(i) * step_h, rect.size.x, step_h + 1.0), col, true)

	func _format_finish_label(card_def: CardDefinition, card_inst: CardInstance) -> String:
		var fin: String = card_inst.finish.to_lower()
		match fin:
			"gold_etched":
				return "HYPER RARE GOLD ETCHED"
			"full_art_holo":
				if card_def.rarity == "illustration_rare":
					return "ILLUSTRATION RARE"
				return "FULL ART HOLO"
			"holo_foil":
				if card_def.rarity == "double_rare_ex":
					return "DOUBLE RARE EX HOLO"
				return "HOLO FOIL"
			"reverse_holo":
				return "REVERSE HOLO"
			_:
				return "STANDARD EDITION"

	func _extract_pca_descriptor() -> String:
		var raw: String = _inst.grade_label.strip_edges()
		var suffix: String = " %d" % _inst.psa_grade
		if raw.ends_with(suffix):
			return raw.substr(0, raw.length() - suffix.length()).strip_edges()
		if raw.is_empty():
			return "GEM MT" if _inst.psa_grade >= 10 else "MINT"
		return raw

	func _extract_vgs_descriptor(score: float) -> String:
		if score >= 9.99:
			return "PRISTINE"
		if score >= 9.49:
			return "GEM MINT"
		if score >= 8.99:
			return "MINT"
		if score >= 8.49:
			return "NM-MT+"
		if score >= 7.99:
			return "NM-MT"
		if score >= 7.49:
			return "NM+"
		if score >= 6.99:
			return "NM"
		return "EX-MT"

	func _fmt_sub(v: float) -> String:
		if is_equal_approx(v, roundf(v)):
			return str(int(roundf(v)))
		return "%.1f" % v

	func _fit_font_size(font: Font, txt: String, max_w: float, start_size: int, min_size: int) -> int:
		var sz: int = start_size
		while sz > min_size:
			var measured: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, sz).x
			if measured <= max_w:
				return sz
			sz -= 2
		return min_size

	func _draw_bold_text(
		font: Font,
		pos: Vector2,
		txt: String,
		font_size: int,
		col: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
		width: float = -1.0,
		bold_outline: int = 0
	) -> void:
		var baseline_y: float = pos.y + font.get_ascent(font_size)
		var base_pos: Vector2 = Vector2(pos.x, baseline_y)
		if bold_outline > 0:
			draw_string_outline(font, base_pos, txt, align, width, font_size, bold_outline, col)
		draw_string(font, base_pos, txt, align, width, font_size, col)
