class_name ShippingStationModal
extends Control
## Modal de Mostrador de Envíos ([N] o [E] en Mostrador): envío en lotes a PCA/VGS/CGA/LGA y unboxing de paquetes de Slabs.

signal close_requested()
signal pull_to_mat_requested(card_uid: String)
signal pull_to_shelf_requested(card_uid: String)
signal advance_day_requested()
signal playmat_cards_mutated()

var _active_tab: String = "submit"
var _selected_company: String = "PCA"
var _selected_uids: Dictionary = {}
var _last_unbox_reports: Array[Dictionary] = []
var _last_unbox_incidents: Array[String] = []
var _last_unbox_order_id: String = ""

var _header_stats_label: Label = null
var _feedback_label: Label = null
var _btn_tab_submit: Button = null
var _btn_tab_orders: Button = null
var _btn_next_day: Button = null

var _submit_pane: VBoxContainer = null
var _company_buttons: Dictionary = {}
var _company_info_label: Label = null
var _eligible_list_vbox: VBoxContainer = null
var _quote_label: Label = null
var _btn_protect_selected: Button = null
var _btn_submit_batch: Button = null

var _orders_pane: HBoxContainer = null
var _orders_list_vbox: VBoxContainer = null
var _unbox_title_label: Label = null
var _unbox_results_vbox: VBoxContainer = null


func _ready() -> void:
	name = "ShippingStationModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_modal(preferred_tab: String = "") -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if not preferred_tab.is_empty():
		_active_tab = preferred_tab
	elif career != null and career.get_ready_grading_orders_count() > 0:
		_active_tab = "orders"
	else:
		_active_tab = "submit"
	visible = true
	refresh_view()


func close_modal() -> void:
	visible = false


func reset_state() -> void:
	_selected_uids.clear()
	_last_unbox_reports.clear()
	_last_unbox_incidents.clear()
	_last_unbox_order_id = ""
	_active_tab = "submit"
	visible = false


func set_active_tab(tab_id: String) -> void:
	_active_tab = tab_id
	_play_ui_tick()
	refresh_view()


func preselect_card(uid: String) -> void:
	if uid.is_empty():
		return
	_selected_uids[uid] = true
	_active_tab = "submit"
	refresh_view()


func select_eligible_hits_only() -> int:
	return _bulk_select_by_mode("hits")


func select_eligible_protected_only() -> int:
	return _bulk_select_by_mode("toploader")


func clear_selection() -> void:
	_selected_uids.clear()
	refresh_view()


