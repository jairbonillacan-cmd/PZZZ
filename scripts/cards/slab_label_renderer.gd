class_name SlabLabelRenderer
extends RefCounted
## Renderizador de etiquetas de alta resolución (1280×384, frente y reverso) y mapas de máscara
## metálica/holográfica (R=holo lighthouse, G=metal cepillado/oro, B=obsidiana mate) para
## PCA, VGS, CGA y LGA — marca Dekimon TCG.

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

static var _in_flight_slabs: Dictionary = {}
static var _in_flight_fallbacks: Dictionary = {}


static func clear_caches() -> void:
	_in_flight_slabs.clear()
	_in_flight_fallbacks.clear()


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
				back_img.fill(Color("#0A0A0D"))
				front_mask_img.fill(Color(0.0, 0.0, 0.96, 1.0))
				back_mask_img.fill(Color(0.0, 0.0, 0.96, 1.0))
			elif card_inst.grade_score >= 9.49:
				front_img.fill(Color("#C89B32"))
				back_img.fill(Color("#1F222A"))
				front_mask_img.fill(Color(0.0, 0.90, 0.0, 1.0))
				back_mask_img.fill(Color(0.0, 0.45, 0.0, 1.0))
			elif card_inst.grade_score >= 8.49:
				front_img.fill(Color("#BFC6D1"))
				back_img.fill(Color("#23262E"))
				front_mask_img.fill(Color(0.0, 0.85, 0.0, 1.0))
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
			front_img.fill_rect(Rect2i(6, 6, w - 12, 3), Color(0.98, 0.995, 1.0, 0.98))
			back_img.fill(Color(0.0, 0.0, 0.0, 0.0))
			back_img.fill_rect(Rect2i(6, 6, w - 12, 3), Color(0.98, 0.995, 1.0, 0.98))
		_:
			front_img.fill(Color("#C8161D"))
			front_img.fill_rect(Rect2i(6, 6, w - 12, h - 12), Color("#FAF9F6"))
			back_img.fill(Color("#C8161D"))
			back_img.fill_rect(Rect2i(5, 5, w - 10, h - 10), Color("#FAF9F6"))
			front_mask_img.fill_rect(Rect2i(118, 64, 20, 10), Color(1.0, 0.0, 0.0, 1.0))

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
	var tree: SceneTree = owner_node.get_tree() if owner_node != null else null
	if tree == null or tree.root == null:
		return

	# Placeholder CPU seguro compartido para evitar duplicar bakes en vuelo y liberar cada SubViewport en cuanto se lee.
	var fallback_bundle: Dictionary = {}
	var existing_fb: Variant = _in_flight_fallbacks.get(cache_key, null)
	if existing_fb is Dictionary:
		fallback_bundle = existing_fb as Dictionary
	else:
		fallback_bundle = _build_cpu_label_bundle(card_inst)
		_in_flight_fallbacks[cache_key] = fallback_bundle
	_apply_bundle_to_mats(fallback_bundle, front_mat, back_mat)

	if _in_flight_slabs.has(cache_key):
		(_in_flight_slabs[cache_key] as Array).append({"front": front_mat, "back": back_mat})
		return
	_in_flight_slabs[cache_key] = [{"front": front_mat, "back": back_mat}]

	var vp_fa: SubViewport = _spawn_label_vp(tree.root, card_def, card_inst, value_usd, SIDE_FRONT, MODE_ALBEDO, is_lga)
	var vp_ba: SubViewport = _spawn_label_vp(tree.root, card_def, card_inst, value_usd, SIDE_BACK, MODE_ALBEDO, is_lga)
	var vp_fm: SubViewport = null
	var vp_bm: SubViewport = null
	if not is_lga:
		vp_fm = _spawn_label_vp(tree.root, card_def, card_inst, value_usd, SIDE_FRONT, MODE_MASK, false)
		vp_bm = _spawn_label_vp(tree.root, card_def, card_inst, value_usd, SIDE_BACK, MODE_MASK, false)

	await tree.process_frame
	await tree.process_frame

	var tex_fa: ImageTexture = await _readback_vp_texture(vp_fa, tree) if is_instance_valid(vp_fa) else null
	var tex_ba: ImageTexture = await _readback_vp_texture(vp_ba, tree) if is_instance_valid(vp_ba) else null
	var tex_fm: ImageTexture = null
	var tex_bm: ImageTexture = null

	if is_lga:
		var black_img: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
		black_img.fill(Color(0.0, 0.0, 0.0, 1.0))
		tex_fm = ImageTexture.create_from_image(black_img)
		tex_bm = tex_fm
	else:
		tex_fm = await _readback_vp_texture(vp_fm, tree) if is_instance_valid(vp_fm) else null
		tex_bm = await _readback_vp_texture(vp_bm, tree) if is_instance_valid(vp_bm) else null

	var bundle: Dictionary = {}
	if tex_fa != null:
		bundle["front_albedo"] = tex_fa
	if tex_fm != null:
		bundle["front_mask"] = tex_fm
	if tex_ba != null:
		bundle["back_albedo"] = tex_ba
	if tex_bm != null:
		bundle["back_mask"] = tex_bm

	var waiters: Array = _in_flight_slabs.get(cache_key, []) as Array
	_in_flight_slabs.erase(cache_key)
	_in_flight_fallbacks.erase(cache_key)
	if not bundle.is_empty():
		CardRenderCache.put_slab_bundle(cache_key, bundle)
		for w_v: Variant in waiters:
			if w_v is Dictionary:
				var wd: Dictionary = w_v
				var fm_w: ShaderMaterial = wd.get("front", null) as ShaderMaterial
				var bm_w: ShaderMaterial = wd.get("back", null) as ShaderMaterial
				_apply_bundle_to_mats(bundle, fm_w, bm_w)

	var vps: Array[Variant] = [vp_fa, vp_ba, vp_fm, vp_bm]
	for vp_item: Variant in vps:
		if vp_item != null and is_instance_valid(vp_item) and vp_item is SubViewport:
			(vp_item as SubViewport).queue_free()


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
	var result: ImageTexture = null
	var vp_tex: ViewportTexture = vp.get_texture()
	if vp_tex != null:
		var img: Image = vp_tex.get_image()
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			result = ImageTexture.create_from_image(img)
	vp.queue_free()
	return result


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
	# 1. PCA (inspirado 1:1 en PSA moderno — equilibrio limpio sin huecos muertos)
	# =========================================================================

	func _draw_pca_front() -> void:
		var is_mask: bool = (_draw_mode == MODE_MASK)
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)

		var seal_rect: Rect2 = Rect2(590.0, 332.0, 100.0, 44.0)

		if is_mask:
			draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.0, 1.0), true)
			# Escudo compacto holográfico (lighthouse foil) en el centro inferior del marco rojo
			_draw_chamfered_rect(seal_rect, 8.0, Color(1.0, 0.0, 0.0, 1.0), true)
			_draw_bold_text(font, Vector2(seal_rect.position.x, seal_rect.position.y + 8.0), "PCA", 22, Color(0.0, 0.0, 0.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER, seal_rect.size.x, 2)
			return

		var crimson: Color = Color("#C8161D")
		var crimson_dark: Color = Color("#9F1218")
		var paper: Color = Color("#FAF9F6")
		var ink_black: Color = Color("#0D1117")
		var ink_sub: Color = Color("#2B3442")

		# Borde exterior rojo carmesí + fondo papel blanco mate
		draw_rect(Rect2(0.0, 0.0, w, h), crimson, true)
		_draw_chamfered_rect(Rect2(18.0, 18.0, w - 36.0, h - 36.0), 10.0, paper, true)

		# Micro-trama de seguridad tipo guilloché muy tenue
		for ly: int in range(36, int(h) - 36, 12):
			draw_line(Vector2(34.0, float(ly)), Vector2(w - 34.0, float(ly)), Color(0.86, 0.84, 0.80, 0.26), 1.0)

		# Doble borde rojo fino interior con esquinas biseladas
		_draw_chamfered_rect(Rect2(28.0, 28.0, w - 56.0, h - 56.0), 14.0, crimson, false, 3.5)

		# Pestaña oficial PCA integrada en el centro superior del marco rojo
		var top_tab: Rect2 = Rect2(566.0, 8.0, 148.0, 42.0)
		_draw_chamfered_rect(top_tab, 7.0, crimson, true)
		_draw_chamfered_rect(Rect2(top_tab.position + Vector2(3.5, 3.5), top_tab.size - Vector2(7.0, 7.0)), 5.0, paper, false, 2.0)
		_draw_bold_text(font, Vector2(top_tab.position.x, top_tab.position.y + 6.0), "PCA", 26, Color("#FFFFFF"), HORIZONTAL_ALIGNMENT_CENTER, top_tab.size.x, 2)

		# Escudo holográfico compacto (lighthouse foil) centrado en el borde inferior
		_draw_chamfered_rect(seal_rect, 8.0, Color("#8898AC"), true)
		_draw_chamfered_rect(seal_rect, 8.0, Color("#475569"), false, 2.2)
		var scx: float = seal_rect.position.x + seal_rect.size.x * 0.5
		for ray_i: int in range(-2, 3):
			var rx_ray: float = scx + float(ray_i) * 16.0
			draw_line(Vector2(rx_ray - 7.0, seal_rect.position.y + 4.0), Vector2(rx_ray + 7.0, seal_rect.end.y - 4.0), Color("#CBD5E1"), 1.5)
		_draw_bold_text(font, Vector2(seal_rect.position.x, seal_rect.position.y + 8.0), "PCA", 22, Color("#0F172A"), HORIZONTAL_ALIGNMENT_CENTER, seal_rect.size.x, 2)

		# Bloque izquierdo equilibrado (x = 56..816): datos carta + código de barras ancho
		var lx: float = 56.0
		var left_max_w: float = 758.0
		_draw_bold_text(font, Vector2(lx, 54.0), "%s DEKIMON TCG  •  %s" % [_set_year_str(), _set_code_str()], 30, ink_sub, HORIZONTAL_ALIGNMENT_LEFT, left_max_w, 1)

		var card_title: String = _def.name.to_upper()
		var name_sz: int = _fit_font_size(font, card_title, left_max_w, 50, 28)
		_draw_bold_text(font, Vector2(lx, 98.0), card_title, name_sz, ink_black, HORIZONTAL_ALIGNMENT_LEFT, left_max_w, 3)

		var finish_pretty: String = _format_finish_label(_def, _inst)
		var sub_line: String = "%s   #%s" % [finish_pretty, _def.collector_number]
		var sub_sz: int = _fit_font_size(font, sub_line, left_max_w, 29, 18)
		_draw_bold_text(font, Vector2(lx, 160.0), sub_line, sub_sz, ink_sub, HORIZONTAL_ALIGNMENT_LEFT, left_max_w, 1)

		# Código de barras Code-128 ancho y nítido alineado con el cert de la derecha
		var bar_rect: Rect2 = Rect2(lx, 222.0, 540.0, 82.0)
		_draw_code128_barcode(bar_rect, _inst.cert_number + "PCA", ink_black)

		# Separador vertical sutil entre información y bloque de grado
		draw_line(Vector2(836.0, 54.0), Vector2(836.0, 322.0), Color(0.84, 0.81, 0.77, 0.85), 2.0)

		# Bloque derecho (x = 852..1224): descriptor de grado, nota gigante y cert de 8 dígitos debajo
		var rx: float = 852.0
		var rw: float = 372.0
		var grade_title: String = _extract_pca_descriptor()
		var gt_sz: int = _fit_font_size(font, grade_title, rw - 12.0, 42, 24)
		_draw_bold_text(font, Vector2(rx, 48.0), grade_title, gt_sz, crimson_dark if _inst.psa_grade >= 10 else ink_black, HORIZONTAL_ALIGNMENT_CENTER, rw, 2)

		var grade_num: String = str(_inst.psa_grade)
		_draw_bold_text(font, Vector2(rx, 96.0), grade_num, 148, ink_black, HORIZONTAL_ALIGNMENT_CENTER, rw, 6)

		# Número de certificado de 8 dígitos centrado bajo el grado (estilo PSA moderno)
		_draw_bold_text(font, Vector2(rx, 268.0), _inst.cert_number, 32, ink_black, HORIZONTAL_ALIGNMENT_CENTER, rw, 2)

	func _draw_pca_back() -> void:
		var is_mask: bool = (_draw_mode == MODE_MASK)
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)

		var left_seal: Rect2 = Rect2(64.0, 82.0, 148.0, 220.0)

		if is_mask:
			draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.0, 1.0), true)
			# Sello holográfico vertical de seguridad en el lateral izquierdo
			_draw_chamfered_rect(left_seal, 10.0, Color(1.0, 0.0, 0.0, 1.0), true)
			_draw_bold_text(font, Vector2(left_seal.position.x, left_seal.position.y + 82.0), "PCA", 36, Color(0.0, 0.0, 0.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER, left_seal.size.x, 2)
			_draw_bold_text(font, Vector2(left_seal.position.x, left_seal.position.y + 132.0), "SECURITY", 16, Color(0.0, 0.0, 0.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER, left_seal.size.x, 1)
			return

		var crimson: Color = Color("#C8161D")
		var paper: Color = Color("#FAF9F6")
		var ink_black: Color = Color("#0D1117")
		var ink_sub: Color = Color("#334155")

		draw_rect(Rect2(0.0, 0.0, w, h), paper, true)

		# Marca de agua diagonal repetida muy tenue (recortada luego por el marco carmesí)
		var wm_col: Color = Color(0.80, 0.65, 0.65, 0.22)
		draw_set_transform(Vector2(640.0, 192.0), deg_to_rad(-18.0), Vector2.ONE)
		for wy: int in range(-220, 240, 58):
			_draw_bold_text(font, Vector2(-680.0, float(wy)), "PCA   PCA   PCA   PCA   PCA   PCA   PCA   PCA", 22, wm_col, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 1)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Marco carmesí exterior + borde biselado interior sobre la marca de agua
		draw_rect(Rect2(0.0, 0.0, w, 14.0), crimson, true)
		draw_rect(Rect2(0.0, h - 14.0, w, 14.0), crimson, true)
		draw_rect(Rect2(0.0, 0.0, 14.0, h), crimson, true)
		draw_rect(Rect2(w - 14.0, 0.0, 14.0, h), crimson, true)
		draw_rect(Rect2(14.0, 14.0, w - 28.0, h - 28.0), crimson, false, 3.0)
		_draw_chamfered_rect(Rect2(24.0, 24.0, w - 48.0, h - 48.0), 12.0, crimson, false, 3.0)

		# Columna izquierda: Sello vertical holográfico lighthouse
		_draw_chamfered_rect(left_seal, 10.0, Color("#8898AC"), true)
		_draw_chamfered_rect(left_seal, 10.0, Color("#475569"), false, 2.5)
		var lcx: float = left_seal.position.x + left_seal.size.x * 0.5
		for ray_i: int in range(-3, 4):
			var rx_r: float = lcx + float(ray_i) * 18.0
			draw_line(Vector2(rx_r - 12.0, left_seal.position.y + 12.0), Vector2(rx_r + 12.0, left_seal.end.y - 12.0), Color("#CBD5E1"), 1.6)
		_draw_bold_text(font, Vector2(left_seal.position.x, left_seal.position.y + 82.0), "PCA", 36, Color("#0F172A"), HORIZONTAL_ALIGNMENT_CENTER, left_seal.size.x, 2)
		_draw_bold_text(font, Vector2(left_seal.position.x, left_seal.position.y + 132.0), "SECURITY", 16, Color("#0F172A"), HORIZONTAL_ALIGNMENT_CENTER, left_seal.size.x, 1)

		# Columna central (x = 248..912): Escudo PCA, título, código de barras limpio y cert
		var cx: float = 248.0
		var cw: float = 664.0
		var logo_rect: Rect2 = Rect2(cx + (cw - 210.0) * 0.5, 48.0, 210.0, 64.0)
		draw_rect(logo_rect, crimson, true)
		draw_rect(Rect2(logo_rect.position + Vector2(4.0, 4.0), logo_rect.size - Vector2(8.0, 8.0)), paper, false, 2.5)
		_draw_bold_text(font, Vector2(logo_rect.position.x, logo_rect.position.y + 10.0), "PCA", 42, Color("#FFFFFF"), HORIZONTAL_ALIGNMENT_CENTER, logo_rect.size.x, 3)

		_draw_bold_text(font, Vector2(cx, 126.0), "PREMIER CARD AUTHENTICATORS", 25, ink_black, HORIZONTAL_ALIGNMENT_CENTER, cw, 2)

		var back_bar: Rect2 = Rect2(cx + 46.0, 174.0, cw - 92.0, 80.0)
		_draw_code128_barcode(back_bar, _inst.cert_number + "PCAB", ink_black)
		_draw_bold_text(font, Vector2(cx, 272.0), "CERT # %s   •   PCA.VERIFY" % _inst.cert_number, 24, ink_black, HORIZONTAL_ALIGNMENT_CENTER, cw, 1)

		# Columna derecha: QR 21×21 enmarcado
		var qr_rect: Rect2 = Rect2(962.0, 56.0, 216.0, 216.0)
		draw_rect(Rect2(qr_rect.position - Vector2(8.0, 8.0), qr_rect.size + Vector2(16.0, 16.0)), Color("#FFFFFF"), true)
		draw_rect(Rect2(qr_rect.position - Vector2(8.0, 8.0), qr_rect.size + Vector2(16.0, 16.0)), crimson, false, 2.5)
		_draw_qr_21x21(qr_rect, "PCA:" + _inst.cert_number, ink_black, Color("#FFFFFF"), true)
		_draw_bold_text(font, Vector2(qr_rect.position.x - 16.0, 290.0), "SCAN TO VERIFY", 20, ink_black, HORIZONTAL_ALIGNMENT_CENTER, qr_rect.size.x + 32.0, 1)
		_draw_bold_text(font, Vector2(qr_rect.position.x - 16.0, 318.0), "PCA.CERT/%s" % _inst.cert_number, 17, ink_sub, HORIZONTAL_ALIGNMENT_CENTER, qr_rect.size.x + 32.0, 1)

	# =========================================================================
	# 2. VGS (inspirado 1:1 en BGS / Beckett — celdas 2×2 encuadradas, cero huecos)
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
		var cell_fill: Color = Color("#0E1015")
		var line_col: Color = Color(0.91, 0.75, 0.33, 0.78)

		var mask_bg: Color = Color(0.0, 0.0, 0.96, 1.0)
		var mask_fg: Color = Color(0.0, 1.0, 0.0, 1.0)
		var mask_box: Color = Color(0.0, 0.0, 0.98, 1.0)
		var mask_cell: Color = Color(0.0, 0.0, 0.97, 1.0)

		if is_gold:
			bg_top = Color("#C89B32")
			bg_bot = Color("#9F7318")
			border_col = Color("#090A0D")
			text_primary = Color("#08090C")
			text_secondary = Color("#161920")
			box_fill = Color("#D4A940")
			cell_fill = Color("#BD9028")
			line_col = Color(0.06, 0.07, 0.09, 0.65)
			mask_bg = Color(0.0, 0.90, 0.0, 1.0)
			mask_fg = Color(0.0, 0.0, 0.0, 1.0)
			mask_box = Color(0.0, 0.95, 0.0, 1.0)
			mask_cell = Color(0.0, 0.88, 0.0, 1.0)
		elif is_silver:
			bg_top = Color("#BFC6D1")
			bg_bot = Color("#99A3B2")
			border_col = Color("#090B10")
			text_primary = Color("#080A0E")
			text_secondary = Color("#1B212C")
			box_fill = Color("#CBD2DC")
			cell_fill = Color("#B2BAC7")
			line_col = Color(0.07, 0.09, 0.12, 0.60)
			mask_bg = Color(0.0, 0.85, 0.0, 1.0)
			mask_fg = Color(0.0, 0.0, 0.0, 1.0)
			mask_box = Color(0.0, 0.90, 0.0, 1.0)
			mask_cell = Color(0.0, 0.82, 0.0, 1.0)
		elif not is_black:
			bg_top = Color("#F1F3F6")
			bg_bot = Color("#E2E6EC")
			border_col = Color("#1E2430")
			text_primary = Color("#11151C")
			text_secondary = Color("#334155")
			box_fill = Color("#FFFFFF")
			cell_fill = Color("#F8FAFC")
			line_col = Color(0.18, 0.22, 0.28, 0.45)
			mask_bg = Color(0.0, 0.14, 0.0, 1.0)
			mask_fg = Color(0.0, 0.0, 0.0, 1.0)
			mask_box = Color(0.0, 0.10, 0.0, 1.0)
			mask_cell = Color(0.0, 0.10, 0.0, 1.0)

		var c_border: Color = mask_fg if is_mask else border_col
		var c_primary: Color = mask_fg if is_mask else text_primary
		var c_secondary: Color = mask_fg if is_mask else text_secondary
		var c_line: Color = mask_fg if is_mask else line_col
		var c_cell: Color = mask_cell if is_mask else cell_fill

		if is_mask:
			draw_rect(Rect2(0.0, 0.0, w, h), mask_bg, true)
		else:
			_draw_vertical_gradient(Rect2(0.0, 0.0, w, h), bg_top, bg_bot, 24)

		# Doble marco perimetral sobrio estilo Beckett
		draw_rect(Rect2(10.0, 10.0, w - 20.0, h - 20.0), c_border, false, 6.0)
		draw_rect(Rect2(22.0, 22.0, w - 44.0, h - 44.0), c_border, false, 2.0)

		# Panel izquierdo (x = 48..874): cabecera de carta arriba + registro y rejilla 2×2 abajo
		var lx: float = 48.0
		var lw: float = 826.0

		_draw_bold_text(font, Vector2(lx, 36.0), "%s DEKIMON TCG  •  %s" % [_set_year_str(), _set_code_str()], 25, c_secondary, HORIZONTAL_ALIGNMENT_LEFT, 540.0, 1)
		_draw_bold_text(font, Vector2(lx, 36.0), "SET #%s" % _def.collector_number, 25, c_primary, HORIZONTAL_ALIGNMENT_RIGHT, lw, 2)

		var cname: String = _def.name.to_upper()
		var name_sz: int = _fit_font_size(font, cname, lw, 48, 28)
		_draw_bold_text(font, Vector2(lx, 72.0), cname, name_sz, c_primary, HORIZONTAL_ALIGNMENT_LEFT, lw, 3)

		var finish_str: String = _format_finish_label(_def, _inst)
		var f_sz: int = _fit_font_size(font, finish_str, 520.0, 24, 17)
		_draw_bold_text(font, Vector2(lx, 130.0), finish_str, f_sz, c_secondary, HORIZONTAL_ALIGNMENT_LEFT, 520.0, 1)
		_draw_bold_text(font, Vector2(lx, 130.0), "CERT # %s" % _inst.cert_number, 24, c_secondary, HORIZONTAL_ALIGNMENT_RIGHT, lw, 1)

		draw_line(Vector2(lx, 168.0), Vector2(lx + lw, 168.0), c_line, 2.5)

		# Zona inferior izquierda: celda compacta de registro con código de barras VGS
		var reg_rect: Rect2 = Rect2(lx, 186.0, 224.0, 142.0)
		draw_rect(reg_rect, c_cell, true)
		draw_rect(reg_rect, c_line, false, 2.0)
		_draw_code128_barcode(Rect2(reg_rect.position.x + 14.0, reg_rect.position.y + 18.0, reg_rect.size.x - 28.0, 74.0), _inst.cert_number + "VGS", c_primary)
		_draw_bold_text(font, Vector2(reg_rect.position.x, reg_rect.position.y + 104.0), "VGS REGISTRY", 19, c_secondary, HORIZONTAL_ALIGNMENT_CENTER, reg_rect.size.x, 1)

		# Zona inferior derecha: rejilla 2×2 de celdas encuadradas con las 4 sub-notas reales
		var subs: Dictionary = _inst.subgrade_report
		var v_ctr: String = _fmt_sub(float(subs.get("centering", 10.0)))
		var v_crn: String = _fmt_sub(float(subs.get("corners", 10.0)))
		var v_edg: String = _fmt_sub(float(subs.get("edges", 10.0)))
		var v_srf: String = _fmt_sub(float(subs.get("surface", 10.0)))

		_draw_vgs_sub_cell(font, Rect2(290.0, 186.0, 284.0, 65.0), "CENTERING", v_ctr, c_cell, c_line, c_secondary, c_primary)
		_draw_vgs_sub_cell(font, Rect2(590.0, 186.0, 284.0, 65.0), "CORNERS", v_crn, c_cell, c_line, c_secondary, c_primary)
		_draw_vgs_sub_cell(font, Rect2(290.0, 263.0, 284.0, 65.0), "EDGES", v_edg, c_cell, c_line, c_secondary, c_primary)
		_draw_vgs_sub_cell(font, Rect2(590.0, 263.0, 284.0, 65.0), "SURFACE", v_srf, c_cell, c_line, c_secondary, c_primary)

		# Caja cuadrada derecha destacada: logo VGS + tier + nota gigante centrada ópticamente
		var g_box: Rect2 = Rect2(898.0, 36.0, 342.0, 312.0)
		draw_rect(g_box, mask_box if is_mask else box_fill, true)
		draw_rect(g_box, c_border, false, 5.0)
		draw_rect(Rect2(g_box.position + Vector2(8.0, 8.0), g_box.size - Vector2(16.0, 16.0)), c_border, false, 1.8)

		_draw_bold_text(font, Vector2(g_box.position.x, g_box.position.y + 16.0), "VGS", 40, c_primary, HORIZONTAL_ALIGNMENT_CENTER, g_box.size.x, 3)
		draw_line(Vector2(g_box.position.x + 28.0, g_box.position.y + 64.0), Vector2(g_box.end.x - 28.0, g_box.position.y + 64.0), c_line, 2.0)

		var tier_txt: String = "BLACK LABEL" if is_black else ("PRISTINE" if _inst.is_pristine else ("GEM MINT" if score >= 9.49 else _extract_vgs_descriptor(score)))
		var t_sz: int = _fit_font_size(font, tier_txt, g_box.size.x - 32.0, 28, 18)
		_draw_bold_text(font, Vector2(g_box.position.x, g_box.position.y + 76.0), tier_txt, t_sz, c_primary, HORIZONTAL_ALIGNMENT_CENTER, g_box.size.x, 2)

		var num_str: String = _fmt_sub(score)
		var num_sz: int = 148 if num_str.length() <= 2 else 120
		var num_y: float = g_box.position.y + (116.0 if num_str.length() <= 2 else 132.0)
		_draw_bold_text(font, Vector2(g_box.position.x, num_y), num_str, num_sz, c_primary, HORIZONTAL_ALIGNMENT_CENTER, g_box.size.x, 6)

	func _draw_vgs_sub_cell(
		font: Font,
		rect: Rect2,
		label_txt: String,
		val_txt: String,
		fill_col: Color,
		stroke_col: Color,
		lbl_col: Color,
		val_col: Color
	) -> void:
		draw_rect(rect, fill_col, true)
		draw_rect(rect, stroke_col, false, 2.0)
		var pad_x: float = 16.0
		_draw_bold_text(font, Vector2(rect.position.x + pad_x, rect.position.y + 18.0), label_txt, 24, lbl_col, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 100.0, 2)
		_draw_bold_text(font, Vector2(rect.position.x, rect.position.y + 9.0), val_txt, 38, val_col, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - pad_x, 3)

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
			var m_paper: Color = Color(0.0, 0.0, 0.0, 1.0)
			var m_seal_c: Vector2 = Vector2(174.0, 192.0)
			var m_bar_plate: Rect2 = Rect2(332.0, 128.0, 588.0, 114.0)
			var m_qr_plate: Rect2 = Rect2(972.0, 62.0, 226.0, 226.0)
			draw_rect(Rect2(0.0, 0.0, w, h), m_bg, true)
			draw_rect(Rect2(12.0, 12.0, w - 24.0, h - 24.0), m_metal, false, 6.0)
			draw_rect(Rect2(24.0, 24.0, w - 48.0, h - 48.0), m_metal, false, 2.0)
			draw_arc(m_seal_c, 102.0, 0.0, TAU, 48, m_metal, 5.0, true)
			draw_arc(m_seal_c, 86.0, 0.0, TAU, 48, m_metal, 2.2, true)
			_draw_bold_text(font, Vector2(m_seal_c.x - 90.0, m_seal_c.y - 44.0), "VGS", 46, m_metal, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 3)
			_draw_bold_text(font, Vector2(m_seal_c.x - 90.0, m_seal_c.y + 12.0), "AUTHENTIC", 20, m_metal, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 1)
			_draw_bold_text(font, Vector2(m_seal_c.x - 90.0, m_seal_c.y + 38.0), "SEALED", 16, m_metal, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 1)
			_draw_bold_text(font, Vector2(316.0, 48.0), "VANGUARD GRADING SERVICES", 30, m_metal, HORIZONTAL_ALIGNMENT_CENTER, 620.0, 2)
			draw_rect(m_bar_plate, m_paper, true)
			draw_rect(m_bar_plate, m_metal, false, 2.5)
			_draw_bold_text(font, Vector2(316.0, 260.0), "CERT # %s" % _inst.cert_number, 32, m_metal, HORIZONTAL_ALIGNMENT_CENTER, 620.0, 2)
			draw_rect(m_qr_plate, m_paper, true)
			draw_rect(m_qr_plate, m_metal, false, 3.0)
			_draw_bold_text(font, Vector2(m_qr_plate.position.x - 10.0, 304.0), "VERIFY RECORD", 19, m_metal, HORIZONTAL_ALIGNMENT_CENTER, m_qr_plate.size.x + 20.0, 1)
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
	# 3. CGA (inspirado 1:1 en CGC moderno — sin hueco negro muerto y 10 arriba + tier abajo)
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
			draw_rect(Rect2(12.0, 12.0, left_rect.size.x - 20.0, h - 24.0), Color(0.0, 0.88, 0.0, 1.0), false, 5.0)
			draw_rect(Rect2(44.0, 36.0, 118.0, 44.0), Color(0.0, 0.90, 0.0, 1.0), false, 3.0)
			if is_err:
				draw_rect(Rect2(44.0, 230.0, 440.0, 58.0), Color(0.0, 0.85, 0.0, 1.0), false, 4.0)
			return

		var deep_black: Color = Color("#0B0D12")
		var silver: Color = Color("#D2DAE4")
		var white: Color = Color("#FFFFFF")
		var text_muted: Color = Color("#CBD5E1")

		draw_rect(left_rect, deep_black, true)
		draw_rect(Rect2(12.0, 12.0, left_rect.size.x - 20.0, h - 24.0), silver, false, 4.0)

		# Fila superior anclada a ambos extremos: logo CGA + 2026 DEKIMON TCG | GPR #009/010
		var badge: Rect2 = Rect2(44.0, 36.0, 118.0, 44.0)
		draw_rect(badge, Color("#141923"), true)
		draw_rect(badge, silver, false, 2.5)
		_draw_bold_text(font, Vector2(badge.position.x, badge.position.y + 6.0), "CGA", 28, white, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 2)

		_draw_bold_text(font, Vector2(180.0, 44.0), "%s DEKIMON TCG" % _set_year_str(), 26, text_muted, HORIZONTAL_ALIGNMENT_LEFT, 420.0, 1)
		_draw_bold_text(font, Vector2(560.0, 44.0), "%s  #%s" % [_set_code_str(), _def.collector_number], 26, silver, HORIZONTAL_ALIGNMENT_RIGHT, 296.0, 2)

		var cname: String = _def.name.to_upper()
		var name_sz: int = _fit_font_size(font, cname, 812.0, 50, 28)
		_draw_bold_text(font, Vector2(44.0, 96.0), cname, name_sz, white, HORIZONTAL_ALIGNMENT_LEFT, 812.0, 3)

		var fin_str: String = _format_finish_label(_def, _inst)
		var fin_sz: int = _fit_font_size(font, fin_str, 812.0, 27, 18)
		_draw_bold_text(font, Vector2(44.0, 158.0), fin_str, fin_sz, text_muted, HORIZONTAL_ALIGNMENT_LEFT, 812.0, 1)

		draw_line(Vector2(44.0, 208.0), Vector2(856.0, 208.0), Color(0.82, 0.86, 0.90, 0.40), 2.0)

		if is_err:
			var err_badge: Rect2 = Rect2(44.0, 230.0, 440.0, 58.0)
			draw_rect(err_badge, Color("#065F46"), true)
			draw_rect(err_badge, Color("#F2C44E"), false, 3.0)
			var err_txt: String = "ERROR  •  %s" % (_inst.misprint_tag if not _inst.misprint_tag.is_empty() else "MISPRINT")
			var err_sz: int = _fit_font_size(font, err_txt, err_badge.size.x - 24.0, 24, 16)
			_draw_bold_text(font, Vector2(err_badge.position.x + 12.0, err_badge.position.y + 14.0), err_txt, err_sz, Color("#ECFDF5"), HORIZONTAL_ALIGNMENT_CENTER, err_badge.size.x - 24.0, 2)
			_draw_bold_text(font, Vector2(500.0, 244.0), "CERT # %s" % _inst.cert_number, 26, white, HORIZONTAL_ALIGNMENT_RIGHT, 356.0, 2)
			_draw_bold_text(font, Vector2(44.0, 306.0), "CERTIFIED FACTORY ERROR  •  CRYSTAL GRADING AUTHORITY", 18, Color("#94A3B8"), HORIZONTAL_ALIGNMENT_LEFT, 812.0, 1)
		else:
			_draw_bold_text(font, Vector2(44.0, 232.0), "CERT # %s" % _inst.cert_number, 30, white, HORIZONTAL_ALIGNMENT_LEFT, 480.0, 2)
			_draw_bold_text(font, Vector2(44.0, 282.0), "CRYSTAL GRADING AUTHORITY", 20, Color("#94A3B8"), HORIZONTAL_ALIGNMENT_LEFT, 480.0, 1)
			# Placa de código de barras compacta a la derecha para balancear el panel
			var c_bar: Rect2 = Rect2(560.0, 228.0, 296.0, 74.0)
			draw_rect(c_bar, Color("#F8FAFC"), true)
			draw_rect(c_bar, silver, false, 2.0)
			_draw_code128_barcode(Rect2(c_bar.position + Vector2(12.0, 10.0), c_bar.size - Vector2(24.0, 20.0)), _inst.cert_number + "CGA", Color("#0B0D12"))

		# Lado derecho (estilo CGC moderno): NOTA GIGANTE ARRIBA + línea + DESCRIPTOR ABAJO
		draw_rect(right_rect, Color("#FAFAFA"), true)
		var r_frame: Rect2 = Rect2(right_rect.position.x + 12.0, 12.0, right_rect.size.x - 24.0, h - 24.0)
		draw_rect(r_frame, Color("#0F172A"), false, 4.0)

		var g_num: String = _fmt_sub(score)
		var g_sz: int = 166 if g_num.length() <= 2 else 134
		var g_y: float = 42.0 if g_num.length() <= 2 else 62.0
		_draw_bold_text(font, Vector2(r_frame.position.x, g_y), g_num, g_sz, Color("#090A0D"), HORIZONTAL_ALIGNMENT_CENTER, r_frame.size.x, 6)

		draw_line(Vector2(r_frame.position.x + 28.0, 244.0), Vector2(r_frame.end.x - 28.0, 244.0), Color("#0F172A"), 3.0)

		var desc: String = "ERROR" if is_err else ("GEM MINT" if score >= 9.99 else ("MINT+" if score >= 9.49 else _extract_vgs_descriptor(score)))
		var desc_col: Color = Color("#047857") if is_err else Color("#0B0D12")
		var d_sz: int = _fit_font_size(font, desc, r_frame.size.x - 24.0, 36, 22)
		_draw_bold_text(font, Vector2(r_frame.position.x, 266.0), desc, d_sz, desc_col, HORIZONTAL_ALIGNMENT_CENTER, r_frame.size.x, 3)

	func _draw_cga_pristine_front(font: Font, w: float, h: float, is_mask: bool) -> void:
		var bg: Color = Color(0.0, 0.0, 0.94, 1.0) if is_mask else Color("#08090C")
		var gold: Color = Color(0.0, 1.0, 0.0, 1.0) if is_mask else Color("#F0C858")
		var gold_soft: Color = Color(0.0, 0.90, 0.0, 1.0) if is_mask else Color("#D8AE42")
		var text_ivory: Color = Color(0.0, 0.25, 0.0, 1.0) if is_mask else Color("#FFFDF4")

		draw_rect(Rect2(0.0, 0.0, w, h), bg, true)
		draw_rect(Rect2(10.0, 10.0, w - 20.0, h - 20.0), gold, false, 6.0)
		draw_rect(Rect2(22.0, 22.0, w - 44.0, h - 44.0), gold_soft, false, 2.5)

		# Panel izquierdo equilibrado de extremo a extremo
		var badge: Rect2 = Rect2(46.0, 42.0, 120.0, 44.0)
		draw_rect(badge, Color(0.0, 0.0, 0.98, 1.0) if is_mask else Color("#121318"), true)
		draw_rect(badge, gold, false, 3.0)
		_draw_bold_text(font, Vector2(badge.position.x, badge.position.y + 6.0), "CGA", 28, gold, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 2)

		_draw_bold_text(font, Vector2(184.0, 48.0), "%s DEKIMON TCG" % _set_year_str(), 26, gold_soft, HORIZONTAL_ALIGNMENT_LEFT, 420.0, 1)
		_draw_bold_text(font, Vector2(560.0, 48.0), "%s  #%s" % [_set_code_str(), _def.collector_number], 26, gold, HORIZONTAL_ALIGNMENT_RIGHT, 296.0, 2)

		var cname: String = _def.name.to_upper()
		var name_sz: int = _fit_font_size(font, cname, 810.0, 50, 28)
		_draw_bold_text(font, Vector2(46.0, 102.0), cname, name_sz, text_ivory, HORIZONTAL_ALIGNMENT_LEFT, 810.0, 3)

		var fin_str: String = _format_finish_label(_def, _inst)
		var fin_sz: int = _fit_font_size(font, fin_str, 810.0, 27, 18)
		_draw_bold_text(font, Vector2(46.0, 164.0), fin_str, fin_sz, gold, HORIZONTAL_ALIGNMENT_LEFT, 810.0, 1)

		draw_line(Vector2(46.0, 212.0), Vector2(856.0, 212.0), gold_soft, 2.2)

		_draw_bold_text(font, Vector2(46.0, 234.0), "CERT # %s" % _inst.cert_number, 30, text_ivory, HORIZONTAL_ALIGNMENT_LEFT, 480.0, 2)
		_draw_bold_text(font, Vector2(46.0, 284.0), "GOLD LABEL  •  CRYSTAL GRADING", 21, gold_soft, HORIZONTAL_ALIGNMENT_LEFT, 480.0, 1)

		# Código de barras dorado metálico compacto a la derecha para balancear el negro obsidiana
		var p_bar: Rect2 = Rect2(560.0, 232.0, 296.0, 74.0)
		draw_rect(p_bar, Color(0.0, 0.0, 0.98, 1.0) if is_mask else Color("#0D0F14"), true)
		draw_rect(p_bar, gold_soft, false, 2.0)
		_draw_code128_barcode(Rect2(p_bar.position + Vector2(14.0, 12.0), p_bar.size - Vector2(28.0, 24.0)), _inst.cert_number + "CGAP", gold)

		# Panel derecho dorado metálico (estilo CGC Pristine moderno: 10 gigante arriba + PRISTINE abajo)
		var p_box: Rect2 = Rect2(898.0, 32.0, 348.0, 320.0)
		draw_rect(p_box, Color(0.0, 0.0, 0.98, 1.0) if is_mask else Color("#050608"), true)
		draw_rect(p_box, gold, false, 5.0)
		draw_rect(Rect2(p_box.position + Vector2(9.0, 9.0), p_box.size - Vector2(18.0, 18.0)), gold_soft, false, 1.8)

		_draw_bold_text(font, Vector2(p_box.position.x, p_box.position.y + 18.0), "10", 168, gold, HORIZONTAL_ALIGNMENT_CENTER, p_box.size.x, 6)
		draw_line(Vector2(p_box.position.x + 32.0, p_box.position.y + 218.0), Vector2(p_box.end.x - 32.0, p_box.position.y + 218.0), gold, 2.5)
		_draw_bold_text(font, Vector2(p_box.position.x, p_box.position.y + 236.0), "PRISTINE", 42, gold, HORIZONTAL_ALIGNMENT_CENTER, p_box.size.x, 3)

	func _draw_cga_back() -> void:
		var is_mask: bool = (_draw_mode == MODE_MASK)
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)
		var is_prist: bool = _inst.is_pristine

		var trim_col: Color = Color("#F0C858") if is_prist else Color("#CBD5E1")
		var sub_col: Color = Color("#D4AD46") if is_prist else Color("#94A3B8")
		var holo_seal: Rect2 = Rect2(104.0, 132.0, 132.0, 132.0)

		if is_mask:
			draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.80, 1.0), true)
			draw_rect(Rect2(12.0, 12.0, w - 24.0, h - 24.0), Color(0.0, 0.92, 0.0, 1.0), false, 5.0)
			var m_sc: Vector2 = holo_seal.get_center()
			draw_rect(holo_seal, Color(1.0, 0.0, 0.0, 1.0), true)
			var m_diamond: PackedVector2Array = PackedVector2Array([
				m_sc + Vector2(0.0, -48.0),
				m_sc + Vector2(48.0, 0.0),
				m_sc + Vector2(0.0, 48.0),
				m_sc + Vector2(-48.0, 0.0),
			])
			draw_polyline(m_diamond + PackedVector2Array([m_diamond[0]]), Color(0.0, 0.0, 0.0, 1.0), 3.0, true)
			_draw_bold_text(font, Vector2(holo_seal.position.x, m_sc.y - 12.0), "CGA", 24, Color(0.0, 0.0, 0.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER, holo_seal.size.x, 2)
			return

		draw_rect(Rect2(0.0, 0.0, w, h), Color("#0A0C10"), true)
		draw_rect(Rect2(12.0, 12.0, w - 24.0, h - 24.0), trim_col, false, 4.5)

		# Columna izquierda centrada (x = 44..296): CGA + sello holográfico cristalino
		_draw_bold_text(font, Vector2(44.0, 42.0), "CGA", 56, trim_col, HORIZONTAL_ALIGNMENT_CENTER, 252.0, 3)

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
		_draw_bold_text(font, Vector2(44.0, 282.0), "AUTHENTICATED", 19, sub_col, HORIZONTAL_ALIGNMENT_CENTER, 252.0, 1)

		# Columna central (x = 324..924): Título + código de barras + cert
		_draw_bold_text(font, Vector2(324.0, 48.0), "CRYSTAL GRADING AUTHORITY", 26, trim_col, HORIZONTAL_ALIGNMENT_CENTER, 600.0, 2)
		var bar_plate: Rect2 = Rect2(340.0, 106.0, 568.0, 114.0)
		draw_rect(bar_plate, Color("#FFFFFF"), true)
		draw_rect(bar_plate, trim_col, false, 2.0)
		_draw_code128_barcode(Rect2(bar_plate.position + Vector2(22.0, 16.0), bar_plate.size - Vector2(44.0, 32.0)), _inst.cert_number + "CGAB", Color("#090A0D"))

		_draw_bold_text(font, Vector2(324.0, 242.0), "CERT # %s" % _inst.cert_number, 32, Color("#F8FAFC"), HORIZONTAL_ALIGNMENT_CENTER, 600.0, 2)
		_draw_bold_text(font, Vector2(324.0, 290.0), "CGA.VERIFY/%s" % _inst.cert_number, 20, sub_col, HORIZONTAL_ALIGNMENT_CENTER, 600.0, 1)

		# Columna derecha: QR
		var qr_plate: Rect2 = Rect2(972.0, 56.0, 224.0, 224.0)
		draw_rect(qr_plate, Color("#FFFFFF"), true)
		draw_rect(qr_plate, trim_col, false, 2.5)
		_draw_qr_21x21(Rect2(qr_plate.position + Vector2(12.0, 12.0), qr_plate.size - Vector2(24.0, 24.0)), "CGA:" + _inst.cert_number, Color("#090A0D"), Color("#FFFFFF"), true)
		_draw_bold_text(font, Vector2(qr_plate.position.x - 10.0, 296.0), "SCAN TO VERIFY", 20, trim_col, HORIZONTAL_ALIGNMENT_CENTER, qr_plate.size.x + 20.0, 1)

	# =========================================================================
	# 4. LGA (inspirado 1:1 en TAG — Cero papel, tipografía técnica grande y nítida)
	# =========================================================================

	func _draw_lga_front() -> void:
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)

		var etch_bright: Color = Color(0.98, 0.995, 1.0, 0.98)
		var etch_mid: Color = Color(0.96, 0.99, 1.0, 0.95)
		var etch_hair: Color = Color(0.94, 0.98, 1.0, 0.82)

		draw_rect(Rect2(16.0, 16.0, w - 32.0, h - 32.0), etch_hair, false, 2.4)
		_draw_corner_ticks(Rect2(16.0, 16.0, w - 32.0, h - 32.0), 24.0, etch_bright, 5.0)

		# Columna izquierda (x = 46..650): jerarquía grande y clara sin micro-texto ilegible
		var lx: float = 46.0
		var lw: float = 602.0

		var top_meta: String = "%s DEKIMON TCG  //  %s #%s" % [_set_year_str(), _set_code_str(), _def.collector_number]
		var tm_sz: int = _fit_font_size(font, top_meta, lw, 26, 19)
		_draw_bold_text(font, Vector2(lx, 38.0), top_meta, tm_sz, etch_mid, HORIZONTAL_ALIGNMENT_LEFT, lw, 2)

		draw_line(Vector2(lx, 82.0), Vector2(lx + lw, 82.0), etch_hair, 2.0)

		var cname: String = _def.name.to_upper()
		var name_sz: int = _fit_font_size(font, cname, lw, 50, 28)
		_draw_bold_text(font, Vector2(lx, 98.0), cname, name_sz, etch_bright, HORIZONTAL_ALIGNMENT_LEFT, lw, 4)

		var fin_str: String = _format_finish_label(_def, _inst)
		var fin_sz: int = _fit_font_size(font, fin_str, lw, 27, 19)
		_draw_bold_text(font, Vector2(lx, 166.0), fin_str, fin_sz, etch_mid, HORIZONTAL_ALIGNMENT_LEFT, lw, 2)

		draw_line(Vector2(lx, 216.0), Vector2(lx + lw, 216.0), etch_hair, 2.0)

		var cond: CardCondition = _inst.condition
		var cf_p: int = roundi(cond.worst_centering_ratio() * 100.0) if cond != null else 50
		var cb_p: int = roundi(cond.worst_back_centering_ratio() * 100.0) if cond != null else 50
		_draw_bold_text(font, Vector2(lx, 236.0), "CERT # %s" % _inst.cert_number, 28, etch_bright, HORIZONTAL_ALIGNMENT_LEFT, lw, 2)
		_draw_bold_text(font, Vector2(lx, 282.0), "CTR  F %d/%d  •  B %d/%d" % [cf_p, 100 - cf_p, cb_p, 100 - cb_p], 24, etch_mid, HORIZONTAL_ALIGNMENT_LEFT, lw, 2)

		# Columna central (x = 668..924): Marca LGA // DIG + QR láser grande
		draw_line(Vector2(668.0, 30.0), Vector2(668.0, h - 30.0), etch_hair, 2.4)
		_draw_bold_text(font, Vector2(674.0, 36.0), "LGA  //  DIG", 24, etch_bright, HORIZONTAL_ALIGNMENT_CENTER, 244.0, 2)

		var qr_rect: Rect2 = Rect2(685.0, 84.0, 222.0, 222.0)
		draw_rect(Rect2(qr_rect.position - Vector2(6.0, 6.0), qr_rect.size + Vector2(12.0, 12.0)), etch_hair, false, 2.2)
		_draw_qr_21x21(qr_rect, "LGA:" + _inst.cert_number, etch_bright, Color(0.0, 0.0, 0.0, 0.0), false)

		# Columna derecha (x = 924..1244): Grado principal + puntaje 1000 pts limpio sin texto redundante
		draw_line(Vector2(924.0, 30.0), Vector2(924.0, h - 30.0), etch_hair, 2.4)

		var rx: float = 940.0
		var rw: float = 304.0
		var lga_score_f: float = _inst.grade_score if _inst.grade_score > 0.0 else float(_inst.psa_grade)
		var tier_lbl: String = "PRISTINE 10" if _inst.is_pristine else ("GEM MINT 10" if lga_score_f >= 9.99 else ("MINT 9" if lga_score_f >= 8.99 else "%s %s" % [_extract_vgs_descriptor(lga_score_f), _fmt_sub(lga_score_f)]))
		var tier_sz: int = _fit_font_size(font, tier_lbl, rw - 8.0, 34, 22)
		_draw_bold_text(font, Vector2(rx, 40.0), tier_lbl, tier_sz, etch_bright, HORIZONTAL_ALIGNMENT_CENTER, rw, 3)
		draw_line(Vector2(rx + 18.0, 92.0), Vector2(rx + rw - 18.0, 92.0), etch_hair, 2.2)

		var score_val: int = _inst.score_1000 if _inst.score_1000 > 0 else (_inst.psa_grade * 100)
		var score_str: String = str(score_val)
		var sc_sz: int = 138 if score_str.length() <= 3 else 112
		_draw_bold_text(font, Vector2(rx, 108.0), score_str, sc_sz, etch_bright, HORIZONTAL_ALIGNMENT_CENTER, rw, 6)
		_draw_bold_text(font, Vector2(rx, 276.0), "/ 1000 PTS", 30, etch_mid, HORIZONTAL_ALIGNMENT_CENTER, rw, 2)

	func _draw_lga_back() -> void:
		var font: Font = ThemeDB.fallback_font
		var w: float = float(TEX_W)
		var h: float = float(TEX_H)

		var etch_bright: Color = Color(0.98, 0.995, 1.0, 0.98)
		var etch_mid: Color = Color(0.96, 0.99, 1.0, 0.95)
		var etch_hair: Color = Color(0.94, 0.98, 1.0, 0.82)

		draw_rect(Rect2(16.0, 16.0, w - 32.0, h - 32.0), etch_hair, false, 2.4)
		_draw_corner_ticks(Rect2(16.0, 16.0, w - 32.0, h - 32.0), 24.0, etch_bright, 5.0)

		# Izquierda: Wordmark minimalista LGA grabado al láser
		_draw_bold_text(font, Vector2(48.0, 86.0), "LGA", 98, etch_bright, HORIZONTAL_ALIGNMENT_CENTER, 344.0, 6)
		draw_line(Vector2(76.0, 210.0), Vector2(364.0, 210.0), etch_hair, 2.2)
		_draw_bold_text(font, Vector2(48.0, 232.0), "LASER GRADING", 24, etch_mid, HORIZONTAL_ALIGNMENT_CENTER, 344.0, 2)
		_draw_bold_text(font, Vector2(48.0, 266.0), "AUTHORITY", 24, etch_mid, HORIZONTAL_ALIGNMENT_CENTER, 344.0, 2)

		draw_line(Vector2(414.0, 32.0), Vector2(414.0, h - 32.0), etch_hair, 2.4)

		# Derecha: Enlace digital de reporte forense + barra técnica grabada
		var rx: float = 448.0
		var rw: float = 780.0
		var verify_url: String = "LGA.VERIFY/%s" % _inst.cert_number
		var url_sz: int = _fit_font_size(font, verify_url, rw, 42, 26)
		_draw_bold_text(font, Vector2(rx, 52.0), verify_url, url_sz, etch_bright, HORIZONTAL_ALIGNMENT_LEFT, rw, 3)

		var bar_rect: Rect2 = Rect2(rx, 126.0, 756.0, 118.0)
		_draw_code128_barcode(bar_rect, _inst.cert_number + "LGAB", etch_bright)

		_draw_bold_text(font, Vector2(rx, 268.0), "DIGITAL FORENSIC REPORT  •  CERT #%s" % _inst.cert_number, 24, etch_mid, HORIZONTAL_ALIGNMENT_LEFT, rw, 2)

	# =========================================================================
	# Helpers gráficos de alta precisión (Code-128, QR 21×21, biseles, tipografía)
	# =========================================================================

	func _draw_code128_barcode(rect: Rect2, seed_str: String, bar_col: Color) -> void:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(absi(seed_str.hash())) ^ 0x4C128A

		# Start Code B (11 mods) + símbolos adaptados al ancho (>=2.2 px/módulo) + Stop (13 mods)
		var sym_count: int = clampi(int(floorf((rect.size.x / 2.2 - 24.0) / 11.0)), 5, 10)
		var widths: PackedInt32Array = PackedInt32Array([2, 1, 1, 2, 1, 4])
		for _s: int in range(sym_count):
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
				var x0: float = roundf(rect.position.x + float(cursor_mod) * mod_px)
				var x1: float = roundf(rect.position.x + float(cursor_mod + mw) * mod_px)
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

	func _set_year_str() -> String:
		if _def != null and _def.set_id == "set_vintage_1999":
			return "1999"
		return "2026"

	func _set_code_str() -> String:
		if _def == null:
			return "GPR"
		match _def.set_id:
			"set_02_abyss":
				return "EAB"
			"set_vintage_1999":
				return "ORI 1ST"
		return "GPR"

	func _format_finish_label(card_def: CardDefinition, card_inst: CardInstance) -> String:
		var fin: String = card_inst.finish.to_lower()
		match fin:
			"gold_etched":
				return "HYPER RARE GOLD ETCHED"
			"cosmos_holo":
				if card_def.set_id == "set_vintage_1999":
					return "1ST ED. COSMOS HOLO"
				return "COSMOS HOLO FOIL"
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
		if score >= 6.49:
			return "EX-MT+"
		if score >= 5.99:
			return "EX-MT"
		if score >= 5.49:
			return "EX+"
		if score >= 4.99:
			return "EX"
		if score >= 4.49:
			return "VG-EX+"
		if score >= 3.99:
			return "VG-EX"
		if score >= 2.99:
			return "VG"
		if score >= 1.99:
			return "GOOD"
		return "POOR"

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
