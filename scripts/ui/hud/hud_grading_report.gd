class_name HudGradingReport
extends PanelContainer
## Reporte oficial de gradeo con forma de etiqueta de slab: banda de la certificadora, nota grande,
## sub-notas, factor limitante y valor Raw → Slab.

signal close_requested

const COMPANY_COLORS: Dictionary = {
	"PCA": Color("#C8483A"),
	"VGS": Color("#2B2B2B"),
	"CGA": Color("#2E5E9E"),
	"LGA": Color("#7A5A2E"),
}

var _band: PanelContainer = null
var _band_style: StyleBoxFlat = null
var _band_title: Label = null
var _badge: Label = null
var _subgrades: Label = null
var _factor: Label = null
var _value: Label = null


func _init() -> void:
	name = "GradingReportPanel"
	visible = false
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	offset_left = -24.0
	offset_right = -24.0
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(420.0, 0.0)
	var st: StyleBoxFlat = HudStyle.make_ticket_style(UiPalette.PAPER, 0, 0)
	st.border_width_left = 0
	st.content_margin_left = 0.0
	st.set_corner_radius_all(6)
	add_theme_stylebox_override("panel", st)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	add_child(vb)

	_band = PanelContainer.new()
	_band_style = StyleBoxFlat.new()
	_band_style.bg_color = COMPANY_COLORS["PCA"]
	_band_style.corner_radius_top_left = 6
	_band_style.corner_radius_top_right = 6
	_band_style.content_margin_left = 18.0
	_band_style.content_margin_right = 18.0
	_band_style.content_margin_top = 8.0
	_band_style.content_margin_bottom = 8.0
	_band.add_theme_stylebox_override("panel", _band_style)
	vb.add_child(_band)
	_band_title = HudStyle.make_label("", UiPalette.FS_CAPTION, UiPalette.PAPER, true, UiPalette.font_caption())
	_band.add_child(_band_title)

	var body: MarginContainer = MarginContainer.new()
	for side: String in ["margin_left", "margin_right"]:
		body.add_theme_constant_override(side, 18)
	body.add_theme_constant_override("margin_top", 12)
	body.add_theme_constant_override("margin_bottom", 14)
	vb.add_child(body)

	var inner: VBoxContainer = VBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	body.add_child(inner)

	_badge = HudStyle.make_label("", 28, UiPalette.INK, false, UiPalette.font_bold())
	_badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(_badge)
	_subgrades = HudStyle.make_label("", 14, Color(UiPalette.INK, 0.78), false)
	_subgrades.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(_subgrades)
	_factor = HudStyle.make_label("", 14, Color(UiPalette.INK, 0.66), false)
	_factor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(_factor)

	var line: ColorRect = ColorRect.new()
	line.color = Color(UiPalette.INK, 0.15)
	line.custom_minimum_size = Vector2(0.0, 1.0)
	inner.add_child(line)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	inner.add_child(foot)
	_value = HudStyle.make_label("", 16, UiPalette.INK, false, UiPalette.font_semibold())
	_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(_value)
	var btn_close: HudKeyButton = HudKeyButton.new("", "Cerrar")
	btn_close.name = "BtnCloseReport"
	btn_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_close.pressed.connect(func() -> void: close_requested.emit())
	foot.add_child(btn_close)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var hud: DeskHUD = get_parent() as DeskHUD
	if hud != null and (hud.is_any_modal_open() or hud.is_phone_open()):
		return
	if event.is_action_pressed("station_exit") or event.is_action_pressed("ui_cancel"):
		visible = false
		close_requested.emit()
		get_viewport().set_input_as_handled()


func show_report(report: Dictionary) -> void:
	var texts: Dictionary = GradingReportFormatter.format(report)
	var co_code: String = str(report.get("company_code", "PCA"))
	var rejected: bool = bool(report.get("rejected_authenticity", false))
	var band_color: Color = COMPANY_COLORS.get(co_code, UiPalette.INK)
	_band_style.bg_color = UiPalette.BRICK.darkened(0.25) if rejected else band_color
	_band_title.text = str(texts["title"]).to_upper()
	_badge.text = str(texts["badge"])
	_subgrades.text = str(texts["subgrades"])
	_factor.text = str(texts["factor"])
	_value.text = str(texts["value"])
	visible = true
