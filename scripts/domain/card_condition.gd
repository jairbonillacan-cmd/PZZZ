class_name CardCondition
extends RefCounted
## Estado físico determinista de una carta individual (centrado frente/reverso, esquinas individuales, bordes, superficie y rayones).

const CORNER_NAMES: Array[String] = ["TL", "TR", "BL", "BR"]

var defect_seed: int = 0
var centering_x: float = 0.50
var centering_y: float = 0.50
var back_centering_x: float = 0.50
var back_centering_y: float = 0.50
var corner_wear: float = 0.0
var corner_wear_per_corner: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var edge_wear: float = 0.0
var surface_wear: float = 0.0
var scratches: Array[Dictionary] = []
var misprint_type: String = ""
var authenticity_flag: String = "genuine"
var surface_dust: float = 0.0


static func create_pack_fresh(rng_seed: int) -> CardCondition:
	var cond: CardCondition = CardCondition.new()
	cond.defect_seed = absi(rng_seed)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = cond.defect_seed

	# Perfil Pack Fresh real: cero bordes comidos de uso y cero rayones diagonales humanos.
	cond.edge_wear = rng.randf_range(0.0, 0.008)
	cond.surface_wear = rng.randf_range(0.0, 0.009)

	var quality_roll: float = rng.randf()
	if quality_roll < 0.008:
		# <1% Misprint auténtico de imprenta (coleccionable para CGA ERROR)
		cond.corner_wear = rng.randf_range(0.002, 0.008)
		cond.corner_wear_per_corner = _generate_factory_back_dots(rng, 0, 0.0, 0.0)
		var mp_r: float = rng.randf()
		if mp_r < 0.50:
			var s_mp: float = -1.0 if rng.randf() < 0.5 else 1.0
			cond.misprint_type = "factory_miscut"
			cond.centering_x = clampf(0.50 + s_mp * rng.randf_range(0.195, 0.235), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.04, 0.04), 0.20, 0.80)
		elif mp_r < 0.80:
			cond.misprint_type = "holo_shift"
			cond.centering_x = clampf(0.50 + rng.randf_range(-0.035, 0.035), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.035, 0.035), 0.20, 0.80)
		else:
			cond.misprint_type = "ink_error"
			cond.centering_x = clampf(0.50 + rng.randf_range(-0.035, 0.035), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.035, 0.035), 0.20, 0.80)
	elif quality_roll < 0.415:
		# ~40.7% GEM MT 10 (rango real 35-45%): visualmente impecable de fábrica
		cond.centering_x = clampf(0.50 + rng.randf_range(-0.043, 0.043), 0.20, 0.80)
		cond.centering_y = clampf(0.50 + rng.randf_range(-0.043, 0.043), 0.20, 0.80)
		cond.corner_wear = rng.randf_range(0.0, 0.007)
		cond.corner_wear_per_corner = _generate_factory_back_dots(rng, 0, 0.0, 0.0)
	elif quality_roll < 0.895:
		# ~48.0% MINT 9 (rango real 45-50%): falla el 10 por UN solo detalle sutil de imprenta
		var flaw_roll: float = rng.randf()
		if flaw_roll < 0.52:
			# Defecto #1 de fábrica: ligero descentrado (56/44 a 59.7/40.3)
			var s9: float = -1.0 if rng.randf() < 0.5 else 1.0
			var shift9: float = rng.randf_range(0.056, 0.097)
			if rng.randf() < 0.72:
				cond.centering_x = clampf(0.50 + s9 * shift9, 0.20, 0.80)
				cond.centering_y = clampf(0.50 + rng.randf_range(-0.038, 0.038), 0.20, 0.80)
			else:
				cond.centering_x = clampf(0.50 + rng.randf_range(-0.038, 0.038), 0.20, 0.80)
				cond.centering_y = clampf(0.50 + s9 * shift9, 0.20, 0.80)
			cond.corner_wear = rng.randf_range(0.001, 0.008)
			cond.corner_wear_per_corner = _generate_factory_back_dots(rng, 0, 0.0, 0.0)
		elif flaw_roll < 0.80:
			# 1 micro-puntito blanco de cuchilla en una sola esquina del reverso
			cond.centering_x = clampf(0.50 + rng.randf_range(-0.042, 0.042), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.042, 0.042), 0.20, 0.80)
			cond.corner_wear = rng.randf_range(0.004, 0.010)
			cond.corner_wear_per_corner = _generate_factory_back_dots(rng, 1, 0.046, 0.066)
		else:
			# 1 print line recta (0° o 90°) ultra fina de rodillo de imprenta
			cond.centering_x = clampf(0.50 + rng.randf_range(-0.042, 0.042), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.042, 0.042), 0.20, 0.80)
			cond.corner_wear = rng.randf_range(0.001, 0.008)
			cond.corner_wear_per_corner = _generate_factory_back_dots(rng, 0, 0.0, 0.0)
			cond.scratches.append(_make_print_line(rng, 0.19, 0.235))
	else:
		# ~10.5% NM-MT 8 (rango real ~10%): defecto de imprenta más marcado, aún sin desgaste de uso
		var f8: float = rng.randf()
		if f8 < 0.50:
			# Descentrado notorio de fábrica (61/39 a 64.6/35.4)
			var s8: float = -1.0 if rng.randf() < 0.5 else 1.0
			cond.centering_x = clampf(0.50 + s8 * rng.randf_range(0.108, 0.146), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.045, 0.045), 0.20, 0.80)
			cond.corner_wear = rng.randf_range(0.003, 0.010)
			cond.corner_wear_per_corner = _generate_factory_back_dots(rng, 0, 0.0, 0.0)
		elif f8 < 0.78:
			# 2 esquinas con puntito de corte trasero + descentrado 61/39 a 63.5/36.5
			var s8b: float = -1.0 if rng.randf() < 0.5 else 1.0
			cond.centering_x = clampf(0.50 + s8b * rng.randf_range(0.106, 0.135), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.042, 0.042), 0.20, 0.80)
			cond.corner_wear = rng.randf_range(0.012, 0.022)
			cond.corner_wear_per_corner = _generate_factory_back_dots(rng, 2, 0.052, 0.075)
		else:
			# Par de print lines rectas de rodillo (0° / 90°)
			cond.centering_x = clampf(0.50 + rng.randf_range(-0.044, 0.044), 0.20, 0.80)
			cond.centering_y = clampf(0.50 + rng.randf_range(-0.044, 0.044), 0.20, 0.80)
			cond.corner_wear = rng.randf_range(0.003, 0.010)
			cond.corner_wear_per_corner = _generate_factory_back_dots(rng, 0, 0.0, 0.0)
			cond.scratches.append(_make_print_line(rng, 0.24, 0.275))
			cond.scratches.append(_make_print_line(rng, 0.24, 0.275))

	# Deriva realista de registro dúplex en la plancha trasera (frente y reverso se imprimen con tolerancia separada)
	var back_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	back_rng.seed = int(cond.defect_seed) ^ 0x3C79A1
	var mir_x: float = 1.0 - cond.centering_x
	var mir_y: float = cond.centering_y
	var back_roll: float = back_rng.randf()
	if back_roll < 0.60:
		cond.back_centering_x = clampf(mir_x + back_rng.randf_range(-0.025, 0.025), 0.26, 0.74)
		cond.back_centering_y = clampf(mir_y + back_rng.randf_range(-0.025, 0.025), 0.26, 0.74)
	elif back_roll < 0.88:
		var b_sign: float = -1.0 if back_rng.randf() < 0.5 else 1.0
		var shift_amt: float = back_rng.randf_range(0.08, 0.18)
		if back_rng.randf() < 0.65:
			cond.back_centering_x = clampf(0.50 + b_sign * shift_amt, 0.26, 0.74)
			cond.back_centering_y = clampf(mir_y + back_rng.randf_range(-0.04, 0.04), 0.26, 0.74)
		else:
			cond.back_centering_x = clampf(mir_x + back_rng.randf_range(-0.04, 0.04), 0.26, 0.74)
			cond.back_centering_y = clampf(0.50 + b_sign * shift_amt, 0.26, 0.74)
	else:
		# Clásico reverso descentrado (~69/31 a 73.5/26.5): válido para PCA 10 (<=75/25) pero bloquea VGS 10 / CGA Pristine
		var heavy_sign: float = -1.0 if back_rng.randf() < 0.5 else 1.0
		var heavy_amt: float = back_rng.randf_range(0.19, 0.235)
		cond.back_centering_x = clampf(0.50 + heavy_sign * heavy_amt, 0.26, 0.74)
		cond.back_centering_y = clampf(mir_y + back_rng.randf_range(-0.04, 0.04), 0.26, 0.74)

	return cond


