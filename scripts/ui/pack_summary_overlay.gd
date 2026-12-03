class_name PackSummaryOverlay
extends Control
## Resumen tras abrir un sobre: valor total como protagonista, balance frente al costo, las 5 cartas
## reveladas (clic para inspeccionar) y acciones rápidas (otro sobre, enfundar hits, vender repetidas).

signal close_requested()
signal open_next_pack_requested()
signal cycle_set_requested()
signal inspect_pulled_card_requested(card_uid: String)
signal auto_sleeve_hits_requested()
signal sell_pack_dupes_requested(pack_uids: Array[String])

var _last_summary: Dictionary = {}
var _pack_uids: Array[String] = []
var _card_snapshots: Dictionary = {}

var _title_label: Label = null
var _roi_label: Label = null
var _net_label: Label = null
var _meta_label: Label = null
var _cards_hbox: HBoxContainer = null
var _btn_next_pack: HudKeyButton = null
var _btn_cycle_set: HudKeyButton = null
var _btn_sleeve_hits: HudKeyButton = null
var _btn_sell_dupes: HudKeyButton = null
var _btn_close: HudKeyButton = null


func _ready() -> void:
	name = "PackSummaryOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var hud: DeskHUD = get_parent() as DeskHUD
	if hud != null and hud.get_phone() != null and hud.get_phone().is_open:
		return
	if event.is_action_pressed("station_exit"):
		close_summary()
		get_viewport().set_input_as_handled()
		return
	# B/M/N/O abrirían Álbum, Mercado, Envíos o Ajustes por debajo de este resumen opaco: se absorben aquí.
	var opens_hidden_modal: bool = (
		event.is_action_pressed("toggle_binder")
		or event.is_action_pressed("toggle_market")
		or event.is_action_pressed("toggle_shipping")
		or event.is_action_pressed("toggle_settings")
	)
	if opens_hidden_modal:
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("open_pack"):
		if _btn_next_pack == null or not _btn_next_pack.disabled:
			_on_next_pack_pressed()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_X:
				if _btn_sell_dupes != null and not _btn_sell_dupes.disabled:
					_on_sell_dupes_pressed()
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_V:
				if _btn_sleeve_hits != null and not _btn_sleeve_hits.disabled:
					_on_sleeve_hits_pressed()
				get_viewport().set_input_as_handled()
			elif ke.keycode >= KEY_1 and ke.keycode <= KEY_5:
				var idx_k: int = int(ke.keycode) - int(KEY_1)
				if idx_k >= 0 and idx_k < _pack_uids.size():
					var target_uid: String = _pack_uids[idx_k]
					var career_k: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
					if career_k != null and career_k.inventory != null and career_k.inventory.has_uid(target_uid):
						close_summary()
						inspect_pulled_card_requested.emit(target_uid)
				get_viewport().set_input_as_handled()


func open_summary(summary: Dictionary) -> void:
	_last_summary = summary.duplicate(true)
	_pack_uids.clear()
	_card_snapshots.clear()
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var raw_cards: Variant = _last_summary.get("cards", [])
	if raw_cards is Array:
		for c_v: Variant in (raw_cards as Array):
			if c_v is Dictionary:
				var uid: String = str((c_v as Dictionary).get("uid", ""))
				if not uid.is_empty():
					_pack_uids.append(uid)
					if career != null and career.inventory != null:
						var snap_card: CardInstance = career.inventory.get_card(uid)
						if snap_card != null:
							_card_snapshots[uid] = snap_card
	visible = true
	refresh_view()


func close_summary() -> void:
	if not visible:
		return
	visible = false
	close_requested.emit()


