class_name CollectionBinderModal
extends Control
## Modal de Álbum (9 bolsillos por página), Bóveda de Slabs y Set Dex conectado a CareerData.

signal close_requested()
signal pull_to_mat_requested(card_uid: String)
signal pull_to_shelf_requested(card_uid: String)
signal stow_card_requested(card_uid: String)
signal stow_all_mat_requested()
signal send_to_grading_requested(card_uid: String)
signal open_in_market_requested(card_uid: String)
signal slab_cracked(card_uid: String, message: String)
signal bulk_action_feedback(message: String, is_positive: bool)
signal playmat_cards_mutated()
signal scan_price_requested(card_uid: String)

const PAGE_SIZE: int = 9

var _active_tab: String = "all"
var _dex_set_id: String = "set_01_origins"
var _set_filter: String = ""
var _rarity_filter: String = ""
var _company_filter: String = ""
var _sort_by: String = "value_desc"
var _search_text: String = ""
var _current_page: int = 0
var _selected_uid: String = ""
var _quick_sell_armed_uid: String = ""
var _crack_armed_uid: String = ""
var _queried_entries: Array[InventoryEntry] = []

var _header_stats_label: Label = null
var _dex_progress_bar: ProgressBar = null
var _dex_progress_label: Label = null
var _tab_buttons: Dictionary = {}
var _set_option: OptionButton = null
var _rarity_option: OptionButton = null
var _company_option: OptionButton = null
var _sort_option: OptionButton = null
var _search_edit: LineEdit = null

var _collection_pane: VBoxContainer = null
var _grid_container: GridContainer = null
var _pocket_slots: Array[Dictionary] = []
var _empty_label: Label = null
var _btn_prev_page: Button = null
var _page_label: Label = null
var _btn_next_page: Button = null

var _dex_scroll: ScrollContainer = null
var _dex_grid: GridContainer = null
var _dex_set_option: OptionButton = null

var _inspector_panel: PanelContainer = null
var _preview_tex: TextureRect = null
var _detail_title: Label = null
var _detail_subtitle: Label = null
var _detail_body: Label = null
var _btn_to_mat: Button = null
var _btn_to_shelf: Button = null
var _btn_stow_one: Button = null
var _btn_favorite: Button = null
var _btn_inline_sleeve: Button = null
var _btn_inline_toploader: Button = null
var _btn_inline_clean: Button = null
var _btn_send_grade: Button = null
var _btn_open_market: Button = null
var _btn_crack_slab: Button = null
var _btn_quick_sell: Button = null
var _btn_scan_price: Button = null
var _btn_stow_all: Button = null
var _btn_sell_dupes: Button = null
var _btn_auto_sleeve: Button = null


func _ready() -> void:
	name = "CollectionBinderModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _input(event: InputEvent) -> void:
	if not visible or _active_tab == "set_dex":
		return
	if _search_edit != null and _search_edit.has_focus():
		return
	if _is_text_input_focused() or _is_phone_open_above():
		return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_A or ke.keycode == KEY_LEFT or ke.keycode == KEY_PAGEUP:
				_on_prev_page()
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_D or ke.keycode == KEY_RIGHT or ke.keycode == KEY_PAGEDOWN:
				_on_next_page()
				get_viewport().set_input_as_handled()


func _is_text_input_focused() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var fo: Control = vp.gui_get_focus_owner()
	return fo is LineEdit or fo is TextEdit


## El cel (Coleqtr) se abre por encima del Álbum: sus teclas de búsqueda nunca deben voltear páginas.
func _is_phone_open_above() -> bool:
	var hud: DeskHUD = get_parent() as DeskHUD
	return hud != null and hud.is_phone_open()


func open_modal() -> void:
	_quick_sell_armed_uid = ""
	_crack_armed_uid = ""
	visible = true
	refresh_view()
	if DisplayServer.get_name() != "headless":
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null and audio.has_method("play_binder_page"):
			audio.play_binder_page()


func close_modal() -> void:
	_quick_sell_armed_uid = ""
	_crack_armed_uid = ""
	visible = false


func reset_state() -> void:
	_active_tab = "all"
	_dex_set_id = "set_01_origins"
	_set_filter = ""
	_rarity_filter = ""
	_company_filter = ""
	_sort_by = "value_desc"
	_search_text = ""
	_current_page = 0
	_selected_uid = ""
	_quick_sell_armed_uid = ""
	_crack_armed_uid = ""
	_queried_entries.clear()
	if _search_edit != null:
		_search_edit.text = ""
	if _set_option != null and _set_option.item_count > 0:
		_set_option.selected = 0
	if _rarity_option != null and _rarity_option.item_count > 0:
		_rarity_option.selected = 0
	if _company_option != null and _company_option.item_count > 0:
		_company_option.selected = 0
	if _sort_option != null and _sort_option.item_count > 0:
		_sort_option.selected = 0
	visible = false


