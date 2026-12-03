class_name ColeqtrApp
extends PanelContainer
## "Coleqtr": parodia de app de precios de cartas que vive en el cel del jugador.
## Pantallas: Escanear (visor + resultado con historial, notas, ventas y calculadora de dealer),
## Portafolio (lo escaneado, a precio de hoy) y Tendencias (lo que sube y baja).
## Identidad propia: pantalla blanca de app móvil con verde menta, contraste deliberado con el HUD cálido.

signal scanned(quote: Dictionary)

const BG: Color = Color("#FFFFFF")
const SURFACE: Color = Color("#F2F4F3")
const INK: Color = Color("#14171C")
const MUTED: Color = Color("#6B7280")
const LINE: Color = Color("#E4E7E9")
const BRAND: Color = Color("#12A37A")
const BRAND_DEEP: Color = Color("#0B7F5E")
const BRAND_TINT: Color = Color("#E3F6EF")
const DOWN: Color = Color("#E0473B")
const DOWN_TINT: Color = Color("#FCE9E7")
const VIEWFINDER: Color = Color("#101317")

const TAB_SCAN: String = "scan"
const TAB_PORTFOLIO: String = "portfolio"
const TAB_TRENDS: String = "trends"

static var _font_r: Font = null
static var _font_b: Font = null

var _target_card: CardInstance = null
var _target_context: String = ""
var _last_quote: Dictionary = {}
var _quote_variant_key: String = ""
var _quote_day: int = -1
var _tab: String = TAB_SCAN
var _portfolio_search: String = ""
var _portfolio_sort_mode: String = "value"
var _portfolio_search_edit: LineEdit = null
var _portfolio_list_box: VBoxContainer = null

var _scroll: ScrollContainer = null
var _body: VBoxContainer = null
var _nav: Dictionary = {}


static func clear_caches() -> void:
	_font_r = null
	_font_b = null


static func app_font(bold: bool = false) -> Font:
	if bold:
		if _font_b == null:
			_font_b = _system_font(700)
		return _font_b
	if _font_r == null:
		_font_r = _system_font(400)
	return _font_r


static func _system_font(weight: int) -> Font:
	var sf: SystemFont = SystemFont.new()
	sf.font_names = PackedStringArray(["Segoe UI", "Roboto", "Helvetica Neue", "Arial"])
	sf.font_weight = weight
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return sf


func _init() -> void:
	name = "ColeqtrApp"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = BG
	st.set_corner_radius_all(30)
	st.content_margin_left = 0.0
	st.content_margin_right = 0.0
	st.content_margin_top = 6.0
	st.content_margin_bottom = 10.0
	add_theme_stylebox_override("panel", st)
	_build()


func _build() -> void:
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	# Cabecera con wordmark
	var head: MarginContainer = _margin(18, 8, 18, 8)
	root.add_child(head)
	var head_row: HBoxContainer = HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 6)
	head.add_child(head_row)
	var logo: PanelContainer = PanelContainer.new()
	var lst: StyleBoxFlat = StyleBoxFlat.new()
	lst.bg_color = BRAND
	lst.set_corner_radius_all(8)
	lst.content_margin_left = 7.0
	lst.content_margin_right = 7.0
	lst.content_margin_top = 0.0
	lst.content_margin_bottom = 1.0
	logo.add_theme_stylebox_override("panel", lst)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	logo.add_child(_lbl("q", 18, BG, true))
	head_row.add_child(logo)
	head_row.add_child(_lbl("coleqtr", 22, INK, true))
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(sp)
	var pro: Label = _lbl("PRO", 11, BRAND_DEEP, true)
	pro.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(pro)

	var sep: ColorRect = ColorRect.new()
	sep.color = LINE
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	root.add_child(sep)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_scroll)
	var body_margin: MarginContainer = _margin(18, 14, 18, 14)
	body_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(body_margin)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 12)
	body_margin.add_child(_body)

	var sep2: ColorRect = ColorRect.new()
	sep2.color = LINE
	sep2.custom_minimum_size = Vector2(0.0, 1.0)
	root.add_child(sep2)

	var nav: HBoxContainer = HBoxContainer.new()
	nav.add_theme_constant_override("separation", 0)
	root.add_child(nav)
	for spec: Array in [[TAB_SCAN, "Escanear"], [TAB_PORTFOLIO, "Portafolio"], [TAB_TRENDS, "Tendencias"]]:
		var tab_id: String = str(spec[0])
		var b: Button = _flat_button(str(spec[1]), 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 46.0)
		b.pressed.connect(func() -> void: show_tab(tab_id))
		nav.add_child(b)
		_nav[tab_id] = b


