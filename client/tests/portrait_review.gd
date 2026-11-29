extends SceneTree
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene := Control.new()
	root.add_child(scene)
	var ids := ["iron_man", "batman", "luke", "harry", "vader", "thanos", "joker", "voldemort"]
	for i in range(ids.size()):
		var portrait := load("res://portrait.gd").new() as Control
		portrait.character_id = ids[i]
		portrait.position = Vector2(80 + (i % 4) * 450, 50 + (i / 4) * 500)
		portrait.size = Vector2(340, 400)
		scene.add_child(portrait)
		assert(portrait.clip_contents)
		assert(portrait.picture.expand_mode == TextureRect.EXPAND_IGNORE_SIZE)
		assert(portrait.picture.size == portrait.size)
		var label := Label.new()
		label.text = ids[i].to_upper()
		label.position = portrait.position + Vector2(0, 410)
		scene.add_child(label)
	for dimensions in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = dimensions
		await create_timer(0.3).timeout
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var folder := OS.get_environment("DIRECTORS_CUT_SHOTS")
			root.get_texture().get_image().save_png(folder + "/portraits-%d.png" % dimensions.x)
	scene.queue_free()
	await process_frame
	print("PORTRAIT FRAMING PASSED / 1080p + 720p")
	root.get_node("MusicManager").stop()
	root.get_node("SoundManager").stop_all()
	await create_timer(0.2).timeout
	quit()