func refresh_view() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null or career.profile == null:
		return

	var stats: Dictionary = career.get_portfolio_stats()
	var dex: Dictionary = career.get_set_dex_progress(_dex_set_id)
	var card_db_h: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var set_title: String = str(card_db_h.get_set_display_name(_dex_set_id)) if (card_db_h != null and card_db_h.has_method("get_set_display_name")) else _dex_set_id

	if _header_stats_label != null:
		var pf: Dictionary = career.get_price_portfolio()
		_header_stats_label.text = "Día %d  •  Efectivo: $%.2f  •  Colección: %d cartas (%s: $%.2f en %d escaneadas)  •  Álbum: %d  |  Bóveda: %d  |  Mesa: %d" % [
			career.profile.current_day,
			career.profile.cash_usd,
			int(stats.get("total_cards", 0)),
			str(pf.get("app_name", "Coleqtr")),
			float(pf.get("total_usd", 0.0)),
			int(pf.get("scanned_count", 0)),
			int(stats.get("binder_count", 0)),
			int(stats.get("vault_count", 0)),
			int(stats.get("playmat_count", 0)) + int(stats.get("shelf_count", 0)),
		]

	if _dex_progress_bar != null:
		_dex_progress_bar.value = float(dex.get("completion_pct", 0.0))
	if _dex_progress_label != null:
		_dex_progress_label.text = "Set Dex (%s): %d/%d especies  •  %d/%d variantes (%.1f%%)" % [
			set_title,
			int(dex.get("discovered_species", 0)),
			int(dex.get("total_species", 0)),
			int(dex.get("discovered_variants", 0)),
			int(dex.get("total_variants", 0)),
			float(dex.get("completion_pct", 0.0)),
		]

	if _btn_stow_all != null:
		var mat_c: int = int(stats.get("playmat_count", 0))
		_btn_stow_all.disabled = mat_c <= 0
		_btn_stow_all.text = "Guardar Tapete en Álbum (%d)" % mat_c

	if _btn_sell_dupes != null:
		var prev_d: Dictionary = career.preview_duplicate_bulk(8.0)
		var d_cnt: int = int(prev_d.get("count", 0))
		var d_pay: float = float(prev_d.get("payout_usd", 0.0))
		_btn_sell_dupes.disabled = d_cnt <= 0
		_btn_sell_dupes.text = "Vender Repes <$8 (+$%.2f • %d)" % [d_pay, d_cnt] if d_cnt > 0 else "Sin Repes (<$8)"

	if _btn_auto_sleeve != null:
		_btn_auto_sleeve.text = "Enfundar Hits ≥$4 (Slv: %d)" % career.profile.penny_sleeves
		_btn_auto_sleeve.disabled = (not career.profile.sandbox_free_mode) and (career.profile.penny_sleeves <= 0)

	_refresh_tab_highlights()

	var is_dex_tab: bool = (_active_tab == "set_dex")
	if _collection_pane != null:
		_collection_pane.visible = not is_dex_tab
	if _inspector_panel != null:
		_inspector_panel.visible = not is_dex_tab
	if _dex_scroll != null:
		_dex_scroll.visible = is_dex_tab
	if _set_option != null:
		_set_option.visible = not is_dex_tab
	if _rarity_option != null:
		_rarity_option.visible = not is_dex_tab
	if _company_option != null:
		_company_option.visible = not is_dex_tab
	if _sort_option != null:
		_sort_option.visible = not is_dex_tab
	if _search_edit != null:
		_search_edit.visible = not is_dex_tab
	if _dex_set_option != null:
		_dex_set_option.visible = is_dex_tab

	if is_dex_tab:
		_rebuild_set_dex_grid(career)
		return

	var filter_opts: Dictionary = {
		"tab": _active_tab,
		"set_id": _set_filter,
		"rarity": _rarity_filter,
		"company": _company_filter,
		"search": _search_text,
		"sort_by": _sort_by,
	}
	_queried_entries = career.query_collection(filter_opts)
	if _sort_by == "value_desc":
		# En el álbum el valor conocido viene de Coleqtr: escaneadas arriba de mayor a menor, sin escanear al final.
		var known_px: Dictionary = {}
		for e_px: InventoryEntry in _queried_entries:
			known_px[e_px.get_uid()] = career.get_known_app_price(e_px.card)
		_queried_entries.sort_custom(func(a: InventoryEntry, b: InventoryEntry) -> bool:
			var pa: float = float(known_px.get(a.get_uid(), -1.0))
			var pb: float = float(known_px.get(b.get_uid(), -1.0))
			var ka: bool = pa >= 0.0
			var kb: bool = pb >= 0.0
			if ka != kb:
				return ka
			if not is_equal_approx(pa, pb):
				return pa > pb
			return a.get_uid() < b.get_uid()
		)

	var total_pages: int = maxi(1, int(ceil(float(_queried_entries.size()) / float(PAGE_SIZE))))
	_current_page = clampi(_current_page, 0, total_pages - 1)

	if not _selected_uid.is_empty():
		var still_present: bool = false
		for e: InventoryEntry in _queried_entries:
			if e.get_uid() == _selected_uid:
				still_present = true
				break
		if not still_present:
			_selected_uid = ""
	if _selected_uid.is_empty() and not _queried_entries.is_empty():
		var first_idx: int = mini(_current_page * PAGE_SIZE, _queried_entries.size() - 1)
		_selected_uid = _queried_entries[first_idx].get_uid()

	_render_binder_page(career, total_pages)
	_render_inspector(career)


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(UiPalette.INK, 0.78)
	add_child(backdrop)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = UiPalette.PANEL
	style.border_color = UiPalette.LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 18
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	margin.add_child(panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	panel.add_child(root_vbox)

	# 1. Encabezado + Resumen de Portafolio
	var top_hbox: HBoxContainer = HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	root_vbox.add_child(top_hbox)

	var title_lbl: Label = Label.new()
	title_lbl.text = "ÁLBUM Y BÓVEDA DE SLABS — DEKIMON TCG"
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", UiPalette.PAPER)
	title_lbl.add_theme_font_override("font", UiPalette.font_bold())
	top_hbox.add_child(title_lbl)

	_header_stats_label = Label.new()
	_header_stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_header_stats_label.add_theme_font_size_override("font_size", 14)
	_header_stats_label.add_theme_color_override("font_color", UiPalette.PAPER)
	top_hbox.add_child(_header_stats_label)

	# Barra Set Dex
	var dex_row: HBoxContainer = HBoxContainer.new()
	dex_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(dex_row)

	_dex_progress_label = Label.new()
	_dex_progress_label.add_theme_font_size_override("font_size", 13)
	_dex_progress_label.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
	dex_row.add_child(_dex_progress_label)

	_dex_progress_bar = ProgressBar.new()
	_dex_progress_bar.min_value = 0.0
	_dex_progress_bar.max_value = 100.0
	_dex_progress_bar.show_percentage = false
	_dex_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dex_progress_bar.custom_minimum_size = Vector2(200.0, 14.0)
	var bar_bg: StyleBoxFlat = StyleBoxFlat.new()
	bar_bg.bg_color = UiPalette.RAISED
	bar_bg.border_color = UiPalette.LINE
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(6)
	var bar_fill: StyleBoxFlat = StyleBoxFlat.new()
	bar_fill.bg_color = UiPalette.LAMP
	bar_fill.set_corner_radius_all(6)
	_dex_progress_bar.add_theme_stylebox_override("background", bar_bg)
	_dex_progress_bar.add_theme_stylebox_override("fill", bar_fill)
	dex_row.add_child(_dex_progress_bar)

	# 2. Pestañas y Filtros (flujo adaptable para 1280x720 + ui_scale 1.25)
	var filter_hbox: HFlowContainer = HFlowContainer.new()
	filter_hbox.add_theme_constant_override("h_separation", 6)
	filter_hbox.add_theme_constant_override("v_separation", 6)
	root_vbox.add_child(filter_hbox)

	var tabs: Array[Dictionary] = [
		{"id": "all", "label": "Todo"},
		{"id": "binder", "label": "Álbum (Raw)"},
		{"id": "dupes", "label": "Repetidas"},
		{"id": "slab_vault", "label": "Bóveda Slabs"},
		{"id": "active_desk", "label": "En Mesa / Repisa"},
		{"id": "favorites", "label": "★ Favoritas"},
		{"id": "set_dex", "label": "Set Dex (3 Sets)"},
	]
	for t_spec: Dictionary in tabs:
		var t_id: String = str(t_spec["id"])
		var btn: Button = Button.new()
		btn.text = str(t_spec["label"])
		btn.toggle_mode = true
		btn.pressed.connect(_on_tab_selected.bind(t_id))
		filter_hbox.add_child(btn)
		_tab_buttons[t_id] = btn

	_set_option = OptionButton.new()
	_set_option.custom_minimum_size = Vector2(118.0, 0.0)
	_set_option.add_item("Set: Todos", 0)
	_set_option.add_item("GPR (Set 01)", 1)
	_set_option.add_item("EAB (Set 02)", 2)
	_set_option.add_item("ORI (1999)", 3)
	_set_option.item_selected.connect(_on_set_filter_selected)
	filter_hbox.add_child(_set_option)

	_rarity_option = OptionButton.new()
	_rarity_option.custom_minimum_size = Vector2(138.0, 0.0)
	_rarity_option.add_item("Rareza: Todas", 0)
	_rarity_option.add_item("Común", 1)
	_rarity_option.add_item("Infrecuente", 2)
	_rarity_option.add_item("Holo Rara", 3)
	_rarity_option.add_item("Doble Rara EX", 4)
	_rarity_option.add_item("Ilustración Rara", 5)
	_rarity_option.add_item("Hiper Rara Oro", 6)
	_rarity_option.item_selected.connect(_on_rarity_filter_selected)
	filter_hbox.add_child(_rarity_option)

	_company_option = OptionButton.new()
	_company_option.custom_minimum_size = Vector2(126.0, 0.0)
	_company_option.add_item("Cert: Todas", 0)
	_company_option.add_item("PCA", 1)
	_company_option.add_item("VGS", 2)
	_company_option.add_item("CGA", 3)
	_company_option.add_item("LGA", 4)
	_company_option.add_item("Con Misprint", 5)
	_company_option.item_selected.connect(_on_company_filter_selected)
	filter_hbox.add_child(_company_option)

	_sort_option = OptionButton.new()
	_sort_option.custom_minimum_size = Vector2(158.0, 0.0)
	_sort_option.add_item("Orden: Mayor Valor $", 0)
	_sort_option.add_item("Orden: # Colección", 1)
	_sort_option.add_item("Orden: Mejor Nota", 2)
	_sort_option.add_item("Orden: Recientes", 3)
	_sort_option.item_selected.connect(_on_sort_selected)
	filter_hbox.add_child(_sort_option)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Buscar carta, # o cert..."
	_search_edit.custom_minimum_size = Vector2(228.0, 0.0)
	_search_edit.text_changed.connect(_on_search_changed)
	filter_hbox.add_child(_search_edit)

	_dex_set_option = OptionButton.new()
	_dex_set_option.custom_minimum_size = Vector2(245.0, 0.0)
	_dex_set_option.add_item("Génesis Prismática (GPR)", 0)
	_dex_set_option.add_item("Eclipse Abisal (EAB)", 1)
	_dex_set_option.add_item("Orígenes 1999 — 1.ª Ed. (ORI)", 2)
	_dex_set_option.visible = false
	_dex_set_option.item_selected.connect(_on_dex_set_selected)
	filter_hbox.add_child(_dex_set_option)

	var sep_top: HSeparator = HSeparator.new()
	root_vbox.add_child(sep_top)

	# 3. Cuerpo Principal: Rejilla 3x3 + Inspector Derecho (o Set Dex)
	var body_hbox: HBoxContainer = HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 14)
	root_vbox.add_child(body_hbox)

	_collection_pane = VBoxContainer.new()
	_collection_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_collection_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_collection_pane.add_theme_constant_override("separation", 8)
	_collection_pane.gui_input.connect(_on_collection_pane_gui_input)
	body_hbox.add_child(_collection_pane)

	_empty_label = Label.new()
	_empty_label.text = "No hay cartas en esta vista con los filtros actuales."
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty_label.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
	_empty_label.visible = false
	_collection_pane.add_child(_empty_label)

	_grid_container = GridContainer.new()
	_grid_container.columns = 3
	_grid_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_container.add_theme_constant_override("h_separation", 10)
	_grid_container.add_theme_constant_override("v_separation", 10)
	_collection_pane.add_child(_grid_container)

	for i: int in range(PAGE_SIZE):
		var slot_info: Dictionary = _create_pocket_widget(i)
		_pocket_slots.append(slot_info)
		var slot_panel: PanelContainer = slot_info["panel"] as PanelContainer
		_grid_container.add_child(slot_panel)

	var pager_hbox: HBoxContainer = HBoxContainer.new()
	pager_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	pager_hbox.add_theme_constant_override("separation", 14)
	_collection_pane.add_child(pager_hbox)

	_btn_prev_page = Button.new()
	_btn_prev_page.text = "◀ Página Anterior"
	_btn_prev_page.pressed.connect(_on_prev_page)
	pager_hbox.add_child(_btn_prev_page)

	_page_label = Label.new()
	_page_label.text = "Página 1 / 1"
	_page_label.custom_minimum_size = Vector2(200.0, 0.0)
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pager_hbox.add_child(_page_label)

	_btn_next_page = Button.new()
	_btn_next_page.text = "Página Siguiente ▶"
	_btn_next_page.pressed.connect(_on_next_page)
	pager_hbox.add_child(_btn_next_page)

	# Vista Set Dex
	_dex_scroll = ScrollContainer.new()
	_dex_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dex_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dex_scroll.visible = false
	body_hbox.add_child(_dex_scroll)

	_dex_grid = GridContainer.new()
	_dex_grid.columns = 7
	_dex_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dex_grid.add_theme_constant_override("h_separation", 12)
	_dex_grid.add_theme_constant_override("v_separation", 10)
	_dex_scroll.add_child(_dex_grid)

	# Inspector Derecho (con ScrollContainer interno para 1280x720 + ui_scale 1.25)
	_inspector_panel = PanelContainer.new()
	_inspector_panel.custom_minimum_size = Vector2(320.0, 0.0)
	_inspector_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var insp_style: StyleBoxFlat = StyleBoxFlat.new()
	insp_style.bg_color = UiPalette.INK
	insp_style.border_color = UiPalette.LINE
	insp_style.set_border_width_all(1)
	insp_style.set_corner_radius_all(8)
	insp_style.set_content_margin_all(12)
	_inspector_panel.add_theme_stylebox_override("panel", insp_style)
	body_hbox.add_child(_inspector_panel)

	var insp_scroll: ScrollContainer = ScrollContainer.new()
	insp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	insp_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspector_panel.add_child(insp_scroll)

	var insp_vbox: VBoxContainer = VBoxContainer.new()
	insp_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_vbox.add_theme_constant_override("separation", 7)
	insp_scroll.add_child(insp_vbox)

	var preview_center: CenterContainer = CenterContainer.new()
	insp_vbox.add_child(preview_center)

	_preview_tex = TextureRect.new()
	_preview_tex.custom_minimum_size = Vector2(150.0, 210.0)
	_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_center.add_child(_preview_tex)

	_detail_title = Label.new()
	_detail_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_title.add_theme_font_size_override("font_size", 17)
	_detail_title.add_theme_color_override("font_color", UiPalette.LAMP)
	insp_vbox.add_child(_detail_title)

	_detail_subtitle = Label.new()
	_detail_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_subtitle.add_theme_font_size_override("font_size", 13)
	_detail_subtitle.add_theme_color_override("font_color", UiPalette.SKY)
	insp_vbox.add_child(_detail_subtitle)

	_detail_body = Label.new()
	_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.add_theme_font_size_override("font_size", 13)
	_detail_body.add_theme_color_override("font_color", UiPalette.PAPER)
	insp_vbox.add_child(_detail_body)

	_btn_to_mat = Button.new()
	_btn_to_mat.text = "Sacar al Tapete"
	_btn_to_mat.pressed.connect(func() -> void:
		if not _selected_uid.is_empty():
			pull_to_mat_requested.emit(_selected_uid)
	)
	insp_vbox.add_child(_btn_to_mat)

	_btn_to_shelf = Button.new()
	_btn_to_shelf.text = "Exhibir en Repisa"
	_btn_to_shelf.pressed.connect(func() -> void:
		if not _selected_uid.is_empty():
			pull_to_shelf_requested.emit(_selected_uid)
	)
	insp_vbox.add_child(_btn_to_shelf)

	_btn_stow_one = Button.new()
	_btn_stow_one.text = "Guardar en Álbum / Bóveda"
	_btn_stow_one.pressed.connect(func() -> void:
		if not _selected_uid.is_empty():
			stow_card_requested.emit(_selected_uid)
	)
	insp_vbox.add_child(_btn_stow_one)

	_btn_favorite = Button.new()
	_btn_favorite.text = "★ Marcar Favorita"
	_btn_favorite.pressed.connect(_on_toggle_favorite_pressed)
	insp_vbox.add_child(_btn_favorite)

	var care_row: HBoxContainer = HBoxContainer.new()
	care_row.add_theme_constant_override("separation", 5)
	insp_vbox.add_child(care_row)

	_btn_inline_sleeve = Button.new()
	_btn_inline_sleeve.text = "+ Funda"
	_btn_inline_sleeve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_inline_sleeve.pressed.connect(_on_inline_protect_pressed.bind("sleeved"))
	care_row.add_child(_btn_inline_sleeve)

	_btn_inline_toploader = Button.new()
	_btn_inline_toploader.text = "+ Toploader"
	_btn_inline_toploader.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_inline_toploader.pressed.connect(_on_inline_protect_pressed.bind("toploader"))
	care_row.add_child(_btn_inline_toploader)

	_btn_inline_clean = Button.new()
	_btn_inline_clean.text = "Limpiar polvo"
	_btn_inline_clean.visible = false
	_btn_inline_clean.pressed.connect(_on_inline_clean_pressed)
	insp_vbox.add_child(_btn_inline_clean)

	var quick_row: HBoxContainer = HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 6)
	insp_vbox.add_child(quick_row)

	_btn_send_grade = Button.new()
	_btn_send_grade.text = "Enviar a Lote [N]"
	_btn_send_grade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_send_grade.pressed.connect(func() -> void:
		if not _selected_uid.is_empty():
			send_to_grading_requested.emit(_selected_uid)
	)
	quick_row.add_child(_btn_send_grade)

	_btn_open_market = Button.new()
	_btn_open_market.text = "Vender en [M]"
	_btn_open_market.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_open_market.pressed.connect(func() -> void:
		if not _selected_uid.is_empty():
			open_in_market_requested.emit(_selected_uid)
	)
	quick_row.add_child(_btn_open_market)

	_btn_crack_slab = Button.new()
	_btn_crack_slab.text = "Romper Slab (Re-gradear)"
	_btn_crack_slab.visible = false
	_btn_crack_slab.pressed.connect(_on_crack_slab_pressed)
	insp_vbox.add_child(_btn_crack_slab)

	_btn_quick_sell = Button.new()
	_btn_quick_sell.text = "Venta Directa Mayorista"
	_btn_quick_sell.pressed.connect(_on_quick_sell_selected_pressed)
	insp_vbox.add_child(_btn_quick_sell)

	_btn_scan_price = Button.new()
	_btn_scan_price.name = "BtnScanPrice"
	_btn_scan_price.text = "Escanear con Coleqtr"
	_btn_scan_price.disabled = true
	_btn_scan_price.pressed.connect(func() -> void:
		if not _selected_uid.is_empty():
			scan_price_requested.emit(_selected_uid)
	)
	insp_vbox.add_child(_btn_scan_price)

	# 4. Pie de página
	var sep_bot: HSeparator = HSeparator.new()
	root_vbox.add_child(sep_bot)

	var footer_hbox: HBoxContainer = HBoxContainer.new()
	footer_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(footer_hbox)

	_btn_stow_all = Button.new()
	_btn_stow_all.text = "Guardar Tapete en Álbum"
	_btn_stow_all.pressed.connect(func() -> void: stow_all_mat_requested.emit())
	footer_hbox.add_child(_btn_stow_all)

	_btn_sell_dupes = Button.new()
	_btn_sell_dupes.text = "Vender Repes <$8"
	_btn_sell_dupes.pressed.connect(_on_sell_dupes_pressed)
	footer_hbox.add_child(_btn_sell_dupes)

	_btn_auto_sleeve = Button.new()
	_btn_auto_sleeve.text = "Enfundar Hits ≥$4"
	_btn_auto_sleeve.pressed.connect(_on_auto_sleeve_pressed)
	footer_hbox.add_child(_btn_auto_sleeve)

	var foot_spacer: Control = Control.new()
	foot_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_hbox.add_child(foot_spacer)

	var btn_close: Button = Button.new()
	btn_close.text = "Cerrar [B / Esc]"
	btn_close.custom_minimum_size = Vector2(160.0, 36.0)
	btn_close.pressed.connect(func() -> void: close_requested.emit())
	footer_hbox.add_child(btn_close)


