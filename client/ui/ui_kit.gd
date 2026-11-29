extends RefCounted
const CYAN := Color("00e5ff")
const INK := Color("121214")

static func theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 24
	result.set_color("font_color", "Label", Color("d7e7ee"))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var box := panel(CYAN if state in ["hover", "focus"] else Color("34424d"), Color("1a2731") if state == "hover" else Color("151c23"))
		box.content_margin_left = 24
		box.content_margin_right = 24
		box.content_margin_top = 16
		box.content_margin_bottom = 16
		result.set_stylebox(state, "Button", box)
		result.set_stylebox(state, "OptionButton", box)
	result.set_color("font_disabled_color", "Button", Color("56616b"))
	return result

static func panel(accent: Color = Color("34424d"), fill: Color = Color("151c23")) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = accent
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.content_margin_left = 24
	box.content_margin_right = 24
	box.content_margin_top = 20
	box.content_margin_bottom = 20
	return box

static func label(text: String, font: int = 24, color: Color = Color("d7e7ee")) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font)
	node.add_theme_color_override("font_color", color)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

static func button(text: String, action: Callable, primary: bool = false) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(0, 68)
	node.pressed.connect(action)
	if primary:
		node.add_theme_stylebox_override("normal", panel(CYAN, Color("13333d")))
	node.ready.connect(func():
		var audio := node.get_node_or_null("/root/SoundManager")
		if audio:
			audio.hook(node))
	return node

static func window_content(window: Window, title: String, dimensions: Vector2i = Vector2i(1520, 920)) -> VBoxContainer:
	window.title = title
	window.size = dimensions
	window.min_size = Vector2i(900, 600)
	window.transient = true
	window.exclusive = true
	window.close_requested.connect(window.hide)
	var background := ColorRect.new()
	background.color = INK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	margin.theme = theme()
	window.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 20)
	margin.add_child(stack)
	return stack

static func scroll_stack(parent: Node) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 18)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(stack)
	return stack

static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
