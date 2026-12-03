class_name PackOpeningController
extends Node3D
## Controla el ritual 3D de abrir sobres: rasgado superior por arrastre y Slow-Roll suavizado del stack.

enum State {
	IDLE,
	PACK_READY,
	TEARING,
	REVEALING_STACK,
}

const INSPECT_POS: Vector3 = Vector3(0.0, 0.93, -0.68)
const INSPECT_EULER: Vector3 = Vector3(-0.915, 0.0, 0.0)
const DISPENSER_SPAWN_POS: Vector3 = Vector3(0.62, 0.90, -0.84)
const CARD_STACK_Z_STEP: float = 0.0014
const MAX_SLOW_ROLL_PULL: float = 0.105

static var _shared_spark_mesh: BoxMesh = null
static var _shared_spark_mat: StandardMaterial3D = null
static var _spark_mats: Dictionary = {}

@export var card_showcase_path: NodePath = ^"../CardShowcase"

var current_state: State = State.IDLE
var current_reveal_index: int = 0
var active_pack: BoosterPack3D = null
var auto_sleeve_hits_enabled: bool = false
var session_rip_streak: int = 0

var _card_showcase: DeskCardShowcase = null
var _stack_root: Node3D = null
var _stack_cards: Array[Card3D] = []
var _pack_tween: Tween = null
var _stack_tween: Tween = null
var _pull_return_tween: Tween = null
var _pack_counter: int = 1
var _active_pack_set_id: String = "set_01_origins"
var _active_pack_cost_usd: float = 4.50
var _pack_new_dex_flags: Array[bool] = []
var _revealed_cards_info: Array[Dictionary] = []
var _running_pack_value_usd: float = 0.0

var _is_dragging_tear: bool = false
var _tear_drag_start_x: float = 0.0
var _tear_drag_span_px: float = 170.0
var _tear_base_progress: float = 0.0

var _is_dragging_pull: bool = false
var _pull_drag_start_y: float = 0.0
var _pull_drag_moved: bool = false
var _current_pull_ratio: float = 0.0
var _target_front_rot: Vector3 = Vector3.ZERO


static func clear_caches() -> void:
	_shared_spark_mesh = null
	_shared_spark_mat = null
	_spark_mats.clear()


func _ready() -> void:
	_card_showcase = get_node_or_null(card_showcase_path) as DeskCardShowcase
	_ensure_stack_root()
	set_process(false)


func _exit_tree() -> void:
	_kill_all_tweens()


func _process(delta: float) -> void:
	if current_state != State.REVEALING_STACK:
		set_process(false)
		return
	var front_card: Card3D = get_current_front_card()
	if front_card == null or not is_instance_valid(front_card):
		return
	var target: Vector3 = Vector3.ZERO if _is_dragging_pull else _target_front_rot
	var w: float = clampf(delta * 12.0, 0.0, 1.0)
	front_card.rotation = front_card.rotation.lerp(target, w)


func is_active() -> bool:
	return current_state != State.IDLE


func get_current_front_card() -> Card3D:
	if current_reveal_index >= 0 and current_reveal_index < _stack_cards.size():
		return _stack_cards[current_reveal_index]
	return null


func get_stack_cards() -> Array[Card3D]:
	return _stack_cards.duplicate()


