class_name CardInspectionController
extends Node3D
## Controla la inspección libre 360° en mano, zoom macro a esquinas, guía de centrado y enfundado.

const DIST_DEFAULT: float = 0.24
const DIST_SLAB_DEFAULT: float = 0.262
const DIST_MACRO: float = 0.108
const MAX_PITCH_RAD: float = 1.36 # ~78 grados
const MAX_PAN_X: float = 0.038
const MAX_PAN_Y: float = 0.080
const ROTATE_SENSITIVITY: float = 0.009
const PAN_SPEED: float = 0.085
const CORNER_PRESETS: Array[String] = ["CENTER", "TL", "TR", "BR", "BL"]

static var _shared_gem_spark_mesh: BoxMesh = null


static func clear_caches() -> void:
	_shared_gem_spark_mesh = null

@export var mat_anchor_path: NodePath = ^"../MatCloseupAnchor"
@export var trophy_shelf_path: NodePath = ^"../TrophyShelfRig"
@export var card_showcase_path: NodePath = ^"../CardShowcase"

var inspected_card: Card3D = null
var yaw_angle: float = 0.0
var pitch_angle: float = 0.0
var zoom_ratio: float = 0.0
var pan_offset: Vector2 = Vector2.ZERO
var centering_guide_enabled: bool = false
var corner_cycle_index: int = 0
var selected_company_code: String = "PCA"

var _mat_anchor: Marker3D = null
var _trophy_shelf: TrophyShelfController = null
var _card_showcase: DeskCardShowcase = null
var _hold_pivot: Node3D = null
var _return_parent: Node = null
var _return_rest_pos: Vector3 = Vector3.ZERO
var _came_from_shelf_slot: int = -1
var _card_tween: Tween = null
var _flip_tween: Tween = null
var _is_dragging_rotate: bool = false
var _is_dragging_pan: bool = false


func _ready() -> void:
	_mat_anchor = get_node_or_null(mat_anchor_path) as Marker3D
	_trophy_shelf = get_node_or_null(trophy_shelf_path) as TrophyShelfController
	_card_showcase = get_node_or_null(card_showcase_path) as DeskCardShowcase
	_ensure_hold_pivot()


func _process(delta: float) -> void:
	if not is_active():
		return
	if zoom_ratio <= 0.04:
		return

	var pan_input: Vector2 = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	if pan_input.length_squared() > 0.001:
		pan_offset.x = clampf(pan_offset.x + pan_input.x * PAN_SPEED * delta, -MAX_PAN_X, MAX_PAN_X)
		pan_offset.y = clampf(pan_offset.y + pan_input.y * PAN_SPEED * delta, -MAX_PAN_Y, MAX_PAN_Y)
		_update_pivot_transform()


func is_active() -> bool:
	return inspected_card != null and is_instance_valid(inspected_card)


func begin_inspection(card: Card3D, instant: bool = false) -> void:
	if card == null or not is_instance_valid(card):
		return
	_resolve_deps()
	_ensure_hold_pivot()

	if is_active():
		end_inspection(true)

	inspected_card = card
	_came_from_shelf_slot = -1
	if _trophy_shelf != null and _trophy_shelf.has_card(card):
		_came_from_shelf_slot = _trophy_shelf.remove_card_from_shelf(card)

	_return_parent = card.get_parent()
	_return_rest_pos = card.rest_position

	yaw_angle = 0.0 if card.is_face_up else PI
	pitch_angle = 0.0
	zoom_ratio = 0.0
	pan_offset = Vector2.ZERO
	corner_cycle_index = 0
	_is_dragging_rotate = false
	_is_dragging_pan = false

	card.prepare_for_hand_inspection()
	_update_pivot_transform()

	if card.get_parent() == null:
		_hold_pivot.add_child(card)
	elif card.get_parent() != _hold_pivot:
		card.reparent(_hold_pivot, true)

	_kill_card_tween()
	_kill_flip_tween()

	if instant or DisplayServer.get_name() == "headless" or not is_inside_tree():
		card.transform = Transform3D.IDENTITY
	else:
		var audio: Node = get_node_or_null("/root/DeskAudio")
		if audio != null:
			audio.call("play_card_slide", 1.1)
		_card_tween = TransformAnimator.tween_local_transform(self, card, Transform3D.IDENTITY, 0.22)

	_emit_inspection_state()
	_emit_grader_selection()
	_emit_help_summary()
	if card.card_inst != null and card.card_inst.is_graded:
		var card_db: Node = get_node_or_null("/root/CardDatabase")
		var existing_co: String = card.card_inst.grading_company if not card.card_inst.grading_company.is_empty() else "PCA"
		var cfg: Dictionary = card_db.call("get_grading_config", existing_co) if card_db != null else {}
		var existing_report: Dictionary = card.encapsulate_in_slab(cfg, true)
		_emit_grading_report(existing_report)


