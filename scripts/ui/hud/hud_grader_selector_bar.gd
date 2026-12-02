class_name HudGraderSelectorBar
extends PanelContainer
## Selector segmentado [J] de certificadora (PCA / VGS / CGA / LGA) con su criterio debajo.

signal company_selected(company_code: String)

const EDGE_MARGIN: float = 16.0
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


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			sync_fees()
			var vp: Viewport = get_viewport()
			if vp != null and not vp.size_changed.is_connected(_fit_to_viewport):
				vp.size_changed.connect(_fit_to_viewport)
		NOTIFICATION_EXIT_TREE:
			var vp_exit: Viewport = get_viewport()
			if vp_exit != null and vp_exit.size_changed.is_connected(_fit_to_viewport):
				vp_exit.size_changed.disconnect(_fit_to_viewport)
		NOTIFICATION_RESIZED, NOTIFICATION_VISIBILITY_CHANGED:
			_fit_to_viewport()


func _fit_to_viewport() -> void:
	if not is_inside_tree():
		return
	var avail: float = get_viewport_rect().size.x - EDGE_MARGIN * 2.0
	var need: float = size.x
	var s: float = clampf(avail / need, 0.5, 1.0) if need > 1.0 else 1.0
	pivot_offset = Vector2(size.x * 0.5, size.y)
	if not is_equal_approx(scale.x, s):
		scale = Vector2(s, s)


func sync_fees(career: CareerManager = null, card_db: CardDatabaseManager = null) -> void:
	var eff_career: CareerManager = career
	var eff_db: CardDatabaseManager = card_db
	if is_inside_tree():
		if eff_career == null:
			eff_career = get_node_or_null("/root/CareerData") as CareerManager
		if eff_db == null:
			eff_db = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var enforce_express: bool = eff_career != null and eff_career.should_enforce_costs()
	for spec: Dictionary in COMPANY_SPECS:
		var code: String = str(spec.get("code", "PCA"))
		var fallback_fee: int = int(spec.get("fee", 15))
		var btn: HudKeyButton = _buttons.get(code, null) as HudKeyButton
		if btn == null:
			continue
		var fee: int = fallback_fee
		if enforce_express:
			fee = roundi(eff_career.get_express_grade_fee(code))
		elif eff_db != null:
			var cfg: Dictionary = eff_db.get_grading_config(code)
			fee = roundi(float(cfg.get("submission_fee_usd", float(fallback_fee))))
		btn.set_badge("$%d" % fee)


func set_selected(company_code: String, tagline: String = "") -> void:
	if not tagline.is_empty():
		_tagline_label.text = tagline
	_tagline_label.visible = not _tagline_label.text.is_empty()
	for code_key: Variant in _buttons.keys():
		var btn: HudKeyButton = _buttons[code_key] as HudKeyButton
		if btn != null:
			btn.set_pressed_no_signal(str(code_key) == company_code)
			btn.queue_redraw()
