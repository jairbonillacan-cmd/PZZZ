class_name CardInspectionController
extends Node3D
## Controla la inspección libre 360° en mano, zoom macro a esquinas, guía de centrado y enfundado.

const DIST_DEFAULT: float = 0.24
const DIST_SLAB_DEFAULT: float = 0.262
const DIST_MACRO: float = 0.108
const MAX_PITCH_RAD: float = 1.36 # ~78 grados
const MAX_PAN_X: float = 0.038
const MAX_PAN_Y: float = 0.080
const CORNER_PAN_Y: float = 0.052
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
var is_prospect_preview: bool = false
var prospect_preview_id: String = ""
var prospect_asking_price: float = 0.0
var prospect_context_tag: String = ""

var _mat_anchor: Marker3D = null
var _anchor_override: Marker3D = null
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
var _uv_active: bool = false
var _inspected_uid: String = ""
var _last_emitted_back_side: bool = false


func _exit_tree() -> void:
	_kill_card_tween()
	_kill_flip_tween()
	_anchor_override = null
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		if events.has_signal("card_removed_from_world_requested") and events.is_connected("card_removed_from_world_requested", _on_card_removed_from_world):
			events.disconnect("card_removed_from_world_requested", _on_card_removed_from_world)
		if events.has_signal("uv_mode_changed") and events.is_connected("uv_mode_changed", _on_uv_mode_changed):
			events.disconnect("uv_mode_changed", _on_uv_mode_changed)


func _ready() -> void:
	_mat_anchor = get_node_or_null(mat_anchor_path) as Marker3D
	_trophy_shelf = get_node_or_null(trophy_shelf_path) as TrophyShelfController
	_card_showcase = get_node_or_null(card_showcase_path) as DeskCardShowcase
	_ensure_hold_pivot()
	set_process(false)
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		if not events.is_connected("card_removed_from_world_requested", _on_card_removed_from_world):
			events.connect("card_removed_from_world_requested", _on_card_removed_from_world)
		if events.has_signal("uv_mode_changed") and not events.is_connected("uv_mode_changed", _on_uv_mode_changed):
			events.connect("uv_mode_changed", _on_uv_mode_changed)


func _on_uv_mode_changed(is_uv_on: bool) -> void:
	_uv_active = is_uv_on
	if is_active() and inspected_card != null:
		inspected_card.set_uv_blacklight(1.0 if _uv_active else 0.0)
	_emit_loupe_telemetry()


func _process(delta: float) -> void:
	if not is_active():
		return
	if zoom_ratio <= 0.04:
		return

	var pan_input: Vector2 = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	if pan_input.length_squared() > 0.001:
		var is_slb: bool = _is_inspected_slabbed()
		var max_x: float = 0.048 if is_slb else MAX_PAN_X
		var max_y: float = 0.088 if is_slb else MAX_PAN_Y
		pan_offset.x = clampf(pan_offset.x + pan_input.x * PAN_SPEED * delta, -max_x, max_x)
		pan_offset.y = clampf(pan_offset.y + pan_input.y * PAN_SPEED * delta, -max_y, max_y)
		_update_pivot_transform()


func is_active() -> bool:
	return inspected_card != null and is_instance_valid(inspected_card)


func set_anchor_override(anchor: Marker3D) -> void:
	_anchor_override = anchor
	if is_active():
		_update_pivot_transform()


func begin_inspection(card: Card3D, instant: bool = false) -> void:
	if card == null or not is_instance_valid(card):
		return
	_resolve_deps()
	_ensure_hold_pivot()

	if is_active():
		end_inspection(true)

	inspected_card = card
	_inspected_uid = card.card_inst.instance_uid if card.card_inst != null else ""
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
	card.set_uv_blacklight(1.0 if _uv_active else 0.0)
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
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null:
			audio.play_card_slide(1.1)
		_card_tween = TransformAnimator.tween_local_transform(self, card, Transform3D.IDENTITY, 0.22)

	_emit_inspection_state()
	set_process(true)
	_emit_grader_selection()
	_emit_help_summary()
	if card.card_inst != null and card.card_inst.is_graded:
		var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
		var existing_co: String = card.card_inst.grading_company if not card.card_inst.grading_company.is_empty() else "PCA"
		var cfg: Dictionary = card_db.get_grading_config(existing_co) if card_db != null else {}
		var existing_report: Dictionary = card.encapsulate_in_slab(cfg, true)
		_emit_grading_report(existing_report)


