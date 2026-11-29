extends Node

var muted := false
var voices: Array[AudioStreamPlayer] = []
var voice_index := 0
var sounds: Dictionary = {}

func _ready() -> void:
	for i in range(4):
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -16.0
		add_child(voice)
		voices.append(voice)
	for event in {"play": 660.0, "draw": 330.0, "invasion": 90.0, "ability": 150.0, "hero": 520.0, "victory": 880.0, "defeat": 110.0}:
		var frequency: float = {"play": 660.0, "draw": 330.0, "invasion": 90.0, "ability": 150.0, "hero": 520.0, "victory": 880.0, "defeat": 110.0}[event]
		var sample_rate := 22050
		var duration: float = 0.85 if event == "invasion" else (0.5 if event in ["hero", "victory", "defeat"] else 0.12)
		var frames := int(sample_rate * duration)
		var samples := PackedByteArray()
		samples.resize(frames * 2)
		for i in range(frames):
			var t := float(i) / sample_rate
			var envelope := sin(PI * float(i) / frames)
			var sweep: float = frequency * (1.0 + (t * 1.5 if event == "hero" else (-t * 0.6 if event == "invasion" else 0.0)))
			var wave: float = sin(TAU * sweep * t) + 0.3 * sin(TAU * sweep * 1.5 * t)
			if event == "invasion":
				wave += sin(TAU * 45.0 * t) * 0.3 + sin(TAU * 7.0 * t) * sin(TAU * 170.0 * t) * 0.25
			if event == "hero":
				wave += 0.2 * sin(TAU * 1040.0 * t)
			samples.encode_s16(i * 2, int(wave * envelope * 16000))
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = sample_rate
		stream.data = samples
		sounds[event] = stream

func play(event: String) -> void:
	if muted or not sounds.has(event):
		return
	var voice := voices[voice_index % voices.size()]
	voice_index += 1
	voice.stream = sounds[event]
	voice.play()

func _exit_tree() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null
	sounds.clear()
