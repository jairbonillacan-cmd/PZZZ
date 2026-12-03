class_name PauseSettingsModal
extends Control
## Panel modal de Pausa, Rendimiento Multi-PC y Controles FPS ([Esc] en modo libre o [O] / [F1]).

signal resume_requested()
signal career_reset_requested()
signal main_menu_requested()

var _quality_option: OptionButton = null
var _sens_slider: HSlider = null
var _sens_value_label: Label = null
var _fov_slider: HSlider = null
var _fov_value_label: Label = null
var _vol_slider: HSlider = null
var _vol_value_label: Label = null
var _ui_scale_slider: HSlider = null
var _ui_scale_value_label: Label = null
var _bob_check: CheckButton = null
var _smooth_check: CheckButton = null
var _invert_y_check: CheckButton = null
var _fps_check: CheckButton = null
var _sandbox_check: CheckButton = null
var _btn_save_now: Button = null
var _btn_reset_career: Button = null
var _reset_armed: bool = false
var _is_syncing: bool = false


func _ready() -> void:
	name = "PauseSettingsModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()
	sync_from_settings()


func open_modal() -> void:
	_reset_armed = false
	if _btn_save_now != null:
		_btn_save_now.text = "Guardar Partida"
	if _btn_reset_career != null:
		_btn_reset_career.text = "Reiniciar Carrera"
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
	if _ui_scale_slider != null:
		_ui_scale_slider.value = app_settings.ui_scale * 100.0
		_ui_scale_value_label.text = "%d%%" % roundi(app_settings.ui_scale * 100.0)
	if _bob_check != null:
		_bob_check.button_pressed = app_settings.head_bob_enabled
	if _smooth_check != null:
		_smooth_check.button_pressed = app_settings.camera_smoothing_enabled
	if _invert_y_check != null:
		_invert_y_check.button_pressed = app_settings.invert_y_axis
	if _fps_check != null:
		_fps_check.button_pressed = app_settings.show_fps_counter
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if _sandbox_check != null and career != null and career.profile != null:
		_sandbox_check.button_pressed = career.profile.sandbox_free_mode
	_is_syncing = false


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(UiPalette.INK, 0.72)
	add_child(backdrop)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var hcenter: HBoxContainer = HBoxContainer.new()
	hcenter.alignment = BoxContainer.ALIGNMENT_CENTER
	hcenter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(hcenter)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(540.0, 0.0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = UiPalette.PANEL
	style.border_color = UiPalette.LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 18
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	hcenter.add_child(panel)

	var outer_vb: VBoxContainer = VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 10)
	panel.add_child(outer_vb)

	var title: Label = Label.new()
	title.text = "PAUSA Y AJUSTES — DEKIMON TCG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UiPalette.PAPER)
	title.add_theme_font_override("font", UiPalette.font_bold())
	outer_vb.add_child(title)

	var sep1: HSeparator = HSeparator.new()
	outer_vb.add_child(sep1)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(520.0, 180.0)
	outer_vb.add_child(scroll)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox)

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
	_sens_slider.drag_ended.connect(_on_slider_drag_ended)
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
	_fov_slider.drag_ended.connect(_on_slider_drag_ended)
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
	_vol_slider.drag_ended.connect(_on_slider_drag_ended)
	v_row.add_child(_vol_slider)
	_vol_value_label = Label.new()
	_vol_value_label.custom_minimum_size = Vector2(52.0, 0.0)
	_vol_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v_row.add_child(_vol_value_label)

	# 4b. Tamaño de la interfaz (se aplica al soltar para que el panel no salte mientras se arrastra)
	var u_row: HBoxContainer = _make_row("Tamaño de la Interfaz:")
	vbox.add_child(u_row)
	_ui_scale_slider = HSlider.new()
	_ui_scale_slider.min_value = AppSettingsManager.UI_SCALE_MIN * 100.0
	_ui_scale_slider.max_value = AppSettingsManager.UI_SCALE_MAX * 100.0
	_ui_scale_slider.step = 5.0
	_ui_scale_slider.custom_minimum_size = Vector2(165.0, 0.0)
	_ui_scale_slider.value_changed.connect(func(v: float) -> void:
		if _ui_scale_value_label != null:
			_ui_scale_value_label.text = "%d%%" % roundi(v)
	)
	_ui_scale_slider.drag_ended.connect(func(_changed: bool) -> void:
		if _is_syncing:
			return
		var app_s: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
		if app_s != null:
			app_s.set_ui_scale(_ui_scale_slider.value / 100.0)
	)
	u_row.add_child(_ui_scale_slider)
	_ui_scale_value_label = Label.new()
	_ui_scale_value_label.custom_minimum_size = Vector2(52.0, 0.0)
	_ui_scale_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	u_row.add_child(_ui_scale_value_label)

	# 5. Head-bob, suavizado, eje Y y FPS
	var b_row: HBoxContainer = _make_row("Balanceo de Cámara al Caminar:")
	vbox.add_child(b_row)
	_bob_check = CheckButton.new()
	_bob_check.toggled.connect(_on_bob_toggled)
	b_row.add_child(_bob_check)

	var sm_row: HBoxContainer = _make_row("Suavizado e Inercia de Cámara:")
	vbox.add_child(sm_row)
	_smooth_check = CheckButton.new()
	_smooth_check.toggled.connect(_on_smooth_toggled)
	sm_row.add_child(_smooth_check)

	var inv_row: HBoxContainer = _make_row("Invertir Eje Vertical (Y):")
	vbox.add_child(inv_row)
	_invert_y_check = CheckButton.new()
	_invert_y_check.toggled.connect(_on_invert_y_toggled)
	inv_row.add_child(_invert_y_check)

	var fps_row: HBoxContainer = _make_row("Mostrar Contador de FPS:")
	vbox.add_child(fps_row)
	_fps_check = CheckButton.new()
	_fps_check.toggled.connect(_on_fps_toggled)
	fps_row.add_child(_fps_check)

	var sb_row: HBoxContainer = _make_row("Modo Sandbox (Fondos y Stock Libres):")
	vbox.add_child(sb_row)
	_sandbox_check = CheckButton.new()
	_sandbox_check.toggled.connect(_on_sandbox_toggled)
	sb_row.add_child(_sandbox_check)

	var sep2: HSeparator = HSeparator.new()
	vbox.add_child(sep2)

	var controls_hint: Label = Label.new()
	controls_hint.text = "Controles: WASD mover | Shift correr | Ctrl/C agacharse | B álbum | M mercado | N envíos | Tab cel Coleqtr | L lámpara | U Luz UV | Y romper Slab | Esc/O ajustes"
	controls_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_hint.add_theme_font_size_override("font_size", 14)
	controls_hint.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
	vbox.add_child(controls_hint)

	var sep_foot: HSeparator = HSeparator.new()
	outer_vb.add_child(sep_foot)

	var save_row: HBoxContainer = HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 10)
	outer_vb.add_child(save_row)

	_btn_save_now = Button.new()
	_btn_save_now.text = "Guardar Partida"
	_btn_save_now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_save_now.pressed.connect(_on_save_now_pressed)
	save_row.add_child(_btn_save_now)

	var btn_slots: Button = Button.new()
	btn_slots.text = "Menú Principal / Ranuras"
	btn_slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_slots.pressed.connect(func() -> void: main_menu_requested.emit())
	save_row.add_child(btn_slots)

	_btn_reset_career = Button.new()
	_btn_reset_career.text = "Reiniciar Carrera"
	_btn_reset_career.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_reset_career.pressed.connect(_on_reset_career_pressed)
	save_row.add_child(_btn_reset_career)

	var btn_resume: Button = Button.new()
	btn_resume.text = "Continuar"
	btn_resume.custom_minimum_size = Vector2(0.0, 38.0)
	btn_resume.pressed.connect(func() -> void: resume_requested.emit())
	outer_vb.add_child(btn_resume)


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
		app_settings.set_mouse_sensitivity(val * 0.0022, false)


