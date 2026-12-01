class_name SlabMeshBuilder
extends RefCounted
## Genera y cachea geometría 3D diferenciada por certificadora (PCA, VGS, CGA, LGA):
## cápsulas acrílicas biseladas con esquinas redondeadas, pozo interior de carta,
## muescas de esquina PCA y funda interna VGS.

const SLAB_CENTER_Y: float = 0.014
const LABEL_CENTER_Y: float = 0.0725
const LABEL_WIDTH: float = 0.080
const LABEL_HEIGHT: float = 0.024

static var _shell_meshes: Dictionary = {}
static var _well_meshes: Dictionary = {}
static var _pca_notches_mesh: ArrayMesh = null
static var _vgs_sleeve_mesh: ArrayMesh = null
static var _label_quad_mesh: QuadMesh = null
static var _label_backing_mesh: BoxMesh = null


static func clear_caches() -> void:
	_shell_meshes.clear()
	_well_meshes.clear()
	_pca_notches_mesh = null
	_vgs_sleeve_mesh = null
	_label_quad_mesh = null
	_label_backing_mesh = null


static func get_company_spec(company_code: String) -> Dictionary:
	var code: String = company_code.to_upper()
	match code:
		"VGS":
			# Carcasa notablemente más gruesa y pesada con bisel marcado y espacio para inner sleeve
			return {
				"code": "VGS",
				"width": 0.098,
				"height": 0.152,
				"depth": 0.0068,
				"corner_radius": 0.0030,
				"corner_segments": 6,
				"bevel_xy": 0.0028,
				"bevel_z": 0.0015,
				"well_width": 0.0836,
				"well_height": 0.1156,
				"well_rail_width": 0.0024,
				"well_depth": 0.0042,
				"has_label_window": true,
				"label_z_offset": 0.0007,
			}
		"CGA":
			# Acrílico ultra-cristalino con esquinas generosamente redondeadas y cantos muy pulidos
			return {
				"code": "CGA",
				"width": 0.095,
				"height": 0.149,
				"depth": 0.0050,
				"corner_radius": 0.0076,
				"corner_segments": 8,
				"bevel_xy": 0.0020,
				"bevel_z": 0.0010,
				"well_width": 0.0816,
				"well_height": 0.1136,
				"well_rail_width": 0.0016,
				"well_depth": 0.0028,
				"has_label_window": true,
				"label_z_offset": 0.0007,
			}
		"LGA":
			# Bloque monolítico de precisión con bordes afilados limpios y cero compartimento de papel
			return {
				"code": "LGA",
				"width": 0.094,
				"height": 0.148,
				"depth": 0.0054,
				"corner_radius": 0.0016,
				"corner_segments": 4,
				"bevel_xy": 0.0009,
				"bevel_z": 0.0006,
				"well_width": 0.0816,
				"well_height": 0.1136,
				"well_rail_width": 0.0014,
				"well_depth": 0.0026,
				"has_label_window": false,
				"label_z_offset": 0.0016,
			}
		_:
			# PCA (estilo PSA): carcasa estilizada y delgada con rieles interiores esmerilados
			return {
				"code": "PCA",
				"width": 0.094,
				"height": 0.148,
				"depth": 0.0044,
				"corner_radius": 0.0042,
				"corner_segments": 6,
				"bevel_xy": 0.0014,
				"bevel_z": 0.0008,
				"well_width": 0.0816,
				"well_height": 0.1136,
				"well_rail_width": 0.0024,
				"well_depth": 0.0028,
				"has_label_window": true,
				"label_z_offset": 0.0007,
			}


static func get_shell_mesh(company_code: String) -> ArrayMesh:
	var spec: Dictionary = get_company_spec(company_code)
	var key: String = str(spec["code"])
	if _shell_meshes.has(key):
		var cached: Variant = _shell_meshes[key]
		if cached is ArrayMesh:
			return cached

	var mesh: ArrayMesh = _build_beveled_capsule_mesh(
		float(spec["width"]),
		float(spec["height"]),
		float(spec["depth"]),
		float(spec["corner_radius"]),
		int(spec["corner_segments"]),
		float(spec["bevel_xy"]),
		float(spec["bevel_z"])
	)
	_shell_meshes[key] = mesh
	return mesh