func start_pack_opening(custom_seed: int = -1, instant: bool = false) -> void:
	if _card_showcase == null:
		_card_showcase = get_node_or_null(card_showcase_path) as DeskCardShowcase
	_ensure_stack_root()

	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db == null:
		return

	var career_chk: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var preview_set_id: String = "set_01_origins"
	if career_chk != null:
		if career_chk.profile == null:
			_emit_summary("Perfil no inicializado.")
			return
		preview_set_id = career_chk.get_selected_pack_set_id()
		if career_chk.should_enforce_costs() and career_chk.profile.get_packs_for_set(preview_set_id) <= 0:
			_emit_summary("Sin sobres sellados en la caja. Compra más en el Portátil / Tienda [M].")
			return

	var set_cards: Array[CardDefinition] = _load_set_cards(card_db, preview_set_id)
	if set_cards.is_empty():
		return

	if is_active():
		finish_remaining_to_mat_instant()

	var active_set_id: String = preview_set_id
	if career_chk != null:
		var pack_res: Dictionary = career_chk.try_consume_pack_for_opening()
		if not bool(pack_res.get("ok", true)):
			_emit_summary(str(pack_res.get("reason", "Sin sobres sellados en stock.")))
			return
		var res_set: String = str(pack_res.get("set_id", preview_set_id))
		if not res_set.is_empty():
			active_set_id = res_set
		if active_set_id != preview_set_id:
			set_cards = _load_set_cards(card_db, active_set_id)
			if set_cards.is_empty():
				# El sobre ya se descontó: si el set activo no tiene definiciones (partida antigua), se abre
				# con el pool de vista previa (ya validado) en vez de perderlo en silencio.
				active_set_id = preview_set_id
				set_cards = _load_set_cards(card_db, preview_set_id)

	if _card_showcase != null:
		_card_showcase.stow_all_to_collection()

	var pack_cfg: Dictionary = card_db.get_set_pack_config(active_set_id)
	var used_seed: int = custom_seed
	if used_seed < 0:
		_pack_counter += 1
		used_seed = int(Time.get_ticks_usec() & 0x7FFFFFFF) + _pack_counter * 131

	var pack_instances: Array[CardInstance] = PackGenerator.open_pack(set_cards, used_seed, pack_cfg)
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	_pack_new_dex_flags.clear()
	_revealed_cards_info.clear()
	_running_pack_value_usd = 0.0
	_active_pack_set_id = active_set_id
	_active_pack_cost_usd = career.get_pack_unit_cost_usd(active_set_id) if career != null else 4.50
	session_rip_streak += 1
	if career != null:
		_pack_new_dex_flags = career.register_opened_pack(pack_instances)
	_stack_root.position = INSPECT_POS
	_stack_root.rotation = INSPECT_EULER

	_clear_stack_cards_only()
	for i: int in range(pack_instances.size()):
		var inst: CardInstance = pack_instances[i]
		var card_def: CardDefinition = card_db.get_card_def(inst.definition_id) as CardDefinition
		if card_def == null:
			continue
		var card_node: Card3D = Card3D.new()
		card_node.name = "PackCard_%d" % i
		card_node.setup(card_def, inst)
		card_node.visible = false
		_stack_root.add_child(card_node)
		card_node.position = Vector3(0.0, 0.0, -float(i) * CARD_STACK_Z_STEP)
		card_node.rotation = Vector3.ZERO
		_stack_cards.append(card_node)

	active_pack = BoosterPack3D.new()
	active_pack.name = "ActiveBoosterPack"
	active_pack.set_id = active_set_id
	add_child(active_pack)
	active_pack.ensure_built()

	current_reveal_index = 0
	_current_pull_ratio = 0.0
	_is_dragging_tear = false
	_is_dragging_pull = false
	_target_front_rot = Vector3.ZERO
	current_state = State.PACK_READY
	set_process(false)

	_kill_all_tweens()
	if instant or DisplayServer.get_name() == "headless":
		active_pack.position = INSPECT_POS
		active_pack.rotation = INSPECT_EULER
		active_pack.scale = Vector3.ONE
	else:
		active_pack.position = DISPENSER_SPAWN_POS
		active_pack.rotation = Vector3(-0.35, -0.45, 0.0)
		active_pack.scale = Vector3(0.75, 0.75, 0.75)
		var target_tf: Transform3D = Transform3D(Basis.from_euler(INSPECT_EULER), INSPECT_POS)
		_pack_tween = TransformAnimator.tween_local_transform(self, active_pack, target_tf, 0.28)

	_emit_pack_state_changed(true)
	_emit_summary("Arrastra el mouse por la tira dorada superior para rasgar el sobre (o pulsa Espacio / [Q] Fast-Rip)")


func set_tear_progress(progress: float, instant: bool = false) -> void:
	if current_state != State.PACK_READY and current_state != State.TEARING:
		return

	var prev_p: float = active_pack.tear_progress if active_pack != null else 0.0
	var clamped: float = clampf(maxf(prev_p, progress), 0.0, 1.0)
	current_state = State.TEARING

	if active_pack != null:
		active_pack.set_tear_progress(clamped)

	if clamped >= 0.98:
		complete_pack_tear(instant)


