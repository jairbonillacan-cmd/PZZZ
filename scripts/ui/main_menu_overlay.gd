class_name MainMenuOverlay
extends Control
## Menú principal nocturno sobre el estudio 3D en vivo con gestión de 3 ranuras de guardado.

signal slot_selected(slot_index: int, start_fresh: bool, sandbox_mode: bool)
signal slot_deleted(slot_index: int)
signal settings_requested()
signal menu_closed()

var _slots_hbox: HBoxContainer = null
var _status_label: Label = null
var _delete_armed_slot: int = -1
var _overwrite_armed_slot: int = -1
var _has_entered_session: bool = false


func _ready() -> void:
	name = "MainMenuOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event
		if not kev.pressed or kev.echo:
			return
		var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
		if kev.keycode == KEY_1 or kev.keycode == KEY_2 or kev.keycode == KEY_3:
			var idx: int = 1 if kev.keycode == KEY_1 else (2 if kev.keycode == KEY_2 else 3)
			var summaries: Array[Dictionary] = career.get_slot_summaries() if career != null else SaveService.list_slot_summaries()
			if idx - 1 < summaries.size() and bool(summaries[idx - 1].get("exists", false)):
				slot_selected.emit(idx, false, false)
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed("station_exit") or event.is_action_pressed("ui_cancel"):
			if _has_entered_session:
				close_menu()
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_accept"):
			var focused: Control = get_viewport().gui_get_focus_owner()
			if focused is BaseButton:
				return
			if _has_entered_session:
				close_menu()
				get_viewport().set_input_as_handled()
			elif career != null and career.has_restorable_session():
				slot_selected.emit(career.active_slot, false, false)
				get_viewport().set_input_as_handled()


func open_menu() -> void:
	_delete_armed_slot = -1
	_overwrite_armed_slot = -1
	visible = true
	refresh_slots()
	var events: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
	if events != null:
		events.main_menu_toggled.emit(true)


func close_menu() -> void:
	if not visible:
		return
	_has_entered_session = true
	visible = false
	var events: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
	if events != null:
		events.main_menu_toggled.emit(false)
	menu_closed.emit()


func refresh_slots() -> void:
	if _slots_hbox == null:
		return
	_clear_children(_slots_hbox)

	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var summaries: Array[Dictionary] = career.get_slot_summaries() if career != null else SaveService.list_slot_summaries()
	var cur_active: int = career.active_slot if career != null else 1

	for sum: Dictionary in summaries:
		var slot_idx: int = int(sum.get("slot", 1))
		var exists: bool = bool(sum.get("exists", false))
		var is_active: bool = (slot_idx == cur_active) and (exists or _has_entered_session)

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(290.0, 265.0)
		var st: StyleBoxFlat = StyleBoxFlat.new()
		st.bg_color = UiPalette.RAISED if exists else Color(UiPalette.INK, 0.88)
		st.border_color = UiPalette.LAMP if is_active else (UiPalette.SKY if exists else UiPalette.LINE)
		st.set_border_width_all(2 if is_active else 1)
		st.set_corner_radius_all(10)
		st.set_content_margin_all(16)
		card.add_theme_stylebox_override("panel", st)
		_slots_hbox.add_child(card)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		card.add_child(vb)

		var head: HBoxContainer = HBoxContainer.new()
		vb.add_child(head)

		var lbl_slot: Label = Label.new()
		lbl_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl_slot.text = "RANURA %d%s" % [slot_idx, "  ★ ACTIVA" if is_active else ""]
		lbl_slot.add_theme_font_size_override("font_size", 16)
		lbl_slot.add_theme_color_override("font_color", UiPalette.LAMP if is_active else UiPalette.PAPER)
		head.add_child(lbl_slot)

		var tag_lbl: Label = Label.new()
		tag_lbl.text = "SANDBOX" if bool(sum.get("sandbox", false)) else ("CARRERA" if exists else "VACÍA")
		tag_lbl.add_theme_font_size_override("font_size", 14)
		tag_lbl.add_theme_color_override("font_color", UiPalette.UV if bool(sum.get("sandbox", false)) else (UiPalette.MINT if exists else UiPalette.PAPER_MUTED))
		head.add_child(tag_lbl)

		vb.add_child(HSeparator.new())

		var body: Label = Label.new()
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", 13)
		if exists:
			body.text = "Día %d (%s)\nEfectivo: $%.2f\nColección: %d cartas (%d Slabs)\nReputación: %d pts  •  Mejoras: %d/4" % [
				int(sum.get("day", 1)),
				str(sum.get("weekday", "Lunes")),
				float(sum.get("cash_usd", 0.0)),
				int(sum.get("card_count", 0)),
				int(sum.get("slab_count", 0)),
				int(sum.get("reputation", 0)),
				int(sum.get("upgrades_count", 0)),
			]
			body.add_theme_color_override("font_color", UiPalette.PAPER)
		else:
			body.text = "Ranura disponible.\n\nEmpieza una Carrera desde el Día 1 ($180, 5 sobres Génesis Prismática) o prueba el Estudio en Modo Sandbox libre."
			body.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
		vb.add_child(body)

		if exists:
			var btn_cont: Button = Button.new()
			btn_cont.name = "BtnContinueSlot_%d" % slot_idx
			btn_cont.text = "Continuar Estudio"
			btn_cont.custom_minimum_size = Vector2(0.0, 36.0)
			btn_cont.pressed.connect(func() -> void:
				slot_selected.emit(slot_idx, false, false)
			)
			vb.add_child(btn_cont)

			var sub_row: HBoxContainer = HBoxContainer.new()
			sub_row.add_theme_constant_override("separation", 6)
			vb.add_child(sub_row)

			var btn_new: Button = Button.new()
			btn_new.text = "¿Sobrescribir?" if _overwrite_armed_slot == slot_idx else "Nueva Carrera"
			btn_new.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn_new.pressed.connect(_on_overwrite_slot_pressed.bind(slot_idx))
			sub_row.add_child(btn_new)

			var btn_del: Button = Button.new()
			btn_del.text = "¿Confirmar?" if _delete_armed_slot == slot_idx else "Borrar"
			btn_del.pressed.connect(_on_delete_slot_pressed.bind(slot_idx))
			sub_row.add_child(btn_del)
		else:
			var btn_start: Button = Button.new()
			btn_start.name = "BtnNewCareerSlot_%d" % slot_idx
			btn_start.text = "Iniciar Nueva Carrera"
			btn_start.custom_minimum_size = Vector2(0.0, 36.0)
			btn_start.pressed.connect(func() -> void:
				slot_selected.emit(slot_idx, true, false)
			)
			vb.add_child(btn_start)

			var btn_sb: Button = Button.new()
			btn_sb.text = "Entrar en Modo Sandbox"
			btn_sb.pressed.connect(func() -> void:
				slot_selected.emit(slot_idx, true, true)
			)
			vb.add_child(btn_sb)


