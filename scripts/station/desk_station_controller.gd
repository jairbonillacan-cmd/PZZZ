class_name DeskStationController
extends Node3D
## Orquestador dedicado de la estación de escritorio: vistas, hover sobre cartas, lámpara, sobres, inspección y repisa.

const INTERACT_COLLISION_MASK: int = 2
const VIEW_OVERVIEW: int = 0
const VIEW_MAT_CLOSEUP: int = 1
const VIEW_TROPHY_SHELF: int = 2

@export var overview_anchor_path: NodePath = ^"OverviewAnchor"
@export var mat_anchor_path: NodePath = ^"MatCloseupAnchor"
@export var shelf_anchor_path: NodePath = ^"ShelfAnchor"
@export var desk_lamp_path: NodePath = ^"DeskLamp"
@export var card_showcase_path: NodePath = ^"CardShowcase"
@export var pack_opening_path: NodePath = ^"PackOpeningRig"
@export var card_inspection_path: NodePath = ^"CardInspectionRig"
@export var trophy_shelf_path: NodePath = ^"TrophyShelfRig"

var _overview_anchor: Marker3D = null
var _mat_anchor: Marker3D = null
var _shelf_anchor: Marker3D = null
var _desk_lamp: DeskLamp = null
var _card_showcase: DeskCardShowcase = null
var _pack_opening: PackOpeningController = null
var _card_inspection: CardInspectionController = null
var _trophy_shelf: TrophyShelfController = null

var _hovered_card: Card3D = null
var _hovered_shelf_card: Card3D = null
var _hover_telemetry_active: bool = false


func _ready() -> void:
	resolve_nodes()


func resolve_nodes() -> void:
	if _overview_anchor == null:
		_overview_anchor = get_node_or_null(overview_anchor_path) as Marker3D
	if _mat_anchor == null:
		_mat_anchor = get_node_or_null(mat_anchor_path) as Marker3D
	if _shelf_anchor == null:
		_shelf_anchor = get_node_or_null(shelf_anchor_path) as Marker3D
	if _desk_lamp == null:
		_desk_lamp = get_node_or_null(desk_lamp_path) as DeskLamp
	if _card_showcase == null:
		_card_showcase = get_node_or_null(card_showcase_path) as DeskCardShowcase
	if _pack_opening == null:
		_pack_opening = get_node_or_null(pack_opening_path) as PackOpeningController
	if _card_inspection == null:
		_card_inspection = get_node_or_null(card_inspection_path) as CardInspectionController
	if _trophy_shelf == null:
		_trophy_shelf = get_node_or_null(trophy_shelf_path) as TrophyShelfController


func get_anchor_for_view(view_idx: int) -> Marker3D:
	resolve_nodes()
	match view_idx:
		VIEW_OVERVIEW:
			return _overview_anchor
		VIEW_MAT_CLOSEUP:
			return _mat_anchor
		VIEW_TROPHY_SHELF:
			return _shelf_anchor
	return _overview_anchor


func view_from_string(view_name: String) -> int:
	match view_name:
		"MAT_CLOSEUP":
			return VIEW_MAT_CLOSEUP
		"TROPHY_SHELF":
			return VIEW_TROPHY_SHELF
	return VIEW_OVERVIEW


func get_view_display_name(view_idx: int) -> String:
	match view_idx:
		VIEW_OVERVIEW:
			return "General"
		VIEW_MAT_CLOSEUP:
			return "Tapete"
		VIEW_TROPHY_SHELF:
			return "Repisa"
	return "General"


func get_hovered_card() -> Card3D:
	if _hovered_card != null and is_instance_valid(_hovered_card):
		return _hovered_card
	if _hovered_shelf_card != null and is_instance_valid(_hovered_shelf_card):
		return _hovered_shelf_card
	return null


func is_card_on_shelf(card: Card3D) -> bool:
	resolve_nodes()
	return card != null and _trophy_shelf != null and _trophy_shelf.has_card(card)


func cancel_active_drags() -> void:
	resolve_nodes()
	if _card_inspection != null:
		_card_inspection.cancel_active_drags()
	if _pack_opening != null:
		_pack_opening.cancel_active_drags()


func is_inspecting() -> bool:
	resolve_nodes()
	return _card_inspection != null and _card_inspection.is_active()


func is_pack_active() -> bool:
	resolve_nodes()
	return _pack_opening != null and _pack_opening.is_active()


