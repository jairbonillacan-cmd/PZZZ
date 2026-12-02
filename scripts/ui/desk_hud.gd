class_name DeskHUD
extends CanvasLayer
## Interfaz del cuarto nocturno: retícula, guía de centrado, reporte CGS y barras contextuales.

@export var player_path: NodePath = ^"../Player"
@export var card_inspection_path: NodePath = ^"../DeskStation/CardInspectionRig"
@export var card_showcase_path: NodePath = ^"../DeskStation/CardShowcase"
@export var pack_opening_path: NodePath = ^"../DeskStation/PackOpeningRig"
@export var trophy_shelf_path: NodePath = ^"../DeskStation/TrophyShelfRig"
@export var convention_booth_path: NodePath = ^"../RoomGeometry/StudioDecor/ConventionBoothRig"

@onready var _reticle: ColorRect = $Reticle
@onready var _centering_guide: CenteringGuideOverlay = $CenteringGuideOverlay
@onready var _top_left_panel: PanelContainer = $TopLeftPanel
@onready var _mode_label: Label = $TopLeftPanel/Margin/VBox/ModeLabel
@onready var _lamp_label: Label = $TopLeftPanel/Margin/VBox/LampLabel
@onready var _card_info_label: Label = $TopLeftPanel/Margin/VBox/CardInfoLabel
@onready var _prompt_panel: PanelContainer = $PromptPanel
@onready var _prompt_label: Label = $PromptPanel/Margin/PromptLabel

@onready var _station_bar: PanelContainer = $StationBar
@onready var _btn_open_pack: Button = $StationBar/Margin/HBox/BtnOpenPack
@onready var _btn_overview: Button = $StationBar/Margin/HBox/BtnOverview
@onready var _btn_mat: Button = $StationBar/Margin/HBox/BtnMat
@onready var _btn_shelf: Button = $StationBar/Margin/HBox/BtnShelf
@onready var _btn_lamp: Button = $StationBar/Margin/HBox/BtnLamp
@onready var _btn_deal_sample: Button = $StationBar/Margin/HBox/BtnDealSample
@onready var _btn_exit: Button = $StationBar/Margin/HBox/BtnExit

@onready var _inspection_bar: PanelContainer = $InspectionBar
@onready var _btn_inspect_flip: Button = $InspectionBar/Margin/HBox/BtnInspectFlip
@onready var _btn_inspect_zoom: Button = $InspectionBar/Margin/HBox/BtnInspectZoom
@onready var _btn_inspect_corner: Button = $InspectionBar/Margin/HBox/BtnInspectCorner
@onready var _btn_inspect_sleeve: Button = $InspectionBar/Margin/HBox/BtnInspectSleeve
@onready var _btn_inspect_toploader: Button = $InspectionBar/Margin/HBox/BtnInspectToploader
@onready var _btn_inspect_guide: Button = $InspectionBar/Margin/HBox/BtnInspectGuide
@onready var _btn_inspect_grade: Button = $InspectionBar/Margin/HBox/BtnInspectGrade
@onready var _btn_inspect_shelf: Button = $InspectionBar/Margin/HBox/BtnInspectShelf
@onready var _btn_inspect_lamp: Button = $InspectionBar/Margin/HBox/BtnInspectLamp
@onready var _btn_inspect_back: Button = $InspectionBar/Margin/HBox/BtnInspectBack

@onready var _report_panel: PanelContainer = $GradingReportPanel
@onready var _report_title_label: Label = $GradingReportPanel/Margin/VBox/TitleLabel
@onready var _report_badge_label: Label = $GradingReportPanel/Margin/VBox/GradeBadgeLabel
@onready var _report_subgrades_label: Label = $GradingReportPanel/Margin/VBox/SubgradesLabel
@onready var _report_factor_label: Label = $GradingReportPanel/Margin/VBox/FactorLabel
@onready var _report_value_label: Label = $GradingReportPanel/Margin/VBox/ValueLabel
@onready var _btn_close_report: Button = $GradingReportPanel/Margin/VBox/BtnCloseReport

var _player: HybridPlayerController = null
var _card_inspection: CardInspectionController = null
var _card_showcase: DeskCardShowcase = null
var _pack_opening: PackOpeningController = null
var _trophy_shelf: TrophyShelfController = null
var _convention_booth: ConventionBoothBuilder = null
var _settings_modal: PauseSettingsModal = null
var _binder_modal: CollectionBinderModal = null
var _merchant_modal: MerchantHubModal = null
var _shipping_modal: ShippingStationModal = null
var _convention_modal: ConventionHUDModal = null
var _main_menu: MainMenuOverlay = null
var _pack_summary: PackSummaryOverlay = null
var _prospect_bar: PanelContainer = null
var _prospect_label: Label = null
var _btn_prospect_buy: Button = null
var _btn_pack_set: Button = null
var _btn_station_binder: Button = null
var _btn_inspect_uv: Button = null
var _btn_inspect_clean: Button = null
var _btn_inspect_crack: Button = null
var _btn_inspect_quick_list: Button = null
var _loupe_panel: PanelContainer = null
var _loupe_label: Label = null
var _loupe_style: StyleBoxFlat = null
var _toast_vbox: VBoxContainer = null
var _collector_panel: PanelContainer = null
var _collector_cash_label: Label = null
var _collector_day_trend_label: Label = null
var _collector_goal_label: Label = null
var _collector_goal_bar: ProgressBar = null
var _collector_claim_btn: Button = null
var _pinned_milestone_id: String = ""
var _cash_delta_root: Control = null
var _last_seen_cash_usd: float = -1.0
var _floating_card_tag: PanelContainer = null
var _floating_tag_style: StyleBoxFlat = null
var _floating_tag_title: Label = null
var _floating_tag_price: Label = null
var _floating_tag_meta: Label = null
var _floating_tag_hint: Label = null
var _hover_card_active: bool = false
var _hover_card_world_pos: Vector3 = Vector3.ZERO
var _pack_rip_bar: PanelContainer = null
var _pack_rip_status_label: Label = null
var _btn_pack_fast_rip: Button = null
var _btn_pack_auto_sleeve: Button = null
var _pull_banner_panel: PanelContainer = null
var _pull_banner_style: StyleBoxFlat = null
var _pull_banner_title: Label = null
var _pull_banner_sub: Label = null
var _pull_banner_tween: Tween = null
var _is_pack_ripping: bool = false
var _btn_station_market: Button = null
var _btn_station_shipping: Button = null
var _career_label: Label = null
var _grader_bar: PanelContainer = null
var _grader_buttons: Dictionary = {}
var _grader_tagline_label: Label = null
var _fps_label: Label = null
var _is_in_station: bool = false
var _is_inspecting: bool = false
var _is_prospect_preview: bool = false
var _active_prospect_id: String = ""
var _active_prospect_context: String = ""
var _return_modal_after_prospect: String = ""
var _entered_station_for_prospect: bool = false
var _is_card_slabbed: bool = false
var _selected_company_code: String = "PCA"
var _selected_company_fee: float = 15.0
var _fps_accum: float = 0.0
var _reticle_hover_blend: float = 0.0
var _reticle_focus_blend: float = 0.0


func _ready() -> void:
	_player = get_node_or_null(player_path) as HybridPlayerController
	_card_inspection = get_node_or_null(card_inspection_path) as CardInspectionController
	_card_showcase = get_node_or_null(card_showcase_path) as DeskCardShowcase
	_pack_opening = get_node_or_null(pack_opening_path) as PackOpeningController
	_trophy_shelf = get_node_or_null(trophy_shelf_path) as TrophyShelfController
	_convention_booth = get_node_or_null(convention_booth_path) as ConventionBoothBuilder

	_setup_runtime_widgets()

	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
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
		if events.has_signal("market_modal_toggled"):
			events.connect("market_modal_toggled", _on_market_modal_toggled)
		if events.has_signal("shipping_modal_toggled"):
			events.connect("shipping_modal_toggled", _on_shipping_modal_toggled)
		if events.has_signal("convention_modal_toggled"):
			events.connect("convention_modal_toggled", _on_convention_modal_toggled)
		if events.has_signal("day_advanced"):
			events.connect("day_advanced", _on_day_advanced)
		if events.has_signal("prospect_preview_state_changed"):
			events.connect("prospect_preview_state_changed", _on_prospect_preview_state_changed)
		if events.has_signal("loupe_telemetry_changed"):
			events.connect("loupe_telemetry_changed", _on_loupe_telemetry_changed)
		if events.has_signal("uv_mode_changed"):
			events.connect("uv_mode_changed", _on_uv_mode_changed)
		if events.has_signal("pack_opening_state_changed"):
			events.connect("pack_opening_state_changed", _on_pack_opening_state_changed)
		if events.has_signal("pack_card_revealed"):
			events.connect("pack_card_revealed", _on_pack_card_revealed)
		if events.has_signal("pack_completed_summary"):
			events.connect("pack_completed_summary", _on_pack_completed_summary)
		if events.has_signal("card_hover_telemetry_changed"):
			events.connect("card_hover_telemetry_changed", _on_card_hover_telemetry_changed)

	_btn_open_pack.pressed.connect(_on_btn_open_pack_pressed)
	_btn_overview.pressed.connect(_on_btn_overview_pressed)
	_btn_mat.pressed.connect(_on_btn_mat_pressed)
	_btn_shelf.pressed.connect(_on_btn_shelf_pressed)
	_btn_lamp.pressed.connect(_on_btn_lamp_pressed)
	_btn_deal_sample.pressed.connect(_on_btn_deal_sample_pressed)
	_btn_exit.pressed.connect(_on_btn_exit_pressed)

	_btn_inspect_flip.pressed.connect(_on_btn_inspect_flip_pressed)
	_btn_inspect_zoom.pressed.connect(_on_btn_inspect_zoom_pressed)
	_btn_inspect_corner.pressed.connect(_on_btn_inspect_corner_pressed)
	_btn_inspect_sleeve.pressed.connect(_on_btn_inspect_sleeve_pressed)
	_btn_inspect_toploader.pressed.connect(_on_btn_inspect_toploader_pressed)
	_btn_inspect_guide.pressed.connect(_on_btn_inspect_guide_pressed)
	_btn_inspect_grade.pressed.connect(_on_btn_inspect_grade_pressed)
	_btn_inspect_shelf.pressed.connect(_on_btn_inspect_shelf_pressed)
	_btn_inspect_lamp.pressed.connect(_on_btn_lamp_pressed)
	_btn_inspect_back.pressed.connect(_on_btn_inspect_back_pressed)
	_btn_close_report.pressed.connect(_on_grading_report_closed)

	_on_interaction_prompt_changed("", false)
	_on_station_mode_changed(false, "General")
	_on_inspection_state_changed(false, "raw", false, false)
	_on_grading_report_closed()
	_sync_fps_visibility()
	_sync_career_status()
	if DisplayServer.get_name() != "headless" and _main_menu != null:
		call_deferred("open_main_menu")


func _exit_tree() -> void:
	if _pull_banner_tween != null and _pull_banner_tween.is_valid():
		_pull_banner_tween.kill()
	_pull_banner_tween = null


func open_main_menu() -> void:
	if _main_menu != null:
		if _top_left_panel != null:
			_top_left_panel.visible = false
		_main_menu.open_menu()
		_refresh_reticle_visibility()


