class_name StudioPropsBuilder
extends Node3D
## Construye el mobiliario ligero compartido del estudio nocturno y aplica los presets gráficos activos a la escena.

static var _mats: Dictionary = {}
static var _box_meshes: Dictionary = {}

var _upgrade_prop_nodes: Dictionary = {}
var _sleeve_stack: MeshInstance3D = null
var _toploader_stack: MeshInstance3D = null
var _laptop_status_label: Label3D = null
var _laptop_led_mesh: MeshInstance3D = null
var _door_schedule_label: Label3D = null
var _door_plaque_mesh: MeshInstance3D = null
var _uv_scanner_col_shape: CollisionShape3D = null
var _wall_grail_light: OmniLight3D = null


static func clear_caches() -> void:
	_mats.clear()
	_box_meshes.clear()


func _ready() -> void:
	_build_studio_decor()
	_apply_current_graphics()
	sync_upgrade_props()
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		if not events.is_connected("settings_changed", _apply_current_graphics):
			events.connect("settings_changed", _apply_current_graphics)
		if events.has_signal("career_state_changed") and not events.is_connected("career_state_changed", sync_upgrade_props):
			events.connect("career_state_changed", sync_upgrade_props)


func _exit_tree() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		if events.is_connected("settings_changed", _apply_current_graphics):
			events.disconnect("settings_changed", _apply_current_graphics)
		if events.has_signal("career_state_changed") and events.is_connected("career_state_changed", sync_upgrade_props):
			events.disconnect("career_state_changed", sync_upgrade_props)


func _apply_current_graphics() -> void:
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings == null:
		return
	var room_root: Node = get_parent().get_parent() if get_parent() != null else null
	var world_env: WorldEnvironment = room_root.get_node_or_null("WorldEnvironment") as WorldEnvironment if room_root != null else null
	var env: Environment = world_env.environment if world_env != null else null
	var ceiling_light: Light3D = room_root.get_node_or_null("RoomCeilingLight") as Light3D if room_root != null else null
	var lamp_spot: SpotLight3D = room_root.get_node_or_null("DeskStation/DeskLamp/SpotLight3D") as SpotLight3D if room_root != null else null
	app_settings.apply_graphics_to_scene(get_viewport(), env, ceiling_light, lamp_spot)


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
	_build_desk_laptop()
	_build_desk_collector_accessories()
	_build_upgrade_props()
	_build_convention_booth()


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

	# Horizonte urbano nocturno detrás del cristal
	var bldg_mat: StandardMaterial3D = _get_mat("skyline_bldg", Color("#0B1120"), 0.90, 0.0)
	var win_warm_mat: StandardMaterial3D = _get_emissive_mat("skyline_warm", Color("#FDE68A"), Color("#F59E0B"), 1.6)
	var win_cyan_mat: StandardMaterial3D = _get_emissive_mat("skyline_cyan", Color("#BAE6FD"), Color("#38BDF8"), 1.35)
	var skyline_specs: Array[Dictionary] = [
		{"z": -0.52, "w": 0.24, "h": 0.56},
		{"z": -0.24, "w": 0.28, "h": 0.78},
		{"z": 0.08, "w": 0.22, "h": 0.48},
		{"z": 0.34, "w": 0.26, "h": 0.84},
		{"z": 0.58, "w": 0.20, "h": 0.42},
	]
	for bi: int in range(skyline_specs.size()):
		var bsp: Dictionary = skyline_specs[bi]
		var bh: float = float(bsp["h"])
		var bz: float = float(bsp["z"])
		var bw: float = float(bsp["w"])
		_add_box("SkyBldg_%d" % bi, Vector3(0.012, bh, bw), Vector3(0.002, -0.62 + bh * 0.5, bz), bldg_mat, win, false)
		for row_w: int in range(3):
			var wy: float = -0.50 + float(row_w) * 0.14
			if wy < -0.62 + bh - 0.08:
				var wm: StandardMaterial3D = win_warm_mat if (bi + row_w) % 2 == 0 else win_cyan_mat
				_add_box("SkyLit_%d_%d" % [bi, row_w], Vector3(0.004, 0.028, 0.036), Vector3(0.010, wy, bz - 0.03 + float(row_w % 2) * 0.06), wm, win, false)

	_add_box("FrameTop", Vector3(0.07, 0.06, 1.56), Vector3(0.01, 0.65, 0.0), frame_mat, win, false)
	_add_box("FrameBot", Vector3(0.11, 0.06, 1.62), Vector3(0.03, -0.65, 0.0), frame_mat, win, false)
	_add_box("FrameL", Vector3(0.07, 1.32, 0.06), Vector3(0.01, 0.0, -0.75), frame_mat, win, false)
	_add_box("FrameR", Vector3(0.07, 1.32, 0.06), Vector3(0.01, 0.0, 0.75), frame_mat, win, false)

	for i: int in range(7):
		var y_slat: float = 0.48 - float(i) * 0.10
		var slat: MeshInstance3D = _add_box("Blind_%d" % i, Vector3(0.012, 0.042, 1.42), Vector3(0.025, y_slat, 0.0), blind_mat, win, false)
		slat.rotation = Vector3(0.0, 0.0, deg_to_rad(28.0))


