extends SceneTree
var arena: Control
var shot_dir := OS.get_environment("DIRECTORS_CUT_SHOTS")
func _initialize() -> void:
	call_deferred("run")
func wait_board() -> void:
	for i in range(400):
		if not arena.busy:
			return
		await create_timer(0.05).timeout
	assert(false, "Release flow timed out")
func shot(name: String) -> void:
	if shot_dir.is_empty():
		return
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shot_dir + "/" + name + ".png")
func run() -> void:
	var session = root.get_node("GameSession")
	var config = root.get_node("GameConfig")
	var previous: Dictionary = config.values.duplicate(true)
	var resolution := OS.get_environment("DIRECTORS_CUT_QA_RES")
	if not resolution.is_empty():
		config.set_value("resolution", ["1920x1080", "1600x900", "1280x720"].find(resolution))
	session.save_path = "user://qa-release-campaign.json"
	session.begin("batman")
	arena = load("res://battle_arena.tscn").instantiate()
	root.add_child(arena)
	await wait_board()
	assert(arena.briefing.overlay.visible)
	await shot("briefing")
	arena.pause_overlay.open()
	assert(paused)
	arena.pause_overlay.resume()
	arena.briefing.engage()
	assert(not arena.draw_pile.disabled)
	await shot("battle-arena")
	for phase in [2, 3]:
		arena.campaign.current_phase = phase
		arena.process_ai_action({"game_state": arena.board, "campaign": arena.campaign})
		assert(arena.briefing.overlay.visible)
		arena.briefing.engage()
		assert(session.briefed_phase == phase)
	var banner = root.get_node("ActionBannerOverlay")
	for value in ["+2", "Skip", "Reverse", "Wild"]:
		banner.clear()
		arena.show_event_callout({"action": "PLAY_CARD", "value": value, "color": "Red"})
		assert(banner.showing)
		await create_timer(1.2).timeout
	for actor in ["You", "Director"]:
		arena.show_event_callout({"action": "UNO", "actor": actor})
		assert(banner.headline.text == "UNO!")
		await create_timer(1.2).timeout
	for villain in ["vader", "thanos", "joker", "voldemort"]:
		arena.show_event_callout({"action": "INVASION", "actor": villain})
		assert(banner.showing)
		await create_timer(1.2).timeout
	arena.campaign.current_phase = 2
	arena.campaign.game_number_in_phase = 2
	arena.campaign.wins = 4
	for remaining in [2, 1, 0]:
		arena.campaign.invasions_occurred = 2
		arena.board.current_turn = 2
		var hand: Array = arena.board.players[1].cards
		while hand.size() > 1:
			arena.board.deck.append(hand.pop_back())
		hand[0].color = "Wild"
		hand[0].value = "Wild"
		hand[0].card_type = "wild"
		arena.send_request("/game/evaluate_turn", {"game_state": arena.board, "campaign": arena.campaign, "action": "AI"})
		await wait_board()
		assert(arena.campaign.current_lives == remaining)
		assert(arena.hearts.lives == remaining and session.current_lives == remaining)
		assert(arena.campaign.wins == 4 and arena.campaign.game_number_in_phase == 2)
		assert(arena.match_dialog.visible)
		arena.match_dialog.hide()
		if remaining > 0:
			assert(arena.match_dialog.get_ok_button().text == "RETRY MATCH")
			arena._on_match_continue()
			await wait_board()
			assert(arena.board.winner_id == null)
		else:
			assert(arena.match_dialog.title == "CAMPAIGN OVER")
			assert(not session.has_save())
			await shot("campaign-over")
	banner.clear()
	arena.board.winner_id = null
	arena.campaign.current_lives = 2
	arena.render_board()
	arena.trigger_invasion_cinematic("vader")
	arena.show_event_callout({"action": "INVASION", "actor": "vader"})
	await shot("invasion")
	for mode in range(4):
		config.set_value("colorblind", mode)
		config.set_value("crt", mode % 2 == 0)
		config.set_value("screen_shake", mode % 2 == 1)
	config.values = previous
	config.apply()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	arena.queue_free()
	banner.clear()
	root.get_node("MusicManager").stop()
	root.get_node("SoundManager").stop_all()
	await create_timer(0.25).timeout
	print("BRIEFINGS / CALLOUTS / THREE HEART RETRIES / CAMPAIGN OVER PASSED")
	quit()
