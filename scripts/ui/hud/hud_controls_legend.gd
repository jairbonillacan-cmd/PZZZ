class_name HudControlsLegend
extends HBoxContainer
## Leyenda discreta de controles (abajo a la izquierda) para el modo de exploración en primera persona.

func _init() -> void:
	name = "ControlsLegend"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 28.0
	offset_top = -52.0
	offset_bottom = -28.0
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_theme_constant_override("separation", 18)
	modulate = Color(1.0, 1.0, 1.0, 0.85)


func set_entries(entries: Array[Array]) -> void:
	var is_hl: bool = HudStyle.is_headless()
	for c: Node in get_children():
		remove_child(c)
		if is_hl:
			c.free()
		else:
			c.queue_free()
	for entry: Array in entries:
		var item: HBoxContainer = HBoxContainer.new()
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_theme_constant_override("separation", 6)
		for k: String in str(entry[0]).split(" ", false):
			item.add_child(HudStyle.make_keycap(k))
		var lbl: Label = HudStyle.make_label(str(entry[1]), 14, UiPalette.PAPER_DIM, true)
		lbl.add_theme_color_override("font_outline_color", Color(UiPalette.INK, 0.8))
		lbl.add_theme_constant_override("outline_size", 4)
		item.add_child(lbl)
		add_child(item)
