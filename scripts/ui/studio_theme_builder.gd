class_name StudioThemeBuilder
extends RefCounted
## Tema global "Mesa de Tasación" (ver UiPalette): fuentes, paneles, botones, pestañas, barras y entradas.

static var _cached_theme: Theme = null


static func clear_caches() -> void:
	_cached_theme = null


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var t: Theme = Theme.new()
	t.default_font = UiPalette.font_regular()
	t.default_font_size = UiPalette.FS_BODY

	# Paneles: carbón cálido, línea fina y sombra suave (sin bordes de neón).
	var panel_st: StyleBoxFlat = make_box(UiPalette.PANEL, UiPalette.LINE, 1, UiPalette.RADIUS, 14, 12)
	panel_st.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	panel_st.shadow_size = 10
	panel_st.shadow_offset = Vector2(0.0, 3.0)
	t.set_stylebox("panel", "PanelContainer", panel_st)
	t.set_stylebox("panel", "Panel", panel_st)

	# Texto
	t.set_color("font_color", "Label", UiPalette.PAPER)
	t.set_color("font_shadow_color", "Label", Color(0.0, 0.0, 0.0, 0.0))
	t.set_color("default_color", "RichTextLabel", UiPalette.PAPER)
	t.set_font("normal_font", "RichTextLabel", UiPalette.font_regular())
	t.set_font("bold_font", "RichTextLabel", UiPalette.font_bold())

	# Botones: superficie elevada con "pie" oscuro de 2 px, como una tecla física.
	var btn_normal: StyleBoxFlat = _make_key_box(UiPalette.RAISED, UiPalette.LINE)
	var btn_hover: StyleBoxFlat = _make_key_box(UiPalette.RAISED_HOVER, UiPalette.LINE_STRONG)
	var btn_pressed: StyleBoxFlat = _make_key_box(UiPalette.LAMP_TINT, UiPalette.LAMP)
	btn_pressed.border_width_bottom = 1
	btn_pressed.content_margin_top += 1.0
	btn_pressed.content_margin_bottom -= 1.0
	var btn_disabled: StyleBoxFlat = _make_key_box(Color(UiPalette.RAISED, 0.45), Color(UiPalette.LINE, 0.5))
	var btn_focus: StyleBoxFlat = make_box(Color(0.0, 0.0, 0.0, 0.0), UiPalette.LAMP, 1, UiPalette.RADIUS, 12, 7)
	btn_focus.draw_center = false

	for b_type: String in ["Button", "OptionButton"]:
		t.set_stylebox("normal", b_type, btn_normal)
		t.set_stylebox("hover", b_type, btn_hover)
		t.set_stylebox("pressed", b_type, btn_pressed)
		t.set_stylebox("hover_pressed", b_type, btn_pressed)
		t.set_stylebox("disabled", b_type, btn_disabled)
		t.set_stylebox("focus", b_type, btn_focus)
		t.set_font("font", b_type, UiPalette.font_semibold())
		t.set_font_size("font_size", b_type, UiPalette.FS_BUTTON)
		t.set_color("font_color", b_type, UiPalette.PAPER)
		t.set_color("font_hover_color", b_type, Color.WHITE)
		t.set_color("font_pressed_color", b_type, UiPalette.LAMP)
		t.set_color("font_hover_pressed_color", b_type, UiPalette.LAMP)
		t.set_color("font_focus_color", b_type, UiPalette.PAPER)
		t.set_color("font_disabled_color", b_type, UiPalette.PAPER_MUTED)

	# Casillas: mantienen sus iconos nativos, solo texto y hover con la paleta.
	for c_type: String in ["CheckBox", "CheckButton"]:
		t.set_font("font", c_type, UiPalette.font_semibold())
		t.set_color("font_color", c_type, UiPalette.PAPER)
		t.set_color("font_hover_color", c_type, Color.WHITE)
		t.set_color("font_pressed_color", c_type, UiPalette.LAMP)
		t.set_color("font_hover_pressed_color", c_type, UiPalette.LAMP)

	# Variación "Primary": acción principal en ámbar lámpara (Abrir sobre, Gradear, Comprar).
	t.add_type("PrimaryButton")
	t.set_type_variation("PrimaryButton", "Button")
	var prim_normal: StyleBoxFlat = _make_key_box(UiPalette.LAMP, UiPalette.LAMP_DEEP)
	var prim_hover: StyleBoxFlat = _make_key_box(UiPalette.LAMP.lightened(0.12), UiPalette.LAMP_DEEP)
	var prim_pressed: StyleBoxFlat = _make_key_box(UiPalette.LAMP_DEEP, UiPalette.LAMP_DEEP)
	prim_pressed.border_width_bottom = 1
	prim_pressed.content_margin_top += 1.0
	prim_pressed.content_margin_bottom -= 1.0
	t.set_stylebox("normal", "PrimaryButton", prim_normal)
	t.set_stylebox("hover", "PrimaryButton", prim_hover)
	t.set_stylebox("pressed", "PrimaryButton", prim_pressed)
	t.set_stylebox("hover_pressed", "PrimaryButton", prim_pressed)
	t.set_font("font", "PrimaryButton", UiPalette.font_bold())
	for c_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c_name, "PrimaryButton", UiPalette.INK)

	# Variación "QuietButton": acciones secundarias sin caja hasta el hover (mismo pad_x=14 para evitar salto de ancho).
	t.add_type("QuietButton")
	t.set_type_variation("QuietButton", "Button")
	var quiet_normal: StyleBoxFlat = make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, UiPalette.RADIUS, 14, 7)
	t.set_stylebox("normal", "QuietButton", quiet_normal)
	t.set_color("font_color", "QuietButton", UiPalette.PAPER_DIM)

	# PopupMenu (listas desplegables de OptionButton)
	var popup_panel: StyleBoxFlat = make_box(UiPalette.PANEL, UiPalette.LINE_STRONG, 1, UiPalette.RADIUS, 6, 6)
	popup_panel.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	popup_panel.shadow_size = 10
	t.set_stylebox("panel", "PopupMenu", popup_panel)
	t.set_stylebox("hover", "PopupMenu", make_box(UiPalette.RAISED_HOVER, UiPalette.LAMP, 1, 4, 8, 5))
	t.set_font("font", "PopupMenu", UiPalette.font_semibold())
	t.set_font_size("font_size", "PopupMenu", UiPalette.FS_BUTTON)
	t.set_color("font_color", "PopupMenu", UiPalette.PAPER)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_color("font_disabled_color", "PopupMenu", UiPalette.PAPER_MUTED)

	# Pestañas
	t.set_stylebox("tab_selected", "TabContainer", make_box(UiPalette.RAISED, UiPalette.LAMP, 0, 0, 14, 8))
	t.set_stylebox("tab_unselected", "TabContainer", make_box(Color(0.0, 0.0, 0.0, 0.0), UiPalette.LINE, 0, 0, 14, 8))
	t.set_color("font_selected_color", "TabContainer", UiPalette.LAMP)
	t.set_color("font_unselected_color", "TabContainer", UiPalette.PAPER_DIM)

	# ProgressBar
	t.set_stylebox("background", "ProgressBar", make_box(UiPalette.INK, UiPalette.LINE, 1, 3, 2, 2))
	t.set_stylebox("fill", "ProgressBar", make_box(UiPalette.LAMP, Color(0.0, 0.0, 0.0, 0.0), 0, 3, 2, 2))
	t.set_color("font_color", "ProgressBar", UiPalette.PAPER)
	t.set_color("font_outline_color", "ProgressBar", UiPalette.INK)
	t.set_constant("outline_size", "ProgressBar", 3)

	# LineEdit / SpinBox
	t.set_stylebox("normal", "LineEdit", make_box(UiPalette.INK, UiPalette.LINE, 1, UiPalette.RADIUS, 10, 6))
	t.set_stylebox("focus", "LineEdit", make_box(UiPalette.INK, UiPalette.LAMP, 1, UiPalette.RADIUS, 10, 6))
	t.set_color("font_color", "LineEdit", UiPalette.PAPER)
	t.set_color("font_placeholder_color", "LineEdit", UiPalette.PAPER_MUTED)
	t.set_color("caret_color", "LineEdit", UiPalette.LAMP)

	# Separadores
	var sep_st: StyleBoxLine = StyleBoxLine.new()
	sep_st.color = UiPalette.LINE
	sep_st.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep_st)
	var vsep_st: StyleBoxLine = StyleBoxLine.new()
	vsep_st.color = UiPalette.LINE
	vsep_st.thickness = 1
	vsep_st.vertical = true
	t.set_stylebox("separator", "VSeparator", vsep_st)

	# Slider
	t.set_stylebox("slider", "HSlider", make_box(UiPalette.INK, UiPalette.LINE, 1, 3, 0, 3))
	t.set_stylebox("grabber_area", "HSlider", make_box(UiPalette.LAMP_DEEP, Color(0.0, 0.0, 0.0, 0.0), 0, 3, 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", make_box(UiPalette.LAMP, Color(0.0, 0.0, 0.0, 0.0), 0, 3, 0, 3))

	# Scrollbar discreto
	var sb_track: StyleBoxFlat = make_box(Color(UiPalette.INK, 0.5), Color(0, 0, 0, 0), 0, 4, 3, 3)
	var sb_grab: StyleBoxFlat = make_box(UiPalette.LINE_STRONG, Color(0, 0, 0, 0), 0, 4, 3, 3)
	var sb_grab_hl: StyleBoxFlat = make_box(UiPalette.PAPER_MUTED, Color(0, 0, 0, 0), 0, 4, 3, 3)
	for sb_type: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb_type, sb_track)
		t.set_stylebox("grabber", sb_type, sb_grab)
		t.set_stylebox("grabber_highlight", sb_type, sb_grab_hl)
		t.set_stylebox("grabber_pressed", sb_type, sb_grab_hl)

	# Tooltip
	t.set_stylebox("panel", "TooltipPanel", make_box(UiPalette.INK, UiPalette.LINE_STRONG, 1, 4, 10, 6))
	t.set_color("font_color", "TooltipLabel", UiPalette.PAPER)

	_cached_theme = t
	return _cached_theme


static func make_box(
	bg: Color,
	border: Color,
	border_w: int,
	radius: int,
	pad_x: int,
	pad_y: int
) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = float(pad_x)
	s.content_margin_right = float(pad_x)
	s.content_margin_top = float(pad_y)
	s.content_margin_bottom = float(pad_y)
	return s


## Caja de botón con borde inferior más grueso: lectura de "tecla" en vez de píldora brillante.
static func _make_key_box(bg: Color, border: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = make_box(bg, border, 1, UiPalette.RADIUS, 14, 7)
	s.border_width_bottom = 2
	s.border_color = border
	return s