# ---------------------------------------------------------------------------
# API
# ---------------------------------------------------------------------------

func set_target(card: CardInstance, context_label: String) -> void:
	var career: CareerManager = _career()
	var cur_day: int = career.profile.current_day if (career != null and career.profile != null) else 1
	var new_vkey: String = PriceGuideService.variant_key(card) if card != null else ""
	var old_uid: String = _target_card.instance_uid if _target_card != null else ""
	var new_uid: String = card.instance_uid if card != null else ""
	var changed: bool = (
		(card == null) != (_target_card == null)
		or new_uid != old_uid
		or new_vkey != _quote_variant_key
		or cur_day != _quote_day
	)
	_target_card = card
	_target_context = context_label
	if changed:
		_last_quote = {}
		_quote_variant_key = ""
		_quote_day = -1
	_render()


func reset_state() -> void:
	_target_card = null
	_target_context = ""
	_last_quote = {}
	_quote_variant_key = ""
	_quote_day = -1
	_portfolio_search = ""
	_portfolio_sort_mode = "value"
	_tab = TAB_SCAN
	if _body != null:
		_render()


func has_target() -> bool:
	return _target_card != null


func get_last_quote() -> Dictionary:
	return _last_quote


func show_tab(tab_id: String) -> void:
	_tab = tab_id
	_render()


func refresh_for_new_day() -> void:
	var career: CareerManager = _career()
	var cur_day: int = career.profile.current_day if (career != null and career.profile != null) else 1
	if _quote_day != cur_day:
		_last_quote = {}
		_quote_variant_key = ""
		_quote_day = -1
	if _body != null:
		_render(true)


## Escanea la carta objetivo (registra la variante en el portafolio) y muestra el resultado.
func scan_target() -> Dictionary:
	var career: CareerManager = _career()
	if career == null or _target_card == null:
		return {}
	_last_quote = career.scan_card_price(_target_card)
	var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
	if audio != null and audio.has_method("play_phone_scan"):
		audio.play_phone_scan()
	_quote_variant_key = PriceGuideService.variant_key(_target_card)
	_quote_day = career.profile.current_day if career.profile != null else 1
	_tab = TAB_SCAN
	_render()
	scanned.emit(_last_quote)
	return _last_quote


# ---------------------------------------------------------------------------
# Render
# ---------------------------------------------------------------------------

func _render(preserve_scroll: bool = false) -> void:
	var prev_scroll: int = _scroll.scroll_vertical if _scroll != null else 0
	_portfolio_search_edit = null
	_portfolio_list_box = null
	for c: Node in _body.get_children():
		_body.remove_child(c)
		if HudStyle.is_headless():
			c.free()
		else:
			c.queue_free()
	for key: Variant in _nav.keys():
		var b: Button = _nav[key] as Button
		var on: bool = str(key) == _tab
		b.add_theme_color_override("font_color", BRAND_DEEP if on else MUTED)
		b.add_theme_color_override("font_hover_color", BRAND_DEEP)
		b.add_theme_font_override("font", app_font(on))
	match _tab:
		TAB_PORTFOLIO:
			_render_portfolio()
		TAB_TRENDS:
			_render_trends()
		_:
			if not _last_quote.is_empty():
				var c_chk: CareerManager = _career()
				var d_chk: int = c_chk.profile.current_day if (c_chk != null and c_chk.profile != null) else _quote_day
				var vk_chk: String = PriceGuideService.variant_key(_target_card) if _target_card != null else ""
				if d_chk != _quote_day or (not _quote_variant_key.is_empty() and vk_chk != _quote_variant_key):
					_last_quote = {}
					_quote_variant_key = ""
					_quote_day = -1
			if not _last_quote.is_empty():
				_render_quote(_last_quote)
			else:
				_render_scanner()
	if _scroll != null:
		_scroll.scroll_vertical = prev_scroll if preserve_scroll else 0


