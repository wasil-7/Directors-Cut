extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var config = root.get_node("GameConfig")
	var previous: Dictionary = config.values.duplicate(true)
	await create_timer(0.5).timeout
	for mode in [0, 1, 2]:
		config.set_value("window_mode", mode)
		await create_timer(0.5).timeout
		print("MODE ", mode, " ACTUAL ", DisplayServer.window_get_mode(), " BORDERLESS ", DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS))
		if DisplayServer.get_name() != "headless":
			assert(DisplayServer.window_get_mode() == [DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_WINDOWED][mode])
			if mode != 0:
				assert(DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS) == (mode == 1))
	config.set_value("window_mode", 2)
	for resolution in range(3):
		config.set_value("resolution", resolution)
		await create_timer(0.5).timeout
		if DisplayServer.get_name() != "headless":
			assert(DisplayServer.window_get_size() == [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720)][resolution])
	for cap in [0, 144, 120, 60, 30]:
		config.set_value("fps_cap", cap)
		assert(Engine.max_fps == cap)
	config.values = previous
	config.apply()
	root.get_node("MusicManager").stop()
	root.get_node("SoundManager").stop_all()
	await create_timer(0.25).timeout
	print("ALL WINDOW MODES / RESOLUTIONS / FPS CAPS PASSED")
	quit()