func begin_prospect_preview(
	card_def: CardDefinition,
	card_inst: CardInstance,
	prospect_id: String,
	asking_price: float,
	context_tag: String = "market",
	instant: bool = false
) -> bool:
	if card_def == null or card_inst == null:
		return false
	_resolve_deps()
	_ensure_hold_pivot()
	if is_active():
		end_inspection(true)

	var temp_card: Card3D = Card3D.new()
	temp_card.name = "ProspectPreviewCard"
	temp_card.setup(card_def, card_inst)

	is_prospect_preview = true
	prospect_preview_id = prospect_id
	prospect_asking_price = asking_price
	prospect_context_tag = context_tag
	inspected_card = temp_card
	_came_from_shelf_slot = -1
	_return_parent = null
	_return_rest_pos = Vector3.ZERO

	yaw_angle = 0.0
	pitch_angle = 0.0
	zoom_ratio = 0.0
	pan_offset = Vector2.ZERO
	corner_cycle_index = 0
	_is_dragging_rotate = false
	_is_dragging_pan = false

	temp_card.prepare_for_hand_inspection()
	temp_card.set_uv_blacklight(1.0 if _uv_active else 0.0)
	_update_pivot_transform()
	_hold_pivot.add_child(temp_card)
	temp_card.transform = Transform3D.IDENTITY

	_kill_card_tween()
	_kill_flip_tween()
	if not instant and DisplayServer.get_name() != "headless" and is_inside_tree():
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null:
			audio.play_card_slide(1.05)

	_emit_inspection_state()
	set_process(true)
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("prospect_preview_state_changed"):
		events.emit_signal("prospect_preview_state_changed", true, prospect_id, asking_price, context_tag)
	_emit_summary("Inspección previa ($%.2f) — Gira 360°, [V] reverso, [U] Luz UV, [Z/C] esquinas, [G] guía" % asking_price)
	return true


func end_inspection(instant: bool = false) -> void:
	if not is_active():
		inspected_card = null
		return

	_resolve_deps()
	var card: Card3D = inspected_card
	var was_prospect: bool = is_prospect_preview
	var face_up_now: bool = cos(yaw_angle) >= 0.0
	var from_shelf_slot: int = _came_from_shelf_slot
	var dest_parent: Node = _return_parent if (_return_parent != null and is_instance_valid(_return_parent)) else get_parent()

	_kill_card_tween()
	_kill_flip_tween()
	_is_dragging_rotate = false
	_is_dragging_pan = false

	inspected_card = null
	_inspected_uid = ""
	set_process(false)
	is_prospect_preview = false
	prospect_preview_id = ""
	prospect_asking_price = 0.0
	prospect_context_tag = ""
	_came_from_shelf_slot = -1
	centering_guide_enabled = false
	zoom_ratio = 0.0
	pan_offset = Vector2.ZERO
	corner_cycle_index = 0

	if was_prospect:
		if card != null and is_instance_valid(card):
			if card.get_parent() != null:
				card.get_parent().remove_child(card)
			if instant or DisplayServer.get_name() == "headless":
				card.free()
			else:
				card.queue_free()
		var events_p: Node = get_node_or_null("/root/GameEvents")
		if events_p != null and events_p.has_signal("prospect_preview_state_changed"):
			events_p.emit_signal("prospect_preview_state_changed", false, "", 0.0, "")
		_emit_grading_closed()
		_emit_inspection_state()
		return

	if from_shelf_slot >= 0 and _trophy_shelf != null:
		var displaced: Card3D = _trophy_shelf.place_card_in_shelf(card, from_shelf_slot, instant)
		if displaced != null and is_instance_valid(displaced):
			if _card_showcase != null:
				var free_slot: int = _card_showcase.find_free_slot_index()
				_card_showcase.accept_revealed_card(displaced, free_slot, instant)
			else:
				var career_d: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
				if career_d != null and displaced.card_inst != null:
					career_d.stow_card_instance(displaced.card_inst)
				if displaced.get_parent() != null:
					displaced.get_parent().remove_child(displaced)
				if instant or DisplayServer.get_name() == "headless":
					displaced.free()
				else:
					displaced.queue_free()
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
	var is_back_now: bool = cos(yaw_angle) < 0.0
	_update_pivot_transform(is_back_now != _last_emitted_back_side)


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
			pan_offset = Vector2(-MAX_PAN_X, CORNER_PAN_Y)
			corner_cycle_index = 1
		"TR":
			if zoom_ratio < 0.75:
				zoom_ratio = 0.90
			pan_offset = Vector2(MAX_PAN_X, CORNER_PAN_Y)
			corner_cycle_index = 2
		"BR":
			if zoom_ratio < 0.75:
				zoom_ratio = 0.90
			pan_offset = Vector2(MAX_PAN_X, -CORNER_PAN_Y)
			corner_cycle_index = 3
		"BL":
			if zoom_ratio < 0.75:
				zoom_ratio = 0.90
			pan_offset = Vector2(-MAX_PAN_X, -CORNER_PAN_Y)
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


