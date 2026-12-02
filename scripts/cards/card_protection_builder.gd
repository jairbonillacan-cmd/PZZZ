class_name CardProtectionBuilder
extends RefCounted
## Construye fundas físicas transparentes en 3D (Penny Sleeve, Toploader y Slabs diferenciados por certificadora)
## compartiendo mallas y materiales ópticos PBR.

const SLAB_ACRYLIC_SHADER_PATH: String = "res://shaders/slab_acrylic.gdshader"
const SLAB_LABEL_SHADER_PATH: String = "res://shaders/slab_label.gdshader"

static var _sleeve_mesh: BoxMesh = null
static var _toploader_body_mesh: BoxMesh = null
static var _toploader_side_rail_mesh: BoxMesh = null
static var _toploader_bot_rail_mesh: BoxMesh = null
static var _acrylic_shader: Shader = null
static var _label_shader: Shader = null
static var _slab_acrylic_mats: Dictionary = {}
static var _slab_style_mats: Dictionary = {}


static func clear_caches() -> void:
	_sleeve_mesh = null
	_toploader_body_mesh = null
	_toploader_side_rail_mesh = null
	_toploader_bot_rail_mesh = null
	_acrylic_shader = null
	_label_shader = null
	_slab_acrylic_mats.clear()
	_slab_style_mats.clear()
	SlabMeshBuilder.clear_caches()


static func create_penny_sleeve_node() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "PennySleeve"

	if _sleeve_mesh == null:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.94, 0.97, 1.0, 0.038)
		mat.roughness = 0.08
		mat.metallic = 0.04
		mat.clearcoat_enabled = true
		mat.clearcoat_roughness = 0.07
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.render_priority = 1

		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(
			CardMeshBuilder.CARD_WIDTH + 0.003,
			CardMeshBuilder.CARD_HEIGHT + 0.003,
			0.0015
		)
		box.material = mat
		_sleeve_mesh = box

	var mesh_node: MeshInstance3D = MeshInstance3D.new()
	mesh_node.name = "SleeveMesh"
	mesh_node.mesh = _sleeve_mesh
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh_node)
	return root


static func create_toploader_node() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Toploader"

	var outer_w: float = CardMeshBuilder.CARD_WIDTH + 0.009
	var outer_h: float = CardMeshBuilder.CARD_HEIGHT + 0.009
	var body_d: float = 0.0026
	var rail_t: float = 0.0035
	var rail_d: float = 0.0030

	if _toploader_body_mesh == null:
		var body_mat: StandardMaterial3D = StandardMaterial3D.new()
		body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		body_mat.albedo_color = Color(0.72, 0.86, 1.0, 0.052)
		body_mat.roughness = 0.06
		body_mat.metallic = 0.04
		body_mat.clearcoat_enabled = true
		body_mat.clearcoat_roughness = 0.08
		body_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		body_mat.render_priority = 2

		_toploader_body_mesh = BoxMesh.new()
		_toploader_body_mesh.size = Vector3(outer_w, outer_h, body_d)
		_toploader_body_mesh.material = body_mat

		var rail_mat: StandardMaterial3D = StandardMaterial3D.new()
		rail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rail_mat.albedo_color = Color(0.68, 0.85, 1.0, 0.38)
		rail_mat.roughness = 0.22
		rail_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		rail_mat.render_priority = 2

		_toploader_side_rail_mesh = BoxMesh.new()
		_toploader_side_rail_mesh.size = Vector3(rail_t, outer_h, rail_d)
		_toploader_side_rail_mesh.material = rail_mat

		_toploader_bot_rail_mesh = BoxMesh.new()
		_toploader_bot_rail_mesh.size = Vector3(outer_w - rail_t * 2.0, rail_t, rail_d)
		_toploader_bot_rail_mesh.material = rail_mat

	var body_mesh_node: MeshInstance3D = _make_mesh_node("ToploaderBody", _toploader_body_mesh)
	root.add_child(body_mesh_node)

	var left_rail: MeshInstance3D = _make_mesh_node("LeftRail", _toploader_side_rail_mesh)
	left_rail.position = Vector3(-outer_w * 0.5 + rail_t * 0.5, 0.0, 0.0)
	root.add_child(left_rail)

	var right_rail: MeshInstance3D = _make_mesh_node("RightRail", _toploader_side_rail_mesh)
	right_rail.position = Vector3(outer_w * 0.5 - rail_t * 0.5, 0.0, 0.0)
	root.add_child(right_rail)

	var bottom_rail: MeshInstance3D = _make_mesh_node("BottomRail", _toploader_bot_rail_mesh)
	bottom_rail.position = Vector3(0.0, -outer_h * 0.5 + rail_t * 0.5, 0.0)
	root.add_child(bottom_rail)

	return root


