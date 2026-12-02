class_name DeskLamp
extends StaticBody3D
## Lámpara de escritorio articulada con tres modos de intensidad para tasación física de cartas.

enum LampMode {
	WARM_STANDARD,
	INSPECTION_HIGH,
	OFF,
}

@export var spot_light_path: NodePath = ^"SpotLight3D"
@export var bulb_mesh_path: NodePath = ^"BulbMesh"
@export var default_mode: LampMode = LampMode.WARM_STANDARD

var current_mode: LampMode = LampMode.WARM_STANDARD
var uv_blacklight_active: bool = false
var _spot_light: SpotLight3D = null
var _bulb_material: StandardMaterial3D = null


func _ready() -> void:
	_spot_light = get_node_or_null(spot_light_path) as SpotLight3D
	var bulb_mesh: MeshInstance3D = get_node_or_null(bulb_mesh_path) as MeshInstance3D
	if bulb_mesh != null:
		var mat: Material = bulb_mesh.get_active_material(0)
		if mat is StandardMaterial3D:
			var std_mat: StandardMaterial3D = mat
			_bulb_material = std_mat.duplicate() as StandardMaterial3D
			bulb_mesh.set_surface_override_material(0, _bulb_material)

	set_lamp_mode(default_mode)


func interact() -> void:
	var next_mode: LampMode = LampMode.WARM_STANDARD
	match current_mode:
		LampMode.WARM_STANDARD:
			next_mode = LampMode.INSPECTION_HIGH
		LampMode.INSPECTION_HIGH:
			next_mode = LampMode.OFF
		LampMode.OFF:
			next_mode = LampMode.WARM_STANDARD
	var audio: Node = get_node_or_null("/root/DeskAudio")
	if audio != null:
		audio.call("play_lamp_click")
	set_lamp_mode(next_mode)


func set_lamp_mode(mode: LampMode) -> void:
	var was_uv: bool = uv_blacklight_active
	uv_blacklight_active = false
	current_mode = mode
	var energy: float = 2.6
	var light_color: Color = Color("#ffd89b")
	var emission_energy: float = 2.2

	match current_mode:
		LampMode.WARM_STANDARD:
			energy = 2.6
			light_color = Color("#ffd89b")
			emission_energy = 2.2
		LampMode.INSPECTION_HIGH:
			energy = 5.2
			light_color = Color("#fff4e0")
			emission_energy = 4.6
		LampMode.OFF:
			energy = 0.0
			light_color = Color("#ffd89b")
			emission_energy = 0.0

	if _spot_light != null:
		_spot_light.light_energy = energy
		_spot_light.light_color = light_color
		_spot_light.visible = energy > 0.0

	if _bulb_material != null:
		_bulb_material.emission_enabled = emission_energy > 0.0
		_bulb_material.emission = light_color
		_bulb_material.emission_energy_multiplier = emission_energy

	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.set("uv_blacklight_active", false)
		if was_uv and events.has_signal("uv_mode_changed"):
			events.emit_signal("uv_mode_changed", false)
		events.emit_signal("lamp_mode_changed", get_mode_display_name(), energy)


func set_uv_blacklight(active: bool) -> void:
	if not active:
		set_lamp_mode(current_mode)
		return
	uv_blacklight_active = true
	var uv_energy: float = 4.2
	var uv_color: Color = Color("#7C3AED")
	if _spot_light != null:
		_spot_light.light_energy = uv_energy
		_spot_light.light_color = uv_color
		_spot_light.visible = true
	if _bulb_material != null:
		_bulb_material.emission_enabled = true
		_bulb_material.emission = Color("#8B5CF6")
		_bulb_material.emission_energy_multiplier = 4.2
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.set("uv_blacklight_active", true)
		if events.has_signal("uv_mode_changed"):
			events.emit_signal("uv_mode_changed", true)
		events.emit_signal("lamp_mode_changed", get_mode_display_name(), uv_energy)


func toggle_uv_blacklight() -> bool:
	var next_uv: bool = not uv_blacklight_active
	var audio: Node = get_node_or_null("/root/DeskAudio")
	if audio != null and audio.has_method("play_uv_toggle"):
		audio.call("play_uv_toggle", next_uv)
	set_uv_blacklight(next_uv)
	return uv_blacklight_active


func get_current_energy() -> float:
	if _spot_light != null:
		return _spot_light.light_energy
	return 0.0


func get_mode_display_name() -> String:
	if uv_blacklight_active:
		return "Luz Negra UV"
	match current_mode:
		LampMode.WARM_STANDARD:
			return "Cálida"
		LampMode.INSPECTION_HIGH:
			return "Tasación Intensa"
		LampMode.OFF:
			return "Apagada"
	return "Cálida"


func get_prompt_text() -> String:
	return "[E / Clic] Lámpara: %s" % get_mode_display_name()
