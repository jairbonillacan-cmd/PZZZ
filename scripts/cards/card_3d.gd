class_name Card3D
extends StaticBody3D
## Representación 3D física e interactiva de una CardInstance sobre la mesa.

const FLIP_DURATION: float = 0.30
const FLIP_LIFT_HEIGHT: float = 0.036
const HOVER_LIFT: float = 0.014
const MAX_TILT_RAD: float = 0.279253 # deg_to_rad(16.0)
const HOVER_LERP_SPEED: float = 12.0

static var _shared_edge_mat_std: StandardMaterial3D = null
static var _shared_edge_mat_gold: StandardMaterial3D = null
static var _shared_shape_raw: BoxShape3D = null
static var _shared_shape_slab: BoxShape3D = null

var card_def: CardDefinition = null
var card_inst: CardInstance = null
var mask_texture: ImageTexture = null
var is_face_up: bool = true
var rest_position: Vector3 = Vector3.ZERO

var _mesh_instance: MeshInstance3D = null
var _collision_shape: CollisionShape3D = null
var _sleeve_node: Node3D = null
var _toploader_node: Node3D = null
var _slab_node: Node3D = null
var _slab_front_label_mat: ShaderMaterial = null
var _slab_back_label_mat: ShaderMaterial = null
var _front_mat: ShaderMaterial = null
var _back_mat: ShaderMaterial = null
var _flip_tween: Tween = null
var _glide_tween: Tween = null
var _protection_tween: Tween = null
var _is_initialized: bool = false
var _textures_baked: bool = false

var _is_hovered: bool = false
var _is_flipping: bool = false
var _target_tilt: Vector2 = Vector2.ZERO
var _current_tilt: Vector2 = Vector2.ZERO
var _current_lift: float = 0.0


static func clear_caches() -> void:
	_shared_edge_mat_std = null
	_shared_edge_mat_gold = null
	_shared_shape_raw = null
	_shared_shape_slab = null


func _ready() -> void:
	set_process(false)


func _exit_tree() -> void:
	_is_flipping = false
	_kill_motion_tweens()
	_kill_protection_tween()
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("uv_mode_changed") and events.is_connected("uv_mode_changed", _on_uv_mode_changed):
		events.disconnect("uv_mode_changed", _on_uv_mode_changed)


func _on_uv_mode_changed(is_active: bool) -> void:
	set_uv_blacklight(1.0 if is_active else 0.0)


func set_uv_blacklight(weight: float) -> void:
	var clamped: float = clampf(weight, 0.0, 1.0)
	if _front_mat != null:
		_front_mat.set_shader_parameter("uv_blacklight", clamped)
	if _back_mat != null:
		_back_mat.set_shader_parameter("uv_blacklight", clamped)


func refresh_condition_uniforms() -> void:
	if card_inst == null or card_inst.condition == null:
		return
	CardMaterialFactory.apply_condition_to_material(_front_mat, card_inst.condition)
	CardMaterialFactory.apply_condition_to_material(_back_mat, card_inst.condition)


func unencapsulate_slab() -> void:
	_kill_protection_tween()
	_sync_protection_visibility()
	refresh_condition_uniforms()
	_emit_summary()


func setup(p_def: CardDefinition, p_inst: CardInstance) -> void:
	card_def = p_def
	card_inst = p_inst
	collision_layer = 2
	collision_mask = 0

	_ensure_nodes()

	var cond: CardCondition = card_inst.condition if card_inst != null else CardCondition.new()
	var finish_mode: int = CardMaterialFactory.finish_to_mode(card_inst.finish if card_inst != null else "standard")
	if finish_mode > 0:
		var mkey: String = CardRenderCache.build_mask_key(card_def, cond)
		var cached_mask: ImageTexture = CardRenderCache.get_mask(mkey)
		if cached_mask == null:
			cached_mask = CardMaskGenerator.create_mask_texture(card_def, cond)
			CardRenderCache.put_mask(mkey, cached_mask)
		mask_texture = cached_mask
	else:
		mask_texture = null

	_front_mat = CardMaterialFactory.create_front_material(card_inst, mask_texture)
	_back_mat = CardMaterialFactory.create_back_material(card_inst)
	var edge_mat: StandardMaterial3D = _get_shared_edge_material()

	_mesh_instance.set_surface_override_material(0, _front_mat)
	_mesh_instance.set_surface_override_material(1, _back_mat)
	_mesh_instance.set_surface_override_material(2, edge_mat)
	_sync_uv_from_events()
	_sync_protection_visibility()
	_textures_baked = false

	if is_inside_tree():
		_apply_card_textures()


