class_name HudToastStack
extends VBoxContainer
## Pila de avisos efímeros (máx. 3) bajo la esquina superior derecha. Franja de color = tipo de aviso.

const MAX_TOASTS: int = 3
const HOLD_SECONDS: float = 3.6
const FADE_SECONDS: float = 0.4


func _init() -> void:
	name = "ToastStack"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -440.0
	offset_top = 24.0
	offset_right = -24.0
	offset_bottom = 320.0
	alignment = BoxContainer.ALIGNMENT_BEGIN
	add_theme_constant_override("separation", 8)


func push(message: String, accent: Color = HudStyle.COLOR_INFO) -> void:
	if message.is_empty():
		return
	var is_hl: bool = HudStyle.is_headless()
	while get_child_count() >= MAX_TOASTS:
		var old: Node = get_child(0)
		remove_child(old)
		if is_hl:
			old.free()
		else:
			old.queue_free()

	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pst: StyleBoxFlat = HudStyle.make_panel_style(UiPalette.PANEL, UiPalette.LINE, 1, 6, 12, 4)
	pst.border_color = accent
	pst.border_width_top = 0
	pst.border_width_right = 0
	pst.border_width_bottom = 0
	pst.content_margin_left = 16.0
	pill.add_theme_stylebox_override("panel", pst)

	var lbl: Label = HudStyle.make_label(message, UiPalette.FS_BODY, UiPalette.PAPER, true)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pill.add_child(lbl)
	add_child(pill)

	if not is_hl and is_inside_tree():
		pill.modulate.a = 0.0
		var tw: Tween = pill.create_tween()
		tw.tween_property(pill, "modulate:a", 1.0, 0.15)
		tw.tween_interval(HOLD_SECONDS)
		tw.tween_property(pill, "modulate:a", 0.0, FADE_SECONDS)
		tw.tween_callback(func() -> void:
			if is_instance_valid(pill):
				pill.queue_free()
		)