func close_main_menu() -> void:
	if _main_menu != null:
		_main_menu.close_menu()
		if _top_left_panel != null:
			_top_left_panel.visible = true
		_refresh_reticle_visibility()


func get_main_menu() -> MainMenuOverlay:
	return _main_menu


func get_pack_summary_overlay() -> PackSummaryOverlay:
	return _pack_summary


func _process(delta: float) -> void:
	var needs_fps: bool = _fps_label != null and _fps_label.visible
	var needs_reticle: bool = _reticle != null and _reticle.visible
	var needs_hover_tag: bool = _floating_card_tag != null and _floating_card_tag.visible and _hover_card_active
	if not needs_fps and not needs_reticle and not needs_hover_tag:
		set_process(false)
		return

	if needs_hover_tag:
		_update_floating_card_tag_position()

	if needs_fps:
		_fps_accum += delta
		if _fps_accum >= 0.25:
			_fps_accum = 0.0
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()

	if needs_reticle:
		var target_hover: float = 1.0 if _prompt_panel.visible else 0.0
		var target_focus: float = _player.get_focus_weight() if _player != null else 0.0
		var blend_w: float = 1.0 - exp(-16.0 * delta)
		var next_hover: float = lerpf(_reticle_hover_blend, target_hover, blend_w)
		var next_focus: float = lerpf(_reticle_focus_blend, target_focus, blend_w)
		if absf(next_hover - target_hover) < 0.002:
			next_hover = target_hover
		if absf(next_focus - target_focus) < 0.002:
			next_focus = target_focus
		var changed: bool = absf(next_hover - _reticle_hover_blend) > 0.0005 or absf(next_focus - _reticle_focus_blend) > 0.0005
		_reticle_hover_blend = next_hover
		_reticle_focus_blend = next_focus
		if changed:
			_reticle.queue_redraw()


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

	var top_vbox: VBoxContainer = get_node_or_null("TopLeftPanel/Margin/VBox") as VBoxContainer
	if top_vbox != null and top_vbox.get_node_or_null("CareerStatusLabel") == null:
		_career_label = Label.new()
		_career_label.name = "CareerStatusLabel"
		_career_label.text = "Día 1  |  Efectivo: $180.00  |  Colección: 0 cartas ($0.00)  |  [B] Álbum"
		_career_label.add_theme_color_override("font_color", Color("#FDE047"))
		top_vbox.add_child(_career_label)

	var station_hbox: HBoxContainer = get_node_or_null("StationBar/Margin/HBox") as HBoxContainer
	if station_hbox != null and station_hbox.get_node_or_null("BtnPackSet") == null:
		_btn_pack_set = Button.new()
		_btn_pack_set.name = "BtnPackSet"
		_btn_pack_set.text = "Set: GPR (5)"
		_btn_pack_set.pressed.connect(_on_btn_pack_set_pressed)
		station_hbox.add_child(_btn_pack_set)
		station_hbox.move_child(_btn_pack_set, 1)
	if station_hbox != null and station_hbox.get_node_or_null("BtnBinder") == null:
		_btn_station_binder = Button.new()
		_btn_station_binder.name = "BtnBinder"
		_btn_station_binder.text = "[B] Álbum"
		_btn_station_binder.pressed.connect(func() -> void:
			if _player != null:
				_player.set_binder_open(true)
		)
		station_hbox.add_child(_btn_station_binder)
	if station_hbox != null and station_hbox.get_node_or_null("BtnMarket") == null:
		_btn_station_market = Button.new()
		_btn_station_market.name = "BtnMarket"
		_btn_station_market.text = "[M] Mercado"
		_btn_station_market.pressed.connect(func() -> void:
			if _player != null:
				_player.set_market_open(true)
		)
		station_hbox.add_child(_btn_station_market)
	if station_hbox != null and station_hbox.get_node_or_null("BtnShipping") == null:
		_btn_station_shipping = Button.new()
		_btn_station_shipping.name = "BtnShipping"
		_btn_station_shipping.text = "[N] Envíos"
		_btn_station_shipping.pressed.connect(func() -> void:
			if _player != null:
				_player.set_shipping_open(true)
		)
		station_hbox.add_child(_btn_station_shipping)
	if station_hbox != null and station_hbox.get_node_or_null("BtnSettings") == null:
		var btn_settings: Button = Button.new()
		btn_settings.name = "BtnSettings"
		btn_settings.text = "[O] Ajustes"
		btn_settings.pressed.connect(func() -> void:
			if _player != null:
				_player.set_settings_open(true)
		)
		station_hbox.add_child(btn_settings)
	if station_hbox != null:
		station_hbox.add_theme_constant_override("separation", 6)
		for child: Node in station_hbox.get_children():
			if child is Button:
				(child as Button).add_theme_font_size_override("font_size", 12)
	if _station_bar != null:
		_station_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var inspect_hbox: HBoxContainer = get_node_or_null("InspectionBar/Margin/HBox") as HBoxContainer
	if inspect_hbox != null and inspect_hbox.get_node_or_null("BtnInspectUV") == null:
		_btn_inspect_uv = Button.new()
		_btn_inspect_uv.name = "BtnInspectUV"
		_btn_inspect_uv.text = "[U] Luz UV"
		_btn_inspect_uv.toggle_mode = true
		_btn_inspect_uv.pressed.connect(_on_btn_uv_pressed)
		inspect_hbox.add_child(_btn_inspect_uv)
		inspect_hbox.move_child(_btn_inspect_uv, maxi(0, inspect_hbox.get_child_count() - 2))
	if inspect_hbox != null and inspect_hbox.get_node_or_null("BtnInspectClean") == null:
		_btn_inspect_clean = Button.new()
		_btn_inspect_clean.name = "BtnInspectClean"
		_btn_inspect_clean.text = "Limpiar Polvo"
		_btn_inspect_clean.visible = false
		_btn_inspect_clean.pressed.connect(_on_btn_inspect_clean_pressed)
		inspect_hbox.add_child(_btn_inspect_clean)
		inspect_hbox.move_child(_btn_inspect_clean, maxi(0, inspect_hbox.get_child_count() - 2))
	if inspect_hbox != null and inspect_hbox.get_node_or_null("BtnInspectCrack") == null:
		_btn_inspect_crack = Button.new()
		_btn_inspect_crack.name = "BtnInspectCrack"
		_btn_inspect_crack.text = "[Y] Romper Slab"
		_btn_inspect_crack.visible = false
		_btn_inspect_crack.pressed.connect(_on_btn_inspect_crack_pressed)
		inspect_hbox.add_child(_btn_inspect_crack)
		inspect_hbox.move_child(_btn_inspect_crack, maxi(0, inspect_hbox.get_child_count() - 2))
	if inspect_hbox != null and inspect_hbox.get_node_or_null("BtnInspectStow") == null:
		var btn_stow: Button = Button.new()
		btn_stow.name = "BtnInspectStow"
		btn_stow.text = "[B] Guardar Álbum"
		btn_stow.pressed.connect(func() -> void:
			if _card_inspection != null:
				_card_inspection.stow_inspected_card_to_collection()
		)
		inspect_hbox.add_child(btn_stow)
		inspect_hbox.move_child(btn_stow, maxi(0, inspect_hbox.get_child_count() - 2))
	if inspect_hbox != null and inspect_hbox.get_node_or_null("BtnInspectQuickList") == null:
		_btn_inspect_quick_list = Button.new()
		_btn_inspect_quick_list.name = "BtnInspectQuickList"
		_btn_inspect_quick_list.text = "[I] Publicar"
		_btn_inspect_quick_list.pressed.connect(_on_btn_inspect_quick_list_pressed)
		inspect_hbox.add_child(_btn_inspect_quick_list)
		inspect_hbox.move_child(_btn_inspect_quick_list, maxi(0, inspect_hbox.get_child_count() - 2))

	_fps_label = Label.new()
	_fps_label.name = "FpsCounterLabel"
	_fps_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps_label.offset_left = -450.0
	_fps_label.offset_top = 18.0
	_fps_label.offset_right = -368.0
	_fps_label.offset_bottom = 42.0
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.add_theme_color_override("font_color", Color("#FDE047"))
	_fps_label.visible = false
	add_child(_fps_label)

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
			push_toast(msg, Color("#4ADE80") if ok else Color("#F87171"))
	)
	_binder_modal.playmat_cards_mutated.connect(_refresh_playmat_card_protections)
	add_child(_binder_modal)

	_merchant_modal = MerchantHubModal.new()
	_merchant_modal.close_requested.connect(func() -> void:
		if _player != null:
			_player.set_market_open(false)
	)
	_merchant_modal.inspect_prospect_requested.connect(_on_inspect_market_prospect)
	_merchant_modal.inspect_auction_card_requested.connect(_on_inspect_auction_card)
	_merchant_modal.advance_day_requested.connect(_on_modal_advance_day_requested)
	_merchant_modal.milestone_claimed_feedback.connect(func(msg: String) -> void: push_toast(msg, Color("#FDE047")))
	add_child(_merchant_modal)

	_shipping_modal = ShippingStationModal.new()
	_shipping_modal.close_requested.connect(func() -> void:
		if _player != null:
			_player.set_shipping_open(false)
	)
	_shipping_modal.pull_to_mat_requested.connect(_on_binder_pull_to_mat)
	_shipping_modal.pull_to_shelf_requested.connect(_on_binder_pull_to_shelf)
	_shipping_modal.advance_day_requested.connect(_on_modal_advance_day_requested)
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
	add_child(_convention_modal)

	_pack_summary = PackSummaryOverlay.new()
	_pack_summary.close_requested.connect(_refresh_reticle_visibility)
	_pack_summary.open_next_pack_requested.connect(func() -> void:
		if _player != null:
			_player.start_booster_pack()
	)
	_pack_summary.cycle_set_requested.connect(_on_btn_pack_set_pressed)
	_pack_summary.inspect_pulled_card_requested.connect(_on_pack_summary_inspect_card)
	_pack_summary.auto_sleeve_hits_requested.connect(_on_pack_summary_auto_sleeve)
	_pack_summary.sell_pack_dupes_requested.connect(_on_pack_summary_sell_dupes)
	add_child(_pack_summary)

	_main_menu = MainMenuOverlay.new()
	_main_menu.slot_selected.connect(_on_main_menu_slot_selected)
	_main_menu.settings_requested.connect(func() -> void:
		close_main_menu()
		if _player != null:
			_player.set_settings_open(true)
	)
	_main_menu.menu_closed.connect(_refresh_reticle_visibility)
	add_child(_main_menu)

	_build_grader_selector_bar()
	_build_prospect_preview_bar()
	_build_loupe_and_toast_widgets()
	_build_collector_dashboard_and_rip_widgets()
	for top_modal: Control in [_binder_modal, _merchant_modal, _shipping_modal, _convention_modal, _settings_modal, _pack_summary, _main_menu]:
		if top_modal != null:
			move_child(top_modal, get_child_count() - 1)
	_apply_studio_theme()


