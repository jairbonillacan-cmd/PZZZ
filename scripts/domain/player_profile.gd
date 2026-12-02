class_name PlayerProfile
extends RefCounted
## Perfil puro de progreso del jugador: efectivo, día, insumos, reputación, Set Dex e historial financiero.

const MAX_LEDGER_ENTRIES: int = 80
const DEFAULT_SET_ID: String = "set_01_origins"

var cash_usd: float = 180.0
var current_day: int = 1
var penny_sleeves: int = 25
var toploaders: int = 10
var sealed_packs: int = 5
var packs_by_set: Dictionary = {"set_01_origins": 5}
var selected_pack_set_id: String = "set_01_origins"
var purchased_upgrades: Array[String] = []
var packs_opened_total: int = 0
var cards_graded_total: int = 0
var cards_sold_total: int = 0
var conventions_completed: int = 0
## Contadores del primer día guiado (metas tutorial).
var price_checks_total: int = 0
var cards_listed_total: int = 0
var reputation_points: int = 0
var sandbox_free_mode: bool = false
var discovered_finishes_by_card: Dictionary = {}
var ledger_entries: Array[Dictionary] = []
var claimed_milestones: Array[String] = []
## Portafolio de la app Coleqtr: variantes escaneadas (clave PriceGuideService.variant_key -> {day}).
var price_scans: Dictionary = {}


static func create_default(career_cfg: Dictionary = {}) -> PlayerProfile:
	var profile: PlayerProfile = PlayerProfile.new()
	profile.cash_usd = float(career_cfg.get("starting_cash_usd", 180.0))
	profile.current_day = maxi(1, int(career_cfg.get("starting_day", 1)))

	var raw_supplies: Variant = career_cfg.get("starting_supplies", {})
	if raw_supplies is Dictionary:
		var sup: Dictionary = raw_supplies
		profile.penny_sleeves = maxi(0, int(sup.get("penny_sleeves", 25)))
		profile.toploaders = maxi(0, int(sup.get("toploaders", 10)))
		profile.sealed_packs = maxi(0, int(sup.get("sealed_packs", 5)))
	profile.packs_by_set = {DEFAULT_SET_ID: profile.sealed_packs}
	profile.selected_pack_set_id = DEFAULT_SET_ID
	profile.purchased_upgrades = []
	return profile


func has_upgrade(upgrade_id: String) -> bool:
	return purchased_upgrades.has(upgrade_id)


func grant_upgrade(upgrade_id: String) -> bool:
	var uid: String = upgrade_id.strip_edges()
	if uid.is_empty() or purchased_upgrades.has(uid):
		return false
	purchased_upgrades.append(uid)
	return true


func _sum_packs_by_set() -> int:
	var total: int = 0
	for key_var: Variant in packs_by_set.keys():
		total += maxi(0, int(packs_by_set[key_var]))
	return total


func reconcile_legacy_sealed_packs() -> void:
	# Compatibilidad retroactiva: si un script o test asigna `sealed_packs` directamente,
	# ajustamos `packs_by_set` para mantener ambos siempre consistentes.
	var map_sum: int = _sum_packs_by_set()
	if sealed_packs == map_sum:
		return
	var target_set: String = selected_pack_set_id if not selected_pack_set_id.is_empty() else DEFAULT_SET_ID
	if sealed_packs <= 0:
		sealed_packs = 0
		for key_var: Variant in packs_by_set.keys():
			packs_by_set[str(key_var)] = 0
		return
	var delta: int = sealed_packs - map_sum
	if delta > 0:
		packs_by_set[target_set] = maxi(0, int(packs_by_set.get(target_set, 0))) + delta
	else:
		var to_remove: int = -delta
		var cur_target: int = maxi(0, int(packs_by_set.get(target_set, 0)))
		var sub_t: int = mini(cur_target, to_remove)
		packs_by_set[target_set] = cur_target - sub_t
		to_remove -= sub_t
		if to_remove > 0:
			for key_var: Variant in packs_by_set.keys():
				if to_remove <= 0:
					break
				var k_str: String = str(key_var)
				var cnt: int = maxi(0, int(packs_by_set[k_str]))
				var take: int = mini(cnt, to_remove)
				packs_by_set[k_str] = cnt - take
				to_remove -= take
	sealed_packs = _sum_packs_by_set()


