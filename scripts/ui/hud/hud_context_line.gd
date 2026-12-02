class_name HudContextLine
extends VBoxContainer
## Contexto centrado sobre la barra inferior: dónde estás (ESTACIÓN · TAPETE) y una pista corta de qué hacer.

var _where: Label = null
var _hint: Label = null


func _init() -> void:
	name = "ContextLine"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_top = -118.0
	offset_bottom = -118.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 2)

	_where = HudStyle.make_caption("", UiPalette.LAMP)
	_where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outline(_where)
	add_child(_where)

	_hint = HudStyle.make_label("", 16, UiPalette.PAPER, true)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.custom_minimum_size = Vector2(900.0, 0.0)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outline(_hint)
	add_child(_hint)


func set_where(text: String) -> void:
	_where.text = text.to_upper()
	_where.visible = not text.is_empty()


func set_hint(text: String) -> void:
	_hint.text = text
	_hint.visible = not text.is_empty()


## Ajusta la altura para no chocar con barras inferiores más altas (selector de certificadora, etc.).
func set_bottom_clearance(px: float) -> void:
	offset_top = -px
	offset_bottom = -px


func _outline(lbl: Label) -> void:
	lbl.add_theme_color_override("font_outline_color", Color(UiPalette.INK, 0.85))
	lbl.add_theme_constant_override("outline_size", 4)