func _enter_tree() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("uv_mode_changed") and not events.is_connected("uv_mode_changed", _on_uv_mode_changed):
		events.connect("uv_mode_changed", _on_uv_mode_changed)
	_sync_uv_from_events()
	if _is_initialized and card_def != null and not _textures_baked:
		_apply_card_textures()


func _sync_uv_from_events() -> void:
	if not is_inside_tree():
		return
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		var raw_uv: Variant = events.get("uv_blacklight_active")
		if raw_uv is bool:
			set_uv_blacklight(1.0 if (raw_uv as bool) else 0.0)


func _process(delta: float) -> void:
	if _is_flipping:
		return

	var target_lift: float = HOVER_LIFT if _is_hovered else 0.0
	var target_tilt: Vector2 = _target_tilt if _is_hovered else Vector2.ZERO

	if _current_tilt.is_equal_approx(target_tilt) and is_equal_approx(_current_lift, target_lift):
		if not _is_hovered:
			set_process(false)
		return

	var weight: float = clampf(delta * HOVER_LERP_SPEED, 0.0, 1.0)
	_current_tilt = _current_tilt.lerp(target_tilt, weight)
	_current_lift = lerpf(_current_lift, target_lift, weight)
	if _current_tilt.distance_to(target_tilt) < 0.001:
		_current_tilt = target_tilt
	if absf(_current_lift - target_lift) < 0.0002:
		_current_lift = target_lift

	_apply_pose(_current_lift, _current_tilt, 0.0 if is_face_up else PI)
	if not _is_hovered and _current_tilt.is_equal_approx(Vector2.ZERO) and is_zero_approx(_current_lift):
		set_process(false)


func lay_on_table(table_pos: Vector3, face_up: bool = true) -> void:
	_kill_motion_tweens()
	_is_flipping = false
	rest_position = table_pos
	is_face_up = face_up
	_is_hovered = false
	_target_tilt = Vector2.ZERO
	_current_tilt = Vector2.ZERO
	_current_lift = 0.0
	set_process(false)
	_apply_pose(0.0, Vector2.ZERO, 0.0 if is_face_up else PI)


func glide_to_table_slot(
	target_pos: Vector3,
	instant: bool = false,
	face_up: bool = true,
	delay_sec: float = 0.0
) -> void:
	rest_position = target_pos
	is_face_up = face_up
	_is_hovered = false
	_target_tilt = Vector2.ZERO
	_current_tilt = Vector2.ZERO
	_current_lift = 0.0
	_kill_motion_tweens()
	set_process(false)

	if instant or DisplayServer.get_name() == "headless" or not is_inside_tree():
		_is_flipping = false
		lay_on_table(target_pos, is_face_up)
		return

	_is_flipping = true
	var base_lay: Basis = Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0))
	var spin: Basis = Basis.from_euler(Vector3(0.0, 0.0 if is_face_up else PI, 0.0))
	var target_tf: Transform3D = Transform3D(base_lay * spin, target_pos)
	var from_tf: Transform3D = transform

	_glide_tween = create_tween()
	_glide_tween.set_trans(Tween.TRANS_CUBIC)
	_glide_tween.set_ease(Tween.EASE_OUT)
	if delay_sec > 0.0:
		_glide_tween.tween_interval(delay_sec)
	_glide_tween.tween_callback(_play_slide_sound)
	_glide_tween.tween_method(
		func(w: float) -> void:
			transform = TransformAnimator.interpolate_transform(from_tf, target_tf, w),
		0.0,
		1.0,
		0.26
	)
	_glide_tween.finished.connect(_on_glide_finished)


func set_hover_tilt(norm_offset: Vector2, instant: bool = false) -> void:
	_is_hovered = true
	_target_tilt = Vector2(
		clampf(norm_offset.x, -1.0, 1.0),
		clampf(norm_offset.y, -1.0, 1.0)
	)
	if (instant or DisplayServer.get_name() == "headless") and not _is_flipping:
		_current_tilt = _target_tilt
		_current_lift = HOVER_LIFT
		_apply_pose(_current_lift, _current_tilt, 0.0 if is_face_up else PI)
		set_process(false)
	else:
		set_process(true)


