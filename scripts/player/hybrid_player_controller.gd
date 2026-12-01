class_name HybridPlayerController
extends CharacterBody3D
## Controlador primera persona natural (inercia, sprint, agacharse, head-bob, giro 1:1) + transición suave a DeskStationController.

enum Mode {
	FREE_ROAM,
	TRANSITIONING,
	DESK_STATION,
}

enum StationView {
	OVERVIEW,
	MAT_CLOSEUP,
	TROPHY_SHELF,
}

const INTERACT_COLLISION_MASK: int = 2
const GRAVITY: float = 18.0
const STATION_CAMERA_FOV: float = 62.0
const MAX_PITCH_DEG: float = 85.0

@export var interaction_distance: float = 2.15
@export var transition_duration: float = 0.38

@export var head_pivot_path: NodePath = ^"HeadPivot"
@export var camera_path: NodePath = ^"HeadPivot/Camera3D"
@export var desk_station_path: NodePath = ^"../DeskStation"

var current_mode: Mode = Mode.FREE_ROAM
var current_view: StationView = StationView.OVERVIEW

var _head_pivot: Node3D = null
var _camera: Camera3D = null
var _desk_station: DeskStationController = null
var _motion_rig: FpsMotionRig = FpsMotionRig.new()

var _pitch: float = -0.08
var _active_tween: Tween = null
var _fov_tween: Tween = null
var _current_target: Object = null
var _pending_open_pack: bool = false
var _settings_open: bool = false
var _visual_body_pos: Vector3 = Vector3.ZERO
var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_time_left: float = 0.0
var _last_prompt_text: String = ""
var _last_prompt_visible: bool = false


func _ready() -> void:
	_head_pivot = get_node_or_null(head_pivot_path) as Node3D
	_camera = get_node_or_null(camera_path) as Camera3D
	_desk_station = get_node_or_null(desk_station_path) as DeskStationController

	_visual_body_pos = global_position
	if _head_pivot != null:
		_pitch = clampf(_head_pivot.rotation.x, deg_to_rad(-MAX_PITCH_DEG), deg_to_rad(MAX_PITCH_DEG))
		_head_pivot.position = Vector3(0.0, FpsMotionRig.STAND_EYE_Y, 0.0)
	if _camera != null:
		_camera.fov = _get_free_roam_fov()

	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.connect("camera_shake_requested", _on_camera_shake_requested)
		events.connect("shelf_placement_changed", _on_shelf_placement_changed)
		events.connect("settings_changed", _on_settings_changed)
		events.connect("settings_modal_toggled", _on_settings_modal_toggled)

	_apply_mouse_mode_for_state(Mode.FREE_ROAM)
	_emit_station_state()


func _process(delta: float) -> void:
	if _camera == null:
		return

	if current_mode == Mode.FREE_ROAM:
		# Seguimiento visual suave desacoplado del tick de física (evita tirones en monitores 120–240Hz)
		if _is_headless():
			_visual_body_pos = global_position
		else:
			var smooth_w: float = 1.0 - exp(-28.0 * delta)
			_visual_body_pos = _visual_body_pos.lerp(global_position, smooth_w)

		if _head_pivot != null:
			var target_head_global: Vector3 = _visual_body_pos + Vector3(0.0, _motion_rig.eye_height, 0.0)
			_head_pivot.global_position = target_head_global
			_head_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
		_camera.position = _motion_rig.head_offset
		_camera.rotation = Vector3(0.0, 0.0, _motion_rig.strafe_roll)
		var target_fov: float = _get_free_roam_fov() + _motion_rig.fov_offset
		_camera.fov = lerpf(_camera.fov, target_fov, 1.0 - exp(-10.0 * delta))

	if _is_headless():
		return

	if _shake_time_left > 0.0:
		_shake_time_left = maxf(0.0, _shake_time_left - delta)
		var decay: float = _shake_time_left / maxf(_shake_duration, 0.001)
		var amp: float = _shake_intensity * decay
		_camera.h_offset = randf_range(-amp, amp)
		_camera.v_offset = randf_range(-amp, amp)
	elif _camera.h_offset != 0.0 or _camera.v_offset != 0.0:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_settings"):
		set_settings_open(not _settings_open)
		return

	if _settings_open:
		if event.is_action_pressed("station_exit"):
			set_settings_open(false)
		return

	if current_mode == Mode.FREE_ROAM:
		_handle_free_roam_input(event)
	elif current_mode == Mode.DESK_STATION:
		_handle_desk_station_input(event)


func _physics_process(delta: float) -> void:
	if current_mode == Mode.FREE_ROAM and not _settings_open:
		_process_free_roam_movement(delta)
		_update_center_raycast()
	else:
		velocity = Vector3.ZERO
		_motion_rig.horizontal_velocity = Vector2.ZERO
		_set_prompt("", false)


