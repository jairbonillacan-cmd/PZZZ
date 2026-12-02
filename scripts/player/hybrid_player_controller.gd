class_name HybridPlayerController
extends CharacterBody3D
## Controlador primera persona pulido (interpolación física exacta, enfoque POV, agachado dinámico, inercia de giro y paralaje en estación).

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

const WORLD_COLLISION_MASK: int = 1
const INTERACT_COLLISION_MASK: int = 2
const GRAVITY: float = 18.0
const STATION_CAMERA_FOV: float = 62.0
const MIN_FOCUS_FOV: float = 42.0
const MAX_PITCH_DEG: float = 85.0
const STAND_CAPSULE_HEIGHT: float = 1.74
const CROUCH_CAPSULE_HEIGHT: float = 1.12
const MAX_LOOK_LAG_RAD: float = 0.028 # ~1.6 grados
const MAX_TURN_ROLL_RAD: float = 0.0115 # ~0.66 grados
const MAX_MOUSE_EVENT_DELTA_PX: float = 320.0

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
var _collision_shape: CollisionShape3D = null
var _player_capsule: CapsuleShape3D = null
var _motion_rig: FpsMotionRig = FpsMotionRig.new()

var _pitch: float = -0.08
var _active_tween: Tween = null
var _fov_tween: Tween = null
var _current_target: Object = null
var _pending_open_pack: bool = false
var _pending_open_pack_seed: int = -1
var _transition_target_mode: Mode = Mode.FREE_ROAM
var _settings_open: bool = false
var _phone_open: bool = false
var _binder_open: bool = false
var _market_open: bool = false
var _shipping_open: bool = false
var _convention_open: bool = false
var _main_menu_open: bool = false
var _in_convention_camera: bool = false
var _in_forum_roam: bool = false
var _has_saved_studio_pose: bool = false
var _saved_studio_pos: Vector3 = Vector3.ZERO
var _saved_studio_rot_y: float = 0.0
var _saved_studio_pitch: float = -0.08
var _pre_convention_cam_tf: Transform3D = Transform3D.IDENTITY
var _pre_convention_fov: float = 70.0

var _cached_is_headless: bool = false
var _cached_mouse_sens: float = 0.0022
var _cached_fps_fov: float = 70.0
var _cached_head_bob: bool = true
var _cached_cam_smooth: bool = true
var _cached_invert_y: bool = false
var _ray_query: PhysicsRayQueryParameters3D = null
var _parallax_settled: bool = true

var _prev_physics_pos: Vector3 = Vector3.ZERO
var _curr_physics_pos: Vector3 = Vector3.ZERO
var _visual_body_pos: Vector3 = Vector3.ZERO

var _look_yaw_lag: float = 0.0
var _look_pitch_lag: float = 0.0
var _yaw_vel_smooth: float = 0.0
var _turn_roll: float = 0.0
var _skip_next_mouse_motion: bool = false

var _is_focus_zooming: bool = false
var _focus_weight: float = 0.0
var _crouch_toggled: bool = false
var _was_crouching: bool = false

var _station_cursor_norm: Vector2 = Vector2.ZERO
var _station_parallax_pos: Vector3 = Vector3.ZERO
var _station_parallax_rot: Vector3 = Vector3.ZERO
var _station_idle_phase: float = 0.0

var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_time_left: float = 0.0
var _shake_phase: float = 0.0
var _shake_roll: float = 0.0

var _last_prompt_text: String = ""
var _last_prompt_visible: bool = false


