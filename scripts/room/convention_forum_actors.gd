class_name ConventionForumActors
extends RefCounted
## Generador procedural de visitantes, expositores y asistentes estilizados en 3D con mallas y materiales compartidos.

static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}


static func clear_caches() -> void:
	_meshes.clear()
	_mats.clear()


## Crea un personaje estilizado (~1.72m, pies en y=0, frente mirando hacia +Z).
static func create_stylized_person(
	node_name: String,
	role_style: String,
	seed_val: int,
	holds_card: bool = false
) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = node_name

	var palette: Dictionary = _resolve_palette(role_style, seed_val)
	var skin_mat: StandardMaterial3D = _get_mat(str(palette["skin_k"]), palette["skin"] as Color, 0.72, 0.0)
	var hair_mat: StandardMaterial3D = _get_mat(str(palette["hair_k"]), palette["hair"] as Color, 0.78, 0.0)
	var jacket_mat: StandardMaterial3D = _get_mat(str(palette["jacket_k"]), palette["jacket"] as Color, 0.84, 0.04)
	var shirt_mat: StandardMaterial3D = _get_mat(str(palette["shirt_k"]), palette["shirt"] as Color, 0.92, 0.0)
	var pants_mat: StandardMaterial3D = _get_mat(str(palette["pants_k"]), palette["pants"] as Color, 0.88, 0.0)
	var shoe_mat: StandardMaterial3D = _get_mat("actor_shoe_dark", Color("#161A22"), 0.58, 0.08)
	var lanyard_mat: StandardMaterial3D = _get_emissive_mat(str(palette["badge_k"]), palette["badge"] as Color, palette["badge"] as Color, 0.25)
	var strap_mat: StandardMaterial3D = _get_mat("actor_lanyard_strap", Color("#1F2937"), 0.85, 0.0)

	# Calzado y piernas articulados desde la cadera
	var leg_l_pivot: Node3D = Node3D.new()
	leg_l_pivot.name = "LegL"
	leg_l_pivot.position = Vector3(-0.10, 0.81, 0.0)
	root.add_child(leg_l_pivot)
	_add_mesh(leg_l_pivot, "LegMeshL", _get_cyl("leg", 0.064, 0.056, 0.74), pants_mat, Vector3(0.0, -0.37, 0.0))
	_add_mesh(leg_l_pivot, "ShoeL", _get_box("shoe", Vector3(0.11, 0.08, 0.21)), shoe_mat, Vector3(0.0, -0.77, 0.03))

	var leg_r_pivot: Node3D = Node3D.new()
	leg_r_pivot.name = "LegR"
	leg_r_pivot.position = Vector3(0.10, 0.81, 0.0)
	root.add_child(leg_r_pivot)
	_add_mesh(leg_r_pivot, "LegMeshR", _get_cyl("leg", 0.064, 0.056, 0.74), pants_mat, Vector3(0.0, -0.37, 0.0))
	_add_mesh(leg_r_pivot, "ShoeR", _get_box("shoe", Vector3(0.11, 0.08, 0.21)), shoe_mat, Vector3(0.0, -0.77, 0.03))

	# Cadera y torso con capa de chaqueta + camisa central
	_add_mesh(root, "Hips", _get_box("hips", Vector3(0.32, 0.14, 0.20)), pants_mat, Vector3(0.0, 0.82, 0.0))
	_add_mesh(root, "Torso", _get_box("torso", Vector3(0.39, 0.49, 0.22)), jacket_mat, Vector3(0.0, 1.11, 0.0))
	_add_mesh(root, "ShirtFront", _get_box("shirt", Vector3(0.14, 0.44, 0.025)), shirt_mat, Vector3(0.0, 1.11, 0.105))

	# Lanyard + gafete oficial de convención
	var strap_l: MeshInstance3D = _add_mesh(root, "StrapL", _get_box("strap", Vector3(0.018, 0.25, 0.012)), strap_mat, Vector3(-0.042, 1.24, 0.114))
	strap_l.rotation = Vector3(0.0, 0.0, deg_to_rad(14.0))
	var strap_r: MeshInstance3D = _add_mesh(root, "StrapR", _get_box("strap", Vector3(0.018, 0.25, 0.012)), strap_mat, Vector3(0.042, 1.24, 0.114))
	strap_r.rotation = Vector3(0.0, 0.0, deg_to_rad(-14.0))
	_add_mesh(root, "Badge", _get_box("badge", Vector3(0.075, 0.095, 0.010)), lanyard_mat, Vector3(0.0, 1.09, 0.120))

	# Cuello y cabeza
	_add_mesh(root, "Neck", _get_cyl("neck", 0.048, 0.052, 0.09), skin_mat, Vector3(0.0, 1.38, 0.0))
	_add_mesh(root, "Head", _get_sphere("head", 0.122), skin_mat, Vector3(0.0, 1.52, 0.0))
	_add_mesh(root, "HairCap", _get_box("hair_cap", Vector3(0.225, 0.11, 0.235)), hair_mat, Vector3(0.0, 1.59, -0.012))
	_add_mesh(root, "HairBack", _get_box("hair_back", Vector3(0.215, 0.14, 0.075)), hair_mat, Vector3(0.0, 1.51, -0.10))

	# Ojos discretos en +Z para lectura inmediata de orientación
	var eye_mat: StandardMaterial3D = _get_mat("actor_eye", Color("#0F172A"), 0.25, 0.05)
	_add_mesh(root, "EyeL", _get_box("eye", Vector3(0.022, 0.018, 0.012)), eye_mat, Vector3(-0.044, 1.535, 0.115))
	_add_mesh(root, "EyeR", _get_box("eye", Vector3(0.022, 0.018, 0.012)), eye_mat, Vector3(0.044, 1.535, 0.115))

	# Accesorios por arquetipo
	var acc_kind: String = str(palette["accessory"])
	if acc_kind == "fedora":
		var hat_mat: StandardMaterial3D = _get_mat("actor_hat_vintage", Color("#4A2E1B"), 0.72, 0.05)
		var band_mat: StandardMaterial3D = _get_mat("actor_hat_gold", Color("#D9A84E"), 0.35, 0.65)
		_add_mesh(root, "HatBrim", _get_cyl("hat_brim", 0.185, 0.185, 0.016), hat_mat, Vector3(0.0, 1.625, 0.0))
		_add_mesh(root, "HatCrown", _get_cyl("hat_crown", 0.115, 0.125, 0.105), hat_mat, Vector3(0.0, 1.675, 0.0))
		_add_mesh(root, "HatBand", _get_cyl("hat_band", 0.127, 0.127, 0.022), band_mat, Vector3(0.0, 1.642, 0.0))
	elif acc_kind == "visor":
		var visor_mat: StandardMaterial3D = _get_emissive_mat("actor_cyan_visor", Color("#38BDF8"), Color("#0EA5E9"), 1.35)
		_add_mesh(root, "TechVisor", _get_box("visor", Vector3(0.21, 0.042, 0.045)), visor_mat, Vector3(0.0, 1.54, 0.11))
	elif acc_kind == "cap":
		var cap_mat: StandardMaterial3D = _get_mat("actor_purple_cap", Color("#581C87"), 0.72, 0.04)
		_add_mesh(root, "CapDome", _get_box("cap_dome", Vector3(0.23, 0.085, 0.24)), cap_mat, Vector3(0.0, 1.615, 0.0))
		_add_mesh(root, "CapBill", _get_box("cap_bill", Vector3(0.21, 0.018, 0.11)), cap_mat, Vector3(0.0, 1.585, 0.145))
	elif acc_kind == "shades":
		var shade_mat: StandardMaterial3D = _get_mat("actor_shades", Color("#090D16"), 0.15, 0.55)
		_add_mesh(root, "Shades", _get_box("shades", Vector3(0.19, 0.038, 0.028)), shade_mat, Vector3(0.0, 1.538, 0.118))
	elif acc_kind == "glasses":
		var gl_mat: StandardMaterial3D = _get_mat("actor_glasses", Color("#CBD5E1"), 0.25, 0.75)
		_add_mesh(root, "GlassesL", _get_box("glasses_rim", Vector3(0.056, 0.036, 0.016)), gl_mat, Vector3(-0.046, 1.536, 0.118))
		_add_mesh(root, "GlassesR", _get_box("glasses_rim", Vector3(0.056, 0.036, 0.016)), gl_mat, Vector3(0.046, 1.536, 0.118))

	# Mochila coleccionista para asistentes / vendedores ambulantes
	if bool(palette["backpack"]):
		var pack_mat: StandardMaterial3D = _get_mat(str(palette["pack_k"]), palette["pack_col"] as Color, 0.80, 0.04)
		_add_mesh(root, "Backpack", _get_box("backpack", Vector3(0.29, 0.36, 0.14)), pack_mat, Vector3(0.0, 1.11, -0.17))

	# Brazos articulados desde el hombro + mano con carta opcional (walk-up seller / live trade)
	var arm_l_pivot: Node3D = Node3D.new()
	arm_l_pivot.name = "ArmL"
	arm_l_pivot.position = Vector3(-0.245, 1.33, 0.0)
	arm_l_pivot.rotation = Vector3(0.0, 0.0, deg_to_rad(5.0))
	root.add_child(arm_l_pivot)
	_add_mesh(arm_l_pivot, "ArmMeshL", _get_cyl("arm", 0.046, 0.040, 0.52), jacket_mat, Vector3(0.0, -0.26, 0.0))
	_add_mesh(arm_l_pivot, "HandL", _get_sphere("hand", 0.042), skin_mat, Vector3(0.0, -0.54, 0.01))

	var arm_r_pivot: Node3D = Node3D.new()
	arm_r_pivot.name = "ArmR"
	arm_r_pivot.position = Vector3(0.245, 1.33, 0.0)
	root.add_child(arm_r_pivot)
	if holds_card:
		arm_r_pivot.rotation = Vector3(deg_to_rad(-68.0), 0.0, deg_to_rad(-6.0))
		_add_mesh(arm_r_pivot, "ArmMeshR", _get_cyl("arm_reach", 0.046, 0.040, 0.48), jacket_mat, Vector3(0.0, -0.24, 0.0))
		_add_mesh(arm_r_pivot, "HandR", _get_sphere("hand", 0.042), skin_mat, Vector3(0.0, -0.49, 0.0))
		var card_prop_mat: StandardMaterial3D = _get_emissive_mat("actor_offered_card", Color("#E2E8F0"), Color("#FACC15"), 0.35)
		var card_prop: MeshInstance3D = _add_mesh(arm_r_pivot, "OfferedCardProp", _get_box("offered_card", Vector3(0.088, 0.122, 0.005)), card_prop_mat, Vector3(0.0, -0.55, 0.02))
		card_prop.rotation = Vector3(deg_to_rad(50.0), deg_to_rad(-12.0), 0.0)
	else:
		arm_r_pivot.rotation = Vector3(0.0, 0.0, deg_to_rad(-5.0))
		_add_mesh(arm_r_pivot, "ArmMeshR", _get_cyl("arm", 0.046, 0.040, 0.52), jacket_mat, Vector3(0.0, -0.26, 0.0))
		_add_mesh(arm_r_pivot, "HandR", _get_sphere("hand", 0.042), skin_mat, Vector3(0.0, -0.54, 0.01))

	return root