func complete_pack_tear(instant: bool = false) -> void:
	if current_state != State.PACK_READY and current_state != State.TEARING:
		return

	_is_dragging_tear = false
	_kill_all_tweens()

	if active_pack != null:
		var old_pack: BoosterPack3D = active_pack
		active_pack = null
		if instant or DisplayServer.get_name() == "headless":
			if old_pack.get_parent() != null:
				old_pack.get_parent().remove_child(old_pack)
			old_pack.free()
		else:
			old_pack.play_discard_animation(false)

	if _stack_cards.is_empty():
		current_reveal_index = 0
		_current_pull_ratio = 0.0
		_target_front_rot = Vector3.ZERO
		current_state = State.IDLE
		set_process(false)
		_emit_pack_state_changed(false)
		_emit_summary("Sobre vacío.")
		return

	_stack_root.rotation = INSPECT_EULER
	for i: int in range(_stack_cards.size()):
		var c: Card3D = _stack_cards[i]
		if is_instance_valid(c):
			c.visible = true
			c.position = Vector3(0.0, 0.0, -float(i) * CARD_STACK_Z_STEP)
			c.rotation = Vector3.ZERO

	if instant or DisplayServer.get_name() == "headless":
		_stack_root.position = INSPECT_POS
	else:
		# Inicia ligeramente detrás para evitar z-fighting mientras cae el envoltorio
		var stack_back: Vector3 = Basis.from_euler(INSPECT_EULER).z * 0.012
		_stack_root.position = INSPECT_POS - stack_back
		_stack_tween = create_tween()
		_stack_tween.set_trans(Tween.TRANS_CUBIC)
		_stack_tween.set_ease(Tween.EASE_OUT)
		_stack_tween.tween_property(_stack_root, "position", INSPECT_POS, 0.18)

	current_reveal_index = 0
	_current_pull_ratio = 0.0
	_target_front_rot = Vector3.ZERO
	current_state = State.REVEALING_STACK
	set_process(DisplayServer.get_name() != "headless")

	if not instant and DisplayServer.get_name() != "headless":
		_spawn_spark_burst(INSPECT_POS + Vector3(0.0, 0.05, 0.02), Color("#FEF08A"), 18)
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null:
			audio.play_pack_pop()
		var events: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
		if events != null:
			events.camera_shake_requested.emit(0.0045, 0.16)
		if not _stack_cards.is_empty():
			_celebrate_uncovered_front_card(_stack_cards[0], false)

	_emit_pack_state_changed(true)
	_emit_summary("Sobre abierto (1/%d) — Arrastra hacia abajo (Slow-Roll), clic / Espacio o [Q] Fast-Rip" % _stack_cards.size())


func set_slow_roll_pull(pull_ratio: float) -> void:
	if current_state != State.REVEALING_STACK:
		return
	if current_reveal_index < 0 or current_reveal_index >= _stack_cards.size():
		return

	_current_pull_ratio = clampf(pull_ratio, 0.0, 1.0)
	var front_card: Card3D = _stack_cards[current_reveal_index]
	if is_instance_valid(front_card):
		var base_z: float = -float(current_reveal_index) * CARD_STACK_Z_STEP
		front_card.position = Vector3(0.0, -_current_pull_ratio * MAX_SLOW_ROLL_PULL, base_z)


func reveal_next_card(instant: bool = false) -> Card3D:
	if current_state != State.REVEALING_STACK:
		return null
	if current_reveal_index < 0 or current_reveal_index >= _stack_cards.size():
		return null

	_kill_pull_return_tween()
	var card: Card3D = _stack_cards[current_reveal_index]
	var slot_idx: int = current_reveal_index
	current_reveal_index += 1
	_current_pull_ratio = 0.0
	_is_dragging_pull = false
	_target_front_rot = Vector3.ZERO

	var reveal_info: Dictionary = {}
	if is_instance_valid(card):
		card.rotation = Vector3.ZERO
		reveal_info = _build_card_reveal_info(card, slot_idx)
		_revealed_cards_info.append(reveal_info)
		_running_pack_value_usd = snappedf(_running_pack_value_usd + float(reveal_info.get("market_value_usd", 0.0)), 0.01)

		if _card_showcase != null:
			_card_showcase.accept_revealed_card(card, slot_idx, instant)

		var ev_rev: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
		if ev_rev != null:
			ev_rev.pack_card_revealed.emit(reveal_info, _build_pack_progress_payload())

	if current_reveal_index >= _stack_cards.size():
		var hit_text: String = _describe_hit_summary(card)
		var completed_summary: Dictionary = _build_completed_summary(not instant and DisplayServer.get_name() != "headless")
		_stack_cards.clear()
		current_state = State.IDLE
		set_process(false)
		_emit_pack_state_changed(false)
		var ev_done: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
		if ev_done != null:
			ev_done.pack_completed_summary.emit(completed_summary)
		_emit_summary("¡Sobre completado! %s | Valor: $%.2f | [P] otro sobre" % [hit_text, float(completed_summary.get("total_value_usd", 0.0))])
	else:
		var next_front: Card3D = _stack_cards[current_reveal_index]
		if not instant and DisplayServer.get_name() != "headless":
			var step_fwd: Vector3 = Basis.from_euler(INSPECT_EULER).z * (float(current_reveal_index) * CARD_STACK_Z_STEP)
			_kill_stack_tween()
			_stack_tween = create_tween()
			_stack_tween.set_trans(Tween.TRANS_CUBIC)
			_stack_tween.set_ease(Tween.EASE_OUT)
			_stack_tween.tween_property(_stack_root, "position", INSPECT_POS + step_fwd, 0.14)
			_celebrate_uncovered_front_card(next_front, false)
		_emit_pack_state_changed(true)
		_emit_summary("Carta %d/%d — Arrastra (Slow-Roll), clic / Espacio o [Q] Fast-Rip" % [
			current_reveal_index + 1,
			_stack_cards.size(),
		])

	return card