func _build_grader_selector_bar() -> void:
	_grader_bar = PanelContainer.new()
	_grader_bar.name = "GraderSelectorBar"
	_grader_bar.visible = false
	_grader_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_grader_bar.offset_left = -430.0
	_grader_bar.offset_top = -132.0
	_grader_bar.offset_right = 430.0
	_grader_bar.offset_bottom = -78.0
	_grader_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_grader_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_grader_bar)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 6)
	_grader_bar.add_child(margin)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(hbox)

	var prefix: Label = Label.new()
	prefix.text = "[J] Certificadora:"
	hbox.add_child(prefix)

	var specs: Array[Dictionary] = [
		{"code": "PCA", "label": "PCA ($15)"},
		{"code": "VGS", "label": "VGS ($28)"},
		{"code": "CGA", "label": "CGA ($10)"},
		{"code": "LGA", "label": "LGA ($20)"},
	]
	for spec: Dictionary in specs:
		var code: String = str(spec["code"])
		var btn: Button = Button.new()
		btn.name = "BtnGrader_%s" % code
		btn.text = str(spec["label"])
		btn.toggle_mode = true
		btn.pressed.connect(func() -> void:
			if _card_inspection != null:
				_card_inspection.set_selected_company(code)
		)
		hbox.add_child(btn)
		_grader_buttons[code] = btn

	_grader_tagline_label = Label.new()
	_grader_tagline_label.text = "Estándar del mercado • Venta rápida"
	_grader_tagline_label.add_theme_color_override("font_color", Color("#FDE047"))
	hbox.add_child(_grader_tagline_label)
	_refresh_grader_buttons()


func _build_prospect_preview_bar() -> void:
	_prospect_bar = PanelContainer.new()
	_prospect_bar.name = "ProspectPreviewBar"
	_prospect_bar.visible = false
	_prospect_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prospect_bar.offset_left = -460.0
	_prospect_bar.offset_top = -84.0
	_prospect_bar.offset_right = 460.0
	_prospect_bar.offset_bottom = -16.0
	_prospect_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prospect_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var pst: StyleBoxFlat = StyleBoxFlat.new()
	pst.bg_color = Color(0.06, 0.10, 0.18, 0.94)
	pst.border_color = Color("#F59E0B")
	pst.set_border_width_all(2)
	pst.set_corner_radius_all(10)
	pst.set_content_margin_all(10)
	_prospect_bar.add_theme_stylebox_override("panel", pst)
	add_child(_prospect_bar)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_prospect_bar.add_child(hbox)

	_prospect_label = Label.new()
	_prospect_label.text = "Inspección Previa 360°"
	_prospect_label.add_theme_color_override("font_color", Color("#FDE047"))
	hbox.add_child(_prospect_label)

	var b_flip: Button = Button.new()
	b_flip.text = "[V] Reverso"
	b_flip.pressed.connect(_on_btn_inspect_flip_pressed)
	hbox.add_child(b_flip)

	var b_zoom: Button = Button.new()
	b_zoom.text = "[Z] Zoom"
	b_zoom.pressed.connect(_on_btn_inspect_zoom_pressed)
	hbox.add_child(b_zoom)

	var b_corner: Button = Button.new()
	b_corner.text = "[C] Esquinas"
	b_corner.pressed.connect(_on_btn_inspect_corner_pressed)
	hbox.add_child(b_corner)

	var b_guide: Button = Button.new()
	b_guide.text = "[G] Guía"
	b_guide.pressed.connect(_on_btn_inspect_guide_pressed)
	hbox.add_child(b_guide)

	var b_lamp: Button = Button.new()
	b_lamp.text = "[L] Lámpara"
	b_lamp.pressed.connect(_on_btn_lamp_pressed)
	hbox.add_child(b_lamp)

	var b_uv: Button = Button.new()
	b_uv.text = "[U] Luz UV"
	b_uv.pressed.connect(_on_btn_uv_pressed)
	hbox.add_child(b_uv)

	_btn_prospect_buy = Button.new()
	_btn_prospect_buy.text = "Comprar Carta"
	_btn_prospect_buy.pressed.connect(_on_btn_prospect_buy_pressed)
	hbox.add_child(_btn_prospect_buy)

	var b_back: Button = Button.new()
	b_back.text = "[Esc] Devolver"
	b_back.pressed.connect(_on_btn_inspect_back_pressed)
	hbox.add_child(b_back)


func _build_loupe_and_toast_widgets() -> void:
	_loupe_panel = PanelContainer.new()
	_loupe_panel.name = "LoupeObservationPanel"
	_loupe_panel.visible = false
	_loupe_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loupe_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_loupe_panel.offset_left = 20.0
	_loupe_panel.offset_top = 156.0
	_loupe_panel.offset_right = 580.0
	_loupe_panel.offset_bottom = 268.0
	_loupe_style = StyleBoxFlat.new()
	_loupe_style.bg_color = Color(0.05, 0.09, 0.16, 0.90)
	_loupe_style.border_color = Color("#38BDF8")
	_loupe_style.set_border_width_all(2)
	_loupe_style.set_corner_radius_all(8)
	_loupe_style.set_content_margin_all(10)
	_loupe_panel.add_theme_stylebox_override("panel", _loupe_style)
	add_child(_loupe_panel)

	_loupe_label = Label.new()
	_loupe_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loupe_label.add_theme_font_size_override("font_size", 12)
	_loupe_label.add_theme_color_override("font_color", Color("#E2E8F0"))
	_loupe_panel.add_child(_loupe_label)

	_toast_vbox = VBoxContainer.new()
	_toast_vbox.name = "ToastStack"
	_toast_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_vbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toast_vbox.offset_left = -390.0
	_toast_vbox.offset_top = 158.0
	_toast_vbox.offset_right = -20.0
	_toast_vbox.offset_bottom = 360.0
	_toast_vbox.add_theme_constant_override("separation", 6)
	add_child(_toast_vbox)


func _apply_studio_theme() -> void:
	var th: Theme = StudioThemeBuilder.get_theme()
	var targets: Array[Control] = [
		_top_left_panel,
		_prompt_panel,
		_station_bar,
		_inspection_bar,
		_report_panel,
		_grader_bar,
		_prospect_bar,
		_collector_panel,
		_floating_card_tag,
		_pack_rip_bar,
		_pull_banner_panel,
		_pack_summary,
		_settings_modal,
		_binder_modal,
		_merchant_modal,
		_shipping_modal,
		_convention_modal,
		_main_menu,
	]
	for ctrl: Control in targets:
		if ctrl != null:
			ctrl.theme = th


func push_toast(message: String, accent: Color = Color("#38BDF8")) -> void:
	if _toast_vbox == null or message.is_empty():
		return
	var is_hl: bool = DisplayServer.get_name() == "headless"
	while _toast_vbox.get_child_count() >= 3:
		var old: Node = _toast_vbox.get_child(0)
		_toast_vbox.remove_child(old)
		if is_hl:
			old.free()
		else:
			old.queue_free()

	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pst: StyleBoxFlat = StyleBoxFlat.new()
	pst.bg_color = Color(0.06, 0.10, 0.18, 0.94)
	pst.border_color = accent
	pst.border_width_left = 4
	pst.border_width_top = 1
	pst.border_width_right = 1
	pst.border_width_bottom = 1
	pst.set_corner_radius_all(6)
	pst.set_content_margin_all(10)
	pill.add_theme_stylebox_override("panel", pst)

	var lbl: Label = Label.new()
	lbl.text = message
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color("#F8FAFC"))
	pill.add_child(lbl)
	_toast_vbox.add_child(pill)

	if not is_hl and is_inside_tree():
		var tw: Tween = create_tween()
		tw.tween_interval(3.4)
		tw.tween_property(pill, "modulate:a", 0.0, 0.45)
		tw.tween_callback(func() -> void:
			if is_instance_valid(pill):
				pill.queue_free()
		)


func _sync_fps_visibility() -> void:
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	var show_fps: bool = app_settings != null and app_settings.show_fps_counter
	if _fps_label != null:
		_fps_label.visible = show_fps
		if show_fps:
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	_sync_process_state()


func _sync_process_state() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var show_fps: bool = _fps_label != null and _fps_label.visible
	var show_reticle: bool = _reticle != null and _reticle.visible
	var show_hover_tag: bool = _floating_card_tag != null and _floating_card_tag.visible and _hover_card_active
	set_process(show_fps or show_reticle or show_hover_tag)


func _on_reticle_draw() -> void:
	if _reticle == null:
		return
	var c: Vector2 = _reticle.size * 0.5
	var dot_r: float = lerpf(2.1, 2.5, _reticle_hover_blend)
	dot_r = lerpf(dot_r, 1.7, _reticle_focus_blend * 0.5)

	_reticle.draw_circle(c, dot_r + 1.35, Color(0.04, 0.06, 0.10, 0.58))
	var dot_col: Color = Color(1.0, 0.965, 0.89, 0.92).lerp(Color("#FDE047"), _reticle_hover_blend)
	_reticle.draw_circle(c, dot_r, dot_col)

	if _reticle_hover_blend > 0.02:
		var ring_r: float = lerpf(4.8, 7.8, _reticle_hover_blend)
		var halo_col: Color = Color(0.04, 0.06, 0.10, 0.45 * _reticle_hover_blend)
		var ring_col: Color = Color(0.992, 0.878, 0.278, 0.92 * _reticle_hover_blend)
		_reticle.draw_arc(c, ring_r, 0.0, TAU, 28, halo_col, 3.0, true)
		_reticle.draw_arc(c, ring_r, 0.0, TAU, 28, ring_col, 1.6, true)

	if _reticle_focus_blend > 0.02:
		var inner_d: float = lerpf(12.5, 8.8, _reticle_focus_blend)
		var outer_d: float = inner_d + 4.2
		var tick_col: Color = Color(1.0, 0.965, 0.89, 0.74 * _reticle_focus_blend).lerp(Color("#FDE047"), _reticle_hover_blend * 0.65)
		var tick_halo: Color = Color(0.04, 0.06, 0.10, 0.44 * _reticle_focus_blend)
		var dirs: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
		for d: Vector2 in dirs:
			_reticle.draw_line(c + d * inner_d, c + d * outer_d, tick_halo, 2.6, true)
			_reticle.draw_line(c + d * inner_d, c + d * outer_d, tick_col, 1.3, true)


func _is_any_modal_visible() -> bool:
	return (
		(_main_menu != null and _main_menu.visible)
		or (_pack_summary != null and _pack_summary.visible)
		or (_settings_modal != null and _settings_modal.visible)
		or (_binder_modal != null and _binder_modal.visible)
		or (_merchant_modal != null and _merchant_modal.visible)
		or (_shipping_modal != null and _shipping_modal.visible)
		or (_convention_modal != null and _convention_modal.visible)
	)


func _refresh_reticle_visibility() -> void:
	if _reticle == null:
		return
	var full_modal_open: bool = (
		(_main_menu != null and _main_menu.visible)
		or (_pack_summary != null and _pack_summary.visible)
		or (_settings_modal != null and _settings_modal.visible)
		or (_binder_modal != null and _binder_modal.visible)
		or (_merchant_modal != null and _merchant_modal.visible)
		or (_shipping_modal != null and _shipping_modal.visible)
	)
	var conv_open: bool = (_convention_modal != null and _convention_modal.visible)
	var rep_open: bool = (_report_panel != null and _report_panel.visible)
	if _toast_vbox != null:
		_toast_vbox.visible = not full_modal_open
	if _collector_panel != null:
		_collector_panel.visible = (not full_modal_open) and (not conv_open) and (not rep_open)
	if _floating_card_tag != null:
		var allow_hover: bool = _hover_card_active and _is_in_station and (not _is_inspecting) and (not _is_pack_ripping) and (not _is_any_modal_visible())
		_floating_card_tag.visible = allow_hover
	_reticle.visible = (not _is_in_station) and (not _is_any_modal_visible())
	if _reticle.visible:
		_reticle.queue_redraw()
	_sync_process_state()