static func get_inner_well_mesh(company_code: String) -> ArrayMesh:
	var spec: Dictionary = get_company_spec(company_code)
	var key: String = str(spec["code"])
	if _well_meshes.has(key):
		var cached: Variant = _well_meshes[key]
		if cached is ArrayMesh:
			return cached

	var mesh: ArrayMesh = _build_inner_well_mesh(spec)
	_well_meshes[key] = mesh
	return mesh


static func get_pca_corner_notches_mesh() -> ArrayMesh:
	if _pca_notches_mesh != null:
		return _pca_notches_mesh

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 4 muescas interiores discretas en las esquinas del pozo PCA (enmarcando las curvas de la carta sin tapar arte)
	var hw: float = 0.0408
	var hh: float = 0.0568
	var notch_arm: float = 0.0046
	var notch_thick: float = 0.0015
	var notch_depth: float = 0.0024

	var signs: Array[Vector2] = [
		Vector2(-1.0, 1.0),
		Vector2(1.0, 1.0),
		Vector2(-1.0, -1.0),
		Vector2(1.0, -1.0),
	]
	for s: Vector2 in signs:
		var sx: float = s.x
		var sy: float = s.y
		# Brazo horizontal interior en cada esquina
		var hx: float = sx * (hw - notch_arm * 0.5)
		var hy: float = sy * (hh - notch_thick * 0.5)
		_append_box_to_st(st, Vector3(hx, hy, 0.0), Vector3(notch_arm, notch_thick, notch_depth))
		# Brazo vertical interior en cada esquina
		var vx: float = sx * (hw - notch_thick * 0.5)
		var vy: float = sy * (hh - notch_arm * 0.5)
		_append_box_to_st(st, Vector3(vx, vy, 0.0), Vector3(notch_thick, notch_arm, notch_depth))

	st.generate_tangents()
	_pca_notches_mesh = st.commit()
	return _pca_notches_mesh


static func get_vgs_inner_sleeve_mesh() -> ArrayMesh:
	if _vgs_sleeve_mesh != null:
		return _vgs_sleeve_mesh

	# Funda interior transparente ajustada a la carta dentro del pozo profundo de VGS
	_vgs_sleeve_mesh = _build_beveled_capsule_mesh(
		0.0826,
		0.1146,
		0.0019,
		0.0012,
		3,
		0.0003,
		0.0003
	)
	return _vgs_sleeve_mesh


static func get_label_quad_mesh() -> QuadMesh:
	if _label_quad_mesh == null:
		_label_quad_mesh = QuadMesh.new()
		_label_quad_mesh.size = Vector2(LABEL_WIDTH, LABEL_HEIGHT)
	return _label_quad_mesh


static func get_label_backing_mesh() -> BoxMesh:
	if _label_backing_mesh == null:
		_label_backing_mesh = BoxMesh.new()
		_label_backing_mesh.size = Vector3(LABEL_WIDTH, LABEL_HEIGHT, 0.0011)
	return _label_backing_mesh