func _celebrate_uncovered_front_card(card: Card3D, instant: bool) -> void:
	if instant or DisplayServer.get_name() == "headless":
		return
	if card == null or not is_instance_valid(card) or card.card_def == null:
		return
	if not _is_big_hit(card.card_def):
		return
	var is_chase: bool = card.card_def.rarity == "illustration_rare" or card.card_def.rarity == "hyper_rare_gold"
	_spawn_spark_burst(INSPECT_POS, Color("#FBBF24"), 60 if is_chase else 26)
	var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
	if audio != null:
		if is_chase:
			audio.play_chase_reveal()
		else:
			audio.play_clip("gem_mint_chime", 1.1, -3.0)
	var events: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
	if events != null:
		events.camera_shake_requested.emit(0.012 if is_chase else 0.005, 0.45 if is_chase else 0.22)


func reveal_all_remaining_fast() -> int:
	if current_state == State.IDLE:
		return 0
	var is_hl: bool = DisplayServer.get_name() == "headless"
	if current_state == State.PACK_READY or current_state == State.TEARING:
		complete_pack_tear(true)
	var count: int = 0
	var safety: int = 0
	while current_state == State.REVEALING_STACK and safety < 16:
		safety += 1
		var c: Card3D = reveal_next_card(is_hl)
		if c == null:
			break
		count += 1
	return count


func set_auto_sleeve_hits(enabled: bool) -> void:
	auto_sleeve_hits_enabled = enabled
	if is_active():
		_emit_pack_state_changed(true)


func get_pack_progress_payload() -> Dictionary:
	return _build_pack_progress_payload()


func _build_card_reveal_info(card: Card3D, slot_idx: int) -> Dictionary:
	var inst: CardInstance = card.card_inst
	var cdef: CardDefinition = card.card_def
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	var val_usd: float = 0.0
	var proj_pca10: float = 0.0
	var copy_cnt: int = 1
	if inst != null and cdef != null:
		var pca_cfg: Dictionary = card_db.get_grading_config("PCA") if card_db != null else {}
		val_usd = GradingService.estimate_value_usd(inst, cdef, pca_cfg)
		proj_pca10 = snappedf(cdef.get_base_price(inst.finish) * 5.0, 0.01)
		if career != null:
			var q: Dictionary = career.quote_card(inst)
			if not q.is_empty():
				val_usd = float(q.get("market_usd", val_usd))
				var idx_q: float = float(q.get("index", 1.0))
				proj_pca10 = snappedf(cdef.get_base_price(inst.finish) * 5.0 * idx_q, 0.01)
			copy_cnt = maxi(1, career.count_variant_copies(inst.definition_id, inst.finish))
		if auto_sleeve_hits_enabled and val_usd >= 4.0 and inst.protection == "raw":
			card.set_protection_state("sleeved", DisplayServer.get_name() == "headless")

	var is_new: bool = (slot_idx >= 0 and slot_idx < _pack_new_dex_flags.size() and _pack_new_dex_flags[slot_idx])
	var is_gem: bool = false
	if inst != null and inst.condition != null:
		var cond: CardCondition = inst.condition
		is_gem = (
			cond.worst_centering_ratio() <= 0.55
			and cond.max_single_corner_wear() <= 0.040
			and cond.scratches.is_empty()
			and cond.is_authentic()
		)

	return {
		"uid": inst.instance_uid if inst != null else "",
		"definition_id": inst.definition_id if inst != null else "",
		"name": cdef.name if cdef != null else "Carta",
		"collector_number": cdef.collector_number if cdef != null else "",
		"set_id": inst.set_id if inst != null else _active_pack_set_id,
		"rarity": cdef.rarity if cdef != null else "common",
		"finish": inst.finish if inst != null else "standard",
		"protection": inst.protection if inst != null else "raw",
		"market_value_usd": snappedf(val_usd, 0.01),
		"projected_pca10_usd": proj_pca10,
		"is_new_dex": is_new,
		"copy_count": copy_cnt,
		"is_gem_candidate": is_gem,
		"slot_index": slot_idx,
	}