func _create_pocket_widget(slot_idx: int) -> Dictionary:
	var p: PanelContainer = PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(200.0, 132.0)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.gui_input.connect(_on_pocket_gui_input.bind(slot_idx))

	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = UiPalette.RAISED
	st.border_color = UiPalette.LINE
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", st)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 8)
	p.add_child(hbox)

	var thumb: TextureRect = TextureRect.new()
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.custom_minimum_size = Vector2(74.0, 104.0)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hbox.add_child(thumb)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 3)
	hbox.add_child(vbox)

	var lbl_name: Label = Label.new()
	lbl_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_name.add_theme_font_size_override("font_size", 14)
	lbl_name.add_theme_color_override("font_color", UiPalette.PAPER)
	lbl_name.clip_text = true
	vbox.add_child(lbl_name)

	var lbl_meta: Label = Label.new()
	lbl_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_meta.add_theme_font_size_override("font_size", 13)
	lbl_meta.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
	lbl_meta.clip_text = true
	vbox.add_child(lbl_meta)

	var lbl_badge: Label = Label.new()
	lbl_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_badge.add_theme_font_size_override("font_size", 13)
	lbl_badge.add_theme_color_override("font_color", UiPalette.LAMP)
	lbl_badge.clip_text = true
	vbox.add_child(lbl_badge)

	var lbl_loc: Label = Label.new()
	lbl_loc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_loc.add_theme_font_size_override("font_size", 12)
	lbl_loc.add_theme_color_override("font_color", UiPalette.SKY)
	lbl_loc.clip_text = true
	vbox.add_child(lbl_loc)

	var lbl_val: Label = Label.new()
	lbl_val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_val.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl_val.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lbl_val.add_theme_font_size_override("font_size", 14)
	lbl_val.add_theme_color_override("font_color", UiPalette.MINT)
	vbox.add_child(lbl_val)

	return {
		"panel": p,
		"style": st,
		"thumb": thumb,
		"name": lbl_name,
		"meta": lbl_meta,
		"badge": lbl_badge,
		"loc": lbl_loc,
		"val": lbl_val,
		"uid": "",
	}