static func create_cgs_slab_node() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "CgsSlab"

	# 1. Cápsula acrílica biselada externa (se intercambia por certificadora en apply_slab_company_style)
	var shell_node: MeshInstance3D = _make_mesh_node("AcrylicShell", SlabMeshBuilder.get_shell_mesh("PCA"))
	shell_node.position = Vector3(0.0, SlabMeshBuilder.SLAB_CENTER_Y, 0.0)
	shell_node.set_surface_override_material(0, _get_acrylic_material("PCA", false))
	root.add_child(shell_node)

	# 2. Pozo interior (inner card well) + ventana de etiqueta
	var well_node: MeshInstance3D = _make_mesh_node("InnerWell", SlabMeshBuilder.get_inner_well_mesh("PCA"))
	well_node.set_surface_override_material(0, _get_rail_style_mat("pca_well", Color(0.56, 0.62, 0.70, 0.24), 0.30, 0.0, 2, false))
	root.add_child(well_node)

	# 3. Muescas internas en 4 esquinas exclusivas de PCA (estilo PSA)
	var notches_node: MeshInstance3D = _make_mesh_node("PcaCornerNotches", SlabMeshBuilder.get_pca_corner_notches_mesh())
	notches_node.set_surface_override_material(0, _get_rail_style_mat("pca_notches", Color(0.54, 0.60, 0.68, 0.34), 0.32, 0.0, 2, false))
	notches_node.visible = true
	root.add_child(notches_node)

	# 4. Funda interior transparente exclusiva de VGS (estilo BGS/Beckett)
	var vgs_sleeve: MeshInstance3D = _make_mesh_node("VgsInnerSleeve", SlabMeshBuilder.get_vgs_inner_sleeve_mesh())
	vgs_sleeve.set_surface_override_material(0, _get_vgs_inner_sleeve_mat())
	vgs_sleeve.visible = false
	root.add_child(vgs_sleeve)

	# 5. Conjunto de etiqueta frente + reverso + placa base opaca (oculta en LGA láser)
	var label_plate: Node3D = Node3D.new()
	label_plate.name = "LabelPlate"
	label_plate.position = Vector3(0.0, SlabMeshBuilder.LABEL_CENTER_Y, 0.0)
	root.add_child(label_plate)

	var back_plate: MeshInstance3D = _make_mesh_node("LabelBacking", SlabMeshBuilder.get_label_backing_mesh())
	back_plate.set_surface_override_material(0, _get_opaque_style_mat("pca_back", Color("#F5F2EB"), 0.55))
	label_plate.add_child(back_plate)

	var quad_mesh: QuadMesh = SlabMeshBuilder.get_label_quad_mesh()

	var front_quad: MeshInstance3D = _make_mesh_node("LabelFront", quad_mesh)
	front_quad.set_surface_override_material(0, _create_label_shader_material())
	front_quad.position = Vector3(0.0, 0.0, 0.0007)
	label_plate.add_child(front_quad)

	var back_quad: MeshInstance3D = _make_mesh_node("LabelBack", quad_mesh)
	back_quad.set_surface_override_material(0, _create_label_shader_material())
	back_quad.position = Vector3(0.0, 0.0, -0.0007)
	back_quad.rotation = Vector3(0.0, PI, 0.0)
	label_plate.add_child(back_quad)

	return root