func is_settings_open() -> bool:
	return _settings_open


func set_settings_open(open: bool) -> void:
	if _settings_open == open:
		return
	_settings_open = open
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("settings_modal_toggled", _settings_open)
	if not _is_headless():
		if _settings_open:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			_apply_mouse_mode_for_state(current_mode)


func apply_look_delta(delta_px: Vector2) -> void:
	var sens: float = _get_mouse_sensitivity()
	rotate_y(-delta_px.x * sens)
	_pitch = clampf(
		_pitch - delta_px.y * sens,
		deg_to_rad(-MAX_PITCH_DEG),
		deg_to_rad(MAX_PITCH_DEG)
	)
	if _head_pivot != null:
		_head_pivot.rotation.x = _pitch


func get_pitch_rad() -> float:
	return _pitch


func enter_desk_station(instant: bool = false) -> void:
	if current_mode == Mode.DESK_STATION or current_mode == Mode.TRANSITIONING:
		return
	_resolve_station()

	var use_instant: bool = instant or _is_headless()
	current_view = StationView.OVERVIEW
	_set_prompt("", false)
	_apply_mouse_mode_for_state(Mode.DESK_STATION)

	var target_anchor: Marker3D = _desk_station.get_anchor_for_view(int(StationView.OVERVIEW)) if _desk_station != null else null
	if target_anchor == null or _camera == null or use_instant:
		if target_anchor != null and _camera != null:
			_camera.global_transform = target_anchor.global_transform
			_camera.fov = STATION_CAMERA_FOV
		current_mode = Mode.DESK_STATION
		_emit_station_state()
		return

	current_mode = Mode.TRANSITIONING
	_kill_active_tween()
	_active_tween = TransformAnimator.tween_global_transform(self, _camera, target_anchor.global_transform, transition_duration)
	_active_tween.finished.connect(_on_enter_station_finished)
	_tween_camera_fov(STATION_CAMERA_FOV, transition_duration)


func exit_desk_station(instant: bool = false) -> void:
	if current_mode == Mode.FREE_ROAM:
		return
	_resolve_station()

	_pending_open_pack = false
	if _desk_station != null:
		_desk_station.end_active_subflows_instant()

	var use_instant: bool = instant or _is_headless()
	_set_prompt("", false)
	_visual_body_pos = global_position
	var free_fov: float = _get_free_roam_fov()

	if _head_pivot == null or _camera == null or use_instant:
		if _camera != null:
			_camera.transform = Transform3D.IDENTITY
			_camera.fov = free_fov
		current_mode = Mode.FREE_ROAM
		current_view = StationView.OVERVIEW
		_apply_mouse_mode_for_state(Mode.FREE_ROAM)
		_emit_station_state()
		return

	_head_pivot.global_position = global_position + Vector3(0.0, _motion_rig.eye_height, 0.0)
	_head_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
	current_mode = Mode.TRANSITIONING
	_kill_active_tween()
	_active_tween = TransformAnimator.tween_global_transform(self, _camera, _head_pivot.global_transform, transition_duration)
	_active_tween.finished.connect(_on_exit_station_finished)
	_tween_camera_fov(free_fov, transition_duration)


func set_station_view(view: StationView, instant: bool = false) -> void:
	if current_mode != Mode.DESK_STATION:
		return
	_resolve_station()

	if view == StationView.TROPHY_SHELF and _desk_station != null:
		_desk_station.clear_hovered_card()
	current_view = view
	_emit_station_state()

	var target_anchor: Marker3D = _desk_station.get_anchor_for_view(int(view)) if _desk_station != null else null
	if target_anchor == null or _camera == null:
		return

	if instant or _is_headless():
		_kill_active_tween()
		_camera.global_transform = target_anchor.global_transform
		_camera.fov = STATION_CAMERA_FOV
		return

	_kill_active_tween()
	_active_tween = TransformAnimator.tween_global_transform(self, _camera, target_anchor.global_transform, transition_duration * 0.85)


func toggle_desk_lamp() -> void:
	_resolve_station()
	if _desk_station != null:
		_desk_station.toggle_lamp()


func deal_sample_pack(custom_seed: int = -1) -> void:
	_resolve_station()
	if _desk_station != null:
		_desk_station.deal_sample_pack(custom_seed)


func start_booster_pack(custom_seed: int = -1, instant: bool = false) -> void:
	_resolve_station()
	if _desk_station == null:
		return
	if current_mode == Mode.FREE_ROAM:
		if instant or _is_headless():
			enter_desk_station(true)
			set_station_view(StationView.MAT_CLOSEUP, true)
			_desk_station.start_pack_opening(custom_seed, true)
		else:
			_pending_open_pack = true
			enter_desk_station(false)
		return
	if current_mode == Mode.DESK_STATION:
		set_station_view(StationView.MAT_CLOSEUP, instant)
		_desk_station.start_pack_opening(custom_seed, instant)


