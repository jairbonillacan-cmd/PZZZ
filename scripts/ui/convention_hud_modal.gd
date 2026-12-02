class_name ConventionHUDModal
extends Control
## Modal y HUD de Convención de Fin de Semana (Card Show): preparación de vitrina, regateo en vivo con vitrina 3D y balance final.

signal close_requested()
signal convention_started(showcase_uids: Array[String])
signal convention_card_removed(card_uid: String)
signal convention_ended()
signal showcase_target_highlighted(card_uid: String)
signal inspect_convention_card_requested(card_dict: Dictionary, label_text: String, ask_price: float)
signal neighbor_booth_focus_requested(booth_idx: int)
signal advance_day_only_requested()
signal check_price_requested(card: CardInstance, context_label: String)

enum Phase { SETUP, LIVE_SHOW, SUMMARY }

var current_phase: Phase = Phase.SETUP
var _selected_tier_id: String = "local_meetup"
var _selected_uids: Dictionary = {}
var _last_summary: Dictionary = {}
var _last_action_msg: String = ""
var _exploring_neighbor_idx: int = -1

var _backdrop: ColorRect = null

# Setup phase widgets
var _setup_center: MarginContainer = null
var _setup_header_label: Label = null
var _setup_feedback_label: Label = null
var _tier_buttons: Dictionary = {}
var _showcase_list_vbox: VBoxContainer = null
var _hype_label: Label = null
var _btn_open_booth: Button = null

# Live show phase widgets (center transparent so 3D acrylic display case shines!)
var _live_root: Control = null
var _live_top_label: Label = null
var _btn_toggle_aisle: Button = null
var _live_visitor_label: Label = null
var _live_patience_bar: ProgressBar = null
var _live_speech_label: Label = null
var _live_status_label: Label = null
var _live_actions_hbox: HBoxContainer = null

# Summary phase widgets
var _summary_center: CenterContainer = null
var _summary_body_label: Label = null


func _ready() -> void:
	name = "ConventionHUDModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_modal() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and bool(career.active_convention.get("active", false)):
		current_phase = Phase.LIVE_SHOW
	else:
		current_phase = Phase.SETUP
		if career != null:
			var all_e: Array[InventoryEntry] = career.query_collection({"tab": "all", "sort_by": "value_desc"})
			_prune_selected_uids(all_e)
		if _selected_uids.is_empty():
			_auto_select_best_showcase()
	visible = true
	refresh_view()


func close_modal() -> void:
	visible = false


func reset_state() -> void:
	current_phase = Phase.SETUP
	_selected_tier_id = "local_meetup"
	_selected_uids.clear()
	_last_summary.clear()
	_last_action_msg = ""
	_exploring_neighbor_idx = -1
	visible = false


func is_live_show_active() -> bool:
	return current_phase == Phase.LIVE_SHOW


func get_exploring_neighbor_idx() -> int:
	return _exploring_neighbor_idx


func refresh_view() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null or career.profile == null:
		return

	if _backdrop != null:
		_backdrop.visible = (current_phase != Phase.LIVE_SHOW)
	if _setup_center != null:
		_setup_center.visible = (current_phase == Phase.SETUP)
	if _live_root != null:
		_live_root.visible = (current_phase == Phase.LIVE_SHOW)
	if _summary_center != null:
		_summary_center.visible = (current_phase == Phase.SUMMARY)

	if current_phase == Phase.SETUP:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_rebuild_setup(career)
	elif current_phase == Phase.LIVE_SHOW:
		mouse_filter = Control.MOUSE_FILTER_PASS
		_rebuild_live_show(career)
	else:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_rebuild_summary()


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(UiPalette.INK, 0.80)
	add_child(_backdrop)

	_build_setup_ui()
	_build_live_ui()
	_build_summary_ui()