static func _build_beveled_capsule_mesh(
	w: float,
	h: float,
	d: float,
	r: float,
	corner_segs: int,
	bevel_xy: float,
	bevel_z: float
) -> ArrayMesh:
	var half_d: float = d * 0.5
	var bxy: float = minf(bevel_xy, minf(w, h) * 0.12)
	var bz: float = minf(bevel_z, half_d * 0.45)

	var inner_w: float = w - bxy * 2.0
	var inner_h: float = h - bxy * 2.0
	var inner_r: float = maxf(0.0005, r - bxy)

	var outer_ring: Dictionary = _build_rounded_rect_ring(w, h, r, corner_segs)
	var inner_ring: Dictionary = _build_rounded_rect_ring(inner_w, inner_h, inner_r, corner_segs)

	var outer_pts: PackedVector2Array = outer_ring["points"] as PackedVector2Array
	var outer_nrm: PackedVector2Array = outer_ring["normals"] as PackedVector2Array
	var outer_u: PackedFloat32Array = outer_ring["u"] as PackedFloat32Array
	var inner_pts: PackedVector2Array = inner_ring["points"] as PackedVector2Array
	var inner_nrm: PackedVector2Array = inner_ring["normals"] as PackedVector2Array

	var count: int = outer_pts.size()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Cara frontal plana (+Z)
	var front_n: Vector3 = Vector3(0.0, 0.0, 1.0)
	var front_center: Vector3 = Vector3(0.0, 0.0, half_d)
	for i: int in range(count):
		var p0: Vector2 = inner_pts[i]
		var p1: Vector2 = inner_pts[(i + 1) % count]
		_emit_vertex(st, front_center, front_n, Vector2(0.5, 0.5))
		_emit_vertex(st, Vector3(p1.x, p1.y, half_d), front_n, _planar_uv(p1, w, h, false))
		_emit_vertex(st, Vector3(p0.x, p0.y, half_d), front_n, _planar_uv(p0, w, h, false))

	# 2. Cara trasera plana (-Z)
	var back_n: Vector3 = Vector3(0.0, 0.0, -1.0)
	var back_center: Vector3 = Vector3(0.0, 0.0, -half_d)
	for i: int in range(count):
		var p0: Vector2 = inner_pts[i]
		var p1: Vector2 = inner_pts[(i + 1) % count]
		_emit_vertex(st, back_center, back_n, Vector2(0.5, 0.5))
		_emit_vertex(st, Vector3(p0.x, p0.y, -half_d), back_n, _planar_uv(p0, w, h, true))
		_emit_vertex(st, Vector3(p1.x, p1.y, -half_d), back_n, _planar_uv(p1, w, h, true))

	# 3. Bisel frontal (anillo interior z=+half_d -> anillo exterior z=+half_d-bz)
	for i: int in range(count):
		var nxt: int = (i + 1) % count
		var a0: Vector3 = Vector3(inner_pts[i].x, inner_pts[i].y, half_d)
		var a1: Vector3 = Vector3(inner_pts[nxt].x, inner_pts[nxt].y, half_d)
		var b0: Vector3 = Vector3(outer_pts[i].x, outer_pts[i].y, half_d - bz)
		var b1: Vector3 = Vector3(outer_pts[nxt].x, outer_pts[nxt].y, half_d - bz)

		var n0: Vector3 = Vector3(inner_nrm[i].x * bz, inner_nrm[i].y * bz, bxy).normalized()
		var n1: Vector3 = Vector3(inner_nrm[nxt].x * bz, inner_nrm[nxt].y * bz, bxy).normalized()
		var u0: float = outer_u[i]
		var u1: float = 1.0 if nxt == 0 else outer_u[nxt]

		_emit_quad_strip(st, a0, a1, b0, b1, n0, n1, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u0, 0.2), Vector2(u1, 0.2))

	# 4. Canto lateral exterior (z=+half_d-bz -> z=-half_d+bz) con UV.y = 0..1 para la soldadura ultrasónica en 0.5
	for i: int in range(count):
		var nxt: int = (i + 1) % count
		var a0: Vector3 = Vector3(outer_pts[i].x, outer_pts[i].y, half_d - bz)
		var a1: Vector3 = Vector3(outer_pts[nxt].x, outer_pts[nxt].y, half_d - bz)
		var b0: Vector3 = Vector3(outer_pts[i].x, outer_pts[i].y, -half_d + bz)
		var b1: Vector3 = Vector3(outer_pts[nxt].x, outer_pts[nxt].y, -half_d + bz)

		var n0: Vector3 = Vector3(outer_nrm[i].x, outer_nrm[i].y, 0.0).normalized()
		var n1: Vector3 = Vector3(outer_nrm[nxt].x, outer_nrm[nxt].y, 0.0).normalized()
		var u0: float = outer_u[i]
		var u1: float = 1.0 if nxt == 0 else outer_u[nxt]

		_emit_quad_strip(st, a0, a1, b0, b1, n0, n1, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0))

	# 5. Bisel trasero (anillo exterior z=-half_d+bz -> anillo interior z=-half_d)
	for i: int in range(count):
		var nxt: int = (i + 1) % count
		var a0: Vector3 = Vector3(outer_pts[i].x, outer_pts[i].y, -half_d + bz)
		var a1: Vector3 = Vector3(outer_pts[nxt].x, outer_pts[nxt].y, -half_d + bz)
		var b0: Vector3 = Vector3(inner_pts[i].x, inner_pts[i].y, -half_d)
		var b1: Vector3 = Vector3(inner_pts[nxt].x, inner_pts[nxt].y, -half_d)

		var n0: Vector3 = Vector3(outer_nrm[i].x * bz, outer_nrm[i].y * bz, -bxy).normalized()
		var n1: Vector3 = Vector3(outer_nrm[nxt].x * bz, outer_nrm[nxt].y * bz, -bxy).normalized()
		var u0: float = outer_u[i]
		var u1: float = 1.0 if nxt == 0 else outer_u[nxt]

		_emit_quad_strip(st, a0, a1, b0, b1, n0, n1, Vector2(u0, 0.8), Vector2(u1, 0.8), Vector2(u0, 1.0), Vector2(u1, 1.0))

	st.generate_tangents()
	return st.commit()


