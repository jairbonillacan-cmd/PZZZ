class_name HudPullBanner
extends PanelContainer
## Revelación de cada carta del sobre: etiqueta crema que "cae" desde arriba con franja de rareza,
## nombre grande y valor. Las cartas nuevas para el Set Dex reciben sello ámbar.

const HOLD_SECONDS: float = 1.7
const FADE_SECONDS: float = 0.3
const DROP_PX: float = 18.0

var _style: StyleBoxFlat = null
var _stamp: PanelContainer = null
var _stamp_label: Label = null
var _rarity: Label = null
var _name: Label = null
var _value: Label = null
var _sub: Label = null
var _tween: Tween = null
var _rest_top: float = 112.0


func _init() -> void:
	name = "PullRevealBanner"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_top = _rest_top
	offset_bottom = _rest_top
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(460.0, 0.0)
	_style = HudStyle.make_ticket_style(UiPalette.RARITY_COMMON, 18, 12)
	add_theme_stylebox_override("panel", _style)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 18)
	add_child(hb)

	var left: VBoxContainer = VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	hb.add_child(left)

	var head: HBoxContainer = HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	left.add_child(head)
	_rarity = HudStyle.make_label("", UiPalette.FS_CAPTION, Color(UiPalette.INK, 0.62), true, UiPalette.font_caption())
	_rarity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_rarity)

	_stamp = PanelContainer.new()
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stamp_st: StyleBoxFlat = StyleBoxFlat.new()
	stamp_st.bg_color = UiPalette.LAMP
	stamp_st.set_corner_radius_all(3)
	stamp_st.content_margin_left = 6.0
	stamp_st.content_margin_right = 6.0
	stamp_st.content_margin_top = 1.0
	stamp_st.content_margin_bottom = 1.0
	_stamp.add_theme_stylebox_override("panel", stamp_st)
	_stamp_label = HudStyle.make_label("NUEVA", 11, UiPalette.INK, true, UiPalette.font_caption())
	_stamp.add_child(_stamp_label)
	head.add_child(_stamp)

	_name = HudStyle.make_label("", 26, UiPalette.INK, true, UiPalette.font_bold())
	left.add_child(_name)
	_sub = HudStyle.make_label("", 13, Color(UiPalette.INK, 0.62), true)
	left.add_child(_sub)

	_value = HudStyle.make_label("", 30, UiPalette.INK, true, UiPalette.font_bold())
	_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(_value)


func _exit_tree() -> void:
	_kill_tween()


func show_card(card_payload: Dictionary) -> void:
	if HudStyle.is_headless():
		return
	var rarity: String = str(card_payload.get("rarity", "common"))
	var finish: String = str(card_payload.get("finish", "standard")).replace("_", " ").capitalize()
	var is_new: bool = bool(card_payload.get("is_new_dex", false))
	var copies: int = maxi(1, int(card_payload.get("copy_count", 1)))

	# Carta estrella: etiqueta dorada, franja gruesa, nombre más grande y se queda más tiempo en pantalla.
	var is_chase: bool = rarity == "illustration_rare" or rarity == "hyper_rare_gold"
	_style.border_color = UiPalette.rarity_color(rarity)
	_style.bg_color = Color("#FFF1C9") if is_chase else UiPalette.PAPER
	_style.border_width_left = 12 if is_chase else 6
	_name.add_theme_font_size_override("font_size", 32 if is_chase else 26)
	_rarity.text = ("CARTA ESTRELLA · " if is_chase else "") + UiPalette.rarity_label(rarity).to_upper()
	_stamp.visible = true
	_stamp_label.text = "NUEVA EN DEX" if is_new else "REPETIDA ×%d" % copies
	(_stamp.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = UiPalette.LAMP if is_new else Color(UiPalette.INK, 0.12)
	_stamp_label.add_theme_color_override("font_color", UiPalette.INK if is_new else Color(UiPalette.INK, 0.6))
	_name.text = str(card_payload.get("name", "Carta"))
	_value.text = "$%.2f" % float(card_payload.get("market_value_usd", 0.0))

	var parts: PackedStringArray = PackedStringArray([finish])
	if bool(card_payload.get("is_gem_candidate", false)):
		parts.append("Candidata a 10")
	if str(card_payload.get("protection", "raw")) == "sleeved":
		parts.append("Enfundada")
	_sub.text = "  ·  ".join(parts)

	visible = true
	modulate.a = 0.0
	_kill_tween()
	if is_inside_tree():
		offset_top = _rest_top - DROP_PX
		offset_bottom = offset_top
		_tween = create_tween()
		_tween.set_parallel(true)
		_tween.tween_property(self, "modulate:a", 1.0, 0.14)
		_tween.tween_property(self, "offset_top", _rest_top, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "offset_bottom", _rest_top, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.chain().tween_interval(HOLD_SECONDS * (1.8 if is_chase else 1.0))
		_tween.chain().tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
		_tween.chain().tween_callback(func() -> void:
			visible = false
		)
	else:
		modulate.a = 1.0


func hide_banner() -> void:
	_kill_tween()
	visible = false


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