func _on_settings_modal_toggled(is_open: bool) -> void:
	if _settings_modal == null:
		return
	if is_open:
		_settings_modal.open_modal()
	else:
		_settings_modal.close_modal()
	_refresh_reticle_visibility()


func _on_binder_modal_toggled(is_open: bool) -> void:
	if _binder_modal == null:
		return
	if is_open:
		_binder_modal.open_modal()
	else:
		_binder_modal.close_modal()
	_refresh_reticle_visibility()


func _on_market_modal_toggled(is_open: bool) -> void:
	if _merchant_modal == null:
		return
	if is_open:
		_merchant_modal.open_modal()
	else:
		_merchant_modal.close_modal()
	_refresh_reticle_visibility()


func _on_shipping_modal_toggled(is_open: bool) -> void:
	if _shipping_modal == null:
		return
	if is_open:
		_shipping_modal.open_modal()
	else:
		_shipping_modal.close_modal()
	_refresh_reticle_visibility()


func _on_convention_modal_toggled(is_open: bool) -> void:
	if _convention_modal == null:
		return
	if is_open:
		_convention_modal.open_modal()
		if _top_left_panel != null:
			_top_left_panel.visible = false
		if _station_bar != null:
			_station_bar.visible = false
		if _convention_modal.is_live_show_active():
			var booth: ConventionBoothBuilder = _get_convention_booth()
			if _player != null and booth != null:
				var nb_idx: int = _convention_modal.get_exploring_neighbor_idx()
				if nb_idx >= 0:
					_player.enter_convention_camera(booth.get_neighbor_camera_anchor(nb_idx))
				else:
					_player.enter_convention_camera(booth.get_camera_anchor())
	else:
		_convention_modal.close_modal()
		if _top_left_panel != null:
			_top_left_panel.visible = not (_main_menu != null and _main_menu.visible)
		if _station_bar != null:
			_station_bar.visible = _is_in_station and not _is_inspecting and not _is_pack_ripping
		if _player != null:
			_player.exit_convention_camera()
		var booth_c: ConventionBoothBuilder = _get_convention_booth()
		if booth_c != null and not _convention_modal.is_live_show_active():
			booth_c.clear_showcase()
			booth_c.visible = false
	_refresh_reticle_visibility()


func _on_day_advanced(new_day: int, weekday_name: String, arrived_orders: int, new_offers: int) -> void:
	var note: String = "Día %d (%s)" % [new_day, weekday_name]
	if arrived_orders > 0:
		note += " • 📦 ¡Llegaron %d paquete(s) de Slabs en el mostrador [N]!" % arrived_orders
		push_toast("📦 ¡Llegaron %d paquete(s) de Slabs listos para abrir en [N]!" % arrived_orders, Color("#FDE047"))
	if new_offers > 0:
		note += " • 💰 %d oferta(s) nueva(s) en Mercado [M]" % new_offers
		push_toast("💰 Tienes %d nueva(s) oferta(s) de compradores en [M]" % new_offers, Color("#4ADE80"))
	if arrived_orders == 0 and new_offers == 0:
		push_toast("Nuevo día: Día %d (%s) — Nuevas cartas Raw disponibles en [M]" % [new_day, weekday_name], Color("#38BDF8"))
	_card_info_label.text = note
	_sync_career_status()


func _on_loupe_telemetry_changed(active: bool, payload: Dictionary) -> void:
	if not active or payload.is_empty():
		if _loupe_panel != null:
			_loupe_panel.visible = false
		return

	var co_code: String = str(payload.get("company_code", _selected_company_code))
	var z_ratio: float = float(payload.get("zoom_ratio", 0.0))
	var raw_pan: Variant = payload.get("pan_offset", Vector2.ZERO)
	var pan_v: Vector2 = raw_pan if raw_pan is Vector2 else Vector2.ZERO
	var is_back: bool = bool(payload.get("is_back_side", false))
	var guide_on: bool = bool(payload.get("guide_enabled", false))
	var is_graded: bool = bool(payload.get("is_graded", false))

	var f_ratio: String = str(payload.get("front_ratio_str", "50/50"))
	var b_ratio: String = str(payload.get("back_ratio_str", "50/50"))
	var c_verdict: String = str(payload.get("centering_verdict", ""))
	var s_verdict: String = str(payload.get("surface_verdict", ""))
	var uv_active: bool = bool(payload.get("uv_active", false))
	var uv_verdict: String = str(payload.get("uv_verdict", ""))
	var auth_alert: String = str(payload.get("authenticity_alert", ""))
	var has_dust: bool = bool(payload.get("has_dust", false))

	if _btn_inspect_clean != null:
		_btn_inspect_clean.visible = (not is_graded) and (not _is_prospect_preview) and has_dust
		var has_micro: bool = bool(payload.get("has_microfiber", false))
		_btn_inspect_clean.text = "Limpiar Polvo ✓" if has_micro else "Limpiar (Req. Kit $35)"

	if _centering_guide != null:
		var side_hint: String = "Medición %s: %s  |  %s" % [
			"Reverso" if is_back else "Frente",
			b_ratio if is_back else f_ratio,
			c_verdict,
		]
		_centering_guide.configure_overlay(co_code, z_ratio, pan_v, is_back, side_hint)

	var cur_val_u: float = float(payload.get("current_value_usd", 0.0))
	var proj_p10: float = float(payload.get("projected_pca10_usd", 0.0))
	var proj_bl: float = float(payload.get("projected_vgs_bl_usd", 0.0))

	if _btn_inspect_quick_list != null:
		_btn_inspect_quick_list.visible = not _is_prospect_preview
		_btn_inspect_quick_list.text = "[I] Publicar ($%.2f)" % maxf(0.50, cur_val_u)

	if _loupe_panel != null and _loupe_label != null:
		var show_loupe: bool = (not is_graded) and (guide_on or z_ratio >= 0.45 or uv_active)
		_loupe_panel.visible = show_loupe
		if show_loupe:
			if _loupe_style != null:
				if not auth_alert.is_empty():
					_loupe_style.border_color = Color("#EF4444")
				elif uv_active:
					_loupe_style.border_color = Color("#A855F7")
				else:
					_loupe_style.border_color = Color("#38BDF8")
			var val_line: String = "\nTasación: Raw $%.2f  →  PCA 10 ~$%.2f  |  VGS Black Label ~$%.2f" % [cur_val_u, proj_p10, proj_bl] if cur_val_u > 0.0 else ""
			var uv_line: String = ("\n" + uv_verdict) if not uv_verdict.is_empty() else ""
			_loupe_label.text = "LUPA DE TASACIÓN 10x  (%s)\nCentrado Frente: %s  |  Reverso: %s\n%s\n%s%s%s" % [
				co_code,
				f_ratio,
				b_ratio,
				c_verdict,
				s_verdict,
				val_line,
				uv_line,
			]


func _sync_career_status() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null or career.profile == null:
		return
	var stats: Dictionary = career.get_portfolio_stats()
	var sb_tag: String = " [SANDBOX]" if career.profile.sandbox_free_mode else ""
	var cur_cash: float = career.profile.cash_usd
	if _last_seen_cash_usd >= 0.0 and absf(cur_cash - _last_seen_cash_usd) >= 0.01:
		_spawn_cash_delta_popup(cur_cash - _last_seen_cash_usd)
	_last_seen_cash_usd = cur_cash

	if _career_label != null:
		_career_label.text = "Día %d (%s)%s | $%.2f | Sobres:%d Slv:%d Top:%d | Col:%d ($%.2f) | Rep:%d" % [
			career.profile.current_day,
			career.profile.get_weekday_name(),
			sb_tag,
			cur_cash,
			career.profile.sealed_packs,
			career.profile.penny_sleeves,
			career.profile.toploaders,
			int(stats.get("total_cards", 0)),
			float(stats.get("total_value_usd", 0.0)),
			career.profile.reputation_points,
		]

	var cur_sid: String = career.get_selected_pack_set_id()
	var card_db_s: Node = get_node_or_null("/root/CardDatabase")
	var cur_code: String = str(card_db_s.call("get_set_code", cur_sid)) if (card_db_s != null and card_db_s.has_method("get_set_code")) else "GPR"
	var cur_cnt: int = career.profile.get_packs_for_set(cur_sid)
	var dupes_prev: Dictionary = career.preview_duplicate_bulk(8.0)
	var dupes_cnt: int = int(dupes_prev.get("count", 0))
	var dex_stats: Dictionary = career.get_set_dex_progress(cur_sid)
	var dex_pct: float = float(dex_stats.get("completion_pct", 0.0))

	if _btn_open_pack != null:
		_btn_open_pack.text = "[P] Abrir Sobre (∞)" if career.profile.sandbox_free_mode else "[P] Abrir Sobre (%d)" % cur_cnt
	if _btn_deal_sample != null:
		_btn_deal_sample.text = "[R] Muestra Libre" if career.profile.sandbox_free_mode else "[R] Repartir Rápido"
	if _btn_pack_set != null:
		_btn_pack_set.text = "Set: %s (%d)" % [cur_code, cur_cnt]
	if _btn_station_binder != null:
		_btn_station_binder.text = "[B] Álbum (%.0f%% • %d Repes)" % [dex_pct, dupes_cnt] if dupes_cnt > 0 else "[B] Álbum (%.0f%%)" % dex_pct
	if _btn_station_market != null:
		var m_alerts: int = career.buyer_offers.size() + career.get_claimable_milestones_count()
		_btn_station_market.text = "[M] Mercado (%d ★)" % m_alerts if m_alerts > 0 else "[M] Mercado"
	if _btn_station_shipping != null:
		var r_cnt: int = career.get_ready_grading_orders_count()
		_btn_station_shipping.text = "[N] Envíos (📦 %d)" % r_cnt if r_cnt > 0 else "[N] Envíos"

	_sync_collector_dashboard(career)
	if _binder_modal != null and _binder_modal.visible:
		_binder_modal.refresh_view()
	if _merchant_modal != null and _merchant_modal.visible:
		_merchant_modal.refresh_view()
	if _shipping_modal != null and _shipping_modal.visible:
		_shipping_modal.refresh_view()
	if _convention_modal != null and _convention_modal.visible:
		_convention_modal.refresh_view()
	if not _is_card_slabbed and _btn_inspect_grade != null:
		_btn_inspect_grade.text = _format_grade_button_text()