func clear_hover_tilt(instant: bool = false) -> void:
	_is_hovered = false
	_target_tilt = Vector2.ZERO
	if (instant or DisplayServer.get_name() == "headless") and not _is_flipping:
		_current_tilt = Vector2.ZERO
		_current_lift = 0.0
		_apply_pose(0.0, Vector2.ZERO, 0.0 if is_face_up else PI)
		set_process(false)
	elif not _current_tilt.is_equal_approx(Vector2.ZERO) or not is_zero_approx(_current_lift):
		set_process(true)


func prepare_for_hand_inspection() -> void:
	_is_hovered = false
	_is_flipping = false
	_target_tilt = Vector2.ZERO
	_current_tilt = Vector2.ZERO
	_current_lift = 0.0
	set_process(false)
	_kill_motion_tweens()


func flip_card(instant: bool = false) -> void:
	var target_face_up: bool = not is_face_up
	is_face_up = target_face_up

	var start_angle: float = PI if target_face_up else 0.0
	var end_angle: float = 0.0 if target_face_up else PI

	_emit_summary()
	_kill_motion_tweens()

	if instant or DisplayServer.get_name() == "headless" or not is_inside_tree():
		_is_flipping = false
		_current_tilt = _target_tilt if _is_hovered else Vector2.ZERO
		_current_lift = HOVER_LIFT if _is_hovered else 0.0
		_apply_pose(_current_lift, _current_tilt, end_angle)
		return

	_is_flipping = true
	_current_tilt = Vector2.ZERO
	set_process(false)
	var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
	if audio != null:
		audio.play_card_flip()
	_flip_tween = create_tween()
	_flip_tween.set_trans(Tween.TRANS_CUBIC)
	_flip_tween.set_ease(Tween.EASE_IN_OUT)
	_flip_tween.tween_method(
		_animate_flip_step.bind(start_angle, end_angle),
		0.0,
		1.0,
		FLIP_DURATION
	)
	_flip_tween.finished.connect(_on_flip_finished)


func get_front_material() -> ShaderMaterial:
	return _front_mat


func get_back_material() -> ShaderMaterial:
	return _back_mat


func set_protection_state(new_state: String, instant: bool = false) -> void:
	if card_inst == null:
		return
	if card_inst.is_graded or card_inst.protection == "slabbed":
		return

	var normalized: String = new_state
	if normalized != "sleeved" and normalized != "toploader":
		normalized = "raw"

	var prev_state: String = card_inst.protection
	if normalized != prev_state:
		var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
		if career != null and career.has_method("try_change_card_protection"):
			var prot_res: Dictionary = career.try_change_card_protection(card_inst, normalized)
			if not bool(prot_res.get("ok", true)):
				var ev: Node = get_node_or_null("/root/GameEvents")
				if ev != null:
					ev.emit_signal("card_summary_changed", str(prot_res.get("reason", "Sin fundas disponibles.")))
				return
		else:
			card_inst.protection = normalized
	else:
		card_inst.protection = normalized
	_kill_protection_tween()
	_sync_protection_visibility()

	if not instant and DisplayServer.get_name() != "headless" and is_inside_tree():
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null and normalized != prev_state and normalized != "raw":
			audio.play_sleeve_slide(normalized == "toploader")
		if normalized == "sleeved" and prev_state == "raw" and _sleeve_node != null:
			_sleeve_node.position = Vector3(0.0, 0.055, 0.0)
			_protection_tween = create_tween()
			_protection_tween.set_trans(Tween.TRANS_CUBIC)
			_protection_tween.set_ease(Tween.EASE_OUT)
			_protection_tween.tween_property(_sleeve_node, "position", Vector3.ZERO, 0.22)
		elif normalized == "toploader" and prev_state != "toploader" and _toploader_node != null:
			_toploader_node.position = Vector3(0.0, 0.060, 0.0)
			_protection_tween = create_tween()
			_protection_tween.set_trans(Tween.TRANS_CUBIC)
			_protection_tween.set_ease(Tween.EASE_OUT)
			_protection_tween.tween_property(_toploader_node, "position", Vector3.ZERO, 0.24)
			if prev_state == "raw" and _sleeve_node != null:
				_sleeve_node.position = Vector3.ZERO

	_emit_summary()


