extends SceneTree
var arena: Control

func _initialize() -> void:
	call_deferred("run")

func shot(name: String) -> void:
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("DIRECTORS_CUT_SHOTS") + "/" + name + ".png")

func run() -> void:
	arena = load("res://battle_arena.tscn").instantiate()
	root.add_child(arena)
	await shot("menu")
	arena.manual.open(false)
	arena.manual.show_tab("ENEMIES")
	await shot("rules-enemies")
	arena.manual.hide()
	arena.start_campaign("iron_man")
	while arena.busy:
		await create_timer(0.05).timeout
	await shot("arena")
	arena.board.active_villain = "vader"
	arena.apply_mood("vader")
	arena.render_board()
	arena.trigger_invasion_cinematic("vader")
	arena.sounds.play("invasion")
	await shot("vader")
	arena.manual.open(false)
	arena.manual.show_tab("QUICK START")
	await shot("rules-quick-start")
	arena.queue_free()
	await create_timer(0.2).timeout
	root.get_node("MusicManager").stop()
	root.get_node("SoundManager").stop_all()
	await create_timer(0.2).timeout
	quit()
