class_name AppSettingsManager
extends Node
## Autoload (AppSettings): gestiona calidad gráfica multi-PC, controles FPS, audio e icono de ventana.

enum QualityPreset {
	LOW = 0,
	MEDIUM = 1,
	HIGH = 2,
}

const DEFAULT_SETTINGS_PATH: String = "user://settings.json"
const APP_ICON_PATH: String = "res://assets/branding/app_icon.svg"

var quality_preset: int = QualityPreset.MEDIUM
var mouse_sensitivity: float = 0.0022
var fps_fov: float = 70.0
var head_bob_enabled: bool = true
var camera_smoothing_enabled: bool = true
var invert_y_axis: bool = false
var master_volume_linear: float = 0.85
var show_fps_counter: bool = false
## Escala de toda la interfaz 2D (HUD, modales, cel). 1.0 = diseño base 1920x1080.
var ui_scale: float = 1.0
var _last_applied_preset: int = -1

const UI_SCALE_MIN: float = 0.85
const UI_SCALE_MAX: float = 1.30


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if FileAccess.file_exists(DEFAULT_SETTINGS_PATH):
		load_settings(DEFAULT_SETTINGS_PATH)
	_apply_master_volume()
	_apply_window_icon()
	_apply_ui_scale()


func set_quality_preset(preset: int, persist: bool = true) -> void:
	quality_preset = clampi(preset, QualityPreset.LOW, QualityPreset.HIGH)
	if persist and DisplayServer.get_name() != "headless":
		save_settings(DEFAULT_SETTINGS_PATH)
	_emit_settings_changed()


func set_mouse_sensitivity(value: float, persist: bool = true) -> void:
	mouse_sensitivity = clampf(value, 0.0006, 0.0060)
	if persist and DisplayServer.get_name() != "headless":
		save_settings(DEFAULT_SETTINGS_PATH)
	_emit_settings_changed()


func set_fps_fov(fov_deg: float, persist: bool = true) -> void:
	fps_fov = clampf(fov_deg, 60.0, 90.0)
	if persist and DisplayServer.get_name() != "headless":
		save_settings(DEFAULT_SETTINGS_PATH)
	_emit_settings_changed()


func set_head_bob_enabled(enabled: bool, persist: bool = true) -> void:
	head_bob_enabled = enabled
	if persist and DisplayServer.get_name() != "headless":
		save_settings(DEFAULT_SETTINGS_PATH)
	_emit_settings_changed()


func set_camera_smoothing_enabled(enabled: bool, persist: bool = true) -> void:
	camera_smoothing_enabled = enabled
	if persist and DisplayServer.get_name() != "headless":
		save_settings(DEFAULT_SETTINGS_PATH)
	_emit_settings_changed()


func set_invert_y_axis(enabled: bool, persist: bool = true) -> void:
	invert_y_axis = enabled
	if persist and DisplayServer.get_name() != "headless":
		save_settings(DEFAULT_SETTINGS_PATH)
	_emit_settings_changed()


func set_show_fps_counter(enabled: bool, persist: bool = true) -> void:
	show_fps_counter = enabled
	if persist and DisplayServer.get_name() != "headless":
		save_settings(DEFAULT_SETTINGS_PATH)
	_emit_settings_changed()


func set_master_volume_linear(linear_val: float, persist: bool = true) -> void:
	master_volume_linear = clampf(linear_val, 0.0, 1.0)
	_apply_master_volume()
	if persist and DisplayServer.get_name() != "headless":
		save_settings(DEFAULT_SETTINGS_PATH)
	_emit_settings_changed()


func set_ui_scale(value: float, persist: bool = true) -> void:
	ui_scale = clampf(snappedf(value, 0.05), UI_SCALE_MIN, UI_SCALE_MAX)
	_apply_ui_scale()
	if persist and DisplayServer.get_name() != "headless":
		save_settings(DEFAULT_SETTINGS_PATH)
	_emit_settings_changed()


func get_quality_display_name(preset: int = -1) -> String:
	var target: int = quality_preset if preset < 0 else preset
	match target:
		QualityPreset.LOW:
			return "Baja (PCs Modestas)"
		QualityPreset.MEDIUM:
			return "Media (Equilibrada)"
		QualityPreset.HIGH:
			return "Alta (Ultra)"
	return "Media (Equilibrada)"


func get_particle_scale() -> float:
	match quality_preset:
		QualityPreset.LOW:
			return 0.35
		QualityPreset.MEDIUM:
			return 0.75
		QualityPreset.HIGH:
			return 1.0
	return 0.75