func end_inspection(instant: bool = false) -> void:
	if not is_active():
		inspected_card = null
		return

	_resolve_deps()
	var card: Card3D = inspected_card
	var face_up_now: bool = cos(yaw_angle) >= 0.0
	var from_shelf_slot: int = _came_from_shelf_slot
	var dest_parent: Node = _return_parent if (_return_parent != null and is_instance_valid(_return_parent)) else get_parent()

	_kill_card_tween()
	_kill_flip_tween()
	_is_dragging_rotate = false
	_is_dragging_pan = false

	inspected_card = null
	_came_from_shelf_slot = -1
	centering_guide_enabled = false
	zoom_ratio = 0.0
	pan_offset = Vector2.ZERO
	corner_cycle_index = 0

	if from_shelf_slot >= 0 and _trophy_shelf != null:
		_trophy_shelf.place_card_in_shelf(card, from_shelf_slot, instant)
	else:
		if dest_parent != null:
			if card.get_parent() == null:
				dest_parent.add_child(card)
			elif card.get_parent() != dest_parent:
				card.reparent(dest_parent, true)

		if instant or DisplayServer.get_name() == "headless":
			card.lay_on_table(_return_rest_pos, face_up_now)
		else:
			card.glide_to_table_slot(_return_rest_pos, false, face_up_now)

	_emit_grading_closed()
	_emit_inspection_state()
	_emit_summary(card.get_summary_text())


func rotate_card(delta_yaw: float, delta_pitch: float) -> void:
	if not is_active():
		return
	yaw_angle += delta_yaw
	pitch_angle = clampf(pitch_angle + delta_pitch, -MAX_PITCH_RAD, MAX_PITCH_RAD)
	_update_pivot_transform()


func flip_180(instant: bool = false) -> void:
	if not is_active():
		return

	var target_face_up: bool = cos(yaw_angle) < 0.0
	var nearest_turn: float = roundf(yaw_angle / TAU) * TAU
	var target_yaw: float = nearest_turn if target_face_up else (nearest_turn + PI)
	if absf(target_yaw - yaw_angle) > PI + 0.01:
		target_yaw += -TAU if target_yaw > yaw_angle else TAU

	_kill_flip_tween()
	if instant or DisplayServer.get_name() == "headless" or not is_inside_tree():
		yaw_angle = target_yaw
		pitch_angle = 0.0
		_update_pivot_transform()
		return

	_flip_tween = create_tween()
	_flip_tween.set_parallel(true)
	_flip_tween.set_trans(Tween.TRANS_CUBIC)
	_flip_tween.set_ease(Tween.EASE_IN_OUT)
	_flip_tween.tween_method(_set_yaw_animated, yaw_angle, target_yaw, 0.24)
	_flip_tween.tween_method(_set_pitch_animated, pitch_angle, 0.0, 0.20)


func set_zoom_ratio(ratio: float) -> void:
	if not is_active():
		return
	zoom_ratio = clampf(ratio, 0.0, 1.0)
	if zoom_ratio <= 0.04:
		pan_offset = Vector2.ZERO
		corner_cycle_index = 0
	_update_pivot_transform()


