extends SceneTree
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var config_state = root.get_node("GameConfig")
	var session = root.get_node("GameSession")
	var overlay = root.get_node("GlobalOverlay")
	var music = root.get_node("MusicManager")
	var sound_state = root.get_node("SoundManager")
	var previous = config_state.values.duplicate(true)
	var config_path = config_state.settings_path
	config_state.settings_path = "user://qa-settings.cfg"
	config_state.set_value("fps_cap", 30)
	config_state.set_value("show_fps", true)
	config_state.set_value("colorblind", 2)
	config_state.set_value("sfx", 0.42)
	assert(config_state.save() == OK)
	var config := ConfigFile.new()
	assert(config.load(config_state.settings_path) == OK)
	assert(config.get_value("game", "fps_cap") == 30)
	assert(Engine.max_fps == 30)
	assert(overlay.fps_counter.visible)
	assert(overlay.color_filter.material.get_shader_parameter("mode") == 2)
	for bus in ["Master", "Music", "SFX"]:
		assert(AudioServer.get_bus_index(bus) >= 0)
	assert(music.player.playing)
	assert(music.player.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	var hashes: Array[int] = []
	for villain in ["vader", "thanos", "joker", "voldemort"]:
		var sound: AudioStreamWAV = sound_state.sounds[villain]
		assert(sound.get_length() >= 1.0)
		assert(not hashes.has(hash(sound.data)))
		hashes.append(hash(sound.data))
		sound_state.play(villain)
	sound_state.play("uno")
	assert(music.player.volume_db < -10)
	var session_path = session.save_path
	session.save_path = "user://qa-campaign.json"
	session.begin("batman")
	session.board = {"players": [{"cards": []}, {"cards": []}], "top_card": {"color": "Red"}}
	session.campaign = {"current_phase": 2, "game_number_in_phase": 1}
	session.current_lives = 2
	assert(session.save() == OK)
	assert(session.save() == OK)
	session.board = {}
	assert(session.load_save())
	assert(session.current_lives == 2 and session.selected_character_id == "batman")
	assert(session.campaign.current_phase == 2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(config_state.settings_path))
	session.save_path = session_path
	config_state.settings_path = config_path
	config_state.values = previous
	config_state.apply()
	print("AUTOLOAD SETTINGS / SAVE / OVERLAY / AUDIO CHECKS PASSED")
	music.stop()
	sound_state.stop_all()
	await create_timer(0.2).timeout
	quit()
