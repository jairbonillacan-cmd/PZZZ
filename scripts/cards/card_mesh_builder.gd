class_name CardMeshBuilder
extends RefCounted
## Construye y cachea la malla 3D única de carta TCG con esquinas redondeadas y 3 superficies.

const CARD_WIDTH: float = 0.080
const CARD_HEIGHT: float = 0.112
const CARD_THICKNESS: float = 0.0009
const CORNER_RADIUS: float = 0.0045
const CORNER_SEGMENTS: int = 6

static var _cached_mesh: ArrayMesh = null


static func get_shared_card_mesh() -> ArrayMesh:
	if _cached_mesh != null:
		return _cached_mesh

	var perimeter: PackedVector2Array = _build_rounded_rect_perimeter()
	var half_t: float = CARD_THICKNESS * 0.5
	var mesh: ArrayMesh = ArrayMesh.new()

	_add_front_surface(mesh, perimeter, half_t)
	_add_back_surface(mesh, perimeter, half_t)
	_add_edge_surface(mesh, perimeter, half_t)

	_cached_mesh = mesh
	return _cached_mesh


static func clear_cached_mesh() -> void:
	_cached_mesh = null


static func clear_caches() -> void:
	clear_cached_mesh()


static func _build_rounded_rect_perimeter() -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var hw: float = CARD_WIDTH * 0.5
	var hh: float = CARD_HEIGHT * 0.5
	var r: float = minf(CORNER_RADIUS, minf(hw, hh) * 0.45)

	# Centros de esquina en orden antihorario (CCW) comenzando por arriba-derecha.
	var corners: Array[Dictionary] = [
		{"center": Vector2(hw - r, hh - r), "start": 0.0, "end": PI * 0.5},
		{"center": Vector2(-hw + r, hh - r), "start": PI * 0.5, "end": PI},
		{"center": Vector2(-hw + r, -hh + r), "start": PI, "end": PI * 1.5},
		{"center": Vector2(hw - r, -hh + r), "start": PI * 1.5, "end": TAU},
	]

	for c: Dictionary in corners:
		var center_val: Variant = c.get("center", Vector2.ZERO)
		var center: Vector2 = center_val if center_val is Vector2 else Vector2.ZERO
		var a_start: float = float(c.get("start", 0.0))
		var a_end: float = float(c.get("end", 0.0))
		for s: int in range(CORNER_SEGMENTS + 1):
			var t: float = float(s) / float(CORNER_SEGMENTS)
			var ang: float = lerpf(a_start, a_end, t)
			pts.append(center + Vector2(cos(ang), sin(ang)) * r)

	return pts


static func _add_front_surface(mesh: ArrayMesh, perimeter: PackedVector2Array, half_t: float) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var normal: Vector3 = Vector3(0.0, 0.0, 1.0)
	var center_pos: Vector3 = Vector3(0.0, 0.0, half_t)
	var center_uv: Vector2 = Vector2(0.5, 0.5)
	var count: int = perimeter.size()

	for i: int in range(count):
		var p0: Vector2 = perimeter[i]
		var p1: Vector2 = perimeter[(i + 1) % count]

		# Bobinado CW visto desde +Z -> (center, p1, p0) genera normal +Z en Godot 4.
		_emit_vertex(st, center_pos, normal, center_uv)
		_emit_vertex(st, Vector3(p1.x, p1.y, half_t), normal, _front_uv(p1))
		_emit_vertex(st, Vector3(p0.x, p0.y, half_t), normal, _front_uv(p0))

	st.generate_tangents()
	st.commit(mesh)


static func _add_back_surface(mesh: ArrayMesh, perimeter: PackedVector2Array, half_t: float) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var normal: Vector3 = Vector3(0.0, 0.0, -1.0)
	var center_pos: Vector3 = Vector3(0.0, 0.0, -half_t)
	var center_uv: Vector2 = Vector2(0.5, 0.5)
	var count: int = perimeter.size()

	for i: int in range(count):
		var p0: Vector2 = perimeter[i]
		var p1: Vector2 = perimeter[(i + 1) % count]

		# Bobinado CW visto desde -Z -> (center, p0, p1) genera normal -Z en Godot 4.
		_emit_vertex(st, center_pos, normal, center_uv)
		_emit_vertex(st, Vector3(p0.x, p0.y, -half_t), normal, _back_uv(p0))
		_emit_vertex(st, Vector3(p1.x, p1.y, -half_t), normal, _back_uv(p1))

	st.generate_tangents()
	st.commit(mesh)


static func _add_edge_surface(mesh: ArrayMesh, perimeter: PackedVector2Array, half_t: float) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var count: int = perimeter.size()
	for i: int in range(count):
		var p0: Vector2 = perimeter[i]
		var p1: Vector2 = perimeter[(i + 1) % count]
		var tangent_2d: Vector2 = p1 - p0
		var outward_2d: Vector2 = Vector2(tangent_2d.y, -tangent_2d.x).normalized()
		if outward_2d.length_squared() < 0.0001:
			outward_2d = p0.normalized()
		var edge_normal: Vector3 = Vector3(outward_2d.x, outward_2d.y, 0.0)

		var f0: Vector3 = Vector3(p0.x, p0.y, half_t)
		var f1: Vector3 = Vector3(p1.x, p1.y, half_t)
		var b0: Vector3 = Vector3(p0.x, p0.y, -half_t)
		var b1: Vector3 = Vector3(p1.x, p1.y, -half_t)

		var u0: float = float(i) / float(count)
		var u1: float = float(i + 1) / float(count)

		# Triángulo 1: (f0, f1, b1)
		_emit_vertex(st, f0, edge_normal, Vector2(u0, 0.0))
		_emit_vertex(st, f1, edge_normal, Vector2(u1, 0.0))
		_emit_vertex(st, b1, edge_normal, Vector2(u1, 1.0))

		# Triángulo 2: (f0, b1, b0)
		_emit_vertex(st, f0, edge_normal, Vector2(u0, 0.0))
		_emit_vertex(st, b1, edge_normal, Vector2(u1, 1.0))
		_emit_vertex(st, b0, edge_normal, Vector2(u0, 1.0))

	st.generate_tangents()
	st.commit(mesh)


static func _emit_vertex(st: SurfaceTool, pos: Vector3, normal: Vector3, uv: Vector2) -> void:
	st.set_normal(normal)
	st.set_uv(uv)
	st.add_vertex(pos)


static func _front_uv(p: Vector2) -> Vector2:
	return Vector2((p.x / CARD_WIDTH) + 0.5, 0.5 - (p.y / CARD_HEIGHT))


static func _back_uv(p: Vector2) -> Vector2:
	return Vector2(0.5 - (p.x / CARD_WIDTH), 0.5 - (p.y / CARD_HEIGHT))
