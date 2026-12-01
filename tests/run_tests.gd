extends SceneTree
## Suite de pruebas automatizadas headless para Card Show Vendor Sim.

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	await process_frame
	print("=== INICIANDO SUITE DE PRUEBAS HEADLESS ===")

	_test_database_and_json_schema()
	_test_psa_grading_and_determinism()
	_test_pack_generator_distribution()
	await _test_desk_room_and_hybrid_controller()
	await _test_procedural_card_3d_and_showcase()
	await _test_day3_shaders_and_hover_tilt()
	await _test_day4_pack_tearing_and_slow_roll()
	await _test_day5_inspection_rig_and_sleeving()
	await _test_day6_and_day7_slabs_shelf_and_audio()
	await _test_polish_fps_lighting_and_performance()
	await _test_four_grading_companies_and_3d_slabs()
	_test_real_world_company_grading_philosophies()

	CardMeshBuilder.clear_cached_mesh()
	SlabMeshBuilder.clear_caches()
	CardMaterialFactory.clear_cached_shaders()
	CardProtectionBuilder.clear_caches()
	CardRenderCache.clear_all()
	Card3D.clear_caches()
	BoosterPack3D.clear_caches()
	PackOpeningController.clear_caches()
	CardInspectionController.clear_caches()
	StudioPropsBuilder.clear_caches()
	print("=== RESUMEN: %d PASS, %d FAIL ===" % [_passed, _failed])
	if _failed > 0:
		quit(1)
	else:
		print("ALL TESTS PASSED")
		quit(0)


func _assert_true(condition: bool, label: String, detail: String = "") -> void:
	if condition:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		printerr("[FAIL] %s %s" % [label, ("— " + detail) if not detail.is_empty() else ""])


func _test_database_and_json_schema() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	_assert_true(card_db != null, "CardDatabase autoload presente")
	if card_db == null:
		return

	var grading_cfg: Dictionary = card_db.call("get_grading_config")
	_assert_true(str(grading_cfg.get("company_code", "")) == "PCA", "Configuracion por defecto PCA cargada")
	var co_order: Array = card_db.call("get_grading_company_order")
	_assert_true(
		co_order.size() == 4 and co_order.has("PCA") and co_order.has("VGS") and co_order.has("CGA") and co_order.has("LGA"),
		"CardDatabase carga las 4 certificadoras (PCA, VGS, CGA, LGA)"
	)

	var raw_cards: Variant = card_db.call("get_all_set_cards", "set_01_origins")
	_assert_true(raw_cards is Array, "Set 01 retorna arreglo tipado")
	var set_cards: Array = raw_cards as Array
	_assert_true(set_cards.size() == 10, "Set 01 contiene exactamente 10 cartas", "encontradas: %d" % set_cards.size())

	var seen_rarities: Dictionary = {}
	var all_valid: bool = true
	for item: Variant in set_cards:
		if not (item is CardDefinition):
			all_valid = false
			continue
		var cdef: CardDefinition = item
		seen_rarities[cdef.rarity] = true
		if cdef.element.is_empty() or cdef.hp <= 0 or cdef.attacks.is_empty() or cdef.retreat_cost < 0:
			all_valid = false
		for finish: String in cdef.supported_finishes:
			if cdef.get_base_price(finish) <= 0.0:
				all_valid = false

	_assert_true(all_valid, "Todas las cartas tienen stats extensibles y precios > 0")
	var expected_rarities: Array[String] = [
		"common",
		"uncommon",
		"holo_rare",
		"double_rare_ex",
		"illustration_rare",
		"hyper_rare_gold",
	]
	var has_all_rarities: bool = true
	for r: String in expected_rarities:
		if not seen_rarities.has(r):
			has_all_rarities = false
	_assert_true(has_all_rarities, "Jerarquia completa de rarezas modernas presente")


func _test_psa_grading_and_determinism() -> void:
	var card_db: Node = root.get_node("CardDatabase")
	var cfg: Dictionary = card_db.call("get_grading_config")
	var chase_def: CardDefinition = card_db.call("get_card_def", "gpr_010")
	_assert_true(chase_def != null, "Carta Chase gpr_010 encontrada en CardDatabase")
	if chase_def == null:
		return

	# 1. Carta perfecta -> GEM MT 10 y valor x5.0
	var perfect_cond: CardCondition = CardCondition.create_from_params(101, 0.50, 0.50, 0.0, 0.0, 0.0)
	var perfect_card: CardInstance = CardInstance.create_new("uid_perf", chase_def.id, "set_01_origins", "gold_etched", perfect_cond)
	var perfect_report: Dictionary = GradingService.apply_grade_to_card(perfect_card, cfg)
	_assert_true(perfect_card.psa_grade == 10, "Carta perfecta obtiene PSA 10", "obtuvo: %d" % perfect_card.psa_grade)
	_assert_true(perfect_card.grade_label == "GEM MT 10", "Etiqueta GEM MT 10 aplicada")
	var val_10: float = GradingService.estimate_value_usd(perfect_card, chase_def, cfg)
	var expected_val_10: float = snappedf(chase_def.get_base_price("gold_etched") * 5.0, 0.01)
	_assert_true(is_equal_approx(val_10, expected_val_10), "Valor PSA 10 multiplicado x5.0", "val=%.2f" % val_10)
	_assert_true(str(perfect_report.get("cert_number", "")).length() == 8, "Certificado CGS de 8 digitos generado")

	# 2. Carta impecable pero descentrada (64/36) -> techo <= 8
	var offcenter_cond: CardCondition = CardCondition.create_from_params(202, 0.64, 0.50, 0.0, 0.0, 0.0)
	var offcenter_report: Dictionary = GradingService.evaluate_condition(offcenter_cond, cfg)
	var offcenter_grade: int = int(offcenter_report.get("grade", 10))
	var offcenter_factor: String = str(offcenter_report.get("limiting_factor", ""))
	_assert_true(offcenter_grade <= 8, "Carta 64/36 bloqueada por Regla de Techo <= 8", "obtuvo: %d" % offcenter_grade)
	_assert_true(offcenter_factor.contains("Centrado"), "Factor limitante indica Centrado", offcenter_factor)

	# 3. Carta bien centrada (51/49) pero con rayon moderado (severity 0.45) -> < 10
	var scratches: Array[Dictionary] = [
		{"uv": Vector2(0.52, 0.44), "angle": 0.4, "length": 0.2, "severity": 0.45},
	]
	var scratched_cond: CardCondition = CardCondition.create_from_params(303, 0.51, 0.49, 0.0, 0.0, 0.0, scratches)
	var scratched_report: Dictionary = GradingService.evaluate_condition(scratched_cond, cfg)
	var scratched_grade: int = int(scratched_report.get("grade", 10))
	var scratched_factor: String = str(scratched_report.get("limiting_factor", ""))
	_assert_true(scratched_grade < 10, "Carta con rayon severo (0.45) bloqueada bajo 10", "obtuvo: %d" % scratched_grade)
	_assert_true(scratched_factor.contains("Rayón"), "Factor limitante indica Rayón", scratched_factor)

	# 4. Determinismo con la misma semilla
	var cond_a: CardCondition = CardCondition.create_pack_fresh(777888)
	var cond_b: CardCondition = CardCondition.create_pack_fresh(777888)
	var rep_a: Dictionary = GradingService.evaluate_condition(cond_a, cfg)
	var rep_b: Dictionary = GradingService.evaluate_condition(cond_b, cfg)
	_assert_true(
		rep_a == rep_b and cond_a.scratches == cond_b.scratches,
		"Determinismo exacto de defectos, sub-notas y cert_number por defect_seed"
	)


