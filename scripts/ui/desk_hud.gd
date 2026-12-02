class_name DeskHUD
extends CanvasLayer
## Interfaz del estudio nocturno. Orquesta modales y widgets de scripts/ui/hud/ con el sistema "Mesa de Tasación":
##   arriba-izq  libreta (efectivo, día, metas)      arriba-der  avisos
##   centro      retícula + aviso de interacción     der.        riel de herramientas / reporte de gradeo
##   abajo       contexto + barra de acciones (cambia según estación, inspección, apertura de sobre)

@export var player_path: NodePath = ^"../Player"
@export var card_inspection_path: NodePath = ^"../DeskStation/CardInspectionRig"
@export var card_showcase_path: NodePath = ^"../DeskStation/CardShowcase"
@export var pack_opening_path: NodePath = ^"../DeskStation/PackOpeningRig"
@export var trophy_shelf_path: NodePath = ^"../DeskStation/TrophyShelfRig"
@export var convention_booth_path: NodePath = ^"../RoomGeometry/StudioDecor/ConventionBoothRig"

const CONTEXT_CLEARANCE_DEFAULT: float = 104.0
const CONTEXT_CLEARANCE_INSPECT: float = 196.0
const CONTEXT_CLEARANCE_RIP: float = 120.0

@onready var _reticle: ColorRect = $Reticle
@onready var _centering_guide: CenteringGuideOverlay = $CenteringGuideOverlay

# Escena / mundo
var _player: HybridPlayerController = null
var _card_inspection: CardInspectionController = null
var _card_showcase: DeskCardShowcase = null
var _pack_opening: PackOpeningController = null
var _trophy_shelf: TrophyShelfController = null
var _convention_booth: ConventionBoothBuilder = null

# Modales
var _settings_modal: PauseSettingsModal = null
var _binder_modal: CollectionBinderModal = null
var _merchant_modal: MerchantHubModal = null
var _shipping_modal: ShippingStationModal = null
var _convention_modal: ConventionHUDModal = null
var _main_menu: MainMenuOverlay = null
var _pack_summary: PackSummaryOverlay = null

# Widgets (scripts/ui/hud/)
var _ledger: HudCollectorDashboard = null
var _context: HudContextLine = null
var _legend: HudControlsLegend = null
var _prompt: HudInteractionPrompt = null
var _station_bar: HudActionBar = null
var _inspect_bar: HudActionBar = null
var _tool_rail: HudToolRail = null
var _report: HudGradingReport = null
var _toasts: HudToastStack = null
var _loupe_panel: HudLoupePanel = null
var _hover_tag: HudFloatingCardTag = null
var _pack_rip_bar: HudPackRipBar = null
var _pull_banner: HudPullBanner = null
var _grader_bar: HudGraderSelectorBar = null
var _prospect_bar: HudProspectBar = null
var _fps_label: Label = null
var _phone: HudPhone = null
var _phone_target_override: CardInstance = null
var _phone_target_context: String = ""
var _last_hover_payload: Dictionary = {}
var _reticle_painter: HudReticlePainter = HudReticlePainter.new()

# Estado
var _is_in_station: bool = false
var _is_inspecting: bool = false
var _is_pack_ripping: bool = false
var _is_prospect_preview: bool = false
var _is_card_slabbed: bool = false
var _active_prospect_id: String = ""
var _active_prospect_context: String = ""
var _return_modal_after_prospect: String = ""
var _entered_station_for_prospect: bool = false
var _selected_company_code: String = "PCA"
var _selected_company_fee: float = 15.0
var _station_view_name: String = "General"
var _last_summary: String = ""
var _fps_accum: float = 0.0


func _ready() -> void:
	_player = get_node_or_null(player_path) as HybridPlayerController
	_card_inspection = get_node_or_null(card_inspection_path) as CardInspectionController
	_card_showcase = get_node_or_null(card_showcase_path) as DeskCardShowcase
	_pack_opening = get_node_or_null(pack_opening_path) as PackOpeningController
	_trophy_shelf = get_node_or_null(trophy_shelf_path) as TrophyShelfController
	_convention_booth = get_node_or_null(convention_booth_path) as ConventionBoothBuilder

	_setup_runtime_widgets()
	_connect_game_events()

	_on_interaction_prompt_changed("", false)
	_on_station_mode_changed(false, "General")
	_on_inspection_state_changed(false, "raw", false, false)
	_on_grading_report_closed()
	_sync_fps_visibility()
	_sync_career_status()
	if not HudStyle.is_headless() and _main_menu != null:
		call_deferred("open_main_menu")


func open_main_menu() -> void:
	if _main_menu != null:
		_main_menu.open_menu()
		_refresh_contextual_bars()


func close_main_menu() -> void:
	if _main_menu != null:
		_main_menu.close_menu()
		_refresh_contextual_bars()


func get_main_menu() -> MainMenuOverlay:
	return _main_menu


func get_pack_summary_overlay() -> PackSummaryOverlay:
	return _pack_summary


func push_toast(message: String, accent: Color = HudStyle.COLOR_INFO) -> void:
	if _toasts != null:
		_toasts.push(message, accent)


func _push_result_toast(res: Dictionary, ok_color: Color = HudStyle.COLOR_OK) -> void:
	var msg: String = str(res.get("reason", ""))
	if not msg.is_empty():
		push_toast(msg, HudStyle.result_color(bool(res.get("ok", false)), ok_color))


func _process(delta: float) -> void:
	var needs_fps: bool = _fps_label != null and _fps_label.visible
	var needs_reticle: bool = _reticle != null and _reticle.visible
	var needs_hover_tag: bool = _is_hover_tag_tracking()
	if not needs_fps and not needs_reticle and not needs_hover_tag:
		set_process(false)
		return

	if needs_hover_tag:
		_hover_tag.update_screen_position()

	if needs_fps:
		_fps_accum += delta
		if _fps_accum >= 0.25:
			_fps_accum = 0.0
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()

	if needs_reticle:
		var target_hover: float = 1.0 if (_prompt != null and _prompt.visible) else 0.0
		var target_focus: float = _player.get_focus_weight() if _player != null else 0.0
		if _reticle_painter.step(delta, target_hover, target_focus):
			_reticle.queue_redraw()


# ---------------------------------------------------------------------------
# Construcción
# ---------------------------------------------------------------------------

func _setup_runtime_widgets() -> void:
	if _reticle != null:
		_reticle.color = Color(0.0, 0.0, 0.0, 0.0)
		_reticle.offset_left = -18.0
		_reticle.offset_top = -18.0
		_reticle.offset_right = 18.0
		_reticle.offset_bottom = 18.0
		if not _reticle.draw.is_connected(_on_reticle_draw):
			_reticle.draw.connect(_on_reticle_draw)
		_reticle.queue_redraw()

	_build_hud_widgets()
	_build_station_bar()
	_build_inspection_controls()
	_build_modals()

	for top_modal: Control in [_binder_modal, _merchant_modal, _shipping_modal, _convention_modal, _settings_modal, _pack_summary, _main_menu]:
		if top_modal != null:
			move_child(top_modal, get_child_count() - 1)

	# El cel va por encima de todo menos del menú principal.
	_phone = HudPhone.new()
	_phone.app.scanned.connect(_on_phone_scanned)
	_phone.close_requested.connect(func() -> void:
		if _player != null:
			_player.set_phone_open(false)
		elif _phone != null:
			_on_phone_toggled(false)
	)
	add_child(_phone)
	move_child(_main_menu, get_child_count() - 1)
	_apply_studio_theme()


