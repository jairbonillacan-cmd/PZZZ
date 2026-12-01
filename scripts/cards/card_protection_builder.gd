class_name CardProtectionBuilder
extends RefCounted
## Construye fundas físicas transparentes en 3D (Penny Sleeve, Toploader y CGS Slab) compartiendo mallas y materiales.

static var _sleeve_mesh: BoxMesh = null
static var _toploader_body_mesh: BoxMesh = null
static var _toploader_side_rail_mesh: BoxMesh = null
static var _toploader_bot_rail_mesh: BoxMesh = null
static var _slab_shell_mesh: BoxMesh = null
static var _slab_side_rail_mesh: BoxMesh = null
static var _slab_horiz_rail_mesh: BoxMesh = null
static var _slab_div_rail_mesh: BoxMesh = null
static var _slab_back_plate_mesh: BoxMesh = null
static var _slab_label_quad_mesh: QuadMesh = null
static var _slab_style_mats: Dictionary = {}


static func clear_caches() -> void:
	_sleeve_mesh = null
	_toploader_body_mesh = null
	_toploader_side_rail_mesh = null
	_toploader_bot_rail_mesh = null
	_slab_shell_mesh = null
	_slab_side_rail_mesh = null
	_slab_horiz_rail_mesh = null
	_slab_div_rail_mesh = null
	_slab_back_plate_mesh = null
	_slab_label_quad_mesh = null
	_slab_style_mats.clear()


