extends CanvasLayer
const UI = preload("res://ui/ui_kit.gd")
var overlay: Control
var settings: Window
var manual: Window

func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.theme = UI.theme()
	add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.05, 0.94)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	var stack := VBoxContainer.new()
	stack.position = Vector2(660, 200)
	stack.size = Vector2(600, 680)
	stack.add_theme_constant_override("separation", 18)
	overlay.add_child(stack)
	stack.add_child(UI.label("PAUSED", 70, UI.CYAN))
	stack.add_child(UI.button("RESUME", resume, true))
	stack.add_child(UI.button("SETTINGS", func(): settings.open()))
	stack.add_child(UI.button("RULES", func(): manual.open(GameSession.final_revealed)))
	stack.add_child(UI.button("MAIN MENU", func():
		resume()
		get_tree().change_scene_to_file("res://main_menu.tscn")))
	stack.add_child(UI.button("QUIT", MusicManager.quit_game))
	settings = preload("res://ui/settings_panel.gd").new()
	manual = preload("res://field_manual.gd").new()
	add_child(settings)
	add_child(manual)
	overlay.hide()

func open() -> void:
	overlay.show()
	get_tree().paused = true
	SoundManager.play("ui_back")

func resume() -> void:
	overlay.hide()
	get_tree().paused = false

func toggle() -> void:
	if overlay.visible:
		resume()
	else:
		open()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and overlay.visible:
		resume()
		get_viewport().set_input_as_handled()