func _build_hud_widgets() -> void:
	_ledger = HudCollectorDashboard.new()
	_ledger.claim_feedback.connect(func(msg: String, ok: bool) -> void:
		push_toast(msg, HudStyle.result_color(ok, HudStyle.COLOR_GOLD))
	)
	add_child(_ledger)
	add_child(_ledger.create_delta_popup_root())

	_context = HudContextLine.new()
	add_child(_context)

	_legend = HudControlsLegend.new()
	var legend_entries: Array[Array] = [
		["W A S D", "Moverse"],
		["E", "Interactuar"],
		["B", "Álbum"],
		["M", "Mercado"],
		["N", "Envíos"],
		["O", "Ajustes"],
		["Tab", "Cel"],
	]
	_legend.set_entries(legend_entries)
	add_child(_legend)

	_prompt = HudInteractionPrompt.new()
	add_child(_prompt)

	_loupe_panel = HudLoupePanel.new()
	add_child(_loupe_panel)

	_toasts = HudToastStack.new()
	add_child(_toasts)

	_hover_tag = HudFloatingCardTag.new()
	add_child(_hover_tag)

	_pack_rip_bar = HudPackRipBar.new()
	_pack_rip_bar.bind_pack_opening(_pack_opening)
	add_child(_pack_rip_bar)

	_pull_banner = HudPullBanner.new()
	add_child(_pull_banner)

	_report = HudGradingReport.new()
	_report.close_requested.connect(_on_grading_report_closed)
	add_child(_report)

	_fps_label = HudStyle.make_label("", UiPalette.FS_CAPTION, UiPalette.PAPER_MUTED, true, UiPalette.font_caption())
	_fps_label.name = "FpsCounterLabel"
	_fps_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_fps_label.offset_left = -120.0
	_fps_label.offset_top = -30.0
	_fps_label.offset_right = -16.0
	_fps_label.offset_bottom = -10.0
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.visible = false
	add_child(_fps_label)


func _build_station_bar() -> void:
	_station_bar = HudActionBar.new("StationBar")
	_station_bar.add_action("open_pack", "P", "Abrir sobre", _on_btn_open_pack_pressed, "primary")
	_station_bar.add_action("pack_set", "", "Set", _on_btn_pack_set_pressed)
	_station_bar.add_separator()
	_station_bar.add_action("view_overview", "1", "General", _on_btn_overview_pressed, "quiet")
	_station_bar.add_action("view_mat", "2", "Tapete", _on_btn_mat_pressed, "quiet")
	_station_bar.add_action("view_shelf", "3", "Repisa", _on_btn_shelf_pressed, "quiet")
	_station_bar.add_separator()
	_station_bar.add_action("lamp", "L", "Lámpara", _on_btn_lamp_pressed, "quiet")
	_station_bar.add_action("deal", "R", "Repartir", _on_btn_deal_sample_pressed, "quiet")
	_station_bar.add_separator()
	_station_bar.add_action("binder", "B", "Álbum", func() -> void:
		if _player != null:
			_player.set_binder_open(true)
	)
	_station_bar.add_action("market", "M", "Mercado", func() -> void:
		if _player != null:
			_player.set_market_open(true)
	)
	_station_bar.add_action("shipping", "N", "Envíos", func() -> void:
		if _player != null:
			_player.set_shipping_open(true)
	)
	_station_bar.add_action("phone", "Tab", "Cel", _toggle_phone, "quiet")
	_station_bar.add_separator()
	_station_bar.add_action("settings", "O", "Ajustes", func() -> void:
		if _player != null:
			_player.set_settings_open(true)
	, "quiet")
	_station_bar.add_action("exit", "Esc", "Levantarse", _on_btn_exit_pressed, "quiet")
	add_child(_station_bar)


func _build_inspection_controls() -> void:
	# Riel derecho: mirar la carta
	_tool_rail = HudToolRail.new()
	_tool_rail.add_tool("flip", "V", "Voltear", _on_btn_inspect_flip_pressed)
	_tool_rail.add_tool("zoom", "Z", "Zoom macro", _on_btn_inspect_zoom_pressed)
	_tool_rail.add_tool("corner", "C", "Esquinas", _on_btn_inspect_corner_pressed)
	_tool_rail.add_tool("guide", "G", "Guía de centrado", _on_btn_inspect_guide_pressed)
	_tool_rail.add_tool("phone", "Tab", "Precio (Coleqtr)", _toggle_phone)
	_tool_rail.add_separator()
	_tool_rail.add_tool("lamp", "L", "Lámpara", _on_btn_lamp_pressed)
	var uv: HudKeyButton = _tool_rail.add_tool("uv", "U", "Luz UV", _on_btn_uv_pressed)
	uv.toggle_mode = true
	_tool_rail.add_separator()
	_tool_rail.add_tool("sleeve", "X", "Funda", _on_btn_inspect_sleeve_pressed)
	_tool_rail.add_tool("toploader", "T", "Toploader", _on_btn_inspect_toploader_pressed)
	_tool_rail.add_tool("shelf", "H", "A la repisa", _on_btn_inspect_shelf_pressed)
	var clean: HudKeyButton = _tool_rail.add_tool("clean", "", "Limpiar polvo", _on_btn_inspect_clean_pressed)
	clean.visible = false
	var crack: HudKeyButton = _tool_rail.add_tool("crack", "Y", "Abrir slab", _on_btn_inspect_crack_pressed)
	crack.visible = false
	add_child(_tool_rail)

	# Barra inferior: decidir qué hacer con la carta
	_inspect_bar = HudActionBar.new("InspectionBar")
	_inspect_bar.add_action("grade", "K", "Gradear", _on_btn_inspect_grade_pressed, "primary")
	_inspect_bar.add_action("quick_list", "I", "Publicar", _on_btn_inspect_quick_list_pressed)
	_inspect_bar.add_action("stow", "B", "Al álbum", func() -> void:
		if _card_inspection != null:
			_card_inspection.stow_inspected_card_to_collection()
	)
	_inspect_bar.add_separator()
	_inspect_bar.add_action("back", "Esc", "Volver", _on_btn_inspect_back_pressed, "quiet")
	add_child(_inspect_bar)

	_grader_bar = HudGraderSelectorBar.new()
	_grader_bar.company_selected.connect(func(code: String) -> void:
		if _card_inspection != null:
			_card_inspection.set_selected_company(code)
	)
	add_child(_grader_bar)
	_grader_bar.set_selected(_selected_company_code)

	_prospect_bar = HudProspectBar.new()
	_prospect_bar.flip_requested.connect(_on_btn_inspect_flip_pressed)
	_prospect_bar.zoom_requested.connect(_on_btn_inspect_zoom_pressed)
	_prospect_bar.corner_requested.connect(_on_btn_inspect_corner_pressed)
	_prospect_bar.guide_requested.connect(_on_btn_inspect_guide_pressed)
	_prospect_bar.lamp_requested.connect(_on_btn_lamp_pressed)
	_prospect_bar.uv_requested.connect(_on_btn_uv_pressed)
	_prospect_bar.buy_requested.connect(_on_btn_prospect_buy_pressed)
	_prospect_bar.back_requested.connect(_on_btn_inspect_back_pressed)
	add_child(_prospect_bar)


