class_name SlabMeshBuilder
extends RefCounted
## Genera y cachea geometría 3D diferenciada por certificadora (PCA, VGS, CGA, LGA):
## cápsulas acrílicas biseladas con proporciones balanceadas, pozo interior continuo sin solapes alfa,
## muescas triangulares PCA y funda interna VGS.

const SLAB_CENTER_Y: float = 0.0155
const LABEL_CENTER_Y: float = 0.0745
const LABEL_WIDTH: float = 0.082
const LABEL_HEIGHT: float = 0.0246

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
				"width": 0.099,
				"height": 0.162,
				"depth": 0.0070,
				"corner_radius": 0.0032,
				"corner_segments": 6,
				"bevel_xy": 0.0030,
				"bevel_z": 0.0016,
				"well_width": 0.0836,
				"well_height": 0.1156,
				"well_rail_width": 0.0024,
				"well_corner_r": 0.0018,
				"well_depth": 0.0042,
				"has_label_window": true,
				"label_z_offset": 0.0007,
			}
		"CGA":
			# Acrílico ultra-cristalino con esquinas generosamente redondeadas y cantos muy pulidos
			return {
				"code": "CGA",
				"width": 0.095,
				"height": 0.158,
				"depth": 0.0050,
				"corner_radius": 0.0080,
				"corner_segments": 8,
				"bevel_xy": 0.0020,
				"bevel_z": 0.0010,
				"well_width": 0.0816,
				"well_height": 0.1136,
				"well_rail_width": 0.0015,
				"well_corner_r": 0.0036,
				"well_depth": 0.0028,
				"has_label_window": true,
				"label_z_offset": 0.0007,
			}
		"LGA":
			# Bloque monolítico de precisión con bordes afilados limpios y cero compartimento de papel
			return {
				"code": "LGA",
				"width": 0.094,
				"height": 0.157,
				"depth": 0.0054,
				"corner_radius": 0.0018,
				"corner_segments": 4,
				"bevel_xy": 0.0009,
				"bevel_z": 0.0006,
				"well_width": 0.0816,
				"well_height": 0.1136,
				"well_rail_width": 0.0014,
				"well_corner_r": 0.0012,
				"well_depth": 0.0026,
				"has_label_window": false,
				"label_z_offset": 0.0016,
			}
		_:
			# PCA (estilo PSA): carcasa estilizada y delgada con márgenes perimetrales simétricos
			return {
				"code": "PCA",
				"width": 0.094,
				"height": 0.157,
				"depth": 0.0044,
				"corner_radius": 0.0042,
				"corner_segments": 6,
				"bevel_xy": 0.0014,
				"bevel_z": 0.0008,
				"well_width": 0.0816,
				"well_height": 0.1136,
				"well_rail_width": 0.0022,
				"well_corner_r": 0.0024,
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

	# 4 pestañas triangulares limpias sin cajas solapadas en las esquinas internas del pozo PCA
	var hw: float = 0.0408
	var hh: float = 0.0568
	var arm: float = 0.0044
	var notch_depth: float = 0.0024

	var signs: Array[Vector2] = [
		Vector2(-1.0, 1.0),
		Vector2(1.0, 1.0),
		Vector2(-1.0, -1.0),
		Vector2(1.0, -1.0),
	]
	for s: Vector2 in signs:
		var p_corner: Vector2 = Vector2(s.x * hw, s.y * hh)
		var p_h: Vector2 = Vector2(s.x * (hw - arm), s.y * hh)
		var p_v: Vector2 = Vector2(s.x * hw, s.y * (hh - arm))
		_append_corner_prism_to_st(st, p_corner, p_h, p_v, notch_depth)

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
		_label_backing_mesh.size = Vector3(LABEL_WIDTH - 0.0006, LABEL_HEIGHT - 0.0006, 0.0010)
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
	var well_r: float = float(spec.get("well_corner_r", 0.0022))
	var rail_d: float = float(spec["well_depth"])
	var has_label_window: bool = bool(spec["has_label_window"])
	var segs: int = int(spec.get("corner_segments", 5))

	# 1. Marco continuo redondeado alrededor de la carta (0 solapes en esquinas)
	_append_rounded_frame_ring(
		st,
		0.0,
		well_w + rail_w * 2.0,
		well_h + rail_w * 2.0,
		well_r + rail_w,
		well_w,
		well_h,
		well_r,
		rail_d,
		segs
	)

	# 2. Ventana continua redondeada alrededor de la etiqueta (PCA, VGS, CGA; omitida en LGA monolítico)
	if has_label_window:
		var lbl_inner_w: float = LABEL_WIDTH + 0.0012
		var lbl_inner_h: float = LABEL_HEIGHT + 0.0012
		var lbl_rw: float = maxf(0.0014, rail_w * 0.78)
		var lbl_inner_r: float = minf(well_r * 0.65, 0.0018)
		_append_rounded_frame_ring(
			st,
			LABEL_CENTER_Y,
			lbl_inner_w + lbl_rw * 2.0,
			lbl_inner_h + lbl_rw * 2.0,
			lbl_inner_r + lbl_rw,
			lbl_inner_w,
			lbl_inner_h,
			lbl_inner_r,
			rail_d,
			maxi(3, segs - 1)
		)

	st.generate_tangents()
	return st.commit()


static func _append_rounded_frame_ring(
	st: SurfaceTool,
	center_y: float,
	outer_w: float,
	outer_h: float,
	outer_r: float,
	inner_w: float,
	inner_h: float,
	inner_r: float,
	depth: float,
	segs: int
) -> void:
	var half_d: float = depth * 0.5
	var outer_ring: Dictionary = _build_rounded_rect_ring(outer_w, outer_h, outer_r, segs)
	var inner_ring: Dictionary = _build_rounded_rect_ring(inner_w, inner_h, inner_r, segs)

	var o_pts: PackedVector2Array = outer_ring["points"] as PackedVector2Array
	var o_nrm: PackedVector2Array = outer_ring["normals"] as PackedVector2Array
	var o_u: PackedFloat32Array = outer_ring["u"] as PackedFloat32Array
	var i_pts: PackedVector2Array = inner_ring["points"] as PackedVector2Array
	var i_nrm: PackedVector2Array = inner_ring["normals"] as PackedVector2Array

	var count: int = o_pts.size()
	var front_n: Vector3 = Vector3(0.0, 0.0, 1.0)
	var back_n: Vector3 = Vector3(0.0, 0.0, -1.0)

	for i: int in range(count):
		var nxt: int = (i + 1) % count
		var u0: float = o_u[i]
		var u1: float = 1.0 if nxt == 0 else o_u[nxt]

		var of0: Vector3 = Vector3(o_pts[i].x, o_pts[i].y + center_y, half_d)
		var of1: Vector3 = Vector3(o_pts[nxt].x, o_pts[nxt].y + center_y, half_d)
		var ob0: Vector3 = Vector3(o_pts[i].x, o_pts[i].y + center_y, -half_d)
		var ob1: Vector3 = Vector3(o_pts[nxt].x, o_pts[nxt].y + center_y, -half_d)

		var if0: Vector3 = Vector3(i_pts[i].x, i_pts[i].y + center_y, half_d)
		var if1: Vector3 = Vector3(i_pts[nxt].x, i_pts[nxt].y + center_y, half_d)
		var ib0: Vector3 = Vector3(i_pts[i].x, i_pts[i].y + center_y, -half_d)
		var ib1: Vector3 = Vector3(i_pts[nxt].x, i_pts[nxt].y + center_y, -half_d)

		# Cara frontal del marco (+Z): (if0, of1, of0) y (if0, if1, of1)
		_emit_vertex(st, if0, front_n, Vector2(u0, 0.0))
		_emit_vertex(st, of1, front_n, Vector2(u1, 1.0))
		_emit_vertex(st, of0, front_n, Vector2(u0, 1.0))

		_emit_vertex(st, if0, front_n, Vector2(u0, 0.0))
		_emit_vertex(st, if1, front_n, Vector2(u1, 0.0))
		_emit_vertex(st, of1, front_n, Vector2(u1, 1.0))

		# Cara trasera del marco (-Z): (ib0, ob0, ob1) y (ib0, ob1, ib1)
		_emit_vertex(st, ib0, back_n, Vector2(u0, 0.0))
		_emit_vertex(st, ob0, back_n, Vector2(u0, 1.0))
		_emit_vertex(st, ob1, back_n, Vector2(u1, 1.0))

		_emit_vertex(st, ib0, back_n, Vector2(u0, 0.0))
		_emit_vertex(st, ob1, back_n, Vector2(u1, 1.0))
		_emit_vertex(st, ib1, back_n, Vector2(u1, 0.0))

		# Pared exterior mirando hacia afuera
		var on0: Vector3 = Vector3(o_nrm[i].x, o_nrm[i].y, 0.0).normalized()
		var on1: Vector3 = Vector3(o_nrm[nxt].x, o_nrm[nxt].y, 0.0).normalized()
		_emit_quad_strip(st, of0, of1, ob0, ob1, on0, on1, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0))

		# Pared interior mirando hacia el hueco de la carta/etiqueta
		var in0: Vector3 = Vector3(-i_nrm[i].x, -i_nrm[i].y, 0.0).normalized()
		var in1: Vector3 = Vector3(-i_nrm[nxt].x, -i_nrm[nxt].y, 0.0).normalized()
		_emit_quad_strip(st, if1, if0, ib1, ib0, in1, in0, Vector2(u1, 0.0), Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))


