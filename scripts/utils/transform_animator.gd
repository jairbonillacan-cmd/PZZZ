class_name TransformAnimator
extends RefCounted
## Utilidad de interpolación 3D ortonormal (Quaternion.slerp + Vector3.lerp) que evita deformar mallas al rotar.


static func interpolate_transform(from_tf: Transform3D, to_tf: Transform3D, weight: float) -> Transform3D:
	var t: float = clampf(weight, 0.0, 1.0)
	var from_scale: Vector3 = from_tf.basis.get_scale()
	var to_scale: Vector3 = to_tf.basis.get_scale()
	var q_from: Quaternion = from_tf.basis.orthonormalized().get_rotation_quaternion()
	var q_to: Quaternion = to_tf.basis.orthonormalized().get_rotation_quaternion()
	var q_interp: Quaternion = q_from.slerp(q_to, t)
	var scale_interp: Vector3 = from_scale.lerp(to_scale, t)
	var basis_interp: Basis = Basis(q_interp).scaled_local(scale_interp)
	var origin_interp: Vector3 = from_tf.origin.lerp(to_tf.origin, t)
	return Transform3D(basis_interp, origin_interp)


static func tween_local_transform(
	owner: Node,
	target_node: Node3D,
	to_local: Transform3D,
	duration: float,
	delay: float = 0.0,
	trans: Tween.TransitionType = Tween.TRANS_CUBIC,
	ease_type: Tween.EaseType = Tween.EASE_OUT
) -> Tween:
	var from_tf: Transform3D = target_node.transform
	var tween: Tween = owner.create_tween()
	tween.set_trans(trans)
	tween.set_ease(ease_type)
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_method(
		func(w: float) -> void:
			if is_instance_valid(target_node):
				target_node.transform = interpolate_transform(from_tf, to_local, w),
		0.0,
		1.0,
		maxf(duration, 0.001)
	)
	return tween


static func tween_global_transform(
	owner: Node,
	target_node: Node3D,
	to_global: Transform3D,
	duration: float,
	delay: float = 0.0,
	trans: Tween.TransitionType = Tween.TRANS_CUBIC,
	ease_type: Tween.EaseType = Tween.EASE_OUT
) -> Tween:
	var from_tf: Transform3D = target_node.global_transform
	var tween: Tween = owner.create_tween()
	tween.set_trans(trans)
	tween.set_ease(ease_type)
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_method(
		func(w: float) -> void:
			if is_instance_valid(target_node):
				target_node.global_transform = interpolate_transform(from_tf, to_global, w),
		0.0,
		1.0,
		maxf(duration, 0.001)
	)
	return tween