func _build_modals() -> void:
	_settings_modal = PauseSettingsModal.new()
	_settings_modal.resume_requested.connect(func() -> void:
		if _player != null:
			_player.set_settings_open(false)
	)
	_settings_modal.career_reset_requested.connect(_on_career_reset_requested)
	_settings_modal.main_menu_requested.connect(_on_pause_main_menu_requested)
	add_child(_settings_modal)

	_binder_modal = CollectionBinderModal.new()
	_binder_modal.close_requested.connect(func() -> void:
		if _player != null:
			_player.set_binder_open(false)
	)
	_binder_modal.pull_to_mat_requested.connect(_on_binder_pull_to_mat)
	_binder_modal.pull_to_shelf_requested.connect(_on_binder_pull_to_shelf)
	_binder_modal.stow_card_requested.connect(_on_binder_stow_card)
	_binder_modal.stow_all_mat_requested.connect(_on_binder_stow_all_mat)
	_binder_modal.send_to_grading_requested.connect(_on_binder_send_to_grading)
	_binder_modal.open_in_market_requested.connect(_on_binder_open_in_market)
	_binder_modal.slab_cracked.connect(_on_binder_slab_cracked)
	_binder_modal.bulk_action_feedback.connect(func(msg: String, ok: bool) -> void:
		if not msg.is_empty():
			push_toast(msg, HudStyle.result_color(ok))
	)
	_binder_modal.playmat_cards_mutated.connect(_refresh_playmat_card_protections)
	_binder_modal.scan_price_requested.connect(_on_binder_scan_price)
	add_child(_binder_modal)

	_merchant_modal = MerchantHubModal.new()
	_merchant_modal.close_requested.connect(func() -> void:
		if _player != null:
			_player.set_market_open(false)
	)
	_merchant_modal.inspect_prospect_requested.connect(_on_inspect_market_prospect)
	_merchant_modal.inspect_auction_card_requested.connect(_on_inspect_auction_card)
	_merchant_modal.advance_day_requested.connect(_on_modal_advance_day_requested)
	_merchant_modal.milestone_claimed_feedback.connect(func(msg: String) -> void: push_toast(msg, HudStyle.COLOR_GOLD))
	add_child(_merchant_modal)

	_shipping_modal = ShippingStationModal.new()
	_shipping_modal.close_requested.connect(func() -> void:
		if _player != null:
			_player.set_shipping_open(false)
	)
	_shipping_modal.pull_to_mat_requested.connect(_on_binder_pull_to_mat)
	_shipping_modal.pull_to_shelf_requested.connect(_on_binder_pull_to_shelf)
	_shipping_modal.advance_day_requested.connect(_on_modal_advance_day_requested)
	_shipping_modal.playmat_cards_mutated.connect(_refresh_playmat_card_protections)
	add_child(_shipping_modal)

	_convention_modal = ConventionHUDModal.new()
	_convention_modal.close_requested.connect(func() -> void:
		if _player != null:
			_player.set_convention_open(false)
	)
	_convention_modal.convention_started.connect(_on_convention_started)
	_convention_modal.convention_card_removed.connect(_on_convention_card_removed)
	_convention_modal.convention_ended.connect(_on_convention_ended)
	_convention_modal.showcase_target_highlighted.connect(_on_convention_target_highlighted)
	_convention_modal.inspect_convention_card_requested.connect(_on_inspect_convention_card)
	_convention_modal.neighbor_booth_focus_requested.connect(_on_convention_neighbor_focus)
	_convention_modal.advance_day_only_requested.connect(_on_modal_advance_day_requested)
	_convention_modal.check_price_requested.connect(func(card: CardInstance, ctx: String) -> void:
		open_phone_for_card(card, ctx, true)
	)
	add_child(_convention_modal)

	_pack_summary = PackSummaryOverlay.new()
	_pack_summary.close_requested.connect(_refresh_contextual_bars)
	_pack_summary.open_next_pack_requested.connect(_on_btn_open_pack_pressed)
	_pack_summary.cycle_set_requested.connect(_on_btn_pack_set_pressed)
	_pack_summary.inspect_pulled_card_requested.connect(_on_pack_summary_inspect_card)
	_pack_summary.auto_sleeve_hits_requested.connect(_on_pack_summary_auto_sleeve)
	_pack_summary.sell_pack_dupes_requested.connect(_on_pack_summary_sell_dupes)
	add_child(_pack_summary)

	_main_menu = MainMenuOverlay.new()
	_main_menu.slot_selected.connect(_on_main_menu_slot_selected)
	_main_menu.slot_deleted.connect(_on_main_menu_slot_deleted)
	_main_menu.settings_requested.connect(func() -> void:
		close_main_menu()
		if _player != null:
			_player.set_settings_open(true)
	)
	_main_menu.menu_closed.connect(_refresh_contextual_bars)
	add_child(_main_menu)


func _apply_studio_theme() -> void:
	var th: Theme = StudioThemeBuilder.get_theme()
	for child: Node in get_children():
		if child is Control and child != _reticle and child != _centering_guide:
			(child as Control).theme = th


func _connect_game_events() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events == null:
		return
	events.connect("interaction_prompt_changed", _on_interaction_prompt_changed)
	events.connect("station_mode_changed", _on_station_mode_changed)
	events.connect("lamp_mode_changed", _on_lamp_mode_changed)
	events.connect("card_summary_changed", _on_card_summary_changed)
	events.connect("inspection_state_changed", _on_inspection_state_changed)
	events.connect("grading_report_ready", _on_grading_report_ready)
	events.connect("grading_report_closed", _on_grading_report_closed)
	events.connect("settings_changed", _sync_fps_visibility)
	events.connect("settings_modal_toggled", _on_settings_modal_toggled)
	events.connect("grader_selection_changed", _on_grader_selection_changed)
	events.connect("career_state_changed", _sync_career_status)
	events.connect("binder_modal_toggled", _on_binder_modal_toggled)
	var optional_handlers: Dictionary = {
		"market_modal_toggled": _on_market_modal_toggled,
		"shipping_modal_toggled": _on_shipping_modal_toggled,
		"convention_modal_toggled": _on_convention_modal_toggled,
		"day_advanced": _on_day_advanced,
		"prospect_preview_state_changed": _on_prospect_preview_state_changed,
		"loupe_telemetry_changed": _on_loupe_telemetry_changed,
		"uv_mode_changed": _on_uv_mode_changed,
		"pack_opening_state_changed": _on_pack_opening_state_changed,
		"pack_card_revealed": _on_pack_card_revealed,
		"pack_completed_summary": _on_pack_completed_summary,
		"card_hover_telemetry_changed": _on_card_hover_telemetry_changed,
		"phone_toggled": _on_phone_toggled,
		"price_scanned": _on_price_scanned,
	}
	for sig_name: Variant in optional_handlers.keys():
		if events.has_signal(str(sig_name)):
			var handler: Callable = optional_handlers[sig_name]
			events.connect(str(sig_name), handler)


# ---------------------------------------------------------------------------
# Visibilidad global
# ---------------------------------------------------------------------------

func _sync_fps_visibility() -> void:
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	var show_fps: bool = app_settings != null and app_settings.show_fps_counter
	if _fps_label != null:
		_fps_label.visible = show_fps
		if show_fps:
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	_sync_process_state()


func _is_hover_tag_tracking() -> bool:
	return _hover_tag != null and _hover_tag.is_tracking()


func _sync_process_state() -> void:
	if HudStyle.is_headless():
		set_process(false)
		return
	var show_fps: bool = _fps_label != null and _fps_label.visible
	var show_reticle: bool = _reticle != null and _reticle.visible
	set_process(show_fps or show_reticle or _is_hover_tag_tracking())


func _on_reticle_draw() -> void:
	if _reticle != null:
		_reticle_painter.draw(_reticle)


## Modales que cubren toda la pantalla (la convención se trata aparte porque deja ver la escena 3D).
func _is_full_modal_visible() -> bool:
	for m: Control in [_main_menu, _pack_summary, _settings_modal, _binder_modal, _merchant_modal, _shipping_modal]:
		if m != null and m.visible:
			return true
	return false


func _is_any_modal_visible() -> bool:
	return _is_full_modal_visible() or (_convention_modal != null and _convention_modal.visible)