func _render_binder_page(career: CareerManager, total_pages: int) -> void:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var start_idx: int = _current_page * PAGE_SIZE
	var has_any: bool = not _queried_entries.is_empty()

	if _empty_label != null:
		_empty_label.visible = not has_any
	if _grid_container != null:
		_grid_container.visible = has_any

	if _page_label != null:
		_page_label.text = "Página %d / %d  (%d cartas)" % [_current_page + 1, total_pages, _queried_entries.size()]
	if _btn_prev_page != null:
		_btn_prev_page.disabled = (_current_page <= 0)
	if _btn_next_page != null:
		_btn_next_page.disabled = (_current_page >= total_pages - 1)

	var copy_counts: Dictionary = career.get_variant_copy_counts()
	for i: int in range(PAGE_SIZE):
		var slot: Dictionary = _pocket_slots[i]
		var panel: PanelContainer = slot["panel"] as PanelContainer
		var entry_idx: int = start_idx + i
		if entry_idx >= _queried_entries.size():
			panel.visible = false
			slot["uid"] = ""
			continue

		var entry: InventoryEntry = _queried_entries[entry_idx]
		var card: CardInstance = entry.card
		var card_def: CardDefinition = card_db.get_card_def(card.definition_id) as CardDefinition if card_db != null else null
		var v_copies: int = maxi(1, int(copy_counts.get("%s|%s" % [card.definition_id, card.finish], 1)))

		panel.visible = true
		slot["uid"] = entry.get_uid()

		var is_sel: bool = (entry.get_uid() == _selected_uid)
		var st: StyleBoxFlat = slot["style"] as StyleBoxFlat
		st.border_color = UiPalette.LAMP if is_sel else (UiPalette.PAPER_MUTED if card.is_graded else UiPalette.LINE)
		st.bg_color = UiPalette.RAISED if is_sel else UiPalette.RAISED

		var star_prefix: String = "★ " if entry.is_favorite else ""
		var dupe_suffix: String = "  [x%d]" % v_copies if v_copies >= 2 else ""
		(slot["name"] as Label).text = "%s%s%s" % [star_prefix, card_def.name if card_def != null else card.definition_id, dupe_suffix]
		var col_num: String = card_def.collector_number if card_def != null else ""
		(slot["meta"] as Label).text = "#%s • %s" % [col_num, card.finish.to_upper().replace("_", " ")]

		var badge_lbl: Label = slot["badge"] as Label
		if card.is_graded:
			var co: String = card.grading_company if not card.grading_company.is_empty() else "PCA"
			badge_lbl.text = "%s %s" % [co, card.grade_label]
			if card.is_black_label:
				badge_lbl.add_theme_color_override("font_color", UiPalette.LAMP)
			elif card.is_error_certified:
				badge_lbl.add_theme_color_override("font_color", UiPalette.MINT)
			else:
				badge_lbl.add_theme_color_override("font_color", UiPalette.LAMP)
		else:
			var prot_txt: String = card.protection.to_upper()
			var mp: String = card.condition.detect_misprint_kind() if card.condition != null else ""
			badge_lbl.text = "%s • POSIBLE ERROR" % prot_txt if not mp.is_empty() else prot_txt
			badge_lbl.add_theme_color_override("font_color", UiPalette.MINT if not mp.is_empty() else UiPalette.PAPER_MUTED)

		(slot["loc"] as Label).text = "Ubicación: %s" % _format_location(entry.location)
		var app_px: float = career.get_known_app_price(card)
		var val_lbl: Label = slot["val"] as Label
		val_lbl.text = "$%.2f" % app_px if app_px >= 0.0 else "Sin escanear"
		val_lbl.add_theme_color_override("font_color", UiPalette.MINT if app_px >= 0.0 else UiPalette.PAPER_MUTED)

		var thumb: TextureRect = slot["thumb"] as TextureRect
		if card_def != null:
			CardFaceRenderer.apply_front_to_texture_rect(self, card_def, card, thumb)
		else:
			thumb.texture = null