func toggle_lamp() -> void:
	resolve_nodes()
	if _desk_lamp != null:
		_desk_lamp.interact()


func toggle_uv_blacklight() -> bool:
	resolve_nodes()
	if _desk_lamp != null:
		return _desk_lamp.toggle_uv_blacklight()
	return false


func clean_inspected_card() -> Dictionary:
	resolve_nodes()
	if _card_inspection != null:
		return _card_inspection.clean_inspected_card_surface()
	return {}


func crack_inspected_slab() -> Dictionary:
	resolve_nodes()
	if _card_inspection != null:
		return _card_inspection.crack_inspected_slab()
	return {}


func end_active_subflows_instant() -> void:
	resolve_nodes()
	clear_hovered_card()
	if _card_inspection != null and _card_inspection.is_active():
		_card_inspection.end_inspection(true)
	if _pack_opening != null and _pack_opening.is_active():
		_pack_opening.finish_remaining_to_mat_instant()


func deal_sample_pack(custom_seed: int = -1) -> void:
	end_active_subflows_instant()
	if _card_showcase != null:
		_card_showcase.deal_random_pack_sample(custom_seed)


func start_pack_opening(custom_seed: int = -1, instant: bool = false) -> void:
	resolve_nodes()
	clear_hovered_card()
	if _card_inspection != null and _card_inspection.is_active():
		_card_inspection.end_inspection(true)
	if _pack_opening != null:
		_pack_opening.start_pack_opening(custom_seed, instant)


func begin_card_inspection(card: Card3D, instant: bool = false) -> bool:
	resolve_nodes()
	if card == null or _card_inspection == null:
		return false
	if _pack_opening != null and _pack_opening.is_active():
		return false
	clear_hovered_card()
	_card_inspection.begin_inspection(card, instant)
	return true


func handle_inspection_input(event: InputEvent) -> bool:
	if not is_inspecting():
		return false
	if event.is_action_pressed("station_exit") or event.is_action_pressed("inspect_card"):
		_card_inspection.end_inspection()
		return true
	if event.is_action_pressed("toggle_lamp"):
		toggle_lamp()
		return true
	if event.is_action_pressed("toggle_uv"):
		toggle_uv_blacklight()
		return true
	if event.is_action_pressed("crack_slab"):
		_card_inspection.crack_inspected_slab()
		return true
	if event.is_action_pressed("flip_inspected"):
		_card_inspection.flip_180()
		return true
	if event.is_action_pressed("zoom_toggle"):
		_card_inspection.toggle_macro_zoom()
		return true
	if event.is_action_pressed("cycle_corner"):
		_card_inspection.cycle_corner_focus()
		return true
	if event.is_action_pressed("toggle_sleeve"):
		_card_inspection.toggle_sleeve()
		return true
	if event.is_action_pressed("toggle_toploader"):
		_card_inspection.toggle_toploader()
		return true
	if event.is_action_pressed("toggle_guide"):
		_card_inspection.toggle_centering_guide()
		return true
	if event.is_action_pressed("cycle_grader"):
		_card_inspection.cycle_grading_company()
		return true
	if event.is_action_pressed("grade_card"):
		_card_inspection.grade_inspected_card()
		return true
	if event.is_action_pressed("place_shelf"):
		_card_inspection.toggle_shelf_placement()
		return true
	if event.is_action_pressed("toggle_binder"):
		_card_inspection.stow_inspected_card_to_collection()
		return true
	if event.is_action_pressed("quick_list_card"):
		_card_inspection.quick_list_inspected_card()
		return true
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		_card_inspection.handle_inspection_input(event)
		return true
	return true


func handle_pack_input(event: InputEvent, camera: Camera3D) -> bool:
	if not is_pack_active():
		return false
	if event.is_action_pressed("fast_rip"):
		_pack_opening.reveal_all_remaining_fast()
		return true
	if event.is_action_pressed("open_pack") or event.is_action_pressed("interact"):
		if _pack_opening.current_state == PackOpeningController.State.PACK_READY or _pack_opening.current_state == PackOpeningController.State.TEARING:
			_pack_opening.complete_pack_tear()
		elif _pack_opening.current_state == PackOpeningController.State.REVEALING_STACK:
			_pack_opening.reveal_next_card()
		return true
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		_pack_opening.handle_station_input(event, camera)
		return true
	return true


