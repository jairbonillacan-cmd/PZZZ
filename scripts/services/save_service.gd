class_name SaveService
extends RefCounted
## Servicio puro de persistencia atómica JSON para el progreso y colección de carrera.

const DEFAULT_SAVE_PATH: String = "user://career_save.json"
const META_SAVE_PATH: String = "user://career_meta.json"
## v1: formato original. v2: el perfil guarda el portafolio de Coleqtr (price_scans).
const SAVE_VERSION: int = 2
const MAX_SLOTS: int = 3

## Carpeta alternativa para las ranuras (solo la suite headless). Vacía = carpeta real del jugador.
static var _slots_dir_override: String = ""
## Activo en la suite de pruebas y en las sesiones aisladas de las herramientas: save_career() y
## delete_save() rechazan cualquier escritura o borrado sobre las partidas reales del jugador (RULES.md 4.3).
static var protect_player_saves: bool = false
## Las pruebas de la propia protección silencian el aviso para no ensuciar la salida.
static var report_rejections: bool = true


## Redirige las tres ranuras a una carpeta de prueba. La suite headless la activa antes de cualquier caso.
static func set_slots_dir_override(dir_path: String) -> void:
	_slots_dir_override = dir_path


## Nombre de archivo de cada ranura (Ranura 1 == DEFAULT_SAVE_PATH por retrocompatibilidad).
static func slot_file_name(slot_index: int) -> String:
	if slot_index == 2:
		return "career_save_slot2.json"
	if slot_index >= 3:
		return "career_save_slot3.json"
	return "career_save.json"


## ¿Es una partida real del jugador (con sus .tmp y .vN.bak)? Con protect_player_saves activo no se escribe ni se borra.
static func is_player_save_path(path: String) -> bool:
	for real_path: String in [DEFAULT_SAVE_PATH, "user://career_save_slot2.json", "user://career_save_slot3.json", META_SAVE_PATH]:
		if path == real_path or path.begins_with(real_path + "."):
			return true
	return false


static func _reject_player_path(action: String, path: String) -> void:
	if report_rejections:
		push_error("SaveService: %s rechazada sobre una partida del jugador (%s). Usa una ruta de prueba o CareerData.isolate_from_player_saves()." % [action, path])


static func save_active_slot(slot_index: int, meta_path: String = META_SAVE_PATH) -> bool:
	if meta_path.is_empty():
		return false
	var clamped: int = clampi(slot_index, 1, MAX_SLOTS)
	var file: FileAccess = FileAccess.open(meta_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"active_slot": clamped}, "\t"))
	file.flush()
	file.close()
	return true


static func load_active_slot(meta_path: String = META_SAVE_PATH) -> int:
	if meta_path.is_empty() or not FileAccess.file_exists(meta_path):
		return 1
	var file: FileAccess = FileAccess.open(meta_path, FileAccess.READ)
	if file == null:
		return 1
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		return clampi(int((parsed as Dictionary).get("active_slot", 1)), 1, MAX_SLOTS)
	return 1


static func get_slot_path(slot_index: int) -> String:
	if _slots_dir_override.is_empty():
		return DEFAULT_SAVE_PATH if slot_index <= 1 else "user://" + slot_file_name(slot_index)
	return _slots_dir_override.path_join(slot_file_name(slot_index))