func _render_scanner() -> void:
	_body.add_child(_lbl("Escanear carta", 22, INK, true))
	var vf: PanelContainer = PanelContainer.new()
	var vst: StyleBoxFlat = StyleBoxFlat.new()
	vst.bg_color = VIEWFINDER
	vst.set_corner_radius_all(18)
	vst.border_color = BRAND
	vst.set_border_width_all(2 if _target_card != null else 0)
	vst.set_content_margin_all(16)
	vf.add_theme_stylebox_override("panel", vst)
	vf.custom_minimum_size = Vector2(0.0, 300.0)
	_body.add_child(vf)

	var career: CareerManager = _career()
	if _target_card == null:
		var hint: Label = _lbl("Apunta a una carta:\ninspecciónala, pásale el cursor encima\no elígela en el álbum.", 15, Color(1, 1, 1, 0.7), false, true)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vf.add_child(hint)
		_body.add_child(_lbl("Tip: los dealers revisan el precio antes de ofrecer. Tú también.", 13, MUTED, false, true))
		return

	var tex: TextureRect = TextureRect.new()
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.custom_minimum_size = Vector2(0.0, 268.0)
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var cdef: CardDefinition = card_db.get_card_def(_target_card.definition_id) as CardDefinition if card_db != null else null
	if cdef != null:
		CardFaceRenderer.apply_front_to_texture_rect(self, cdef, _target_card, tex)
	vf.add_child(tex)

	var who: Label = _lbl(_target_context, 13, MUTED)
	_body.add_child(who)
	var name_txt: String = cdef.name if cdef != null else _target_card.definition_id
	_body.add_child(_lbl("%s · %s" % [name_txt, PriceGuideService.grade_tag(_target_card)], 17, INK, true, true))
	var known: bool = career != null and career.is_card_price_known(_target_card)
	var b: Button = _primary_button("Ver precio" if known else "Escanear")
	b.name = "BtnColeqtrScan"
	b.pressed.connect(scan_target)
	_body.add_child(b)


