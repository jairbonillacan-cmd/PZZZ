class_name DeskLaptop
extends StaticBody3D
## Portátil interactivo sobre el escritorio para abrir Tienda Mayorista, Mercado Online y Caza de Cartas Raw.


func get_prompt_text() -> String:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null:
		var offers_cnt: int = career.buyer_offers.size()
		if offers_cnt > 0:
			return "[E / Clic] Portátil [M] — Tienda y Mercado (%d ofertas)" % offers_cnt
	return "[E / Clic] Portátil [M] — Tienda Mayorista y Mercado"