func refresh_view() -> void:
	if _cards_hbox == null:
		return
	_clear_children(_cards_hbox)

	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var set_id: String = str(_last_summary.get("set_id", "set_01_origins"))
	var set_name: String = str(card_db.get_set_display_name(set_id)) if (card_db != null and card_db.has_method("get_set_display_name")) else set_id
	var streak: int = maxi(1, int(_last_summary.get("streak", 1)))
	var total_val: float = float(_last_summary.get("total_value_usd", 0.0))
	var pack_cost: float = float(_last_summary.get("pack_cost_usd", 4.50))
	var net_usd: float = float(_last_summary.get("net_usd", total_val - pack_cost))
	var new_cnt: int = int(_last_summary.get("new_dex_count", 0))

	if _title_label != null:
		_title_label.text = ("Sobre abierto · %s%s" % [set_name, "  ·  racha ×%d" % streak if streak > 1 else ""]).to_upper()
	if _roi_label != null:
		_roi_label.text = "$%.2f" % total_val
	if _net_label != null:
		var sign_txt: String = "+" if net_usd >= 0.0 else "−"
		_net_label.text = "%s$%.2f sobre el costo de $%.2f" % [sign_txt, absf(net_usd), pack_cost]
		_net_label.add_theme_color_override("font_color", UiPalette.MINT if net_usd >= 0.0 else UiPalette.BRICK)
	if _meta_label != null:
		_meta_label.text = (
			"%d nueva(s) para tu Set Dex" % new_cnt if new_cnt > 0 else "Nada nuevo para el Set Dex"
		) + "  ·  Clic en una carta para inspeccionarla"
		_meta_label.add_theme_color_override("font_color", UiPalette.LAMP if new_cnt > 0 else UiPalette.PAPER_MUTED)

	var raw_cards: Variant = _last_summary.get("cards", [])
	if raw_cards is Array:
		var arr: Array = raw_cards
		for item_v: Variant in arr:
			if not (item_v is Dictionary):
				continue
			_cards_hbox.add_child(_build_card_tile(item_v as Dictionary, career, card_db))

	if career != null and career.profile != null:
		var active_sid: String = career.get_selected_pack_set_id()
		var packs_left: int = career.profile.get_packs_for_set(active_sid)
		var active_code: String = str(card_db.get_set_code(active_sid)) if (card_db != null and card_db.has_method("get_set_code")) else "GPR"
		var is_sb: bool = career.profile.sandbox_free_mode

		if _btn_next_pack != null:
			_btn_next_pack.set_badge("∞" if is_sb else "×%d" % packs_left)
			_btn_next_pack.disabled = (not is_sb) and (packs_left <= 0)
		if _btn_cycle_set != null:
			_btn_cycle_set.set_label("Set %s" % active_code)

		var dupes_prev: Dictionary = career.preview_duplicate_bulk(12.0, _pack_uids)
		var dupes_cnt: int = int(dupes_prev.get("count", 0))
		var dupes_pay: float = float(dupes_prev.get("payout_usd", 0.0))
		if _btn_sell_dupes != null:
			_btn_sell_dupes.set_label("Vender repetidas" if dupes_cnt > 0 else "Sin repetidas")
			_btn_sell_dupes.set_badge("+$%.2f" % dupes_pay if dupes_cnt > 0 else "", UiPalette.MINT if dupes_cnt > 0 else Color(0, 0, 0, 0))
			_btn_sell_dupes.disabled = dupes_cnt <= 0

		var raw_hits_cnt: int = 0
		var total_hits_cnt: int = 0
		for u_id: String in _pack_uids:
			var e: InventoryEntry = career.inventory.get_entry(u_id)
			if e != null and e.card != null and not e.card.is_graded:
				if career.estimate_entry_value(e) >= 4.0:
					total_hits_cnt += 1
					if e.card.protection == "raw":
						raw_hits_cnt += 1
		if _btn_sleeve_hits != null:
			if raw_hits_cnt > 0:
				_btn_sleeve_hits.set_label("Enfundar hits $4+")
			elif total_hits_cnt > 0:
				_btn_sleeve_hits.set_label("Hits enfundados")
			else:
				_btn_sleeve_hits.set_label("Sin hits $4+")
			_btn_sleeve_hits.set_badge("×%d" % raw_hits_cnt if raw_hits_cnt > 0 else "")
			_btn_sleeve_hits.disabled = raw_hits_cnt <= 0


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(UiPalette.INK, 0.72)
	add_child(backdrop)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)

	var panel: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = UiPalette.PANEL
	st.border_color = UiPalette.LINE
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	st.shadow_size = 18
	st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", st)
	margin.add_child(panel)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	panel.add_child(root_vb)

	# Cabecera: rótulo del sobre, valor total grande (protagonista) y balance frente al costo.
	var head: VBoxContainer = VBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	root_vb.add_child(head)

	_title_label = HudStyle.make_caption("Sobre abierto")
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_title_label)

	_roi_label = HudStyle.make_display("$0.00", 44, UiPalette.PAPER)
	_roi_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_roi_label)

	_net_label = HudStyle.make_label("", 16, UiPalette.MINT, true, UiPalette.font_semibold())
	_net_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_net_label)

	_meta_label = HudStyle.make_label("", 14, UiPalette.PAPER_MUTED, true)
	_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_meta_label)

	_cards_hbox = HBoxContainer.new()
	_cards_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_hbox.add_theme_constant_override("separation", 12)
	root_vb.add_child(_cards_hbox)

	var actions_hb: HFlowContainer = HFlowContainer.new()
	actions_hb.alignment = FlowContainer.ALIGNMENT_CENTER
	actions_hb.add_theme_constant_override("h_separation", 8)
	actions_hb.add_theme_constant_override("v_separation", 6)
	root_vb.add_child(actions_hb)

	_btn_next_pack = HudKeyButton.new("P", "Abrir otro", "primary")
	_btn_next_pack.pressed.connect(_on_next_pack_pressed)
	actions_hb.add_child(_btn_next_pack)

	_btn_cycle_set = HudKeyButton.new("", "Set GPR")
	_btn_cycle_set.pressed.connect(_on_cycle_set_pressed)
	actions_hb.add_child(_btn_cycle_set)

	_btn_sleeve_hits = HudKeyButton.new("V", "Enfundar hits $4+")
	_btn_sleeve_hits.pressed.connect(_on_sleeve_hits_pressed)
	actions_hb.add_child(_btn_sleeve_hits)

	_btn_sell_dupes = HudKeyButton.new("X", "Vender repetidas")
	_btn_sell_dupes.pressed.connect(_on_sell_dupes_pressed)
	actions_hb.add_child(_btn_sell_dupes)

	_btn_close = HudKeyButton.new("Esc", "Al tapete", "quiet")
	_btn_close.pressed.connect(close_summary)
	actions_hb.add_child(_btn_close)