func _render_inspector(career: CareerManager) -> void:
	var entry: InventoryEntry = career.inventory.get_entry(_selected_uid)
	if entry == null or entry.card == null:
		_preview_tex.texture = null
		_detail_title.text = "Sin selección"
		_detail_subtitle.text = ""
		_detail_body.text = "Selecciona una carta de tu álbum o bóveda para ver sus detalles y sacarla al escritorio."
		_btn_to_mat.disabled = true
		_btn_to_shelf.disabled = true
		_btn_stow_one.disabled = true
		_btn_favorite.disabled = true
		if _btn_inline_sleeve != null:
			_btn_inline_sleeve.visible = false
		if _btn_inline_toploader != null:
			_btn_inline_toploader.visible = false
		if _btn_inline_clean != null:
			_btn_inline_clean.visible = false
		if _btn_send_grade != null:
			_btn_send_grade.disabled = true
		if _btn_open_market != null:
			_btn_open_market.disabled = true
		if _btn_crack_slab != null:
			_btn_crack_slab.visible = false
		if _btn_quick_sell != null:
			_btn_quick_sell.disabled = true
			_btn_quick_sell.text = "Venta Directa Mayorista"
		if _btn_scan_price != null:
			_btn_scan_price.disabled = true
		return

	var card: CardInstance = entry.card
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var card_def: CardDefinition = card_db.get_card_def(card.definition_id) as CardDefinition if card_db != null else null
	var est_val: float = career.estimate_entry_value(entry)

	if card_def != null:
		CardFaceRenderer.apply_front_to_texture_rect(self, card_def, card, _preview_tex)
	else:
		_preview_tex.texture = null

	_detail_title.text = card_def.name if card_def != null else card.definition_id
	var num_str: String = card_def.collector_number if card_def != null else "---"
	var rarity_str: String = card_def.rarity.to_upper().replace("_", " ") if card_def != null else ""
	_detail_subtitle.text = "#%s  •  %s  •  %s" % [num_str, rarity_str, card.finish.to_upper().replace("_", " ")]

	var lines: String = "Ubicación actual: %s\nDía adquirida: %d\n" % [_format_location(entry.location), entry.acquired_day]
	if card.is_graded:
		var co: String = card.grading_company if not card.grading_company.is_empty() else "PCA"
		lines += "\nCertificadora: %s\nCalificación: %s\nCertificado: #%s\n" % [co, card.grade_label, card.cert_number]
		if co == "VGS" and not card.subgrade_report.is_empty():
			lines += "Sub-notas: CTR %.1f | CRN %.1f | EDG %.1f | SRF %.1f\n" % [
				float(card.subgrade_report.get("centering", 0.0)),
				float(card.subgrade_report.get("corners", 0.0)),
				float(card.subgrade_report.get("edges", 0.0)),
				float(card.subgrade_report.get("surface", 0.0)),
			]
		elif co == "LGA" and card.score_1000 > 0:
			lines += "Ranking Forense DIG: %d / 1000 pts\n" % card.score_1000
		if card.is_error_certified and not card.misprint_tag.is_empty():
			lines += "Certificación Especial: %s\n" % card.misprint_tag
		lines += _app_price_line(career, card)
	else:
		lines += "\nProtección: %s%s\n\nSácala al tapete para inspeccionar centrado, esquinas y superficie bajo la lámpara antes de gradear." % [
			card.protection.to_upper(),
			_app_price_line(career, card),
		]
	if _btn_scan_price != null:
		var known: bool = career.is_card_price_known(card)
		_btn_scan_price.text = "Ver en %s" % career.get_price_app_name() if known else "Escanear con %s" % career.get_price_app_name()
		_btn_scan_price.disabled = false

	_detail_body.text = lines
	var is_locked_loc: bool = (
		entry.location == InventoryEntry.LOC_IN_GRADING
		or entry.location == InventoryEntry.LOC_LISTED_FOR_SALE
	)
	_btn_to_mat.disabled = is_locked_loc or (entry.location == InventoryEntry.LOC_PLAYMAT)
	_btn_to_shelf.disabled = is_locked_loc or (entry.location == InventoryEntry.LOC_TROPHY_SHELF)
	_btn_stow_one.disabled = is_locked_loc or entry.is_in_storage()
	_btn_stow_one.text = "Guardar en Bóveda" if card.is_graded else "Guardar en Álbum"
	_btn_favorite.disabled = false
	_btn_favorite.text = "☆ Quitar de Favoritas" if entry.is_favorite else "★ Marcar Favorita"

	var can_care: bool = (not is_locked_loc) and (not card.is_graded) and (card.protection != "slabbed")
	if _btn_inline_sleeve != null:
		_btn_inline_sleeve.visible = can_care
		_btn_inline_sleeve.disabled = (card.protection == "sleeved" or card.protection == "toploader")
		_btn_inline_sleeve.text = "Funda ✓" if card.protection != "raw" else "+ Funda"
	if _btn_inline_toploader != null:
		_btn_inline_toploader.visible = can_care
		_btn_inline_toploader.disabled = (card.protection == "toploader")
		_btn_inline_toploader.text = "Toploader ✓" if card.protection == "toploader" else "+ Toploader"
	if _btn_inline_clean != null:
		var has_dust: bool = card.condition != null and card.condition.surface_dust >= 0.01
		_btn_inline_clean.visible = can_care and has_dust
		var has_mf: bool = career.profile != null and (career.profile.has_upgrade("microfiber_kit") or career.profile.sandbox_free_mode)
		_btn_inline_clean.disabled = not has_mf
		_btn_inline_clean.text = "Limpiar polvo (Microfibra)" if has_mf else "⚠ Con polvo (requiere Microfibra)"

	var in_active_conv: bool = bool(career.active_convention.get("active", false))
	var in_booth_now: bool = in_active_conv and career.is_card_in_active_convention(_selected_uid)
	if _btn_send_grade != null:
		var can_grade: bool = (not in_active_conv) and (not card.is_graded) and (entry.location != InventoryEntry.LOC_IN_GRADING) and (entry.location != InventoryEntry.LOC_LISTED_FOR_SALE)
		_btn_send_grade.disabled = not can_grade
		_btn_send_grade.tooltip_text = "Termina la convención primero" if in_active_conv else ""
	if _btn_open_market != null:
		_btn_open_market.disabled = in_active_conv or (entry.location == InventoryEntry.LOC_IN_GRADING)
		_btn_open_market.tooltip_text = "Termina la convención primero" if in_active_conv else ""
	if _btn_crack_slab != null:
		var can_crack: bool = card.is_graded and not entry.is_favorite and not in_booth_now and entry.location != InventoryEntry.LOC_IN_GRADING and entry.location != InventoryEntry.LOC_LISTED_FOR_SALE
		_btn_crack_slab.visible = card.is_graded
		_btn_crack_slab.disabled = not can_crack
		var has_tool: bool = career.profile != null and career.profile.has_upgrade("slab_cracker_pro")
		if in_booth_now:
			_btn_crack_slab.text = "En vitrina de Convención"
		elif entry.is_favorite:
			_btn_crack_slab.text = "★ Favorita protegida (quita ★)"
		elif _crack_armed_uid == _selected_uid:
			_btn_crack_slab.text = "¿Confirmar? Clic de nuevo para romper"
		else:
			_btn_crack_slab.text = "Romper Slab (0% daño ✓)" if has_tool else "Romper Slab (25% riesgo)"
	if _btn_quick_sell != null:
		var can_qs: bool = (
			not entry.is_favorite
			and not in_booth_now
			and entry.location != InventoryEntry.LOC_IN_GRADING
			and entry.location != InventoryEntry.LOC_LISTED_FOR_SALE
			and est_val > 0.0
		)
		var q_rate: float = 0.87 if (career.profile != null and career.profile.has_upgrade("wall_display_case")) else 0.82
		var q_pay: float = snappedf(maxf(0.05, est_val * q_rate), 0.01)
		_btn_quick_sell.disabled = not can_qs
		if in_booth_now:
			_btn_quick_sell.text = "En vitrina de Convención"
		elif entry.is_favorite:
			_btn_quick_sell.text = "★ Favorita protegida"
		elif not can_qs:
			_btn_quick_sell.text = "No vendible directo"
		elif _quick_sell_armed_uid == _selected_uid:
			_btn_quick_sell.text = "¿Confirmar venta? Clic otra vez"
		elif career.is_card_price_known(card):
			_btn_quick_sell.text = "Venta Directa (+$%.2f)" % q_pay
		else:
			_btn_quick_sell.text = "Venta Directa (precio desconocido)"