## Devuelve especificaciones deterministas de asistentes (estáticos + caminantes de pasillo) escaladas por tier.
static func build_ambient_crowd_specs(tier_id: String, day: int) -> Array[Dictionary]:
	var total_target: int = 6
	if tier_id == "regional_expo":
		total_target = 10
	elif tier_id == "national_championship":
		total_target = 14

	var static_spots: Array[Dictionary] = [
		{"pos": Vector3(-5.1, 0.0, -2.55), "rot_y": PI, "style": "casual_collector", "holds_card": false},
		{"pos": Vector3(4.5, 0.0, -2.55), "rot_y": PI * 0.96, "style": "error_hunter", "holds_card": false},
		{"pos": Vector3(-6.75, 0.0, -0.65), "rot_y": -PI * 0.5, "style": "forensic_purist", "holds_card": true},
		{"pos": Vector3(6.95, 0.0, -1.25), "rot_y": PI * 0.5, "style": "casual_collector", "holds_card": true},
		{"pos": Vector3(9.45, 0.0, -1.25), "rot_y": -PI * 0.5, "style": "trader", "holds_card": true},
		{"pos": Vector3(-0.4, 0.0, -3.55), "rot_y": PI, "style": "vip_whale", "holds_card": false},
		{"pos": Vector3(-6.45, 0.0, 5.15), "rot_y": -PI * 0.5, "style": "casual_collector", "holds_card": false},
		{"pos": Vector3(0.85, 0.0, -6.85), "rot_y": PI, "style": "vip_whale", "holds_card": false},
	]

	var walker_routes: Array[Dictionary] = [
		{"a": Vector3(-3.0, 0.0, 6.2), "b": Vector3(-3.0, 0.0, -1.8), "speed": 0.92, "style": "casual_collector"},
		{"a": Vector3(3.0, 0.0, -1.8), "b": Vector3(3.0, 0.0, 6.2), "speed": 0.86, "style": "trader"},
		{"a": Vector3(-6.0, 0.0, -2.1), "b": Vector3(5.8, 0.0, -2.1), "speed": 0.98, "style": "forensic_purist"},
		{"a": Vector3(-5.6, 0.0, 3.6), "b": Vector3(5.6, 0.0, 3.6), "speed": 0.82, "style": "error_hunter"},
		{"a": Vector3(-1.4, 0.0, 7.0), "b": Vector3(1.5, 0.0, 4.6), "speed": 0.78, "style": "vip_whale"},
		{"a": Vector3(6.45, 0.0, 1.4), "b": Vector3(6.45, 0.0, -5.8), "speed": 0.94, "style": "walkup_seller"},
	]

	var specs: Array[Dictionary] = []
	var idx_s: int = 0
	var idx_w: int = 0
	for k: int in range(total_target):
		var seed_k: int = absi(day * 977 + k * 131 + tier_id.hash())
		if k % 2 == 0 and idx_s < static_spots.size():
			var sp: Dictionary = static_spots[idx_s].duplicate()
			sp["moving"] = false
			sp["seed"] = seed_k
			specs.append(sp)
			idx_s += 1
		elif idx_w < walker_routes.size():
			var wr: Dictionary = walker_routes[idx_w].duplicate()
			wr["moving"] = true
			wr["phase"] = fmod(float(seed_k % 1000) / 1000.0 * TAU, TAU)
			wr["seed"] = seed_k
			specs.append(wr)
			idx_w += 1
		elif idx_s < static_spots.size():
			var sp2: Dictionary = static_spots[idx_s].duplicate()
			sp2["moving"] = false
			sp2["seed"] = seed_k
			specs.append(sp2)
			idx_s += 1
	return specs


