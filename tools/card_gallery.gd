extends SceneTree
## Herramienta de desarrollo: renderiza el frente de todas las cartas de un set en una cuadrícula PNG.
## Uso (necesita ventana):
##   Godot_v4.7.2-stable_win64.exe --path . -s res://tools/card_gallery.gd -- <set_id> <salida.png>

const COLS: int = 5
const CELL: Vector2 = Vector2(250.0, 350.0)

var _set_id: String = "set_01_origins"
var _out: String = "user://card_gallery.png"
var _frame: int = 0
var _grid: GridContainer = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_set_id = args[0]
	if args.size() > 1:
		_out = args[1]


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		var card_db: CardDatabaseManager = root.get_node_or_null("CardDatabase") as CardDatabaseManager
		if card_db == null:
			push_error("card_gallery: CardDatabase no disponible.")
			quit(1)
			return false
		var cards: Array[CardDefinition] = card_db.get_all_set_cards(_set_id)
		var bg: ColorRect = ColorRect.new()
		bg.color = Color("#1A1612")
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(bg)
		_grid = GridContainer.new()
		_grid.columns = COLS
		_grid.position = Vector2(10.0, 10.0)
		_grid.add_theme_constant_override("h_separation", 8)
		_grid.add_theme_constant_override("v_separation", 8)
		root.add_child(_grid)
		for cdef: CardDefinition in cards:
			var tex: TextureRect = TextureRect.new()
			tex.custom_minimum_size = CELL
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var fin: String = cdef.supported_finishes[0] if not cdef.supported_finishes.is_empty() else "standard"
			var inst: CardInstance = CardInstance.create_new("gallery_%s" % cdef.id, cdef.id, cdef.set_id, fin, CardCondition.create_from_params(1, 0.5, 0.5, 0.0, 0.0, 0.0))
			_grid.add_child(tex)
			CardFaceRenderer.apply_front_to_texture_rect(_grid, cdef, inst, tex)
	if _frame == 90:
		var img: Image = root.get_texture().get_image()
		img.save_png(_out)
		print("galería: ", _out)
		return true
	return false
