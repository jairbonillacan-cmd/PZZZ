class_name PackSummaryOverlay
extends Control
## Resumen táctil post-apertura de sobre (estilo TCG Card Shop Simulator / Rip It!):
## muestra las 5 cartas reveladas, valor vs. costo (ROI), nuevas en Set Dex y acciones rápidas en 1 clic.

signal close_requested()
signal open_next_pack_requested()
signal cycle_set_requested()
signal inspect_pulled_card_requested(card_uid: String)
signal auto_sleeve_hits_requested()
signal sell_pack_dupes_requested(pack_uids: Array[String])

var _last_summary: Dictionary = {}
var _pack_uids: Array[String] = []

var _title_label: Label = null
var _roi_label: Label = null
var _meta_label: Label = null
var _cards_hbox: HBoxContainer = null
var _btn_next_pack: Button = null
var _btn_cycle_set: Button = null
var _btn_sleeve_hits: Button = null
var _btn_sell_dupes: Button = null
var _btn_close: Button = null


func _ready() -> void:
	name = "PackSummaryOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("station_exit"):
		close_summary()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("open_pack"):
		_on_next_pack_pressed()
		get_viewport().set_input_as_handled()
		return


func open_summary(summary: Dictionary) -> void:
	_last_summary = summary.duplicate(true)
	_pack_uids.clear()
	var raw_cards: Variant = _last_summary.get("cards", [])
	if raw_cards is Array:
		for c_v: Variant in (raw_cards as Array):
			if c_v is Dictionary:
				var uid: String = str((c_v as Dictionary).get("uid", ""))
				if not uid.is_empty():
					_pack_uids.append(uid)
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
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	var set_id: String = str(_last_summary.get("set_id", "set_01_origins"))
	var set_name: String = str(card_db.call("get_set_display_name", set_id)) if (card_db != null and card_db.has_method("get_set_display_name")) else set_id
	var streak: int = maxi(1, int(_last_summary.get("streak", 1)))
	var total_val: float = float(_last_summary.get("total_value_usd", 0.0))
	var pack_cost: float = float(_last_summary.get("pack_cost_usd", 4.50))
	var net_usd: float = float(_last_summary.get("net_usd", total_val - pack_cost))
	var new_cnt: int = int(_last_summary.get("new_dex_count", 0))

	if _title_label != null:
		_title_label.text = "RESUMEN DE APERTURA — %s   •   🔥 Racha x%d" % [set_name.to_upper(), streak]
	if _roi_label != null:
		var sign_txt: String = "+" if net_usd >= 0.0 else ""
		var verdict_txt: String = "¡GANANCIA!" if net_usd >= 0.0 else "BAJO COSTO"
		_roi_label.text = "VALOR DEL SOBRE: $%.2f   (Costo $%.2f → %s$%.2f %s)" % [
			total_val, pack_cost, sign_txt, net_usd, verdict_txt
		]
		_roi_label.add_theme_color_override("font_color", Color("#4ADE80") if net_usd >= 0.0 else Color("#FBBF24"))
	if _meta_label != null:
		var dex_txt: String = "★ +%d nueva(s) descubierta(s) en Set Dex" % new_cnt if new_cnt > 0 else "Todas las cartas de este sobre ya estaban en tu Set Dex"
		_meta_label.text = "%s  •  Haz clic en cualquier carta para inspeccionarla en 360°" % dex_txt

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
		var active_code: String = str(card_db.call("get_set_code", active_sid)) if (card_db != null and card_db.has_method("get_set_code")) else "GPR"
		var is_sb: bool = career.profile.sandbox_free_mode

		if _btn_next_pack != null:
			_btn_next_pack.text = "[Espacio / P] Abrir Otro Sobre (%s)" % ("∞ Sandbox" if is_sb else "%d disp." % packs_left)
			_btn_next_pack.disabled = (not is_sb) and (packs_left <= 0)
		if _btn_cycle_set != null:
			_btn_cycle_set.text = "Set: %s (%d)" % [active_code, packs_left]

		var dupes_prev: Dictionary = career.preview_duplicate_bulk(12.0, _pack_uids)
		var dupes_cnt: int = int(dupes_prev.get("count", 0))
		var dupes_pay: float = float(dupes_prev.get("payout_usd", 0.0))
		if _btn_sell_dupes != null:
			_btn_sell_dupes.text = "Vender Repes del Sobre (+$%.2f • %d)" % [dupes_pay, dupes_cnt] if dupes_cnt > 0 else "Sin Repes Vendibles"
			_btn_sell_dupes.disabled = dupes_cnt <= 0

		var raw_hits_cnt: int = 0
		for u_id: String in _pack_uids:
			var e: InventoryEntry = career.inventory.get_entry(u_id)
			if e != null and e.card != null and not e.card.is_graded and e.card.protection == "raw":
				if career.estimate_entry_value(e) >= 4.0:
					raw_hits_cnt += 1
		if _btn_sleeve_hits != null:
			_btn_sleeve_hits.text = "Enfundar Hits ≥$4 (%d)" % raw_hits_cnt if raw_hits_cnt > 0 else "Hits Enfundados ✓"
			_btn_sleeve_hits.disabled = raw_hits_cnt <= 0


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.04, 0.08, 0.72)
	add_child(backdrop)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 96)
	margin.add_theme_constant_override("margin_top", 84)
	margin.add_theme_constant_override("margin_right", 96)
	margin.add_theme_constant_override("margin_bottom", 84)
	add_child(margin)

	var panel: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.08, 0.14, 0.96)
	st.border_color = Color("#E5B84B")
	st.set_border_width_all(2)
	st.set_corner_radius_all(14)
	st.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", st)
	margin.add_child(panel)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	panel.add_child(root_vb)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 20)
	_title_label.add_theme_color_override("font_color", Color("#FDE047"))
	root_vb.add_child(_title_label)

	_roi_label = Label.new()
	_roi_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roi_label.add_theme_font_size_override("font_size", 18)
	root_vb.add_child(_roi_label)

	_meta_label = Label.new()
	_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meta_label.add_theme_font_size_override("font_size", 12)
	_meta_label.add_theme_color_override("font_color", Color("#93C5FD"))
	root_vb.add_child(_meta_label)

	root_vb.add_child(HSeparator.new())

	_cards_hbox = HBoxContainer.new()
	_cards_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_hbox.add_theme_constant_override("separation", 12)
	root_vb.add_child(_cards_hbox)

	root_vb.add_child(HSeparator.new())

	var actions_hb: HBoxContainer = HBoxContainer.new()
	actions_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	actions_hb.add_theme_constant_override("separation", 10)
	root_vb.add_child(actions_hb)

	_btn_next_pack = Button.new()
	_btn_next_pack.text = "[Espacio / P] Abrir Otro Sobre"
	_btn_next_pack.custom_minimum_size = Vector2(240.0, 42.0)
	_btn_next_pack.pressed.connect(_on_next_pack_pressed)
	actions_hb.add_child(_btn_next_pack)

	_btn_cycle_set = Button.new()
	_btn_cycle_set.text = "Set: GPR"
	_btn_cycle_set.custom_minimum_size = Vector2(120.0, 42.0)
	_btn_cycle_set.pressed.connect(_on_cycle_set_pressed)
	actions_hb.add_child(_btn_cycle_set)

	_btn_sleeve_hits = Button.new()
	_btn_sleeve_hits.text = "Enfundar Hits ≥$4"
	_btn_sleeve_hits.custom_minimum_size = Vector2(180.0, 42.0)
	_btn_sleeve_hits.pressed.connect(_on_sleeve_hits_pressed)
	actions_hb.add_child(_btn_sleeve_hits)

	_btn_sell_dupes = Button.new()
	_btn_sell_dupes.text = "Vender Repes del Sobre"
	_btn_sell_dupes.custom_minimum_size = Vector2(230.0, 42.0)
	_btn_sell_dupes.pressed.connect(_on_sell_dupes_pressed)
	actions_hb.add_child(_btn_sell_dupes)

	_btn_close = Button.new()
	_btn_close.text = "[Esc] Ir al Tapete"
	_btn_close.custom_minimum_size = Vector2(150.0, 42.0)
	_btn_close.pressed.connect(close_summary)
	actions_hb.add_child(_btn_close)