func _build_pack_progress_payload() -> Dictionary:
	return {
		"state": int(current_state),
		"set_id": _active_pack_set_id,
		"pack_cost_usd": _active_pack_cost_usd,
		"revealed_count": current_reveal_index,
		"total_count": maxi(5, _stack_cards.size()),
		"running_value_usd": _running_pack_value_usd,
		"streak": session_rip_streak,
		"auto_sleeve_hits": auto_sleeve_hits_enabled,
	}


func _build_completed_summary(is_interactive: bool) -> Dictionary:
	var new_cnt: int = 0
	for it: Dictionary in _revealed_cards_info:
		if bool(it.get("is_new_dex", false)):
			new_cnt += 1
	return {
		"interactive": is_interactive,
		"set_id": _active_pack_set_id,
		"pack_cost_usd": _active_pack_cost_usd,
		"total_value_usd": snappedf(_running_pack_value_usd, 0.01),
		"net_usd": snappedf(_running_pack_value_usd - _active_pack_cost_usd, 0.01),
		"new_dex_count": new_cnt,
		"streak": session_rip_streak,
		"cards": _revealed_cards_info.duplicate(true),
	}


func _emit_pack_state_changed(active: bool) -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.has_signal("pack_opening_state_changed"):
		events.emit_signal("pack_opening_state_changed", active, _build_pack_progress_payload() if active else {})


func finish_remaining_to_mat_instant() -> void:
	_is_dragging_tear = false
	_is_dragging_pull = false
	_target_front_rot = Vector3.ZERO
	_kill_all_tweens()
	set_process(false)

	if active_pack != null:
		var old_pack: BoosterPack3D = active_pack
		active_pack = null
		if old_pack.get_parent() != null:
			old_pack.get_parent().remove_child(old_pack)
		if DisplayServer.get_name() == "headless":
			old_pack.free()
		else:
			old_pack.queue_free()

	var is_hl: bool = DisplayServer.get_name() == "headless"
	if current_state != State.IDLE:
		for i: int in range(current_reveal_index, _stack_cards.size()):
			var card: Card3D = _stack_cards[i]
			if not is_instance_valid(card):
				continue
			if _card_showcase != null:
				card.rotation = Vector3.ZERO
				_card_showcase.accept_revealed_card(card, i, true)
			else:
				if card.get_parent() != null:
					card.get_parent().remove_child(card)
				if is_hl:
					card.free()
				else:
					card.queue_free()

	for leftover: Card3D in _stack_cards:
		if is_instance_valid(leftover) and _stack_root != null and leftover.get_parent() == _stack_root:
			_stack_root.remove_child(leftover)
			if is_hl:
				leftover.free()
			else:
				leftover.queue_free()

	_stack_cards.clear()
	current_reveal_index = 0
	_current_pull_ratio = 0.0
	current_state = State.IDLE
	_emit_pack_state_changed(false)


func cancel_active_drags() -> void:
	_is_dragging_tear = false
	if _is_dragging_pull:
		_is_dragging_pull = false
		if current_state == State.REVEALING_STACK and _current_pull_ratio > 0.0:
			_tween_slow_roll_return()


func handle_station_input(event: InputEvent, camera: Camera3D) -> bool:
	if current_state == State.IDLE:
		return false

	if current_state == State.PACK_READY or current_state == State.TEARING:
		return _handle_pack_tear_input(event, camera)

	if current_state == State.REVEALING_STACK:
		return _handle_stack_reveal_input(event, camera)

	return false


