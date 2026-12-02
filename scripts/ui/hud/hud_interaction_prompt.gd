class_name HudInteractionPrompt
extends PanelContainer
## Aviso de interacción bajo la retícula: [E] Sentarse en el escritorio.
## Acepta textos del estilo "[E / Clic] Acción" y separa la tecla del verbo.

var _keycap_slot: HBoxContainer = null
var _label: Label = null
var _last_key: String = ""


func _init() -> void:
	name = "InteractionPrompt"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER)
	offset_top = 46.0
	offset_bottom = 46.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_END
	var st: StyleBoxFlat = HudStyle.make_panel_style(UiPalette.PANEL_SOFT, Color(0.0, 0.0, 0.0, 0.0), 0, 6, 10)
	st.content_margin_top = 6.0
	st.content_margin_bottom = 6.0
	add_theme_stylebox_override("panel", st)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 10)
	add_child(hb)
	_keycap_slot = HBoxContainer.new()
	_keycap_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keycap_slot.add_theme_constant_override("separation", 4)
	hb.add_child(_keycap_slot)
	_label = HudStyle.make_label("", 16, UiPalette.PAPER, true, UiPalette.font_semibold())
	hb.add_child(_label)


func show_prompt(raw_text: String, is_visible: bool) -> void:
	visible = is_visible and not raw_text.is_empty()
	if not visible:
		return
	var key: String = ""
	var body: String = raw_text.strip_edges()
	if body.begins_with("["):
		var close_idx: int = body.find("]")
		if close_idx > 0:
			key = body.substr(1, close_idx - 1).strip_edges()
			body = body.substr(close_idx + 1).strip_edges()
	_label.text = body
	if key == _last_key:
		return
	_last_key = key
	var is_hl: bool = HudStyle.is_headless()
	for c: Node in _keycap_slot.get_children():
		_keycap_slot.remove_child(c)
		if is_hl:
			c.free()
		else:
			c.queue_free()
	for part: String in key.split("/", false):
		var k: String = part.strip_edges()
		if not k.is_empty():
			_keycap_slot.add_child(HudStyle.make_keycap(k))
	_keycap_slot.visible = _keycap_slot.get_child_count() > 0