func toggle_sleeve(instant: bool = false) -> String:
	if card_inst == null:
		return "raw"
	if card_inst.is_graded or card_inst.protection == "slabbed":
		return card_inst.protection
	var next_state: String = "sleeved" if card_inst.protection == "raw" else "raw"
	if card_inst.protection == "toploader":
		next_state = "sleeved"
	set_protection_state(next_state, instant)
	return card_inst.protection


func toggle_toploader(instant: bool = false) -> String:
	if card_inst == null:
		return "raw"
	if card_inst.is_graded or card_inst.protection == "slabbed":
		return card_inst.protection
	var next_state: String = "sleeved" if card_inst.protection == "toploader" else "toploader"
	set_protection_state(next_state, instant)
	return card_inst.protection


func encapsulate_in_slab(grading_cfg: Dictionary, instant: bool = false) -> Dictionary:
	if card_def == null or card_inst == null:
		return {}

	var raw_val: float = card_def.get_base_price(card_inst.finish)
	var report: Dictionary = {}
	var was_ungraded: bool = not card_inst.is_graded

	if card_inst.is_graded:
		var effective_cfg: Dictionary = grading_cfg
		var card_db_e: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
		if card_db_e != null and not card_inst.grading_company.is_empty():
			var raw_c: Variant = card_db_e.get_grading_config(card_inst.grading_company)
			if raw_c is Dictionary:
				effective_cfg = raw_c
		var est_existing: float = GradingService.estimate_value_usd(card_inst, card_def, effective_cfg)
		var eval_existing: Dictionary = GradingService.evaluate_condition(card_inst.condition, effective_cfg)
		report = {
			"company_code": card_inst.grading_company if not card_inst.grading_company.is_empty() else str(effective_cfg.get("company_code", "PCA")),
			"company_name": str(effective_cfg.get("company_name", "")),
			"submission_fee_usd": float(effective_cfg.get("submission_fee_usd", 15.0)),
			"liquidity_tier": str(effective_cfg.get("liquidity_tier", "")),
			"grade": card_inst.psa_grade,
			"grade_score": card_inst.grade_score,
			"score_1000": card_inst.score_1000,
			"is_black_label": card_inst.is_black_label,
			"is_pristine": card_inst.is_pristine,
			"is_error_certified": card_inst.is_error_certified,
			"misprint_tag": card_inst.misprint_tag,
			"label": card_inst.grade_label,
			"cert_number": card_inst.cert_number,
			"subgrades": card_inst.subgrade_report.duplicate(true),
			"limiting_factor": str(eval_existing.get("limiting_factor", "")),
			"forensic_findings": eval_existing.get("forensic_findings", []),
			"estimated_value_usd": est_existing,
			"raw_value_usd": raw_val,
		}
	else:
		report = GradingService.apply_grade_to_card(card_inst, grading_cfg)
		var est_new: float = GradingService.estimate_value_usd(card_inst, card_def, grading_cfg)
		report["estimated_value_usd"] = est_new
		report["raw_value_usd"] = raw_val
		if bool(report.get("rejected_authenticity", false)):
			_sync_protection_visibility()
			_emit_summary()
			return report

	_ensure_slab_node()
	_sync_protection_visibility()
	CardProtectionBuilder.apply_slab_company_style(_slab_node, card_inst)
	var est_val: float = float(report.get("estimated_value_usd", raw_val))
	SlabLabelRenderer.build_and_apply_labels(
		self,
		card_def,
		card_inst,
		est_val,
		_slab_front_label_mat,
		_slab_back_label_mat
	)

	_kill_protection_tween()
	if not instant and DisplayServer.get_name() != "headless" and is_inside_tree() and _slab_node != null:
		_slab_node.scale = Vector3(1.12, 1.12, 1.12)
		_protection_tween = create_tween()
		_protection_tween.set_trans(Tween.TRANS_BACK)
		_protection_tween.set_ease(Tween.EASE_OUT)
		_protection_tween.tween_property(_slab_node, "scale", Vector3.ONE, 0.28)

	if was_ungraded:
		var career_g: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
		if career_g != null and career_g.has_method("notify_card_mutated"):
			career_g.notify_card_mutated(card_inst, true)

	_emit_summary()
	return report


