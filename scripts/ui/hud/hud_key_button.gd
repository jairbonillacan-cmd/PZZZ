class_name HudKeyButton
extends Button
## Botón de acción con su atajo dibujado como tecla física: [P] Abrir sobre  ·398
## Variantes: "default" (carbón), "primary" (ámbar lámpara), "quiet" (sin caja hasta el hover).

const GAP: int = 8

var key_text: String = ""
var label_text: String = ""
var badge_text: String = ""
var variant: String = "default"

var _hbox: HBoxContainer = null
var _keycap: PanelContainer = null
var _label: Label = null
var _badge: Label = null
var _badge_custom_color: Color = Color(0.0, 0.0, 0.0, 0.0)
var _min_width: float = 0.0


func _init(p_key: String = "", p_label: String = "", p_variant: String = "default") -> void:
	key_text = p_key
	label_text = p_label
	variant = p_variant
	text = ""
	focus_mode = Control.FOCUS_NONE
	match variant:
		"primary":
			theme_type_variation = &"PrimaryButton"
		"quiet":
			theme_type_variation = &"QuietButton"
	_build()


func _build() -> void:
	_hbox = HBoxContainer.new()
	_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hbox.add_theme_constant_override("separation", GAP)
	_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_hbox.minimum_size_changed.connect(_sync_min_size)
	add_child(_hbox)

	var on_primary: bool = variant == "primary"
	if not key_text.is_empty():
		_keycap = HudStyle.make_keycap(key_text, on_primary)
		_hbox.add_child(_keycap)

	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.text = label_text
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", UiPalette.font_bold() if on_primary else UiPalette.font_semibold())
	_label.add_theme_font_size_override("font_size", UiPalette.FS_BUTTON)
	_hbox.add_child(_label)

	_badge = Label.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.visible = false
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.add_theme_font_override("font", UiPalette.font_semibold())
	_badge.add_theme_font_size_override("font_size", 13)
	_hbox.add_child(_badge)
	_refresh_colors()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE, NOTIFICATION_THEME_CHANGED:
			_sync_min_size()
			_layout_content()
		NOTIFICATION_RESIZED:
			_layout_content()
		NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT, NOTIFICATION_DRAW:
			_refresh_colors()


## Button calcula su tamaño mínimo en C++ a partir de `text` (vacío aquí), así que el contenido real
## se refleja vía custom_minimum_size cada vez que cambia el HBox interno.
func _sync_min_size() -> void:
	if _hbox == null:
		return
	var sb: StyleBox = get_theme_stylebox(&"normal")
	var pad: Vector2 = sb.get_minimum_size() if sb != null else Vector2.ZERO
	var content: Vector2 = _hbox.get_combined_minimum_size()
	var want: Vector2 = Vector2(maxf(content.x + pad.x, _min_width), maxf(content.y + pad.y, 38.0))
	if custom_minimum_size != want:
		custom_minimum_size = want
		_layout_content()


func _layout_content() -> void:
	if _hbox == null:
		return
	var sb: StyleBox = get_theme_stylebox(&"normal")
	var left: float = sb.get_margin(SIDE_LEFT) if sb != null else 0.0
	var top: float = sb.get_margin(SIDE_TOP) if sb != null else 0.0
	var right: float = sb.get_margin(SIDE_RIGHT) if sb != null else 0.0
	var bottom: float = sb.get_margin(SIDE_BOTTOM) if sb != null else 0.0
	_hbox.position = Vector2(left, top)
	_hbox.size = Vector2(maxf(0.0, size.x - left - right), maxf(0.0, size.y - top - bottom))


func set_min_width(width: float) -> void:
	_min_width = width
	_sync_min_size()


func set_content_alignment(align: BoxContainer.AlignmentMode) -> void:
	if _hbox != null:
		_hbox.alignment = align


func set_label(value: String) -> void:
	label_text = value
	if _label != null:
		_label.text = value
	_sync_min_size()


## Insignia a la derecha del texto (contador, precio, porcentaje). Vacío = oculta.
func set_badge(value: String, color: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	badge_text = value
	_badge_custom_color = color
	if _badge == null:
		return
	_badge.text = value
	_badge.visible = not value.is_empty()
	_refresh_colors()
	_sync_min_size()


func _refresh_colors() -> void:
	if _label == null:
		return
	var is_primary: bool = variant == "primary"
	var fg: Color = UiPalette.INK if is_primary else UiPalette.PAPER
	if disabled:
		fg = UiPalette.PAPER_MUTED
	elif variant == "quiet" and not is_hovered():
		fg = UiPalette.PAPER_DIM
	elif toggle_mode and button_pressed and not is_primary:
		fg = UiPalette.LAMP
	if not _label.has_theme_color_override("font_color") or _label.get_theme_color("font_color") != fg:
		_label.add_theme_color_override("font_color", fg)
	if _badge != null:
		var badge_fg: Color = UiPalette.PAPER_MUTED if disabled else (
			_badge_custom_color if _badge_custom_color.a > 0.0 else (Color(UiPalette.INK, 0.7) if is_primary else UiPalette.PAPER_MUTED)
		)
		if not _badge.has_theme_color_override("font_color") or _badge.get_theme_color("font_color") != badge_fg:
			_badge.add_theme_color_override("font_color", badge_fg)
	if _keycap != null:
		var target_a: float = 0.45 if disabled else 1.0
		if not is_equal_approx(_keycap.modulate.a, target_a):
			_keycap.modulate.a = target_a