static func create_vintage_pack_fresh(rng_seed: int) -> CardCondition:
	var cond: CardCondition = CardCondition.new()
	cond.defect_seed = absi(rng_seed)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = cond.defect_seed ^ 0x1999BEEF

	# Control de calidad estricto de imprenta 1999: sin desgaste humano de uso, pero con más descentrado,
	# puntitos traseros de cuchilla 1999 y print lines rectas de rodillo; GEM MT 10 (~14%) es genuinamente raro.
	cond.edge_wear = rng.randf_range(0.0, 0.010)
	cond.surface_wear = rng.randf_range(0.0, 0.012)

	var quality_roll: float = rng.randf()
	if quality_roll < 0.14:
		cond.centering_x = clampf(0.50 + rng.randf_range(-0.042, 0.042), 0.20, 0.80)
		cond.centering_y = clampf(0.50 + rng.randf_range(-0.042, 0.042), 0.20, 0.80)
		cond.corner_wear = rng.randf_range(0.0, 0.008)
		cond.corner_wear_per_corner = _generate_factory_back_dots(rng, 0, 0.0, 0.0)
	elif quality_roll < 0.68:
		var sign_x: float = -1.0 if rng.randf() < 0.5 else 1.0
		cond.centering_x = clampf(0.50 + sign_x * rng.randf_range(0.056, 0.098), 0.20, 0.80)
		cond.centering_y = clampf(0.50 + rng.randf_range(-0.048, 0.048), 0.20, 0.80)
		cond.corner_wear = rng.randf_range(0.005, 0.012)
		var v_dots: int = 1 if rng.randf() < 0.65 else 0
		cond.corner_wear_per_corner = _generate_factory_back_dots(rng, v_dots, 0.046, 0.068)
		if rng.randf() < 0.45:
			cond.scratches.append(_make_print_line(rng, 0.19, 0.24))
	else:
		var sign_dir: float = -1.0 if rng.randf() < 0.5 else 1.0
		cond.centering_x = clampf(0.50 + sign_dir * rng.randf_range(0.108, 0.148), 0.20, 0.80)
		cond.centering_y = clampf(0.50 + rng.randf_range(-0.055, 0.055), 0.20, 0.80)
		cond.corner_wear = rng.randf_range(0.012, 0.022)
		cond.corner_wear_per_corner = _generate_factory_back_dots(rng, 2, 0.055, 0.082)
		var pl_cnt: int = rng.randi_range(1, 2)
		for _i: int in range(pl_cnt):
			cond.scratches.append(_make_print_line(rng, 0.23, 0.27))

	# Polvo leve de bodega antigua (limpiable con Paño de Microfibra antes de gradear)
	if rng.randf() < 0.45:
		cond.surface_dust = snappedf(rng.randf_range(0.04, 0.11), 0.005)

	var back_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	back_rng.seed = int(cond.defect_seed) ^ 0x4D81C3
	var mir_x: float = 1.0 - cond.centering_x
	var mir_y: float = cond.centering_y
	if back_rng.randf() < 0.45:
		cond.back_centering_x = clampf(mir_x + back_rng.randf_range(-0.035, 0.035), 0.25, 0.75)
		cond.back_centering_y = clampf(mir_y + back_rng.randf_range(-0.035, 0.035), 0.25, 0.75)
	else:
		var b_sign: float = -1.0 if back_rng.randf() < 0.5 else 1.0
		cond.back_centering_x = clampf(0.50 + b_sign * back_rng.randf_range(0.11, 0.23), 0.25, 0.75)
		cond.back_centering_y = clampf(mir_y + back_rng.randf_range(-0.05, 0.05), 0.25, 0.75)

	return cond