static func apply_slab_company_style(slab_node: Node3D, card_inst: CardInstance) -> void:
	if slab_node == null or card_inst == null:
		return

	var code: String = card_inst.grading_company.to_upper()
	if code.is_empty():
		code = "PCA"

	var spec: Dictionary = SlabMeshBuilder.get_company_spec(code)
	var shell_node: MeshInstance3D = slab_node.get_node_or_null("AcrylicShell") as MeshInstance3D
	var well_node: MeshInstance3D = slab_node.get_node_or_null("InnerWell") as MeshInstance3D
	var notches_node: MeshInstance3D = slab_node.get_node_or_null("PcaCornerNotches") as MeshInstance3D
	var vgs_sleeve: MeshInstance3D = slab_node.get_node_or_null("VgsInnerSleeve") as MeshInstance3D
	var back_node: MeshInstance3D = slab_node.get_node_or_null("LabelPlate/LabelBacking") as MeshInstance3D
	var front_node: MeshInstance3D = slab_node.get_node_or_null("LabelPlate/LabelFront") as MeshInstance3D
	var back_label_node: MeshInstance3D = slab_node.get_node_or_null("LabelPlate/LabelBack") as MeshInstance3D

	var is_black_label: bool = card_inst.is_black_label
	var is_pristine: bool = card_inst.is_pristine
	var well_mat: StandardMaterial3D = null
	var backing_mat: StandardMaterial3D = null
	var show_backing: bool = true
	var show_pca_notches: bool = false
	var show_vgs_sleeve: bool = false
	var label_mode: int = 0
	var brushed_strength: float = 0.0
	var holo_intensity: float = 1.0
	var metal_intensity: float = 1.0
	var base_roughness: float = 0.52

	match code:
		"VGS":
			show_vgs_sleeve = true
			label_mode = 1
			brushed_strength = 0.92 if (not is_black_label and card_inst.grade_score >= 8.49) else (0.55 if is_black_label else 0.18)
			holo_intensity = 0.45
			metal_intensity = 1.15 if is_black_label else (0.98 if card_inst.grade_score >= 9.49 else 0.85)
			base_roughness = 0.68 if is_black_label else 0.32
			if is_black_label:
				well_mat = _get_rail_style_mat("vgs_bl_well", Color(0.20, 0.22, 0.26, 0.30), 0.14, 0.08, 2, false)
				backing_mat = _get_opaque_style_mat("vgs_bl_back", Color("#08080A"), 0.65)
			else:
				well_mat = _get_rail_style_mat("vgs_well", Color(0.46, 0.50, 0.56, 0.20), 0.14, 0.04, 2, false)
				backing_mat = _get_opaque_style_mat("vgs_back", Color("#1C1D22"), 0.42)
		"CGA":
			label_mode = 2
			brushed_strength = 0.45 if is_pristine else 0.35
			holo_intensity = 1.05
			metal_intensity = 1.15 if is_pristine else 0.90
			base_roughness = 0.56 if is_pristine else 0.42
			well_mat = _get_rail_style_mat("cga_well", Color(0.64, 0.74, 0.84, 0.09), 0.06, 0.02, 2, false)
			backing_mat = _get_opaque_style_mat("cga_back", Color("#0A0B0F"), 0.45)
		"LGA":
			show_backing = false
			label_mode = 3
			brushed_strength = 0.0
			holo_intensity = 0.0
			metal_intensity = 0.0
			base_roughness = 0.32
			well_mat = _get_rail_style_mat("lga_well", Color(0.58, 0.70, 0.80, 0.11), 0.05, 0.02, 2, false)
		_:
			# PCA (estilo PSA)
			show_pca_notches = true
			label_mode = 0
			brushed_strength = 0.0
			holo_intensity = 1.20
			metal_intensity = 0.80
			base_roughness = 0.56
			well_mat = _get_rail_style_mat("pca_well", Color(0.56, 0.62, 0.70, 0.24), 0.30, 0.0, 2, false)
			backing_mat = _get_opaque_style_mat("pca_back", Color("#F5F2EB"), 0.55)

	if shell_node != null:
		shell_node.mesh = SlabMeshBuilder.get_shell_mesh(code)
		shell_node.set_surface_override_material(0, _get_acrylic_material(code, is_black_label))

	if well_node != null:
		well_node.mesh = SlabMeshBuilder.get_inner_well_mesh(code)
		if well_mat != null:
			well_node.set_surface_override_material(0, well_mat)

	if notches_node != null:
		notches_node.visible = show_pca_notches

	if vgs_sleeve != null:
		vgs_sleeve.visible = show_vgs_sleeve

	if back_node != null:
		back_node.visible = show_backing
		if show_backing and backing_mat != null:
			back_node.set_surface_override_material(0, backing_mat)

	var label_z: float = float(spec.get("label_z_offset", 0.0007))
	if front_node != null:
		front_node.position = Vector3(0.0, 0.0, label_z)
		var f_mat: ShaderMaterial = front_node.get_surface_override_material(0) as ShaderMaterial
		_configure_label_shader_mat(f_mat, label_mode, brushed_strength, holo_intensity, metal_intensity, base_roughness)

	if back_label_node != null:
		back_label_node.position = Vector3(0.0, 0.0, -label_z)
		var b_mat: ShaderMaterial = back_label_node.get_surface_override_material(0) as ShaderMaterial
		_configure_label_shader_mat(b_mat, label_mode, brushed_strength, holo_intensity, metal_intensity, base_roughness)