func toggle_macro_zoom() -> void:
	if not is_active():
		return
	if zoom_ratio < 0.45:
		set_zoom_ratio(0.85)
	else:
		set_zoom_ratio(0.0)


func focus_corner_preset(preset: String) -> void:
	if not is_active():
		return
	match preset:
		"TL":
			if zoom_ratio < 0.75:
				zoom_ratio = 0.90
			pan_offset = Vector2(-MAX_PAN_X, MAX_PAN_Y)
			corner_cycle_index = 1
		"TR":
			if zoom_ratio < 0.75:
				zoom_ratio = 0.90
			pan_offset = Vector2(MAX_PAN_X, MAX_PAN_Y)
			corner_cycle_index = 2
		"BR":
			if zoom_ratio < 0.75:
				zoom_ratio = 0.90
			pan_offset = Vector2(MAX_PAN_X, -MAX_PAN_Y)
			corner_cycle_index = 3
		"BL":
			if zoom_ratio < 0.75:
				zoom_ratio = 0.90
			pan_offset = Vector2(-MAX_PAN_X, -MAX_PAN_Y)
			corner_cycle_index = 4
		_:
			zoom_ratio = 0.0
			pan_offset = Vector2.ZERO
			corner_cycle_index = 0
	_update_pivot_transform()


func cycle_corner_focus() -> void:
	if not is_active():
		return
	corner_cycle_index = (corner_cycle_index + 1) % CORNER_PRESETS.size()
	focus_corner_preset(CORNER_PRESETS[corner_cycle_index])


func toggle_sleeve(instant: bool = false) -> void:
	if not is_active():
		return
	inspected_card.toggle_sleeve(instant)
	_emit_inspection_state()


func toggle_toploader(instant: bool = false) -> void:
	if not is_active():
		return
	inspected_card.toggle_toploader(instant)
	_emit_inspection_state()


func toggle_centering_guide() -> void:
	if not is_active():
		return
	centering_guide_enabled = not centering_guide_enabled
	_emit_inspection_state()


func set_selected_company(code: String) -> void:
	var norm: String = code.strip_edges().to_upper()
	if norm != "PCA" and norm != "VGS" and norm != "CGA" and norm != "LGA":
		norm = "PCA"
	selected_company_code = norm
	_emit_grader_selection()


func cycle_grading_company() -> String:
	var order: Array[String] = ["PCA", "VGS", "CGA", "LGA"]
	var idx: int = order.find(selected_company_code)
	var next_idx: int = (idx + 1) % order.size()
	set_selected_company(order[next_idx])
	return selected_company_code


func grade_inspected_card(instant: bool = false, company_override: String = "") -> Dictionary:
	if not is_active():
		return {}

	var target_co: String = company_override.strip_edges().to_upper()
	if target_co.is_empty():
		target_co = selected_company_code
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	var cfg: Dictionary = card_db.call("get_grading_config", target_co) if card_db != null else {}
	var report: Dictionary = inspected_card.encapsulate_in_slab(cfg, instant)
	var grade: int = int(report.get("grade", 0))
	var is_jackpot: bool = grade >= 10 or bool(report.get("is_black_label", false)) or bool(report.get("is_error_certified", false))

	if not instant and DisplayServer.get_name() != "headless" and is_inside_tree():
		_kill_flip_tween()
		var start_yaw: float = wrapf(yaw_angle, -PI, PI)
		var target_yaw: float = TAU
		_flip_tween = create_tween()
		_flip_tween.set_parallel(true)
		_flip_tween.set_trans(Tween.TRANS_CUBIC)
		_flip_tween.set_ease(Tween.EASE_OUT)
		_flip_tween.tween_method(_set_yaw_animated, start_yaw, target_yaw, 0.48)
		_flip_tween.tween_method(_set_pitch_animated, pitch_angle, 0.0, 0.35)
		_flip_tween.chain().tween_callback(func() -> void: yaw_angle = 0.0)

		var audio: Node = get_node_or_null("/root/DeskAudio")
		if audio != null:
			audio.call("play_grade_fanfare", 10 if is_jackpot else grade)

		if is_jackpot:
			_spawn_gem_mint_sparks()
			var events: Node = get_node_or_null("/root/GameEvents")
			if events != null:
				events.emit_signal("camera_shake_requested", 0.008 if bool(report.get("is_black_label", false)) else 0.007, 0.28)
	else:
		yaw_angle = 0.0
		pitch_angle = 0.0
		_update_pivot_transform()

	_emit_grading_report(report)
	_emit_inspection_state()
	_emit_summary(inspected_card.get_summary_text())
	return report


