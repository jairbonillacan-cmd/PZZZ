class_name EconomyService
extends RefCounted
## Servicio puro de economía mayorista, consumo de fundas/toploaders y desgaste determinista en tránsito.


static func get_shop_catalog(economy_cfg: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var raw_items: Variant = economy_cfg.get("shop_items", [])
	if raw_items is Array:
		var arr: Array = raw_items
		for item_var: Variant in arr:
			if item_var is Dictionary:
				var d: Dictionary = item_var
				result.append(d.duplicate(true))
	return result


static func find_shop_item(item_id: String, economy_cfg: Dictionary) -> Dictionary:
	var catalog: Array[Dictionary] = get_shop_catalog(economy_cfg)
	for item: Dictionary in catalog:
		if str(item.get("id", "")) == item_id:
			return item
	return {}


static func purchase_shop_item(
	profile: PlayerProfile,
	item_id: String,
	economy_cfg: Dictionary
) -> Dictionary:
	if profile == null:
		return {"ok": false, "reason": "Perfil inválido.", "item": {}}
	var item: Dictionary = find_shop_item(item_id, economy_cfg)
	if item.is_empty():
		return {"ok": false, "reason": "Artículo no encontrado en catálogo.", "item": {}}

	var price: float = float(item.get("price_usd", 0.0))
	var item_name: String = str(item.get("name", item_id))
	if not profile.try_spend_cash(price, "shop_purchase", item_name):
		return {
			"ok": false,
			"reason": "Efectivo insuficiente ($%.2f necesarios, tienes $%.2f)." % [price, profile.cash_usd],
			"item": item,
		}

	var kind: String = str(item.get("kind", ""))
	var amount: int = maxi(1, int(item.get("amount", 1)))
	match kind:
		"packs":
			var target_set: String = str(item.get("set_id", PlayerProfile.DEFAULT_SET_ID))
			profile.add_packs_for_set(target_set, amount)
		"sleeves":
			profile.penny_sleeves += amount
		"toploaders":
			profile.toploaders += amount

	return {
		"ok": true,
		"reason": "Comprado: %s (+%d)" % [item_name, amount],
		"item": item,
	}


static func try_apply_protection(
	profile: PlayerProfile,
	card: CardInstance,
	target_protection: String,
	enforce_stock: bool = true
) -> Dictionary:
	if card == null:
		return {"ok": false, "reason": "Carta inválida.", "protection": "raw"}
	if card.is_graded or card.protection == "slabbed":
		return {"ok": false, "reason": "Una carta encapsulada en Slab no cambia de funda.", "protection": card.protection}

	var target: String = target_protection
	if target != "sleeved" and target != "toploader":
		target = "raw"

	var current: String = card.protection
	if current == target:
		return {"ok": true, "reason": "", "protection": current}

	var cur_sleeves: int = 1 if (current == "sleeved" or current == "toploader") else 0
	var cur_tops: int = 1 if current == "toploader" else 0
	var tgt_sleeves: int = 1 if (target == "sleeved" or target == "toploader") else 0
	var tgt_tops: int = 1 if target == "toploader" else 0

	var delta_sleeves: int = tgt_sleeves - cur_sleeves
	var delta_tops: int = tgt_tops - cur_tops

	if enforce_stock and profile != null and not profile.sandbox_free_mode:
		if delta_sleeves > 0 and profile.penny_sleeves < delta_sleeves:
			return {
				"ok": false,
				"reason": "Sin Penny Sleeves en stock. Compra más en la Tienda [M].",
				"protection": current,
			}
		if delta_tops > 0 and profile.toploaders < delta_tops:
			return {
				"ok": false,
				"reason": "Sin Toploaders en stock. Compra más en la Tienda [M].",
				"protection": current,
			}
		profile.penny_sleeves = maxi(0, profile.penny_sleeves - delta_sleeves)
		profile.toploaders = maxi(0, profile.toploaders - delta_tops)

	card.protection = target
	return {"ok": true, "reason": "", "protection": target}


static func apply_transit_wear_if_unprotected(
	condition: CardCondition,
	protection: String,
	transit_seed: int,
	economy_cfg: Dictionary
) -> Dictionary:
	if condition == null:
		return {"damaged": false, "summary": ""}
	if protection == "toploader" or protection == "slabbed":
		return {"damaged": false, "summary": "Protección rígida 100% intacta en tránsito."}

	var raw_tw: Variant = economy_cfg.get("transit_wear", {})
	var tw_map: Dictionary = raw_tw if raw_tw is Dictionary else {}
	var tier_key: String = "sleeved" if protection == "sleeved" else "raw"
	var raw_tier: Variant = tw_map.get(tier_key, {})
	var tier: Dictionary = raw_tier if raw_tier is Dictionary else {}

	var default_risk: float = 0.65 if tier_key == "raw" else 0.20
	var risk: float = float(tier.get("risk_chance", default_risk))
	if risk <= 0.0:
		return {"damaged": false, "summary": ""}

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = absi(transit_seed) ^ 0x5A17D3
	if rng.randf() >= risk:
		return {"damaged": false, "summary": "Llegó sin incidentes pese a viajar sin Toploader."}

	var c_add: float = rng.randf_range(float(tier.get("corner_add_min", 0.020)), float(tier.get("corner_add_max", 0.055)))
	var e_add: float = rng.randf_range(float(tier.get("edge_add_min", 0.025)), float(tier.get("edge_add_max", 0.065)))
	var s_add: float = rng.randf_range(float(tier.get("surface_add_min", 0.015)), float(tier.get("surface_add_max", 0.045)))

	condition.corner_wear = clampf(condition.corner_wear + c_add, 0.0, 1.0)
	condition.edge_wear = clampf(condition.edge_wear + e_add, 0.0, 1.0)
	condition.surface_wear = clampf(condition.surface_wear + s_add, 0.0, 1.0)

	var updated_corners: PackedFloat32Array = condition.corner_wear_per_corner.duplicate()
	while updated_corners.size() < 4:
		updated_corners.append(condition.corner_wear)
	for i: int in range(4):
		var jitter: float = rng.randf_range(0.70, 1.35)
		updated_corners[i] = clampf(updated_corners[i] + c_add * jitter, 0.0, 1.0)
	condition.corner_wear_per_corner = updated_corners

	var scratch_note: String = ""
	var sc_chance: float = float(tier.get("scratch_chance", 0.30 if tier_key == "raw" else 0.0))
	if sc_chance > 0.0 and rng.randf() < sc_chance:
		condition.scratches.append({
			"uv": Vector2(rng.randf_range(0.18, 0.82), rng.randf_range(0.18, 0.82)),
			"angle": rng.randf_range(-PI, PI),
			"length": rng.randf_range(0.09, 0.22),
			"severity": rng.randf_range(0.24, 0.42),
		})
		scratch_note = " + micro-rayón de sobre"

	var prot_name: String = "RAW sin funda" if tier_key == "raw" else "Sleeve sin Toploader"
	return {
		"damaged": true,
		"summary": "Daño en tránsito (%s): esquinas +%.2f, bordes +%.2f%s" % [prot_name, c_add, e_add, scratch_note],
	}
