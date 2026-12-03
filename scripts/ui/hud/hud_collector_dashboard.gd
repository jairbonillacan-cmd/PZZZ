class_name HudCollectorDashboard
extends PanelContainer
## "Libreta" superior izquierda: efectivo grande, día, reputación, sobres, tendencia y meta fijada.

signal claim_feedback(message: String, ok: bool)
signal open_shipping_requested()
signal open_market_offers_requested()

var _cash_label: Label = null
var _day_chip: PanelContainer = null
var _rep_chip: PanelContainer = null
var _packs_chip: PanelContainer = null
var _trend_chip: PanelContainer = null
var _sandbox_tag: Label = null
var _goal_caption: Label = null
var _goal_label: Label = null
var _goal_bar: ProgressBar = null
var _goal_hint: Label = null
var _claim_btn: HudKeyButton = null
var _alerts_row: HFlowContainer = null
var _btn_alert_shipping: HudKeyButton = null
var _btn_alert_offers: HudKeyButton = null
var _delta_root: Control = null
var _pinned_milestone_id: String = ""
var _last_seen_cash_usd: float = -1.0


func _init() -> void:
	name = "CollectorDashboardPanel"
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	offset_left = 24.0
	offset_top = 22.0
	offset_right = 424.0
	offset_bottom = 22.0
	custom_minimum_size = Vector2(400.0, 0.0)
	add_theme_stylebox_override("panel", HudStyle.make_panel_style(UiPalette.PANEL, UiPalette.LINE, 1, 8, 16))
	_build()


func _build() -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	add_child(vb)

	# Efectivo (protagonista) + día a la derecha
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)

	var cash_col: VBoxContainer = VBoxContainer.new()
	cash_col.add_theme_constant_override("separation", 2)
	cash_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(cash_col)
	var cash_row: HBoxContainer = HBoxContainer.new()
	cash_row.add_theme_constant_override("separation", 8)
	cash_col.add_child(cash_row)
	cash_row.add_child(HudStyle.make_caption("Efectivo"))
	_sandbox_tag = HudStyle.make_caption("Sandbox", UiPalette.UV)
	_sandbox_tag.visible = false
	cash_row.add_child(_sandbox_tag)
	_cash_label = HudStyle.make_display("$0.00", 34, UiPalette.PAPER)
	_cash_label.name = "CollectorCashLabel"
	cash_col.add_child(_cash_label)

	_day_chip = HudStyle.make_stat_chip("Día", "1")
	_day_chip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(_day_chip)

	# Fila de datos secundarios
	var chips: HBoxContainer = HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	vb.add_child(chips)
	_packs_chip = HudStyle.make_stat_chip("Sobres", "0")
	chips.add_child(_packs_chip)
	_rep_chip = HudStyle.make_stat_chip("Rep", "0")
	chips.add_child(_rep_chip)
	_trend_chip = HudStyle.make_stat_chip("Hoy", "—", UiPalette.LAMP)
	_trend_chip.tooltip_text = "Elemento en tendencia: sus cartas valen más hoy en el mercado."
	_trend_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chips.add_child(_trend_chip)

	vb.add_child(HSeparator.new())

	# Meta fijada
	var goal_head: HBoxContainer = HBoxContainer.new()
	goal_head.add_theme_constant_override("separation", 8)
	vb.add_child(goal_head)
	_goal_caption = HudStyle.make_caption("Meta")
	goal_head.add_child(_goal_caption)
	_goal_label = HudStyle.make_label("", 14, UiPalette.PAPER_DIM, true, UiPalette.font_semibold())
	_goal_label.name = "CollectorGoalLabel"
	_goal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	goal_head.add_child(_goal_label)

	var goal_row: HBoxContainer = HBoxContainer.new()
	goal_row.add_theme_constant_override("separation", 10)
	vb.add_child(goal_row)
	_goal_bar = ProgressBar.new()
	_goal_bar.name = "CollectorGoalBar"
	_goal_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_goal_bar.custom_minimum_size = Vector2(0.0, 8.0)
	_goal_bar.min_value = 0.0
	_goal_bar.max_value = 1.0
	_goal_bar.show_percentage = false
	goal_row.add_child(_goal_bar)

	_claim_btn = HudKeyButton.new("", "Reclamar", "primary")
	_claim_btn.name = "BtnClaimPinnedGoal"
	_claim_btn.visible = false
	_claim_btn.pressed.connect(_on_claim_pressed)
	goal_row.add_child(_claim_btn)

	# Pista de las metas tutorial del primer día: qué tecla pulsar ahora.
	_goal_hint = HudStyle.make_label("", 13, UiPalette.LAMP, true)
	_goal_hint.name = "CollectorGoalHint"
	_goal_hint.visible = false
	vb.add_child(_goal_hint)

	# Píldoras de alerta accionables (lotes de slabs listos / ofertas pendientes)
	_alerts_row = HFlowContainer.new()
	_alerts_row.name = "CollectorAlertsRow"
	_alerts_row.add_theme_constant_override("h_separation", 6)
	_alerts_row.add_theme_constant_override("v_separation", 4)
	_alerts_row.visible = false
	vb.add_child(_alerts_row)

	_btn_alert_shipping = HudKeyButton.new("N", "📦 1 lote listo", "primary")
	_btn_alert_shipping.name = "BtnAlertReadyOrders"
	_btn_alert_shipping.visible = false
	_btn_alert_shipping.pressed.connect(func() -> void: open_shipping_requested.emit())
	_alerts_row.add_child(_btn_alert_shipping)

	_btn_alert_offers = HudKeyButton.new("M", "💬 1 oferta")
	_btn_alert_offers.name = "BtnAlertPendingOffers"
	_btn_alert_offers.visible = false
	_btn_alert_offers.pressed.connect(func() -> void: open_market_offers_requested.emit())
	_alerts_row.add_child(_btn_alert_offers)


