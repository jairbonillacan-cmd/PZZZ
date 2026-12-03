class_name ConventionBoothBuilder
extends Node3D
## Foro 3D caminable de Convenciones (Card Show): arquitectura completa de 22x20m, vitrina propia de 8 cartas,
## 3 stands vecinos con expositores 3D, tarima central, pabellón de certificadoras, salida y multitud animada.

const BOOTH_ORIGIN: Vector3 = Vector3(0.0, 0.0, -34.0)
const HALL_HALF_W: float = 11.0
const HALL_HALF_D: float = 10.0
const HALL_HEIGHT: float = 6.4
const FORUM_ROAM_SPAWN_LOCAL: Vector3 = Vector3(1.65, 0.05, 0.95)

const CASE_SLOT_POSITIONS: Array[Vector3] = [
	Vector3(-0.42, 0.842, -0.145),
	Vector3(-0.14, 0.842, -0.145),
	Vector3(0.14, 0.842, -0.145),
	Vector3(0.42, 0.842, -0.145),
	Vector3(-0.42, 0.820, 0.135),
	Vector3(-0.14, 0.820, 0.135),
	Vector3(0.14, 0.820, 0.135),
	Vector3(0.42, 0.820, 0.135),
]

const DEFAULT_UV_LIGHT_LOCAL_POS: Vector3 = Vector3(-0.35, 1.35, 0.55)

static var _mats: Dictionary = {}
static var _box_meshes: Dictionary = {}

var _camera_anchor: Marker3D = null
var _neighbor_anchors: Array[Marker3D] = []
var _neighbor_interactables: Array[ConventionInteractable] = []
var _neighbor_slot_roots: Array[Node3D] = []
var _neighbor_table_centers: Array[Vector3] = [
	Vector3(-4.8, 0.77, -3.8),
	Vector3(0.0, 0.77, -4.8),
	Vector3(4.8, 0.77, -3.8),
]
var _showcase_root: Node3D = null
var _neighbor_showcase_root: Node3D = null
var _visitor_root: Node3D = null
var _crowd_root: Node3D = null
var _active_visitor_node: Node3D = null
var _visitor_tween: Tween = null
var _highlight_marker: MeshInstance3D = null
var _highlighted_uid: String = ""
var _spawned_cards: Array[Card3D] = []
var _neighbor_cards_by_booth: Array[Array] = [[], [], []]
var _neighbor_props_by_booth: Array[Array] = [[], [], []]
var _ambient_actors: Array[Node3D] = []
var _ambient_walkers: Array[Dictionary] = []

var _tier_banner_accent_mat: StandardMaterial3D = null
var _tier_carpet_mat: StandardMaterial3D = null
var _tier_stage_glow_mat: StandardMaterial3D = null
var _tier_sign_label: Label3D = null
var _stage_sign_label: Label3D = null
var _player_arch_sign_s: Label3D = null
var _player_arch_sign_n: Label3D = null
var _expo_key_light: OmniLight3D = null
var _case_fill_light: OmniLight3D = null
var _neighbor_lights: Array[OmniLight3D] = []
var _ambient_hall_lights: Array[Dictionary] = []
var _booth_uv_light: OmniLight3D = null
var _booth_uv_bulb_mat: StandardMaterial3D = null
var _active_tier_id: String = "local_meetup"
var _active_visitor_key: String = ""
var _lamp_mode_name: String = "Media"
var _lamp_energy: float = 2.6
var _uv_active: bool = false
var _idle_time: float = 0.0


static func clear_caches() -> void:
	_mats.clear()
	_box_meshes.clear()


func _ready() -> void:
	name = "ConventionBoothRig"
	position = BOOTH_ORIGIN
	_build_booth_geometry()
	visible = false
	set_process(false)
	var events: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
	if events != null:
		if not events.uv_mode_changed.is_connected(_on_uv_mode_changed):
			events.uv_mode_changed.connect(_on_uv_mode_changed)
		if not events.lamp_mode_changed.is_connected(_on_lamp_mode_changed):
			events.lamp_mode_changed.connect(_on_lamp_mode_changed)
		if not events.card_removed_from_world_requested.is_connected(remove_card_by_uid):
			events.card_removed_from_world_requested.connect(remove_card_by_uid)
		_on_uv_mode_changed(events.uv_blacklight_active)


func _exit_tree() -> void:
	_kill_visitor_tween()
	var events: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
	if events != null:
		if events.uv_mode_changed.is_connected(_on_uv_mode_changed):
			events.uv_mode_changed.disconnect(_on_uv_mode_changed)
		if events.lamp_mode_changed.is_connected(_on_lamp_mode_changed):
			events.lamp_mode_changed.disconnect(_on_lamp_mode_changed)
		if events.card_removed_from_world_requested.is_connected(remove_card_by_uid):
			events.card_removed_from_world_requested.disconnect(remove_card_by_uid)


func _process(delta: float) -> void:
	var has_visitor: bool = _active_visitor_node != null and is_instance_valid(_active_visitor_node) and _active_visitor_node.visible
	if not visible or (_ambient_walkers.is_empty() and not has_visitor):
		set_process(false)
		return
	_idle_time += delta
	for w: Dictionary in _ambient_walkers:
		var node_v: Variant = w.get("node", null)
		if not (node_v is Node3D) or not is_instance_valid(node_v):
			continue
		var actor: Node3D = node_v as Node3D
		var pt_a: Vector3 = w.get("a", Vector3.ZERO) as Vector3
		var pt_b: Vector3 = w.get("b", Vector3.ZERO) as Vector3
		var speed: float = float(w.get("speed", 0.85))
		var dist: float = maxf(0.5, pt_a.distance_to(pt_b))
		var phase: float = float(w.get("phase", 0.0)) + (delta * speed / dist) * PI
		w["phase"] = fmod(phase, TAU)
		var t: float = 0.5 - 0.5 * cos(phase)
		var pos: Vector3 = pt_a.lerp(pt_b, t)
		var stride_angle: float = sin(phase * 7.5)
		pos.y = absf(stride_angle) * 0.022
		actor.position = pos
		var forward_dir: Vector3 = (pt_b - pt_a) if sin(phase) >= 0.0 else (pt_a - pt_b)
		if forward_dir.length_squared() > 0.001:
			actor.rotation.y = atan2(forward_dir.x, forward_dir.z)
		var swing: float = stride_angle * 0.34
		var leg_l_v: Variant = w.get("leg_l", null)
		var leg_r_v: Variant = w.get("leg_r", null)
		var arm_l_v: Variant = w.get("arm_l", null)
		var arm_r_v: Variant = w.get("arm_r", null)
		if leg_l_v is Node3D and is_instance_valid(leg_l_v):
			(leg_l_v as Node3D).rotation.x = swing
		if leg_r_v is Node3D and is_instance_valid(leg_r_v):
			(leg_r_v as Node3D).rotation.x = -swing
		if arm_l_v is Node3D and is_instance_valid(arm_l_v):
			(arm_l_v as Node3D).rotation.x = -swing * 0.65
		if arm_r_v is Node3D and is_instance_valid(arm_r_v) and not bool(w.get("holds_card", false)):
			(arm_r_v as Node3D).rotation.x = swing * 0.65

	if has_visitor and (_visitor_tween == null or not _visitor_tween.is_valid()):
		_active_visitor_node.rotation.z = sin(_idle_time * 1.65) * 0.018
		_active_visitor_node.position.y = absf(sin(_idle_time * 1.65)) * 0.006


func get_camera_anchor() -> Marker3D:
	return _camera_anchor


func get_neighbor_camera_anchor(booth_idx: int) -> Marker3D:
	if booth_idx >= 0 and booth_idx < _neighbor_anchors.size():
		return _neighbor_anchors[booth_idx]
	return _camera_anchor


func get_forum_roam_spawn_global() -> Vector3:
	return global_transform * FORUM_ROAM_SPAWN_LOCAL


func get_active_visitor_node() -> Node3D:
	if _active_visitor_node != null and is_instance_valid(_active_visitor_node) and _active_visitor_node.visible:
		return _active_visitor_node
	return null


func get_ambient_crowd_count() -> int:
	return _ambient_actors.size()


func get_total_neighbor_displayed_count() -> int:
	var total: int = 0
	for b_cards: Array in _neighbor_cards_by_booth:
		total += b_cards.size()
	for b_props: Array in _neighbor_props_by_booth:
		total += b_props.size()
	return total


func has_showcase_card(card: Card3D) -> bool:
	return card != null and _spawned_cards.has(card)


func get_showcase_index_for_card(card: Card3D) -> int:
	if card == null:
		return -1
	return _spawned_cards.find(card)


func get_showcase_card_by_index(idx: int) -> Card3D:
	if idx >= 0 and idx < _spawned_cards.size():
		var c: Card3D = _spawned_cards[idx]
		if is_instance_valid(c):
			return c
	return null


func get_neighbor_booth_index_for_card(card: Card3D) -> int:
	if card == null:
		return -2
	if _spawned_cards.has(card):
		return -1
	for idx: int in range(_neighbor_cards_by_booth.size()):
		if _neighbor_cards_by_booth[idx].has(card):
			return idx
	return -2


func get_neighbor_card_flat_index(card: Card3D) -> int:
	if card == null:
		return -1
	for b_idx: int in range(_neighbor_cards_by_booth.size()):
		var c_idx: int = _neighbor_cards_by_booth[b_idx].find(card)
		if c_idx >= 0:
			return b_idx * 100 + c_idx
	return -1