func _test_pack_generator_distribution() -> void:
	var card_db: Node = root.get_node("CardDatabase")
	var cfg: Dictionary = card_db.call("get_grading_config")
	var pack_cfg: Dictionary = card_db.call("get_set_pack_config", "set_01_origins")
	var raw_cards: Variant = card_db.call("get_all_set_cards", "set_01_origins")
	var set_cards: Array[CardDefinition] = []
	if raw_cards is Array:
		for item: Variant in (raw_cards as Array):
			if item is CardDefinition:
				set_cards.append(item)

	var total_cards: int = 0
	var reverse_slot_ok: bool = true
	var hit_rarities_seen: Dictionary = {}
	var grade_counts: Dictionary = {}

	for p_idx: int in range(50):
		var pack: Array[CardInstance] = PackGenerator.open_pack(set_cards, 5000 + p_idx, pack_cfg)
		if pack.size() != 5:
			_assert_true(false, "Sobre de 5 cartas", "sobre %d tuvo %d" % [p_idx, pack.size()])
			return
		total_cards += pack.size()

		if pack[3].finish != "reverse_holo":
			reverse_slot_ok = false

		var hit_def: CardDefinition = card_db.call("get_card_def", pack[4].definition_id)
		if hit_def != null:
			hit_rarities_seen[hit_def.rarity] = true

		for c: CardInstance in pack:
			var rep: Dictionary = GradingService.evaluate_condition(c.condition, cfg)
			var g: int = int(rep.get("grade", 0))
			grade_counts[g] = int(grade_counts.get(g, 0)) + 1

	_assert_true(total_cards == 250, "50 sobres generan 250 cartas totales")
	_assert_true(reverse_slot_ok, "Slot 4 de los 50 sobres es siempre reverse_holo")
	_assert_true(hit_rarities_seen.size() >= 3, "Slot 5 produce variedad real de hits", "rarezas vistas: %d" % hit_rarities_seen.size())

	var c10: int = int(grade_counts.get(10, 0))
	var c9: int = int(grade_counts.get(9, 0))
	var c8: int = int(grade_counts.get(8, 0))
	_assert_true(
		c10 > 0 and c9 > 0 and c8 > 0 and c10 < total_cards,
		"Distribucion realista de sobres entre PSA 10/9/8",
		"10s=%d, 9s=%d, 8s=%d" % [c10, c9, c8]
	)


func _test_desk_room_and_hybrid_controller() -> void:
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	_assert_true(packed != null, "Escena desk_room.tscn cargada")
	if packed == null:
		return

	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var lamp: DeskLamp = room.get_node_or_null("DeskStation/DeskLamp") as DeskLamp
	var hud: DeskHUD = room.get_node_or_null("DeskHUD") as DeskHUD

	_assert_true(player != null and lamp != null and hud != null, "Nodos Player, DeskLamp y DeskHUD presentes")
	if player == null or lamp == null:
		root.remove_child(room)
		room.free()
		return

	_assert_true(
		player.current_mode == HybridPlayerController.Mode.FREE_ROAM,
		"HybridPlayerController inicia en FREE_ROAM"
	)

	player.enter_desk_station()
	await process_frame
	_assert_true(
		player.current_mode == HybridPlayerController.Mode.DESK_STATION,
		"enter_desk_station() cambia a DESK_STATION"
	)

	player.set_station_view(HybridPlayerController.StationView.MAT_CLOSEUP)
	_assert_true(
		player.current_view == HybridPlayerController.StationView.MAT_CLOSEUP,
		"Cambio de sub-vista a MAT_CLOSEUP"
	)

	player.set_station_view(HybridPlayerController.StationView.TROPHY_SHELF)
	_assert_true(
		player.current_view == HybridPlayerController.StationView.TROPHY_SHELF,
		"Cambio de sub-vista a TROPHY_SHELF"
	)

	var e0: float = lamp.get_current_energy()
	lamp.interact()
	var e1: float = lamp.get_current_energy()
	lamp.interact()
	var e2: float = lamp.get_current_energy()
	lamp.interact()
	var e3: float = lamp.get_current_energy()
	_assert_true(
		is_equal_approx(e0, 2.6) and is_equal_approx(e1, 5.2) and is_equal_approx(e2, 0.0) and is_equal_approx(e3, 2.6),
		"DeskLamp cicla energia correctamente (2.6 -> 5.2 -> 0.0 -> 2.6)",
		"%.1f -> %.1f -> %.1f -> %.1f" % [e0, e1, e2, e3]
	)

	player.exit_desk_station()
	await process_frame
	_assert_true(
		player.current_mode == HybridPlayerController.Mode.FREE_ROAM,
		"exit_desk_station() regresa a FREE_ROAM"
	)

	root.remove_child(room)
	room.free()
	await process_frame


func _test_procedural_card_3d_and_showcase() -> void:
	# 1. Malla 3D compartida: 3 superficies (frente, reverso, canto) y dimensiones exactas
	var mesh: ArrayMesh = CardMeshBuilder.get_shared_card_mesh()
	_assert_true(mesh != null, "CardMeshBuilder genera ArrayMesh valido")
	if mesh != null:
		_assert_true(mesh.get_surface_count() == 3, "Malla de carta tiene exactamente 3 superficies", "tuvo: %d" % mesh.get_surface_count())
		var aabb: AABB = mesh.get_aabb()
		_assert_true(
			absf(aabb.size.x - CardMeshBuilder.CARD_WIDTH) < 0.001 and absf(aabb.size.y - CardMeshBuilder.CARD_HEIGHT) < 0.001,
			"AABB de malla coincide con 0.080 x 0.112",
			"size=(%.4f, %.4f)" % [aabb.size.x, aabb.size.y]
		)

	# 2. Métricas físicas de centrado (espejado frente/reverso)
	var card_db: Node = root.get_node("CardDatabase")
	var sample_def: CardDefinition = card_db.call("get_card_def", "gpr_005") as CardDefinition
	_assert_true(sample_def != null, "Definicion gpr_005 cargada para pruebas de centrado")
	if sample_def == null:
		return

	var cond_even: CardCondition = CardCondition.create_from_params(11, 0.50, 0.50, 0.0, 0.0, 0.0)
	var metrics_even: Dictionary = CardLayoutMetrics.compute(sample_def, cond_even)
	_assert_true(
		is_equal_approx(float(metrics_even["front_left"]), float(metrics_even["front_right"])),
		"Centrado 50/50 produce margenes frontales iguales"
	)

	var cond_skew: CardCondition = CardCondition.create_from_params(12, 0.65, 0.50, 0.0, 0.0, 0.0)
	var metrics_skew: Dictionary = CardLayoutMetrics.compute(sample_def, cond_skew)
	var fl: float = float(metrics_skew["front_left"])
	var fr: float = float(metrics_skew["front_right"])
	var bl: float = float(metrics_skew["back_left"])
	var br: float = float(metrics_skew["back_right"])
	_assert_true(
		fl > fr and bl < br and is_equal_approx(fl, br),
		"Centrado 65/35 desplaza frente y espeja reverso correctamente"
	)

	# 3. Mascara multicapa refleja el desplazamiento de pixeles en el borde azul (B)
	var mask_img: Image = CardMaskGenerator.create_mask_image(sample_def, cond_skew, 2)
	var px_left: Color = mask_img.get_pixel(12, 180)
	var px_right: Color = mask_img.get_pixel(246, 180)
	_assert_true(
		px_left.b > 0.5 and px_right.b < 0.5,
		"Mascara 256x357 refleja borde desplazado en carta 65/35",
		"left.b=%.2f right.b=%.2f" % [px_left.b, px_right.b]
	)

	# 4. Showcase 3D en desk_room.tscn, volteo y reparto de sobre nuevo
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
	_assert_true(showcase != null, "Nodo DeskStation/CardShowcase presente en escena")
	if showcase != null:
		var cards: Array[Card3D] = showcase.get_spawned_cards()
		_assert_true(cards.size() == 5, "DeskCardShowcase instancia 5 cartas iniciales", "tuvo: %d" % cards.size())
		if cards.size() == 5:
			var first_card: Card3D = cards[0]
			_assert_true(first_card.is_face_up == true, "Carta inicial boca arriba")
			first_card.flip_card(true)
			_assert_true(
				first_card.is_face_up == false and first_card.global_transform.basis.z.y < -0.95,
				"flip_card(true) voltea el reverso hacia arriba (+Y)",
				"basis.z.y=%.3f" % first_card.global_transform.basis.z.y
			)

		showcase.deal_random_pack_sample(12345)
		var dealt_cards: Array[Card3D] = showcase.get_spawned_cards()
		_assert_true(dealt_cards.size() == 5, "deal_random_pack_sample(12345) reparte 5 cartas nuevas validas")

	root.remove_child(room)
	room.free()
	await process_frame


