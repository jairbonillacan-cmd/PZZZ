class_name SaveService
extends RefCounted
## Servicio puro de persistencia atómica JSON para el progreso y colección de carrera.

const DEFAULT_SAVE_PATH: String = "user://career_save.json"
const SAVE_VERSION: int = 1
const MAX_SLOTS: int = 3


static func get_slot_path(slot_index: int) -> String:
	if slot_index <= 1:
		return DEFAULT_SAVE_PATH
	if slot_index == 2:
		return "user://career_save_slot2.json"
	return "user://career_save_slot3.json"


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

	var loaded: Dictionary = load_career(path, career_cfg)
	if not bool(loaded.get("ok", false)):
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

	var prof: PlayerProfile = loaded["profile"]
	var inv: InventoryService = loaded["inventory"]
	var slab_cnt: int = 0
	for e: InventoryEntry in inv.get_all_entries():
		if e != null and e.card != null and e.card.is_graded:
			slab_cnt += 1

	var saved_unix: int = 0
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if parsed is Dictionary:
			saved_unix = int((parsed as Dictionary).get("saved_at_unix", 0))

	return {
		"slot": idx,
		"path": path,
		"exists": true,
		"day": prof.current_day,
		"weekday": prof.get_weekday_name(),
		"cash_usd": prof.cash_usd,
		"card_count": inv.get_total_count(),
		"slab_count": slab_cnt,
		"reputation": prof.reputation_points,
		"upgrades_count": prof.purchased_upgrades.size(),
		"sandbox": prof.sandbox_free_mode,
		"saved_at_unix": saved_unix,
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

	var payload: Dictionary = {
		"schema_version": SAVE_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"profile": profile.to_dict(),
		"inventory": inventory.to_dict(),
		"extra_state": extra_state.duplicate(true),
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
	if schema_ver <= 0:
		return empty_res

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
		"schema_version": schema_ver,
	}


static func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return not path.is_empty() and FileAccess.file_exists(path)


static func delete_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	if path.is_empty():
		return false
	var removed_any: bool = false
	if FileAccess.file_exists(path):
		var err: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		removed_any = (err == OK)
	var tmp_path: String = path + ".tmp"
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	return removed_any