func _ready() -> void:
	_cached_is_headless = (DisplayServer.get_name() == "headless")
	_refresh_cached_settings()
	_ray_query = PhysicsRayQueryParameters3D.new()
	_ray_query.exclude = [get_rid()]

	_head_pivot = get_node_or_null(head_pivot_path) as Node3D
	_camera = get_node_or_null(camera_path) as Camera3D
	_desk_station = get_node_or_null(desk_station_path) as DeskStationController
	_collision_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D

	if _collision_shape != null and _collision_shape.shape is CapsuleShape3D:
		var dup_shape: CapsuleShape3D = (_collision_shape.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		_collision_shape.shape = dup_shape
		_player_capsule = dup_shape

	floor_snap_length = 0.15
	floor_constant_speed = true
	wall_min_slide_angle = deg_to_rad(10.0)

	_prev_physics_pos = global_position
	_curr_physics_pos = global_position
	_visual_body_pos = global_position

	if _head_pivot != null:
		_pitch = clampf(_head_pivot.rotation.x, deg_to_rad(-MAX_PITCH_DEG), deg_to_rad(MAX_PITCH_DEG))
		_head_pivot.position = Vector3(0.0, FpsMotionRig.STAND_EYE_Y, 0.0)
	if _camera != null:
		_camera.fov = _get_free_roam_fov()
		_camera.near = 0.03

	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.connect("camera_shake_requested", _on_camera_shake_requested)
		events.connect("shelf_placement_changed", _on_shelf_placement_changed)
		events.connect("settings_changed", _on_settings_changed)
		events.connect("settings_modal_toggled", _on_settings_modal_toggled)
		events.connect("binder_modal_toggled", _on_binder_modal_toggled)
		events.connect("market_modal_toggled", _on_market_modal_toggled)
		events.connect("shipping_modal_toggled", _on_shipping_modal_toggled)
		events.connect("convention_modal_toggled", _on_convention_modal_toggled)
		if events.has_signal("main_menu_toggled"):
			events.connect("main_menu_toggled", _on_main_menu_modal_toggled)
		if events.has_signal("phone_toggled"):
			events.connect("phone_toggled", _on_phone_toggled)

	_apply_mouse_mode_for_state(Mode.FREE_ROAM)
	_emit_station_state()


func _exit_tree() -> void:
	_kill_active_tween()
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		var pairs: Array[Array] = [
			["camera_shake_requested", _on_camera_shake_requested],
			["shelf_placement_changed", _on_shelf_placement_changed],
			["settings_changed", _on_settings_changed],
			["settings_modal_toggled", _on_settings_modal_toggled],
			["binder_modal_toggled", _on_binder_modal_toggled],
			["market_modal_toggled", _on_market_modal_toggled],
			["shipping_modal_toggled", _on_shipping_modal_toggled],
			["convention_modal_toggled", _on_convention_modal_toggled],
			["main_menu_toggled", _on_main_menu_modal_toggled],
			["phone_toggled", _on_phone_toggled],
		]
		for pair: Array in pairs:
			var sig: String = str(pair[0])
			var cb: Callable = pair[1] as Callable
			if events.has_signal(sig) and events.is_connected(sig, cb):
				events.disconnect(sig, cb)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_is_focus_zooming = false
		_resolve_station()
		if _desk_station != null:
			_desk_station.cancel_active_drags()


func _process(delta: float) -> void:
	if _camera == null:
		return

	_update_camera_shake(delta)

	if _in_convention_camera:
		return

	if current_mode == Mode.FREE_ROAM:
		var target_focus: float = 1.0 if (_is_focus_zooming and not is_any_modal_open()) else 0.0
		_focus_weight = lerpf(_focus_weight, target_focus, 1.0 - exp(-12.0 * delta))

		if _is_headless():
			_visual_body_pos = global_position
		else:
			if global_position.distance_squared_to(_curr_physics_pos) > 0.0001:
				_prev_physics_pos = global_position
				_curr_physics_pos = global_position
				_visual_body_pos = global_position
			else:
				var alpha: float = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
				_visual_body_pos = _prev_physics_pos.lerp(_curr_physics_pos, alpha)

		if not _is_headless() and _is_camera_smoothing_enabled():
			var lag_decay: float = exp(-46.0 * delta)
			_look_yaw_lag *= lag_decay
			_look_pitch_lag *= lag_decay
			_yaw_vel_smooth *= exp(-16.0 * delta)
			var bob_mult: float = 1.0 if _is_head_bob_enabled() else 0.0
			var target_turn_roll: float = clampf(_yaw_vel_smooth * 0.0068, -MAX_TURN_ROLL_RAD, MAX_TURN_ROLL_RAD) * bob_mult * lerpf(1.0, 0.35, _focus_weight)
			_turn_roll = lerpf(_turn_roll, target_turn_roll, 1.0 - exp(-14.0 * delta))
		else:
			_look_yaw_lag = 0.0
			_look_pitch_lag = 0.0
			_yaw_vel_smooth = 0.0
			_turn_roll = lerpf(_turn_roll, 0.0, 1.0 - exp(-18.0 * delta))

		if _head_pivot != null:
			var target_head_global: Vector3 = _visual_body_pos + Vector3(0.0, _motion_rig.eye_height + _motion_rig.crouch_dip_y, 0.0)
			_head_pivot.global_position = target_head_global
			var eff_pitch: float = clampf(
				_pitch + _look_pitch_lag + _motion_rig.head_rot_offset.x,
				deg_to_rad(-88.0),
				deg_to_rad(88.0)
			)
			var eff_yaw: float = _look_yaw_lag + _motion_rig.head_rot_offset.y
			_head_pivot.rotation = Vector3(eff_pitch, eff_yaw, 0.0)

		_camera.position = _motion_rig.head_offset
		_camera.rotation = Vector3(0.0, 0.0, _motion_rig.strafe_roll + _motion_rig.head_rot_offset.z + _turn_roll + _shake_roll)

		var target_fov: float = maxf(MIN_FOCUS_FOV, _get_free_roam_fov() + _motion_rig.fov_offset)
		_camera.fov = lerpf(_camera.fov, target_fov, 1.0 - exp(-12.0 * delta))

	elif current_mode == Mode.DESK_STATION and not _is_headless():
		_update_station_parallax(delta)


func _unhandled_input(event: InputEvent) -> void:
	if _main_menu_open:
		return

	# Con el cel en la mano solo se atiende Esc (guardarlo); el resto lo maneja la app.
	if _phone_open:
		if event.is_action_pressed("station_exit"):
			set_phone_open(false)
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_settings"):
		_close_other_modals("settings")
		set_settings_open(not _settings_open)
		return

	if _settings_open:
		if event.is_action_pressed("station_exit"):
			set_settings_open(false)
		return

	if _binder_open:
		if event.is_action_pressed("toggle_binder") or event.is_action_pressed("station_exit"):
			set_binder_open(false)
		return

	if _market_open:
		if event.is_action_pressed("toggle_market") or event.is_action_pressed("station_exit"):
			set_market_open(false)
		return

	if _shipping_open:
		if event.is_action_pressed("toggle_shipping") or event.is_action_pressed("station_exit"):
			set_shipping_open(false)
		return

	_resolve_station()
	if _desk_station != null and _desk_station.is_inspecting():
		_desk_station.handle_inspection_input(event)
		return

	if _convention_open:
		if _in_forum_roam:
			if event.is_action_pressed("fast_rip") or event.is_action_pressed("station_exit"):
				_emit_convention_world_interacted("player_booth", -1)
				return
			if event.is_action_pressed("toggle_binder"):
				set_binder_open(true)
				return
			if event.is_action_pressed("toggle_market") or event.is_action_pressed("toggle_shipping"):
				return
			_handle_free_roam_input(event)
			return
		if _in_convention_camera:
			if event.is_action_pressed("fast_rip"):
				_emit_convention_world_interacted("toggle_roam", -1)
				return
			if event.is_action_pressed("toggle_lamp"):
				toggle_desk_lamp()
				return
			if event.is_action_pressed("toggle_uv"):
				toggle_desk_uv_blacklight()
				return
			if event.is_action_pressed("station_exit"):
				_emit_convention_world_interacted("escape_booth", -1)
				return
			if event is InputEventMouseButton:
				var mb_c: InputEventMouseButton = event
				if mb_c.button_index == MOUSE_BUTTON_LEFT and mb_c.pressed:
					_try_click_convention_card(mb_c.position)
					return
		elif event.is_action_pressed("station_exit"):
			set_convention_open(false)
		return

	if event.is_action_pressed("toggle_binder"):
		if current_mode == Mode.FREE_ROAM:
			set_binder_open(true)
			return
		elif current_mode == Mode.DESK_STATION:
			_resolve_station()
			if _desk_station != null and _desk_station.is_inspecting():
				_desk_station.handle_inspection_input(event)
				return
			if _desk_station == null or not _desk_station.is_pack_active():
				set_binder_open(true)
				return

	if event.is_action_pressed("toggle_market"):
		_resolve_station()
		if current_mode == Mode.FREE_ROAM or (current_mode == Mode.DESK_STATION and (_desk_station == null or (not _desk_station.is_inspecting() and not _desk_station.is_pack_active()))):
			set_market_open(true)
			return

	if event.is_action_pressed("toggle_shipping"):
		_resolve_station()
		if current_mode == Mode.FREE_ROAM or (current_mode == Mode.DESK_STATION and (_desk_station == null or (not _desk_station.is_inspecting() and not _desk_station.is_pack_active()))):
			set_shipping_open(true)
			return

	if current_mode == Mode.FREE_ROAM:
		_handle_free_roam_input(event)
	elif current_mode == Mode.DESK_STATION:
		_handle_desk_station_input(event)


func _physics_process(delta: float) -> void:
	if current_mode == Mode.FREE_ROAM and not is_any_modal_open() and not _in_convention_camera and not _phone_open:
		_prev_physics_pos = global_position
		_process_free_roam_movement(delta)
		_curr_physics_pos = global_position
		_update_center_raycast()
	else:
		velocity = Vector3.ZERO
		_motion_rig.horizontal_velocity = Vector2.ZERO
		_motion_rig.fov_offset = 0.0
		var decay_w: float = 1.0 - exp(-12.0 * delta)
		_motion_rig.strafe_roll = lerpf(_motion_rig.strafe_roll, 0.0, decay_w)
		_motion_rig.head_offset = _motion_rig.head_offset.lerp(Vector3.ZERO, decay_w)
		_motion_rig.head_rot_offset = _motion_rig.head_rot_offset.lerp(Vector3.ZERO, decay_w)
		_prev_physics_pos = global_position
		_curr_physics_pos = global_position
		_current_target = null
		_set_prompt("", false)


func is_any_modal_open() -> bool:
	return _main_menu_open or _settings_open or _binder_open or _market_open or _shipping_open or (_convention_open and not _in_forum_roam)


## El cel no es un modal exclusivo: se abre encima de la convención, el álbum o la estación sin cerrarlos.
func is_phone_open() -> bool:
	return _phone_open


func set_phone_open(open: bool) -> void:
	if _phone_open == open:
		return
	_phone_open = open
	if _phone_open:
		_on_overlay_opened()
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("phone_toggled"):
		events.emit_signal("phone_toggled", _phone_open)
	_sync_modal_mouse_mode()


func _on_overlay_opened() -> void:
	_is_focus_zooming = false
	_pending_open_pack = false
	_pending_open_pack_seed = -1
	_resolve_station()
	if _desk_station != null:
		_desk_station.cancel_active_drags()
		if current_mode == Mode.DESK_STATION and is_any_modal_open():
			_desk_station.clear_hovered_card()


func is_settings_open() -> bool:
	return _settings_open


func set_settings_open(open: bool) -> void:
	if _settings_open == open:
		return
	if open:
		_close_other_modals("settings")
	_settings_open = open
	if _settings_open:
		_is_focus_zooming = false
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("settings_modal_toggled", _settings_open)
	_sync_modal_mouse_mode()


func is_binder_open() -> bool:
	return _binder_open


func set_binder_open(open: bool) -> void:
	if _binder_open == open:
		return
	if open:
		_close_other_modals("binder")
	_binder_open = open
	if _binder_open:
		_is_focus_zooming = false
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("binder_modal_toggled", _binder_open)
	_sync_modal_mouse_mode()


func is_market_open() -> bool:
	return _market_open


func set_market_open(open: bool) -> void:
	if _market_open == open:
		return
	if open:
		_close_other_modals("market")
	_market_open = open
	if _market_open:
		_is_focus_zooming = false
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("market_modal_toggled"):
		events.emit_signal("market_modal_toggled", _market_open)
	_sync_modal_mouse_mode()


func is_shipping_open() -> bool:
	return _shipping_open


func set_shipping_open(open: bool) -> void:
	if _shipping_open == open:
		return
	if open:
		_close_other_modals("shipping")
	_shipping_open = open
	if _shipping_open:
		_is_focus_zooming = false
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("shipping_modal_toggled"):
		events.emit_signal("shipping_modal_toggled", _shipping_open)
	_sync_modal_mouse_mode()


func is_convention_open() -> bool:
	return _convention_open


func is_in_forum_roam() -> bool:
	return _in_forum_roam


func save_studio_pose_if_needed() -> void:
	if _has_saved_studio_pose:
		return
	_has_saved_studio_pose = true
	_saved_studio_pos = global_position
	_saved_studio_rot_y = rotation.y
	_saved_studio_pitch = _pitch


func set_convention_open(open: bool) -> void:
	if _convention_open == open:
		return
	if open:
		_close_other_modals("convention")
	_convention_open = open
	if _convention_open:
		_is_focus_zooming = false
	else:
		if _in_forum_roam or _has_saved_studio_pose:
			restore_studio_from_convention()
		else:
			exit_convention_camera()
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("convention_modal_toggled"):
		events.emit_signal("convention_modal_toggled", _convention_open)
	_sync_modal_mouse_mode()


func enter_convention_forum_roam(spawn_global_pos: Vector3, yaw_rad: float = 0.0) -> void:
	if current_mode != Mode.FREE_ROAM:
		exit_desk_station(true)
	save_studio_pose_if_needed()
	_kill_active_tween()
	_in_convention_camera = false
	_in_forum_roam = true
	_is_focus_zooming = false
	_focus_weight = 0.0
	_crouch_toggled = false
	_was_crouching = false
	_look_yaw_lag = 0.0
	_look_pitch_lag = 0.0
	_yaw_vel_smooth = 0.0
	_turn_roll = 0.0
	velocity = Vector3.ZERO
	_motion_rig.reset()
	_update_capsule_height()

	global_position = spawn_global_pos
	rotation = Vector3(0.0, yaw_rad, 0.0)
	_pitch = -0.06
	_prev_physics_pos = global_position
	_curr_physics_pos = global_position
	_visual_body_pos = global_position
	if _head_pivot != null:
		_head_pivot.global_position = global_position + Vector3(0.0, _motion_rig.eye_height, 0.0)
		_head_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
	if _camera != null:
		_camera.transform = Transform3D.IDENTITY
		_camera.fov = _get_free_roam_fov()
	current_mode = Mode.FREE_ROAM
	_set_prompt("", false)
	_sync_modal_mouse_mode()
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("convention_roam_changed"):
		events.emit_signal("convention_roam_changed", true)


func return_to_convention_booth(anchor: Marker3D) -> void:
	var was_roaming: bool = _in_forum_roam
	_in_forum_roam = false
	_is_focus_zooming = false
	_focus_weight = 0.0
	_set_prompt("", false)
	enter_convention_camera(anchor)
	if was_roaming:
		var events: Node = get_node_or_null("/root/GameEvents")
		if events != null and events.has_signal("convention_roam_changed"):
			events.emit_signal("convention_roam_changed", false)


func restore_studio_from_convention() -> void:
	if not _in_forum_roam and not _in_convention_camera and not _has_saved_studio_pose:
		return
	var was_roaming: bool = _in_forum_roam
	_kill_active_tween()
	_in_forum_roam = false
	_in_convention_camera = false
	_is_focus_zooming = false
	_focus_weight = 0.0
	_crouch_toggled = false
	_was_crouching = false
	velocity = Vector3.ZERO
	_motion_rig.reset()
	_update_capsule_height()
	if _has_saved_studio_pose:
		global_position = _saved_studio_pos
		rotation = Vector3(0.0, _saved_studio_rot_y, 0.0)
		_pitch = _saved_studio_pitch
		_has_saved_studio_pose = false
	_prev_physics_pos = global_position
	_curr_physics_pos = global_position
	_visual_body_pos = global_position
	if _head_pivot != null:
		_head_pivot.global_position = global_position + Vector3(0.0, _motion_rig.eye_height, 0.0)
		_head_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
	if _camera != null:
		if current_mode == Mode.FREE_ROAM:
			_camera.transform = Transform3D.IDENTITY
			_camera.fov = _get_free_roam_fov()
		else:
			_camera.global_transform = _pre_convention_cam_tf
			_camera.fov = _pre_convention_fov
	_set_prompt("", false)
	_sync_modal_mouse_mode()
	if was_roaming:
		var events: Node = get_node_or_null("/root/GameEvents")
		if events != null and events.has_signal("convention_roam_changed"):
			events.emit_signal("convention_roam_changed", false)


func enter_convention_camera(anchor: Marker3D) -> void:
	if _camera == null or anchor == null:
		return
	if current_mode == Mode.TRANSITIONING:
		current_mode = _transition_target_mode
		_emit_station_state()
	if not _in_convention_camera:
		_pre_convention_cam_tf = _camera.global_transform
		_pre_convention_fov = _camera.fov
	_kill_active_tween()
	_in_convention_camera = true
	_camera.global_transform = anchor.global_transform
	_camera.fov = 58.0
	_sync_modal_mouse_mode()


func focus_convention_anchor(anchor: Marker3D, smooth: bool = true) -> void:
	if _camera == null or anchor == null:
		return
	if not _in_convention_camera:
		enter_convention_camera(anchor)
		return
	_kill_active_tween()
	if not smooth or _is_headless():
		_camera.global_transform = anchor.global_transform
		_camera.fov = 58.0
		return
	_active_tween = TransformAnimator.tween_global_transform(
		self,
		_camera,
		anchor.global_transform,
		0.36,
		0.0,
		Tween.TRANS_CUBIC,
		Tween.EASE_IN_OUT
	)
	_tween_camera_fov(58.0, 0.36)


func exit_convention_camera() -> void:
	if not _in_convention_camera:
		return
	_kill_active_tween()
	_in_convention_camera = false
	if _camera != null:
		if current_mode == Mode.FREE_ROAM:
			_camera.transform = Transform3D.IDENTITY
			_camera.fov = _get_free_roam_fov()
		else:
			_camera.global_transform = _pre_convention_cam_tf
			_camera.fov = _pre_convention_fov
	_sync_modal_mouse_mode()


func _close_other_modals(except_name: String) -> void:
	if except_name != "settings" and _settings_open:
		set_settings_open(false)
	if except_name != "binder" and _binder_open:
		set_binder_open(false)
	if except_name != "market" and _market_open:
		set_market_open(false)
	if except_name != "shipping" and _shipping_open:
		set_shipping_open(false)
	if except_name != "convention" and _convention_open:
		if not (except_name == "settings" or (_in_forum_roam and except_name == "binder")):
			set_convention_open(false)


func _sync_modal_mouse_mode() -> void:
	if _is_headless():
		return
	if is_any_modal_open() or _in_convention_camera or _phone_open:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		_apply_mouse_mode_for_state(current_mode)


func set_focus_zoom(active: bool) -> void:
	_is_focus_zooming = active and current_mode == Mode.FREE_ROAM and not is_any_modal_open() and not _phone_open


func is_focus_zooming() -> bool:
	return _is_focus_zooming and current_mode == Mode.FREE_ROAM and not is_any_modal_open() and not _phone_open


func get_focus_weight() -> float:
	return _focus_weight


func set_crouch_toggled(enabled: bool) -> void:
	_crouch_toggled = enabled


func is_crouch_toggled() -> bool:
	return _crouch_toggled


func get_capsule_height() -> float:
	if _player_capsule != null:
		return _player_capsule.height
	return STAND_CAPSULE_HEIGHT


func apply_look_delta(delta_px: Vector2) -> void:
	var sens: float = _get_mouse_sensitivity()
	if _camera != null and _focus_weight > 0.01:
		var base_fov: float = _get_free_roam_fov()
		var scale_denom: float = maxf(tan(deg_to_rad(base_fov * 0.5)), 0.001)
		var fov_scale: float = tan(deg_to_rad(_camera.fov * 0.5)) / scale_denom
		sens *= clampf(fov_scale, 0.35, 1.15)

	var yaw_delta: float = -delta_px.x * sens
	var y_sign: float = 1.0 if _is_invert_y_enabled() else -1.0
	var pitch_delta: float = delta_px.y * sens * y_sign

	rotate_y(yaw_delta)
	var prev_pitch: float = _pitch
	_pitch = clampf(
		_pitch + pitch_delta,
		deg_to_rad(-MAX_PITCH_DEG),
		deg_to_rad(MAX_PITCH_DEG)
	)
	var applied_pitch_delta: float = _pitch - prev_pitch

	if not _is_headless() and _is_camera_smoothing_enabled():
		_look_yaw_lag = clampf(_look_yaw_lag - yaw_delta, -MAX_LOOK_LAG_RAD, MAX_LOOK_LAG_RAD)
		_look_pitch_lag = clampf(_look_pitch_lag - applied_pitch_delta, -MAX_LOOK_LAG_RAD, MAX_LOOK_LAG_RAD)
		_yaw_vel_smooth = clampf(_yaw_vel_smooth + yaw_delta * 7.5, -2.5, 2.5)
	else:
		_look_yaw_lag = 0.0
		_look_pitch_lag = 0.0
		_yaw_vel_smooth = 0.0

	if _head_pivot != null:
		_head_pivot.rotation.x = _pitch


func get_pitch_rad() -> float:
	return _pitch


func enter_desk_station(instant: bool = false, initial_view: StationView = StationView.OVERVIEW) -> void:
	if current_mode == Mode.DESK_STATION or current_mode == Mode.TRANSITIONING:
		return
	_resolve_station()
	_kill_active_tween()

	_is_focus_zooming = false
	_focus_weight = 0.0
	_station_cursor_norm = Vector2.ZERO
	_station_parallax_pos = Vector3.ZERO
	_station_parallax_rot = Vector3.ZERO
	_parallax_settled = false

	var use_instant: bool = instant or _is_headless()
	current_view = initial_view
	_set_prompt("", false)
	_apply_mouse_mode_for_state(Mode.DESK_STATION)

	var target_anchor: Marker3D = _desk_station.get_anchor_for_view(int(initial_view)) if _desk_station != null else null
	if target_anchor == null or _camera == null or use_instant:
		if target_anchor != null and _camera != null:
			_camera.global_transform = target_anchor.global_transform
			_camera.fov = STATION_CAMERA_FOV
		current_mode = Mode.DESK_STATION
		_emit_station_state()
		return

	_transition_target_mode = Mode.DESK_STATION
	current_mode = Mode.TRANSITIONING
	_active_tween = TransformAnimator.tween_global_transform(
		self,
		_camera,
		target_anchor.global_transform,
		transition_duration,
		0.0,
		Tween.TRANS_CUBIC,
		Tween.EASE_IN_OUT
	)
	_active_tween.finished.connect(_on_enter_station_finished)
	_tween_camera_fov(STATION_CAMERA_FOV, transition_duration)


func exit_desk_station(instant: bool = false) -> void:
	if current_mode == Mode.FREE_ROAM:
		return
	_resolve_station()
	_kill_active_tween()

	_pending_open_pack = false
	_pending_open_pack_seed = -1
	_is_focus_zooming = false
	_focus_weight = 0.0
	_crouch_toggled = false
	_was_crouching = false
	_look_yaw_lag = 0.0
	_look_pitch_lag = 0.0
	_yaw_vel_smooth = 0.0
	_turn_roll = 0.0
	_station_cursor_norm = Vector2.ZERO
	_station_parallax_pos = Vector3.ZERO
	_station_parallax_rot = Vector3.ZERO
	_parallax_settled = true

	if _desk_station != null:
		_desk_station.end_active_subflows_instant()

	_motion_rig.reset()
	_update_capsule_height()
	_pitch = clampf(_pitch, deg_to_rad(-22.0), deg_to_rad(14.0))

	var use_instant: bool = instant or _is_headless()
	_set_prompt("", false)
	_prev_physics_pos = global_position
	_curr_physics_pos = global_position
	_visual_body_pos = global_position
	var free_fov: float = _get_free_roam_fov()

	if _head_pivot == null or _camera == null or use_instant:
		if _head_pivot != null:
			_head_pivot.global_position = global_position + Vector3(0.0, _motion_rig.eye_height, 0.0)
			_head_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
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
	_transition_target_mode = Mode.FREE_ROAM
	current_mode = Mode.TRANSITIONING
	_active_tween = TransformAnimator.tween_global_transform(
		self,
		_camera,
		_head_pivot.global_transform,
		transition_duration,
		0.0,
		Tween.TRANS_CUBIC,
		Tween.EASE_IN_OUT
	)
	_active_tween.finished.connect(_on_exit_station_finished)
	_tween_camera_fov(free_fov, transition_duration)


func set_station_view(view: StationView, instant: bool = false) -> void:
	if current_mode != Mode.DESK_STATION:
		return
	_resolve_station()

	if view == StationView.TROPHY_SHELF and _desk_station != null:
		_desk_station.clear_hovered_card()
	current_view = view
	_station_parallax_pos = Vector3.ZERO
	_station_parallax_rot = Vector3.ZERO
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
	_active_tween = TransformAnimator.tween_global_transform(
		self,
		_camera,
		target_anchor.global_transform,
		transition_duration * 0.85,
		0.0,
		Tween.TRANS_CUBIC,
		Tween.EASE_IN_OUT
	)


func toggle_desk_lamp() -> void:
	_resolve_station()
	if _desk_station != null:
		_desk_station.toggle_lamp()


func toggle_desk_uv_blacklight() -> bool:
	_resolve_station()
	if _desk_station != null:
		return _desk_station.toggle_uv_blacklight()
	return false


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
			enter_desk_station(true, StationView.MAT_CLOSEUP)
			_desk_station.start_pack_opening(custom_seed, true)
		else:
			_pending_open_pack = true
			_pending_open_pack_seed = custom_seed
			enter_desk_station(false, StationView.MAT_CLOSEUP)
		return
	if current_mode == Mode.DESK_STATION:
		if current_view != StationView.MAT_CLOSEUP:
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
			if _skip_next_mouse_motion and not _is_headless():
				_skip_next_mouse_motion = false
				return
			var delta_px: Vector2 = motion.screen_relative if not motion.screen_relative.is_zero_approx() else motion.relative
			if not _is_headless() and delta_px.length() > MAX_MOUSE_EVENT_DELTA_PX:
				delta_px = delta_px.normalized() * MAX_MOUSE_EVENT_DELTA_PX
			apply_look_delta(delta_px)
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if not mb.pressed:
				set_focus_zoom(false)
			elif _is_headless() or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				set_focus_zoom(true)
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if not _is_headless() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				_skip_next_mouse_motion = true
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
				return
			_interact_with_target(_current_target)
			return

	if event.is_action_pressed("cycle_corner"):
		_crouch_toggled = not _crouch_toggled
	elif event.is_action_pressed("interact"):
		_interact_with_target(_current_target)
	elif event.is_action_pressed("toggle_lamp"):
		toggle_desk_lamp()
	elif event.is_action_pressed("toggle_uv"):
		toggle_desk_uv_blacklight()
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
	if event.is_action_pressed("toggle_uv"):
		toggle_desk_uv_blacklight()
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
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		if vp_size.x > 1.0 and vp_size.y > 1.0:
			_station_cursor_norm = Vector2(
				clampf((motion.position.x / vp_size.x) * 2.0 - 1.0, -1.0, 1.0),
				clampf((motion.position.y / vp_size.y) * 2.0 - 1.0, -1.0, 1.0)
			)
		_desk_station.update_hover(_camera, motion.position, get_rid())
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				if current_view == StationView.OVERVIEW:
					set_station_view(StationView.MAT_CLOSEUP)
				return
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				if current_view == StationView.MAT_CLOSEUP or current_view == StationView.TROPHY_SHELF:
					set_station_view(StationView.OVERVIEW)
				return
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
				elif act == "open_market":
					set_market_open(true)
				elif act == "set_view":
					set_station_view(int(res.get("view", int(StationView.OVERVIEW))) as StationView)


func _process_free_roam_movement(delta: float) -> void:
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_dir_3d: Vector3 = transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)
	var forward_amount: float = clampf(-input_vec.y, -1.0, 1.0)
	var is_sprinting: bool = Input.is_action_pressed("move_sprint")
	if is_sprinting and forward_amount > 0.15 and _crouch_toggled and _can_stand_up():
		_crouch_toggled = false

	var wants_crouch: bool = Input.is_action_pressed("move_crouch") or _crouch_toggled
	var is_crouching: bool = wants_crouch or (_was_crouching and not _can_stand_up())
	if is_crouching != _was_crouching:
		_was_crouching = is_crouching
		if not _is_headless():
			var audio_c: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio_c != null:
				audio_c.play_crouch_shift(is_crouching)

	var bob_enabled: bool = _is_head_bob_enabled()
	var res: Dictionary = _motion_rig.step_motion(
		delta,
		Vector2(move_dir_3d.x, move_dir_3d.z),
		input_vec.x,
		is_sprinting,
		is_crouching,
		is_on_floor(),
		bob_enabled,
		forward_amount,
		_focus_weight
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

	var real_vel: Vector3 = get_real_velocity()
	_motion_rig.sync_post_slide_velocity(Vector2(real_vel.x, real_vel.z))
	_update_capsule_height()

	if bool(res.get("step_triggered", false)) and not _is_headless():
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null:
			var on_rug: bool = false
			if _in_forum_roam:
				var fz: float = global_position.z - ConventionBoothBuilder.BOOTH_ORIGIN.z
				on_rug = (absf(global_position.x) <= 1.75 and fz >= -8.0 and fz <= 8.8) or (absf(global_position.x) <= 8.3 and fz >= -3.35 and fz <= -0.65)
			else:
				on_rug = absf(global_position.x) <= 1.25 and global_position.z >= -1.25 and global_position.z <= 0.55
			var step_int: float = float(res.get("step_intensity", 0.8))
			var step_ft: int = int(res.get("step_foot", 0))
			audio.play_footstep(on_rug, step_int, step_ft)


func _update_capsule_height() -> void:
	if _player_capsule == null or _collision_shape == null:
		return
	var t_stand: float = clampf(
		(_motion_rig.eye_height - FpsMotionRig.CROUCH_EYE_Y) / maxf(FpsMotionRig.STAND_EYE_Y - FpsMotionRig.CROUCH_EYE_Y, 0.01),
		0.0,
		1.0
	)
	var target_h: float = lerpf(CROUCH_CAPSULE_HEIGHT, STAND_CAPSULE_HEIGHT, t_stand)
	if absf(_player_capsule.height - target_h) > 0.002:
		_player_capsule.height = target_h
		_collision_shape.position.y = target_h * 0.5


func _can_stand_up() -> bool:
	if get_world_3d() == null:
		return true
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space_state == null:
		return true
	var from_p: Vector3 = global_position + Vector3(0.0, 1.05, 0.0)
	var to_p: Vector3 = global_position + Vector3(0.0, 1.78, 0.0)
	if _ray_query == null:
		_ray_query = PhysicsRayQueryParameters3D.new()
		_ray_query.exclude = [get_rid()]
	_ray_query.from = from_p
	_ray_query.to = to_p
	_ray_query.collision_mask = WORLD_COLLISION_MASK
	var hit: Dictionary = space_state.intersect_ray(_ray_query)
	return hit.is_empty()


func _update_center_raycast() -> void:
	if _camera == null or get_world_3d() == null:
		return

	var origin: Vector3 = _head_pivot.global_position if _head_pivot != null else _camera.global_position
	var forward: Vector3 = -_camera.global_transform.basis.z
	var ray_dist: float = 2.85 if _in_forum_roam else interaction_distance
	var hit: Dictionary = _cast_interact_ray(origin, origin + forward * ray_dist)
	if hit.is_empty():
		_current_target = null
		_set_prompt("", false)
		return

	var collider: Variant = hit.get("collider", null)
	if collider is ConventionInteractable:
		var ci: ConventionInteractable = collider
		_current_target = ci
		_set_prompt(ci.get_prompt_text(), true)
	elif collider is DeskLamp:
		var lamp: DeskLamp = collider
		_current_target = lamp
		_set_prompt(lamp.get_prompt_text(), true)
	elif collider is PackDispenser:
		var dispenser: PackDispenser = collider
		_current_target = dispenser
		_set_prompt(dispenser.get_prompt_text(), true)
	elif collider is CollectorBookshelf:
		var shelf_book: CollectorBookshelf = collider
		_current_target = shelf_book
		_set_prompt(shelf_book.get_prompt_text(), true)
	elif collider is DeskLaptop:
		var laptop: DeskLaptop = collider
		_current_target = laptop
		_set_prompt(laptop.get_prompt_text(), true)
	elif collider is ShippingCounter:
		var counter: ShippingCounter = collider
		_current_target = counter
		_set_prompt(counter.get_prompt_text(), true)
	elif collider is StudioDoor:
		var door: StudioDoor = collider
		_current_target = door
		_set_prompt(door.get_prompt_text(), true)
	elif collider is Card3D:
		var c3d: Card3D = collider
		if _in_forum_roam:
			var booth: ConventionBoothBuilder = get_node_or_null("../RoomGeometry/StudioDecor/ConventionBoothRig") as ConventionBoothBuilder
			if booth != null and booth.has_showcase_card(c3d):
				_current_target = c3d
				_set_prompt("[E / Clic] Atender Mi Mesa", true)
			elif booth != null:
				var nb_i: int = booth.get_neighbor_booth_index_for_card(c3d)
				if nb_i >= 0:
					_current_target = c3d
					_set_prompt("[E / Clic] Examinar Stand Vecino #%d" % (nb_i + 1), true)
				else:
					_current_target = null
					_set_prompt("", false)
			else:
				_current_target = null
				_set_prompt("", false)
			return
		_current_target = c3d
		_resolve_station()
		if _desk_station != null and _desk_station.is_card_on_shelf(c3d):
			_set_prompt("[E / Clic] Ver repisa de trofeos", true)
		else:
			_set_prompt("[E / Clic] Examinar tapete", true)
	elif collider is StationZone:
		var zone: StationZone = collider
		_current_target = zone
		if zone.target_view == "MAT_CLOSEUP":
			_set_prompt("[E / Clic] Examinar tapete", true)
		elif zone.target_view == "TROPHY_SHELF":
			_set_prompt("[E / Clic] Ver repisa de trofeos", true)
		else:
			_set_prompt("[E / Clic] Sentarse en el escritorio", true)
	elif collider is StaticBody3D and (collider as StaticBody3D).has_meta("interact_action"):
		var meta_act: String = str((collider as StaticBody3D).get_meta("interact_action", ""))
		if meta_act == "toggle_uv":
			_current_target = collider
			_set_prompt("[E / Clic] Alternar Escáner UV Forense [U]", true)
		else:
			_current_target = null
			_set_prompt("", false)
	else:
		_current_target = null
		_set_prompt("", false)


func _cast_interact_ray(from_pos: Vector3, to_pos: Vector3) -> Dictionary:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space_state == null:
		return {}
	if _ray_query == null:
		_ray_query = PhysicsRayQueryParameters3D.new()
		_ray_query.exclude = [get_rid()]
	_ray_query.from = from_pos
	_ray_query.to = to_pos
	_ray_query.collision_mask = INTERACT_COLLISION_MASK
	return space_state.intersect_ray(_ray_query)


func _interact_with_target(target: Object) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target is ConventionInteractable:
		var ci: ConventionInteractable = target
		_emit_convention_world_interacted(ci.interact_kind, ci.booth_index)
	elif target is DeskLamp:
		var lamp: DeskLamp = target
		lamp.interact()
	elif target is PackDispenser:
		start_booster_pack()
	elif target is CollectorBookshelf:
		set_binder_open(true)
	elif target is DeskLaptop:
		set_market_open(true)
	elif target is ShippingCounter:
		set_shipping_open(true)
	elif target is StudioDoor:
		set_convention_open(true)
	elif target is Card3D:
		if _in_forum_roam:
			var booth: ConventionBoothBuilder = get_node_or_null("../RoomGeometry/StudioDecor/ConventionBoothRig") as ConventionBoothBuilder
			if booth != null and booth.has_showcase_card(target as Card3D):
				_emit_convention_world_interacted("player_booth", -1)
			elif booth != null:
				var nb_i: int = booth.get_neighbor_booth_index_for_card(target as Card3D)
				if nb_i >= 0:
					_emit_convention_world_interacted("neighbor_booth", nb_i)
			return
		_resolve_station()
		if _desk_station != null and _desk_station.is_card_on_shelf(target as Card3D):
			enter_desk_station(false, StationView.TROPHY_SHELF)
		else:
			enter_desk_station(false, StationView.MAT_CLOSEUP)
	elif target is StationZone:
		var zone: StationZone = target
		var target_v: StationView = StationView.OVERVIEW
		if zone.target_view == "MAT_CLOSEUP":
			target_v = StationView.MAT_CLOSEUP
		elif zone.target_view == "TROPHY_SHELF":
			target_v = StationView.TROPHY_SHELF
		enter_desk_station(false, target_v)
	elif target is StaticBody3D and (target as StaticBody3D).has_meta("interact_action"):
		if str((target as StaticBody3D).get_meta("interact_action", "")) == "toggle_uv":
			toggle_desk_uv_blacklight()


func _try_click_convention_card(screen_pos: Vector2) -> void:
	if _camera == null or get_world_3d() == null:
		return
	var origin: Vector3 = _camera.project_ray_origin(screen_pos)
	var dir: Vector3 = _camera.project_ray_normal(screen_pos)
	var hit: Dictionary = _cast_interact_ray(origin, origin + dir * 7.5)
	if hit.is_empty():
		return
	var col_v: Variant = hit.get("collider", null)
	if not (col_v is Card3D):
		return
	var c3d: Card3D = col_v as Card3D
	var booth: ConventionBoothBuilder = get_node_or_null("../RoomGeometry/StudioDecor/ConventionBoothRig") as ConventionBoothBuilder
	if booth == null:
		return
	var sc_idx: int = booth.get_showcase_index_for_card(c3d)
	if sc_idx >= 0:
		_emit_convention_world_interacted("inspect_showcase_card", sc_idx)
		return
	var nb_flat: int = booth.get_neighbor_card_flat_index(c3d)
	if nb_flat >= 0:
		_emit_convention_world_interacted("inspect_neighbor_card", nb_flat)


func _emit_convention_world_interacted(kind: String, booth_idx: int) -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("convention_world_interacted"):
		events.emit_signal("convention_world_interacted", kind, booth_idx)


func _update_station_parallax(delta: float) -> void:
	if _active_tween != null and _active_tween.is_valid() and _active_tween.is_running():
		return
	_resolve_station()
	if _desk_station == null:
		return
	var anchor: Marker3D = _desk_station.get_anchor_for_view(int(current_view))
	if anchor == null:
		return

	_station_idle_phase += delta * 1.4
	var allow_parallax: bool = (
		not is_any_modal_open()
		and not _phone_open
		and not _in_convention_camera
		and _is_head_bob_enabled()
		and not _desk_station.is_inspecting()
		and not _desk_station.is_pack_active()
	)
	if allow_parallax:
		_parallax_settled = false
		var target_pos: Vector3 = Vector3(
			_station_cursor_norm.x * 0.0075,
			-_station_cursor_norm.y * 0.0055 + sin(_station_idle_phase) * 0.0012,
			0.0
		)
		var target_rot: Vector3 = Vector3(
			-_station_cursor_norm.y * deg_to_rad(0.50),
			-_station_cursor_norm.x * deg_to_rad(0.70),
			0.0
		)
		var blend_p: float = 1.0 - exp(-6.5 * delta)
		_station_parallax_pos = _station_parallax_pos.lerp(target_pos, blend_p)
		_station_parallax_rot = _station_parallax_rot.lerp(target_rot, blend_p)
	else:
		if _parallax_settled and is_zero_approx(_shake_roll):
			return
		var settle_p: float = 1.0 - exp(-20.0 * delta)
		_station_parallax_pos = _station_parallax_pos.lerp(Vector3.ZERO, settle_p)
		_station_parallax_rot = _station_parallax_rot.lerp(Vector3.ZERO, settle_p)
		if _station_parallax_pos.length_squared() < 0.00000001 and _station_parallax_rot.length_squared() < 0.00000001:
			_station_parallax_pos = Vector3.ZERO
			_station_parallax_rot = Vector3.ZERO
			_parallax_settled = is_zero_approx(_shake_roll)

	var offset_basis: Basis = Basis.from_euler(Vector3(_station_parallax_rot.x, _station_parallax_rot.y, _shake_roll))
	var offset_tf: Transform3D = Transform3D(offset_basis, _station_parallax_pos)
	_camera.global_transform = anchor.global_transform * offset_tf


func _update_camera_shake(delta: float) -> void:
	if _is_headless():
		_shake_roll = 0.0
		return
	if _shake_time_left > 0.0:
		_shake_time_left = maxf(0.0, _shake_time_left - delta)
		_shake_phase += delta * 34.0
		var decay: float = clampf(_shake_time_left / maxf(_shake_duration, 0.001), 0.0, 1.0)
		var trauma: float = decay * decay
		var amp: float = _shake_intensity * trauma
		_camera.h_offset = (sin(_shake_phase) * 0.65 + sin(_shake_phase * 2.13 + 1.1) * 0.35) * amp * 0.48
		_camera.v_offset = (cos(_shake_phase * 1.17 + 0.4) * 0.65 + sin(_shake_phase * 2.47) * 0.35) * amp * 0.48
		_shake_roll = sin(_shake_phase * 0.87 + 0.7) * amp * 0.35
	else:
		_shake_intensity = 0.0
		_shake_duration = 0.0
		_shake_roll = 0.0
		if _camera.h_offset != 0.0 or _camera.v_offset != 0.0:
			_camera.h_offset = 0.0
			_camera.v_offset = 0.0


func _resolve_station() -> void:
	if _desk_station == null:
		_desk_station = get_node_or_null(desk_station_path) as DeskStationController


func _on_enter_station_finished() -> void:
	_active_tween = null
	current_mode = Mode.DESK_STATION
	_emit_station_state()
	if _pending_open_pack:
		var seed_to_use: int = _pending_open_pack_seed
		_pending_open_pack = false
		_pending_open_pack_seed = -1
		if not is_any_modal_open() and not _phone_open:
			start_booster_pack(seed_to_use)


func _on_exit_station_finished() -> void:
	_active_tween = null
	if _camera != null:
		_camera.transform = Transform3D.IDENTITY
		_camera.fov = _get_free_roam_fov()
	_prev_physics_pos = global_position
	_curr_physics_pos = global_position
	_visual_body_pos = global_position
	current_mode = Mode.FREE_ROAM
	current_view = StationView.OVERVIEW
	_apply_mouse_mode_for_state(Mode.FREE_ROAM)
	_emit_station_state()


func _on_settings_changed() -> void:
	_refresh_cached_settings()
	if _camera != null and current_mode == Mode.FREE_ROAM:
		_camera.fov = maxf(MIN_FOCUS_FOV, _get_free_roam_fov() + _motion_rig.fov_offset)


func _on_settings_modal_toggled(is_open: bool) -> void:
	_settings_open = is_open
	if _settings_open:
		_on_overlay_opened()
	_sync_modal_mouse_mode()


func _on_binder_modal_toggled(is_open: bool) -> void:
	_binder_open = is_open
	if _binder_open:
		_on_overlay_opened()
	_sync_modal_mouse_mode()


func _on_market_modal_toggled(is_open: bool) -> void:
	_market_open = is_open
	if _market_open:
		_on_overlay_opened()
	_sync_modal_mouse_mode()


func _on_shipping_modal_toggled(is_open: bool) -> void:
	_shipping_open = is_open
	if _shipping_open:
		_on_overlay_opened()
	_sync_modal_mouse_mode()


func _on_convention_modal_toggled(is_open: bool) -> void:
	_convention_open = is_open
	if _convention_open:
		_on_overlay_opened()
	_sync_modal_mouse_mode()


func _on_main_menu_modal_toggled(is_open: bool) -> void:
	_main_menu_open = is_open
	if _main_menu_open:
		if _phone_open:
			set_phone_open(false)
		_on_overlay_opened()
	_sync_modal_mouse_mode()


func _on_phone_toggled(is_open: bool) -> void:
	_phone_open = is_open
	if _phone_open:
		_on_overlay_opened()
	_sync_modal_mouse_mode()


func _tween_camera_fov(target_fov: float, duration: float) -> void:
	if _camera == null:
		return
	if _fov_tween != null and _fov_tween.is_valid():
		_fov_tween.kill()
	_fov_tween = create_tween()
	_fov_tween.set_trans(Tween.TRANS_CUBIC)
	_fov_tween.set_ease(Tween.EASE_IN_OUT)
	_fov_tween.tween_property(_camera, "fov", target_fov, duration)


func _kill_active_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	if _fov_tween != null and _fov_tween.is_valid():
		_fov_tween.kill()
	_fov_tween = null


func _apply_mouse_mode_for_state(target_mode: Mode) -> void:
	if _is_headless() or is_any_modal_open() or _in_convention_camera or _phone_open:
		return
	if target_mode == Mode.FREE_ROAM:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_skip_next_mouse_motion = true
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _refresh_cached_settings() -> void:
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings == null:
		return
	_cached_mouse_sens = app_settings.mouse_sensitivity
	_cached_fps_fov = app_settings.fps_fov
	_cached_head_bob = app_settings.head_bob_enabled
	_cached_cam_smooth = app_settings.camera_smoothing_enabled
	_cached_invert_y = app_settings.invert_y_axis


func _get_mouse_sensitivity() -> float:
	return _cached_mouse_sens


func _get_free_roam_fov() -> float:
	return _cached_fps_fov


func _is_head_bob_enabled() -> bool:
	return _cached_head_bob


func _is_camera_smoothing_enabled() -> bool:
	return _cached_cam_smooth


func _is_invert_y_enabled() -> bool:
	return _cached_invert_y


func _is_headless() -> bool:
	return _cached_is_headless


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
	_shake_time_left = maxf(_shake_time_left, duration)
	_shake_duration = maxf(_shake_duration, maxf(_shake_time_left, 0.05))


func _on_shelf_placement_changed(placed_on_shelf: bool) -> void:
	if current_mode != Mode.DESK_STATION:
		return
	if placed_on_shelf:
		set_station_view(StationView.TROPHY_SHELF)
	else:
		set_station_view(StationView.MAT_CLOSEUP)