func get_packs_for_set(set_id: String) -> int:
	reconcile_legacy_sealed_packs()
	var key: String = set_id if not set_id.is_empty() else DEFAULT_SET_ID
	return maxi(0, int(packs_by_set.get(key, 0)))


func add_packs_for_set(set_id: String, amount: int) -> void:
	if amount <= 0:
		return
	reconcile_legacy_sealed_packs()
	var key: String = set_id if not set_id.is_empty() else DEFAULT_SET_ID
	packs_by_set[key] = maxi(0, int(packs_by_set.get(key, 0))) + amount
	if int(packs_by_set.get(selected_pack_set_id, 0)) <= 0:
		selected_pack_set_id = key
	sealed_packs = _sum_packs_by_set()


func consume_pack_for_set(set_id: String) -> bool:
	reconcile_legacy_sealed_packs()
	var key: String = set_id if not set_id.is_empty() else selected_pack_set_id
	if key.is_empty():
		key = DEFAULT_SET_ID
	var count: int = maxi(0, int(packs_by_set.get(key, 0)))
	if count <= 0:
		return false
	packs_by_set[key] = count - 1
	sealed_packs = _sum_packs_by_set()
	if int(packs_by_set.get(selected_pack_set_id, 0)) <= 0:
		for k_var: Variant in packs_by_set.keys():
			if int(packs_by_set[k_var]) > 0:
				selected_pack_set_id = str(k_var)
				break
	return true


func resolve_active_pack_set_id() -> String:
	reconcile_legacy_sealed_packs()
	if not selected_pack_set_id.is_empty() and int(packs_by_set.get(selected_pack_set_id, 0)) > 0:
		return selected_pack_set_id
	for k_var: Variant in packs_by_set.keys():
		if int(packs_by_set[k_var]) > 0:
			selected_pack_set_id = str(k_var)
			return selected_pack_set_id
	return selected_pack_set_id if not selected_pack_set_id.is_empty() else DEFAULT_SET_ID


func is_weekend() -> bool:
	return ((current_day - 1) % 7) >= 5


func get_weekday_name() -> String:
	var names: Array[String] = ["Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado", "Domingo"]
	return names[(current_day - 1) % 7]


func has_claimed_milestone(milestone_id: String) -> bool:
	return claimed_milestones.has(milestone_id)


func record_card_discovered(definition_id: String, finish: String) -> bool:
	var def_key: String = definition_id.strip_edges()
	var fin_key: String = finish.strip_edges()
	if def_key.is_empty():
		return false
	if fin_key.is_empty():
		fin_key = "standard"

	var finishes: Array[String] = []
	if discovered_finishes_by_card.has(def_key):
		var raw_list: Variant = discovered_finishes_by_card[def_key]
		if raw_list is Array:
			var arr: Array = raw_list
			for item: Variant in arr:
				finishes.append(str(item))

	if finishes.has(fin_key):
		return false

	finishes.append(fin_key)
	discovered_finishes_by_card[def_key] = finishes
	return true


func is_card_discovered(definition_id: String, finish: String = "") -> bool:
	if not discovered_finishes_by_card.has(definition_id):
		return false
	var finishes: Array[String] = get_discovered_finishes(definition_id)
	if finish.is_empty():
		return not finishes.is_empty()
	return finishes.has(finish)


func get_discovered_finishes(definition_id: String) -> Array[String]:
	var result: Array[String] = []
	if not discovered_finishes_by_card.has(definition_id):
		return result
	var raw_list: Variant = discovered_finishes_by_card[definition_id]
	if raw_list is Array:
		var arr: Array = raw_list
		for item: Variant in arr:
			result.append(str(item))
	return result


func get_set_dex_progress(set_cards: Array[CardDefinition]) -> Dictionary:
	var total_species: int = set_cards.size()
	var discovered_species: int = 0
	var total_variants: int = 0
	var discovered_variants: int = 0

	for card_def: CardDefinition in set_cards:
		if card_def == null:
			continue
		var discovered_list: Array[String] = get_discovered_finishes(card_def.id)
		if not discovered_list.is_empty():
			discovered_species += 1
		var supported: Array[String] = card_def.supported_finishes
		if supported.is_empty():
			total_variants += 1
			if not discovered_list.is_empty():
				discovered_variants += 1
		else:
			total_variants += supported.size()
			for fin: String in supported:
				if discovered_list.has(fin):
					discovered_variants += 1

	var pct: float = 0.0
	if total_variants > 0:
		pct = snappedf((float(discovered_variants) / float(total_variants)) * 100.0, 0.1)

	return {
		"discovered_species": discovered_species,
		"total_species": total_species,
		"discovered_variants": discovered_variants,
		"total_variants": total_variants,
		"completion_pct": pct,
	}