static func create_penny_sleeve_node() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "PennySleeve"

	if _sleeve_mesh == null:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.92, 0.96, 1.0, 0.13)
		mat.roughness = 0.07
		mat.metallic = 0.05
		mat.clearcoat_enabled = true
		mat.clearcoat_roughness = 0.08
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
		body_mat.albedo_color = Color(0.58, 0.78, 1.0, 0.17)
		body_mat.roughness = 0.09
		body_mat.metallic = 0.04
		body_mat.clearcoat_enabled = true
		body_mat.clearcoat_roughness = 0.10
		body_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		body_mat.render_priority = 2

		_toploader_body_mesh = BoxMesh.new()
		_toploader_body_mesh.size = Vector3(outer_w, outer_h, body_d)
		_toploader_body_mesh.material = body_mat

		var rail_mat: StandardMaterial3D = StandardMaterial3D.new()
		rail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rail_mat.albedo_color = Color(0.68, 0.85, 1.0, 0.42)
		rail_mat.roughness = 0.22
		rail_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		rail_mat.render_priority = 2

		_toploader_side_rail_mesh = BoxMesh.new()
		_toploader_side_rail_mesh.size = Vector3(rail_t, outer_h, rail_d)
		_toploader_side_rail_mesh.material = rail_mat

		_toploader_bot_rail_mesh = BoxMesh.new()
		_toploader_bot_rail_mesh.size = Vector3(outer_w, rail_t, rail_d)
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

	var slab_w: float = 0.094
	var slab_h: float = 0.148
	var slab_d: float = 0.0042
	var center_y: float = 0.014
	var rail_t: float = 0.0042
	var rail_d: float = slab_d + 0.0005

	if _slab_shell_mesh == null:
		var acrylic_mat: StandardMaterial3D = StandardMaterial3D.new()
		acrylic_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		acrylic_mat.albedo_color = Color(0.94, 0.98, 1.0, 0.16)
		acrylic_mat.roughness = 0.04
		acrylic_mat.metallic = 0.06
		acrylic_mat.clearcoat_enabled = true
		acrylic_mat.clearcoat_roughness = 0.05
		acrylic_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		acrylic_mat.render_priority = 3

		_slab_shell_mesh = BoxMesh.new()
		_slab_shell_mesh.size = Vector3(slab_w, slab_h, slab_d)
		_slab_shell_mesh.material = acrylic_mat

		var frost_mat: StandardMaterial3D = StandardMaterial3D.new()
		frost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		frost_mat.albedo_color = Color(0.85, 0.92, 0.98, 0.36)
		frost_mat.roughness = 0.18
		frost_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		frost_mat.render_priority = 3

		_slab_side_rail_mesh = BoxMesh.new()
		_slab_side_rail_mesh.size = Vector3(rail_t, slab_h, rail_d)
		_slab_side_rail_mesh.material = frost_mat

		_slab_horiz_rail_mesh = BoxMesh.new()
		_slab_horiz_rail_mesh.size = Vector3(slab_w, rail_t, rail_d)
		_slab_horiz_rail_mesh.material = frost_mat

		_slab_div_rail_mesh = BoxMesh.new()
		_slab_div_rail_mesh.size = Vector3(slab_w - rail_t * 2.0, 0.0028, rail_d)
		_slab_div_rail_mesh.material = frost_mat

		var back_plate_mat: StandardMaterial3D = StandardMaterial3D.new()
		back_plate_mat.albedo_color = Color("#132246")
		back_plate_mat.roughness = 0.45
		_slab_back_plate_mesh = BoxMesh.new()
		_slab_back_plate_mesh.size = Vector3(0.080, 0.024, 0.0012)
		_slab_back_plate_mesh.material = back_plate_mat

		_slab_label_quad_mesh = QuadMesh.new()
		_slab_label_quad_mesh.size = Vector2(0.080, 0.024)

	var case_node: MeshInstance3D = _make_mesh_node("AcrylicShell", _slab_shell_mesh)
	case_node.position = Vector3(0.0, center_y, 0.0)
	root.add_child(case_node)

	var left_r: MeshInstance3D = _make_mesh_node("LeftSlabRail", _slab_side_rail_mesh)
	left_r.position = Vector3(-slab_w * 0.5 + rail_t * 0.5, center_y, 0.0)
	root.add_child(left_r)

	var right_r: MeshInstance3D = _make_mesh_node("RightSlabRail", _slab_side_rail_mesh)
	right_r.position = Vector3(slab_w * 0.5 - rail_t * 0.5, center_y, 0.0)
	root.add_child(right_r)

	var bot_r: MeshInstance3D = _make_mesh_node("BottomSlabRail", _slab_horiz_rail_mesh)
	bot_r.position = Vector3(0.0, center_y - slab_h * 0.5 + rail_t * 0.5, 0.0)
	root.add_child(bot_r)

	var top_r: MeshInstance3D = _make_mesh_node("TopSlabRail", _slab_horiz_rail_mesh)
	top_r.position = Vector3(0.0, center_y + slab_h * 0.5 - rail_t * 0.5, 0.0)
	root.add_child(top_r)

	var div_r: MeshInstance3D = _make_mesh_node("DividerRail", _slab_div_rail_mesh)
	div_r.position = Vector3(0.0, 0.0575, 0.0)
	root.add_child(div_r)

	var label_plate: Node3D = Node3D.new()
	label_plate.name = "LabelPlate"
	label_plate.position = Vector3(0.0, 0.0715, 0.0)
	root.add_child(label_plate)

	var back_plate: MeshInstance3D = _make_mesh_node("LabelBacking", _slab_back_plate_mesh)
	label_plate.add_child(back_plate)

	var label_front_mat: StandardMaterial3D = StandardMaterial3D.new()
	label_front_mat.roughness = 0.32
	label_front_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var front_quad: MeshInstance3D = _make_mesh_node("LabelFront", _slab_label_quad_mesh)
	front_quad.set_surface_override_material(0, label_front_mat)
	front_quad.position = Vector3(0.0, 0.0, 0.0007)
	label_plate.add_child(front_quad)

	return root