func _render_quote(q: Dictionary) -> void:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var set_code: String = str(card_db.get_set_code(str(q.get("set_id", "")))) if card_db != null else ""
	var change7: float = float(q.get("change_7d_pct", 0.0))
	var up: bool = change7 >= 0.0
	var is_graded: bool = bool(q.get("is_graded", false))

	_body.add_child(_lbl(str(q.get("name", "Carta")), 24, INK, true, true))
	var sub: String = "%s %s · %s" % [set_code, str(q.get("collector_number", "")), str(q.get("finish", "")).replace("_", " ").capitalize()]
	var sub_row: HFlowContainer = HFlowContainer.new()
	sub_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_row.add_theme_constant_override("h_separation", 8)
	sub_row.add_theme_constant_override("v_separation", 4)
	sub_row.add_child(_lbl(sub, 13, MUTED))
	sub_row.add_child(_chip(str(q.get("grade_tag", "RAW")), SURFACE, INK))
	if bool(q.get("is_hot", false)):
		sub_row.add_child(_chip("EN TENDENCIA", BRAND_TINT, BRAND_DEEP))
	_body.add_child(sub_row)

	var price_row: HBoxContainer = HBoxContainer.new()
	price_row.add_theme_constant_override("separation", 10)
	var price: Label = _lbl("$%.2f" % float(q.get("market_usd", 0.0)), 38, INK, true)
	price.name = "ColeqtrMarketPrice"
	price_row.add_child(price)
	var pill: PanelContainer = _chip("%s%.1f%% 7d" % ["+" if up else "", change7], BRAND_TINT if up else DOWN_TINT, BRAND_DEEP if up else DOWN)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price_row.add_child(pill)
	_body.add_child(price_row)
	_body.add_child(_lbl("Precio de mercado · %s" % ("esta nota" if is_graded else "Raw NM (la condición real la juzgas tú)"), 12, MUTED, false, true))

	var chart: PriceChart = PriceChart.new()
	chart.custom_minimum_size = Vector2(0.0, 130.0)
	chart.set_series(q.get("history", []), BRAND if up else DOWN)
	_body.add_child(chart)
	var lh: HBoxContainer = HBoxContainer.new()
	lh.add_child(_lbl("30 días", 12, MUTED))
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lh.add_child(sp)
	lh.add_child(_lbl("Mín $%.2f · Máx $%.2f" % [float(q.get("low_usd", 0.0)), float(q.get("high_usd", 0.0))], 12, MUTED))
	_body.add_child(lh)

	# Calculadora de dealer
	var dealer_v: Variant = q.get("dealer", {})
	var dealer: Dictionary = dealer_v if dealer_v is Dictionary else {}
	var dcard: VBoxContainer = _section("Calculadora de dealer")
	if bool(dealer.get("is_bulk", false)):
		dcard.add_child(_lbl("Carta de bulto: los dealers pagan poco por debajo de $2.", 12, MUTED, false, true))
	dcard.add_child(_row("Pago en efectivo (%d%%)" % roundi(float(dealer.get("cash_pct", 0.7)) * 100.0), "$%.2f" % float(dealer.get("buy_cash_usd", 0.0)), INK))
	dcard.add_child(_row("Crédito / cambio (%d%%)" % roundi(float(dealer.get("trade_pct", 0.85)) * 100.0), "$%.2f" % float(dealer.get("buy_trade_usd", 0.0)), INK))
	dcard.add_child(_row("Precio de vitrina", "$%.2f" % float(dealer.get("sticker_usd", 0.0)), BRAND_DEEP))
	if not is_graded:
		var pca_cfg: Dictionary = card_db.get_grading_config("PCA") if card_db != null else {}
		var pca_fee: float = float(pca_cfg.get("submission_fee_usd", 15.0))
		var pca_10_usd: float = 0.0
		var gr_arr_v: Variant = q.get("graded", [])
		if gr_arr_v is Array:
			for g_it: Variant in (gr_arr_v as Array):
				if g_it is Dictionary and str((g_it as Dictionary).get("label", "")).to_upper().contains("PCA 10"):
					pca_10_usd = float((g_it as Dictionary).get("usd", 0.0))
					break
		if pca_10_usd <= 0.0:
			pca_10_usd = snappedf(float(q.get("market_usd", 0.0)) * 5.0, 0.01)
		var raw_mkt: float = float(q.get("market_usd", 0.0))
		var arb_net: float = snappedf(pca_10_usd - pca_fee - raw_mkt, 0.01)
		var arb_sign: String = "+" if arb_net >= 0.0 else "−"
		dcard.add_child(_row(
			"Arbitraje PCA 10 (lote -$%.0f)" % pca_fee,
			"%s$%.2f neto" % [arb_sign, absf(arb_net)],
			BRAND_DEEP if arb_net > 0.0 else DOWN
		))

	# Precios por nota
	var graded_v: Variant = q.get("graded", [])
	if graded_v is Array and not (graded_v as Array).is_empty():
		var gcard: VBoxContainer = _section("Precio por nota")
		for g: Variant in (graded_v as Array):
			if g is Dictionary:
				var gd: Dictionary = g
				var this_one: bool = bool(gd.get("is_this", false))
				gcard.add_child(_row(str(gd.get("label", "")) + ("  · la tuya" if this_one else ""), "$%.2f" % float(gd.get("usd", 0.0)), BRAND_DEEP if this_one else INK))

	# Ventas recientes
	var sales_v: Variant = q.get("recent_sales", [])
	if sales_v is Array and not (sales_v as Array).is_empty():
		var scard: VBoxContainer = _section("Ventas recientes")
		for s: Variant in (sales_v as Array):
			if s is Dictionary:
				var sd: Dictionary = s
				var age: int = int(sd.get("days_ago", 0))
				var when: String = "hoy" if age == 0 else ("ayer" if age == 1 else "hace %d d" % age)
				scard.add_child(_row("%s · %s · %s" % [when, str(sd.get("venue", "")), str(sd.get("condition", ""))], "$%.2f" % float(sd.get("usd", 0.0)), INK))

	var again: Button = _flat_button("Escanear otra carta", 15)
	again.add_theme_color_override("font_color", BRAND_DEEP)
	again.pressed.connect(func() -> void:
		_last_quote = {}
		_render()
	)
	_body.add_child(again)
	_body.add_child(_ad_banner())