func has_price_scan(variant_key: String) -> bool:
	return price_scans.has(variant_key)


## Registra la variante en el portafolio de la app. Devuelve true si es la primera vez.
func record_price_scan(variant_key: String) -> bool:
	if variant_key.is_empty():
		return false
	if price_scans.has(variant_key):
		return false
	price_scans[variant_key] = {"day": current_day}
	return true


func add_cash(amount_usd: float, kind: String = "adjustment", note: String = "") -> void:
	var amt: float = snappedf(amount_usd, 0.01)
	cash_usd = snappedf(cash_usd + amt, 0.01)
	_append_ledger(kind, amt, note)


func try_spend_cash(amount_usd: float, kind: String = "expense", note: String = "") -> bool:
	var cost: float = maxf(0.0, snappedf(amount_usd, 0.01))
	if sandbox_free_mode:
		_append_ledger(kind, 0.0, "[Sandbox] %s" % note)
		return true
	if cash_usd + 0.0001 < cost:
		return false
	cash_usd = maxf(0.0, snappedf(cash_usd - cost, 0.01))
	_append_ledger(kind, -cost, note)
	return true


func to_dict() -> Dictionary:
	reconcile_legacy_sealed_packs()
	var dex_copy: Dictionary = {}
	for key_var: Variant in discovered_finishes_by_card.keys():
		var key_str: String = str(key_var)
		var arr_copy: Array[String] = get_discovered_finishes(key_str)
		dex_copy[key_str] = arr_copy

	var ledger_copy: Array[Dictionary] = []
	for item: Dictionary in ledger_entries:
		ledger_copy.append(item.duplicate(true))

	var miles_copy: Array[String] = []
	for mid: String in claimed_milestones:
		miles_copy.append(mid)

	var packs_copy: Dictionary = {}
	for p_key: Variant in packs_by_set.keys():
		packs_copy[str(p_key)] = maxi(0, int(packs_by_set[p_key]))

	var upg_copy: Array[String] = []
	for upg_id: String in purchased_upgrades:
		upg_copy.append(upg_id)

	return {
		"cash_usd": cash_usd,
		"current_day": current_day,
		"penny_sleeves": penny_sleeves,
		"toploaders": toploaders,
		"sealed_packs": sealed_packs,
		"packs_by_set": packs_copy,
		"selected_pack_set_id": selected_pack_set_id,
		"purchased_upgrades": upg_copy,
		"packs_opened_total": packs_opened_total,
		"cards_graded_total": cards_graded_total,
		"cards_sold_total": cards_sold_total,
		"conventions_completed": conventions_completed,
		"price_checks_total": price_checks_total,
		"cards_listed_total": cards_listed_total,
		"reputation_points": reputation_points,
		"sandbox_free_mode": sandbox_free_mode,
		"discovered_finishes_by_card": dex_copy,
		"ledger_entries": ledger_copy,
		"claimed_milestones": miles_copy,
		"price_scans": price_scans.duplicate(true),
	}


