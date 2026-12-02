class_name FpsMotionRig
extends RefCounted
## Cinemática pura de movimiento humano en primera persona: tracción direccional, zancada bípeda, inercia, enfoque y cadencia de pasos.

const WALK_SPEED: float = 3.15
const SPRINT_SPEED: float = 4.70
const CROUCH_SPEED: float = 1.80
const GROUND_ACCEL: float = 15.5
const GROUND_DECEL: float = 19.5
const TURN_TRACTION_ACCEL: float = 26.0

const STAND_EYE_Y: float = 1.65
const CROUCH_EYE_Y: float = 1.02
const EYE_LERP_SPEED: float = 11.5

const SPRINT_FOV_BOOST: float = 3.2
const FOCUS_FOV_OFFSET: float = -20.0
const MAX_STRAFE_ROLL_RAD: float = 0.023562 # ~1.35 grados
const BOB_FREQ_CROUCH: float = 6.6
const BOB_FREQ_WALK: float = 9.1
const BOB_FREQ_SPRINT: float = 12.5
const BOB_AMP_Y: float = 0.0175
const BOB_AMP_X: float = 0.0095

var horizontal_velocity: Vector2 = Vector2.ZERO
var eye_height: float = STAND_EYE_Y
var bob_phase: float = 0.0
var idle_phase: float = 0.0
var strafe_roll: float = 0.0
var fov_offset: float = 0.0
var head_offset: Vector3 = Vector3.ZERO
var head_rot_offset: Vector3 = Vector3.ZERO
var crouch_dip_y: float = 0.0
var step_foot: int = 0

var _prev_bob_sin: float = 0.0
var _prev_crouching: bool = false
var _crouch_impulse: float = 0.0
var _accel_pitch: float = 0.0
var _has_post_slide_sync: bool = false
var _last_actual_speed: float = 0.0


func reset() -> void:
	horizontal_velocity = Vector2.ZERO
	eye_height = STAND_EYE_Y
	bob_phase = 0.0
	idle_phase = 0.0
	strafe_roll = 0.0
	fov_offset = 0.0
	head_offset = Vector3.ZERO
	head_rot_offset = Vector3.ZERO
	crouch_dip_y = 0.0
	step_foot = 0
	_prev_bob_sin = 0.0
	_prev_crouching = false
	_crouch_impulse = 0.0
	_accel_pitch = 0.0
	_has_post_slide_sync = false
	_last_actual_speed = 0.0


func sync_post_slide_velocity(actual_xz: Vector2) -> void:
	_has_post_slide_sync = true
	_last_actual_speed = actual_xz.length()
	if actual_xz.length_squared() < horizontal_velocity.length_squared():
		horizontal_velocity = actual_xz
		if horizontal_velocity.length() < 0.02:
			horizontal_velocity = Vector2.ZERO