func toggle_sleeve(instant: bool = false) -> String:
	if not is_active() or is_prospect_preview:
		return "raw"
	var res: String = inspected_card.toggle_sleeve(instant)
	_emit_inspection_state()
	return res


func toggle_toploader(instant: bool = false) -> String:
	if not is_active() or is_prospect_preview:
		return "raw"
	var res: String = inspected_card.toggle_toploader(instant)
	_emit_inspection_state()
	return res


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
	if not is_active() or is_prospect_preview:
		return {}

	var target_co: String = company_override.strip_edges().to_upper()
	if target_co.is_empty():
		target_co = selected_company_code
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if inspected_card.card_inst != null and inspected_card.card_inst.is_graded:
		var existing_co: String = inspected_card.card_inst.grading_company if not inspected_card.card_inst.grading_company.is_empty() else "PCA"
		var existing_cfg: Dictionary = card_db.get_grading_config(existing_co) if card_db != null else {}
		var existing_rep: Dictionary = inspected_card.encapsulate_in_slab(existing_cfg, true)
		_emit_grading_report(existing_rep)
		_emit_summary(inspected_card.get_summary_text())
		return existing_rep
	if inspected_card.card_inst != null:
		var career_g: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
		if career_g != null:
			var charge_res: Dictionary = career_g.try_charge_express_grade(target_co)
			if not bool(charge_res.get("ok", true)):
				_emit_summary(str(charge_res.get("reason", "Fondos insuficientes para Gradeo Express.")))
				return {}
	var cfg: Dictionary = card_db.get_grading_config(target_co) if card_db != null else {}
	var report: Dictionary = inspected_card.encapsulate_in_slab(cfg, instant)
	var rejected_auth: bool = bool(report.get("rejected_authenticity", false))
	var grade: int = int(report.get("grade", 0))
	var is_jackpot: bool = (not rejected_auth) and (grade >= 10 or bool(report.get("is_black_label", false)) or bool(report.get("is_error_certified", false)))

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

		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null:
			if rejected_auth:
				audio.play_error_buzz()
			else:
				audio.play_grade_fanfare(10 if is_jackpot else grade)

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
	if rejected_auth:
		_emit_summary("RECHAZADA por %s: %s" % [target_co, str(report.get("label", "No auténtica"))])
	else:
		_emit_summary(inspected_card.get_summary_text())
	return report


func clean_inspected_card_surface() -> Dictionary:
	if not is_active() or is_prospect_preview or inspected_card == null or inspected_card.card_inst == null:
		return {"ok": false, "reason": "No hay carta propia activa para limpiar."}
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return {"ok": false, "reason": "CareerData no disponible."}
	var res: Dictionary = career.clean_card_surface(inspected_card.card_inst)
	if bool(res.get("ok", false)):
		inspected_card.refresh_condition_uniforms()
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null:
				audio.play_cloth_wipe()
		_emit_inspection_state()
	_emit_summary(str(res.get("reason", "")))
	return res


