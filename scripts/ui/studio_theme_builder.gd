class_name StudioThemeBuilder
extends RefCounted
## Generador cacheado del tema visual unificado del estudio (botones, paneles HUD, barras y entradas).

static var _cached_theme: Theme = null


static func clear_caches() -> void:
	_cached_theme = null


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var t: Theme = Theme.new()

	# PanelContainer base (HUD docks cristal oscuro con borde elegante)
	var panel_st: StyleBoxFlat = _make_box(Color(0.055, 0.086, 0.149, 0.88), Color("#334155"), 1, 8, 8, 6)
	t.set_stylebox("panel", "PanelContainer", panel_st)

	# Botones (normal / hover / pressed / disabled / focus)
	var btn_normal: StyleBoxFlat = _make_box(Color("#1E293B"), Color("#475569"), 1, 6, 10, 5)
	var btn_hover: StyleBoxFlat = _make_box(Color("#27364F"), Color("#FDE047"), 1, 6, 10, 5)
	var btn_pressed: StyleBoxFlat = _make_box(Color("#172554"), Color("#38BDF8"), 2, 6, 10, 5)
	var btn_disabled: StyleBoxFlat = _make_box(Color("#0F172A"), Color("#1E293B"), 1, 6, 10, 5)
	var btn_focus: StyleBoxFlat = _make_box(Color(0.0, 0.0, 0.0, 0.0), Color("#FDE047"), 1, 6, 10, 5)
	btn_focus.draw_center = false

	for b_type: String in ["Button", "OptionButton"]:
		t.set_stylebox("normal", b_type, btn_normal)
		t.set_stylebox("hover", b_type, btn_hover)
		t.set_stylebox("pressed", b_type, btn_pressed)
		t.set_stylebox("disabled", b_type, btn_disabled)
		t.set_stylebox("focus", b_type, btn_focus)
		t.set_color("font_color", b_type, Color("#F1F5F9"))
		t.set_color("font_hover_color", b_type, Color("#FEF08A"))
		t.set_color("font_pressed_color", b_type, Color("#7DD3FC"))
		t.set_color("font_disabled_color", b_type, Color("#64748B"))

	# ProgressBar (alto contraste tanto en 0% sobre fondo oscuro como en 100% sobre barra dorada)
	var pb_bg: StyleBoxFlat = _make_box(Color("#0B1220"), Color("#334155"), 1, 5, 2, 2)
	var pb_fill: StyleBoxFlat = _make_box(Color("#D97706"), Color("#FDE047"), 0, 4, 2, 2)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)
	t.set_color("font_color", "ProgressBar", Color("#F8FAFC"))
	t.set_color("font_outline_color", "ProgressBar", Color("#0F172A"))
	t.set_constant("outline_size", "ProgressBar", 3)

	# LineEdit
	var le_norm: StyleBoxFlat = _make_box(Color("#0B1220"), Color("#475569"), 1, 6, 8, 5)
	var le_foc: StyleBoxFlat = _make_box(Color("#0F172A"), Color("#38BDF8"), 2, 6, 8, 5)
	t.set_stylebox("normal", "LineEdit", le_norm)
	t.set_stylebox("focus", "LineEdit", le_foc)
	t.set_color("font_color", "LineEdit", Color("#F8FAFC"))
	t.set_color("font_placeholder_color", "LineEdit", Color("#64748B"))

	# HSeparator
	var sep_st: StyleBoxFlat = StyleBoxFlat.new()
	sep_st.bg_color = Color("#334155")
	sep_st.content_margin_top = 1
	sep_st.content_margin_bottom = 1
	t.set_stylebox("separator", "HSeparator", sep_st)

	# Scrollbar discreto
	var sb_track: StyleBoxFlat = _make_box(Color(0.06, 0.09, 0.15, 0.65), Color(0, 0, 0, 0), 0, 4, 2, 2)
	var sb_grab: StyleBoxFlat = _make_box(Color("#475569"), Color(0, 0, 0, 0), 0, 4, 2, 2)
	var sb_grab_hl: StyleBoxFlat = _make_box(Color("#64748B"), Color(0, 0, 0, 0), 0, 4, 2, 2)
	t.set_stylebox("scroll", "VScrollBar", sb_track)
	t.set_stylebox("grabber", "VScrollBar", sb_grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb_grab_hl)
	t.set_stylebox("grabber_pressed", "VScrollBar", sb_grab_hl)

	_cached_theme = t
	return _cached_theme


static func _make_box(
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