func _build_setup_ui() -> void:
	_setup_center = MarginContainer.new()
	_setup_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_setup_center.add_theme_constant_override("margin_left", 46)
	_setup_center.add_theme_constant_override("margin_top", 28)
	_setup_center.add_theme_constant_override("margin_right", 46)
	_setup_center.add_theme_constant_override("margin_bottom", 28)
	add_child(_setup_center)

	var panel: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = UiPalette.PANEL
	st.border_color = UiPalette.LINE
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	st.shadow_size = 18
	st.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", st)
	_setup_center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_box)

	var title: Label = Label.new()
	title.text = "PUERTA DEL ESTUDIO — JORNADA Y CONVENCIÓN DE CARTAS"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UiPalette.PAPER)
	title.add_theme_font_override("font", UiPalette.font_bold())
	title_box.add_child(title)

	_setup_header_label = Label.new()
	_setup_header_label.add_theme_font_size_override("font_size", 13)
	_setup_header_label.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
	title_box.add_child(_setup_header_label)

	var btn_sleep: Button = Button.new()
	btn_sleep.text = "Solo Cerrar Jornada (+1 Día)"
	btn_sleep.custom_minimum_size = Vector2(210.0, 36.0)
	btn_sleep.pressed.connect(func() -> void:
		advance_day_only_requested.emit()
		refresh_view()
	)
	head.add_child(btn_sleep)

	var btn_close: Button = Button.new()
	btn_close.text = "[Esc] Volver"
	btn_close.custom_minimum_size = Vector2(110.0, 36.0)
	btn_close.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(btn_close)

	_setup_feedback_label = Label.new()
	_setup_feedback_label.add_theme_font_size_override("font_size", 13)
	_setup_feedback_label.add_theme_color_override("font_color", UiPalette.SKY)
	_setup_feedback_label.text = "Elige el nivel de convención y hasta 8 Slabs/Cartas para tu vitrina acrílica 3D."
	vb.add_child(_setup_feedback_label)

	vb.add_child(HSeparator.new())

	# Tier selector
	var tier_row: HBoxContainer = HBoxContainer.new()
	tier_row.add_theme_constant_override("separation", 10)
	vb.add_child(tier_row)

	for tid: String in ["local_meetup", "regional_expo", "national_championship"]:
		var btn_t: Button = Button.new()
		btn_t.toggle_mode = true
		btn_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_t.custom_minimum_size = Vector2(0.0, 48.0)
		btn_t.pressed.connect(func() -> void:
			_selected_tier_id = tid
			refresh_view()
		)
		tier_row.add_child(btn_t)
		_tier_buttons[tid] = btn_t

	# Showcase selector header
	var sc_head: HBoxContainer = HBoxContainer.new()
	vb.add_child(sc_head)

	var lbl_sc: Label = Label.new()
	lbl_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_sc.text = "Vitrina de Mesa (máximo 8 cartas — Slabs Black Label / Pristine / 10 suben tu Hype):"
	lbl_sc.add_theme_color_override("font_color", UiPalette.PAPER)
	sc_head.add_child(lbl_sc)

	var btn_auto: Button = Button.new()
	btn_auto.text = "Auto-llenar Mejores 8"
	btn_auto.pressed.connect(func() -> void:
		_auto_select_best_showcase()
		refresh_view()
	)
	sc_head.add_child(btn_auto)

	var scroll_sc: ScrollContainer = ScrollContainer.new()
	scroll_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll_sc)

	_showcase_list_vbox = VBoxContainer.new()
	_showcase_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_showcase_list_vbox.add_theme_constant_override("separation", 5)
	scroll_sc.add_child(_showcase_list_vbox)

	var foot: PanelContainer = PanelContainer.new()
	var fst: StyleBoxFlat = StyleBoxFlat.new()
	fst.bg_color = UiPalette.RAISED
	fst.set_corner_radius_all(8)
	fst.set_content_margin_all(12)
	foot.add_theme_stylebox_override("panel", fst)
	vb.add_child(foot)

	var foot_row: HBoxContainer = HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 12)
	foot.add_child(foot_row)

	_hype_label = Label.new()
	_hype_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hype_label.add_theme_font_size_override("font_size", 14)
	_hype_label.add_theme_color_override("font_color", UiPalette.LAMP)
	foot_row.add_child(_hype_label)

	_btn_open_booth = Button.new()
	_btn_open_booth.text = "¡Abrir Mesa en la Convención!"
	_btn_open_booth.custom_minimum_size = Vector2(250.0, 40.0)
	_btn_open_booth.pressed.connect(_on_open_booth_pressed)
	foot_row.add_child(_btn_open_booth)