func _build_card_tile(info: Dictionary, career: CareerManager, card_db: CardDatabaseManager) -> PanelContainer:
	var uid: String = str(info.get("uid", ""))
	var rarity: String = str(info.get("rarity", "common"))
	var finish: String = str(info.get("finish", "standard"))
	var is_new: bool = bool(info.get("is_new_dex", false))
	var copy_cnt: int = maxi(1, int(info.get("copy_count", 1)))
	var is_gem: bool = bool(info.get("is_gem_candidate", false))
	var val_usd: float = float(info.get("market_value_usd", 0.0))

	var entry: InventoryEntry = career.inventory.get_entry(uid) if (career != null and not uid.is_empty()) else null
	var still_owned: bool = (entry != null and entry.card != null)
	var prot: String = entry.card.protection if still_owned else str(info.get("protection", "raw"))

	var accent: Color = UiPalette.rarity_color(rarity)
	var tile: PanelContainer = PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if still_owned else Control.CURSOR_ARROW
	var tst: StyleBoxFlat = StyleBoxFlat.new()
	tst.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	tst.set_content_margin_all(4)
	tile.add_theme_stylebox_override("panel", tst)
	if still_owned:
		tile.gui_input.connect(func(ev: InputEvent) -> void:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				close_summary()
				inspect_pulled_card_requested.emit(uid)
		)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 8)
	tile.add_child(vb)

	# Sello superior: NUEVA (ámbar) / repetida (discreto) / vendida
	var stamp_row: HBoxContainer = HBoxContainer.new()
	stamp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(stamp_row)
	var stamp: PanelContainer = PanelContainer.new()
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sst: StyleBoxFlat = StyleBoxFlat.new()
	sst.set_corner_radius_all(3)
	sst.content_margin_left = 8.0
	sst.content_margin_right = 8.0
	sst.content_margin_top = 2.0
	sst.content_margin_bottom = 2.0
	var stamp_txt: String = ""
	var stamp_col: Color = UiPalette.PAPER_MUTED
	if not still_owned:
		stamp_txt = "VENDIDA"
		sst.bg_color = UiPalette.RAISED
	elif is_new:
		stamp_txt = "NUEVA EN DEX"
		sst.bg_color = UiPalette.LAMP
		stamp_col = UiPalette.INK
	else:
		stamp_txt = "REPETIDA ×%d" % copy_cnt
		sst.bg_color = UiPalette.RAISED
	stamp.add_theme_stylebox_override("panel", sst)
	stamp.add_child(HudStyle.make_label(stamp_txt, UiPalette.FS_CAPTION, stamp_col, true, UiPalette.font_caption()))
	stamp_row.add_child(stamp)

	var thumb: TextureRect = TextureRect.new()
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp_h: float = get_viewport_rect().size.y if is_inside_tree() else 720.0
	var thumb_h: float = clampf(vp_h * 0.27, 118.0, 204.0)
	var thumb_w: float = roundf(thumb_h * (146.0 / 204.0))
	thumb.custom_minimum_size = Vector2(thumb_w, thumb_h)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var def_id: String = entry.card.definition_id if still_owned else str(info.get("definition_id", ""))
	if card_db != null and not def_id.is_empty():
		var cdef: CardDefinition = card_db.get_card_def(def_id) as CardDefinition
		if cdef != null:
			var render_inst: CardInstance = null
			if still_owned:
				render_inst = entry.card
			else:
				var snap_v: Variant = _card_snapshots.get(uid, null)
				if snap_v is CardInstance:
					render_inst = snap_v as CardInstance
				else:
					render_inst = CardInstance.create_new(
						uid if not uid.is_empty() else ("sold_%s" % def_id),
						def_id,
						str(info.get("set_id", cdef.set_id)),
						finish,
						CardCondition.create_from_params(1, 0.50, 0.50, 0.0, 0.0, 0.0)
					)
			CardFaceRenderer.apply_front_to_texture_rect(self, cdef, render_inst, thumb)
	if not still_owned:
		thumb.modulate = Color(0.55, 0.55, 0.55, 0.65)
	vb.add_child(thumb)

	# Etiqueta crema estilo slab: rareza, nombre, acabado y valor.
	var ticket: PanelContainer = PanelContainer.new()
	ticket.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tk_st: StyleBoxFlat = HudStyle.make_ticket_style(accent if still_owned else UiPalette.LINE, 10, 8)
	if not still_owned:
		tk_st.bg_color = UiPalette.PAPER_MUTED
	ticket.add_theme_stylebox_override("panel", tk_st)
	vb.add_child(ticket)

	var tvb: VBoxContainer = VBoxContainer.new()
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_theme_constant_override("separation", 0)
	ticket.add_child(tvb)

	var head_txt: String = UiPalette.rarity_label(rarity)
	if prot == "sleeved":
		head_txt += " · funda"
	elif prot == "toploader":
		head_txt += " · toploader"
	tvb.add_child(HudStyle.make_label(head_txt.to_upper(), 11, Color(UiPalette.INK, 0.6), true, UiPalette.font_caption()))

	var name_lbl: Label = HudStyle.make_label(str(info.get("name", "Carta")), 17, UiPalette.INK, true, UiPalette.font_bold())
	name_lbl.clip_text = true
	tvb.add_child(name_lbl)

	var val_row: HBoxContainer = HBoxContainer.new()
	val_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(val_row)
	var fin_lbl: Label = HudStyle.make_label(finish.replace("_", " ").capitalize(), 13, Color(UiPalette.INK, 0.62), true)
	fin_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fin_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fin_lbl.clip_text = true
	val_row.add_child(fin_lbl)
	val_row.add_child(HudStyle.make_label("$%.2f" % val_usd, 20, UiPalette.INK, true, UiPalette.font_bold()))

	if is_gem and still_owned:
		var gem: Label = HudStyle.make_label(
			"Candidata a 10 · ~$%.0f" % float(info.get("projected_pca10_usd", val_usd * 5.0)),
			12, Color("#2F6B47"), true, UiPalette.font_semibold()
		)
		tvb.add_child(gem)
	return tile


func _on_next_pack_pressed() -> void:
	close_summary()
	open_next_pack_requested.emit()


func _on_cycle_set_pressed() -> void:
	cycle_set_requested.emit()
	refresh_view()


func _on_sleeve_hits_pressed() -> void:
	auto_sleeve_hits_requested.emit()
	refresh_view()


func _on_sell_dupes_pressed() -> void:
	sell_pack_dupes_requested.emit(_pack_uids.duplicate())
	refresh_view()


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
