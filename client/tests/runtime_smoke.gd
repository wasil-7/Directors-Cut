extends SceneTree

var arena: Control
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func wait_response() -> void:
	for i in range(400):
		if not arena.busy:
			return
		await create_timer(0.05).timeout
	check(false, "HTTP request did not unlock within 20 seconds")

func run() -> void:
	var session = root.get_node("GameSession")
	session.save_path = "user://qa-runtime-campaign.json"
	session.begin("iron_man")
	arena = load("res://battle_arena.tscn").instantiate()
	root.add_child(arena)
	if not arena.busy:
		arena.start_campaign("iron_man")
	await wait_response()
	check(not arena.board.is_empty(), "Campaign start did not return a board")
	if arena.board.is_empty():
		quit(1)
		return
	check(arena.briefing.overlay.visible, "Phase one must show the hero briefing")
	arena.briefing.engage()
	var custom_name := "portrait_probe_" + str(Time.get_ticks_usec())
	var custom_path := "user://" + custom_name + ".png"
	var probe_image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	probe_image.fill(Color.CYAN)
	check(probe_image.save_png(custom_path) == OK, "Custom PNG test asset must save")
	var portrait_probe := load("res://portrait.gd").new() as Control
	portrait_probe.portrait_root = "user://"
	portrait_probe.character_id = custom_name
	root.add_child(portrait_probe)
	check(portrait_probe.picture.texture != null, "A new, unimported PNG must load without the Godot editor")
	portrait_probe.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(custom_path))
	check(arena.player_hand.get_child_count() == 5, "Starting hand must have five visible cards")
	check(not arena.draw_pile.disabled, "Draw must unlock after campaign start")
	if "--visual" in OS.get_cmdline_user_args():
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		var path := OS.get_environment("DIRECTORS_CUT_SCREENSHOT")
		if not path.is_empty():
			root.get_texture().get_image().save_png(path)
	arena.campaign.invasions_occurred = 1
	arena._on_draw_pile_pressed()
	check(arena.busy and arena.draw_pile.disabled, "Draw must immediately lock input")
	arena._on_draw_pile_pressed()
	await wait_response()
	check(arena.board.turn_number >= 2, "Human draw and AI response must advance turns")
	check(arena.board.current_turn == 1 or arena.board.winner_id != null, "AI action chains must resolve back to human")
	check(arena.get_node("TopCard").text.contains(arena.board.top_card.name), "Top card label must match response")
	check(arena.get_node("VillainCount").text.contains(str(arena.board.players[1].cards.size())), "Villain count must match response")
	arena.manual.open(false)
	arena.manual.show_tab("ENEMIES")
	var manual_text := ""
	for label in arena.manual.find_children("*", "Label", true, false):
		manual_text += label.text
	check(not manual_text.to_lower().contains("voldemort"), "Final enemy identity must stay hidden before encounter")
	check(manual_text.contains("HIDDEN DIRECTOR"), "Manual must display the locked final entry")
	arena.manual.open(true)
	arena.manual.show_tab("ENEMIES")
	manual_text = ""
	for label in arena.manual.find_children("*", "Label", true, false):
		manual_text += label.text
	check(manual_text.to_lower().contains("voldemort"), "Final identity must unlock after encounter")
	arena.manual.hide()
	# The selected hero power must be a real, non-turn-consuming action.
	var turns_before: int = arena.board.turn_number
	arena._on_hero_power()
	await wait_response()
	check(arena.board.hero_used and arena.board.turn_number == turns_before, "Hero power must resolve without consuming a turn")
	check(arena.sounds.sounds.has("hero"), "Hero power must have its own sound")
	for button in arena.player_hand.get_children():
		button.disabled = false
		for i in range(30):
			arena.animate_card(button, button.position, 0.0, 0, true)
			arena.animate_card(button, button.position, 0.0, 0, false)
	await create_timer(0.3).timeout
	for button in arena.player_hand.get_children():
		arena.animate_card(button, button.position, 0.0, 0, true)
	arena.log_line("A clean line")
	arena.log_line("Another clean line")
	check(arena.recent_lines.size() <= 3, "Director feed must stay compact")
	# Arrange a winning Wild without duplicating physical cards.
	var hand: Array = arena.board.players[0].cards
	while hand.size() > 1:
		arena.board.deck.append(hand.pop_back())
	var wild: Dictionary = hand[0]
	wild.value = "Wild"
	wild.card_type = "wild"
	wild.color = "Wild"
	wild.name = "Wild"
	arena.board.current_turn = 1
	arena.board.winner_id = null
	arena._on_card_played(wild)
	check(arena.color_dialog.visible and arena.busy, "Wild must open a locked color prompt")
	arena.color_dialog.custom_action.emit(&"Blue")
	await wait_response()
	check(arena.board.winner_id == "human", "Final Wild must win the match")
	check(arena.campaign.awaiting_choice, "Victory must produce an intermission")
	check(arena.match_dialog.visible, "Victory overlay must appear")
	arena.match_dialog.hide()
	arena._on_match_continue()
	check(arena.mcq_dialog.visible, "Next must open the intermission question")
	arena._on_mcq_chosen(&"A")
	await wait_response()
	check(arena.campaign.game_number_in_phase == 2, "MCQ must advance to match two")
	check(arena.player_hand.get_child_count() == 4, "Tactical gamble must deal four cards")
	# Verify request failure leaves the hand intact and input recoverable.
	var before: Dictionary = arena.board.duplicate(true)
	arena._on_ai_response_received(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())
	check(not arena.busy and arena.board == before, "Transport failure must preserve state and unlock")
	print("GODOT RUNTIME CHECKS COMPLETE: ", failures, " failures")
	var report_path := OS.get_environment("DIRECTORS_CUT_SMOKE_REPORT")
	if not report_path.is_empty():
		var file := FileAccess.open(report_path, FileAccess.WRITE)
		file.store_string(JSON.stringify({"failures": failures, "manual_secret_verified": true, "unimported_png_verified": true, "hero_power_verified": true, "client_server_flow_verified": true}))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_path))
	arena.queue_free()
	root.get_node("ActionBannerOverlay").clear()
	root.get_node("MusicManager").stop()
	root.get_node("SoundManager").stop_all()
	await create_timer(0.2).timeout
	quit(1 if failures else 0)