func _build_live_ui() -> void:
	_live_root = Control.new()
	_live_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_live_root.mouse_filter = Control.MOUSE_FILTER_PASS
	_live_root.visible = false
	add_child(_live_root)

	# Compact Top Bar (keeps middle open to admire the 3D glass booth case!)
	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 24.0
	top_bar.offset_top = 16.0
	top_bar.offset_right = -24.0
	top_bar.offset_bottom = 66.0
	var tst: StyleBoxFlat = StyleBoxFlat.new()
	tst.bg_color = Color(UiPalette.INK, 0.90)
	tst.border_color = UiPalette.LAMP
	tst.set_border_width_all(2)
	tst.set_corner_radius_all(8)
	tst.set_content_margin_all(10)
	top_bar.add_theme_stylebox_override("panel", tst)
	_live_root.add_child(top_bar)

	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 12)
	top_bar.add_child(top_h)

	_live_top_label = Label.new()
	_live_top_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_live_top_label.add_theme_font_size_override("font_size", 15)
	_live_top_label.add_theme_color_override("font_color", UiPalette.LAMP)
	top_h.add_child(_live_top_label)

	_btn_toggle_aisle = Button.new()
	_btn_toggle_aisle.name = "BtnExploreNeighbors"
	_btn_toggle_aisle.text = "Explorar Mesas Vecinas (3 Stands)"
	_btn_toggle_aisle.pressed.connect(_on_toggle_aisle_pressed)
	top_h.add_child(_btn_toggle_aisle)

	var btn_early_end: Button = Button.new()
	btn_early_end.text = "Cerrar Mesa"
	btn_early_end.pressed.connect(_on_finish_show_pressed)
	top_h.add_child(btn_early_end)

	# Bottom Vendor Interaction Dock
	var bot_panel: PanelContainer = PanelContainer.new()
	bot_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_panel.offset_left = 48.0
	bot_panel.offset_top = -222.0
	bot_panel.offset_right = -48.0
	bot_panel.offset_bottom = -18.0
	var bst: StyleBoxFlat = StyleBoxFlat.new()
	bst.bg_color = UiPalette.PANEL
	bst.border_color = UiPalette.LINE
	bst.set_border_width_all(1)
	bst.set_corner_radius_all(8)
	bst.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	bst.shadow_size = 18
	bst.set_content_margin_all(14)
	bot_panel.add_theme_stylebox_override("panel", bst)
	_live_root.add_child(bot_panel)

	var bvb: VBoxContainer = VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 8)
	bot_panel.add_child(bvb)

	var v_row: HBoxContainer = HBoxContainer.new()
	v_row.add_theme_constant_override("separation", 12)
	bvb.add_child(v_row)

	_live_visitor_label = Label.new()
	_live_visitor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_live_visitor_label.add_theme_font_size_override("font_size", 16)
	_live_visitor_label.add_theme_color_override("font_color", UiPalette.PAPER)
	v_row.add_child(_live_visitor_label)

	var pat_lbl: Label = Label.new()
	pat_lbl.text = "Paciencia:"
	pat_lbl.add_theme_font_size_override("font_size", 14)
	pat_lbl.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
	v_row.add_child(pat_lbl)

	_live_patience_bar = ProgressBar.new()
	_live_patience_bar.custom_minimum_size = Vector2(150.0, 20.0)
	_live_patience_bar.min_value = 0.0
	_live_patience_bar.max_value = 100.0
	_live_patience_bar.value = 100.0
	v_row.add_child(_live_patience_bar)

	_live_speech_label = Label.new()
	_live_speech_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live_speech_label.add_theme_font_size_override("font_size", 15)
	_live_speech_label.add_theme_color_override("font_color", UiPalette.PAPER)
	bvb.add_child(_live_speech_label)

	_live_status_label = Label.new()
	_live_status_label.add_theme_font_size_override("font_size", 13)
	_live_status_label.add_theme_color_override("font_color", UiPalette.MINT)
	bvb.add_child(_live_status_label)

	_live_actions_hbox = HBoxContainer.new()
	_live_actions_hbox.add_theme_constant_override("separation", 10)
	_live_actions_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bvb.add_child(_live_actions_hbox)


func _build_summary_ui() -> void:
	_summary_center = CenterContainer.new()
	_summary_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_summary_center.visible = false
	add_child(_summary_center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(540.0, 0.0)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = UiPalette.PANEL
	st.border_color = UiPalette.LINE
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	st.shadow_size = 18
	st.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", st)
	_summary_center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "BALANCE FINAL DE CONVENCIÓN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", UiPalette.PAPER)
	title.add_theme_font_override("font", UiPalette.font_bold())
	vb.add_child(title)

	vb.add_child(HSeparator.new())

	_summary_body_label = Label.new()
	_summary_body_label.add_theme_font_size_override("font_size", 15)
	_summary_body_label.add_theme_color_override("font_color", UiPalette.PAPER)
	vb.add_child(_summary_body_label)

	var btn_done: Button = Button.new()
	btn_done.text = "Volver al Estudio (Avanzar al Siguiente Día)"
	btn_done.custom_minimum_size = Vector2(0.0, 42.0)
	btn_done.pressed.connect(_on_summary_return_pressed)
	vb.add_child(btn_done)