static func apply_slab_company_style(slab_node: Node3D, card_inst: CardInstance) -> void:
	if slab_node == null or card_inst == null:
		return

	var code: String = card_inst.grading_company.to_upper()
	if code.is_empty():
		code = "PCA"

	var shell_node: MeshInstance3D = slab_node.get_node_or_null("AcrylicShell") as MeshInstance3D
	var back_node: MeshInstance3D = slab_node.get_node_or_null("LabelPlate/LabelBacking") as MeshInstance3D
	var front_node: MeshInstance3D = slab_node.get_node_or_null("LabelPlate/LabelFront") as MeshInstance3D
	var rail_names: Array[String] = [
		"LeftSlabRail",
		"RightSlabRail",
		"BottomSlabRail",
		"TopSlabRail",
		"DividerRail",
	]

	var shell_mat: StandardMaterial3D = null
	var rail_mat: StandardMaterial3D = null
	var back_mat: StandardMaterial3D = null
	var show_backing: bool = true
	var laser_transparent_label: bool = false

	match code:
		"VGS":
			if card_inst.is_black_label:
				shell_mat = _get_style_mat("vgs_bl_shell", Color(0.14, 0.14, 0.18, 0.18), 0.03, 0.12, true, 3)
				rail_mat = _get_style_mat("vgs_bl_rail", Color(0.08, 0.08, 0.11, 0.56), 0.12, 0.25, true, 3)
			else:
				shell_mat = _get_style_mat("vgs_shell", Color(0.95, 0.94, 0.90, 0.16), 0.04, 0.08, true, 3)
				rail_mat = _get_style_mat("vgs_rail", Color(0.84, 0.80, 0.72, 0.40), 0.16, 0.15, true, 3)
			back_mat = _get_opaque_style_mat("vgs_back", Color("#09090B"), 0.38)
		"CGA":
			# Acrílico óptico ultra cristalino
			shell_mat = _get_style_mat("cga_shell", Color(0.96, 0.99, 1.0, 0.10), 0.02, 0.04, true, 3)
			rail_mat = _get_style_mat("cga_rail", Color(0.84, 0.96, 1.0, 0.20), 0.08, 0.04, true, 3)
			back_mat = _get_opaque_style_mat("cga_back", Color("#0C4A6E"), 0.36)
		"LGA":
			# Acrílico transparente de precisión láser sin placa opaca de papel
			shell_mat = _get_style_mat("lga_shell", Color(0.92, 0.97, 1.0, 0.12), 0.025, 0.05, true, 3)
			rail_mat = _get_style_mat("lga_rail", Color(0.75, 0.88, 0.96, 0.24), 0.10, 0.08, true, 3)
			show_backing = false
			laser_transparent_label = true
		_:
			# PCA estándar clásico
			shell_mat = _get_style_mat("pca_shell", Color(0.94, 0.98, 1.0, 0.16), 0.04, 0.06, true, 3)
			rail_mat = _get_style_mat("pca_rail", Color(0.85, 0.92, 0.98, 0.36), 0.18, 0.0, true, 3)
			back_mat = _get_opaque_style_mat("pca_back", Color("#132246"), 0.45)

	if shell_node != null and shell_mat != null:
		shell_node.set_surface_override_material(0, shell_mat)
	for r_name: String in rail_names:
		var r_node: MeshInstance3D = slab_node.get_node_or_null(r_name) as MeshInstance3D
		if r_node != null and rail_mat != null:
			r_node.set_surface_override_material(0, rail_mat)
	if back_node != null:
		back_node.visible = show_backing
		if show_backing and back_mat != null:
			back_node.set_surface_override_material(0, back_mat)
	if front_node != null:
		var label_mat: StandardMaterial3D = front_node.get_surface_override_material(0) as StandardMaterial3D
		if label_mat != null:
			if laser_transparent_label:
				label_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				label_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				label_mat.render_priority = 4
				label_mat.roughness = 0.08
				label_mat.emission_enabled = true
				label_mat.emission = Color("#BAE6FD")
				label_mat.emission_energy_multiplier = 0.32
			else:
				label_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				label_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
				label_mat.render_priority = 0
				label_mat.roughness = 0.32
				label_mat.emission_enabled = false


static func _get_style_mat(
	key: String,
	col: Color,
	rough: float,
	metal: float,
	use_clearcoat: bool,
	prio: int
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
	m.clearcoat_roughness = 0.05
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