static func _append_corner_prism_to_st(
	st: SurfaceTool,
	p0: Vector2,
	p1: Vector2,
	p2: Vector2,
	depth: float
) -> void:
	var a: Vector2 = p0
	var b: Vector2 = p1
	var c: Vector2 = p2
	# Asegurar orden antihorario (CCW) en 2D para que todas las caras queden hacia afuera
	if (b - a).cross(c - a) < 0.0:
		var tmp: Vector2 = b
		b = c
		c = tmp

	var hz: float = depth * 0.5
	var af: Vector3 = Vector3(a.x, a.y, hz)
	var bf: Vector3 = Vector3(b.x, b.y, hz)
	var cf: Vector3 = Vector3(c.x, c.y, hz)
	var ab: Vector3 = Vector3(a.x, a.y, -hz)
	var bb: Vector3 = Vector3(b.x, b.y, -hz)
	var cb: Vector3 = Vector3(c.x, c.y, -hz)

	# Tapa frontal (+Z): (a, c, b)
	_emit_vertex(st, af, Vector3(0.0, 0.0, 1.0), Vector2(0.0, 0.0))
	_emit_vertex(st, cf, Vector3(0.0, 0.0, 1.0), Vector2(1.0, 0.0))
	_emit_vertex(st, bf, Vector3(0.0, 0.0, 1.0), Vector2(0.0, 1.0))

	# Tapa trasera (-Z): (a, b, c)
	_emit_vertex(st, ab, Vector3(0.0, 0.0, -1.0), Vector2(0.0, 0.0))
	_emit_vertex(st, bb, Vector3(0.0, 0.0, -1.0), Vector2(0.0, 1.0))
	_emit_vertex(st, cb, Vector3(0.0, 0.0, -1.0), Vector2(1.0, 0.0))

	var edges_f: Array[Array] = [
		[af, bf, ab, bb, b - a],
		[bf, cf, bb, cb, c - b],
		[cf, af, cb, ab, a - c],
	]
	for e_item: Array in edges_f:
		var f0: Vector3 = e_item[0] as Vector3
		var f1: Vector3 = e_item[1] as Vector3
		var b0: Vector3 = e_item[2] as Vector3
		var b1: Vector3 = e_item[3] as Vector3
		var d2: Vector2 = e_item[4] as Vector2
		var out_2d: Vector2 = Vector2(d2.y, -d2.x).normalized()
		var wn: Vector3 = Vector3(out_2d.x, out_2d.y, 0.0)
		_emit_quad_strip(st, f0, f1, b0, b1, wn, wn, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0))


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