func get_neighbor_card_by_flat_index(flat_idx: int) -> Card3D:
	if flat_idx < 0:
		return null
	var b_idx: int = flat_idx / 100
	var c_idx: int = flat_idx % 100
	if b_idx >= 0 and b_idx < _neighbor_cards_by_booth.size():
		var arr: Array = _neighbor_cards_by_booth[b_idx]
		if c_idx >= 0 and c_idx < arr.size() and arr[c_idx] is Card3D and is_instance_valid(arr[c_idx]):
			return arr[c_idx] as Card3D
	return null


func get_neighbor_card_item_payload(card: Card3D) -> Dictionary:
	if card == null or not is_instance_valid(card) or not card.has_meta("neighbor_item_payload"):
		return {}
	var raw_p: Variant = card.get_meta("neighbor_item_payload", {})
	if not (raw_p is Dictionary):
		return {}
	var payload: Dictionary = (raw_p as Dictionary).duplicate(true)
	var b_idx: int = int(payload.get("booth_idx", -1))
	var item_id: String = str(payload.get("item_id", ""))
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and b_idx >= 0 and not item_id.is_empty():
		var booths: Array[Dictionary] = career.get_neighbor_booths()
		if b_idx < booths.size():
			var raw_items: Variant = booths[b_idx].get("items", [])
			if raw_items is Array:
				for it_v: Variant in (raw_items as Array):
					if it_v is Dictionary and str((it_v as Dictionary).get("item_id", "")) == item_id:
						payload["asking_price_usd"] = float((it_v as Dictionary).get("asking_price_usd", payload.get("asking_price_usd", 0.0)))
						payload["sold"] = bool((it_v as Dictionary).get("sold", false))
						break
	return payload


func update_booth_hype_sign(hype_score: int) -> void:
	var txt: String = "MI STAND · HYPE %d/100" % clampi(hype_score, 0, 100)
	if _player_arch_sign_s != null and is_instance_valid(_player_arch_sign_s):
		_player_arch_sign_s.text = txt
	if _player_arch_sign_n != null and is_instance_valid(_player_arch_sign_n):
		_player_arch_sign_n.text = txt


func move_uv_light_near_anchor(anchor: Marker3D) -> void:
	if _booth_uv_light == null or not is_instance_valid(_booth_uv_light):
		return
	if anchor == null or not is_instance_valid(anchor):
		reset_uv_light_position()
		return
	var target_global: Vector3 = anchor.global_position - anchor.global_transform.basis.z * 0.36 + Vector3(0.0, -0.06, 0.0)
	_booth_uv_light.global_position = target_global


func reset_uv_light_position() -> void:
	if _booth_uv_light != null and is_instance_valid(_booth_uv_light):
		_booth_uv_light.position = DEFAULT_UV_LIGHT_LOCAL_POS


func open_forum_session(
	tier_id: String,
	day: int,
	showcase_uids: Array[String],
	neighbor_booths_data: Array[Dictionary]
) -> void:
	visible = true
	apply_tier_theme(tier_id)
	populate_showcase(showcase_uids)
	populate_all_neighbor_booths(neighbor_booths_data)
	rebuild_forum_crowd(tier_id, day)
	set_process(DisplayServer.get_name() != "headless" and not _ambient_walkers.is_empty())


func apply_tier_theme(tier_id: String) -> void:
	_active_tier_id = tier_id
	var accent_col: Color = Color("#F59E0B")
	var carpet_col: Color = Color("#1B2D52")
	var stage_col: Color = Color("#FACC15")
	var sign_title: String = "BAZAR LOCAL DE CARTAS"
	var stage_title: String = "FORO DE COLECCIONISTAS"
	if tier_id == "regional_expo":
		accent_col = Color("#38BDF8")
		carpet_col = Color("#163259")
		stage_col = Color("#38BDF8")
		sign_title = "EXPO REGIONAL DEKIMON"
		stage_title = "ESCENARIO EXPO REGIONAL"
	elif tier_id == "national_championship":
		accent_col = Color("#FBBF24")
		carpet_col = Color("#6B192E")
		stage_col = Color("#F59E0B")
		sign_title = "GRAN CONVENCION NACIONAL"
		stage_title = "CAMPEONATO CARD SHOW"

	if _tier_banner_accent_mat != null:
		_tier_banner_accent_mat.albedo_color = accent_col
		_tier_banner_accent_mat.emission = accent_col
	if _tier_carpet_mat != null:
		_tier_carpet_mat.albedo_color = carpet_col
	if _tier_stage_glow_mat != null:
		_tier_stage_glow_mat.albedo_color = stage_col
		_tier_stage_glow_mat.emission = stage_col
	if _tier_sign_label != null:
		_tier_sign_label.text = sign_title
	if _stage_sign_label != null:
		_stage_sign_label.text = stage_title


func populate_all_neighbor_booths(booths_data: Array[Dictionary]) -> void:
	clear_neighbor_showcase()
	visible = true
	for i: int in range(mini(booths_data.size(), _neighbor_table_centers.size())):
		populate_neighbor_booth(i, booths_data[i])


func populate_neighbor_booth(booth_idx: int, booth_data: Dictionary) -> void:
	if booth_idx < 0 or booth_idx >= _neighbor_table_centers.size():
		return
	_clear_single_neighbor_booth(booth_idx)
	visible = true
	if booth_idx < _neighbor_interactables.size():
		var nb_int: ConventionInteractable = _neighbor_interactables[booth_idx]
		if nb_int != null:
			nb_int.display_title = str(booth_data.get("vendor_name", "Stand #%d" % (booth_idx + 1)))

	var slot_root: Node3D = _neighbor_slot_roots[booth_idx] if booth_idx < _neighbor_slot_roots.size() else _neighbor_showcase_root
	if slot_root == null:
		return
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return
	var raw_items: Variant = booth_data.get("items", [])
	if not (raw_items is Array):
		return
	var items_arr: Array = raw_items
	var center: Vector3 = _neighbor_table_centers[booth_idx]
	var unsold_count: int = 0
	for it_cnt: Variant in items_arr:
		if it_cnt is Dictionary and not bool((it_cnt as Dictionary).get("sold", false)):
			var k_cnt: String = str((it_cnt as Dictionary).get("kind", ""))
			if k_cnt == "sealed_pack" or k_cnt == "card":
				unsold_count += 1
	var slot_idx: int = 0
	var b_cards: Array = _neighbor_cards_by_booth[booth_idx]
	var b_props: Array = _neighbor_props_by_booth[booth_idx]
	for it_var: Variant in items_arr:
		if not (it_var is Dictionary):
			continue
		var item: Dictionary = it_var
		if bool(item.get("sold", false)):
			continue
		var item_kind: String = str(item.get("kind", ""))
		var x_off: float = (float(slot_idx) - float(maxi(1, unsold_count) - 1) * 0.5) * 0.24
		if item_kind == "sealed_pack":
			var pack_node: BoosterPack3D = BoosterPack3D.new()
			pack_node.name = "NeighborPack_%d_%d" % [booth_idx, slot_idx]
			pack_node.set_id = str(item.get("set_id", "set_01_origins"))
			slot_root.add_child(pack_node)
			pack_node.position = center + Vector3(x_off, 0.042, 0.0)
			pack_node.rotation = Vector3(-0.78, 0.0, 0.0)
			b_props.append(pack_node)
			slot_idx += 1
			continue
		if item_kind != "card":
			continue
		var raw_cd: Variant = item.get("card_dict", {})
		if not (raw_cd is Dictionary) or (raw_cd as Dictionary).is_empty():
			continue
		var inst: CardInstance = CardInstance.from_dict(raw_cd as Dictionary)
		var cdef: CardDefinition = card_db.get_card_def(inst.definition_id)
		if cdef == null:
			continue
		var card_node: Card3D = Card3D.new()
		card_node.name = "NeighborCard_%d_%d" % [booth_idx, slot_idx]
		card_node.setup(cdef, inst)
		card_node.set_meta("neighbor_item_payload", {
			"booth_idx": booth_idx,
			"item_id": str(item.get("item_id", "")),
			"title": str(item.get("title", cdef.name)),
			"asking_price_usd": float(item.get("asking_price_usd", 0.0)),
			"card_dict": (raw_cd as Dictionary).duplicate(true),
		})
		slot_root.add_child(card_node)
		card_node.position = center + Vector3(x_off, 0.052 if inst.is_graded else 0.038, 0.0)
		card_node.rotation = Vector3(-0.78, 0.0, 0.0)
		b_cards.append(card_node)
		slot_idx += 1


func clear_neighbor_showcase() -> void:
	for idx: int in range(_neighbor_cards_by_booth.size()):
		_clear_single_neighbor_booth(idx)


func _clear_single_neighbor_booth(booth_idx: int) -> void:
	if booth_idx < 0 or booth_idx >= _neighbor_cards_by_booth.size():
		return
	var is_headless: bool = DisplayServer.get_name() == "headless"
	var b_cards: Array = _neighbor_cards_by_booth[booth_idx]
	for c_v: Variant in b_cards:
		if c_v is Node3D and is_instance_valid(c_v):
			var c: Node3D = c_v as Node3D
			if c.get_parent() != null:
				c.get_parent().remove_child(c)
			if is_headless:
				c.free()
			else:
				c.queue_free()
	b_cards.clear()

	var b_props: Array = _neighbor_props_by_booth[booth_idx]
	for p_v: Variant in b_props:
		if p_v is Node3D and is_instance_valid(p_v):
			var p: Node3D = p_v as Node3D
			if p.get_parent() != null:
				p.get_parent().remove_child(p)
			if is_headless:
				p.free()
			else:
				p.queue_free()
	b_props.clear()