func _refresh_reticle_visibility() -> void:
	if _reticle == null:
		return
	var full_modal_open: bool = _is_full_modal_visible()
	var conv_open: bool = _convention_modal != null and _convention_modal.visible
	var any_modal_open: bool = full_modal_open or conv_open
	var menu_open: bool = _main_menu != null and _main_menu.visible
	var report_open: bool = _report != null and _report.visible
	var phone_open: bool = _phone != null and _phone.is_open

	if _toasts != null:
		_toasts.visible = not full_modal_open
	if _ledger != null:
		_ledger.visible = not any_modal_open and not menu_open
	if _hover_tag != null:
		var allow_hover_tag: bool = _hover_tag.hover_active and _is_in_station and (not _is_inspecting) and (not _is_pack_ripping) and (not any_modal_open)
		_hover_tag.set_hud_allowed(allow_hover_tag)
	if _context != null:
		_context.visible = _is_in_station and not any_modal_open
	if _legend != null:
		_legend.visible = (not _is_in_station) and (not any_modal_open)
	if _tool_rail != null:
		_tool_rail.visible = _is_in_station and _is_inspecting and not _is_prospect_preview and not report_open and not any_modal_open and not phone_open
	if _legend != null and phone_open:
		_legend.visible = false
	_reticle.visible = (not _is_in_station) and (not any_modal_open) and (not phone_open)
	if _prompt != null and not _reticle.visible:
		_prompt.visible = false
	if _reticle.visible:
		_reticle.queue_redraw()
	_sync_process_state()


func _refresh_contextual_bars() -> void:
	var modal_open: bool = _is_any_modal_visible()
	_station_bar.visible = _is_in_station and not _is_inspecting and not _is_pack_ripping and not modal_open
	_inspect_bar.visible = _is_in_station and _is_inspecting and not _is_prospect_preview and not modal_open
	_pack_rip_bar.visible = _is_in_station and _is_pack_ripping and not modal_open
	_prospect_bar.visible = _is_in_station and _is_inspecting and _is_prospect_preview and not modal_open
	_grader_bar.visible = _is_in_station and _is_inspecting and not _is_card_slabbed and not _is_prospect_preview and not modal_open

	var clearance: float = CONTEXT_CLEARANCE_DEFAULT
	if _grader_bar.visible:
		clearance = CONTEXT_CLEARANCE_INSPECT
	elif _pack_rip_bar.visible:
		clearance = CONTEXT_CLEARANCE_RIP
	_context.set_bottom_clearance(clearance)

	if _is_pack_ripping:
		_context.set_where("Abriendo sobre")
	elif _is_inspecting:
		# La pista ya nombra la carta ("Inspección 360° (Carta — RAW)"): no repetir el rótulo.
		_context.set_where("")
	else:
		_context.set_where("Estación · %s" % _station_view_name)
	_apply_context_hint()
	_refresh_reticle_visibility()


# ---------------------------------------------------------------------------
# Modales
# ---------------------------------------------------------------------------

func _on_settings_modal_toggled(is_open: bool) -> void:
	if _settings_modal == null:
		return
	if is_open:
		_settings_modal.open_modal()
	else:
		_settings_modal.close_modal()
	_refresh_contextual_bars()


func _on_binder_modal_toggled(is_open: bool) -> void:
	if _binder_modal == null:
		return
	if is_open:
		_binder_modal.open_modal()
	else:
		_binder_modal.close_modal()
	_refresh_contextual_bars()


func _on_market_modal_toggled(is_open: bool) -> void:
	if _merchant_modal == null:
		return
	if is_open:
		_merchant_modal.open_modal()
	else:
		_merchant_modal.close_modal()
	_refresh_contextual_bars()


func _on_shipping_modal_toggled(is_open: bool) -> void:
	if _shipping_modal == null:
		return
	if is_open:
		_shipping_modal.open_modal()
	else:
		_shipping_modal.close_modal()
	_refresh_contextual_bars()


func _on_convention_modal_toggled(is_open: bool) -> void:
	if _convention_modal == null:
		return
	if is_open:
		_convention_modal.open_modal()
		if _convention_modal.is_live_show_active():
			var booth: ConventionBoothBuilder = _get_convention_booth()
			if booth != null and not booth.visible:
				var career_c: CareerManager = _get_career()
				if career_c != null:
					var raw_uids: Variant = career_c.active_convention.get("showcase_uids", [])
					if raw_uids is Array and not (raw_uids as Array).is_empty():
						var live_uids: Array[String] = []
						for u_v: Variant in (raw_uids as Array):
							live_uids.append(str(u_v))
						booth.populate_showcase(live_uids)
			if _player != null and booth != null:
				var nb_idx: int = _convention_modal.get_exploring_neighbor_idx()
				if nb_idx >= 0:
					_player.enter_convention_camera(booth.get_neighbor_camera_anchor(nb_idx))
				else:
					_player.enter_convention_camera(booth.get_camera_anchor())
	else:
		_convention_modal.close_modal()
		if _player != null:
			_player.exit_convention_camera()
		var booth_c: ConventionBoothBuilder = _get_convention_booth()
		if booth_c != null and not _convention_modal.is_live_show_active():
			booth_c.clear_showcase()
			booth_c.visible = false
	_refresh_contextual_bars()


func _on_pause_main_menu_requested() -> void:
	if _player != null:
		_player.set_settings_open(false)
	open_main_menu()


func _reset_transient_session_ui() -> void:
	if _card_inspection != null and _card_inspection.is_active():
		_card_inspection.end_inspection(true)
	if _pack_opening != null and _pack_opening.is_active():
		_pack_opening.finish_remaining_to_mat_instant()
	if _pack_summary != null and _pack_summary.visible:
		_pack_summary.close_summary()
	_phone_target_override = null
	_phone_target_context = ""
	if _player != null and _player.is_phone_open():
		_player.set_phone_open(false)
	if _phone != null:
		if _phone.is_open:
			_phone.close_phone()
		if _phone.app != null:
			_phone.app.reset_state()
	if _player != null:
		if _player.is_binder_open():
			_player.set_binder_open(false)
		if _player.is_market_open():
			_player.set_market_open(false)
		if _player.is_shipping_open():
			_player.set_shipping_open(false)
		if _player.is_convention_open():
			_player.set_convention_open(false)
		_player.exit_convention_camera()
	if _shipping_modal != null:
		_shipping_modal.reset_state()
	if _convention_modal != null:
		_convention_modal.reset_state()
	var booth: ConventionBoothBuilder = _get_convention_booth()
	if booth != null:
		booth.clear_showcase()
		booth.visible = false
	if _ledger != null:
		_ledger.reset_cash_tracking()
	_last_hover_payload.clear()
	if _hover_tag != null:
		_hover_tag.apply_hover(false, {})
	_on_grading_report_closed()


func _on_main_menu_slot_selected(slot_index: int, start_fresh: bool, sandbox_mode: bool) -> void:
	var career: CareerManager = _get_career()
	_reset_transient_session_ui()
	if career != null:
		career.switch_save_slot(slot_index, start_fresh)
		if start_fresh:
			career.set_sandbox_free_mode(sandbox_mode)
	if _card_showcase != null:
		_card_showcase.reload_from_active_career()
	if _trophy_shelf != null:
		_trophy_shelf.restore_from_career()
	close_main_menu()
	_sync_career_status()
	var day: int = career.profile.current_day if (career != null and career.profile != null) else 1
	push_toast("Ranura %d cargada · Día %d" % [slot_index, day], HudStyle.COLOR_GOLD)