func _handle_pack_tear_input(event: InputEvent, camera: Camera3D) -> bool:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_snap_pack_if_spawning()
				if mb.double_click:
					complete_pack_tear()
					return true
				_is_dragging_tear = true
				_tear_drag_start_x = mb.position.x
				_tear_base_progress = active_pack.tear_progress if active_pack != null else 0.0
				_tear_drag_span_px = _compute_strip_span_px(camera)
			else:
				_is_dragging_tear = false
			return true

	if event is InputEventMouseMotion and _is_dragging_tear:
		var motion: InputEventMouseMotion = event
		var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
		if audio != null:
			audio.play_foil_tear_step(absf(motion.relative.x))
		var dx: float = absf(motion.position.x - _tear_drag_start_x)
		var next_p: float = _tear_base_progress + (dx / maxf(_tear_drag_span_px, 60.0))
		set_tear_progress(next_p)
		return true

	return false


func _handle_stack_reveal_input(event: InputEvent, camera: Camera3D) -> bool:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_kill_pull_return_tween()
				_is_dragging_pull = true
				_pull_drag_start_y = mb.position.y
				_pull_drag_moved = false
			else:
				if _is_dragging_pull:
					_is_dragging_pull = false
					if not _pull_drag_moved or _current_pull_ratio >= 0.45:
						reveal_next_card()
					else:
						_tween_slow_roll_return()
			return true

	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if _is_dragging_pull:
			var dy: float = maxf(0.0, motion.position.y - _pull_drag_start_y)
			if dy > 8.0:
				if not _pull_drag_moved:
					var audio: DeskAudioManager = get_node_or_null("/root/DeskAudio") as DeskAudioManager
					if audio != null:
						audio.play_card_slide(0.85)
				_pull_drag_moved = true
			set_slow_roll_pull(dy / 160.0)
			if dy >= 135.0:
				reveal_next_card()
			return true

		if camera != null:
			var vp_size: Vector2 = camera.get_viewport().get_visible_rect().size
			var rel_x: float = clampf((motion.position.x / maxf(vp_size.x, 1.0) - 0.5) * 2.0, -1.0, 1.0)
			var rel_y: float = clampf((motion.position.y / maxf(vp_size.y, 1.0) - 0.5) * 2.0, -1.0, 1.0)
			_target_front_rot = Vector3(-rel_y * deg_to_rad(8.0), rel_x * deg_to_rad(10.0), 0.0)
		return true

	return false


func _snap_pack_if_spawning() -> void:
	if _pack_tween != null and _pack_tween.is_valid():
		_pack_tween.kill()
		_pack_tween = null
		if active_pack != null and is_instance_valid(active_pack):
			active_pack.position = INSPECT_POS
			active_pack.rotation = INSPECT_EULER
			active_pack.scale = Vector3.ONE


func _tween_slow_roll_return() -> void:
	_kill_pull_return_tween()
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		set_slow_roll_pull(0.0)
		return
	var start_pull: float = _current_pull_ratio
	_pull_return_tween = create_tween()
	_pull_return_tween.set_trans(Tween.TRANS_CUBIC)
	_pull_return_tween.set_ease(Tween.EASE_OUT)
	_pull_return_tween.tween_method(set_slow_roll_pull, start_pull, 0.0, 0.14)


func _compute_strip_span_px(camera: Camera3D) -> float:
	if active_pack == null or camera == null:
		return 170.0
	var endpoints: Dictionary = active_pack.get_strip_world_endpoints()
	var left_v: Variant = endpoints.get("left", Vector3.ZERO)
	var right_v: Variant = endpoints.get("right", Vector3.ZERO)
	if left_v is Vector3 and right_v is Vector3:
		var p_left: Vector2 = camera.unproject_position(left_v)
		var p_right: Vector2 = camera.unproject_position(right_v)
		return clampf(absf(p_right.x - p_left.x) * 0.9, 90.0, 380.0)
	return 170.0


func _ensure_stack_root() -> void:
	if _stack_root != null and is_instance_valid(_stack_root):
		return
	_stack_root = Node3D.new()
	_stack_root.name = "StackRoot"
	add_child(_stack_root)