func _build_east_bookshelf() -> void:
	var shelf_body: CollectorBookshelf = CollectorBookshelf.new()
	shelf_body.name = "CollectorBookshelf"
	shelf_body.position = Vector3(2.56, 0.0, 0.28)
	shelf_body.collision_layer = 3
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

	# Cajas selladas Dekimon en repisa inferior y media
	var box_indigo: StandardMaterial3D = _get_mat("sealed_indigo", Color("#252B69"), 0.42, 0.15)
	var box_gold: StandardMaterial3D = _get_mat("sealed_gold", Color("#D4A34A"), 0.34, 0.55)
	for s_i: int in range(3):
		var zs: float = -0.38 + float(s_i) * 0.36
		_add_box("BoosterDisplay_%d" % s_i, Vector3(0.24, 0.18, 0.26), Vector3(-0.02, 0.57, zs), box_indigo, shelf_body)
		_add_box("BoosterTrim_%d" % s_i, Vector3(0.244, 0.028, 0.264), Vector3(-0.02, 0.60, zs), box_gold, shelf_body)


func _build_shipping_counter() -> void:
	var counter: ShippingCounter = ShippingCounter.new()
	counter.name = "ShippingCounter"
	counter.position = Vector3(1.88, 0.0, 2.52)
	counter.collision_layer = 3
	counter.collision_mask = 0
	add_child(counter)

	var col: CollisionShape3D = CollisionShape3D.new()
	var col_box: BoxShape3D = BoxShape3D.new()
	col_box.size = Vector3(1.18, 0.92, 0.58)
	col.shape = col_box
	col.position = Vector3(0.0, 0.46, 0.0)
	counter.add_child(col)

	var wood_mat: StandardMaterial3D = _get_mat("shelf_oak", Color("#4A3423"), 0.56, 0.0)
	var metal_mat: StandardMaterial3D = _get_mat("dark_metal", Color("#1F242D"), 0.38, 0.65)
	var cardboard_mat: StandardMaterial3D = _get_mat("cardboard", Color("#A67C52"), 0.86, 0.0)
	var mailer_mat: StandardMaterial3D = _get_mat("bubble_mailer", Color("#E8DFC5"), 0.78, 0.0)
	var gold_tape_mat: StandardMaterial3D = _get_mat("sealed_gold", Color("#D4A34A"), 0.34, 0.55)

	_add_box("CounterTop", Vector3(1.16, 0.05, 0.56), Vector3(0.0, 0.75, 0.0), wood_mat, counter)
	_add_box("CounterShelf", Vector3(1.08, 0.035, 0.48), Vector3(0.0, 0.22, 0.0), wood_mat, counter)
	for lx: float in [-0.52, 0.52]:
		for lz: float in [-0.23, 0.23]:
			_add_box("Leg_%d_%d" % [int(lx * 10), int(lz * 10)], Vector3(0.045, 0.73, 0.045), Vector3(lx, 0.365, lz), metal_mat, counter)

	# Cajas de envío y sobres acolchados
	_add_box("ShippingBox1", Vector3(0.32, 0.22, 0.26), Vector3(-0.29, 0.885, 0.04), cardboard_mat, counter)
	_add_box("ShippingBox2", Vector3(0.28, 0.16, 0.22), Vector3(-0.27, 1.075, 0.05), cardboard_mat, counter)
	_add_box("MailerStack", Vector3(0.24, 0.09, 0.30), Vector3(0.30, 0.82, 0.03), mailer_mat, counter)

	# Paquete físico de retorno de Slabs: 1-3 cajas blancas de seguridad con sello dorado + etiqueta
	var slab_box_mat: StandardMaterial3D = _get_mat("return_slab_box", Color("#F4F5F7"), 0.42, 0.05)
	var return_parcel: Node3D = Node3D.new()
	return_parcel.name = "ReturnParcelBox"
	return_parcel.position = Vector3(0.06, 0.775, -0.05)
	return_parcel.visible = false
	counter.add_child(return_parcel)
	for bi: int in range(3):
		var box_grp: Node3D = Node3D.new()
		box_grp.name = "SecuritySlabBox_%d" % bi
		box_grp.position = Vector3(float(bi % 2) * 0.012 - 0.006, 0.034 + float(bi) * 0.068, float(bi) * 0.006)
		box_grp.rotation = Vector3(0.0, deg_to_rad(float(bi - 1) * 4.5), 0.0)
		box_grp.visible = (bi == 0)
		return_parcel.add_child(box_grp)
		_add_box("SlabBoxBody", Vector3(0.24, 0.064, 0.19), Vector3.ZERO, slab_box_mat, box_grp)
		_add_box("SlabBoxGoldSeal", Vector3(0.244, 0.014, 0.036), Vector3(0.0, 0.028, 0.0), gold_tape_mat, box_grp, false)

	var ready_lbl: Label3D = Label3D.new()
	ready_lbl.name = "ParcelReadyLabel"
	ready_lbl.text = "SLABS LISTOS ×1"
	ready_lbl.font_size = 24
	ready_lbl.pixel_size = 0.0014
	ready_lbl.modulate = Color("#FDE68A")
	ready_lbl.outline_size = 6
	ready_lbl.outline_modulate = Color("#1E1B18")
	ready_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ready_lbl.position = Vector3(0.0, 0.34, 0.0)
	ready_lbl.visible = false
	return_parcel.add_child(ready_lbl)

	var transit_lbl: Label3D = Label3D.new()
	transit_lbl.name = "OutgoingTransitLabel"
	transit_lbl.text = "EN TRÁNSITO (1)"
	transit_lbl.font_size = 20
	transit_lbl.pixel_size = 0.0013
	transit_lbl.modulate = Color("#7DD3FC")
	transit_lbl.outline_size = 5
	transit_lbl.outline_modulate = Color("#0F172A")
	transit_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	transit_lbl.position = Vector3(0.26, 0.96, 0.02)
	transit_lbl.visible = false
	counter.add_child(transit_lbl)
	counter.sync_parcel_visuals()

	# Aplique de pared cálido (sin sombras) iluminando la zona de envíos y paquetes
	var sconce_mat: StandardMaterial3D = _get_emissive_mat("shipping_sconce_glow", Color("#FFF3DC"), Color("#FDE68A"), 1.65)
	_add_box("ShippingSconceBody", Vector3(0.28, 0.045, 0.07), Vector3(1.88, 1.88, 3.01), metal_mat, self, false)
	_add_box("ShippingSconceBulb", Vector3(0.22, 0.018, 0.045), Vector3(1.88, 1.855, 3.00), sconce_mat, self, false)
	var ship_light: OmniLight3D = OmniLight3D.new()
	ship_light.name = "ShippingCornerLight"
	ship_light.position = Vector3(1.88, 1.78, 2.52)
	ship_light.light_color = Color(1.0, 0.90, 0.74, 1.0)
	ship_light.light_energy = 0.78
	ship_light.omni_range = 3.2
	ship_light.shadow_enabled = false
	add_child(ship_light)


