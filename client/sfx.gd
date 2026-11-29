extends Node
var muted := false
var voices: Array[AudioStreamPlayer] = []
var voice_index := 0
var sounds: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(8):
		var voice := AudioStreamPlayer.new()
		voice.bus = "SFX"
		voice.volume_db = -4
		add_child(voice)
		voices.append(voice)
	for event in ["ui_hover", "ui_click", "ui_back", "uno", "vader", "thanos", "joker", "voldemort", "play", "draw", "hero", "hero_iron_man", "hero_batman", "hero_luke", "hero_harry", "victory", "defeat", "ability"]:
		sounds[event] = load("res://assets/audio/" + event + ".wav")
	sounds["invasion"] = sounds["vader"]

func play(event: String) -> void:
	if muted or not sounds.has(event):
		return
	var voice := voices[voice_index % voices.size()]
	voice_index += 1
	voice.stream = sounds[event]
	voice.play()
	if event in ["uno", "vader", "thanos", "joker", "voldemort", "victory", "defeat"] or event.begins_with("hero"):
		MusicManager.duck()

func hook(button: BaseButton) -> void:
	button.mouse_entered.connect(func():
		if not button.disabled:
			play("ui_hover"))
	button.pressed.connect(func(): play("ui_click"))

func stop_all() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null

func _exit_tree() -> void:
	stop_all()
	sounds.clear()