func step_motion(
	delta: float,
	move_dir_xz: Vector2,
	strafe_input: float,
	is_sprinting: bool,
	is_crouching: bool,
	is_grounded: bool,
	head_bob_enabled: bool,
	forward_amount: float = 1.0,
	focus_weight: float = 0.0
) -> Dictionary:
	var dt: float = clampf(delta, 0.0, 0.1)
	var clamped_focus: float = clampf(focus_weight, 0.0, 1.0)
	var has_input: bool = move_dir_xz.length_squared() > 0.0001
	var dir_norm: Vector2 = move_dir_xz.normalized() if has_input else Vector2.ZERO

	var target_speed: float = WALK_SPEED
	var actually_sprinting: bool = false
	if is_crouching:
		target_speed = CROUCH_SPEED
	elif is_sprinting and has_input and clamped_focus <= 0.35:
		if forward_amount >= 0.15:
			target_speed = SPRINT_SPEED
			actually_sprinting = true
		elif forward_amount > -0.15:
			target_speed = WALK_SPEED * 1.18
		else:
			target_speed = WALK_SPEED * 0.90
	elif clamped_focus > 0.35 and has_input:
		target_speed = WALK_SPEED * lerpf(1.0, 0.78, clamped_focus)

	var prev_speed: float = horizontal_velocity.length()
	var target_vel: Vector2 = dir_norm * target_speed
	var rate: float = GROUND_DECEL
	if has_input:
		if prev_speed > 0.25:
			var alignment: float = horizontal_velocity.normalized().dot(dir_norm)
			var turn_t: float = clampf((0.5 - alignment) / 0.7, 0.0, 1.0)
			rate = lerpf(GROUND_ACCEL, TURN_TRACTION_ACCEL, turn_t)
		else:
			rate = GROUND_ACCEL

	var blend: float = 1.0 - exp(-rate * dt)
	horizontal_velocity = horizontal_velocity.lerp(target_vel, blend)
	if not has_input and horizontal_velocity.length() < 0.02:
		horizontal_velocity = Vector2.ZERO

	if is_crouching != _prev_crouching:
		_crouch_impulse = -1.0 if is_crouching else 0.75
		_prev_crouching = is_crouching
	_crouch_impulse = lerpf(_crouch_impulse, 0.0, 1.0 - exp(-9.5 * dt))

	var target_eye: float = CROUCH_EYE_Y if is_crouching else STAND_EYE_Y
	eye_height = lerpf(eye_height, target_eye, 1.0 - exp(-EYE_LERP_SPEED * dt))

	var raw_speed: float = horizontal_velocity.length()
	var gait_speed: float = minf(raw_speed, _last_actual_speed) if _has_post_slide_sync else raw_speed
	var speed_ratio: float = clampf(gait_speed / WALK_SPEED, 0.0, 1.5)

	var speed_accel: float = (raw_speed - prev_speed) / maxf(dt, 0.004)
	var target_accel_pitch: float = clampf(-speed_accel * 0.00085, -0.0085, 0.0085) if head_bob_enabled else 0.0
	_accel_pitch = lerpf(_accel_pitch, target_accel_pitch, 1.0 - exp(-12.0 * dt))

	var sprint_fov: float = SPRINT_FOV_BOOST if (actually_sprinting and gait_speed > WALK_SPEED * 0.9) else 0.0
	var target_fov: float = sprint_fov + FOCUS_FOV_OFFSET * clamped_focus
	fov_offset = lerpf(fov_offset, target_fov, 1.0 - exp(-10.0 * dt))

	var bob_scale: float = lerpf(1.0, 0.42, clamped_focus) if head_bob_enabled else 0.0
	crouch_dip_y = _crouch_impulse * 0.022 * bob_scale
	var crouch_pitch: float = _crouch_impulse * 0.008 * bob_scale

	var target_roll: float = -clampf(strafe_input, -1.0, 1.0) * MAX_STRAFE_ROLL_RAD * bob_scale
	strafe_roll = lerpf(strafe_roll, target_roll, 1.0 - exp(-11.0 * dt))

	var step_triggered: bool = false
	var step_intensity: float = 0.0
	idle_phase += dt * 1.52

	if is_grounded and gait_speed > 0.22:
		var freq: float = BOB_FREQ_WALK
		if is_crouching:
			freq = BOB_FREQ_CROUCH
		elif actually_sprinting:
			freq = BOB_FREQ_SPRINT

		bob_phase += dt * freq * clampf(gait_speed / maxf(target_speed, 0.1), 0.48, 1.15)
		var cur_sin: float = sin(bob_phase)
		if _prev_bob_sin >= -0.80 and cur_sin < -0.80:
			step_triggered = true
			step_foot = 1 - step_foot
			if is_crouching:
				step_intensity = 0.45
			elif actually_sprinting:
				step_intensity = 1.0
			else:
				step_intensity = 0.80
		_prev_bob_sin = cur_sin

		if bob_scale > 0.001:
			var crouch_amp: float = 0.58 if is_crouching else 1.0
			var stride_gain: float = minf(speed_ratio, 1.25) * bob_scale * crouch_amp
			var shaped_y: float = (cur_sin - 0.22 * cos(2.0 * bob_phase)) * 0.86
			var bob_y: float = shaped_y * BOB_AMP_Y * stride_gain
			var bob_x: float = cos(bob_phase * 0.5) * BOB_AMP_X * minf(speed_ratio, 1.15) * bob_scale * (0.68 if is_crouching else 1.0)
			var bob_z: float = -sin(2.0 * bob_phase) * 0.0028 * stride_gain
			var target_pos: Vector3 = Vector3(bob_x, bob_y, bob_z)
			head_offset = head_offset.lerp(target_pos, 1.0 - exp(-15.0 * dt))

			var gait_pitch: float = -shaped_y * 0.0042 * stride_gain + _accel_pitch * bob_scale + crouch_pitch
			var gait_yaw: float = sin(bob_phase * 0.5) * 0.0022 * stride_gain
			var gait_roll: float = cos(bob_phase * 0.5) * 0.0042 * stride_gain
			head_rot_offset = head_rot_offset.lerp(Vector3(gait_pitch, gait_yaw, gait_roll), 1.0 - exp(-14.0 * dt))
		else:
			head_offset = head_offset.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * dt))
			head_rot_offset = head_rot_offset.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * dt))
	else:
		bob_phase = 0.0
		_prev_bob_sin = 0.0
		if bob_scale > 0.001:
			var idle_y: float = sin(idle_phase) * 0.0016 * bob_scale
			var idle_x: float = cos(idle_phase * 0.5) * 0.0007 * bob_scale
			var idle_pitch: float = sin(idle_phase) * 0.0010 * bob_scale + _accel_pitch * bob_scale + crouch_pitch
			head_offset = head_offset.lerp(Vector3(idle_x, idle_y, 0.0), 1.0 - exp(-8.5 * dt))
			head_rot_offset = head_rot_offset.lerp(Vector3(idle_pitch, 0.0, 0.0), 1.0 - exp(-9.5 * dt))
		else:
			head_offset = head_offset.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * dt))
			head_rot_offset = head_rot_offset.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * dt))

	return {
		"velocity_xz": horizontal_velocity,
		"eye_height": eye_height,
		"head_offset": head_offset,
		"head_rot_offset": head_rot_offset,
		"crouch_dip_y": crouch_dip_y,
		"strafe_roll": strafe_roll,
		"fov_offset": fov_offset,
		"step_triggered": step_triggered,
		"step_foot": step_foot,
		"step_intensity": step_intensity,
	}