func _on_main_menu_slot_deleted(slot_index: int) -> void:
	var career: CareerManager = _get_career()
	if career != null and career.active_slot == slot_index:
		_reset_transient_session_ui()
		if _trophy_shelf != null:
			_trophy_shelf.restore_from_career()
		if _card_showcase != null:
			_card_showcase.reload_from_active_career()
		_sync_career_status()


func _on_career_reset_requested() -> void:
	var career: CareerManager = _get_career()
	_reset_transient_session_ui()
	if _trophy_shelf != null:
		var displayed: Array[Card3D] = _trophy_shelf.get_displayed_cards()
		for c: Card3D in displayed:
			if c != null and c.card_inst != null:
				_trophy_shelf.remove_and_free_card_by_uid(c.card_inst.instance_uid)
	if career != null:
		career.reset_career(true)
	if _card_showcase != null:
		_card_showcase.spawn_initial_showcase()
	if _player != null:
		_player.set_settings_open(false)
	_sync_career_status()


# ---------------------------------------------------------------------------
# Carrera / estado general
# ---------------------------------------------------------------------------

func _get_career() -> CareerManager:
	return get_node_or_null("/root/CareerData") as CareerManager


func _on_day_advanced(new_day: int, weekday_name: String, arrived_orders: int, new_offers: int) -> void:
	if arrived_orders > 0:
		push_toast("Llegaron %d paquete(s) de slabs. Ábrelos en Envíos (N)." % arrived_orders, HudStyle.COLOR_GOLD)
	if new_offers > 0:
		push_toast("%d oferta(s) nueva(s) de compradores en el Mercado (M)." % new_offers, HudStyle.COLOR_OK)
	if arrived_orders == 0 and new_offers == 0:
		push_toast("Día %d · %s. Hay cartas Raw nuevas en el Mercado (M)." % [new_day, weekday_name], HudStyle.COLOR_INFO)
	_sync_career_status()


func _on_modal_advance_day_requested() -> void:
	var career: CareerManager = _get_career()
	if career != null:
		career.advance_day()


func _sync_career_status() -> void:
	var career: CareerManager = _get_career()
	if career == null or career.profile == null:
		return
	var sandbox: bool = career.profile.sandbox_free_mode
	var cur_sid: String = career.get_selected_pack_set_id()
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	var cur_code: String = str(card_db.call("get_set_code", cur_sid)) if (card_db != null and card_db.has_method("get_set_code")) else "GPR"
	var cur_cnt: int = career.profile.get_packs_for_set(cur_sid)
	var dupes_cnt: int = int(career.preview_duplicate_bulk(8.0).get("count", 0))
	var dex_pct: float = float(career.get_set_dex_progress(cur_sid).get("completion_pct", 0.0))

	_station_bar.get_action("open_pack").set_badge("∞" if sandbox else "×%d" % cur_cnt)
	_station_bar.get_action("open_pack").disabled = (not sandbox) and cur_cnt <= 0
	_station_bar.get_action("pack_set").set_label("Set %s" % cur_code)
	_station_bar.get_action("deal").set_label("Muestra" if sandbox else "Repartir")
	_station_bar.get_action("binder").set_badge(
		"%.0f%% · %d rep." % [dex_pct, dupes_cnt] if dupes_cnt > 0 else "%.0f%%" % dex_pct
	)
	var m_alerts: int = career.buyer_offers.size() + career.get_claimable_milestones_count()
	_station_bar.get_action("market").set_badge("● %d" % m_alerts if m_alerts > 0 else "", UiPalette.LAMP if m_alerts > 0 else Color(0, 0, 0, 0))
	var r_cnt: int = career.get_ready_grading_orders_count()
	_station_bar.get_action("shipping").set_badge("● %d" % r_cnt if r_cnt > 0 else "", UiPalette.LAMP if r_cnt > 0 else Color(0, 0, 0, 0))

	if _ledger != null:
		_ledger.sync_from_career(career)
	if _binder_modal != null and _binder_modal.visible:
		_binder_modal.refresh_view()
	if _merchant_modal != null and _merchant_modal.visible:
		_merchant_modal.refresh_view()
	if _shipping_modal != null and _shipping_modal.visible:
		_shipping_modal.refresh_view()
	if _convention_modal != null and _convention_modal.visible:
		_convention_modal.refresh_view()
	if _grader_bar != null:
		_grader_bar.sync_fees(career)
	if not _is_card_slabbed:
		_sync_grade_button()


func _on_btn_pack_set_pressed() -> void:
	var career: CareerManager = _get_career()
	if career == null:
		return
	var next_sid: String = career.cycle_selected_pack_set()
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	var set_name: String = str(card_db.call("get_set_display_name", next_sid)) if (card_db != null and card_db.has_method("get_set_display_name")) else next_sid
	var cnt: int = career.profile.get_packs_for_set(next_sid)
	push_toast("Sobre activo: %s (%d en la caja)" % [set_name, cnt], HudStyle.COLOR_INFO)
	_sync_career_status()


# ---------------------------------------------------------------------------
# Álbum / tapete / repisa
# ---------------------------------------------------------------------------

func _refresh_binder_if_open() -> void:
	if _binder_modal != null and _binder_modal.visible:
		_binder_modal.refresh_view()


func _on_binder_pull_to_mat(card_uid: String) -> void:
	var career: CareerManager = _get_career()
	if career == null or _card_showcase == null:
		return
	var entry: InventoryEntry = career.inventory.get_entry(card_uid)
	if entry == null or entry.card == null:
		return
	if entry.location == InventoryEntry.LOC_IN_GRADING or entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		return
	if _trophy_shelf != null:
		_trophy_shelf.remove_and_free_card_by_uid(card_uid)
	_card_showcase.spawn_inventory_card_to_mat(entry.card)
	_refresh_binder_if_open()


func _on_binder_pull_to_shelf(card_uid: String) -> void:
	var career: CareerManager = _get_career()
	if career == null or _trophy_shelf == null:
		return
	var entry: InventoryEntry = career.inventory.get_entry(card_uid)
	if entry == null or entry.card == null:
		return
	if entry.location == InventoryEntry.LOC_IN_GRADING or entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		return
	_trophy_shelf.spawn_inventory_card_to_shelf(entry.card, -1, false, _card_showcase)
	_refresh_binder_if_open()


func _on_binder_stow_card(card_uid: String) -> void:
	var career: CareerManager = _get_career()
	if career == null:
		return
	var entry: InventoryEntry = career.inventory.get_entry(card_uid)
	if entry == null or entry.card == null:
		return
	if entry.location == InventoryEntry.LOC_IN_GRADING or entry.location == InventoryEntry.LOC_LISTED_FOR_SALE:
		return
	if _card_showcase != null:
		_card_showcase.remove_and_free_card_by_uid(card_uid)
	if _trophy_shelf != null:
		_trophy_shelf.remove_and_free_card_by_uid(card_uid)
	career.stow_card_instance(entry.card)
	_refresh_binder_if_open()


func _on_binder_stow_all_mat() -> void:
	if _card_showcase != null:
		_card_showcase.stow_all_to_collection()
	_refresh_binder_if_open()


func _on_binder_send_to_grading(card_uid: String) -> void:
	if _player != null:
		_player.set_shipping_open(true)
	if _shipping_modal != null:
		_shipping_modal.preselect_card(card_uid)


func _on_binder_open_in_market(_card_uid: String) -> void:
	if _player != null:
		_player.set_market_open(true)
	if _merchant_modal != null:
		_merchant_modal.set_active_tab("sell")


func _on_binder_slab_cracked(card_uid: String, message: String) -> void:
	if _card_showcase != null:
		var c3d: Card3D = _card_showcase.find_card_by_uid(card_uid)
		if c3d != null:
			c3d.unencapsulate_slab()
	if _trophy_shelf != null:
		var s3d: Card3D = _trophy_shelf.find_card_by_uid(card_uid)
		if s3d != null:
			s3d.unencapsulate_slab()
	push_toast(message, HudStyle.COLOR_GOLD)