func inspect_card_in_hand(card: Card3D, instant: bool = false) -> void:
	_resolve_station()
	if card == null or _desk_station == null:
		return
	if current_mode == Mode.DESK_STATION:
		if _desk_station.is_pack_active():
			return
		set_station_view(StationView.MAT_CLOSEUP, instant)
		_desk_station.begin_card_inspection(card, instant)


func get_view_display_name() -> String:
	_resolve_station()
	if _desk_station != null:
		return _desk_station.get_view_display_name(int(current_view))
	return "General"


func _handle_free_roam_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if _is_headless() or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var delta_px: Vector2 = motion.screen_relative if not motion.screen_relative.is_zero_approx() else motion.relative
			apply_look_delta(delta_px)
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if not _is_headless() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
				return
			_interact_with_target(_current_target)
			return

	if event.is_action_pressed("interact"):
		_interact_with_target(_current_target)
	elif event.is_action_pressed("toggle_lamp"):
		toggle_desk_lamp()
	elif event.is_action_pressed("station_exit"):
		set_settings_open(true)


func _handle_desk_station_input(event: InputEvent) -> void:
	_resolve_station()
	if _desk_station == null:
		return

	if _desk_station.is_inspecting():
		_desk_station.handle_inspection_input(event)
		return

	if event.is_action_pressed("station_exit"):
		exit_desk_station()
		return
	if event.is_action_pressed("toggle_lamp"):
		toggle_desk_lamp()
		return

	if _desk_station.is_pack_active():
		_desk_station.handle_pack_input(event, _camera)
		return

	if event.is_action_pressed("open_pack"):
		start_booster_pack()
		return
	if event.is_action_pressed("inspect_card") or event.is_action_pressed("interact"):
		var hov: Card3D = _desk_station.get_hovered_card()
		if hov != null:
			inspect_card_in_hand(hov)
			return
	if event.is_action_pressed("cam_preset_1"):
		set_station_view(StationView.OVERVIEW)
		return
	if event.is_action_pressed("cam_preset_2"):
		set_station_view(StationView.MAT_CLOSEUP)
		return
	if event.is_action_pressed("cam_preset_3"):
		set_station_view(StationView.TROPHY_SHELF)
		return
	if event.is_action_pressed("deal_sample"):
		deal_sample_pack()
		return

	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		_desk_station.update_hover(_camera, motion.position, get_rid())
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				var r_card: Card3D = _desk_station.handle_right_click(_camera, mb.position, get_rid())
				if r_card != null:
					inspect_card_in_hand(r_card)
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				var res: Dictionary = _desk_station.handle_left_click(_camera, mb.position, mb.double_click, int(current_view), get_rid())
				var act: String = str(res.get("action", ""))
				if act == "inspect":
					var raw_c: Variant = res.get("card", null)
					if raw_c is Card3D:
						inspect_card_in_hand(raw_c)
				elif act == "start_pack":
					start_booster_pack()
				elif act == "set_view":
					set_station_view(int(res.get("view", int(StationView.OVERVIEW))) as StationView)


func _process_free_roam_movement(delta: float) -> void:
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_dir_3d: Vector3 = transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)
	var is_sprinting: bool = Input.is_action_pressed("move_sprint")
	var is_crouching: bool = Input.is_action_pressed("move_crouch")
	var bob_enabled: bool = _is_head_bob_enabled()

	var res: Dictionary = _motion_rig.step_motion(
		delta,
		Vector2(move_dir_3d.x, move_dir_3d.z),
		input_vec.x,
		is_sprinting,
		is_crouching,
		is_on_floor(),
		bob_enabled
	)
	var raw_vel: Variant = res.get("velocity_xz", Vector2.ZERO)
	var vel_xz: Vector2 = raw_vel if raw_vel is Vector2 else Vector2.ZERO
	velocity.x = vel_xz.x
	velocity.z = vel_xz.y

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	if bool(res.get("step_triggered", false)) and not _is_headless():
		var audio: Node = get_node_or_null("/root/DeskAudio")
		if audio != null:
			var on_rug: bool = absf(global_position.x) <= 1.25 and global_position.z >= -1.25 and global_position.z <= 0.55
			audio.call("play_footstep", on_rug)