func _build_card_tile(info: Dictionary, career: CareerManager, card_db: Node) -> PanelContainer:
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

	var tile: PanelContainer = PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tst: StyleBoxFlat = StyleBoxFlat.new()
	tst.bg_color = Color("#131E33") if still_owned else Color("#111827")
	tst.border_color = _rarity_accent_color(rarity, finish) if still_owned else Color("#334155")
	tst.set_border_width_all(2)
	tst.set_corner_radius_all(10)
	tst.set_content_margin_all(10)
	tile.add_theme_stylebox_override("panel", tst)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	tile.add_child(vb)

	var badge_lbl: Label = Label.new()
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.add_theme_font_size_override("font_size", 12)
	if not still_owned:
		badge_lbl.text = "VENDIDA ✓"
		badge_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	elif is_new:
		badge_lbl.text = "★ ¡NUEVA EN DEX!"
		badge_lbl.add_theme_color_override("font_color", Color("#FDE047"))
	else:
		badge_lbl.text = "REPETIDA (x%d)" % copy_cnt
		badge_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	vb.add_child(badge_lbl)

	var thumb: TextureRect = TextureRect.new()
	thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumb.custom_minimum_size = Vector2(140.0, 196.0)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if still_owned and card_db != null:
		var cdef: CardDefinition = card_db.call("get_card_def", entry.card.definition_id) as CardDefinition
		if cdef != null:
			CardFaceRenderer.apply_front_to_texture_rect(self, cdef, entry.card, thumb)
	elif not still_owned:
		thumb.modulate = Color(0.55, 0.55, 0.55, 0.65)
	vb.add_child(thumb)

	var name_lbl: Label = Label.new()
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.text = str(info.get("name", "Carta"))
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	vb.add_child(name_lbl)

	var fin_lbl: Label = Label.new()
	fin_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fin_lbl.clip_text = true
	var fin_tag: String = finish.to_upper().replace("_", " ")
	var prot_tag: String = " • SLEEVE ✓" if prot == "sleeved" else (" • TOPLOADER" if prot == "toploader" else "")
	fin_lbl.text = "%s%s" % [fin_tag, prot_tag]
	fin_lbl.add_theme_font_size_override("font_size", 11)
	fin_lbl.add_theme_color_override("font_color", _rarity_accent_color(rarity, finish))
	vb.add_child(fin_lbl)

	var cond_lbl: Label = Label.new()
	cond_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cond_lbl.add_theme_font_size_override("font_size", 11)
	if is_gem and still_owned:
		cond_lbl.text = "✦ Candidata PCA 10 (~$%.0f)" % float(info.get("projected_pca10_usd", val_usd * 5.0))
		cond_lbl.add_theme_color_override("font_color", Color("#34D399"))
	else:
		cond_lbl.text = "Pack Fresh • #%s" % str(info.get("collector_number", ""))
		cond_lbl.add_theme_color_override("font_color", Color("#94A3B8"))
	vb.add_child(cond_lbl)

	var val_lbl: Label = Label.new()
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.text = "$%.2f" % val_usd
	val_lbl.add_theme_font_size_override("font_size", 17)
	val_lbl.add_theme_color_override("font_color", Color("#4ADE80") if still_owned else Color("#64748B"))
	vb.add_child(val_lbl)

	var btn_insp: Button = Button.new()
	btn_insp.text = "Inspeccionar 360°" if still_owned else "Vendida"
	btn_insp.disabled = not still_owned
	btn_insp.custom_minimum_size = Vector2(0.0, 30.0)
	btn_insp.pressed.connect(func() -> void:
		close_summary()
		inspect_pulled_card_requested.emit(uid)
	)
	vb.add_child(btn_insp)

	return tile


func _rarity_accent_color(rarity: String, finish: String) -> Color:
	if rarity == "secret_rare" or finish == "gold_etched":
		return Color("#FDE047")
	if rarity == "illustration_rare" or finish == "cosmos_holo":
		return Color("#38BDF8")
	if rarity == "ultra_rare" or rarity == "holo_rare" or finish == "full_art_holo":
		return Color("#C084FC")
	if finish == "reverse_holo":
		return Color("#2DD4BF")
	return Color("#64748B")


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