func toggle_shelf_placement(instant: bool = false) -> void:
	if not is_active():
		return
	_resolve_deps()

	var card: Card3D = inspected_card
	var was_from_shelf: bool = (_came_from_shelf_slot >= 0)

	_kill_card_tween()
	_kill_flip_tween()
	_is_dragging_rotate = false
	_is_dragging_pan = false

	inspected_card = null
	_came_from_shelf_slot = -1
	centering_guide_enabled = false
	zoom_ratio = 0.0
	pan_offset = Vector2.ZERO
	corner_cycle_index = 0

	if not was_from_shelf:
		if _card_showcase != null:
			_card_showcase.remove_card_from_showcase(card)
		var displaced: Card3D = _trophy_shelf.place_card_in_shelf(card, -1, instant) if _trophy_shelf != null else null
		if displaced != null and _card_showcase != null:
			var free_slot: int = _card_showcase.find_free_slot_index()
			_card_showcase.accept_revealed_card(displaced, free_slot, instant)
		_emit_summary("Exhibida en repisa: %s" % card.get_summary_text())
	else:
		if _card_showcase != null:
			var free_slot: int = _card_showcase.find_free_slot_index()
			_card_showcase.accept_revealed_card(card, free_slot, instant)
		_emit_summary("Devuelta al tapete: %s" % card.get_summary_text())

	_emit_grading_closed()
	_emit_inspection_state()
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("shelf_placement_changed", not was_from_shelf)


func get_hold_pivot() -> Node3D:
	return _hold_pivot


func handle_inspection_input(event: InputEvent) -> bool:
	if not is_active():
		return false

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_is_dragging_rotate = mb.pressed
			return true
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_dragging_pan = mb.pressed
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			flip_180()
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_zoom_ratio(zoom_ratio + 0.14)
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_zoom_ratio(zoom_ratio - 0.14)
			return true

	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if _is_dragging_rotate:
			rotate_card(motion.relative.x * ROTATE_SENSITIVITY, motion.relative.y * ROTATE_SENSITIVITY)
			return true
		if _is_dragging_pan and zoom_ratio > 0.04:
			pan_offset.x = clampf(pan_offset.x - motion.relative.x * 0.00018, -MAX_PAN_X, MAX_PAN_X)
			pan_offset.y = clampf(pan_offset.y + motion.relative.y * 0.00018, -MAX_PAN_Y, MAX_PAN_Y)
			_update_pivot_transform()
			return true

	return false


func _update_pivot_transform() -> void:
	_ensure_hold_pivot()
	var cam_tf: Transform3D = _mat_anchor.global_transform if _mat_anchor != null else Transform3D(Basis.IDENTITY, Vector3(0.0, 1.16, -0.50))
	var is_slabbed: bool = is_active() and inspected_card.card_inst != null and (inspected_card.card_inst.is_graded or inspected_card.card_inst.protection == "slabbed")
	var start_dist: float = DIST_SLAB_DEFAULT if is_slabbed else DIST_DEFAULT
	var dist: float = lerpf(start_dist, DIST_MACRO, zoom_ratio)
	var pan_scale: float = clampf(zoom_ratio / 0.4, 0.0, 1.0)
	var cam_forward: Vector3 = -cam_tf.basis.z
	var cam_right: Vector3 = cam_tf.basis.x
	var cam_up: Vector3 = cam_tf.basis.y

	var pivot_pos: Vector3 = (
		cam_tf.origin
		+ cam_forward * dist
		- cam_right * (pan_offset.x * pan_scale)
		- cam_up * (pan_offset.y * pan_scale)
	)
	var local_rot: Basis = Basis.from_euler(Vector3(pitch_angle, yaw_angle, 0.0))
	_hold_pivot.global_transform = Transform3D(cam_tf.basis * local_rot, pivot_pos)