func _rebuild_setup(career: CareerManager) -> void:
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	var conv_cfg: Dictionary = card_db.call("get_convention_config") if (card_db != null and card_db.has_method("get_convention_config")) else {}
	var defs_map: Dictionary = card_db.call("get_cards_by_id_map") if card_db != null else {}
	var companies: Dictionary = card_db.call("get_all_grading_companies") if card_db != null else {}

	var wk_note: String = "¡FIN DE SEMANA (Sin recargo)!" if career.profile.is_weekend() else "Entre semana (Pase rápido +$20)"
	_setup_header_label.text = "Día %d (%s) — %s  •  Efectivo: $%.2f  •  Reputación: %d pts" % [
		career.profile.current_day,
		career.profile.get_weekday_name(),
		wk_note,
		career.profile.cash_usd,
		career.profile.reputation_points,
	]

	var tiers: Array[Dictionary] = ConventionService.get_all_tiers(conv_cfg)
	for t: Dictionary in tiers:
		var tid: String = str(t.get("id", ""))
		var btn_v: Variant = _tier_buttons.get(tid, null)
		if btn_v is Button:
			var btn: Button = btn_v
			var chk: Dictionary = ConventionService.can_enter_convention(career.profile, tid, conv_cfg, true)
			btn.text = "%s\nMesa: $%.0f • %d visitantes • Rep %d+" % [
				str(t.get("name", tid)),
				float(chk.get("total_fee_usd", float(t.get("table_fee_usd", 25.0)))),
				int(t.get("encounters", 6)),
				int(t.get("min_reputation", 0)),
			]
			btn.set_pressed_no_signal(tid == _selected_tier_id)

	_clear_children(_showcase_list_vbox)
	var entries: Array[InventoryEntry] = career.query_collection({"tab": "all", "sort_by": "value_desc"})
	_prune_selected_uids(entries)
	var selected_entries: Array[InventoryEntry] = []

	for e: InventoryEntry in entries:
		if not _is_entry_eligible_for_booth(e):
			continue
		var uid: String = e.get_uid()
		var card: CardInstance = e.card
		var cdef: CardDefinition = card_db.call("get_card_def", card.definition_id) as CardDefinition if card_db != null else null
		var is_sel: bool = _selected_uids.has(uid)
		if is_sel:
			selected_entries.append(e)

		var row_p: PanelContainer = PanelContainer.new()
		var rst: StyleBoxFlat = StyleBoxFlat.new()
		rst.bg_color = UiPalette.LAMP_TINT if is_sel else UiPalette.RAISED
		rst.border_color = UiPalette.LAMP if is_sel else UiPalette.LINE
		rst.set_border_width_all(1)
		rst.set_corner_radius_all(6)
		rst.set_content_margin_all(7)
		row_p.add_theme_stylebox_override("panel", rst)
		_showcase_list_vbox.add_child(row_p)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row_p.add_child(hb)

		var chk: CheckBox = CheckBox.new()
		chk.button_pressed = is_sel
		chk.disabled = (not is_sel) and (_selected_uids.size() >= 8)
		chk.toggled.connect(func(pressed: bool) -> void:
			if pressed:
				if _selected_uids.size() < 8:
					_selected_uids[uid] = true
			else:
				_selected_uids.erase(uid)
			refresh_view()
		)
		hb.add_child(chk)

		var badge: String = "%s %s" % [card.grading_company, card.grade_label] if card.is_graded else card.finish.to_upper().replace("_", " ")
		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s — %s" % [cdef.name if cdef != null else card.definition_id, badge]
		lbl.add_theme_color_override("font_color", UiPalette.LAMP if card.is_graded else UiPalette.PAPER)
		hb.add_child(lbl)

		var v_lbl: Label = Label.new()
		v_lbl.text = "$%.2f" % career.estimate_entry_value(e)
		v_lbl.add_theme_color_override("font_color", UiPalette.MINT)
		hb.add_child(v_lbl)

	var has_wall_case: bool = career.profile.has_upgrade("wall_display_case")
	var hype: Dictionary = ConventionService.compute_booth_hype(selected_entries, defs_map, companies, has_wall_case)
	var enter_chk: Dictionary = ConventionService.can_enter_convention(career.profile, _selected_tier_id, conv_cfg, true)
	var fee_tot: float = float(enter_chk.get("total_fee_usd", 25.0))
	var case_bonus_txt: String = " (+12 Vitrina)" if has_wall_case else ""
	_hype_label.text = "Vitrina: %d/8 cartas (%d Slabs)  |  Hype: %d/100%s (x%.2f)  |  Tarifa: $%.2f" % [
		selected_entries.size(),
		int(hype.get("slab_count", 0)),
		int(hype.get("hype_score", 0)),
		case_bonus_txt,
		float(hype.get("budget_bonus_mult", 1.0)),
		fee_tot,
	]
	if not bool(enter_chk.get("ok", false)):
		_setup_feedback_label.text = str(enter_chk.get("reason", ""))
		_setup_feedback_label.add_theme_color_override("font_color", UiPalette.BRICK)
	else:
		_setup_feedback_label.text = "Elige el nivel de convención y hasta 8 Slabs/Cartas para tu vitrina acrílica 3D."
		_setup_feedback_label.add_theme_color_override("font_color", UiPalette.SKY)
	_btn_open_booth.disabled = (not bool(enter_chk.get("ok", false))) or selected_entries.is_empty()