func _build_south_door() -> void:
	var door: StudioDoor = StudioDoor.new()
	door.name = "StudioDoor"
	door.position = Vector3(-1.45, 0.0, 3.04)
	door.collision_layer = 3
	door.collision_mask = 0
	add_child(door)

	var col: CollisionShape3D = CollisionShape3D.new()
	var col_box: BoxShape3D = BoxShape3D.new()
	col_box.size = Vector3(0.96, 2.12, 0.12)
	col.shape = col_box
	col.position = Vector3(0.0, 1.06, 0.0)
	door.add_child(col)

	var frame_mat: StandardMaterial3D = _get_mat("wood_trim", Color("#3A2A1E"), 0.62, 0.0)
	var slab_mat: StandardMaterial3D = _get_mat("door_slab", Color("#5B402B"), 0.58, 0.0)
	var brass_mat: StandardMaterial3D = _get_mat("brass", Color("#C9A24D"), 0.30, 0.78)

	_add_box("DoorSlab", Vector3(0.92, 2.10, 0.05), Vector3(0.0, 1.05, 0.0), slab_mat, door, false)
	_add_box("FrameLeft", Vector3(0.06, 2.16, 0.08), Vector3(-0.49, 1.08, -0.01), frame_mat, door, false)
	_add_box("FrameRight", Vector3(0.06, 2.16, 0.08), Vector3(0.49, 1.08, -0.01), frame_mat, door, false)
	_add_box("FrameTop", Vector3(1.04, 0.07, 0.08), Vector3(0.0, 2.14, -0.01), frame_mat, door, false)
	_add_box("HandlePlate", Vector3(0.04, 0.14, 0.015), Vector3(0.36, 1.00, -0.032), brass_mat, door, false)
	_add_box("HandleLever", Vector3(0.11, 0.022, 0.055), Vector3(0.32, 1.00, -0.058), brass_mat, door, false)

	# Placa retroiluminada de horario / Card Show en la cara interior (-Z) de la puerta
	var plaque_frame_mat: StandardMaterial3D = _get_mat("door_plaque_frame", Color("#161B26"), 0.36, 0.45)
	var plaque_weekday_mat: StandardMaterial3D = _get_emissive_mat("door_plaque_weekday", Color("#0B1324"), Color("#0284C7"), 0.45)
	_add_box("SchedulePlaqueFrame", Vector3(0.56, 0.19, 0.014), Vector3(0.0, 1.54, -0.030), plaque_frame_mat, door, false)
	_door_plaque_mesh = _add_box("SchedulePlaqueGlow", Vector3(0.52, 0.15, 0.008), Vector3(0.0, 1.54, -0.036), plaque_weekday_mat, door, false)
	_door_schedule_label = Label3D.new()
	_door_schedule_label.name = "SchedulePlaqueLabel"
	_door_schedule_label.text = "DÍA 1 · CERRAR JORNADA"
	_door_schedule_label.font_size = 22
	_door_schedule_label.pixel_size = 0.0014
	_door_schedule_label.modulate = Color("#E0F2FE")
	_door_schedule_label.outline_size = 5
	_door_schedule_label.outline_modulate = Color("#090D16")
	_door_schedule_label.position = Vector3(0.0, 1.54, -0.044)
	_door_schedule_label.rotation = Vector3(0.0, PI, 0.0)
	door.add_child(_door_schedule_label)


