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
	for event in {"play": 660.0, "draw": 330.0, "invasion": 90.0, "ability": 150.0, "victory": 880.0, "defeat": 110.0}:
		var frequency: float = {"play": 660.0, "draw": 330.0, "invasion": 90.0, "ability": 150.0, "victory": 880.0, "defeat": 110.0}[event]
		var sample_rate := 22050
		var frames := int(sample_rate * (0.3 if event in ["invasion", "victory", "defeat"] else 0.09))
		var samples := PackedByteArray()
		samples.resize(frames * 2)
		for i in range(frames):
			var t := float(i) / sample_rate
			var envelope := sin(PI * float(i) / frames)
			var wave := sin(TAU * frequency * t) + 0.3 * sin(TAU * frequency * 1.5 * t)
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