## Línea de precio del inspector: solo se conoce si la variante está en el portafolio de la app.
func _app_price_line(career: CareerManager, card: CardInstance) -> String:
	var app_name: String = career.get_price_app_name()
	var px: float = career.get_known_app_price(card)
	if px < 0.0:
		return "\n%s: sin escanear. Escanéala para ver su precio de hoy." % app_name
	var label: String = "precio de esta nota" if card.is_graded else "precio NM (tu copia puede valer menos)"
	return "\n%s: $%.2f · %s" % [app_name, px, label]


func _rebuild_set_dex_grid(career: CareerManager) -> void:
	if _dex_grid == null:
		return
	var is_hl: bool = DisplayServer.get_name() == "headless"
	for i: int in range(_dex_grid.get_child_count() - 1, -1, -1):
		var child: Node = _dex_grid.get_child(i)
		_dex_grid.remove_child(child)
		if is_hl:
			child.free()
		else:
			child.queue_free()

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return
	var raw_cards: Variant = card_db.get_all_set_cards(_dex_set_id)
	if not (raw_cards is Array):
		return
	var cards_arr: Array = (raw_cards as Array).duplicate()
	# Orden de carpeta: por número de colección (las raras secretas 019/018 quedan al final).
	cards_arr.sort_custom(func(a: Variant, b: Variant) -> bool:
		return (a as CardDefinition).collector_number < (b as CardDefinition).collector_number
	)

	# Página de carpeta: cada carta es una ranura; las no descubiertas quedan como hueco oscuro con su número.
	for item: Variant in cards_arr:
		if not (item is CardDefinition):
			continue
		var cdef: CardDefinition = item
		var discovered: Array[String] = career.profile.get_discovered_finishes(cdef.id)
		var is_seen: bool = not discovered.is_empty()
		var rarity_col: Color = UiPalette.rarity_color(cdef.rarity)

		var slot: VBoxContainer = VBoxContainer.new()
		slot.add_theme_constant_override("separation", 4)
		slot.custom_minimum_size = Vector2(150.0, 0.0)

		var frame: PanelContainer = PanelContainer.new()
		var fst: StyleBoxFlat = StyleBoxFlat.new()
		fst.bg_color = UiPalette.RAISED if is_seen else UiPalette.INK
		fst.border_color = rarity_col if is_seen else UiPalette.LINE
		fst.set_border_width_all(2 if is_seen else 1)
		fst.set_corner_radius_all(6)
		fst.set_content_margin_all(4)
		frame.add_theme_stylebox_override("panel", fst)
		frame.custom_minimum_size = Vector2(150.0, 206.0)
		slot.add_child(frame)

		if is_seen:
			var thumb: TextureRect = TextureRect.new()
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var shown_inst: CardInstance = CardInstance.create_new("dex_%s" % cdef.id, cdef.id, cdef.set_id, discovered[0], CardCondition.create_from_params(1, 0.5, 0.5, 0.0, 0.0, 0.0))
			CardFaceRenderer.apply_front_to_texture_rect(self, cdef, shown_inst, thumb)
			frame.add_child(thumb)
		else:
			var hole: VBoxContainer = VBoxContainer.new()
			hole.alignment = BoxContainer.ALIGNMENT_CENTER
			frame.add_child(hole)
			var q: Label = Label.new()
			q.text = "?"
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.add_theme_font_size_override("font_size", 44)
			q.add_theme_font_override("font", UiPalette.font_bold())
			q.add_theme_color_override("font_color", UiPalette.LINE_STRONG)
			hole.add_child(q)
			var num: Label = Label.new()
			num.text = "#%s" % cdef.collector_number
			num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			num.add_theme_font_size_override("font_size", 13)
			num.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
			hole.add_child(num)
			var rar: Label = Label.new()
			rar.text = UiPalette.rarity_label(cdef.rarity)
			rar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rar.add_theme_font_size_override("font_size", 12)
			rar.add_theme_color_override("font_color", Color(rarity_col, 0.7))
			hole.add_child(rar)

		var cap: Label = Label.new()
		cap.text = cdef.name if is_seen else "#%s" % cdef.collector_number
		cap.clip_text = true
		cap.custom_minimum_size = Vector2(150.0, 0.0)
		cap.add_theme_font_size_override("font_size", 14)
		cap.add_theme_font_override("font", UiPalette.font_semibold())
		cap.add_theme_color_override("font_color", UiPalette.PAPER if is_seen else UiPalette.PAPER_MUTED)
		slot.add_child(cap)

		# Acabados: ✓ descubierto / ○ pendiente; precio solo si esa variante ya está escaneada en Coleqtr.
		for fin: String in cdef.supported_finishes:
			var fin_l: Label = Label.new()
			var have: bool = discovered.has(fin)
			var px_txt: String = ""
			if career.profile.has_price_scan("%s|%s|RAW" % [cdef.id, fin]):
				var probe: CardInstance = CardInstance.create_new("dex_px_%s_%s" % [cdef.id, fin], cdef.id, cdef.set_id, fin, CardCondition.create_from_params(1, 0.5, 0.5, 0.0, 0.0, 0.0))
				px_txt = "  $%.2f" % career.get_known_app_price(probe)
			fin_l.text = "%s %s%s" % ["✓" if have else "○", fin.replace("_", " ").capitalize(), px_txt]
			fin_l.clip_text = true
			fin_l.custom_minimum_size = Vector2(150.0, 0.0)
			fin_l.add_theme_font_size_override("font_size", 12)
			fin_l.add_theme_color_override("font_color", UiPalette.MINT if have else UiPalette.PAPER_MUTED)
			slot.add_child(fin_l)

		_dex_grid.add_child(slot)

