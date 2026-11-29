extends Node
var player: AudioStreamPlayer
var duck_tween: Tween
var battle := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = AudioStreamPlayer.new()
	player.bus = "Music"
	add_child(player)
	var stream := load("res://assets/audio/battle_loop.wav") as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = stream.data.size() / 2
	player.stream = stream
	player.volume_db = -3
	player.play()

func set_battle(active: bool) -> void:
	battle = active
	if is_instance_valid(duck_tween):
		duck_tween.kill()
	create_tween().tween_property(player, "volume_db", -8.0 if battle else -3.0, 0.5)

func duck(seconds: float = 1.2) -> void:
	if is_instance_valid(duck_tween):
		duck_tween.kill()
	player.volume_db = -18
	duck_tween = create_tween()
	duck_tween.tween_interval(seconds)
	duck_tween.tween_property(player, "volume_db", -8.0 if battle else -3.0, 0.5)

func _exit_tree() -> void:
	if is_instance_valid(player):
		player.stop()
		player.stream = null
