class_name PriceChart
extends Control
## Gráfica de línea de precio (historial de la app): área rellena, línea y punto del precio actual.

var line_color: Color = Color("#12A37A")
var grid_color: Color = Color(0.0, 0.0, 0.0, 0.08)
var _series: PackedFloat32Array = PackedFloat32Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0.0, 120.0)


func set_series(values: Array, color: Color) -> void:
	_series = PackedFloat32Array()
	for v: Variant in values:
		_series.append(float(v))
	line_color = color
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	for i: int in range(4):
		var gy: float = h * float(i) / 3.0
		draw_line(Vector2(0.0, gy), Vector2(w, gy), grid_color, 1.0)
	if _series.size() < 2 or w <= 2.0:
		return

	var lo: float = _series[0]
	var hi: float = _series[0]
	for v: float in _series:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	var span: float = maxf(hi - lo, maxf(hi * 0.04, 0.01))
	var pad_top: float = 8.0
	var pad_bot: float = 6.0
	var usable_h: float = maxf(1.0, h - pad_top - pad_bot)

	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(_series.size()):
		var x: float = w * float(i) / float(_series.size() - 1)
		var y: float = pad_top + usable_h * (1.0 - (_series[i] - lo) / span)
		pts.append(Vector2(x, y))

	var area: PackedVector2Array = pts.duplicate()
	area.append(Vector2(w, h))
	area.append(Vector2(0.0, h))
	draw_colored_polygon(area, Color(line_color, 0.14))
	draw_polyline(pts, line_color, 2.5, true)

	var last: Vector2 = pts[pts.size() - 1]
	draw_circle(last, 6.0, Color(line_color, 0.25))
	draw_circle(last, 3.5, line_color)