func _on_binder_pull_to_mat(card_uid: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null or _card_showcase == null:
		return
	var inst: CardInstance = career.inventory.get_card(card_uid)
	if inst == null:
		return
	if _trophy_shelf != null:
		_trophy_shelf.remove_and_free_card_by_uid(card_uid)
	_card_showcase.spawn_inventory_card_to_mat(inst)
	if _binder_modal != null and _binder_modal.visible:
		_binder_modal.refresh_view()


func _on_binder_pull_to_shelf(card_uid: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null or _trophy_shelf == null:
		return
	var inst: CardInstance = career.inventory.get_card(card_uid)
	if inst == null:
		return
	_trophy_shelf.spawn_inventory_card_to_shelf(inst, -1, false, _card_showcase)
	if _binder_modal != null and _binder_modal.visible:
		_binder_modal.refresh_view()


func _on_binder_stow_card(card_uid: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var inst: CardInstance = career.inventory.get_card(card_uid)
	if inst == null:
		return
	if _card_showcase != null:
		_card_showcase.remove_and_free_card_by_uid(card_uid)
	if _trophy_shelf != null:
		_trophy_shelf.remove_and_free_card_by_uid(card_uid)
	career.stow_card_instance(inst)
	if _binder_modal != null and _binder_modal.visible:
		_binder_modal.refresh_view()


func _on_binder_stow_all_mat() -> void:
	if _card_showcase != null:
		_card_showcase.stow_all_to_collection()
	if _binder_modal != null and _binder_modal.visible:
		_binder_modal.refresh_view()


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


func _on_career_reset_requested() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if _card_inspection != null and _card_inspection.is_active():
		_card_inspection.end_inspection(true)
	if _trophy_shelf != null:
		var displayed: Array[Card3D] = _trophy_shelf.get_displayed_cards()
		for c: Card3D in displayed:
			if c != null and c.card_inst != null:
				_trophy_shelf.remove_and_free_card_by_uid(c.card_inst.instance_uid)
	var booth: ConventionBoothBuilder = _get_convention_booth()
	if booth != null:
		booth.clear_showcase()
		booth.visible = false
	if career != null:
		career.reset_career(true)
	if _card_showcase != null:
		_card_showcase.spawn_initial_showcase()
	if _player != null:
		_player.exit_convention_camera()
		_player.set_settings_open(false)
	_sync_career_status()


func _on_interaction_prompt_changed(prompt_text: String, is_visible: bool) -> void:
	_prompt_label.text = prompt_text
	_prompt_panel.visible = is_visible
	if _reticle != null and _reticle.visible:
		_reticle.queue_redraw()


func _on_station_mode_changed(is_in_station: bool, sub_view_name: String) -> void:
	_is_in_station = is_in_station
	if not is_in_station:
		_hover_card_active = false
	_refresh_reticle_visibility()
	_station_bar.visible = is_in_station and not _is_inspecting and not _is_pack_ripping
	if _pack_rip_bar != null:
		_pack_rip_bar.visible = is_in_station and _is_pack_ripping
	_inspection_bar.visible = is_in_station and _is_inspecting and not _is_prospect_preview
	if _prospect_bar != null:
		_prospect_bar.visible = is_in_station and _is_inspecting and _is_prospect_preview
	if is_in_station:
		_mode_label.text = "Estación de Escritorio — Vista: %s" % sub_view_name
	else:
		_mode_label.text = "Primera Persona — WASD moverse | Shift correr | Ctrl/C agacharse | B álbum | M mercado | N envíos | E interactuar | O ajustes"


func _on_lamp_mode_changed(mode_name: String, energy: float) -> void:
	_lamp_label.text = "Lámpara [L]: %s (%.1f)" % [mode_name, energy]


func _on_card_summary_changed(summary_text: String) -> void:
	_card_info_label.text = summary_text


func _on_inspection_state_changed(
	is_inspecting: bool,
	protection: String,
	guide_enabled: bool,
	is_from_shelf: bool
) -> void:
	_is_inspecting = is_inspecting
	if is_inspecting:
		_hover_card_active = false
	_centering_guide.visible = is_inspecting and guide_enabled
	_station_bar.visible = _is_in_station and not is_inspecting and not _is_pack_ripping
	_inspection_bar.visible = _is_in_station and is_inspecting and not _is_prospect_preview
	if _prospect_bar != null:
		_prospect_bar.visible = _is_in_station and is_inspecting and _is_prospect_preview

	var is_slabbed: bool = (protection == "slabbed")
	_is_card_slabbed = is_slabbed
	if _grader_bar != null:
		_grader_bar.visible = _is_in_station and is_inspecting and not is_slabbed and not _is_prospect_preview
	_btn_inspect_sleeve.disabled = is_slabbed
	_btn_inspect_toploader.disabled = is_slabbed
	_btn_inspect_grade.disabled = is_slabbed
	_btn_inspect_grade.text = "Ya Gradeada" if is_slabbed else _format_grade_button_text()
	if _btn_inspect_crack != null:
		_btn_inspect_crack.visible = is_slabbed and not _is_prospect_preview
	if _btn_inspect_clean != null and is_slabbed:
		_btn_inspect_clean.visible = false
	_btn_inspect_shelf.text = "[H] Bajar al Tapete" if is_from_shelf else "[H] Exhibir Repisa"

	_btn_inspect_sleeve.text = "[X] Quitar Sleeve" if protection == "sleeved" else "[X] Poner Sleeve"
	_btn_inspect_toploader.text = "[T] Quitar Toploader" if protection == "toploader" else "[T] Toploader"
	_btn_inspect_guide.text = "[G] Ocultar Guía" if guide_enabled else "[G] Guía Centrado"
	_refresh_reticle_visibility()


func _on_grader_selection_changed(company_code: String, fee_usd: float, tagline: String) -> void:
	_selected_company_code = company_code
	_selected_company_fee = fee_usd
	if _grader_tagline_label != null and not tagline.is_empty():
		_grader_tagline_label.text = tagline
	if not _is_card_slabbed:
		_btn_inspect_grade.text = _format_grade_button_text()
	_refresh_grader_buttons()


func _format_grade_button_text() -> String:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and career.should_enforce_costs():
		var exp_fee: float = career.get_express_grade_fee(_selected_company_code)
		return "[K] Express %s ($%d)" % [_selected_company_code, roundi(exp_fee)]
	return "[K] Gradear %s ($%d)" % [_selected_company_code, roundi(_selected_company_fee)]


func _on_prospect_preview_state_changed(
	active: bool,
	prospect_id: String,
	asking_price: float,
	context_tag: String
) -> void:
	_is_prospect_preview = active
	_active_prospect_id = prospect_id
	_active_prospect_context = context_tag
	if _prospect_bar != null:
		_prospect_bar.visible = active
	if _inspection_bar != null:
		_inspection_bar.visible = _is_in_station and _is_inspecting and not active
	if _grader_bar != null:
		_grader_bar.visible = _is_in_station and _is_inspecting and not _is_card_slabbed and not active

	if active:
		if _prospect_label != null:
			if context_tag == "market":
				_prospect_label.text = "Caza Raw ($%.2f) — Revisa bajo la lámpara" % asking_price
			else:
				_prospect_label.text = "Inspección de Convención — Revisa centrado y superficie"
		if _btn_prospect_buy != null:
			_btn_prospect_buy.visible = (context_tag == "market")
			_btn_prospect_buy.text = "Comprar por $%.2f" % asking_price
	else:
		var return_to: String = _return_modal_after_prospect
		var came_from_roam: bool = _entered_station_for_prospect
		_return_modal_after_prospect = ""
		_entered_station_for_prospect = false
		if came_from_roam and _player != null:
			_player.exit_desk_station(true)
		if return_to == "market" and _player != null:
			_player.set_market_open(true)
			if _merchant_modal != null:
				_merchant_modal.set_active_tab("hunt")
		elif return_to == "auction" and _player != null:
			_player.set_market_open(true)
			if _merchant_modal != null:
				_merchant_modal.set_active_tab("vip")
		elif return_to == "convention" and _player != null:
			_player.set_convention_open(true)


func _on_inspect_market_prospect(prospect_id: String) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	if career == null or card_db == null or _card_inspection == null:
		return
	var p: Dictionary = career.find_prospect(prospect_id)
	if p.is_empty():
		return
	var raw_cd: Variant = p.get("card_dict", {})
	if not (raw_cd is Dictionary):
		return
	var inst: CardInstance = CardInstance.from_dict(raw_cd as Dictionary)
	var cdef: CardDefinition = card_db.call("get_card_def", inst.definition_id) as CardDefinition
	if cdef == null:
		return

	_return_modal_after_prospect = "market"
	_entered_station_for_prospect = (_player != null and _player.current_mode != HybridPlayerController.Mode.DESK_STATION)
	if _player != null:
		_player.set_market_open(false)
		if _entered_station_for_prospect:
			_player.enter_desk_station(true, HybridPlayerController.StationView.MAT_CLOSEUP)
	_card_inspection.begin_prospect_preview(
		cdef,
		inst,
		prospect_id,
		float(p.get("asking_price_usd", 0.0)),
		"market",
		false
	)


func _on_inspect_convention_card(card_dict: Dictionary, label_text: String, ask_price: float) -> void:
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	if card_db == null or _card_inspection == null or card_dict.is_empty():
		return
	var inst: CardInstance = CardInstance.from_dict(card_dict)
	var cdef: CardDefinition = card_db.call("get_card_def", inst.definition_id) as CardDefinition
	if cdef == null:
		return

	_return_modal_after_prospect = "convention"
	_entered_station_for_prospect = (_player != null and _player.current_mode != HybridPlayerController.Mode.DESK_STATION)
	if _player != null:
		_player.set_convention_open(false)
		if _entered_station_for_prospect:
			_player.enter_desk_station(true, HybridPlayerController.StationView.MAT_CLOSEUP)
	_card_inspection.begin_prospect_preview(cdef, inst, label_text, ask_price, "convention", false)


func _on_btn_prospect_buy_pressed() -> void:
	if _active_prospect_context != "market" or _active_prospect_id.is_empty():
		return
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.purchase_raw_prospect(_active_prospect_id)
	_card_info_label.text = str(res.get("reason", ""))
	if bool(res.get("ok", false)) and _card_inspection != null:
		_card_inspection.end_inspection(false)


func _on_modal_advance_day_requested() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null:
		career.advance_day()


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


func _get_convention_booth() -> ConventionBoothBuilder:
	if _convention_booth == null or not is_instance_valid(_convention_booth):
		_convention_booth = get_node_or_null(convention_booth_path) as ConventionBoothBuilder
	return _convention_booth


func _refresh_grader_buttons() -> void:
	for code_key: Variant in _grader_buttons.keys():
		var code_str: String = str(code_key)
		var btn_var: Variant = _grader_buttons[code_key]
		if btn_var is Button:
			var btn: Button = btn_var
			btn.set_pressed_no_signal(code_str == _selected_company_code)


func _on_grading_report_ready(report: Dictionary) -> void:
	if report.is_empty():
		return
	var co_code: String = str(report.get("company_code", "PCA"))
	var co_name: String = str(report.get("company_name", "Premier Card Authenticators"))
	var label: String = str(report.get("label", ""))
	var cert: String = str(report.get("cert_number", ""))
	var raw_subs: Variant = report.get("subgrades", {})
	var subs: Dictionary = raw_subs if raw_subs is Dictionary else {}
	var factor: String = str(report.get("limiting_factor", "Ninguno"))
	var raw_val: float = float(report.get("raw_value_usd", 0.0))
	var slab_val: float = float(report.get("estimated_value_usd", 0.0))
	var fee_usd: float = float(report.get("submission_fee_usd", 15.0))
	var liq: String = str(report.get("liquidity_tier", ""))

	if bool(report.get("rejected_authenticity", false)):
		_report_title_label.text = "RECHAZO DE AUTENTICIDAD %s" % co_code
		_report_badge_label.text = "%s  •  SIN ENCAPSULAR" % label
		_report_subgrades_label.text = "Certificación denegada por departamento forense UV.\nLa carta se devuelve suelta (valor de mercado $0.00)."
		_report_factor_label.text = "Motivo: %s" % factor
		_report_value_label.text = "Tarifa retenida: $%.0f  |  Valor de mercado: $0.00" % fee_usd
		_report_panel.visible = true
		_refresh_reticle_visibility()
		return

	_report_title_label.text = "REPORTE OFICIAL %s — %s" % [co_code, co_name.to_upper()]
	_report_badge_label.text = "%s  •  Cert #%s" % [label, cert]

	var sub_c: float = float(subs.get("centering", 10.0))
	var sub_cr: float = float(subs.get("corners", 10.0))
	var sub_ed: float = float(subs.get("edges", 10.0))
	var sub_sf: float = float(subs.get("surface", 10.0))

	match co_code:
		"VGS":
			_report_subgrades_label.text = "Sub-notas Oficiales VGS:\nCentrado: %s  |  Esquinas: %s\nBordes: %s    |  Superficie: %s" % [
				_fmt_grade_num(sub_c),
				_fmt_grade_num(sub_cr),
				_fmt_grade_num(sub_ed),
				_fmt_grade_num(sub_sf),
			]
		"LGA":
			var s1000: int = int(report.get("score_1000", 0))
			_report_subgrades_label.text = "Ranking Algorítmico DIG: %d / 1000 pts\nCTR %d • CRN %d • EDG %d • SRF %d" % [
				s1000,
				roundi(sub_c * 100.0),
				roundi(sub_cr * 100.0),
				roundi(sub_ed * 100.0),
				roundi(sub_sf * 100.0),
			]
		"CGA":
			var cga_head: String = "Escala moderna CGA (medias notas, sin sub-notas impresas)"
			if bool(report.get("is_error_certified", false)):
				cga_head = "CGA Especialista en Errores: %s" % str(report.get("misprint_tag", "ERROR"))
			_report_subgrades_label.text = "%s\nDiagnóstico interno — CTR %.1f | CRN %.1f | EDG %.1f | SRF %.1f" % [
				cga_head,
				sub_c,
				sub_cr,
				sub_ed,
				sub_sf,
			]
		_:
			_report_subgrades_label.text = "Escala entera PCA (sin sub-notas impresas • Eye Appeal)\nDiagnóstico interno — CTR %.1f | CRN %.1f | EDG %.1f | SRF %.1f" % [
				sub_c,
				sub_cr,
				sub_ed,
				sub_sf,
			]

	var factor_lines: String = "Factor: %s" % factor
	var raw_forensic: Variant = report.get("forensic_findings", [])
	if raw_forensic is Array and not (raw_forensic as Array).is_empty():
		var f_arr: Array = raw_forensic
		for line: Variant in f_arr:
			factor_lines += "\n• %s" % str(line)
	if not liq.is_empty():
		factor_lines += "\nLiquidez: %s" % liq
	_report_factor_label.text = factor_lines
	_report_value_label.text = "Tarifa: $%.0f  |  Raw: $%.2f → Slab: $%.2f" % [fee_usd, raw_val, slab_val]
	_report_panel.visible = true
	_refresh_reticle_visibility()


func _on_grading_report_closed() -> void:
	_report_panel.visible = false
	_refresh_reticle_visibility()


func _fmt_grade_num(val: float) -> String:
	if is_equal_approx(val, roundf(val)):
		return str(int(roundf(val)))
	return "%.1f" % val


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


func _on_uv_mode_changed(is_active: bool) -> void:
	if _btn_inspect_uv != null:
		_btn_inspect_uv.set_pressed_no_signal(is_active)
		_btn_inspect_uv.text = "[U] UV ACTIVA" if is_active else "[U] Luz UV"


func _on_btn_uv_pressed() -> void:
	if _player != null:
		_player.toggle_desk_uv_blacklight()


func _on_btn_inspect_clean_pressed() -> void:
	if _card_inspection != null:
		var res: Dictionary = _card_inspection.clean_inspected_card_surface()
		var msg: String = str(res.get("reason", ""))
		if not msg.is_empty():
			push_toast(msg, Color("#38BDF8") if bool(res.get("ok", false)) else Color("#F87171"))


func _on_btn_inspect_crack_pressed() -> void:
	if _card_inspection != null:
		var res: Dictionary = _card_inspection.crack_inspected_slab()
		var msg: String = str(res.get("reason", ""))
		if not msg.is_empty():
			push_toast(msg, Color("#FDE047") if bool(res.get("ok", false)) else Color("#F87171"))


func _on_btn_pack_set_pressed() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var next_sid: String = career.cycle_selected_pack_set()
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	var set_name: String = str(card_db.call("get_set_display_name", next_sid)) if (card_db != null and card_db.has_method("get_set_display_name")) else next_sid
	var cnt: int = career.profile.get_packs_for_set(next_sid)
	push_toast("Sobre activo: %s (%d disponible(s))" % [set_name, cnt], Color("#38BDF8"))
	_sync_career_status()


func _on_binder_slab_cracked(card_uid: String, message: String) -> void:
	if _card_showcase != null:
		var c3d: Card3D = _card_showcase.find_card_by_uid(card_uid)
		if c3d != null:
			c3d.unencapsulate_slab()
	if _trophy_shelf != null:
		var s3d: Card3D = _trophy_shelf.find_card_by_uid(card_uid)
		if s3d != null:
			s3d.unencapsulate_slab()
	push_toast(message, Color("#FDE047"))


func _on_inspect_auction_card(card_dict: Dictionary, label_text: String, bid_price: float) -> void:
	var card_db: Node = get_node_or_null("/root/CardDatabase")
	if card_db == null or _card_inspection == null or card_dict.is_empty():
		return
	var inst: CardInstance = CardInstance.from_dict(card_dict)
	var cdef: CardDefinition = card_db.call("get_card_def", inst.definition_id) as CardDefinition
	if cdef == null:
		return
	_return_modal_after_prospect = "auction"
	_entered_station_for_prospect = (_player != null and _player.current_mode != HybridPlayerController.Mode.DESK_STATION)
	if _player != null:
		_player.set_market_open(false)
		if _entered_station_for_prospect:
			_player.enter_desk_station(true, HybridPlayerController.StationView.MAT_CLOSEUP)
	_card_inspection.begin_prospect_preview(cdef, inst, label_text, bid_price, "auction", false)


func _on_convention_neighbor_focus(booth_idx: int) -> void:
	var booth: ConventionBoothBuilder = _get_convention_booth()
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if booth == null or _player == null:
		return
	if booth_idx < 0:
		booth.clear_neighbor_showcase()
		_player.focus_convention_anchor(booth.get_camera_anchor(), true)
		return
	var nb_list: Array[Dictionary] = career.get_neighbor_booths() if career != null else []
	if booth_idx >= 0 and booth_idx < nb_list.size():
		booth.populate_neighbor_booth(booth_idx, nb_list[booth_idx])
	_player.focus_convention_anchor(booth.get_neighbor_camera_anchor(booth_idx), true)


func _on_pause_main_menu_requested() -> void:
	if _player != null:
		_player.set_settings_open(false)
	open_main_menu()


func _on_main_menu_slot_selected(slot_index: int, start_fresh: bool, sandbox_mode: bool) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if _card_inspection != null and _card_inspection.is_active():
		_card_inspection.end_inspection(true)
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
	push_toast("Ranura %d activa (Día %d)" % [slot_index, career.profile.current_day if (career != null and career.profile != null) else 1], Color("#FDE047"))


func _build_collector_dashboard_and_rip_widgets() -> void:
	# 1. Dashboard superior derecho estilo TCG Card Shop Simulator (Efectivo + Tendencia + Meta fijada)
	_collector_panel = PanelContainer.new()
	_collector_panel.name = "CollectorDashboardPanel"
	_collector_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_collector_panel.offset_left = -358.0
	_collector_panel.offset_top = 16.0
	_collector_panel.offset_right = -20.0
	_collector_panel.offset_bottom = 148.0
	_collector_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_collector_panel.grow_vertical = Control.GROW_DIRECTION_END
	var col_st: StyleBoxFlat = StyleBoxFlat.new()
	col_st.bg_color = Color(0.055, 0.085, 0.145, 0.93)
	col_st.border_color = Color("#F59E0B")
	col_st.border_width_left = 3
	col_st.border_width_top = 1
	col_st.border_width_right = 1
	col_st.border_width_bottom = 1
	col_st.set_corner_radius_all(8)
	col_st.set_content_margin_all(10)
	_collector_panel.add_theme_stylebox_override("panel", col_st)
	add_child(_collector_panel)

	var col_vb: VBoxContainer = VBoxContainer.new()
	col_vb.add_theme_constant_override("separation", 5)
	_collector_panel.add_child(col_vb)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	col_vb.add_child(top_hb)

	_collector_cash_label = Label.new()
	_collector_cash_label.name = "CollectorCashLabel"
	_collector_cash_label.text = "$180.00"
	_collector_cash_label.add_theme_font_size_override("font_size", 20)
	_collector_cash_label.add_theme_color_override("font_color", Color("#4ADE80"))
	top_hb.add_child(_collector_cash_label)

	var cash_spacer: Control = Control.new()
	cash_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(cash_spacer)

	_collector_day_trend_label = Label.new()
	_collector_day_trend_label.name = "CollectorDayTrendLabel"
	_collector_day_trend_label.text = "Día 1 • 🔥 FUEGO +12%"
	_collector_day_trend_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_collector_day_trend_label.add_theme_font_size_override("font_size", 12)
	_collector_day_trend_label.add_theme_color_override("font_color", Color("#FDE047"))
	top_hb.add_child(_collector_day_trend_label)

	var sep: HSeparator = HSeparator.new()
	col_vb.add_child(sep)

	_collector_goal_label = Label.new()
	_collector_goal_label.name = "CollectorGoalLabel"
	_collector_goal_label.text = "Meta: Primeros Pasos (0/1)"
	_collector_goal_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_collector_goal_label.add_theme_font_size_override("font_size", 11)
	_collector_goal_label.add_theme_color_override("font_color", Color("#E2E8F0"))
	col_vb.add_child(_collector_goal_label)

	var goal_row: HBoxContainer = HBoxContainer.new()
	goal_row.add_theme_constant_override("separation", 8)
	col_vb.add_child(goal_row)

	_collector_goal_bar = ProgressBar.new()
	_collector_goal_bar.name = "CollectorGoalBar"
	_collector_goal_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_collector_goal_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_collector_goal_bar.custom_minimum_size = Vector2(0.0, 10.0)
	_collector_goal_bar.min_value = 0.0
	_collector_goal_bar.max_value = 1.0
	_collector_goal_bar.value = 0.0
	_collector_goal_bar.show_percentage = false
	var pb_bg: StyleBoxFlat = StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.11, 0.16, 0.25, 0.95)
	pb_bg.set_corner_radius_all(4)
	var pb_fill: StyleBoxFlat = StyleBoxFlat.new()
	pb_fill.bg_color = Color("#F59E0B")
	pb_fill.set_corner_radius_all(4)
	_collector_goal_bar.add_theme_stylebox_override("background", pb_bg)
	_collector_goal_bar.add_theme_stylebox_override("fill", pb_fill)
	goal_row.add_child(_collector_goal_bar)

	_collector_claim_btn = Button.new()
	_collector_claim_btn.name = "BtnClaimPinnedGoal"
	_collector_claim_btn.text = "★ Reclamar"
	_collector_claim_btn.visible = false
	_collector_claim_btn.add_theme_font_size_override("font_size", 11)
	_collector_claim_btn.pressed.connect(_on_collector_claim_goal_pressed)
	goal_row.add_child(_collector_claim_btn)

	_cash_delta_root = Control.new()
	_cash_delta_root.name = "CashDeltaPopupRoot"
	_cash_delta_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cash_delta_root.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_cash_delta_root.offset_left = -358.0
	_cash_delta_root.offset_top = 16.0
	_cash_delta_root.offset_right = -20.0
	_cash_delta_root.offset_bottom = 148.0
	add_child(_cash_delta_root)

	# 2. Etiqueta flotante 3D de precio de mercado al pasar cursor sobre cartas del tapete o repisa
	_floating_card_tag = PanelContainer.new()
	_floating_card_tag.name = "FloatingCardPriceTag"
	_floating_card_tag.visible = false
	_floating_card_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floating_card_tag.custom_minimum_size = Vector2(276.0, 0.0)
	_floating_tag_style = StyleBoxFlat.new()
	_floating_tag_style.bg_color = Color(0.05, 0.08, 0.14, 0.94)
	_floating_tag_style.border_color = Color("#38BDF8")
	_floating_tag_style.border_width_left = 4
	_floating_tag_style.border_width_top = 1
	_floating_tag_style.border_width_right = 1
	_floating_tag_style.border_width_bottom = 1
	_floating_tag_style.set_corner_radius_all(8)
	_floating_tag_style.set_content_margin_all(9)
	_floating_card_tag.add_theme_stylebox_override("panel", _floating_tag_style)
	add_child(_floating_card_tag)

	var tag_vb: VBoxContainer = VBoxContainer.new()
	tag_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_vb.add_theme_constant_override("separation", 3)
	_floating_card_tag.add_child(tag_vb)

	_floating_tag_title = Label.new()
	_floating_tag_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floating_tag_title.add_theme_font_size_override("font_size", 13)
	_floating_tag_title.add_theme_color_override("font_color", Color("#F8FAFC"))
	tag_vb.add_child(_floating_tag_title)

	_floating_tag_price = Label.new()
	_floating_tag_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floating_tag_price.add_theme_font_size_override("font_size", 14)
	_floating_tag_price.add_theme_color_override("font_color", Color("#4ADE80"))
	tag_vb.add_child(_floating_tag_price)

	_floating_tag_meta = Label.new()
	_floating_tag_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floating_tag_meta.add_theme_font_size_override("font_size", 11)
	_floating_tag_meta.add_theme_color_override("font_color", Color("#CBD5E1"))
	tag_vb.add_child(_floating_tag_meta)

	_floating_tag_hint = Label.new()
	_floating_tag_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floating_tag_hint.add_theme_font_size_override("font_size", 10)
	_floating_tag_hint.add_theme_color_override("font_color", Color("#94A3B8"))
	tag_vb.add_child(_floating_tag_hint)

	# 3. Barra táctil de apertura de sobre (Fast-Rip [Q], Auto-Sleeve Hits y valor acumulado)
	_pack_rip_bar = PanelContainer.new()
	_pack_rip_bar.name = "PackRipBar"
	_pack_rip_bar.visible = false
	_pack_rip_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_pack_rip_bar.offset_left = -470.0
	_pack_rip_bar.offset_top = -84.0
	_pack_rip_bar.offset_right = 470.0
	_pack_rip_bar.offset_bottom = -16.0
	_pack_rip_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pack_rip_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var rip_st: StyleBoxFlat = StyleBoxFlat.new()
	rip_st.bg_color = Color(0.06, 0.095, 0.17, 0.95)
	rip_st.border_color = Color("#F59E0B")
	rip_st.set_border_width_all(2)
	rip_st.set_corner_radius_all(10)
	rip_st.set_content_margin_all(10)
	_pack_rip_bar.add_theme_stylebox_override("panel", rip_st)
	add_child(_pack_rip_bar)

	var rip_hb: HBoxContainer = HBoxContainer.new()
	rip_hb.add_theme_constant_override("separation", 10)
	rip_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	_pack_rip_bar.add_child(rip_hb)

	_pack_rip_status_label = Label.new()
	_pack_rip_status_label.text = "Sobre listo • Valor acumulado: $0.00"
	_pack_rip_status_label.add_theme_font_size_override("font_size", 13)
	_pack_rip_status_label.add_theme_color_override("font_color", Color("#FDE047"))
	rip_hb.add_child(_pack_rip_status_label)

	var btn_rip_next: Button = Button.new()
	btn_rip_next.name = "BtnPackRipNext"
	btn_rip_next.text = "[Espacio] Rasgar / Siguiente"
	btn_rip_next.pressed.connect(func() -> void:
		if _pack_opening == null:
			return
		if _pack_opening.current_state == PackOpeningController.State.PACK_READY or _pack_opening.current_state == PackOpeningController.State.TEARING:
			_pack_opening.complete_pack_tear()
		elif _pack_opening.current_state == PackOpeningController.State.REVEALING_STACK:
			_pack_opening.reveal_next_card()
	)
	rip_hb.add_child(btn_rip_next)

	_btn_pack_fast_rip = Button.new()
	_btn_pack_fast_rip.name = "BtnPackFastRip"
	_btn_pack_fast_rip.text = "[Q] Fast-Rip Todo"
	_btn_pack_fast_rip.pressed.connect(func() -> void:
		if _pack_opening != null:
			_pack_opening.reveal_all_remaining_fast()
	)
	rip_hb.add_child(_btn_pack_fast_rip)

	_btn_pack_auto_sleeve = Button.new()
	_btn_pack_auto_sleeve.name = "BtnPackAutoSleeve"
	_btn_pack_auto_sleeve.text = "Auto-Sleeve Hits $4+: OFF"
	_btn_pack_auto_sleeve.toggle_mode = true
	_btn_pack_auto_sleeve.toggled.connect(func(pressed_on: bool) -> void:
		if _pack_opening != null:
			_pack_opening.set_auto_sleeve_hits(pressed_on)
		_btn_pack_auto_sleeve.text = "Auto-Sleeve Hits $4+: ON" if pressed_on else "Auto-Sleeve Hits $4+: OFF"
	)
	rip_hb.add_child(_btn_pack_auto_sleeve)

	# 4. Banner superior de carta revelada durante apertura (estilo Rip It!)
	_pull_banner_panel = PanelContainer.new()
	_pull_banner_panel.name = "PullRevealBanner"
	_pull_banner_panel.visible = false
	_pull_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pull_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pull_banner_panel.offset_left = -280.0
	_pull_banner_panel.offset_top = 156.0
	_pull_banner_panel.offset_right = 280.0
	_pull_banner_panel.offset_bottom = 224.0
	_pull_banner_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pull_banner_style = StyleBoxFlat.new()
	_pull_banner_style.bg_color = Color(0.055, 0.09, 0.16, 0.94)
	_pull_banner_style.border_color = Color("#F59E0B")
	_pull_banner_style.set_border_width_all(2)
	_pull_banner_style.set_corner_radius_all(10)
	_pull_banner_style.set_content_margin_all(10)
	_pull_banner_panel.add_theme_stylebox_override("panel", _pull_banner_style)
	add_child(_pull_banner_panel)

	var pull_vb: VBoxContainer = VBoxContainer.new()
	pull_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pull_vb.add_theme_constant_override("separation", 2)
	_pull_banner_panel.add_child(pull_vb)

	_pull_banner_title = Label.new()
	_pull_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pull_banner_title.add_theme_font_size_override("font_size", 15)
	_pull_banner_title.add_theme_color_override("font_color", Color("#FDE047"))
	pull_vb.add_child(_pull_banner_title)

	_pull_banner_sub = Label.new()
	_pull_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pull_banner_sub.add_theme_font_size_override("font_size", 12)
	_pull_banner_sub.add_theme_color_override("font_color", Color("#E2E8F0"))
	pull_vb.add_child(_pull_banner_sub)


func _sync_collector_dashboard(career: CareerManager) -> void:
	if _collector_panel == null or career == null or career.profile == null:
		return
	if _collector_cash_label != null:
		_collector_cash_label.text = "$%.2f" % career.profile.cash_usd
	if _collector_day_trend_label != null:
		var trend: Dictionary = career.get_daily_market_trend()
		var elem_en: String = str(trend.get("hot_element", "fire"))
		var elem_es: String = _translate_element_name(elem_en)
		var pct: int = roundi((float(trend.get("hot_bonus_mult", 1.12)) - 1.0) * 100.0)
		_collector_day_trend_label.text = "Día %d (%s) • 🔥 %s +%d%%" % [
			career.profile.current_day,
			career.profile.get_weekday_name().substr(0, 3),
			elem_es,
			pct,
		]

	var pinned: Dictionary = career.get_next_pinned_milestone()
	_pinned_milestone_id = str(pinned.get("id", ""))
	if pinned.is_empty():
		if _collector_goal_label != null:
			_collector_goal_label.text = "★ ¡Todas las metas de carrera completadas!"
		if _collector_goal_bar != null:
			_collector_goal_bar.value = 1.0
		if _collector_claim_btn != null:
			_collector_claim_btn.visible = false
	else:
		var title: String = str(pinned.get("title", "Meta"))
		var cur_v: int = int(pinned.get("current_value", 0))
		var tgt_v: int = maxi(1, int(pinned.get("target", 1)))
		var can_claim: bool = bool(pinned.get("can_claim", false))
		var rew_cash: float = float(pinned.get("reward_cash_usd", 0.0))
		if _collector_goal_label != null:
			_collector_goal_label.text = (
				"★ ¡META LISTA! %s (+$%.0f)" % [title, rew_cash]
				if can_claim else
				"Meta: %s (%d/%d)" % [title, cur_v, tgt_v]
			)
			_collector_goal_label.add_theme_color_override("font_color", Color("#4ADE80") if can_claim else Color("#E2E8F0"))
		if _collector_goal_bar != null:
			_collector_goal_bar.value = clampf(float(pinned.get("progress_ratio", 0.0)), 0.0, 1.0)
		if _collector_claim_btn != null:
			_collector_claim_btn.visible = can_claim


func _on_collector_claim_goal_pressed() -> void:
	if _pinned_milestone_id.is_empty():
		return
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.claim_milestone(_pinned_milestone_id)
	var msg: String = str(res.get("reason", ""))
	if not msg.is_empty():
		push_toast(msg, Color("#FDE047") if bool(res.get("ok", false)) else Color("#F87171"))


func _spawn_cash_delta_popup(delta_usd: float) -> void:
	if _cash_delta_root == null or DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var is_pos: bool = delta_usd >= 0.0
	lbl.text = "+$%.2f" % delta_usd if is_pos else "-$%.2f" % absf(delta_usd)
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color("#4ADE80") if is_pos else Color("#F87171"))
	lbl.position = Vector2(18.0, 34.0)
	_cash_delta_root.add_child(lbl)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", -8.0, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.05).set_delay(0.25)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(lbl):
			lbl.queue_free()
	)


