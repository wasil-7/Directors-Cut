extends Control
var clock := 0.0
const COLORS := [Color("00e5ff"), Color("ff5674"), Color("ffe179"), Color("48e5ab")]

func _process(delta: float) -> void:
	clock += delta
	queue_redraw()

func _draw() -> void:
	for i in range(10):
		var x := fmod(130 + i * 219 + clock * (5 + i % 3), 2100) - 90
		var y := 180 + (i % 4) * 245 + sin(clock * 0.25 + i) * 40
		draw_set_transform(Vector2(x, y), sin(clock * 0.12 + i) * 0.3 + i * 0.3)
		draw_style_box(card_box(COLORS[i % 4]), Rect2(-65, -90, 130, 180))
		draw_arc(Vector2.ZERO, 32, 0, TAU, 28, Color(COLORS[i % 4], 0.15), 2)
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(96, 190), Vector2(800, 190), Color("00e5ff"), 2)
	draw_line(Vector2(96, 910), Vector2(800, 910), Color("293e48"), 1)

func card_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color, 0.025)
	box.border_color = Color(color, 0.12)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	return box