func _test_day3_shaders_and_hover_tilt() -> void:
	# 1. Shaders espaciales y tabla finish_to_mode
	var sh_front: Shader = load("res://shaders/card_front.gdshader") as Shader
	var sh_back: Shader = load("res://shaders/card_back.gdshader") as Shader
	_assert_true(sh_front != null and sh_back != null, "Shaders card_front.gdshader y card_back.gdshader cargados")

	_assert_true(
		CardMaterialFactory.finish_to_mode("standard") == 0
		and CardMaterialFactory.finish_to_mode("reverse_holo") == 1
		and CardMaterialFactory.finish_to_mode("holo_foil") == 2
		and CardMaterialFactory.finish_to_mode("full_art_holo") == 3
		and CardMaterialFactory.finish_to_mode("gold_etched") == 4,
		"CardMaterialFactory.finish_to_mode mapea los 5 acabados (0..4)"
	)

	# 2. Instanciar desk_room.tscn y verificar uniforms de ShaderMaterial y Hover-Tilt
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
	_assert_true(showcase != null, "CardShowcase disponible para pruebas Dia 3")
	if showcase != null:
		var cards: Array[Card3D] = showcase.get_spawned_cards()
		_assert_true(cards.size() == 5, "5 cartas presentes para inspeccion de shaders")
		if cards.size() == 5:
			var ex_card: Card3D = cards[2] # Ignivex EX holo_foil con 2 rayones
			var gold_card: Card3D = cards[4] # Aetherion Prime gold_etched limpia
			var ex_mat: ShaderMaterial = ex_card.get_front_material()
			var gold_mat: ShaderMaterial = gold_card.get_front_material()
			var neb_back: ShaderMaterial = cards[1].get_back_material()

			_assert_true(ex_mat != null and gold_mat != null and neb_back != null, "Cartas usan ShaderMaterial frente y reverso")
			if ex_mat != null and gold_mat != null and neb_back != null:
				var ex_mode: int = int(ex_mat.get_shader_parameter("finish_mode"))
				var ex_scratches: int = int(ex_mat.get_shader_parameter("scratch_count"))
				var raw_sevs: Variant = ex_mat.get_shader_parameter("scratch_severities")
				var sevs: Vector4 = raw_sevs if raw_sevs is Vector4 else Vector4.ZERO
				_assert_true(
					ex_mode == 2 and ex_scratches == 2 and sevs.x > 0.5,
					"Ignivex EX conecta finish_mode=2, scratch_count=2 y severidad > 0.5",
					"mode=%d count=%d sev.x=%.2f" % [ex_mode, ex_scratches, sevs.x]
				)

				var gold_mode: int = int(gold_mat.get_shader_parameter("finish_mode"))
				var gold_scratches: int = int(gold_mat.get_shader_parameter("scratch_count"))
				_assert_true(
					gold_mode == 4 and gold_scratches == 0,
					"Aetherion Prime conecta finish_mode=4 y 0 rayones"
				)

				var neb_edge: float = float(neb_back.get_shader_parameter("edge_wear"))
				_assert_true(neb_edge > 0.15, "Reverso de Nebulynx recibe desgaste de borde > 0.15")

			# 3. Hover-Tilt eleva e inclina la carta, y clear_hover_tilt la restaura plana
			ex_card.set_hover_tilt(Vector2(0.8, -0.6), true)
			_assert_true(
				ex_card.position.y > DeskCardShowcase.TABLE_Y + 0.01 and absf(ex_card.global_transform.basis.z.x) > 0.05 and ex_card.global_transform.basis.z.y < 0.995,
				"set_hover_tilt eleva e inclina la carta bajo la lampara",
				"y=%.4f z=(%.3f, %.3f, %.3f)" % [ex_card.position.y, ex_card.global_transform.basis.z.x, ex_card.global_transform.basis.z.y, ex_card.global_transform.basis.z.z]
			)

			ex_card.clear_hover_tilt(true)
			_assert_true(
				is_equal_approx(ex_card.position.y, DeskCardShowcase.TABLE_Y) and ex_card.global_transform.basis.z.y > 0.999,
				"clear_hover_tilt restaura la carta plana sobre el tapete"
			)

	root.remove_child(room)
	room.free()
	await process_frame


func _test_day4_pack_tearing_and_slow_roll() -> void:
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var pack_rig: PackOpeningController = room.get_node_or_null("DeskStation/PackOpeningRig") as PackOpeningController
	var dispenser: PackDispenser = room.get_node_or_null("DeskStation/PackDispenserProp") as PackDispenser
	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase

	_assert_true(
		player != null and pack_rig != null and dispenser != null and showcase != null,
		"Nodos Day 4 (PackOpeningRig y PackDispenser) presentes en escena"
	)
	if player == null or pack_rig == null or showcase == null:
		root.remove_child(room)
		room.free()
		return

	_assert_true(pack_rig.current_state == PackOpeningController.State.IDLE, "PackOpeningRig inicia en estado IDLE")

	player.enter_desk_station(true)
	player.start_booster_pack(424242, true)
	_assert_true(
		pack_rig.current_state == PackOpeningController.State.PACK_READY and pack_rig.active_pack != null,
		"start_booster_pack instancia BoosterPack3D y entra a PACK_READY"
	)
	_assert_true(
		showcase.get_spawned_cards().size() == 0,
		"Tapete se despeja mientras se abre el sobre"
	)

	# Rasgado parcial al 50%: primeros segmentos levantados, ultimo cerrado
	pack_rig.set_tear_progress(0.5, true)
	_assert_true(pack_rig.current_state == PackOpeningController.State.TEARING, "set_tear_progress(0.5) cambia estado a TEARING")
	var seg0: Node3D = pack_rig.active_pack.get_strip_segment(0)
	var seg7: Node3D = pack_rig.active_pack.get_strip_segment(7)
	_assert_true(
		seg0 != null and seg7 != null and seg0.position.y > 0.005 and is_zero_approx(seg7.position.y),
		"Tira superior articulada se rasga progresivamente (seg0 arriba, seg7 cerrado)",
		"seg0.y=%.4f seg7.y=%.4f" % [seg0.position.y if seg0 != null else -1.0, seg7.position.y if seg7 != null else -1.0]
	)

	# Completar rasgado al 100%
	pack_rig.set_tear_progress(1.0, true)
	_assert_true(
		pack_rig.current_state == PackOpeningController.State.REVEALING_STACK and pack_rig.active_pack == null and pack_rig.current_reveal_index == 0,
		"set_tear_progress(1.0) descarta sobre y abre stack de 5 cartas en REVEALING_STACK"
	)

	# Slow-Roll de carta frontal
	var front_card: Card3D = pack_rig.get_current_front_card()
	var stack_cards: Array[Card3D] = pack_rig.get_stack_cards()
	_assert_true(front_card != null and stack_cards.size() == 5, "Stack contiene 5 Card3D listas para revelar")
	pack_rig.set_slow_roll_pull(0.6)
	if front_card != null and stack_cards.size() >= 2:
		var delta_dist: float = front_card.position.distance_to(stack_cards[1].position)
		_assert_true(
			front_card.position.y < -0.05 and delta_dist > 0.05,
			"set_slow_roll_pull(0.6) desliza la carta frontal > 0.05m revelando la siguiente",
			"pos.y=%.4f dist=%.4f" % [front_card.position.y, delta_dist]
		)

	# Revelar las 5 cartas una a una hacia el tapete
	for _i: int in range(5):
		pack_rig.reveal_next_card(true)

	var mat_cards: Array[Card3D] = showcase.get_spawned_cards()
	var all_on_mat: bool = mat_cards.size() == 5
	for c: Card3D in mat_cards:
		if not is_equal_approx(c.position.y, DeskCardShowcase.TABLE_Y) or not c.is_face_up:
			all_on_mat = false
	_assert_true(
		pack_rig.current_state == PackOpeningController.State.IDLE and all_on_mat,
		"5 revelaciones regresan a IDLE con las 5 cartas boca arriba sobre el tapete"
	)

	root.remove_child(room)
	room.free()
	await process_frame