static func create_used_condition(rng_seed: int, wear_tier: String = "mixed") -> CardCondition:
	var cond: CardCondition = CardCondition.new()
	cond.defect_seed = absi(rng_seed)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = cond.defect_seed ^ 0x501A7ED

	# Perfil Played / Used para clientes de convención y lotes usados (PSA/PCA 4-8):
	# bordes blanqueados alrededor, varias esquinas tocadas y rayones diagonales por juego sin funda.
	var resolved_tier: String = wear_tier
	if resolved_tier == "mixed" or resolved_tier.is_empty():
		var tier_roll: float = rng.randf()
		if tier_roll < 0.45:
			resolved_tier = "light_play"
		elif tier_roll < 0.85:
			resolved_tier = "moderate_play"
		else:
			resolved_tier = "heavy_play"

	if resolved_tier == "light_play":
		cond.centering_x = clampf(0.50 + rng.randf_range(-0.068, 0.068), 0.20, 0.80)
		cond.centering_y = clampf(0.50 + rng.randf_range(-0.068, 0.068), 0.20, 0.80)
		cond.corner_wear = rng.randf_range(0.145, 0.210)
		cond.edge_wear = rng.randf_range(0.135, 0.200)
		cond.surface_wear = rng.randf_range(0.085, 0.140)
		cond.scratches.append(_make_diagonal_scratch(rng, 0.34, 0.45))
	elif resolved_tier == "moderate_play":
		cond.centering_x = clampf(0.50 + rng.randf_range(-0.085, 0.085), 0.20, 0.80)
		cond.centering_y = clampf(0.50 + rng.randf_range(-0.085, 0.085), 0.20, 0.80)
		cond.corner_wear = rng.randf_range(0.195, 0.275)
		cond.edge_wear = rng.randf_range(0.185, 0.260)
		cond.surface_wear = rng.randf_range(0.115, 0.175)
		var sc_mp: int = rng.randi_range(1, 2)
		for _i: int in range(sc_mp):
			cond.scratches.append(_make_diagonal_scratch(rng, 0.34, 0.46))
	else:
		cond.centering_x = clampf(0.50 + rng.randf_range(-0.105, 0.105), 0.20, 0.80)
		cond.centering_y = clampf(0.50 + rng.randf_range(-0.105, 0.105), 0.20, 0.80)
		cond.corner_wear = rng.randf_range(0.245, 0.340)
		cond.edge_wear = rng.randf_range(0.225, 0.320)
		cond.surface_wear = rng.randf_range(0.145, 0.220)
		for _i: int in range(2):
			cond.scratches.append(_make_diagonal_scratch(rng, 0.38, 0.50))

	cond.corner_wear_per_corner = _generate_corner_weights(rng, cond.corner_wear)

	var back_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	back_rng.seed = int(cond.defect_seed) ^ 0x6B29E1
	cond.back_centering_x = clampf((1.0 - cond.centering_x) + back_rng.randf_range(-0.055, 0.055), 0.20, 0.80)
	cond.back_centering_y = clampf(cond.centering_y + back_rng.randf_range(-0.055, 0.055), 0.20, 0.80)
	return cond