func crack_inspected_slab(instant: bool = false) -> Dictionary:
	if not is_active() or is_prospect_preview or inspected_card == null or inspected_card.card_inst == null:
		return {"ok": false, "reason": "No hay un Slab propio en mano."}
	if not inspected_card.card_inst.is_graded and inspected_card.card_inst.protection != "slabbed":
		var msg_raw: String = "Esta carta no está dentro de un Slab."
		_emit_summary(msg_raw)
		return {"ok": false, "reason": msg_raw}

	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var res: Dictionary = {}
	if career != null:
		res = career.crack_card_slab(inspected_card.card_inst.instance_uid)
	else:
		res = GradingService.crack_slab(inspected_card.card_inst, false, absi(inspected_card.card_inst.instance_uid.hash()))

	if bool(res.get("ok", false)):
		inspected_card.unencapsulate_slab()
		_emit_grading_closed()
		_update_pivot_transform()
		_emit_inspection_state()
		if not instant and DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null:
				audio.play_slab_crack()
			var events: Node = get_node_or_null("/root/GameEvents")
			if events != null:
				events.emit_signal("camera_shake_requested", 0.0055, 0.18)
	_emit_summary(str(res.get("reason", "")))
	return res


func toggle_shelf_placement(instant: bool = false) -> void:
	if not is_active() or is_prospect_preview:
		return
	_resolve_deps()

	var card: Card3D = inspected_card
	var was_from_shelf: bool = (_came_from_shelf_slot >= 0)
	if (not was_from_shelf and _trophy_shelf == null) or (was_from_shelf and _card_showcase == null):
		return

	_kill_card_tween()
	_kill_flip_tween()
	_is_dragging_rotate = false
	_is_dragging_pan = false

	inspected_card = null
	_inspected_uid = ""
	set_process(false)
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


func stow_inspected_card_to_collection(instant: bool = false) -> bool:
	if not is_active() or is_prospect_preview:
		return false
	_resolve_deps()

	var card: Card3D = inspected_card
	var card_title: String = card.get_summary_text() if is_instance_valid(card) else "Carta"

	_kill_card_tween()
	_kill_flip_tween()
	_is_dragging_rotate = false
	_is_dragging_pan = false

	inspected_card = null
	_inspected_uid = ""
	set_process(false)
	_came_from_shelf_slot = -1
	centering_guide_enabled = false
	zoom_ratio = 0.0
	pan_offset = Vector2.ZERO
	corner_cycle_index = 0

	if _card_showcase != null:
		_card_showcase.remove_card_from_showcase(card)
	if _trophy_shelf != null:
		_trophy_shelf.remove_card_from_shelf(card)

	var dest_loc: String = InventoryEntry.LOC_BINDER
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and card != null and card.card_inst != null:
		dest_loc = career.stow_card_instance(card.card_inst)

	if card != null and is_instance_valid(card):
		if card.get_parent() != null:
			card.get_parent().remove_child(card)
		if instant or DisplayServer.get_name() == "headless":
			card.free()
		else:
			card.queue_free()

	if not instant and DisplayServer.get_name() != "headless":
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null:
			audio.play_binder_page()

	var dest_name: String = "Bóveda de Slabs" if dest_loc == InventoryEntry.LOC_SLAB_VAULT else "Álbum"
	_emit_grading_closed()
	_emit_inspection_state()
	_emit_summary("Guardada en %s: %s" % [dest_name, card_title])
	return true


func get_hold_pivot() -> Node3D:
	return _hold_pivot


func cancel_active_drags() -> void:
	_is_dragging_rotate = false
	_is_dragging_pan = false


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
			var is_slb_p: bool = _is_inspected_slabbed()
			var max_px: float = 0.048 if is_slb_p else MAX_PAN_X
			var max_py: float = 0.088 if is_slb_p else MAX_PAN_Y
			pan_offset.x = clampf(pan_offset.x - motion.relative.x * 0.00018, -max_px, max_px)
			pan_offset.y = clampf(pan_offset.y + motion.relative.y * 0.00018, -max_py, max_py)
			_update_pivot_transform()
			return true

	return false