func _render_portfolio() -> void:
	var career: CareerManager = _career()
	if career == null:
		return
	var pf: Dictionary = career.get_price_portfolio()
	var d1: float = float(pf.get("change_1d_usd", 0.0))
	_body.add_child(_lbl("Tu portafolio", 22, INK, true))
	_body.add_child(_lbl("$%.2f" % float(pf.get("total_usd", 0.0)), 38, INK, true))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_chip("%s$%.2f hoy" % ["+" if d1 >= 0.0 else "−", absf(d1)], BRAND_TINT if d1 >= 0.0 else DOWN_TINT, BRAND_DEEP if d1 >= 0.0 else DOWN))
	row.add_child(_lbl("%d de %d cartas escaneadas" % [int(pf.get("scanned_count", 0)), int(pf.get("total_count", 0))], 13, MUTED))
	_body.add_child(row)

	var items_v: Variant = pf.get("items", [])
	var items: Array = items_v if items_v is Array else []
	if items.is_empty():
		_body.add_child(_lbl("Aún no escaneas nada. Las cartas que abras en sobres se añaden solas.", 14, MUTED, false, true))
		return

	# Controles de búsqueda y orden del Portafolio (preserva scroll)
	var ctrl_row: HBoxContainer = HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 6)
	_body.add_child(ctrl_row)

	_portfolio_search_edit = LineEdit.new()
	_portfolio_search_edit.placeholder_text = "Buscar en portafolio..."
	_portfolio_search_edit.text = _portfolio_search
	_portfolio_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s_st: StyleBoxFlat = StyleBoxFlat.new()
	s_st.bg_color = SURFACE
	s_st.border_color = LINE
	s_st.set_border_width_all(1)
	s_st.set_corner_radius_all(8)
	s_st.content_margin_left = 8.0
	s_st.content_margin_right = 8.0
	s_st.content_margin_top = 4.0
	s_st.content_margin_bottom = 4.0
	_portfolio_search_edit.add_theme_stylebox_override("normal", s_st)
	_portfolio_search_edit.add_theme_stylebox_override("focus", s_st)
	_portfolio_search_edit.add_theme_color_override("font_color", INK)
	_portfolio_search_edit.add_theme_color_override("font_placeholder_color", MUTED)
	_portfolio_search_edit.add_theme_font_override("font", app_font(false))
	_portfolio_search_edit.add_theme_font_size_override("font_size", 13)
	_portfolio_search_edit.text_changed.connect(func(txt: String) -> void:
		_portfolio_search = txt
		_populate_portfolio_rows(items)
	)
	ctrl_row.add_child(_portfolio_search_edit)

	var sort_btn: Button = _flat_button("Valor $" if _portfolio_sort_mode == "value" else "7d ▲▼", 12)
	sort_btn.custom_minimum_size = Vector2(64.0, 28.0)
	sort_btn.add_theme_color_override("font_color", BRAND_DEEP)
	sort_btn.pressed.connect(func() -> void:
		_portfolio_sort_mode = "change" if _portfolio_sort_mode == "value" else "value"
		_render(true)
	)
	ctrl_row.add_child(sort_btn)

	_portfolio_list_box = _section("Tu colección escaneada (clic para gráfico)")
	_populate_portfolio_rows(items)


