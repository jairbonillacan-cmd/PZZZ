class_name HudPhone
extends Control
## El cel del jugador: sube desde la esquina inferior derecha con la app Coleqtr abierta.
## No es un modal exclusivo: puede abrirse encima de la estación, el álbum o la convención.

signal close_requested

const PHONE_SIZE: Vector2 = Vector2(400.0, 790.0)
const MARGIN_RIGHT: float = 40.0
const MARGIN_BOTTOM: float = 24.0
const SLIDE_SECONDS: float = 0.22

var app: ColeqtrApp = null
var is_open: bool = false

var _frame: PanelContainer = null
var _clock: Label = null
var _target_hint: Label = null
var _tween: Tween = null


func _init() -> void:
	name = "HudPhone"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	_frame = PanelContainer.new()
	_frame.name = "PhoneFrame"
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_frame.offset_left = -MARGIN_RIGHT - PHONE_SIZE.x
	_frame.offset_right = -MARGIN_RIGHT
	_frame.offset_top = -MARGIN_BOTTOM - PHONE_SIZE.y
	_frame.offset_bottom = -MARGIN_BOTTOM
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color("#0C0D10")
	st.border_color = Color("#2B2D33")
	st.set_border_width_all(3)
	st.set_corner_radius_all(46)
	st.set_content_margin_all(12)
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	st.shadow_size = 26
	st.shadow_offset = Vector2(0.0, 8.0)
	_frame.add_theme_stylebox_override("panel", st)
	add_child(_frame)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_frame.add_child(vb)

	# Barra de estado con "isla" central
	var status: HBoxContainer = HBoxContainer.new()
	status.custom_minimum_size = Vector2(0.0, 24.0)
	vb.add_child(status)
	_clock = _status_label("21:30")
	_clock.custom_minimum_size = Vector2(110.0, 0.0)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_child(_clock)
	var island_wrap: CenterContainer = CenterContainer.new()
	island_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(island_wrap)
	var island: Panel = Panel.new()
	island.custom_minimum_size = Vector2(96.0, 22.0)
	var ist: StyleBoxFlat = StyleBoxFlat.new()
	ist.bg_color = Color.BLACK
	ist.set_corner_radius_all(11)
	island.add_theme_stylebox_override("panel", ist)
	island_wrap.add_child(island)
	var sig: Label = _status_label("5G  82%")
	sig.custom_minimum_size = Vector2(110.0, 0.0)
	sig.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_child(sig)

	app = ColeqtrApp.new()
	vb.add_child(app)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 8)
	vb.add_child(foot)
	var close_btn: Button = Button.new()
	close_btn.text = "Guardar cel · Tab / Esc"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.flat = true
	close_btn.add_theme_font_override("font", ColeqtrApp.app_font(true))
	close_btn.add_theme_font_size_override("font_size", 13)
	close_btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	close_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1.0))
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	foot.add_child(close_btn)


func _status_label(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", ColeqtrApp.app_font(true))
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	return l


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			var vp: Viewport = get_viewport()
			if vp != null and not vp.size_changed.is_connected(_reposition):
				vp.size_changed.connect(_reposition)
			var events: Node = get_node_or_null("/root/GameEvents")
			if events != null and events.has_signal("day_advanced") and not events.is_connected("day_advanced", _on_day_advanced):
				events.connect("day_advanced", _on_day_advanced)
			_reposition()
		NOTIFICATION_EXIT_TREE:
			var vp_exit: Viewport = get_viewport()
			if vp_exit != null and vp_exit.size_changed.is_connected(_reposition):
				vp_exit.size_changed.disconnect(_reposition)
			var events_exit: Node = get_node_or_null("/root/GameEvents")
			if events_exit != null and events_exit.has_signal("day_advanced") and events_exit.is_connected("day_advanced", _on_day_advanced):
				events_exit.disconnect("day_advanced", _on_day_advanced)
		NOTIFICATION_RESIZED:
			_reposition()


func _on_day_advanced(new_day: int, _weekday_name: String, _arrived_orders: int, _new_offers: int) -> void:
	if _clock != null:
		_clock.text = "Día %d · 21:%02d" % [new_day, (new_day * 7) % 60]
	if is_open and app != null:
		app.refresh_for_new_day()


func _effective_phone_height() -> float:
	if is_inside_tree():
		var vp_h: float = get_viewport_rect().size.y
		if vp_h > 120.0:
			return clampf(minf(PHONE_SIZE.y, vp_h - 40.0), 360.0, PHONE_SIZE.y)
	return PHONE_SIZE.y


func _reposition() -> void:
	if _frame == null:
		return
	var eff_h: float = _effective_phone_height()
	var eff_w: float = PHONE_SIZE.x
	if is_inside_tree():
		var vp_w: float = get_viewport_rect().size.x
		if vp_w > 120.0:
			eff_w = minf(PHONE_SIZE.x, vp_w - 32.0)
	var m_right: float = minf(MARGIN_RIGHT, 24.0) if eff_w < PHONE_SIZE.x else MARGIN_RIGHT
	var m_bot: float = minf(MARGIN_BOTTOM, 16.0) if eff_h < PHONE_SIZE.y else MARGIN_BOTTOM
	_frame.offset_left = -m_right - eff_w
	_frame.offset_right = -m_right
	if is_open and (_tween == null or not _tween.is_valid()):
		_frame.offset_top = -m_bot - eff_h
		_frame.offset_bottom = -m_bot


func _exit_tree() -> void:
	_kill_tween()


func open_phone(day: int) -> void:
	_clock.text = "Día %d · 21:%02d" % [day, (day * 7) % 60]
	is_open = true
	visible = true
	_kill_tween()
	var eff_h: float = _effective_phone_height()
	var m_bot: float = minf(MARGIN_BOTTOM, 16.0) if eff_h < PHONE_SIZE.y else MARGIN_BOTTOM
	_reposition()
	if HudStyle.is_headless() or not is_inside_tree():
		_frame.offset_top = -m_bot - eff_h
		_frame.offset_bottom = -m_bot
		return
	_frame.offset_top = 40.0
	_frame.offset_bottom = 40.0 + eff_h
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_frame, "offset_top", -m_bot - eff_h, SLIDE_SECONDS)
	_tween.tween_property(_frame, "offset_bottom", -m_bot, SLIDE_SECONDS)
	_tween.chain().tween_callback(func() -> void:
		_tween = null
		if is_open:
			_reposition()
	)


func close_phone() -> void:
	is_open = false
	_kill_tween()
	var eff_h: float = _effective_phone_height()
	if HudStyle.is_headless() or not is_inside_tree():
		visible = false
		return
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(_frame, "offset_top", 40.0, SLIDE_SECONDS * 0.8)
	_tween.tween_property(_frame, "offset_bottom", 40.0 + eff_h, SLIDE_SECONDS * 0.8)
	_tween.chain().tween_callback(func() -> void:
		if not is_open:
			visible = false
	)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
