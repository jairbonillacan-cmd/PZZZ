extends SceneTree
## Humo de shaders con renderizador real (necesita ventana, no headless).
## `--headless` usa el renderizador "dummy" y nunca compila .gdshader, así que verify.ps1 no detecta errores de shader.
## Uso:
##   Godot_v4.7.2-stable_win64_console.exe --path . --resolution 640x360 --position 40,40 -s res://tools/shader_smoke.gd
## Carga el estudio sobre una sesión aislada (RULES.md 4.3), voltea una carta y encapsula dos slabs para forzar la
## compilación de card_front, card_back, slab_label y slab_acrylic, y termina en ~1.5 s. La salida no debe contener
## líneas "SHADER ERROR" ni "ERROR" (se pueden filtrar con findstr). No toca las partidas del jugador.

const WARMUP_FRAMES: int = 5
const STAGE_FRAMES: int = 40
const END_FRAMES: int = 90

var _frame: int = 0
var _room: Node = null
var _career: CareerManager = null


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == WARMUP_FRAMES:
		# Los autoloads ejecutan _ready() después de _initialize(): el aislamiento se hace en el primer frame útil.
		_career = root.get_node_or_null("CareerData") as CareerManager
		if _career == null:
			push_error("shader_smoke: CareerData no disponible; se aborta para no tocar partidas.")
			quit(1)
			return true
		_career.isolate_from_player_saves()
		_career.begin_fresh_showcase_session()
		_career.set_sandbox_free_mode(true)
		_room = (load("res://scenes/room/desk_room.tscn") as PackedScene).instantiate()
		root.add_child(_room)
	if _frame == STAGE_FRAMES:
		if _room == null:
			push_error("shader_smoke: desk_room.tscn no se pudo instanciar.")
			quit(1)
			return true
		var showcase: DeskCardShowcase = _room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
		var player: HybridPlayerController = _room.get_node_or_null("Player") as HybridPlayerController
		var card_db: CardDatabaseManager = root.get_node_or_null("CardDatabase") as CardDatabaseManager
		if player != null:
			player.enter_desk_station(true)
		var cards: Array[Card3D] = showcase.get_spawned_cards() if showcase != null else []
		if cards.size() >= 3 and card_db != null:
			cards[0].flip_card(true) # reverso a la vista
			cards[1].encapsulate_in_slab(card_db.get_grading_config("VGS"), true)
			cards[2].encapsulate_in_slab(card_db.get_grading_config("PCA"), true)
	if _frame == END_FRAMES:
		print("SHADER SMOKE DONE")
		_career.auto_persist_enabled = false
		return true
	return false