func _build_wall_posters() -> void:
	var frame_mat: StandardMaterial3D = _get_mat("poster_frame", Color("#161922"), 0.42, 0.10)
	var mat_board: StandardMaterial3D = _get_mat("poster_matboard", Color("#0F172A"), 0.78, 0.0)
	var poster_gold: StandardMaterial3D = _get_mat("poster_gold", Color("#1E293B"), 0.55, 0.08)
	var poster_crimson: StandardMaterial3D = _get_mat("poster_crimson", Color("#2A1624"), 0.55, 0.08)
	var pca_red: StandardMaterial3D = _get_mat("badge_pca", Color("#DC2626"), 0.35, 0.25)
	var vgs_gold: StandardMaterial3D = _get_mat("sealed_gold", Color("#D4A34A"), 0.30, 0.65)
	var cga_em: StandardMaterial3D = _get_mat("badge_cga", Color("#10B981"), 0.32, 0.35)
	var lga_cyan: StandardMaterial3D = _get_emissive_mat("badge_lga", Color("#0EA5E9"), Color("#38BDF8"), 0.85)

	# Cuadro en pared Norte: vitrina gráfica de las 4 certificadoras (PCA / VGS / CGA / LGA)
	var p1: Node3D = Node3D.new()
	p1.name = "PosterNorth"
	p1.position = Vector3(1.52, 1.62, -1.61)
	add_child(p1)
	_add_box("Frame", Vector3(0.72, 0.96, 0.03), Vector3.ZERO, frame_mat, p1, false)
	_add_box("MatBoard", Vector3(0.64, 0.88, 0.012), Vector3(0.0, 0.0, 0.014), mat_board, p1, false)
	_add_box("Art", Vector3(0.54, 0.76, 0.008), Vector3(0.0, 0.0, 0.020), poster_gold, p1, false)
	_add_box("BarPCA", Vector3(0.42, 0.08, 0.006), Vector3(0.0, 0.22, 0.026), pca_red, p1, false)
	_add_box("BarVGS", Vector3(0.42, 0.08, 0.006), Vector3(0.0, 0.07, 0.026), vgs_gold, p1, false)
	_add_box("BarCGA", Vector3(0.42, 0.08, 0.006), Vector3(0.0, -0.08, 0.026), cga_em, p1, false)
	_add_box("BarLGA", Vector3(0.42, 0.08, 0.006), Vector3(0.0, -0.23, 0.026), lga_cyan, p1, false)

	# Cuadro en pared Sur: emblema prismático enmarcado
	var p2: Node3D = Node3D.new()
	p2.name = "PosterSouth"
	p2.position = Vector3(0.25, 1.60, 3.04)
	add_child(p2)
	_add_box("Frame", Vector3(0.76, 0.98, 0.03), Vector3.ZERO, frame_mat, p2, false)
	_add_box("MatBoard", Vector3(0.68, 0.90, 0.012), Vector3(0.0, 0.0, -0.014), mat_board, p2, false)
	_add_box("Art", Vector3(0.58, 0.78, 0.008), Vector3(0.0, 0.0, -0.020), poster_crimson, p2, false)
	_add_box("EmblemOuter", Vector3(0.32, 0.44, 0.006), Vector3(0.0, 0.02, -0.026), vgs_gold, p2, false)
	_add_box("EmblemInner", Vector3(0.24, 0.36, 0.006), Vector3(0.0, 0.02, -0.030), poster_gold, p2, false)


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


func _build_desk_laptop() -> void:
	var laptop: DeskLaptop = DeskLaptop.new()
	laptop.name = "DeskLaptop"
	laptop.position = Vector3(-0.62, 0.77, -0.60)
	laptop.rotation = Vector3(0.0, deg_to_rad(24.0), 0.0)
	laptop.collision_layer = 3
	laptop.collision_mask = 0
	add_child(laptop)

	var col: CollisionShape3D = CollisionShape3D.new()
	var col_box: BoxShape3D = BoxShape3D.new()
	col_box.size = Vector3(0.30, 0.21, 0.24)
	col.shape = col_box
	col.position = Vector3(0.0, 0.10, 0.0)
	laptop.add_child(col)

	var chassis_mat: StandardMaterial3D = _get_mat("laptop_chassis", Color("#1E2430"), 0.34, 0.72)
	var keys_mat: StandardMaterial3D = _get_mat("laptop_keys", Color("#0F131B"), 0.72, 0.12)
	var screen_bg_mat: StandardMaterial3D = _get_emissive_mat("laptop_screen_bg", Color("#0B1324"), Color("#0F2948"), 0.75)
	var screen_header_mat: StandardMaterial3D = _get_emissive_mat("laptop_screen_hdr", Color("#1D4ED8"), Color("#38BDF8"), 1.35)
	var screen_card_mat: StandardMaterial3D = _get_emissive_mat("laptop_screen_card", Color("#16233B"), Color("#22D3EE"), 0.55)
	var screen_gold_mat: StandardMaterial3D = _get_emissive_mat("laptop_screen_gold", Color("#B45309"), Color("#FACC15"), 1.25)

	_add_box("LaptopBase", Vector3(0.28, 0.014, 0.19), Vector3(0.0, 0.007, 0.02), chassis_mat, laptop, false)
	_add_box("LaptopKeys", Vector3(0.24, 0.004, 0.11), Vector3(0.0, 0.015, 0.01), keys_mat, laptop, false)
	var lid: Node3D = Node3D.new()
	lid.name = "LaptopLid"
	lid.position = Vector3(0.0, 0.014, -0.075)
	lid.rotation = Vector3(deg_to_rad(-18.0), 0.0, 0.0)
	laptop.add_child(lid)
	_add_box("ScreenFrame", Vector3(0.28, 0.18, 0.010), Vector3(0.0, 0.09, 0.0), chassis_mat, lid, false)
	_add_box("ScreenGlow", Vector3(0.255, 0.155, 0.003), Vector3(0.0, 0.09, 0.0055), screen_bg_mat, lid, false)
	_add_box("ScreenHeaderBar", Vector3(0.242, 0.022, 0.002), Vector3(0.0, 0.150, 0.0072), screen_header_mat, lid, false)
	_add_box("ScreenWidgetL", Vector3(0.110, 0.088, 0.002), Vector3(-0.062, 0.084, 0.0072), screen_card_mat, lid, false)
	_add_box("ScreenWidgetR", Vector3(0.110, 0.088, 0.002), Vector3(0.062, 0.084, 0.0072), screen_card_mat, lid, false)
	_add_box("ScreenGoldTicker", Vector3(0.242, 0.012, 0.002), Vector3(0.0, 0.024, 0.0072), screen_gold_mat, lid, false)

	var led_idle_mat: StandardMaterial3D = _get_emissive_mat("laptop_led_idle", Color("#38BDF8"), Color("#38BDF8"), 1.6)
	_laptop_led_mesh = _add_box("LaptopStatusLed", Vector3(0.242, 0.006, 0.003), Vector3(0.0, 0.168, 0.0074), led_idle_mat, lid, false)
	_laptop_status_label = Label3D.new()
	_laptop_status_label.name = "LaptopStatusLabel"
	_laptop_status_label.text = "MERCADO EN LÍNEA"
	_laptop_status_label.font_size = 18
	_laptop_status_label.pixel_size = 0.0011
	_laptop_status_label.modulate = Color("#BAE6FD")
	_laptop_status_label.outline_size = 4
	_laptop_status_label.outline_modulate = Color("#081020")
	_laptop_status_label.position = Vector3(0.0, 0.150, 0.010)
	lid.add_child(_laptop_status_label)


