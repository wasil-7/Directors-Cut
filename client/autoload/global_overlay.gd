extends CanvasLayer
var fps_counter: Label
var color_filter: ColorRect
var clock := 0.0

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	color_filter = ColorRect.new()
	color_filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color_filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = preload("res://colorblind.gdshader")
	color_filter.material = material
	add_child(color_filter)
	fps_counter = Label.new()
	fps_counter.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	fps_counter.offset_left = -170
	fps_counter.offset_right = -18
	fps_counter.offset_top = 14
	fps_counter.offset_bottom = 45
	fps_counter.add_theme_color_override("font_color", Color("9de7e7"))
	fps_counter.add_theme_font_size_override("font_size", 20)
	fps_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fps_counter)
	GameConfig.changed.connect(refresh)
	refresh()

func refresh() -> void:
	fps_counter.visible = bool(GameConfig.values.show_fps)
	color_filter.visible = int(GameConfig.values.colorblind) != 0 or bool(GameConfig.values.crt)
	color_filter.material.set_shader_parameter("crt_enabled", bool(GameConfig.values.crt))
	color_filter.material.set_shader_parameter("mode", int(GameConfig.values.colorblind))

func _process(delta: float) -> void:
	clock += delta
	if clock > 0.25:
		clock = 0.0
		fps_counter.text = "%d FPS" % Engine.get_frames_per_second()