func _rebuild_live_show(career: CareerManager) -> void:
	var sess: Dictionary = career.active_convention
	if sess.is_empty():
		return
	var raw_hype: Variant = sess.get("hype", {})
	var hype_score: int = int((raw_hype as Dictionary).get("hype_score", 0)) if raw_hype is Dictionary else 0
	var turn_cur: int = int(sess.get("current_turn", 0))
	var turn_tot: int = int(sess.get("total_encounters", 6))

	_live_top_label.text = "%s  •  Turno %d/%d  •  Efectivo: $%.2f  •  Ventas: $%.2f (%d)  •  Hype: %d/100" % [
		str(sess.get("tier_name", "Convención")),
		mini(turn_cur + 1, turn_tot),
		turn_tot,
		career.profile.cash_usd,
		float(sess.get("gross_sales_usd", 0.0)),
		int(sess.get("sales_count", 0)),
		hype_score,
	]

	if _btn_toggle_aisle != null:
		_btn_toggle_aisle.text = "← Volver a Mi Mesa" if _exploring_neighbor_idx >= 0 else "Explorar Mesas Vecinas (3)"

	_clear_children(_live_actions_hbox)
	if _exploring_neighbor_idx >= 0:
		_rebuild_neighbor_explorer(career)
		return

	var raw_enc: Variant = sess.get("current_encounter", {})
	var enc: Dictionary = raw_enc if raw_enc is Dictionary else {}
	var is_done_turns: bool = turn_cur >= turn_tot

	if enc.is_empty() or is_done_turns:
		showcase_target_highlighted.emit("")
		_live_visitor_label.text = "¡Jornada de Convención Completada!"
		_live_patience_bar.value = 100.0
		_live_speech_label.text = "El recinto cierra sus puertas. Revisa tu balance financiero y reputación ganada."
		_live_status_label.text = _last_action_msg
		var btn_sum: Button = Button.new()
		btn_sum.text = "Ver Balance de Convención"
		btn_sum.custom_minimum_size = Vector2(240.0, 40.0)
		btn_sum.pressed.connect(_on_finish_show_pressed)
		_live_actions_hbox.add_child(btn_sum)
		return

	var enc_type: String = str(enc.get("type", ""))
	var resolved: bool = bool(enc.get("resolved", false))
	if not resolved and (enc_type == "buy_haggle" or enc_type == "live_trade"):
		showcase_target_highlighted.emit(str(enc.get("target_uid", "")))
	else:
		showcase_target_highlighted.emit("")

	_live_visitor_label.text = "%s (%s)" % [str(enc.get("visitor_name", "Visitante")), str(enc.get("archetype_label", ""))]
	_live_patience_bar.value = float(enc.get("patience", 100))
	_live_speech_label.text = "\"%s\"" % str(enc.get("speech", ""))

	# Como un dealer real: sin revisar el cel no sabes el precio de mercado, solo lo que te dicen.
	var checked: bool = bool(enc.get("phone_checked", false))
	var app_name: String = career.get_price_app_name()
	var ref_hint: String = _last_action_msg
	if not resolved:
		var ref_str: String = "Revisa el precio en tu cel (%s) antes de responder." % app_name
		if checked and enc_type == "buy_haggle":
			var m_val: float = float(enc.get("app_price_usd", enc.get("market_val_usd", 0.0)))
			var cur_o_ref: float = float(enc.get("current_offer_usd", 0.0))
			var claimed: float = float(enc.get("claimed_app_usd", m_val))
			ref_str = "%s: $%.2f  •  Te ofrece el %d%% del mercado" % [app_name, m_val, roundi(cur_o_ref / maxf(m_val, 0.01) * 100.0)]
			if claimed < m_val - 0.01:
				ref_str += "  •  Te enseñó $%.2f: te quiso ver la cara" % claimed
		elif checked and enc_type == "walkup_sell":
			var w_app: float = float(enc.get("app_price_usd", 0.0))
			var w_ask: float = float(enc.get("asking_price_usd", 0.0))
			ref_str = "%s (NM): $%.2f  •  Pide el %d%%  •  Su condición real la juzgas tú con la lupa" % [app_name, w_app, roundi(w_ask / maxf(w_app, 0.01) * 100.0)]
		elif checked and enc_type == "live_trade":
			var my_v: float = float(enc.get("my_val_usd", 0.0))
			var th_v: float = float(enc.get("offered_card_base_usd", 0.0))
			var top_c: float = float(enc.get("cash_topup_usd", 0.0))
			ref_str = "Entregas %s ($%.2f)  ⇄  Recibes %s ($%.2f NM) + $%.2f  •  Neto: %s$%.2f" % [
				str(enc.get("my_card_name", "")),
				my_v,
				str(enc.get("offered_card_name", "")),
				th_v,
				top_c,
				"+" if th_v + top_c >= my_v else "−",
				absf(th_v + top_c - my_v),
			]
		ref_hint = ref_str if ref_hint.is_empty() else ("%s  |  %s" % [ref_str, ref_hint])
	_live_status_label.text = ref_hint

	if resolved:
		var btn_next: Button = Button.new()
		btn_next.text = "Siguiente Visitante →" if turn_cur < turn_tot else "Ver Balance Final →"
		btn_next.custom_minimum_size = Vector2(220.0, 40.0)
		btn_next.pressed.connect(_on_next_visitor_pressed)
		_live_actions_hbox.add_child(btn_next)
		return

	if not checked:
		_add_live_btn("Revisar en %s (Tab)" % app_name, check_price_on_phone)
	if enc_type == "buy_haggle":
		var cur_o: float = float(enc.get("current_offer_usd", 0.0))
		_add_live_btn("Aceptar ($%.2f)" % cur_o, func() -> void: _handle_haggle("accept"))
		if checked:
			var app_px: float = float(enc.get("app_price_usd", cur_o))
			_add_live_btn("Precio de %s ($%.2f)" % [app_name, app_px], func() -> void: _handle_haggle("counter_app"))
		_add_live_btn("Contraoferta +8%% ($%.2f)" % snappedf(cur_o * 1.08, 0.01), func() -> void: _handle_haggle("counter_mild"))
		_add_live_btn("Contraoferta +18%% ($%.2f)" % snappedf(cur_o * 1.18, 0.01), func() -> void: _handle_haggle("counter_bold"))
		_add_live_btn("Rechazar", func() -> void: _handle_haggle("decline"))
	elif enc_type == "walkup_sell":
		var ask: float = float(enc.get("asking_price_usd", 0.0))
		var raw_cd: Variant = enc.get("card_dict", {})
		var cd: Dictionary = raw_cd if raw_cd is Dictionary else {}
		var lbl_c: String = str(enc.get("card_name", "Carta Raw"))
		_add_live_btn("Inspeccionar 360°", func() -> void: inspect_convention_card_requested.emit(cd, lbl_c, ask))
		_add_live_btn("Comprar ($%.2f)" % ask, func() -> void: _handle_walkup("buy"))
		if checked:
			var w_app: float = float(enc.get("app_price_usd", ask))
			for pct: float in PriceGuideService.offer_steps(career.get_price_guide_config()):
				var offer_usd: float = snappedf(w_app * pct, 0.01)
				if offer_usd >= ask:
					continue
				var action: String = "offer:%.2f" % pct
				_add_live_btn("Ofrecer %d%% ($%.2f)" % [roundi(pct * 100.0), offer_usd], func() -> void: _handle_walkup(action))
		else:
			_add_live_btn("Regatear -15%% ($%.2f)" % snappedf(ask * 0.85, 0.01), func() -> void: _handle_walkup("haggle_15"))
		_add_live_btn("Pasar", func() -> void: _handle_walkup("pass"))
	elif enc_type == "live_trade":
		var raw_cd2: Variant = enc.get("card_dict", {})
		var cd2: Dictionary = raw_cd2 if raw_cd2 is Dictionary else {}
		var lbl_c2: String = str(enc.get("offered_card_name", "Carta de Trueque"))
		var topup: float = float(enc.get("cash_topup_usd", 0.0))
		_add_live_btn("Inspeccionar Carta 360°", func() -> void: inspect_convention_card_requested.emit(cd2, lbl_c2, 0.0))
		_add_live_btn("Aceptar Trueque (+$%.2f)" % topup, func() -> void: _handle_trade(true))
		_add_live_btn("Rechazar Trueque", func() -> void: _handle_trade(false))