func refresh_graded_slab_visuals() -> void:
	if card_def == null or card_inst == null or not card_inst.is_graded:
		return
	_ensure_slab_node()
	_sync_protection_visibility()
	CardProtectionBuilder.apply_slab_company_style(_slab_node, card_inst)

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var co_code: String = card_inst.grading_company if not card_inst.grading_company.is_empty() else "PCA"
	var cfg: Dictionary = card_db.get_grading_config(co_code) if card_db != null else {}
	var est_val: float = GradingService.estimate_value_usd(card_inst, card_def, cfg)
	SlabLabelRenderer.build_and_apply_labels(
		self,
		card_def,
		card_inst,
		est_val,
		_slab_front_label_mat,
		_slab_back_label_mat
	)


func stand_on_shelf(stand_global_tf: Transform3D, instant: bool = false) -> void:
	prepare_for_hand_inspection()
	is_face_up = true
	rest_position = stand_global_tf.origin

	if instant or DisplayServer.get_name() == "headless" or not is_inside_tree():
		if is_inside_tree():
			global_transform = stand_global_tf
		else:
			transform = stand_global_tf
		return

	_is_flipping = true
	_glide_tween = TransformAnimator.tween_global_transform(self, self, stand_global_tf, 0.28)
	_glide_tween.finished.connect(func() -> void: _is_flipping = false)


func get_summary_text() -> String:
	if card_def == null or card_inst == null:
		return "Carta desconocida"
	if card_inst.is_graded:
		var co: String = card_inst.grading_company if not card_inst.grading_company.is_empty() else "PCA"
		return "%s — %s %s (#%s)" % [
			card_def.name,
			co,
			card_inst.grade_label,
			card_inst.cert_number,
		]
	var side_label: String = "Frente" if is_face_up else "Reverso"
	var finish_label: String = card_inst.finish.to_upper().replace("_", " ")
	var prot_label: String = card_inst.protection.to_upper()
	if prot_label == "SLEEVED":
		prot_label = "SLEEVE"
	return "%s (%s) — %s | Protección: %s | [%s]" % [
		card_def.name,
		card_def.collector_number,
		finish_label,
		prot_label,
		side_label,
	]


func _ensure_nodes() -> void:
	if _is_initialized:
		return
	_is_initialized = true

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "CardMesh"
	_mesh_instance.mesh = CardMeshBuilder.get_shared_card_mesh()
	add_child(_mesh_instance)

	_sleeve_node = CardProtectionBuilder.create_penny_sleeve_node()
	_sleeve_node.visible = false
	add_child(_sleeve_node)

	_toploader_node = CardProtectionBuilder.create_toploader_node()
	_toploader_node.visible = false
	add_child(_toploader_node)

	_ensure_shared_shapes()
	_collision_shape = CollisionShape3D.new()
	_collision_shape.name = "CardCollision"
	_collision_shape.shape = _shared_shape_raw
	add_child(_collision_shape)


func _ensure_slab_node() -> void:
	if _slab_node != null and is_instance_valid(_slab_node):
		return
	_slab_node = CardProtectionBuilder.create_cgs_slab_node()
	_slab_node.visible = false
	add_child(_slab_node)
	var label_front: MeshInstance3D = _slab_node.get_node_or_null("LabelPlate/LabelFront") as MeshInstance3D
	if label_front != null:
		_slab_front_label_mat = label_front.get_surface_override_material(0) as ShaderMaterial
	var label_back: MeshInstance3D = _slab_node.get_node_or_null("LabelPlate/LabelBack") as MeshInstance3D
	if label_back != null:
		_slab_back_label_mat = label_back.get_surface_override_material(0) as ShaderMaterial


func _ensure_shared_shapes() -> void:
	if _shared_shape_raw == null:
		_shared_shape_raw = BoxShape3D.new()
		_shared_shape_raw.size = Vector3(CardMeshBuilder.CARD_WIDTH, CardMeshBuilder.CARD_HEIGHT, 0.005)
	if _shared_shape_slab == null:
		_shared_shape_slab = BoxShape3D.new()
		_shared_shape_slab.size = Vector3(0.098, 0.160, 0.0072)