func refresh_view() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null or career.profile == null:
		return

	var ready_cnt: int = career.get_ready_grading_orders_count()
	var transit_cnt: int = career.get_in_transit_grading_orders_count()

	if _header_stats_label != null:
		_header_stats_label.text = "Día %d (%s)  •  Efectivo: $%.2f  •  Sleeves: %d  |  Toploaders: %d  •  En Tránsito: %d  |  Listos: %d" % [
			career.profile.current_day,
			career.profile.get_weekday_name(),
			career.profile.cash_usd,
			career.profile.penny_sleeves,
			career.profile.toploaders,
			transit_cnt,
			ready_cnt,
		]

	if _btn_tab_submit != null:
		_btn_tab_submit.set_pressed_no_signal(_active_tab == "submit")
	if _btn_tab_orders != null:
		_btn_tab_orders.set_pressed_no_signal(_active_tab == "orders")
		_btn_tab_orders.text = "Órdenes y Unboxing (%d listos)" % ready_cnt if ready_cnt > 0 else "Órdenes y Unboxing (%d en tránsito)" % transit_cnt

	if _submit_pane != null:
		_submit_pane.visible = (_active_tab == "submit")
	if _orders_pane != null:
		_orders_pane.visible = (_active_tab == "orders")

	if _active_tab == "submit":
		_rebuild_submit_tab(career)
	else:
		_rebuild_orders_tab(career)


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(UiPalette.INK, 0.80)
	add_child(backdrop)

	var margin_outer: MarginContainer = MarginContainer.new()
	margin_outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin_outer.add_theme_constant_override("margin_left", 42)
	margin_outer.add_theme_constant_override("margin_top", 30)
	margin_outer.add_theme_constant_override("margin_right", 42)
	margin_outer.add_theme_constant_override("margin_bottom", 30)
	add_child(margin_outer)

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
	margin_outer.add_child(panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	panel.add_child(root_vbox)

	# Header
	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header_row)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title_box)

	var title: Label = Label.new()
	title.text = "MOSTRADOR DE ENVÍOS Y GRADEO EN LOTE"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UiPalette.PAPER)
	title.add_theme_font_override("font", UiPalette.font_bold())
	title_box.add_child(title)

	_header_stats_label = Label.new()
	_header_stats_label.add_theme_font_size_override("font_size", 13)
	_header_stats_label.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
	title_box.add_child(_header_stats_label)

	_btn_next_day = Button.new()
	_btn_next_day.text = "Avanzar Día →"
	_btn_next_day.custom_minimum_size = Vector2(140.0, 36.0)
	_btn_next_day.pressed.connect(_on_advance_day_pressed)
	header_row.add_child(_btn_next_day)

	var btn_close: Button = Button.new()
	btn_close.text = "[Esc] Cerrar"
	btn_close.custom_minimum_size = Vector2(110.0, 36.0)
	btn_close.pressed.connect(func() -> void: close_requested.emit())
	header_row.add_child(btn_close)

	# Tabs + feedback
	var tabs_row: HBoxContainer = HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 10)
	root_vbox.add_child(tabs_row)

	_btn_tab_submit = Button.new()
	_btn_tab_submit.text = "1. Enviar Lote a Gradear"
	_btn_tab_submit.toggle_mode = true
	_btn_tab_submit.custom_minimum_size = Vector2(210.0, 34.0)
	_btn_tab_submit.pressed.connect(func() -> void: set_active_tab("submit"))
	tabs_row.add_child(_btn_tab_submit)

	_btn_tab_orders = Button.new()
	_btn_tab_orders.text = "2. Órdenes y Unboxing"
	_btn_tab_orders.toggle_mode = true
	_btn_tab_orders.custom_minimum_size = Vector2(230.0, 34.0)
	_btn_tab_orders.pressed.connect(func() -> void: set_active_tab("orders"))
	tabs_row.add_child(_btn_tab_orders)

	_feedback_label = Label.new()
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_feedback_label.add_theme_font_size_override("font_size", 13)
	_feedback_label.add_theme_color_override("font_color", UiPalette.MINT)
	_feedback_label.text = "Consejo: envíos de 5+ cartas reciben -15% de descuento. Protege con Toploader para evitar daño en correo."
	tabs_row.add_child(_feedback_label)

	root_vbox.add_child(HSeparator.new())

	# TAB 1: Submit Batch
	_submit_pane = VBoxContainer.new()
	_submit_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_submit_pane.add_theme_constant_override("separation", 10)
	root_vbox.add_child(_submit_pane)

	var co_row: HBoxContainer = HBoxContainer.new()
	co_row.add_theme_constant_override("separation", 8)
	_submit_pane.add_child(co_row)

	var co_lbl: Label = Label.new()
	co_lbl.text = "Certificadora:"
	co_row.add_child(co_lbl)

	var company_specs: Array[Dictionary] = [
		{"code": "PCA", "label": "PCA — $15 • 5 días"},
		{"code": "VGS", "label": "VGS — $28 • 8 días"},
		{"code": "CGA", "label": "CGA — $10 • 3 días"},
		{"code": "LGA", "label": "LGA — $20 • 4 días"},
	]
	var card_db_init: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	for sp: Dictionary in company_specs:
		var code: String = str(sp["code"])
		var btn: Button = Button.new()
		if card_db_init != null and card_db_init.has_method("get_grading_config"):
			var c_cfg: Dictionary = card_db_init.get_grading_config(code)
			btn.text = "%s — $%d • %d días" % [
				code,
				roundi(float(c_cfg.get("submission_fee_usd", 15.0))),
				int(c_cfg.get("turnaround_days", 5)),
			]
		else:
			btn.text = str(sp["label"])
		btn.toggle_mode = true
		btn.pressed.connect(_on_company_selected.bind(code))
		co_row.add_child(btn)
		_company_buttons[code] = btn

	_company_info_label = Label.new()
	_company_info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_company_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_company_info_label.add_theme_color_override("font_color", UiPalette.SKY)
	_company_info_label.add_theme_font_size_override("font_size", 14)
	co_row.add_child(_company_info_label)

	var bulk_row: HBoxContainer = HBoxContainer.new()
	bulk_row.add_theme_constant_override("separation", 8)
	_submit_pane.add_child(bulk_row)

	var lbl_bulk: Label = Label.new()
	lbl_bulk.text = "Selección rápida (omite ★ Favoritas):"
	lbl_bulk.add_theme_font_size_override("font_size", 14)
	lbl_bulk.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
	bulk_row.add_child(lbl_bulk)

	var btn_sel_hits: Button = Button.new()
	btn_sel_hits.text = "Seleccionar Hits (Raras+)"
	btn_sel_hits.pressed.connect(func() -> void:
		var n: int = select_eligible_hits_only()
		_set_feedback("Seleccionadas %d cartas Holo/Raras+ (omitiendo Favoritas ★)." % n, UiPalette.SKY)
	)
	bulk_row.add_child(btn_sel_hits)

	var btn_sel_top: Button = Button.new()
	btn_sel_top.text = "Solo con Toploader"
	btn_sel_top.pressed.connect(func() -> void:
		var n: int = select_eligible_protected_only()
		_set_feedback("Seleccionadas %d cartas protegidas con Toploader." % n, UiPalette.MINT)
	)
	bulk_row.add_child(btn_sel_top)

	var btn_sel_clr: Button = Button.new()
	btn_sel_clr.text = "Limpiar Selección"
	btn_sel_clr.pressed.connect(func() -> void:
		clear_selection()
		_set_feedback("Selección limpiada.", UiPalette.PAPER_DIM)
	)
	bulk_row.add_child(btn_sel_clr)

	var scroll_elig: ScrollContainer = ScrollContainer.new()
	scroll_elig.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_elig.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_submit_pane.add_child(scroll_elig)

	_eligible_list_vbox = VBoxContainer.new()
	_eligible_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_eligible_list_vbox.add_theme_constant_override("separation", 6)
	scroll_elig.add_child(_eligible_list_vbox)

	var footer_panel: PanelContainer = PanelContainer.new()
	var fst: StyleBoxFlat = StyleBoxFlat.new()
	fst.bg_color = UiPalette.RAISED
	fst.set_corner_radius_all(8)
	fst.set_content_margin_all(12)
	footer_panel.add_theme_stylebox_override("panel", fst)
	_submit_pane.add_child(footer_panel)

	var footer_row: HBoxContainer = HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 12)
	footer_panel.add_child(footer_row)

	_quote_label = Label.new()
	_quote_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quote_label.add_theme_font_size_override("font_size", 14)
	_quote_label.add_theme_color_override("font_color", UiPalette.PAPER)
	footer_row.add_child(_quote_label)

	_btn_protect_selected = Button.new()
	_btn_protect_selected.text = "Proteger Seleccionadas (Toploader)"
	_btn_protect_selected.custom_minimum_size = Vector2(245.0, 38.0)
	_btn_protect_selected.pressed.connect(_on_protect_selected_pressed)
	footer_row.add_child(_btn_protect_selected)

	_btn_submit_batch = Button.new()
	_btn_submit_batch.text = "Empacar y Enviar Lote"
	_btn_submit_batch.custom_minimum_size = Vector2(205.0, 38.0)
	_btn_submit_batch.pressed.connect(_on_submit_batch_pressed)
	footer_row.add_child(_btn_submit_batch)

	# TAB 2: Orders & Unboxing
	_orders_pane = HBoxContainer.new()
	_orders_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_orders_pane.add_theme_constant_override("separation", 14)
	_orders_pane.visible = false
	root_vbox.add_child(_orders_pane)

	var left_orders_col: VBoxContainer = VBoxContainer.new()
	left_orders_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_orders_col.size_flags_stretch_ratio = 1.05
	left_orders_col.add_theme_constant_override("separation", 8)
	_orders_pane.add_child(left_orders_col)

	var lbl_ord_title: Label = Label.new()
	lbl_ord_title.text = "Paquetes Enviados y Recibidos"
	lbl_ord_title.add_theme_font_size_override("font_size", 15)
	lbl_ord_title.add_theme_color_override("font_color", UiPalette.LAMP)
	left_orders_col.add_child(lbl_ord_title)

	var scroll_orders: ScrollContainer = ScrollContainer.new()
	scroll_orders.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_orders.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_orders_col.add_child(scroll_orders)

	_orders_list_vbox = VBoxContainer.new()
	_orders_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_orders_list_vbox.add_theme_constant_override("separation", 8)
	scroll_orders.add_child(_orders_list_vbox)

	var right_unbox_panel: PanelContainer = PanelContainer.new()
	right_unbox_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_unbox_panel.size_flags_stretch_ratio = 1.15
	var ust: StyleBoxFlat = StyleBoxFlat.new()
	ust.bg_color = UiPalette.RAISED
	ust.border_color = UiPalette.LINE
	ust.set_border_width_all(1)
	ust.set_corner_radius_all(8)
	ust.set_content_margin_all(12)
	right_unbox_panel.add_theme_stylebox_override("panel", ust)
	_orders_pane.add_child(right_unbox_panel)

	var right_vbox: VBoxContainer = VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 8)
	right_unbox_panel.add_child(right_vbox)

	_unbox_title_label = Label.new()
	_unbox_title_label.text = "Revelación de Slabs (Unboxing)"
	_unbox_title_label.add_theme_font_size_override("font_size", 15)
	_unbox_title_label.add_theme_color_override("font_color", UiPalette.LAMP)
	right_vbox.add_child(_unbox_title_label)

	var scroll_unbox: ScrollContainer = ScrollContainer.new()
	scroll_unbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_unbox.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_vbox.add_child(scroll_unbox)

	_unbox_results_vbox = VBoxContainer.new()
	_unbox_results_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unbox_results_vbox.add_theme_constant_override("separation", 8)
	scroll_unbox.add_child(_unbox_results_vbox)