## Saca el cel con la carta del encuentro: la propia (comprador) o la del visitante (venta/trueque).
func check_price_on_phone() -> void:
	if _exploring_neighbor_idx >= 0:
		return
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var turn_cur: int = int(career.active_convention.get("current_turn", 0))
	var turn_tot: int = int(career.active_convention.get("total_encounters", 6))
	if turn_cur >= turn_tot:
		return
	var raw_enc: Variant = career.active_convention.get("current_encounter", {})
	var enc: Dictionary = raw_enc if raw_enc is Dictionary else {}
	if enc.is_empty() or bool(enc.get("resolved", false)):
		return
	var card: CardInstance = null
	var ctx: String = ""
	if str(enc.get("type", "")) == "buy_haggle":
		card = career.inventory.get_card(str(enc.get("target_uid", "")))
		ctx = "Tu carta en la vitrina"
	else:
		var raw_cd: Variant = enc.get("card_dict", {})
		if raw_cd is Dictionary:
			card = CardInstance.from_dict(raw_cd as Dictionary)
		ctx = "Carta de %s" % str(enc.get("visitor_name", "el visitante"))
	career.mark_convention_phone_checked()
	if card != null:
		check_price_requested.emit(card, ctx)
	refresh_view()


func _rebuild_summary() -> void:
	var net: float = float(_last_summary.get("net_profit_usd", 0.0))
	var sign_txt: String = "+" if net >= 0.0 else ""
	_summary_body_label.text = "Evento: %s\n\nTarifa de Mesa: -$%.2f\nVentas en Vitrina (%d): +$%.2f\nEfectivo en Trueques (%d): +$%.2f\nCompras a Visitantes (%d): -$%.2f\n\nGanancia Neta de Caja: %s$%.2f\nReputación Ganada: +%d pts" % [
		str(_last_summary.get("tier_name", "Convención")),
		float(_last_summary.get("table_fee_usd", 0.0)),
		int(_last_summary.get("sales_count", 0)),
		float(_last_summary.get("gross_sales_usd", 0.0)),
		int(_last_summary.get("trades_count", 0)),
		float(_last_summary.get("trade_cash_delta_usd", 0.0)),
		int(_last_summary.get("buys_count", 0)),
		float(_last_summary.get("spent_on_buys_usd", 0.0)),
		sign_txt,
		net,
		int(_last_summary.get("rep_gained", 0)),
	]


