class_name PauseSettingsModal
extends Control
## Panel modal de Pausa, Rendimiento Multi-PC y Controles FPS ([Esc] en modo libre o [O] / [F1]).

signal resume_requested()

var _quality_option: OptionButton = null
var _sens_slider: HSlider = null
var _sens_value_label: Label = null
var _fov_slider: HSlider = null
var _fov_value_label: Label = null
var _vol_slider: HSlider = null
var _vol_value_label: Label = null
var _bob_check: CheckButton = null
var _fps_check: CheckButton = null
var _is_syncing: bool = false


func _ready() -> void:
	name = "PauseSettingsModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()
	sync_from_settings()


func open_modal() -> void:
	sync_from_settings()
	visible = true


func close_modal() -> void:
	visible = false


func sync_from_settings() -> void:
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings == null:
		return
	_is_syncing = true
	if _quality_option != null:
		_quality_option.selected = clampi(app_settings.quality_preset, 0, 2)
	if _sens_slider != null:
		var sens_mult: float = app_settings.mouse_sensitivity / 0.0022
		_sens_slider.value = sens_mult
		_sens_value_label.text = "%.2fx" % sens_mult
	if _fov_slider != null:
		_fov_slider.value = app_settings.fps_fov
		_fov_value_label.text = "%d°" % roundi(app_settings.fps_fov)
	if _vol_slider != null:
		_vol_slider.value = app_settings.master_volume_linear * 100.0
		_vol_value_label.text = "%d%%" % roundi(app_settings.master_volume_linear * 100.0)
	if _bob_check != null:
		_bob_check.button_pressed = app_settings.head_bob_enabled
	if _fps_check != null:
		_fps_check.button_pressed = app_settings.show_fps_counter
	_is_syncing = false


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.04, 0.07, 0.72)
	add_child(backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(540.0, 0.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("#111827")
	style.border_color = Color("#E5B84B")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "PAUSA Y AJUSTES — AETHERKIN TCG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#FDE047"))
	vbox.add_child(title)

	var sep1: HSeparator = HSeparator.new()
	vbox.add_child(sep1)

	# 1. Calidad gráfica
	var q_row: HBoxContainer = _make_row("Calidad Gráfica (Rendimiento):")
	vbox.add_child(q_row)
	_quality_option = OptionButton.new()
	_quality_option.custom_minimum_size = Vector2(220.0, 0.0)
	_quality_option.add_item("Baja (PCs Modestas)", AppSettingsManager.QualityPreset.LOW)
	_quality_option.add_item("Media (Equilibrada)", AppSettingsManager.QualityPreset.MEDIUM)
	_quality_option.add_item("Alta (Ultra)", AppSettingsManager.QualityPreset.HIGH)
	_quality_option.item_selected.connect(_on_quality_selected)
	q_row.add_child(_quality_option)

	# 2. Sensibilidad del mouse
	var s_row: HBoxContainer = _make_row("Sensibilidad de Cámara:")
	vbox.add_child(s_row)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.30
	_sens_slider.max_value = 2.50
	_sens_slider.step = 0.05
	_sens_slider.custom_minimum_size = Vector2(165.0, 0.0)
	_sens_slider.value_changed.connect(_on_sens_changed)
	s_row.add_child(_sens_slider)
	_sens_value_label = Label.new()
	_sens_value_label.custom_minimum_size = Vector2(52.0, 0.0)
	_sens_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s_row.add_child(_sens_value_label)

	# 3. Campo de visión (FOV)
	var f_row: HBoxContainer = _make_row("Campo de Visión FPS (FOV):")
	vbox.add_child(f_row)
	_fov_slider = HSlider.new()
	_fov_slider.min_value = 60.0
	_fov_slider.max_value = 90.0
	_fov_slider.step = 1.0
	_fov_slider.custom_minimum_size = Vector2(165.0, 0.0)
	_fov_slider.value_changed.connect(_on_fov_changed)
	f_row.add_child(_fov_slider)
	_fov_value_label = Label.new()
	_fov_value_label.custom_minimum_size = Vector2(52.0, 0.0)
	_fov_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	f_row.add_child(_fov_value_label)

	# 4. Volumen general
	var v_row: HBoxContainer = _make_row("Volumen General:")
	vbox.add_child(v_row)
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 100.0
	_vol_slider.step = 5.0
	_vol_slider.custom_minimum_size = Vector2(165.0, 0.0)
	_vol_slider.value_changed.connect(_on_vol_changed)
	v_row.add_child(_vol_slider)
	_vol_value_label = Label.new()
	_vol_value_label.custom_minimum_size = Vector2(52.0, 0.0)
	_vol_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v_row.add_child(_vol_value_label)

	# 5. Head-bob y FPS
	var b_row: HBoxContainer = _make_row("Balanceo de Cámara al Caminar:")
	vbox.add_child(b_row)
	_bob_check = CheckButton.new()
	_bob_check.toggled.connect(_on_bob_toggled)
	b_row.add_child(_bob_check)

	var fps_row: HBoxContainer = _make_row("Mostrar Contador de FPS:")
	vbox.add_child(fps_row)
	_fps_check = CheckButton.new()
	_fps_check.toggled.connect(_on_fps_toggled)
	fps_row.add_child(_fps_check)

	var sep2: HSeparator = HSeparator.new()
	vbox.add_child(sep2)

	var controls_hint: Label = Label.new()
	controls_hint.text = "Controles FPS: WASD caminar | Shift correr | Ctrl agacharse | E / Clic interactuar | L lámpara | Esc / O ajustes"
	controls_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_hint.add_theme_font_size_override("font_size", 12)
	controls_hint.add_theme_color_override("font_color", Color("#CBD5E1"))
	vbox.add_child(controls_hint)

	var btn_resume: Button = Button.new()
	btn_resume.text = "Continuar"
	btn_resume.custom_minimum_size = Vector2(0.0, 38.0)
	btn_resume.pressed.connect(func() -> void: resume_requested.emit())
	vbox.add_child(btn_resume)


func _make_row(label_text: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	return row


func _on_quality_selected(index: int) -> void:
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_quality_preset(index)


func _on_sens_changed(val: float) -> void:
	if _sens_value_label != null:
		_sens_value_label.text = "%.2fx" % val
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_mouse_sensitivity(val * 0.0022)


func _on_fov_changed(val: float) -> void:
	if _fov_value_label != null:
		_fov_value_label.text = "%d°" % roundi(val)
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_fps_fov(val)


func _on_vol_changed(val: float) -> void:
	if _vol_value_label != null:
		_vol_value_label.text = "%d%%" % roundi(val)
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_master_volume_linear(val / 100.0)


func _on_bob_toggled(pressed: bool) -> void:
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_head_bob_enabled(pressed)


func _on_fps_toggled(pressed: bool) -> void:
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_show_fps_counter(pressed)
