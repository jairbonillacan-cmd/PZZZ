class_name BoosterPack3D
extends Node3D
## Sobre 3D metálico con tira superior articulada en 8 segmentos con bisagra real y mallas compartidas.

const PACK_WIDTH: float = 0.092
const PACK_BODY_HEIGHT: float = 0.116
const STRIP_HEIGHT: float = 0.022
const PACK_DEPTH: float = 0.006
const STRIP_SEGMENTS: int = 8

static var _shared_body_mats_by_set: Dictionary = {}
static var _shared_shell_mats_by_set: Dictionary = {}
static var _shared_strip_mat: StandardMaterial3D = null
static var _shared_body_mesh: BoxMesh = null
static var _shared_front_quad_mesh: QuadMesh = null
static var _shared_crimp_mesh: BoxMesh = null
static var _shared_seam_mesh: BoxMesh = null
static var _shared_seg_mesh: BoxMesh = null

var set_id: String = "set_01_origins"
var tear_progress: float = 0.0

var _pack_body: MeshInstance3D = null
var _pack_front_art: MeshInstance3D = null
var _top_strip_root: Node3D = null
var _strip_segments: Array[Node3D] = []
var _strip_base_x: Array[float] = []
var _is_built: bool = false


static func clear_caches() -> void:
	_shared_body_mats_by_set.clear()
	_shared_shell_mats_by_set.clear()
	_shared_strip_mat = null
	_shared_body_mesh = null
	_shared_front_quad_mesh = null
	_shared_crimp_mesh = null
	_shared_seam_mesh = null
	_shared_seg_mesh = null


func _ready() -> void:
	_build_geometry()
	var shell_mat: StandardMaterial3D = _get_or_create_shell_mat(set_id)
	if _pack_body != null:
		_pack_body.set_surface_override_material(0, shell_mat)
	var body_mat: StandardMaterial3D = _get_or_create_body_mat(set_id)
	if _pack_front_art != null:
		_pack_front_art.set_surface_override_material(0, body_mat)
	PackFoilRenderer.build_and_apply_pack_texture(self, body_mat, set_id)


func ensure_built() -> void:
	_build_geometry()


func set_tear_progress(p: float) -> void:
	_build_geometry()
	tear_progress = clampf(p, 0.0, 1.0)

	for i: int in range(STRIP_SEGMENTS):
		var seg: Node3D = _strip_segments[i]
		var base_x: float = _strip_base_x[i]
		var seg_local: float = clampf((tear_progress - float(i) / float(STRIP_SEGMENTS)) * 5.0, 0.0, 1.0)
		var smooth_p: float = seg_local * seg_local * (3.0 - 2.0 * seg_local)
		seg.position = Vector3(base_x, smooth_p * 0.018, smooth_p * 0.010)
		seg.rotation = Vector3(smooth_p * 0.65, 0.0, -smooth_p * 0.72)


func get_strip_segment(idx: int) -> Node3D:
	_build_geometry()
	if idx >= 0 and idx < _strip_segments.size():
		return _strip_segments[idx]
	return null


func get_strip_world_endpoints() -> Dictionary:
	_build_geometry()
	var y_strip: float = PACK_BODY_HEIGHT * 0.5 + STRIP_HEIGHT * 0.5
	var left_local: Vector3 = Vector3(-PACK_WIDTH * 0.5, y_strip, PACK_DEPTH * 0.5)
	var right_local: Vector3 = Vector3(PACK_WIDTH * 0.5, y_strip, PACK_DEPTH * 0.5)
	return {
		"left": to_global(left_local),
		"right": to_global(right_local),
	}


func play_discard_animation(instant: bool = false) -> void:
	if instant or DisplayServer.get_name() == "headless" or not is_inside_tree():
		visible = false
		if get_parent() != null:
			get_parent().remove_child(self)
		queue_free()
		return

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	if _top_strip_root != null:
		tween.tween_property(_top_strip_root, "position", _top_strip_root.position + Vector3(0.10, 0.14, 0.05), 0.22)
		tween.tween_property(_top_strip_root, "rotation", Vector3(0.55, 0.2, -0.95), 0.22)
	tween.tween_property(self, "position", position + Vector3(0.0, -0.19, 0.045), 0.24)
	tween.tween_property(self, "scale", Vector3(0.15, 0.15, 0.15), 0.24)
	tween.chain().tween_callback(queue_free)


func _get_or_create_body_mat(target_set_id: String) -> StandardMaterial3D:
	var key: String = target_set_id if not target_set_id.is_empty() else "set_01_origins"
	var raw: Variant = _shared_body_mats_by_set.get(key, null)
	if raw is StandardMaterial3D:
		return raw
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.metallic = 0.46
	mat.roughness = 0.34
	mat.metallic_specular = 0.40
	mat.clearcoat_enabled = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_shared_body_mats_by_set[key] = mat
	return mat


