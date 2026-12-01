class_name CenteringGuideOverlay
extends Control
## Plantilla translúcida de tasación en pantalla para evaluar simetría de márgenes a ojo.


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var cx: float = size.x * 0.5
	var cy: float = size.y * 0.5

	# Tamaño proporcional al área de la carta en vista normal (DIST_DEFAULT = 0.24m, FOV 62°)
	var outer_h: float = size.y * 0.388
	var outer_w: float = outer_h * (CardMeshBuilder.CARD_WIDTH / CardMeshBuilder.CARD_HEIGHT)
	var outer_rect: Rect2 = Rect2(cx - outer_w * 0.5, cy - outer_h * 0.5, outer_w, outer_h)

	# Borde ideal 50/50 (24px sobre 512x714)
	var border_x: float = outer_w * (24.0 / 512.0)
	var border_y: float = outer_h * (24.0 / 714.0)
	var ideal_inner: Rect2 = Rect2(
		outer_rect.position.x + border_x,
		outer_rect.position.y + border_y,
		outer_rect.size.x - border_x * 2.0,
		outer_rect.size.y - border_y * 2.0
	)

	# Límite de tolerancia máxima PSA 10 (55/45)
	var tol_x: float = outer_w * (21.6 / 512.0)
	var tol_y: float = outer_h * (21.6 / 714.0)
	var tol_rect: Rect2 = Rect2(
		outer_rect.position.x + tol_x,
		outer_rect.position.y + tol_y,
		outer_rect.size.x - tol_x * 2.0,
		outer_rect.size.y - tol_y * 2.0
	)

	var col_outer: Color = Color(0.22, 0.85, 1.0, 0.65)
	var col_ideal: Color = Color(0.98, 0.84, 0.32, 0.72)
	var col_tol: Color = Color(1.0, 0.42, 0.42, 0.50)

	draw_rect(outer_rect, col_outer, false, 2.0)
	draw_rect(ideal_inner, col_ideal, false, 1.6)
	draw_rect(tol_rect, col_tol, false, 1.2)

	# Ejes centrales de alineación
	draw_line(Vector2(cx, outer_rect.position.y - 16.0), Vector2(cx, outer_rect.position.y + 18.0), col_outer, 1.5)
	draw_line(Vector2(cx, outer_rect.end.y - 18.0), Vector2(cx, outer_rect.end.y + 16.0), col_outer, 1.5)
	draw_line(Vector2(outer_rect.position.x - 16.0, cy), Vector2(outer_rect.position.x + 18.0, cy), col_outer, 1.5)
	draw_line(Vector2(outer_rect.end.x - 18.0, cy), Vector2(outer_rect.end.x + 16.0, cy), col_outer, 1.5)

	var caption: String = "GUÍA DE CENTRADO  |  Dorado: 50/50  |  Rojo: Límite 55/45"
	var ty: float = outer_rect.position.y - 24.0 + font.get_ascent(13)
	draw_string(font, Vector2(cx - 210.0, ty), caption, HORIZONTAL_ALIGNMENT_CENTER, 420.0, 13, Color(1.0, 0.96, 0.82, 0.88))
