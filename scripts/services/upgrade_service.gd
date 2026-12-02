class_name UpgradeService
extends RefCounted
## Servicio puro para el catálogo y compra de mejoras físicas permanentes del estudio.


static func get_catalog(upgrades_cfg: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var raw_list: Variant = upgrades_cfg.get("upgrades", [])
	if raw_list is Array:
		var arr: Array = raw_list
		for item_var: Variant in arr:
			if item_var is Dictionary:
				var d: Dictionary = item_var
				result.append(d.duplicate(true))
	return result


static func find_upgrade(upgrade_id: String, upgrades_cfg: Dictionary) -> Dictionary:
	var catalog: Array[Dictionary] = get_catalog(upgrades_cfg)
	for item: Dictionary in catalog:
		if str(item.get("id", "")) == upgrade_id:
			return item
	return {}


static func purchase_upgrade(
	profile: PlayerProfile,
	upgrade_id: String,
	upgrades_cfg: Dictionary
) -> Dictionary:
	if profile == null:
		return {"ok": false, "upgrade": {}, "reason": "Perfil inválido."}

	var item: Dictionary = find_upgrade(upgrade_id, upgrades_cfg)
	if item.is_empty():
		return {"ok": false, "upgrade": {}, "reason": "Mejora no encontrada en catálogo."}

	if profile.has_upgrade(upgrade_id):
		return {"ok": false, "upgrade": item, "reason": "Ya posees esta mejora en tu estudio."}

	var price: float = float(item.get("price_usd", 0.0))
	var upg_name: String = str(item.get("name", upgrade_id))
	if not profile.try_spend_cash(price, "studio_upgrade", "Mejora Estudio: %s" % upg_name):
		return {
			"ok": false,
			"upgrade": item,
			"reason": "Efectivo insuficiente ($%.2f requeridos, tienes $%.2f)." % [price, profile.cash_usd],
		}

	profile.grant_upgrade(upgrade_id)
	return {
		"ok": true,
		"upgrade": item,
		"reason": "¡Instalado en tu estudio: %s!" % upg_name,
	}