func _rebuild_submit_tab(career: CareerManager) -> void:
	for code_k: Variant in _company_buttons.keys():
		var c_str: String = str(code_k)
		var btn_v: Variant = _company_buttons[code_k]
		if btn_v is Button:
			(btn_v as Button).set_pressed_no_signal(c_str == _selected_company)

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var comp_cfg: Dictionary = card_db.get_grading_config(_selected_company) if card_db != null else {}
	var econ_cfg: Dictionary = card_db.get_economy_config() if (card_db != null and card_db.has_method("get_economy_config")) else {}

	if _company_info_label != null:
		_company_info_label.text = str(comp_cfg.get("tagline", "Certificación oficial"))

	_clear_children(_eligible_list_vbox)

	var raw_entries: Array[InventoryEntry] = career.query_collection({"tab": "raw", "sort_by": "value_desc"})
	var eligible: Array[InventoryEntry] = []
	for e: InventoryEntry in raw_entries:
		if e == null or e.card == null:
			continue
		if e.card.is_graded or e.card.protection == "slabbed":
			continue
		if e.location == InventoryEntry.LOC_IN_GRADING or e.location == InventoryEntry.LOC_LISTED_FOR_SALE:
			continue
		eligible.append(e)

	# Limpiar selecciones obsoletas
	var valid_set: Dictionary = {}
	for e: InventoryEntry in eligible:
		valid_set[e.get_uid()] = true
	var to_erase: Array[String] = []
	for k: Variant in _selected_uids.keys():
		if not valid_set.has(str(k)):
			to_erase.append(str(k))
	for k_e: String in to_erase:
		_selected_uids.erase(k_e)

	if eligible.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "No tienes cartas sin gradear disponibles. Abre sobres o compra cartas Raw en [M] Mercado."
		empty_lbl.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
		_eligible_list_vbox.add_child(empty_lbl)
	else:
		for e: InventoryEntry in eligible:
			var uid: String = e.get_uid()
			var card: CardInstance = e.card
			var cdef: CardDefinition = card_db.get_card_def(card.definition_id) as CardDefinition if card_db != null else null
			# Escanear para saber: solo se muestra el precio de Coleqtr si la variante ya está en tu portafolio.
			var app_px: float = career.get_known_app_price(card)

			var row_panel: PanelContainer = PanelContainer.new()
			var rst: StyleBoxFlat = StyleBoxFlat.new()
			rst.bg_color = UiPalette.RAISED if _selected_uids.has(uid) else UiPalette.RAISED
			rst.border_color = UiPalette.LAMP if _selected_uids.has(uid) else UiPalette.LINE
			rst.set_border_width_all(1)
			rst.set_corner_radius_all(6)
			rst.set_content_margin_all(8)
			row_panel.add_theme_stylebox_override("panel", rst)
			_eligible_list_vbox.add_child(row_panel)

			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row_panel.add_child(row)

			var chk: CheckBox = CheckBox.new()
			chk.button_pressed = _selected_uids.has(uid)
			chk.toggled.connect(_on_card_selection_toggled.bind(uid))
			row.add_child(chk)

			var name_lbl: Label = Label.new()
			name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var mp_kind: String = card.condition.detect_misprint_kind() if card.condition != null else ""
			var mp_tag: String = " [POSIBLE ERROR]" if not mp_kind.is_empty() else ""
			var fav_tag: String = "★ " if e.is_favorite else ""
			name_lbl.text = "%s%s #%s • %s%s" % [
				fav_tag,
				cdef.name if cdef != null else card.definition_id,
				cdef.collector_number if cdef != null else "",
				card.finish.to_upper().replace("_", " "),
				mp_tag,
			]
			name_lbl.add_theme_color_override("font_color", UiPalette.MINT if not mp_kind.is_empty() else UiPalette.PAPER)
			row.add_child(name_lbl)

			var prot_lbl: Label = Label.new()
			prot_lbl.custom_minimum_size = Vector2(185.0, 0.0)
			if card.protection == "toploader":
				prot_lbl.text = "✓ TOPLOADER (Seguro)"
				prot_lbl.add_theme_color_override("font_color", UiPalette.MINT)
			elif card.protection == "sleeved":
				prot_lbl.text = "⚠ SOLO SLEEVE (20% riesgo)"
				prot_lbl.add_theme_color_override("font_color", UiPalette.LAMP)
			else:
				prot_lbl.text = "⚠ SIN FUNDA (65% riesgo)"
				prot_lbl.add_theme_color_override("font_color", UiPalette.BRICK)
			row.add_child(prot_lbl)

			var val_lbl: Label = Label.new()
			val_lbl.custom_minimum_size = Vector2(82.0, 0.0)
			val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			val_lbl.text = "$%.2f" % app_px if app_px >= 0.0 else "—"
			val_lbl.tooltip_text = "" if app_px >= 0.0 else "Sin escanear en %s" % career.get_price_app_name()
			val_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
			val_lbl.add_theme_color_override("font_color", UiPalette.PAPER_DIM if app_px >= 0.0 else UiPalette.PAPER_MUTED)
			row.add_child(val_lbl)

	var sel_count: int = _selected_uids.size()
	var quote: Dictionary = GradingSubmissionService.compute_batch_quote(sel_count, comp_cfg, econ_cfg)
	var total_fee: float = float(quote.get("total_fee_usd", 0.0))
	var days: int = int(quote.get("turnaround_days", 5))
	var disc_txt: String = " (-15%% lote aplicado: -$%.2f)" % float(quote.get("discount_usd", 0.0)) if bool(quote.get("bulk_discount_applied", false)) else ""

	var unprotected_sel: int = 0
	for k_u: Variant in _selected_uids.keys():
		var e_sel: InventoryEntry = career.inventory.get_entry(str(k_u))
		if e_sel != null and e_sel.card != null and e_sel.card.protection != "toploader":
			unprotected_sel += 1

	if _quote_label != null:
		_quote_label.text = "Seleccionadas: %d cartas → %s  |  Total: $%.2f%s  |  Regresa: Día %d (%d días)" % [
			sel_count,
			_selected_company,
			total_fee,
			disc_txt,
			career.profile.current_day + days,
			days,
		]
	if _btn_protect_selected != null:
		_btn_protect_selected.disabled = unprotected_sel <= 0
		_btn_protect_selected.text = "Proteger %d con Toploader" % unprotected_sel if unprotected_sel > 0 else "Todas Protegidas ✓"
	if _btn_submit_batch != null:
		_btn_submit_batch.disabled = sel_count <= 0


