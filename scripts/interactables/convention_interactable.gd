class_name ConventionInteractable
extends StaticBody3D
## Zona o mostrador interactivo dentro del Foro 3D de Convenciones (mesa propia, stands vecinos, salida y pabellones).

var interact_kind: String = "player_booth"
var booth_index: int = -1
var display_title: String = ""


func get_prompt_text() -> String:
	match interact_kind:
		"player_booth":
			var career: CareerManager = get_node_or_null("/root/CareerData") as CareerManager
			if career != null and bool(career.active_convention.get("active", false)):
				var turn_cur: int = int(career.active_convention.get("current_turn", 0))
				var turn_tot: int = int(career.active_convention.get("total_encounters", 6))
				if turn_cur >= turn_tot:
					return "[E / Clic] Mi Mesa — Ver Balance de Convención"
				return "[E / Clic] Atender Mi Mesa — Visitante esperando (%d/%d)" % [mini(turn_cur + 1, turn_tot), turn_tot]
			return "[E / Clic] Atender Mi Mesa"
		"neighbor_booth":
			var lbl: String = display_title if not display_title.is_empty() else ("Stand Vecino #%d" % (booth_index + 1))
			return "[E / Clic] Examinar Stand: %s" % lbl
		"exit_gate":
			return "[E / Clic] Salida del Foro — Cerrar Mesa y Ver Balance"
		"grading_pavilion":
			return "[E / Clic] Pabellón Oficial PCA • VGS • CGA • LGA"
		"main_stage":
			return "[E / Clic] Tarima Central del Foro"
		"cafe_kiosk":
			return "[E / Clic] Café Expo — Descanso de Coleccionistas"
		"registration_desk":
			return "[E / Clic] Mostrador de Registro — Estado del Card Show"
		"tournament_table":
			return "[E / Clic] Mesas de Torneo Dekimon — Meta del Día"
	return "[E / Clic] %s" % (display_title if not display_title.is_empty() else "Interactuar")