func _is_inspected_slabbed() -> bool:
	return is_active() and inspected_card.card_inst != null and (inspected_card.card_inst.is_graded or inspected_card.card_inst.protection == "slabbed")


func _get_current_inspection_dist() -> float:
	var start_dist: float = DIST_SLAB_DEFAULT if _is_inspected_slabbed() else DIST_DEFAULT
	return lerpf(start_dist, DIST_MACRO, zoom_ratio)


func _update_pivot_transform(emit_telemetry: bool = true) -> void:
	_ensure_hold_pivot()
	var active_anchor: Marker3D = _anchor_override if (_anchor_override != null and is_instance_valid(_anchor_override)) else _mat_anchor
	var cam_tf: Transform3D = active_anchor.global_transform if active_anchor != null else Transform3D(Basis.IDENTITY, Vector3(0.0, 1.16, -0.50))
	var dist: float = _get_current_inspection_dist()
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
	# Pitch en eje horizontal de cámara para no invertir el arrastre vertical al voltear la carta al reverso.
	var local_rot: Basis = Basis(Vector3.RIGHT, pitch_angle) * Basis(Vector3.UP, yaw_angle)
	_hold_pivot.global_transform = Transform3D(cam_tf.basis * local_rot, pivot_pos)
	if emit_telemetry:
		_emit_loupe_telemetry()


func _ensure_hold_pivot() -> void:
	if _hold_pivot != null and is_instance_valid(_hold_pivot):
		return
	_hold_pivot = Node3D.new()
	_hold_pivot.name = "HoldPivot"
	add_child(_hold_pivot)


func _set_yaw_animated(val: float) -> void:
	yaw_angle = val
	_update_pivot_transform((cos(yaw_angle) < 0.0) != _last_emitted_back_side)


func _set_pitch_animated(val: float) -> void:
	pitch_angle = val
	_update_pivot_transform(false)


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
	_emit_loupe_telemetry()