static func create_from_params(
	rng_seed: int,
	cx: float,
	cy: float,
	corners: float,
	edges: float,
	surface: float,
	scratch_list: Array[Dictionary] = [],
	p_misprint_type: String = "",
	back_cx: float = -1.0,
	back_cy: float = -1.0
) -> CardCondition:
	var cond: CardCondition = CardCondition.new()
	cond.defect_seed = absi(rng_seed)
	cond.centering_x = clampf(cx, 0.15, 0.85)
	cond.centering_y = clampf(cy, 0.15, 0.85)
	cond.back_centering_x = clampf(1.0 - cond.centering_x, 0.10, 0.90) if back_cx < 0.0 else clampf(back_cx, 0.10, 0.90)
	cond.back_centering_y = cond.centering_y if back_cy < 0.0 else clampf(back_cy, 0.10, 0.90)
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


func worst_back_centering_ratio() -> float:
	var x_ratio: float = maxf(back_centering_x, 1.0 - back_centering_x)
	var y_ratio: float = maxf(back_centering_y, 1.0 - back_centering_y)
	return maxf(x_ratio, y_ratio)


func max_single_corner_wear() -> float:
	var worst: float = corner_wear
	for c_val: float in corner_wear_per_corner:
		if c_val > worst:
			worst = c_val
	return worst


func worst_corner_name() -> String:
	var best_idx: int = 0
	var best_val: float = -1.0
	for i: int in range(mini(corner_wear_per_corner.size(), CORNER_NAMES.size())):
		if corner_wear_per_corner[i] > best_val:
			best_val = corner_wear_per_corner[i]
			best_idx = i
	return CORNER_NAMES[best_idx]


func detect_misprint_kind() -> String:
	if not misprint_type.is_empty():
		return misprint_type
	var has_miscut_shift: bool = (worst_centering_ratio() >= 0.68 or worst_back_centering_ratio() >= 0.84)
	if has_miscut_shift and corner_wear <= 0.08 and edge_wear <= 0.08 and surface_wear <= 0.08:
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


