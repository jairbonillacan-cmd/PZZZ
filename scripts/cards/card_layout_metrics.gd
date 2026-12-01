class_name CardLayoutMetrics
extends RefCounted
## Calcula márgenes físicos de centrado frente/reverso y rectángulos internos en espacio de textura.

const TEX_WIDTH: int = 512
const TEX_HEIGHT: int = 714
const TOTAL_BORDER_X: float = 48.0
const TOTAL_BORDER_Y: float = 48.0
const TOTAL_BORDER_X_FULL: float = 34.0
const TOTAL_BORDER_Y_FULL: float = 34.0


static func compute(card_def: CardDefinition, condition: CardCondition) -> Dictionary:
	var layout: String = card_def.art_layout if card_def != null else "standard_frame"
	var cx: float = clampf(condition.centering_x, 0.15, 0.85) if condition != null else 0.50
	var cy: float = clampf(condition.centering_y, 0.15, 0.85) if condition != null else 0.50

	var is_full_art: bool = (layout == "full_art" or layout == "full_art_gold")
	var budget_x: float = TOTAL_BORDER_X_FULL if is_full_art else TOTAL_BORDER_X
	var budget_y: float = TOTAL_BORDER_Y_FULL if is_full_art else TOTAL_BORDER_Y

	var front_left: float = budget_x * cx
	var front_right: float = budget_x * (1.0 - cx)
	var front_top: float = budget_y * cy
	var front_bottom: float = budget_y * (1.0 - cy)

	# Reverso físico independiente (por defecto espejado 1.0 - cx cuando no hay deriva dúplex).
	var back_cx: float = clampf(condition.back_centering_x, 0.10, 0.90) if condition != null else 0.50
	var back_cy: float = clampf(condition.back_centering_y, 0.10, 0.90) if condition != null else 0.50
	var back_left: float = budget_x * back_cx
	var back_right: float = budget_x * (1.0 - back_cx)
	var back_top: float = budget_y * back_cy
	var back_bottom: float = budget_y * (1.0 - back_cy)

	var inner_w: float = float(TEX_WIDTH) - budget_x
	var inner_h: float = float(TEX_HEIGHT) - budget_y

	var front_inner_rect: Rect2 = Rect2(front_left, front_top, inner_w, inner_h)
	var back_inner_rect: Rect2 = Rect2(back_left, back_top, inner_w, inner_h)

	var header_rect: Rect2 = Rect2(front_left + 16.0, front_top + 12.0, inner_w - 32.0, 56.0)
	var art_rect: Rect2 = front_inner_rect if is_full_art else Rect2(front_left + 22.0, front_top + 74.0, inner_w - 44.0, 266.0)
	var body_rect: Rect2 = Rect2(front_left + 18.0, front_top + 368.0, inner_w - 36.0, 198.0)
	var footer_rect: Rect2 = Rect2(front_left + 18.0, front_top + inner_h - 86.0, inner_w - 36.0, 74.0)

	return {
		"tex_width": TEX_WIDTH,
		"tex_height": TEX_HEIGHT,
		"is_full_art": is_full_art,
		"front_left": front_left,
		"front_right": front_right,
		"front_top": front_top,
		"front_bottom": front_bottom,
		"back_left": back_left,
		"back_right": back_right,
		"back_top": back_top,
		"back_bottom": back_bottom,
		"front_inner_rect": front_inner_rect,
		"back_inner_rect": back_inner_rect,
		"header_rect": header_rect,
		"art_rect": art_rect,
		"body_rect": body_rect,
		"footer_rect": footer_rect,
	}