func _test_day5_inspection_rig_and_sleeving() -> void:
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var inspect_rig: CardInspectionController = room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
	var mat_anchor: Marker3D = room.get_node_or_null("DeskStation/MatCloseupAnchor") as Marker3D
	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase

	_assert_true(
		player != null and inspect_rig != null and mat_anchor != null and showcase != null,
		"Nodos Day 5 (CardInspectionRig) presentes en escena"
	)
	if player == null or inspect_rig == null or mat_anchor == null or showcase == null:
		root.remove_child(room)
		room.free()
		return

	var cards: Array[Card3D] = showcase.get_spawned_cards()
	_assert_true(cards.size() >= 3, "Cartas disponibles para inspeccion 360")
	var card: Card3D = cards[2] # Ignivex EX

	player.enter_desk_station(true)
	player.inspect_card_in_hand(card, true)
	_assert_true(
		inspect_rig.is_active() and inspect_rig.inspected_card == card,
		"begin_inspection toma la carta en mano"
	)

	# Rotacion 360 y volteo 180
	var basis_before: Basis = card.global_transform.basis
	inspect_rig.rotate_card(PI * 0.5, 0.35)
	_assert_true(
		not card.global_transform.basis.is_equal_approx(basis_before),
		"rotate_card gira la carta libremente en mano"
	)
	inspect_rig.flip_180(true)
	_assert_true(
		cos(inspect_rig.yaw_angle) < -0.95,
		"flip_180 gira la carta al reverso",
		"yaw=%.2f" % inspect_rig.yaw_angle
	)

	# Zoom macro y foco en esquinas
	var dist_default: float = card.global_position.distance_to(mat_anchor.global_position)
	inspect_rig.set_zoom_ratio(1.0)
	var dist_macro: float = card.global_position.distance_to(mat_anchor.global_position)
	_assert_true(
		dist_default > 0.22 and dist_macro < 0.125 and dist_macro < dist_default,
		"set_zoom_ratio(1.0) acerca la carta a distancia macro (~0.108m)",
		"default=%.3f macro=%.3f" % [dist_default, dist_macro]
	)
	inspect_rig.cycle_corner_focus()
	_assert_true(
		inspect_rig.pan_offset.length() > 0.02,
		"cycle_corner_focus desplaza el paneo hacia una esquina"
	)

	# Guia de centrado y enfundado 3D (Penny Sleeve + Toploader)
	inspect_rig.toggle_centering_guide()
	_assert_true(inspect_rig.centering_guide_enabled == true, "Guia de centrado se activa")

	var sleeve_node: Node3D = card.get_node_or_null("PennySleeve") as Node3D
	var toploader_node: Node3D = card.get_node_or_null("Toploader") as Node3D
	_assert_true(
		card.card_inst.protection == "raw" and sleeve_node != null and toploader_node != null and not sleeve_node.visible and not toploader_node.visible,
		"Carta inicia raw con fundas 3D ocultas"
	)

	inspect_rig.toggle_sleeve(true)
	_assert_true(
		card.card_inst.protection == "sleeved" and sleeve_node.visible and not toploader_node.visible,
		"toggle_sleeve coloca PennySleeve visible"
	)

	inspect_rig.toggle_toploader(true)
	_assert_true(
		card.card_inst.protection == "toploader" and sleeve_node.visible and toploader_node.visible,
		"toggle_toploader activa doble proteccion (PennySleeve + Toploader)"
	)

	# Regreso al tapete conservando Toploader
	inspect_rig.end_inspection(true)
	_assert_true(
		not inspect_rig.is_active() and card.get_parent() == showcase and is_equal_approx(card.position.y, DeskCardShowcase.TABLE_Y),
		"end_inspection devuelve la carta a su ranura sobre el tapete"
	)
	_assert_true(
		card.card_inst.protection == "toploader" and toploader_node.visible,
		"Carta conserva su Toploader puesto al volver al tapete"
	)

	root.remove_child(room)
	room.free()
	await process_frame


