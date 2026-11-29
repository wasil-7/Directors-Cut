extends Control
const UI = preload("res://ui/ui_kit.gd")
var guide: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/guide.json"))
var page: Control
var title_label: Label
var content: Control
var manual: Window
var settings: Window
var help: Window
var current_page := "home"

func _ready() -> void:
	theme = UI.theme()
	MusicManager.set_battle(false)
	ActionBannerOverlay.clear()
	manual = preload("res://field_manual.gd").new()
	settings = preload("res://ui/settings_panel.gd").new()
	help = preload("res://ui/about_panel.gd").new()
	for window in [manual, settings, help]:
		add_child(window)
	page = Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(page)
	title_label = UI.label("", 80, Color.WHITE)
	title_label.position = Vector2(96, 250)
	title_label.size = Vector2(980, 280)
	page.add_child(title_label)
	content = Control.new()
	content.position = Vector2(1170, 255)
	content.size = Vector2(600, 650)
	page.add_child(content)
	show_home()

func menu_button(text: String, action: Callable, y: float, primary: bool = false) -> Button:
	var button := UI.button(text, action, primary)
	button.position = Vector2(0, y)
	button.size = Vector2(600, 82)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pivot_offset = Vector2(300, 41)
	button.mouse_entered.connect(func(): create_tween().tween_property(button, "scale", Vector2(1.025, 1.025), 0.12))
	button.mouse_exited.connect(func(): create_tween().tween_property(button, "scale", Vector2.ONE, 0.12))
	content.add_child(button)
	return button

func reset_page(name: String, title: String) -> void:
	current_page = name
	if page.has_node("Hook"):
		page.get_node("Hook").visible = name == "home"
	UI.clear(content)
	title_label.text = title

func show_home() -> void:
	reset_page("home", "DIRECTOR'S\nCUT")
	menu_button("PLAY  >", show_play, 0, true)
	menu_button("RULES", func(): manual.open(GameSession.final_revealed), 104)
	menu_button("SETTINGS", func(): settings.open(), 208)
	menu_button("ABOUT / HELP", func(): help.open(), 312)
	menu_button("QUIT GAME", MusicManager.quit_game, 450)
	var hook := UI.label("OUTPLAY THE DIRECTOR", 28, UI.CYAN)
	hook.position = Vector2(96, 720)
	hook.size = Vector2(800, 65)
	hook.name = "Hook"
	if not page.has_node("Hook"):
		page.add_child(hook)
	else:
		hook.free()

func show_play() -> void:
	reset_page("play", "YOUR NEXT\nCUT")
	var resume := menu_button("CONTINUE CAMPAIGN", continue_campaign, 0, true)
	resume.disabled = not GameSession.has_save()
	var detail := UI.label("No saved run" if resume.disabled else "PHASE %d / MATCH %d / %d HEARTS" % [GameSession.campaign.get("current_phase", 1), GameSession.campaign.get("game_number_in_phase", 1), GameSession.current_lives], 22, Color("7894a2"))
	detail.position = Vector2(24, 96)
	detail.size = Vector2(560, 45)
	content.add_child(detail)
	menu_button("NEW CAMPAIGN", show_characters, 190)
	menu_button("CHARACTER SELECTION", show_characters, 294)
	menu_button("BACK", show_home, 450)

func show_characters() -> void:
	reset_page("characters", "CHOOSE\nYOUR HERO")
	UI.clear(content)
	content.position = Vector2(96, 540)
	content.size = Vector2(1720, 450)
	title_label.position = Vector2(96, 235)
	title_label.add_theme_font_size_override("font_size", 64)
	title_label.text = "CHOOSE YOUR HERO"
	for i in range(guide.heroes.size()):
		var hero: Dictionary = guide.heroes[i]
		var button := UI.button("", func(): begin_campaign(str(hero.id)))
		button.name = str(hero.id)
		button.position = Vector2(i * 435, -180)
		button.size = Vector2(410, 580)
		content.add_child(button)
		var portrait := preload("res://portrait.gd").new()
		portrait.character_id = str(hero.id)
		portrait.position = Vector2(10, 10)
		portrait.size = Vector2(390, 320)
		button.add_child(portrait)
		var name_label := UI.label(str(hero.name).to_upper(), 28)
		name_label.position = Vector2(20, 350)
		name_label.size = Vector2(370, 40)
		button.add_child(name_label)
		var role := UI.label(str(hero.title), 17, UI.CYAN)
		role.position = Vector2(20, 402)
		role.size = Vector2(370, 30)
		button.add_child(role)
		var power := UI.label(str(hero.effect), 21)
		power.position = Vector2(20, 450)
		power.size = Vector2(370, 100)
		button.add_child(power)
	var back := UI.button("BACK", func():
		content.position = Vector2(1170, 255)
		content.size = Vector2(600, 650)
		title_label.position = Vector2(96, 250)
		title_label.add_theme_font_size_override("font_size", 80)
		show_play())
	back.position = Vector2(0, 420)
	back.size = Vector2(220, 64)
	content.add_child(back)

func begin_campaign(hero: String) -> void:
	GameSession.begin(hero)
	get_tree().change_scene_to_file("res://battle_arena.tscn")

func continue_campaign() -> void:
	if GameSession.has_save():
		GameSession.is_continuing_campaign = true
		get_tree().change_scene_to_file("res://battle_arena.tscn")

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if current_page == "play":
			show_home()
