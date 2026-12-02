class_name ShippingCounter
extends StaticBody3D
## Estación logística de envíos de gradeo por lote y recepción física de cajas de slabs retornadas.


func _ready() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and not events.is_connected("career_state_changed", sync_parcel_visuals):
		events.connect("career_state_changed", sync_parcel_visuals)
	sync_parcel_visuals()


func _exit_tree() -> void:
	var events: Node = get_node_or_null("/root/GameEvents")
	if events != null and events.is_connected("career_state_changed", sync_parcel_visuals):
		events.disconnect("career_state_changed", sync_parcel_visuals)


func sync_parcel_visuals() -> void:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	var ready_cnt: int = career.get_ready_grading_orders_count() if career != null else 0
	var transit_cnt: int = career.get_in_transit_grading_orders_count() if career != null else 0

	var parcel_node: Node3D = get_node_or_null("ReturnParcelBox") as Node3D
	if parcel_node != null:
		parcel_node.visible = ready_cnt > 0
		for i: int in range(3):
			var box_i: Node3D = parcel_node.get_node_or_null("SecuritySlabBox_%d" % i) as Node3D
			if box_i != null:
				box_i.visible = ready_cnt > i
		var ready_lbl: Label3D = parcel_node.get_node_or_null("ParcelReadyLabel") as Label3D
		if ready_lbl != null:
			ready_lbl.visible = ready_cnt > 0
			ready_lbl.text = "SLABS LISTOS ×%d" % ready_cnt
			ready_lbl.position.y = 0.08 + float(mini(ready_cnt, 3)) * 0.068

	var transit_lbl: Label3D = get_node_or_null("OutgoingTransitLabel") as Label3D
	if transit_lbl != null:
		transit_lbl.visible = transit_cnt > 0
		transit_lbl.text = "EN TRÁNSITO (%d)" % transit_cnt


func get_prompt_text() -> String:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null:
		var ready_cnt: int = career.get_ready_grading_orders_count()
		if ready_cnt > 0:
			return "[E / Clic] Mesa de Envíos [N] — ¡%d caja(s) de Slabs listas para abrir!" % ready_cnt
		var transit_cnt: int = career.get_in_transit_grading_orders_count()
		if transit_cnt > 0:
			return "[E / Clic] Mesa de Envíos [N] — Enviar lote (%d en tránsito)" % transit_cnt
	return "[E / Clic] Mesa de Envíos [N] — Enviar lote a gradear"