static func _resolve_palette(role_style: String, seed_val: int) -> Dictionary:
	var skins: Array[Color] = [
		Color("#F2C9A5"),
		Color("#E0AC82"),
		Color("#C68B59"),
		Color("#8D5B3E"),
	]
	var hairs: Array[Color] = [
		Color("#1E1B18"),
		Color("#3F2A1D"),
		Color("#6B4423"),
		Color("#4B5563"),
	]
	var s_idx: int = absi(seed_val) % skins.size()
	var h_idx: int = absi(seed_val / 7) % hairs.size()

	match role_style:
		"dealer_vintage":
			return {
				"skin_k": "skin_1", "skin": Color("#D8A278"),
				"hair_k": "hair_gray", "hair": Color("#9CA3AF"),
				"jacket_k": "jkt_vintage", "jacket": Color("#78350F"),
				"shirt_k": "sh_cream", "shirt": Color("#C2B08E"),
				"pants_k": "pnt_slate", "pants": Color("#1E293B"),
				"badge_k": "bdg_gold", "badge": Color("#D97706"),
				"accessory": "fedora", "backpack": false, "pack_k": "", "pack_col": Color.BLACK,
			}
		"dealer_lab":
			return {
				"skin_k": "skin_0", "skin": Color("#E4B994"),
				"hair_k": "hair_dark", "hair": Color("#111827"),
				"jacket_k": "jkt_lab", "jacket": Color("#0F4C75"),
				"shirt_k": "sh_white", "shirt": Color("#B8C4D4"),
				"pants_k": "pnt_charcoal", "pants": Color("#111827"),
				"badge_k": "bdg_cyan", "badge": Color("#0EA5E9"),
				"accessory": "visor", "backpack": false, "pack_k": "", "pack_col": Color.BLACK,
			}
		"dealer_street":
			return {
				"skin_k": "skin_2", "skin": Color("#C68B59"),
				"hair_k": "hair_dark", "hair": Color("#18181B"),
				"jacket_k": "jkt_purple", "jacket": Color("#581C87"),
				"shirt_k": "sh_amber", "shirt": Color("#C9A964"),
				"pants_k": "pnt_denim", "pants": Color("#1E3A5F"),
				"badge_k": "bdg_purple", "badge": Color("#9333EA"),
				"accessory": "cap", "backpack": true, "pack_k": "pk_dark", "pack_col": Color("#1F2937"),
			}
		"vip_whale":
			return {
				"skin_k": "skin_%d" % s_idx, "skin": skins[s_idx],
				"hair_k": "hair_%d" % h_idx, "hair": hairs[h_idx],
				"jacket_k": "jkt_vip", "jacket": Color("#141824"),
				"shirt_k": "sh_gold_tint", "shirt": Color("#C4B084"),
				"pants_k": "pnt_vip", "pants": Color("#0F131C"),
				"badge_k": "bdg_gold", "badge": Color("#D97706"),
				"accessory": "shades", "backpack": false, "pack_k": "", "pack_col": Color.BLACK,
			}
		"forensic_purist":
			return {
				"skin_k": "skin_%d" % s_idx, "skin": skins[s_idx],
				"hair_k": "hair_%d" % h_idx, "hair": hairs[h_idx],
				"jacket_k": "jkt_lga", "jacket": Color("#94A3B8"),
				"shirt_k": "sh_navy", "shirt": Color("#1E3A8A"),
				"pants_k": "pnt_slate", "pants": Color("#1E293B"),
				"badge_k": "bdg_cyan", "badge": Color("#0EA5E9"),
				"accessory": "glasses", "backpack": true, "pack_k": "pk_slate", "pack_col": Color("#334155"),
			}
		"error_hunter":
			return {
				"skin_k": "skin_%d" % s_idx, "skin": skins[s_idx],
				"hair_k": "hair_%d" % h_idx, "hair": hairs[h_idx],
				"jacket_k": "jkt_cga", "jacket": Color("#065F46"),
				"shirt_k": "sh_white", "shirt": Color("#B8C4D4"),
				"pants_k": "pnt_khaki", "pants": Color("#44403C"),
				"badge_k": "bdg_emerald", "badge": Color("#059669"),
				"accessory": "glasses", "backpack": true, "pack_k": "pk_olive", "pack_col": Color("#3F6212"),
			}
		_:
			var casual_jackets: Array[Color] = [
				Color("#1D4ED8"),
				Color("#991B1B"),
				Color("#334155"),
				Color("#0F766E"),
				Color("#92400E"),
				Color("#4C1D95"),
			]
			var j_idx: int = absi(seed_val / 3) % casual_jackets.size()
			return {
				"skin_k": "skin_%d" % s_idx, "skin": skins[s_idx],
				"hair_k": "hair_%d" % h_idx, "hair": hairs[h_idx],
				"jacket_k": "jkt_cas_%d" % j_idx, "jacket": casual_jackets[j_idx],
				"shirt_k": "sh_white", "shirt": Color("#B8C4D4"),
				"pants_k": "pnt_denim", "pants": Color("#1E3A5F"),
				"badge_k": "bdg_sky", "badge": Color("#3B82F6"),
				"accessory": "none", "backpack": true, "pack_k": "pk_dark", "pack_col": Color("#1F2937"),
			}


