extends Control
var lives := 3
var broken := -1
var fracture := 0.0
var animation: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(174, 36)
	tooltip_text = "Three hearts per campaign. A defeat spends one; a retry preserves your wins."

func set_lives(value: int) -> void:
	if value < lives:
		broken = value
		fracture = 0.0
		if is_instance_valid(animation):
			animation.kill()
		animation = create_tween()
		animation.tween_method(func(v: float): fracture = v; queue_redraw(), 0.0, 1.0, 0.65)
	lives = value
	queue_redraw()

func _draw() -> void:
	var outline := PackedVector2Array([Vector2(0, 10), Vector2(3, 3), Vector2(10, 0), Vector2(17, 6), Vector2(24, 0), Vector2(31, 3), Vector2(34, 10), Vector2(31, 19), Vector2(17, 33), Vector2(3, 19)])
	for index in range(3):
		var points := PackedVector2Array()
		var drift := Vector2(0, fracture * 14) if index == broken and fracture < 1 else Vector2.ZERO
		for point in outline:
			points.append(point + Vector2(index * 52, 0) + drift)
		var tint := Color("ff526e") if index < lives else Color("40313d")
		draw_colored_polygon(points, tint)
		points.append(points[0])
		draw_polyline(points, Color("ff8295") if index < lives else Color("705064"), 2, true)
		if index == broken and fracture < 1:
			var crack := PackedVector2Array([Vector2(18, 2), Vector2(13, 12), Vector2(22, 17), Vector2(17, 32)])
			for i in range(crack.size()):
				crack[i] += Vector2(index * 52, fracture * 14)
			draw_polyline(crack, Color("121214"), 4, true)