func update_hover(camera: Camera3D, screen_pos: Vector2, exclude_rid: RID) -> void:
	resolve_nodes()
	if camera == null or get_world_3d() == null:
		clear_hovered_card()
		return

	var hit: Dictionary = _cast_cursor_ray(camera, screen_pos, exclude_rid)
	if hit.is_empty():
		clear_hovered_card()
		return

	var collider: Variant = hit.get("collider", null)
	if not (collider is Card3D):
		clear_hovered_card()
		return

	var card: Card3D = collider
	var on_shelf: bool = (_trophy_shelf != null and _trophy_shelf.has_card(card))
	if on_shelf:
		if _hovered_card != null and is_instance_valid(_hovered_card):
			_hovered_card.clear_hover_tilt()
		_hovered_card = null
		if _hovered_shelf_card != card:
			_hovered_shelf_card = card
			var events_s: Node = get_node_or_null("/root/GameEvents")
			if events_s != null:
				events_s.emit_signal("card_summary_changed", "[Repisa] %s — Clic para inspeccionar" % card.get_summary_text())
			_emit_hover_telemetry(card, true)
		return

	_hovered_shelf_card = null
	if _hovered_card != null and _hovered_card != card and is_instance_valid(_hovered_card):
		_hovered_card.clear_hover_tilt()

	if _hovered_card != card:
		_hovered_card = card
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null:
			audio.play_card_hover()
		var events: Node = get_node_or_null("/root/GameEvents")
		if events != null:
			events.emit_signal("card_summary_changed", card.get_summary_text())
		_emit_hover_telemetry(card, false)

	var hit_pos_var: Variant = hit.get("position", card.global_position)
	var hit_pos: Vector3 = hit_pos_var if hit_pos_var is Vector3 else card.global_position
	var half_w: float = maxf(CardMeshBuilder.CARD_WIDTH * 0.5, 0.001)
	var half_h: float = maxf(CardMeshBuilder.CARD_HEIGHT * 0.5, 0.001)
	var norm_x: float = clampf((hit_pos.x - card.global_position.x) / half_w, -1.0, 1.0)
	var norm_z: float = clampf((hit_pos.z - card.global_position.z) / half_h, -1.0, 1.0)
	card.set_hover_tilt(Vector2(norm_x, norm_z))


func clear_hovered_card() -> void:
	if _hovered_card != null and is_instance_valid(_hovered_card):
		_hovered_card.clear_hover_tilt()
	var had_hover: bool = _hovered_card != null or _hovered_shelf_card != null or _hover_telemetry_active
	_hovered_card = null
	_hovered_shelf_card = null
	_hover_telemetry_active = false
	if had_hover:
		var events: Node = get_node_or_null("/root/GameEvents")
		if events != null and events.has_signal("card_hover_telemetry_changed"):
			events.emit_signal("card_hover_telemetry_changed", false, {})