func _on_pack_opening_state_changed(is_active: bool, payload: Dictionary) -> void:
	_is_pack_ripping = is_active
	if is_active:
		_hover_card_active = false
	if _station_bar != null:
		_station_bar.visible = _is_in_station and not _is_inspecting and not is_active
	if _pack_rip_bar != null:
		_pack_rip_bar.visible = _is_in_station and is_active
	if is_active and not payload.is_empty():
		_update_pack_rip_bar_status(payload)
	elif not is_active and _pull_banner_panel != null:
		_pull_banner_panel.visible = false
	_refresh_reticle_visibility()


func _update_pack_rip_bar_status(payload: Dictionary) -> void:
	var st: int = int(payload.get("state", 0))
	var rev_cnt: int = int(payload.get("revealed_count", 0))
	var tot_cnt: int = maxi(5, int(payload.get("total_count", 5)))
	var run_val: float = float(payload.get("running_value_usd", 0.0))
	var streak: int = maxi(1, int(payload.get("streak", 1)))
	var auto_slv: bool = bool(payload.get("auto_sleeve_hits", false))
	if _pack_rip_status_label != null:
		if st == PackOpeningController.State.PACK_READY or st == PackOpeningController.State.TEARING:
			_pack_rip_status_label.text = "Rasga el sobre (arrastra o [Espacio]) • 🔥 Racha x%d" % streak
		else:
			_pack_rip_status_label.text = "Carta %d/%d • Acumulado: $%.2f • 🔥 Racha x%d" % [
				mini(rev_cnt + 1, tot_cnt), tot_cnt, run_val, streak
			]
	if _btn_pack_auto_sleeve != null:
		_btn_pack_auto_sleeve.set_pressed_no_signal(auto_slv)
		_btn_pack_auto_sleeve.text = "Auto-Sleeve Hits $4+: ON" if auto_slv else "Auto-Sleeve Hits $4+: OFF"