func _add_live_btn(text_lbl: String, cb: Callable) -> void:
	var b: Button = Button.new()
	b.text = text_lbl
	b.custom_minimum_size = Vector2(155.0, 38.0)
	b.pressed.connect(cb)
	_live_actions_hbox.add_child(b)


func _is_entry_eligible_for_booth(e: InventoryEntry) -> bool:
	return (
		e != null
		and e.card != null
		and e.location != InventoryEntry.LOC_IN_GRADING
		and e.location != InventoryEntry.LOC_LISTED_FOR_SALE
		and (e.card.condition == null or e.card.condition.is_authentic())
	)


func _prune_selected_uids(entries: Array[InventoryEntry]) -> void:
	if _selected_uids.is_empty():
		return
	var valid_uids: Dictionary = {}
	for e: InventoryEntry in entries:
		if _is_entry_eligible_for_booth(e):
			valid_uids[e.get_uid()] = true
	var to_erase: Array[String] = []
	for k: Variant in _selected_uids.keys():
		var uid_s: String = str(k)
		if not valid_uids.has(uid_s):
			to_erase.append(uid_s)
	for uid_del: String in to_erase:
		_selected_uids.erase(uid_del)


func _auto_select_best_showcase() -> void:
	_selected_uids.clear()
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var entries: Array[InventoryEntry] = career.query_collection({"tab": "all", "sort_by": "value_desc"})
	for e: InventoryEntry in entries:
		if _selected_uids.size() >= 8:
			break
		if _is_entry_eligible_for_booth(e):
			_selected_uids[e.get_uid()] = true


func _on_open_booth_pressed() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var uids: Array[String] = []
	for k: Variant in _selected_uids.keys():
		uids.append(str(k))
	var res: Dictionary = career.start_convention(_selected_tier_id, uids, true)
	if bool(res.get("ok", false)):
		_last_action_msg = str(res.get("reason", "¡Mesa abierta!"))
		_exploring_neighbor_idx = -1
		current_phase = Phase.LIVE_SHOW
		var validated_uids: Array[String] = []
		var raw_s: Variant = career.active_convention.get("showcase_uids", uids)
		if raw_s is Array:
			for u_v: Variant in (raw_s as Array):
				validated_uids.append(str(u_v))
		convention_started.emit(validated_uids)
		refresh_view()
	else:
		_setup_feedback_label.text = str(res.get("reason", "No se pudo abrir mesa."))
		_setup_feedback_label.add_theme_color_override("font_color", UiPalette.BRICK)


func set_neighbor_booth_index(idx: int) -> void:
	_exploring_neighbor_idx = idx
	neighbor_booth_focus_requested.emit(idx)
	refresh_view()


func _on_toggle_aisle_pressed() -> void:
	if _exploring_neighbor_idx >= 0:
		set_neighbor_booth_index(-1)
	else:
		set_neighbor_booth_index(0)


