class_name CardMaterialFactory
extends RefCounted
## Construye ShaderMaterial independientes para frente y reverso conectando acabados y defectos físicos.

const FRONT_SHADER_PATH: String = "res://shaders/card_front.gdshader"
const BACK_SHADER_PATH: String = "res://shaders/card_back.gdshader"

static var _front_shader: Shader = null
static var _back_shader: Shader = null


static func finish_to_mode(finish: String) -> int:
	match finish:
		"standard":
			return 0
		"reverse_holo":
			return 1
		"holo_foil":
			return 2
		"full_art_holo":
			return 3
		"gold_etched":
			return 4
		"cosmos_holo":
			return 5
	return 0


static func authenticity_to_mode(authenticity_flag: String) -> int:
	match authenticity_flag:
		"counterfeit":
			return 1
		"altered_ink":
			return 2
	return 0


static func create_front_material(card_inst: CardInstance, mask_tex: Texture2D) -> ShaderMaterial:
	if _front_shader == null:
		_front_shader = load(FRONT_SHADER_PATH) as Shader

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _front_shader
	mat.set_shader_parameter("mask_tex", mask_tex)

	var finish_name: String = card_inst.finish if card_inst != null else "standard"
	mat.set_shader_parameter("finish_mode", finish_to_mode(finish_name))
	mat.set_shader_parameter("uv_blacklight", 0.0)

	var cond: CardCondition = card_inst.condition if card_inst != null and card_inst.condition != null else CardCondition.new()
	_apply_condition_uniforms(mat, cond)
	return mat


static func create_back_material(card_inst: CardInstance) -> ShaderMaterial:
	if _back_shader == null:
		_back_shader = load(BACK_SHADER_PATH) as Shader

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _back_shader
	mat.set_shader_parameter("uv_blacklight", 0.0)

	var cond: CardCondition = card_inst.condition if card_inst != null and card_inst.condition != null else CardCondition.new()
	_apply_condition_uniforms(mat, cond)
	return mat


static func apply_condition_to_material(mat: Material, cond: CardCondition) -> void:
	if mat is ShaderMaterial and cond != null:
		var smat: ShaderMaterial = mat
		_apply_condition_uniforms(smat, cond)


static func clear_cached_shaders() -> void:
	_front_shader = null
	_back_shader = null


static func clear_caches() -> void:
	clear_cached_shaders()


static func _apply_condition_uniforms(mat: ShaderMaterial, cond: CardCondition) -> void:
	mat.set_shader_parameter("surface_wear", cond.get_effective_surface_wear())
	mat.set_shader_parameter("edge_wear", clampf(cond.edge_wear, 0.0, 1.0))
	mat.set_shader_parameter("defect_seed", cond.defect_seed)
	mat.set_shader_parameter("authenticity_mode", authenticity_to_mode(cond.authenticity_flag))

	var c_arr: PackedFloat32Array = cond.corner_wear_per_corner
	var corner_vec: Vector4 = Vector4(cond.corner_wear, cond.corner_wear, cond.corner_wear, cond.corner_wear)
	if c_arr.size() >= 4:
		corner_vec = Vector4(c_arr[0], c_arr[1], c_arr[2], c_arr[3])
	mat.set_shader_parameter("corner_wear_vec", corner_vec)

	var scratch_vecs: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	var sev_vals: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var count: int = mini(cond.scratches.size(), 4)

	for i: int in range(count):
		var sd: Dictionary = cond.scratches[i]
		var raw_uv: Variant = sd.get("uv", Vector2(0.5, 0.5))
		var uv: Vector2 = raw_uv if raw_uv is Vector2 else Vector2(0.5, 0.5)
		var angle: float = float(sd.get("angle", 0.0))
		var length: float = float(sd.get("length", 0.15))
		var sev: float = float(sd.get("severity", 0.0))
		scratch_vecs[i] = Vector4(uv.x, uv.y, angle, length)
		sev_vals[i] = sev

	mat.set_shader_parameter("scratch_count", count)
	mat.set_shader_parameter("scratch_data", scratch_vecs)
	mat.set_shader_parameter("scratch_severities", Vector4(sev_vals[0], sev_vals[1], sev_vals[2], sev_vals[3]))