func _rebuild_orders_tab(career: CareerManager) -> void:
	_clear_children(_orders_list_vbox)

	if career.grading_orders.is_empty():
		var empty_o: Label = Label.new()
		empty_o.text = "Todavía no has enviado lotes de gradeo. Usa la pestaña 'Enviar Lote' para ahorrar frente al gradeo express."
		empty_o.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_o.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
		_orders_list_vbox.add_child(empty_o)
	else:
		for i: int in range(career.grading_orders.size() - 1, -1, -1):
			var order: GradingOrder = career.grading_orders[i]
			if order == null:
				continue
			var card_box: PanelContainer = PanelContainer.new()
			var ost: StyleBoxFlat = StyleBoxFlat.new()
			if order.status == GradingOrder.STATUS_READY:
				ost.bg_color = UiPalette.MINT_TINT
				ost.border_color = UiPalette.MINT
			elif order.status == GradingOrder.STATUS_IN_TRANSIT:
				ost.bg_color = UiPalette.RAISED
				ost.border_color = UiPalette.SKY
			else:
				ost.bg_color = UiPalette.INK
				ost.border_color = UiPalette.LINE
			ost.set_border_width_all(2)
			ost.set_corner_radius_all(8)
			ost.set_content_margin_all(10)
			card_box.add_theme_stylebox_override("panel", ost)
			_orders_list_vbox.add_child(card_box)

			var vb: VBoxContainer = VBoxContainer.new()
			vb.add_theme_constant_override("separation", 4)
			card_box.add_child(vb)

			var top: HBoxContainer = HBoxContainer.new()
			vb.add_child(top)

			var title_o: Label = Label.new()
			title_o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title_o.text = "Lote %s — %s (%d cartas)" % [order.order_id, order.company_code, order.card_uids.size()]
			title_o.add_theme_font_size_override("font_size", 14)
			title_o.add_theme_color_override("font_color", UiPalette.PAPER)
			top.add_child(title_o)

			var fee_o: Label = Label.new()
			fee_o.text = "$%.2f" % order.fee_paid_usd
			fee_o.add_theme_color_override("font_color", UiPalette.LAMP)
			top.add_child(fee_o)

			var status_lbl: Label = Label.new()
			status_lbl.add_theme_font_size_override("font_size", 14)
			if order.status == GradingOrder.STATUS_READY:
				status_lbl.text = "Paquete en el estudio · listo para abrir"
				status_lbl.add_theme_color_override("font_color", UiPalette.MINT)
			elif order.status == GradingOrder.STATUS_IN_TRANSIT:
				var rem: int = order.days_remaining(career.profile.current_day)
				status_lbl.text = "En %s · faltan %d día(s) · llega el día %d" % [order.company_code, rem, order.due_day]
				status_lbl.add_theme_color_override("font_color", UiPalette.SKY)
			else:
				status_lbl.text = "✓ Abierto y almacenado en Bóveda de Slabs (Día %d)" % order.due_day
				status_lbl.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
			vb.add_child(status_lbl)

			if not order.transit_incidents.is_empty():
				var inc_lbl: Label = Label.new()
				inc_lbl.text = "⚠ Incidencias de envío: %d carta(s) sufrieron desgaste por viajar sin Toploader." % order.transit_incidents.size()
				inc_lbl.add_theme_font_size_override("font_size", 13)
				inc_lbl.add_theme_color_override("font_color", UiPalette.BRICK)
				vb.add_child(inc_lbl)

			if order.status == GradingOrder.STATUS_READY:
				var btn_open: Button = Button.new()
				btn_open.text = "¡Abrir Paquete de Slabs (%s)!" % order.order_id
				btn_open.custom_minimum_size = Vector2(0.0, 34.0)
				btn_open.pressed.connect(_on_unbox_order_pressed.bind(order.order_id))
				vb.add_child(btn_open)

	_rebuild_unbox_results(career)