func _test_day6_and_day7_slabs_shelf_and_audio() -> void:
	# 1. Sintesis de Audio Foley PCM 16-bit (Dia 7)
	var chime: AudioStreamWAV = DeskAudioManager.synthesize_clip("gem_mint_chime", 0.12, 660.0)
	_assert_true(
		chime != null and chime.format == AudioStreamWAV.FORMAT_16_BITS and chime.data.size() > 2000,
		"DeskAudioManager.synthesize_clip genera WAV PCM 16-bit valido",
		"bytes=%d" % (chime.data.size() if chime != null else 0)
	)

	# 2. Instanciar escena y verificar Gradeo Express CGS + Slab 3D + Repisa (Dia 6)
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var inspect_rig: CardInspectionController = room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
	var shelf_rig: TrophyShelfController = room.get_node_or_null("DeskStation/TrophyShelfRig") as TrophyShelfController
	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase

	_assert_true(
		player != null and inspect_rig != null and shelf_rig != null and showcase != null,
		"Nodos Day 6 (TrophyShelfRig y Grading) presentes en escena"
	)
	if player == null or inspect_rig == null or shelf_rig == null or showcase == null:
		root.remove_child(room)
		room.free()
		return

	var cards: Array[Card3D] = showcase.get_spawned_cards()
	_assert_true(cards.size() == 5, "5 cartas iniciales listas para gradear")
	var ex_card: Card3D = cards[2]   # Ignivex EX con 2 rayones
	var gold_card: Card3D = cards[4] # Aetherion Prime 50/50 impecable

	player.enter_desk_station(true)

	# Gradear carta impecable -> GEM MT 10 y CgsSlab visible
	player.inspect_card_in_hand(gold_card, true)
	var rep_10: Dictionary = inspect_rig.grade_inspected_card(true)
	var slab_node: Node3D = gold_card.get_node_or_null("CgsSlab") as Node3D
	_assert_true(
		gold_card.card_inst.is_graded and gold_card.card_inst.protection == "slabbed" and gold_card.card_inst.psa_grade == 10,
		"Aetherion Prime impecable obtiene GEM MT 10 y proteccion slabbed"
	)
	_assert_true(
		slab_node != null and slab_node.visible and float(rep_10.get("estimated_value_usd", 0.0)) > float(rep_10.get("raw_value_usd", 0.0)) * 4.0,
		"Slab 3D CgsSlab visible con multiplicador de valor GEM MT 10"
	)

	# Exhibir el Slab en la Repisa de Trofeos y verificar contabilidad de cartas
	inspect_rig.toggle_shelf_placement(true)
	_assert_true(
		not inspect_rig.is_active() and shelf_rig.get_displayed_cards().size() == 1 and shelf_rig.has_card(gold_card) and showcase.get_spawned_cards().size() == 4,
		"toggle_shelf_placement mueve el Slab del tapete a la repisa (1 exhibida, 4 en tapete)"
	)

	# Tomar de vuelta desde la repisa y bajarlo al tapete
	player.inspect_card_in_hand(gold_card, true)
	inspect_rig.toggle_shelf_placement(true)
	_assert_true(
		shelf_rig.get_displayed_cards().size() == 0 and showcase.get_spawned_cards().size() == 5,
		"toggle_shelf_placement desde repisa regresa el Slab al tapete (0 exhibidas, 5 en tapete)"
	)

	# Gradear carta con rayones -> bloqueada < 10 con factor limitante Rayon
	player.inspect_card_in_hand(ex_card, true)
	var rep_ex: Dictionary = inspect_rig.grade_inspected_card(true)
	_assert_true(
		int(rep_ex.get("grade", 10)) < 10 and str(rep_ex.get("limiting_factor", "")).contains("Rayón"),
		"Ignivex EX con 2 rayones recibe nota < 10 indicando factor Rayón",
		"grade=%d factor=%s" % [int(rep_ex.get("grade", 0)), str(rep_ex.get("limiting_factor", ""))]
	)
	inspect_rig.end_inspection(true)

	root.remove_child(room)
	room.free()
	await process_frame


func _test_polish_fps_lighting_and_performance() -> void:
	# 1. Sin logo de Godot: boot splash desactivado e icono propio SVG configurado
	var show_splash: bool = bool(ProjectSettings.get_setting("application/boot_splash/show_image", true))
	var icon_path: String = str(ProjectSettings.get_setting("application/config/icon", ""))
	_assert_true(
		not show_splash and icon_path == "res://assets/branding/app_icon.svg" and FileAccess.file_exists(icon_path),
		"Logo de Godot desactivado e icono propio Aetherkin SVG presente",
		"show_splash=%s icon=%s" % [str(show_splash), icon_path]
	)

	# 2. TransformAnimator mantiene basis ortonormal sin aplastar mallas en giros de 90 y 175 grados
	var tf_a: Transform3D = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	var tf_b90: Transform3D = Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), Vector3(1.0, 2.0, -1.0))
	var tf_mid90: Transform3D = TransformAnimator.interpolate_transform(tf_a, tf_b90, 0.5)
	var tf_b175: Transform3D = Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(175.0), 0.0)), Vector3(-1.0, 0.5, 0.2))
	var tf_mid175: Transform3D = TransformAnimator.interpolate_transform(tf_a, tf_b175, 0.5)
	_assert_true(
		absf(tf_mid90.basis.determinant() - 1.0) < 0.001 and absf(tf_mid175.basis.determinant() - 1.0) < 0.001,
		"TransformAnimator preserva ortonormalidad (det=1.0) en giros de 90° y 175°",
		"det90=%.4f det175=%.4f" % [tf_mid90.basis.determinant(), tf_mid175.basis.determinant()]
	)

	# 3. FpsMotionRig: aceleracion suave, sprint > walk > crouch, altura al agacharse y eventos de paso
	var rig: FpsMotionRig = FpsMotionRig.new()
	var step_seen: bool = false
	var walk_speed_v: float = 0.0
	for _i: int in range(30):
		var out_w: Dictionary = rig.step_motion(0.033, Vector2(0.0, -1.0), 0.0, false, false, true, true)
		var raw_vw: Variant = out_w.get("velocity_xz", Vector2.ZERO)
		walk_speed_v = (raw_vw as Vector2).length() if raw_vw is Vector2 else 0.0
		if bool(out_w.get("step_triggered", false)):
			step_seen = true
	var sprint_speed_v: float = 0.0
	for _i: int in range(30):
		var out_s: Dictionary = rig.step_motion(0.033, Vector2(0.0, -1.0), 0.0, true, false, true, true)
		var raw_vs: Variant = out_s.get("velocity_xz", Vector2.ZERO)
		sprint_speed_v = (raw_vs as Vector2).length() if raw_vs is Vector2 else 0.0
	var crouch_speed_v: float = 0.0
	var crouch_eye: float = FpsMotionRig.STAND_EYE_Y
	for _i: int in range(35):
		var out_c: Dictionary = rig.step_motion(0.033, Vector2(0.0, -1.0), 0.0, false, true, true, true)
		var raw_vc: Variant = out_c.get("velocity_xz", Vector2.ZERO)
		crouch_speed_v = (raw_vc as Vector2).length() if raw_vc is Vector2 else 0.0
		crouch_eye = float(out_c.get("eye_height", FpsMotionRig.STAND_EYE_Y))
	_assert_true(
		sprint_speed_v > walk_speed_v + 1.0 and walk_speed_v > crouch_speed_v + 0.8 and crouch_eye < 1.15 and step_seen,
		"FpsMotionRig maneja caminar/correr/agacharse con cadencia de pasos",
		"sprint=%.2f walk=%.2f crouch=%.2f eye=%.2f step=%s" % [sprint_speed_v, walk_speed_v, crouch_speed_v, crouch_eye, str(step_seen)]
	)

	# 4. Audio de pasos sintetizado PCM 16-bit
	var step_wav: AudioStreamWAV = DeskAudioManager.synthesize_clip("footstep_wood", 0.075, 135.0)
	_assert_true(
		step_wav != null and step_wav.data.size() > 1000,
		"DeskAudioManager sintetiza clip de pasos en madera"
	)

	# 5. AppSettings presets multi-PC + cámara/movimiento FPS en desk_room.tscn + CardRenderCache
	var app_settings: AppSettingsManager = root.get_node_or_null("AppSettings") as AppSettingsManager
	_assert_true(app_settings != null, "Autoload AppSettings presente")

	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var station: DeskStationController = room.get_node_or_null("DeskStation") as DeskStationController
	var world_env: WorldEnvironment = room.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var studio_decor: StudioPropsBuilder = room.get_node_or_null("RoomGeometry/StudioDecor") as StudioPropsBuilder
	_assert_true(
		player != null and station != null and world_env != null and studio_decor != null and studio_decor.get_child_count() >= 6,
		"Arquitectura modular (DeskStationController + StudioDecor) cargada en escena"
	)

	if app_settings != null and world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		app_settings.set_quality_preset(AppSettingsManager.QualityPreset.LOW, false)
		app_settings.apply_graphics_to_scene(root, env)
		var low_ok: bool = (root.msaa_3d == Viewport.MSAA_DISABLED and not env.ssao_enabled and not env.glow_enabled and root.scaling_3d_scale < 0.9)
		app_settings.set_quality_preset(AppSettingsManager.QualityPreset.MEDIUM, false)
		app_settings.apply_graphics_to_scene(root, env)
		var med_ok: bool = (root.msaa_3d == Viewport.MSAA_2X and env.ssao_enabled and env.glow_enabled and is_zero_approx(env.glow_bloom) and env.glow_hdr_threshold >= 1.3)
		app_settings.set_quality_preset(AppSettingsManager.QualityPreset.HIGH, false)
		app_settings.apply_graphics_to_scene(root, env)
		var high_ok: bool = (root.msaa_3d == Viewport.MSAA_4X and env.ssao_enabled and is_zero_approx(env.glow_bloom))
		app_settings.set_quality_preset(AppSettingsManager.QualityPreset.MEDIUM, false)
		app_settings.apply_graphics_to_scene(root, env)
		_assert_true(
			low_ok and med_ok and high_ok,
			"AppSettings aplica presets LOW/MEDIUM/HIGH y mantiene glow_bloom=0.0",
			"low=%s med=%s high=%s" % [str(low_ok), str(med_ok), str(high_ok)]
		)

	if player != null:
		var yaw_before: float = player.rotation.y
		player.apply_look_delta(Vector2(180.0, -500.0))
		var pitch_up: float = player.get_pitch_rad()
		player.apply_look_delta(Vector2(0.0, 2000.0))
		var pitch_down: float = player.get_pitch_rad()
		_assert_true(
			absf(player.rotation.y - yaw_before) > 0.25 and pitch_up > deg_to_rad(50.0) and pitch_down < deg_to_rad(-80.0),
			"HybridPlayerController gira libremente en yaw y soporta cabeceo humano ±85°",
			"dyaw=%.2f up=%.1f° down=%.1f°" % [absf(player.rotation.y - yaw_before), rad_to_deg(pitch_up), rad_to_deg(pitch_down)]
		)

		var pos_before: Vector3 = player.global_position
		Input.action_press("move_forward")
		for _f: int in range(8):
			await physics_frame
		Input.action_release("move_forward")
		_assert_true(
			player.global_position.distance_to(pos_before) > 0.15,
			"Movimiento WASD en primera persona desplaza al jugador fisicamente",
			"dist=%.3f" % player.global_position.distance_to(pos_before)
		)

	var cache_stats: Dictionary = CardRenderCache.get_stats()
	_assert_true(
		int(cache_stats.get("fronts", 0)) >= 5 and int(cache_stats.get("backs", 0)) >= 1,
		"CardRenderCache almacena texturas reutilizables de frentes y reversos",
		"fronts=%d backs=%d" % [int(cache_stats.get("fronts", 0)), int(cache_stats.get("backs", 0))]
	)

	root.remove_child(room)
	room.free()
	await process_frame


