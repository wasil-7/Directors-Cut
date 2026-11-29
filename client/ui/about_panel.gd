extends Window
const UI = preload("res://ui/ui_kit.gd")
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var stack := UI.window_content(self, "About / Help")
	stack.add_child(UI.label("FROM ASSIGNMENT TO ARENA", 38, UI.CYAN))
	var history := HBoxContainer.new()
	history.add_theme_constant_override("separation", 20)
	stack.add_child(history)
	for step in [["01 / THE ASSIGNMENT", "Three-player UNO. Python, Tkinter and adversarial search."], ["02 / THE BRIDGE", "FastAPI and Pydantic separated rules from the screen."], ["03 / DIRECTOR'S CUT", "Godot, villain invasions, hero powers and local dialogue."]]:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(445, 210)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UI.panel())
		history.add_child(card)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 20)
		card.add_child(words)
		words.add_child(UI.label(step[0], 27, UI.CYAN))
		words.add_child(UI.label(step[1], 23))
	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 12)
	stack.add_child(pills)
	for name in ["GODOT 4", "GDSCRIPT", "PYTHON", "FASTAPI", "PYDANTIC", "OLLAMA", "GIT"]:
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", UI.panel(Color("335b66")))
		var badge := UI.label(name, 18)
		badge.autowrap_mode = TextServer.AUTOWRAP_OFF
		pill.add_child(badge)
		pills.add_child(pill)
	stack.add_child(UI.label("QUICK CONTROLS", 28, UI.CYAN))
	stack.add_child(UI.label("Click cards / Draw to pass / Hero Power once per match\nESC: Pause / F1: Rules / Settings: sound, display and color assist", 24))
	stack.add_child(UI.label("CONNECTION HELP", 28, UI.CYAN))
	stack.add_child(UI.label("Portable build: open DirectorsCut.exe after extracting everything.\nDevelopment: start the Python engine before entering a match.\nDialogue is flavor; highlighted cards and the codex decide legal moves.", 23))
	stack.add_spacer(false)
	stack.add_child(UI.button("BACK", hide))
	hide()

func open() -> void:
	popup_centered_clamped(Vector2i(1580, 950), 0.95)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		hide()