func _rebuild_unbox_results(career: CareerManager) -> void:
	_clear_children(_unbox_results_vbox)
	if _last_unbox_reports.is_empty():
		_unbox_title_label.text = "Revelación de Slabs (Unboxing)"
		var hint: Label = Label.new()
		hint.text = "Cuando llegue un paquete, haz clic en '¡Abrir Paquete de Slabs!' para revelar tus notas oficiales y valor de mercado."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
		_unbox_results_vbox.add_child(hint)
		return

	_unbox_title_label.text = "Slabs Revelados — Lote %s (%d)" % [_last_unbox_order_id, _last_unbox_reports.size()]
	if not _last_unbox_incidents.is_empty():
		var inc_box: Label = Label.new()
		inc_box.text = "⚠ Desgaste en correo: %s" % "; ".join(_last_unbox_incidents)
		inc_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		inc_box.add_theme_font_size_override("font_size", 13)
		inc_box.add_theme_color_override("font_color", UiPalette.BRICK)
		_unbox_results_vbox.add_child(inc_box)

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	for rep: Dictionary in _last_unbox_reports:
		var uid: String = str(rep.get("uid", ""))
		var inst: CardInstance = career.inventory.get_card(uid)
		var cdef: CardDefinition = card_db.get_card_def(inst.definition_id) as CardDefinition if (card_db != null and inst != null) else null

		var item_panel: PanelContainer = PanelContainer.new()
		var ist: StyleBoxFlat = StyleBoxFlat.new()
		ist.bg_color = UiPalette.RAISED
		ist.border_color = UiPalette.LAMP if bool(rep.get("is_black_label", false)) else UiPalette.LINE_STRONG
		ist.set_border_width_all(2 if bool(rep.get("is_black_label", false)) else 1)
		ist.set_corner_radius_all(6)
		ist.set_content_margin_all(8)
		item_panel.add_theme_stylebox_override("panel", ist)
		_unbox_results_vbox.add_child(item_panel)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		item_panel.add_child(hb)

		var thumb: TextureRect = TextureRect.new()
		thumb.custom_minimum_size = Vector2(56.0, 78.0)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if cdef != null and inst != null:
			CardFaceRenderer.apply_front_to_texture_rect(self, cdef, inst, thumb)
		hb.add_child(thumb)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)

		var n_lbl: Label = Label.new()
		n_lbl.text = "%s #%s" % [str(rep.get("card_name", "")), str(rep.get("collector_number", ""))]
		n_lbl.add_theme_font_size_override("font_size", 14)
		n_lbl.add_theme_color_override("font_color", UiPalette.PAPER)
		info.add_child(n_lbl)

		var g_lbl: Label = Label.new()
		g_lbl.text = "%s %s • Cert #%s" % [str(rep.get("company_code", "")), str(rep.get("label", "")), str(rep.get("cert_number", ""))]
		g_lbl.add_theme_font_size_override("font_size", 13)
		g_lbl.add_theme_color_override("font_color", UiPalette.LAMP)
		info.add_child(g_lbl)

		var v_lbl: Label = Label.new()
		v_lbl.text = "Raw $%.2f → Slab $%.2f" % [float(rep.get("raw_value_usd", 0.0)), float(rep.get("estimated_value_usd", 0.0))]
		v_lbl.add_theme_font_size_override("font_size", 14)
		v_lbl.add_theme_color_override("font_color", UiPalette.MINT)
		info.add_child(v_lbl)

		var btn_col: VBoxContainer = VBoxContainer.new()
		btn_col.add_theme_constant_override("separation", 4)
		hb.add_child(btn_col)

		var b_mat: Button = Button.new()
		b_mat.text = "Al Tapete"
		b_mat.pressed.connect(func() -> void: pull_to_mat_requested.emit(uid))
		btn_col.add_child(b_mat)

		var b_shelf: Button = Button.new()
		b_shelf.text = "A Repisa"
		b_shelf.pressed.connect(func() -> void: pull_to_shelf_requested.emit(uid))
		btn_col.add_child(b_shelf)