func _refresh_playmat_card_protections() -> void:
	if _card_showcase == null:
		return
	for c3d: Card3D in _card_showcase.get_spawned_cards():
		if is_instance_valid(c3d) and c3d.card_inst != null:
			c3d.set_protection_state(c3d.card_inst.protection, true)


# ---------------------------------------------------------------------------
# Estación / inspección
# ---------------------------------------------------------------------------

func _on_interaction_prompt_changed(prompt_text: String, is_visible: bool) -> void:
	if _prompt != null:
		_prompt.show_prompt(prompt_text, is_visible and _reticle != null and _reticle.visible)
	if _reticle != null and _reticle.visible:
		_reticle.queue_redraw()


func _on_station_mode_changed(is_in_station: bool, sub_view_name: String) -> void:
	_is_in_station = is_in_station
	_station_view_name = sub_view_name
	if not is_in_station and _hover_tag != null:
		_hover_tag.hover_active = false
	_refresh_contextual_bars()


func _on_lamp_mode_changed(mode_name: String, _energy: float) -> void:
	if _station_bar != null:
		_station_bar.get_action("lamp").set_badge(mode_name)
	if _tool_rail != null:
		_tool_rail.get_tool("lamp").set_badge(mode_name)
	if _prospect_bar != null:
		var p_lamp: HudKeyButton = _prospect_bar.get_action("lamp")
		if p_lamp != null:
			p_lamp.set_badge(mode_name)


func _on_card_summary_changed(summary_text: String) -> void:
	_last_summary = summary_text
	_apply_context_hint()


## Las pistas llegan como "A | B | C". Mientras hay barras/rieles que ya muestran los controles
## (apertura de sobre, inspección) solo se conserva la primera parte para no repetir atajos.
func _apply_context_hint() -> void:
	if _context == null:
		return
	if _is_pack_ripping or not _is_in_station:
		_context.set_hint("")
		return
	var parts: PackedStringArray = PackedStringArray()
	for raw: String in _last_summary.split("|", false):
		var s: String = raw.strip_edges()
		if not s.is_empty():
			parts.append(s)
	if _is_inspecting and parts.size() > 1:
		parts = PackedStringArray([parts[0]])
	_context.set_hint("  ·  ".join(parts))


func _on_inspection_state_changed(
	is_inspecting: bool,
	protection: String,
	guide_enabled: bool,
	is_from_shelf: bool
) -> void:
	_is_inspecting = is_inspecting
	if is_inspecting and _hover_tag != null:
		_hover_tag.hover_active = false
	if _centering_guide != null:
		_centering_guide.visible = is_inspecting and guide_enabled

	var is_slabbed: bool = (protection == "slabbed")
	_is_card_slabbed = is_slabbed

	_tool_rail.get_tool("sleeve").disabled = is_slabbed
	_tool_rail.get_tool("toploader").disabled = is_slabbed
	_tool_rail.get_tool("sleeve").set_label("Quitar funda" if protection == "sleeved" else "Funda")
	_tool_rail.get_tool("toploader").set_label("Quitar toploader" if protection == "toploader" else "Toploader")
	_tool_rail.get_tool("guide").set_label("Ocultar guía" if guide_enabled else "Guía de centrado")
	_tool_rail.get_tool("shelf").set_label("Al tapete" if is_from_shelf else "A la repisa")
	_tool_rail.get_tool("crack").visible = is_slabbed and not _is_prospect_preview
	if _prospect_bar != null:
		var p_guide: HudKeyButton = _prospect_bar.get_action("guide")
		if p_guide != null:
			p_guide.set_pressed_no_signal(guide_enabled)
			p_guide.set_label("Ocultar guía" if guide_enabled else "Guía")
			p_guide.queue_redraw()
	if is_slabbed:
		_tool_rail.get_tool("clean").visible = false

	var grade_btn: HudKeyButton = _inspect_bar.get_action("grade")
	grade_btn.disabled = is_slabbed
	if is_slabbed:
		grade_btn.set_label("Ya gradeada")
		grade_btn.set_badge("")
	else:
		_sync_grade_button()
	_refresh_contextual_bars()


func _on_loupe_telemetry_changed(active: bool, payload: Dictionary) -> void:
	if not active or payload.is_empty():
		if _loupe_panel != null:
			_loupe_panel.visible = false
		return

	var co_code: String = str(payload.get("company_code", _selected_company_code))
	var is_graded: bool = bool(payload.get("is_graded", false))

	var clean: HudKeyButton = _tool_rail.get_tool("clean")
	clean.visible = (not is_graded) and (not _is_prospect_preview) and bool(payload.get("has_dust", false))
	var has_kit: bool = bool(payload.get("has_microfiber", false))
	clean.set_label("Limpiar polvo")
	clean.set_badge("" if has_kit else "requiere kit $35", UiPalette.PAPER_MUTED)

	if _centering_guide != null:
		var is_back: bool = bool(payload.get("is_back_side", false))
		var raw_pan: Variant = payload.get("pan_offset", Vector2.ZERO)
		var side_hint: String = "%s %s  ·  %s" % [
			"Reverso" if is_back else "Frente",
			str(payload.get("back_ratio_str", "50/50")) if is_back else str(payload.get("front_ratio_str", "50/50")),
			str(payload.get("centering_verdict", "")),
		]
		_centering_guide.configure_overlay(
			co_code,
			float(payload.get("zoom_ratio", 0.0)),
			raw_pan if raw_pan is Vector2 else Vector2.ZERO,
			is_back,
			side_hint
		)

	var quick: HudKeyButton = _inspect_bar.get_action("quick_list")
	quick.visible = not _is_prospect_preview
	var known_px: float = float(payload.get("current_value_usd", -1.0))
	quick.set_badge("$%.2f" % maxf(0.50, known_px) if known_px >= 0.0 else "sin precio")

	if _loupe_panel != null:
		_loupe_panel.apply_telemetry(payload, co_code)


func _on_grader_selection_changed(company_code: String, fee_usd: float, tagline: String) -> void:
	_selected_company_code = company_code
	_selected_company_fee = fee_usd
	if not _is_card_slabbed:
		_sync_grade_button()
	if _grader_bar != null:
		_grader_bar.set_selected(company_code, tagline)


func _sync_grade_button() -> void:
	if _inspect_bar == null:
		return
	var btn: HudKeyButton = _inspect_bar.get_action("grade")
	var career: CareerManager = _get_career()
	if career != null and career.should_enforce_costs():
		btn.set_label("Express %s" % _selected_company_code)
		btn.set_badge("$%d" % roundi(career.get_express_grade_fee(_selected_company_code)))
	else:
		btn.set_label("Gradear %s" % _selected_company_code)
		btn.set_badge("$%d" % roundi(_selected_company_fee))
	if _grader_bar != null:
		_grader_bar.sync_fees(career)


func _on_grading_report_ready(report: Dictionary) -> void:
	if report.is_empty() or _report == null:
		return
	_report.show_report(report)
	_refresh_reticle_visibility()


func _on_grading_report_closed() -> void:
	if _report != null:
		_report.visible = false
	_refresh_reticle_visibility()


func _on_uv_mode_changed(is_active: bool) -> void:
	var uv: HudKeyButton = _tool_rail.get_tool("uv") if _tool_rail != null else null
	if uv != null:
		uv.set_pressed_no_signal(is_active)
		uv.set_badge("ON" if is_active else "", UiPalette.UV)
		uv.queue_redraw()
	if _prospect_bar != null:
		var p_uv: HudKeyButton = _prospect_bar.get_action("uv")
		if p_uv != null:
			p_uv.set_pressed_no_signal(is_active)
			p_uv.set_badge("ON" if is_active else "", UiPalette.UV)
			p_uv.queue_redraw()


