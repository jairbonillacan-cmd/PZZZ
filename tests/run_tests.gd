extends SceneTree
## Suite de pruebas automatizadas headless para Card Show Vendor Sim.

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	# La suite JAMÁS toca las partidas del jugador (RULES.md 4.3): las tres ranuras se redirigen a una carpeta de
	# prueba y SaveService rechaza cualquier escritura o borrado sobre career_save*.json real.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://_test_slots/"))
	SaveService.set_slots_dir_override("user://_test_slots/")
	SaveService.protect_player_saves = true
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
	await _test_polished_pov_and_camera_mechanics()
	await _test_phase1_inventory_binder_and_save_persistence()
	await _test_phase2_economy_shop_supplies_and_transit_wear()
	await _test_phase3_batch_grading_day_cycle_and_unboxing()
	await _test_phase4_buyer_market_liquidity_and_raw_hunting()
	await _test_phase5_convention_booth_haggling_and_trades()
	await _test_full_career_14_day_simulation_and_invariants()
	await _test_comprehensive_polish_milestones_loupe_and_ux()
	await _test_block1_counterfeits_uv_and_authenticity_rejection()
	await _test_block2_crack_and_resubmit_cross_grade()
	_test_block3_multi_set_expansions_and_cosmos_holo()
	_test_block4_vip_bounties_and_night_auctions()
	await _test_block5_studio_upgrades_cleaning_and_neighbor_booths()
	await _test_block6_main_menu_three_slots_and_ci()
	_test_pack_fresh_vs_used_profiles()
	await _test_tcg_shop_and_rip_it_gameplay_ux()
	await _test_coleqtr_price_app_and_dealer_conventions()
	_test_guided_first_day_tutorial_milestones()
	_test_ui_scale_setting_clamps_and_persists()
	_test_save_migration_v1_to_v2_grandfathers_price_scans()
	_test_per_set_dex_milestones()
	await _test_audit_fixes_and_regressions()
	await _test_3d_lifecycle_and_ui_state_regressions()
	await _test_3d_convention_forum_walk_actors_and_inspection()
	await _test_gameplay_ux_3d_polish_and_audit_wave2()
	await _test_audit_wave3_forum_colliders_protections_and_ui_regressions()
	_test_audit_wave4_economy_shaders_audio_and_saves()
	await _test_audit_wave5_gpu_art_slabs_and_hud_polish()
	await _test_audit_wave6_localization_modals_and_regressions()

	CardMeshBuilder.clear_cached_mesh()
	SlabMeshBuilder.clear_caches()
	CardMaterialFactory.clear_cached_shaders()
	CardProtectionBuilder.clear_caches()
	CardRenderCache.clear_all()
	Card3D.clear_caches()
	BoosterPack3D.clear_caches()
	PackDispenser.clear_caches()
	PackOpeningController.clear_caches()
	CardInspectionController.clear_caches()
	StudioPropsBuilder.clear_caches()
	ConventionBoothBuilder.clear_caches()
	ConventionForumActors.clear_caches()
	StudioThemeBuilder.clear_caches()
	UiPalette.clear_caches()
	HudStyle.clear_caches()
	ColeqtrApp.clear_caches()
	# Limpieza de la carpeta de ranuras de prueba (las partidas reales del jugador nunca se tocan).
	for slot_i: int in range(1, SaveService.MAX_SLOTS + 1):
		SaveService.delete_save(SaveService.get_slot_path(slot_i))
	SaveService.set_slots_dir_override("")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://_test_slots/"))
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
	_assert_true(set_cards.size() == 20, "Set 01 contiene exactamente 20 cartas (18 base + 2 raras secretas)", "encontradas: %d" % set_cards.size())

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
		"Logo de Godot desactivado e icono propio Dekimon SVG presente",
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


func _test_polished_pov_and_camera_mechanics() -> void:
	# 1. FpsMotionRig: sprint direccional (hacia adelante > hacia atrás)
	var rig_fwd: FpsMotionRig = FpsMotionRig.new()
	var rig_back: FpsMotionRig = FpsMotionRig.new()
	var fwd_spd: float = 0.0
	var back_spd: float = 0.0
	for _i: int in range(30):
		var out_f: Dictionary = rig_fwd.step_motion(0.033, Vector2(0.0, -1.0), 0.0, true, false, true, true, 1.0, 0.0)
		var out_b: Dictionary = rig_back.step_motion(0.033, Vector2(0.0, 1.0), 0.0, true, false, true, true, -1.0, 0.0)
		var vf: Variant = out_f.get("velocity_xz", Vector2.ZERO)
		var vb: Variant = out_b.get("velocity_xz", Vector2.ZERO)
		fwd_spd = (vf as Vector2).length() if vf is Vector2 else 0.0
		back_spd = (vb as Vector2).length() if vb is Vector2 else 0.0
	_assert_true(
		fwd_spd > 4.55 and back_spd < FpsMotionRig.WALK_SPEED,
		"FpsMotionRig aplica sprint direccional (adelante %.2f > atrás %.2f)" % [fwd_spd, back_spd],
		"fwd=%.2f back=%.2f" % [fwd_spd, back_spd]
	)

	# 2. FpsMotionRig: tracción de cambio de dirección (counter-strafe) más rápida que arranque desde reposo
	var rig_rest: FpsMotionRig = FpsMotionRig.new()
	var out_rest: Dictionary = rig_rest.step_motion(0.033, Vector2(1.0, 0.0), 1.0, false, false, true, true, 0.0, 0.0)
	var v_rest: Vector2 = out_rest.get("velocity_xz", Vector2.ZERO) as Vector2
	var rest_ratio: float = v_rest.x / FpsMotionRig.WALK_SPEED

	var rig_rev: FpsMotionRig = FpsMotionRig.new()
	rig_rev.horizontal_velocity = Vector2(FpsMotionRig.WALK_SPEED, 0.0)
	var out_rev: Dictionary = rig_rev.step_motion(0.033, Vector2(-1.0, 0.0), -1.0, false, false, true, true, 0.0, 0.0)
	var v_rev: Vector2 = out_rev.get("velocity_xz", Vector2.ZERO) as Vector2
	var rev_ratio: float = absf(v_rev.x - FpsMotionRig.WALK_SPEED) / (2.0 * FpsMotionRig.WALK_SPEED)
	_assert_true(
		rev_ratio > rest_ratio + 0.10,
		"FpsMotionRig aplica mayor tracción en cambio de dirección (counter-strafe)",
		"rest_ratio=%.3f rev_ratio=%.3f" % [rest_ratio, rev_ratio]
	)

	# 3. FpsMotionRig: bloqueo contra pared detiene pasos fantasma + alternancia de pies izq/der y ángulos acotados
	var rig_wall: FpsMotionRig = FpsMotionRig.new()
	var wall_steps: int = 0
	for _i: int in range(40):
		var out_w: Dictionary = rig_wall.step_motion(0.033, Vector2(0.0, -1.0), 0.0, true, false, true, true, 1.0, 0.0)
		if bool(out_w.get("step_triggered", false)):
			wall_steps += 1
		rig_wall.sync_post_slide_velocity(Vector2.ZERO)
	_assert_true(
		wall_steps == 0 and rig_wall.horizontal_velocity.length() < 0.05,
		"sync_post_slide_velocity(ZERO) elimina pasos fantasma e inercia contra paredes",
		"wall_steps=%d vel=%.3f" % [wall_steps, rig_wall.horizontal_velocity.length()]
	)

	var rig_gait: FpsMotionRig = FpsMotionRig.new()
	var saw_foot_0: bool = false
	var saw_foot_1: bool = false
	var rot_bounded: bool = true
	for _i: int in range(60):
		var out_g: Dictionary = rig_gait.step_motion(0.033, Vector2(0.0, -1.0), 0.0, false, false, true, true, 1.0, 0.0)
		if bool(out_g.get("step_triggered", false)):
			var ft: int = int(out_g.get("step_foot", -1))
			if ft == 0:
				saw_foot_0 = true
			elif ft == 1:
				saw_foot_1 = true
		var hrot_v: Variant = out_g.get("head_rot_offset", Vector3.ZERO)
		var hrot: Vector3 = hrot_v if hrot_v is Vector3 else Vector3.ZERO
		if not hrot.is_finite() or hrot.length() > 0.12:
			rot_bounded = false
	var cloth_wav: AudioStreamWAV = DeskAudioManager.synthesize_clip("crouch_cloth", 0.085, 220.0)
	_assert_true(
		saw_foot_0 and saw_foot_1 and rot_bounded and cloth_wav != null and cloth_wav.data.size() > 1000,
		"Zancada bípeda alterna pie izq/der, mantiene rotación acotada y sintetiza foley de agachado"
	)

	# 4. HybridPlayerController: Focus Zoom, cápsula dinámica por instancia, entrada contextual e invertir Y
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room_a: Node3D = packed.instantiate() as Node3D
	var room_b: Node3D = packed.instantiate() as Node3D
	root.add_child(room_a)
	root.add_child(room_b)
	await process_frame
	await physics_frame

	var player_a: HybridPlayerController = room_a.get_node_or_null("Player") as HybridPlayerController
	var player_b: HybridPlayerController = room_b.get_node_or_null("Player") as HybridPlayerController
	var cam_a: Camera3D = room_a.get_node_or_null("Player/HeadPivot/Camera3D") as Camera3D
	var app_settings: AppSettingsManager = root.get_node_or_null("AppSettings") as AppSettingsManager

	if player_a != null and player_b != null and cam_a != null:
		var base_fov: float = cam_a.fov
		player_a.set_focus_zoom(true)
		for _f: int in range(18):
			await physics_frame
			await process_frame
		var zoomed_fov: float = cam_a.fov
		player_a.set_focus_zoom(false)
		for _f: int in range(22):
			await physics_frame
			await process_frame
		var restored_fov: float = cam_a.fov
		_assert_true(
			zoomed_fov < base_fov - 8.0 and restored_fov > zoomed_fov + 6.0,
			"Focus Zoom POV reduce FOV suavemente y lo restaura al soltar",
			"base=%.1f zoom=%.1f restored=%.1f" % [base_fov, zoomed_fov, restored_fov]
		)

		player_a.set_crouch_toggled(true)
		for _f: int in range(24):
			await physics_frame
		var crouched_h_a: float = player_a.get_capsule_height()
		var standing_h_b: float = player_b.get_capsule_height()
		_assert_true(
			crouched_h_a < 1.35 and standing_h_b > 1.70,
			"Agacharse reduce cápsula física sin mutar otras instancias de escena",
			"h_a=%.2f h_b=%.2f" % [crouched_h_a, standing_h_b]
		)

		player_a.enter_desk_station(true, HybridPlayerController.StationView.MAT_CLOSEUP)
		var entered_mat: bool = (
			player_a.current_mode == HybridPlayerController.Mode.DESK_STATION
			and player_a.current_view == HybridPlayerController.StationView.MAT_CLOSEUP
		)
		player_a.exit_desk_station(true)
		player_a.enter_desk_station(true)
		var entered_default: bool = (
			player_a.current_mode == HybridPlayerController.Mode.DESK_STATION
			and player_a.current_view == HybridPlayerController.StationView.OVERVIEW
		)
		player_a.exit_desk_station(true)
		_assert_true(
			entered_mat and entered_default,
			"Entrada contextual a estación soporta MAT_CLOSEUP directo y OVERVIEW por defecto"
		)

		if app_settings != null:
			app_settings.set_invert_y_axis(false, false)
			var p0: float = player_a.get_pitch_rad()
			player_a.apply_look_delta(Vector2(0.0, 120.0))
			var p_normal: float = player_a.get_pitch_rad()
			app_settings.set_invert_y_axis(true, false)
			var p1: float = player_a.get_pitch_rad()
			player_a.apply_look_delta(Vector2(0.0, 120.0))
			var p_inverted: float = player_a.get_pitch_rad()
			app_settings.set_invert_y_axis(false, false)
			app_settings.set_camera_smoothing_enabled(true, false)
			_assert_true(
				p_normal < p0 and p_inverted > p1,
				"AppSettings.invert_y_axis invierte correctamente el cabeceo vertical",
				"normal=%.3f->%.3f inv=%.3f->%.3f" % [p0, p_normal, p1, p_inverted]
			)

	root.remove_child(room_a)
	room_a.free()
	root.remove_child(room_b)
	room_b.free()
	await process_frame