static func from_dict(data: Dictionary, career_cfg: Dictionary = {}) -> PlayerProfile:
	var profile: PlayerProfile = create_default(career_cfg)
	profile.cash_usd = snappedf(float(data.get("cash_usd", profile.cash_usd)), 0.01)
	profile.current_day = maxi(1, int(data.get("current_day", profile.current_day)))
	profile.penny_sleeves = maxi(0, int(data.get("penny_sleeves", profile.penny_sleeves)))
	profile.toploaders = maxi(0, int(data.get("toploaders", profile.toploaders)))
	profile.sealed_packs = maxi(0, int(data.get("sealed_packs", profile.sealed_packs)))

	profile.packs_by_set.clear()
	var raw_pbs: Variant = data.get("packs_by_set", null)
	if raw_pbs is Dictionary and not (raw_pbs as Dictionary).is_empty():
		var pbs_d: Dictionary = raw_pbs
		for k_var: Variant in pbs_d.keys():
			profile.packs_by_set[str(k_var)] = maxi(0, int(pbs_d[k_var]))
		profile.sealed_packs = profile._sum_packs_by_set()
	else:
		profile.packs_by_set[DEFAULT_SET_ID] = profile.sealed_packs

	var raw_sel_set: String = str(data.get("selected_pack_set_id", DEFAULT_SET_ID))
	profile.selected_pack_set_id = raw_sel_set if not raw_sel_set.is_empty() else DEFAULT_SET_ID

	profile.purchased_upgrades.clear()
	var raw_upg: Variant = data.get("purchased_upgrades", [])
	if raw_upg is Array:
		var u_arr: Array = raw_upg
		for u_var: Variant in u_arr:
			var uid_s: String = str(u_var).strip_edges()
			if not uid_s.is_empty() and not profile.purchased_upgrades.has(uid_s):
				profile.purchased_upgrades.append(uid_s)

	profile.packs_opened_total = maxi(0, int(data.get("packs_opened_total", 0)))
	profile.cards_graded_total = maxi(0, int(data.get("cards_graded_total", 0)))
	profile.cards_sold_total = maxi(0, int(data.get("cards_sold_total", 0)))
	profile.conventions_completed = maxi(0, int(data.get("conventions_completed", 0)))
	profile.price_checks_total = maxi(0, int(data.get("price_checks_total", 0)))
	profile.cards_listed_total = maxi(0, int(data.get("cards_listed_total", 0)))
	profile.reputation_points = maxi(0, int(data.get("reputation_points", 0)))
	profile.sandbox_free_mode = bool(data.get("sandbox_free_mode", false))

	profile.discovered_finishes_by_card.clear()
	var raw_dex: Variant = data.get("discovered_finishes_by_card", {})
	if raw_dex is Dictionary:
		var dex_dict: Dictionary = raw_dex
		for key_var: Variant in dex_dict.keys():
			var def_id: String = str(key_var)
			var raw_list: Variant = dex_dict[key_var]
			if raw_list is Array:
				var arr: Array = raw_list
				for fin_var: Variant in arr:
					profile.record_card_discovered(def_id, str(fin_var))

	profile.ledger_entries.clear()
	var raw_ledger: Variant = data.get("ledger_entries", [])
	if raw_ledger is Array:
		var l_arr: Array = raw_ledger
		for item_var: Variant in l_arr:
			if item_var is Dictionary:
				var entry_dict: Dictionary = item_var
				profile.ledger_entries.append({
					"day": int(entry_dict.get("day", 1)),
					"kind": str(entry_dict.get("kind", "adjustment")),
					"amount_usd": float(entry_dict.get("amount_usd", 0.0)),
					"note": str(entry_dict.get("note", "")),
				})
	while profile.ledger_entries.size() > MAX_LEDGER_ENTRIES:
		profile.ledger_entries.pop_front()

	profile.claimed_milestones.clear()
	var raw_miles: Variant = data.get("claimed_milestones", [])
	if raw_miles is Array:
		var m_arr: Array = raw_miles
		for m_var: Variant in m_arr:
			var mid_s: String = str(m_var)
			if not mid_s.is_empty() and not profile.claimed_milestones.has(mid_s):
				profile.claimed_milestones.append(mid_s)

	profile.price_scans.clear()
	var raw_scans: Variant = data.get("price_scans", {})
	if raw_scans is Dictionary:
		var scans_d: Dictionary = raw_scans
		for s_key: Variant in scans_d.keys():
			var s_val: Variant = scans_d[s_key]
			var s_day: int = int((s_val as Dictionary).get("day", 1)) if s_val is Dictionary else 1
			profile.price_scans[str(s_key)] = {"day": s_day}

	return profile


func _append_ledger(kind: String, amount_usd: float, note: String) -> void:
	ledger_entries.append({
		"day": current_day,
		"kind": kind,
		"amount_usd": amount_usd,
		"note": note,
	})
	while ledger_entries.size() > MAX_LEDGER_ENTRIES:
		ledger_entries.pop_front()
