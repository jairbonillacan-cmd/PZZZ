class_name ConventionBoothBuilder
extends Node3D
## Escenario 3D ligero de Mesa de Convención (Card Show) con vitrina acrílica de 8 ranuras para Slabs/Cartas reales.

const BOOTH_ORIGIN: Vector3 = Vector3(0.0, 0.0, -28.0)
const CASE_SLOT_POSITIONS: Array[Vector3] = [
	Vector3(-0.42, 0.835, -0.145),
	Vector3(-0.14, 0.835, -0.145),
	Vector3(0.14, 0.835, -0.145),
	Vector3(0.42, 0.835, -0.145),
	Vector3(-0.42, 0.805, 0.135),
	Vector3(-0.14, 0.805, 0.135),
	Vector3(0.14, 0.805, 0.135),
	Vector3(0.42, 0.805, 0.135),
]

static var _mats: Dictionary = {}

var _camera_anchor: Marker3D = null
var _neighbor_anchors: Array[Marker3D] = []
var _neighbor_table_centers: Array[Vector3] = [
	Vector3(-3.8, 0.80, -3.55),
	Vector3(0.0, 0.80, -3.95),
	Vector3(3.8, 0.80, -3.55),
]
var _showcase_root: Node3D = null
var _neighbor_showcase_root: Node3D = null
var _highlight_marker: MeshInstance3D = null
var _highlighted_uid: String = ""
var _spawned_cards: Array[Card3D] = []
var _neighbor_spawned_cards: Array[Card3D] = []
var _neighbor_spawned_props: Array[Node3D] = []


static func clear_caches() -> void:
	_mats.clear()


func _ready() -> void:
	name = "ConventionBoothRig"
	position = BOOTH_ORIGIN
	_build_booth_geometry()
	visible = false


func get_camera_anchor() -> Marker3D:
	return _camera_anchor


func get_neighbor_camera_anchor(booth_idx: int) -> Marker3D:
	if booth_idx >= 0 and booth_idx < _neighbor_anchors.size():
		return _neighbor_anchors[booth_idx]
	return _camera_anchor


func populate_neighbor_booth(booth_idx: int, booth_data: Dictionary) -> void:
	clear_neighbor_showcase()
	visible = true
	if _neighbor_showcase_root == null or booth_idx < 0 or booth_idx >= _neighbor_table_centers.size():
		return
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	if card_db == null:
		return
	var raw_items: Variant = booth_data.get("items", [])
	if not (raw_items is Array):
		return
	var items_arr: Array = raw_items
	var center: Vector3 = _neighbor_table_centers[booth_idx]
	var unsold_count: int = 0
	for it_cnt: Variant in items_arr:
		if it_cnt is Dictionary and not bool((it_cnt as Dictionary).get("sold", false)):
			var k_cnt: String = str((it_cnt as Dictionary).get("kind", ""))
			if k_cnt == "sealed_pack" or k_cnt == "card":
				unsold_count += 1
	var slot_idx: int = 0
	for it_var: Variant in items_arr:
		if not (it_var is Dictionary):
			continue
		var item: Dictionary = it_var
		if bool(item.get("sold", false)):
			continue
		var item_kind: String = str(item.get("kind", ""))
		var x_off: float = (float(slot_idx) - float(maxi(1, unsold_count) - 1) * 0.5) * 0.24
		if item_kind == "sealed_pack":
			var pack_node: BoosterPack3D = BoosterPack3D.new()
			pack_node.name = "NeighborPack_%d_%d" % [booth_idx, slot_idx]
			pack_node.set_id = str(item.get("set_id", "set_01_origins"))
			_neighbor_showcase_root.add_child(pack_node)
			pack_node.position = center + Vector3(x_off, 0.062, 0.0)
			pack_node.rotation = Vector3(-0.78, 0.0, 0.0)
			_neighbor_spawned_props.append(pack_node)
			slot_idx += 1
			continue
		if item_kind != "card":
			continue
		var raw_cd: Variant = item.get("card_dict", {})
		if not (raw_cd is Dictionary) or (raw_cd as Dictionary).is_empty():
			continue
		var inst: CardInstance = CardInstance.from_dict(raw_cd as Dictionary)
		var cdef: CardDefinition = card_db.call("get_card_def", inst.definition_id) as CardDefinition
		if cdef == null:
			continue
		var card_node: Card3D = Card3D.new()
		card_node.name = "NeighborCard_%d_%d" % [booth_idx, slot_idx]
		card_node.setup(cdef, inst)
		_neighbor_showcase_root.add_child(card_node)
		card_node.position = center + Vector3(x_off, 0.045 if inst.is_graded else 0.035, 0.0)
		card_node.rotation = Vector3(-0.78, 0.0, 0.0)
		_neighbor_spawned_cards.append(card_node)
		slot_idx += 1