func sync_active_visitor(encounter: Dictionary, animate_arrival: bool = false) -> void:
	if _visitor_root == null:
		return
	if encounter.is_empty() or bool(encounter.get("resolved", false)):
		_clear_active_visitor()
		return

	var enc_type: String = str(encounter.get("type", "buy_haggle"))
	var arch_id: String = str(encounter.get("archetype_id", "casual_collector"))
	var v_name: String = str(encounter.get("visitor_name", "Visitante"))
	var turn_num: int = int(encounter.get("turn", 1))
	var holds_card: bool = (enc_type == "walkup_sell" or enc_type == "live_trade")
	var key: String = "%s|%s|%d|%s" % [arch_id, v_name, turn_num, str(holds_card)]
	if key == _active_visitor_key and _active_visitor_node != null and is_instance_valid(_active_visitor_node):
		_active_visitor_node.visible = true
		return

	_clear_active_visitor()
	_active_visitor_key = key
	var actor_seed: int = absi(v_name.hash() + turn_num * 97)
	_active_visitor_node = ConventionForumActors.create_stylized_person("ActiveBoothVisitor", arch_id, actor_seed, holds_card)
	_visitor_root.add_child(_active_visitor_node)
	var target_pos: Vector3 = Vector3(0.0, 0.0, -1.26)
	_active_visitor_node.rotation = Vector3.ZERO
	if animate_arrival and DisplayServer.get_name() != "headless" and is_inside_tree():
		_active_visitor_node.position = Vector3(-0.42, 0.0, -2.35)
		_visitor_tween = create_tween()
		_visitor_tween.set_trans(Tween.TRANS_CUBIC)
		_visitor_tween.set_ease(Tween.EASE_OUT)
		_visitor_tween.tween_property(_active_visitor_node, "position", target_pos, 0.28)
	else:
		_active_visitor_node.position = target_pos
	set_process(visible and DisplayServer.get_name() != "headless" and (not _ambient_walkers.is_empty() or _active_visitor_node != null))


func rebuild_forum_crowd(tier_id: String, day: int) -> void:
	_clear_forum_crowd()
	if _crowd_root == null:
		return
	var specs: Array[Dictionary] = ConventionForumActors.build_ambient_crowd_specs(tier_id, day)
	for i: int in range(specs.size()):
		var sp: Dictionary = specs[i]
		var holds_c: bool = bool(sp.get("holds_card", false))
		var actor: Node3D = ConventionForumActors.create_stylized_person(
			"ForumAttendee_%d" % i,
			str(sp.get("style", "casual_collector")),
			int(sp.get("seed", i + 1)),
			holds_c
		)
		_crowd_root.add_child(actor)
		_ambient_actors.append(actor)
		if bool(sp.get("moving", false)):
			var pt_a: Vector3 = sp.get("a", Vector3.ZERO) as Vector3
			var pt_b: Vector3 = sp.get("b", Vector3.ZERO) as Vector3
			var ph: float = float(sp.get("phase", 0.0))
			var t: float = 0.5 - 0.5 * cos(ph)
			actor.position = pt_a.lerp(pt_b, t)
			var dir_v: Vector3 = pt_b - pt_a
			if dir_v.length_squared() > 0.001:
				actor.rotation.y = atan2(dir_v.x, dir_v.z)
			_ambient_walkers.append({
				"node": actor,
				"a": pt_a,
				"b": pt_b,
				"speed": float(sp.get("speed", 0.85)),
				"phase": ph,
				"holds_card": holds_c,
				"leg_l": actor.get_node_or_null("LegL"),
				"leg_r": actor.get_node_or_null("LegR"),
				"arm_l": actor.get_node_or_null("ArmL"),
				"arm_r": actor.get_node_or_null("ArmR"),
			})
		else:
			var raw_p: Variant = sp.get("pos", Vector3.ZERO)
			actor.position = raw_p as Vector3 if raw_p is Vector3 else Vector3.ZERO
			actor.rotation.y = float(sp.get("rot_y", 0.0))
	set_process(visible and DisplayServer.get_name() != "headless" and (not _ambient_walkers.is_empty() or _active_visitor_node != null))


func populate_showcase(card_uids: Array[String]) -> void:
	_clear_player_showcase_cards_only()
	visible = true

	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if career == null or card_db == null or _showcase_root == null:
		return

	var count: int = mini(card_uids.size(), CASE_SLOT_POSITIONS.size())
	for i: int in range(count):
		var uid: String = card_uids[i]
		var inst: CardInstance = career.inventory.get_card(uid)
		if inst == null:
			continue
		var cdef: CardDefinition = card_db.get_card_def(inst.definition_id)
		if cdef == null:
			continue

		var card_node: Card3D = Card3D.new()
		card_node.name = "BoothCard_%d" % i
		card_node.setup(cdef, inst)
		_showcase_root.add_child(card_node)
		var slot_p: Vector3 = CASE_SLOT_POSITIONS[i]
		if inst.is_graded:
			slot_p.y += 0.008 if i < 4 else 0.012
		card_node.position = slot_p
		card_node.rotation = Vector3(-0.82, 0.0, 0.0)
		_spawned_cards.append(card_node)


func remove_card_by_uid(uid: String) -> void:
	if uid == _highlighted_uid:
		highlight_card_by_uid("")
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for i: int in range(_spawned_cards.size() - 1, -1, -1):
		var c: Card3D = _spawned_cards[i]
		if is_instance_valid(c) and c.card_inst != null and c.card_inst.instance_uid == uid:
			_spawned_cards.remove_at(i)
			if c.get_parent() != null:
				c.get_parent().remove_child(c)
			if is_headless:
				c.free()
			else:
				c.queue_free()


func clear_showcase() -> void:
	highlight_card_by_uid("")
	_clear_player_showcase_cards_only()
	clear_neighbor_showcase()
	_clear_active_visitor()
	_clear_forum_crowd()
	set_process(false)


func _clear_player_showcase_cards_only() -> void:
	highlight_card_by_uid("")
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for c: Card3D in _spawned_cards:
		if is_instance_valid(c):
			if c.get_parent() != null:
				c.get_parent().remove_child(c)
			if is_headless:
				c.free()
			else:
				c.queue_free()
	_spawned_cards.clear()


func _clear_active_visitor() -> void:
	_kill_visitor_tween()
	_active_visitor_key = ""
	if _active_visitor_node != null and is_instance_valid(_active_visitor_node):
		if _active_visitor_node.get_parent() != null:
			_active_visitor_node.get_parent().remove_child(_active_visitor_node)
		if DisplayServer.get_name() == "headless":
			_active_visitor_node.free()
		else:
			_active_visitor_node.queue_free()
	_active_visitor_node = null


func _clear_forum_crowd() -> void:
	_ambient_walkers.clear()
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for a: Node3D in _ambient_actors:
		if is_instance_valid(a):
			if a.get_parent() != null:
				a.get_parent().remove_child(a)
			if is_headless:
				a.free()
			else:
				a.queue_free()
	_ambient_actors.clear()


func _kill_visitor_tween() -> void:
	if _visitor_tween != null and _visitor_tween.is_valid():
		_visitor_tween.kill()
	_visitor_tween = null


func _on_uv_mode_changed(is_active: bool) -> void:
	_uv_active = is_active
	if _booth_uv_light != null:
		_booth_uv_light.visible = is_active
	if _booth_uv_bulb_mat != null:
		_booth_uv_bulb_mat.emission_enabled = is_active
		_booth_uv_bulb_mat.emission_energy_multiplier = 3.2 if is_active else 0.0
	_refresh_forum_lighting()


func _on_lamp_mode_changed(mode_name: String, energy: float = 2.6) -> void:
	_lamp_mode_name = mode_name
	_lamp_energy = energy
	_refresh_forum_lighting()


func _refresh_forum_lighting() -> void:
	var key_e: float = 1.15
	var nb_e: float = 1.25
	var fill_e: float = 0.38
	var mode_up: String = _lamp_mode_name.to_upper()
	if (
		mode_up.find("INTENS") >= 0
		or mode_up.find("FUERTE") >= 0
		or mode_up.find("ALTA") >= 0
		or mode_up.find("HIGH") >= 0
		or _lamp_energy >= 4.0
	):
		key_e = 2.65
		nb_e = 2.35
		fill_e = 0.65
	elif mode_up.find("APAG") >= 0 or mode_up.find("OFF") >= 0 or _lamp_energy <= 0.05:
		key_e = 0.18
		nb_e = 0.22
		fill_e = 0.10
	if _uv_active:
		key_e = minf(key_e, 0.20)
		nb_e = minf(nb_e, 0.22)
		fill_e = minf(fill_e, 0.08)
	if _expo_key_light != null and is_instance_valid(_expo_key_light):
		_expo_key_light.light_energy = key_e
	if _case_fill_light != null and is_instance_valid(_case_fill_light):
		_case_fill_light.light_energy = fill_e
	for nl: OmniLight3D in _neighbor_lights:
		if nl != null and is_instance_valid(nl):
			nl.light_energy = nb_e
	var hall_scale: float = 0.22 if _uv_active else 1.0
	for entry: Dictionary in _ambient_hall_lights:
		var hl_v: Variant = entry.get("light", null)
		if hl_v is OmniLight3D and is_instance_valid(hl_v):
			(hl_v as OmniLight3D).light_energy = float(entry.get("base_energy", 1.5)) * hall_scale