func _get_or_create_shell_mat(target_set_id: String) -> StandardMaterial3D:
	var key: String = target_set_id if not target_set_id.is_empty() else "set_01_origins"
	var raw: Variant = _shared_shell_mats_by_set.get(key, null)
	if raw is StandardMaterial3D:
		return raw
	var col: Color = Color("#1B1F54")
	if key == "set_02_abyss":
		col = Color("#0D1B38")
	elif key == "set_vintage_1999":
		col = Color("#4B1018")
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = 0.60
	mat.roughness = 0.32
	_shared_shell_mats_by_set[key] = mat
	return mat


func _ensure_shared_resources() -> void:
	if _shared_body_mesh != null:
		return

	_shared_strip_mat = StandardMaterial3D.new()
	_shared_strip_mat.albedo_color = Color("#E5B84B")
	_shared_strip_mat.metallic = 0.80
	_shared_strip_mat.roughness = 0.22
	_shared_strip_mat.clearcoat_enabled = true

	_shared_body_mesh = BoxMesh.new()
	_shared_body_mesh.size = Vector3(PACK_WIDTH, PACK_BODY_HEIGHT, PACK_DEPTH)
	_shared_body_mesh.material = _get_or_create_shell_mat("set_01_origins")

	_shared_front_quad_mesh = QuadMesh.new()
	_shared_front_quad_mesh.size = Vector2(PACK_WIDTH, PACK_BODY_HEIGHT)
	_shared_front_quad_mesh.material = _get_or_create_body_mat("set_01_origins")

	_shared_crimp_mesh = BoxMesh.new()
	_shared_crimp_mesh.size = Vector3(PACK_WIDTH, 0.008, PACK_DEPTH * 0.85)
	_shared_crimp_mesh.material = _shared_strip_mat

	_shared_seam_mesh = BoxMesh.new()
	_shared_seam_mesh.size = Vector3(PACK_WIDTH + 0.002, 0.0025, PACK_DEPTH * 1.04)
	_shared_seam_mesh.material = _shared_strip_mat

	var seg_w: float = PACK_WIDTH / float(STRIP_SEGMENTS)
	_shared_seg_mesh = BoxMesh.new()
	_shared_seg_mesh.size = Vector3(seg_w * 0.98, STRIP_HEIGHT, PACK_DEPTH * 0.92)
	_shared_seg_mesh.material = _shared_strip_mat


func _build_geometry() -> void:
	if _is_built:
		return
	_is_built = true
	_ensure_shared_resources()

	_pack_body = MeshInstance3D.new()
	_pack_body.name = "PackBody"
	_pack_body.mesh = _shared_body_mesh
	add_child(_pack_body)

	_pack_front_art = MeshInstance3D.new()
	_pack_front_art.name = "PackFrontArt"
	_pack_front_art.mesh = _shared_front_quad_mesh
	_pack_front_art.position = Vector3(0.0, 0.0, PACK_DEPTH * 0.5 + 0.0003)
	_pack_front_art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pack_front_art)

	var bottom_crimp: MeshInstance3D = MeshInstance3D.new()
	bottom_crimp.name = "BottomCrimp"
	bottom_crimp.mesh = _shared_crimp_mesh
	bottom_crimp.position = Vector3(0.0, -PACK_BODY_HEIGHT * 0.5 - 0.004, 0.0)
	add_child(bottom_crimp)

	var tear_seam: MeshInstance3D = MeshInstance3D.new()
	tear_seam.name = "TearSeam"
	tear_seam.mesh = _shared_seam_mesh
	tear_seam.position = Vector3(0.0, PACK_BODY_HEIGHT * 0.5, 0.0)
	add_child(tear_seam)

	# Pivote sobre la línea de costura superior para que cada segmento rote desde su bisagra inferior.
	_top_strip_root = Node3D.new()
	_top_strip_root.name = "TopStripRoot"
	_top_strip_root.position = Vector3(0.0, PACK_BODY_HEIGHT * 0.5, 0.0)
	add_child(_top_strip_root)

	var seg_w: float = PACK_WIDTH / float(STRIP_SEGMENTS)
	for i: int in range(STRIP_SEGMENTS):
		var pivot: Node3D = Node3D.new()
		pivot.name = "StripSeg_%d" % i
		var bx: float = -PACK_WIDTH * 0.5 + seg_w * (float(i) + 0.5)
		pivot.position = Vector3(bx, 0.0, 0.0)

		var seg_mesh_node: MeshInstance3D = MeshInstance3D.new()
		seg_mesh_node.mesh = _shared_seg_mesh
		seg_mesh_node.position = Vector3(0.0, STRIP_HEIGHT * 0.5, 0.0)
		pivot.add_child(seg_mesh_node)

		_top_strip_root.add_child(pivot)
		_strip_segments.append(pivot)
		_strip_base_x.append(bx)
