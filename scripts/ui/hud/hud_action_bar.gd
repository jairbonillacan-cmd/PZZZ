class_name HudActionBar
extends PanelContainer
## Barra de acciones anclada abajo al centro: botones con tecla agrupados por separadores finos.

var _hbox: HBoxContainer = null
var _buttons: Dictionary = {}


func _init(bar_name: String = "ActionBar", bottom_offset: float = 22.0) -> void:
	name = bar_name
	visible = false
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_bottom = -bottom_offset
	offset_top = -bottom_offset
	add_theme_stylebox_override("panel", HudStyle.make_panel_style(UiPalette.PANEL, UiPalette.LINE, 1, 8, 8))

	_hbox = HBoxContainer.new()
	_hbox.add_theme_constant_override("separation", 6)
	_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_hbox)


const EDGE_MARGIN: float = 16.0


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			var vp: Viewport = get_viewport()
			if vp != null and not vp.size_changed.is_connected(_fit_to_viewport):
				vp.size_changed.connect(_fit_to_viewport)
		NOTIFICATION_EXIT_TREE:
			var vp_exit: Viewport = get_viewport()
			if vp_exit != null and vp_exit.size_changed.is_connected(_fit_to_viewport):
				vp_exit.size_changed.disconnect(_fit_to_viewport)
		NOTIFICATION_RESIZED, NOTIFICATION_VISIBILITY_CHANGED:
			_fit_to_viewport()


## Con escalas de interfaz grandes la barra puede no caber: se encoge uniformemente desde su centro inferior.
func _fit_to_viewport() -> void:
	if not is_inside_tree():
		return
	var avail: float = get_viewport_rect().size.x - EDGE_MARGIN * 2.0
	var need: float = size.x
	var s: float = clampf(avail / need, 0.5, 1.0) if need > 1.0 else 1.0
	pivot_offset = Vector2(size.x * 0.5, size.y)
	if not is_equal_approx(scale.x, s):
		scale = Vector2(s, s)


func add_action(id: String, key: String, label: String, on_pressed: Callable, variant: String = "default") -> HudKeyButton:
	var btn: HudKeyButton = HudKeyButton.new(key, label, variant)
	btn.name = "Btn_%s" % id
	if on_pressed.is_valid():
		btn.pressed.connect(on_pressed)
	_hbox.add_child(btn)
	_buttons[id] = btn
	return btn


func add_control(ctrl: Control) -> void:
	_hbox.add_child(ctrl)


func add_separator() -> void:
	var sep: VSeparator = VSeparator.new()
	sep.custom_minimum_size = Vector2(10.0, 26.0)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hbox.add_child(sep)


func get_action(id: String) -> HudKeyButton:
	return _buttons.get(id, null) as HudKeyButton
