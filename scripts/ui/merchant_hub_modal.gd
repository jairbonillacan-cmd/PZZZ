class_name MerchantHubModal
extends Control
## Modal del Portátil / Hub Mercantil ([M] o clic en Laptop): Tienda Mayorista, Ventas Online y Caza de Cartas Raw.

signal close_requested()
signal inspect_prospect_requested(prospect_id: String)
signal inspect_auction_card_requested(card_dict: Dictionary, label_text: String, bid_price: float)
signal advance_day_requested()
signal milestone_claimed_feedback(message: String)
signal playmat_cards_mutated()

var _active_tab: String = "shop"
var _sell_search_text: String = ""
var _sell_kind_filter: String = "all"
var _bounty_selected_uid_by_id: Dictionary = {}
var _pending_open_tab: String = ""
var _sell_rebuild_seq: int = 0

var _header_stats_label: Label = null
var _trend_label: Label = null
var _feedback_label: Label = null
var _btn_tab_shop: Button = null
var _btn_tab_sell: Button = null
var _btn_tab_hunt: Button = null
var _btn_tab_career: Button = null
var _btn_tab_vip: Button = null

var _shop_pane: ScrollContainer = null
var _shop_grid: GridContainer = null
var _upgrades_grid: GridContainer = null

var _sell_pane: HBoxContainer = null
var _sell_search_edit: LineEdit = null
var _sell_filter_opt: OptionButton = null
var _owned_sell_vbox: VBoxContainer = null
var _offers_vbox: VBoxContainer = null
var _btn_accept_all_offers: Button = null
var _btn_bulk_dupes_8: Button = null
var _btn_bulk_dupes_25: Button = null

var _hunt_pane: ScrollContainer = null
var _hunt_grid: GridContainer = null

var _career_pane: HBoxContainer = null
var _milestones_vbox: VBoxContainer = null
var _net_worth_label: Label = null
var _ledger_vbox: VBoxContainer = null

var _vip_pane: HBoxContainer = null
var _bounties_vbox: VBoxContainer = null
var _auctions_vbox: VBoxContainer = null


func _ready() -> void:
	name = "MerchantHubModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_modal(preferred_tab: String = "") -> void:
	var tab_wanted: String = preferred_tab if not preferred_tab.is_empty() else _pending_open_tab
	_pending_open_tab = ""
	if not tab_wanted.is_empty():
		_active_tab = tab_wanted
	visible = true
	refresh_view()


## Fija la pestaña con la que abrirá el modal la próxima vez, sin reconstruirlo (ni sonar) mientras está oculto.
func preset_open_tab(tab_id: String) -> void:
	if visible:
		set_active_tab(tab_id)
	else:
		_pending_open_tab = tab_id


func close_modal() -> void:
	visible = false


func reset_state() -> void:
	_active_tab = "shop"
	_pending_open_tab = ""
	_sell_search_text = ""
	_sell_kind_filter = "all"
	_bounty_selected_uid_by_id.clear()
	if _sell_search_edit != null:
		_sell_search_edit.text = ""
	if _sell_filter_opt != null and _sell_filter_opt.item_count > 0:
		_sell_filter_opt.selected = 0
	if _feedback_label != null:
		_feedback_label.text = ""
	visible = false


func set_active_tab(tab_id: String) -> void:
	_active_tab = tab_id
	if visible:
		_play_ui_tick()
	refresh_view()


