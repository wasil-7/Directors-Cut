extends SceneTree
var menu: Control
func _initialize() -> void:
	call_deferred("run")

func shot(name: String) -> void:
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("DIRECTORS_CUT_SHOTS") + "/" + name + ".png")

func run() -> void:
	var config = root.get_node("GameConfig")
	var previous: Dictionary = config.values.duplicate(true)
	var resolution := OS.get_environment("DIRECTORS_CUT_QA_RES")
	if not resolution.is_empty():
		config.set_value("resolution", ["1920x1080", "1600x900", "1280x720"].find(resolution))
	menu = load("res://main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await shot("main-menu")
	menu.show_play()
	await shot("play-hub")
	menu.show_characters()
	await shot("character-select")
	menu.settings.open()
	menu.settings.tabs.current_tab = 2
	config.set_value("show_fps", true)
	var choice = menu.settings.find_child("colorblind", true, false)
	choice.select(1)
	choice.item_selected.emit(1)
	await shot("settings")
	menu.settings.cancel()
	menu.manual.open(false)
	menu.manual.show_tab("PHASES & INVASIONS")
	await shot("codex")
	menu.manual.hide()
	menu.help.open()
	await shot("about")
	menu.help.hide()
	config.values = previous
	config.apply()
	menu.queue_free()
	root.get_node("MusicManager").stop()
	root.get_node("SoundManager").stop_all()
	await create_timer(0.2).timeout
	quit()
