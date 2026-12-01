class_name DeskHUD
extends CanvasLayer
## Interfaz del cuarto nocturno: retícula, guía de centrado, reporte CGS y barras contextuales.

@export var player_path: NodePath = ^"../Player"
@export var card_inspection_path: NodePath = ^"../DeskStation/CardInspectionRig"

@onready var _reticle: ColorRect = $Reticle
@onready var _centering_guide: CenteringGuideOverlay = $CenteringGuideOverlay
@onready var _mode_label: Label = $TopLeftPanel/Margin/VBox/ModeLabel
@onready var _lamp_label: Label = $TopLeftPanel/Margin/VBox/LampLabel
@onready var _card_info_label: Label = $TopLeftPanel/Margin/VBox/CardInfoLabel
@onready var _prompt_panel: PanelContainer = $PromptPanel
@onready var _prompt_label: Label = $PromptPanel/Margin/PromptLabel

@onready var _station_bar: PanelContainer = $StationBar
@onready var _btn_open_pack: Button = $StationBar/Margin/HBox/BtnOpenPack
@onready var _btn_overview: Button = $StationBar/Margin/HBox/BtnOverview
@onready var _btn_mat: Button = $StationBar/Margin/HBox/BtnMat
@onready var _btn_shelf: Button = $StationBar/Margin/HBox/BtnShelf
@onready var _btn_lamp: Button = $StationBar/Margin/HBox/BtnLamp
@onready var _btn_deal_sample: Button = $StationBar/Margin/HBox/BtnDealSample
@onready var _btn_exit: Button = $StationBar/Margin/HBox/BtnExit

@onready var _inspection_bar: PanelContainer = $InspectionBar
@onready var _btn_inspect_flip: Button = $InspectionBar/Margin/HBox/BtnInspectFlip
@onready var _btn_inspect_zoom: Button = $InspectionBar/Margin/HBox/BtnInspectZoom
@onready var _btn_inspect_corner: Button = $InspectionBar/Margin/HBox/BtnInspectCorner
@onready var _btn_inspect_sleeve: Button = $InspectionBar/Margin/HBox/BtnInspectSleeve
@onready var _btn_inspect_toploader: Button = $InspectionBar/Margin/HBox/BtnInspectToploader
@onready var _btn_inspect_guide: Button = $InspectionBar/Margin/HBox/BtnInspectGuide
@onready var _btn_inspect_grade: Button = $InspectionBar/Margin/HBox/BtnInspectGrade
@onready var _btn_inspect_shelf: Button = $InspectionBar/Margin/HBox/BtnInspectShelf
@onready var _btn_inspect_lamp: Button = $InspectionBar/Margin/HBox/BtnInspectLamp
@onready var _btn_inspect_back: Button = $InspectionBar/Margin/HBox/BtnInspectBack

@onready var _report_panel: PanelContainer = $GradingReportPanel
@onready var _report_title_label: Label = $GradingReportPanel/Margin/VBox/TitleLabel
@onready var _report_badge_label: Label = $GradingReportPanel/Margin/VBox/GradeBadgeLabel
@onready var _report_subgrades_label: Label = $GradingReportPanel/Margin/VBox/SubgradesLabel
@onready var _report_factor_label: Label = $GradingReportPanel/Margin/VBox/FactorLabel
@onready var _report_value_label: Label = $GradingReportPanel/Margin/VBox/ValueLabel
@onready var _btn_close_report: Button = $GradingReportPanel/Margin/VBox/BtnCloseReport

var _player: HybridPlayerController = null
var _card_inspection: CardInspectionController = null
var _settings_modal: PauseSettingsModal = null
var _grader_bar: PanelContainer = null
var _grader_buttons: Dictionary = {}
var _grader_tagline_label: Label = null
var _fps_label: Label = null
var _is_in_station: bool = false
var _is_inspecting: bool = false
var _is_card_slabbed: bool = false
var _selected_company_code: String = "PCA"
var _selected_company_fee: float = 15.0
var _fps_accum: float = 0.0


