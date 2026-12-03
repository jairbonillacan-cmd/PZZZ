class_name CardRenderCache
extends RefCounted
## Caché LRU en memoria de texturas horneadas (frentes, reversos, etiquetas de slab y sobre)
## + cola limitada de lectura GPU por frame.

const MAX_FRONT_ENTRIES: int = 64
const MAX_BACK_ENTRIES: int = 32
const MAX_SLAB_ENTRIES: int = 32
const MAX_MASK_ENTRIES: int = 64
const MAX_READBACKS_PER_FRAME: int = 2

static var _front_cache: Dictionary = {}
static var _front_order: Array[String] = []
static var _back_cache: Dictionary = {}
static var _back_order: Array[String] = []
static var _slab_cache: Dictionary = {}
static var _slab_order: Array[String] = []
static var _mask_cache: Dictionary = {}
static var _mask_order: Array[String] = []
static var _pack_foil_cache: Dictionary = {}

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
	var qx: int = roundi((cond.back_centering_x if cond != null else 0.50) * 200.0)
	var qy: int = roundi((cond.back_centering_y if cond != null else 0.50) * 200.0)
	return "%s|%d|%d" % [full_flag, qx, qy]


static func build_slab_key(card_def: CardDefinition, card_inst: CardInstance) -> String:
	var def_id: String = card_def.id if card_def != null else "unknown"
	if card_inst == null:
		return def_id
	var subs: Dictionary = card_inst.subgrade_report
	var sc: String = "%.1f" % float(subs.get("centering", 0.0))
	var scr: String = "%.1f" % float(subs.get("corners", 0.0))
	var se: String = "%.1f" % float(subs.get("edges", 0.0))
	var ssf: String = "%.1f" % float(subs.get("surface", 0.0))
	var cond: CardCondition = card_inst.condition
	var cx: int = roundi((cond.centering_x if cond != null else 0.50) * 100.0)
	var cy: int = roundi((cond.centering_y if cond != null else 0.50) * 100.0)
	var bx: int = roundi((cond.back_centering_x if cond != null else 0.50) * 100.0)
	var by: int = roundi((cond.back_centering_y if cond != null else 0.50) * 100.0)
	return "%s|%s|%s|%.1f|%d|%d|%d|%d|%s|%s|%s|%s|%s|%s|%d|%d|%d|%d" % [
		def_id,
		card_inst.finish,
		card_inst.grading_company.to_upper(),
		card_inst.grade_score,
		card_inst.psa_grade,
		card_inst.score_1000,
		1 if card_inst.is_black_label else 0,
		1 if card_inst.is_pristine else 0,
		"E:%s" % card_inst.misprint_tag if card_inst.is_error_certified else "N",
		card_inst.cert_number,
		sc,
		scr,
		se,
		ssf,
		cx,
		cy,
		bx,
		by,
	]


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


static func get_slab_bundle(key: String) -> Dictionary:
	if not _slab_cache.has(key):
		return {}
	var raw: Variant = _slab_cache[key]
	if raw is Dictionary:
		_touch_order(_slab_order, key)
		return raw
	return {}


static func put_slab_bundle(key: String, bundle: Dictionary) -> void:
	if bundle.is_empty() or key.is_empty():
		return
	_slab_cache[key] = bundle
	_touch_order(_slab_order, key)
	while _slab_order.size() > MAX_SLAB_ENTRIES:
		var oldest: String = _slab_order.pop_front()
		_slab_cache.erase(oldest)


static func build_mask_key(card_def: CardDefinition, cond: CardCondition) -> String:
	var layout: String = card_def.art_layout if card_def != null else "standard_frame"
	var full_flag: String = "F" if (layout == "full_art" or layout == "full_art_gold") else "S"
	var qx: int = roundi((cond.centering_x if cond != null else 0.50) * 200.0)
	var qy: int = roundi((cond.centering_y if cond != null else 0.50) * 200.0)
	return "%s|%d|%d" % [full_flag, qx, qy]


static func get_mask(key: String) -> ImageTexture:
	if not _mask_cache.has(key):
		return null
	var raw: Variant = _mask_cache[key]
	if raw is ImageTexture:
		_touch_order(_mask_order, key)
		return raw
	return null


static func put_mask(key: String, tex: ImageTexture) -> void:
	if tex == null or key.is_empty():
		return
	_mask_cache[key] = tex
	_touch_order(_mask_order, key)
	while _mask_order.size() > MAX_MASK_ENTRIES:
		var oldest: String = _mask_order.pop_front()
		_mask_cache.erase(oldest)


static func get_pack_foil(set_id: String = "set_01_origins") -> ImageTexture:
	var key: String = set_id if not set_id.is_empty() else "set_01_origins"
	var raw: Variant = _pack_foil_cache.get(key, null)
	return raw if raw is ImageTexture else null


static func set_pack_foil(tex: ImageTexture, set_id: String = "set_01_origins") -> void:
	if tex == null:
		return
	var key: String = set_id if not set_id.is_empty() else "set_01_origins"
	_pack_foil_cache[key] = tex


static func get_stats() -> Dictionary:
	return {
		"fronts": _front_cache.size(),
		"backs": _back_cache.size(),
		"slabs": _slab_cache.size(),
		"has_pack_foil": not _pack_foil_cache.is_empty(),
		"pack_foils": _pack_foil_cache.size(),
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
	_slab_cache.clear()
	_slab_order.clear()
	_mask_cache.clear()
	_mask_order.clear()
	_pack_foil_cache.clear()
	_readback_frame = -1
	_readbacks_this_frame = 0
	CardFaceRenderer.clear_caches()
	SlabLabelRenderer.clear_caches()
	PackFoilRenderer.clear_caches()


static func clear_caches() -> void:
	clear_all()


static func _touch_order(order_list: Array[String], key: String) -> void:
	var idx: int = order_list.find(key)
	if idx >= 0:
		order_list.remove_at(idx)
	order_list.append(key)