static func get_slot_summary(slot_index: int, career_cfg: Dictionary = {}) -> Dictionary:
	var idx: int = clampi(slot_index, 1, MAX_SLOTS)
	var path: String = get_slot_path(idx)
	if not has_save(path):
		return {
			"slot": idx,
			"path": path,
			"exists": false,
			"day": 0,
			"weekday": "",
			"cash_usd": 0.0,
			"card_count": 0,
			"slab_count": 0,
			"reputation": 0,
			"upgrades_count": 0,
			"sandbox": false,
			"saved_at_unix": 0,
		}

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _empty_slot_summary(idx, path)
	var text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return _empty_slot_summary(idx, path)
	var root_dict: Dictionary = parsed
	if int(root_dict.get("schema_version", 0)) <= 0:
		return _empty_slot_summary(idx, path)

	var raw_prof: Variant = root_dict.get("profile", {})
	var prof_dict: Dictionary = raw_prof if raw_prof is Dictionary else {}
	var cur_day: int = maxi(1, int(prof_dict.get("current_day", int(career_cfg.get("starting_day", 1)))))
	var weekdays: Array[String] = ["Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado", "Domingo"]
	var weekday_str: String = weekdays[(cur_day - 1) % 7]

	var upg_cnt: int = 0
	var raw_upg: Variant = prof_dict.get("purchased_upgrades", [])
	if raw_upg is Array:
		upg_cnt = (raw_upg as Array).size()

	var card_cnt: int = 0
	var slab_cnt: int = 0
	var raw_inv: Variant = root_dict.get("inventory", {})
	if raw_inv is Dictionary:
		var raw_entries: Variant = (raw_inv as Dictionary).get("entries", [])
		if raw_entries is Array:
			for e_var: Variant in (raw_entries as Array):
				if not (e_var is Dictionary):
					continue
				var raw_card: Variant = (e_var as Dictionary).get("card", null)
				if raw_card is Dictionary:
					card_cnt += 1
					if bool((raw_card as Dictionary).get("is_graded", false)):
						slab_cnt += 1

	return {
		"slot": idx,
		"path": path,
		"exists": true,
		"day": cur_day,
		"weekday": weekday_str,
		"cash_usd": snappedf(float(prof_dict.get("cash_usd", float(career_cfg.get("starting_cash_usd", 180.0)))), 0.01),
		"card_count": card_cnt,
		"slab_count": slab_cnt,
		"reputation": maxi(0, int(prof_dict.get("reputation_points", 0))),
		"upgrades_count": upg_cnt,
		"sandbox": bool(prof_dict.get("sandbox_free_mode", false)),
		"saved_at_unix": int(root_dict.get("saved_at_unix", 0)),
	}


static func _empty_slot_summary(idx: int, path: String) -> Dictionary:
	return {
		"slot": idx,
		"path": path,
		"exists": false,
		"day": 0,
		"weekday": "",
		"cash_usd": 0.0,
		"card_count": 0,
		"slab_count": 0,
		"reputation": 0,
		"upgrades_count": 0,
		"sandbox": false,
		"saved_at_unix": 0,
	}


static func list_slot_summaries(career_cfg: Dictionary = {}) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for s: int in range(1, MAX_SLOTS + 1):
		result.append(get_slot_summary(s, career_cfg))
	return result


static func save_career(
	profile: PlayerProfile,
	inventory: InventoryService,
	path: String = DEFAULT_SAVE_PATH,
	extra_state: Dictionary = {}
) -> bool:
	if profile == null or inventory == null or path.is_empty():
		return false
	if protect_player_saves and is_player_save_path(path):
		_reject_player_path("escritura", path)
		return false

	var payload: Dictionary = {
		"schema_version": SAVE_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"profile": profile.to_dict(),
		"inventory": inventory.to_dict(),
		"extra_state": extra_state,
	}
	var json_text: String = JSON.stringify(payload, "\t")
	var tmp_path: String = path + ".tmp"

	var tmp_file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp_file != null:
		tmp_file.store_string(json_text)
		tmp_file.flush()
		tmp_file.close()
		var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
		var abs_dst: String = ProjectSettings.globalize_path(path)
		var err: Error = DirAccess.rename_absolute(abs_tmp, abs_dst)
		if err == OK:
			return true
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)

	var direct_file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if direct_file == null:
		return false
	direct_file.store_string(json_text)
	direct_file.flush()
	direct_file.close()
	return true