func refresh_view() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null or career.profile == null:
		return

	var trend: Dictionary = career.get_daily_market_trend()
	var hot_el: String = HudStyle.translate_element_name(str(trend.get("hot_element", "fire"))).to_upper()
	var hot_pct: int = roundi((float(trend.get("hot_bonus_mult", 1.12)) - 1.0) * 100.0)
	var claimable_cnt: int = career.get_claimable_milestones_count()

	if _header_stats_label != null:
		_header_stats_label.text = "Día %d (%s)  •  Efectivo: $%.2f  •  Sobres: %d  |  Sleeves: %d  |  Toploaders: %d  •  Rep: %d" % [
			career.profile.current_day,
			career.profile.get_weekday_name(),
			career.profile.cash_usd,
			career.profile.sealed_packs,
			career.profile.penny_sleeves,
			career.profile.toploaders,
			career.profile.reputation_points,
		]
	if _trend_label != null:
		_trend_label.text = "Tendencia de Hoy: Elemento %s (+%d%% valor de mercado)" % [hot_el, hot_pct]

	if _btn_tab_shop != null:
		_btn_tab_shop.set_pressed_no_signal(_active_tab == "shop")
	if _btn_tab_sell != null:
		_btn_tab_sell.set_pressed_no_signal(_active_tab == "sell")
		_btn_tab_sell.text = "2. Vender y Ofertas (%d)" % career.buyer_offers.size() if career.buyer_offers.size() > 0 else "2. Vender y Ofertas"
	if _btn_tab_hunt != null:
		_btn_tab_hunt.set_pressed_no_signal(_active_tab == "hunt")
	if _btn_tab_career != null:
		_btn_tab_career.set_pressed_no_signal(_active_tab == "career")
		_btn_tab_career.text = "4. Metas y Finanzas (%d ★)" % claimable_cnt if claimable_cnt > 0 else "4. Metas y Finanzas"
	if _btn_tab_vip != null:
		_btn_tab_vip.set_pressed_no_signal(_active_tab == "vip")
		var vip_ready_cnt: int = _count_fulfillable_bounties(career)
		_btn_tab_vip.text = "5. VIP & Subastas (%d ★)" % vip_ready_cnt if vip_ready_cnt > 0 else "5. Encargos VIP y Subastas"

	if _shop_pane != null:
		_shop_pane.visible = (_active_tab == "shop")
	if _sell_pane != null:
		_sell_pane.visible = (_active_tab == "sell")
	if _hunt_pane != null:
		_hunt_pane.visible = (_active_tab == "hunt")
	if _career_pane != null:
		_career_pane.visible = (_active_tab == "career")
	if _vip_pane != null:
		_vip_pane.visible = (_active_tab == "vip")

	if _active_tab == "shop":
		_rebuild_shop(career)
	elif _active_tab == "sell":
		_rebuild_sell_and_offers(career)
	elif _active_tab == "hunt":
		_rebuild_raw_hunt(career)
	elif _active_tab == "vip":
		_rebuild_vip_and_auctions(career)
	else:
		_rebuild_career_and_ledger(career)


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(UiPalette.INK, 0.80)
	add_child(backdrop)

	var margin_outer: MarginContainer = MarginContainer.new()
	margin_outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin_outer.add_theme_constant_override("margin_left", 28)
	margin_outer.add_theme_constant_override("margin_top", 20)
	margin_outer.add_theme_constant_override("margin_right", 28)
	margin_outer.add_theme_constant_override("margin_bottom", 20)
	add_child(margin_outer)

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
	title.text = "PORTÁTIL DE MERCADO — TIENDA, VENTAS Y CAZA RAW"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UiPalette.PAPER)
	title.add_theme_font_override("font", UiPalette.font_bold())
	title_box.add_child(title)

	_header_stats_label = Label.new()
	_header_stats_label.add_theme_font_size_override("font_size", 13)
	_header_stats_label.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
	title_box.add_child(_header_stats_label)

	# El cambio de día emite career_state_changed y DeskHUD refresca este modal si está visible: no se reconstruye dos veces.
	var btn_day: Button = Button.new()
	btn_day.text = "Avanzar Día →"
	btn_day.custom_minimum_size = Vector2(138.0, 36.0)
	btn_day.pressed.connect(func() -> void: advance_day_requested.emit())
	header_row.add_child(btn_day)

	var btn_close: Button = Button.new()
	btn_close.text = "[Esc] Cerrar"
	btn_close.custom_minimum_size = Vector2(110.0, 36.0)
	btn_close.pressed.connect(func() -> void: close_requested.emit())
	header_row.add_child(btn_close)

	# Sub-header: tabs + trend (flujo adaptable para 1280x720 + ui_scale 1.25)
	var tabs_row: HFlowContainer = HFlowContainer.new()
	tabs_row.add_theme_constant_override("h_separation", 6)
	tabs_row.add_theme_constant_override("v_separation", 6)
	root_vbox.add_child(tabs_row)

	_btn_tab_shop = Button.new()
	_btn_tab_shop.text = "1. Tienda y Taller"
	_btn_tab_shop.toggle_mode = true
	_btn_tab_shop.custom_minimum_size = Vector2(142.0, 32.0)
	_btn_tab_shop.pressed.connect(func() -> void: set_active_tab("shop"))
	tabs_row.add_child(_btn_tab_shop)

	_btn_tab_sell = Button.new()
	_btn_tab_sell.text = "2. Vender y Ofertas"
	_btn_tab_sell.toggle_mode = true
	_btn_tab_sell.custom_minimum_size = Vector2(160.0, 32.0)
	_btn_tab_sell.pressed.connect(func() -> void: set_active_tab("sell"))
	tabs_row.add_child(_btn_tab_sell)

	_btn_tab_hunt = Button.new()
	_btn_tab_hunt.text = "3. Caza Raw (360°)"
	_btn_tab_hunt.toggle_mode = true
	_btn_tab_hunt.custom_minimum_size = Vector2(148.0, 32.0)
	_btn_tab_hunt.pressed.connect(func() -> void: set_active_tab("hunt"))
	tabs_row.add_child(_btn_tab_hunt)

	_btn_tab_career = Button.new()
	_btn_tab_career.text = "4. Metas y Finanzas"
	_btn_tab_career.toggle_mode = true
	_btn_tab_career.custom_minimum_size = Vector2(158.0, 32.0)
	_btn_tab_career.pressed.connect(func() -> void: set_active_tab("career"))
	tabs_row.add_child(_btn_tab_career)

	_btn_tab_vip = Button.new()
	_btn_tab_vip.name = "BtnTabVipAuctions"
	_btn_tab_vip.text = "5. Encargos VIP y Subastas"
	_btn_tab_vip.toggle_mode = true
	_btn_tab_vip.custom_minimum_size = Vector2(186.0, 32.0)
	_btn_tab_vip.pressed.connect(func() -> void: set_active_tab("vip"))
	tabs_row.add_child(_btn_tab_vip)

	_trend_label = Label.new()
	_trend_label.add_theme_font_size_override("font_size", 13)
	_trend_label.add_theme_color_override("font_color", UiPalette.LAMP)
	tabs_row.add_child(_trend_label)

	_feedback_label = Label.new()
	_feedback_label.add_theme_font_size_override("font_size", 13)
	_feedback_label.add_theme_color_override("font_color", UiPalette.MINT)
	_feedback_label.text = "Reabastece sobres y fundas, publica tus slabs según la demanda de cada certificadora o caza gemas Raw."
	root_vbox.add_child(_feedback_label)

	root_vbox.add_child(HSeparator.new())

	# TAB 1: Wholesale Shop + Physical Studio Upgrades
	_shop_pane = ScrollContainer.new()
	_shop_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shop_pane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(_shop_pane)

	var shop_vb: VBoxContainer = VBoxContainer.new()
	shop_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_vb.add_theme_constant_override("separation", 12)
	_shop_pane.add_child(shop_vb)

	var sh_lbl: Label = Label.new()
	sh_lbl.text = "Sobres Mayoristas (Génesis Prismática & Eclipse Abisal) e Insumos de Protección"
	sh_lbl.add_theme_font_size_override("font_size", 15)
	sh_lbl.add_theme_color_override("font_color", UiPalette.LAMP)
	shop_vb.add_child(sh_lbl)

	_shop_grid = GridContainer.new()
	_shop_grid.columns = 2
	_shop_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_grid.add_theme_constant_override("h_separation", 14)
	_shop_grid.add_theme_constant_override("v_separation", 12)
	shop_vb.add_child(_shop_grid)

	shop_vb.add_child(HSeparator.new())

	var upg_lbl: Label = Label.new()
	upg_lbl.text = "Taller del Coleccionista — Mejoras Permanentes del Estudio (Visibles en 3D)"
	upg_lbl.add_theme_font_size_override("font_size", 15)
	upg_lbl.add_theme_color_override("font_color", UiPalette.UV)
	shop_vb.add_child(upg_lbl)

	_upgrades_grid = GridContainer.new()
	_upgrades_grid.columns = 2
	_upgrades_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upgrades_grid.add_theme_constant_override("h_separation", 14)
	_upgrades_grid.add_theme_constant_override("v_separation", 12)
	shop_vb.add_child(_upgrades_grid)

	# TAB 2: Sell & Buyer Offers
	_sell_pane = HBoxContainer.new()
	_sell_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sell_pane.add_theme_constant_override("separation", 14)
	_sell_pane.visible = false
	root_vbox.add_child(_sell_pane)

	var left_sell: VBoxContainer = VBoxContainer.new()
	left_sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_sell.size_flags_stretch_ratio = 1.1
	left_sell.add_theme_constant_override("separation", 6)
	_sell_pane.add_child(left_sell)

	var l_title: Label = Label.new()
	l_title.text = "Tu Inventario para Publicar"
	l_title.add_theme_font_size_override("font_size", 15)
	l_title.add_theme_color_override("font_color", UiPalette.LAMP)
	left_sell.add_child(l_title)

	var sell_filter_row: HBoxContainer = HBoxContainer.new()
	sell_filter_row.add_theme_constant_override("separation", 6)
	left_sell.add_child(sell_filter_row)

	_sell_search_edit = LineEdit.new()
	_sell_search_edit.placeholder_text = "Buscar carta o cert..."
	_sell_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell_search_edit.text_changed.connect(func(txt: String) -> void:
		_sell_search_text = txt
		_schedule_sell_rebuild()
	)
	sell_filter_row.add_child(_sell_search_edit)

	_sell_filter_opt = OptionButton.new()
	_sell_filter_opt.custom_minimum_size = Vector2(118.0, 0.0)
	_sell_filter_opt.add_item("Todas", 0)
	_sell_filter_opt.add_item("Slabs", 1)
	_sell_filter_opt.add_item("Raw", 2)
	_sell_filter_opt.item_selected.connect(func(idx: int) -> void:
		var map_f: Array[String] = ["all", "slab_vault", "raw"]
		_sell_kind_filter = map_f[idx] if idx >= 0 and idx < map_f.size() else "all"
		refresh_view()
	)
	sell_filter_row.add_child(_sell_filter_opt)

	var bulk_row: HBoxContainer = HBoxContainer.new()
	bulk_row.add_theme_constant_override("separation", 6)
	left_sell.add_child(bulk_row)

	_btn_bulk_dupes_8 = Button.new()
	_btn_bulk_dupes_8.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_bulk_dupes_8.text = "Liquidar Repes <$8"
	_btn_bulk_dupes_8.pressed.connect(_on_bulk_sell_dupes_pressed.bind(8.0))
	bulk_row.add_child(_btn_bulk_dupes_8)

	_btn_bulk_dupes_25 = Button.new()
	_btn_bulk_dupes_25.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_bulk_dupes_25.text = "Liquidar Repes <$25"
	_btn_bulk_dupes_25.pressed.connect(_on_bulk_sell_dupes_pressed.bind(25.0))
	bulk_row.add_child(_btn_bulk_dupes_25)

	var sc_own: ScrollContainer = ScrollContainer.new()
	sc_own.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc_own.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_sell.add_child(sc_own)

	_owned_sell_vbox = VBoxContainer.new()
	_owned_sell_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_owned_sell_vbox.add_theme_constant_override("separation", 6)
	sc_own.add_child(_owned_sell_vbox)

	var right_offers: VBoxContainer = VBoxContainer.new()
	right_offers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_offers.size_flags_stretch_ratio = 1.0
	right_offers.add_theme_constant_override("separation", 6)
	_sell_pane.add_child(right_offers)

	var r_head_row: HBoxContainer = HBoxContainer.new()
	right_offers.add_child(r_head_row)

	var r_title: Label = Label.new()
	r_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_title.text = "Ofertas Activas de Compradores"
	r_title.add_theme_font_size_override("font_size", 15)
	r_title.add_theme_color_override("font_color", UiPalette.MINT)
	r_head_row.add_child(r_title)

	_btn_accept_all_offers = Button.new()
	_btn_accept_all_offers.text = "Aceptar Todas"
	_btn_accept_all_offers.visible = false
	_btn_accept_all_offers.pressed.connect(accept_all_offers)
	r_head_row.add_child(_btn_accept_all_offers)

	var sc_off: ScrollContainer = ScrollContainer.new()
	sc_off.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc_off.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_offers.add_child(sc_off)

	_offers_vbox = VBoxContainer.new()
	_offers_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_offers_vbox.add_theme_constant_override("separation", 8)
	sc_off.add_child(_offers_vbox)

	# TAB 3: Raw Card Hunting
	_hunt_pane = ScrollContainer.new()
	_hunt_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hunt_pane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_hunt_pane.visible = false
	root_vbox.add_child(_hunt_pane)

	_hunt_grid = GridContainer.new()
	_hunt_grid.columns = 2
	_hunt_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hunt_grid.add_theme_constant_override("h_separation", 14)
	_hunt_grid.add_theme_constant_override("v_separation", 14)
	_hunt_pane.add_child(_hunt_grid)

	# TAB 4: Career Milestones & Financial Ledger
	_career_pane = HBoxContainer.new()
	_career_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_career_pane.add_theme_constant_override("separation", 14)
	_career_pane.visible = false
	root_vbox.add_child(_career_pane)

	var left_miles: VBoxContainer = VBoxContainer.new()
	left_miles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_miles.size_flags_stretch_ratio = 1.15
	left_miles.add_theme_constant_override("separation", 6)
	_career_pane.add_child(left_miles)

	var m_title: Label = Label.new()
	m_title.text = "Metas de Carrera y Recompensas"
	m_title.add_theme_font_size_override("font_size", 15)
	m_title.add_theme_color_override("font_color", UiPalette.LAMP)
	left_miles.add_child(m_title)

	var sc_miles: ScrollContainer = ScrollContainer.new()
	sc_miles.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc_miles.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_miles.add_child(sc_miles)

	_milestones_vbox = VBoxContainer.new()
	_milestones_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_milestones_vbox.add_theme_constant_override("separation", 8)
	sc_miles.add_child(_milestones_vbox)

	var right_ledger: VBoxContainer = VBoxContainer.new()
	right_ledger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_ledger.size_flags_stretch_ratio = 1.0
	right_ledger.add_theme_constant_override("separation", 8)
	_career_pane.add_child(right_ledger)

	var nw_panel: PanelContainer = PanelContainer.new()
	var nwst: StyleBoxFlat = StyleBoxFlat.new()
	nwst.bg_color = UiPalette.RAISED
	nwst.border_color = UiPalette.SKY
	nwst.set_border_width_all(1)
	nwst.set_corner_radius_all(8)
	nwst.set_content_margin_all(12)
	nw_panel.add_theme_stylebox_override("panel", nwst)
	right_ledger.add_child(nw_panel)

	_net_worth_label = Label.new()
	_net_worth_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_net_worth_label.add_theme_font_size_override("font_size", 13)
	_net_worth_label.add_theme_color_override("font_color", UiPalette.PAPER)
	nw_panel.add_child(_net_worth_label)

	var l_head: Label = Label.new()
	l_head.text = "Libro Mayor Financiero (Últimos Movimientos)"
	l_head.add_theme_font_size_override("font_size", 14)
	l_head.add_theme_color_override("font_color", UiPalette.SKY)
	right_ledger.add_child(l_head)

	var sc_led: ScrollContainer = ScrollContainer.new()
	sc_led.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc_led.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_ledger.add_child(sc_led)

	_ledger_vbox = VBoxContainer.new()
	_ledger_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ledger_vbox.add_theme_constant_override("separation", 4)
	sc_led.add_child(_ledger_vbox)

	# TAB 5: VIP Bounties & Night Lightning Auctions
	_vip_pane = HBoxContainer.new()
	_vip_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vip_pane.add_theme_constant_override("separation", 14)
	_vip_pane.visible = false
	root_vbox.add_child(_vip_pane)

	var left_bounties: VBoxContainer = VBoxContainer.new()
	left_bounties.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_bounties.size_flags_stretch_ratio = 1.05
	left_bounties.add_theme_constant_override("separation", 8)
	_vip_pane.add_child(left_bounties)

	var b_head: Label = Label.new()
	b_head.text = "Encargos VIP Temporales (Pago 1.42× + Reputación + Bono 1999)"
	b_head.add_theme_font_size_override("font_size", 15)
	b_head.add_theme_color_override("font_color", UiPalette.LAMP)
	left_bounties.add_child(b_head)

	var sc_b: ScrollContainer = ScrollContainer.new()
	sc_b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc_b.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_bounties.add_child(sc_b)

	_bounties_vbox = VBoxContainer.new()
	_bounties_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bounties_vbox.add_theme_constant_override("separation", 10)
	sc_b.add_child(_bounties_vbox)

	var right_auc: VBoxContainer = VBoxContainer.new()
	right_auc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_auc.size_flags_stretch_ratio = 1.05
	right_auc.add_theme_constant_override("separation", 8)
	_vip_pane.add_child(right_auc)

	var a_head: Label = Label.new()
	a_head.text = "Subastas Nocturnas Relámpago (Sobres Vintage 1999 & Cross-Grade)"
	a_head.add_theme_font_size_override("font_size", 15)
	a_head.add_theme_color_override("font_color", UiPalette.UV)
	right_auc.add_child(a_head)

	var sc_a: ScrollContainer = ScrollContainer.new()
	sc_a.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc_a.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_auc.add_child(sc_a)

	_auctions_vbox = VBoxContainer.new()
	_auctions_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auctions_vbox.add_theme_constant_override("separation", 10)
	sc_a.add_child(_auctions_vbox)