func _rebuild_neighbor_explorer(career: CareerManager) -> void:
	showcase_target_highlighted.emit("")
	var booths: Array[Dictionary] = career.get_neighbor_booths()
	if booths.is_empty():
		_live_visitor_label.text = "Pasillo de Expositores"
		_live_speech_label.text = "No hay stands vecinos abiertos en esta sesión."
		_live_status_label.text = ""
		_add_live_btn("← Volver a Mi Mesa", func() -> void: set_neighbor_booth_index(-1))
		return

	var clamped_idx: int = clampi(_exploring_neighbor_idx, 0, booths.size() - 1)
	_exploring_neighbor_idx = clamped_idx
	var booth: Dictionary = booths[clamped_idx]
	_live_visitor_label.text = "PASILLO EXPO — %s  (%s)" % [
		str(booth.get("vendor_name", "Stand Vecino")),
		str(booth.get("specialty", "")),
	]
	_live_patience_bar.value = 100.0

	var raw_items: Variant = booth.get("items", [])
	var items_arr: Array = raw_items if raw_items is Array else []
	var summary_lines: Array[String] = []
	for it_v: Variant in items_arr:
		if not (it_v is Dictionary):
			continue
		var it: Dictionary = it_v
		var sold_tag: String = " [VENDIDO]" if bool(it.get("sold", false)) else (" [REGATEADO]" if bool(it.get("haggled", false)) else "")
		summary_lines.append("• [%s] %s — $%.2f%s" % [
			str(it.get("badge", "EXPO")),
			str(it.get("title", "Artículo")),
			float(it.get("asking_price_usd", 0.0)),
			sold_tag,
		])
	_live_speech_label.text = "\n".join(summary_lines)
	_live_status_label.text = _last_action_msg if not _last_action_msg.is_empty() else "Inspecciona en 360° (+ Luz UV [U]) antes de comprar, regatea -10% o cambia de stand vecino."

	# Botones de navegación entre los 3 stands vecinos + acciones por artículo disponible
	for b_i: int in range(booths.size()):
		var b_lbl: String = "Stand %d" % (b_i + 1)
		if b_i == clamped_idx:
			b_lbl = "★ " + b_lbl
		var btn_nav: Button = Button.new()
		btn_nav.text = b_lbl
		btn_nav.custom_minimum_size = Vector2(92.0, 36.0)
		btn_nav.pressed.connect(set_neighbor_booth_index.bind(b_i))
		_live_actions_hbox.add_child(btn_nav)

	for it_v: Variant in items_arr:
		if not (it_v is Dictionary):
			continue
		var it: Dictionary = it_v
		if bool(it.get("sold", false)):
			continue
		var item_id: String = str(it.get("item_id", ""))
		var ask_p: float = float(it.get("asking_price_usd", 0.0))
		var badge: String = str(it.get("badge", "Ítem"))
		var raw_cd: Variant = it.get("card_dict", {})
		if raw_cd is Dictionary and not (raw_cd as Dictionary).is_empty():
			var cd_copy: Dictionary = (raw_cd as Dictionary).duplicate(true)
			var btn_in: Button = Button.new()
			btn_in.text = "360° %s" % badge
			btn_in.custom_minimum_size = Vector2(115.0, 36.0)
			btn_in.pressed.connect(func() -> void:
				inspect_convention_card_requested.emit(cd_copy, str(it.get("title", badge)), ask_p)
			)
			_live_actions_hbox.add_child(btn_in)

		if not bool(it.get("haggled", false)):
			var btn_h: Button = Button.new()
			btn_h.text = "-10%% %s" % badge
			btn_h.custom_minimum_size = Vector2(105.0, 36.0)
			btn_h.pressed.connect(_on_neighbor_buy_pressed.bind(clamped_idx, item_id, true))
			_live_actions_hbox.add_child(btn_h)

		var btn_b: Button = Button.new()
		btn_b.text = "Comprar %s ($%.2f)" % [badge, ask_p]
		btn_b.custom_minimum_size = Vector2(165.0, 36.0)
		btn_b.pressed.connect(_on_neighbor_buy_pressed.bind(clamped_idx, item_id, false))
		_live_actions_hbox.add_child(btn_b)


func _on_neighbor_buy_pressed(booth_idx: int, item_id: String, is_haggle: bool) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.buy_from_neighbor_booth(booth_idx, item_id, is_haggle)
	_last_action_msg = str(res.get("reason", ""))
	if bool(res.get("bought", false)):
		neighbor_booth_focus_requested.emit(booth_idx)
	refresh_view()


func _handle_haggle(action: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.resolve_convention_haggle(action)
	_last_action_msg = str(res.get("message", ""))
	if bool(res.get("sold", false)):
		var rem: String = str(res.get("removed_uid", ""))
		if not rem.is_empty():
			convention_card_removed.emit(rem)
	elif DisplayServer.get_name() != "headless":
		var audio: Node = get_node_or_null("/root/DeskAudio")
		if audio != null and audio.has_method("play_ui_tick"):
			audio.call("play_ui_tick")
	refresh_view()


func _handle_walkup(action: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.resolve_convention_walkup(action)
	_last_action_msg = str(res.get("message", ""))
	refresh_view()


func _handle_trade(accept: bool) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.resolve_convention_trade(accept)
	_last_action_msg = str(res.get("message", ""))
	if bool(res.get("traded", false)):
		var rem: String = str(res.get("removed_uid", ""))
		if not rem.is_empty():
			convention_card_removed.emit(rem)
	refresh_view()


func _on_next_visitor_pressed() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	_last_action_msg = ""
	var next_e: Dictionary = career.next_convention_encounter()
	if next_e.is_empty():
		_on_finish_show_pressed()
		return
	refresh_view()


func _on_finish_show_pressed() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	_exploring_neighbor_idx = -1
	_last_summary = career.finish_convention(false)
	current_phase = Phase.SUMMARY
	refresh_view()


func _on_summary_return_pressed() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null:
		career.advance_day()
	current_phase = Phase.SETUP
	_selected_uids.clear()
	convention_ended.emit()
	close_requested.emit()


func _clear_children(container: Node) -> void:
	if container == null:
		return
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for i: int in range(container.get_child_count() - 1, -1, -1):
		var ch: Node = container.get_child(i)
		container.remove_child(ch)
		if is_headless:
			ch.free()
		else:
			ch.queue_free()