func _ready() -> void:
	_player = get_node_or_null(player_path) as HybridPlayerController
	_card_inspection = get_node_or_null(card_inspection_path) as CardInspectionController

	_setup_runtime_widgets()

	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.connect("interaction_prompt_changed", _on_interaction_prompt_changed)
		events.connect("station_mode_changed", _on_station_mode_changed)
		events.connect("lamp_mode_changed", _on_lamp_mode_changed)
		events.connect("card_summary_changed", _on_card_summary_changed)
		events.connect("inspection_state_changed", _on_inspection_state_changed)
		events.connect("grading_report_ready", _on_grading_report_ready)
		events.connect("grading_report_closed", _on_grading_report_closed)
		events.connect("settings_changed", _sync_fps_visibility)
		events.connect("settings_modal_toggled", _on_settings_modal_toggled)
		events.connect("grader_selection_changed", _on_grader_selection_changed)

	_btn_open_pack.pressed.connect(_on_btn_open_pack_pressed)
	_btn_overview.pressed.connect(_on_btn_overview_pressed)
	_btn_mat.pressed.connect(_on_btn_mat_pressed)
	_btn_shelf.pressed.connect(_on_btn_shelf_pressed)
	_btn_lamp.pressed.connect(_on_btn_lamp_pressed)
	_btn_deal_sample.pressed.connect(_on_btn_deal_sample_pressed)
	_btn_exit.pressed.connect(_on_btn_exit_pressed)

	_btn_inspect_flip.pressed.connect(_on_btn_inspect_flip_pressed)
	_btn_inspect_zoom.pressed.connect(_on_btn_inspect_zoom_pressed)
	_btn_inspect_corner.pressed.connect(_on_btn_inspect_corner_pressed)
	_btn_inspect_sleeve.pressed.connect(_on_btn_inspect_sleeve_pressed)
	_btn_inspect_toploader.pressed.connect(_on_btn_inspect_toploader_pressed)
	_btn_inspect_guide.pressed.connect(_on_btn_inspect_guide_pressed)
	_btn_inspect_grade.pressed.connect(_on_btn_inspect_grade_pressed)
	_btn_inspect_shelf.pressed.connect(_on_btn_inspect_shelf_pressed)
	_btn_inspect_lamp.pressed.connect(_on_btn_lamp_pressed)
	_btn_inspect_back.pressed.connect(_on_btn_inspect_back_pressed)
	_btn_close_report.pressed.connect(_on_grading_report_closed)

	_on_interaction_prompt_changed("", false)
	_on_station_mode_changed(false, "General")
	_on_inspection_state_changed(false, "raw", false, false)
	_on_grading_report_closed()
	_sync_fps_visibility()


func _process(delta: float) -> void:
	if _fps_label == null or not _fps_label.visible:
		set_process(false)
		return
	_fps_accum += delta
	if _fps_accum >= 0.25:
		_fps_accum = 0.0
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()


func _setup_runtime_widgets() -> void:
	var station_hbox: HBoxContainer = get_node_or_null("StationBar/Margin/HBox") as HBoxContainer
	if station_hbox != null and station_hbox.get_node_or_null("BtnSettings") == null:
		var btn_settings: Button = Button.new()
		btn_settings.name = "BtnSettings"
		btn_settings.text = "[O] Ajustes"
		btn_settings.pressed.connect(func() -> void:
			if _player != null:
				_player.set_settings_open(true)
		)
		station_hbox.add_child(btn_settings)

	_fps_label = Label.new()
	_fps_label.name = "FpsCounterLabel"
	_fps_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps_label.offset_left = -120.0
	_fps_label.offset_top = 18.0
	_fps_label.offset_right = -20.0
	_fps_label.offset_bottom = 42.0
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.add_theme_color_override("font_color", Color("#FDE047"))
	_fps_label.visible = false
	add_child(_fps_label)

	_settings_modal = PauseSettingsModal.new()
	_settings_modal.resume_requested.connect(func() -> void:
		if _player != null:
			_player.set_settings_open(false)
	)
	add_child(_settings_modal)

	_build_grader_selector_bar()


func _build_grader_selector_bar() -> void:
	_grader_bar = PanelContainer.new()
	_grader_bar.name = "GraderSelectorBar"
	_grader_bar.visible = false
	_grader_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_grader_bar.offset_left = -430.0
	_grader_bar.offset_top = -132.0
	_grader_bar.offset_right = 430.0
	_grader_bar.offset_bottom = -78.0
	_grader_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_grader_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_grader_bar)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 6)
	_grader_bar.add_child(margin)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(hbox)

	var prefix: Label = Label.new()
	prefix.text = "[J] Certificadora:"
	hbox.add_child(prefix)

	var specs: Array[Dictionary] = [
		{"code": "PCA", "label": "PCA ($15)"},
		{"code": "VGS", "label": "VGS ($28)"},
		{"code": "CGA", "label": "CGA ($10)"},
		{"code": "LGA", "label": "LGA ($20)"},
	]
	for spec: Dictionary in specs:
		var code: String = str(spec["code"])
		var btn: Button = Button.new()
		btn.name = "BtnGrader_%s" % code
		btn.text = str(spec["label"])
		btn.toggle_mode = true
		btn.pressed.connect(func() -> void:
			if _card_inspection != null:
				_card_inspection.set_selected_company(code)
		)
		hbox.add_child(btn)
		_grader_buttons[code] = btn

	_grader_tagline_label = Label.new()
	_grader_tagline_label.text = "Estándar del mercado • Venta rápida"
	_grader_tagline_label.add_theme_color_override("font_color", Color("#FDE047"))
	hbox.add_child(_grader_tagline_label)
	_refresh_grader_buttons()