func _ensure_hold_pivot() -> void:
	if _hold_pivot != null and is_instance_valid(_hold_pivot):
		return
	_hold_pivot = Node3D.new()
	_hold_pivot.name = "HoldPivot"
	add_child(_hold_pivot)


func _set_yaw_animated(val: float) -> void:
	yaw_angle = val
	_update_pivot_transform()


func _set_pitch_animated(val: float) -> void:
	pitch_angle = val
	_update_pivot_transform()


func _kill_card_tween() -> void:
	if _card_tween != null and _card_tween.is_valid():
		_card_tween.kill()
	_card_tween = null


func _kill_flip_tween() -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	_flip_tween = null


func _emit_inspection_state() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events == null:
		return
	var prot: String = "raw"
	if is_active() and inspected_card.card_inst != null:
		prot = inspected_card.card_inst.protection
	events.emit_signal("inspection_state_changed", is_active(), prot, centering_guide_enabled, _came_from_shelf_slot >= 0)


func _emit_grading_report(report: Dictionary) -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("grading_report_ready", report)


func _emit_grading_closed() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("grading_report_closed")


func _emit_grader_selection() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events == null:
		return
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	var cfg: Dictionary = card_db.call("get_grading_config", selected_company_code) if card_db != null else {}
	var fee: float = float(cfg.get("submission_fee_usd", 15.0))
	var tag: String = str(cfg.get("tagline", ""))
	events.emit_signal("grader_selection_changed", selected_company_code, fee, tag)


func _resolve_deps() -> void:
	if _mat_anchor == null:
		_mat_anchor = get_node_or_null(mat_anchor_path) as Marker3D
	if _trophy_shelf == null:
		_trophy_shelf = get_node_or_null(trophy_shelf_path) as TrophyShelfController
	if _card_showcase == null:
		_card_showcase = get_node_or_null(card_showcase_path) as DeskCardShowcase


func _spawn_gem_mint_sparks() -> void:
	var scale_mult: float = 1.0
	var app_settings: Node = get_node_or_null("/root/AppSettings")
	if app_settings != null and app_settings.has_method("get_particle_scale"):
		scale_mult = float(app_settings.call("get_particle_scale"))

	if _shared_gem_spark_mesh == null:
		_shared_gem_spark_mesh = BoxMesh.new()
		_shared_gem_spark_mesh.size = Vector3.ONE
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color("#FBBF24")
		mat.emission_enabled = true
		mat.emission = Color("#FDE047")
		mat.emission_energy_multiplier = 3.0
		_shared_gem_spark_mesh.material = mat

	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = maxi(6, int(round(26.0 * scale_mult)))
	particles.lifetime = 0.65
	particles.emitting = true
	particles.direction = Vector3(0.0, 0.8, 0.4)
	particles.spread = 90.0
	particles.initial_velocity_min = 0.28
	particles.initial_velocity_max = 0.72
	particles.gravity = Vector3(0.0, -1.0, 0.0)
	particles.scale_amount_min = 0.004
	particles.scale_amount_max = 0.009
	particles.mesh = _shared_gem_spark_mesh

	add_child(particles)
	if _hold_pivot != null:
		particles.global_position = _hold_pivot.global_position

	var timer: SceneTreeTimer = get_tree().create_timer(0.9)
	timer.timeout.connect(particles.queue_free)


func _emit_help_summary() -> void:
	if not is_active():
		return
	var prot: String = inspected_card.card_inst.protection.to_upper() if inspected_card.card_inst != null else "RAW"
	_emit_summary("Inspección 360° (%s — %s) | Arrastra: girar | Rueda/Z: zoom | C: esquinas | X: Sleeve | T: Toploader" % [
		inspected_card.card_def.name if inspected_card.card_def != null else "Carta",
		prot,
	])


func _emit_summary(text: String) -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("card_summary_changed", text)
