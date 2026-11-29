extends Control

@export var accent := Color("48e5ab")
@export var heroic := false

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.42
	draw_arc(center, radius, 0, TAU, 64, Color(accent, 0.25), 2.0, true)
	draw_arc(center, radius * 0.8, -0.6, 2.5, 32, Color(accent, 0.5), 3.0, true)
	var points := PackedVector2Array([Vector2(-0.45, 0.65), Vector2(-0.3, -0.55), Vector2(0, -0.85), Vector2(0.3, -0.55), Vector2(0.45, 0.65)])
	for i in range(points.size()):
		points[i] = center + points[i] * radius
	draw_colored_polygon(points, Color("252930"))
	draw_polyline(points, accent, 2.0, true)
	var eye_y := center.y - radius * 0.16
	draw_line(Vector2(center.x - radius * 0.25, eye_y), Vector2(center.x - radius * 0.05, eye_y + radius * 0.06), accent, 4.0, true)
	draw_line(Vector2(center.x + radius * 0.05, eye_y + radius * 0.06), Vector2(center.x + radius * 0.25, eye_y), accent, 4.0, true)
	if heroic:
		draw_circle(center + Vector2(0, radius * 0.44), radius * 0.12, accent)
	else:
		draw_line(center + Vector2(0, radius * 0.12), center + Vector2(0, radius * 0.48), accent, 3.0, true)