func _sync_fps_visibility() -> void:
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	var show_fps: bool = app_settings != null and app_settings.show_fps_counter
	if _fps_label != null:
		_fps_label.visible = show_fps
		if show_fps:
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	set_process(show_fps and DisplayServer.get_name() != "headless")


func _on_settings_modal_toggled(is_open: bool) -> void:
	if _settings_modal == null:
		return
	if is_open:
		_settings_modal.open_modal()
		_reticle.visible = false
	else:
		_settings_modal.close_modal()
		_reticle.visible = not _is_in_station


func _on_interaction_prompt_changed(prompt_text: String, is_visible: bool) -> void:
	_prompt_label.text = prompt_text
	_prompt_panel.visible = is_visible


func _on_station_mode_changed(is_in_station: bool, sub_view_name: String) -> void:
	_is_in_station = is_in_station
	_reticle.visible = not is_in_station
	_station_bar.visible = is_in_station and not _is_inspecting
	_inspection_bar.visible = is_in_station and _is_inspecting
	if is_in_station:
		_mode_label.text = "Estación de Escritorio — Vista: %s" % sub_view_name
	else:
		_mode_label.text = "Primera Persona — WASD moverse | Shift correr | Ctrl agacharse | E interactuar | Esc/O ajustes"


func _on_lamp_mode_changed(mode_name: String, energy: float) -> void:
	_lamp_label.text = "Lámpara [L]: %s (%.1f)" % [mode_name, energy]


func _on_card_summary_changed(summary_text: String) -> void:
	_card_info_label.text = summary_text


func _on_inspection_state_changed(
	is_inspecting: bool,
	protection: String,
	guide_enabled: bool,
	is_from_shelf: bool
) -> void:
	_is_inspecting = is_inspecting
	_centering_guide.visible = is_inspecting and guide_enabled
	_station_bar.visible = _is_in_station and not is_inspecting
	_inspection_bar.visible = _is_in_station and is_inspecting

	var is_slabbed: bool = (protection == "slabbed")
	_is_card_slabbed = is_slabbed
	if _grader_bar != null:
		_grader_bar.visible = _is_in_station and is_inspecting and not is_slabbed
	_btn_inspect_sleeve.disabled = is_slabbed
	_btn_inspect_toploader.disabled = is_slabbed
	_btn_inspect_grade.disabled = is_slabbed
	_btn_inspect_grade.text = "Ya Gradeada" if is_slabbed else "[K] Gradear %s ($%d)" % [_selected_company_code, roundi(_selected_company_fee)]
	_btn_inspect_shelf.text = "[H] Bajar al Tapete" if is_from_shelf else "[H] Exhibir Repisa"

	_btn_inspect_sleeve.text = "[X] Quitar Sleeve" if protection == "sleeved" else "[X] Poner Sleeve"
	_btn_inspect_toploader.text = "[T] Quitar Toploader" if protection == "toploader" else "[T] Toploader"
	_btn_inspect_guide.text = "[G] Ocultar Guía" if guide_enabled else "[G] Guía Centrado"


func _on_grader_selection_changed(company_code: String, fee_usd: float, tagline: String) -> void:
	_selected_company_code = company_code
	_selected_company_fee = fee_usd
	if _grader_tagline_label != null and not tagline.is_empty():
		_grader_tagline_label.text = tagline
	if not _is_card_slabbed:
		_btn_inspect_grade.text = "[K] Gradear %s ($%d)" % [_selected_company_code, roundi(_selected_company_fee)]
	_refresh_grader_buttons()


func _refresh_grader_buttons() -> void:
	for code_key: Variant in _grader_buttons.keys():
		var code_str: String = str(code_key)
		var btn_var: Variant = _grader_buttons[code_key]
		if btn_var is Button:
			var btn: Button = btn_var
			btn.set_pressed_no_signal(code_str == _selected_company_code)