static func _add_mesh(parent: Node3D, node_name: String, mesh_res: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh_res
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _get_box(key: String, sz: Vector3) -> BoxMesh:
	var mk: String = "box_%s" % key
	if _meshes.has(mk):
		var ex: Variant = _meshes[mk]
		if ex is BoxMesh:
			return ex
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	_meshes[mk] = bm
	return bm


static func _get_cyl(key: String, r_top: float, r_bot: float, h: float) -> CylinderMesh:
	var mk: String = "cyl_%s" % key
	if _meshes.has(mk):
		var ex: Variant = _meshes[mk]
		if ex is CylinderMesh:
			return ex
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 12
	_meshes[mk] = cm
	return cm


static func _get_sphere(key: String, r: float) -> SphereMesh:
	var mk: String = "sph_%s" % key
	if _meshes.has(mk):
		var ex: Variant = _meshes[mk]
		if ex is SphereMesh:
			return ex
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	_meshes[mk] = sm
	return sm


static func _get_mat(key: String, col: Color, rough: float, metal: float) -> StandardMaterial3D:
	if _mats.has(key):
		var ex: Variant = _mats[key]
		if ex is StandardMaterial3D:
			return ex
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	_mats[key] = m
	return m


static func _get_emissive_mat(key: String, col: Color, emis: Color, energy: float) -> StandardMaterial3D:
	if _mats.has(key):
		var ex: Variant = _mats[key]
		if ex is StandardMaterial3D:
			return ex
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.30
	m.emission_enabled = true
	m.emission = emis
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m