func _rebuild_shop(career: CareerManager) -> void:
	_clear_children(_shop_grid)
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var econ_cfg: Dictionary = card_db.get_economy_config() if (card_db != null and card_db.has_method("get_economy_config")) else {}
	var items: Array[Dictionary] = EconomyService.get_shop_catalog(econ_cfg)

	for item: Dictionary in items:
		var item_id: String = str(item.get("id", ""))
		var price: float = float(item.get("price_usd", 0.0))
		var p: PanelContainer = PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pst: StyleBoxFlat = StyleBoxFlat.new()
		pst.bg_color = UiPalette.RAISED
		pst.border_color = UiPalette.LINE
		pst.set_border_width_all(1)
		pst.set_corner_radius_all(8)
		pst.set_content_margin_all(14)
		p.add_theme_stylebox_override("panel", pst)
		_shop_grid.add_child(p)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		p.add_child(vb)

		var top_r: HBoxContainer = HBoxContainer.new()
		vb.add_child(top_r)

		var n_lbl: Label = Label.new()
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.text = str(item.get("name", item_id))
		n_lbl.add_theme_font_size_override("font_size", 16)
		n_lbl.add_theme_color_override("font_color", UiPalette.PAPER)
		top_r.add_child(n_lbl)

		var pr_lbl: Label = Label.new()
		pr_lbl.text = "$%.2f" % price
		pr_lbl.add_theme_font_size_override("font_size", 17)
		pr_lbl.add_theme_color_override("font_color", UiPalette.MINT)
		top_r.add_child(pr_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = str(item.get("description", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 14)
		desc_lbl.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
		vb.add_child(desc_lbl)

		var stock_lbl: Label = Label.new()
		var item_kind: String = str(item.get("kind", ""))
		if item_kind == "packs":
			var sid_s: String = str(item.get("set_id", PlayerProfile.DEFAULT_SET_ID))
			var set_have: int = career.profile.get_packs_for_set(sid_s)
			stock_lbl.text = "En caja: %d sobre(s) de este set" % set_have
		elif item_kind == "sleeves":
			stock_lbl.text = "En estudio: %d Penny Sleeves" % career.profile.penny_sleeves
		elif item_kind == "toploaders":
			stock_lbl.text = "En estudio: %d Toploaders" % career.profile.toploaders
		else:
			stock_lbl.text = ""
		stock_lbl.add_theme_font_size_override("font_size", 12)
		stock_lbl.add_theme_color_override("font_color", UiPalette.SKY)
		stock_lbl.visible = not stock_lbl.text.is_empty()
		vb.add_child(stock_lbl)

		var btn_buy: Button = Button.new()
		btn_buy.text = "Comprar (+%d)" % int(item.get("amount", 1))
		btn_buy.custom_minimum_size = Vector2(0.0, 34.0)
		var can_afford: bool = career.profile.sandbox_free_mode or (career.profile.cash_usd + 0.0001 >= price)
		btn_buy.disabled = not can_afford
		btn_buy.pressed.connect(_on_shop_buy_pressed.bind(item_id))
		vb.add_child(btn_buy)

	_clear_children(_upgrades_grid)
	var upg_items: Array[Dictionary] = career.get_upgrades_catalog()
	for upg: Dictionary in upg_items:
		var uid_s: String = str(upg.get("id", ""))
		var u_price: float = float(upg.get("price_usd", 0.0))
		var owned: bool = career.profile.has_upgrade(uid_s)

		var up: PanelContainer = PanelContainer.new()
		up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ust: StyleBoxFlat = StyleBoxFlat.new()
		ust.bg_color = UiPalette.MINT_TINT if owned else UiPalette.UV_TINT
		ust.border_color = UiPalette.MINT if owned else UiPalette.UV
		ust.set_border_width_all(1)
		ust.set_corner_radius_all(8)
		ust.set_content_margin_all(14)
		up.add_theme_stylebox_override("panel", ust)
		_upgrades_grid.add_child(up)

		var uvb: VBoxContainer = VBoxContainer.new()
		uvb.add_theme_constant_override("separation", 6)
		up.add_child(uvb)

		var utop: HBoxContainer = HBoxContainer.new()
		uvb.add_child(utop)

		var un_lbl: Label = Label.new()
		un_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		un_lbl.text = str(upg.get("name", uid_s))
		un_lbl.add_theme_font_size_override("font_size", 15)
		un_lbl.add_theme_color_override("font_color", UiPalette.PAPER)
		utop.add_child(un_lbl)

		var up_lbl: Label = Label.new()
		up_lbl.text = "INSTALADA ✓" if owned else "$%.2f" % u_price
		up_lbl.add_theme_font_size_override("font_size", 15)
		up_lbl.add_theme_color_override("font_color", UiPalette.MINT if owned else UiPalette.LAMP)
		utop.add_child(up_lbl)

		var ud_lbl: Label = Label.new()
		ud_lbl.text = str(upg.get("description", ""))
		ud_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ud_lbl.add_theme_font_size_override("font_size", 14)
		ud_lbl.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
		uvb.add_child(ud_lbl)

		var btn_u: Button = Button.new()
		btn_u.text = "Activa en tu Estudio ✓" if owned else "Comprar e Instalar ($%.2f)" % u_price
		btn_u.custom_minimum_size = Vector2(0.0, 32.0)
		var can_u: bool = (not owned) and (career.profile.sandbox_free_mode or career.profile.cash_usd + 0.0001 >= u_price)
		btn_u.disabled = not can_u
		btn_u.pressed.connect(_on_upgrade_buy_pressed.bind(uid_s))
		uvb.add_child(btn_u)


## La búsqueda reconstruye toda la lista de venta y las ofertas: se difiere unos ms para no hacerlo en cada tecla.
func _schedule_sell_rebuild() -> void:
	if not visible:
		return
	_sell_rebuild_seq += 1
	var my_seq: int = _sell_rebuild_seq
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	await tree.create_timer(0.18).timeout
	if my_seq != _sell_rebuild_seq or not is_inside_tree() or not is_visible_in_tree():
		return
	var career_s: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career_s != null:
		_rebuild_sell_and_offers(career_s)


func _rebuild_sell_and_offers(career: CareerManager) -> void:
	_clear_children(_owned_sell_vbox)
	_clear_children(_offers_vbox)

	if _btn_bulk_dupes_8 != null:
		var p8: Dictionary = career.preview_duplicate_bulk(8.0)
		var c8: int = int(p8.get("count", 0))
		var pay8: float = float(p8.get("payout_usd", 0.0))
		_btn_bulk_dupes_8.disabled = c8 <= 0
		_btn_bulk_dupes_8.text = "Repes <$8 (+$%.2f • %d)" % [pay8, c8] if c8 > 0 else "Sin Repes <$8"
	if _btn_bulk_dupes_25 != null:
		var p25: Dictionary = career.preview_duplicate_bulk(25.0)
		var c25: int = int(p25.get("count", 0))
		var pay25: float = float(p25.get("payout_usd", 0.0))
		_btn_bulk_dupes_25.disabled = c25 <= 0
		_btn_bulk_dupes_25.text = "Repes <$25 (+$%.2f • %d)" % [pay25, c25] if c25 > 0 else "Sin Repes <$25"

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var entries: Array[InventoryEntry] = career.query_collection({
		"tab": _sell_kind_filter,
		"search": _sell_search_text,
		"sort_by": "value_desc",
	})

	if entries.is_empty():
		var e_lbl: Label = Label.new()
		e_lbl.text = "Sin cartas que coincidan con el filtro." if not _sell_search_text.is_empty() or _sell_kind_filter != "all" else "Tu inventario está vacío."
		e_lbl.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
		_owned_sell_vbox.add_child(e_lbl)
	else:
		for entry: InventoryEntry in entries:
			if entry == null or entry.card == null or entry.location == InventoryEntry.LOC_IN_GRADING:
				continue
			var uid: String = entry.get_uid()
			var card: CardInstance = entry.card
			var cdef: CardDefinition = card_db.get_card_def(card.definition_id) as CardDefinition if card_db != null else null
			# Como un vendedor real: el precio de referencia es el de Coleqtr, y solo si ya la escaneaste.
			var val_usd: float = career.get_known_app_price(card)
			var is_listed: bool = career.active_listings.has(uid)
			var needs_sleeve: bool = (not card.is_graded) and (card.protection == "raw")

			var rp: PanelContainer = PanelContainer.new()
			var rst: StyleBoxFlat = StyleBoxFlat.new()
			rst.bg_color = UiPalette.LAMP_TINT if is_listed else UiPalette.RAISED
			rst.border_color = UiPalette.SKY if is_listed else UiPalette.LINE
			rst.set_border_width_all(1)
			rst.set_corner_radius_all(6)
			rst.set_content_margin_all(8)
			rp.add_theme_stylebox_override("panel", rst)
			_owned_sell_vbox.add_child(rp)

			var vb: VBoxContainer = VBoxContainer.new()
			vb.add_theme_constant_override("separation", 4)
			rp.add_child(vb)

			var top: HBoxContainer = HBoxContainer.new()
			top.add_theme_constant_override("separation", 6)
			vb.add_child(top)

			var badge: String = "%s %s" % [card.grading_company, card.grade_label] if card.is_graded else card.protection.to_upper()
			var warn_slv: String = "  ⚠ Sin funda" if needs_sleeve else ""
			var lbl_n: Label = Label.new()
			lbl_n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl_n.text = "%s • %s%s" % [cdef.name if cdef != null else card.definition_id, badge, warn_slv]
			lbl_n.add_theme_color_override("font_color", UiPalette.LAMP if needs_sleeve else UiPalette.PAPER)
			top.add_child(lbl_n)

			if needs_sleeve and not is_listed:
				var btn_slv: Button = Button.new()
				btn_slv.text = "+Funda"
				btn_slv.custom_minimum_size = Vector2(68.0, 24.0)
				btn_slv.pressed.connect(func() -> void:
					var s_res: Dictionary = career.try_change_card_protection(card, "sleeved")
					var ok_s: bool = bool(s_res.get("ok", false))
					var msg_s: String = str(s_res.get("reason", ""))
					if msg_s.is_empty():
						msg_s = "Funda aplicada." if ok_s else "No se pudo aplicar la funda."
					_set_feedback(msg_s, UiPalette.MINT if ok_s else UiPalette.BRICK)
					if ok_s:
						playmat_cards_mutated.emit()
					refresh_view()
				)
				top.add_child(btn_slv)

			var lbl_v: Label = Label.new()
			lbl_v.text = "%s $%.2f" % [career.get_price_app_name(), val_usd] if val_usd >= 0.0 else "Sin escanear"
			lbl_v.add_theme_color_override("font_color", UiPalette.MINT if val_usd >= 0.0 else UiPalette.PAPER_MUTED)
			top.add_child(lbl_v)

			var act_row: HFlowContainer = HFlowContainer.new()
			act_row.add_theme_constant_override("h_separation", 6)
			act_row.add_theme_constant_override("v_separation", 4)
			vb.add_child(act_row)

			if is_listed:
				var raw_l: Variant = career.active_listings[uid]
				var ask_p: float = float((raw_l as Dictionary).get("asking_price_usd", 0.0)) if raw_l is Dictionary else 0.0
				var tag_l: Label = Label.new()
				tag_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				tag_l.text = "PUBLICADA a $%.2f — Esperando ofertas" % ask_p
				tag_l.add_theme_font_size_override("font_size", 14)
				tag_l.add_theme_color_override("font_color", UiPalette.SKY)
				act_row.add_child(tag_l)

				var btn_un: Button = Button.new()
				btn_un.text = "Retirar"
				btn_un.pressed.connect(_on_unlist_pressed.bind(uid))
				act_row.add_child(btn_un)
			elif entry.is_favorite:
				var tag_fav: Label = Label.new()
				tag_fav.text = "★ Favorita protegida (quita ★ en el Álbum para publicar)"
				tag_fav.add_theme_font_size_override("font_size", 13)
				tag_fav.add_theme_color_override("font_color", UiPalette.LAMP)
				act_row.add_child(tag_fav)
			elif val_usd < 0.0:
				var b_scan: Button = Button.new()
				b_scan.text = "Escanear con %s para ponerle precio" % career.get_price_app_name()
				b_scan.pressed.connect(func() -> void:
					career.scan_card_price(card)
					refresh_view()
				)
				act_row.add_child(b_scan)
			elif career.is_card_in_active_convention(uid):
				var tag_booth: Label = Label.new()
				tag_booth.text = "En vitrina de Convención (cierra la mesa antes de publicar)"
				tag_booth.add_theme_font_size_override("font_size", 13)
				tag_booth.add_theme_color_override("font_color", UiPalette.LAMP)
				act_row.add_child(tag_booth)
			else:
				var p95: float = snappedf(maxf(0.50, val_usd * 0.95), 0.01)
				var p100: float = snappedf(maxf(0.50, val_usd), 0.01)
				var p115: float = snappedf(maxf(0.50, val_usd * 1.15), 0.01)

				var b95: Button = Button.new()
				b95.text = "Rápida $%.2f" % p95
				b95.pressed.connect(_on_list_pressed.bind(uid, p95))
				act_row.add_child(b95)

				var b100: Button = Button.new()
				b100.text = "Mercado $%.2f" % p100
				b100.pressed.connect(_on_list_pressed.bind(uid, p100))
				act_row.add_child(b100)

				var b115: Button = Button.new()
				b115.text = "Premium $%.2f" % p115
				b115.pressed.connect(_on_list_pressed.bind(uid, p115))
				act_row.add_child(b115)

				var custom_spin: SpinBox = SpinBox.new()
				custom_spin.prefix = "$"
				custom_spin.min_value = 0.25
				custom_spin.max_value = 99999.0
				custom_spin.step = 0.25
				custom_spin.value = p100
				custom_spin.custom_minimum_size = Vector2(96.0, 26.0)
				act_row.add_child(custom_spin)

				var btn_custom: Button = Button.new()
				btn_custom.text = "Publicar"
				btn_custom.pressed.connect(func() -> void:
					_on_list_pressed(uid, snappedf(custom_spin.value, 0.01))
				)
				act_row.add_child(btn_custom)

	if _btn_accept_all_offers != null:
		_btn_accept_all_offers.visible = career.buyer_offers.size() >= 2
		_btn_accept_all_offers.text = "Aceptar Todas (%d)" % career.buyer_offers.size()

	if career.buyer_offers.is_empty():
		var no_off: Label = Label.new()
		no_off.text = "Sin ofertas pendientes. Publica cartas/slabs a la izquierda (las cartas PCA 10, VGS Black Label, CGA Error y LGA 980+ atraen mejores ofertas)."
		no_off.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		no_off.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
		_offers_vbox.add_child(no_off)
	else:
		for off: Dictionary in career.buyer_offers:
			var offer_id: String = str(off.get("offer_id", ""))
			var op: PanelContainer = PanelContainer.new()
			var ost: StyleBoxFlat = StyleBoxFlat.new()
			ost.bg_color = UiPalette.MINT_TINT
			ost.border_color = UiPalette.MINT
			ost.set_border_width_all(1)
			ost.set_corner_radius_all(8)
			ost.set_content_margin_all(10)
			op.add_theme_stylebox_override("panel", ost)
			_offers_vbox.add_child(op)

			var vb: VBoxContainer = VBoxContainer.new()
			vb.add_theme_constant_override("separation", 4)
			op.add_child(vb)

			var top_o: HBoxContainer = HBoxContainer.new()
			vb.add_child(top_o)

			var b_lbl: Label = Label.new()
			b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_lbl.text = "[%s] %s — %s" % [
				str(off.get("archetype_badge", "MERCADO")),
				str(off.get("buyer_name", "Comprador")),
				str(off.get("card_name", "")),
			]
			b_lbl.add_theme_color_override("font_color", UiPalette.PAPER)
			top_o.add_child(b_lbl)

			var off_usd: float = float(off.get("offered_usd", 0.0))
			var card_db_o: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
			var econ_cfg: Dictionary = card_db_o.get_economy_config() if card_db_o != null else {}
			var net_usd: float = float(MarketService.marketplace_net(off_usd, econ_cfg).get("net_usd", off_usd))
			# Solo se compara contra el mercado si la carta ya está escaneada en Coleqtr.
			var off_entry: InventoryEntry = career.inventory.get_entry(str(off.get("uid", "")))
			var app_px: float = career.get_known_app_price(off_entry.card) if (off_entry != null and off_entry.card != null) else -1.0

			# Carta raw sin funda/toploader: el pago se reduce si llega dañada al comprador, así que no es un "recibes" garantizado.
			var mail_risk_note: String = ""
			if off_entry != null and off_entry.card != null and (not off_entry.card.is_graded) and off_entry.card.protection == "raw":
				mail_risk_note = " · sin funda: -%d%% si llega dañada" % roundi(float(econ_cfg.get("raw_unprotected_sale_penalty", 0.15)) * 100.0)

			var o_amt: Label = Label.new()
			if app_px > 0.0:
				var pct_vs_app: int = roundi(((off_usd / app_px) - 1.0) * 100.0)
				o_amt.text = "$%.2f (%s%d%% vs %s) · recibes $%.2f%s" % [off_usd, "+" if pct_vs_app >= 0 else "", pct_vs_app, career.get_price_app_name(), net_usd, mail_risk_note]
				o_amt.add_theme_color_override("font_color", UiPalette.MINT if pct_vs_app >= 0 else UiPalette.LAMP)
			else:
				o_amt.text = "$%.2f · recibes $%.2f%s" % [off_usd, net_usd, mail_risk_note]
				o_amt.add_theme_color_override("font_color", UiPalette.PAPER)
			o_amt.add_theme_font_size_override("font_size", 15)
			top_o.add_child(o_amt)

			var r_lbl: Label = Label.new()
			r_lbl.text = str(off.get("reason_note", ""))
			r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			r_lbl.add_theme_font_size_override("font_size", 14)
			r_lbl.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
			vb.add_child(r_lbl)

			var b_row: HBoxContainer = HBoxContainer.new()
			b_row.add_theme_constant_override("separation", 8)
			vb.add_child(b_row)

			var b_acc: Button = Button.new()
			b_acc.text = "Aceptar y Cobrar"
			b_acc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_acc.pressed.connect(_on_accept_offer_pressed.bind(offer_id))
			b_row.add_child(b_acc)

			if not bool(off.get("countered", false)):
				var b_cnt: Button = Button.new()
				b_cnt.text = "Contraofertar +10%"
				b_cnt.tooltip_text = "1 solo intento: ~65% sube +10%, ~35% se retira."
				b_cnt.pressed.connect(_on_counter_offer_pressed.bind(offer_id))
				b_row.add_child(b_cnt)

			var b_rej: Button = Button.new()
			b_rej.text = "Rechazar"
			b_rej.pressed.connect(_on_reject_offer_pressed.bind(offer_id))
			b_row.add_child(b_rej)


func _rebuild_raw_hunt(career: CareerManager) -> void:
	_clear_children(_hunt_grid)
	var prospects: Array[Dictionary] = career.ensure_daily_prospects()
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager

	for item: Dictionary in prospects:
		var pid: String = str(item.get("prospect_id", ""))
		var ask: float = float(item.get("asking_price_usd", 1.0))
		var bought: bool = bool(item.get("purchased", false))

		var hp: PanelContainer = PanelContainer.new()
		hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hst: StyleBoxFlat = StyleBoxFlat.new()
		hst.bg_color = UiPalette.INK if bought else UiPalette.RAISED
		hst.border_color = UiPalette.LINE if bought else UiPalette.LAMP
		hst.set_border_width_all(1)
		hst.set_corner_radius_all(8)
		hst.set_content_margin_all(12)
		hp.add_theme_stylebox_override("panel", hst)
		_hunt_grid.add_child(hp)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		hp.add_child(hb)

		var thumb: TextureRect = TextureRect.new()
		thumb.custom_minimum_size = Vector2(76.0, 106.0)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var raw_cd: Variant = item.get("card_dict", {})
		if raw_cd is Dictionary and card_db != null:
			var inst: CardInstance = CardInstance.from_dict(raw_cd as Dictionary)
			var cdef: CardDefinition = card_db.get_card_def(inst.definition_id) as CardDefinition
			if cdef != null:
				CardFaceRenderer.apply_front_to_texture_rect(self, cdef, inst, thumb)
		hb.add_child(thumb)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 5)
		hb.add_child(vb)

		var n_lbl: Label = Label.new()
		n_lbl.text = "%s #%s (%s)" % [
			str(item.get("card_name", "Carta")),
			str(item.get("collector_number", "")),
			str(item.get("finish", "standard")).to_upper().replace("_", " "),
		]
		n_lbl.add_theme_font_size_override("font_size", 15)
		n_lbl.add_theme_color_override("font_color", UiPalette.PAPER)
		vb.add_child(n_lbl)

		var s_lbl: Label = Label.new()
		s_lbl.text = "%s — \"%s\"" % [str(item.get("seller_name", "")), str(item.get("pitch", ""))]
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s_lbl.add_theme_font_size_override("font_size", 14)
		s_lbl.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
		vb.add_child(s_lbl)

		var p_lbl: Label = Label.new()
		p_lbl.text = "Precio pedido: $%.2f  (Ref. Raw: $%.2f)" % [ask, float(item.get("base_raw_usd", ask))]
		p_lbl.add_theme_font_size_override("font_size", 13)
		p_lbl.add_theme_color_override("font_color", UiPalette.LAMP)
		vb.add_child(p_lbl)

		var btn_row: HBoxContainer = HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 8)
		vb.add_child(btn_row)

		var btn_insp: Button = Button.new()
		btn_insp.text = "Inspeccionar 360°"
		btn_insp.disabled = bought
		btn_insp.pressed.connect(func() -> void: inspect_prospect_requested.emit(pid))
		btn_row.add_child(btn_insp)

		var btn_buy: Button = Button.new()
		btn_buy.text = "Comprada ✓" if bought else "Comprar ($%.2f)" % ask
		btn_buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var can_buy: bool = (not bought) and (career.profile.sandbox_free_mode or career.profile.cash_usd + 0.0001 >= ask)
		btn_buy.disabled = not can_buy
		btn_buy.pressed.connect(_on_buy_prospect_pressed.bind(pid))
		btn_row.add_child(btn_buy)