## Capa de popups +/- efectivo como hermana del panel (sigue visible aunque el panel se oculte).
func create_delta_popup_root() -> Control:
	_delta_root = Control.new()
	_delta_root.name = "CashDeltaPopupRoot"
	_delta_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_delta_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_delta_root.position = Vector2(offset_left + 16.0, offset_top + 30.0)
	_delta_root.size = Vector2(380.0, 60.0)
	return _delta_root


func reset_cash_tracking() -> void:
	_last_seen_cash_usd = -1.0
	_pinned_milestone_id = ""
	if _delta_root != null:
		var is_hl: bool = HudStyle.is_headless()
		for i: int in range(_delta_root.get_child_count() - 1, -1, -1):
			var ch: Node = _delta_root.get_child(i)
			_delta_root.remove_child(ch)
			if is_hl:
				ch.free()
			else:
				ch.queue_free()


func sync_from_career(career: CareerManager) -> void:
	if career == null or career.profile == null:
		return
	var prof: PlayerProfile = career.profile
	var cur_cash: float = prof.cash_usd
	if _last_seen_cash_usd >= 0.0 and absf(cur_cash - _last_seen_cash_usd) >= 0.01:
		_spawn_cash_delta_popup(cur_cash - _last_seen_cash_usd)
	_last_seen_cash_usd = cur_cash

	_cash_label.text = "$%s" % _format_money(cur_cash)
	_sandbox_tag.visible = prof.sandbox_free_mode
	HudStyle.set_stat_chip_value(_day_chip, "%d · %s" % [prof.current_day, prof.get_weekday_name().substr(0, 3)])
	HudStyle.set_stat_chip_value(_packs_chip, "∞" if prof.sandbox_free_mode else str(prof.sealed_packs))
	HudStyle.set_stat_chip_value(_rep_chip, str(prof.reputation_points))

	var trend: Dictionary = career.get_daily_market_trend()
	var elem: String = HudStyle.translate_element_name(str(trend.get("hot_element", "fire")))
	var pct: int = roundi((float(trend.get("hot_bonus_mult", 1.12)) - 1.0) * 100.0)
	HudStyle.set_stat_chip_value(_trend_chip, "%s +%d%%" % [elem, pct], UiPalette.LAMP)

	var ready_ord: int = career.get_ready_grading_orders_count()
	var offers_cnt: int = career.buyer_offers.size()
	if _btn_alert_shipping != null:
		_btn_alert_shipping.visible = ready_ord > 0
		if ready_ord > 0:
			_btn_alert_shipping.set_label("📦 %d lote%s listo%s" % [ready_ord, "" if ready_ord == 1 else "s", "" if ready_ord == 1 else "s"])
	if _btn_alert_offers != null:
		_btn_alert_offers.visible = offers_cnt > 0
		if offers_cnt > 0:
			_btn_alert_offers.set_label("💬 %d oferta%s" % [offers_cnt, "" if offers_cnt == 1 else "s"])
	if _alerts_row != null:
		_alerts_row.visible = (ready_ord > 0 or offers_cnt > 0)

	var pinned: Dictionary = career.get_next_pinned_milestone()
	_pinned_milestone_id = str(pinned.get("id", ""))
	if pinned.is_empty():
		_goal_caption.text = "METAS"
		_goal_caption.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
		_goal_label.text = "Todas completadas"
		_goal_bar.value = 1.0
		_claim_btn.visible = false
		_goal_hint.visible = false
		reset_size()
		return

	var title: String = str(pinned.get("title", "Meta"))
	var cur_v: int = int(pinned.get("current_value", 0))
	var tgt_v: int = maxi(1, int(pinned.get("target", 1)))
	var can_claim: bool = bool(pinned.get("can_claim", false))
	var rew_cash: float = float(pinned.get("reward_cash_usd", 0.0))
	if can_claim:
		_goal_caption.text = "META LISTA"
		_goal_caption.add_theme_color_override("font_color", UiPalette.MINT)
		_goal_label.text = title
		_claim_btn.set_badge("+$%.0f" % rew_cash)
	else:
		_goal_caption.text = "META"
		_goal_caption.add_theme_color_override("font_color", UiPalette.PAPER_MUTED)
		_goal_label.text = "%s  %d/%d" % [title, cur_v, tgt_v]
	_goal_bar.value = clampf(float(pinned.get("progress_ratio", 0.0)), 0.0, 1.0)
	_claim_btn.visible = can_claim
	var hint: String = str(pinned.get("hint", ""))
	_goal_hint.text = "→ " + hint if not hint.is_empty() else ""
	_goal_hint.visible = not hint.is_empty() and not can_claim
	reset_size()