func _refresh_tab_highlights() -> void:
	for key_var: Variant in _tab_buttons.keys():
		var key_str: String = str(key_var)
		var btn_var: Variant = _tab_buttons[key_var]
		if btn_var is Button:
			var btn: Button = btn_var
			btn.set_pressed_no_signal(key_str == _active_tab)


func _format_location(loc: String) -> String:
	match loc:
		InventoryEntry.LOC_PLAYMAT:
			return "Tapete"
		InventoryEntry.LOC_TROPHY_SHELF:
			return "Repisa de Trofeos"
		InventoryEntry.LOC_SLAB_VAULT:
			return "Bóveda de Slabs"
		InventoryEntry.LOC_IN_GRADING:
			return "En Gradeo"
		InventoryEntry.LOC_LISTED_FOR_SALE:
			return "En Venta"
	return "Álbum"


func _on_tab_selected(tab_id: String) -> void:
	_active_tab = tab_id
	_current_page = 0
	_quick_sell_armed_uid = ""
	_crack_armed_uid = ""
	refresh_view()


func _on_set_filter_selected(index: int) -> void:
	var set_map: Array[String] = ["", "set_01_origins", "set_02_abyss", "set_vintage_1999"]
	_set_filter = set_map[index] if index >= 0 and index < set_map.size() else ""
	_current_page = 0
	refresh_view()


