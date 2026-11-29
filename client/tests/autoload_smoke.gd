extends SceneTree
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var previous := GameConfig.values.duplicate(true)
	var config_path := GameConfig.settings_path
	GameConfig.settings_path = "user://qa-settings.cfg"
	GameConfig.set_value("fps_cap", 30)
	GameConfig.set_value("show_fps", true)
	GameConfig.set_value("colorblind", 2)
	GameConfig.set_value("sfx", 0.42)
	assert(GameConfig.save() == OK)
	var config := ConfigFile.new()
	assert(config.load(GameConfig.settings_path) == OK)
	assert(config.get_value("game", "fps_cap") == 30)
	assert(Engine.max_fps == 30)
	assert(GlobalOverlay.fps_counter.visible)
	assert(GlobalOverlay.color_filter.material.get_shader_parameter("mode") == 2)
	for bus in ["Master", "Music", "SFX"]:
		assert(AudioServer.get_bus_index(bus) >= 0)
	assert(MusicManager.player.playing)
	assert(MusicManager.player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	var hashes: Array[int] = []
	for villain in ["vader", "thanos", "joker", "voldemort"]:
		var sound: AudioStreamWAV = SoundManager.sounds[villain]
		assert(sound.get_length() >= 1.0)
		assert(not hashes.has(sound.data.hash()))
		hashes.append(sound.data.hash())
		SoundManager.play(villain)
	SoundManager.play("uno")
	assert(MusicManager.player.volume_db < -10)
	var session_path := GameSession.save_path
	GameSession.save_path = "user://qa-campaign.json"
	GameSession.begin("batman")
	GameSession.board = {"players": [{"cards": []}, {"cards": []}], "top_card": {"color": "Red"}}
	GameSession.campaign = {"current_phase": 2, "game_number_in_phase": 1}
	GameSession.current_lives = 2
	assert(GameSession.save() == OK)
	assert(GameSession.save() == OK)
	GameSession.board = {}
	assert(GameSession.load_save())
	assert(GameSession.current_lives == 2 and GameSession.selected_character_id == "batman")
	assert(GameSession.campaign.current_phase == 2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSession.save_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameConfig.settings_path))
	GameSession.save_path = session_path
	GameConfig.settings_path = config_path
	GameConfig.values = previous
	GameConfig.apply()
	print("AUTOLOAD SETTINGS / SAVE / OVERLAY / AUDIO CHECKS PASSED")
	await create_timer(0.2).timeout
	quit()