static func _configure_label_shader_mat(
	mat: ShaderMaterial,
	label_mode: int,
	brushed_strength: float,
	holo_intensity: float,
	metal_intensity: float,
	base_roughness: float
) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("label_mode", label_mode)
	mat.set_shader_parameter("brushed_strength", brushed_strength)
	mat.set_shader_parameter("holo_intensity", holo_intensity)
	mat.set_shader_parameter("metal_intensity", metal_intensity)
	mat.set_shader_parameter("base_roughness", base_roughness)
	mat.set_shader_parameter("laser_parallax", 0.0085 if label_mode == 3 else 0.0)
	mat.render_priority = 3


static func _create_label_shader_material() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _get_label_shader()
	mat.render_priority = 3
	mat.set_shader_parameter("label_mode", 0)
	mat.set_shader_parameter("brushed_strength", 0.0)
	mat.set_shader_parameter("holo_intensity", 1.0)
	mat.set_shader_parameter("metal_intensity", 1.0)
	mat.set_shader_parameter("base_roughness", 0.52)
	mat.set_shader_parameter("laser_parallax", 0.0)
	return mat


static func _get_acrylic_material(company_code: String, is_black_label: bool) -> ShaderMaterial:
	var code: String = company_code.to_upper()
	var key: String = "%s_%s" % [code, "bl" if (code == "VGS" and is_black_label) else "std"]
	if _slab_acrylic_mats.has(key):
		var cached: Variant = _slab_acrylic_mats[key]
		if cached is ShaderMaterial:
			return cached

	var spec: Dictionary = SlabMeshBuilder.get_company_spec(code)
	var half_size: Vector2 = Vector2(float(spec["width"]) * 0.5, float(spec["height"]) * 0.5)

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _get_acrylic_shader()
	mat.render_priority = 5
	mat.set_shader_parameter("slab_half_size", half_size)

	match code:
		"VGS":
			# Acrílico grueso estilo Beckett con cantos marcados y brillo óptico pronunciado
			if is_black_label:
				mat.set_shader_parameter("acrylic_tint", Color(0.90, 0.92, 0.96))
				mat.set_shader_parameter("edge_tint", Color(0.62, 0.68, 0.78))
			else:
				mat.set_shader_parameter("acrylic_tint", Color(0.96, 0.97, 0.99))
				mat.set_shader_parameter("edge_tint", Color(0.72, 0.79, 0.88))
			mat.set_shader_parameter("base_alpha", 0.020)
			mat.set_shader_parameter("fresnel_alpha", 0.44)
			mat.set_shader_parameter("fresnel_power", 2.5)
			mat.set_shader_parameter("edge_alpha", 0.42)
			mat.set_shader_parameter("roughness_val", 0.028)
			mat.set_shader_parameter("specular_strength", 0.92)
			mat.set_shader_parameter("weld_seam_strength", 0.78)
			mat.set_shader_parameter("weld_seam_width", 0.075)
			mat.set_shader_parameter("rim_band_width", 0.0068)
			mat.set_shader_parameter("frost_rim", 0.08)
		"CGA":
			# Acrílico ultra-cristalino (mínimo tinte, máxima transparencia y cantos pulidos)
			mat.set_shader_parameter("acrylic_tint", Color(0.99, 0.995, 1.0))
			mat.set_shader_parameter("edge_tint", Color(0.80, 0.90, 0.98))
			mat.set_shader_parameter("base_alpha", 0.012)
			mat.set_shader_parameter("fresnel_alpha", 0.34)
			mat.set_shader_parameter("fresnel_power", 3.1)
			mat.set_shader_parameter("edge_alpha", 0.28)
			mat.set_shader_parameter("roughness_val", 0.018)
			mat.set_shader_parameter("specular_strength", 0.88)
			mat.set_shader_parameter("weld_seam_strength", 0.52)
			mat.set_shader_parameter("weld_seam_width", 0.060)
			mat.set_shader_parameter("rim_band_width", 0.0046)
			mat.set_shader_parameter("frost_rim", 0.0)
		"LGA":
			# Bloque monolítico de cristal óptico pulido estilo TAG
			mat.set_shader_parameter("acrylic_tint", Color(0.97, 0.99, 1.0))
			mat.set_shader_parameter("edge_tint", Color(0.74, 0.86, 0.96))
			mat.set_shader_parameter("base_alpha", 0.014)
			mat.set_shader_parameter("fresnel_alpha", 0.38)
			mat.set_shader_parameter("fresnel_power", 3.0)
			mat.set_shader_parameter("edge_alpha", 0.34)
			mat.set_shader_parameter("roughness_val", 0.016)
			mat.set_shader_parameter("specular_strength", 0.92)
			mat.set_shader_parameter("weld_seam_strength", 0.42)
			mat.set_shader_parameter("weld_seam_width", 0.048)
			mat.set_shader_parameter("rim_band_width", 0.0040)
			mat.set_shader_parameter("frost_rim", 0.0)
		_:
			# PCA (estilo PSA): cápsula delgada clásica con bisel sutil y leve esmerilado perimetral
			mat.set_shader_parameter("acrylic_tint", Color(0.96, 0.985, 1.0))
			mat.set_shader_parameter("edge_tint", Color(0.76, 0.84, 0.92))
			mat.set_shader_parameter("base_alpha", 0.018)
			mat.set_shader_parameter("fresnel_alpha", 0.40)
			mat.set_shader_parameter("fresnel_power", 2.7)
			mat.set_shader_parameter("edge_alpha", 0.34)
			mat.set_shader_parameter("roughness_val", 0.030)
			mat.set_shader_parameter("specular_strength", 0.85)
			mat.set_shader_parameter("weld_seam_strength", 0.74)
			mat.set_shader_parameter("weld_seam_width", 0.085)
			mat.set_shader_parameter("rim_band_width", 0.0056)
			mat.set_shader_parameter("frost_rim", 0.28)

	_slab_acrylic_mats[key] = mat
	return mat