func _on_pack_card_revealed(card_payload: Dictionary, pack_progress: Dictionary) -> void:
	if not pack_progress.is_empty():
		_update_pack_rip_bar_status(pack_progress)
	if _pull_banner_panel == null or DisplayServer.get_name() == "headless":
		return
	var cname: String = str(card_payload.get("name", "Carta"))
	var val_usd: float = float(card_payload.get("market_value_usd", 0.0))
	var rarity: String = str(card_payload.get("rarity", "common"))
	var finish: String = str(card_payload.get("finish", "standard")).to_upper().replace("_", " ")
	var is_new: bool = bool(card_payload.get("is_new_dex", false))
	var is_gem: bool = bool(card_payload.get("is_gem_candidate", false))
	var copies: int = maxi(1, int(card_payload.get("copy_count", 1)))
	var prot: String = str(card_payload.get("protection", "raw"))

	var accent: Color = _rarity_accent_color(rarity)
	if _pull_banner_style != null:
		_pull_banner_style.border_color = Color("#FDE047") if is_new else accent
	if _pull_banner_title != null:
		var badge: String = "★ ¡NUEVA EN SET DEX!" if is_new else "REPETIDA (x%d)" % copies
		_pull_banner_title.text = "%s   •   %s   •   $%.2f" % [badge, cname, val_usd]
		_pull_banner_title.add_theme_color_override("font_color", Color("#FDE047") if is_new else accent)
	if _pull_banner_sub != null:
		var extra: String = "  •  ✦ Candidata PCA 10" if is_gem else ""
		var slv_txt: String = "  •  🛡 Auto-Enfundada" if prot == "sleeved" else ""
		_pull_banner_sub.text = "%s  •  %s%s%s" % [rarity.to_upper().replace("_", " "), finish, extra, slv_txt]

	_pull_banner_panel.visible = true
	_pull_banner_panel.modulate.a = 1.0
	if _pull_banner_tween != null and _pull_banner_tween.is_valid():
		_pull_banner_tween.kill()
	if is_inside_tree():
		_pull_banner_tween = create_tween()
		_pull_banner_tween.tween_interval(1.65)
		_pull_banner_tween.tween_property(_pull_banner_panel, "modulate:a", 0.0, 0.35)
		_pull_banner_tween.tween_callback(func() -> void:
			if _pull_banner_panel != null:
				_pull_banner_panel.visible = false
		)


