class_name StudioPropsBuilder
extends Node3D
## Construye el mobiliario ligero compartido del estudio nocturno y aplica los presets gráficos activos a la escena.

static var _mats: Dictionary = {}


static func clear_caches() -> void:
	_mats.clear()


func _ready() -> void:
	_build_studio_decor()
	_apply_current_graphics()
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and not events.is_connected("settings_changed", _apply_current_graphics):
		events.connect("settings_changed", _apply_current_graphics)


func _apply_current_graphics() -> void:
	var app_settings: Node = get_node_or_null("/root/AppSettings")
	if app_settings == null or not app_settings.has_method("apply_graphics_to_scene"):
		return
	var room_root: Node = get_parent().get_parent() if get_parent() != null else null
	var world_env: WorldEnvironment = room_root.get_node_or_null("WorldEnvironment") as WorldEnvironment if room_root != null else null
	var env: Environment = world_env.environment if world_env != null else null
	var ceiling_light: Light3D = room_root.get_node_or_null("RoomCeilingLight") as Light3D if room_root != null else null
	var lamp_spot: SpotLight3D = room_root.get_node_or_null("DeskStation/DeskLamp/SpotLight3D") as SpotLight3D if room_root != null else null
	app_settings.call("apply_graphics_to_scene", get_viewport(), env, ceiling_light, lamp_spot)


func _build_studio_decor() -> void:
	if get_child_count() > 0:
		return

	_build_baseboards()
	_build_ceiling_fixture()
	_build_west_window()
	_build_east_bookshelf()
	_build_shipping_counter()
	_build_south_door()
	_build_wall_posters()
	_build_desk_chair()


func _build_baseboards() -> void:
	var trim_mat: StandardMaterial3D = _get_mat("wood_trim", Color("#3A2A1E"), 0.62, 0.0)
	_add_box("BaseboardNorth", Vector3(5.70, 0.10, 0.03), Vector3(0.0, 0.05, -1.615), trim_mat)
	_add_box("BaseboardSouth", Vector3(5.70, 0.10, 0.03), Vector3(0.0, 0.05, 3.055), trim_mat)
	_add_box("BaseboardWest", Vector3(0.03, 0.10, 4.70), Vector3(-2.835, 0.05, 0.72), trim_mat)
	_add_box("BaseboardEast", Vector3(0.03, 0.10, 4.70), Vector3(2.835, 0.05, 0.72), trim_mat)


func _build_ceiling_fixture() -> void:
	var fixture: Node3D = Node3D.new()
	fixture.name = "CeilingFixture"
	fixture.position = Vector3(0.0, 2.81, 0.35)
	add_child(fixture)

	var metal_mat: StandardMaterial3D = _get_mat("dark_metal", Color("#1F242D"), 0.38, 0.65)
	var diffuser_mat: StandardMaterial3D = _get_emissive_mat("ceiling_diffuser", Color("#FFF3DC"), Color("#FFE6BC"), 1.5)
	_add_box("FixtureFrame", Vector3(0.62, 0.045, 0.62), Vector3(0.0, 0.015, 0.0), metal_mat, fixture, false)
	_add_box("FixtureDiffuser", Vector3(0.54, 0.025, 0.54), Vector3(0.0, -0.008, 0.0), diffuser_mat, fixture, false)


func _build_west_window() -> void:
	var win: Node3D = Node3D.new()
	win.name = "NightWindow"
	win.position = Vector3(-2.83, 1.62, 0.72)
	add_child(win)

	var frame_mat: StandardMaterial3D = _get_mat("window_frame", Color("#252B36"), 0.48, 0.15)
	var night_glass_mat: StandardMaterial3D = _get_emissive_mat("night_glass", Color("#182848"), Color("#2B4C7E"), 0.85)
	var blind_mat: StandardMaterial3D = _get_mat("blind_slat", Color("#C9D1DC"), 0.72, 0.0)

	_add_box("GlassPane", Vector3(0.02, 1.24, 1.46), Vector3(-0.01, 0.0, 0.0), night_glass_mat, win, false)
	_add_box("FrameTop", Vector3(0.07, 0.06, 1.56), Vector3(0.01, 0.65, 0.0), frame_mat, win, false)
	_add_box("FrameBot", Vector3(0.11, 0.06, 1.62), Vector3(0.03, -0.65, 0.0), frame_mat, win, false)
	_add_box("FrameL", Vector3(0.07, 1.32, 0.06), Vector3(0.01, 0.0, -0.75), frame_mat, win, false)
	_add_box("FrameR", Vector3(0.07, 1.32, 0.06), Vector3(0.01, 0.0, 0.75), frame_mat, win, false)

	for i: int in range(7):
		var y_slat: float = 0.48 - float(i) * 0.10
		var slat: MeshInstance3D = _add_box("Blind_%d" % i, Vector3(0.012, 0.042, 1.42), Vector3(0.025, y_slat, 0.0), blind_mat, win, false)
		slat.rotation = Vector3(0.0, 0.0, deg_to_rad(28.0))