func _on_fov_changed(val: float) -> void:
	if _fov_value_label != null:
		_fov_value_label.text = "%d°" % roundi(val)
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_fps_fov(val, false)


func _on_vol_changed(val: float) -> void:
	if _vol_value_label != null:
		_vol_value_label.text = "%d%%" % roundi(val)
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_master_volume_linear(val / 100.0, false)


func _on_slider_drag_ended(value_changed: bool) -> void:
	if not value_changed or _is_syncing or DisplayServer.get_name() == "headless":
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.save_settings()


func _on_bob_toggled(pressed: bool) -> void:
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_head_bob_enabled(pressed)


func _on_smooth_toggled(pressed: bool) -> void:
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_camera_smoothing_enabled(pressed)


func _on_invert_y_toggled(pressed: bool) -> void:
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_invert_y_axis(pressed)


func _on_fps_toggled(pressed: bool) -> void:
	if _is_syncing:
		return
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null:
		app_settings.set_show_fps_counter(pressed)


func _on_sandbox_toggled(pressed: bool) -> void:
	if _is_syncing:
		return
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null:
		career.set_sandbox_free_mode(pressed)


func _on_save_now_pressed() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var saved_ok: bool = career != null and career.save_now()
	if _btn_save_now != null:
		_btn_save_now.text = "¡Partida Guardada!" if saved_ok else "Error al Guardar"


func _on_reset_career_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		if _btn_reset_career != null:
			_btn_reset_career.text = "¿Seguro? Clic para confirmar"
		return
	_reset_armed = false
	if _btn_reset_career != null:
		_btn_reset_career.text = "Reiniciar Carrera"
	career_reset_requested.emit()
