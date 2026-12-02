class_name PackDispenser
extends StaticBody3D
## Caja dispensadora interactiva de sobres en el escritorio sincronizada con stock real de sobres sellados.


func _ready() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and not events.is_connected("career_state_changed", sync_stock_visuals):
		events.connect("career_state_changed", sync_stock_visuals)
	sync_stock_visuals()


func _exit_tree() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.is_connected("career_state_changed", sync_stock_visuals):
		events.disconnect("career_state_changed", sync_stock_visuals)


func sync_stock_visuals() -> void:
	var packs_count: int = _get_sealed_packs_count()
	var peek1: Node3D = get_node_or_null("PackPeek1") as Node3D
	var peek2: Node3D = get_node_or_null("PackPeek2") as Node3D
	var peek3: Node3D = get_node_or_null("PackPeek3") as Node3D
	if peek1 != null:
		peek1.visible = packs_count >= 1
	if peek2 != null:
		peek2.visible = packs_count >= 2
	if peek3 != null:
		peek3.visible = packs_count >= 3


func get_prompt_text() -> String:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and career.profile != null:
		if career.profile.sandbox_free_mode:
			return "[E / Clic] Abrir Sobre (Sandbox Libre)"
		var cnt: int = career.profile.sealed_packs
		if cnt > 0:
			return "[E / Clic] Abrir Sobre (%d en caja)" % cnt
		return "[E / Clic] Caja vacía — Comprar sobres en Portátil [M]"
	return "[E / Clic] Sentarse a abrir sobres"


func _get_sealed_packs_count() -> int:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and career.profile != null:
		if career.profile.sandbox_free_mode:
			return 3
		return career.profile.sealed_packs
	return 3