func clear_neighbor_showcase() -> void:
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for c: Card3D in _neighbor_spawned_cards:
		if is_instance_valid(c):
			if c.get_parent() != null:
				c.get_parent().remove_child(c)
			if is_headless:
				c.free()
			else:
				c.queue_free()
	_neighbor_spawned_cards.clear()
	for p: Node3D in _neighbor_spawned_props:
		if is_instance_valid(p):
			if p.get_parent() != null:
				p.get_parent().remove_child(p)
			if is_headless:
				p.free()
			else:
				p.queue_free()
	_neighbor_spawned_props.clear()


func populate_showcase(card_uids: Array[String]) -> void:
	clear_showcase()
	visible = true

	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	if career == null or card_db == null or _showcase_root == null:
		return

	var count: int = mini(card_uids.size(), CASE_SLOT_POSITIONS.size())
	for i: int in range(count):
		var uid: String = card_uids[i]
		var inst: CardInstance = career.inventory.get_card(uid)
		if inst == null:
			continue
		var cdef: CardDefinition = card_db.call("get_card_def", inst.definition_id) as CardDefinition
		if cdef == null:
			continue

		var card_node: Card3D = Card3D.new()
		card_node.name = "BoothCard_%d" % i
		card_node.setup(cdef, inst)
		_showcase_root.add_child(card_node)
		var slot_p: Vector3 = CASE_SLOT_POSITIONS[i]
		if inst.is_graded:
			slot_p.y += 0.008
		card_node.position = slot_p
		# Inclinación limpia tipo expositor mirando a la cámara del vendedor/vitrina
		card_node.rotation = Vector3(-0.82, 0.0, 0.0)
		_spawned_cards.append(card_node)


func remove_card_by_uid(uid: String) -> void:
	if uid == _highlighted_uid:
		highlight_card_by_uid("")
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for i: int in range(_spawned_cards.size() - 1, -1, -1):
		var c: Card3D = _spawned_cards[i]
		if is_instance_valid(c) and c.card_inst != null and c.card_inst.instance_uid == uid:
			_spawned_cards.remove_at(i)
			if c.get_parent() != null:
				c.get_parent().remove_child(c)
			if is_headless:
				c.free()
			else:
				c.queue_free()


func clear_showcase() -> void:
	highlight_card_by_uid("")
	clear_neighbor_showcase()
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for c: Card3D in _spawned_cards:
		if is_instance_valid(c):
			if c.get_parent() != null:
				c.get_parent().remove_child(c)
			if is_headless:
				c.free()
			else:
				c.queue_free()
	_spawned_cards.clear()


func highlight_card_by_uid(uid: String) -> void:
	_highlighted_uid = uid
	if _highlight_marker == null:
		return
	if uid.is_empty():
		_highlight_marker.visible = false
		return
	for c: Card3D in _spawned_cards:
		if is_instance_valid(c) and c.card_inst != null and c.card_inst.instance_uid == uid:
			var back_n: Vector3 = -Basis.from_euler(c.rotation).z
			_highlight_marker.position = c.position + back_n * 0.014
			_highlight_marker.rotation = c.rotation
			_highlight_marker.visible = true
			return
	_highlight_marker.visible = false


func get_highlighted_uid() -> String:
	return _highlighted_uid


func get_displayed_card_count() -> int:
	return _spawned_cards.size()