func _on_rarity_filter_selected(index: int) -> void:
	var rar_map: Array[String] = ["", "common", "uncommon", "holo_rare", "double_rare_ex", "illustration_rare", "hyper_rare_gold"]
	_rarity_filter = rar_map[index] if index >= 0 and index < rar_map.size() else ""
	_current_page = 0
	refresh_view()


func _on_company_filter_selected(index: int) -> void:
	var map_arr: Array[String] = ["", "PCA", "VGS", "CGA", "LGA", "MISPRINT"]
	_company_filter = map_arr[index] if index >= 0 and index < map_arr.size() else ""
	_current_page = 0
	refresh_view()


func _on_sort_selected(index: int) -> void:
	var map_arr: Array[String] = ["value_desc", "collector_asc", "grade_desc", "recent_desc"]
	_sort_by = map_arr[index] if index >= 0 and index < map_arr.size() else "value_desc"
	_current_page = 0
	refresh_view()


func _on_search_changed(new_text: String) -> void:
	_search_text = new_text
	_current_page = 0
	refresh_view()


func _on_prev_page() -> void:
	if _current_page > 0:
		_current_page -= 1
		_quick_sell_armed_uid = ""
		_crack_armed_uid = ""
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null and audio.has_method("play_binder_page"):
				audio.play_binder_page()
		refresh_view()


func _on_next_page() -> void:
	var total_pages: int = maxi(1, int(ceil(float(_queried_entries.size()) / float(PAGE_SIZE))))
	if _current_page + 1 >= total_pages:
		return
	_current_page += 1
	_quick_sell_armed_uid = ""
	_crack_armed_uid = ""
	if DisplayServer.get_name() != "headless":
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null and audio.has_method("play_binder_page"):
			audio.play_binder_page()
	refresh_view()


func _on_collection_pane_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_on_prev_page()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_on_next_page()


func _on_pocket_gui_input(event: InputEvent, slot_idx: int) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event
	if not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		_on_prev_page()
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_on_next_page()
		return
	if slot_idx < 0 or slot_idx >= _pocket_slots.size():
		return
	var uid: String = str(_pocket_slots[slot_idx].get("uid", ""))
	if uid.is_empty():
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		var career_r: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
		if career_r != null:
			_quick_sell_armed_uid = ""
			_crack_armed_uid = ""
			_selected_uid = uid
			career_r.toggle_card_favorite(uid)
			refresh_view()
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		_on_pocket_clicked(slot_idx)
		if mb.double_click:
			var career_d: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
			var ent_d: InventoryEntry = career_d.inventory.get_entry(uid) if (career_d != null and career_d.inventory != null) else null
			if ent_d != null and ent_d.location != InventoryEntry.LOC_IN_GRADING and ent_d.location != InventoryEntry.LOC_LISTED_FOR_SALE and ent_d.location != InventoryEntry.LOC_PLAYMAT:
				pull_to_mat_requested.emit(uid)


func _on_pocket_clicked(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= _pocket_slots.size():
		return
	var uid: String = str(_pocket_slots[slot_idx].get("uid", ""))
	if uid.is_empty():
		return
	if _selected_uid != uid:
		_quick_sell_armed_uid = ""
		_crack_armed_uid = ""
	_selected_uid = uid
	refresh_view()


func _on_inline_protect_pressed(target_prot: String) -> void:
	if _selected_uid.is_empty():
		return
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var entry: InventoryEntry = career.inventory.get_entry(_selected_uid)
	if entry == null or entry.card == null:
		return
	var res: Dictionary = career.try_change_card_protection(entry.card, target_prot)
	var ok_p: bool = bool(res.get("ok", false))
	if ok_p:
		playmat_cards_mutated.emit()
	# El servicio devuelve reason="" al éxito: se sustituye para que el aviso nunca salga vacío.
	var msg_p: String = str(res.get("reason", ""))
	if msg_p.is_empty():
		msg_p = (("Toploader puesto." if target_prot == "toploader" else "Funda aplicada.") if ok_p else "No se pudo cambiar la protección.")
	bulk_action_feedback.emit(msg_p, ok_p)
	refresh_view()


func _on_inline_clean_pressed() -> void:
	if _selected_uid.is_empty():
		return
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var card: CardInstance = career.inventory.get_card(_selected_uid)
	if card == null:
		return
	var res: Dictionary = career.clean_card_surface(card)
	if bool(res.get("ok", false)):
		playmat_cards_mutated.emit()
	bulk_action_feedback.emit(str(res.get("reason", "Polvo limpiado.")), bool(res.get("ok", false)))
	refresh_view()


func _on_toggle_favorite_pressed() -> void:
	if _selected_uid.is_empty():
		return
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null:
		_quick_sell_armed_uid = ""
		_crack_armed_uid = ""
		career.toggle_card_favorite(_selected_uid)
		refresh_view()


func _on_dex_set_selected(index: int) -> void:
	var sets_map: Array[String] = ["set_01_origins", "set_02_abyss", "set_vintage_1999"]
	_dex_set_id = sets_map[index] if index >= 0 and index < sets_map.size() else "set_01_origins"
	refresh_view()


func _on_crack_slab_pressed() -> void:
	if _selected_uid.is_empty():
		return
	if _crack_armed_uid != _selected_uid:
		_crack_armed_uid = _selected_uid
		_quick_sell_armed_uid = ""
		refresh_view()
		return
	_crack_armed_uid = ""
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.crack_card_slab(_selected_uid)
	if bool(res.get("ok", false)):
		if DisplayServer.get_name() != "headless":
			var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
			if audio != null and audio.has_method("play_slab_crack"):
				audio.play_slab_crack()
		slab_cracked.emit(_selected_uid, str(res.get("reason", "Slab abierto.")))
	else:
		bulk_action_feedback.emit(str(res.get("reason", "")), false)
	refresh_view()


func _on_sell_dupes_pressed() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.sell_duplicate_bulk(8.0)
	bulk_action_feedback.emit(str(res.get("reason", "")), bool(res.get("ok", false)))
	refresh_view()


func _on_auto_sleeve_pressed() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.auto_sleeve_hits(4.0, false)
	if bool(res.get("ok", false)):
		playmat_cards_mutated.emit()
	bulk_action_feedback.emit(str(res.get("reason", "")), bool(res.get("ok", false)))
	refresh_view()


func _on_quick_sell_selected_pressed() -> void:
	if _selected_uid.is_empty():
		return
	if _quick_sell_armed_uid != _selected_uid:
		_quick_sell_armed_uid = _selected_uid
		_crack_armed_uid = ""
		refresh_view()
		return
	_quick_sell_armed_uid = ""
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.quick_sell_card_direct(_selected_uid)
	if bool(res.get("ok", false)):
		_selected_uid = ""
	bulk_action_feedback.emit(str(res.get("reason", "")), bool(res.get("ok", false)))
	refresh_view()