func _on_pack_completed_summary(summary: Dictionary) -> void:
	_is_pack_ripping = false
	if _pack_rip_bar != null:
		_pack_rip_bar.visible = false
	if _pull_banner_panel != null:
		_pull_banner_panel.visible = false
	if _station_bar != null:
		_station_bar.visible = _is_in_station and not _is_inspecting
	if _pack_summary != null and bool(summary.get("interactive", false)):
		_pack_summary.open_summary(summary)
	_refresh_reticle_visibility()


func _on_card_hover_telemetry_changed(is_hovering: bool, payload: Dictionary) -> void:
	if not is_hovering or payload.is_empty():
		_hover_card_active = false
		if _floating_card_tag != null:
			_floating_card_tag.visible = false
		_sync_process_state()
		return

	_hover_card_active = true
	var raw_pos: Variant = payload.get("world_pos", Vector3.ZERO)
	_hover_card_world_pos = raw_pos if raw_pos is Vector3 else Vector3.ZERO

	var cname: String = str(payload.get("name", "Carta"))
	var cnum: String = str(payload.get("collector_number", ""))
	var set_code: String = str(payload.get("set_code", "GPR"))
	var rarity: String = str(payload.get("rarity", "common"))
	var finish: String = str(payload.get("finish", "standard")).to_upper().replace("_", " ")
	var mkt_val: float = float(payload.get("market_value_usd", 0.0))
	var proj_10: float = float(payload.get("projected_pca10_usd", 0.0))
	var is_hot: bool = bool(payload.get("is_hot_trend", false))
	var hot_pct: int = int(payload.get("hot_bonus_pct", 0))
	var grade_badge: String = str(payload.get("grade_badge", "RAW"))
	var is_graded: bool = bool(payload.get("is_graded", false))
	var copies: int = maxi(1, int(payload.get("copy_count", 1)))
	var has_dust: bool = bool(payload.get("has_dust", false))
	var is_fav: bool = bool(payload.get("is_favorite", false))
	var on_shelf: bool = bool(payload.get("on_shelf", false))

	if _floating_tag_style != null:
		_floating_tag_style.border_color = Color("#F59E0B") if is_hot else _rarity_accent_color(rarity)
	if _floating_tag_title != null:
		var fav_pfx: String = "★ " if is_fav else ""
		_floating_tag_title.text = "%s%s  [%s #%s]" % [fav_pfx, cname, set_code, cnum]
	if _floating_tag_price != null:
		var hot_txt: String = "  🔥 +%d%%" % hot_pct if is_hot else ""
		var p10_txt: String = "" if is_graded else "   •   PCA 10 ~$%.2f" % proj_10
		_floating_tag_price.text = "Valor: $%.2f%s%s" % [mkt_val, hot_txt, p10_txt]
	if _floating_tag_meta != null:
		var dust_txt: String = " • Polvo" if has_dust else ""
		var loc_txt: String = "Repisa • " if on_shelf else ""
		_floating_tag_meta.text = "%s%s • %s • Copias: x%d%s" % [loc_txt, grade_badge, finish, copies, dust_txt]
	if _floating_tag_hint != null:
		_floating_tag_hint.text = "Clic: Inspeccionar 360°" if on_shelf else "Clic: Voltear • Doble clic / [F]: Inspeccionar 360°"

	_refresh_reticle_visibility()
	if _floating_card_tag != null and _floating_card_tag.visible:
		_update_floating_card_tag_position()


func _update_floating_card_tag_position() -> void:
	if _floating_card_tag == null or not _hover_card_active:
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null:
		return
	var anchor_world: Vector3 = _hover_card_world_pos + Vector3(0.0, 0.055, 0.0)
	if cam.is_position_behind(anchor_world):
		_floating_card_tag.visible = false
		return
	var screen_pt: Vector2 = cam.unproject_position(anchor_world)
	var vp_size: Vector2 = vp.get_visible_rect().size
	var tag_size: Vector2 = _floating_card_tag.size
	if tag_size.x < 10.0:
		tag_size = _floating_card_tag.get_combined_minimum_size()
	var target_pos: Vector2 = Vector2(screen_pt.x - tag_size.x * 0.5, screen_pt.y - tag_size.y - 22.0)
	target_pos.x = clampf(target_pos.x, 16.0, maxf(16.0, vp_size.x - tag_size.x - 16.0))
	target_pos.y = clampf(target_pos.y, 16.0, maxf(16.0, vp_size.y - tag_size.y - 96.0))
	_floating_card_tag.position = target_pos


func _on_btn_inspect_quick_list_pressed() -> void:
	if _card_inspection == null:
		return
	var res: Dictionary = _card_inspection.quick_list_inspected_card()
	var msg: String = str(res.get("reason", ""))
	if not msg.is_empty():
		push_toast(msg, Color("#4ADE80") if bool(res.get("ok", false)) else Color("#F87171"))


func _on_pack_summary_inspect_card(uid: String) -> void:
	if _pack_summary != null:
		_pack_summary.close_summary()
	if _card_showcase == null or _player == null or uid.is_empty():
		return
	var c3d: Card3D = _card_showcase.find_card_by_uid(uid)
	if c3d != null:
		_player.inspect_card_in_hand(c3d)


func _on_pack_summary_auto_sleeve() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.auto_sleeve_hits(4.0, true)
	_refresh_playmat_card_protections()
	if _pack_summary != null and _pack_summary.visible:
		_pack_summary.refresh_view()
	var msg: String = str(res.get("reason", ""))
	if not msg.is_empty():
		push_toast(msg, Color("#38BDF8") if bool(res.get("ok", false)) else Color("#F87171"))


func _on_pack_summary_sell_dupes(pack_uids: Array[String]) -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career == null:
		return
	var res: Dictionary = career.sell_duplicate_bulk(12.0, pack_uids)
	if _pack_summary != null and _pack_summary.visible:
		_pack_summary.refresh_view()
	var msg: String = str(res.get("reason", ""))
	if not msg.is_empty():
		push_toast(msg, Color("#4ADE80") if bool(res.get("ok", false)) else Color("#F87171"))


func _refresh_playmat_card_protections() -> void:
	if _card_showcase == null:
		return
	for c3d: Card3D in _card_showcase.get_spawned_cards():
		if is_instance_valid(c3d) and c3d.card_inst != null:
			c3d.set_protection_state(c3d.card_inst.protection, true)


func _translate_element_name(elem: String) -> String:
	match elem.to_lower():
		"fire":
			return "FUEGO"
		"water":
			return "AGUA"
		"grass":
			return "PLANTA"
		"electric":
			return "RAYO"
		"psychic":
			return "PSÍQUICO"
		"metal":
			return "METAL"
		"dragon":
			return "DRAGÓN"
		_:
			return elem.to_upper()


func _rarity_accent_color(rarity: String) -> Color:
	match rarity.to_lower():
		"hyper_rare_gold":
			return Color("#FDE047")
		"illustration_rare":
			return Color("#C084FC")
		"double_rare_ex":
			return Color("#F59E0B")
		"holo_rare":
			return Color("#38BDF8")
		"uncommon":
			return Color("#4ADE80")
		_:
			return Color("#94A3B8")