func _on_btn_open_pack_pressed() -> void:
	if _player != null:
		_player.start_booster_pack()


func _on_btn_overview_pressed() -> void:
	if _player != null:
		_player.set_station_view(HybridPlayerController.StationView.OVERVIEW)


func _on_btn_mat_pressed() -> void:
	if _player != null:
		_player.set_station_view(HybridPlayerController.StationView.MAT_CLOSEUP)


func _on_btn_shelf_pressed() -> void:
	if _player != null:
		_player.set_station_view(HybridPlayerController.StationView.TROPHY_SHELF)


func _on_btn_lamp_pressed() -> void:
	if _player != null:
		_player.toggle_desk_lamp()


func _on_btn_uv_pressed() -> void:
	if _player != null:
		_player.toggle_desk_uv_blacklight()


func _on_btn_deal_sample_pressed() -> void:
	if _player != null:
		_player.deal_sample_pack()


func _on_btn_exit_pressed() -> void:
	if _player != null:
		_player.exit_desk_station()


func _on_btn_inspect_flip_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.flip_180()


func _on_btn_inspect_zoom_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.toggle_macro_zoom()


func _on_btn_inspect_corner_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.cycle_corner_focus()


func _on_btn_inspect_sleeve_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.toggle_sleeve()


func _on_btn_inspect_toploader_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.toggle_toploader()


func _on_btn_inspect_guide_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.toggle_centering_guide()


func _on_btn_inspect_grade_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.grade_inspected_card()


func _on_btn_inspect_shelf_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.toggle_shelf_placement()


func _on_btn_inspect_back_pressed() -> void:
	if _card_inspection != null:
		_card_inspection.end_inspection()


func _on_btn_inspect_clean_pressed() -> void:
	if _card_inspection != null:
		_push_result_toast(_card_inspection.clean_inspected_card_surface(), HudStyle.COLOR_INFO)


func _on_btn_inspect_crack_pressed() -> void:
	if _card_inspection != null:
		_push_result_toast(_card_inspection.crack_inspected_slab(), HudStyle.COLOR_GOLD)


func _on_btn_inspect_quick_list_pressed() -> void:
	if _card_inspection != null:
		_push_result_toast(_card_inspection.quick_list_inspected_card())


# ---------------------------------------------------------------------------
# Inspección previa de cartas ajenas (mercado / subasta / convención)
# ---------------------------------------------------------------------------

func _on_prospect_preview_state_changed(
	active: bool,
	prospect_id: String,
	asking_price: float,
	context_tag: String
) -> void:
	_is_prospect_preview = active
	_active_prospect_id = prospect_id
	_active_prospect_context = context_tag
	if active:
		_prospect_bar.configure(context_tag, asking_price)
	_refresh_contextual_bars()
	if active:
		return

	var return_to: String = _return_modal_after_prospect
	var came_from_roam: bool = _entered_station_for_prospect
	_return_modal_after_prospect = ""
	_entered_station_for_prospect = false
	if _player == null:
		return
	if came_from_roam:
		_player.exit_desk_station(true)
	match return_to:
		"market":
			_player.set_market_open(true)
			if _merchant_modal != null:
				_merchant_modal.set_active_tab("hunt")
		"auction":
			_player.set_market_open(true)
			if _merchant_modal != null:
				_merchant_modal.set_active_tab("vip")
		"convention":
			_player.set_convention_open(true)


## Abre la inspección previa de una carta serializada, cerrando el modal de origen y entrando a la estación si hace falta.
func _begin_foreign_card_preview(
	card_dict: Dictionary,
	label_text: String,
	price: float,
	context_tag: String,
	close_origin_modal: Callable
) -> void:
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	if card_db == null or _card_inspection == null or card_dict.is_empty():
		return
	var inst: CardInstance = CardInstance.from_dict(card_dict)
	var cdef: CardDefinition = card_db.call("get_card_def", inst.definition_id) as CardDefinition
	if cdef == null:
		return

	_return_modal_after_prospect = context_tag
	_entered_station_for_prospect = (_player != null and _player.current_mode != HybridPlayerController.Mode.DESK_STATION)
	if _player != null:
		close_origin_modal.call()
		if _entered_station_for_prospect:
			_player.enter_desk_station(true, HybridPlayerController.StationView.MAT_CLOSEUP)
	_card_inspection.begin_prospect_preview(cdef, inst, label_text, price, context_tag, false)


func _on_inspect_market_prospect(prospect_id: String) -> void:
	var career: CareerManager = _get_career()
	if career == null:
		return
	var p: Dictionary = career.find_prospect(prospect_id)
	var raw_cd: Variant = p.get("card_dict", {})
	if p.is_empty() or not (raw_cd is Dictionary):
		return
	_begin_foreign_card_preview(
		raw_cd as Dictionary,
		prospect_id,
		float(p.get("asking_price_usd", 0.0)),
		"market",
		func() -> void: _player.set_market_open(false)
	)


func _on_inspect_auction_card(card_dict: Dictionary, label_text: String, bid_price: float) -> void:
	_begin_foreign_card_preview(card_dict, label_text, bid_price, "auction", func() -> void: _player.set_market_open(false))


func _on_inspect_convention_card(card_dict: Dictionary, label_text: String, ask_price: float) -> void:
	_begin_foreign_card_preview(card_dict, label_text, ask_price, "convention", func() -> void: _player.set_convention_open(false))


func _on_btn_prospect_buy_pressed() -> void:
	if _active_prospect_context != "market" or _active_prospect_id.is_empty():
		return
	var career: CareerManager = _get_career()
	if career == null:
		return
	var res: Dictionary = career.purchase_raw_prospect(_active_prospect_id)
	_push_result_toast(res)
	if bool(res.get("ok", false)) and _card_inspection != null:
		_card_inspection.end_inspection(false)


# ---------------------------------------------------------------------------
# Convención
# ---------------------------------------------------------------------------

func _get_convention_booth() -> ConventionBoothBuilder:
	if _convention_booth == null or not is_instance_valid(_convention_booth):
		_convention_booth = get_node_or_null(convention_booth_path) as ConventionBoothBuilder
	return _convention_booth


func _on_convention_started(showcase_uids: Array[String]) -> void:
	var booth: ConventionBoothBuilder = _get_convention_booth()
	if booth != null:
		booth.populate_showcase(showcase_uids)
		if _player != null:
			_player.enter_convention_camera(booth.get_camera_anchor())


func _on_convention_card_removed(card_uid: String) -> void:
	var booth: ConventionBoothBuilder = _get_convention_booth()
	if booth != null:
		booth.remove_card_by_uid(card_uid)


func _on_convention_ended() -> void:
	var booth: ConventionBoothBuilder = _get_convention_booth()
	if booth != null:
		booth.clear_showcase()
		booth.visible = false
	if _player != null:
		_player.exit_convention_camera()


func _on_convention_target_highlighted(card_uid: String) -> void:
	var booth: ConventionBoothBuilder = _get_convention_booth()
	if booth != null and booth.has_method("highlight_card_by_uid"):
		booth.highlight_card_by_uid(card_uid)