func _on_bulk_sell_dupes_pressed(max_unit_val: float) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.sell_duplicate_bulk(max_unit_val)
	_set_feedback(str(res.get("reason", "")), UiPalette.MINT if bool(res.get("ok", false)) else UiPalette.BRICK)
	refresh_view()


func _on_shop_buy_pressed(item_id: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.purchase_shop_item(item_id)
	_set_feedback(str(res.get("reason", "")), UiPalette.MINT if bool(res.get("ok", false)) else UiPalette.BRICK)
	refresh_view()


func _on_list_pressed(uid: String, price: float) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	if career.list_card_for_sale(uid, price):
		_set_feedback("Publicada en línea a $%.2f. Revisa las ofertas a la derecha o avanza un día." % price, UiPalette.SKY)
	else:
		_set_feedback("No se pudo publicar: la carta está en tu vitrina de Convención o está bloqueada (favorita, venta o gradeo).", UiPalette.BRICK)
	refresh_view()


func _on_unlist_pressed(uid: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	if career.unlist_card(uid):
		_set_feedback("Carta retirada de la venta y devuelta a tu colección.", UiPalette.PAPER_DIM)
	refresh_view()


func _on_accept_offer_pressed(offer_id: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.accept_buyer_offer(offer_id)
	# Una disputa de autenticidad devuelve ok=true pero paga $0 y resta reputación: nunca se muestra en verde.
	var is_dispute: bool = bool(res.get("counterfeit_dispute", false))
	var col_offer: Color = UiPalette.MINT if (bool(res.get("ok", false)) and not is_dispute) else UiPalette.BRICK
	_set_feedback(str(res.get("reason", "")), col_offer)
	refresh_view()


func _on_reject_offer_pressed(offer_id: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	if career.reject_buyer_offer(offer_id):
		_set_feedback("Oferta rechazada. La carta sigue publicada para nuevos compradores.", UiPalette.PAPER_DIM)
	refresh_view()


func _on_counter_offer_pressed(offer_id: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.counter_buyer_offer(offer_id)
	var col: Color = UiPalette.MINT if bool(res.get("accepted", false)) else UiPalette.BRICK
	_set_feedback(str(res.get("reason", "")), col)
	refresh_view()


func _on_buy_prospect_pressed(prospect_id: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.purchase_raw_prospect(prospect_id)
	var ok_b: bool = bool(res.get("ok", false))
	_set_feedback(str(res.get("reason", "")), UiPalette.MINT if ok_b else UiPalette.BRICK)
	if not ok_b:
		_play_error_buzz()
	refresh_view()


func accept_all_offers() -> int:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null or career.buyer_offers.is_empty():
		return 0
	var ids: Array[String] = []
	for off: Dictionary in career.buyer_offers:
		ids.append(str(off.get("offer_id", "")))
	var sold_cnt: int = 0
	var dispute_cnt: int = 0
	var total_usd: float = 0.0
	for oid: String in ids:
		var res: Dictionary = career.accept_buyer_offer(oid)
		if not bool(res.get("ok", false)):
			continue
		if bool(res.get("counterfeit_dispute", false)):
			dispute_cnt += 1 # $0 pagados y -4 Reputación: no cuenta como venta
			continue
		sold_cnt += 1
		total_usd = snappedf(total_usd + float(res.get("payout_usd", 0.0)), 0.01)
	if sold_cnt > 0 or dispute_cnt > 0:
		var msg_all: String = "¡%d ventas completadas! Cobraste +$%.2f en total." % [sold_cnt, total_usd] if sold_cnt > 0 else ""
		if dispute_cnt > 0:
			var dispute_note: String = "⚠ %d disputa%s de autenticidad: $0 pagado y -4 Reputación cada una." % [dispute_cnt, "" if dispute_cnt == 1 else "s"]
			msg_all = (msg_all + "  " if not msg_all.is_empty() else "") + dispute_note
		_set_feedback(msg_all, UiPalette.BRICK if dispute_cnt > 0 else UiPalette.MINT)
	refresh_view()
	return sold_cnt


func _rebuild_career_and_ledger(career: CareerManager) -> void:
	_clear_children(_milestones_vbox)
	_clear_children(_ledger_vbox)

	var milestones: Array[Dictionary] = career.get_milestones_status()
	for m: Dictionary in milestones:
		var mid: String = str(m.get("id", ""))
		var can_claim: bool = bool(m.get("can_claim", false))
		var claimed: bool = bool(m.get("is_claimed", false))

		var mp: PanelContainer = PanelContainer.new()
		var mst: StyleBoxFlat = StyleBoxFlat.new()
		if can_claim:
			mst.bg_color = UiPalette.MINT_TINT
			mst.border_color = UiPalette.LAMP
			mst.set_border_width_all(2)
		elif claimed:
			mst.bg_color = UiPalette.INK
			mst.border_color = UiPalette.LINE
			mst.set_border_width_all(1)
		else:
			mst.bg_color = UiPalette.RAISED
			mst.border_color = UiPalette.LINE
			mst.set_border_width_all(1)
		mst.set_corner_radius_all(8)
		mst.set_content_margin_all(10)
		mp.add_theme_stylebox_override("panel", mst)
		_milestones_vbox.add_child(mp)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		mp.add_child(vb)

		var top_r: HBoxContainer = HBoxContainer.new()
		vb.add_child(top_r)

		var t_lbl: Label = Label.new()
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_lbl.text = "%s (%d/%d)" % [str(m.get("title", mid)), int(m.get("current_value", 0)), int(m.get("target", 1))]
		t_lbl.add_theme_font_size_override("font_size", 14)
		t_lbl.add_theme_color_override("font_color", UiPalette.LAMP if can_claim else (UiPalette.PAPER_MUTED if claimed else UiPalette.PAPER))
		top_r.add_child(t_lbl)

		var rew_parts: Array[String] = []
		if float(m.get("reward_cash_usd", 0.0)) > 0.0:
			rew_parts.append("+$%.0f" % float(m.get("reward_cash_usd", 0.0)))
		if int(m.get("reward_rep", 0)) > 0:
			rew_parts.append("+%d Rep" % int(m.get("reward_rep", 0)))
		if int(m.get("reward_packs", 0)) > 0:
			rew_parts.append("+%d Sobres" % int(m.get("reward_packs", 0)))
		var rew_lbl: Label = Label.new()
		rew_lbl.text = " • ".join(rew_parts)
		rew_lbl.add_theme_font_size_override("font_size", 14)
		rew_lbl.add_theme_color_override("font_color", UiPalette.MINT)
		top_r.add_child(rew_lbl)

		var d_lbl: Label = Label.new()
		d_lbl.text = str(m.get("description", ""))
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_size_override("font_size", 14)
		d_lbl.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
		vb.add_child(d_lbl)

		var bar_row: HBoxContainer = HBoxContainer.new()
		bar_row.add_theme_constant_override("separation", 10)
		vb.add_child(bar_row)

		var pb: ProgressBar = ProgressBar.new()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0.0, 18.0)
		pb.min_value = 0.0
		pb.max_value = 100.0
		pb.value = float(m.get("progress_ratio", 0.0)) * 100.0
		bar_row.add_child(pb)

		if can_claim:
			var btn_cl: Button = Button.new()
			btn_cl.text = "¡Reclamar!"
			btn_cl.custom_minimum_size = Vector2(118.0, 28.0)
			btn_cl.pressed.connect(_on_claim_milestone_pressed.bind(mid))
			bar_row.add_child(btn_cl)
		elif claimed:
			var done_lbl: Label = Label.new()
			done_lbl.text = "✓ Reclamada"
			done_lbl.add_theme_color_override("font_color", UiPalette.MINT)
			bar_row.add_child(done_lbl)

	# Patrimonio Neto + Libro Mayor
	var nw: Dictionary = career.get_net_worth_breakdown()
	if _net_worth_label != null:
		_net_worth_label.text = "PATRIMONIO NETO TOTAL: $%.2f\nEfectivo: $%.2f  •  Slabs: $%.2f  •  Cartas Raw: $%.2f\nVentas: %d  |  Gradeadas: %d  |  Convenciones: %d  |  Reputación: %d pts" % [
			float(nw.get("net_worth_usd", 0.0)),
			float(nw.get("cash_usd", 0.0)),
			float(nw.get("slabs_value_usd", 0.0)),
			float(nw.get("raw_value_usd", 0.0)),
			career.profile.cards_sold_total,
			career.profile.cards_graded_total,
			career.profile.conventions_completed,
			career.profile.reputation_points,
		]

	if career.profile.ledger_entries.is_empty():
		var empty_l: Label = Label.new()
		empty_l.text = "Sin movimientos registrados todavía. Compra suministros, envía lotes o vende cartas para ver tu historial."
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_l.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
		_ledger_vbox.add_child(empty_l)
	else:
		var shown: int = 0
		for idx: int in range(career.profile.ledger_entries.size() - 1, -1, -1):
			if shown >= 30:
				break
			var entry_l: Dictionary = career.profile.ledger_entries[idx]
			var amt: float = float(entry_l.get("amount_usd", 0.0))
			var sign_s: String = "+" if amt >= 0.0 else "-"
			var row_l: HBoxContainer = HBoxContainer.new()
			row_l.add_theme_constant_override("separation", 8)
			_ledger_vbox.add_child(row_l)

			var day_l: Label = Label.new()
			day_l.custom_minimum_size = Vector2(52.0, 0.0)
			day_l.text = "Día %d" % int(entry_l.get("day", 1))
			day_l.add_theme_font_size_override("font_size", 14)
			day_l.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
			row_l.add_child(day_l)

			var note_l: Label = Label.new()
			note_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			note_l.clip_text = true
			note_l.text = str(entry_l.get("note", str(entry_l.get("kind", ""))))
			note_l.add_theme_font_size_override("font_size", 14)
			note_l.add_theme_color_override("font_color", UiPalette.PAPER)
			row_l.add_child(note_l)

			var amt_l: Label = Label.new()
			amt_l.custom_minimum_size = Vector2(88.0, 0.0)
			amt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			amt_l.text = "%s$%.2f" % [sign_s, absf(amt)]
			amt_l.add_theme_font_size_override("font_size", 14)
			amt_l.add_theme_color_override("font_color", UiPalette.MINT if amt >= 0.0 else UiPalette.BRICK)
			row_l.add_child(amt_l)
			shown += 1


func _on_claim_milestone_pressed(milestone_id: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.claim_milestone(milestone_id)
	var ok_m: bool = bool(res.get("ok", false))
	var msg: String = str(res.get("reason", ""))
	_set_feedback(msg, UiPalette.LAMP if ok_m else UiPalette.BRICK)
	if ok_m:
		milestone_claimed_feedback.emit(msg)
	else:
		_play_error_buzz()
	refresh_view()


func _on_upgrade_buy_pressed(upgrade_id: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.purchase_upgrade(upgrade_id)
	var ok_u: bool = bool(res.get("ok", false))
	var msg: String = str(res.get("reason", ""))
	_set_feedback(msg, UiPalette.MINT if ok_u else UiPalette.BRICK)
	if ok_u:
		milestone_claimed_feedback.emit(msg)
	else:
		_play_error_buzz()
	refresh_view()


func _rebuild_vip_and_auctions(career: CareerManager) -> void:
	career.ensure_bounties_and_auctions()
	_clear_children(_bounties_vbox)
	_clear_children(_auctions_vbox)

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var defs_map: Dictionary = card_db.get_cards_by_id_map() if card_db != null else {}
	var companies: Dictionary = card_db.get_all_grading_companies() if card_db != null else {}

	for b: Dictionary in career.active_bounties:
		var bid: String = str(b.get("bounty_id", ""))
		var done: bool = bool(b.get("fulfilled", false))
		var bp: PanelContainer = PanelContainer.new()
		var bst: StyleBoxFlat = StyleBoxFlat.new()
		bst.bg_color = UiPalette.MINT_TINT if done else UiPalette.RAISED
		bst.border_color = UiPalette.MINT if done else UiPalette.LAMP
		bst.set_border_width_all(1)
		bst.set_corner_radius_all(8)
		bst.set_content_margin_all(12)
		bp.add_theme_stylebox_override("panel", bst)
		_bounties_vbox.add_child(bp)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		bp.add_child(vb)

		var top_r: HBoxContainer = HBoxContainer.new()
		vb.add_child(top_r)

		var t_lbl: Label = Label.new()
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_lbl.text = str(b.get("title", "Encargo VIP"))
		t_lbl.add_theme_font_size_override("font_size", 15)
		t_lbl.add_theme_color_override("font_color", UiPalette.LAMP if not done else UiPalette.MINT)
		top_r.add_child(t_lbl)

		var days_left: int = maxi(0, int(b.get("expires_day", career.profile.current_day)) - career.profile.current_day)
		var exp_lbl: Label = Label.new()
		exp_lbl.text = "COMPLETADO ✓" if done else ("Expira hoy" if days_left <= 0 else "Expira en %d día(s)" % days_left)
		exp_lbl.add_theme_font_size_override("font_size", 14)
		exp_lbl.add_theme_color_override("font_color", UiPalette.MINT if done else UiPalette.SKY)
		top_r.add_child(exp_lbl)

		var d_lbl: Label = Label.new()
		d_lbl.text = "%s — %s" % [str(b.get("client_name", "VIP")), str(b.get("description", ""))]
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_size_override("font_size", 14)
		d_lbl.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
		vb.add_child(d_lbl)

		if not done:
			var raw_matches: Array[InventoryEntry] = BountyAuctionService.find_matching_slabs_for_bounty(b, career.inventory, defs_map, false)
			var matches: Array[InventoryEntry] = []
			for m_e: InventoryEntry in raw_matches:
				if m_e != null and not career.is_card_in_active_convention(m_e.get_uid()):
					matches.append(m_e)
			matches.sort_custom(func(a: InventoryEntry, b_e: InventoryEntry) -> bool:
				return career.estimate_entry_value(a) < career.estimate_entry_value(b_e)
			)
			if not matches.is_empty():
				var sel_uid: String = str(_bounty_selected_uid_by_id.get(bid, ""))
				var chosen_idx: int = 0
				for mi: int in range(matches.size()):
					if matches[mi].get_uid() == sel_uid:
						chosen_idx = mi
						break
				var chosen_entry: InventoryEntry = matches[chosen_idx]
				var raw_cd_c: Variant = defs_map.get(chosen_entry.card.definition_id, null)
				var chosen_def: CardDefinition = raw_cd_c if raw_cd_c is CardDefinition else null
				_bounty_selected_uid_by_id[bid] = chosen_entry.get_uid()

				if matches.size() > 1:
					var pick_opt: OptionButton = OptionButton.new()
					for mi2: int in range(matches.size()):
						var me: InventoryEntry = matches[mi2]
						var raw_md: Variant = defs_map.get(me.card.definition_id, null)
						var mdef: CardDefinition = raw_md if raw_md is CardDefinition else null
						var mpay: float = BountyAuctionService.estimate_bounty_payout(
							me.card,
							mdef,
							b,
							companies,
							career.profile.has_upgrade("wall_display_case")
						)
						pick_opt.add_item("%s (%s %s · Cert #%s) → $%.2f" % [
							mdef.name if mdef != null else me.card.definition_id,
							me.card.grading_company,
							me.card.grade_label,
							me.card.cert_number,
							mpay,
						], mi2)
					pick_opt.selected = chosen_idx
					pick_opt.item_selected.connect(func(sel_i: int) -> void:
						if sel_i >= 0 and sel_i < matches.size():
							_bounty_selected_uid_by_id[bid] = matches[sel_i].get_uid()
							refresh_view()
					)
					vb.add_child(pick_opt)

				var pay_est: float = BountyAuctionService.estimate_bounty_payout(
					chosen_entry.card,
					chosen_def,
					b,
					companies,
					career.profile.has_upgrade("wall_display_case")
				)
				var btn_ful: Button = Button.new()
				btn_ful.text = "Entregar %s (%s %s) → +$%.2f (+%d Rep)" % [
					chosen_def.name if chosen_def != null else chosen_entry.card.definition_id,
					chosen_entry.card.grading_company,
					chosen_entry.card.grade_label,
					pay_est,
					int(b.get("rep_reward", 5)),
				]
				btn_ful.pressed.connect(_on_fulfill_bounty_pressed.bind(bid, chosen_entry.get_uid()))
				vb.add_child(btn_ful)
			else:
				var fav_matches: Array[InventoryEntry] = BountyAuctionService.find_matching_slabs_for_bounty(b, career.inventory, defs_map, true)
				var none_l: Label = Label.new()
				if not fav_matches.is_empty():
					none_l.text = "Tienes un Slab ★ Favorito compatible (quítale ★ en el Álbum [B] si deseas entregarlo)."
				else:
					none_l.text = "Ningún Slab disponible cumple todavía • Grado mínimo %.1f+" % float(b.get("min_grade_score", 9.0))
				none_l.add_theme_font_size_override("font_size", 14)
				none_l.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
				vb.add_child(none_l)

	for lot: Dictionary in career.daily_auctions:
		var lot_id: String = str(lot.get("lot_id", ""))
		var st_lot: String = str(lot.get("status", "open"))
		var cur_bid: float = float(lot.get("current_bid_usd", 10.0))
		var step_usd: float = float(lot.get("bid_step_usd", 3.0))
		var leader: String = str(lot.get("leader", "opening"))
		var next_bid: float = cur_bid if leader == "opening" else snappedf(cur_bid + step_usd, 0.01)

		var ap: PanelContainer = PanelContainer.new()
		var ast: StyleBoxFlat = StyleBoxFlat.new()
		ast.bg_color = UiPalette.MINT_TINT if st_lot == "won" else (UiPalette.BRICK_TINT if st_lot == "lost" else UiPalette.UV_TINT)
		ast.border_color = UiPalette.MINT if st_lot == "won" else (UiPalette.BRICK if st_lot == "lost" else UiPalette.UV)
		ast.set_border_width_all(1)
		ast.set_corner_radius_all(8)
		ast.set_content_margin_all(12)
		ap.add_theme_stylebox_override("panel", ast)
		_auctions_vbox.add_child(ap)

		var avb: VBoxContainer = VBoxContainer.new()
		avb.add_theme_constant_override("separation", 5)
		ap.add_child(avb)

		var atop: HBoxContainer = HBoxContainer.new()
		avb.add_child(atop)

		var albl: Label = Label.new()
		albl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		albl.text = str(lot.get("title", "Lote"))
		albl.add_theme_font_size_override("font_size", 15)
		albl.add_theme_color_override("font_color", UiPalette.PAPER)
		atop.add_child(albl)

		var st_lbl: Label = Label.new()
		if st_lot == "won":
			st_lbl.text = "¡GANADO! ($%.2f)" % cur_bid
			st_lbl.add_theme_color_override("font_color", UiPalette.MINT)
		elif st_lot == "lost":
			st_lbl.text = "CERRADO ($%.2f)" % cur_bid
			st_lbl.add_theme_color_override("font_color", UiPalette.BRICK)
		else:
			st_lbl.text = "Puja actual: $%.2f • %d rondas" % [cur_bid, int(lot.get("rounds_left", 1))]
			st_lbl.add_theme_color_override("font_color", UiPalette.LAMP)
		atop.add_child(st_lbl)

		var sub_l: Label = Label.new()
		sub_l.text = "%s\nRival: %s" % [str(lot.get("subtitle", "")), str(lot.get("rival_name", "Rival"))]
		sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub_l.add_theme_font_size_override("font_size", 14)
		sub_l.add_theme_color_override("font_color", UiPalette.PAPER_DIM)
		avb.add_child(sub_l)

		var a_row: HBoxContainer = HBoxContainer.new()
		a_row.add_theme_constant_override("separation", 8)
		avb.add_child(a_row)

		var raw_cd: Variant = lot.get("card_dict", {})
		if raw_cd is Dictionary and not (raw_cd as Dictionary).is_empty():
			var cd_copy: Dictionary = (raw_cd as Dictionary).duplicate(true)
			var btn_insp_a: Button = Button.new()
			btn_insp_a.text = "Inspeccionar 360°"
			btn_insp_a.disabled = (st_lot != "open")
			btn_insp_a.pressed.connect(func() -> void:
				inspect_auction_card_requested.emit(cd_copy, str(lot.get("title", "Lote")), next_bid)
			)
			a_row.add_child(btn_insp_a)

		var btn_bid: Button = Button.new()
		btn_bid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if st_lot == "open":
			btn_bid.text = "Pujar $%.2f" % next_bid
			var can_bid: bool = career.profile.sandbox_free_mode or career.profile.cash_usd + 0.0001 >= next_bid
			btn_bid.disabled = not can_bid
			btn_bid.pressed.connect(_on_bid_auction_pressed.bind(lot_id))
		elif st_lot == "won":
			btn_bid.text = "Adjudicado a tu Estudio ✓"
			btn_bid.disabled = true
		else:
			btn_bid.text = "Adjudicado al Rival"
			btn_bid.disabled = true
		a_row.add_child(btn_bid)


func _count_fulfillable_bounties(career: CareerManager) -> int:
	if career == null or career.inventory == null:
		return 0
	career.ensure_bounties_and_auctions()
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var defs_map: Dictionary = card_db.get_cards_by_id_map() if card_db != null else {}
	var cnt: int = 0
	for b: Dictionary in career.active_bounties:
		if bool(b.get("fulfilled", false)):
			continue
		for m_c: InventoryEntry in BountyAuctionService.find_matching_slabs_for_bounty(b, career.inventory, defs_map, false):
			if m_c != null and not career.is_card_in_active_convention(m_c.get_uid()):
				cnt += 1
				break
	return cnt


func _on_fulfill_bounty_pressed(bounty_id: String, card_uid: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.fulfill_vip_bounty(bounty_id, card_uid)
	var ok_f: bool = bool(res.get("ok", false))
	var msg: String = str(res.get("reason", ""))
	_set_feedback(msg, UiPalette.LAMP if ok_f else UiPalette.BRICK)
	if ok_f:
		milestone_claimed_feedback.emit(msg)
	else:
		_play_error_buzz()
	refresh_view()


func _on_bid_auction_pressed(lot_id: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.bid_on_auction(lot_id)
	var st: String = str(res.get("status", ""))
	var msg: String = str(res.get("reason", ""))
	var col: Color = UiPalette.MINT if st == "won" else (UiPalette.BRICK if st == "lost" or not bool(res.get("ok", false)) else UiPalette.LAMP)
	_set_feedback(msg, col)
	if st == "won":
		milestone_claimed_feedback.emit(msg)
	refresh_view()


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