func _populate_portfolio_rows(items: Array) -> void:
	if _portfolio_list_box == null:
		return
	# Conservar el título de la sección (child 0) y limpiar solo las filas
	for i: int in range(_portfolio_list_box.get_child_count() - 1, 0, -1):
		var ch: Node = _portfolio_list_box.get_child(i)
		_portfolio_list_box.remove_child(ch)
		if HudStyle.is_headless():
			ch.free()
		else:
			ch.queue_free()

	var q_low: String = _portfolio_search.strip_edges().to_lower()
	var shown: Array[Dictionary] = []
	for raw_it: Variant in items:
		if not (raw_it is Dictionary):
			continue
		var it: Dictionary = raw_it
		if not q_low.is_empty():
			var hay: String = ("%s %s" % [str(it.get("name", "")), str(it.get("grade_tag", ""))]).to_lower()
			if not hay.contains(q_low):
				continue
		shown.append(it)

	if _portfolio_sort_mode == "change":
		shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a.get("change_7d_pct", 0.0)) > float(b.get("change_7d_pct", 0.0))
		)
	else:
		shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a.get("market_usd", 0.0)) > float(b.get("market_usd", 0.0))
		)

	if shown.is_empty():
		_portfolio_list_box.add_child(_lbl("Sin coincidencias para \"%s\"." % _portfolio_search, 13, MUTED, false, true))
		return

	for i: int in range(mini(shown.size(), 30)):
		var it: Dictionary = shown[i]
		var uid: String = str(it.get("uid", ""))
		var ch: float = float(it.get("change_7d_pct", 0.0))
		_portfolio_list_box.add_child(_portfolio_row(
			"%s · %s" % [str(it.get("name", "")), str(it.get("grade_tag", ""))],
			"$%.2f  %s%.1f%%" % [float(it.get("market_usd", 0.0)), "+" if ch >= 0.0 else "", ch],
			BRAND_DEEP if ch >= 0.0 else DOWN,
			uid
		))


func _open_portfolio_card(card_uid: String) -> void:
	var career: CareerManager = _career()
	if career == null or career.inventory == null or card_uid.is_empty():
		return
	var card: CardInstance = career.inventory.get_card(card_uid)
	if card == null:
		return
	_target_card = card
	_target_context = "De tu portafolio"
	scan_target()


