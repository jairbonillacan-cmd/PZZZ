class_name CollectorBookshelf
extends StaticBody3D
## Estantería interactiva del estudio que abre el Álbum de Cartas y la Bóveda de Slabs.


func get_prompt_text() -> String:
	var career: Node = get_node_or_null("/root/CareerData")
	if career != null:
		var inv_var: Variant = career.get("inventory")
		if inv_var is InventoryService:
			var inv: InventoryService = inv_var
			return "[E / Clic] Abrir Álbum y Bóveda (%d cartas)" % inv.get_total_count()
	return "[E / Clic] Abrir Álbum y Bóveda"
