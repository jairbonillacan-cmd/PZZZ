class_name HudPackRipBar
extends PanelContainer
## Barra inferior durante la apertura: progreso 1..5, total acumulado grande, racha y acciones del sobre.

const EDGE_MARGIN: float = 16.0

var _pack_opening: PackOpeningController = null
var _progress_caption: Label = null
var _pips: HBoxContainer = null
var _total_label: Label = null
var _streak_label: Label = null
var _btn_next: HudKeyButton = null
var _btn_fast_rip: HudKeyButton = null
var _btn_auto_sleeve: HudKeyButton = null
var _pip_done_style: StyleBoxFlat = null
var _pip_idle_style: StyleBoxFlat = null


func _init() -> void:
	name = "PackRipBar"
	visible = false
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_top = -22.0
	offset_bottom = -22.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_theme_stylebox_override("panel", HudStyle.make_panel_style(UiPalette.PANEL, UiPalette.LINE, 1, 8, 12))
	_pip_done_style = StyleBoxFlat.new()
	_pip_done_style.set_corner_radius_all(2)
	_pip_done_style.bg_color = UiPalette.LAMP
	_pip_idle_style = StyleBoxFlat.new()
	_pip_idle_style.set_corner_radius_all(2)
	_pip_idle_style.bg_color = UiPalette.LINE

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(hb)

	# Progreso del sobre
	var prog: VBoxContainer = VBoxContainer.new()
	prog.add_theme_constant_override("separation", 4)
	prog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(prog)
	_progress_caption = HudStyle.make_caption("Sobre sellado")
	prog.add_child(_progress_caption)
	_pips = HBoxContainer.new()
	_pips.add_theme_constant_override("separation", 4)
	prog.add_child(_pips)
	for i: int in range(5):
		var pip: Panel = Panel.new()
		pip.custom_minimum_size = Vector2(22.0, 6.0)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pips.add_child(pip)
	_set_pips(0, 5)

	# Total acumulado
	var tot: VBoxContainer = VBoxContainer.new()
	tot.add_theme_constant_override("separation", 2)
	tot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(tot)
	var tot_head: HBoxContainer = HBoxContainer.new()
	tot_head.add_theme_constant_override("separation", 8)
	tot.add_child(tot_head)
	tot_head.add_child(HudStyle.make_caption("Valor del sobre"))
	_streak_label = HudStyle.make_caption("", UiPalette.LAMP)
	tot_head.add_child(_streak_label)
	_total_label = HudStyle.make_display("$0.00", 28, UiPalette.PAPER)
	tot.add_child(_total_label)

	var sep: VSeparator = VSeparator.new()
	sep.custom_minimum_size = Vector2(6.0, 40.0)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(sep)

	_btn_next = HudKeyButton.new("Espacio", "Rasgar", "primary")
	_btn_next.name = "BtnPackRipNext"
	_btn_next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_next.pressed.connect(_on_next_pressed)
	hb.add_child(_btn_next)

	_btn_fast_rip = HudKeyButton.new("Q", "Revelar todo")
	_btn_fast_rip.name = "BtnPackFastRip"
	_btn_fast_rip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_fast_rip.pressed.connect(func() -> void:
		if _pack_opening != null:
			_pack_opening.reveal_all_remaining_fast()
	)
	hb.add_child(_btn_fast_rip)

	_btn_auto_sleeve = HudKeyButton.new("", "Enfundar hits $4+", "quiet")
	_btn_auto_sleeve.name = "BtnPackAutoSleeve"
	_btn_auto_sleeve.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_auto_sleeve.toggle_mode = true
	_btn_auto_sleeve.toggled.connect(func(pressed_on: bool) -> void:
		if _pack_opening != null:
			_pack_opening.set_auto_sleeve_hits(pressed_on)
		_sync_auto_sleeve(pressed_on)
	)
	_sync_auto_sleeve(false)
	hb.add_child(_btn_auto_sleeve)


func bind_pack_opening(pack_opening: PackOpeningController) -> void:
	_pack_opening = pack_opening


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			var vp: Viewport = get_viewport()
			if vp != null and not vp.size_changed.is_connected(_fit_to_viewport):
				vp.size_changed.connect(_fit_to_viewport)
		NOTIFICATION_EXIT_TREE:
			var vp_exit: Viewport = get_viewport()
			if vp_exit != null and vp_exit.size_changed.is_connected(_fit_to_viewport):
				vp_exit.size_changed.disconnect(_fit_to_viewport)
		NOTIFICATION_RESIZED, NOTIFICATION_VISIBILITY_CHANGED:
			_fit_to_viewport()


func _fit_to_viewport() -> void:
	if not is_inside_tree():
		return
	var avail: float = get_viewport_rect().size.x - EDGE_MARGIN * 2.0
	var need: float = size.x
	var s: float = clampf(avail / need, 0.5, 1.0) if need > 1.0 else 1.0
	pivot_offset = Vector2(size.x * 0.5, size.y)
	if not is_equal_approx(scale.x, s):
		scale = Vector2(s, s)


func update_status(payload: Dictionary) -> void:
	var st: int = int(payload.get("state", 0))
	var rev_cnt: int = int(payload.get("revealed_count", 0))
	var tot_cnt: int = maxi(5, int(payload.get("total_count", 5)))
	var streak: int = maxi(1, int(payload.get("streak", 1)))
	var sealed: bool = st == PackOpeningController.State.PACK_READY or st == PackOpeningController.State.TEARING

	_progress_caption.text = "SOBRE SELLADO · ARRASTRA PARA RASGAR" if sealed else "CARTA %d DE %d" % [mini(rev_cnt + 1, tot_cnt), tot_cnt]
	_set_pips(0 if sealed else rev_cnt, tot_cnt)
	_total_label.text = "$%.2f" % float(payload.get("running_value_usd", 0.0))
	_streak_label.text = "RACHA ×%d" % streak if streak > 1 else ""
	_btn_next.set_label("Rasgar" if sealed else "Siguiente")

	var auto_slv: bool = bool(payload.get("auto_sleeve_hits", false))
	_btn_auto_sleeve.set_pressed_no_signal(auto_slv)
	_sync_auto_sleeve(auto_slv)


func _set_pips(done: int, total: int) -> void:
	for i: int in range(_pips.get_child_count()):
		var pip: Panel = _pips.get_child(i) as Panel
		pip.visible = i < total
		pip.add_theme_stylebox_override("panel", _pip_done_style if i < done else _pip_idle_style)


func _on_next_pressed() -> void:
	if _pack_opening == null:
		return
	var st: PackOpeningController.State = _pack_opening.current_state
	if st == PackOpeningController.State.PACK_READY or st == PackOpeningController.State.TEARING:
		_pack_opening.complete_pack_tear()
	elif st == PackOpeningController.State.REVEALING_STACK:
		_pack_opening.reveal_next_card()


func _sync_auto_sleeve(is_on: bool) -> void:
	_btn_auto_sleeve.set_badge("ON" if is_on else "OFF", UiPalette.MINT if is_on else UiPalette.PAPER_MUTED)
