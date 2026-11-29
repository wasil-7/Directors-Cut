extends Node
signal changed

const DEFAULTS := {"window_mode": 2, "resolution": 2, "fps_cap": 60, "show_fps": false, "master": 0.8, "music": 0.35, "sfx": 0.8, "colorblind": 0, "crt": true, "screen_shake": true}
var values: Dictionary = DEFAULTS.duplicate(true)
var settings_path := "user://settings.cfg"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if config.load(settings_path) == OK:
		for key in DEFAULTS:
			values[key] = config.get_value("game", key, DEFAULTS[key])
	ensure_audio_buses()
	apply()

func ensure_audio_buses() -> void:
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")

func apply(update_display: bool = true) -> void:
	Engine.max_fps = int(values.fps_cap)
	for bus in ["Master", "Music", "SFX"]:
		var level := clampf(float(values[bus.to_lower()]), 0.0, 1.0)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(maxf(0.0001, level)))
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), level < 0.001)
	if update_display and DisplayServer.get_name() != "headless":
		var sizes := [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720)]
		var dimensions: Vector2i = sizes[clampi(int(values.resolution), 0, 2)]
		var mode := clampi(int(values.window_mode), 0, 2)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, mode == 1)
		if mode == 0:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif mode == 1:
			DisplayServer.window_set_size(DisplayServer.screen_get_size())
			DisplayServer.window_set_position(Vector2i.ZERO)
		else:
			DisplayServer.window_set_size(dimensions)
			DisplayServer.window_set_position((DisplayServer.screen_get_size() - dimensions) / 2)
	changed.emit()

func set_value(key: String, value: Variant) -> void:
	if DEFAULTS.has(key):
		values[key] = value
		apply(key in ["window_mode", "resolution"])

func save() -> Error:
	var config := ConfigFile.new()
	for key in DEFAULTS:
		config.set_value("game", key, values[key])
	return config.save(settings_path)

func reset_defaults() -> void:
	values = DEFAULTS.duplicate(true)
	apply()