func _build_booth_geometry() -> void:
	if get_child_count() > 0:
		return

	var floor_mat: StandardMaterial3D = _get_mat("expo_floor", Color("#1C2230"), 0.85, 0.0)
	var cloth_mat: StandardMaterial3D = _get_mat("expo_cloth", Color("#1E2A5E"), 0.88, 0.0)
	var trim_gold: StandardMaterial3D = _get_mat("expo_gold", Color("#D9A84E"), 0.32, 0.65)
	var alu_mat: StandardMaterial3D = _get_mat("expo_alu", Color("#94A3B8"), 0.30, 0.78)
	var felt_mat: StandardMaterial3D = _get_mat("expo_felt", Color("#0F172A"), 0.94, 0.0)
	var banner_mat: StandardMaterial3D = _get_mat("expo_banner", Color("#172554"), 0.75, 0.05)
	var glass_mat: StandardMaterial3D = _get_glass_mat()

	# Suelo, hall de convención y mesas vecinas en profundidad (sin sombras)
	var hall_wall_mat: StandardMaterial3D = _get_mat("expo_hall_wall", Color("#111827"), 0.88, 0.0)
	var truss_mat: StandardMaterial3D = _get_mat("expo_truss", Color("#334155"), 0.40, 0.72)
	var led_mat: StandardMaterial3D = _get_emissive_mat("expo_led", Color("#FFFBEB"), Color("#FEF3C7"), 2.4)
	var neon_cyan: StandardMaterial3D = _get_emissive_mat("expo_cyan", Color("#E0F2FE"), Color("#38BDF8"), 1.6)
	var hl_gold_mat: StandardMaterial3D = _get_emissive_mat("expo_hl_gold", Color("#F59E0B"), Color("#FACC15"), 1.35)

	_add_box("ExpoFloor", Vector3(12.0, 0.08, 10.0), Vector3(0.0, -0.04, -1.5), floor_mat, false)
	_add_box("ExpoFarWall", Vector3(12.0, 4.4, 0.14), Vector3(0.0, 2.2, -5.2), hall_wall_mat, false)
	_add_box("ExpoTrussBar", Vector3(11.0, 0.12, 0.12), Vector3(0.0, 3.35, -3.2), truss_mat, false)
	for ti: int in range(-2, 3):
		_add_box("TrussLight_%d" % ti, Vector3(0.45, 0.05, 0.14), Vector3(float(ti) * 1.8, 3.26, -3.2), led_mat, false)

	# 3 Stands vecinos interactivos en el pasillo del Card Show (Don Héctor 1999, Kira Cross-Grade, Rico Gangas)
	var nb_colors: Array[Color] = [Color("#F59E0B"), Color("#38BDF8"), Color("#A855F7")]
	var nb_cloth_cols: Array[Color] = [Color("#451A03"), Color("#0C4A6E"), Color("#3B0764")]
	_neighbor_anchors.clear()
	for n_i: int in range(_neighbor_table_centers.size()):
		var tc: Vector3 = _neighbor_table_centers[n_i]
		var nb_cloth: StandardMaterial3D = _get_mat("nb_cloth_%d" % n_i, nb_cloth_cols[n_i], 0.86, 0.0)
		var nb_neon: StandardMaterial3D = _get_emissive_mat("nb_neon_%d" % n_i, nb_colors[n_i], nb_colors[n_i], 1.7)
		_add_box("NeighborBackdrop_%d" % n_i, Vector3(2.2, 2.5, 0.10), Vector3(tc.x, 1.25, tc.z - 0.85), banner_mat, false)
		_add_box("NeighborHeader_%d" % n_i, Vector3(2.2, 0.16, 0.12), Vector3(tc.x, 2.38, tc.z - 0.80), nb_neon, false)
		_add_box("NeighborTable_%d" % n_i, Vector3(1.68, 0.74, 0.76), Vector3(tc.x, 0.37, tc.z), nb_cloth, false)
		_add_box("NeighborPad_%d" % n_i, Vector3(1.16, 0.025, 0.52), Vector3(tc.x, 0.755, tc.z), felt_mat, false)
		_add_box("NeighborRim_%d" % n_i, Vector3(1.18, 0.045, 0.02), Vector3(tc.x, 0.77, tc.z + 0.26), alu_mat, false)
		var nb_light: OmniLight3D = OmniLight3D.new()
		nb_light.name = "NeighborLight_%d" % n_i
		nb_light.position = Vector3(tc.x, 1.85, tc.z + 0.35)
		nb_light.light_color = Color(1.0, 0.96, 0.90, 1.0)
		nb_light.light_energy = 1.65
		nb_light.omni_range = 3.6
		add_child(nb_light)

		var nb_cam: Marker3D = Marker3D.new()
		nb_cam.name = "NeighborCameraAnchor_%d" % n_i
		nb_cam.position = Vector3(tc.x, 1.42, tc.z + 0.92)
		nb_cam.rotation = Vector3(-0.54, 0.0, 0.0)
		add_child(nb_cam)
		_neighbor_anchors.append(nb_cam)

	# Panel trasero principal del stand del jugador
	_add_box("ExpoBackWall", Vector3(4.6, 2.7, 0.10), Vector3(0.0, 1.35, -2.2), banner_mat, false)
	_add_box("BannerAccentL", Vector3(0.75, 2.0, 0.04), Vector3(-1.55, 1.35, -2.12), trim_gold, false)
	_add_box("BannerAccentR", Vector3(0.75, 2.0, 0.04), Vector3(1.55, 1.35, -2.12), trim_gold, false)
	_add_box("BannerCenterStripe", Vector3(2.2, 0.10, 0.04), Vector3(0.0, 2.15, -2.12), neon_cyan, false)

	# Mesa con mantel azul real y franja dorada elegante en el borde (sin tapar la superficie azul)
	_add_box("TableCloth", Vector3(1.94, 0.74, 0.88), Vector3(0.0, 0.37, 0.0), cloth_mat, false)
	_add_box("TableGoldTrimFront", Vector3(1.96, 0.036, 0.02), Vector3(0.0, 0.70, 0.44), trim_gold, false)
	_add_box("TableGoldTrimLeft", Vector3(0.02, 0.036, 0.90), Vector3(-0.97, 0.70, 0.0), trim_gold, false)
	_add_box("TableGoldTrimRight", Vector3(0.02, 0.036, 0.90), Vector3(0.97, 0.70, 0.0), trim_gold, false)

	# Vitrina Acrílica Profesional con marco de aluminio + barra LED interior (8 ranuras)
	_add_box("CaseBase", Vector3(1.22, 0.035, 0.62), Vector3(0.0, 0.758, 0.0), felt_mat, false)
	_add_box("CaseRimFront", Vector3(1.24, 0.055, 0.024), Vector3(0.0, 0.78, 0.31), alu_mat, false)
	_add_box("CaseRimBack", Vector3(1.24, 0.135, 0.024), Vector3(0.0, 0.825, -0.31), alu_mat, false)
	_add_box("CaseLedStrip", Vector3(1.16, 0.012, 0.012), Vector3(0.0, 0.885, -0.292), led_mat, false)
	_add_box("CaseRimLeft", Vector3(0.024, 0.095, 0.64), Vector3(-0.61, 0.80, 0.0), alu_mat, false)
	_add_box("CaseRimRight", Vector3(0.024, 0.095, 0.64), Vector3(0.61, 0.80, 0.0), alu_mat, false)

	var glass_lid: MeshInstance3D = _add_box("CaseGlassLid", Vector3(1.20, 0.006, 0.60), Vector3(0.0, 0.915, 0.0), glass_mat, false)
	glass_lid.rotation = Vector3(0.09, 0.0, 0.0)

	# Resaltador dorado 3D bajo el slab que está negociando el visitante
	_highlight_marker = _add_box("TargetHighlightPad", Vector3(0.118, 0.168, 0.008), Vector3(0.0, 0.82, 0.0), hl_gold_mat, false)
	_highlight_marker.visible = false

	# Luces cálidas de expo sobre la vitrina + relleno LED interior
	var key_light: OmniLight3D = OmniLight3D.new()
	key_light.name = "ExpoKeyLight"
	key_light.position = Vector3(0.15, 2.35, 0.45)
	key_light.light_color = Color(1.0, 0.95, 0.88, 1.0)
	key_light.light_energy = 2.6
	key_light.omni_range = 6.5
	add_child(key_light)

	var case_fill: OmniLight3D = OmniLight3D.new()
	case_fill.name = "CaseLedFillLight"
	case_fill.position = Vector3(0.0, 1.02, -0.05)
	case_fill.light_color = Color(1.0, 0.98, 0.92, 1.0)
	case_fill.light_energy = 0.85
	case_fill.omni_range = 1.8
	add_child(case_fill)

	var accent_light: OmniLight3D = OmniLight3D.new()
	accent_light.name = "ExpoAccentLight"
	accent_light.position = Vector3(-0.85, 1.55, -0.65)
	accent_light.light_color = Color(0.65, 0.82, 1.0, 1.0)
	accent_light.light_energy = 1.15
	accent_light.omni_range = 4.8
	add_child(accent_light)

	_showcase_root = Node3D.new()
	_showcase_root.name = "ShowcaseCards"
	add_child(_showcase_root)

	_neighbor_showcase_root = Node3D.new()
	_neighbor_showcase_root.name = "NeighborShowcaseCards"
	add_child(_neighbor_showcase_root)

	_camera_anchor = Marker3D.new()
	_camera_anchor.name = "BoothCameraAnchor"
	_camera_anchor.position = Vector3(0.0, 1.46, 0.96)
	_camera_anchor.rotation = Vector3(-0.56, 0.0, 0.0)
	add_child(_camera_anchor)


func _add_box(node_name: String, sz: Vector3, pos: Vector3, mat: Material, cast_sh: bool) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	if not cast_sh:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _get_mat(key: String, col: Color, rough: float, metal: float) -> StandardMaterial3D:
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


func _get_emissive_mat(key: String, col: Color, emis: Color, energy: float) -> StandardMaterial3D:
	if _mats.has(key):
		var ex: Variant = _mats[key]
		if ex is StandardMaterial3D:
			return ex
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = emis
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


func _get_glass_mat() -> StandardMaterial3D:
	var key: String = "expo_glass"
	if _mats.has(key):
		var ex: Variant = _mats[key]
		if ex is StandardMaterial3D:
			return ex
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.92, 0.97, 1.0, 0.05)
	m.roughness = 0.05
	m.metallic = 0.04
	m.render_priority = 6
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mats[key] = m
	return m