func highlight_card_by_uid(uid: String) -> void:
	_highlighted_uid = uid
	if _highlight_marker == null:
		return
	if uid.is_empty():
		_highlight_marker.visible = false
		return
	for c: Card3D in _spawned_cards:
		if is_instance_valid(c) and c.card_inst != null and c.card_inst.instance_uid == uid:
			var back_n: Vector3 = -Basis.from_euler(c.rotation).z
			_highlight_marker.position = c.position + back_n * 0.014
			_highlight_marker.rotation = c.rotation
			_highlight_marker.visible = true
			return
	_highlight_marker.visible = false


func get_highlighted_uid() -> String:
	return _highlighted_uid


func get_displayed_card_count() -> int:
	return _spawned_cards.size()


# =============================================================================
# Construcción de Geometría 3D del Gran Foro de Convenciones
# =============================================================================

func _build_booth_geometry() -> void:
	if get_child_count() > 0:
		return

	_tier_banner_accent_mat = StandardMaterial3D.new()
	_tier_banner_accent_mat.albedo_color = Color("#F59E0B")
	_tier_banner_accent_mat.roughness = 0.34
	_tier_banner_accent_mat.emission_enabled = true
	_tier_banner_accent_mat.emission = Color("#F59E0B")
	_tier_banner_accent_mat.emission_energy_multiplier = 0.92

	_tier_carpet_mat = StandardMaterial3D.new()
	_tier_carpet_mat.albedo_color = Color("#1B2D52")
	_tier_carpet_mat.roughness = 0.94

	_tier_stage_glow_mat = StandardMaterial3D.new()
	_tier_stage_glow_mat.albedo_color = Color("#F59E0B")
	_tier_stage_glow_mat.roughness = 0.32
	_tier_stage_glow_mat.emission_enabled = true
	_tier_stage_glow_mat.emission = Color("#F59E0B")
	_tier_stage_glow_mat.emission_energy_multiplier = 0.85

	_booth_uv_bulb_mat = StandardMaterial3D.new()
	_booth_uv_bulb_mat.albedo_color = Color("#8B5CF6")
	_booth_uv_bulb_mat.roughness = 0.25
	_booth_uv_bulb_mat.emission_enabled = false
	_booth_uv_bulb_mat.emission = Color("#A855F7")
	_booth_uv_bulb_mat.emission_energy_multiplier = 0.0

	_build_forum_architecture()
	_build_overhead_banners_and_trusses()
	_build_main_stage_north()
	_build_entrance_portal_south()
	_build_west_grading_pavilion()
	_build_east_tournament_zone()
	_build_southwest_cafe_kiosk()
	_build_neighbor_booths()
	_build_player_vendor_booth()
	_build_forum_lights()

	_showcase_root = Node3D.new()
	_showcase_root.name = "ShowcaseCards"
	add_child(_showcase_root)

	_neighbor_showcase_root = Node3D.new()
	_neighbor_showcase_root.name = "NeighborShowcaseCards"
	add_child(_neighbor_showcase_root)
	_neighbor_slot_roots.clear()
	for s_i: int in range(_neighbor_table_centers.size()):
		var sr: Node3D = Node3D.new()
		sr.name = "NeighborSlotRoot_%d" % s_i
		_neighbor_showcase_root.add_child(sr)
		_neighbor_slot_roots.append(sr)

	_visitor_root = Node3D.new()
	_visitor_root.name = "ActiveVisitorRoot"
	add_child(_visitor_root)

	_crowd_root = Node3D.new()
	_crowd_root.name = "ForumCrowdRoot"
	add_child(_crowd_root)

	_camera_anchor = Marker3D.new()
	_camera_anchor.name = "BoothCameraAnchor"
	_camera_anchor.position = Vector3(0.0, 1.54, 1.32)
	_camera_anchor.rotation = Vector3(-0.34, 0.0, 0.0)
	add_child(_camera_anchor)


func _build_forum_architecture() -> void:
	var floor_mat: StandardMaterial3D = _get_mat("forum_terrazzo", Color("#283144"), 0.78, 0.06)
	var wall_lower_mat: StandardMaterial3D = _get_mat("forum_wall_lower", Color("#334155"), 0.84, 0.04)
	var wall_upper_mat: StandardMaterial3D = _get_mat("forum_wall_upper", Color("#1E293B"), 0.90, 0.0)
	var ceiling_mat: StandardMaterial3D = _get_mat("forum_ceiling", Color("#182234"), 0.94, 0.0)
	var trim_gold: StandardMaterial3D = _get_mat("expo_gold", Color("#D9A84E"), 0.34, 0.62)
	var column_mat: StandardMaterial3D = _get_mat("forum_column", Color("#384660"), 0.62, 0.25)
	var col_led_mat: StandardMaterial3D = _get_emissive_mat("forum_col_led", Color("#FFF3DC"), Color("#FDE68A"), 1.05)
	var skylight_mat: StandardMaterial3D = _get_emissive_mat("forum_skylight", Color("#EFF6FF"), Color("#DBEAFE"), 1.25)

	# Piso caminable (StaticBody3D layer 1)
	_add_static_collider_box("ForumFloorBody", Vector3(HALL_HALF_W * 2.0, 0.20, HALL_HALF_D * 2.0), Vector3(0.0, -0.10, 0.0), floor_mat, 1)

	# Alfombras de pasillo principal (Norte-Sur y transversal Este-Oeste) con ribetes dorados
	_add_box("MainAisleCarpet", Vector3(3.4, 0.012, 16.8), Vector3(0.0, 0.006, 0.4), _tier_carpet_mat, false)
	_add_box("MainAisleTrimL", Vector3(0.09, 0.014, 16.8), Vector3(-1.74, 0.007, 0.4), trim_gold, false)
	_add_box("MainAisleTrimR", Vector3(0.09, 0.014, 16.8), Vector3(1.74, 0.007, 0.4), trim_gold, false)
	_add_box("CrossAisleCarpet", Vector3(16.6, 0.010, 2.6), Vector3(0.0, 0.005, -2.0), _tier_carpet_mat, false)
	_add_box("CrossAisleTrimN", Vector3(16.6, 0.012, 0.08), Vector3(0.0, 0.006, -3.32), trim_gold, false)
	_add_box("CrossAisleTrimS", Vector3(16.6, 0.012, 0.08), Vector3(0.0, 0.006, -0.68), trim_gold, false)

	# 4 Muros perimetrales con colisión física (StaticBody3D layer 1)
	var full_w: float = HALL_HALF_W * 2.0
	var full_d: float = HALL_HALF_D * 2.0
	_add_static_collider_box("ForumWallNorth", Vector3(full_w, HALL_HEIGHT, 0.24), Vector3(0.0, HALL_HEIGHT * 0.5, -HALL_HALF_D), wall_upper_mat, 1)
	_add_static_collider_box("ForumWallSouth", Vector3(full_w, HALL_HEIGHT, 0.24), Vector3(0.0, HALL_HEIGHT * 0.5, HALL_HALF_D), wall_upper_mat, 1)
	_add_static_collider_box("ForumWallWest", Vector3(0.24, HALL_HEIGHT, full_d), Vector3(-HALL_HALF_W, HALL_HEIGHT * 0.5, 0.0), wall_upper_mat, 1)
	_add_static_collider_box("ForumWallEast", Vector3(0.24, HALL_HEIGHT, full_d), Vector3(HALL_HALF_W, HALL_HEIGHT * 0.5, 0.0), wall_upper_mat, 1)

	# Zócalos arquitectónicos inferiores
	_add_box("WainscotN", Vector3(full_w - 0.3, 1.85, 0.08), Vector3(0.0, 0.925, -HALL_HALF_D + 0.14), wall_lower_mat, false)
	_add_box("WainscotS", Vector3(full_w - 0.3, 1.85, 0.08), Vector3(0.0, 0.925, HALL_HALF_D - 0.14), wall_lower_mat, false)
	_add_box("WainscotW", Vector3(0.08, 1.85, full_d - 0.3), Vector3(-HALL_HALF_W + 0.14, 0.925, 0.0), wall_lower_mat, false)
	_add_box("WainscotE", Vector3(0.08, 1.85, full_d - 0.3), Vector3(HALL_HALF_W - 0.14, 0.925, 0.0), wall_lower_mat, false)

	# Techo y 3 franjas de tragaluces LED
	_add_box("ForumCeiling", Vector3(full_w, 0.16, full_d), Vector3(0.0, HALL_HEIGHT, 0.0), ceiling_mat, false)
	for sx: float in [-5.4, 0.0, 5.4]:
		_add_box("SkylightBay_%d" % int(sx), Vector3(1.55, 0.06, 16.4), Vector3(sx, HALL_HEIGHT - 0.10, 0.0), skylight_mat, false)

	# 8 Columnas estructurales perimetrales con apliques luminosos
	var col_zs: Array[float] = [-6.5, -2.0, 2.5, 7.0]
	for ci: int in range(col_zs.size()):
		var cz: float = col_zs[ci]
		for side: int in [-1, 1]:
			var cx: float = float(side) * (HALL_HALF_W - 0.45)
			var tag: String = "L" if side < 0 else "R"
			_add_box("ForumColumn_%s_%d" % [tag, ci], Vector3(0.56, HALL_HEIGHT, 0.56), Vector3(cx, HALL_HEIGHT * 0.5, cz), column_mat, false)
			_add_box("ForumColLed_%s_%d" % [tag, ci], Vector3(0.08, 4.2, 0.10), Vector3(cx - float(side) * 0.29, 3.1, cz), col_led_mat, false)


