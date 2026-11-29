extends Control

@export var accent := Color("00e5ff")
@export var heroic := false
var character_id := "system_protocol"
var picture: TextureRect
var portrait_root := "res://assets/portraits"
var loaded_character := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	picture = TextureRect.new()
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	set_character(character_id)

func set_character(id: String) -> void:
	character_id = id
	if not is_instance_valid(picture):
		return
	if loaded_character == id:
		return
	loaded_character = id
	var path := portrait_root.trim_suffix("/") + "/" + id + ".png"
	picture.texture = null
	if FileAccess.file_exists(path):
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			picture.texture = ImageTexture.create_from_image(image)
	elif ResourceLoader.exists(path):
		picture.texture = load(path)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if id == "voldemort" else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.visible = picture.texture != null
	queue_redraw()

func _draw() -> void:
	if is_instance_valid(picture) and picture.texture != null:
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.38
	draw_circle(center, radius, Color(accent, 0.04))
	draw_arc(center, radius, 0, TAU, 64, Color(accent, 0.25), 2.0, true)
	var points := PackedVector2Array([Vector2(-0.6, 0.8), Vector2(-0.3, -0.55), Vector2(0, -0.85), Vector2(0.3, -0.55), Vector2(0.6, 0.8)])
	for i in range(points.size()):
		points[i] = center + points[i] * radius
	draw_colored_polygon(points, Color("202830"))
	draw_polyline(points, accent, 3.0, true)
	var eye_y := center.y - radius * 0.16
	draw_line(Vector2(center.x - radius * 0.25, eye_y), Vector2(center.x - radius * 0.05, eye_y + radius * 0.06), accent, 4.0, true)
	draw_line(Vector2(center.x + radius * 0.05, eye_y + radius * 0.06), Vector2(center.x + radius * 0.25, eye_y), accent, 4.0, true)