func _emit_loupe_telemetry() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events == null or not events.has_signal("loupe_telemetry_changed"):
		return
	if not is_active() or inspected_card == null or inspected_card.card_inst == null:
		events.emit_signal("loupe_telemetry_changed", false, {})
		return
	var career_u: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var has_uv_pro: bool = career_u != null and career_u.profile != null and career_u.profile.has_upgrade("uv_pro_scanner")
	var has_micro: bool = career_u != null and career_u.profile != null and career_u.profile.has_upgrade("microfiber_kit")
	var has_cracker: bool = career_u != null and career_u.profile != null and career_u.profile.has_upgrade("slab_cracker_pro")
	var obs: Dictionary = GradingService.build_loupe_observation(inspected_card.card_inst, _uv_active, has_uv_pro)
	var card_db_v: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var inst_l: CardInstance = inspected_card.card_inst
	var def_l: CardDefinition = inspected_card.card_def
	var cur_val_usd: float = 0.0
	var proj_pca10: float = 0.0
	var proj_selected10: float = 0.0
	var proj_vgs_bl: float = 0.0
	var sel_mult_10: float = 5.0
	var pca_mult_10: float = 5.0
	var vgs_bl_mult: float = 12.0
	if selected_company_code == "VGS":
		sel_mult_10 = 6.5
	elif selected_company_code == "CGA":
		sel_mult_10 = 4.0
	elif selected_company_code == "LGA":
		sel_mult_10 = 4.8
	if card_db_v != null:
		var sel_cfg: Dictionary = card_db_v.get_grading_config(selected_company_code)
		var raw_mults: Variant = sel_cfg.get("grade_multipliers", {})
		if raw_mults is Dictionary and (raw_mults as Dictionary).has("10"):
			sel_mult_10 = float((raw_mults as Dictionary)["10"])
		var pca_cfg_m: Dictionary = card_db_v.get_grading_config("PCA")
		var raw_pca_m: Variant = pca_cfg_m.get("grade_multipliers", {})
		if raw_pca_m is Dictionary and (raw_pca_m as Dictionary).has("10"):
			pca_mult_10 = float((raw_pca_m as Dictionary)["10"])
		var vgs_cfg_m: Dictionary = card_db_v.get_grading_config("VGS")
		if vgs_cfg_m.has("black_label_multiplier"):
			vgs_bl_mult = float(vgs_cfg_m.get("black_label_multiplier", 12.0))
	if inst_l != null and def_l != null:
		var co_c: String = inst_l.grading_company.to_upper() if (inst_l.is_graded and not inst_l.grading_company.is_empty()) else "PCA"
		var co_cfg: Dictionary = card_db_v.get_grading_config(co_c) if card_db_v != null else {}
		cur_val_usd = GradingService.estimate_value_usd(inst_l, def_l, co_cfg)
		var base_p: float = def_l.get_base_price(inst_l.finish)
		proj_pca10 = snappedf(base_p * pca_mult_10, 0.01)
		proj_selected10 = snappedf(base_p * sel_mult_10, 0.01)
		proj_vgs_bl = snappedf(base_p * vgs_bl_mult, 0.01)

	var is_back_side: bool = cos(yaw_angle) < 0.0
	_last_emitted_back_side = is_back_side
	obs["company_code"] = selected_company_code
	obs["zoom_ratio"] = zoom_ratio
	obs["pan_offset"] = pan_offset
	obs["is_back_side"] = is_back_side
	obs["is_slabbed"] = _is_inspected_slabbed()
	obs["is_full_art"] = def_l != null and def_l.art_layout.begins_with("full_art")
	obs["current_dist"] = _get_current_inspection_dist()
	obs["guide_enabled"] = centering_guide_enabled
	obs["is_graded"] = inspected_card.card_inst.is_graded
	obs["uv_active"] = _uv_active
	obs["has_uv_pro"] = has_uv_pro
	obs["has_microfiber"] = has_micro
	obs["has_slab_cracker"] = has_cracker
	# La lupa ve la condición, no el precio: el precio sale de la app solo si la variante está escaneada.
	var price_known: bool = career_u != null and inst_l != null and career_u.is_card_price_known(inst_l)
	if price_known:
		var q: Dictionary = career_u.quote_card(inst_l)
		var idx: float = float(q.get("index", 1.0))
		cur_val_usd = float(q.get("market_usd", cur_val_usd))
		proj_pca10 = snappedf(def_l.get_base_price(inst_l.finish) * pca_mult_10 * idx, 0.01) if def_l != null else proj_pca10
		proj_selected10 = snappedf(def_l.get_base_price(inst_l.finish) * sel_mult_10 * idx, 0.01) if def_l != null else proj_selected10
		proj_vgs_bl = snappedf(def_l.get_base_price(inst_l.finish) * vgs_bl_mult * idx, 0.01) if def_l != null else proj_vgs_bl
	obs["price_known"] = price_known
	obs["app_name"] = career_u.get_price_app_name() if career_u != null else "Coleqtr"
	obs["current_value_usd"] = cur_val_usd if price_known else -1.0
	obs["projected_pca10_usd"] = proj_pca10 if price_known else -1.0
	obs["projected_selected_10_usd"] = proj_selected10 if price_known else -1.0
	obs["projected_vgs_bl_usd"] = proj_vgs_bl if price_known else -1.0
	events.emit_signal("loupe_telemetry_changed", true, obs)


## Reemite la telemetría de la lupa (p. ej. tras escanear el precio con el cel).
func refresh_loupe_telemetry() -> void:
	_emit_loupe_telemetry()