func _get_shared_edge_material() -> StandardMaterial3D:
	if _shared_edge_mat_std == null:
		_shared_edge_mat_std = StandardMaterial3D.new()
		_shared_edge_mat_std.roughness = 0.65
		_shared_edge_mat_std.albedo_color = Color("#ECE8DF")
	if _shared_edge_mat_gold == null:
		_shared_edge_mat_gold = StandardMaterial3D.new()
		_shared_edge_mat_gold.roughness = 0.45
		_shared_edge_mat_gold.metallic = 0.55
		_shared_edge_mat_gold.albedo_color = Color("#E5B84B")
	if card_inst != null and card_inst.finish == "gold_etched":
		return _shared_edge_mat_gold
	return _shared_edge_mat_std


func _sync_protection_visibility() -> void:
	if _sleeve_node == null or _toploader_node == null:
		return
	var prot: String = card_inst.protection if card_inst != null else "raw"
	var is_slabbed: bool = (prot == "slabbed") or (card_inst != null and card_inst.is_graded)

	if is_slabbed:
		_ensure_slab_node()
	if _slab_node != null:
		_slab_node.visible = is_slabbed
		_slab_node.scale = Vector3.ONE
	_sleeve_node.visible = (not is_slabbed) and (prot == "sleeved" or prot == "toploader")
	_toploader_node.visible = (not is_slabbed) and (prot == "toploader")
	_sleeve_node.position = Vector3.ZERO
	_toploader_node.position = Vector3.ZERO

	if _collision_shape != null:
		_ensure_shared_shapes()
		if is_slabbed:
			_collision_shape.shape = _shared_shape_slab
			_collision_shape.position = Vector3(0.0, SlabMeshBuilder.SLAB_CENTER_Y, 0.0)
		else:
			_collision_shape.shape = _shared_shape_raw
			_collision_shape.position = Vector3.ZERO


func _apply_card_textures() -> void:
	if _textures_baked or card_def == null or card_inst == null:
		return
	_textures_baked = true
	CardFaceRenderer.build_and_apply_textures(self, card_def, card_inst, _front_mat, _back_mat)
	if card_inst.is_graded:
		refresh_graded_slab_visuals()


func _play_slide_sound() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
	if audio != null:
		audio.play_card_slide(randf_range(0.95, 1.08))


func _animate_flip_step(t: float, start_angle: float, end_angle: float) -> void:
	var angle: float = lerpf(start_angle, end_angle, t)
	var lift: float = sin(t * PI) * FLIP_LIFT_HEIGHT + (HOVER_LIFT if _is_hovered else 0.0)
	_apply_pose(lift, Vector2.ZERO, angle)


func _on_flip_finished() -> void:
	_is_flipping = false
	_current_lift = HOVER_LIFT if _is_hovered else 0.0
	_apply_pose(_current_lift, Vector2.ZERO, 0.0 if is_face_up else PI)
	if _is_hovered:
		set_process(true)


func _on_glide_finished() -> void:
	_is_flipping = false
	lay_on_table(rest_position, is_face_up)


func _apply_pose(lift: float, tilt: Vector2, y_angle: float) -> void:
	position = rest_position + Vector3(0.0, lift, 0.0)
	var base_lay: Basis = Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0))
	var spin: Basis = Basis.from_euler(Vector3(0.0, y_angle, 0.0))
	var pitch: float = tilt.y * MAX_TILT_RAD
	var roll: float = -tilt.x * MAX_TILT_RAD
	var tilt_basis: Basis = Basis.from_euler(Vector3(pitch, 0.0, roll))
	transform.basis = tilt_basis * base_lay * spin


func _kill_motion_tweens() -> void:
	_kill_flip_tween()
	_kill_glide_tween()


func _kill_flip_tween() -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	_flip_tween = null


func _kill_glide_tween() -> void:
	if _glide_tween != null and _glide_tween.is_valid():
		_glide_tween.kill()
	_glide_tween = null


func _kill_protection_tween() -> void:
	if _protection_tween != null and _protection_tween.is_valid():
		_protection_tween.kill()
	_protection_tween = null
	if _sleeve_node != null and is_instance_valid(_sleeve_node):
		_sleeve_node.position = Vector3.ZERO
	if _toploader_node != null and is_instance_valid(_toploader_node):
		_toploader_node.position = Vector3.ZERO
	if _slab_node != null and is_instance_valid(_slab_node):
		_slab_node.scale = Vector3.ONE


func _emit_summary() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("card_summary_changed", get_summary_text())
