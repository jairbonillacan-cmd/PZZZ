class_name HudToolRail
extends PanelContainer
## Riel vertical de herramientas de inspección (lado derecho): voltear, zoom, esquinas, guía, luz, fundas...
## Separa "mirar la carta" (riel) de "decidir qué hacer con ella" (barra inferior).

var _vbox: VBoxContainer = null
var _buttons: Dictionary = {}


func _init() -> void:
	name = "InspectionToolRail"
	visible = false
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	offset_left = -24.0
	offset_right = -24.0
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	add_theme_stylebox_override("panel", HudStyle.make_panel_style(UiPalette.PANEL_SOFT, UiPalette.LINE, 1, 8, 10))

	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 4)
	add_child(_vbox)
	var head: Label = HudStyle.make_caption("Herramientas")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_vbox.add_child(head)


func add_tool(id: String, key: String, label: String, on_pressed: Callable) -> HudKeyButton:
	var btn: HudKeyButton = HudKeyButton.new(key, label, "quiet")
	btn.name = "Tool_%s" % id
	btn.set_content_alignment(BoxContainer.ALIGNMENT_BEGIN)
	btn.size_flags_horizontal = Control.SIZE_FILL
	if on_pressed.is_valid():
		btn.pressed.connect(on_pressed)
	_vbox.add_child(btn)
	_buttons[id] = btn
	return btn


func add_separator() -> void:
	_vbox.add_child(HSeparator.new())


func get_tool(id: String) -> HudKeyButton:
	return _buttons.get(id, null) as HudKeyButton
