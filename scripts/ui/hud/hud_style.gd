class_name HudStyle
extends RefCounted
## Fábricas de piezas del HUD sobre los tokens de UiPalette (tecla, etiqueta de slab, rótulos, paneles).

const COLOR_INFO: Color = UiPalette.SKY
const COLOR_OK: Color = UiPalette.MINT
const COLOR_ERROR: Color = UiPalette.BRICK
const COLOR_GOLD: Color = UiPalette.LAMP
const COLOR_AMBER: Color = UiPalette.LAMP
const COLOR_TEXT: Color = UiPalette.PAPER
const COLOR_TEXT_SOFT: Color = UiPalette.PAPER_DIM

static var _keycap_style: StyleBoxFlat = null
static var _keycap_style_on_primary: StyleBoxFlat = null


static func clear_caches() -> void:
	_keycap_style = null
	_keycap_style_on_primary = null


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func result_color(ok: bool, ok_color: Color = COLOR_OK) -> Color:
	return ok_color if ok else COLOR_ERROR


static func rarity_accent_color(rarity: String) -> Color:
	return UiPalette.rarity_color(rarity)


static func translate_element_name(elem: String) -> String:
	match elem.to_lower():
		"fire":
			return "Fuego"
		"water":
			return "Agua"
		"grass":
			return "Planta"
		"electric":
			return "Rayo"
		"psychic":
			return "Psíquico"
		"metal":
			return "Metal"
		"dragon":
			return "Dragón"
		_:
			return elem.capitalize()


# ---------------------------------------------------------------------------
# Cajas
# ---------------------------------------------------------------------------

static func make_panel_style(
	bg: Color = UiPalette.PANEL,
	border: Color = UiPalette.LINE,
	border_width: int = 1,
	radius: int = UiPalette.RADIUS,
	margin: int = 12,
	accent_left: int = 0
) -> StyleBoxFlat:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(border_width)
	if accent_left > 0:
		st.border_width_left = accent_left
	st.set_corner_radius_all(radius)
	st.set_content_margin_all(margin)
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	st.shadow_size = 8
	st.shadow_offset = Vector2(0.0, 3.0)
	return st


## Etiqueta crema estilo "slab label": el elemento firma del estudio (precios, revelaciones, reportes).
static func make_ticket_style(stripe: Color, margin_x: int = 14, margin_y: int = 10) -> StyleBoxFlat:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = UiPalette.PAPER
	st.border_color = stripe
	st.border_width_left = 6
	st.set_corner_radius_all(3)
	st.content_margin_left = float(margin_x + 4)
	st.content_margin_right = float(margin_x)
	st.content_margin_top = float(margin_y)
	st.content_margin_bottom = float(margin_y)
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	st.shadow_size = 10
	st.shadow_offset = Vector2(0.0, 4.0)
	return st


static func make_chip_style(bg: Color = UiPalette.RAISED, border: Color = UiPalette.LINE) -> StyleBoxFlat:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	st.content_margin_left = 8.0
	st.content_margin_right = 8.0
	st.content_margin_top = 3.0
	st.content_margin_bottom = 3.0
	return st


static func keycap_style(on_primary: bool = false) -> StyleBoxFlat:
	if on_primary:
		if _keycap_style_on_primary == null:
			_keycap_style_on_primary = _build_keycap(UiPalette.INK, UiPalette.INK)
		return _keycap_style_on_primary
	if _keycap_style == null:
		_keycap_style = _build_keycap(UiPalette.PAPER, Color("#9E907C"))
	return _keycap_style


static func _build_keycap(bg: Color, foot: Color) -> StyleBoxFlat:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = foot
	st.border_width_bottom = 2
	st.set_corner_radius_all(3)
	st.content_margin_left = 5.0
	st.content_margin_right = 5.0
	st.content_margin_top = 0.0
	st.content_margin_bottom = 1.0
	return st


# ---------------------------------------------------------------------------
# Nodos
# ---------------------------------------------------------------------------

static func make_label(
	text: String,
	font_size: int,
	color: Color,
	ignore_mouse: bool = false,
	font: Font = null
) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if font != null:
		lbl.add_theme_font_override("font", font)
	if ignore_mouse:
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


## Rótulo en versalitas espaciadas (EFECTIVO, META, LUPA 10×...).
static func make_caption(text: String, color: Color = UiPalette.PAPER_MUTED) -> Label:
	return make_label(text.to_upper(), UiPalette.FS_CAPTION, color, true, UiPalette.font_caption())


## Número grande de display (efectivo, valor acumulado, nota).
static func make_display(text: String, font_size: int = UiPalette.FS_DISPLAY, color: Color = UiPalette.PAPER) -> Label:
	return make_label(text, font_size, color, true, UiPalette.font_bold())


## Tecla física con el atajo (P, Esc, Espacio...). Crema sobre carbón; tinta sobre botones ámbar.
static func make_keycap(key_text: String, on_primary: bool = false) -> PanelContainer:
	var cap: PanelContainer = PanelContainer.new()
	cap.name = "Keycap"
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_stylebox_override("panel", keycap_style(on_primary))
	cap.custom_minimum_size = Vector2(22.0, 22.0)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lbl: Label = make_label(key_text, 12, UiPalette.LAMP if on_primary else UiPalette.INK, true, UiPalette.font_bold())
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_child(lbl)
	return cap


## Chip de dato: "REP 51", "SOBRES 398".
static func make_stat_chip(caption: String, value: String, value_color: Color = UiPalette.PAPER) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", make_chip_style())
	var hb: HBoxContainer = HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 6)
	chip.add_child(hb)
	var cap: Label = make_caption(caption)
	cap.name = "Caption"
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(cap)
	var val: Label = make_label(value, 14, value_color, true, UiPalette.font_semibold())
	val.name = "Value"
	hb.add_child(val)
	return chip


static func set_stat_chip_value(chip: PanelContainer, value: String, value_color: Color = UiPalette.PAPER) -> void:
	if chip == null:
		return
	var val: Label = chip.find_child("Value", true, false) as Label
	if val != null:
		val.text = value
		val.add_theme_color_override("font_color", value_color)