func _build_desk_collector_accessories() -> void:
	var acc_root: Node3D = Node3D.new()
	acc_root.name = "DeskCollectorAccessories"
	add_child(acc_root)

	var acrylic_mat: StandardMaterial3D = _get_mat("acc_acrylic", Color("#CBD5E1"), 0.14, 0.12)
	var sleeve_pack_mat: StandardMaterial3D = _get_mat("acc_sleeves", Color("#E2E8F0"), 0.25, 0.08)
	var toploader_pack_mat: StandardMaterial3D = _get_mat("acc_toploaders", Color("#93C5FD"), 0.18, 0.18)
	var brass_mat: StandardMaterial3D = _get_mat("brass", Color("#C9A24D"), 0.30, 0.78)
	var lens_mat: StandardMaterial3D = _get_mat("loupe_lens", Color("#BAE6FD"), 0.06, 0.25)
	var mug_mat: StandardMaterial3D = _get_mat("collector_mug", Color("#1E293B"), 0.36, 0.05)
	var cork_mat: StandardMaterial3D = _get_mat("coaster_cork", Color("#8C6239"), 0.90, 0.0)
	var coffee_mat: StandardMaterial3D = _get_mat("coffee_top", Color("#2C1810"), 0.15, 0.05)

	# Organizador de Sleeves y Toploaders detrás del dispensador
	var caddy: Node3D = Node3D.new()
	caddy.name = "SupplyCaddy"
	caddy.position = Vector3(0.60, 0.77, -1.14)
	caddy.rotation = Vector3(0.0, deg_to_rad(-12.0), 0.0)
	acc_root.add_child(caddy)
	_add_box("CaddyBase", Vector3(0.20, 0.012, 0.11), Vector3(0.0, 0.006, 0.0), acrylic_mat, caddy, false)
	_add_box("CaddyBack", Vector3(0.20, 0.085, 0.008), Vector3(0.0, 0.045, -0.051), acrylic_mat, caddy, false)
	_sleeve_stack = _add_box("SleeveStack", Vector3(0.072, 0.092, 0.028), Vector3(-0.045, 0.058, 0.0), sleeve_pack_mat, caddy, false)
	_toploader_stack = _add_box("ToploaderStack", Vector3(0.080, 0.104, 0.036), Vector3(0.045, 0.064, 0.0), toploader_pack_mat, caddy, false)

	# Lupa de tasación 10x de latón descansando junto al tapete
	var loupe: Node3D = Node3D.new()
	loupe.name = "JewelerLoupeProp"
	loupe.position = Vector3(-0.46, 0.77, -0.84)
	loupe.rotation = Vector3(0.0, deg_to_rad(32.0), 0.0)
	acc_root.add_child(loupe)
	var ring_m: MeshInstance3D = MeshInstance3D.new()
	ring_m.name = "LoupeBezel"
	var ring_c: CylinderMesh = CylinderMesh.new()
	ring_c.top_radius = 0.022
	ring_c.bottom_radius = 0.022
	ring_c.height = 0.018
	ring_c.material = brass_mat
	ring_m.mesh = ring_c
	ring_m.position = Vector3(0.0, 0.009, 0.0)
	ring_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	loupe.add_child(ring_m)

	var lens_m: MeshInstance3D = MeshInstance3D.new()
	lens_m.name = "LoupeGlass"
	var lens_c: CylinderMesh = CylinderMesh.new()
	lens_c.top_radius = 0.017
	lens_c.bottom_radius = 0.017
	lens_c.height = 0.020
	lens_c.material = lens_mat
	lens_m.mesh = lens_c
	lens_m.position = Vector3(0.0, 0.009, 0.0)
	lens_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	loupe.add_child(lens_m)
	_add_box("LoupeSwingCover", Vector3(0.046, 0.014, 0.030), Vector3(0.028, 0.008, 0.012), brass_mat, loupe, false)

	# Posavasos de corcho + taza nocturna en esquina derecha frontal
	var mug_root: Node3D = Node3D.new()
	mug_root.name = "CollectorMug"
	mug_root.position = Vector3(0.78, 0.77, -0.56)
	acc_root.add_child(mug_root)
	var coaster: MeshInstance3D = MeshInstance3D.new()
	var coaster_c: CylinderMesh = CylinderMesh.new()
	coaster_c.top_radius = 0.048
	coaster_c.bottom_radius = 0.048
	coaster_c.height = 0.006
	coaster_c.material = cork_mat
	coaster.mesh = coaster_c
	coaster.position = Vector3(0.0, 0.003, 0.0)
	coaster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mug_root.add_child(coaster)

	var cup: MeshInstance3D = MeshInstance3D.new()
	var cup_c: CylinderMesh = CylinderMesh.new()
	cup_c.top_radius = 0.038
	cup_c.bottom_radius = 0.034
	cup_c.height = 0.092
	cup_c.material = mug_mat
	cup.mesh = cup_c
	cup.position = Vector3(0.0, 0.052, 0.0)
	cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mug_root.add_child(cup)

	var coffee: MeshInstance3D = MeshInstance3D.new()
	var coffee_c: CylinderMesh = CylinderMesh.new()
	coffee_c.top_radius = 0.033
	coffee_c.bottom_radius = 0.033
	coffee_c.height = 0.004
	coffee_c.material = coffee_mat
	coffee.mesh = coffee_c
	coffee.position = Vector3(0.0, 0.095, 0.0)
	coffee.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mug_root.add_child(coffee)
	_add_box("MugHandle", Vector3(0.022, 0.052, 0.012), Vector3(0.044, 0.054, 0.0), mug_mat, mug_root, false)


