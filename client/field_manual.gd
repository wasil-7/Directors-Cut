extends Window

var guide: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/guide.json"))
var revealed := false
var content: VBoxContainer
var tabs: HBoxContainer
var current_tab := "QUICK START"

func _ready() -> void:
	title = "Director's Cut / Field Manual"
	size = Vector2i(1580, 900)
	min_size = Vector2i(1000, 650)
	close_requested.connect(hide)
	var backdrop := ColorRect.new()
	backdrop.color = Color("121820")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var base := MarginContainer.new()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		base.add_theme_constant_override("margin_" + side, 24)
	add_child(base)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 18)
	base.add_child(stack)
	tabs = HBoxContainer.new()
	stack.add_child(tabs)
	for tab_name in ["QUICK START", "HEROES", "ENEMIES", "CAMPAIGN", "CREDITS"]:
		var button := Button.new()
		button.text = tab_name
		button.pressed.connect(show_tab.bind(tab_name))
		tabs.add_child(button)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	scroll.add_child(content)
	show_tab("QUICK START")
	hide()

func open(final_revealed: bool = false) -> void:
	revealed = final_revealed
	show_tab(current_tab)
	popup_centered_clamped(Vector2i(1580, 900), 0.95)

func paragraph(text: String, parent: Node = null) -> void:
	if parent == null:
		parent = content
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 24)
	parent.add_child(label)

func show_tab(tab_name: String) -> void:
	current_tab = tab_name
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	for button in tabs.get_children():
		button.modulate = Color("00e5ff") if button.text == tab_name else Color.WHITE
	if tab_name == "QUICK START":
		for i in range(guide.quick_start.size()):
			paragraph("%d. %s" % [i + 1, guide.quick_start[i]])
		for card in guide.cards:
			paragraph("%s â€” %s" % [card.name, card.text])
	elif tab_name in ["HEROES", "ENEMIES"]:
		paragraph("Every hero has one free power per match. Press HERO POWER on your turn." if tab_name == "HEROES" else "Enemy powers are limited. Phase 1: once per match. Later phases: twice, ten turns apart.")
		for entry in guide.heroes if tab_name == "HEROES" else guide.enemies:
			var locked: bool = entry.get("secret", false) and not revealed
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 24)
			content.add_child(row)
			var portrait := preload("res://portrait.gd").new()
			portrait.custom_minimum_size = Vector2(140, 185)
			portrait.character_id = "hidden" if locked else str(entry.id)
			row.add_child(portrait)
			var words := VBoxContainer.new()
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(words)
			paragraph("??? / THE HIDDEN DIRECTOR" if locked else str(entry.name).to_upper(), words)
			paragraph("Identity and power unlock when you reach the final encounter." if locked else str(entry.power) + ": " + str(entry.effect), words)
			if entry.has("tip"):
				paragraph("TIP: " + str(entry.tip), words)
	elif tab_name == "CAMPAIGN":
		for text in guide.campaign:
			paragraph(text)
	else:
		paragraph("Character images were downloaded for this personal fan project. Source links and image attribution are included in ASSET_CREDITS.md and assets/portrait_sources.json. Character names and likenesses belong to their respective owners.")
		paragraph("Game interface, shaders, card visuals and sound effects are procedural Godot assets. Dialogue runs locally through the included Ollama runtime and Qwen model.")

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		hide()
