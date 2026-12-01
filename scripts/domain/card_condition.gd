class_name CardCondition
extends RefCounted
## Estado físico determinista de una carta individual (centrado, esquinas, bordes, superficie y rayones).

var defect_seed: int = 0
var centering_x: float = 0.50
var centering_y: float = 0.50
var corner_wear: float = 0.0
var corner_wear_per_corner: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var edge_wear: float = 0.0
var surface_wear: float = 0.0
var scratches: Array[Dictionary] = []
var misprint_type: String = ""


static func create_pack_fresh(rng_seed: int) -> CardCondition:
	var cond: CardCondition = CardCondition.new()
	cond.defect_seed = absi(rng_seed)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = cond.defect_seed

	var quality_roll: float = rng.randf()
	if quality_roll < 0.28:
		# Candidata real a GEM MT 10 (~28% de cartas recién impresas)
		cond.centering_x = clampf(0.50 + rng.randf_range(-0.042, 0.042), 0.20, 0.80)
		cond.centering_y = clampf(0.50 + rng.randf_range(-0.042, 0.042), 0.20, 0.80)
		cond.corner_wear = rng.randf_range(0.0, 0.025)
		cond.edge_wear = rng.randf_range(0.0, 0.025)
		cond.surface_wear = rng.randf_range(0.0, 0.022)
		if rng.randf() < 0.15:
			cond.scratches.append(_make_scratch(rng, 0.05, 0.12))
	elif quality_roll < 0.80:
		# Rango MINT 9 (~52%): ligero descentrado o micro-marca de fábrica
		var off_axis: int = rng.randi_range(0, 2)
		if off_axis == 0:
			var sign_x: float = -1.0 if rng.randf() < 0.5 else 1.0
			cond.centering_x = clampf(0.50 + sign_x * rng.randf_range(0.055, 0.092), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.04, 0.04), 0.20, 0.80)
			cond.corner_wear = rng.randf_range(0.01, 0.06)
			cond.edge_wear = rng.randf_range(0.01, 0.06)
			cond.surface_wear = rng.randf_range(0.01, 0.05)
		elif off_axis == 1:
			cond.centering_x = clampf(0.50 + rng.randf_range(-0.045, 0.045), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.045, 0.045), 0.20, 0.80)
			cond.corner_wear = rng.randf_range(0.07, 0.13)
			cond.edge_wear = rng.randf_range(0.05, 0.11)
			cond.surface_wear = rng.randf_range(0.02, 0.06)
		else:
			cond.centering_x = clampf(0.50 + rng.randf_range(-0.045, 0.045), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.045, 0.045), 0.20, 0.80)
			cond.corner_wear = rng.randf_range(0.01, 0.05)
			cond.edge_wear = rng.randf_range(0.01, 0.05)
			cond.surface_wear = rng.randf_range(0.03, 0.07)
			cond.scratches.append(_make_scratch(rng, 0.22, 0.34))
	else:
		# Rango NM-MT 8 (~20%): descentrado visible o línea de rodillo de imprenta
		var defect_kind: int = rng.randi_range(0, 1)
		if defect_kind == 0:
			var sign_dir: float = -1.0 if rng.randf() < 0.5 else 1.0
			cond.centering_x = clampf(0.50 + sign_dir * rng.randf_range(0.105, 0.145), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.05, 0.05), 0.20, 0.80)
			cond.corner_wear = rng.randf_range(0.03, 0.11)
			cond.edge_wear = rng.randf_range(0.03, 0.11)
			cond.surface_wear = rng.randf_range(0.02, 0.08)
		else:
			cond.centering_x = clampf(0.50 + rng.randf_range(-0.06, 0.06), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.06, 0.06), 0.20, 0.80)
			cond.corner_wear = rng.randf_range(0.14, 0.22)
			cond.edge_wear = rng.randf_range(0.12, 0.20)
			cond.surface_wear = rng.randf_range(0.06, 0.14)
			var scratch_count: int = rng.randi_range(1, 2)
			for _i: int in range(scratch_count):
				cond.scratches.append(_make_scratch(rng, 0.35, 0.55))

	cond.corner_wear_per_corner = _generate_corner_weights(rng, cond.corner_wear)
	return cond