func _on_convention_neighbor_focus(booth_idx: int) -> void:
	var booth: ConventionBoothBuilder = _get_convention_booth()
	var career: CareerManager = _get_career()
	if booth == null or _player == null:
		return
	if booth_idx < 0:
		booth.clear_neighbor_showcase()
		_player.focus_convention_anchor(booth.get_camera_anchor(), true)
		return
	var nb_list: Array[Dictionary] = career.get_neighbor_booths() if career != null else []
	if booth_idx < nb_list.size():
		booth.populate_neighbor_booth(booth_idx, nb_list[booth_idx])
	_player.focus_convention_anchor(booth.get_neighbor_camera_anchor(booth_idx), true)


# ---------------------------------------------------------------------------
# Apertura de sobres y hover de cartas
# ---------------------------------------------------------------------------

func _on_pack_opening_state_changed(is_active: bool, payload: Dictionary) -> void:
	_is_pack_ripping = is_active
	if is_active and _hover_tag != null:
		_hover_tag.hover_active = false
	if is_active and not payload.is_empty():
		_pack_rip_bar.update_status(payload)
	if not is_active and _pull_banner != null:
		_pull_banner.hide_banner()
	_refresh_contextual_bars()


func _on_pack_card_revealed(card_payload: Dictionary, pack_progress: Dictionary) -> void:
	if not pack_progress.is_empty():
		_pack_rip_bar.update_status(pack_progress)
	if _pull_banner != null:
		_pull_banner.show_card(card_payload)


func _on_pack_completed_summary(summary: Dictionary) -> void:
	_is_pack_ripping = false
	if _pull_banner != null:
		_pull_banner.hide_banner()
	if _pack_summary != null and bool(summary.get("interactive", false)):
		_pack_summary.open_summary(summary)
	_refresh_contextual_bars()


func _on_pack_summary_inspect_card(uid: String) -> void:
	if _pack_summary != null:
		_pack_summary.close_summary()
	if _card_showcase == null or _player == null or uid.is_empty():
		return
	var c3d: Card3D = _card_showcase.find_card_by_uid(uid)
	if c3d != null:
		_player.inspect_card_in_hand(c3d)


func _on_pack_summary_auto_sleeve() -> void:
	var career: CareerManager = _get_career()
	if career == null:
		return
	var res: Dictionary = career.auto_sleeve_hits(4.0, true)
	_refresh_playmat_card_protections()
	if _pack_summary != null and _pack_summary.visible:
		_pack_summary.refresh_view()
	_push_result_toast(res, HudStyle.COLOR_INFO)


func _on_pack_summary_sell_dupes(pack_uids: Array[String]) -> void:
	var career: CareerManager = _get_career()
	if career == null:
		return
	var res: Dictionary = career.sell_duplicate_bulk(12.0, pack_uids)
	if _pack_summary != null and _pack_summary.visible:
		_pack_summary.refresh_view()
	_push_result_toast(res)


func _on_card_hover_telemetry_changed(is_hovering: bool, payload: Dictionary) -> void:
	_last_hover_payload = payload.duplicate() if is_hovering else {}
	if _hover_tag == null:
		return
	if not _hover_tag.apply_hover(is_hovering, payload):
		_sync_process_state()
		return
	_refresh_reticle_visibility()
	if _hover_tag.is_tracking():
		_hover_tag.update_screen_position()

# ---------------------------------------------------------------------------
# Cel + Coleqtr
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	# Se atiende en _input (no _unhandled_input) porque Tab es también la tecla de foco de la GUI.
	if not event.is_action_pressed("toggle_phone") or event.is_echo():
		return
	if _main_menu != null and _main_menu.visible:
		return
	_toggle_phone()
	get_viewport().set_input_as_handled()


func _toggle_phone() -> void:
	# En plena convención, Tab = revisar en el cel la carta del cliente actual.
	var phone_open_now: bool = _phone != null and _phone.is_open
	if not phone_open_now and _convention_modal != null and _convention_modal.visible and _convention_modal.is_live_show_active():
		_convention_modal.check_price_on_phone()
		if _phone != null and _phone.is_open:
			return
	if _player != null:
		_player.set_phone_open(not _player.is_phone_open())
	elif _phone != null:
		_on_phone_toggled(not _phone.is_open)


## Abre el cel apuntando a una carta concreta (álbum, convención) y opcionalmente la escanea al instante.
func open_phone_for_card(card: CardInstance, context_label: String, auto_scan: bool) -> Dictionary:
	_phone_target_override = card
	_phone_target_context = context_label
	if _player != null and not _player.is_phone_open():
		_player.set_phone_open(true)
	elif _phone != null and not _phone.is_open:
		_on_phone_toggled(true)
	elif _phone != null and _phone.app != null:
		_phone.app.set_target(card, context_label)
	if auto_scan and _phone != null and _phone.app != null:
		return _phone.app.scan_target()
	return {}


func get_phone() -> HudPhone:
	return _phone


func _on_phone_toggled(is_open: bool) -> void:
	if _phone == null:
		return
	if is_open:
		var target: Dictionary = _resolve_phone_target()
		if _phone.app != null:
			_phone.app.set_target(target.get("card", null) as CardInstance, str(target.get("context", "")))
		var career: CareerManager = _get_career()
		_phone.open_phone(career.profile.current_day if (career != null and career.profile != null) else 1)
	else:
		_phone.close_phone()
		_phone_target_override = null
		_phone_target_context = ""
	_refresh_reticle_visibility()


## Prioridad: carta pedida explícitamente > carta en la mano (inspección) > carta bajo el cursor.
func _resolve_phone_target() -> Dictionary:
	if _phone_target_override != null:
		return {"card": _phone_target_override, "context": _phone_target_context}
	if _card_inspection != null and _card_inspection.is_active() and _card_inspection.inspected_card != null:
		var inst: CardInstance = _card_inspection.inspected_card.card_inst
		if inst != null:
			var ctx: String = "Carta del vendedor" if _card_inspection.is_prospect_preview else "En tu mano"
			return {"card": inst, "context": ctx}
	if not _last_hover_payload.is_empty():
		var career: CareerManager = _get_career()
		var uid: String = str(_last_hover_payload.get("uid", ""))
		if career != null and not uid.is_empty():
			var hov: CardInstance = career.inventory.get_card(uid)
			if hov != null:
				return {"card": hov, "context": "En la repisa" if bool(_last_hover_payload.get("on_shelf", false)) else "Sobre el tapete"}
	return {"card": null, "context": ""}


func _on_binder_scan_price(card_uid: String) -> void:
	var career: CareerManager = _get_career()
	if career == null:
		return
	var card: CardInstance = career.inventory.get_card(card_uid)
	if card != null:
		open_phone_for_card(card, "Del álbum", true)


func _on_phone_scanned(_quote: Dictionary) -> void:
	_refresh_binder_if_open()


## Tras escanear, la etiqueta flotante y la lupa pasan a mostrar el precio de esa variante.
func _on_price_scanned(variant_key: String, quote: Dictionary) -> void:
	if _card_inspection != null and _card_inspection.is_active():
		_card_inspection.refresh_loupe_telemetry()
	if _last_hover_payload.is_empty() or _hover_tag == null:
		return
	var career: CareerManager = _get_career()
	var uid: String = str(_last_hover_payload.get("uid", ""))
	var hov: CardInstance = career.inventory.get_card(uid) if career != null else null
	if hov != null and PriceGuideService.variant_key(hov) == variant_key:
		_last_hover_payload["price_known"] = true
		_last_hover_payload["market_value_usd"] = float(quote.get("market_usd", 0.0))
		var graded_v: Variant = quote.get("graded", [])
		if graded_v is Array:
			for gl: Variant in (graded_v as Array):
				if gl is Dictionary and str((gl as Dictionary).get("label", "")) == "PCA 10":
					_last_hover_payload["projected_pca10_usd"] = float((gl as Dictionary).get("usd", -1.0))
					break
		_on_card_hover_telemetry_changed(true, _last_hover_payload)