func _build_overhead_banners_and_trusses() -> void:
	var truss_mat: StandardMaterial3D = _get_mat("expo_truss", Color("#334155"), 0.40, 0.72)
	var banner_dark: StandardMaterial3D = _get_mat("expo_banner", Color("#172554"), 0.75, 0.05)
	var led_mat: StandardMaterial3D = _get_emissive_mat("expo_led", Color("#FFFBEB"), Color("#FEF3C7"), 2.2)

	# 4 Cerchas metálicas principales con luminarias suspendidas
	var truss_zs: Array[float] = [-6.5, -2.0, 2.5, 7.0]
	for ti: int in range(truss_zs.size()):
		var tz: float = truss_zs[ti]
		_add_box("ExpoTrussBar_%d" % ti, Vector3(21.2, 0.22, 0.22), Vector3(0.0, 5.55, tz), truss_mat, false)
		_add_box("ExpoTrussLower_%d" % ti, Vector3(21.2, 0.10, 0.12), Vector3(0.0, 5.15, tz), truss_mat, false)
		for lx: float in [-7.2, -3.6, 0.0, 3.6, 7.2]:
			_add_box("TrussLight_%d_%d" % [ti, int(lx)], Vector3(0.55, 0.07, 0.16), Vector3(lx, 5.04, tz), led_mat, false)

	# Gran letrero central del Foro (cambia texto y acento según el nivel de convención)
	_add_box("ForumMainSignBody", Vector3(6.8, 1.08, 0.14), Vector3(0.0, 4.45, -2.0), banner_dark, false)
	_add_box("ForumMainSignTop", Vector3(6.92, 0.09, 0.18), Vector3(0.0, 4.99, -2.0), _tier_banner_accent_mat, false)
	_add_box("ForumMainSignBot", Vector3(6.92, 0.09, 0.18), Vector3(0.0, 3.91, -2.0), _tier_banner_accent_mat, false)
	_tier_sign_label = _add_sign_label(self, "ForumMainSignLabel", "BAZAR LOCAL DE CARTAS", Vector3(0.0, 4.45, -1.91), 0.0, 56, 0.0066, Color("#FFFBEB"))

	# 4 Pendones colgantes oficiales de las 4 certificadoras (PCA / VGS / CGA / LGA)
	var co_specs: Array[Dictionary] = [
		{"name": "PCA", "x": -7.0, "col": Color("#DC2626")},
		{"name": "VGS", "x": -2.8, "col": Color("#F59E0B")},
		{"name": "CGA", "x": 2.8, "col": Color("#10B981")},
		{"name": "LGA", "x": 7.0, "col": Color("#38BDF8")},
	]
	for sp: Dictionary in co_specs:
		var cname: String = str(sp["name"])
		var bx: float = float(sp["x"])
		var bcol: Color = sp["col"] as Color
		var co_mat: StandardMaterial3D = _get_emissive_mat("forum_banner_%s" % cname, bcol, bcol, 0.72)
		_add_box("Banner_%s_Fabric" % cname, Vector3(1.22, 2.05, 0.05), Vector3(bx, 3.95, -6.5), banner_dark, false)
		_add_box("Banner_%s_Stripe" % cname, Vector3(1.06, 0.24, 0.07), Vector3(bx, 4.74, -6.5), co_mat, false)
		_add_box("Banner_%s_Bot" % cname, Vector3(1.06, 0.14, 0.07), Vector3(bx, 3.12, -6.5), co_mat, false)
		_add_sign_label(self, "Banner_%s_Label" % cname, cname, Vector3(bx, 3.98, -6.45), 0.0, 62, 0.0062, bcol.lightened(0.35))


func _build_main_stage_north() -> void:
	var stage_mat: StandardMaterial3D = _get_mat("forum_stage", Color("#1E2538"), 0.52, 0.25)
	var banner_mat: StandardMaterial3D = _get_mat("expo_banner", Color("#172554"), 0.75, 0.05)
	var screen_bg_mat: StandardMaterial3D = _get_mat("forum_screen_bg", Color("#0F172A"), 0.45, 0.15)
	var trim_gold: StandardMaterial3D = _get_mat("expo_gold", Color("#D9A84E"), 0.34, 0.62)
	var dark_metal: StandardMaterial3D = _get_mat("forum_dark_metal", Color("#181D26"), 0.35, 0.72)

	var stage: ConventionInteractable = _make_interactable("ForumMainStage", "main_stage", -1, "Tarima Central", Vector3(0.0, 0.0, -8.5), Vector3(6.8, 2.6, 2.3), Vector3(0.0, 1.3, 0.0))
	_add_box_to(stage, "StageDeck", Vector3(6.6, 0.38, 2.2), Vector3(0.0, 0.19, 0.0), stage_mat)
	_add_box_to(stage, "StageRimGlow", Vector3(6.66, 0.05, 2.26), Vector3(0.0, 0.39, 0.0), _tier_stage_glow_mat)
	_add_box_to(stage, "StageBackdrop", Vector3(5.6, 3.2, 0.16), Vector3(0.0, 1.98, -0.95), banner_mat)
	_add_box_to(stage, "StageScreenFrame", Vector3(4.36, 1.98, 0.06), Vector3(0.0, 2.20, -0.86), _tier_stage_glow_mat)
	_add_box_to(stage, "StageScreen", Vector3(4.16, 1.78, 0.09), Vector3(0.0, 2.20, -0.84), screen_bg_mat)
	_stage_sign_label = _add_sign_label(stage, "StageSignLabel", "FORO DE COLECCIONISTAS", Vector3(0.0, 2.38, -0.78), 0.0, 48, 0.0056, Color("#FEF3C7"))
	_add_sign_label(stage, "StageSubLabel", "DEKIMON TCG · CARD SHOW", Vector3(0.0, 2.02, -0.78), 0.0, 28, 0.0046, Color("#94A3B8"))
	# Pedestal central con Monumento de Slab Dorado
	_add_box_to(stage, "TrophyPedestal", Vector3(0.85, 1.05, 0.75), Vector3(0.0, 0.90, 0.15), dark_metal)
	_add_box_to(stage, "TrophyGiantSlab", Vector3(0.46, 0.72, 0.08), Vector3(0.0, 1.82, 0.15), trim_gold)
	_add_box_to(stage, "TrophySlabCore", Vector3(0.32, 0.44, 0.095), Vector3(0.0, 1.76, 0.15), _tier_stage_glow_mat)
	# Torres laterales
	for sx: float in [-2.85, 2.85]:
		_add_box_to(stage, "StageTower_%d" % int(sx), Vector3(0.55, 2.9, 0.55), Vector3(sx, 1.83, -0.65), dark_metal)
		_add_box_to(stage, "StageTowerGlow_%d" % int(sx), Vector3(0.14, 2.5, 0.58), Vector3(sx, 1.83, -0.65), _tier_banner_accent_mat)