func _emit_hover_telemetry(card: Card3D, on_shelf: bool) -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events == null or not events.has_signal("card_hover_telemetry_changed"):
		return
	if card == null or card.card_inst == null or card.card_def == null:
		_hover_telemetry_active = false
		events.emit_signal("card_hover_telemetry_changed", false, {})
		return
	_hover_telemetry_active = true
	var inst: CardInstance = card.card_inst
	var cdef: CardDefinition = card.card_def
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var co_code: String = inst.grading_company.to_upper() if (inst.is_graded and not inst.grading_company.is_empty()) else "PCA"
	var co_cfg: Dictionary = card_db.get_grading_config(co_code) if card_db != null else {}
	var mkt_val: float = GradingService.estimate_value_usd(inst, cdef, co_cfg)
	var proj_10: float = snappedf(cdef.get_base_price(inst.finish) * 5.0, 0.01)
	var set_code: String = str(card_db.get_set_code(inst.set_id)) if (card_db != null and card_db.has_method("get_set_code")) else "GPR"
	var is_hot: bool = false
	var hot_pct: int = 0
	var is_fav: bool = false
	var copy_cnt: int = 1
	if career != null:
		var trend: Dictionary = career.get_daily_market_trend()
		if cdef.element == str(trend.get("hot_element", "")):
			is_hot = true
			var mult: float = float(trend.get("hot_bonus_mult", 1.12))
			hot_pct = roundi((mult - 1.0) * 100.0)
			mkt_val = snappedf(mkt_val * mult, 0.01)
		if career.inventory != null:
			var entry: InventoryEntry = career.inventory.get_entry(inst.instance_uid)
			if entry != null:
				is_fav = entry.is_favorite
		copy_cnt = maxi(1, career.count_variant_copies(inst.definition_id, inst.finish))

	# Precio solo si la variante ya está escaneada en la app (como un dealer real: sin cel no hay precio).
	var price_known: bool = career != null and career.is_card_price_known(inst)
	if price_known:
		var q: Dictionary = career.quote_card_spot(inst)
		mkt_val = float(q.get("market_usd", mkt_val))
		var pca_cfg: Dictionary = card_db.get_grading_config("PCA") if card_db != null else {}
		var pca_mults_v: Variant = pca_cfg.get("grade_multipliers", {})
		var pca_mults: Dictionary = pca_mults_v if pca_mults_v is Dictionary else {}
		var mult_10: float = float(pca_mults.get("10", 5.0))
		proj_10 = snappedf(float(q.get("raw_nm_usd", cdef.get_base_price(inst.finish))) * mult_10, 0.01)
	else:
		mkt_val = -1.0
		proj_10 = -1.0
	var grade_badge: String = "%s %s" % [inst.grading_company, inst.grade_label] if inst.is_graded else inst.protection.to_upper()
	var has_dust: bool = inst.condition != null and inst.condition.surface_dust >= 0.01
	events.emit_signal("card_hover_telemetry_changed", true, {
		"uid": inst.instance_uid,
		"world_pos": card.global_position,
		"name": cdef.name,
		"collector_number": cdef.collector_number,
		"set_code": set_code,
		"rarity": cdef.rarity,
		"finish": inst.finish,
		"protection": inst.protection,
		"is_graded": inst.is_graded,
		"grade_badge": grade_badge,
		"market_value_usd": mkt_val,
		"projected_pca10_usd": proj_10,
		"price_known": price_known,
		"app_name": career.get_price_app_name() if career != null else "Coleqtr",
		"is_hot_trend": is_hot,
		"hot_bonus_pct": hot_pct,
		"has_dust": has_dust,
		"is_favorite": is_fav,
		"copy_count": copy_cnt,
		"on_shelf": on_shelf,
	})


func handle_left_click(
	camera: Camera3D,
	screen_pos: Vector2,
	is_double_click: bool,
	current_view: int,
	exclude_rid: RID
) -> Dictionary:
	resolve_nodes()
	if camera == null or get_world_3d() == null:
		return {}

	var hit: Dictionary = _cast_cursor_ray(camera, screen_pos, exclude_rid)
	if hit.is_empty():
		return {}

	var collider: Variant = hit.get("collider", null)
	if collider is Card3D:
		var card: Card3D = collider
		if _trophy_shelf != null and _trophy_shelf.has_card(card):
			return {"action": "inspect", "card": card}
		if is_double_click:
			return {"action": "inspect", "card": card}
		card.flip_card()
		if current_view != VIEW_MAT_CLOSEUP:
			return {"action": "set_view", "view": VIEW_MAT_CLOSEUP}
		return {"action": "flipped"}
	elif collider is PackDispenser:
		return {"action": "start_pack"}
	elif collider is DeskLaptop:
		return {"action": "open_market"}
	elif collider is DeskLamp:
		var lamp: DeskLamp = collider
		lamp.interact()
		return {"action": "lamp"}
	elif collider is StaticBody3D and (collider as StaticBody3D).has_meta("interact_action"):
		var meta_act: String = str((collider as StaticBody3D).get_meta("interact_action", ""))
		if meta_act == "toggle_uv":
			toggle_uv_blacklight()
			return {"action": "toggle_uv"}
	elif collider is StationZone:
		var zone: StationZone = collider
		return {"action": "set_view", "view": view_from_string(zone.target_view)}
	return {}


func handle_right_click(camera: Camera3D, screen_pos: Vector2, exclude_rid: RID) -> Card3D:
	if camera == null or get_world_3d() == null:
		return null
	var hit: Dictionary = _cast_cursor_ray(camera, screen_pos, exclude_rid)
	if hit.is_empty():
		return null
	var collider: Variant = hit.get("collider", null)
	if collider is Card3D:
		return collider
	return null


func _cast_cursor_ray(camera: Camera3D, screen_pos: Vector2, exclude_rid: RID) -> Dictionary:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space_state == null:
		return {}
	var ray_origin: Vector3 = camera.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = camera.project_ray_normal(screen_pos)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 6.0)
	query.collision_mask = INTERACT_COLLISION_MASK
	if exclude_rid.is_valid():
		query.exclude = [exclude_rid]
	return space_state.intersect_ray(query)