func _build_upgrade_props() -> void:
	var cloth_mat: StandardMaterial3D = _get_mat("upg_microfiber", Color("#0EA5E9"), 0.90, 0.0)
	var cloth_trim_mat: StandardMaterial3D = _get_mat("upg_microfiber_trim", Color("#38BDF8"), 0.86, 0.0)
	var spray_mat: StandardMaterial3D = _get_mat("upg_spray", Color("#E2E8F0"), 0.18, 0.12)
	var metal_mat: StandardMaterial3D = _get_mat("dark_metal", Color("#1F242D"), 0.38, 0.65)
	var brass_mat: StandardMaterial3D = _get_mat("brass", Color("#C9A24D"), 0.30, 0.78)
	var uv_glow_mat: StandardMaterial3D = _get_emissive_mat("upg_uv_glow", Color("#A855F7"), Color("#8B5CF6"), 2.4)
	var cracker_red_mat: StandardMaterial3D = _get_mat("upg_cracker_grip", Color("#B91C1C"), 0.52, 0.10)
	var case_wood_mat: StandardMaterial3D = _get_mat("upg_case_wood", Color("#1E1B24"), 0.44, 0.12)
	var case_led_mat: StandardMaterial3D = _get_emissive_mat("upg_case_led", Color("#FFFBEB"), Color("#FDE68A"), 2.2)
	var grail_gold_mat: StandardMaterial3D = _get_emissive_mat("upg_grail_slab", Color("#F59E0B"), Color("#FACC15"), 1.05)

	# 1. Paño de Microfibra Pro + spray limpiador junto al tapete
	var micro_grp: Node3D = Node3D.new()
	micro_grp.name = "UpgradeProp_MicrofiberKit"
	micro_grp.position = Vector3(-0.35, 0.77, -0.64)
	micro_grp.rotation = Vector3(0.0, deg_to_rad(14.0), 0.0)
	micro_grp.visible = false
	add_child(micro_grp)
	_add_box("MicrofiberFoldA", Vector3(0.11, 0.008, 0.11), Vector3(0.0, 0.004, 0.0), cloth_mat, micro_grp, false)
	_add_box("MicrofiberFoldB", Vector3(0.10, 0.006, 0.095), Vector3(0.004, 0.011, -0.003), cloth_trim_mat, micro_grp, false)
	var spray_m: MeshInstance3D = MeshInstance3D.new()
	spray_m.name = "CleaningSprayBottle"
	var spray_cyl: CylinderMesh = CylinderMesh.new()
	spray_cyl.top_radius = 0.014
	spray_cyl.bottom_radius = 0.015
	spray_cyl.height = 0.072
	spray_cyl.material = spray_mat
	spray_m.mesh = spray_cyl
	spray_m.position = Vector3(-0.075, 0.036, -0.02)
	spray_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	micro_grp.add_child(spray_m)
	_add_box("SprayCap", Vector3(0.022, 0.018, 0.022), Vector3(-0.075, 0.080, -0.02), metal_mat, micro_grp, false)
	_upgrade_prop_nodes["microfiber_kit"] = micro_grp

	# 2. Escáner UV Forense Pro con emisor ultravioleta despejado del collider de la lámpara y portátil
	var uv_grp: Node3D = Node3D.new()
	uv_grp.name = "UpgradeProp_UvScannerRing"
	uv_grp.position = Vector3(-0.78, 0.77, -0.86)
	uv_grp.rotation = Vector3(0.0, deg_to_rad(32.0), 0.0)
	uv_grp.visible = false
	add_child(uv_grp)
	_add_box("UvPodBase", Vector3(0.12, 0.018, 0.075), Vector3(0.0, 0.009, 0.0), metal_mat, uv_grp, false)
	_add_box("UvArmPost", Vector3(0.020, 0.145, 0.020), Vector3(0.0, 0.082, -0.024), metal_mat, uv_grp, false)
	_add_box("UvHead", Vector3(0.115, 0.024, 0.044), Vector3(0.0, 0.155, 0.006), metal_mat, uv_grp, false)
	_add_box("UvEmitterTube", Vector3(0.095, 0.009, 0.022), Vector3(0.0, 0.141, 0.008), uv_glow_mat, uv_grp, false)
	var uv_col_body: StaticBody3D = StaticBody3D.new()
	uv_col_body.name = "UvScannerCollider"
	uv_col_body.collision_layer = 2
	uv_col_body.collision_mask = 0
	uv_col_body.set_meta("interact_action", "toggle_uv")
	uv_grp.add_child(uv_col_body)
	_uv_scanner_col_shape = CollisionShape3D.new()
	var uv_shape: BoxShape3D = BoxShape3D.new()
	uv_shape.size = Vector3(0.14, 0.18, 0.10)
	_uv_scanner_col_shape.shape = uv_shape
	_uv_scanner_col_shape.position = Vector3(0.0, 0.09, 0.0)
	_uv_scanner_col_shape.disabled = true
	uv_col_body.add_child(_uv_scanner_col_shape)
	_upgrade_prop_nodes["uv_pro_scanner"] = uv_grp

	# 3. Cortador de Precisión de Slabs (Crack & Resubmit 0% daño)
	var crack_grp: Node3D = Node3D.new()
	crack_grp.name = "UpgradeProp_SlabCrackerTool"
	crack_grp.position = Vector3(0.46, 0.77, -0.62)
	crack_grp.rotation = Vector3(0.0, deg_to_rad(-24.0), 0.0)
	crack_grp.visible = false
	add_child(crack_grp)
	_add_box("CrackerMat", Vector3(0.15, 0.008, 0.095), Vector3(0.0, 0.004, 0.0), metal_mat, crack_grp, false)
	_add_box("CrackerJawL", Vector3(0.09, 0.016, 0.018), Vector3(-0.015, 0.016, -0.015), brass_mat, crack_grp, false)
	_add_box("CrackerJawR", Vector3(0.09, 0.016, 0.018), Vector3(-0.015, 0.016, 0.015), brass_mat, crack_grp, false)
	_add_box("CrackerHandleA", Vector3(0.068, 0.016, 0.016), Vector3(0.042, 0.016, -0.020), cracker_red_mat, crack_grp, false)
	_add_box("CrackerHandleB", Vector3(0.068, 0.016, 0.016), Vector3(0.042, 0.016, 0.020), cracker_red_mat, crack_grp, false)
	_upgrade_prop_nodes["slab_cracker_pro"] = crack_grp

	# 4. Vitrina Mural Iluminada de Griales en la pared Norte (izquierda del póster)
	var wall_grp: Node3D = Node3D.new()
	wall_grp.name = "UpgradeProp_WallGrailCase"
	wall_grp.position = Vector3(-1.38, 1.66, -1.60)
	wall_grp.visible = false
	add_child(wall_grp)
	_add_box("WallCaseFrame", Vector3(0.86, 0.42, 0.065), Vector3.ZERO, case_wood_mat, wall_grp, false)
	_add_box("WallCaseBack", Vector3(0.78, 0.34, 0.012), Vector3(0.0, 0.0, 0.024), metal_mat, wall_grp, false)
	_add_box("WallCaseLedBar", Vector3(0.76, 0.014, 0.016), Vector3(0.0, 0.165, 0.036), case_led_mat, wall_grp, false)
	_add_box("WallCaseGoldTrim", Vector3(0.86, 0.014, 0.072), Vector3(0.0, -0.21, 0.0), brass_mat, wall_grp, false)
	for gi: int in range(3):
		var gx: float = -0.24 + float(gi) * 0.24
		_add_box("WallGrailSlab_%d" % gi, Vector3(0.145, 0.225, 0.014), Vector3(gx, -0.01, 0.038), grail_gold_mat, wall_grp, false)
	_wall_grail_light = OmniLight3D.new()
	_wall_grail_light.name = "WallGrailAccentLight"
	_wall_grail_light.position = Vector3(0.0, 0.04, 0.24)
	_wall_grail_light.light_color = Color("#FFE8B6")
	_wall_grail_light.light_energy = 0.45
	_wall_grail_light.omni_range = 1.4
	_wall_grail_light.shadow_enabled = false
	wall_grp.add_child(_wall_grail_light)
	_upgrade_prop_nodes["wall_display_case"] = wall_grp