func apply_graphics_to_scene(
	vp: Viewport,
	env: Environment,
	_ceiling_light: Light3D = null,
	lamp_spot: SpotLight3D = null
) -> void:
	var is_headless: bool = DisplayServer.get_name() == "headless"
	var preset_changed: bool = (_last_applied_preset != quality_preset)
	_last_applied_preset = quality_preset

	match quality_preset:
		QualityPreset.LOW:
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				vp.scaling_3d_scale = 0.85
				vp.positional_shadow_atlas_size = 1024
			if not is_headless and preset_changed:
				RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			if env != null:
				env.ssao_enabled = false
				env.glow_enabled = false
				env.glow_bloom = 0.0
				env.glow_hdr_threshold = 1.65
			if lamp_spot != null:
				lamp_spot.shadow_enabled = false

		QualityPreset.MEDIUM:
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_2X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				vp.scaling_3d_scale = 1.0
				vp.positional_shadow_atlas_size = 2048
			if not is_headless and preset_changed:
				RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
				RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
			if env != null:
				env.ssao_enabled = true
				env.ssao_intensity = 0.85
				env.glow_enabled = true
				env.glow_bloom = 0.0
				env.glow_hdr_threshold = 1.65
				env.glow_intensity = 0.28
			if lamp_spot != null:
				lamp_spot.shadow_enabled = true

		QualityPreset.HIGH:
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_4X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				vp.scaling_3d_scale = 1.0
				vp.positional_shadow_atlas_size = 4096
			if not is_headless and preset_changed:
				RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
				RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
			if env != null:
				env.ssao_enabled = true
				env.ssao_intensity = 1.0
				env.glow_enabled = true
				env.glow_bloom = 0.0
				env.glow_hdr_threshold = 1.60
				env.glow_intensity = 0.34
			if lamp_spot != null:
				lamp_spot.shadow_enabled = true


func save_settings(path: String = DEFAULT_SETTINGS_PATH) -> bool:
	var payload: Dictionary = {
		"quality_preset": quality_preset,
		"mouse_sensitivity": mouse_sensitivity,
		"fps_fov": fps_fov,
		"head_bob_enabled": head_bob_enabled,
		"camera_smoothing_enabled": camera_smoothing_enabled,
		"invert_y_axis": invert_y_axis,
		"master_volume_linear": master_volume_linear,
		"show_fps_counter": show_fps_counter,
		"ui_scale": ui_scale,
	}
	var json_text: String = JSON.stringify(payload, "\t")
	var tmp_path: String = path + ".tmp"
	var tmp_file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp_file != null:
		tmp_file.store_string(json_text)
		tmp_file.flush()
		tmp_file.close()
		var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
		var abs_dst: String = ProjectSettings.globalize_path(path)
		if DirAccess.rename_absolute(abs_tmp, abs_dst) == OK:
			return true
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(json_text)
	file.flush()
	file.close()
	return true


func load_settings(path: String = DEFAULT_SETTINGS_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed

	quality_preset = clampi(int(data.get("quality_preset", quality_preset)), QualityPreset.LOW, QualityPreset.HIGH)
	mouse_sensitivity = clampf(float(data.get("mouse_sensitivity", mouse_sensitivity)), 0.0006, 0.0060)
	fps_fov = clampf(float(data.get("fps_fov", fps_fov)), 60.0, 90.0)
	head_bob_enabled = bool(data.get("head_bob_enabled", head_bob_enabled))
	camera_smoothing_enabled = bool(data.get("camera_smoothing_enabled", camera_smoothing_enabled))
	invert_y_axis = bool(data.get("invert_y_axis", invert_y_axis))
	master_volume_linear = clampf(float(data.get("master_volume_linear", master_volume_linear)), 0.0, 1.0)
	show_fps_counter = bool(data.get("show_fps_counter", show_fps_counter))
	ui_scale = snappedf(clampf(float(data.get("ui_scale", ui_scale)), UI_SCALE_MIN, UI_SCALE_MAX), 0.05)
	_apply_master_volume()
	_apply_ui_scale()
	return true


func _apply_master_volume() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx < 0:
		return
	if master_volume_linear <= 0.001:
		AudioServer.set_bus_mute(bus_idx, true)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(master_volume_linear))


func _apply_ui_scale() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	get_tree().root.content_scale_factor = ui_scale


func _apply_window_icon() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not ResourceLoader.exists(APP_ICON_PATH):
		return
	var icon_res: Resource = load(APP_ICON_PATH)
	if icon_res is Texture2D:
		var tex: Texture2D = icon_res
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			DisplayServer.window_set_icon(img)


func _emit_settings_changed() -> void:
	var events: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
	if events != null:
		events.settings_changed.emit()