func _test_four_grading_companies_and_3d_slabs() -> void:
	var card_db: Node = root.get_node("CardDatabase")
	var chase_def: CardDefinition = card_db.call("get_card_def", "gpr_010") as CardDefinition
	var cfg_pca: Dictionary = card_db.call("get_grading_config", "PCA")
	var cfg_vgs: Dictionary = card_db.call("get_grading_config", "VGS")
	var cfg_cga: Dictionary = card_db.call("get_grading_config", "CGA")
	var cfg_lga: Dictionary = card_db.call("get_grading_config", "LGA")
	var base_price: float = chase_def.get_base_price("gold_etched")

	# 1. VGS Black Label 10 (10/10/10/10) -> x12.0 vs carta 54/46 que saca PCA 10 (x5.0) pero VGS 9.5 (x3.2)
	var quad_cond: CardCondition = CardCondition.create_from_params(9001, 0.50, 0.50, 0.0, 0.0, 0.0)
	var vgs_quad: CardInstance = CardInstance.create_new("u_vgs_bl", chase_def.id, "set_01_origins", "gold_etched", quad_cond)
	GradingService.apply_grade_to_card(vgs_quad, cfg_vgs)
	var vgs_bl_val: float = GradingService.estimate_value_usd(vgs_quad, chase_def, cfg_vgs)
	_assert_true(
		vgs_quad.grading_company == "VGS" and vgs_quad.is_black_label and vgs_quad.psa_grade == 10 and is_equal_approx(vgs_bl_val, snappedf(base_price * 12.0, 0.01)),
		"VGS otorga OBSIDIAN BLACK LABEL 10 (x12.0) a carta cuádruple perfecta",
		"label=%s val=%.2f" % [vgs_quad.grade_label, vgs_bl_val]
	)

	var borderline_cond: CardCondition = CardCondition.create_from_params(9002, 0.54, 0.50, 0.0, 0.0, 0.0)
	var pca_border: CardInstance = CardInstance.create_new("u_pca_b", chase_def.id, "set_01_origins", "gold_etched", borderline_cond)
	var vgs_border: CardInstance = CardInstance.create_new("u_vgs_b", chase_def.id, "set_01_origins", "gold_etched", borderline_cond)
	GradingService.apply_grade_to_card(pca_border, cfg_pca)
	GradingService.apply_grade_to_card(vgs_border, cfg_vgs)
	var val_pca_b: float = GradingService.estimate_value_usd(pca_border, chase_def, cfg_pca)
	var val_vgs_b: float = GradingService.estimate_value_usd(vgs_border, chase_def, cfg_vgs)
	_assert_true(
		pca_border.psa_grade == 10 and is_equal_approx(vgs_border.grade_score, 9.5) and val_vgs_b < val_pca_b,
		"Carta 54/46 logra PCA 10 (x5.0) pero en VGS cae a 9.5 (x3.2, menor valor que PCA 10)",
		"pca=%d ($%.2f) vgs=%.1f ($%.2f)" % [pca_border.psa_grade, val_pca_b, vgs_border.grade_score, val_vgs_b]
	)

	# 2. CGA Misprint / Error: corte desplazado 73/27 castigado en PCA (<=6) pero certificado como ERROR valioso en CGA (>2.5x)
	var miscut_cond: CardCondition = CardCondition.create_from_params(9003, 0.73, 0.50, 0.01, 0.01, 0.01)
	var pca_miscut: CardInstance = CardInstance.create_new("u_pca_m", chase_def.id, "set_01_origins", "gold_etched", miscut_cond)
	var cga_miscut: CardInstance = CardInstance.create_new("u_cga_m", chase_def.id, "set_01_origins", "gold_etched", miscut_cond)
	GradingService.apply_grade_to_card(pca_miscut, cfg_pca)
	GradingService.apply_grade_to_card(cga_miscut, cfg_cga)
	var val_cga_err: float = GradingService.estimate_value_usd(cga_miscut, chase_def, cfg_cga)
	_assert_true(
		pca_miscut.psa_grade <= 6 and cga_miscut.is_error_certified and cga_miscut.misprint_tag == "FACTORY MISCUT" and val_cga_err > base_price * 2.5,
		"CGA certifica Factory Miscut (73/27) como ERROR valioso (>2.5x) donde PCA castiga <=6",
		"pca=%d cga_err=%s tag=%s val=%.2f" % [pca_miscut.psa_grade, str(cga_miscut.is_error_certified), cga_miscut.misprint_tag, val_cga_err]
	)

	# 3. LGA Escala 1000 pts + Reporte Forense de Rayones
	var lga_perf: CardInstance = CardInstance.create_new("u_lga_p", chase_def.id, "set_01_origins", "gold_etched", quad_cond)
	var lga_perf_rep: Dictionary = GradingService.apply_grade_to_card(lga_perf, cfg_lga)
	var lga_scratches: Array[Dictionary] = [
		{"uv": Vector2(0.45, 0.35), "angle": 0.3, "length": 0.20, "severity": 0.45},
	]
	var lga_scratched_cond: CardCondition = CardCondition.create_from_params(9004, 0.51, 0.49, 0.0, 0.0, 0.0, lga_scratches)
	var lga_scr_rep: Dictionary = GradingService.evaluate_condition(lga_scratched_cond, cfg_lga)
	var raw_forensic: Variant = lga_scr_rep.get("forensic_findings", [])
	var has_scratch_map: bool = false
	if raw_forensic is Array:
		for f_line: Variant in (raw_forensic as Array):
			if str(f_line).contains("Rayón"):
				has_scratch_map = true
	_assert_true(
		lga_perf.score_1000 == 1000 and int(lga_perf_rep.get("grade", 0)) == 10 and int(lga_scr_rep.get("score_1000", 1000)) < 950 and has_scratch_map,
		"LGA evalúa escala forense 1000 pts y mapea coordenadas de micro-rayones",
		"perf=%d scr=%d map=%s" % [lga_perf.score_1000, int(lga_scr_rep.get("score_1000", 0)), str(has_scratch_map)]
	)

	# 4. Verificación 3D en escena: exhibir PCA, VGS Black Label y LGA láser juntos en la repisa sin cruzar materiales
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var inspect_rig: CardInspectionController = room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
	var shelf_rig: TrophyShelfController = room.get_node_or_null("DeskStation/TrophyShelfRig") as TrophyShelfController
	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase

	player.enter_desk_station(true)
	var cards: Array[Card3D] = showcase.get_spawned_cards()
	var c_pca: Card3D = cards[0]
	var c_vgs: Card3D = cards[4]
	var c_lga: Card3D = cards[3]

	player.inspect_card_in_hand(c_pca, true)
	inspect_rig.grade_inspected_card(true, "PCA")
	inspect_rig.toggle_shelf_placement(true)

	player.inspect_card_in_hand(c_vgs, true)
	inspect_rig.grade_inspected_card(true, "VGS")
	inspect_rig.toggle_shelf_placement(true)

	player.inspect_card_in_hand(c_lga, true)
	inspect_rig.grade_inspected_card(true, "LGA")
	inspect_rig.toggle_shelf_placement(true)

	var pca_shell: MeshInstance3D = c_pca.get_node_or_null("CgsSlab/AcrylicShell") as MeshInstance3D
	var vgs_shell: MeshInstance3D = c_vgs.get_node_or_null("CgsSlab/AcrylicShell") as MeshInstance3D
	var lga_shell: MeshInstance3D = c_lga.get_node_or_null("CgsSlab/AcrylicShell") as MeshInstance3D

	var pca_notches: MeshInstance3D = c_pca.get_node_or_null("CgsSlab/PcaCornerNotches") as MeshInstance3D
	var vgs_notches: MeshInstance3D = c_vgs.get_node_or_null("CgsSlab/PcaCornerNotches") as MeshInstance3D
	var pca_vgs_sleeve: MeshInstance3D = c_pca.get_node_or_null("CgsSlab/VgsInnerSleeve") as MeshInstance3D
	var vgs_inner_sleeve: MeshInstance3D = c_vgs.get_node_or_null("CgsSlab/VgsInnerSleeve") as MeshInstance3D

	var pca_backing: MeshInstance3D = c_pca.get_node_or_null("CgsSlab/LabelPlate/LabelBacking") as MeshInstance3D
	var vgs_backing: MeshInstance3D = c_vgs.get_node_or_null("CgsSlab/LabelPlate/LabelBacking") as MeshInstance3D
	var lga_backing: MeshInstance3D = c_lga.get_node_or_null("CgsSlab/LabelPlate/LabelBacking") as MeshInstance3D

	var pca_front: MeshInstance3D = c_pca.get_node_or_null("CgsSlab/LabelPlate/LabelFront") as MeshInstance3D
	var pca_back: MeshInstance3D = c_pca.get_node_or_null("CgsSlab/LabelPlate/LabelBack") as MeshInstance3D
	var lga_front: MeshInstance3D = c_lga.get_node_or_null("CgsSlab/LabelPlate/LabelFront") as MeshInstance3D
	var lga_back: MeshInstance3D = c_lga.get_node_or_null("CgsSlab/LabelPlate/LabelBack") as MeshInstance3D

	var pca_shell_mat: ShaderMaterial = pca_shell.get_surface_override_material(0) as ShaderMaterial if pca_shell != null else null
	var pca_front_mat: ShaderMaterial = pca_front.get_surface_override_material(0) as ShaderMaterial if pca_front != null else null
	var pca_back_mat: ShaderMaterial = pca_back.get_surface_override_material(0) as ShaderMaterial if pca_back != null else null
	var lga_front_mat: ShaderMaterial = lga_front.get_surface_override_material(0) as ShaderMaterial if lga_front != null else null
	var lga_back_mat: ShaderMaterial = lga_back.get_surface_override_material(0) as ShaderMaterial if lga_back != null else null

	var pca_depth: float = pca_shell.mesh.get_aabb().size.z if (pca_shell != null and pca_shell.mesh != null) else 0.0
	var vgs_depth: float = vgs_shell.mesh.get_aabb().size.z if (vgs_shell != null and vgs_shell.mesh != null) else 0.0
	var lga_mode_front: int = int(lga_front_mat.get_shader_parameter("label_mode")) if lga_front_mat != null else -1
	var lga_mode_back: int = int(lga_back_mat.get_shader_parameter("label_mode")) if lga_back_mat != null else -1
	var pca_front_tex: Variant = pca_front_mat.get_shader_parameter("albedo_tex") if pca_front_mat != null else null
	var pca_back_tex: Variant = pca_back_mat.get_shader_parameter("albedo_tex") if pca_back_mat != null else null
	var slab_cache_stats: Dictionary = CardRenderCache.get_stats()

	_assert_true(
		shelf_rig.get_displayed_cards().size() == 3
		and pca_shell_mat != null and pca_shell_mat.shader != null and pca_shell_mat.shader.resource_path.ends_with("slab_acrylic.gdshader")
		and vgs_depth > pca_depth * 1.4
		and lga_shell != null and lga_shell.mesh != null
		and pca_notches != null and pca_notches.visible and vgs_notches != null and not vgs_notches.visible
		and vgs_inner_sleeve != null and vgs_inner_sleeve.visible and pca_vgs_sleeve != null and not pca_vgs_sleeve.visible,
		"Geometría 3D diferenciada por empresa: VGS gruesa + inner sleeve, PCA delgada + muescas y shader acrílico PBR",
		"pca_d=%.4f vgs_d=%.4f" % [pca_depth, vgs_depth]
	)

	_assert_true(
		SlabLabelRenderer.TEX_W == 1280 and SlabLabelRenderer.TEX_H == 384
		and pca_backing != null and pca_backing.visible
		and vgs_backing != null and vgs_backing.visible
		and lga_backing != null and not lga_backing.visible
		and pca_front_mat != null and pca_back_mat != null
		and pca_front_mat.shader != null and pca_front_mat.shader.resource_path.ends_with("slab_label.gdshader")
		and pca_front_tex is Texture2D and pca_back_tex is Texture2D
		and lga_mode_front == 3 and lga_mode_back == 3
		and int(slab_cache_stats.get("slabs", 0)) >= 3,
		"Etiquetas 1280x384 frente/reverso con shader foil/láser y caché LRU independientes por slab",
		"lga_f=%d lga_b=%d slabs_cached=%d" % [lga_mode_front, lga_mode_back, int(slab_cache_stats.get("slabs", 0))]
	)

	root.remove_child(room)
	room.free()
	await process_frame