static func _build_inner_well_mesh(spec: Dictionary) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var well_w: float = float(spec["well_width"])
	var well_h: float = float(spec["well_height"])
	var rail_w: float = float(spec["well_rail_width"])
	var rail_d: float = float(spec["well_depth"])
	var has_label_window: bool = bool(spec["has_label_window"])

	var half_w: float = well_w * 0.5
	var half_h: float = well_h * 0.5

	# Pozo interior alrededor de la carta (centrado en 0,0,0 — deja holgura limpia sin tocar el arte)
	# Riel izquierdo y derecho del pozo de la carta
	_append_box_to_st(st, Vector3(-half_w - rail_w * 0.5, 0.0, 0.0), Vector3(rail_w, well_h + rail_w * 2.0, rail_d))
	_append_box_to_st(st, Vector3(half_w + rail_w * 0.5, 0.0, 0.0), Vector3(rail_w, well_h + rail_w * 2.0, rail_d))
	# Riel inferior y superior del pozo de la carta
	_append_box_to_st(st, Vector3(0.0, -half_h - rail_w * 0.5, 0.0), Vector3(well_w, rail_w, rail_d))
	_append_box_to_st(st, Vector3(0.0, half_h + rail_w * 0.5, 0.0), Vector3(well_w, rail_w, rail_d))

	if has_label_window:
		# Marco interior de la ventana de etiqueta (PCA, VGS, CGA; omitido en LGA monolítico)
		var lbl_w: float = LABEL_WIDTH + 0.0012
		var lbl_h: float = LABEL_HEIGHT + 0.0012
		var lbl_rw: float = maxf(0.0014, rail_w * 0.80)
		var lbl_hw: float = lbl_w * 0.5
		var lbl_hh: float = lbl_h * 0.5
		var cy: float = LABEL_CENTER_Y

		_append_box_to_st(st, Vector3(-lbl_hw - lbl_rw * 0.5, cy, 0.0), Vector3(lbl_rw, lbl_h + lbl_rw * 2.0, rail_d))
		_append_box_to_st(st, Vector3(lbl_hw + lbl_rw * 0.5, cy, 0.0), Vector3(lbl_rw, lbl_h + lbl_rw * 2.0, rail_d))
		_append_box_to_st(st, Vector3(0.0, cy - lbl_hh - lbl_rw * 0.5, 0.0), Vector3(lbl_w, lbl_rw, rail_d))
		_append_box_to_st(st, Vector3(0.0, cy + lbl_hh + lbl_rw * 0.5, 0.0), Vector3(lbl_w, lbl_rw, rail_d))

	st.generate_tangents()
	return st.commit()


static func _build_rounded_rect_ring(w: float, h: float, r: float, segs: int) -> Dictionary:
	var pts: PackedVector2Array = PackedVector2Array()
	var nrms: PackedVector2Array = PackedVector2Array()
	var hw: float = w * 0.5
	var hh: float = h * 0.5
	var rad: float = clampf(r, 0.0004, minf(hw, hh) * 0.45)
	var corner_steps: int = maxi(2, segs)

	var corners: Array[Dictionary] = [
		{"center": Vector2(hw - rad, hh - rad), "start": 0.0, "end": PI * 0.5},
		{"center": Vector2(-hw + rad, hh - rad), "start": PI * 0.5, "end": PI},
		{"center": Vector2(-hw + rad, -hh + rad), "start": PI, "end": PI * 1.5},
		{"center": Vector2(hw - rad, -hh + rad), "start": PI * 1.5, "end": TAU},
	]

	for c: Dictionary in corners:
		var raw_center: Variant = c.get("center", Vector2.ZERO)
		var center: Vector2 = raw_center if raw_center is Vector2 else Vector2.ZERO
		var a_start: float = float(c.get("start", 0.0))
		var a_end: float = float(c.get("end", 0.0))
		for s: int in range(corner_steps + 1):
			var t: float = float(s) / float(corner_steps)
			var ang: float = lerpf(a_start, a_end, t)
			var dir: Vector2 = Vector2(cos(ang), sin(ang))
			pts.append(center + dir * rad)
			nrms.append(dir)

	var u_coords: PackedFloat32Array = PackedFloat32Array()
	var total_len: float = 0.0
	var count: int = pts.size()
	u_coords.resize(count)
	if count > 0:
		u_coords[0] = 0.0
		for i: int in range(1, count):
			total_len += pts[i].distance_to(pts[i - 1])
			u_coords[i] = total_len
		total_len += pts[0].distance_to(pts[count - 1])
		if total_len > 0.00001:
			for i: int in range(count):
				u_coords[i] = u_coords[i] / total_len

	return {
		"points": pts,
		"normals": nrms,
		"u": u_coords,
	}


