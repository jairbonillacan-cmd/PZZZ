class_name CardRenderCache
extends RefCounted
## Caché LRU en memoria de texturas horneadas (frentes, reversos y sobre) + cola limitada de lectura GPU por frame.

const MAX_FRONT_ENTRIES: int = 64
const MAX_BACK_ENTRIES: int = 32
const MAX_READBACKS_PER_FRAME: int = 2

static var _front_cache: Dictionary = {}
static var _front_order: Array[String] = []
static var _back_cache: Dictionary = {}
static var _back_order: Array[String] = []
static var _pack_foil_tex: ImageTexture = null

static var _readback_frame: int = -1
static var _readbacks_this_frame: int = 0


static func build_front_key(card_def: CardDefinition, card_inst: CardInstance) -> String:
	var def_id: String = card_def.id if card_def != null else "unknown"
	var finish: String = card_inst.finish if card_inst != null else "standard"
	var cond: CardCondition = card_inst.condition if (card_inst != null and card_inst.condition != null) else null
	var qx: int = roundi((cond.centering_x if cond != null else 0.50) * 200.0)
	var qy: int = roundi((cond.centering_y if cond != null else 0.50) * 200.0)
	return "%s|%s|%d|%d" % [def_id, finish, qx, qy]


static func build_back_key(card_def: CardDefinition, cond: CardCondition) -> String:
	var layout: String = card_def.art_layout if card_def != null else "standard_frame"
	var full_flag: String = "F" if (layout == "full_art" or layout == "full_art_gold") else "S"
	var qx: int = roundi((cond.centering_x if cond != null else 0.50) * 200.0)
	var qy: int = roundi((cond.centering_y if cond != null else 0.50) * 200.0)
	return "%s|%d|%d" % [full_flag, qx, qy]


static func get_front(key: String) -> ImageTexture:
	if not _front_cache.has(key):
		return null
	var raw: Variant = _front_cache[key]
	if raw is ImageTexture:
		_touch_order(_front_order, key)
		return raw
	return null


static func put_front(key: String, tex: ImageTexture) -> void:
	if tex == null or key.is_empty():
		return
	_front_cache[key] = tex
	_touch_order(_front_order, key)
	while _front_order.size() > MAX_FRONT_ENTRIES:
		var oldest: String = _front_order.pop_front()
		_front_cache.erase(oldest)


static func get_back(key: String) -> ImageTexture:
	if not _back_cache.has(key):
		return null
	var raw: Variant = _back_cache[key]
	if raw is ImageTexture:
		_touch_order(_back_order, key)
		return raw
	return null


static func put_back(key: String, tex: ImageTexture) -> void:
	if tex == null or key.is_empty():
		return
	_back_cache[key] = tex
	_touch_order(_back_order, key)
	while _back_order.size() > MAX_BACK_ENTRIES:
		var oldest: String = _back_order.pop_front()
		_back_cache.erase(oldest)


static func get_pack_foil() -> ImageTexture:
	return _pack_foil_tex


static func set_pack_foil(tex: ImageTexture) -> void:
	_pack_foil_tex = tex


static func get_stats() -> Dictionary:
	return {
		"fronts": _front_cache.size(),
		"backs": _back_cache.size(),
		"has_pack_foil": _pack_foil_tex != null,
	}


static func wait_for_readback_slot(tree: SceneTree) -> void:
	while tree != null:
		var cur_frame: int = Engine.get_process_frames()
		if cur_frame != _readback_frame:
			_readback_frame = cur_frame
			_readbacks_this_frame = 0
		if _readbacks_this_frame < MAX_READBACKS_PER_FRAME:
			_readbacks_this_frame += 1
			return
		await tree.process_frame


static func clear_all() -> void:
	_front_cache.clear()
	_front_order.clear()
	_back_cache.clear()
	_back_order.clear()
	_pack_foil_tex = null
	_readback_frame = -1
	_readbacks_this_frame = 0


static func _touch_order(order_list: Array[String], key: String) -> void:
	var idx: int = order_list.find(key)
	if idx >= 0:
		order_list.remove_at(idx)
	order_list.append(key)
