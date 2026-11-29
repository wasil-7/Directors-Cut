extends Control

var accent := Color("00e5ff")

func _draw() -> void:
	for x in range(0, int(size.x), 80):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(accent, 0.025))
	for y in range(0, int(size.y), 80):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(accent, 0.025))
	draw_set_transform(Vector2(825, 490), 0, Vector2(1.55, 0.7))
	draw_circle(Vector2.ZERO, 310, Color(accent, 0.035))
	draw_arc(Vector2.ZERO, 310, 0, TAU, 100, Color(accent, 0.28), 2, true)
	draw_arc(Vector2.ZERO, 285, 0, TAU, 100, Color(accent, 0.1), 1, true)
	draw_arc(Vector2.ZERO, 328, -0.8, 0.6, 30, Color(accent, 0.6), 3, true)
	draw_arc(Vector2.ZERO, 328, 2.3, 3.7, 30, Color(accent, 0.6), 3, true)
	draw_set_transform(Vector2.ZERO)
	for corner in [Vector2(36, 240), Vector2(1340, 240), Vector2(36, 1030), Vector2(1340, 1030)]:
		draw_line(corner, corner + Vector2(28, 0), Color(accent, 0.6), 2)
		draw_line(corner, corner + Vector2(0, 18), Color(accent, 0.6), 2)