func _build_entrance_portal_south() -> void:
	var dark_metal: StandardMaterial3D = _get_mat("forum_dark_metal", Color("#181D26"), 0.35, 0.72)
	var trim_gold: StandardMaterial3D = _get_mat("expo_gold", Color("#D9A84E"), 0.32, 0.65)
	var exit_glow: StandardMaterial3D = _get_emissive_mat("forum_exit_glow", Color("#86EFAC"), Color("#22C55E"), 1.65)
	var velvet_red: StandardMaterial3D = _get_mat("forum_velvet", Color("#991B1B"), 0.88, 0.0)
	var desk_mat: StandardMaterial3D = _get_mat("forum_reg_desk", Color("#1F2937"), 0.60, 0.15)

	var gate: ConventionInteractable = _make_interactable("ForumExitGate", "exit_gate", -1, "Salida del Foro", Vector3(0.0, 0.0, 9.2), Vector3(3.8, 3.2, 0.9), Vector3(0.0, 1.6, 0.0))
	_add_box_to(gate, "ArchPillarL", Vector3(0.38, 3.4, 0.44), Vector3(-1.85, 1.7, 0.0), dark_metal)
	_add_box_to(gate, "ArchPillarR", Vector3(0.38, 3.4, 0.44), Vector3(1.85, 1.7, 0.0), dark_metal)
	_add_box_to(gate, "ArchHeader", Vector3(4.2, 0.58, 0.50), Vector3(0.0, 3.55, 0.0), dark_metal)
	_add_box_to(gate, "ArchExitSign", Vector3(2.4, 0.06, 0.54), Vector3(0.0, 3.28, 0.0), exit_glow)
	_add_sign_label(gate, "ExitSignLabel", "SALIDA · CERRAR JORNADA", Vector3(0.0, 3.57, -0.27), PI, 38, 0.0052, Color("#DCFCE7"))
	_add_box_to(gate, "DoorLeafL", Vector3(1.55, 2.95, 0.10), Vector3(-0.82, 1.48, 0.10), desk_mat)
	_add_box_to(gate, "DoorLeafR", Vector3(1.55, 2.95, 0.10), Vector3(0.82, 1.48, 0.10), desk_mat)
	_add_box_to(gate, "DoorHandleL", Vector3(0.06, 0.55, 0.14), Vector3(-0.16, 1.25, 0.02), trim_gold)
	_add_box_to(gate, "DoorHandleR", Vector3(0.06, 0.55, 0.14), Vector3(0.16, 1.25, 0.02), trim_gold)

	# Postes con cordón de terciopelo flanqueando el pasillo de entrada
	for side: int in [-1, 1]:
		var px: float = float(side) * 2.25
		_add_box("StanchionPostA_%d" % side, Vector3(0.08, 0.95, 0.08), Vector3(px, 0.475, 7.6), trim_gold, false)
		_add_box("StanchionPostB_%d" % side, Vector3(0.08, 0.95, 0.08), Vector3(px, 0.475, 5.4), trim_gold, false)
		_add_box("VelvetRope_%d" % side, Vector3(0.045, 0.045, 2.2), Vector3(px, 0.78, 6.5), velvet_red, false)

	# Mostrador de Acreditación / Registro en Sureste (interactivo al caminar)
	var reg_desk: ConventionInteractable = _make_interactable(
		"RegistrationDesk",
		"registration_desk",
		-1,
		"Registro del Card Show",
		Vector3(5.6, 0.0, 7.8),
		Vector3(3.2, 1.05, 0.92),
		Vector3(0.0, 0.525, 0.0)
	)
	_add_box_to(reg_desk, "Mesh", Vector3(3.2, 0.98, 0.92), Vector3(0.0, 0.49, 0.0), desk_mat)
	_add_box_to(reg_desk, "RegistrationDeskTop", Vector3(3.32, 0.06, 1.02), Vector3(0.0, 1.00, 0.0), trim_gold)


func _build_west_grading_pavilion() -> void:
	var counter_mat: StandardMaterial3D = _get_mat("forum_pav_counter", Color("#1E293B"), 0.55, 0.18)
	var trim_alu: StandardMaterial3D = _get_mat("expo_alu", Color("#94A3B8"), 0.30, 0.78)
	var pav: ConventionInteractable = _make_interactable(
		"GradingPavilionBooth",
		"grading_pavilion",
		-1,
		"Pabellón de Certificadoras",
		Vector3(-8.4, 0.0, -0.5),
		Vector3(1.5, 1.2, 4.6),
		Vector3(0.0, 0.6, 0.0)
	)
	_add_box_to(pav, "PavCounter", Vector3(1.25, 0.95, 4.4), Vector3(0.0, 0.475, 0.0), counter_mat)
	_add_box_to(pav, "PavTop", Vector3(1.36, 0.06, 4.52), Vector3(0.0, 0.98, 0.0), trim_alu)
	var totems: Array[Dictionary] = [
		{"z": -1.65, "col": Color("#DC2626"), "k": "tot_pca"},
		{"z": -0.55, "col": Color("#F59E0B"), "k": "tot_vgs"},
		{"z": 0.55, "col": Color("#10B981"), "k": "tot_cga"},
		{"z": 1.65, "col": Color("#38BDF8"), "k": "tot_lga"},
	]
	for ti: int in range(totems.size()):
		var td: Dictionary = totems[ti]
		var tcol: Color = td["col"] as Color
		var tmat: StandardMaterial3D = _get_emissive_mat(str(td["k"]), tcol, tcol, 1.2)
		_add_box_to(pav, "PavTotem_%d" % ti, Vector3(0.24, 2.35, 0.55), Vector3(-0.75, 1.18, float(td["z"])), counter_mat)
		_add_box_to(pav, "PavTotemGlow_%d" % ti, Vector3(0.08, 1.65, 0.38), Vector3(-0.61, 1.42, float(td["z"])), tmat)
	_add_sign_label(pav, "PavSignLabel", "PABELLON CERTIFICADORAS", Vector3(-0.52, 2.52, 0.0), PI * 0.5, 36, 0.0048, Color("#E2E8F0"))


func _build_east_tournament_zone() -> void:
	var table_mat: StandardMaterial3D = _get_mat("forum_tourn_table", Color("#1F2937"), 0.72, 0.12)
	var mat_blue: StandardMaterial3D = _get_mat("forum_playmat_b", Color("#1E3A8A"), 0.90, 0.0)
	var mat_red: StandardMaterial3D = _get_mat("forum_playmat_r", Color("#7F1D1D"), 0.90, 0.0)
	var deck_mat: StandardMaterial3D = _get_mat("forum_deck", Color("#E2E8F0"), 0.65, 0.0)

	for ti: int in range(2):
		var tz: float = -1.6 + float(ti) * 2.5
		var t_tbl: ConventionInteractable = _make_interactable(
			"TournamentTable_%d" % ti,
			"tournament_table",
			ti,
			"Mesa de Torneo #%d" % (ti + 1),
			Vector3(8.2, 0.0, tz),
			Vector3(1.45, 0.80, 1.85),
			Vector3(0.0, 0.40, 0.0)
		)
		_add_box_to(t_tbl, "Mesh", Vector3(1.45, 0.76, 1.85), Vector3(0.0, 0.38, 0.0), table_mat)
		_add_box_to(t_tbl, "PlaymatA_%d" % ti, Vector3(0.48, 0.012, 0.72), Vector3(-0.35, 0.768, -0.38), mat_blue)
		_add_box_to(t_tbl, "PlaymatB_%d" % ti, Vector3(0.48, 0.012, 0.72), Vector3(0.35, 0.768, -0.38), mat_red)
		_add_box_to(t_tbl, "PlaymatC_%d" % ti, Vector3(0.48, 0.012, 0.72), Vector3(-0.35, 0.768, 0.42), mat_red)
		_add_box_to(t_tbl, "PlaymatD_%d" % ti, Vector3(0.48, 0.012, 0.72), Vector3(0.35, 0.768, 0.42), mat_blue)
		_add_box_to(t_tbl, "DeckPropA_%d" % ti, Vector3(0.08, 0.04, 0.11), Vector3(-0.48, 0.79, -0.58), deck_mat)
		_add_box_to(t_tbl, "DeckPropB_%d" % ti, Vector3(0.08, 0.04, 0.11), Vector3(0.48, 0.79, 0.60), deck_mat)


func _build_southwest_cafe_kiosk() -> void:
	var wood_mat: StandardMaterial3D = _get_mat("forum_cafe_wood", Color("#4A3423"), 0.62, 0.0)
	var cafe_glow: StandardMaterial3D = _get_emissive_mat("forum_cafe_glow", Color("#FEF3C7"), Color("#F59E0B"), 1.35)
	var dark_metal: StandardMaterial3D = _get_mat("forum_dark_metal", Color("#181D26"), 0.35, 0.72)

	var cafe: ConventionInteractable = _make_interactable(
		"ForumCafeKiosk",
		"cafe_kiosk",
		-1,
		"Café Expo",
		Vector3(-8.2, 0.0, 5.2),
		Vector3(1.6, 1.4, 3.2),
		Vector3(0.0, 0.7, 0.0)
	)
	_add_box_to(cafe, "CafeCounter", Vector3(1.25, 1.02, 3.0), Vector3(0.0, 0.51, 0.0), wood_mat)
	_add_box_to(cafe, "CafeCanopyPostA", Vector3(0.10, 2.55, 0.10), Vector3(-0.45, 1.28, -1.35), dark_metal)
	_add_box_to(cafe, "CafeCanopyPostB", Vector3(0.10, 2.55, 0.10), Vector3(-0.45, 1.28, 1.35), dark_metal)
	_add_box_to(cafe, "CafeMenuBoard", Vector3(0.16, 0.58, 2.75), Vector3(-0.42, 2.48, 0.0), dark_metal)
	_add_box_to(cafe, "CafeMenuTrim", Vector3(0.18, 0.05, 2.78), Vector3(-0.42, 2.20, 0.0), cafe_glow)
	_add_sign_label(cafe, "CafeSignLabel", "CAFE EXPO · ESPRESSO", Vector3(-0.31, 2.50, 0.0), PI * 0.5, 36, 0.0048, Color("#FEF3C7"))