static func _get_acrylic_shader() -> Shader:
	if _acrylic_shader == null:
		_acrylic_shader = load(SLAB_ACRYLIC_SHADER_PATH) as Shader
	return _acrylic_shader


static func _get_label_shader() -> Shader:
	if _label_shader == null:
		_label_shader = load(SLAB_LABEL_SHADER_PATH) as Shader
	return _label_shader


static func _get_vgs_inner_sleeve_mat() -> ShaderMaterial:
	if _slab_acrylic_mats.has("vgs_inner_sleeve"):
		var found: Variant = _slab_acrylic_mats["vgs_inner_sleeve"]
		if found is ShaderMaterial:
			return found
	# Funda interior transparente de polipropileno: cantos y borde claramente visibles sin velar la carta
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _get_acrylic_shader()
	mat.render_priority = 1
	mat.set_shader_parameter("slab_half_size", Vector2(0.0413, 0.0573))
	mat.set_shader_parameter("acrylic_tint", Color(0.96, 0.98, 1.0))
	mat.set_shader_parameter("edge_tint", Color(0.76, 0.85, 0.96))
	mat.set_shader_parameter("base_alpha", 0.008)
	mat.set_shader_parameter("fresnel_alpha", 0.24)
	mat.set_shader_parameter("fresnel_power", 3.2)
	mat.set_shader_parameter("edge_alpha", 0.50)
	mat.set_shader_parameter("roughness_val", 0.035)
	mat.set_shader_parameter("specular_strength", 0.35)
	mat.set_shader_parameter("weld_seam_strength", 0.0)
	mat.set_shader_parameter("rim_band_width", 0.0022)
	mat.set_shader_parameter("frost_rim", 0.12)
	_slab_acrylic_mats["vgs_inner_sleeve"] = mat
	return mat


static func _get_rail_style_mat(
	key: String,
	col: Color,
	rough: float,
	metal: float,
	prio: int,
	use_clearcoat: bool = false
) -> StandardMaterial3D:
	if _slab_style_mats.has(key):
		var found: Variant = _slab_style_mats[key]
		if found is StandardMaterial3D:
			return found
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.clearcoat_enabled = use_clearcoat
	m.clearcoat_roughness = 0.08
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = prio
	_slab_style_mats[key] = m
	return m


static func _get_opaque_style_mat(key: String, col: Color, rough: float) -> StandardMaterial3D:
	if _slab_style_mats.has(key):
		var found: Variant = _slab_style_mats[key]
		if found is StandardMaterial3D:
			return found
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	_slab_style_mats[key] = m
	return m


static func _make_mesh_node(node_name: String, shared_mesh: Mesh) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = shared_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