static func _append_box_to_st(st: SurfaceTool, center: Vector3, sz: Vector3) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5

	var p000: Vector3 = center + Vector3(-hx, -hy, -hz)
	var p100: Vector3 = center + Vector3(hx, -hy, -hz)
	var p110: Vector3 = center + Vector3(hx, hy, -hz)
	var p010: Vector3 = center + Vector3(-hx, hy, -hz)

	var p001: Vector3 = center + Vector3(-hx, -hy, hz)
	var p101: Vector3 = center + Vector3(hx, -hy, hz)
	var p111: Vector3 = center + Vector3(hx, hy, hz)
	var p011: Vector3 = center + Vector3(-hx, hy, hz)

	# Frente (+Z) — CW visto desde +Z: (TL, TR, BR, BL)
	_emit_flat_quad(st, p011, p111, p101, p001, Vector3(0.0, 0.0, 1.0))
	# Atrás (-Z) — CW visto desde -Z
	_emit_flat_quad(st, p110, p010, p000, p100, Vector3(0.0, 0.0, -1.0))
	# Derecha (+X)
	_emit_flat_quad(st, p111, p110, p100, p101, Vector3(1.0, 0.0, 0.0))
	# Izquierda (-X)
	_emit_flat_quad(st, p010, p011, p001, p000, Vector3(-1.0, 0.0, 0.0))
	# Arriba (+Y)
	_emit_flat_quad(st, p010, p110, p111, p011, Vector3(0.0, 1.0, 0.0))
	# Abajo (-Y)
	_emit_flat_quad(st, p001, p101, p100, p000, Vector3(0.0, -1.0, 0.0))


static func _emit_flat_quad(
	st: SurfaceTool,
	tl: Vector3,
	tr: Vector3,
	br: Vector3,
	bl: Vector3,
	n: Vector3
) -> void:
	# En Godot 4, (tl, tr, br) y (tl, br, bl) cuando tl->tr->br es CW visto desde +n produce normal +n
	_emit_vertex(st, tl, n, Vector2(0.0, 0.0))
	_emit_vertex(st, tr, n, Vector2(1.0, 0.0))
	_emit_vertex(st, br, n, Vector2(1.0, 1.0))

	_emit_vertex(st, tl, n, Vector2(0.0, 0.0))
	_emit_vertex(st, br, n, Vector2(1.0, 1.0))
	_emit_vertex(st, bl, n, Vector2(0.0, 1.0))


static func _emit_quad_strip(
	st: SurfaceTool,
	a0: Vector3,
	a1: Vector3,
	b0: Vector3,
	b1: Vector3,
	n0: Vector3,
	n1: Vector3,
	uva0: Vector2,
	uva1: Vector2,
	uvb0: Vector2,
	uvb1: Vector2
) -> void:
	_emit_vertex(st, a0, n0, uva0)
	_emit_vertex(st, a1, n1, uva1)
	_emit_vertex(st, b1, n1, uvb1)

	_emit_vertex(st, a0, n0, uva0)
	_emit_vertex(st, b1, n1, uvb1)
	_emit_vertex(st, b0, n0, uvb0)


static func _emit_vertex(st: SurfaceTool, pos: Vector3, normal: Vector3, uv: Vector2) -> void:
	st.set_normal(normal)
	st.set_uv(uv)
	st.add_vertex(pos)


static func _planar_uv(p: Vector2, w: float, h: float, flip_x: bool) -> Vector2:
	var u: float = (0.5 - p.x / w) if flip_x else (0.5 + p.x / w)
	var v: float = 0.5 - p.y / h
	return Vector2(u, v)
