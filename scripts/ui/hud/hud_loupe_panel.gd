class_name HudLoupePanel
extends PanelContainer
## Ficha de la lupa 10×: centrado frente/reverso, superficie, UV y tasación proyectada, en filas rótulo/valor.

var _style: StyleBoxFlat = null
var _title: Label = null
var _rows: GridContainer = null
var _row_labels: Dictionary = {}
var _row_values: Dictionary = {}
var _verdict: Label = null
var _alert: Label = null


func _init() -> void:
	name = "LoupeObservationPanel"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 24.0
	offset_right = 404.0
	offset_top = -124.0
	offset_bottom = -124.0
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	custom_minimum_size = Vector2(380.0, 0.0)
	_style = HudStyle.make_panel_style(UiPalette.PANEL, UiPalette.LINE, 1, 8, 14, 3)
	_style.border_color = UiPalette.SKY
	_style.border_width_top = 0
	_style.border_width_right = 0
	_style.border_width_bottom = 0
	add_theme_stylebox_override("panel", _style)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 8)
	add_child(vb)

	_title = HudStyle.make_caption("Lupa 10×")
	vb.add_child(_title)

	_rows = GridContainer.new()
	_rows.columns = 2
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_theme_constant_override("h_separation", 16)
	_rows.add_theme_constant_override("v_separation", 4)
	vb.add_child(_rows)
	for key: String in ["Frente", "Reverso", "App (NM)", "Si sale 10", "Black Label"]:
		var key_lbl: Label = HudStyle.make_label(key, 14, UiPalette.PAPER_MUTED, true)
		_rows.add_child(key_lbl)
		_row_labels[key] = key_lbl
		var val: Label = HudStyle.make_label("—", 15, UiPalette.PAPER, true, UiPalette.font_semibold())
		_rows.add_child(val)
		_row_values[key] = val

	_verdict = HudStyle.make_label("", 14, UiPalette.PAPER_DIM, true)
	_verdict.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_verdict)

	_alert = HudStyle.make_label("", 14, UiPalette.BRICK, true, UiPalette.font_semibold())
	_alert.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_alert.visible = false
	vb.add_child(_alert)


static func format_authenticity_alert(raw_alert: String) -> String:
	var token: String = raw_alert.strip_edges()
	match token:
		"":
			return ""
		"counterfeit":
			return "ALERTA UV: Falsificación detectada (no apta para gradear)"
		"altered_ink":
			return "ALERTA UV: Tinta alterada en bordes (riesgo de rechazo)"
		_:
			return token


## Actualiza la ficha. Se oculta en cartas gradeadas o sin zoom/guía/UV.
func apply_telemetry(payload: Dictionary, company_code: String) -> void:
	var z_ratio: float = float(payload.get("zoom_ratio", 0.0))
	var guide_on: bool = bool(payload.get("guide_enabled", false))
	var is_graded: bool = bool(payload.get("is_graded", false))
	var uv_active: bool = bool(payload.get("uv_active", false))

	visible = (not is_graded) and (guide_on or z_ratio >= 0.45 or uv_active)
	if not visible:
		return

	var auth_alert: String = format_authenticity_alert(str(payload.get("authenticity_alert", "")))
	if not auth_alert.is_empty():
		_style.border_color = UiPalette.BRICK
	elif uv_active:
		_style.border_color = UiPalette.UV
	else:
		_style.border_color = UiPalette.SKY

	_title.text = ("Lupa 10× · %s%s" % [company_code, " · Luz UV" if uv_active else ""]).to_upper()
	(_row_values["Frente"] as Label).text = str(payload.get("front_ratio_str", "50/50"))
	(_row_values["Reverso"] as Label).text = str(payload.get("back_ratio_str", "50/50"))

	var cur_val_u: float = float(payload.get("current_value_usd", 0.0))
	var show_vals: bool = cur_val_u > 0.0
	(_row_values["App (NM)"] as Label).text = "$%.2f" % cur_val_u if show_vals else "Tab: escanear con %s" % str(payload.get("app_name", "Coleqtr"))
	(_row_values["App (NM)"] as Label).add_theme_color_override("font_color", UiPalette.PAPER if show_vals else UiPalette.LAMP)
	var proj_10: float = float(payload.get("projected_selected_10_usd", payload.get("projected_pca10_usd", 0.0)))
	if _row_labels.has("Si sale 10"):
		(_row_labels["Si sale 10"] as Label).text = "Si sale %s 10" % company_code
	(_row_values["Si sale 10"] as Label).text = "~$%.2f" % proj_10 if show_vals else "—"
	(_row_values["Black Label"] as Label).text = "~$%.2f" % float(payload.get("projected_vgs_bl_usd", 0.0)) if show_vals else "—"
	(_row_values["Si sale 10"] as Label).add_theme_color_override("font_color", UiPalette.MINT)

	var lines: PackedStringArray = PackedStringArray()
	for key: String in ["centering_verdict", "surface_verdict", "uv_verdict"]:
		var v: String = str(payload.get(key, "")).strip_edges()
		if not v.is_empty():
			lines.append(v)
	_verdict.text = "\n".join(lines)
	_alert.text = auth_alert
	_alert.visible = not auth_alert.is_empty()
	reset_size()
