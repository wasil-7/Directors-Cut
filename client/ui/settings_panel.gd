extends Window
const UI = preload("res://ui/ui_kit.gd")
var baseline: Dictionary = {}
var tabs: TabContainer
var status: Label
var swatch_materials: Array[ShaderMaterial] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var stack := UI.window_content(self, "Settings")
	stack.add_child(UI.label("MAKE IT YOURS", 38, UI.CYAN))
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(tabs)
	status = UI.label("", 20, Color("7b9caa"))
	stack.add_child(status)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 18)
	stack.add_child(actions)
	actions.add_child(UI.button("APPLY & SAVE", apply_and_save, true))
	actions.add_child(UI.button("RESET DEFAULTS", func():
		GameConfig.reset_defaults()
		rebuild()))
	actions.add_child(UI.button("BACK", cancel))
	close_requested.connect(cancel)
	GameConfig.changed.connect(refresh_swatches)
	rebuild()
	hide()

func open() -> void:
	baseline = GameConfig.values.duplicate(true)
	rebuild()
	status.text = ""
	popup_centered_clamped(Vector2i(1520, 920), 0.95)

func section(title: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.name = title
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	tabs.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 22)
	margin.add_child(stack)
	return stack

func row(parent: Node, title: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 24)
	parent.add_child(line)
	line.add_child(UI.label(title, 25))
	return line

func choice(parent: Node, title: String, key: String, labels: Array, values: Array = []) -> OptionButton:
	var line := row(parent, title)
	var control := OptionButton.new()
	control.name = key
	control.custom_minimum_size = Vector2(460, 62)
	for item in labels:
		control.add_item(str(item))
	control.selected = int(GameConfig.values[key]) if values.is_empty() else values.find(GameConfig.values[key])
	control.item_selected.connect(func(index: int): GameConfig.set_value(key, index if values.is_empty() else values[index]))
	line.add_child(control)
	return control

func toggle(parent: Node, title: String, key: String) -> CheckButton:
	var line := row(parent, title)
	var control := CheckButton.new()
	control.name = key
	control.button_pressed = bool(GameConfig.values[key])
	control.custom_minimum_size = Vector2(460, 58)
	control.text = "ON" if control.button_pressed else "OFF"
	control.toggled.connect(func(enabled: bool):
		control.text = "ON" if enabled else "OFF"
		GameConfig.set_value(key, enabled))
	line.add_child(control)
	return control

func volume(parent: Node, title: String, key: String) -> void:
	var line := row(parent, title)
	var slider := HSlider.new()
	slider.name = key
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = float(GameConfig.values[key]) * 100
	slider.custom_minimum_size = Vector2(420, 50)
	line.add_child(slider)
	var percentage := UI.label("%d%%" % int(slider.value), 23, UI.CYAN)
	percentage.custom_minimum_size.x = 80
	percentage.size_flags_horizontal = Control.SIZE_SHRINK_END
	line.add_child(percentage)
	slider.value_changed.connect(func(value: float):
		percentage.text = "%d%%" % int(value)
		GameConfig.set_value(key, value / 100.0))
	slider.drag_ended.connect(func(_changed: bool): SoundManager.play("ui_click"))

func rebuild() -> void:
	swatch_materials.clear()
	var tab_index := tabs.current_tab
	UI.clear(tabs)
	var display := section("DISPLAY")
	choice(display, "Window mode", "window_mode", ["Fullscreen", "Borderless", "Windowed"])
	choice(display, "Resolution", "resolution", ["1920 x 1080", "1600 x 900", "1280 x 720"])
	choice(display, "Max FPS", "fps_cap", ["Unlimited", "144", "120", "60", "30"], [0, 144, 120, 60, 30])
	toggle(display, "Show FPS", "show_fps")
	var audio := section("AUDIO")
	volume(audio, "Master", "master")
	volume(audio, "Music", "music")
	volume(audio, "Sound effects", "sfx")
	var samples := HBoxContainer.new()
	samples.add_theme_constant_override("separation", 20)
	audio.add_child(samples)
	samples.add_child(UI.button("TEST SFX", func(): SoundManager.play("uno")))
	samples.add_child(UI.button("TEST SIGNATURE", func(): SoundManager.play("thanos")))
	var accessibility := section("ACCESSIBILITY")
	choice(accessibility, "Colorblind mode", "colorblind", ["Off", "Protanopia", "Deuteranopia", "Tritanopia"])
	var swatches := HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 18)
	accessibility.add_child(swatches)
	for data in [["RED / R", "ff526e"], ["BLUE / B", "4ca5ff"], ["GREEN / G", "48e5ab"], ["YELLOW / Y", "ffe179"]]:
		var sample := PanelContainer.new()
		sample.custom_minimum_size = Vector2(230, 115)
		var material := ShaderMaterial.new()
		material.shader = preload("res://ui/swatch.gdshader")
		material.set_shader_parameter("mode", int(GameConfig.values.colorblind))
		sample.material = material
		swatch_materials.append(material)
		sample.add_theme_stylebox_override("panel", UI.panel(Color(data[1]), Color(data[1]).darkened(0.65)))
		sample.add_child(UI.label(data[0], 22, Color.WHITE))
		swatches.add_child(sample)
	toggle(accessibility, "CRT scanlines", "crt")
	toggle(accessibility, "Screen shake", "screen_shake")
	tabs.current_tab = clampi(tab_index, 0, 2)

func apply_and_save() -> void:
	GameConfig.apply()
	status.text = "SAVED" if GameConfig.save() == OK else "Could not save settings"
	baseline = GameConfig.values.duplicate(true)

func cancel() -> void:
	if not baseline.is_empty():
		GameConfig.values = baseline.duplicate(true)
		GameConfig.apply()
	SoundManager.play("ui_back")
	hide()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cancel()

func refresh_swatches() -> void:
	for material in swatch_materials:
		material.set_shader_parameter("mode", int(GameConfig.values.colorblind))