func _test_phase1_inventory_binder_and_save_persistence() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	_assert_true(card_db != null and career != null, "Autoload CareerData presente junto a CardDatabase")
	if card_db == null or career == null:
		return

	var career_cfg: Dictionary = card_db.call("get_career_config")
	_assert_true(
		int(career_cfg.get("save_schema_version", 0)) == 2 and is_equal_approx(float(career_cfg.get("starting_cash_usd", 0.0)), 180.0),
		"career_config.json cargado con esquema v1 y saldo inicial $180.00"
	)

	# 1. PlayerProfile: Set Dex, caja/gastos y serialización round-trip
	var raw_set: Variant = card_db.call("get_all_set_cards", "set_01_origins")
	var set_cards: Array[CardDefinition] = []
	if raw_set is Array:
		var arr_s: Array = raw_set
		for item: Variant in arr_s:
			if item is CardDefinition:
				set_cards.append(item)

	var prof: PlayerProfile = PlayerProfile.create_default(career_cfg)
	var disc1: bool = prof.record_card_discovered("gpr_001", "standard")
	var disc1_dup: bool = prof.record_card_discovered("gpr_001", "standard")
	var disc2: bool = prof.record_card_discovered("gpr_001", "reverse_holo")
	var disc3: bool = prof.record_card_discovered("gpr_010", "gold_etched")
	var spent_ok: bool = prof.try_spend_cash(30.0, "pack_purchase", "Test pack")
	var spent_fail: bool = prof.try_spend_cash(9999.0, "too_much", "Fail")
	var dex: Dictionary = prof.get_set_dex_progress(set_cards)
	var prof_rt: PlayerProfile = PlayerProfile.from_dict(prof.to_dict(), career_cfg)
	_assert_true(
		disc1 and not disc1_dup and disc2 and disc3
		and spent_ok and not spent_fail and is_equal_approx(prof_rt.cash_usd, 150.0)
		and int(dex.get("discovered_species", 0)) == 2 and int(dex.get("discovered_variants", 0)) == 3
		and prof_rt.is_card_discovered("gpr_010", "gold_etched"),
		"PlayerProfile rastrea Set Dex por especie/variante, saldo y serializa round-trip",
		"cash=%.2f sp=%d var=%d" % [prof_rt.cash_usd, int(dex.get("discovered_species", 0)), int(dex.get("discovered_variants", 0))]
	)

	# 2. InventoryService: unicidad de UID en sobres con misma semilla, filtros, enrutado y valuación
	var inv: InventoryService = InventoryService.new()
	var pack_cfg: Dictionary = card_db.call("get_set_pack_config", "set_01_origins")
	var pack_a: Array[CardInstance] = PackGenerator.open_pack(set_cards, 777, pack_cfg)
	var pack_b: Array[CardInstance] = PackGenerator.open_pack(set_cards, 777, pack_cfg)
	for i: int in range(pack_a.size()):
		inv.register_new_card(pack_a[i], InventoryEntry.LOC_PLAYMAT, i, 1)
	var stowed_cnt: int = inv.stow_all_from_location(InventoryEntry.LOC_PLAYMAT)
	for i: int in range(pack_b.size()):
		inv.register_new_card(pack_b[i], InventoryEntry.LOC_PLAYMAT, i, 1)
	_assert_true(
		stowed_cnt == 5 and inv.get_total_count() == 10 and inv.get_entries_in_location(InventoryEntry.LOC_BINDER).size() == 5 and inv.get_entries_in_location(InventoryEntry.LOC_PLAYMAT).size() == 5,
		"InventoryService evita colisión de UID en semillas repetidas y archiva tapete sin perder cartas",
		"total=%d binder=%d mat=%d" % [inv.get_total_count(), inv.get_entries_in_location(InventoryEntry.LOC_BINDER).size(), inv.get_entries_in_location(InventoryEntry.LOC_PLAYMAT).size()]
	)

	var cfg_vgs: Dictionary = card_db.call("get_grading_config", "VGS")
	var cfg_cga: Dictionary = card_db.call("get_grading_config", "CGA")
	var cfg_lga: Dictionary = card_db.call("get_grading_config", "LGA")
	var bl_inst: CardInstance = CardInstance.create_new("uid_bl_test", "gpr_010", "set_01_origins", "gold_etched", CardCondition.create_from_params(8801, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(bl_inst, cfg_vgs)
	inv.register_new_card(bl_inst, "", -1, 1)

	var err_inst: CardInstance = CardInstance.create_new("uid_err_test", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(8802, 0.73, 0.50, 0.01, 0.01, 0.01))
	GradingService.apply_grade_to_card(err_inst, cfg_cga)
	inv.register_new_card(err_inst, "", -1, 1)

	var lga_inst: CardInstance = CardInstance.create_new("uid_lga_test", "gpr_009", "set_01_origins", "full_art_holo", CardCondition.create_from_params(8803, 0.505, 0.505, 0.005, 0.005, 0.005))
	GradingService.apply_grade_to_card(lga_inst, cfg_lga)
	inv.register_new_card(lga_inst, InventoryEntry.LOC_TROPHY_SHELF, 0, 1)
	inv.toggle_favorite("uid_bl_test")

	var defs_map: Dictionary = card_db.call("get_cards_by_id_map")
	var companies: Dictionary = card_db.call("get_all_grading_companies")
	var q_slabs: Array[InventoryEntry] = inv.query_collection({"tab": "slab_vault", "sort_by": "value_desc"}, defs_map, companies, "PCA")
	var q_vgs: Array[InventoryEntry] = inv.query_collection({"tab": "all", "company": "VGS"}, defs_map, companies, "PCA")
	var q_mp: Array[InventoryEntry] = inv.query_collection({"tab": "all", "company": "MISPRINT"}, defs_map, companies, "PCA")
	var p_stats: Dictionary = inv.compute_portfolio_stats(defs_map, companies, "PCA")
	_assert_true(
		q_slabs.size() == 3 and q_slabs[0].get_uid() == "uid_bl_test" and q_vgs.size() == 1 and q_mp.size() >= 1 and float(p_stats.get("slabs_value_usd", 0.0)) > 1000.0,
		"InventoryService enruta slabs a Bóveda, filtra por certificadora/Misprint y valúa portafolio",
		"slabs=%d top=%s vgs=%d mp=%d val=%.2f" % [q_slabs.size(), q_slabs[0].get_uid() if not q_slabs.is_empty() else "-", q_vgs.size(), q_mp.size(), float(p_stats.get("slabs_value_usd", 0.0))]
	)

	# 3. SaveService: guardado/carga atómico en archivo aislado
	var test_save_a: String = "user://test_phase1_career_save.json"
	SaveService.delete_save(test_save_a)
	var saved_ok: bool = SaveService.save_career(prof, inv, test_save_a)
	var loaded_res: Dictionary = SaveService.load_career(test_save_a, career_cfg)
	var l_prof: PlayerProfile = loaded_res.get("profile", null) as PlayerProfile
	var l_inv: InventoryService = loaded_res.get("inventory", null) as InventoryService
	var loaded_bl: InventoryEntry = l_inv.get_entry("uid_bl_test") if l_inv != null else null
	var loaded_lga: InventoryEntry = l_inv.get_entry("uid_lga_test") if l_inv != null else null
	SaveService.delete_save(test_save_a)
	_assert_true(
		saved_ok and bool(loaded_res.get("ok", false))
		and l_prof != null and is_equal_approx(l_prof.cash_usd, 150.0)
		and l_inv != null and l_inv.get_total_count() == 13
		and loaded_bl != null and loaded_bl.is_favorite and loaded_bl.card.is_black_label
		and loaded_lga != null and loaded_lga.location == InventoryEntry.LOC_TROPHY_SHELF and loaded_lga.card.score_1000 >= 950,
		"SaveService guarda y restaura atómicamente perfil, slabs multi-empresa, favoritos y ubicaciones"
	)

	# 4. Flujo completo 3D en desk_room.tscn: estantería interactuable, apertura no destructiva y restauración de escena
	var test_save_scene: String = "user://test_phase1_scene_restore.json"
	SaveService.delete_save(test_save_scene)
	career.reset_career(false)

	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room_1: Node3D = packed.instantiate() as Node3D
	root.add_child(room_1)
	await process_frame
	await physics_frame

	var bookshelf: CollectorBookshelf = room_1.get_node_or_null("RoomGeometry/StudioDecor/CollectorBookshelf") as CollectorBookshelf
	var player_1: HybridPlayerController = room_1.get_node_or_null("Player") as HybridPlayerController
	var showcase_1: DeskCardShowcase = room_1.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
	var inspect_1: CardInspectionController = room_1.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
	var pack_1: PackOpeningController = room_1.get_node_or_null("DeskStation/PackOpeningRig") as PackOpeningController
	_assert_true(
		bookshelf != null and bookshelf.collision_layer == 3 and bookshelf.get_prompt_text().contains("5 cartas"),
		"CollectorBookshelf interactuable en capa 3 muestra conteo vivo de colección",
		bookshelf.get_prompt_text() if bookshelf != null else "null"
	)

	# Abrir un sobre archiva las 5 cartas previas en el Álbum en lugar de borrarlas
	player_1.enter_desk_station(true)
	player_1.start_booster_pack(55555, true)
	pack_1.complete_pack_tear(true)
	for _r: int in range(5):
		pack_1.reveal_next_card(true)
	_assert_true(
		career.inventory.get_total_count() == 10
		and career.inventory.get_entries_in_location(InventoryEntry.LOC_BINDER).size() == 5
		and showcase_1.get_spawned_cards().size() == 5,
		"Abrir un sobre archiva las 5 cartas previas en el Álbum (10 cartas totales, 0 pérdidas)",
		"total=%d binder=%d mat=%d" % [career.inventory.get_total_count(), career.inventory.get_entries_in_location(InventoryEntry.LOC_BINDER).size(), showcase_1.get_spawned_cards().size()]
	)

	# Gradear una carta en VGS, ponerla en Repisa, archivar otra desde inspección y guardar escena
	var mat_cards_1: Array[Card3D] = showcase_1.get_spawned_cards()
	var trophy_card: Card3D = mat_cards_1[4]
	var stowed_card: Card3D = mat_cards_1[0]
	player_1.inspect_card_in_hand(trophy_card, true)
	inspect_1.set_selected_company("VGS")
	inspect_1.grade_inspected_card(true)
	var expected_cert: String = trophy_card.card_inst.cert_number
	var expected_label: String = trophy_card.card_inst.grade_label
	inspect_1.toggle_shelf_placement(true)

	player_1.inspect_card_in_hand(stowed_card, true)
	var stowed_from_inspect: bool = inspect_1.stow_inspected_card_to_collection(true)

	player_1.set_binder_open(true)
	var binder_opened: bool = player_1.is_binder_open()
	player_1.set_binder_open(false)

	var saved_scene_ok: bool = career.save_to_path(test_save_scene)
	root.remove_child(room_1)
	room_1.free()
	await process_frame

	# Cargar en una segunda instancia fresca de desk_room.tscn y comprobar restauración 3D completa
	career.reset_career(false)
	var loaded_scene_ok: bool = career.load_from_path(test_save_scene)
	var room_2: Node3D = packed.instantiate() as Node3D
	root.add_child(room_2)
	await process_frame
	await physics_frame

	var showcase_2: DeskCardShowcase = room_2.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
	var shelf_2: TrophyShelfController = room_2.get_node_or_null("DeskStation/TrophyShelfRig") as TrophyShelfController
	var restored_shelf_cards: Array[Card3D] = shelf_2.get_displayed_cards() if shelf_2 != null else []
	var restored_slab_ok: bool = false
	if restored_shelf_cards.size() == 1:
		var rc: Card3D = restored_shelf_cards[0]
		var rslab: Node3D = rc.get_node_or_null("CgsSlab") as Node3D
		restored_slab_ok = (
			rc.card_inst.is_graded
			and rc.card_inst.grading_company == "VGS"
			and rc.card_inst.cert_number == expected_cert
			and rc.card_inst.grade_label == expected_label
			and rslab != null and rslab.visible
		)
	var restored_mat_count: int = showcase_2.get_spawned_cards().size() if showcase_2 != null else -1

	# Sacar una carta archivada del Álbum de vuelta al Tapete
	var binder_entries_2: Array[InventoryEntry] = career.inventory.get_entries_in_location(InventoryEntry.LOC_BINDER)
	var pulled_ok: bool = false
	if not binder_entries_2.is_empty() and showcase_2 != null:
		var target_inst: CardInstance = binder_entries_2[0].card
		var pulled_node: Card3D = showcase_2.spawn_inventory_card_to_mat(target_inst, -1, true)
		var updated_entry: InventoryEntry = career.inventory.get_entry(target_inst.instance_uid)
		pulled_ok = (
			pulled_node != null
			and showcase_2.get_spawned_cards().size() == restored_mat_count + 1
			and updated_entry != null and updated_entry.location == InventoryEntry.LOC_PLAYMAT
		)

	_assert_true(
		stowed_from_inspect and binder_opened and saved_scene_ok and loaded_scene_ok
		and restored_slab_ok and restored_mat_count == 3 and pulled_ok,
		"Restauración 3D completa desde disco (Slab VGS en repisa + tapete + sacar carta del Álbum)",
		"stow=%s binder=%s save=%s load=%s slab=%s mat=%d pull=%s" % [
			str(stowed_from_inspect), str(binder_opened), str(saved_scene_ok), str(loaded_scene_ok),
			str(restored_slab_ok), restored_mat_count, str(pulled_ok)
		]
	)

	var binder_wav: AudioStreamWAV = DeskAudioManager.synthesize_clip("binder_page", 0.085, 290.0)
	_assert_true(
		binder_wav != null and binder_wav.data.size() > 1000,
		"DeskAudioManager sintetiza foley de página de álbum (binder_page)"
	)

	root.remove_child(room_2)
	room_2.free()
	career.reset_career(false)
	SaveService.delete_save(test_save_scene)
	await process_frame


func _test_phase2_economy_shop_supplies_and_transit_wear() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	var econ_cfg: Dictionary = card_db.call("get_economy_config")
	var catalog: Array[Dictionary] = EconomyService.get_shop_catalog(econ_cfg)
	_assert_true(
		catalog.size() >= 5 and is_equal_approx(float(econ_cfg.get("bulk_5_discount", 0.0)), 0.15),
		"economy_config.json cargado con 5 productos mayoristas y descuento 15% por lote"
	)

	# 1. Compras mayoristas, control de stock y sandbox
	career.reset_career(false)
	career.enforce_costs_in_headless = true
	var start_cash: float = career.profile.cash_usd
	var buy_pack: Dictionary = career.purchase_shop_item("single_pack")
	var buy_slv: Dictionary = career.purchase_shop_item("sleeves_25")
	var buy_top: Dictionary = career.purchase_shop_item("toploaders_10")
	var buy_overdraft: Dictionary = {}
	career.profile.cash_usd = 2.0
	buy_overdraft = career.purchase_shop_item("box_20_packs")
	_assert_true(
		bool(buy_pack.get("ok", false)) and bool(buy_slv.get("ok", false)) and bool(buy_top.get("ok", false))
		and not bool(buy_overdraft.get("ok", false))
		and career.profile.sealed_packs == 6 and career.profile.penny_sleeves == 50 and career.profile.toploaders == 20,
		"Tienda mayorista suma sobres/sleeves/toploaders y rechaza sobregiros",
		"packs=%d slv=%d top=%d start=%.2f" % [career.profile.sealed_packs, career.profile.penny_sleeves, career.profile.toploaders, start_cash]
	)

	# 2. Desgaste determinista en tránsito: toploader = 0%, raw >> sleeved
	var top_damages: int = 0
	var raw_damages: int = 0
	var slv_damages: int = 0
	for s: int in range(1, 31):
		var c_top: CardCondition = CardCondition.create_from_params(s, 0.5, 0.5, 0.01, 0.01, 0.01)
		var r_top: Dictionary = EconomyService.apply_transit_wear_if_unprotected(c_top, "toploader", s * 13, econ_cfg)
		if bool(r_top.get("damaged", false)):
			top_damages += 1
		var c_raw: CardCondition = CardCondition.create_from_params(s, 0.5, 0.5, 0.01, 0.01, 0.01)
		var r_raw: Dictionary = EconomyService.apply_transit_wear_if_unprotected(c_raw, "raw", s * 13, econ_cfg)
		if bool(r_raw.get("damaged", false)):
			raw_damages += 1
		var c_slv: CardCondition = CardCondition.create_from_params(s, 0.5, 0.5, 0.01, 0.01, 0.01)
		var r_slv: Dictionary = EconomyService.apply_transit_wear_if_unprotected(c_slv, "sleeved", s * 13, econ_cfg)
		if bool(r_slv.get("damaged", false)):
			slv_damages += 1
	_assert_true(
		top_damages == 0 and raw_damages > slv_damages and raw_damages >= 10,
		"Desgaste en tránsito: Toploader protege 100%, Raw sufre mucho más daño que Sleeve",
		"top=%d slv=%d raw=%d" % [top_damages, slv_damages, raw_damages]
	)

	# 3. En escena 3D: dispensador refleja stock real, fundas consumen/devuelven stock y Gradeo Express cobra x2
	career.reset_career(false)
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	career.profile.sealed_packs = 1
	career.profile.penny_sleeves = 1
	career.profile.toploaders = 1
	career.profile.cash_usd = 50.0
	var events: Node = root.get_node_or_null("GameEvents")
	if events != null and events.has_signal("career_state_changed"):
		events.emit_signal("career_state_changed")

	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var dispenser: PackDispenser = room.get_node_or_null("DeskStation/PackDispenserProp") as PackDispenser
	var pack_ctrl: PackOpeningController = room.get_node_or_null("DeskStation/PackOpeningRig") as PackOpeningController
	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
	var inspect: CardInspectionController = room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController

	player.enter_desk_station(true)
	pack_ctrl.start_pack_opening(10101, true)
	var first_pack_ok: bool = pack_ctrl.is_active()
	pack_ctrl.complete_pack_tear(true)
	for _i: int in range(5):
		pack_ctrl.reveal_next_card(true)
	pack_ctrl.start_pack_opening(20202, true)
	var second_pack_blocked: bool = not pack_ctrl.is_active()
	var peek1: Node3D = dispenser.get_node_or_null("PackPeek1") as Node3D
	_assert_true(
		first_pack_ok and second_pack_blocked and career.profile.sealed_packs == 0 and peek1 != null and not peek1.visible,
		"Dispensador 3D consume sobres sellados, oculta sobres al agotarse y bloquea apertura en 0"
	)

	var mat_cards: Array[Card3D] = showcase.get_spawned_cards()
	player.inspect_card_in_hand(mat_cards[0], true)
	var p_top: String = inspect.toggle_toploader(true)
	var stock_after_top: Vector2i = Vector2i(career.profile.penny_sleeves, career.profile.toploaders)
	inspect.end_inspection(true)
	player.inspect_card_in_hand(mat_cards[1], true)
	var p_blocked: String = inspect.toggle_sleeve(true)
	inspect.end_inspection(true)
	player.inspect_card_in_hand(mat_cards[0], true)
	var cash_before_express: float = career.profile.cash_usd
	inspect.set_selected_company("CGA")
	var exp_rep: Dictionary = inspect.grade_inspected_card(true)
	var cash_after_express: float = career.profile.cash_usd
	inspect.end_inspection(true)
	_assert_true(
		p_top == "toploader" and stock_after_top == Vector2i(0, 0) and p_blocked == "raw"
		and not exp_rep.is_empty() and is_equal_approx(cash_before_express - cash_after_express, 20.0),
		"Fundas/Toploaders consumen stock exacto, bloquean al agotarse y Gradeo Express cobra 2x ($20 CGA)",
		"stock=%s blocked=%s delta=$%.2f" % [str(stock_after_top), p_blocked, cash_before_express - cash_after_express]
	)

	# Audio procedural Fase 2-3
	var cash_wav: AudioStreamWAV = DeskAudioManager.synthesize_clip("cash_register", 0.14, 1080.0)
	var tape_wav: AudioStreamWAV = DeskAudioManager.synthesize_clip("parcel_tape", 0.15, 760.0)
	_assert_true(
		cash_wav != null and cash_wav.data.size() > 1000 and tape_wav != null and tape_wav.data.size() > 1000,
		"DeskAudioManager sintetiza foley de caja registradora y cinta de paquete"
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame


func _test_phase3_batch_grading_day_cycle_and_unboxing() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	career.reset_career(false)
	career.enforce_costs_in_headless = true
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
	var counter: ShippingCounter = room.get_node_or_null("RoomGeometry/StudioDecor/ShippingCounter") as ShippingCounter
	var door: StudioDoor = room.get_node_or_null("RoomGeometry/StudioDecor/StudioDoor") as StudioDoor
	var parcel_box: Node3D = counter.get_node_or_null("ReturnParcelBox") as Node3D if counter != null else null
	_assert_true(
		counter != null and counter.collision_layer == 3 and door != null and door.collision_layer == 3
		and parcel_box != null and not parcel_box.visible,
		"Mostrador de Envíos y Puerta del Estudio son interactuables (capa 3) con caja de retorno oculta al inicio"
	)

	# Proteger 5 cartas con Toploader y enviar lote a CGA ($10 x 5 = $50 -> -15% = $42.50, 3 días -> llega Día 4)
	var mat_cards: Array[Card3D] = showcase.get_spawned_cards()
	var batch_uids: Array[String] = []
	for c: Card3D in mat_cards:
		if c != null and c.card_inst != null:
			career.try_change_card_protection(c.card_inst, "toploader")
			batch_uids.append(c.card_inst.instance_uid)

	var cash_before: float = career.profile.cash_usd
	var sub_res: Dictionary = career.submit_grading_batch(batch_uids, "CGA")
	var order: GradingOrder = sub_res.get("order", null) as GradingOrder
	_assert_true(
		bool(sub_res.get("ok", false)) and order != null and is_equal_approx(cash_before - career.profile.cash_usd, 42.50)
		and showcase.get_spawned_cards().size() == 0
		and career.inventory.get_entries_in_location(InventoryEntry.LOC_IN_GRADING).size() == 5,
		"Envío en lote de 5 cartas a CGA aplica -15% ($42.50), retira cartas del tapete sin fantasmas y marca IN_GRADING",
		"delta=$%.2f mat=%d in_grad=%d" % [cash_before - career.profile.cash_usd, showcase.get_spawned_cards().size(), career.inventory.get_entries_in_location(InventoryEntry.LOC_IN_GRADING).size()]
	)

	# Persistencia en medio del tránsito
	var save_mid: String = "user://test_phase3_mid_transit.json"
	SaveService.delete_save(save_mid)
	var saved_ok: bool = career.save_to_path(save_mid)
	career.reset_career(false)
	var loaded_ok: bool = career.load_from_path(save_mid)
	SaveService.delete_save(save_mid)
	_assert_true(
		saved_ok and loaded_ok and career.grading_orders.size() == 1 and career.get_in_transit_grading_orders_count() == 1,
		"Órdenes de gradeo en tránsito persisten íntegras en guardado/carga"
	)

	# Avanzar días hasta Día 4 (CGA = 3 días)
	career.advance_day() # Día 2
	career.advance_day() # Día 3
	var ready_day3: int = career.get_ready_grading_orders_count()
	var adv4: Dictionary = career.advance_day() # Día 4
	var ready_day4: int = career.get_ready_grading_orders_count()
	_assert_true(
		ready_day3 == 0 and ready_day4 == 1 and int(adv4.get("arrived_orders", 0)) == 1
		and parcel_box != null and parcel_box.visible,
		"El paquete CGA llega exactamente el Día 4 y muestra la caja 3D ReturnParcelBox sobre el mostrador",
		"d3=%d d4=%d box_vis=%s" % [ready_day3, ready_day4, str(parcel_box.visible if parcel_box != null else false)]
	)

	# Unboxing de los 5 slabs
	var order_id_str: String = career.grading_orders[0].order_id
	var unbox_reps: Array[Dictionary] = career.unbox_grading_order(order_id_str)
	_assert_true(
		unbox_reps.size() == 5 and career.get_ready_grading_orders_count() == 0
		and career.inventory.get_entries_in_location(InventoryEntry.LOC_SLAB_VAULT).size() == 5
		and career.profile.cards_graded_total == 5 and parcel_box != null and not parcel_box.visible,
		"Unboxing encapsula los 5 slabs en Bóveda, suma cards_graded_total y oculta la caja 3D del mostrador",
		"reps=%d vault=%d" % [unbox_reps.size(), career.inventory.get_entries_in_location(InventoryEntry.LOC_SLAB_VAULT).size()]
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame


func _test_phase4_buyer_market_liquidity_and_raw_hunting() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	career.reset_career(false)
	career.enforce_costs_in_headless = true

	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var laptop: DeskLaptop = room.get_node_or_null("RoomGeometry/StudioDecor/DeskLaptop") as DeskLaptop
	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var inspect: CardInspectionController = room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
	_assert_true(
		laptop != null and laptop.collision_layer == 3,
		"Portátil 3D (DeskLaptop) interactuable presente sobre el escritorio"
	)

	# Exclusión mutua de modales [B]/[M]/[N]/[O]
	player.set_market_open(true)
	var m_open: bool = player.is_market_open()
	player.set_shipping_open(true)
	var switched_to_ship: bool = (not player.is_market_open()) and player.is_shipping_open()
	player.set_shipping_open(false)
	_assert_true(
		m_open and switched_to_ship and not player.is_any_modal_open(),
		"Exclusión mutua de modales Mercado/Envíos en HybridPlayerController funciona limpiamente"
	)

	# Crear 4 slabs representativos (PCA 10, VGS Black Label, CGA Error, LGA 980+) y probar arquetipos de compradores
	var cfg_pca: Dictionary = card_db.call("get_grading_config", "PCA")
	var cfg_vgs: Dictionary = card_db.call("get_grading_config", "VGS")
	var cfg_cga: Dictionary = card_db.call("get_grading_config", "CGA")
	var cfg_lga: Dictionary = card_db.call("get_grading_config", "LGA")

	var c_pca: CardInstance = CardInstance.create_new("mkt_pca", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(501, 0.50, 0.50, 0.005, 0.005, 0.005))
	GradingService.apply_grade_to_card(c_pca, cfg_pca)
	career.inventory.register_new_card(c_pca, InventoryEntry.LOC_SLAB_VAULT, -1, 1)

	var c_vgs: CardInstance = CardInstance.create_new("mkt_vgs_bl", "gpr_010", "set_01_origins", "gold_etched", CardCondition.create_from_params(502, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(c_vgs, cfg_vgs)
	career.inventory.register_new_card(c_vgs, InventoryEntry.LOC_SLAB_VAULT, -1, 1)

	var c_cga: CardInstance = CardInstance.create_new("mkt_cga_err", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(503, 0.74, 0.50, 0.01, 0.01, 0.01))
	GradingService.apply_grade_to_card(c_cga, cfg_cga)
	career.inventory.register_new_card(c_cga, InventoryEntry.LOC_SLAB_VAULT, -1, 1)

	var c_lga: CardInstance = CardInstance.create_new("mkt_lga", "gpr_009", "set_01_origins", "full_art_holo", CardCondition.create_from_params(504, 0.502, 0.502, 0.004, 0.004, 0.004))
	GradingService.apply_grade_to_card(c_lga, cfg_lga)
	career.inventory.register_new_card(c_lga, InventoryEntry.LOC_SLAB_VAULT, -1, 1)

	var defs_map: Dictionary = card_db.call("get_cards_by_id_map")
	var companies: Dictionary = card_db.call("get_all_grading_companies")
	var mkt_cfg: Dictionary = card_db.call("get_market_config")

	for uid_m: String in ["mkt_pca", "mkt_vgs_bl", "mkt_cga_err", "mkt_lga"]:
		var e_m: InventoryEntry = career.inventory.get_entry(uid_m)
		var est_m: float = career.estimate_entry_value(e_m)
		MarketService.list_card_for_sale(career.inventory, career.active_listings, uid_m, est_m, 1)

	var created_offers: Array[Dictionary] = MarketService.generate_offers_for_listings(
		1, career.inventory, career.active_listings, career.buyer_offers, defs_map, companies, mkt_cfg, true
	)
	var arch_by_uid: Dictionary = {}
	for off: Dictionary in created_offers:
		arch_by_uid[str(off.get("uid", ""))] = str(off.get("archetype_id", ""))
	_assert_true(
		str(arch_by_uid.get("mkt_pca", "")) == "casual_collector"
		and str(arch_by_uid.get("mkt_vgs_bl", "")) == "vip_whale"
		and str(arch_by_uid.get("mkt_cga_err", "")) == "error_hunter"
		and str(arch_by_uid.get("mkt_lga", "")) == "forensic_purist",
		"Los 4 arquetipos de compradores coinciden 1:1 con PCA, VGS Black Label, CGA Error y LGA",
		str(arch_by_uid)
	)

	# Aceptar oferta de VGS Black Label y retirar oferta de PCA
	var vgs_offer_id: String = ""
	for off2: Dictionary in career.buyer_offers:
		if str(off2.get("uid", "")) == "mkt_vgs_bl":
			vgs_offer_id = str(off2.get("offer_id", ""))
	var cash_pre_sale: float = career.profile.cash_usd
	var acc_res: Dictionary = career.accept_buyer_offer(vgs_offer_id)
	var unl_ok: bool = career.unlist_card("mkt_pca")
	_assert_true(
		bool(acc_res.get("ok", false)) and float(acc_res.get("gross_usd", 0.0)) > 1000.0
		and float(acc_res.get("fee_usd", 0.0)) > 0.0
		and is_equal_approx(float(acc_res.get("payout_usd", 0.0)), snappedf(float(acc_res.get("gross_usd", 0.0)) - float(acc_res.get("fee_usd", 0.0)), 0.01))
		and is_equal_approx(career.profile.cash_usd - cash_pre_sale, float(acc_res.get("payout_usd", 0.0)))
		and not career.inventory.has_uid("mkt_vgs_bl")
		and unl_ok and career.inventory.get_entry("mkt_pca").location == InventoryEntry.LOC_SLAB_VAULT,
		"Aceptar oferta cobra efectivo y remueve carta; retirar oferta la devuelve a Bóveda",
		"payout=$%.2f" % float(acc_res.get("payout_usd", 0.0))
	)

	# Caza de cartas Raw: vista previa 360° bajo lámpara + compra + bloqueo de compra doble
	var prospects: Array[Dictionary] = career.ensure_daily_prospects()
	var p0: Dictionary = prospects[0]
	var p0_id: String = str(p0.get("prospect_id", ""))
	var p0_inst: CardInstance = CardInstance.from_dict(p0["card_dict"] as Dictionary)
	var p0_def: CardDefinition = card_db.call("get_card_def", p0_inst.definition_id) as CardDefinition
	var count_before_preview: int = career.inventory.get_total_count()
	player.enter_desk_station(true)
	var prev_ok: bool = inspect.begin_prospect_preview(p0_def, p0_inst, p0_id, float(p0["asking_price_usd"]), "market", true)
	var blocked_grade_in_preview: Dictionary = inspect.grade_inspected_card(true)
	inspect.flip_180(true)
	inspect.end_inspection(true)
	var count_after_preview: int = career.inventory.get_total_count()
	var buy_res: Dictionary = career.purchase_raw_prospect(p0_id)
	var buy_dup: Dictionary = career.purchase_raw_prospect(p0_id)
	_assert_true(
		prospects.size() == 4 and prev_ok and blocked_grade_in_preview.is_empty()
		and count_before_preview == count_after_preview
		and bool(buy_res.get("ok", false)) and not bool(buy_dup.get("ok", false))
		and career.inventory.get_total_count() == count_before_preview + 1,
		"Caza Raw soporta inspección 360° bajo lámpara sin mutar inventario, compra y bloqueo de duplicado"
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame


func _test_phase5_convention_booth_haggling_and_trades() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	career.reset_career(false)
	career.enforce_costs_in_headless = true
	var conv_cfg: Dictionary = card_db.call("get_convention_config")

	# 1. Reglas de calendario (fin de semana sin recargo vs entre semana +$20) y reputación por tier
	career.profile.current_day = 1 # Lunes
	var chk_mon: Dictionary = ConventionService.can_enter_convention(career.profile, "local_meetup", conv_cfg, true)
	var chk_nat_locked: Dictionary = ConventionService.can_enter_convention(career.profile, "national_championship", conv_cfg, true)
	career.profile.current_day = 6 # Sábado
	var chk_sat: Dictionary = ConventionService.can_enter_convention(career.profile, "local_meetup", conv_cfg, true)
	_assert_true(
		bool(chk_mon.get("ok", false)) and is_equal_approx(float(chk_mon.get("total_fee_usd", 0.0)), 45.0)
		and bool(chk_sat.get("ok", false)) and is_equal_approx(float(chk_sat.get("total_fee_usd", 0.0)), 25.0)
		and not bool(chk_nat_locked.get("ok", false)),
		"Convención cobra $25 en fin de semana, +$20 en pase rápido entre semana y exige reputación para Nacional"
	)

	# 2. Instanciar escena, llenar vitrina 3D de 8 ranuras con slabs, correr los 6 encuentros y cerrar balance
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var booth: ConventionBoothBuilder = room.get_node_or_null("RoomGeometry/StudioDecor/ConventionBoothRig") as ConventionBoothBuilder
	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var cfg_vgs: Dictionary = card_db.call("get_grading_config", "VGS")
	var cfg_pca: Dictionary = card_db.call("get_grading_config", "PCA")

	# Agregar 3 slabs potentes para subir Hype
	var showcase_uids: Array[String] = []
	for i: int in range(3):
		var c_s: CardInstance = CardInstance.create_new("conv_slab_%d" % i, "gpr_010" if i == 0 else "gpr_008", "set_01_origins", "gold_etched" if i == 0 else "holo_foil", CardCondition.create_from_params(900 + i, 0.50, 0.50, 0.0, 0.0, 0.0))
		GradingService.apply_grade_to_card(c_s, cfg_vgs if i == 0 else cfg_pca)
		career.inventory.register_new_card(c_s, InventoryEntry.LOC_SLAB_VAULT, -1, 6)
		showcase_uids.append(c_s.instance_uid)
	for entry_e: InventoryEntry in career.inventory.get_all_entries():
		if showcase_uids.size() >= 6:
			break
		if not showcase_uids.has(entry_e.get_uid()):
			showcase_uids.append(entry_e.get_uid())

	career.profile.current_day = 6 # Sábado
	career.profile.cash_usd = 200.0
	var start_res: Dictionary = career.start_convention("local_meetup", showcase_uids, true)
	booth.populate_showcase(showcase_uids)
	player.enter_convention_camera(booth.get_camera_anchor())
	var initial_booth_cards: int = booth.get_displayed_card_count()
	var hype_dict: Dictionary = career.active_convention.get("hype", {}) as Dictionary
	_assert_true(
		bool(start_res.get("ok", false)) and initial_booth_cards == showcase_uids.size()
		and int(hype_dict.get("hype_score", 0)) >= 40 and is_equal_approx(career.profile.cash_usd, 175.0),
		"Convención cobra mesa ($25), calcula Hype de vitrina y renderiza todos los Slabs 3D en ConventionBoothRig",
		"cards=%d hype=%d cash=%.2f" % [initial_booth_cards, int(hype_dict.get("hype_score", 0)), career.profile.cash_usd]
	)

	var seen_types: Dictionary = {}
	var sales_done: int = 0
	var buys_done: int = 0
	var trades_done: int = 0
	for _t: int in range(6):
		var enc: Dictionary = career.active_convention.get("current_encounter", {}) as Dictionary
		if enc.is_empty():
			break
		var etype: String = str(enc.get("type", ""))
		seen_types[etype] = true
		if etype == "buy_haggle":
			var r_h: Dictionary = career.resolve_convention_haggle("counter_mild")
			if not bool(r_h.get("turn_ended", false)):
				r_h = career.resolve_convention_haggle("accept")
			if bool(r_h.get("sold", false)):
				sales_done += 1
				booth.remove_card_by_uid(str(r_h.get("removed_uid", "")))
		elif etype == "walkup_sell":
			var r_w: Dictionary = career.resolve_convention_walkup("buy")
			if bool(r_w.get("bought", false)):
				buys_done += 1
		elif etype == "live_trade":
			var r_tr: Dictionary = career.resolve_convention_trade(true)
			if bool(r_tr.get("traded", false)):
				trades_done += 1
				booth.remove_card_by_uid(str(r_tr.get("removed_uid", "")))
		career.next_convention_encounter()

	var cash_before_finish: float = career.profile.cash_usd
	var rep_before: int = career.profile.reputation_points
	var summary: Dictionary = career.finish_convention(true)
	booth.clear_showcase()
	player.exit_convention_camera()
	var expected_net: float = snappedf(
		float(summary.get("gross_sales_usd", 0.0))
		+ float(summary.get("trade_cash_delta_usd", 0.0))
		- float(summary.get("table_fee_usd", 0.0))
		- float(summary.get("spent_on_buys_usd", 0.0)),
		0.01
	)
	_assert_true(
		seen_types.has("buy_haggle") and seen_types.has("walkup_sell") and seen_types.has("live_trade")
		and sales_done >= 1 and trades_done >= 1
		and is_equal_approx(float(summary.get("net_profit_usd", 0.0)), expected_net)
		and is_equal_approx(cash_before_finish, 200.0 + expected_net)
		and career.profile.reputation_points > rep_before
		and career.profile.conventions_completed == 1
		and career.profile.current_day == 7,
		"Convención completa regateo/compra/trueque con balance exacto al centavo, reputación y avance al Día 7",
		"types=%s sales=%d buys=%d trades=%d net=%.2f cash=%.2f" % [str(seen_types.keys()), sales_done, buys_done, trades_done, expected_net, cash_before_finish]
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame


func _check_world_and_inventory_invariants(
	career: CareerManager,
	showcase: DeskCardShowcase,
	shelf: TrophyShelfController,
	booth: ConventionBoothBuilder,
	expected_cash: float
) -> Dictionary:
	if career.profile.cash_usd < -0.001:
		return {"ok": false, "reason": "Cash negativo: %.2f" % career.profile.cash_usd}
	if absf(career.profile.cash_usd - expected_cash) > 0.025:
		return {"ok": false, "reason": "Descuadre de caja: real=%.2f esperado=%.2f" % [career.profile.cash_usd, expected_cash]}

	var seen_uids: Dictionary = {}
	for e: InventoryEntry in career.inventory.get_all_entries():
		if e == null or e.card == null:
			return {"ok": false, "reason": "Entrada nula en inventario"}
		var u: String = e.get_uid()
		if seen_uids.has(u):
			return {"ok": false, "reason": "UID duplicado en inventario: %s" % u}
		seen_uids[u] = true

	if showcase != null:
		for c3: Card3D in showcase.get_spawned_cards():
			if not is_instance_valid(c3) or c3.card_inst == null:
				return {"ok": false, "reason": "Card3D inválido en tapete"}
			var entry_m: InventoryEntry = career.inventory.get_entry(c3.card_inst.instance_uid)
			if entry_m == null or entry_m.location != InventoryEntry.LOC_PLAYMAT:
				return {"ok": false, "reason": "Carta fantasma en tapete: %s (loc=%s)" % [c3.card_inst.instance_uid, entry_m.location if entry_m != null else "MISSING"]}

	if shelf != null:
		for c_sh: Card3D in shelf.get_displayed_cards():
			if not is_instance_valid(c_sh) or c_sh.card_inst == null:
				return {"ok": false, "reason": "Card3D inválido en repisa"}
			var entry_s: InventoryEntry = career.inventory.get_entry(c_sh.card_inst.instance_uid)
			if entry_s == null or entry_s.location != InventoryEntry.LOC_TROPHY_SHELF:
				return {"ok": false, "reason": "Carta fantasma en repisa: %s (loc=%s)" % [c_sh.card_inst.instance_uid, entry_s.location if entry_s != null else "MISSING"]}

	if booth != null and booth.visible:
		if booth.get_displayed_card_count() > 8:
			return {"ok": false, "reason": "Vitrina de convención excede 8 cartas"}

	return {"ok": true, "reason": ""}


func _test_full_career_14_day_simulation_and_invariants() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	var save_path: String = "user://test_qa2_14day_mid.json"
	SaveService.delete_save(save_path)
	career.reset_career(false)
	career.enforce_costs_in_headless = true

	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var pack_ctrl: PackOpeningController = room.get_node_or_null("DeskStation/PackOpeningRig") as PackOpeningController
	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
	var shelf: TrophyShelfController = room.get_node_or_null("DeskStation/TrophyShelfRig") as TrophyShelfController
	var inspect: CardInspectionController = room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
	var booth: ConventionBoothBuilder = room.get_node_or_null("RoomGeometry/StudioDecor/ConventionBoothRig") as ConventionBoothBuilder

	# Con la economía rebalanceada (sobres con EV < precio) el guion necesita colchón para pagar 2 convenciones.
	# Se fija tras cargar la escena porque el escaparate inicial reinicia la sesión.
	career.profile.cash_usd = 400.0
	var expected_cash: float = career.profile.cash_usd
	var all_invariants_ok: bool = true
	var first_inv_error: String = ""
	var unboxed_companies: Dictionary = {}
	var vgs_submitted: bool = false
	var mid_reload_ok: bool = false
	var prospects_bought: int = 0

	player.enter_desk_station(true)

	for sim_day: int in range(1, 15):
		# Día 1: abrir 2 sobres, comprar fundas/toploaders, enviar lotes a CGA (5 cartas) y LGA (2 cartas) y cazar 1 Raw
		if sim_day == 1:
			for p_i: int in range(2):
				pack_ctrl.start_pack_opening(4100 + p_i, true)
				pack_ctrl.complete_pack_tear(true)
				for _r: int in range(5):
					pack_ctrl.reveal_next_card(true)

			var b_slv: Dictionary = career.purchase_shop_item("sleeves_25")
			if bool(b_slv.get("ok", false)):
				expected_cash = snappedf(expected_cash - float((b_slv["item"] as Dictionary)["price_usd"]), 0.01)
			var b_top: Dictionary = career.purchase_shop_item("toploaders_10")
			if bool(b_top.get("ok", false)):
				expected_cash = snappedf(expected_cash - float((b_top["item"] as Dictionary)["price_usd"]), 0.01)

			var elig1: Array[InventoryEntry] = career.query_collection({"tab": "raw", "sort_by": "value_desc"})
			var cga_uids: Array[String] = []
			var lga_uids: Array[String] = []
			var vgs_uids: Array[String] = []
			for e1: InventoryEntry in elig1:
				if cga_uids.size() < 5:
					career.try_change_card_protection(e1.card, "toploader")
					cga_uids.append(e1.get_uid())
				elif lga_uids.size() < 2:
					career.try_change_card_protection(e1.card, "toploader")
					lga_uids.append(e1.get_uid())
				elif vgs_uids.size() < 1:
					career.try_change_card_protection(e1.card, "toploader")
					vgs_uids.append(e1.get_uid())

			var sub_cga: Dictionary = career.submit_grading_batch(cga_uids, "CGA")
			if bool(sub_cga.get("ok", false)):
				expected_cash = snappedf(expected_cash - float((sub_cga["quote"] as Dictionary)["total_fee_usd"]), 0.01)
			var sub_lga: Dictionary = career.submit_grading_batch(lga_uids, "LGA")
			if bool(sub_lga.get("ok", false)):
				expected_cash = snappedf(expected_cash - float((sub_lga["quote"] as Dictionary)["total_fee_usd"]), 0.01)
			var sub_vgs1: Dictionary = career.submit_grading_batch(vgs_uids, "VGS")
			if bool(sub_vgs1.get("ok", false)):
				expected_cash = snappedf(expected_cash - float((sub_vgs1["quote"] as Dictionary)["total_fee_usd"]), 0.01)
				vgs_submitted = true

			# Inspeccionar 360° y comprar un prospecto Raw asequible
			var day_p: Array[Dictionary] = career.ensure_daily_prospects()
			for pr: Dictionary in day_p:
				var ask_p: float = float(pr.get("asking_price_usd", 9999.0))
				if ask_p <= expected_cash - 50.0:
					var p_inst: CardInstance = CardInstance.from_dict(pr["card_dict"] as Dictionary)
					var p_def: CardDefinition = card_db.call("get_card_def", p_inst.definition_id) as CardDefinition
					inspect.begin_prospect_preview(p_def, p_inst, str(pr["prospect_id"]), ask_p, "market", true)
					inspect.end_inspection(true)
					var buy_p: Dictionary = career.purchase_raw_prospect(str(pr["prospect_id"]))
					if bool(buy_p.get("ok", false)):
						expected_cash = snappedf(expected_cash - ask_p, 0.01)
						prospects_bought += 1
					break

		# Día 2: publicar 2 cartas raw y enviar 2 cartas a PCA
		if sim_day == 2:
			var elig2: Array[InventoryEntry] = career.query_collection({"tab": "raw", "sort_by": "value_desc"})
			var pca_uids: Array[String] = []
			var listed_raw: int = 0
			for e2: InventoryEntry in elig2:
				if e2.location == InventoryEntry.LOC_IN_GRADING or e2.location == InventoryEntry.LOC_LISTED_FOR_SALE:
					continue
				if pca_uids.size() < 2:
					career.try_change_card_protection(e2.card, "toploader")
					pca_uids.append(e2.get_uid())
				elif listed_raw < 2:
					career.list_card_for_sale(e2.get_uid(), maxf(1.0, career.estimate_entry_value(e2) * 0.95))
					listed_raw += 1
			if not pca_uids.is_empty():
				var sub_pca: Dictionary = career.submit_grading_batch(pca_uids, "PCA")
				if bool(sub_pca.get("ok", false)):
					expected_cash = snappedf(expected_cash - float((sub_pca["quote"] as Dictionary)["total_fee_usd"]), 0.01)

		# Día 3: Guardado/recarga en caliente con 3 lotes en tránsito + cartas listadas en mercado
		if sim_day == 3:
			if career.active_listings.is_empty():
				for e3: InventoryEntry in career.query_collection({"tab": "raw", "sort_by": "value_desc"}):
					if e3.location != InventoryEntry.LOC_IN_GRADING and e3.location != InventoryEntry.LOC_LISTED_FOR_SALE:
						career.list_card_for_sale(e3.get_uid(), maxf(1.5, career.estimate_entry_value(e3) * 1.10))
						break
			var pre_orders: int = career.grading_orders.size()
			var pre_listings: int = career.active_listings.size()
			var pre_total: int = career.inventory.get_total_count()
			var saved_mid: bool = career.save_to_path(save_path)
			root.remove_child(room)
			room.free()
			await process_frame

			career.reset_career(false)
			var loaded_mid: bool = career.load_from_path(save_path)
			room = packed.instantiate() as Node3D
			root.add_child(room)
			await process_frame
			await physics_frame

			player = room.get_node_or_null("Player") as HybridPlayerController
			pack_ctrl = room.get_node_or_null("DeskStation/PackOpeningRig") as PackOpeningController
			showcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
			shelf = room.get_node_or_null("DeskStation/TrophyShelfRig") as TrophyShelfController
			inspect = room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
			booth = room.get_node_or_null("RoomGeometry/StudioDecor/ConventionBoothRig") as ConventionBoothBuilder
			player.enter_desk_station(true)

			mid_reload_ok = (
				saved_mid and loaded_mid
				and career.grading_orders.size() == pre_orders and pre_orders >= 3
				and career.active_listings.size() == pre_listings and pre_listings >= 1
				and career.inventory.get_total_count() == pre_total
			)

		# Unboxing de cualquier paquete que haya llegado hoy
		var ready_orders: Array[GradingOrder] = career.get_ready_grading_orders()
		for ro: GradingOrder in ready_orders:
			if sim_day == 4:
				# Smoke test real de ShippingStationModal y MerchantHubModal en vivo
				var hud_sim: DeskHUD = room.get_node_or_null("DeskHUD") as DeskHUD
				if hud_sim != null:
					player.set_shipping_open(true)
					var sm_sim: ShippingStationModal = hud_sim.get_node_or_null("ShippingStationModal") as ShippingStationModal
					if sm_sim != null:
						sm_sim.set_active_tab("submit")
						sm_sim.set_active_tab("orders")
					player.set_shipping_open(false)
					player.set_market_open(true)
					var mm_sim: MerchantHubModal = hud_sim.get_node_or_null("MerchantHubModal") as MerchantHubModal
					if mm_sim != null:
						mm_sim.set_active_tab("shop")
						mm_sim.set_active_tab("sell")
						mm_sim.set_active_tab("hunt")
					player.set_market_open(false)
			var reps: Array[Dictionary] = career.unbox_grading_order(ro.order_id)
			if not reps.is_empty():
				unboxed_companies[ro.company_code] = true
				# Exhibir el mejor slab en repisa si hay espacio, y listar el resto para generar flujo de caja
				for r_idx: int in range(reps.size()):
					var rep_uid: String = str(reps[r_idx].get("uid", ""))
					var rep_entry: InventoryEntry = career.inventory.get_entry(rep_uid)
					if rep_entry == null:
						continue
					if r_idx == 0 and shelf.get_displayed_cards().size() < 3:
						shelf.spawn_inventory_card_to_shelf(rep_entry.card, -1, true, showcase)
					elif r_idx == 1:
						career.list_card_for_sale(rep_uid, maxf(2.0, career.estimate_entry_value(rep_entry) * 0.96))

		# Aceptar todas las ofertas de compradores online que llegaron
		var offer_ids: Array[String] = []
		for off: Dictionary in career.buyer_offers:
			offer_ids.append(str(off.get("offer_id", "")))
		for oid: String in offer_ids:
			var acc: Dictionary = career.accept_buyer_offer(oid)
			if bool(acc.get("ok", false)):
				expected_cash = snappedf(expected_cash + float(acc.get("payout_usd", 0.0)), 0.01)

		# Enviar a VGS en cuanto haya fondos (>= $30) para que regrese antes del Día 14 (7 días de espera)
		if not vgs_submitted and sim_day >= 4 and sim_day <= 7 and expected_cash >= 30.0:
			var elig_v: Array[InventoryEntry] = career.query_collection({"tab": "raw", "sort_by": "value_desc"})
			for ev: InventoryEntry in elig_v:
				if ev.location != InventoryEntry.LOC_IN_GRADING and ev.location != InventoryEntry.LOC_LISTED_FOR_SALE:
					career.try_change_card_protection(ev.card, "toploader")
					var v_uids: Array[String] = [ev.get_uid()]
					var sub_vgs: Dictionary = career.submit_grading_batch(v_uids, "VGS")
					if bool(sub_vgs.get("ok", false)):
						expected_cash = snappedf(expected_cash - float((sub_vgs["quote"] as Dictionary)["total_fee_usd"]), 0.01)
						vgs_submitted = true
					break

		# Día 8: reabastecer sobres y abrir 1 sobre adicional
		if sim_day == 8 and expected_cash >= 30.0:
			var b_bun: Dictionary = career.purchase_shop_item("bundle_6_packs")
			if bool(b_bun.get("ok", false)):
				expected_cash = snappedf(expected_cash - float((b_bun["item"] as Dictionary)["price_usd"]), 0.01)
				pack_ctrl.start_pack_opening(8808, true)
				pack_ctrl.complete_pack_tear(true)
				for _r8: int in range(5):
					pack_ctrl.reveal_next_card(true)

		# Fines de semana (Día 6 y Día 13): correr convención completa
		if sim_day == 6 or sim_day == 13:
			var conv_uids: Array[String] = []
			for ce: InventoryEntry in career.query_collection({"tab": "all", "sort_by": "value_desc"}):
				if conv_uids.size() >= 6:
					break
				if ce.location != InventoryEntry.LOC_IN_GRADING and ce.location != InventoryEntry.LOC_LISTED_FOR_SALE:
					conv_uids.append(ce.get_uid())
			var target_tier: String = "regional_expo" if (sim_day == 13 and career.profile.reputation_points >= 12 and expected_cash >= 70.0) else "local_meetup"
			var st_c: Dictionary = career.start_convention(target_tier, conv_uids, false)
			if bool(st_c.get("ok", false)):
				booth.populate_showcase(conv_uids)
				var total_e: int = int(career.active_convention.get("total_encounters", 6))
				for _k: int in range(total_e):
					var enc_c: Dictionary = career.active_convention.get("current_encounter", {}) as Dictionary
					if enc_c.is_empty():
						break
					var et: String = str(enc_c.get("type", ""))
					if et == "buy_haggle":
						var rh: Dictionary = career.resolve_convention_haggle("accept")
						if bool(rh.get("sold", false)):
							booth.remove_card_by_uid(str(rh.get("removed_uid", "")))
					elif et == "walkup_sell":
						if career.profile.cash_usd >= float(enc_c.get("asking_price_usd", 9999.0)) + 20.0:
							career.resolve_convention_walkup("buy")
						else:
							career.resolve_convention_walkup("pass")
					elif et == "live_trade":
						var rt: Dictionary = career.resolve_convention_trade(true)
						if bool(rt.get("traded", false)):
							booth.remove_card_by_uid(str(rt.get("removed_uid", "")))
					career.next_convention_encounter()
				var sum_c: Dictionary = career.finish_convention(false)
				expected_cash = snappedf(expected_cash + float(sum_c.get("net_profit_usd", 0.0)), 0.01)
				booth.clear_showcase()
				booth.visible = false

		# Verificar TODAS las invariantes de caja, inventario y 0 fantasmas 3D al cierre de cada día
		var inv_chk: Dictionary = _check_world_and_inventory_invariants(career, showcase, shelf, booth, expected_cash)
		if not bool(inv_chk.get("ok", false)) and all_invariants_ok:
			all_invariants_ok = false
			first_inv_error = "Día %d: %s" % [sim_day, str(inv_chk.get("reason", ""))]

		if sim_day < 14:
			career.advance_day()

	_assert_true(
		mid_reload_ok and all_invariants_ok
		and unboxed_companies.has("CGA") and unboxed_companies.has("LGA") and unboxed_companies.has("PCA") and unboxed_companies.has("VGS")
		and prospects_bought >= 1 and career.profile.conventions_completed == 2
		and career.profile.cards_sold_total >= 2 and career.profile.reputation_points >= 8
		and career.profile.current_day == 14,
		"Simulación de carrera completa de 14 días: 4 certificadoras unboxeadas, recarga mid-transit, 2 convenciones, caja exacta y 0 cartas fantasma",
		"mid=%s inv=%s (%s) cos=%s sold=%d conv=%d rep=%d cash=%.2f/%.2f" % [
			str(mid_reload_ok), str(all_invariants_ok), first_inv_error, str(unboxed_companies.keys()),
			career.profile.cards_sold_total, career.profile.conventions_completed, career.profile.reputation_points,
			career.profile.cash_usd, expected_cash
		]
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	SaveService.delete_save(save_path)
	await process_frame


func _test_comprehensive_polish_milestones_loupe_and_ux() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	# 1. milestones_config.json + MilestoneService evaluación, reclamo, anti-doble-reclamo y persistencia
	var miles_cfg: Dictionary = card_db.call("get_milestones_config")
	var raw_ml: Variant = miles_cfg.get("milestones", [])
	_assert_true(
		raw_ml is Array and (raw_ml as Array).size() == 14,
		"milestones_config.json cargado con 4 metas tutorial, 8 de carrera y 2 de Set Dex de otras expansiones"
	)

	career.reset_career(false)
	career.enforce_costs_in_headless = true
	var premature: Dictionary = career.claim_milestone("first_slab")
	career.profile.cards_graded_total = 1
	var cfg_vgs: Dictionary = card_db.call("get_grading_config", "VGS")
	var grail_card: CardInstance = CardInstance.create_new("uid_grail_m", "gpr_010", "set_01_origins", "gold_etched", CardCondition.create_from_params(555, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(grail_card, cfg_vgs)
	career.inventory.register_new_card(grail_card, InventoryEntry.LOC_SLAB_VAULT, -1, 1)

	var claimable_now: int = career.get_claimable_milestones_count()
	var cash_pre_m: float = career.profile.cash_usd
	var rep_pre_m: int = career.profile.reputation_points
	var claim_ok: Dictionary = career.claim_milestone("first_slab")
	var claim_dup: Dictionary = career.claim_milestone("first_slab")
	var claim_grail: Dictionary = career.claim_milestone("grail_owner")

	var m_save_path: String = "user://test_milestones_persist.json"
	SaveService.delete_save(m_save_path)
	career.save_to_path(m_save_path)
	career.reset_career(false)
	career.load_from_path(m_save_path)
	SaveService.delete_save(m_save_path)

	_assert_true(
		not bool(premature.get("ok", false))
		and claimable_now >= 2
		and bool(claim_ok.get("ok", false)) and not bool(claim_dup.get("ok", false))
		and bool(claim_grail.get("ok", false))
		and is_equal_approx(career.profile.cash_usd, cash_pre_m + 225.0)
		and career.profile.reputation_points == rep_pre_m + 18
		and career.profile.has_claimed_milestone("first_slab")
		and career.profile.has_claimed_milestone("grail_owner"),
		"MilestoneService evalúa, otorga efectivo+reputación, bloquea doble reclamo y persiste en disco",
		"claimable=%d cash=%.2f/%.2f rep=%d" % [claimable_now, career.profile.cash_usd, cash_pre_m + 225.0, career.profile.reputation_points]
	)

	# 2. Lupa de Tasación 10x (GradingService.build_loupe_observation)
	var obs_gem: Dictionary = GradingService.build_loupe_observation(
		CardInstance.create_new("obs_gem", "gpr_010", "set_01_origins", "gold_etched", CardCondition.create_from_params(1, 0.504, 0.502, 0.004, 0.005, 0.004, [], "", 0.51, 0.50))
	)
	var obs_mp: Dictionary = GradingService.build_loupe_observation(
		CardInstance.create_new("obs_mp", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(2, 0.73, 0.50, 0.01, 0.01, 0.01, [], "factory_miscut", 0.50, 0.50))
	)
	var obs_sc: Dictionary = GradingService.build_loupe_observation(
		CardInstance.create_new("obs_sc", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(3, 0.51, 0.50, 0.02, 0.02, 0.02, [{"uv": Vector2(0.5, 0.5), "angle": 0.2, "length": 0.2, "severity": 0.45}], "", 0.51, 0.50))
	)
	_assert_true(
		str(obs_gem.get("centering_verdict", "")).contains("VGS Sub-10")
		and str(obs_mp.get("centering_verdict", "")).contains("CGA ERROR 10")
		and int(obs_sc.get("scratch_count", 0)) == 1 and str(obs_sc.get("surface_verdict", "")).contains("rayón"),
		"Lupa de tasación diagnostica gemas 50/50, Misprints CGA ERROR y micro-rayones sin revelar nota final"
	)

	# 3. Escena 3D: [R] consume sobre en carrera (cierra exploit), funciona gratis en Sandbox, y UX cross-modal + Booth 3D highlight
	career.reset_career(false)
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var hud: DeskHUD = room.get_node_or_null("DeskHUD") as DeskHUD
	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
	var booth: ConventionBoothBuilder = room.get_node_or_null("RoomGeometry/StudioDecor/ConventionBoothRig") as ConventionBoothBuilder
	var guide: CenteringGuideOverlay = hud.get_node_or_null("CenteringGuideOverlay") as CenteringGuideOverlay
	var accessories: Node3D = room.get_node_or_null("RoomGeometry/StudioDecor/DeskCollectorAccessories") as Node3D
	var ship_light: OmniLight3D = room.get_node_or_null("RoomGeometry/StudioDecor/ShippingCornerLight") as OmniLight3D

	career.profile.sealed_packs = 1
	showcase.deal_random_pack_sample(12312)
	var packs_after_one: int = career.profile.sealed_packs
	var count_after_one: int = career.inventory.get_total_count()
	showcase.deal_random_pack_sample(12313)
	var blocked_at_zero: bool = (career.inventory.get_total_count() == count_after_one)
	career.set_sandbox_free_mode(true)
	showcase.deal_random_pack_sample(12314)
	var sandbox_allowed: bool = (career.inventory.get_total_count() == count_after_one + 5)
	career.set_sandbox_free_mode(false)
	_assert_true(
		packs_after_one == 0 and blocked_at_zero and sandbox_allowed,
		"Reparto rápido [R] consume sobres en Carrera (cierra exploit infinito) y permite reparto libre en Sandbox"
	)

	# CenteringGuideOverlay multi-empresa + Tema unificado + Accesorios 3D + Luz de envíos
	guide.configure_overlay("VGS", 0.85, Vector2(0.01, -0.01), false, "50/50 H")
	var th: Theme = StudioThemeBuilder.get_theme()
	hud.push_toast("Prueba de notificación HUD", Color("#FDE047"))
	_assert_true(
		guide.company_code == "VGS" and is_equal_approx(guide.zoom_ratio, 0.85)
		and th != null and accessories != null and ship_light != null,
		"Guía de centrado multi-empresa, StudioThemeBuilder, Toast HUD y accesorios 3D de estudio operativos"
	)

	# Cross-modal UX: Binder Set Dex + Favorita omitida en selección masiva de Envíos + Tab 4 Metas y Finanzas + Booth 3D highlight
	var all_e: Array[InventoryEntry] = career.inventory.get_all_entries()
	var fav_uid: String = all_e[0].get_uid()
	career.toggle_card_favorite(fav_uid)
	var binder_m: CollectionBinderModal = hud.get_node_or_null("CollectionBinderModal") as CollectionBinderModal
	var ship_m: ShippingStationModal = hud.get_node_or_null("ShippingStationModal") as ShippingStationModal
	var mkt_m: MerchantHubModal = hud.get_node_or_null("MerchantHubModal") as MerchantHubModal

	player.set_binder_open(true)
	binder_m.call("_on_tab_selected", "set_dex")
	player.set_binder_open(false)

	hud.call("_on_binder_send_to_grading", all_e[1].get_uid())
	var bulk_n: int = ship_m.select_eligible_hits_only()
	player.set_shipping_open(false)

	player.set_market_open(true)
	mkt_m.set_active_tab("career")
	mkt_m.set_active_tab("sell")
	player.set_market_open(false)

	var booth_uids: Array[String] = [all_e[0].get_uid(), all_e[1].get_uid()]
	booth.populate_showcase(booth_uids)
	booth.highlight_card_by_uid(all_e[1].get_uid())
	var hl_active: String = booth.get_highlighted_uid()
	booth.remove_card_by_uid(all_e[1].get_uid())
	var hl_cleared: String = booth.get_highlighted_uid()
	booth.clear_showcase()

	# 4 nuevos foleys procedurales
	var w_tick: AudioStreamWAV = DeskAudioManager.synthesize_clip("ui_tick", 0.03, 1450.0)
	var w_day: AudioStreamWAV = DeskAudioManager.synthesize_clip("day_chime", 0.34, 440.0)
	var w_err: AudioStreamWAV = DeskAudioManager.synthesize_clip("error_buzz", 0.16, 155.0)
	var w_mil: AudioStreamWAV = DeskAudioManager.synthesize_clip("milestone_fanfare", 0.52, 587.33)
	_assert_true(
		bulk_n >= 0 and hl_active == all_e[1].get_uid() and hl_cleared.is_empty()
		and w_tick != null and w_tick.data.size() > 500
		and w_day != null and w_day.data.size() > 1000
		and w_err != null and w_err.data.size() > 1000
		and w_mil != null and w_mil.data.size() > 1000,
		"Flujo cross-modal, resaltador 3D en vitrina de convención y 4 nuevos foleys procedurales verificados"
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame


func _test_block1_counterfeits_uv_and_authenticity_rejection() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	var pca_cfg: Dictionary = card_db.call("get_grading_config", "PCA")
	var chase_def: CardDefinition = card_db.call("get_card_def", "gpr_010") as CardDefinition

	# 1. Falsificación y tinta alterada rechazadas por certificadora ($0 valor, sin encapsular)
	var fake_cond: CardCondition = CardCondition.create_from_params(901, 0.50, 0.50, 0.0, 0.0, 0.0)
	fake_cond.authenticity_flag = "counterfeit"
	var fake_card: CardInstance = CardInstance.create_new("uid_fake_1", "gpr_010", "set_01_origins", "gold_etched", fake_cond)
	var fake_rep: Dictionary = GradingService.apply_grade_to_card(fake_card, pca_cfg)
	var fake_val: float = GradingService.estimate_value_usd(fake_card, chase_def, pca_cfg)

	var alt_cond: CardCondition = CardCondition.create_from_params(902, 0.50, 0.50, 0.0, 0.0, 0.0)
	alt_cond.authenticity_flag = "altered_ink"
	var alt_card: CardInstance = CardInstance.create_new("uid_alt_1", "gpr_010", "set_01_origins", "gold_etched", alt_cond)
	var alt_rep: Dictionary = GradingService.apply_grade_to_card(alt_card, pca_cfg)

	var obs_fake_pro: Dictionary = GradingService.build_loupe_observation(fake_card, true, true)
	var obs_alt_pro: Dictionary = GradingService.build_loupe_observation(alt_card, true, true)
	_assert_true(
		bool(fake_rep.get("rejected_authenticity", false)) and not fake_card.is_graded
		and is_zero_approx(fake_val) and bool(alt_rep.get("rejected_authenticity", false))
		and str(obs_fake_pro.get("authenticity_alert", "")) == "counterfeit"
		and str(obs_alt_pro.get("authenticity_alert", "")) == "altered_ink",
		"Bloque 1: Falsificaciones y tinta alterada son rechazadas ($0, sin encapsular) y alertadas por Escáner UV Pro"
	)

	# 2. Lote de envío devuelve falsificación al Álbum (no Bóveda) + disputa de venta online (-4 Rep, $0)
	career.reset_career(false)
	career.enforce_costs_in_headless = true
	career.profile.reputation_points = 10
	career.profile.cash_usd = 200.0
	var fake_for_batch: CardInstance = CardInstance.create_new("uid_fake_batch", "gpr_008", "set_01_origins", "holo_foil", CardCondition.from_dict(fake_cond.to_dict()))
	career.inventory.register_new_card(fake_for_batch, InventoryEntry.LOC_BINDER, -1, 1)
	var sub_f: Dictionary = career.submit_grading_batch(["uid_fake_batch"], "PCA")
	var ord_f: GradingOrder = sub_f.get("order", null) as GradingOrder
	career.profile.current_day = ord_f.due_day
	GradingSubmissionService.process_arrivals_for_day(career.profile.current_day, career.grading_orders)
	var unbox_f: Array[Dictionary] = career.unbox_grading_order(ord_f.order_id)
	var entry_after: InventoryEntry = career.inventory.get_entry("uid_fake_batch")
	var loc_after_unbox: String = entry_after.location if entry_after != null else ""

	# Intentar vender la carta falsa en mercado online -> disputa forense ($0 y -4 Rep)
	career.list_card_for_sale("uid_fake_batch", 10.0)
	MarketService.generate_offers_for_listings(
		career.profile.current_day,
		career.inventory,
		career.active_listings,
		career.buyer_offers,
		card_db.call("get_cards_by_id_map"),
		card_db.call("get_all_grading_companies"),
		card_db.call("get_market_config"),
		true
	)
	var offer_id_f: String = str(career.buyer_offers[0].get("offer_id", "")) if not career.buyer_offers.is_empty() else ""
	var disp_res: Dictionary = career.accept_buyer_offer(offer_id_f)
	_assert_true(
		not unbox_f.is_empty() and bool(unbox_f[0].get("rejected_authenticity", false))
		and loc_after_unbox == InventoryEntry.LOC_BINDER
		and career.profile.cards_graded_total == 0
		and bool(disp_res.get("counterfeit_dispute", false))
		and is_zero_approx(float(disp_res.get("payout_usd", 1.0)))
		and career.profile.reputation_points == 6,
		"Bloque 1: Unboxing rechaza carta falsa sin sumar gradeadas y venta online aplica disputa (-4 Rep, $0)"
	)

	# 3. Lámpara UV [U] en escena 3D activa shader uv_blacklight sin romper ciclo estándar de DeskLamp
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	var lamp: DeskLamp = room.get_node_or_null("DeskStation/DeskLamp") as DeskLamp
	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
	var first_card: Card3D = showcase.get_spawned_cards()[0] if not showcase.get_spawned_cards().is_empty() else null

	var uv_on: bool = lamp.toggle_uv_blacklight()
	var uv_param_on: float = float(first_card.get_front_material().get_shader_parameter("uv_blacklight")) if first_card != null else 0.0
	lamp.interact() # Debe salir de UV y pasar al siguiente modo estándar (5.2)
	var uv_after_interact: bool = lamp.uv_blacklight_active
	var energy_after_interact: float = lamp.get_current_energy()
	_assert_true(
		uv_on and is_equal_approx(uv_param_on, 1.0)
		and not uv_after_interact and is_equal_approx(energy_after_interact, 5.2),
		"Bloque 1: DeskLamp activa Luz Negra UV en Card3D y preserva ciclo estándar (2.6 -> 5.2 -> 0.0)"
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame


func _test_block2_crack_and_resubmit_cross_grade() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	var vgs_cfg: Dictionary = card_db.call("get_grading_config", "VGS")
	var pca_cfg: Dictionary = card_db.call("get_grading_config", "PCA")

	# 1. Cross-Grade real: frente 51/49 impecable + reverso 72/28 -> VGS 9.0 -> Crack con herramienta Pro (0% daño) -> PCA 10!
	var cg_cond: CardCondition = CardCondition.create_from_params(2026, 0.51, 0.50, 0.004, 0.004, 0.004, [], "", 0.72, 0.50)
	var cg_card: CardInstance = CardInstance.create_new("uid_cg_test", "gpr_009", "set_01_origins", "full_art_holo", cg_cond)
	GradingService.apply_grade_to_card(cg_card, vgs_cfg)
	var vgs_score_before: float = cg_card.grade_score

	career.reset_career(false)
	career.profile.grant_upgrade("slab_cracker_pro")
	career.inventory.register_new_card(cg_card, InventoryEntry.LOC_SLAB_VAULT, -1, 1)
	var crack_res: Dictionary = career.crack_card_slab("uid_cg_test")
	var loc_after_crack: String = career.inventory.get_entry("uid_cg_test").location
	GradingService.apply_grade_to_card(cg_card, pca_cfg)

	# 2. Comparar riesgo sin herramienta (25% determinista) vs con Cortador de Precisión (0%)
	var dmg_no_tool: int = 0
	var dmg_with_tool: int = 0
	for s_i: int in range(40):
		var c1: CardInstance = CardInstance.create_new("ck_a_%d" % s_i, "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(s_i + 1, 0.50, 0.50, 0.0, 0.0, 0.0))
		GradingService.apply_grade_to_card(c1, pca_cfg)
		if bool(GradingService.crack_slab(c1, false, s_i + 500).get("damaged", false)):
			dmg_no_tool += 1
		var c2: CardInstance = CardInstance.create_new("ck_b_%d" % s_i, "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(s_i + 1, 0.50, 0.50, 0.0, 0.0, 0.0))
		GradingService.apply_grade_to_card(c2, pca_cfg)
		if bool(GradingService.crack_slab(c2, true, s_i + 500).get("damaged", false)):
			dmg_with_tool += 1

	_assert_true(
		vgs_score_before < 9.5 and bool(crack_res.get("ok", false)) and not bool(crack_res.get("damaged", true))
		and loc_after_crack == InventoryEntry.LOC_BINDER
		and cg_card.grading_company == "PCA" and cg_card.psa_grade == 10
		and dmg_no_tool > 0 and dmg_no_tool < 25 and dmg_with_tool == 0,
		"Bloque 2: Crack & Resubmit convierte VGS %.1f en PCA 10 (0%% daño con Cortador vs %d/40 a mano)" % [vgs_score_before, dmg_no_tool]
	)
	career.reset_career(false)
	await process_frame


func _test_block3_multi_set_expansions_and_cosmos_holo() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	var set_ids: Array = card_db.call("get_set_ids")
	var eab_cards: Array = card_db.call("get_all_set_cards", "set_02_abyss")
	var ori_cards: Array = card_db.call("get_all_set_cards", "set_vintage_1999")
	var cosmos_mode: int = CardMaterialFactory.finish_to_mode("cosmos_holo")

	var eab_typed: Array[CardDefinition] = []
	for c: Variant in eab_cards:
		if c is CardDefinition:
			eab_typed.append(c)
	var ori_typed: Array[CardDefinition] = []
	for c: Variant in ori_cards:
		if c is CardDefinition:
			ori_typed.append(c)

	var eab_pack: Array[CardInstance] = PackGenerator.open_pack(eab_typed, 40404, card_db.call("get_set_pack_config", "set_02_abyss"))
	var ori_pack: Array[CardInstance] = PackGenerator.open_pack(ori_typed, 19991, card_db.call("get_set_pack_config", "set_vintage_1999"))

	var econ_cfg: Dictionary = card_db.call("get_economy_config")
	var shop_items: Array[Dictionary] = EconomyService.get_shop_catalog(econ_cfg)
	var has_eab_shop: bool = false
	var has_ori_shop: bool = false
	for sh: Dictionary in shop_items:
		if str(sh.get("set_id", "")) == "set_02_abyss":
			has_eab_shop = true
		if str(sh.get("set_id", "")) == "set_vintage_1999":
			has_ori_shop = true

	career.reset_career(false)
	career.enforce_costs_in_headless = true
	var buy_eab: Dictionary = career.purchase_shop_item("eab_single_pack")
	career.set_selected_pack_set_id("set_02_abyss")
	var consume_eab: Dictionary = career.try_consume_pack_for_opening()
	career.enforce_costs_in_headless = false
	career.reset_career(false)

	_assert_true(
		set_ids.size() == 3 and eab_cards.size() == 14 and ori_cards.size() == 12
		and cosmos_mode == 5
		and eab_pack.size() == 5 and eab_pack[4].set_id == "set_02_abyss"
		and ori_pack.size() == 5 and ori_pack[4].set_id == "set_vintage_1999"
		and has_eab_shop and not has_ori_shop
		and bool(buy_eab.get("ok", false)) and bool(consume_eab.get("ok", false))
		and str(consume_eab.get("set_id", "")) == "set_02_abyss",
		"Bloque 3: 3 expansiones cargadas (GPR/EAB/ORI 1999), shader finish_mode=5 (cosmos_holo), ORI descatalogado en tienda y stock por set"
	)


func _test_block4_vip_bounties_and_night_auctions() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	career.reset_career(false)
	career.enforce_costs_in_headless = true
	career.profile.cash_usd = 500.0
	career.ensure_bounties_and_auctions(true)

	var bounties_cnt: int = career.active_bounties.size()
	var auctions_cnt: int = career.daily_auctions.size()

	# Cumplir el Encargo VIP de grado 10 (que entrega sobre Vintage 1999 de bono!)
	var grail_bounty_id: String = ""
	for b: Dictionary in career.active_bounties:
		if int(b.get("bonus_vintage_pack", 0)) > 0:
			grail_bounty_id = str(b.get("bounty_id", ""))
			break
	var pca_cfg: Dictionary = card_db.call("get_grading_config", "PCA")
	var perf_slab: CardInstance = CardInstance.create_new("uid_vip_10", "gpr_009", "set_01_origins", "full_art_holo", CardCondition.create_from_params(707, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(perf_slab, pca_cfg)
	career.inventory.register_new_card(perf_slab, InventoryEntry.LOC_SLAB_VAULT, -1, 1)
	var cash_pre_vip: float = career.profile.cash_usd
	var vip_res: Dictionary = career.fulfill_vip_bounty(grail_bounty_id, "uid_vip_10")
	var ori_packs_after_vip: int = career.profile.get_packs_for_set("set_vintage_1999")

	# Pujar y ganar la Subasta Nocturna del Sobre Vintage 1999 (lote 0) y del Slab Cross-Grade (lote 1)
	var lot0_id: String = str(career.daily_auctions[0].get("lot_id", ""))
	var lot0_status: String = ""
	for _r: int in range(6):
		var br: Dictionary = career.bid_on_auction(lot0_id)
		lot0_status = str(br.get("status", ""))
		if lot0_status != "open":
			break
	var ori_packs_after_auc: int = career.profile.get_packs_for_set("set_vintage_1999")

	_assert_true(
		bounties_cnt == 3 and auctions_cnt == 3
		and bool(vip_res.get("ok", false))
		and float(vip_res.get("payout_usd", 0.0)) > 80.0
		and ori_packs_after_vip >= 1
		and (lot0_status == "won" or lot0_status == "lost")
		and (lot0_status != "won" or ori_packs_after_auc == ori_packs_after_vip + 1),
		"Bloque 4: 3 Encargos VIP (sobrepago + bono Sobre 1999) y 3 Subastas Nocturnas con pujas interactivas operativas",
		"b=%d a=%d vip=%s gain=%.2f ori=%d lot=%s auc_ori=%d" % [bounties_cnt, auctions_cnt, str(vip_res.get("reason", "")), career.profile.cash_usd - cash_pre_vip, ori_packs_after_vip, lot0_status, ori_packs_after_auc]
	)

	career.enforce_costs_in_headless = false
	career.reset_career(false)


func _test_block5_studio_upgrades_cleaning_and_neighbor_booths() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame

	var props_builder: StudioPropsBuilder = room.get_node_or_null("RoomGeometry/StudioDecor") as StudioPropsBuilder
	var booth: ConventionBoothBuilder = room.get_node_or_null("RoomGeometry/StudioDecor/ConventionBoothRig") as ConventionBoothBuilder
	var hud: DeskHUD = room.get_node_or_null("DeskHUD") as DeskHUD

	career.enforce_costs_in_headless = true
	career.profile.cash_usd = 600.0

	# 1. Polvo superficial baja la nota; sin kit falla limpieza; tras comprar las 4 mejoras se ven en 3D y limpia a 10
	var dusty_cond: CardCondition = CardCondition.create_from_params(808, 0.50, 0.50, 0.0, 0.0, 0.005)
	dusty_cond.surface_dust = 0.095
	var dusty_card: CardInstance = CardInstance.create_new("uid_dusty", "gpr_010", "set_01_origins", "gold_etched", dusty_cond)
	var pca_cfg: Dictionary = card_db.call("get_grading_config", "PCA")
	var grade_dirty: int = int(GradingService.evaluate_condition(dusty_cond, pca_cfg).get("grade", 10))
	var clean_blocked: Dictionary = career.clean_card_surface(dusty_card)

	var all_bought: bool = true
	for upg_id: String in ["microfiber_kit", "uv_pro_scanner", "slab_cracker_pro", "wall_display_case"]:
		var r_u: Dictionary = career.purchase_upgrade(upg_id)
		if not bool(r_u.get("ok", false)):
			all_bought = false

	var clean_ok: Dictionary = career.clean_card_surface(dusty_card)
	var grade_clean: int = int(GradingService.evaluate_condition(dusty_cond, pca_cfg).get("grade", 0))

	var visible_props: int = 0
	for pname: String in ["UpgradeProp_MicrofiberKit", "UpgradeProp_UvScannerRing", "UpgradeProp_SlabCrackerTool", "UpgradeProp_WallGrailCase"]:
		var pnode: Node3D = props_builder.get_node_or_null(pname) as Node3D
		if pnode != null and pnode.visible:
			visible_props += 1

	# 2. Vitrina mural (+12 Hype) y 3 stands vecinos explorables en 3D
	var hype_no_case: Dictionary = ConventionService.compute_booth_hype([], card_db.call("get_cards_by_id_map"), card_db.call("get_all_grading_companies"), false)
	var hype_with_case: Dictionary = ConventionService.compute_booth_hype([], card_db.call("get_cards_by_id_map"), card_db.call("get_all_grading_companies"), true)

	var showcase_uids: Array[String] = []
	for e: InventoryEntry in career.inventory.get_all_entries():
		if showcase_uids.size() < 3:
			showcase_uids.append(e.get_uid())
	career.start_convention("local_meetup", showcase_uids, true)
	var nb_list: Array[Dictionary] = career.get_neighbor_booths()
	var nb0_items: Array = nb_list[0]["items"] if (not nb_list.is_empty() and nb_list[0]["items"] is Array) else []
	var pack_item_id: String = str((nb0_items[0] as Dictionary).get("item_id", "")) if not nb0_items.is_empty() else ""
	var nb_buy_res: Dictionary = career.buy_from_neighbor_booth(0, pack_item_id, false)
	booth.populate_neighbor_booth(1, nb_list[1])
	var nb_anchor_ok: bool = (booth.get_neighbor_camera_anchor(1) != null and booth.get_neighbor_camera_anchor(1) != booth.get_camera_anchor())
	booth.clear_showcase()

	# Verificar también Tab 5 del MerchantHubModal sin errores
	var mkt_m: MerchantHubModal = hud.get_node_or_null("MerchantHubModal") as MerchantHubModal
	mkt_m.open_modal("vip")
	mkt_m.close_modal()

	_assert_true(
		grade_dirty < 10 and not bool(clean_blocked.get("ok", false))
		and all_bought and visible_props == 4
		and bool(clean_ok.get("ok", false)) and grade_clean == 10
		and int(hype_with_case.get("hype_score", 0)) == int(hype_no_case.get("hype_score", 0)) + 12
		and nb_list.size() == 3 and bool(nb_buy_res.get("bought", false))
		and career.profile.get_packs_for_set("set_vintage_1999") >= 1 and nb_anchor_ok,
		"Bloque 5: 4 mejoras físicas 3D, limpieza microfibra (sube nota a 10), +12 Hype vitrina y 3 stands vecinos 3D operativos"
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame


func _test_block6_main_menu_three_slots_and_ci() -> void:
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if career == null:
		return

	# 1. 3 ranuras independientes (sobre la carpeta de prueba aislada) + retrocompatibilidad Ranura 1 == DEFAULT_SAVE_PATH
	var p1: String = SaveService.get_slot_path(1)
	var p2: String = SaveService.get_slot_path(2)
	var p3: String = SaveService.get_slot_path(3)
	SaveService.delete_save(p2)
	SaveService.delete_save(p3)

	career.switch_save_slot(2, true)
	career.profile.cash_usd = 432.10
	career.profile.current_day = 5
	career.save_now()

	career.switch_save_slot(3, true)
	career.profile.cash_usd = 987.65
	career.profile.current_day = 9
	career.save_now()

	var sums: Array[Dictionary] = career.get_slot_summaries()
	career.switch_save_slot(2, false)
	var loaded_slot2_ok: bool = (career.profile.current_day == 5 and is_equal_approx(career.profile.cash_usd, 432.10))

	# 2. MainMenuOverlay oculto automáticamente en headless, pero operativo al abrir explícitamente
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	var hud: DeskHUD = room.get_node_or_null("DeskHUD") as DeskHUD
	var menu: MainMenuOverlay = hud.get_main_menu()
	var hidden_in_headless: bool = (menu != null and not menu.visible)
	hud.open_main_menu()
	var opened_explicitly: bool = (menu != null and menu.visible)
	hud.close_main_menu()

	# 3. Nuevos foleys + CI sigiloso presente
	var w_uv: AudioStreamWAV = DeskAudioManager.synthesize_clip("uv_hum", 0.145, 185.0)
	var w_ck: AudioStreamWAV = DeskAudioManager.synthesize_clip("slab_crack", 0.170, 1280.0)
	var w_cw: AudioStreamWAV = DeskAudioManager.synthesize_clip("cloth_wipe", 0.150, 440.0)
	var ci_exists: bool = FileAccess.file_exists("res://.github/workflows/ci.yml")

	_assert_true(
	SaveService.DEFAULT_SAVE_PATH == "user://" + SaveService.slot_file_name(1) and p1 != p2 and p2 != p3
		and p2.find("_test_slots") >= 0 and p3.find("_test_slots") >= 0
		and sums.size() == 3 and bool(sums[1].get("exists", false)) and bool(sums[2].get("exists", false))
		and loaded_slot2_ok and hidden_in_headless and opened_explicitly
		and w_uv != null and w_uv.data.size() > 1000
		and w_ck != null and w_ck.data.size() > 1000
		and w_cw != null and w_cw.data.size() > 1000
		and ci_exists,
		"Bloque 6: 3 ranuras independientes, MainMenuOverlay (oculto en headless), 3 foleys UV/Crack/Limpieza y CI sigiloso verificados"
	)

	root.remove_child(room)
	room.free()
	SaveService.delete_save(p2)
	SaveService.delete_save(p3)
	career.active_slot = 1
	career._active_save_path = SaveService.get_slot_path(1)
	career.reset_career(false)
	await process_frame


func _test_pack_fresh_vs_used_profiles() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	if card_db == null:
		return
	var pca_cfg: Dictionary = card_db.call("get_grading_config", "PCA")
	var pack_cfg: Dictionary = card_db.call("get_set_pack_config", "set_01_origins")
	var raw_cards: Variant = card_db.call("get_all_set_cards", "set_01_origins")
	var set_cards: Array[CardDefinition] = []
	if raw_cards is Array:
		for item: Variant in (raw_cards as Array):
			if item is CardDefinition:
				set_cards.append(item)

	# 1. 100 sobres nuevos (500 cartas Pack Fresh): 95%+ en PCA 8-10, 0 bordes comidos, 0 rayones diagonales
	var total_pf: int = 0
	var non_mp_pf: int = 0
	var pf_10: int = 0
	var pf_9: int = 0
	var pf_8: int = 0
	var pf_8_to_10: int = 0
	var pf_misprints: int = 0
	var pf_bad_edge: int = 0
	var pf_diagonal_scratches: int = 0
	var pf_print_lines_seen: int = 0

	for p_i: int in range(100):
		var pack: Array[CardInstance] = PackGenerator.open_pack(set_cards, 80000 + p_i, pack_cfg)
		for c: CardInstance in pack:
			total_pf += 1
			var cond: CardCondition = c.condition
			if cond.edge_wear > 0.012:
				pf_bad_edge += 1
			for s: Dictionary in cond.scratches:
				if CardCondition.is_axis_aligned_print_line(s):
					pf_print_lines_seen += 1
				else:
					pf_diagonal_scratches += 1
			if not cond.detect_misprint_kind().is_empty():
				pf_misprints += 1
			else:
				non_mp_pf += 1
				var g: int = int(GradingService.evaluate_condition(cond, pca_cfg).get("grade", 0))
				if g == 10:
					pf_10 += 1
				elif g == 9:
					pf_9 += 1
				elif g == 8:
					pf_8 += 1
				if g >= 8 and g <= 10:
					pf_8_to_10 += 1

	var r10: float = float(pf_10) / float(maxi(1, non_mp_pf))
	var r9: float = float(pf_9) / float(maxi(1, non_mp_pf))
	var r8: float = float(pf_8) / float(maxi(1, non_mp_pf))
	var r810: float = float(pf_8_to_10) / float(maxi(1, non_mp_pf))
	var rmp: float = float(pf_misprints) / float(maxi(1, total_pf))
	_assert_true(
		total_pf == 500
		and r810 >= 0.98
		and r10 >= 0.33 and r10 <= 0.47
		and r9 >= 0.42 and r9 <= 0.54
		and r8 >= 0.06 and r8 <= 0.16
		and rmp < 0.025
		and pf_bad_edge == 0
		and pf_diagonal_scratches == 0
		and pf_print_lines_seen > 0,
		"Pack Fresh (500 cartas): %.1f%% en PCA 8-10 (10=%.1f%%, 9=%.1f%%, 8=%.1f%%, misprints=%.1f%%), 0 bordes comidos, 0 rayones diagonales" % [
			r810 * 100.0, r10 * 100.0, r9 * 100.0, r8 * 100.0, rmp * 100.0
		],
		"bad_edge=%d diag=%d pl=%d" % [pf_bad_edge, pf_diagonal_scratches, pf_print_lines_seen]
	)

	# 2. 120 cartas usadas (create_used_condition): desgaste real PCA 3-8, bordes usados y rayones diagonales humanos
	var used_in_range: int = 0
	var used_gem_or_mint: int = 0
	var used_diag_count: int = 0
	var used_edge_sum: float = 0.0
	var used_grades_seen: Dictionary = {}

	for u_i: int in range(120):
		var u_cond: CardCondition = CardCondition.create_used_condition(9000 + u_i, "mixed")
		used_edge_sum += u_cond.edge_wear
		for s: Dictionary in u_cond.scratches:
			if not CardCondition.is_axis_aligned_print_line(s):
				used_diag_count += 1
		var ug: int = int(GradingService.evaluate_condition(u_cond, pca_cfg).get("grade", 0))
		used_grades_seen[ug] = true
		if ug >= 3 and ug <= 8:
			used_in_range += 1
		if ug >= 9:
			used_gem_or_mint += 1

	var avg_used_edge: float = used_edge_sum / 120.0
	_assert_true(
		used_in_range == 120 and used_gem_or_mint == 0
		and avg_used_edge > 0.10
		and used_diag_count >= 120
		and used_grades_seen.size() >= 3,
		"Perfil Played/Used (120 cartas): 100%% en PCA 3-8 (0 Gem/Mint), borde medio %.2f y %d rayones diagonales" % [avg_used_edge, used_diag_count],
		"in_range=%d gem_mint=%d grades=%s" % [used_in_range, used_gem_or_mint, str(used_grades_seen.keys())]
	)


func _test_tcg_shop_and_rip_it_gameplay_ux() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	var events: Node = root.get_node_or_null("GameEvents")
	if card_db == null or career == null or events == null:
		return

	career.reset_career(false)
	career.enforce_costs_in_headless = true

	# 1. register_opened_pack retorna flags exactos de descubrimiento Set Dex (is_new_dex)
	var cdef1: CardDefinition = card_db.call("get_card_def", "gpr_001") as CardDefinition
	var cdef9: CardDefinition = card_db.call("get_card_def", "gpr_009") as CardDefinition
	var first_a: CardInstance = CardInstance.create_new("ux_dex_a1", "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(7101, 0.50, 0.50, 0.0, 0.0, 0.0))
	var first_b: CardInstance = CardInstance.create_new("ux_dex_b1", "gpr_009", "set_01_origins", "full_art_holo", CardCondition.create_from_params(7102, 0.50, 0.50, 0.0, 0.0, 0.0))
	var flags_first: Array[bool] = career.register_opened_pack([first_a, first_b])
	var second_a: CardInstance = CardInstance.create_new("ux_dex_a2", "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(7103, 0.56, 0.50, 0.05, 0.0, 0.0))
	var second_b: CardInstance = CardInstance.create_new("ux_dex_b2", "gpr_009", "set_01_origins", "full_art_holo", CardCondition.create_from_params(7104, 0.54, 0.50, 0.03, 0.0, 0.0))
	var flags_second: Array[bool] = career.register_opened_pack([second_a, second_b])
	_assert_true(
		flags_first.size() == 2 and flags_first[0] and flags_first[1]
		and flags_second.size() == 2 and (not flags_second[0]) and (not flags_second[1]),
		"register_opened_pack marca true solo en variantes recién descubiertas en Set Dex y false en repetidas",
		"f1=%s f2=%s" % [str(flags_first), str(flags_second)]
	)

	# 2. Instanciar escena completa para validar Fast-Rip [Q], Auto-Sleeve Hits, PackSummaryOverlay, Quick-List [I] y Hover Telemetry
	career.reset_career(false)
	career.profile.add_packs_for_set("set_01_origins", 5)
	career.profile.penny_sleeves = 20
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var pack_ctrl: PackOpeningController = room.get_node_or_null("DeskStation/PackOpeningRig") as PackOpeningController
	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
	var station: DeskStationController = room.get_node_or_null("DeskStation") as DeskStationController
	var inspect: CardInspectionController = room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
	var hud: DeskHUD = room.get_node_or_null("DeskHUD") as DeskHUD

	pack_ctrl.set_auto_sleeve_hits(true)
	pack_ctrl.start_pack_opening(4242, false)
	var was_active: bool = pack_ctrl.is_active()
	var fast_count: int = pack_ctrl.reveal_all_remaining_fast()
	var mat_after_fast: Array[Card3D] = showcase.get_spawned_cards()
	var all_hits_sleeved: bool = true
	for mc: Card3D in mat_after_fast:
		if mc != null and mc.card_inst != null:
			var me: InventoryEntry = career.inventory.get_entry(mc.card_inst.instance_uid)
			if me != null and career.estimate_entry_value(me) >= 4.0 and mc.card_inst.protection != "sleeved":
				all_hits_sleeved = false
	var summary_ov: PackSummaryOverlay = hud.get_pack_summary_overlay() if hud != null else null
	var stayed_nonblocking_hl: bool = summary_ov != null and not summary_ov.visible
	if summary_ov != null:
		summary_ov.open_summary({
			"interactive": true,
			"set_id": "set_01_origins",
			"pack_cost_usd": 4.50,
			"total_value_usd": 12.50,
			"net_usd": 8.00,
			"new_dex_count": 2,
			"streak": 1,
			"cards": [
				{
					"uid": mat_after_fast[0].card_inst.instance_uid if not mat_after_fast.is_empty() else "",
					"definition_id": "gpr_001",
					"name": cdef1.name if cdef1 != null else "A",
					"collector_number": "001/010",
					"set_id": "set_01_origins",
					"rarity": "common",
					"finish": "standard",
					"protection": "raw",
					"market_value_usd": 1.25,
					"projected_pca10_usd": 6.25,
					"is_new_dex": true,
					"copy_count": 1,
					"is_gem_candidate": true,
				}
			],
		})
	var summary_opened_ok: bool = summary_ov != null and summary_ov.visible
	if summary_ov != null:
		summary_ov.close_summary()
	var summary_closed_ok: bool = summary_ov != null and not summary_ov.visible
	_assert_true(
		was_active and fast_count == 5 and pack_ctrl.current_state == PackOpeningController.State.IDLE
		and pack_ctrl.session_rip_streak >= 1 and mat_after_fast.size() == 5 and all_hits_sleeved
		and stayed_nonblocking_hl and summary_opened_ok and summary_closed_ok,
		"Fast-Rip [Q] completa las 5 cartas a IDLE con Auto-Sleeve en hits >=$4, racha activa y PackSummaryOverlay funcional sin bloquear headless",
		"fast=%d mat=%d hits_slv=%s hl=%s open=%s" % [fast_count, mat_after_fast.size(), str(all_hits_sleeved), str(stayed_nonblocking_hl), str(summary_opened_ok)]
	)

	# 3. Bulk-Sell Repetidas preserva SIEMPRE la mejor copia para Set Dex, omite favoritas/slabs y elimina fantasmas del tapete
	career.reset_career(false)
	showcase.clear_cards()
	var keep_best: CardInstance = CardInstance.create_new("ux_dup_best", "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(7201, 0.50, 0.50, 0.0, 0.0, 0.0))
	var sell_dupe: CardInstance = CardInstance.create_new("ux_dup_sell", "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(7202, 0.62, 0.50, 0.14, 0.05, 0.04))
	var fav_dupe: CardInstance = CardInstance.create_new("ux_dup_fav", "gpr_002", "set_01_origins", "standard", CardCondition.create_from_params(7203, 0.61, 0.50, 0.12, 0.05, 0.03))
	var slab_dupe: CardInstance = CardInstance.create_new("ux_dup_slab", "gpr_002", "set_01_origins", "standard", CardCondition.create_from_params(7204, 0.55, 0.50, 0.04, 0.0, 0.0))
	slab_dupe.is_graded = true
	slab_dupe.protection = "slabbed"
	slab_dupe.grading_company = "PCA"
	slab_dupe.psa_grade = 9
	slab_dupe.grade_score = 9.0
	slab_dupe.grade_label = "PCA 9"

	career.inventory.upsert_card(keep_best, InventoryEntry.LOC_BINDER)
	career.inventory.upsert_card(sell_dupe, InventoryEntry.LOC_PLAYMAT, 0)
	showcase.spawn_inventory_card_to_mat(sell_dupe, 0, true)
	career.inventory.upsert_card(fav_dupe, InventoryEntry.LOC_BINDER)
	career.inventory.toggle_favorite("ux_dup_fav")
	career.inventory.upsert_card(slab_dupe, InventoryEntry.LOC_SLAB_VAULT)

	var dupes_query: Array[InventoryEntry] = career.query_collection({"tab": "dupes"})
	var cash_pre_bulk: float = career.profile.cash_usd
	var bulk_res: Dictionary = career.sell_duplicate_bulk(8.0)
	var sold_payout: float = float(bulk_res.get("payout_usd", 0.0))
	_assert_true(
		dupes_query.size() == 1 and dupes_query[0].get_uid() == "ux_dup_sell"
		and bool(bulk_res.get("ok", false)) and int(bulk_res.get("count", 0)) == 1
		and is_equal_approx(career.profile.cash_usd - cash_pre_bulk, sold_payout)
		and career.inventory.get_card("ux_dup_sell") == null
		and showcase.find_card_by_uid("ux_dup_sell") == null
		and career.inventory.get_card("ux_dup_best") != null
		and career.inventory.get_card("ux_dup_fav") != null
		and career.inventory.get_card("ux_dup_slab") != null,
		"Bulk-Sell Repetidas liquida solo copias sobrantes no favoritas/raw, conserva mejor copia Set Dex, paga efectivo exacto y limpia tapete 3D",
		"q=%d ok=%s cnt=%d best=%s fav=%s slab=%s" % [dupes_query.size(), str(bulk_res.get("ok", false)), int(bulk_res.get("count", 0)), str(career.inventory.get_card("ux_dup_best") != null), str(career.inventory.get_card("ux_dup_fav") != null), str(career.inventory.get_card("ux_dup_slab") != null)]
	)

	# 4. Venta Directa Mayorista: funciona en cartas genuinas y rechaza falsificaciones
	var fake_cond: CardCondition = CardCondition.create_from_params(7301, 0.50, 0.50, 0.0, 0.0, 0.0)
	fake_cond.authenticity_flag = "counterfeit"
	var fake_inst: CardInstance = CardInstance.create_new("ux_fake_direct", "gpr_009", "set_01_origins", "full_art_holo", fake_cond)
	career.inventory.upsert_card(fake_inst, InventoryEntry.LOC_BINDER)
	var fake_res: Dictionary = career.quick_sell_card_direct("ux_fake_direct")
	var cash_pre_direct: float = career.profile.cash_usd
	var real_res: Dictionary = career.quick_sell_card_direct("ux_dup_best")
	_assert_true(
		(not bool(fake_res.get("ok", true))) and career.inventory.get_card("ux_fake_direct") != null
		and bool(real_res.get("ok", false)) and float(real_res.get("payout_usd", 0.0)) > 0.0
		and is_equal_approx(career.profile.cash_usd - cash_pre_direct, float(real_res.get("payout_usd", 0.0)))
		and career.inventory.get_card("ux_dup_best") == null,
		"quick_sell_card_direct paga efectivo inmediato por cartas auténticas y rechaza falsificaciones UV"
	)

	# 5. Hover Telemetry 3D y Quick-List [I] desde Inspección 360°
	var list_inst: CardInstance = CardInstance.create_new("ux_quick_list", "gpr_009", "set_01_origins", "full_art_holo", CardCondition.create_from_params(7401, 0.50, 0.50, 0.0, 0.0, 0.0))
	career.inventory.upsert_card(list_inst, InventoryEntry.LOC_PLAYMAT, 2)
	var list_card3d: Card3D = showcase.spawn_inventory_card_to_mat(list_inst, 2, true)
	var hover_state: Dictionary = {"active": false, "value": 0.0, "known": false}
	var hover_cb: Callable = func(is_hov: bool, payload: Dictionary) -> void:
		hover_state["active"] = is_hov
		hover_state["value"] = float(payload.get("market_value_usd", 0.0))
		hover_state["known"] = bool(payload.get("price_known", false))
	events.connect("card_hover_telemetry_changed", hover_cb)
	# Sin escanear con Coleqtr la etiqueta no conoce el precio; tras escanear sí.
	station._emit_hover_telemetry(list_card3d, false)
	var hidden_before_scan: bool = bool(hover_state["active"]) and not bool(hover_state["known"]) and float(hover_state["value"]) < 0.0
	career.scan_card_price(list_inst)
	station._emit_hover_telemetry(list_card3d, false)
	var hover_on_ok: bool = hidden_before_scan and bool(hover_state["known"]) and float(hover_state["value"]) > 0.0
	station.clear_hovered_card()
	var hover_off_ok: bool = not bool(hover_state["active"])
	events.disconnect("card_hover_telemetry_changed", hover_cb)

	inspect.begin_inspection(list_card3d, true)
	var ql_res: Dictionary = inspect.quick_list_inspected_card()
	var pinned_m: Dictionary = career.get_next_pinned_milestone()
	_assert_true(
		hover_on_ok and hover_off_ok
		and bool(ql_res.get("ok", false)) and not inspect.is_active()
		and career.active_listings.has("ux_quick_list")
		and showcase.find_card_by_uid("ux_quick_list") == null
		and not pinned_m.is_empty() and pinned_m.has("title") and pinned_m.has("progress_ratio"),
		"Etiqueta flotante 3D de precio, publicación rápida [I] desde inspección 360° y meta fijada del Dashboard funcionan de extremo a extremo",
		"hov_on=%s hov_off=%s ql=%s listed=%s pin=%s" % [str(hover_on_ok), str(hover_off_ok), str(ql_res.get("ok", false)), str(career.active_listings.has("ux_quick_list")), str(pinned_m.get("id", ""))]
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame

func _test_coleqtr_price_app_and_dealer_conventions() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return
	career.reset_career(false)
	career.enforce_costs_in_headless = true
	career.profile.current_day = 6
	career.profile.cash_usd = 2000.0

	# 1. Guía de precios determinista: historial de 30 días que termina en el precio de hoy, notas, ventas y dealer
	var price_cfg: Dictionary = career.get_price_guide_config()
	var cdef8: CardDefinition = card_db.call("get_card_def", "gpr_008") as CardDefinition
	var raw_card: CardInstance = CardInstance.create_new("cq_raw", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(8801, 0.50, 0.50, 0.0, 0.0, 0.0))
	var q1: Dictionary = career.quote_card(raw_card)
	var q2: Dictionary = career.quote_card(raw_card)
	var hist: Array = q1.get("history", [])
	var mkt: float = float(q1.get("market_usd", 0.0))
	var dealer: Dictionary = q1.get("dealer", {})
	var expected_cash: float = snappedf(mkt * float(dealer.get("cash_pct", 0.0)), 0.01)
	var graded_v: Array = q1.get("graded", [])
	var sales_v: Array = q1.get("recent_sales", [])
	var idx_hot: float = PriceGuideService.market_index(cdef8, "holo_foil", 6, price_cfg, career.call("_get_market_config"))
	_assert_true(
		not price_cfg.is_empty() and mkt > 0.0 and is_equal_approx(mkt, float(q2.get("market_usd", -1.0)))
		and hist.size() == int(price_cfg.get("history_days", 30)) and is_equal_approx(float(hist[hist.size() - 1]), mkt)
		and graded_v.size() >= 4 and sales_v.size() == int((price_cfg.get("comps", {}) as Dictionary).get("count", 6))
		and is_equal_approx(float(dealer.get("buy_cash_usd", 0.0)), expected_cash)
		and idx_hot > 0.7 and idx_hot < 1.4
		and str(q1.get("grade_tag", "")) == "RAW" and float(q1.get("raw_nm_usd", 0.0)) > 0.0,
		"Coleqtr: cotización determinista con historial 30d, precios por nota, ventas recientes y calculadora de dealer",
		"mkt=%.2f hist=%d graded=%d sales=%d cash=%.2f/%.2f" % [mkt, hist.size(), graded_v.size(), sales_v.size(), float(dealer.get("buy_cash_usd", 0.0)), expected_cash]
	)

	# 2. Escanear para saber: sin escaneo no hay precio conocido; el escaneo persiste en el guardado
	career.inventory.register_new_card(raw_card, InventoryEntry.LOC_BINDER, -1, 6)
	var unknown_before: bool = (not career.is_card_price_known(raw_card)) and career.get_known_app_price(raw_card) < 0.0
	var sq: Dictionary = career.scan_card_price(raw_card)
	var known_after: bool = career.is_card_price_known(raw_card) and is_equal_approx(career.get_known_app_price(raw_card), mkt)
	var restored: PlayerProfile = PlayerProfile.from_dict(career.profile.to_dict())
	var pf: Dictionary = career.get_price_portfolio()
	var auto_pack: CardInstance = CardInstance.create_new("cq_pack", "gpr_002", "set_01_origins", "standard", CardCondition.create_from_params(8802, 0.50, 0.50, 0.0, 0.0, 0.0))
	career.register_opened_pack([auto_pack])
	_assert_true(
		unknown_before and known_after and bool(sq.get("first_scan", false))
		and restored.has_price_scan(PriceGuideService.variant_key(raw_card))
		and int(pf.get("scanned_count", 0)) == 1 and is_equal_approx(float(pf.get("total_usd", 0.0)), mkt)
		and career.is_card_price_known(auto_pack),
		"Escanear para saber: precio oculto hasta escanear, portafolio de la app, persistencia y autoescaneo al abrir sobres"
	)

	# 3. Convención estilo dealer: vendedor ancla al precio de la app, ofertas por % con contraoferta y comprador con cel
	var my_slab: CardInstance = CardInstance.create_new("cq_slab", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(8803, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(my_slab, card_db.call("get_grading_config", "PCA"))
	career.inventory.register_new_card(my_slab, InventoryEntry.LOC_SLAB_VAULT, -1, 6)
	var defs_map: Dictionary = card_db.call("get_cards_by_id_map")
	var companies: Dictionary = card_db.call("get_all_grading_companies")
	var mkt_cfg: Dictionary = career.call("_get_market_config")
	var set_cards: Array[CardDefinition] = card_db.call("get_all_set_cards", "set_01_origins")
	var sess: Dictionary = {"active": true, "current_turn": 0, "total_encounters": 6, "day": 6, "tier_id": "local_meetup", "showcase_uids": ["cq_slab"], "budget_mult": 1.0}

	var enc_buy: Dictionary = ConventionService.generate_next_encounter(sess, career.inventory, defs_map, companies, set_cards, mkt_cfg, price_cfg)
	var buy_app: float = float(enc_buy.get("app_price_usd", 0.0))
	var buy_ok_shape: bool = str(enc_buy.get("type", "")) == "buy_haggle" and buy_app > 0.0 and float(enc_buy.get("claimed_app_usd", 999999.0)) <= buy_app + 0.01 and not bool(enc_buy.get("phone_checked", true))
	ConventionService.mark_phone_checked(sess)
	var checked_ok: bool = bool((sess["current_encounter"] as Dictionary).get("phone_checked", false))
	var r_app: Dictionary = ConventionService.resolve_haggle_action(sess, "counter_app", career.profile, career.inventory)
	var app_counter_ok: bool = bool(r_app.get("ok", false)) and (
		(bool(r_app.get("sold", false)) and is_equal_approx(float(r_app.get("sale_usd", 0.0)), snappedf(maxf(float(enc_buy.get("current_offer_usd", 0.0)), buy_app), 0.01)))
		or (not bool(r_app.get("sold", false)))
	)

	# Buscar un día cuyo vendedor traiga algo con valor (con cartas de bulto la oferta mínima de $0.25 ya cubre su mínimo).
	var enc_w: Dictionary = {}
	for probe_day: int in range(6, 120):
		sess["day"] = probe_day
		sess["current_turn"] = 2
		enc_w = ConventionService.generate_next_encounter(sess, career.inventory, defs_map, companies, set_cards, mkt_cfg, price_cfg)
		if float(enc_w.get("min_accept_usd", 0.0)) >= 1.0:
			break
	var w_app: float = float(enc_w.get("app_price_usd", 0.0))
	var w_floor: float = float(enc_w.get("min_accept_usd", 0.0))
	var w_ask: float = float(enc_w.get("asking_price_usd", 0.0))
	var walk_shape: bool = str(enc_w.get("type", "")) == "walkup_sell" and w_app > 0.0 and w_floor > 0.0 and w_floor <= w_ask + 0.01
	var r_low: Dictionary = ConventionService.resolve_walkup_buy(sess, "offer:0.05", career.profile, career.inventory)
	var lowball_rejected: bool = bool(r_low.get("turn_ended", false)) and not bool(r_low.get("bought", true))

	sess["current_turn"] = 2
	ConventionService.generate_next_encounter(sess, career.inventory, defs_map, companies, set_cards, mkt_cfg, price_cfg)
	var near_pct: float = (w_floor * 0.95) / maxf(w_app, 0.01)
	var r_near: Dictionary = ConventionService.resolve_walkup_buy(sess, "offer:%.4f" % near_pct, career.profile, career.inventory)
	var countered: bool = (not bool(r_near.get("turn_ended", true))) and is_equal_approx(float((sess["current_encounter"] as Dictionary).get("asking_price_usd", 0.0)), w_floor)
	var cash_pre: float = career.profile.cash_usd
	var r_buy: Dictionary = ConventionService.resolve_walkup_buy(sess, "buy", career.profile, career.inventory)
	var bought_at_floor: bool = bool(r_buy.get("bought", false)) and is_equal_approx(cash_pre - career.profile.cash_usd, w_floor)
	_assert_true(
		buy_ok_shape and checked_ok and app_counter_ok and walk_shape and lowball_rejected and countered and bought_at_floor,
		"Convención dealer: comprador negocia contra Coleqtr, vendedor rechaza ofertas ridículas, contraoferta a su mínimo y compra al acordar",
		"buy=%s chk=%s app=%s walk=%s low=%s ctr=%s floor=%s (app=%.2f floor=%.2f ask=%.2f)" % [str(buy_ok_shape), str(checked_ok), str(app_counter_ok), str(walk_shape), str(lowball_rejected), str(countered), str(bought_at_floor), w_app, w_floor, w_ask]
	)

	# 4. El cel en el HUD: abre con la carta, escanea y se guarda
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	var hud: DeskHUD = room.get_node_or_null("DeskHUD") as DeskHUD
	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var phone_card: CardInstance = CardInstance.create_new("cq_phone", "gpr_009", "set_01_origins", "full_art_holo", CardCondition.create_from_params(8804, 0.50, 0.50, 0.0, 0.0, 0.0))
	career.inventory.register_new_card(phone_card, InventoryEntry.LOC_BINDER, -1, 6)
	var phone_q: Dictionary = hud.open_phone_for_card(phone_card, "Prueba", true)
	var phone: HudPhone = hud.get_phone()
	var opened_ok: bool = phone != null and phone.is_open and player.is_phone_open() and float(phone_q.get("market_usd", 0.0)) > 0.0 and career.is_card_price_known(phone_card)
	phone.app.show_tab(ColeqtrApp.TAB_PORTFOLIO)
	phone.app.show_tab(ColeqtrApp.TAB_TRENDS)
	var movers: Dictionary = career.get_price_movers(3)
	player.set_phone_open(false)
	_assert_true(
		opened_ok and not phone.is_open and not player.is_phone_open() and (movers.get("up", []) as Array).size() == 3,
		"Cel con app Coleqtr: abre sobre la carta, escanea, navega portafolio/tendencias y se guarda sin bloquear el control"
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame


func _test_audit_fixes_and_regressions() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	var audio: DeskAudioManager = root.get_node_or_null("DeskAudio") as DeskAudioManager
	if card_db == null or career == null:
		return

	career.reset_career(false)
	career.enforce_costs_in_headless = true
	career.profile.current_day = 6
	career.profile.cash_usd = 500.0
	career.profile.reputation_points = 10

	# 1. Convenciones: sin piso $1 en comunes baratas, excluye listadas, rechaza falsificaciones, guarda sesión activa y finish es idempotente
	var cheap_c: CardInstance = CardInstance.create_new("reg_cheap", "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(5101, 0.50, 0.50, 0.0, 0.0, 0.0))
	var listed_c: CardInstance = CardInstance.create_new("reg_listed", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(5102, 0.50, 0.50, 0.0, 0.0, 0.0))
	var fake_cond: CardCondition = CardCondition.create_from_params(5103, 0.50, 0.50, 0.0, 0.0, 0.0)
	fake_cond.authenticity_flag = "counterfeit"
	var fake_c: CardInstance = CardInstance.create_new("reg_fake", "gpr_009", "set_01_origins", "full_art_holo", fake_cond)

	career.inventory.register_new_card(cheap_c, InventoryEntry.LOC_BINDER, -1, 6)
	career.inventory.register_new_card(listed_c, InventoryEntry.LOC_BINDER, -1, 6)
	career.inventory.register_new_card(fake_c, InventoryEntry.LOC_BINDER, -1, 6)
	career.list_card_for_sale("reg_listed", 12.0)

	var defs_map: Dictionary = card_db.call("get_cards_by_id_map")
	var companies: Dictionary = card_db.call("get_all_grading_companies")
	var mkt_cfg: Dictionary = card_db.call("get_market_config")
	var price_cfg: Dictionary = card_db.call("get_price_guide_config")
	var set_cards: Array[CardDefinition] = card_db.call("get_all_set_cards", "set_01_origins")

	var start_res: Dictionary = career.start_convention("local_meetup", ["reg_cheap", "reg_listed"], false)
	var double_start: Dictionary = career.start_convention("local_meetup", ["reg_cheap"], false)
	var sess_uids: Array = career.active_convention.get("showcase_uids", [])
	var enc0: Dictionary = career.active_convention.get("current_encounter", {}) as Dictionary
	var cheap_offer: float = float(enc0.get("current_offer_usd", 99.0))
	var cheap_app: float = float(enc0.get("app_price_usd", 0.15))

	# Persistencia de convención activa
	var tmp_save: String = "user://_test_audit_conv_save.json"
	career.save_to_path(tmp_save)
	var conv_loaded: bool = career.load_from_path(tmp_save) and bool(career.active_convention.get("active", false))
	SaveService.delete_save(tmp_save)

	# Disputa anti-falsificaciones en venta de convención
	var fake_sess: Dictionary = {"active": true, "current_turn": 0, "total_encounters": 6, "day": 6, "tier_id": "local_meetup", "showcase_uids": ["reg_fake"], "budget_mult": 1.0}
	ConventionService.generate_next_encounter(fake_sess, career.inventory, defs_map, companies, set_cards, mkt_cfg, price_cfg)
	var rep_before_fake: int = career.profile.reputation_points
	var cash_before_fake: float = career.profile.cash_usd
	var fake_sale: Dictionary = ConventionService.resolve_haggle_action(fake_sess, "accept", career.profile, career.inventory)
	var fake_caught: bool = bool(fake_sale.get("counterfeit_dispute", false)) and not bool(fake_sale.get("sold", true)) and is_equal_approx(career.profile.cash_usd, cash_before_fake) and career.profile.reputation_points < rep_before_fake

	# finish_session idempotente
	var convs_before: int = career.profile.conventions_completed
	var fin1: Dictionary = ConventionService.finish_session(career.active_convention, career.profile)
	var fin2: Dictionary = ConventionService.finish_session(career.active_convention, career.profile)
	var idempotent_ok: bool = (not fin1.is_empty()) and fin2.is_empty() and career.profile.conventions_completed == convs_before + 1
	career.active_convention.clear()

	_assert_true(
		bool(start_res.get("ok", false)) and not bool(double_start.get("ok", true))
		and sess_uids.size() == 1 and str(sess_uids[0]) == "reg_cheap"
		and cheap_offer < maxf(0.50, cheap_app * 1.5)
		and conv_loaded and fake_caught and idempotent_ok,
		"Regresión Convenciones: oferta proporcional en comunes ($%.2f vs app $%.2f), excluye listadas, persiste sesión, atrapa falsificaciones y finish idempotente" % [cheap_offer, cheap_app],
		"uids=%s conv_load=%s fake=%s idemp=%s" % [str(sess_uids), str(conv_loaded), str(fake_caught), str(idempotent_ok)]
	)

	# 2. Encargos VIP: sin respawn infinito el mismo día y sin PCA 9.5 imposible
	career.reset_career(false)
	career.profile.current_day = 3
	career.ensure_bounties_and_auctions(true)
	var grail_id: String = ""
	var any_impossible_pca95: bool = false
	for b: Dictionary in career.active_bounties:
		if int(b.get("bonus_vintage_pack", 0)) > 0:
			grail_id = str(b.get("bounty_id", ""))
		if str(b.get("target_company", "")) == "PCA" and is_equal_approx(float(b.get("min_grade_score", 9.0)), 9.5):
			any_impossible_pca95 = true
	var pca_cfg: Dictionary = card_db.call("get_grading_config", "PCA")
	var vip_card: CardInstance = CardInstance.create_new("reg_vip10", "gpr_009", "set_01_origins", "full_art_holo", CardCondition.create_from_params(5201, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(vip_card, pca_cfg)
	career.inventory.register_new_card(vip_card, InventoryEntry.LOC_SLAB_VAULT, -1, 3)
	var vip_ful: Dictionary = career.fulfill_vip_bounty(grail_id, "reg_vip10")
	career.ensure_bounties_and_auctions(false)
	var grail_still_done: bool = false
	for b2: Dictionary in career.active_bounties:
		if str(b2.get("bounty_id", "")) == grail_id and bool(b2.get("fulfilled", false)):
			grail_still_done = true
	_assert_true(
		bool(vip_ful.get("ok", false)) and grail_still_done and not any_impossible_pca95,
		"Regresión VIP Bounties: sin respawn infinito el mismo día y sin PCA 9.5 imposible"
	)

	# 3. Exploit de metas -> sobres Vintage cerrado + sandbox abre set 0-stock seleccionado
	career.reset_career(false)
	career.profile.packs_opened_total = 5
	career.set_selected_pack_set_id("set_vintage_1999")
	var packs_gpr_pre: int = career.profile.get_packs_for_set("set_01_origins")
	var packs_ori_pre: int = career.profile.get_packs_for_set("set_vintage_1999")
	var m_res: Dictionary = career.claim_milestone("pack_hunter_5")
	var packs_gpr_post: int = career.profile.get_packs_for_set("set_01_origins")
	var packs_ori_post: int = career.profile.get_packs_for_set("set_vintage_1999")
	career.set_sandbox_free_mode(true)
	career.set_selected_pack_set_id("set_vintage_1999")
	var sb_pack: Dictionary = career.try_consume_pack_for_opening()
	_assert_true(
		bool(m_res.get("ok", false)) and packs_ori_post == packs_ori_pre and packs_gpr_post == packs_gpr_pre + 2
		and bool(sb_pack.get("ok", false)) and str(sb_pack.get("set_id", "")) == "set_vintage_1999",
		"Regresión Metas y Sandbox: recompensas de metas acreditan GPR (sin exploit Vintage) y Sandbox abre set seleccionado"
	)

	# 4. LGA Grado 6 alcanzable + Loupe detecta ink_error + ori_003|holo_foil obtenible + tab raw filtra slabs
	var lga_cfg: Dictionary = card_db.call("get_grading_config", "LGA")
	var lga6_cond: CardCondition = CardCondition.create_from_params(5301, 0.62, 0.58, 0.36, 0.36, 0.30)
	var lga6_rep: Dictionary = GradingService.evaluate_condition(lga6_cond, lga_cfg)
	var ink_cond: CardCondition = CardCondition.create_from_params(5302, 0.51, 0.50, 0.0, 0.0, 0.0, [], "ink_error")
	var ink_card: CardInstance = CardInstance.create_new("reg_ink", "gpr_005", "set_01_origins", "standard", ink_cond)
	var loupe_ink: Dictionary = GradingService.build_loupe_observation(ink_card, false, false)

	var ori_cards: Array[CardDefinition] = card_db.call("get_all_set_cards", "set_vintage_1999")
	var ori_cfg: Dictionary = card_db.call("get_set_pack_config", "set_vintage_1999")
	var saw_ori003_holo: bool = false
	for sd: int in range(250):
		var pk: Array[CardInstance] = PackGenerator.open_pack(ori_cards, 70000 + sd, ori_cfg)
		if pk.size() >= 5 and pk[4].definition_id == "ori_003" and pk[4].finish == "holo_foil":
			saw_ori003_holo = true
			break

	career.reset_career(false)
	var raw_one: CardInstance = CardInstance.create_new("reg_raw1", "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(5303, 0.50, 0.50, 0.0, 0.0, 0.0))
	var slab_one: CardInstance = CardInstance.create_new("reg_slab1", "gpr_002", "set_01_origins", "standard", CardCondition.create_from_params(5304, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(slab_one, pca_cfg)
	career.inventory.register_new_card(raw_one, InventoryEntry.LOC_BINDER, -1, 1)
	career.inventory.register_new_card(slab_one, InventoryEntry.LOC_SLAB_VAULT, -1, 1)
	var only_raw: Array[InventoryEntry] = career.query_collection({"tab": "raw"})

	# 5. Sobres 3D cacheados por set + DeskAudio.play_sleeve_slide() sin args seguro
	var bp1: BoosterPack3D = BoosterPack3D.new()
	bp1.set_id = "set_01_origins"
	var bp2: BoosterPack3D = BoosterPack3D.new()
	bp2.set_id = "set_02_abyss"
	var bp3: BoosterPack3D = BoosterPack3D.new()
	bp3.set_id = "set_vintage_1999"
	root.add_child(bp1)
	root.add_child(bp2)
	root.add_child(bp3)
	await process_frame
	var foil_stats: Dictionary = CardRenderCache.get_stats()
	root.remove_child(bp1)
	root.remove_child(bp2)
	root.remove_child(bp3)
	bp1.free()
	bp2.free()
	bp3.free()
	if audio != null:
		audio.play_sleeve_slide()

	_assert_true(
		int(lga6_rep.get("grade", 0)) == 6
		and str(loupe_ink.get("centering_verdict", "")).contains("CGA ERROR 10")
		and str(loupe_ink.get("surface_verdict", "")).contains("ERROR DE TINTA")
		and saw_ori003_holo
		and only_raw.size() == 1 and only_raw[0].get_uid() == "reg_raw1"
		and int(foil_stats.get("pack_foils", 0)) >= 3,
		"Regresión LGA 6, Lupa ink_error, ori_003|holo_foil obtenible, filtro tab=raw y texturas de sobre por set",
		"lga_g=%d score=%d ori003=%s raw=%d foils=%d" % [
			int(lga6_rep.get("grade", 0)),
			int(lga6_rep.get("score_1000", 0)),
			str(saw_ori003_holo),
			only_raw.size(),
			int(foil_stats.get("pack_foils", 0)),
		]
	)

	# 6. Oferta rechazada no reaparece el mismo día
	career.reset_career(false)
	career.enforce_costs_in_headless = true
	var rej_c: CardInstance = CardInstance.create_new("reg_rej", "gpr_009", "set_01_origins", "full_art_holo", CardCondition.create_from_params(5401, 0.50, 0.50, 0.0, 0.0, 0.0))
	var other_c: CardInstance = CardInstance.create_new("reg_other", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(5402, 0.50, 0.50, 0.0, 0.0, 0.0))
	career.inventory.register_new_card(rej_c, InventoryEntry.LOC_BINDER, -1, 1)
	career.inventory.register_new_card(other_c, InventoryEntry.LOC_BINDER, -1, 1)
	career.list_card_for_sale("reg_rej", 8.0)
	var rejected_any: bool = false
	if not career.buyer_offers.is_empty():
		rejected_any = career.reject_buyer_offer(str(career.buyer_offers[0].get("offer_id", "")))
	career.list_card_for_sale("reg_other", 5.0)
	var respawned_same_day: bool = false
	for off_chk: Dictionary in career.buyer_offers:
		if str(off_chk.get("uid", "")) == "reg_rej":
			respawned_same_day = true
	_assert_true(
		(not rejected_any) or (not respawned_same_day),
		"Regresión Mercado: oferta rechazada no reaparece idéntica el mismo día"
	)

	# 7. Curva LGA alineada a grading_config.json (Pristine 990 en 51.5/55, Gem 10 en 55/75, techo 7.5/7) + poda de órdenes viejas
	var lga_prist_cond: CardCondition = CardCondition.create_from_params(5501, 0.515, 0.50, 0.0, 0.0, 0.0, [], "", 0.55, 0.50)
	var lga_gem_cond: CardCondition = CardCondition.create_from_params(5502, 0.55, 0.50, 0.0, 0.0, 0.0, [], "", 0.75, 0.50)
	var lga_low_cond: CardCondition = CardCondition.create_from_params(5503, 0.68, 0.50, 0.0, 0.0, 0.0, [], "", 0.50, 0.50)
	var r_lga_prist: Dictionary = GradingService.evaluate_condition(lga_prist_cond, lga_cfg)
	var r_lga_gem: Dictionary = GradingService.evaluate_condition(lga_gem_cond, lga_cfg)
	var r_lga_low: Dictionary = GradingService.evaluate_condition(lga_low_cond, lga_cfg)

	career.reset_career(false)
	for oi: int in range(25):
		var old_o: GradingOrder = GradingOrder.new()
		old_o.order_id = "unb_%d" % oi
		old_o.status = GradingOrder.STATUS_UNBOXED
		career.grading_orders.append(old_o)
	var active_o: GradingOrder = GradingOrder.new()
	active_o.order_id = "act_1"
	active_o.status = GradingOrder.STATUS_IN_TRANSIT
	career.grading_orders.append(active_o)
	career._prune_old_unboxed_orders(20)
	var active_kept: bool = false
	for ok_o: GradingOrder in career.grading_orders:
		if ok_o.order_id == "act_1":
			active_kept = true

	_assert_true(
		bool(r_lga_prist.get("is_pristine", false)) and int(r_lga_prist.get("score_1000", 0)) >= 990
		and int(r_lga_gem.get("grade", 0)) == 10 and int(r_lga_gem.get("score_1000", 0)) >= 950
		and int(r_lga_low.get("score_1000", 999)) <= 739
		and career.grading_orders.size() == 21 and active_kept,
		"Regresión LGA alineada a JSON (Pristine 990, Gem 10 en 55/75, corte 67.5%) y poda de órdenes unboxeadas",
		"prist=%d gem=%d low=%d orders=%d" % [
			int(r_lga_prist.get("score_1000", 0)),
			int(r_lga_gem.get("score_1000", 0)),
			int(r_lga_low.get("score_1000", 0)),
			career.grading_orders.size(),
		]
	)

	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame


func _test_3d_lifecycle_and_ui_state_regressions() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	career.reset_career(false)
	career.enforce_costs_in_headless = false

	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	var hud: DeskHUD = room.get_node_or_null("DeskHUD") as DeskHUD
	var showcase: DeskCardShowcase = room.get_node_or_null("DeskStation/CardShowcase") as DeskCardShowcase
	var shelf: TrophyShelfController = room.get_node_or_null("DeskStation/TrophyShelfRig") as TrophyShelfController
	var inspect: CardInspectionController = room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
	var lamp: DeskLamp = room.get_node_or_null("DeskStation/DeskLamp") as DeskLamp

	# 1. Card3D UV tras reparent() (inspección y retorno al tapete) + sincronización al entrar con UV encendido
	var mat_cards: Array[Card3D] = showcase.get_spawned_cards()
	var test_card: Card3D = mat_cards[0] if not mat_cards.is_empty() else null
	var uv_reparent_ok: bool = false
	if test_card != null and inspect != null and lamp != null:
		inspect.begin_inspection(test_card, true)
		inspect.end_inspection(true)
		lamp.set_uv_blacklight(true)
		var f_on: float = float(test_card.get_front_material().get_shader_parameter("uv_blacklight"))
		var b_on: float = float(test_card.get_back_material().get_shader_parameter("uv_blacklight"))
		var fresh_def: CardDefinition = card_db.call("get_card_def", "gpr_001") as CardDefinition
		var fresh_inst: CardInstance = CardInstance.create_new("reg_uv_fresh", "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(6101, 0.50, 0.50, 0.0, 0.0, 0.0))
		var fresh_card: Card3D = Card3D.new()
		fresh_card.setup(fresh_def, fresh_inst)
		showcase.add_child(fresh_card)
		var fresh_on: float = float(fresh_card.get_front_material().get_shader_parameter("uv_blacklight"))
		showcase.remove_child(fresh_card)
		fresh_card.free()
		lamp.set_uv_blacklight(false)
		var f_off: float = float(test_card.get_front_material().get_shader_parameter("uv_blacklight"))
		var b_off: float = float(test_card.get_back_material().get_shader_parameter("uv_blacklight"))
		uv_reparent_ok = (
			is_equal_approx(f_on, 1.0)
			and is_equal_approx(b_on, 1.0)
			and is_equal_approx(fresh_on, 1.0)
			and is_zero_approx(f_off)
			and is_zero_approx(b_off)
		)
	_assert_true(
		uv_reparent_ok,
		"Regresión 3D: Card3D conserva respuesta a Luz UV tras reparent() y sincroniza UV al entrar al árbol"
	)

	# 2. Bloqueo de cartas LOC_IN_GRADING y LOC_LISTED_FOR_SALE en CollectionBinderModal y DeskHUD
	career.enforce_costs_in_headless = true
	career.profile.cash_usd = 500.0
	var grad_inst: CardInstance = CardInstance.create_new("reg_lock_grade", "gpr_005", "set_01_origins", "reverse_holo", CardCondition.create_from_params(6201, 0.50, 0.50, 0.0, 0.0, 0.0))
	var list_inst: CardInstance = CardInstance.create_new("reg_lock_list", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(6202, 0.50, 0.50, 0.0, 0.0, 0.0))
	career.inventory.register_new_card(grad_inst, InventoryEntry.LOC_BINDER, -1, 1)
	career.inventory.register_new_card(list_inst, InventoryEntry.LOC_BINDER, -1, 1)
	var sub_lock: Dictionary = career.submit_grading_batch(["reg_lock_grade"], "CGA")
	var list_ok: bool = career.list_card_for_sale("reg_lock_list", 12.0)

	var binder_m: CollectionBinderModal = hud.get_node_or_null("CollectionBinderModal") as CollectionBinderModal
	var binder_locks_ok: bool = false
	if binder_m != null and bool(sub_lock.get("ok", false)) and list_ok:
		binder_m.open_modal()
		binder_m._selected_uid = "reg_lock_grade"
		binder_m.refresh_view()
		var grade_btns_locked: bool = binder_m._btn_to_mat.disabled and binder_m._btn_to_shelf.disabled and binder_m._btn_stow_one.disabled
		binder_m._selected_uid = "reg_lock_list"
		binder_m.refresh_view()
		var list_btns_locked: bool = binder_m._btn_to_mat.disabled and binder_m._btn_to_shelf.disabled and binder_m._btn_stow_one.disabled
		binder_m.close_modal()

		hud.call("_on_binder_pull_to_mat", "reg_lock_grade")
		hud.call("_on_binder_pull_to_shelf", "reg_lock_grade")
		hud.call("_on_binder_stow_card", "reg_lock_grade")
		hud.call("_on_binder_pull_to_mat", "reg_lock_list")
		hud.call("_on_binder_pull_to_shelf", "reg_lock_list")
		hud.call("_on_binder_stow_card", "reg_lock_list")

		var e_g: InventoryEntry = career.inventory.get_entry("reg_lock_grade")
		var e_l: InventoryEntry = career.inventory.get_entry("reg_lock_list")
		var locs_intact: bool = (
			e_g != null and e_g.location == InventoryEntry.LOC_IN_GRADING
			and e_l != null and e_l.location == InventoryEntry.LOC_LISTED_FOR_SALE
			and showcase.find_card_by_uid("reg_lock_grade") == null
			and showcase.find_card_by_uid("reg_lock_list") == null
			and shelf.find_card_by_uid("reg_lock_grade") == null
			and shelf.find_card_by_uid("reg_lock_list") == null
		)
		binder_locks_ok = grade_btns_locked and list_btns_locked and locs_intact
	_assert_true(
		binder_locks_ok,
		"Regresión UI: Álbum y DeskHUD bloquean mover cartas en LOC_IN_GRADING o LOC_LISTED_FOR_SALE"
	)

	# 3. Poda de _selected_uids obsoletos/no elegibles en ConventionHUDModal
	var conv_m: ConventionHUDModal = hud.get_node_or_null("ConventionHUDModal") as ConventionHUDModal
	var conv_prune_ok: bool = false
	if conv_m != null:
		conv_m._selected_uids.clear()
		for gi: int in range(6):
			conv_m._selected_uids["ghost_uid_%d" % gi] = true
		conv_m._selected_uids["reg_lock_grade"] = true
		conv_m._selected_uids["reg_lock_list"] = true
		conv_m.open_modal()
		var has_stale: bool = conv_m._selected_uids.has("ghost_uid_0") or conv_m._selected_uids.has("reg_lock_grade") or conv_m._selected_uids.has("reg_lock_list")
		var has_valid_auto: bool = (not conv_m._selected_uids.is_empty()) and (not conv_m._btn_open_booth.disabled)
		conv_m.reset_state()
		conv_prune_ok = (not has_stale) and has_valid_auto and conv_m._selected_uids.is_empty()
	_assert_true(
		conv_prune_ok,
		"Regresión UI: ConventionHUDModal poda UIDs obsoletos/bloqueados y auto-selecciona vitrina válida"
	)

	# 4. Re-gradeo [K] en slab ya gradeado no cobra Express ni sobreescribe empresa/nota
	var vgs_cfg: Dictionary = card_db.call("get_grading_config", "VGS")
	var vgs_inst: CardInstance = CardInstance.create_new("reg_vgs_slab", "gpr_010", "set_01_origins", "gold_etched", CardCondition.create_from_params(6301, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(vgs_inst, vgs_cfg)
	var orig_cert: String = vgs_inst.cert_number
	career.inventory.register_new_card(vgs_inst, InventoryEntry.LOC_BINDER, -1, 1)
	var vgs_node: Card3D = showcase.spawn_inventory_card_to_mat(vgs_inst, 0, true)
	var cash_before_k: float = career.profile.cash_usd
	var graded_before_k: int = career.profile.cards_graded_total
	inspect.begin_inspection(vgs_node, true)
	inspect.set_selected_company("PCA")
	var regrade_rep: Dictionary = inspect.grade_inspected_card(true)
	inspect.end_inspection(true)
	_assert_true(
		is_equal_approx(career.profile.cash_usd, cash_before_k)
		and career.profile.cards_graded_total == graded_before_k
		and vgs_inst.grading_company == "VGS"
		and vgs_inst.cert_number == orig_cert
		and str(regrade_rep.get("company_code", "")) == "VGS",
		"Regresión Inspección [K]: slab ya gradeado no cobra Express ni sobrescribe empresa/certificado",
		"cash=%.2f/%.2f co=%s rep_co=%s" % [career.profile.cash_usd, cash_before_k, vgs_inst.grading_company, str(regrade_rep.get("company_code", ""))]
	)

	# 5. Tope de 3 cartas en TrophyShelfController.restore_from_career() (excedentes archivados, 0 huérfanas)
	for si: int in range(5):
		var sc: CardInstance = CardInstance.create_new("reg_shelf_cap_%d" % si, "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(6400 + si, 0.50, 0.50, 0.0, 0.0, 0.0))
		career.inventory.register_new_card(sc, InventoryEntry.LOC_TROPHY_SHELF, si % 3, 1)
	shelf.restore_from_career()
	var shelf_entries_after: Array[InventoryEntry] = career.inventory.get_entries_in_location(InventoryEntry.LOC_TROPHY_SHELF)
	_assert_true(
		shelf.get_displayed_cards().size() == 3
		and shelf.get_child_count() == 3
		and shelf_entries_after.size() == 3,
		"Regresión Repisa 3D: restore_from_career() topa a 3 cartas y archiva excedentes sin nodos huérfanos",
		"disp=%d children=%d entries=%d" % [shelf.get_displayed_cards().size(), shelf.get_child_count(), shelf_entries_after.size()]
	)

	# 6. ColeqtrApp invalida cotización obsoleta al avanzar día
	var phone: HudPhone = hud.get_phone()
	var phone_stale_ok: bool = false
	if phone != null and phone.app != null:
		phone.app.set_target(vgs_inst, "Prueba")
		var q1: Dictionary = phone.app.scan_target()
		career.profile.current_day += 1
		phone.app.set_target(vgs_inst, "Prueba")
		phone_stale_ok = (not q1.is_empty()) and phone.app.get_last_quote().is_empty()
		phone.app.reset_state()
	_assert_true(
		phone_stale_ok,
		"Regresión ColeqtrApp: invalida cotización obsoleta al cambiar de día"
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame


func _test_3d_convention_forum_walk_actors_and_inspection() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	var events: Node = root.get_node_or_null("GameEvents")
	if card_db == null or career == null or events == null:
		return

	career.reset_career(false)
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	await physics_frame

	career.enforce_costs_in_headless = true
	career.profile.cash_usd = 800.0
	career.profile.reputation_points = 120
	var pca_cfg: Dictionary = card_db.call("get_grading_config", "PCA")
	for fi: int in range(6):
		var c_id: String = "gpr_00%d" % (fi + 3)
		var ci: CardInstance = CardInstance.create_new("forum_slab_%d" % fi, c_id, "set_01_origins", "holo_foil", CardCondition.create_from_params(7800 + fi, 0.50, 0.50, 0.0, 0.0, 0.0))
		GradingService.apply_grade_to_card(ci, pca_cfg)
		career.inventory.register_new_card(ci, InventoryEntry.LOC_SLAB_VAULT, -1, 1)

	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var hud: DeskHUD = room.get_node_or_null("DeskHUD") as DeskHUD
	var booth: ConventionBoothBuilder = room.get_node_or_null("RoomGeometry/StudioDecor/ConventionBoothRig") as ConventionBoothBuilder
	var inspect: CardInspectionController = room.get_node_or_null("DeskStation/CardInspectionRig") as CardInspectionController
	var conv_m: ConventionHUDModal = hud.get_node_or_null("ConventionHUDModal") as ConventionHUDModal
	var studio_pos_orig: Vector3 = player.global_position

	# 1. Abrir Foro 3D (Regional Expo): arquitectura, 3 stands vecinos simultáneos, visitante 3D y multitud
	player.set_convention_open(true)
	conv_m._selected_tier_id = "regional_expo"
	conv_m._auto_select_best_showcase()
	conv_m._on_open_booth_pressed()
	await process_frame

	var has_arch: bool = (
		booth.visible
		and booth.get_node_or_null("ForumFloorBody") != null
		and booth.get_node_or_null("ForumMainStage") is ConventionInteractable
		and booth.get_node_or_null("ForumExitGate") is ConventionInteractable
		and booth.get_node_or_null("GradingPavilionBooth") is ConventionInteractable
		and booth.get_node_or_null("ForumCafeKiosk") is ConventionInteractable
	)
	var nb_count_open: int = booth.get_total_neighbor_displayed_count()
	var visitor_present: bool = booth.get_active_visitor_node() != null
	var crowd_cnt: int = booth.get_ambient_crowd_count()
	_assert_true(
		has_arch
		and booth.get_displayed_card_count() >= 6
		and nb_count_open >= 5
		and visitor_present
		and crowd_cnt >= 10,
		"Foro 3D Convenciones: hall caminable con tarima/pabellón/salida, vitrina propia, 3 stands vecinos poblados, cliente 3D y multitud (%d)" % crowd_cnt,
		"arch=%s disp=%d nb=%d vis=%s crowd=%d" % [str(has_arch), booth.get_displayed_card_count(), nb_count_open, str(visitor_present), crowd_cnt]
	)

	# 2. Caminar en primera persona dentro del Foro + física de piso + interacción con stands vecinos y mesa propia
	conv_m.forum_roam_toggled.emit(true)
	for _pf: int in range(4):
		await physics_frame
	var roam_ok: bool = (
		player.is_in_forum_roam()
		and player.current_mode == HybridPlayerController.Mode.FREE_ROAM
		and not player.is_any_modal_open()
		and conv_m.is_forum_roaming()
		and not conv_m._bot_panel.visible
		and player.global_position.z < -25.0
		and player.global_position.y >= -0.05
	)

	events.emit_signal("convention_world_interacted", "grading_pavilion", -1)
	events.emit_signal("convention_world_interacted", "main_stage", -1)
	events.emit_signal("convention_world_interacted", "neighbor_booth", 1)
	var nb_focus_ok: bool = (
		not player.is_in_forum_roam()
		and conv_m.get_exploring_neighbor_idx() == 1
		and conv_m._bot_panel.visible
	)
	events.emit_signal("convention_world_interacted", "player_booth", -1)
	var back_booth_ok: bool = (
		not player.is_in_forum_roam()
		and conv_m.get_exploring_neighbor_idx() == -1
		and booth.get_total_neighbor_displayed_count() >= 5
	)
	_assert_true(
		roam_ok and nb_focus_ok and back_booth_ok,
		"Foro 3D Caminable: modo primera persona [Q], piso físico sólido e interacción con stands vecinos/mesa propia",
		"roam=%s y=%.3f z=%.2f nb=%s back=%s" % [str(roam_ok), player.global_position.y, player.global_position.z, str(nb_focus_ok), str(back_booth_ok)]
	)

	# 3. Inspección 360° + UV dentro del Foro sin teletransportar al escritorio de casa
	var fake_cond: CardCondition = CardCondition.create_used_condition(7901, "mixed")
	fake_cond.authenticity_flag = "counterfeit"
	var fake_card: CardInstance = CardInstance.create_new("forum_insp_fake", "gpr_009", "set_01_origins", "full_art_holo", fake_cond)
	conv_m.inspect_convention_card_requested.emit(fake_card.to_dict(), "Carta Visitante", 42.0)
	await process_frame
	var in_forum_insp: bool = (
		inspect.is_active()
		and inspect.is_prospect_preview
		and booth.visible
		and not conv_m.visible
		and inspect.get_hold_pivot() != null
		and inspect.get_hold_pivot().global_position.z < -25.0
	)
	player.toggle_desk_uv_blacklight()
	var uv_in_forum: bool = (
		booth._booth_uv_light != null
		and booth._booth_uv_light.visible
		and inspect.inspected_card != null
	)
	player.toggle_desk_uv_blacklight()
	inspect.end_inspection(true)
	await process_frame
	var returned_to_conv: bool = (not inspect.is_active()) and conv_m.visible and booth.visible
	_assert_true(
		in_forum_insp and uv_in_forum and returned_to_conv,
		"Foro 3D Inspección 360°: gira cartas ajenas in-situ dentro del Foro con lámpara UV portátil y retorna a la mesa",
		"in_forum=%s uv=%s ret=%s" % [str(in_forum_insp), str(uv_in_forum), str(returned_to_conv)]
	)

	# 4. Puerta de Salida cierra jornada -> Balance -> Restauración limpia del jugador al Estudio sin fugas
	events.emit_signal("convention_world_interacted", "exit_gate", -1)
	var summary_phase_ok: bool = (conv_m.current_phase == ConventionHUDModal.Phase.SUMMARY)
	conv_m._on_summary_return_pressed()
	await process_frame
	var studio_restored_ok: bool = (
		not booth.visible
		and booth.get_displayed_card_count() == 0
		and booth.get_total_neighbor_displayed_count() == 0
		and booth.get_ambient_crowd_count() == 0
		and booth.get_active_visitor_node() == null
		and not player.is_in_forum_roam()
		and not player.is_convention_open()
		and player.global_position.distance_to(studio_pos_orig) < 0.15
	)
	_assert_true(
		summary_phase_ok and studio_restored_ok,
		"Foro 3D Salida y Limpieza: puerta de salida abre Balance, restaura pose del Estudio y libera todos los actores 3D",
		"sum=%s rest=%s dist=%.3f" % [str(summary_phase_ok), str(studio_restored_ok), player.global_position.distance_to(studio_pos_orig)]
	)

	root.remove_child(room)
	room.free()
	career.enforce_costs_in_headless = false
	career.reset_career(false)
	await process_frame

func _test_guided_first_day_tutorial_milestones() -> void:
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if career == null:
		return
	career.reset_career(false)
	career.enforce_costs_in_headless = true

	var pin0: Dictionary = career.get_next_pinned_milestone()
	var first_is_open: bool = str(pin0.get("id", "")) == "tut_open_pack" and not str(pin0.get("hint", "")).is_empty()

	career.profile.packs_opened_total = 1
	var pin1: Dictionary = career.get_next_pinned_milestone()
	var ready_to_claim: bool = str(pin1.get("id", "")) == "tut_open_pack" and bool(pin1.get("can_claim", false))
	var cash_pre: float = career.profile.cash_usd
	var claim1: Dictionary = career.claim_milestone("tut_open_pack")
	var pin2: Dictionary = career.get_next_pinned_milestone()

	var card: CardInstance = CardInstance.create_new("tut_card", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(9901, 0.50, 0.50, 0.0, 0.0, 0.0))
	career.inventory.register_new_card(card, InventoryEntry.LOC_BINDER, -1, 1)
	career.scan_card_price(card)
	var listed: bool = career.list_card_for_sale("tut_card", 5.0)
	var restored: PlayerProfile = PlayerProfile.from_dict(career.profile.to_dict())

	_assert_true(
		first_is_open and ready_to_claim and bool(claim1.get("ok", false))
		and is_equal_approx(career.profile.cash_usd, cash_pre + 5.0)
		and str(pin2.get("id", "")) == "tut_price_check"
		and listed and career.profile.price_checks_total == 1 and career.profile.cards_listed_total == 1
		and restored.price_checks_total == 1 and restored.cards_listed_total == 1
		and str(career.get_next_pinned_milestone().get("id", "")) == "tut_price_check"
		and bool(career.get_next_pinned_milestone().get("can_claim", false)),
		"Primer día guiado: metas tutorial fijadas en orden con pista, contadores de escaneo/publicación y persistencia",
		"pin0=%s pin1=%s pin2=%s checks=%d listed=%d" % [str(pin0.get("id", "")), str(pin1.get("id", "")), str(pin2.get("id", "")), career.profile.price_checks_total, career.profile.cards_listed_total]
	)
	career.enforce_costs_in_headless = false
	career.reset_career(false)

func _test_ui_scale_setting_clamps_and_persists() -> void:
	var app_s: AppSettingsManager = root.get_node_or_null("AppSettings") as AppSettingsManager
	if app_s == null:
		return
	var prev: float = app_s.ui_scale
	app_s.set_ui_scale(2.0, false)
	var clamped_hi: bool = is_equal_approx(app_s.ui_scale, AppSettingsManager.UI_SCALE_MAX)
	app_s.set_ui_scale(0.4, false)
	var clamped_lo: bool = is_equal_approx(app_s.ui_scale, AppSettingsManager.UI_SCALE_MIN)
	app_s.set_ui_scale(1.17, false)
	var snapped_ok: bool = is_equal_approx(app_s.ui_scale, 1.15)
	var path: String = "user://test_settings_ui_scale.json"
	app_s.save_settings(path)
	app_s.set_ui_scale(1.0, false)
	var loaded: bool = app_s.load_settings(path)
	var restored_ok: bool = is_equal_approx(app_s.ui_scale, 1.15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	app_s.set_ui_scale(prev, false)
	_assert_true(
		clamped_hi and clamped_lo and snapped_ok and loaded and restored_ok,
		"Tamaño de interfaz: se limita a 85–130%, redondea a pasos de 5% y persiste en settings.json"
	)

func _test_save_migration_v1_to_v2_grandfathers_price_scans() -> void:
	var path: String = "user://test_migration_v1.json"
	SaveService.delete_save(path)
	var prof: PlayerProfile = PlayerProfile.create_default({})
	prof.current_day = 9
	var inv: InventoryService = InventoryService.new()
	var raw_c: CardInstance = CardInstance.create_new("mig_raw", "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(4401, 0.5, 0.5, 0.0, 0.0, 0.0))
	inv.register_new_card(raw_c, InventoryEntry.LOC_BINDER, -1, 3)
	SaveService.save_career(prof, inv, path, {})

	# Convertir el archivo en un guardado v1 auténtico (sin versión 2 ni portafolio de Coleqtr)
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	data["schema_version"] = 1
	(data["profile"] as Dictionary).erase("price_scans")
	var w: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	w.store_string(JSON.stringify(data))
	w.close()

	var res: Dictionary = SaveService.load_career(path)
	var loaded: PlayerProfile = res.get("profile", null)
	var key: String = PriceGuideService.variant_key(raw_c)
	var bak_exists: bool = FileAccess.file_exists(path + ".v1.bak")
	var pure: Dictionary = SaveService.migrate({"schema_version": 1, "profile": {"current_day": 2}, "inventory": {"entries": []}})
	SaveService.delete_save(path)
	_assert_true(
		bool(res.get("ok", false)) and int(res.get("migrated_from", 0)) == 1
		and loaded != null and loaded.has_price_scan(key) and int((loaded.price_scans[key] as Dictionary).get("day", 0)) == 9
		and bak_exists and not FileAccess.file_exists(path + ".v1.bak")
		and int(pure.get("schema_version", 0)) == SaveService.SAVE_VERSION and (pure["profile"] as Dictionary).has("price_scans"),
		"Migración de guardado v1→v2: copia de seguridad, cartas propias entran al portafolio de Coleqtr y delete_save limpia el respaldo"
	)

func _test_per_set_dex_milestones() -> void:
	var card_db: Node = root.get_node_or_null("CardDatabase")
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return
	career.reset_career(false)
	var eab: Array[CardDefinition] = card_db.call("get_all_set_cards", "set_02_abyss")
	for i: int in range(eab.size() - 1):
		career.profile.record_card_discovered(eab[i].id, eab[i].supported_finishes[0])
	var before: Dictionary = {}
	for m: Dictionary in career.get_milestones_status():
		if str(m.get("id", "")) == "dex_abyss_14":
			before = m
	career.profile.record_card_discovered(eab[eab.size() - 1].id, eab[eab.size() - 1].supported_finishes[0])
	var after: Dictionary = {}
	var gpr_master: Dictionary = {}
	for m2: Dictionary in career.get_milestones_status():
		if str(m2.get("id", "")) == "dex_abyss_14":
			after = m2
		elif str(m2.get("id", "")) == "dex_master_10":
			gpr_master = m2
	var claim: Dictionary = career.claim_milestone("dex_abyss_14")
	_assert_true(
		int(before.get("current_value", -1)) == eab.size() - 1 and not bool(before.get("can_claim", true))
		and bool(after.get("can_claim", false)) and int(gpr_master.get("current_value", -1)) == 0
		and bool(claim.get("ok", false)),
		"Metas de Set Dex por expansión: Eclipse Abisal cuenta sus propias especies y no afecta a Génesis",
		"before=%d after=%s gpr=%d" % [int(before.get("current_value", -1)), str(after.get("can_claim", false)), int(gpr_master.get("current_value", -1))]
	)
	career.reset_career(false)


func _test_gameplay_ux_3d_polish_and_audit_wave2() -> void:
	var card_db: CardDatabaseManager = root.get_node_or_null("CardDatabase") as CardDatabaseManager
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	# 1. SaveService active slot persistence round-trip en archivo temporal aislado (sin tocar saves del jugador)
	var test_meta_path: String = "user://_test_career_meta.json"
	var saved_ok: bool = SaveService.save_active_slot(3, test_meta_path)
	var loaded_slot: int = SaveService.load_active_slot(test_meta_path)
	if FileAccess.file_exists(test_meta_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_meta_path))
	_assert_true(
		saved_ok and loaded_slot == 3,
		"Wave 2: SaveService persiste y restaura active_slot en career_meta.json",
		"ok=%s loaded=%d" % [str(saved_ok), loaded_slot]
	)

	# 2. BoosterPack3D usa QuadMesh frontal dedicado ("PackFrontArt") sin recorte 3x2 + PackDispenser por set
	var bp: BoosterPack3D = BoosterPack3D.new()
	bp.set_id = "set_02_abyss"
	bp.ensure_built()
	var front_art: MeshInstance3D = bp.get_node_or_null("PackFrontArt") as MeshInstance3D
	var has_quad: bool = front_art != null and (front_art.mesh is QuadMesh)
	bp.free()
	var disp: PackDispenser = PackDispenser.new()
	var disp_body: MeshInstance3D = MeshInstance3D.new()
	disp_body.name = "BoxBody"
	disp_body.mesh = BoxMesh.new()
	disp.add_child(disp_body)
	career.reset_career(false)
	career.profile.add_packs_for_set("set_02_abyss", 2)
	career.set_selected_pack_set_id("set_02_abyss")
	root.add_child(disp)
	disp.sync_stock_visuals()
	var themed_mat: Material = disp_body.get_surface_override_material(0)
	var prompt_eab: String = disp.get_prompt_text()
	root.remove_child(disp)
	disp.free()
	_assert_true(
		has_quad and themed_mat is StandardMaterial3D and prompt_eab.find("EAB") >= 0,
		"Wave 2: BoosterPack3D usa QuadMesh PackFrontArt y PackDispenser adapta material y prompt al set activo",
		"quad=%s prompt=%s" % [str(has_quad), prompt_eab]
	)

	# 3. Economía: eab_box_20 presente y comprable (20 sobres set_02_abyss)
	career.reset_career(false)
	career.profile.cash_usd = 200.0
	var eab_before: int = career.profile.get_packs_for_set("set_02_abyss")
	var buy_box: Dictionary = career.purchase_shop_item("eab_box_20")
	var eab_after: int = career.profile.get_packs_for_set("set_02_abyss")
	_assert_true(
		bool(buy_box.get("ok", false)) and (eab_after - eab_before) == 20,
		"Wave 2: Tienda incluye eab_box_20 (+20 sobres Eclipse Abisal -18%)",
		"ok=%s delta=%d" % [str(buy_box.get("ok", false)), eab_after - eab_before]
	)

	# 4. Protecciones ★ Favorita (quick_sell, crack_slab, VIP bounty) y Misprint (venta masiva de repetidas)
	career.reset_career(false)
	var cdef_com: CardDefinition = card_db.get_card_def("gpr_001")
	var fav_slab: CardInstance = CardInstance.create_new("w2_fav_slab", "gpr_010", "set_01_origins", "holo_foil", CardCondition.create_from_params(11, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(fav_slab, card_db.get_grading_config("PCA"))
	career.inventory.register_new_card(fav_slab, InventoryEntry.LOC_SLAB_VAULT, -1, 1)
	career.toggle_card_favorite("w2_fav_slab")
	var qs_blocked: Dictionary = career.quick_sell_card_direct("w2_fav_slab")
	var cr_blocked: Dictionary = career.crack_card_slab("w2_fav_slab")
	var test_bounty: Dictionary = {"bounty_id": "b_w2", "target_company": "PCA", "min_grade_score": 9.0, "fulfilled": false}
	var b_no_fav: Array[InventoryEntry] = BountyAuctionService.find_matching_slabs_for_bounty(test_bounty, career.inventory, card_db.get_cards_by_id_map(), false)
	var b_with_fav: Array[InventoryEntry] = BountyAuctionService.find_matching_slabs_for_bounty(test_bounty, career.inventory, card_db.get_cards_by_id_map(), true)

	var dupe_a: CardInstance = CardInstance.create_new("w2_d1", "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(21, 0.50, 0.50, 0.0, 0.0, 0.0))
	var mp_cond: CardCondition = CardCondition.create_from_params(22, 0.72, 0.50, 0.02, 0.02, 0.02)
	mp_cond.misprint_type = "factory_miscut"
	var dupe_mp: CardInstance = CardInstance.create_new("w2_d_mp", "gpr_001", "set_01_origins", "standard", mp_cond)
	var dupe_c: CardInstance = CardInstance.create_new("w2_d3", "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(23, 0.55, 0.55, 0.04, 0.04, 0.04))
	career.inventory.register_new_card(dupe_a, InventoryEntry.LOC_BINDER, -1, 1)
	career.inventory.register_new_card(dupe_mp, InventoryEntry.LOC_BINDER, -1, 1)
	career.inventory.register_new_card(dupe_c, InventoryEntry.LOC_BINDER, -1, 1)
	var dupe_prev: Dictionary = career.preview_duplicate_bulk(8.0)
	var sell_uids_v: Variant = dupe_prev.get("sellable_uids", [])
	var sell_uids: Array = sell_uids_v if sell_uids_v is Array else []
	_assert_true(
		not bool(qs_blocked.get("ok", true))
		and not bool(cr_blocked.get("ok", true))
		and b_no_fav.is_empty() and b_with_fav.size() == 1
		and not sell_uids.has("w2_d_mp") and sell_uids.has("w2_d3"),
		"Wave 2: Protección ★ Favorita (venta/crack/VIP) y protección Misprint en venta masiva de repetidas",
		"qs=%s cr=%s b_no=%d b_yes=%d sell=%s" % [str(qs_blocked.get("ok")), str(cr_blocked.get("ok")), b_no_fav.size(), b_with_fav.size(), str(sell_uids)]
	)

	# 5. Contraoferta 1-shot en Mercado Online
	var mock_offers: Array[Dictionary] = [
		{"offer_id": "off_w2_test", "uid": "w2_d1", "card_name": cdef_com.name, "buyer_name": "Coleccionista", "offered_usd": 20.0, "asking_usd": 22.0, "market_val_usd": 20.0, "reason_note": "", "day_created": 1}
	]
	var mock_listings: Dictionary = {"w2_d1": {"uid": "w2_d1", "asking_price_usd": 22.0, "day_listed": 1}}
	var cnt_1: Dictionary = MarketService.counter_buyer_offer("off_w2_test", mock_offers, mock_listings, 1)
	var cnt_2: Dictionary = MarketService.counter_buyer_offer("off_w2_test", mock_offers, mock_listings, 1)
	var one_shot_ok: bool = bool(cnt_1.get("ok", false)) and (not bool(cnt_2.get("ok", true)))
	if bool(cnt_1.get("accepted", false)):
		one_shot_ok = one_shot_ok and is_equal_approx(float(cnt_1.get("new_offer_usd", 0.0)), 22.0)
	else:
		one_shot_ok = one_shot_ok and bool(cnt_1.get("walked_away", false)) and mock_offers.is_empty()
	_assert_true(
		one_shot_ok,
		"Wave 2: MarketService.counter_buyer_offer aplica contraoferta +10% en 1 solo intento sin bucle",
		"c1=%s c2=%s" % [str(cnt_1), str(cnt_2)]
	)

	# 6. Convención: Rellenar vitrina mid-show actualiza Hype + cierre atómico evita replay en el mismo día
	career.reset_career(false)
	career.profile.cash_usd = 150.0
	var c_sc1: CardInstance = CardInstance.create_new("w2_sc1", "gpr_010", "set_01_origins", "holo_foil", CardCondition.create_from_params(31, 0.50, 0.50, 0.0, 0.0, 0.0))
	var c_sc2: CardInstance = CardInstance.create_new("w2_sc2", "gpr_010", "set_01_origins", "holo_foil", CardCondition.create_from_params(32, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(c_sc2, card_db.get_grading_config("PCA"))
	career.inventory.register_new_card(c_sc1, InventoryEntry.LOC_BINDER, -1, 1)
	career.inventory.register_new_card(c_sc2, InventoryEntry.LOC_SLAB_VAULT, -1, 1)
	var sc_init: Array[String] = ["w2_sc1"]
	var st_conv: Dictionary = career.start_convention("local_meetup", sc_init, true)
	var hype_before: int = int((career.active_convention.get("hype", {}) as Dictionary).get("hype_score", 0))
	var add_arr: Array[String] = ["w2_sc2"]
	var rf_res: Dictionary = career.refill_convention_showcase(add_arr)
	var hype_after: int = int((career.active_convention.get("hype", {}) as Dictionary).get("hype_score", 0))
	var day_before_end: int = career.profile.current_day
	var c_modal: ConventionHUDModal = ConventionHUDModal.new()
	root.add_child(c_modal)
	await process_frame
	c_modal.open_modal()
	c_modal.trigger_finish_show()
	var day_after_finish: int = career.profile.current_day
	c_modal._on_summary_return_pressed()
	var day_after_return: int = career.profile.current_day
	root.remove_child(c_modal)
	c_modal.free()
	_assert_true(
		bool(st_conv.get("ok", false)) and bool(rf_res.get("ok", false))
		and hype_after > hype_before
		and day_after_finish == day_before_end + 1 and day_after_return == day_after_finish,
		"Wave 2: Convención permite rellenar vitrina mid-show (+Hype) y avanza exactamente +1 día al cerrar",
		"hype=%d->%d days=%d->%d->%d" % [hype_before, hype_after, day_before_end, day_after_finish, day_after_return]
	)

	# 7. Envíos: incidentes muestran nombre legible + Ceremonia Slab por Slab en ShippingStationModal
	career.reset_career(false)
	career.profile.cash_usd = 200.0
	var ship_uids: Array[String] = []
	for si: int in range(6):
		var c_sh: CardInstance = CardInstance.create_new("w2_sh_%d" % si, "gpr_010", "set_01_origins", "holo_foil", CardCondition.create_from_params(50 + si, 0.50, 0.50, 0.0, 0.0, 0.0))
		c_sh.protection = "raw"
		career.inventory.register_new_card(c_sh, InventoryEntry.LOC_BINDER, -1, 1)
		ship_uids.append(c_sh.instance_uid)
	var sub_res: Dictionary = career.submit_grading_batch(ship_uids, "CGA")
	var sub_ord: GradingOrder = sub_res.get("order", null) as GradingOrder
	var incidents_named_ok: bool = true
	if sub_ord != null:
		for note_s: String in sub_ord.transit_incidents:
			if note_s.begins_with("gpr_"):
				incidents_named_ok = false
	for _d: int in range(4):
		career.advance_day()
	var s_modal: ShippingStationModal = ShippingStationModal.new()
	root.add_child(s_modal)
	await process_frame
	s_modal.open_modal("orders")
	s_modal._on_unbox_order_pressed(sub_ord.order_id if sub_ord != null else "")
	var stage_started: bool = s_modal.is_reveal_stage_active()
	s_modal.advance_reveal_step()
	s_modal.show_reveal_summary()
	var stage_ended: bool = not s_modal.is_reveal_stage_active()
	root.remove_child(s_modal)
	s_modal.free()
	_assert_true(
		bool(sub_res.get("ok", false)) and incidents_named_ok and stage_started and stage_ended,
		"Wave 2: Incidentes usan nombre de carta y ShippingStationModal activa/avanza Ceremonia de Slabs",
		"sub=%s named=%s start=%s end=%s" % [str(sub_res.get("ok")), str(incidents_named_ok), str(stage_started), str(stage_ended)]
	)
	career.reset_career(false)


func _test_audit_wave3_forum_colliders_protections_and_ui_regressions() -> void:
	var card_db: CardDatabaseManager = root.get_node_or_null("CardDatabase") as CardDatabaseManager
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	# 1. Colliders del Foro 3D quedan bajo y=0.76m (cartas 3D clicables) + luz Tasación Intensa + atenuación UV de sala
	var booth: ConventionBoothBuilder = ConventionBoothBuilder.new()
	root.add_child(booth)
	await process_frame
	var pb_body: Node = booth.get_node_or_null("PlayerVendorBooth")
	var pb_col: CollisionShape3D = pb_body.get_child(0) as CollisionShape3D if (pb_body != null and pb_body.get_child_count() > 0) else null
	var pb_top_y: float = 9.0
	if pb_col != null and pb_col.shape is BoxShape3D:
		pb_top_y = pb_col.position.y + (pb_col.shape as BoxShape3D).size.y * 0.5
	var nb_body: Node = booth.get_node_or_null("NeighborBooth_0")
	var nb_col: CollisionShape3D = nb_body.get_child(0) as CollisionShape3D if (nb_body != null and nb_body.get_child_count() > 0) else null
	var nb_top_y: float = 9.0
	if nb_col != null and nb_col.shape is BoxShape3D:
		nb_top_y = nb_col.position.y + (nb_col.shape as BoxShape3D).size.y * 0.5

	var key_light: OmniLight3D = booth.get_node_or_null("ExpoKeyLight") as OmniLight3D
	var hall_light: OmniLight3D = booth.get_node_or_null("ForumAtriumLight_0") as OmniLight3D
	booth._on_lamp_mode_changed("Tasación Intensa", 5.2)
	var high_e: float = key_light.light_energy if key_light != null else 0.0
	var hall_norm_e: float = hall_light.light_energy if hall_light != null else 0.0
	booth._on_uv_mode_changed(true)
	var hall_uv_e: float = hall_light.light_energy if hall_light != null else 9.0
	booth._on_uv_mode_changed(false)
	root.remove_child(booth)
	booth.free()
	_assert_true(
		pb_top_y <= 0.77 and nb_top_y <= 0.77 and high_e >= 2.5 and hall_uv_e < hall_norm_e * 0.5,
		"Wave 3: Colliders del Foro <= 0.76m despejan cartas 3D, Tasación Intensa sube luz y UV atenúa sala",
		"pb_top=%.3f nb_top=%.3f high=%.2f hall=%.2f->%.2f" % [pb_top_y, nb_top_y, high_e, hall_norm_e, hall_uv_e]
	)

	# 2. restore_studio_from_convention() no teletransporta cámara a (0,0,0) cuando nunca se entró a convención
	var packed: PackedScene = load("res://scenes/room/desk_room.tscn") as PackedScene
	var room: Node3D = packed.instantiate() as Node3D
	root.add_child(room)
	await process_frame
	var player: HybridPlayerController = room.get_node_or_null("Player") as HybridPlayerController
	var cam_ok: bool = false
	if player != null:
		player.enter_desk_station(true)
		var cam: Camera3D = player.get_node_or_null("HeadPivot/Camera3D") as Camera3D
		var pos_before: Vector3 = cam.global_position if cam != null else Vector3.ZERO
		player.restore_studio_from_convention()
		var pos_after: Vector3 = cam.global_position if cam != null else Vector3.ZERO
		cam_ok = pos_before.length() > 0.3 and pos_before.distance_to(pos_after) < 0.01
	root.remove_child(room)
	room.free()
	_assert_true(
		cam_ok,
		"Wave 3: restore_studio_from_convention() preserva cámara del escritorio si no hay convención activa"
	)

	# 3. Cooldown de contraoferta/rechazo sobrevive unlist+relist y ★ Favorita bloquea Mercado, VIP y Convención
	career.reset_career(false)
	career.profile.cash_usd = 200.0
	var fav_c: CardInstance = CardInstance.create_new("w3_fav", "gpr_010", "set_01_origins", "holo_foil", CardCondition.create_from_params(71, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(fav_c, card_db.get_grading_config("PCA"))
	career.inventory.register_new_card(fav_c, InventoryEntry.LOC_SLAB_VAULT, -1, 1)
	career.toggle_card_favorite("w3_fav")
	var fav_list_ok: bool = career.list_card_for_sale("w3_fav", 50.0)
	var b_arr: Array[Dictionary] = [{"bounty_id": "b_w3", "target_company": "PCA", "min_grade_score": 9.0, "fulfilled": false, "payout_mult": 1.4, "min_payout_usd": 20.0, "rep_reward": 3}]
	var fav_bounty: Dictionary = BountyAuctionService.fulfill_bounty("b_w3", "w3_fav", b_arr, career.profile, career.inventory, card_db.get_cards_by_id_map(), card_db.get_all_grading_companies())
	var fav_conv: Dictionary = career.start_convention("local_meetup", ["w3_fav"], true)

	var mkt_c: CardInstance = CardInstance.create_new("w3_mkt", "gpr_010", "set_01_origins", "holo_foil", CardCondition.create_from_params(72, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(mkt_c, card_db.get_grading_config("PCA"))
	career.inventory.register_new_card(mkt_c, InventoryEntry.LOC_SLAB_VAULT, -1, 1)
	career.list_card_for_sale("w3_mkt", 10.0)
	career.market_cooldown_day_by_uid["w3_mkt"] = career.profile.current_day
	career.unlist_card("w3_mkt")
	career.list_card_for_sale("w3_mkt", 10.0)
	var offers_after_relist: int = 0
	for off_r: Dictionary in career.buyer_offers:
		if str(off_r.get("uid", "")) == "w3_mkt":
			offers_after_relist += 1
	_assert_true(
		not fav_list_ok and not bool(fav_bounty.get("ok", true)) and not bool(fav_conv.get("ok", true)) and offers_after_relist == 0,
		"Wave 3: ★ Favorita bloqueada en Mercado/VIP/Convención y cooldown de rechazo persiste tras unlist+relist",
		"list=%s vip=%s conv=%s relist_offers=%d" % [str(fav_list_ok), str(fav_bounty.get("ok")), str(fav_conv.get("ok")), offers_after_relist]
	)

	# 4. Cartas en vitrina de convención activa protegidas contra crack/quick_sell/list + next_bid_usd en subasta + close_modal limpia ceremonia
	career.reset_career(false)
	career.profile.cash_usd = 250.0
	var sc_c: CardInstance = CardInstance.create_new("w3_conv_slab", "gpr_010", "set_01_origins", "holo_foil", CardCondition.create_from_params(81, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(sc_c, card_db.get_grading_config("PCA"))
	career.inventory.register_new_card(sc_c, InventoryEntry.LOC_SLAB_VAULT, -1, 1)
	var conv_open: Dictionary = career.start_convention("local_meetup", ["w3_conv_slab"], true)
	var conv_crack: Dictionary = career.crack_card_slab("w3_conv_slab")
	var conv_qs: Dictionary = career.quick_sell_card_direct("w3_conv_slab")
	var conv_list: bool = career.list_card_for_sale("w3_conv_slab", 40.0)

	var test_lot: Dictionary = {
		"lot_id": "lot_w3",
		"title": "Test Lot",
		"card_name": "Aetherion Prime",
		"current_bid_usd": 20.0,
		"min_increment_usd": 5.0,
		"rival_max_usd": 80.0,
		"rounds_left": 3,
		"rival_name": "Rival",
		"status": "open",
		"card_dict": sc_c.to_dict(),
	}
	var auc_lots: Array[Dictionary] = [test_lot]
	var bid_res: Dictionary = BountyAuctionService.place_auction_bid("lot_w3", auc_lots, career.profile, career.inventory)
	var bid_next_ok: bool = bool(bid_res.get("ok", false)) and float(bid_res.get("next_bid_usd", 0.0)) > 25.0

	var ship_m: ShippingStationModal = ShippingStationModal.new()
	root.add_child(ship_m)
	await process_frame
	ship_m._reveal_stage_active = true
	ship_m.close_modal()
	var cer_closed: bool = not ship_m.is_reveal_stage_active()
	root.remove_child(ship_m)
	ship_m.free()

	_assert_true(
		bool(conv_open.get("ok", false)) and not bool(conv_crack.get("ok", true)) and not bool(conv_qs.get("ok", true)) and not conv_list and bid_next_ok and cer_closed,
		"Wave 3: Vitrina activa bloquea crack/venta/listado, subasta reporta next_bid_usd y close_modal cierra ceremonia",
		"open=%s cr=%s qs=%s list=%s bid_next=%.2f cer_closed=%s" % [
			str(conv_open.get("ok")), str(conv_crack.get("ok")), str(conv_qs.get("ok")),
			str(conv_list), float(bid_res.get("next_bid_usd", 0.0)), str(cer_closed),
		]
	)
	career.reset_career(false)


func _test_audit_wave4_economy_shaders_audio_and_saves() -> void:
	var card_db: CardDatabaseManager = root.get_node_or_null("CardDatabase") as CardDatabaseManager
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if card_db == null or career == null:
		return

	# 1. live_trade con común $0.05 nunca regala chases y lowballer nunca oferta > claimed_app_usd
	career.reset_career(false)
	career.profile.cash_usd = 200.0
	var cheap_c: CardInstance = CardInstance.create_new("w4_com", "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(91, 0.50, 0.50, 0.0, 0.0, 0.0))
	career.inventory.register_new_card(cheap_c, InventoryEntry.LOC_BINDER, -1, 1)
	var st_w4: Dictionary = career.start_convention("local_meetup", ["w4_com"], true)
	career.active_convention["current_turn"] = 4 # turno garantizado de live_trade
	var trade_enc: Dictionary = career.next_convention_encounter()
	var trade_ok: bool = (
		bool(st_w4.get("ok", false))
		and str(trade_enc.get("type", "")) == "live_trade"
		and float(trade_enc.get("offered_card_base_usd", 99.0)) <= 0.25
	)
	# Verificar coherencia de lowballer en 20 días distintos
	var lowball_coherent: bool = true
	var defs_m: Dictionary = card_db.get_cards_by_id_map()
	var comps_m: Dictionary = card_db.get_all_grading_companies()
	var set_m: Array[CardDefinition] = []
	for item_m: Variant in card_db.get_all_set_cards("set_01_origins"):
		if item_m is CardDefinition:
			set_m.append(item_m)
	for d_lb: int in range(1, 21):
		career.active_convention["day"] = d_lb
		career.active_convention["current_turn"] = 0
		var enc_lb: Dictionary = ConventionService.generate_next_encounter(
			career.active_convention, career.inventory, defs_m, comps_m, set_m,
			card_db.get_market_config(), career.get_price_guide_config()
		)
		var cl_app: float = float(enc_lb.get("claimed_app_usd", 0.0))
		var r_app: float = float(enc_lb.get("app_price_usd", 0.0))
		var cur_o: float = float(enc_lb.get("current_offer_usd", 0.0))
		if cl_app < r_app - 0.005 and cur_o > cl_app + 0.005:
			lowball_coherent = false
			break
	_assert_true(
		trade_ok and lowball_coherent,
		"Wave 4: live_trade proporcional en comunes (sin exploit chase) y lowballer coherente (oferta <= claimed_app)",
		"trade_base=%.2f lowball_ok=%s" % [float(trade_enc.get("offered_card_base_usd", -1.0)), str(lowball_coherent)]
	)

	# 2. Stands vecinos y subastas filtran pools de hits reales (Stand 1 EAB es cosmos_holo real, sin inflación artificial)
	var modern_all: Array[CardDefinition] = []
	for sid_a: String in ["set_01_origins", "set_02_abyss"]:
		for c_a: Variant in card_db.get_all_set_cards(sid_a):
			if c_a is CardDefinition:
				modern_all.append(c_a)
	var vintage_all: Array[CardDefinition] = []
	for c_v: Variant in card_db.get_all_set_cards("set_vintage_1999"):
		if c_v is CardDefinition:
			vintage_all.append(c_v)
	var nb_ok: bool = true
	for d_nb: int in range(1, 10):
		var nb_list: Array[Dictionary] = ConventionService.generate_neighbor_booths(d_nb, "local_meetup", modern_all, vintage_all, comps_m)
		if nb_list.size() < 3:
			nb_ok = false
			break
		var b1_items: Array = nb_list[1].get("items", []) as Array
		for it_b1: Variant in b1_items:
			if it_b1 is Dictionary and str((it_b1 as Dictionary).get("item_id", "")) == "nb1_eab_raw":
				var cd_b1: Dictionary = (it_b1 as Dictionary).get("card_dict", {}) as Dictionary
				if str(cd_b1.get("finish", "")) != "cosmos_holo":
					nb_ok = false
	var auc_lots: Array[Dictionary] = BountyAuctionService.generate_daily_auctions(7, modern_all, vintage_all, comps_m)
	var auc_real_val: bool = auc_lots.size() == 3
	for lot_v: Dictionary in auc_lots:
		var raw_cd_a: Variant = lot_v.get("card_dict", {})
		if raw_cd_a is Dictionary and not (raw_cd_a as Dictionary).is_empty():
			var l_inst: CardInstance = CardInstance.from_dict(raw_cd_a as Dictionary)
			var l_def: CardDefinition = card_db.get_card_def(l_inst.definition_id)
			if l_def != null:
				var est_v: float = float(lot_v.get("estimated_value_usd", 0.0))
				var true_v: float = GradingService.estimate_value_usd(l_inst, l_def, comps_m.get(l_inst.grading_company.to_upper(), {}) if l_inst.is_graded else {})
				if est_v > maxf(2.5, true_v * 1.15):
					auc_real_val = false
	_assert_true(
		nb_ok and auc_real_val,
		"Wave 4: Stands vecinos (EAB cosmos_holo real) y subastas nocturnas usan pools de hits y valuaciones reales",
		"nb_ok=%s auc_real=%s" % [str(nb_ok), str(auc_real_val)]
	)

	# 3. MilestoneService sin extra_sets no hereda GPR, InventoryService.upsert_card desaloja duplicados, SaveService valida versión
	career.reset_career(false)
	for gpr_c: CardDefinition in set_m:
		career.profile.record_card_discovered(gpr_c.id, "standard")
	var ms_empty_extra: Array[Dictionary] = MilestoneService.evaluate_milestones(career.profile, career.inventory, set_m, card_db.get_milestones_config(), {})
	var abyss_zero: bool = true
	for m_it: Dictionary in ms_empty_extra:
		var mid_s: String = str(m_it.get("id", ""))
		if (mid_s == "dex_abyss_14" or mid_s == "dex_vintage_12") and int(m_it.get("current_value", -1)) != 0:
			abyss_zero = false

	var inv_u: InventoryService = InventoryService.new()
	var c_u1: CardInstance = CardInstance.create_new("w4_u1", "gpr_001", "set_01_origins", "standard", CardCondition.create_from_params(1, 0.5, 0.5, 0.0, 0.0, 0.0))
	var c_u2: CardInstance = CardInstance.create_new("w4_u2", "gpr_002", "set_01_origins", "standard", CardCondition.create_from_params(2, 0.5, 0.5, 0.0, 0.0, 0.0))
	inv_u.upsert_card(c_u1, InventoryEntry.LOC_PLAYMAT, 0, 1)
	inv_u.upsert_card(c_u2, InventoryEntry.LOC_BINDER, -1, 1)
	inv_u.upsert_card(c_u2, InventoryEntry.LOC_PLAYMAT, 0, 1)
	var e_u1: InventoryEntry = inv_u.get_entry("w4_u1")
	var e_u2: InventoryEntry = inv_u.get_entry("w4_u2")
	inv_u.upsert_card(c_u2) # location vacío preserva slot_index 0
	var upsert_ok: bool = (
		e_u1 != null and e_u1.location == InventoryEntry.LOC_BINDER and e_u1.slot_index == -1
		and e_u2 != null and e_u2.location == InventoryEntry.LOC_PLAYMAT and e_u2.slot_index == 0
	)

	var fut_path: String = "user://_test_future_save.json"
	var ff: FileAccess = FileAccess.open(fut_path, FileAccess.WRITE)
	if ff != null:
		ff.store_string(JSON.stringify({"schema_version": 999, "profile": {}, "inventory": {}}))
		ff.close()
	var fut_res: Dictionary = SaveService.load_career(fut_path, card_db.get_career_config())
	SaveService.delete_save(fut_path)
	var empty_vk: String = PriceGuideService.variant_key(CardInstance.create_new("bad", "", "set_01_origins", "standard", null))
	_assert_true(
		abyss_zero and upsert_ok and not bool(fut_res.get("ok", true)) and empty_vk.is_empty(),
		"Wave 4: Metas Set Dex aisladas, upsert_card desaloja slots, SaveService rechaza v999 y variant_key filtra vacíos",
		"abyss0=%s upsert=%s fut_ok=%s vk='%s'" % [str(abyss_zero), str(upsert_ok), str(fut_res.get("ok")), empty_vk]
	)

	# 4. Audio sin pop al final (fade-out a 0) y StudioThemeBuilder incluye PopupMenu + margen estable en botones
	var wav_chase: AudioStreamWAV = DeskAudioManager.synthesize_clip("chase_reveal", 1.10, 523.25)
	var last_s16: int = wav_chase.data.decode_s16(wav_chase.data.size() - 2) if wav_chase != null and wav_chase.data.size() >= 2 else 9999
	var theme_st: Theme = StudioThemeBuilder.get_theme()
	var bn_s: StyleBoxFlat = theme_st.get_stylebox("normal", "Button") as StyleBoxFlat
	var bp_s: StyleBoxFlat = theme_st.get_stylebox("pressed", "Button") as StyleBoxFlat
	var same_v_pad: bool = (
		bn_s != null and bp_s != null
		and is_equal_approx(bn_s.content_margin_top + bn_s.content_margin_bottom, bp_s.content_margin_top + bp_s.content_margin_bottom)
	)
	var has_popup_theme: bool = theme_st.has_stylebox("panel", "PopupMenu")
	_assert_true(
		absi(last_s16) <= 2 and same_v_pad and has_popup_theme,
		"Wave 4: Audio chase_reveal termina en silencio (sin pop), botones sin salto 1px y PopupMenu estilizado",
		"last_s16=%d same_pad=%s popup=%s" % [last_s16, str(same_v_pad), str(has_popup_theme)]
	)
	career.reset_career(false)


func _test_audit_wave5_gpu_art_slabs_and_hud_polish() -> void:
	var card_db: CardDatabaseManager = root.get_node_or_null("CardDatabase") as CardDatabaseManager
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	var events: Node = root.get_node_or_null("GameEvents")
	if card_db == null or career == null:
		return

	# 1. Card3D._kill_protection_tween() restaura transforms de sleeve/toploader/slab y stand_on_shelf fuera del árbol es seguro
	var cdef: CardDefinition = card_db.get_card_def("gpr_010")
	var cinst: CardInstance = CardInstance.create_new("w5_c3d", "gpr_010", "set_01_origins", "holo_foil", CardCondition.create_from_params(501, 0.50, 0.50, 0.0, 0.0, 0.0))
	var card3d: Card3D = Card3D.new()
	card3d.setup(cdef, cinst)
	card3d.stand_on_shelf(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), true) # fuera del árbol: no debe disparar error ni perder posición
	var shelf_pos_ok: bool = card3d.transform.origin.distance_to(Vector3(0.0, 0.5, 0.0)) < 0.001
	root.add_child(card3d)
	card3d.set_protection_state("penny_sleeve", true)
	if card3d._sleeve_node != null:
		card3d._sleeve_node.position = Vector3(0.0, 0.0, 0.055)
	card3d._kill_protection_tween()
	var sleeve_reset_ok: bool = card3d._sleeve_node != null and card3d._sleeve_node.position.is_zero_approx()
	root.remove_child(card3d)
	card3d.free()
	_assert_true(
		shelf_pos_ok and sleeve_reset_ok,
		"Wave 5: Card3D restaura posición de sleeve al cancelar tween y stand_on_shelf funciona fuera del árbol",
		"shelf=%s sleeve_reset=%s" % [str(shelf_pos_ok), str(sleeve_reset_ok)]
	)

	# 2. Caché compartida de BoxMesh en Estudio y Foro + elementos/descriptores de carta y slab
	StudioPropsBuilder.clear_caches()
	ConventionBoothBuilder.clear_caches()
	var sb_a: BoxMesh = StudioPropsBuilder._get_shared_box_mesh(Vector3(0.12, 0.04, 0.08))
	var sb_b: BoxMesh = StudioPropsBuilder._get_shared_box_mesh(Vector3(0.12, 0.04, 0.08))
	var cb_a: BoxMesh = ConventionBoothBuilder._get_shared_box_mesh(Vector3(0.25, 0.10, 0.15))
	var cb_b: BoxMesh = ConventionBoothBuilder._get_shared_box_mesh(Vector3(0.25, 0.10, 0.15))
	var shared_box_ok: bool = (sb_a == sb_b) and (cb_a == cb_b)
	var elem_ok: bool = (
		CardFaceRenderer._element_short("fighting") == "LUC"
		and CardFaceRenderer._element_short("darkness") == "OSC"
		and CardFaceRenderer._element_short("none") == "—"
	)
	var sc: SlabLabelRenderer.SlabLabelCanvas = SlabLabelRenderer.SlabLabelCanvas.new()
	var vgs_desc_ok: bool = (
		sc._extract_vgs_descriptor(6.5) == "EX-MT+"
		and sc._extract_vgs_descriptor(4.0) == "VG-EX"
		and sc._extract_vgs_descriptor(2.0) == "GOOD"
		and sc._extract_vgs_descriptor(1.0) == "POOR"
	)
	sc.free()
	_assert_true(
		shared_box_ok and elem_ok and vgs_desc_ok,
		"Wave 5: BoxMesh compartido en Estudio/Foro, _element_short completo y descriptores VGS <= 6.5",
		"box=%s elem=%s vgs=%s" % [str(shared_box_ok), str(elem_ok), str(vgs_desc_ok)]
	)

	# 3. HudLoupePanel traduce tokens UV en español y ancla abajo-izquierda sin tapar Dashboard + HudPhone refresca al cambiar de día
	var loupe: HudLoupePanel = HudLoupePanel.new()
	root.add_child(loupe)
	var cf_txt: String = HudLoupePanel.format_authenticity_alert("counterfeit")
	var ai_txt: String = HudLoupePanel.format_authenticity_alert("altered_ink")
	var loupe_anchor_ok: bool = is_equal_approx(loupe.anchor_top, 1.0) and is_equal_approx(loupe.offset_top, -124.0)
	loupe.apply_telemetry({"uv_active": true, "authenticity_alert": "counterfeit", "front_ratio_str": "50/50", "back_ratio_str": "50/50"}, "PCA")
	var loupe_localized_ok: bool = (
		loupe._alert.visible
		and loupe._alert.text == cf_txt
		and cf_txt.find("Falsificación") >= 0
		and ai_txt.find("Tinta alterada") >= 0
		and cf_txt != "counterfeit"
	)
	root.remove_child(loupe)
	loupe.free()

	var phone: HudPhone = HudPhone.new()
	root.add_child(phone)
	phone.open_phone(3)
	if events != null and events.has_signal("day_advanced"):
		events.emit_signal("day_advanced", 8, "Lunes", 0, 0)
	var phone_day_ok: bool = phone._clock != null and phone._clock.text.begins_with("Día 8")
	root.remove_child(phone)
	phone.free()
	await process_frame

	_assert_true(
		loupe_anchor_ok and loupe_localized_ok and phone_day_ok,
		"Wave 5: HudLoupePanel localiza alertas UV y ancla sin solapar Dashboard; HudPhone refresca reloj al avanzar día",
		"anchor=%s loc=%s phone=%s" % [str(loupe_anchor_ok), str(loupe_localized_ok), str(phone_day_ok)]
	)


func _test_audit_wave6_localization_modals_and_regressions() -> void:
	var career: CareerManager = root.get_node_or_null("CareerData") as CareerManager
	if career == null:
		return

	# 1. Elemento de moda siempre en español: traducción completa y rótulo del Hub sin tokens en inglés
	var expected_names: Dictionary = {
		"fire": "Fuego", "water": "Agua", "grass": "Planta", "electric": "Rayo",
		"psychic": "Psíquico", "metal": "Metal", "dragon": "Dragón",
	}
	var helper_ok: bool = true
	for tok: String in expected_names.keys():
		if HudStyle.translate_element_name(tok) != str(expected_names[tok]):
			helper_ok = false
	career.reset_career(false)
	var hot_w6: String = str(career.get_daily_market_trend().get("hot_element", "fire"))
	var hub: MerchantHubModal = MerchantHubModal.new()
	root.add_child(hub)
	hub.refresh_view()
	var hub_txt: String = hub._trend_label.text if hub._trend_label != null else ""
	root.remove_child(hub)
	hub.free()
	await process_frame
	var hub_ok: bool = (
		hub_txt.find("Elemento %s" % HudStyle.translate_element_name(hot_w6).to_upper()) >= 0
		and not hub_txt.contains("%s (" % hot_w6.capitalize())
	)
	_assert_true(
		helper_ok and hub_ok,
		"Wave 6: Elemento de moda traducido al español en el Hub de Comercio y en el helper de elementos",
		"helper=%s hub='%s' hot=%s" % [str(helper_ok), hub_txt, hot_w6]
	)

	var card_db: CardDatabaseManager = root.get_node_or_null("CardDatabase") as CardDatabaseManager
	if card_db == null:
		return

	# 2. Blindaje SaveService: protect_player_saves bloquea escritura y borrado sobre partidas reales
	var prev_report: bool = SaveService.report_rejections
	SaveService.report_rejections = false
	var block_write_1: bool = not SaveService.save_career(career.profile, career.inventory, SaveService.DEFAULT_SAVE_PATH, {})
	var block_del_2: bool = not SaveService.delete_save("user://career_save_slot2.json")
	var block_del_3: bool = not SaveService.delete_save("user://career_save_slot3.json")
	SaveService.report_rejections = prev_report
	_assert_true(
		block_write_1 and block_del_2 and block_del_3 and SaveService.get_slot_path(2).find("_test_slots") >= 0,
		"Wave 6: SaveService protege las partidas reales del jugador y redirige ranuras de prueba a _test_slots",
		"w1=%s d2=%s d3=%s p2=%s" % [str(block_write_1), str(block_del_2), str(block_del_3), SaveService.get_slot_path(2)]
	)

	# 3. LGA nota 5 alcanzable bajo ex_mt_6 (590) y monotónica en score_1000
	var lga_cfg: Dictionary = card_db.get_grading_config("LGA")
	var saw_lga5: bool = false
	var lga_mono_ok: bool = true
	var prev_grade: int = 0
	var score_grade_pairs: Array[Vector2i] = []
	for step_i: int in range(18):
		var wear_v: float = 0.05 + float(step_i) * 0.045
		var c_lga: CardCondition = CardCondition.create_from_params(6100 + step_i, 0.56 + float(step_i) * 0.012, 0.50, wear_v, wear_v, wear_v)
		var rep_lga: Dictionary = GradingService.evaluate_condition(c_lga, lga_cfg)
		var g_i: int = int(rep_lga.get("grade", 0))
		var sc_i: int = int(rep_lga.get("score_1000", 0))
		score_grade_pairs.append(Vector2i(sc_i, g_i))
		if g_i == 5:
			saw_lga5 = true
	score_grade_pairs.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	for pair: Vector2i in score_grade_pairs:
		if pair.y < prev_grade:
			lga_mono_ok = false
		prev_grade = pair.y
	var has_json_ex6: bool = (lga_cfg.get("score_bands", {}) as Dictionary).has("ex_mt_6")
	_assert_true(
		saw_lga5 and lga_mono_ok and has_json_ex6,
		"Wave 6: Escalera LGA bajo 590 produce nota 5 alcanzable, monotónica y anclada a score_bands.ex_mt_6",
		"lga5=%s mono=%s json_ex6=%s" % [str(saw_lga5), str(lga_mono_ok), str(has_json_ex6)]
	)

	# 4. MarketService: prospect_profile_weights + mensaje confiscada + porcentaje postal desde config
	var set_cards_w6: Array[CardDefinition] = card_db.get_all_set_cards("set_01_origins")
	var no_trap_cfg: Dictionary = card_db.get_market_config().duplicate(true)
	no_trap_cfg["prospect_profile_weights"] = {"hidden_gem": 0.4, "hidden_misprint": 0.2, "hidden_trap": 0.0, "standard_clean": 0.4}
	var zero_traps: bool = true
	for d_pr: int in range(1, 21):
		var pr_list: Array[Dictionary] = MarketService.generate_daily_raw_prospects(d_pr, set_cards_w6, no_trap_cfg)
		for pr_d: Dictionary in pr_list:
			var pr_inst: CardInstance = CardInstance.from_dict(pr_d.get("card_dict", {}) as Dictionary)
			if pr_inst.condition != null and not pr_inst.condition.is_authentic():
				zero_traps = false
				break

	var prof_m: PlayerProfile = PlayerProfile.create_default(card_db.get_career_config())
	var inv_m: InventoryService = InventoryService.new()
	var fake_cond: CardCondition = CardCondition.create_from_params(6201, 0.50, 0.50, 0.0, 0.0, 0.0)
	fake_cond.authenticity_flag = "counterfeit"
	var fake_c: CardInstance = CardInstance.create_new("w6_fake", "gpr_008", "set_01_origins", "holo_foil", fake_cond)
	inv_m.register_new_card(fake_c, InventoryEntry.LOC_LISTED_FOR_SALE, -1, 1)
	var offs_m: Array[Dictionary] = [{"offer_id": "off_w6_fake", "uid": "w6_fake", "card_name": "Fake", "buyer_name": "Buyer", "offered_usd": 10.0}]
	var list_m: Dictionary = {"w6_fake": {"uid": "w6_fake", "asking_price_usd": 10.0}}
	var fake_res: Dictionary = MarketService.accept_offer("off_w6_fake", offs_m, list_m, prof_m, inv_m, card_db.get_economy_config())
	var fake_msg_ok: bool = bool(fake_res.get("counterfeit_dispute", false)) and str(fake_res.get("reason", "")).find("confiscada") >= 0

	var custom_econ: Dictionary = card_db.get_economy_config().duplicate(true)
	custom_econ["raw_unprotected_sale_penalty"] = 0.25
	var dmg_pct_ok: bool = false
	for k_dm: int in range(25):
		var uid_dm: String = "w6_raw_%d" % k_dm
		var c_dm: CardInstance = CardInstance.create_new(uid_dm, "gpr_008", "set_01_origins", "holo_foil", CardCondition.create_from_params(6250 + k_dm, 0.5, 0.5, 0.0, 0.0, 0.0))
		inv_m.register_new_card(c_dm, InventoryEntry.LOC_LISTED_FOR_SALE, -1, 1)
		var o_dm: Array[Dictionary] = [{"offer_id": "off_dm_%d" % k_dm, "uid": uid_dm, "card_name": "Raw", "buyer_name": "Buyer", "offered_usd": 10.0}]
		var l_dm: Dictionary = {uid_dm: {"uid": uid_dm, "asking_price_usd": 10.0}}
		var r_dm: Dictionary = MarketService.accept_offer("off_dm_%d" % k_dm, o_dm, l_dm, prof_m, inv_m, custom_econ)
		if bool(r_dm.get("damaged_in_mail", false)):
			dmg_pct_ok = str(r_dm.get("reason", "")).find("25%") >= 0
			break
	_assert_true(
		zero_traps and fake_msg_ok and dmg_pct_ok,
		"Wave 6: MarketService respeta prospect_profile_weights, informa confiscación en disputas y usa %% postal configurado",
		"zero_traps=%s fake_msg=%s dmg25=%s" % [str(zero_traps), str(fake_msg_ok), str(dmg_pct_ok)]
	)

	# 5. VIP bounty bloqueado para slabs en vitrina de Convención + accept_all_offers no cuenta disputas como venta
	career.reset_career(false)
	career.profile.cash_usd = 500.0
	career.profile.reputation_points = 25
	career.ensure_bounties_and_auctions(true)
	var b_target: Dictionary = career.active_bounties[0] if not career.active_bounties.is_empty() else {}
	var b_co: String = str(b_target.get("target_company", "PCA"))
	var b_id: String = str(b_target.get("bounty_id", ""))
	var slab_v: CardInstance = CardInstance.create_new("w6_vip_slab", "gpr_010", "set_01_origins", "gold_etched", CardCondition.create_from_params(6301, 0.50, 0.50, 0.0, 0.0, 0.0))
	GradingService.apply_grade_to_card(slab_v, card_db.get_grading_config(b_co))
	career.inventory.register_new_card(slab_v, InventoryEntry.LOC_SLAB_VAULT, -1, 1)
	career.start_convention("local_meetup", ["w6_vip_slab"], true)
	var vip_blocked: Dictionary = career.fulfill_vip_bounty(b_id, "w6_vip_slab")
	career.finish_convention(false)

	var fake_hub_c: CardInstance = CardInstance.create_new("w6_hub_fake", "gpr_008", "set_01_origins", "holo_foil", fake_cond)
	career.inventory.register_new_card(fake_hub_c, InventoryEntry.LOC_LISTED_FOR_SALE, -1, 1)
	career.active_listings["w6_hub_fake"] = {"uid": "w6_hub_fake", "asking_price_usd": 10.0, "day_listed": 1}
	career.buyer_offers = [{"offer_id": "off_hub_fake", "uid": "w6_hub_fake", "card_name": "Fake", "buyer_name": "B", "offered_usd": 10.0}]
	var hub_disp: MerchantHubModal = MerchantHubModal.new()
	root.add_child(hub_disp)
	var sold_from_dispute: int = hub_disp.accept_all_offers()
	var disp_color_ok: bool = hub_disp._feedback_label != null and hub_disp._feedback_label.get_theme_color("font_color") == UiPalette.BRICK
	root.remove_child(hub_disp)
	hub_disp.free()
	_assert_true(
		not bool(vip_blocked.get("ok", true)) and career.inventory.has_uid("w6_vip_slab")
		and sold_from_dispute == 0 and disp_color_ok,
		"Wave 6: VIP bounty bloquea slabs en vitrina activa y accept_all_offers excluye disputas de falsificación (color rojo)",
		"vip_ok=%s sold=%d col=%s" % [str(vip_blocked.get("ok")), sold_from_dispute, str(disp_color_ok)]
	)

	# 6. ConventionService aplica vip_weight_mult: Gran Convención Nacional atrae más VIPs que Bazar Local
	var defs_w6: Dictionary = card_db.get_cards_by_id_map()
	var comps_w6: Dictionary = card_db.get_all_grading_companies()
	var inv_vip: InventoryService = InventoryService.new()
	var sc_uids_w6: Array[String] = []
	for s_i: int in range(4):
		var sc_c: CardInstance = CardInstance.create_new("w6_pca_%d" % s_i, "gpr_010", "set_01_origins", "gold_etched", CardCondition.create_from_params(6400 + s_i, 0.50, 0.50, 0.0, 0.0, 0.0))
		GradingService.apply_grade_to_card(sc_c, card_db.get_grading_config("PCA"))
		inv_vip.register_new_card(sc_c, InventoryEntry.LOC_SLAB_VAULT, -1, 1)
		sc_uids_w6.append(sc_c.instance_uid)
	var local_vips: int = 0
	var nat_vips: int = 0
	for d_v: int in range(1, 16):
		var p_loc: PlayerProfile = PlayerProfile.create_default(card_db.get_career_config())
		p_loc.cash_usd = 500.0
		p_loc.reputation_points = 30
		p_loc.current_day = d_v
		var s_loc: Dictionary = ConventionService.start_session(p_loc, inv_vip, "local_meetup", sc_uids_w6, defs_w6, comps_w6, card_db.get_convention_config(), true).get("session", {}) as Dictionary
		s_loc["current_turn"] = 0
		var e_loc: Dictionary = ConventionService.generate_next_encounter(s_loc, inv_vip, defs_w6, comps_w6, set_cards_w6, card_db.get_market_config(), career.get_price_guide_config())
		if str(e_loc.get("archetype_id", "")) == "vip_whale":
			local_vips += 1
		var p_nat: PlayerProfile = PlayerProfile.create_default(card_db.get_career_config())
		p_nat.cash_usd = 500.0
		p_nat.reputation_points = 30
		p_nat.current_day = d_v
		var s_nat: Dictionary = ConventionService.start_session(p_nat, inv_vip, "national_championship", sc_uids_w6, defs_w6, comps_w6, card_db.get_convention_config(), true).get("session", {}) as Dictionary
		s_nat["current_turn"] = 0
		var e_nat: Dictionary = ConventionService.generate_next_encounter(s_nat, inv_vip, defs_w6, comps_w6, set_cards_w6, card_db.get_market_config(), career.get_price_guide_config())
		if str(e_nat.get("archetype_id", "")) == "vip_whale":
			nat_vips += 1
	_assert_true(
		nat_vips > local_vips,
		"Wave 6: vip_weight_mult activo en Convenciones (Nacional atrae más ballenas VIP que Bazar Local)",
		"local=%d national=%d" % [local_vips, nat_vips]
	)

	# 7. DeskCardShowcase archiva definiciones ausentes, PackOpeningController aísla materiales de chispas y PauseSettingsModal avisa error al guardar
	career.reset_career(false)
	var sc_node: DeskCardShowcase = DeskCardShowcase.new()
	root.add_child(sc_node)
	var ghost_c: CardInstance = CardInstance.create_new("w6_ghost", "def_inexistente_w6", "set_01_origins", "standard", CardCondition.create_from_params(6501, 0.5, 0.5, 0.0, 0.0, 0.0))
	career.inventory.register_new_card(ghost_c, InventoryEntry.LOC_PLAYMAT, 0, 1)
	sc_node.restore_from_career()
	var ghost_entry: InventoryEntry = career.inventory.get_entry("w6_ghost")
	var ghost_stowed: bool = ghost_entry != null and ghost_entry.location != InventoryEntry.LOC_PLAYMAT
	root.remove_child(sc_node)
	sc_node.free()

	PackOpeningController.clear_caches()
	var po_spark: PackOpeningController = PackOpeningController.new()
	root.add_child(po_spark)
	po_spark._spawn_spark_burst(Vector3.ZERO, Color("#FF0000"), 6)
	po_spark._spawn_spark_burst(Vector3.ZERO, Color("#00FF00"), 6)
	var spark_isolated_ok: bool = false
	var spark_nodes: Array[CPUParticles3D] = []
	for ch: Node in po_spark.get_children():
		if ch is CPUParticles3D:
			spark_nodes.append(ch as CPUParticles3D)
	if spark_nodes.size() >= 2:
		var m0: StandardMaterial3D = spark_nodes[0].material_override as StandardMaterial3D
		var m1: StandardMaterial3D = spark_nodes[1].material_override as StandardMaterial3D
		spark_isolated_ok = m0 != null and m1 != null and m0 != m1 and m0.albedo_color.is_equal_approx(Color("#FF0000")) and m1.albedo_color.is_equal_approx(Color("#00FF00"))
	root.remove_child(po_spark)
	po_spark.free()

	var pause_m: PauseSettingsModal = PauseSettingsModal.new()
	root.add_child(pause_m)
	var prev_prof: PlayerProfile = career.profile
	career.profile = null
	pause_m._on_save_now_pressed()
	var save_err_lbl_ok: bool = pause_m._btn_save_now != null and pause_m._btn_save_now.text == "Error al Guardar"
	career.profile = prev_prof
	root.remove_child(pause_m)
	pause_m.free()
	await process_frame

	_assert_true(
		ghost_stowed and spark_isolated_ok and save_err_lbl_ok,
		"Wave 6: DeskCardShowcase archiva fantasmas, chispas por color no se repintan y PauseSettingsModal muestra error al guardar",
		"ghost=%s sparks=%s save_err=%s" % [str(ghost_stowed), str(spark_isolated_ok), str(save_err_lbl_ok)]
	)
	career.reset_career(false)
