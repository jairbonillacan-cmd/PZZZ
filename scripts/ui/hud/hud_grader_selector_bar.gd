class_name HudGraderSelectorBar
extends PanelContainer
## Selector segmentado [J] de certificadora (PCA / VGS / CGA / LGA) con su criterio debajo.

signal company_selected(company_code: String)

const COMPANY_SPECS: Array[Dictionary] = [
	{"code": "PCA", "fee": 15},
	{"code": "VGS", "fee": 28},
	{"code": "CGA", "fee": 10},
	{"code": "LGA", "fee": 20},
]

var _buttons: Dictionary = {}
var _tagline_label: Label = null


func _init() -> void:
	name = "GraderSelectorBar"
	visible = false
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_top = -104.0
	offset_bottom = -104.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_theme_stylebox_override("panel", HudStyle.make_panel_style(UiPalette.PANEL_SOFT, UiPalette.LINE, 1, 8, 10))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hbox)

	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(HudStyle.make_keycap("J"))
	head.add_child(HudStyle.make_caption("Certificadora"))
	hbox.add_child(head)

	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(8.0, 0.0)
	hbox.add_child(gap)

	for spec: Dictionary in COMPANY_SPECS:
		var code: String = str(spec["code"])
		var btn: HudKeyButton = HudKeyButton.new("", code)
		btn.name = "BtnGrader_%s" % code
		btn.toggle_mode = true
		btn.set_min_width(96.0)
		btn.set_badge("$%d" % int(spec["fee"]))
		btn.pressed.connect(func() -> void: company_selected.emit(code))
		hbox.add_child(btn)
		_buttons[code] = btn

	_tagline_label = HudStyle.make_label("", 13, UiPalette.PAPER_DIM, true)
	_tagline_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_tagline_label)


func set_selected(company_code: String, tagline: String = "") -> void:
	if not tagline.is_empty():
		_tagline_label.text = tagline
	_tagline_label.visible = not _tagline_label.text.is_empty()
	for code_key: Variant in _buttons.keys():
		var btn: HudKeyButton = _buttons[code_key] as HudKeyButton
		if btn != null:
			btn.set_pressed_no_signal(str(code_key) == company_code)
			btn.queue_redraw()