func _on_company_selected(code: String) -> void:
	_selected_company = code
	refresh_view()


func _on_card_selection_toggled(pressed: bool, uid: String) -> void:
	if pressed:
		_selected_uids[uid] = true
	else:
		_selected_uids.erase(uid)
	refresh_view()


func _on_protect_selected_pressed() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var ok_cnt: int = 0
	var last_err: String = ""
	for k_u: Variant in _selected_uids.keys():
		var e: InventoryEntry = career.inventory.get_entry(str(k_u))
		if e != null and e.card != null and e.card.protection != "toploader":
			var res: Dictionary = career.try_change_card_protection(e.card, "toploader")
			if bool(res.get("ok", false)):
				ok_cnt += 1
			else:
				last_err = str(res.get("reason", ""))
				break
	if ok_cnt > 0:
		_set_feedback("✓ %d carta(s) protegidas con Sleeve + Toploader." % ok_cnt, UiPalette.MINT)
		playmat_cards_mutated.emit()
	elif not last_err.is_empty():
		_set_feedback(last_err, UiPalette.BRICK)
		_play_error_buzz()
	refresh_view()


func _on_submit_batch_pressed() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var uids: Array[String] = []
	for k_u: Variant in _selected_uids.keys():
		uids.append(str(k_u))
	var res: Dictionary = career.submit_grading_batch(uids, _selected_company)
	if bool(res.get("ok", false)):
		_selected_uids.clear()
		_set_feedback(str(res.get("reason", "Lote enviado.")), UiPalette.MINT)
		_active_tab = "orders"
	else:
		_set_feedback(str(res.get("reason", "No se pudo enviar el lote.")), UiPalette.BRICK)
		_play_error_buzz()
	refresh_view()