func _build_ui() -> void:
	# Fondo translúcido nocturno que deja ver el estudio 3D iluminado detrás
	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(UiPalette.INK, 0.68)
	add_child(backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(1020.0, 0.0)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = UiPalette.PANEL
	st.border_color = UiPalette.LINE
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	st.shadow_size = 18
	st.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 14)
	panel.add_child(root_vb)

	var title: Label = Label.new()
	title.text = "DEKIMON TCG — ESTUDIO DE TASACIÓN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UiPalette.PAPER)
	title.add_theme_font_override("font", UiPalette.font_bold())
	root_vb.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.text = "3 Expansiones (GPR • Eclipse Abisal • Orígenes 1999)  •  4 Certificadoras (PCA / VGS / CGA / LGA)  •  Inspección UV y Convenciones"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", UiPalette.SKY)
	root_vb.add_child(subtitle)

	root_vb.add_child(HSeparator.new())

	_slots_hbox = HBoxContainer.new()
	_slots_hbox.add_theme_constant_override("separation", 14)
	root_vb.add_child(_slots_hbox)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
	_status_label.text = "Selecciona una ranura de guardado para entrar al estudio nocturno."
	root_vb.add_child(_status_label)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 12)
	root_vb.add_child(foot)

	var btn_resume: Button = Button.new()
	btn_resume.text = "Volver a la Sesión Actual"
	btn_resume.custom_minimum_size = Vector2(210.0, 36.0)
	btn_resume.pressed.connect(func() -> void: close_menu())
	foot.add_child(btn_resume)

	var btn_settings: Button = Button.new()
	btn_settings.text = "Ajustes Gráficos y Audio"
	btn_settings.custom_minimum_size = Vector2(210.0, 36.0)
	btn_settings.pressed.connect(func() -> void: settings_requested.emit())
	foot.add_child(btn_settings)

	var btn_quit: Button = Button.new()
	btn_quit.text = "Salir al Escritorio"
	btn_quit.custom_minimum_size = Vector2(180.0, 36.0)
	btn_quit.pressed.connect(func() -> void:
		if DisplayServer.get_name() != "headless" and get_tree() != null:
			get_tree().quit(0)
	)
	foot.add_child(btn_quit)


func _on_overwrite_slot_pressed(slot_idx: int) -> void:
	if _overwrite_armed_slot != slot_idx:
		_overwrite_armed_slot = slot_idx
		_delete_armed_slot = -1
		if _status_label != null:
			_status_label.text = "Haz clic de nuevo en «¿Sobrescribir?» para empezar una Nueva Carrera en la Ranura %d (se perderá la partida actual)." % slot_idx
		refresh_slots()
		return
	_overwrite_armed_slot = -1
	slot_selected.emit(slot_idx, true, false)


func _on_delete_slot_pressed(slot_idx: int) -> void:
	if _delete_armed_slot != slot_idx:
		_delete_armed_slot = slot_idx
		_overwrite_armed_slot = -1
		if _status_label != null:
			_status_label.text = "Haz clic de nuevo en «¿Confirmar?» para borrar permanentemente la Ranura %d." % slot_idx
		refresh_slots()
		return
	_delete_armed_slot = -1
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null:
		career.delete_save_slot(slot_idx)
	else:
		SaveService.delete_save(SaveService.get_slot_path(slot_idx))
	slot_deleted.emit(slot_idx)
	if _status_label != null:
		_status_label.text = "Ranura %d borrada correctamente." % slot_idx
	refresh_slots()


func _clear_children(container: Node) -> void:
	if container == null:
		return
	var is_hl: bool = DisplayServer.get_name() == "headless"
	for i: int in range(container.get_child_count() - 1, -1, -1):
		var ch: Node = container.get_child(i)
		container.remove_child(ch)
		if is_hl:
			ch.free()
		else:
			ch.queue_free()