func _update_center_raycast() -> void:
	if _camera == null or get_world_3d() == null:
		return

	var origin: Vector3 = _camera.global_position
	var forward: Vector3 = -_camera.global_transform.basis.z
	var hit: Dictionary = _cast_interact_ray(origin, origin + forward * interaction_distance)
	if hit.is_empty():
		_current_target = null
		_set_prompt("", false)
		return

	var collider: Variant = hit.get("collider", null)
	if collider is DeskLamp:
		var lamp: DeskLamp = collider
		_current_target = lamp
		_set_prompt(lamp.get_prompt_text(), true)
	elif collider is PackDispenser:
		var dispenser: PackDispenser = collider
		_current_target = dispenser
		_set_prompt(dispenser.get_prompt_text(), true)
	elif collider is Card3D or collider is StationZone:
		_current_target = collider
		_set_prompt("[E / Clic] Sentarse en el escritorio", true)
	else:
		_current_target = null
		_set_prompt("", false)


func _cast_interact_ray(from_pos: Vector3, to_pos: Vector3) -> Dictionary:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space_state == null:
		return {}
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_pos, to_pos)
	query.collision_mask = INTERACT_COLLISION_MASK
	query.exclude = [get_rid()]
	return space_state.intersect_ray(query)


func _interact_with_target(target: Object) -> void:
	if target == null:
		return
	if target is DeskLamp:
		var lamp: DeskLamp = target
		lamp.interact()
	elif target is PackDispenser:
		start_booster_pack()
	elif target is Card3D or target is StationZone:
		enter_desk_station()


func _resolve_station() -> void:
	if _desk_station == null:
		_desk_station = get_node_or_null(desk_station_path) as DeskStationController


func _on_enter_station_finished() -> void:
	current_mode = Mode.DESK_STATION
	_emit_station_state()
	if _pending_open_pack:
		_pending_open_pack = false
		start_booster_pack()


func _on_exit_station_finished() -> void:
	if _camera != null:
		_camera.transform = Transform3D.IDENTITY
		_camera.fov = _get_free_roam_fov()
	_visual_body_pos = global_position
	current_mode = Mode.FREE_ROAM
	current_view = StationView.OVERVIEW
	_apply_mouse_mode_for_state(Mode.FREE_ROAM)
	_emit_station_state()


func _on_settings_changed() -> void:
	if _camera != null and current_mode == Mode.FREE_ROAM:
		_camera.fov = _get_free_roam_fov()


func _on_settings_modal_toggled(is_open: bool) -> void:
	_settings_open = is_open
	if not _is_headless():
		if _settings_open:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			_apply_mouse_mode_for_state(current_mode)


func _tween_camera_fov(target_fov: float, duration: float) -> void:
	if _camera == null:
		return
	if _fov_tween != null and _fov_tween.is_valid():
		_fov_tween.kill()
	_fov_tween = create_tween()
	_fov_tween.set_trans(Tween.TRANS_CUBIC)
	_fov_tween.set_ease(Tween.EASE_OUT)
	_fov_tween.tween_property(_camera, "fov", target_fov, duration)


func _kill_active_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	if _fov_tween != null and _fov_tween.is_valid():
		_fov_tween.kill()
	_fov_tween = null


func _apply_mouse_mode_for_state(target_mode: Mode) -> void:
	if _is_headless() or _settings_open:
		return
	if target_mode == Mode.FREE_ROAM:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _get_mouse_sensitivity() -> float:
	var app_settings: Node = get_node_or_null("/root/AppSettings")
	if app_settings != null:
		var val: Variant = app_settings.get("mouse_sensitivity")
		if val is float or val is int:
			return float(val)
	return 0.0022


func _get_free_roam_fov() -> float:
	var app_settings: Node = get_node_or_null("/root/AppSettings")
	if app_settings != null:
		var val: Variant = app_settings.get("fps_fov")
		if val is float or val is int:
			return float(val)
	return 72.0


func _is_head_bob_enabled() -> bool:
	var app_settings: Node = get_node_or_null("/root/AppSettings")
	if app_settings != null:
		var val: Variant = app_settings.get("head_bob_enabled")
		if val is bool:
			return val
	return true


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _set_prompt(text: String, is_vis: bool) -> void:
	if text == _last_prompt_text and is_vis == _last_prompt_visible:
		return
	_last_prompt_text = text
	_last_prompt_visible = is_vis
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("interaction_prompt_changed", text, is_vis)


func _emit_station_state() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		var in_station: bool = current_mode == Mode.DESK_STATION
		events.emit_signal("station_mode_changed", in_station, get_view_display_name())


func _on_camera_shake_requested(intensity: float, duration: float) -> void:
	if _is_headless():
		return
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(duration, 0.05)
	_shake_time_left = maxf(_shake_time_left, duration)


func _on_shelf_placement_changed(placed_on_shelf: bool) -> void:
	if current_mode != Mode.DESK_STATION:
		return
	if placed_on_shelf:
		set_station_view(StationView.TROPHY_SHELF)
	else:
		set_station_view(StationView.MAT_CLOSEUP)