func _format_money(v: float) -> String:
	var whole: int = int(floorf(absf(v)))
	var cents: int = roundi((absf(v) - float(whole)) * 100.0)
	if cents >= 100:
		whole += 1
		cents -= 100
	var digits: String = str(whole)
	var grouped: String = ""
	var count: int = 0
	for i: int in range(digits.length() - 1, -1, -1):
		grouped = digits[i] + grouped
		count += 1
		if count % 3 == 0 and i > 0:
			grouped = "," + grouped
	return "%s%s.%02d" % ["-" if v < 0.0 else "", grouped, cents]


func _on_claim_pressed() -> void:
	if _pinned_milestone_id.is_empty():
		return
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.claim_milestone(_pinned_milestone_id)
	var msg: String = str(res.get("reason", ""))
	if not msg.is_empty():
		claim_feedback.emit(msg, bool(res.get("ok", false)))


func _spawn_cash_delta_popup(delta_usd: float) -> void:
	if _delta_root == null or HudStyle.is_headless() or not is_inside_tree():
		return
	var is_pos: bool = delta_usd >= 0.0
	var txt: String = ("+$%s" if is_pos else "−$%s") % _format_money(absf(delta_usd))
	var lbl: Label = HudStyle.make_label(txt, 20, UiPalette.MINT if is_pos else UiPalette.BRICK, true, UiPalette.font_bold())
	lbl.add_theme_color_override("font_outline_color", UiPalette.INK)
	lbl.add_theme_constant_override("outline_size", 6)
	var stack_idx: int = mini(_delta_root.get_child_count(), 3)
	var base_y: float = 14.0 + float(stack_idx) * 24.0
	lbl.position = Vector2(_cash_label.get_combined_minimum_size().x + 16.0, base_y)
	_delta_root.add_child(lbl)

	var tw: Tween = lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", base_y - 24.0, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.9).set_delay(0.45)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(lbl):
			lbl.queue_free()
	)
