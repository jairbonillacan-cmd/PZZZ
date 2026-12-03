class_name HudFloatingCardTag
extends PanelContainer
## Etiqueta de precio crema (estilo slab label) que sigue en pantalla a la carta bajo el cursor.

const WORLD_Y_OFFSET: float = 0.055
const WORLD_Y_OFFSET_SHELF: float = 0.105
const SCREEN_GAP: float = 18.0
const EDGE_MARGIN: float = 16.0
const BOTTOM_RESERVED: float = 110.0

var hover_active: bool = false
var hud_allowed: bool = false
var hover_world_pos: Vector3 = Vector3.ZERO
var _hover_on_shelf: bool = false

var _style: StyleBoxFlat = null
var _meta_top: Label = null
var _title: Label = null
var _price: Label = null
var _p10: Label = null
var _meta: Label = null
var _hint: Label = null


func _init() -> void:
	name = "FloatingCardPriceTag"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(250.0, 0.0)
	_style = HudStyle.make_ticket_style(UiPalette.RARITY_COMMON, 12, 9)
	add_theme_stylebox_override("panel", _style)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 1)
	add_child(vb)

	_meta_top = HudStyle.make_label("", UiPalette.FS_CAPTION, Color(UiPalette.INK, 0.6), true, UiPalette.font_caption())
	vb.add_child(_meta_top)
	_title = HudStyle.make_label("", 17, UiPalette.INK, true, UiPalette.font_bold())
	vb.add_child(_title)

	var price_row: HBoxContainer = HBoxContainer.new()
	price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_theme_constant_override("separation", 10)
	vb.add_child(price_row)
	_price = HudStyle.make_label("", 22, UiPalette.INK, true, UiPalette.font_bold())
	price_row.add_child(_price)
	_p10 = HudStyle.make_label("", 13, Color("#2F6B47"), true, UiPalette.font_semibold())
	_p10.size_flags_vertical = Control.SIZE_SHRINK_END
	price_row.add_child(_p10)

	_meta = HudStyle.make_label("", 13, Color(UiPalette.INK, 0.72), true)
	vb.add_child(_meta)
	_hint = HudStyle.make_label("", 12, Color(UiPalette.INK, 0.5), true)
	vb.add_child(_hint)


func is_tracking() -> bool:
	return hover_active and hud_allowed


func set_hud_allowed(allowed: bool) -> void:
	hud_allowed = allowed
	if not hud_allowed or not hover_active:
		visible = false


## Aplica la telemetría de hover. Devuelve false (y desactiva el hover) si indica fin de hover.
func apply_hover(is_hovering: bool, payload: Dictionary) -> bool:
	if not is_hovering or payload.is_empty():
		hover_active = false
		visible = false
		return false

	hover_active = true
	var raw_pos: Variant = payload.get("world_pos", Vector3.ZERO)
	hover_world_pos = raw_pos if raw_pos is Vector3 else Vector3.ZERO

	var rarity: String = str(payload.get("rarity", "common"))
	var finish: String = str(payload.get("finish", "standard")).replace("_", " ").capitalize()
	var is_hot: bool = bool(payload.get("is_hot_trend", false))
	var is_graded: bool = bool(payload.get("is_graded", false))
	var on_shelf: bool = bool(payload.get("on_shelf", false))
	_hover_on_shelf = on_shelf

	_style.border_color = UiPalette.rarity_color(rarity)
	_meta_top.text = ("%s #%s · %s" % [
		str(payload.get("set_code", "GPR")),
		str(payload.get("collector_number", "")),
		UiPalette.rarity_label(rarity),
	]).to_upper()
	_title.text = ("★ " if bool(payload.get("is_favorite", false)) else "") + str(payload.get("name", "Carta"))

	var app_name: String = str(payload.get("app_name", "Coleqtr"))
	if bool(payload.get("price_known", true)) and float(payload.get("market_value_usd", 0.0)) >= 0.0:
		_price.text = "$%.2f" % float(payload.get("market_value_usd", 0.0))
		_price.add_theme_color_override("font_color", UiPalette.INK)
		if is_graded:
			_p10.text = "%s · tendencia +%d%%" % [app_name, int(payload.get("hot_bonus_pct", 0))] if is_hot else app_name
		else:
			var hot_txt: String = "  ·  +%d%% hoy" % int(payload.get("hot_bonus_pct", 0)) if is_hot else ""
			var proj10: float = float(payload.get("projected_pca10_usd", -1.0))
			if proj10 >= 0.0:
				_p10.text = "NM · 10 → $%.2f%s" % [proj10, hot_txt]
			else:
				_p10.text = "Tendencia +%d%% hoy" % int(payload.get("hot_bonus_pct", 0)) if is_hot else ""
	else:
		_price.text = "Sin precio"
		_price.add_theme_color_override("font_color", Color(UiPalette.INK, 0.45))
		_p10.text = "Tab: escanear con %s" % app_name
	_p10.visible = not _p10.text.is_empty()

	var parts: PackedStringArray = PackedStringArray()
	if on_shelf:
		parts.append("Repisa")
	parts.append(str(payload.get("grade_badge", "RAW")))
	parts.append(finish)
	parts.append("x%d" % maxi(1, int(payload.get("copy_count", 1))))
	if bool(payload.get("has_dust", false)):
		parts.append("con polvo")
	_meta.text = "  ·  ".join(parts)
	_hint.text = "Clic para inspeccionar" if on_shelf else "Clic voltear  ·  Doble clic / F inspeccionar"
	reset_size()
	return true


## Reposiciona la etiqueta sobre la carta proyectando su posición 3D a pantalla.
func update_screen_position() -> void:
	if not hover_active or not hud_allowed:
		visible = false
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null:
		return
	var y_off: float = WORLD_Y_OFFSET_SHELF if _hover_on_shelf else WORLD_Y_OFFSET
	var anchor_world: Vector3 = hover_world_pos + Vector3(0.0, y_off, 0.0)
	if cam.is_position_behind(anchor_world):
		visible = false
		return
	visible = true
	var canvas_xform: Transform2D = get_viewport_transform().affine_inverse()
	var screen_pt: Vector2 = canvas_xform * cam.unproject_position(anchor_world)
	var vp_size: Vector2 = get_viewport_rect().size
	var tag_size: Vector2 = size
	if tag_size.x < 10.0 or tag_size.y < 10.0:
		tag_size = get_combined_minimum_size()
	var target_pos: Vector2 = Vector2(screen_pt.x - tag_size.x * 0.5, screen_pt.y - tag_size.y - SCREEN_GAP)
	target_pos.x = clampf(target_pos.x, EDGE_MARGIN, maxf(EDGE_MARGIN, vp_size.x - tag_size.x - EDGE_MARGIN))
	target_pos.y = clampf(target_pos.y, EDGE_MARGIN, maxf(EDGE_MARGIN, vp_size.y - tag_size.y - BOTTOM_RESERVED))
	position = target_pos