func _bulk_select_by_mode(mode: String) -> int:
	_selected_uids.clear()
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if career == null:
		return 0
	var raw_entries: Array[InventoryEntry] = career.query_collection({"tab": "raw", "sort_by": "value_desc"})
	var count: int = 0
	for e: InventoryEntry in raw_entries:
		if e == null or e.card == null or e.is_favorite:
			continue
		if e.card.is_graded or e.card.protection == "slabbed":
			continue
		if e.location == InventoryEntry.LOC_IN_GRADING or e.location == InventoryEntry.LOC_LISTED_FOR_SALE:
			continue
		if mode == "toploader":
			if e.card.protection == "toploader":
				_selected_uids[e.get_uid()] = true
				count += 1
		else:
			var cdef: CardDefinition = card_db.get_card_def(e.card.definition_id) as CardDefinition if card_db != null else null
			var is_hit: bool = (cdef != null and cdef.rarity != "common" and cdef.rarity != "uncommon") or e.card.finish != "standard"
			if is_hit:
				_selected_uids[e.get_uid()] = true
				count += 1
	_play_ui_tick()
	refresh_view()
	return count


func _play_ui_tick() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
	if audio != null and audio.has_method("play_ui_tick"):
		audio.play_ui_tick()


func _play_error_buzz() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
	if audio != null and audio.has_method("play_error_buzz"):
		audio.play_error_buzz()


func _on_unbox_order_pressed(order_id: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var incidents: Array[String] = []
	for o: GradingOrder in career.grading_orders:
		if o != null and o.order_id == order_id:
			incidents = o.transit_incidents.duplicate()
			break
	var reports: Array[Dictionary] = career.unbox_grading_order(order_id)
	if not reports.is_empty():
		_last_unbox_reports = reports
		_last_unbox_incidents = incidents
		_last_unbox_order_id = order_id
		_set_feedback("¡Paquete %s abierto! %d Slabs guardados en tu Bóveda." % [order_id, reports.size()], UiPalette.LAMP)
	refresh_view()


func _on_advance_day_pressed() -> void:
	advance_day_requested.emit()
	refresh_view()


func _set_feedback(msg: String, col: Color) -> void:
	if _feedback_label != null:
		_feedback_label.text = msg
		_feedback_label.add_theme_color_override("font_color", col)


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
