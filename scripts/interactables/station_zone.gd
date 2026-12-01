class_name StationZone
extends StaticBody3D
## Zona interactiva del escritorio que permite sentarse o enfocar una sub-vista de cámara.

@export_enum("OVERVIEW", "MAT_CLOSEUP", "TROPHY_SHELF") var target_view: String = "OVERVIEW"
@export var prompt_text: String = "[E / Clic] Sentarse en el escritorio"


func get_prompt_text() -> String:
	return prompt_text