func _build_east_bookshelf() -> void:
	var shelf_body: StaticBody3D = StaticBody3D.new()
	shelf_body.name = "CollectorBookshelf"
	shelf_body.position = Vector3(2.56, 0.0, 0.28)
	shelf_body.collision_layer = 1
	shelf_body.collision_mask = 0
	add_child(shelf_body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var col_box: BoxShape3D = BoxShape3D.new()
	col_box.size = Vector3(0.42, 1.96, 1.38)
	col.shape = col_box
	col.position = Vector3(0.0, 0.98, 0.0)
	shelf_body.add_child(col)

	var wood_mat: StandardMaterial3D = _get_mat("shelf_oak", Color("#4A3423"), 0.56, 0.0)
	var back_mat: StandardMaterial3D = _get_mat("shelf_back", Color("#322319"), 0.72, 0.0)

	_add_box("BackPanel", Vector3(0.025, 1.94, 1.34), Vector3(0.19, 0.97, 0.0), back_mat, shelf_body)
	_add_box("SideNorth", Vector3(0.38, 1.96, 0.04), Vector3(0.0, 0.98, -0.66), wood_mat, shelf_body)
	_add_box("SideSouth", Vector3(0.38, 1.96, 0.04), Vector3(0.0, 0.98, 0.66), wood_mat, shelf_body)

	var shelf_heights: Array[float] = [0.06, 0.46, 0.88, 1.30, 1.72, 1.94]
	for idx: int in range(shelf_heights.size()):
		_add_box("Plank_%d" % idx, Vector3(0.38, 0.035, 1.32), Vector3(0.0, shelf_heights[idx], 0.0), wood_mat, shelf_body)

	# Carpetas TCG (Binders) en repisas intermedias
	var binder_colors: Array[Color] = [
		Color("#B91C1C"),
		Color("#1D4ED8"),
		Color("#047857"),
		Color("#B45309"),
		Color("#6D28D9"),
		Color("#334155"),
	]
	for b_i: int in range(6):
		var b_mat: StandardMaterial3D = _get_mat("binder_%d" % b_i, binder_colors[b_i], 0.52, 0.05)
		var z_off: float = -0.52 + float(b_i) * 0.082
		_add_box("BinderA_%d" % b_i, Vector3(0.26, 0.32, 0.062), Vector3(-0.02, 1.06, z_off), b_mat, shelf_body)
		_add_box("BinderB_%d" % b_i, Vector3(0.26, 0.32, 0.062), Vector3(-0.02, 1.48, 0.08 + float(b_i) * 0.082), b_mat, shelf_body)

	# Cajas selladas Aetherkin en repisa inferior y media
	var box_indigo: StandardMaterial3D = _get_mat("sealed_indigo", Color("#252B69"), 0.42, 0.15)
	var box_gold: StandardMaterial3D = _get_mat("sealed_gold", Color("#D4A34A"), 0.34, 0.55)
	for s_i: int in range(3):
		var zs: float = -0.38 + float(s_i) * 0.36
		_add_box("BoosterDisplay_%d" % s_i, Vector3(0.24, 0.18, 0.26), Vector3(-0.02, 0.57, zs), box_indigo, shelf_body)
		_add_box("BoosterTrim_%d" % s_i, Vector3(0.244, 0.028, 0.264), Vector3(-0.02, 0.60, zs), box_gold, shelf_body)


func _build_shipping_counter() -> void:
	var counter: StaticBody3D = StaticBody3D.new()
	counter.name = "ShippingCounter"
	counter.position = Vector3(1.88, 0.0, 2.52)
	counter.collision_layer = 1
	counter.collision_mask = 0
	add_child(counter)

	var col: CollisionShape3D = CollisionShape3D.new()
	var col_box: BoxShape3D = BoxShape3D.new()
	col_box.size = Vector3(1.18, 0.80, 0.58)
	col.shape = col_box
	col.position = Vector3(0.0, 0.40, 0.0)
	counter.add_child(col)

	var wood_mat: StandardMaterial3D = _get_mat("shelf_oak", Color("#4A3423"), 0.56, 0.0)
	var metal_mat: StandardMaterial3D = _get_mat("dark_metal", Color("#1F242D"), 0.38, 0.65)
	var cardboard_mat: StandardMaterial3D = _get_mat("cardboard", Color("#A67C52"), 0.86, 0.0)
	var mailer_mat: StandardMaterial3D = _get_mat("bubble_mailer", Color("#E8DFC5"), 0.78, 0.0)

	_add_box("CounterTop", Vector3(1.16, 0.05, 0.56), Vector3(0.0, 0.75, 0.0), wood_mat, counter)
	_add_box("CounterShelf", Vector3(1.08, 0.035, 0.48), Vector3(0.0, 0.22, 0.0), wood_mat, counter)
	for lx: float in [-0.52, 0.52]:
		for lz: float in [-0.23, 0.23]:
			_add_box("Leg_%d_%d" % [int(lx * 10), int(lz * 10)], Vector3(0.045, 0.73, 0.045), Vector3(lx, 0.365, lz), metal_mat, counter)

	# Cajas de envío CGS y sobres acolchados
	_add_box("ShippingBox1", Vector3(0.32, 0.22, 0.26), Vector3(-0.26, 0.885, -0.04), cardboard_mat, counter)
	_add_box("ShippingBox2", Vector3(0.28, 0.16, 0.22), Vector3(-0.24, 1.075, -0.02), cardboard_mat, counter)
	_add_box("MailerStack", Vector3(0.24, 0.09, 0.30), Vector3(0.26, 0.82, 0.02), mailer_mat, counter)


func _build_south_door() -> void:
	var door: Node3D = Node3D.new()
	door.name = "StudioDoor"
	door.position = Vector3(-1.45, 0.0, 3.04)
	add_child(door)

	var frame_mat: StandardMaterial3D = _get_mat("wood_trim", Color("#3A2A1E"), 0.62, 0.0)
	var slab_mat: StandardMaterial3D = _get_mat("door_slab", Color("#5B402B"), 0.58, 0.0)
	var brass_mat: StandardMaterial3D = _get_mat("brass", Color("#C9A24D"), 0.30, 0.78)

	_add_box("DoorSlab", Vector3(0.92, 2.10, 0.05), Vector3(0.0, 1.05, 0.0), slab_mat, door, false)
	_add_box("FrameLeft", Vector3(0.06, 2.16, 0.08), Vector3(-0.49, 1.08, -0.01), frame_mat, door, false)
	_add_box("FrameRight", Vector3(0.06, 2.16, 0.08), Vector3(0.49, 1.08, -0.01), frame_mat, door, false)
	_add_box("FrameTop", Vector3(1.04, 0.07, 0.08), Vector3(0.0, 2.14, -0.01), frame_mat, door, false)
	_add_box("HandlePlate", Vector3(0.04, 0.14, 0.015), Vector3(0.36, 1.00, -0.032), brass_mat, door, false)
	_add_box("HandleLever", Vector3(0.11, 0.022, 0.055), Vector3(0.32, 1.00, -0.058), brass_mat, door, false)


func _build_wall_posters() -> void:
	var frame_mat: StandardMaterial3D = _get_mat("poster_frame", Color("#161922"), 0.42, 0.10)
	var poster_gold: StandardMaterial3D = _get_mat("poster_gold", Color("#3A3566"), 0.55, 0.05)
	var poster_crimson: StandardMaterial3D = _get_mat("poster_crimson", Color("#5B2333"), 0.55, 0.05)
	var accent_mat: StandardMaterial3D = _get_mat("sealed_gold", Color("#D4A34A"), 0.34, 0.55)

	# Póster en pared Norte a la derecha del escritorio
	var p1: Node3D = Node3D.new()
	p1.name = "PosterNorth"
	p1.position = Vector3(1.52, 1.62, -1.61)
	add_child(p1)
	_add_box("Frame", Vector3(0.68, 0.92, 0.03), Vector3.ZERO, frame_mat, p1, false)
	_add_box("Art", Vector3(0.60, 0.84, 0.012), Vector3(0.0, 0.0, 0.016), poster_gold, p1, false)
	_add_box("Emblem", Vector3(0.24, 0.32, 0.008), Vector3(0.0, 0.04, 0.024), accent_mat, p1, false)

	# Póster en pared Sur (visible al girar 180°)
	var p2: Node3D = Node3D.new()
	p2.name = "PosterSouth"
	p2.position = Vector3(0.25, 1.60, 3.04)
	add_child(p2)
	_add_box("Frame", Vector3(0.76, 0.98, 0.03), Vector3.ZERO, frame_mat, p2, false)
	_add_box("Art", Vector3(0.68, 0.90, 0.012), Vector3(0.0, 0.0, -0.016), poster_crimson, p2, false)
	_add_box("Emblem", Vector3(0.26, 0.36, 0.008), Vector3(0.0, 0.02, -0.024), accent_mat, p2, false)


func _build_desk_chair() -> void:
	var chair: StaticBody3D = StaticBody3D.new()
	chair.name = "DeskChair"
	chair.position = Vector3(1.06, 0.0, 0.16)
	chair.rotation = Vector3(0.0, deg_to_rad(-34.0), 0.0)
	chair.collision_layer = 1
	chair.collision_mask = 0
	add_child(chair)

	var col: CollisionShape3D = CollisionShape3D.new()
	var cyl_col: CylinderShape3D = CylinderShape3D.new()
	cyl_col.radius = 0.29
	cyl_col.height = 0.96
	col.shape = cyl_col
	col.position = Vector3(0.0, 0.48, 0.0)
	chair.add_child(col)

	var metal_mat: StandardMaterial3D = _get_mat("dark_metal", Color("#1F242D"), 0.38, 0.65)
	var cushion_mat: StandardMaterial3D = _get_mat("chair_leather", Color("#252E3D"), 0.68, 0.05)

	# Base y pistón
	_add_box("BaseCrossA", Vector3(0.54, 0.04, 0.05), Vector3(0.0, 0.05, 0.0), metal_mat, chair)
	_add_box("BaseCrossB", Vector3(0.05, 0.04, 0.54), Vector3(0.0, 0.05, 0.0), metal_mat, chair)
	_add_box("Stem", Vector3(0.055, 0.38, 0.055), Vector3(0.0, 0.25, 0.0), metal_mat, chair)

	# Asiento, respaldo y descansabrazos
	_add_box("Seat", Vector3(0.48, 0.075, 0.46), Vector3(0.0, 0.46, 0.0), cushion_mat, chair)
	_add_box("Backrest", Vector3(0.46, 0.54, 0.07), Vector3(0.0, 0.76, 0.21), cushion_mat, chair)
	_add_box("ArmL", Vector3(0.05, 0.035, 0.30), Vector3(-0.25, 0.64, 0.02), metal_mat, chair)
	_add_box("ArmR", Vector3(0.05, 0.035, 0.30), Vector3(0.25, 0.64, 0.02), metal_mat, chair)
	_add_box("ArmPostL", Vector3(0.035, 0.18, 0.035), Vector3(-0.25, 0.55, 0.06), metal_mat, chair)
	_add_box("ArmPostR", Vector3(0.035, 0.18, 0.035), Vector3(0.25, 0.55, 0.06), metal_mat, chair)


func _add_box(
	node_name: String,
	size_vec: Vector3,
	pos: Vector3,
	mat: Material,
	parent_node: Node = null,
	cast_shadows: bool = true
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size_vec
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var target_parent: Node = parent_node if parent_node != null else self
	target_parent.add_child(mi)
	return mi


func _get_mat(key: String, col: Color, rough: float, metal: float) -> StandardMaterial3D:
	if _mats.has(key):
		var existing: Variant = _mats[key]
		if existing is StandardMaterial3D:
			return existing
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	_mats[key] = m
	return m


func _get_emissive_mat(key: String, col: Color, emis: Color, emis_energy: float) -> StandardMaterial3D:
	if _mats.has(key):
		var existing: Variant = _mats[key]
		if existing is StandardMaterial3D:
			return existing
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = emis
	m.emission_energy_multiplier = emis_energy
	_mats[key] = m
	return m