func _on_grading_report_ready(report: Dictionary) -> void:
	if report.is_empty():
		return
	var co_code: String = str(report.get("company_code", "PCA"))
	var co_name: String = str(report.get("company_name", "Premier Card Authenticators"))
	var label: String = str(report.get("label", ""))
	var cert: String = str(report.get("cert_number", ""))
	var raw_subs: Variant = report.get("subgrades", {})
	var subs: Dictionary = raw_subs if raw_subs is Dictionary else {}
	var factor: String = str(report.get("limiting_factor", "Ninguno"))
	var raw_val: float = float(report.get("raw_value_usd", 0.0))
	var slab_val: float = float(report.get("estimated_value_usd", 0.0))
	var fee_usd: float = float(report.get("submission_fee_usd", 15.0))
	var liq: String = str(report.get("liquidity_tier", ""))

	_report_title_label.text = "REPORTE OFICIAL %s — %s" % [co_code, co_name.to_upper()]
	_report_badge_label.text = "%s  •  Cert #%s" % [label, cert]

	var sub_c: float = float(subs.get("centering", 10.0))
	var sub_cr: float = float(subs.get("corners", 10.0))
	var sub_ed: float = float(subs.get("edges", 10.0))
	var sub_sf: float = float(subs.get("surface", 10.0))

	match co_code:
		"VGS":
			_report_subgrades_label.text = "Sub-notas Oficiales VGS:\nCentrado: %s  |  Esquinas: %s\nBordes: %s    |  Superficie: %s" % [
				_fmt_grade_num(sub_c),
				_fmt_grade_num(sub_cr),
				_fmt_grade_num(sub_ed),
				_fmt_grade_num(sub_sf),
			]
		"LGA":
			var s1000: int = int(report.get("score_1000", 0))
			_report_subgrades_label.text = "Ranking Algorítmico DIG: %d / 1000 pts\nCTR %d • CRN %d • EDG %d • SRF %d" % [
				s1000,
				roundi(sub_c * 100.0),
				roundi(sub_cr * 100.0),
				roundi(sub_ed * 100.0),
				roundi(sub_sf * 100.0),
			]
		"CGA":
			var cga_head: String = "Escala moderna CGA (medias notas, sin sub-notas impresas)"
			if bool(report.get("is_error_certified", false)):
				cga_head = "CGA Especialista en Errores: %s" % str(report.get("misprint_tag", "ERROR"))
			_report_subgrades_label.text = "%s\nDiagnóstico interno — CTR %.1f | CRN %.1f | EDG %.1f | SRF %.1f" % [
				cga_head,
				sub_c,
				sub_cr,
				sub_ed,
				sub_sf,
			]
		_:
			_report_subgrades_label.text = "Escala entera PCA (sin sub-notas impresas • Eye Appeal)\nDiagnóstico interno — CTR %.1f | CRN %.1f | EDG %.1f | SRF %.1f" % [
				sub_c,
				sub_cr,
				sub_ed,
				sub_sf,
			]

	var factor_lines: String = "Factor: %s" % factor
	var raw_forensic: Variant = report.get("forensic_findings", [])
	if raw_forensic is Array and not (raw_forensic as Array).is_empty():
		var f_arr: Array = raw_forensic
		for line: Variant in f_arr:
			factor_lines += "\n• %s" % str(line)
	if not liq.is_empty():
		factor_lines += "\nLiquidez: %s" % liq
	_report_factor_label.text = factor_lines
	_report_value_label.text = "Tarifa: $%.0f  |  Raw: $%.2f → Slab: $%.2f" % [fee_usd, raw_val, slab_val]
	_report_panel.visible = true


func _on_grading_report_closed() -> void:
	_report_panel.visible = false


func _fmt_grade_num(val: float) -> String:
	if is_equal_approx(val, roundf(val)):
		return str(int(roundf(val)))
	return "%.1f" % val


func _on_btn_open_pack_pressed() -> void:
	if _player != null:
		_player.start_booster_pack()


func _on_btn_overview_pressed() -> void:
	if _player != null:
		_player.set_station_view(HybridPlayerController.StationView.OVERVIEW)


func _on_btn_mat_pressed() -> void:
	if _player != null:
		_player.set_station_view(HybridPlayerController.StationView.MAT_CLOSEUP)


func _on_btn_shelf_pressed() -> void:
	if _player != null:
		_player.set_station_view(HybridPlayerController.StationView.TROPHY_SHELF)


func _on_btn_lamp_pressed() -> void:
	if _player != null:
		_player.toggle_desk_lamp()


func _on_btn_deal_sample_pressed() -> void:
	if _player != null:
		_player.deal_sample_pack()


func _on_btn_exit_pressed() -> void:
	if _player != null:
		_player.exit_desk_station()


func _on_btn_inspect_flip_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.flip_180()


func _on_btn_inspect_zoom_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.toggle_macro_zoom()


func _on_btn_inspect_corner_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.cycle_corner_focus()


func _on_btn_inspect_sleeve_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.toggle_sleeve()


func _on_btn_inspect_toploader_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.toggle_toploader()


func _on_btn_inspect_guide_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.toggle_centering_guide()


func _on_btn_inspect_grade_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.grade_inspected_card()


func _on_btn_inspect_shelf_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.toggle_shelf_placement()


func _on_btn_inspect_back_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.end_inspection()