func _build_neighbor_booths() -> void:
	var banner_mat: StandardMaterial3D = _get_mat("expo_banner", Color("#172554"), 0.75, 0.05)
	var felt_mat: StandardMaterial3D = _get_mat("expo_felt", Color("#0F172A"), 0.94, 0.0)
	var alu_mat: StandardMaterial3D = _get_mat("expo_alu", Color("#94A3B8"), 0.30, 0.78)
	var nb_colors: Array[Color] = [Color("#F59E0B"), Color("#38BDF8"), Color("#A855F7")]
	var nb_cloth_cols: Array[Color] = [Color("#451A03"), Color("#0C4A6E"), Color("#3B0764")]
	var nb_titles: Array[String] = [
		"Don Héctor — Archivo 1999",
		"Kira — Cross-Grade Lab",
		"Rico — Gangas del Pasillo",
	]
	var nb_sign_texts: Array[String] = [
		"DON HECTOR · ARCHIVO 1999",
		"KIRA · CROSS-GRADE LAB",
		"RICO · GANGAS DEL PASILLO",
	]
	var nb_dealer_styles: Array[String] = ["dealer_vintage", "dealer_lab", "dealer_street"]

	_neighbor_anchors.clear()
	_neighbor_interactables.clear()
	_neighbor_lights.clear()
	for n_i: int in range(_neighbor_table_centers.size()):
		var tc: Vector3 = _neighbor_table_centers[n_i]
		var nb_cloth: StandardMaterial3D = _get_mat("nb_cloth_%d" % n_i, nb_cloth_cols[n_i], 0.86, 0.0)
		var nb_neon: StandardMaterial3D = _get_emissive_mat("nb_neon_%d" % n_i, nb_colors[n_i], nb_colors[n_i], 0.95)
		var nb_head_bg: StandardMaterial3D = _get_mat("nb_head_bg", Color("#0F172A"), 0.55, 0.15)

		var nb_body: ConventionInteractable = _make_interactable(
			"NeighborBooth_%d" % n_i,
			"neighbor_booth",
			n_i,
			nb_titles[n_i],
			Vector3(tc.x, 0.0, tc.z),
			Vector3(1.85, 0.76, 0.95),
			Vector3(0.0, 0.38, 0.0)
		)
		_neighbor_interactables.append(nb_body)

		_add_box_to(nb_body, "NeighborBackdrop", Vector3(2.45, 2.55, 0.12), Vector3(0.0, 1.28, -1.08), banner_mat)
		_add_box_to(nb_body, "NeighborHeaderBg", Vector3(2.50, 0.34, 0.16), Vector3(0.0, 2.48, -1.02), nb_head_bg)
		_add_box_to(nb_body, "NeighborHeader", Vector3(2.54, 0.06, 0.18), Vector3(0.0, 2.66, -1.02), nb_neon)
		_add_box_to(nb_body, "NeighborHeaderBot", Vector3(2.54, 0.05, 0.18), Vector3(0.0, 2.30, -1.02), nb_neon)
		_add_sign_label(nb_body, "NeighborSign_%d" % n_i, nb_sign_texts[n_i], Vector3(0.0, 2.48, -0.92), 0.0, 32, 0.0044, nb_colors[n_i].lightened(0.45))
		_add_box_to(nb_body, "NeighborPillarL", Vector3(0.10, 2.55, 0.10), Vector3(-1.18, 1.28, -1.02), alu_mat)
		_add_box_to(nb_body, "NeighborPillarR", Vector3(0.10, 2.55, 0.10), Vector3(1.18, 1.28, -1.02), alu_mat)
		_add_box_to(nb_body, "NeighborTable", Vector3(1.76, 0.74, 0.78), Vector3(0.0, 0.37, 0.0), nb_cloth)
		_add_box_to(nb_body, "NeighborTrim", Vector3(1.78, 0.04, 0.03), Vector3(0.0, 0.70, 0.39), nb_neon)
		_add_box_to(nb_body, "NeighborPad", Vector3(1.24, 0.025, 0.54), Vector3(0.0, 0.755, 0.0), felt_mat)
		_add_box_to(nb_body, "NeighborEasel", Vector3(1.16, 0.052, 0.060), Vector3(0.0, 0.792, -0.105), felt_mat)
		_add_box_to(nb_body, "NeighborRim", Vector3(1.26, 0.045, 0.022), Vector3(0.0, 0.77, 0.27), alu_mat)

		# Vendedor 3D estilizado detrás del mostrador vecino mirando al cliente (+Z)
		var dealer_actor: Node3D = ConventionForumActors.create_stylized_person(
			"NeighborDealer_%d" % n_i,
			nb_dealer_styles[n_i],
			9100 + n_i * 37,
			false
		)
		dealer_actor.position = Vector3(0.0, 0.0, -0.72)
		nb_body.add_child(dealer_actor)

		var nb_light: OmniLight3D = OmniLight3D.new()
		nb_light.name = "NeighborLight_%d" % n_i
		nb_light.position = Vector3(tc.x, 2.25, tc.z + 0.65)
		nb_light.light_color = Color(1.0, 0.96, 0.90, 1.0)
		nb_light.light_energy = 1.25
		nb_light.omni_range = 4.6
		nb_light.shadow_enabled = false
		add_child(nb_light)
		_neighbor_lights.append(nb_light)

		var nb_cam: Marker3D = Marker3D.new()
		nb_cam.name = "NeighborCameraAnchor_%d" % n_i
		nb_cam.position = Vector3(tc.x, 1.52, tc.z + 1.28)
		nb_cam.rotation = Vector3(-0.34, 0.0, 0.0)
		add_child(nb_cam)
		_neighbor_anchors.append(nb_cam)


func _build_player_vendor_booth() -> void:
	var cloth_mat: StandardMaterial3D = _get_mat("expo_cloth", Color("#1E2A5E"), 0.88, 0.0)
	var trim_gold: StandardMaterial3D = _get_mat("expo_gold", Color("#D9A84E"), 0.32, 0.65)
	var alu_mat: StandardMaterial3D = _get_mat("expo_alu", Color("#94A3B8"), 0.30, 0.78)
	var felt_mat: StandardMaterial3D = _get_mat("expo_felt", Color("#0F172A"), 0.94, 0.0)
	var banner_mat: StandardMaterial3D = _get_mat("expo_banner", Color("#172554"), 0.75, 0.05)
	var dark_metal: StandardMaterial3D = _get_mat("forum_dark_metal", Color("#181D26"), 0.35, 0.72)
	var led_mat: StandardMaterial3D = _get_emissive_mat("expo_led_case", Color("#FFFBEB"), Color("#FEF3C7"), 0.95)
	var hl_gold_mat: StandardMaterial3D = _get_emissive_mat("expo_hl_gold", Color("#F59E0B"), Color("#FACC15"), 0.80)
	var glass_mat: StandardMaterial3D = _get_glass_mat()

	# Mesa principal del jugador (ConventionInteractable layer 3 = bloquea paso + interactuable al caminar)
	var player_booth: ConventionInteractable = _make_interactable(
		"PlayerVendorBooth",
		"player_booth",
		-1,
		"Mi Mesa de Convención",
		Vector3.ZERO,
		Vector3(1.98, 0.76, 0.92),
		Vector3(0.0, 0.38, 0.0)
	)
	_add_box_to(player_booth, "TableCloth", Vector3(1.94, 0.74, 0.88), Vector3(0.0, 0.37, 0.0), cloth_mat)
	_add_box_to(player_booth, "TableGoldTrimFront", Vector3(1.96, 0.036, 0.02), Vector3(0.0, 0.70, 0.44), trim_gold)
	_add_box_to(player_booth, "TableGoldTrimNorth", Vector3(1.96, 0.036, 0.02), Vector3(0.0, 0.70, -0.44), trim_gold)
	_add_box_to(player_booth, "TableGoldTrimLeft", Vector3(0.02, 0.036, 0.90), Vector3(-0.97, 0.70, 0.0), trim_gold)
	_add_box_to(player_booth, "TableGoldTrimRight", Vector3(0.02, 0.036, 0.90), Vector3(0.97, 0.70, 0.0), trim_gold)

	# Vitrina Acrílica Profesional de 8 ranuras con barra LED interior y escalón trasero para slabs
	_add_box_to(player_booth, "CaseBase", Vector3(1.22, 0.035, 0.62), Vector3(0.0, 0.758, 0.0), felt_mat)
	_add_box_to(player_booth, "BackRowRiser", Vector3(1.14, 0.036, 0.16), Vector3(0.0, 0.795, -0.15), felt_mat)
	_add_box_to(player_booth, "CaseRimFront", Vector3(1.24, 0.055, 0.024), Vector3(0.0, 0.78, 0.31), alu_mat)
	_add_box_to(player_booth, "CaseRimBack", Vector3(1.24, 0.165, 0.024), Vector3(0.0, 0.84, -0.31), alu_mat)
	_add_box_to(player_booth, "CaseLedStrip", Vector3(1.16, 0.012, 0.012), Vector3(0.0, 0.915, -0.292), led_mat)
	_add_box_to(player_booth, "CaseRimLeft", Vector3(0.024, 0.115, 0.64), Vector3(-0.61, 0.81, 0.0), alu_mat)
	_add_box_to(player_booth, "CaseRimRight", Vector3(0.024, 0.115, 0.64), Vector3(0.61, 0.81, 0.0), alu_mat)

	var glass_lid: MeshInstance3D = _add_box_to(player_booth, "CaseGlassLid", Vector3(1.20, 0.006, 0.60), Vector3(0.0, 0.945, 0.0), glass_mat)
	glass_lid.rotation = Vector3(0.09, 0.0, 0.0)

	# Lámpara portátil de tasación UV en la esquina izquierda de la mesa
	_add_box_to(player_booth, "BoothUvBase", Vector3(0.11, 0.018, 0.09), Vector3(-0.78, 0.75, 0.12), dark_metal)
	_add_box_to(player_booth, "BoothUvStem", Vector3(0.022, 0.24, 0.022), Vector3(-0.79, 0.87, 0.12), alu_mat)
	_add_box_to(player_booth, "BoothUvHead", Vector3(0.12, 0.026, 0.055), Vector3(-0.75, 0.99, 0.12), dark_metal)
	_add_box_to(player_booth, "BoothUvTube", Vector3(0.095, 0.012, 0.028), Vector3(-0.75, 0.974, 0.12), _booth_uv_bulb_mat)

	# Arco abierto tipo isla sobre el stand del jugador (pasillo 100% abierto por debajo y vista panorámica al Foro)
	_add_box("PlayerArchPillarL", Vector3(0.11, 2.95, 0.11), Vector3(-1.66, 1.48, 0.52), alu_mat, false)
	_add_box("PlayerArchPillarR", Vector3(0.11, 2.95, 0.11), Vector3(1.66, 1.48, 0.52), alu_mat, false)
	_add_box("PlayerArchBaseL", Vector3(0.24, 0.08, 0.24), Vector3(-1.66, 0.04, 0.52), dark_metal, false)
	_add_box("PlayerArchBaseR", Vector3(0.24, 0.08, 0.24), Vector3(1.66, 0.04, 0.52), dark_metal, false)
	_add_box("PlayerArchHeader", Vector3(3.48, 0.42, 0.14), Vector3(0.0, 2.86, 0.52), banner_mat, false)
	_add_box("PlayerArchTrimTop", Vector3(3.52, 0.06, 0.17), Vector3(0.0, 3.08, 0.52), _tier_banner_accent_mat, false)
	_add_box("PlayerArchTrimBot", Vector3(3.52, 0.05, 0.17), Vector3(0.0, 2.64, 0.52), trim_gold, false)
	_player_arch_sign_s = _add_sign_label(self, "PlayerArchSignS", "MI STAND · VITRINA DEALER", Vector3(0.0, 2.86, 0.61), 0.0, 36, 0.0046, Color("#FEF3C7"))
	_player_arch_sign_n = _add_sign_label(self, "PlayerArchSignN", "MI STAND · VITRINA DEALER", Vector3(0.0, 2.86, 0.43), PI, 36, 0.0046, Color("#FEF3C7"))

	# Silla plegable detrás del mostrador
	_add_box("DealerChairSeat", Vector3(0.42, 0.05, 0.40), Vector3(0.56, 0.45, 1.46), dark_metal, false)
	_add_box("DealerChairBack", Vector3(0.42, 0.42, 0.05), Vector3(0.56, 0.68, 1.64), dark_metal, false)

	# Resaltador dorado 3D bajo el slab que está negociando el visitante
	_highlight_marker = _add_box("TargetHighlightPad", Vector3(0.118, 0.168, 0.008), Vector3(0.0, 0.82, 0.0), hl_gold_mat, false)
	_highlight_marker.visible = false


