extends SceneTree
## Herramienta de desarrollo: recorre los estados principales de la GUI y guarda capturas PNG.
## Uso (necesita ventana, no headless):
##   Godot_v4.7.2-stable_win64.exe --path . -s res://tools/capture_ui.gd -- <carpeta_salida>
## No toca las partidas guardadas: desactiva el autoguardado y usa una sesión fresca en Sandbox.

var _out_dir: String = "user://ui_captures"
var _room: Node = null
var _hud: DeskHUD = null
var _player: HybridPlayerController = null
var _career: CareerManager = null
var _frame: int = 0
var _step: int = 0
var _wait_until: int = 40

var _steps: Array[Callable] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(_out_dir)

	# Los autoloads ejecutan _ready() (y cargan la partida del jugador) después de _initialize():
	# el aislamiento y la escena se montan en el primer paso, ya con CareerData listo.
	_steps = [
		func() -> void:
			_career = root.get_node_or_null("CareerData") as CareerManager
			if _career == null:
				push_error("capture_ui: CareerData no disponible; se aborta para no tocar partidas.")
				quit(1)
				return
			_career.isolate_from_player_saves()
			var cap_args: PackedStringArray = OS.get_cmdline_user_args()
			var app_s: AppSettingsManager = root.get_node_or_null("AppSettings") as AppSettingsManager
			if app_s != null:
				# Segundo argumento opcional: escala de interfaz a capturar (sin guardarla en settings.json).
				app_s.set_ui_scale(float(cap_args[1]) if cap_args.size() > 1 else 1.0, false)
			_career.begin_fresh_showcase_session()
			_career.set_sandbox_free_mode(true)
			_room = (load("res://scenes/room/desk_room.tscn") as PackedScene).instantiate()
			root.add_child(_room)
			_hud = _room.get_node_or_null("DeskHUD") as DeskHUD
			_player = _room.get_node_or_null("Player") as HybridPlayerController
			_wait(40),
		func() -> void: _shot("00_main_menu"),
		func() -> void:
			_hud.close_main_menu()
			_wait(30),
		func() -> void: _shot("01_free_roam"),
		func() -> void:
			_player.enter_desk_station(true)
			_wait(40),
		func() -> void: _shot("02_station"),
		func() -> void:
			_player.start_booster_pack(4242, true)
			_wait(40),
		func() -> void: _shot("03_pack_ready"),
		func() -> void:
			var po: PackOpeningController = _room.get_node_or_null("DeskStation/PackOpeningRig") as PackOpeningController
			if po != null:
				po.complete_pack_tear(true)
			_wait(70),
		func() -> void:
			var po: PackOpeningController = _room.get_node_or_null("DeskStation/PackOpeningRig") as PackOpeningController
			if po != null:
				po.reveal_next_card()
				po.reveal_next_card()
			_wait(40),
		func() -> void: _shot("04_pack_reveal"),
		func() -> void:
			var po: PackOpeningController = _room.get_node_or_null("DeskStation/PackOpeningRig") as PackOpeningController
			if po != null:
				po.reveal_all_remaining_fast()
			_wait(120),
		func() -> void: _shot("05_pack_summary"),
		func() -> void:
			var summary: PackSummaryOverlay = _hud.get_pack_summary_overlay()
			if summary != null and summary.visible:
				summary.close_summary()
			var showcase: DeskCardShowcase = _room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
			if showcase != null and not showcase.get_spawned_cards().is_empty():
				_player.inspect_card_in_hand(showcase.get_spawned_cards()[0], true)
			_wait(60),
		func() -> void: _shot("06_inspect"),
		func() -> void:
			var insp_p: CardInspectionController = _room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
			if insp_p != null and insp_p.inspected_card != null:
				_hud.open_phone_for_card(insp_p.inspected_card.card_inst, "En tu mano", true)
			_wait(40),
		func() -> void: _shot("06b_phone_quote"),
		func() -> void:
			_hud.get_phone().app.show_tab(ColeqtrApp.TAB_PORTFOLIO)
			_wait(10),
		func() -> void: _shot("06c_phone_portfolio"),
		func() -> void:
			_hud.get_phone().app.show_tab(ColeqtrApp.TAB_TRENDS)
			_wait(10),
		func() -> void: _shot("06d_phone_trends"),
		func() -> void:
			_player.set_phone_open(false)
			_wait(30),
		func() -> void:
			var insp: CardInspectionController = _room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
			if insp != null and insp.is_active():
				insp.end_inspection(true)
			_wait(20)
			_player.set_binder_open(true)
			_wait(40),
		func() -> void: _shot("07_binder"),
		func() -> void:
			var binder: CollectionBinderModal = _hud.get_node_or_null("CollectionBinderModal") as CollectionBinderModal
			if binder != null:
				binder.call("_on_tab_selected", "set_dex")
			_wait(60),
		func() -> void: _shot("07b_set_dex"),
		func() -> void:
			_player.set_binder_open(false)
			_player.set_market_open(true)
			_wait(40),
		func() -> void: _shot("08_market"),
		func() -> void:
			_player.set_market_open(false)
			_player.set_shipping_open(true)
			_wait(40),
		func() -> void: _shot("09_shipping"),
		func() -> void:
			_player.set_shipping_open(false)
			_player.set_settings_open(true)
			_wait(40),
		func() -> void: _shot("10_settings"),
	]


func _wait(frames: int) -> void:
	_wait_until = _frame + frames


func _shot(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("captura: ", path)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < _wait_until:
		return false
	if _step >= _steps.size():
		if _career != null:
			_career.auto_persist_enabled = false
		return true
	var current: Callable = _steps[_step]
	_step += 1
	_wait_until = _frame + 1
	current.call()
	return false
