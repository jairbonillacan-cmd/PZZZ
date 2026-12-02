class_name PackDispenser
extends StaticBody3D
## Caja dispensadora interactiva de sobres en el escritorio sincronizada con la expansión y stock sellado.

static var _set_mats: Dictionary = {}


static func clear_caches() -> void:
	_set_mats.clear()


func _ready() -> void:
	var events: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
	if events != null and not events.career_state_changed.is_connected(sync_stock_visuals):
		events.career_state_changed.connect(sync_stock_visuals)
	sync_stock_visuals()


func _exit_tree() -> void:
	var events: GameEventsBus = get_node_or_null("/root/GameEvents") as GameEventsBus
	if events != null and events.career_state_changed.is_connected(sync_stock_visuals):
		events.career_state_changed.disconnect(sync_stock_visuals)


func sync_stock_visuals() -> void:
	var active_set_id: String = _get_active_set_id()
	var packs_count: int = _get_sealed_packs_count(active_set_id)
	var body_mesh: MeshInstance3D = get_node_or_null("BoxBody") as MeshInstance3D
	var band_mesh: MeshInstance3D = get_node_or_null("GoldBand") as MeshInstance3D
	var peek1: MeshInstance3D = get_node_or_null("PackPeek1") as MeshInstance3D
	var peek2: MeshInstance3D = get_node_or_null("PackPeek2") as MeshInstance3D
	var peek3: MeshInstance3D = get_node_or_null("PackPeek3") as MeshInstance3D

	var theme_mats: Dictionary = _get_set_theme_mats(active_set_id)
	var body_mat: StandardMaterial3D = theme_mats.get("body", null) as StandardMaterial3D
	var band_mat: StandardMaterial3D = theme_mats.get("band", null) as StandardMaterial3D
	var peek_mat: StandardMaterial3D = theme_mats.get("peek", null) as StandardMaterial3D

	if body_mesh != null and body_mat != null:
		body_mesh.set_surface_override_material(0, body_mat)
	if band_mesh != null and band_mat != null:
		band_mesh.set_surface_override_material(0, band_mat)
	if peek1 != null:
		peek1.visible = packs_count >= 1
		if peek_mat != null:
			peek1.set_surface_override_material(0, peek_mat)
	if peek2 != null:
		peek2.visible = packs_count >= 2
		if peek_mat != null:
			peek2.set_surface_override_material(0, peek_mat)
	if peek3 != null:
		peek3.visible = packs_count >= 3
		if peek_mat != null:
			peek3.set_surface_override_material(0, peek_mat)


func get_prompt_text() -> String:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and career.profile != null:
		var sid: String = _get_active_set_id()
		var set_label: String = _get_set_short_label(sid)
		if career.profile.sandbox_free_mode:
			return "[E / Clic] Abrir Sobre %s (Sandbox Libre)" % set_label
		var set_cnt: int = career.profile.get_packs_for_set(sid)
		var total_cnt: int = career.profile.sealed_packs
		if set_cnt > 0:
			return "[E / Clic] Abrir Sobre %s (%d en caja)" % [set_label, set_cnt]
		if total_cnt > 0:
			return "[E / Clic] Abrir Sobre (%d disponibles en otros sets)" % total_cnt
		return "[E / Clic] Caja vacía — Comprar sobres en Portátil [M]"
	return "[E / Clic] Sentarse a abrir sobres"


func _get_active_set_id() -> String:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null:
		return career.get_selected_pack_set_id()
	return PlayerProfile.DEFAULT_SET_ID


func _get_set_short_label(set_id: String) -> String:
	var card_db: CardDatabaseManager = get_node_or_null("/root/CardDatabase") as CardDatabaseManager
	if card_db != null and card_db.has_method("get_set_display_name"):
		var dname: String = str(card_db.get_set_display_name(set_id))
		var code: String = str(card_db.get_set_code(set_id)) if card_db.has_method("get_set_code") else ""
		if not code.is_empty():
			return "%s [%s]" % [dname, code]
		if not dname.is_empty():
			return dname
	match set_id:
		"set_02_abyss":
			return "Ecos del Abismo [EAB]"
		"set_vintage_1999":
			return "Orígenes 1999 [ORI]"
		_:
			return "Génesis Prismática [GPR]"


func _get_sealed_packs_count(active_set_id: String) -> int:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and career.profile != null:
		if career.profile.sandbox_free_mode:
			return 3
		return career.profile.get_packs_for_set(active_set_id)
	return 3


static func _get_set_theme_mats(set_id: String) -> Dictionary:
	var key: String = set_id if not set_id.is_empty() else "set_01_origins"
	var existing: Variant = _set_mats.get(key, null)
	if existing is Dictionary:
		return existing as Dictionary

	var body_col: Color = Color(0.19, 0.22, 0.49, 1.0)
	var band_col: Color = Color(0.83, 0.64, 0.29, 1.0)
	var peek_col: Color = Color(0.24, 0.22, 0.62, 1.0)
	match key:
		"set_02_abyss":
			body_col = Color(0.08, 0.27, 0.38, 1.0)
			band_col = Color(0.55, 0.36, 0.88, 1.0)
			peek_col = Color(0.12, 0.48, 0.60, 1.0)
		"set_vintage_1999":
			body_col = Color(0.45, 0.13, 0.16, 1.0)
			band_col = Color(0.86, 0.62, 0.22, 1.0)
			peek_col = Color(0.58, 0.22, 0.18, 1.0)

	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.albedo_color = body_col
	body_mat.roughness = 0.40
	body_mat.metallic = 0.12

	var band_mat: StandardMaterial3D = StandardMaterial3D.new()
	band_mat.albedo_color = band_col
	band_mat.roughness = 0.30
	band_mat.metallic = 0.68

	var peek_mat: StandardMaterial3D = StandardMaterial3D.new()
	peek_mat.albedo_color = peek_col
	peek_mat.roughness = 0.26
	peek_mat.metallic = 0.72

	var bundle: Dictionary = {
		"body": body_mat,
		"band": band_mat,
		"peek": peek_mat,
	}
	_set_mats[key] = bundle
	return bundle
