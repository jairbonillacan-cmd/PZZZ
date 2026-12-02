class_name CollectorBookshelf
extends StaticBody3D
## Estantería interactiva del estudio que abre el Álbum de Cartas y la Bóveda de Slabs.


func get_prompt_text() -> String:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and career.inventory != null:
		return "[E / Clic] Abrir Álbum y Bóveda (%d cartas)" % career.inventory.get_total_count()
	return "[E / Clic] Abrir Álbum y Bóveda"