func quick_list_inspected_card() -> Dictionary:
	if not is_active() or is_prospect_preview or inspected_card == null or inspected_card.card_inst == null:
		return {"ok": false, "price_usd": 0.0, "reason": "No hay carta propia en inspección."}
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return {"ok": false, "price_usd": 0.0, "reason": "CareerData no disponible."}
	var inst: CardInstance = inspected_card.card_inst
	var uid: String = inst.instance_uid
	var cname: String = inspected_card.card_def.name if inspected_card.card_def != null else uid
	var entry: InventoryEntry = career.inventory.get_entry(uid)
	if entry == null:
		career.notify_card_mutated(inst, false)
		entry = career.inventory.get_entry(uid)
	if entry != null and entry.is_favorite:
		return {"ok": false, "price_usd": 0.0, "reason": "Carta protegida (★ Favorita): quita la estrella antes de publicarla."}
	if career.is_card_in_active_convention(uid):
		return {"ok": false, "price_usd": 0.0, "reason": "Termina la convención antes de publicar cartas de tu vitrina."}
	# Sin escanear no sabes qué precio ponerle: publicar exige consultar Coleqtr primero.
	var app_px: float = career.get_known_app_price(inst)
	if app_px < 0.0:
		return {"ok": false, "price_usd": 0.0, "reason": "Escanéala con el cel (Tab) antes de publicarla: no sabes a cuánto venderla."}
	var ask_usd: float = snappedf(maxf(0.50, app_px), 0.01)
	end_inspection(true)
	var ok: bool = career.list_card_for_sale(uid, ask_usd)
	if ok:
		_emit_summary("Publicada %s en Mercado [M] a $%.2f" % [cname, ask_usd])
		return {"ok": true, "uid": uid, "price_usd": ask_usd, "reason": "Publicada %s en Mercado [M] a $%.2f." % [cname, ask_usd]}
	return {"ok": false, "price_usd": 0.0, "reason": "No se pudo publicar la carta."}


func _emit_grading_report(report: Dictionary) -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("grading_report_ready", report)


func _emit_grading_closed() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("grading_report_closed")


func _emit_grader_selection() -> void:
	var events: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
	if events == null:
		return
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var cfg: Dictionary = card_db.get_grading_config(selected_company_code) if card_db != null else {}
	var fee: float = float(cfg.get("submission_fee_usd", 15.0))
	var tag: String = str(cfg.get("tagline", ""))
	events.grader_selection_changed.emit(selected_company_code, fee, tag)
	_emit_loupe_telemetry()


func _resolve_deps() -> void:
	if _mat_anchor == null:
		_mat_anchor = get_node_or_null(mat_anchor_path) as Marker3D
	if _trophy_shelf == null:
		_trophy_shelf = get_node_or_null(trophy_shelf_path) as TrophyShelfController
	if _card_showcase == null:
		_card_showcase = get_node_or_null(card_showcase_path) as DeskCardShowcase


func _spawn_gem_mint_sparks() -> void:
	var scale_mult: float = 1.0
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		scale_mult = app_settings.get_particle_scale()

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

	var tree: SceneTree = get_tree()
	if tree != null:
		var timer: SceneTreeTimer = tree.create_timer(0.9)
		timer.timeout.connect(func() -> void:
			if is_instance_valid(particles):
				particles.queue_free()
		)


func _emit_help_summary() -> void:
	if not is_active():
		return
	var prot: String = inspected_card.card_inst.protection.to_upper() if inspected_card.card_inst != null else "RAW"
	_emit_summary("Inspección 360° (%s — %s) | Arrastra: girar | Rueda/Z: zoom | C: esquinas | X: Sleeve | T: Toploader" % [
		inspected_card.card_def.name if inspected_card.card_def != null else "Carta",
		prot,
	])


func _on_card_removed_from_world(uid: String) -> void:
	if is_prospect_preview or uid.is_empty():
		return
	var matches_uid: bool = (
		(_inspected_uid == uid)
		or (inspected_card != null and is_instance_valid(inspected_card) and inspected_card.card_inst != null and inspected_card.card_inst.instance_uid == uid)
	)
	if matches_uid:
		var card: Card3D = inspected_card
		_kill_card_tween()
		_kill_flip_tween()
		_is_dragging_rotate = false
		_is_dragging_pan = false
		inspected_card = null
		_inspected_uid = ""
		set_process(false)
		_came_from_shelf_slot = -1
		centering_guide_enabled = false
		zoom_ratio = 0.0
		pan_offset = Vector2.ZERO
		corner_cycle_index = 0
		if card != null and is_instance_valid(card):
			if card.get_parent() != null:
				card.get_parent().remove_child(card)
			if DisplayServer.get_name() == "headless":
				card.free()
			else:
				card.queue_free()
		_emit_grading_closed()
		_emit_inspection_state()


func _emit_summary(text: String) -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("card_summary_changed", text)