static func create_from_params(
	rng_seed: int,
	cx: float,
	cy: float,
	corners: float,
	edges: float,
	surface: float,
	scratch_list: Array[Dictionary] = [],
	p_misprint_type: String = ""
) -> CardCondition:
	var cond: CardCondition = CardCondition.new()
	cond.defect_seed = absi(rng_seed)
	cond.centering_x = clampf(cx, 0.15, 0.85)
	cond.centering_y = clampf(cy, 0.15, 0.85)
	cond.corner_wear = clampf(corners, 0.0, 1.0)
	cond.edge_wear = clampf(edges, 0.0, 1.0)
	cond.surface_wear = clampf(surface, 0.0, 1.0)
	cond.misprint_type = p_misprint_type

	for item: Dictionary in scratch_list:
		cond.scratches.append(item.duplicate(true))

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = cond.defect_seed
	cond.corner_wear_per_corner = _generate_corner_weights(rng, cond.corner_wear)
	return cond


func worst_centering_ratio() -> float:
	var x_ratio: float = maxf(centering_x, 1.0 - centering_x)
	var y_ratio: float = maxf(centering_y, 1.0 - centering_y)
	return maxf(x_ratio, y_ratio)


func detect_misprint_kind() -> String:
	if not misprint_type.is_empty():
		return misprint_type
	if worst_centering_ratio() >= 0.68 and corner_wear <= 0.08 and edge_wear <= 0.08 and surface_wear <= 0.08:
		return "factory_miscut"
	return ""


static func get_misprint_display_name(kind: String) -> String:
	match kind:
		"factory_miscut":
			return "FACTORY MISCUT"
		"holo_shift":
			return "HOLO SHIFT"
		"ink_error":
			return "INK ERROR"
	return "PRINT ERROR"


func to_dict() -> Dictionary:
	var scratch_out: Array[Dictionary] = []
	for s: Dictionary in scratches:
		var uv_val: Variant = s.get("uv", Vector2(0.5, 0.5))
		var uv_vec: Vector2 = uv_val if uv_val is Vector2 else Vector2(0.5, 0.5)
		scratch_out.append({
			"uv_x": uv_vec.x,
			"uv_y": uv_vec.y,
			"angle": float(s.get("angle", 0.0)),
			"length": float(s.get("length", 0.1)),
			"severity": float(s.get("severity", 0.2)),
		})

	var corners_arr: Array[float] = []
	for c: float in corner_wear_per_corner:
		corners_arr.append(c)

	return {
		"defect_seed": defect_seed,
		"centering_x": centering_x,
		"centering_y": centering_y,
		"corner_wear": corner_wear,
		"corner_wear_per_corner": corners_arr,
		"edge_wear": edge_wear,
		"surface_wear": surface_wear,
		"scratches": scratch_out,
		"misprint_type": misprint_type,
	}


static func from_dict(data: Dictionary) -> CardCondition:
	var cond: CardCondition = CardCondition.new()
	cond.defect_seed = int(data.get("defect_seed", 0))
	cond.centering_x = float(data.get("centering_x", 0.5))
	cond.centering_y = float(data.get("centering_y", 0.5))
	cond.corner_wear = float(data.get("corner_wear", 0.0))
	cond.edge_wear = float(data.get("edge_wear", 0.0))
	cond.surface_wear = float(data.get("surface_wear", 0.0))
	cond.misprint_type = str(data.get("misprint_type", ""))

	var raw_corners: Variant = data.get("corner_wear_per_corner", [])
	var packed: PackedFloat32Array = PackedFloat32Array()
	if raw_corners is Array:
		var c_arr: Array = raw_corners
		for v: Variant in c_arr:
			packed.append(float(v))
	while packed.size() < 4:
		packed.append(cond.corner_wear)
	cond.corner_wear_per_corner = packed

	var raw_scratches: Variant = data.get("scratches", [])
	if raw_scratches is Array:
		var s_arr: Array = raw_scratches
		for item: Variant in s_arr:
			if item is Dictionary:
				var sd: Dictionary = item
				cond.scratches.append({
					"uv": Vector2(float(sd.get("uv_x", 0.5)), float(sd.get("uv_y", 0.5))),
					"angle": float(sd.get("angle", 0.0)),
					"length": float(sd.get("length", 0.1)),
					"severity": float(sd.get("severity", 0.2)),
				})
	return cond


static func _make_scratch(rng: RandomNumberGenerator, min_sev: float, max_sev: float) -> Dictionary:
	return {
		"uv": Vector2(rng.randf_range(0.15, 0.85), rng.randf_range(0.15, 0.85)),
		"angle": rng.randf_range(-PI, PI),
		"length": rng.randf_range(0.08, 0.28),
		"severity": rng.randf_range(min_sev, max_sev),
	}


static func _generate_corner_weights(rng: RandomNumberGenerator, base_wear: float) -> PackedFloat32Array:
	var result: PackedFloat32Array = PackedFloat32Array()
	for _i: int in range(4):
		var jitter: float = rng.randf_range(0.65, 1.35)
		result.append(clampf(base_wear * jitter, 0.0, 1.0))
	return result
