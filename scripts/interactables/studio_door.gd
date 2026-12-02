class_name StudioDoor
extends StaticBody3D
## Puerta del estudio: permite cerrar la jornada (avanzar día) o salir al Card Show / Convención.


func get_prompt_text() -> String:
	var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
	if career != null and career.profile != null:
		var day_num: int = career.profile.current_day
		var day_name: String = career.profile.get_weekday_name()
		if career.profile.is_weekend():
			return "[E / Clic] Puerta — Día %d (%s): ¡Convención Card Show disponible!" % [day_num, day_name]
		return "[E / Clic] Puerta — Día %d (%s): Convención o cerrar jornada" % [day_num, day_name]
	return "[E / Clic] Puerta del Estudio"