func _clear_stack_cards_only() -> void:
	var is_headless: bool = DisplayServer.get_name() == "headless"
	for c: Card3D in _stack_cards:
		if is_instance_valid(c):
			if c.get_parent() != null:
				c.get_parent().remove_child(c)
			if is_headless:
				c.free()
			else:
				c.queue_free()
	_stack_cards.clear()


func _kill_all_tweens() -> void:
	_kill_pack_tween()
	_kill_stack_tween()
	_kill_pull_return_tween()


func _kill_pack_tween() -> void:
	if _pack_tween != null and _pack_tween.is_valid():
		_pack_tween.kill()
	_pack_tween = null


func _kill_stack_tween() -> void:
	if _stack_tween != null and _stack_tween.is_valid():
		_stack_tween.kill()
	_stack_tween = null


func _kill_pull_return_tween() -> void:
	if _pull_return_tween != null and _pull_return_tween.is_valid():
		_pull_return_tween.kill()
	_pull_return_tween = null


func _is_big_hit(card_def: CardDefinition) -> bool:
	if card_def == null:
		return false
	return card_def.rarity == "double_rare_ex" or card_def.rarity == "illustration_rare" or card_def.rarity == "hyper_rare_gold"


func _load_set_cards(card_db: CardDatabaseManager, set_id: String) -> Array[CardDefinition]:
	var result: Array[CardDefinition] = []
	if card_db == null:
		return result
	var raw_cards: Variant = card_db.get_all_set_cards(set_id)
	if raw_cards is Array:
		var arr: Array = raw_cards
		for item: Variant in arr:
			if item is CardDefinition:
				result.append(item)
	return result


func _describe_hit_summary(card: Card3D) -> String:
	if card == null or card.card_def == null or card.card_inst == null:
		return "5 cartas reveladas"
	var tag: String = "HIT" if _is_big_hit(card.card_def) else "Rara"
	return "%s: %s (%s)" % [tag, card.card_def.name, card.card_inst.finish.to_upper().replace("_", " ")]


func _spawn_spark_burst(world_pos: Vector3, spark_color: Color, base_amount: int) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var scale_mult: float = 1.0
	var app_settings: AppSettingsManager = get_node_or_null("/root/AppSettings") as AppSettingsManager
	if app_settings != null and app_settings.has_method("get_particle_scale"):
		scale_mult = float(app_settings.get_particle_scale())

	var amount: int = maxi(4, int(round(float(base_amount) * scale_mult)))
	if _shared_spark_mesh == null:
		_shared_spark_mesh = BoxMesh.new()
		_shared_spark_mesh.size = Vector3.ONE
		_shared_spark_mat = StandardMaterial3D.new()
		_shared_spark_mat.albedo_color = Color("#FBBF24")
		_shared_spark_mat.emission_enabled = true
		_shared_spark_mat.emission = Color("#FDE047")
		_shared_spark_mat.emission_energy_multiplier = 2.6
		_shared_spark_mesh.material = _shared_spark_mat

	# Material por color (compartido entre ráfagas del mismo color): así una ráfaga nueva no repinta
	# las partículas que siguen vivas de otra ráfaga con distinto color.
	var mat_key: String = spark_color.to_html(false)
	var spark_mat_v: Variant = _spark_mats.get(mat_key, null)
	var spark_mat: StandardMaterial3D = spark_mat_v as StandardMaterial3D
	if spark_mat == null:
		spark_mat = StandardMaterial3D.new()
		spark_mat.albedo_color = spark_color
		spark_mat.emission_enabled = true
		spark_mat.emission = spark_color
		spark_mat.emission_energy_multiplier = 2.6
		_spark_mats[mat_key] = spark_mat

	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = amount
	particles.lifetime = 0.55
	particles.emitting = true
	particles.direction = Vector3(0.0, 1.0, 0.2)
	particles.spread = 85.0
	particles.initial_velocity_min = 0.25
	particles.initial_velocity_max = 0.65
	particles.gravity = Vector3(0.0, -1.2, 0.0)
	particles.scale_amount_min = 0.004
	particles.scale_amount_max = 0.009
	particles.mesh = _shared_spark_mesh
	particles.material_override = spark_mat

	add_child(particles)
	particles.global_position = world_pos

	var timer: SceneTreeTimer = tree.create_timer(0.85)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(particles):
			particles.queue_free()
	)


func _emit_summary(text: String) -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null:
		events.emit_signal("card_summary_changed", text)