func sync_upgrade_props() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	for upg_id_var: Variant in _upgrade_prop_nodes.keys():
		var upg_id: String = str(upg_id_var)
		var node_var: Variant = _upgrade_prop_nodes[upg_id_var]
		if node_var is Node3D and is_instance_valid(node_var):
			var n3: Node3D = node_var
			n3.visible = (career != null and career.profile != null and career.profile.has_upgrade(upg_id))

	var has_uv: bool = career != null and career.profile != null and career.profile.has_upgrade("uv_pro_scanner")
	if _uv_scanner_col_shape != null and is_instance_valid(_uv_scanner_col_shape):
		_uv_scanner_col_shape.disabled = not has_uv
	if _wall_grail_light != null and is_instance_valid(_wall_grail_light):
		var has_wall: bool = career != null and career.profile != null and career.profile.has_upgrade("wall_display_case")
		_wall_grail_light.visible = has_wall

	_sync_diegetic_studio_props(career)


func _sync_diegetic_studio_props(career: CareerManager) -> void:
	# 1. SupplyCaddy: pilas proporcionales al stock real de fundas y toploaders
	var sleeve_cnt: int = career.profile.penny_sleeves if (career != null and career.profile != null) else 20
	var top_cnt: int = career.profile.toploaders if (career != null and career.profile != null) else 10
	if career != null and career.profile != null and career.profile.sandbox_free_mode:
		sleeve_cnt = 30
		top_cnt = 30
	if _sleeve_stack != null and is_instance_valid(_sleeve_stack):
		_sleeve_stack.visible = sleeve_cnt > 0
		if sleeve_cnt > 0:
			var sy: float = clampf(float(sleeve_cnt) / 25.0, 0.22, 1.18)
			_sleeve_stack.scale = Vector3(1.0, sy, 1.0)
			_sleeve_stack.position.y = 0.012 + 0.092 * 0.5 * sy
	if _toploader_stack != null and is_instance_valid(_toploader_stack):
		_toploader_stack.visible = top_cnt > 0
		if top_cnt > 0:
			var ty: float = clampf(float(top_cnt) / 18.0, 0.22, 1.18)
			_toploader_stack.scale = Vector3(1.0, ty, 1.0)
			_toploader_stack.position.y = 0.012 + 0.104 * 0.5 * ty

	# 2. DeskLaptop: estado en vivo de ofertas / encargos VIP
	if _laptop_status_label != null and is_instance_valid(_laptop_status_label):
		var offer_cnt: int = career.buyer_offers.size() if career != null else 0
		var vip_ready: bool = false
		if career != null and career.inventory != null:
			var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
			var defs_map: Dictionary = card_db.get_cards_by_id_map() if card_db != null else {}
			for b_dict: Dictionary in career.active_bounties:
				if not bool(b_dict.get("fulfilled", false)):
					var matches: Array[InventoryEntry] = BountyAuctionService.find_matching_slabs_for_bounty(b_dict, career.inventory, defs_map)
					if not matches.is_empty():
						vip_ready = true
						break
		if offer_cnt > 0:
			_laptop_status_label.text = "● %d OFERTA(S)" % offer_cnt
			_laptop_status_label.modulate = Color("#6EE7B7")
			if _laptop_led_mesh != null and is_instance_valid(_laptop_led_mesh):
				_laptop_led_mesh.set_surface_override_material(0, _get_emissive_mat("laptop_led_offer", Color("#10B981"), Color("#34D399"), 2.1))
		elif vip_ready:
			_laptop_status_label.text = "★ ENCARGO VIP"
			_laptop_status_label.modulate = Color("#FDE68A")
			if _laptop_led_mesh != null and is_instance_valid(_laptop_led_mesh):
				_laptop_led_mesh.set_surface_override_material(0, _get_emissive_mat("laptop_led_vip", Color("#F59E0B"), Color("#FACC15"), 2.1))
		else:
			_laptop_status_label.text = "MERCADO EN LÍNEA"
			_laptop_status_label.modulate = Color("#BAE6FD")
			if _laptop_led_mesh != null and is_instance_valid(_laptop_led_mesh):
				_laptop_led_mesh.set_surface_override_material(0, _get_emissive_mat("laptop_led_idle", Color("#38BDF8"), Color("#38BDF8"), 1.6))

	# 3. StudioDoor: placa de calendario / Card Show de fin de semana
	if _door_schedule_label != null and is_instance_valid(_door_schedule_label):
		if career != null and career.profile != null and career.profile.is_weekend():
			_door_schedule_label.text = "★ CARD SHOW ABIERTO\n(SIN RECARGO)"
			_door_schedule_label.modulate = Color("#FEF08A")
			_door_schedule_label.outline_size = 7
			if _door_plaque_mesh != null and is_instance_valid(_door_plaque_mesh):
				_door_plaque_mesh.set_surface_override_material(0, _get_emissive_mat("door_plaque_weekend", Color("#1C1306"), Color("#B45309"), 0.42))
		else:
			var cur_day: int = career.profile.current_day if (career != null and career.profile != null) else 1
			_door_schedule_label.text = "DÍA %d · CERRAR JORNADA" % cur_day
			_door_schedule_label.modulate = Color("#E0F2FE")
			_door_schedule_label.outline_size = 6
			if _door_plaque_mesh != null and is_instance_valid(_door_plaque_mesh):
				_door_plaque_mesh.set_surface_override_material(0, _get_emissive_mat("door_plaque_weekday", Color("#0B1324"), Color("#0284C7"), 0.45))


func _build_convention_booth() -> void:
	var booth: ConventionBoothBuilder = ConventionBoothBuilder.new()
	add_child(booth)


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
	mi.mesh = _get_shared_box_mesh(size_vec)
	mi.set_surface_override_material(0, mat)
	mi.position = pos
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var target_parent: Node = parent_node if parent_node != null else self
	target_parent.add_child(mi)
	return mi


static func _get_shared_box_mesh(size_vec: Vector3) -> BoxMesh:
	var key: String = "%d_%d_%d" % [roundi(size_vec.x * 1000.0), roundi(size_vec.y * 1000.0), roundi(size_vec.z * 1000.0)]
	var ex: Variant = _box_meshes.get(key, null)
	if ex is BoxMesh:
		return ex as BoxMesh
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size_vec
	_box_meshes[key] = bm
	return bm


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