func _build_forum_lights() -> void:
	_ambient_hall_lights.clear()
	# 4 luces cenitales equilibradas cubriendo el Foro de 22x20m (sin saturar el límite de 8 luces por malla)
	var hall_light_positions: Array[Vector3] = [
		Vector3(-4.8, 5.25, -4.6),
		Vector3(4.8, 5.25, -4.6),
		Vector3(-4.8, 5.25, 3.6),
		Vector3(4.8, 5.25, 3.6),
	]
	for li: int in range(hall_light_positions.size()):
		var hl: OmniLight3D = OmniLight3D.new()
		hl.name = "ForumAtriumLight_%d" % li
		hl.position = hall_light_positions[li]
		hl.light_color = Color(0.97, 0.97, 1.0, 1.0)
		hl.light_energy = 2.25
		hl.omni_range = 7.5
		hl.shadow_enabled = false
		add_child(hl)
		_ambient_hall_lights.append({"light": hl, "base_energy": 2.25})

	# Iluminación de Tarima Norte y Entrada Sur
	var stage_light: OmniLight3D = OmniLight3D.new()
	stage_light.name = "ForumStageLight"
	stage_light.position = Vector3(0.0, 3.8, -7.2)
	stage_light.light_color = Color(1.0, 0.94, 0.82, 1.0)
	stage_light.light_energy = 1.65
	stage_light.omni_range = 6.5
	stage_light.shadow_enabled = false
	add_child(stage_light)
	_ambient_hall_lights.append({"light": stage_light, "base_energy": 1.65})

	var gate_light: OmniLight3D = OmniLight3D.new()
	gate_light.name = "ForumGateLight"
	gate_light.position = Vector3(0.0, 3.4, 7.6)
	gate_light.light_color = Color(0.92, 0.96, 1.0, 1.0)
	gate_light.light_energy = 1.45
	gate_light.omni_range = 6.5
	gate_light.shadow_enabled = false
	add_child(gate_light)
	_ambient_hall_lights.append({"light": gate_light, "base_energy": 1.45})

	# Luces focales equilibradas sobre la vitrina del jugador + Luz UV dedicada de convención
	_expo_key_light = OmniLight3D.new()
	_expo_key_light.name = "ExpoKeyLight"
	_expo_key_light.position = Vector3(0.25, 2.55, 0.95)
	_expo_key_light.light_color = Color(1.0, 0.96, 0.90, 1.0)
	_expo_key_light.light_energy = 1.15
	_expo_key_light.omni_range = 6.2
	_expo_key_light.shadow_enabled = false
	add_child(_expo_key_light)

	_case_fill_light = OmniLight3D.new()
	_case_fill_light.name = "CaseLedFillLight"
	_case_fill_light.position = Vector3(0.0, 1.10, -0.05)
	_case_fill_light.light_color = Color(1.0, 0.98, 0.92, 1.0)
	_case_fill_light.light_energy = 0.38
	_case_fill_light.omni_range = 1.8
	_case_fill_light.shadow_enabled = false
	add_child(_case_fill_light)

	_booth_uv_light = OmniLight3D.new()
	_booth_uv_light.name = "BoothUvLight"
	_booth_uv_light.position = DEFAULT_UV_LIGHT_LOCAL_POS
	_booth_uv_light.light_color = Color("#8B5CF6")
	_booth_uv_light.light_energy = 2.8
	_booth_uv_light.omni_range = 3.2
	_booth_uv_light.shadow_enabled = false
	_booth_uv_light.visible = false
	add_child(_booth_uv_light)


func _make_interactable(
	node_name: String,
	kind: String,
	b_idx: int,
	title: String,
	pos: Vector3,
	col_size: Vector3,
	col_offset: Vector3
) -> ConventionInteractable:
	var body: ConventionInteractable = ConventionInteractable.new()
	body.name = node_name
	body.interact_kind = kind
	body.booth_index = b_idx
	body.display_title = title
	body.position = pos
	body.collision_layer = 3
	body.collision_mask = 0
	add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = col_size
	col.shape = shape
	col.position = col_offset
	body.add_child(col)
	return body


func _add_static_collider_box(node_name: String, sz: Vector3, pos: Vector3, mat: Material, layer: int) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)

	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)

	_add_box_to(body, "Mesh", sz, Vector3.ZERO, mat)
	return body


func _add_box_to(parent_node: Node, node_name: String, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _get_shared_box_mesh(sz)
	mi.set_surface_override_material(0, mat)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(mi)
	return mi


func _add_box(node_name: String, sz: Vector3, pos: Vector3, mat: Material, cast_sh: bool) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _get_shared_box_mesh(sz)
	mi.set_surface_override_material(0, mat)
	mi.position = pos
	if not cast_sh:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


static func _get_shared_box_mesh(sz: Vector3) -> BoxMesh:
	var key: String = "%d_%d_%d" % [roundi(sz.x * 1000.0), roundi(sz.y * 1000.0), roundi(sz.z * 1000.0)]
	var ex: Variant = _box_meshes.get(key, null)
	if ex is BoxMesh:
		return ex as BoxMesh
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	_box_meshes[key] = bm
	return bm


func _get_mat(key: String, col: Color, rough: float, metal: float) -> StandardMaterial3D:
	if _mats.has(key):
		var ex: Variant = _mats[key]
		if ex is StandardMaterial3D:
			return ex
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	_mats[key] = m
	return m


func _get_emissive_mat(key: String, col: Color, emis: Color, energy: float) -> StandardMaterial3D:
	if _mats.has(key):
		var ex: Variant = _mats[key]
		if ex is StandardMaterial3D:
			return ex
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = emis
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


func _add_sign_label(
	parent_node: Node,
	node_name: String,
	text_val: String,
	pos: Vector3,
	rot_y: float = 0.0,
	font_sz: int = 38,
	pix_sz: float = 0.0052,
	col: Color = Color("#F8FAFC")
) -> Label3D:
	var lbl: Label3D = Label3D.new()
	lbl.name = node_name
	lbl.text = text_val
	lbl.position = pos
	lbl.rotation = Vector3(0.0, rot_y, 0.0)
	lbl.font_size = font_sz
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.04, 0.06, 0.12, 0.92)
	lbl.modulate = col
	lbl.pixel_size = pix_sz
	lbl.shaded = false
	lbl.double_sided = true
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_node.add_child(lbl)
	return lbl


func _get_glass_mat() -> StandardMaterial3D:
	var key: String = "expo_glass"
	if _mats.has(key):
		var ex: Variant = _mats[key]
		if ex is StandardMaterial3D:
			return ex
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.92, 0.97, 1.0, 0.045)
	m.roughness = 0.16
	m.metallic = 0.02
	m.metallic_specular = 0.22
	m.render_priority = 6
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mats[key] = m
	return m
