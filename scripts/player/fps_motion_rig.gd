class_name FpsMotionRig
extends RefCounted
## Cinemática pura de movimiento humano en primera persona: inercia, sprint, agacharse, head-bob y cadencia de pasos.

const WALK_SPEED: float = 3.2
const SPRINT_SPEED: float = 4.75
const CROUCH_SPEED: float = 1.85
const GROUND_ACCEL: float = 14.0
const GROUND_DECEL: float = 16.0

const STAND_EYE_Y: float = 1.64
const CROUCH_EYE_Y: float = 1.06
const EYE_LERP_SPEED: float = 11.0

const SPRINT_FOV_BOOST: float = 3.5
const MAX_STRAFE_ROLL_RAD: float = 0.022689 # ~1.3 grados
const BOB_FREQ_WALK: float = 9.2
const BOB_FREQ_SPRINT: float = 12.6
const BOB_AMP_Y: float = 0.017
const BOB_AMP_X: float = 0.010

var horizontal_velocity: Vector2 = Vector2.ZERO
var eye_height: float = STAND_EYE_Y
var bob_phase: float = 0.0
var idle_phase: float = 0.0
var strafe_roll: float = 0.0
var fov_offset: float = 0.0
var head_offset: Vector3 = Vector3.ZERO
var _prev_bob_sin: float = 0.0


func reset() -> void:
	horizontal_velocity = Vector2.ZERO
	eye_height = STAND_EYE_Y
	bob_phase = 0.0
	idle_phase = 0.0
	strafe_roll = 0.0
	fov_offset = 0.0
	head_offset = Vector3.ZERO
	_prev_bob_sin = 0.0


func step_motion(
	delta: float,
	move_dir_xz: Vector2,
	strafe_input: float,
	is_sprinting: bool,
	is_crouching: bool,
	is_grounded: bool,
	head_bob_enabled: bool
) -> Dictionary:
	var dt: float = clampf(delta, 0.0, 0.1)
	var has_input: bool = move_dir_xz.length_squared() > 0.0001
	var dir_norm: Vector2 = move_dir_xz.normalized() if has_input else Vector2.ZERO

	var target_speed: float = WALK_SPEED
	var actually_sprinting: bool = false
	if is_crouching:
		target_speed = CROUCH_SPEED
	elif is_sprinting and has_input:
		target_speed = SPRINT_SPEED
		actually_sprinting = true

	var target_vel: Vector2 = dir_norm * target_speed
	var rate: float = GROUND_ACCEL if has_input else GROUND_DECEL
	var blend: float = 1.0 - exp(-rate * dt)
	horizontal_velocity = horizontal_velocity.lerp(target_vel, blend)
	if not has_input and horizontal_velocity.length() < 0.02:
		horizontal_velocity = Vector2.ZERO

	var target_eye: float = CROUCH_EYE_Y if is_crouching else STAND_EYE_Y
	eye_height = lerpf(eye_height, target_eye, 1.0 - exp(-EYE_LERP_SPEED * dt))

	var speed: float = horizontal_velocity.length()
	var speed_ratio: float = clampf(speed / WALK_SPEED, 0.0, 1.5)
	var target_fov: float = SPRINT_FOV_BOOST if (actually_sprinting and speed > WALK_SPEED * 0.9) else 0.0
	fov_offset = lerpf(fov_offset, target_fov, 1.0 - exp(-8.0 * dt))

	var target_roll: float = -clampf(strafe_input, -1.0, 1.0) * MAX_STRAFE_ROLL_RAD if head_bob_enabled else 0.0
	strafe_roll = lerpf(strafe_roll, target_roll, 1.0 - exp(-10.0 * dt))

	var step_triggered: bool = false
	idle_phase += dt * 1.8

	if is_grounded and speed > 0.25:
		var freq: float = BOB_FREQ_SPRINT if actually_sprinting else BOB_FREQ_WALK
		bob_phase += dt * freq * clampf(speed / target_speed, 0.45, 1.15)
		var cur_sin: float = sin(bob_phase)
		# Detectar cruce hacia el valle inferior de la zancada -> dispara sonido de paso
		if _prev_bob_sin >= -0.82 and cur_sin < -0.82:
			step_triggered = true
		_prev_bob_sin = cur_sin

		if head_bob_enabled:
			var bob_y: float = cur_sin * BOB_AMP_Y * minf(speed_ratio, 1.25)
			var bob_x: float = cos(bob_phase * 0.5) * BOB_AMP_X * minf(speed_ratio, 1.15)
			head_offset = head_offset.lerp(Vector3(bob_x, bob_y, 0.0), 1.0 - exp(-14.0 * dt))
		else:
			head_offset = head_offset.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * dt))
	else:
		_prev_bob_sin = 0.0
		var idle_y: float = sin(idle_phase) * 0.0018 if head_bob_enabled else 0.0
		head_offset = head_offset.lerp(Vector3(0.0, idle_y, 0.0), 1.0 - exp(-8.0 * dt))

	return {
		"velocity_xz": horizontal_velocity,
		"eye_height": eye_height,
		"head_offset": head_offset,
		"strafe_roll": strafe_roll,
		"fov_offset": fov_offset,
		"step_triggered": step_triggered,
	}