static func load_career(path: String = DEFAULT_SAVE_PATH, career_cfg: Dictionary = {}) -> Dictionary:
	var empty_res: Dictionary = {
		"ok": false,
		"profile": PlayerProfile.create_default(career_cfg),
		"inventory": InventoryService.new(),
		"extra_state": {},
		"schema_version": 0,
	}
	if path.is_empty() or not FileAccess.file_exists(path):
		return empty_res

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return empty_res
	var text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return empty_res
	var root_dict: Dictionary = parsed

	var schema_ver: int = int(root_dict.get("schema_version", 0))
	if schema_ver <= 0 or schema_ver > SAVE_VERSION:
		return empty_res
	if schema_ver < SAVE_VERSION:
		_backup_before_migration(path, schema_ver)
		root_dict = migrate(root_dict)

	var raw_profile: Variant = root_dict.get("profile", {})
	var profile_dict: Dictionary = raw_profile if raw_profile is Dictionary else {}
	var loaded_profile: PlayerProfile = PlayerProfile.from_dict(profile_dict, career_cfg)

	var loaded_inventory: InventoryService = InventoryService.new()
	var raw_inv: Variant = root_dict.get("inventory", {})
	if raw_inv is Dictionary:
		var inv_dict: Dictionary = raw_inv
		loaded_inventory.load_from_dict(inv_dict)

	var raw_extra: Variant = root_dict.get("extra_state", {})
	var extra_dict: Dictionary = (raw_extra as Dictionary).duplicate(true) if raw_extra is Dictionary else {}

	return {
		"ok": true,
		"profile": loaded_profile,
		"inventory": loaded_inventory,
		"extra_state": extra_dict,
		"schema_version": int(root_dict.get("schema_version", SAVE_VERSION)),
		"migrated_from": schema_ver if schema_ver < SAVE_VERSION else 0,
	}


## Aplica en orden las migraciones necesarias para llevar un guardado antiguo a SAVE_VERSION.
## Es pura (no toca disco) para poder probarla con diccionarios.
static func migrate(root_dict: Dictionary) -> Dictionary:
	var data: Dictionary = root_dict.duplicate(true)
	var ver: int = int(data.get("schema_version", 1))
	if ver < 2:
		data = _migrate_v1_to_v2(data)
		ver = 2
	data["schema_version"] = ver
	return data


## v1 -> v2: antes de Coleqtr el jugador "conocía" el precio de todo. Para no dejar su colección en
## "Sin escanear" al actualizar, cada variante que ya posee entra a su portafolio de la app.
static func _migrate_v1_to_v2(data: Dictionary) -> Dictionary:
	var raw_prof: Variant = data.get("profile", {})
	var prof: Dictionary = raw_prof if raw_prof is Dictionary else {}
	if prof.get("price_scans", null) is Dictionary:
		return data
	var day: int = maxi(1, int(prof.get("current_day", 1)))
	var scans: Dictionary = {}
	var raw_inv: Variant = data.get("inventory", {})
	if raw_inv is Dictionary:
		var raw_entries: Variant = (raw_inv as Dictionary).get("entries", [])
		if raw_entries is Array:
			for e_var: Variant in (raw_entries as Array):
				if not (e_var is Dictionary):
					continue
				var raw_card: Variant = (e_var as Dictionary).get("card", null)
				if raw_card is Dictionary:
					var key: String = PriceGuideService.variant_key(CardInstance.from_dict(raw_card as Dictionary))
					if not key.is_empty():
						scans[key] = {"day": day}
	prof["price_scans"] = scans
	data["profile"] = prof
	return data


## Copia de seguridad del archivo original la primera vez que se migra (career_save.json.v1.bak).
static func _backup_before_migration(path: String, from_version: int) -> void:
	var bak: String = "%s.v%d.bak" % [path, from_version]
	if FileAccess.file_exists(bak):
		return
	DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(bak))


static func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return not path.is_empty() and FileAccess.file_exists(path)


static func delete_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	if path.is_empty():
		return false
	if protect_player_saves and is_player_save_path(path):
		_reject_player_path("borrado", path)
		return false
	var removed_any: bool = false
	if FileAccess.file_exists(path):
		var err: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		removed_any = (err == OK)
	var tmp_path: String = path + ".tmp"
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	for v: int in range(1, SAVE_VERSION):
		var bak: String = "%s.v%d.bak" % [path, v]
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(bak))
	return removed_any
