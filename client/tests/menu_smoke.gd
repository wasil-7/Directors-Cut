extends SceneTree
func _initialize() -> void:
	call_deferred("run")

func wait_for_board(arena: Node) -> void:
	for i in range(300):
		if not arena.busy:
			return
		await create_timer(0.05).timeout
	assert(false, "Menu transition did not produce a board")

func run() -> void:
	var session = root.get_node("GameSession")
	var config = root.get_node("GameConfig")
	var original_settings: Dictionary = config.values.duplicate(true)
	session.save_path = "user://qa-menu-campaign.json"
	config.settings_path = "user://qa-menu-settings.cfg"
	if FileAccess.file_exists(session.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	session.begin("luke")
	var menu = load("res://main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	assert(menu.current_page == "home")
	menu.show_play()
	assert(menu.content.get_child(0).disabled)
	menu.show_characters()
	assert(menu.content.has_node("iron_man") and menu.content.has_node("batman") and menu.content.has_node("luke") and menu.content.has_node("harry"))
	menu.settings.open()
	assert(menu.settings.tabs.get_tab_count() == 3)
	config.set_value("show_fps", true)
	config.set_value("colorblind", 3)
	config.set_value("music", 0.25)
	menu.settings.apply_and_save()
	assert(FileAccess.file_exists(config.settings_path))
	menu.settings.cancel()
	menu.manual.open(false)
	assert(menu.manual.tabs.get_child_count() == 4)
	for name in ["GAME RULES", "CHARACTERS", "PHASES & INVASIONS", "ENEMIES"]:
		menu.manual.show_tab(name)
		assert(menu.manual.content.get_child_count() > 0)
	menu.manual.hide()
	menu.help.open()
	assert(menu.help.visible)
	menu.help.hide()
	menu.begin_campaign("luke")
	await process_frame
	await process_frame
	var arena = current_scene
	await wait_for_board(arena)
	assert(arena.briefing.overlay.visible)
	arena.briefing.engage()
	assert(arena.board.players[0].character_id == "luke")
	assert(FileAccess.file_exists(session.save_path))
	var saved_id: String = arena.board.game_id
	arena.pause_overlay.open()
	assert(paused)
	arena.pause_overlay.settings.open()
	assert(arena.pause_overlay.settings.visible)
	arena.pause_overlay.settings.cancel()
	arena.pause_overlay.manual.open(false)
	assert(arena.pause_overlay.manual.visible)
	arena.pause_overlay.manual.hide()
	arena.pause_overlay.resume()
	assert(not paused)
	change_scene_to_file("res://main_menu.tscn")
	await process_frame
	await process_frame
	menu = current_scene
	menu.show_play()
	assert(not menu.content.get_child(0).disabled)
	menu.continue_campaign()
	await process_frame
	await process_frame
	arena = current_scene
	assert(arena.board.game_id == saved_id)
	assert(arena.board.players[0].character_id == "luke")
	assert(not session.is_continuing_campaign)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(config.settings_path))
	config.values = original_settings
	config.apply()
	arena.queue_free()
	root.get_node("MusicManager").stop()
	root.get_node("SoundManager").stop_all()
	await create_timer(0.25).timeout
	print("FULL MENU / SETTINGS / CODEX / PAUSE / CONTINUE FLOW PASSED")
	quit()