func _portfolio_row(left: String, right: String, right_color: Color, card_uid: String) -> Button:
	var btn: Button = Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0.0, 28.0)
	btn.tooltip_text = "%s — %s" % [left, right]
	var st_norm: StyleBoxEmpty = StyleBoxEmpty.new()
	var st_hov: StyleBoxFlat = StyleBoxFlat.new()
	st_hov.bg_color = Color("#E7EFEA")
	st_hov.set_corner_radius_all(8)
	btn.add_theme_stylebox_override("normal", st_norm)
	btn.add_theme_stylebox_override("focus", st_norm)
	btn.add_theme_stylebox_override("hover", st_hov)
	btn.add_theme_stylebox_override("pressed", st_hov)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4.0
	row.offset_right = -4.0
	var l: Label = _lbl(left, 13, MUTED, false, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	row.add_child(l)
	var r: Label = _lbl(right, 14, right_color, true, false)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(r)
	btn.add_child(row)
	btn.pressed.connect(func() -> void: _open_portfolio_card(card_uid))
	return btn


func _render_trends() -> void:
	var career: CareerManager = _career()
	if career == null:
		return
	var mv: Dictionary = career.get_price_movers(5)
	var trend_v: Variant = mv.get("trend", {})
	var trend: Dictionary = trend_v if trend_v is Dictionary else {}
	_body.add_child(_lbl("Tendencias", 22, INK, true))
	var pct: int = roundi((float(trend.get("hot_bonus_mult", 1.12)) - 1.0) * 100.0)
	var banner: PanelContainer = _chip("Hoy suben las cartas tipo %s (+%d%%)" % [HudStyle.translate_element_name(str(trend.get("hot_element", ""))), pct], BRAND_TINT, BRAND_DEEP)
	_body.add_child(banner)
	for spec: Array in [["up", "Suben (7 días)"], ["down", "Bajan (7 días)"]]:
		var rows_v: Variant = mv.get(str(spec[0]), [])
		var sec: VBoxContainer = _section(str(spec[1]))
		if rows_v is Array:
			for r: Variant in (rows_v as Array):
				if r is Dictionary:
					var rd: Dictionary = r
					var ch: float = float(rd.get("change_7d_pct", 0.0))
					sec.add_child(_row(
						"%s · %s" % [str(rd.get("name", "")), str(rd.get("finish", "")).replace("_", " ").capitalize()],
						"$%.2f  %s%.1f%%" % [float(rd.get("market_usd", 0.0)), "+" if ch >= 0.0 else "", ch],
						BRAND_DEEP if ch >= 0.0 else DOWN
					))
	_body.add_child(_ad_banner())


# ---------------------------------------------------------------------------
# Piezas
# ---------------------------------------------------------------------------

func _career() -> CareerManager:
	return get_node_or_null("/root/CareerData") as CareerManager


## Sin ajuste de línea por defecto: un Label con autowrap dentro de un HBox colapsa a ancho 0.
func _lbl(text: String, font_size: int, color: Color, bold: bool = false, wrap: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.add_theme_font_override("font", app_font(bold))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _margin(l: int, t: int, r: int, b: int) -> MarginContainer:
	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	return m


func _chip(text: String, bg: Color, fg: Color) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(10)
	st.content_margin_left = 8.0
	st.content_margin_right = 8.0
	st.content_margin_top = 2.0
	st.content_margin_bottom = 3.0
	p.add_theme_stylebox_override("panel", st)
	p.add_child(_lbl(text, 12, fg, true))
	return p


func _section(title: String) -> VBoxContainer:
	var card: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = SURFACE
	st.set_corner_radius_all(14)
	st.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", st)
	_body.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	vb.add_child(_lbl(title, 14, INK, true))
	return vb


func _row(left: String, right: String, right_color: Color) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var l: Label = _lbl(left, 13, MUTED, false, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	var r: Label = _lbl(right, 14, right_color, true)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(r)
	return hb


func _primary_button(text: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0.0, 48.0)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var st: StyleBoxFlat = StyleBoxFlat.new()
		st.bg_color = BRAND_DEEP if state.begins_with("pressed") or state == "hover_pressed" else (BRAND.lightened(0.06) if state == "hover" else BRAND)
		st.set_corner_radius_all(24)
		st.draw_center = state != "focus"
		b.add_theme_stylebox_override(state, st)
	for c_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c_name, BG)
	b.add_theme_font_override("font", app_font(true))
	b.add_theme_font_size_override("font_size", 17)
	return b


func _flat_button(text: String, font_size: int) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, empty)
	b.add_theme_color_override("font_color", MUTED)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", BRAND_DEEP)
	b.add_theme_font_override("font", app_font(false))
	b.add_theme_font_size_override("font_size", font_size)
	return b


## Anuncio de la versión de pago: parte de la parodia.
func _ad_banner() -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color("#FFF7E0")
	st.border_color = Color("#F2D27A")
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", st)
	p.add_child(_lbl("ANUNCIO · Coleqtr PRO: alertas de precio, sin anuncios y el gráfico en morado. Solo $4.99 al mes (o 14 sobres).", 11, Color("#7A5B0B"), false, true))
	return p