func is_authentic() -> bool:
	return authenticity_flag == "genuine"


func get_effective_surface_wear() -> float:
	return clampf(surface_wear + surface_dust, 0.0, 1.0)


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
		"back_centering_x": back_centering_x,
		"back_centering_y": back_centering_y,
		"corner_wear": corner_wear,
		"corner_wear_per_corner": corners_arr,
		"edge_wear": edge_wear,
		"surface_wear": surface_wear,
		"scratches": scratch_out,
		"misprint_type": misprint_type,
		"authenticity_flag": authenticity_flag,
		"surface_dust": surface_dust,
	}


static func from_dict(data: Dictionary) -> CardCondition:
	var cond: CardCondition = CardCondition.new()
	cond.defect_seed = int(data.get("defect_seed", 0))
	cond.centering_x = float(data.get("centering_x", 0.5))
	cond.centering_y = float(data.get("centering_y", 0.5))
	cond.back_centering_x = float(data.get("back_centering_x", 1.0 - cond.centering_x))
	cond.back_centering_y = float(data.get("back_centering_y", cond.centering_y))
	cond.corner_wear = float(data.get("corner_wear", 0.0))
	cond.edge_wear = float(data.get("edge_wear", 0.0))
	cond.surface_wear = float(data.get("surface_wear", 0.0))
	cond.misprint_type = str(data.get("misprint_type", ""))
	cond.authenticity_flag = str(data.get("authenticity_flag", "genuine"))
	if cond.authenticity_flag.is_empty():
		cond.authenticity_flag = "genuine"
	cond.surface_dust = clampf(float(data.get("surface_dust", 0.0)), 0.0, 1.0)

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


static func is_axis_aligned_print_line(scratch: Dictionary) -> bool:
	var ang: float = float(scratch.get("angle", 0.0))
	return absf(sin(ang)) < 0.035 or absf(cos(ang)) < 0.035


static func _make_print_line(rng: RandomNumberGenerator, min_sev: float, max_sev: float) -> Dictionary:
	var ang: float = 0.0 if rng.randf() < 0.5 else (PI * 0.5)
	return {
		"uv": Vector2(rng.randf_range(0.26, 0.74), rng.randf_range(0.20, 0.50)),
		"angle": ang,
		"length": rng.randf_range(0.38, 0.68),
		"severity": rng.randf_range(min_sev, max_sev),
	}


static func _make_diagonal_scratch(rng: RandomNumberGenerator, min_sev: float, max_sev: float) -> Dictionary:
	var sgn: float = -1.0 if rng.randf() < 0.5 else 1.0
	var base_q: float = 0.0 if rng.randf() < 0.5 else PI
	var ang: float = base_q + sgn * rng.randf_range(0.24, 1.32)
	return {
		"uv": Vector2(rng.randf_range(0.16, 0.84), rng.randf_range(0.16, 0.84)),
		"angle": ang,
		"length": rng.randf_range(0.09, 0.28),
		"severity": rng.randf_range(min_sev, max_sev),
	}


static func _make_scratch(rng: RandomNumberGenerator, min_sev: float, max_sev: float) -> Dictionary:
	return _make_diagonal_scratch(rng, min_sev, max_sev)


static func _generate_factory_back_dots(
	rng: RandomNumberGenerator,
	dot_count: int,
	dot_min: float,
	dot_max: float
) -> PackedFloat32Array:
	var result: PackedFloat32Array = PackedFloat32Array()
	for _i: int in range(4):
		result.append(rng.randf_range(0.001, 0.008))
	var clamped_cnt: int = clampi(dot_count, 0, 4)
	if clamped_cnt <= 0:
		return result
	var order: Array[int] = [0, 1, 2, 3]
	for idx: int in range(3, 0, -1):
		var swap_i: int = rng.randi_range(0, idx)
		var tmp: int = order[idx]
		order[idx] = order[swap_i]
		order[swap_i] = tmp
	for d_i: int in range(clamped_cnt):
		result[order[d_i]] = clampf(rng.randf_range(dot_min, dot_max), 0.0, 1.0)
	return result


static func _generate_corner_weights(rng: RandomNumberGenerator, base_wear: float) -> PackedFloat32Array:
	var result: PackedFloat32Array = PackedFloat32Array()
	for _i: int in range(4):
		var jitter: float = rng.randf_range(0.65, 1.35)
		result.append(clampf(base_wear * jitter, 0.0, 1.0))
	return result