func _test_real_world_company_grading_philosophies() -> void:
	var card_db: Node = root.get_node("CardDatabase")
	var cfg_pca: Dictionary = card_db.call("get_grading_config", "PCA")
	var cfg_vgs: Dictionary = card_db.call("get_grading_config", "VGS")
	var cfg_cga: Dictionary = card_db.call("get_grading_config", "CGA")
	var cfg_lga: Dictionary = card_db.call("get_grading_config", "LGA")

	# 1. Reverso descentrado (51/49 frente, 70/30 atrás): PCA da GEM MT 10 (≤75/25 atrás), CGA da GEM MINT 10 (no Pristine), VGS cae a 9.0 (sub-nota centrado 8.5)
	var back_skew_cond: CardCondition = CardCondition.create_from_params(9101, 0.51, 0.50, 0.0, 0.0, 0.0, [], "", 0.70, 0.50)
	var r_pca_1: Dictionary = GradingService.evaluate_condition(back_skew_cond, cfg_pca)
	var r_cga_1: Dictionary = GradingService.evaluate_condition(back_skew_cond, cfg_cga)
	var r_vgs_1: Dictionary = GradingService.evaluate_condition(back_skew_cond, cfg_vgs)
	var raw_vgs1_subs: Variant = r_vgs_1.get("subgrades", {})
	var vgs1_subs: Dictionary = raw_vgs1_subs if raw_vgs1_subs is Dictionary else {}
	_assert_true(
		int(r_pca_1.get("grade", 0)) == 10
		and int(r_cga_1.get("grade", 0)) == 10 and not bool(r_cga_1.get("is_pristine", true))
		and is_equal_approx(float(vgs1_subs.get("centering", 10.0)), 8.5)
		and is_equal_approx(float(r_vgs_1.get("grade_score", 10.0)), 9.0),
		"Reverso 70/30 con frente 51/49: PCA 10 y CGA Gem Mint 10 (no Pristine), pero VGS cae a 9.0 (CTR 8.5)",
		"pca=%d cga=%s(prist=%s) vgs=%.1f(ctr=%.1f)" % [
			int(r_pca_1.get("grade", 0)),
			str(r_cga_1.get("label", "")),
			str(r_cga_1.get("is_pristine", false)),
			float(r_vgs_1.get("grade_score", 0.0)),
			float(vgs1_subs.get("centering", 0.0)),
		]
	)

	# 2. Micro-punto de fábrica en esquina (50/50 frente y reverso, corner_wear=0.045): PCA castiga a 9 entero, CGA tolera ≥9.5
	var corner_dot_cond: CardCondition = CardCondition.create_from_params(9102, 0.50, 0.50, 0.045, 0.0, 0.0)
	var r_pca_2: Dictionary = GradingService.evaluate_condition(corner_dot_cond, cfg_pca)
	var r_cga_2: Dictionary = GradingService.evaluate_condition(corner_dot_cond, cfg_cga)
	_assert_true(
		int(r_pca_2.get("grade", 10)) == 9 and float(r_cga_2.get("grade_score", 0.0)) >= 9.5,
		"Micro-blanqueamiento de esquina (0.045): PCA baja a 9 entero, CGA mantiene ≥9.5",
		"pca=%d cga=%.1f" % [int(r_pca_2.get("grade", 0)), float(r_cga_2.get("grade_score", 0.0))]
	)

	# 3. Frontera 56/44 impecable: PCA da 9 entero (sin 9.5) y LGA da Mint 9 (sin 9.5, <950), mientras VGS y CGA otorgan 9.5
	var front_56_cond: CardCondition = CardCondition.create_from_params(9103, 0.56, 0.50, 0.0, 0.0, 0.0, [], "", 0.50, 0.50)
	var r_pca_3: Dictionary = GradingService.evaluate_condition(front_56_cond, cfg_pca)
	var r_lga_3: Dictionary = GradingService.evaluate_condition(front_56_cond, cfg_lga)
	var r_vgs_3: Dictionary = GradingService.evaluate_condition(front_56_cond, cfg_vgs)
	var r_cga_3: Dictionary = GradingService.evaluate_condition(front_56_cond, cfg_cga)
	var lga_3_pts: int = int(r_lga_3.get("score_1000", 0))
	_assert_true(
		int(r_pca_3.get("grade", 0)) == 9
		and is_equal_approx(float(r_lga_3.get("grade_score", 0.0)), 9.0) and lga_3_pts >= 890 and lga_3_pts <= 949
		and is_equal_approx(float(r_vgs_3.get("grade_score", 0.0)), 9.5)
		and is_equal_approx(float(r_cga_3.get("grade_score", 0.0)), 9.5),
		"Frente 56/44 impecable: PCA=9 y LGA=9 (890..949, sin 9.5), mientras VGS=9.5 y CGA=9.5",
		"pca=%d lga=%.1f(%d) vgs=%.1f cga=%.1f" % [
			int(r_pca_3.get("grade", 0)),
			float(r_lga_3.get("grade_score", 0.0)),
			lga_3_pts,
			float(r_vgs_3.get("grade_score", 0.0)),
			float(r_cga_3.get("grade_score", 0.0)),
		]
	)

	# 4. Regla Beckett (VGS) de Sub-nota mínima +0.5 vs Ancla Doble (dos sub-notas empatadas en 8.5 fijan 8.5)
	var single_85_cond: CardCondition = CardCondition.create_from_params(9104, 0.59, 0.50, 0.0, 0.0, 0.0, [], "", 0.50, 0.50)
	var double_85_cond: CardCondition = CardCondition.create_from_params(9104, 0.59, 0.50, 0.12, 0.0, 0.0, [], "", 0.50, 0.50)
	var r_vgs_s85: Dictionary = GradingService.evaluate_condition(single_85_cond, cfg_vgs)
	var r_vgs_d85: Dictionary = GradingService.evaluate_condition(double_85_cond, cfg_vgs)
	_assert_true(
		is_equal_approx(float(r_vgs_s85.get("grade_score", 0.0)), 9.0)
		and is_equal_approx(float(r_vgs_d85.get("grade_score", 0.0)), 8.5),
		"Escalera VGS: única sub-nota 8.5 sube a 9.0 (+0.5), pero doble 8.5 ancla la nota final en 8.5",
		"single=%.1f double=%.1f" % [float(r_vgs_s85.get("grade_score", 0.0)), float(r_vgs_d85.get("grade_score", 0.0))]
	)

	# 5. Error Holo Shift en carta limpia: CGA certifica ERROR 10, mientras PCA y VGS penalizan (<=8.5) sin error bonus
	var holo_shift_cond: CardCondition = CardCondition.create_from_params(9105, 0.51, 0.50, 0.0, 0.0, 0.0, [], "holo_shift")
	var r_cga_5: Dictionary = GradingService.evaluate_condition(holo_shift_cond, cfg_cga)
	var r_pca_5: Dictionary = GradingService.evaluate_condition(holo_shift_cond, cfg_pca)
	var r_vgs_5: Dictionary = GradingService.evaluate_condition(holo_shift_cond, cfg_vgs)
	_assert_true(
		bool(r_cga_5.get("is_error_certified", false))
		and str(r_cga_5.get("misprint_tag", "")) == "HOLO SHIFT"
		and int(r_cga_5.get("grade", 0)) == 10
		and not bool(r_pca_5.get("is_error_certified", true)) and int(r_pca_5.get("grade", 10)) <= 8
		and not bool(r_vgs_5.get("is_error_certified", true)) and float(r_vgs_5.get("grade_score", 10.0)) <= 8.5,
		"Holo Shift: CGA certifica ERROR 10, mientras PCA (≤8) y VGS (≤8.5) lo penalizan como defecto",
		"cga=%s pca=%d vgs=%.1f" % [str(r_cga_5.get("label", "")), int(r_pca_5.get("grade", 0)), float(r_vgs_5.get("grade_score", 0.0))]
	)
