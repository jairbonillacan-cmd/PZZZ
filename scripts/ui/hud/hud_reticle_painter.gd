class_name HudReticlePainter
extends RefCounted
## Estado animado y dibujo de la retícula central (punto, anillo de hover y marcas de enfoque).

var hover_blend: float = 0.0
var focus_blend: float = 0.0


## Avanza las mezclas hacia sus objetivos. Devuelve true si cambió lo suficiente para redibujar.
func step(delta: float, target_hover: float, target_focus: float) -> bool:
	var blend_w: float = 1.0 - exp(-16.0 * delta)
	var next_hover: float = lerpf(hover_blend, target_hover, blend_w)
	var next_focus: float = lerpf(focus_blend, target_focus, blend_w)
	if absf(next_hover - target_hover) < 0.002:
		next_hover = target_hover
	if absf(next_focus - target_focus) < 0.002:
		next_focus = target_focus
	var changed: bool = absf(next_hover - hover_blend) > 0.0005 or absf(next_focus - focus_blend) > 0.0005
	hover_blend = next_hover
	focus_blend = next_focus
	return changed


func draw(target: Control) -> void:
	var c: Vector2 = target.size * 0.5
	var dot_r: float = lerpf(2.1, 2.5, hover_blend)
	dot_r = lerpf(dot_r, 1.7, focus_blend * 0.5)

	target.draw_circle(c, dot_r + 1.35, Color(0.04, 0.06, 0.10, 0.58))
	var dot_col: Color = Color(1.0, 0.965, 0.89, 0.92).lerp(HudStyle.COLOR_GOLD, hover_blend)
	target.draw_circle(c, dot_r, dot_col)

	if hover_blend > 0.02:
		var ring_r: float = lerpf(4.8, 7.8, hover_blend)
		var halo_col: Color = Color(0.04, 0.06, 0.10, 0.45 * hover_blend)
		var ring_col: Color = Color(0.992, 0.878, 0.278, 0.92 * hover_blend)
		target.draw_arc(c, ring_r, 0.0, TAU, 28, halo_col, 3.0, true)
		target.draw_arc(c, ring_r, 0.0, TAU, 28, ring_col, 1.6, true)

	if focus_blend > 0.02:
		var inner_d: float = lerpf(12.5, 8.8, focus_blend)
		var outer_d: float = inner_d + 4.2
		var tick_col: Color = Color(1.0, 0.965, 0.89, 0.74 * focus_blend).lerp(HudStyle.COLOR_GOLD, hover_blend * 0.65)
		var tick_halo: Color = Color(0.04, 0.06, 0.10, 0.44 * focus_blend)
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			target.draw_line(c + d * inner_d, c + d * outer_d, tick_halo, 2.6, true)
			target.draw_line(c + d * inner_d, c + d * outer_d, tick_col, 1.3, true)
