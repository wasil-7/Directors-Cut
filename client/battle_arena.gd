extends Control

@onready var http_request: HTTPRequest = $HTTPRequest
@onready var console_log: RichTextLabel = $TrashTalkConsole
@onready var glitch_overlay: ColorRect = $VFXLayer/GlitchOverlay
@onready var player_hand: Control = $HandScroll/PlayerHand
@onready var draw_pile: Button = $DrawPile

var board: Dictionary = {}
var campaign: Dictionary = {"campaign_id": "local", "current_phase": 1, "game_number_in_phase": 1, "invasions_occurred": 0}
var busy := false
var endpoint := ""
var pending_wild := ""
var color_dialog: ConfirmationDialog
var match_dialog: ConfirmationDialog
var mcq_dialog: ConfirmationDialog
var question: Dictionary = {}
var sounds: Node
var reveal_tween: Tween
var recent_lines: Array[String] = []
var manual: Window
var selected_hero := "iron_man"
var guide: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/guide.json"))
var final_revealed := false
var pending_action := "PLAY_CARD"
var dialogue_id := ""
var pause_overlay: CanvasLayer
var briefing: CanvasLayer
var last_master := 0.8
var hearts: Control
var mood := Color("00e5ff")
var api_url := "http://127.0.0.1:8000"

func _ready() -> void:
	DisplayServer.window_set_title("Director's Cut")
	sounds = SoundManager
	MusicManager.set_battle(true)
	last_master = float(GameConfig.values.master) if float(GameConfig.values.master) > 0 else 0.8
	$Mute.pressed.connect(func():
		if float(GameConfig.values.master) > 0:
			last_master = float(GameConfig.values.master)
			GameConfig.set_value("master", 0.0)
		else:
			GameConfig.set_value("master", last_master)
		GameConfig.save())
	apply_theme()
	GameConfig.changed.connect(apply_visual_preferences)
	apply_visual_preferences()
	manual = preload("res://field_manual.gd").new()
	add_child(manual)
	$Rules.pressed.connect(func(): manual.open(final_revealed))
	$HeroPower.pressed.connect(_on_hero_power)
	hearts = preload("res://ui/heart_hud.gd").new()
	hearts.position = Vector2(1200, 176)
	add_child(hearts)
	build_pause_menu()
	briefing = preload("res://ui/phase_briefing.gd").new()
	add_child(briefing)
	briefing.engaged.connect(func():
		GameSession.briefed_phase = int(campaign.current_phase)
		GameSession.save()
		set_locked(busy))
	var configured := OS.get_environment("DIRECTORS_CUT_API_URL")
	if not configured.is_empty():
		api_url = configured.trim_suffix("/")
	mcq_dialog = ConfirmationDialog.new()
	mcq_dialog.title = "INTERMISSION / DIRECT THE NEXT ACT"
	mcq_dialog.get_ok_button().hide()
	for key in ["A", "B", "C"]:
		mcq_dialog.add_button("OPTION " + key, false, key)
	mcq_dialog.custom_action.connect(_on_mcq_chosen)
	add_child(mcq_dialog)
	$Continue.pressed.connect(_on_match_continue)
	match_dialog = ConfirmationDialog.new()
	match_dialog.confirmed.connect(_on_match_continue)
	add_child(match_dialog)
	color_dialog = ConfirmationDialog.new()
	color_dialog.title = "Choose the active color"
	color_dialog.dialog_text = "Pick a color to complete your Wild play."
	color_dialog.get_ok_button().hide()
	for color_name in ["Red", "Blue", "Green", "Yellow"]:
		var choice := color_dialog.add_button(color_name, false, color_name)
		choice.modulate = get_color_from_string(color_name)
	color_dialog.custom_action.connect(func(color_name: StringName):
		color_dialog.hide()
		set_locked(false)
		submit_turn(pending_action, pending_wild, str(color_name)))
	color_dialog.canceled.connect(func(): set_locked(false))
	add_child(color_dialog)
	http_request.timeout = 15.0
	http_request.request_completed.connect(_on_ai_response_received)
	$Restart.pressed.connect(func(): pause_overlay.open())
	$DialogueRequest.timeout = 5.0
	$DialogueRequest.request_completed.connect(_on_dialogue_received)
	$DialogueTimer.timeout.connect(poll_dialogue)
	set_locked(false)
	if OS.get_environment("DIRECTORS_CUT_AUTOSTART") == "1":
		start_campaign("iron_man")
	elif GameSession.is_continuing_campaign and not GameSession.board.is_empty():
		GameSession.is_continuing_campaign = false
		final_revealed = GameSession.final_revealed
		process_ai_action({"game_state": GameSession.board.duplicate(true), "campaign": GameSession.campaign.duplicate(true), "question": GameSession.question.duplicate(true)})
		set_locked(false)
	else:
		start_campaign(GameSession.selected_character_id)

func log_line(message: String) -> void:
	if is_instance_valid(reveal_tween):
		reveal_tween.kill()
	var clean := message.strip_edges()
	for prefix in ["[SYSTEM] ", "[ERROR] ", "> "]:
		clean = clean.trim_prefix(prefix)
	var words := clean.left(120).split(" ", false)
	var line := ""
	for word in words:
		if (line + " " + word).strip_edges().length() > 32 and not line.is_empty():
			recent_lines.append(line)
			line = ""
		line = (line + " " + word).strip_edges()
	if not line.is_empty():
		recent_lines.append(line)
	while recent_lines.size() > 3:
		recent_lines.pop_front()
	console_log.text = "\n".join(recent_lines)
	console_log.visible_characters = 0
	reveal_tween = create_tween()
	reveal_tween.tween_property(console_log, "visible_characters", console_log.get_total_character_count(), 0.45)


func set_locked(value: bool) -> void:
	busy = value
	var ended: bool = board.get("winner_id") != null
	var locked: bool = value or (is_instance_valid(briefing) and briefing.overlay.visible)
	draw_pile.disabled = locked or board.is_empty() or ended
	for child in player_hand.get_children():
		child.disabled = locked or ended or not child.get_meta("playable", true)
	$Restart.disabled = value
	$Continue.disabled = value
	$HeroPower.disabled = locked or ended or board.is_empty() or board.get("hero_used", false)

func send_request(path: String, payload: Dictionary) -> void:
	if busy:
		return
	endpoint = path
	set_locked(true)
	var result := http_request.request(api_url + path, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(payload))
	if result != OK:
		log_line("Connection lost. Try again.")
		set_locked(false)

func _on_draw_pile_pressed() -> void:
	submit_turn("Draw")

func _on_card_played(card_data: Dictionary) -> void:
	if busy:
		return
	var top: Dictionary = board.get("top_card", {})
	if card_data.card_type == "wild":
		color_dialog.title = "Wild / choose the active color"
		pending_action = "PLAY_CARD"
		pending_wild = str(card_data.id)
		set_locked(true)
		color_dialog.popup_centered(Vector2i(620, 160))
		return
	if card_data.color != (board.get("active_color") if board.get("active_color") != null else top.get("color")) and card_data.value != top.get("value"):
		log_line("Match a color or symbol.")
		return
	submit_turn("PLAY_CARD", str(card_data.id))

func submit_turn(action: String, card_id: String = "", chosen_color: String = "") -> void:
	if busy or board.is_empty() or board.get("winner_id") != null or (is_instance_valid(briefing) and briefing.overlay.visible):
		return
	send_request("/game/evaluate_turn", {"game_state": board, "campaign": campaign, "action": action, "card_id": card_id, "chosen_color": chosen_color})

func _on_ai_response_received(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		log_line("Connection lost. Your hand is safe.")
		set_locked(false)
		return
	var response = JSON.parse_string(body.get_string_from_utf8())
	if not response is Dictionary or not response.get("game_state") is Dictionary:
		log_line("Could not sync. Try again.")
		set_locked(false)
		return
	process_ai_action(response)
	set_locked(false)

func process_ai_action(response: Dictionary) -> void:
	board = response.game_state
	question = response.get("question") if response.get("question") is Dictionary else {}
	campaign = response.get("campaign", campaign)
	for event in response.get("events", []):
		var effect := str(event.get("action", ""))
		if effect in ["INVASION", "ABILITY"]:
			sounds.play(str(event.get("actor", "ability")))
		elif effect == "HERO_ABILITY":
			sounds.play("hero_" + str(board.players[0].character_id))
		elif effect == "UNO":
			sounds.play("uno")
		else:
			sounds.play({"Draw": "draw", "PLAY_CARD": "play", "SHIELD": "hero_batman"}.get(effect, "play"))
		show_event_callout(event)
		if effect in ["ABILITY", "HERO_ABILITY", "SHIELD"]:
			log_line(str(event.get("card", "")))
		elif effect == "PLAY_CARD":
			log_line(str(event.get("actor", "Opponent")).replace("system_protocol", "Director").capitalize() + " played " + str(event.get("card", "")))
	if response.get("event") == "INVASION_TRIGGERED":
		trigger_invasion_cinematic(str(response.get("villain", "system_protocol")))
	if response.has("taunt") and not str(response.taunt).is_empty():
		log_line("> " + str(response.taunt))
	apply_mood(str(board.active_villain))
	if board.active_villain == "voldemort":
		final_revealed = true
	if response.get("dialogue_id") != null:
		dialogue_id = str(response.dialogue_id)
		$ConsoleTitle.text = "THINKING..."
		$DialogueTimer.start()
	GameSession.capture(board, campaign, question)
	render_board()
	if board.get("winner_id") != null:
		show_match_result()
	elif GameSession.briefed_phase < int(campaign.current_phase):
		briefing.open(hero_info(str(board.players[0].character_id)), int(campaign.current_phase))

func render_board() -> void:
	for child in player_hand.get_children():
		player_hand.remove_child(child)
		child.queue_free()
	var cards: Array = board.players[0].cards
	var step: float = 92.0 if cards.size() < 11 else 76.0
	player_hand.custom_minimum_size = Vector2(maxf(960, cards.size() * step + 90), 250)
	for i in range(cards.size()):
		var card: Dictionary = cards[i]
		var button := Button.new()
		var active: String = str(board.active_color if board.get("active_color") != null else board.top_card.color)
		var playable: bool = card.card_type == "wild" or card.color == active or card.value == board.top_card.value
		button.text = {"Reverse": "REV", "Skip": "SKIP", "Wild": "WILD"}.get(str(card.value), str(card.value).to_upper())
		button.size = Vector2(140, 180)
		button.set_meta("playable", playable)
		button.tooltip_text = "Play " + str(card.name) if playable else "Match " + active + " or " + str(board.top_card.value)
		var style := card_style(str(card.color))
		style.border_color = get_color_from_string(str(card.color)) if playable else Color("34434b")
		style.set_border_width_all(3 if playable else 1)
		button.add_theme_stylebox_override("normal", style)
		button.add_theme_stylebox_override("disabled", style)
		var hover := card_style(str(card.color))
		hover.bg_color = hover.bg_color.lightened(0.12)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", hover)
		button.add_theme_font_size_override("font_size", 34)
		var corner := Label.new()
		corner.text = str(card.color).to_upper()
		corner.position = Vector2(12, 10)
		corner.add_theme_font_size_override("font_size", 14)
		corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(corner)
		button.pivot_offset = Vector2(70, 150)
		var angle: float = deg_to_rad((i - (cards.size() - 1) / 2.0) * minf(1.6, 12.0 / maxf(1, cards.size())))
		var origin := Vector2(i * step + 20, 40 + absf(angle) * 100)
		button.position = origin
		button.rotation = angle
		button.z_index = i
		button.mouse_entered.connect(animate_card.bind(button, origin, angle, i, true))
		button.mouse_exited.connect(animate_card.bind(button, origin, angle, i, false))
		button.pressed.connect(_on_card_played.bind(card))
		player_hand.add_child(button)
	$HandLabel.text = "YOUR HAND / %d CARDS%s" % [board.players[0].cards.size(), " / UNO!" if board.players[0].cards.size() == 1 else ""]
	$Continue.visible = board.get("winner_id") != null
	$TopCard.text = str(board.top_card.name) + "\n" + str(board.get("active_color") if board.get("active_color") != null else board.top_card.color)
	$TopCard.add_theme_stylebox_override("normal", card_style(str(board.top_card.color)))
	$VillainCount.text = "%s  /  %d CARDS" % [str(board.active_villain).to_upper().replace("_", " "), board.players[1].cards.size()]
	var risk: float = 0.0 if board.active_villain != "system_protocol" else float({1: 0.15, 2: 0.35, 3: 0.85}.get(int(campaign.get("current_phase", 1)), 0.15))
	if int(campaign.get("invasions_occurred", 0)) >= int(campaign.get("current_phase", 1)):
		risk = 0.0
	if board.active_villain == "system_protocol" and (campaign.get("force_invasion", false) or (campaign.get("current_phase") == 3 and campaign.get("game_number_in_phase") == 3)):
		risk = 1.0
	var phase: int = int(campaign.get("current_phase", 1))
	var safe_start: bool = int(board.get("turn_number", 0)) < 4 and not campaign.get("force_invasion", false) and not (phase == 3 and campaign.get("game_number_in_phase") == 3)
	var risk_text := "SAFE START" if safe_start else "%d%%*" % int(risk * 100)
	$CampaignHUD.text = "PHASE %02d / %s    MATCH %d OF 3" % [phase, ["TACTICAL", "AGGRESSIVE", "RUTHLESS"][phase - 1], campaign.get("game_number_in_phase", 1)]
	$CampaignHUD.tooltip_text = "Invasion: " + risk_text + ". Chance per eligible action after four safe turns."
	hearts.set_lives(int(campaign.get("current_lives", 3)))
	$TurnBudget.text = "%d / %d TURNS" % [board.get("turn_number", 0), board.get("turn_limit", 30)]
	$Status.text = "YOUR TURN" if board.get("winner_id") == null else str(board.get("result_reason") if board.get("result_reason") != null else "MATCH COMPLETE")
	var hero: Dictionary = hero_info(str(board.players[0].character_id))
	$HeroLabel.text = str(hero.name).to_upper()
	$HeroPortrait.set_character(str(hero.id))
	$VillainSilhouette.set_character(str(board.active_villain))
	$HeroPower.text = "POWER USED" if board.get("hero_used", false) else "HERO POWER\n" + str(hero.power).to_upper()
	$HeroPower.tooltip_text = str(hero.effect)
	$PowerHint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	$PowerHint.text = "Restores next match." if board.get("hero_used", false) else str(hero.effect) + "\nFree / Once per match"
	$TopCard.pivot_offset = $TopCard.size * 0.5
	var impact := create_tween()
	$TopCard.scale = Vector2(1.06, 1.06)
	impact.tween_property($TopCard, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)

func card_style(color_name: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = get_color_from_string(color_name).darkened(0.75)
	style.border_color = get_color_from_string(color_name)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 8
	style.content_margin_left = 14
	style.content_margin_right = 14
	return style

func get_color_from_string(color_name: String) -> Color:
	return {"Red": Color("ff526e"), "Blue": Color("4ca5ff"), "Green": Color("48e5ab"), "Yellow": Color("ffe179")}.get(color_name, Color("b687ff"))

func apply_visual_preferences() -> void:
	glitch_overlay.material.set_shader_parameter("crt_enabled", false)
	$Mute.text = "SOUND OFF" if float(GameConfig.values.master) <= 0 else "SOUND ON"

func trigger_invasion_cinematic(_villain_id: String) -> void:
	if not GameConfig.values.screen_shake:
		return
	var mat := glitch_overlay.material as ShaderMaterial
	var tween := create_tween()
	tween.tween_property(mat, "shader_parameter/glitch_intensity", 1.0, 0.1)
	tween.tween_property(mat, "shader_parameter/glitch_intensity", 0.0, 0.6)

func show_match_result() -> void:
	var victory: bool = board.winner_id == board.players[0].id
	sounds.play("victory" if victory else "defeat")
	var exhausted: bool = int(campaign.get("current_lives", 3)) == 0
	match_dialog.title = "CAMPAIGN OVER" if exhausted else "CAMPAIGN COMPLETE" if campaign.get("completed", false) else ("VICTORY" if victory else "DEFEAT")
	match_dialog.dialog_text = "Nine matches won. The final cut is yours." if campaign.get("completed", false) else ("Choose a bonus for the next match." if victory else ("Three hearts spent. Choose a hero and try a new run." if exhausted else "%d hearts left. Your earlier victories are safe." % int(campaign.get("current_lives", 3))))
	if board.get("result_reason") != null:
		match_dialog.dialog_text += "\n" + str(board.result_reason)
	match_dialog.get_ok_button().text = "NEXT MATCH" if campaign.get("awaiting_choice", false) else ("RETRY MATCH" if campaign.get("failed", false) and not exhausted else "MAIN MENU")
	$Continue.text = match_dialog.get_ok_button().text
	match_dialog.get_cancel_button().text = "VIEW BOARD"
	match_dialog.popup_centered(Vector2i(720, 200))

func _on_match_continue() -> void:
	if campaign.get("awaiting_choice", false):
		show_intermission()
	elif campaign.get("failed", false) and int(campaign.get("current_lives", 3)) > 0:
		send_request("/campaign/retry", {"campaign": campaign})
	else:
		get_tree().change_scene_to_file("res://main_menu.tscn")

func show_intermission() -> void:
	if question.is_empty() or busy:
		return
	mcq_dialog.dialog_text = str(question.text) + "\n\n"
	for key in ["A", "B", "C"]:
		mcq_dialog.dialog_text += key + ": " + str(question.options[key]) + "\n\n"
	mcq_dialog.popup_centered(Vector2i(1000, 300))

func _on_mcq_chosen(key: StringName) -> void:
	if busy:
		return
	mcq_dialog.hide()
	send_request("/campaign/mcq_choice", {"campaign": campaign, "choice": {"question_id": question.get("id", ""), "selected_option": str(key)}})


func apply_theme() -> void:
	var terminal_font := SystemFont.new()
	terminal_font.font_names = PackedStringArray(["Cascadia Code", "Consolas", "Courier New"])
	console_log.add_theme_font_override("normal_font", terminal_font)
	$CampaignHUD.add_theme_font_override("font", terminal_font)
	$TurnBudget.add_theme_font_override("font", terminal_font)
	var arena_theme := Theme.new()
	arena_theme.default_font_size = 22
	for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("20262d") if state_name != "hover" else Color("303e47")
		style.border_color = Color("48e5ab") if state_name == "focus" else Color("43515d")
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		style.content_margin_left = 18
		style.content_margin_right = 18
		style.content_margin_top = 12
		style.content_margin_bottom = 12
		arena_theme.set_stylebox(state_name, "Button", style)
	arena_theme.set_color("font_color", "Button", Color("edf5f5"))
	arena_theme.set_color("font_disabled_color", "Button", Color("7d8995"))
	theme = arena_theme

func hero_info(id: String) -> Dictionary:
	for hero in guide.heroes:
		if hero.id == id:
			return hero
	return guide.heroes[0]

func start_campaign(hero: String) -> void:
	ActionBannerOverlay.clear()
	selected_hero = hero
	GameSession.selected_character_id = hero
	dialogue_id = ""
	$DialogueTimer.stop()
	recent_lines.clear()
	console_log.text = ""
	send_request("/campaign/start", {"hero_id": hero})

func _on_hero_power() -> void:
	if busy or board.is_empty() or board.get("hero_used", false) or board.get("winner_id") != null:
		return
	if board.players[0].character_id == "luke":
		pending_action = "HERO_ABILITY"
		pending_wild = ""
		set_locked(true)
		color_dialog.title = "Jedi Mind Trick / choose the active color"
		color_dialog.popup_centered(Vector2i(620, 160))
	else:
		submit_turn("HERO_ABILITY")

func animate_card(button: Button, origin: Vector2, angle: float, index: int, hovering: bool) -> void:
	if button.disabled:
		return
	var old_tween = button.get_meta("hover_tween", null) if button.has_meta("hover_tween") else null
	if is_instance_valid(old_tween):
		old_tween.kill()
	var motion := create_tween().set_parallel(true)
	button.set_meta("hover_tween", motion)
	button.z_index = 100 if hovering else index
	motion.tween_property(button, "position", origin - Vector2(0, 36) if hovering else origin, 0.16).set_trans(Tween.TRANS_CUBIC)
	motion.tween_property(button, "rotation", 0.0 if hovering else angle, 0.16)
	motion.tween_property(button, "scale", Vector2(1.08, 1.08) if hovering else Vector2.ONE, 0.16)

func panel_style(accent: Color, fill: Color = Color("141c23")) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Color(accent, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.shadow_size = 12
	style.shadow_color = Color(accent, 0.07)
	return style

func apply_mood(villain: String) -> void:
	var palette: Dictionary = {"system_protocol": [Color("00e5ff"), Color("00ff66")], "vader": [Color("d90429"), Color("f06779")], "thanos": [Color("7b2cbf"), Color("ffb703")], "joker": [Color("38b000"), Color("9d4edd")], "voldemort": [Color("00a878"), Color("b1c7bb")]}
	var colors: Array = palette.get(villain, palette.system_protocol)
	mood = colors[0]
	$Tabletop.accent = mood
	$Tabletop.queue_redraw()
	$VillainSilhouette.accent = mood
	$VillainSilhouette.queue_redraw()
	$VillainAura.material.set_shader_parameter("accent", mood)
	for panel in [$PhasePanel, $HeroFrame, $VillainFrame, $ConsolePanel]:
		panel.add_theme_stylebox_override("panel", panel_style(mood))
	$DrawShadow.add_theme_stylebox_override("panel", panel_style(mood, Color("0b1017")))
	$DrawPile.add_theme_stylebox_override("normal", panel_style(mood, Color("14212a")))
	$HeroPower.add_theme_stylebox_override("normal", panel_style(mood, mood.darkened(0.88)))
	$VillainCount.add_theme_color_override("font_color", colors[1])
	$CampaignHUD.add_theme_color_override("font_color", mood.lightened(0.25))
	$ConsoleTitle.add_theme_color_override("font_color", colors[1])
	console_log.add_theme_color_override("default_color", Color("00ff00") if villain == "system_protocol" else colors[1])

func build_pause_menu() -> void:
	pause_overlay = preload("res://ui/pause_menu.gd").new()
	add_child(pause_overlay)

func poll_dialogue() -> void:
	if dialogue_id.is_empty() or $DialogueRequest.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	$DialogueRequest.request(api_url + "/dialogue/" + dialogue_id)

func _on_dialogue_received(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code != 200:
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if data is Dictionary and data.get("id") == dialogue_id and data.get("status") == "ready":
		log_line("> " + str(data.get("text", "")))
		$ConsoleTitle.text = "THE DIRECTOR" if data.get("source") == "ollama" else "VILLAIN BANTER / AI RECONNECTING"
		dialogue_id = ""
		$DialogueTimer.stop()

	elif data is Dictionary and data.get("status") in ["expired", "error"]:
		dialogue_id = ""
		$DialogueTimer.stop()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1:
			manual.open(final_revealed)
		elif event.keycode == KEY_ESCAPE:
			pause_overlay.toggle()

func show_event_callout(event: Dictionary) -> void:
	var action: String = str(event.get("action", ""))
	var value: String = str(event.get("value", ""))
	if action == "UNO":
		ActionBannerOverlay.show_callout("UNO!", str(event.get("actor", "")), Color("ffe179"))
	elif action == "PLAY_CARD":
		var title: String = {"+2": "+2 DRAW!", "Skip": "SKIPPED!", "Reverse": "REVERSED!", "Wild": "WILD > " + str(event.get("color", "")).to_upper()}.get(value, "")
		if not title.is_empty():
			ActionBannerOverlay.show_callout(title, str(event.get("actor", "")).replace("system_protocol", "Director"), get_color_from_string(str(event.get("color", ""))))
	elif action in ["INVASION", "ABILITY"]:
		var villain := str(event.get("actor", ""))
		for enemy in guide.enemies:
			if enemy.id == villain:
				var title := str(enemy.name).to_upper() if action == "INVASION" else str(enemy.power).to_upper()
				var effect: String = {"vader": "DRAW ONE CARD", "thanos": "HALVE THE DRAW PILE", "joker": "TRADE ONE CARD", "voldemort": "DRAW TWO CARDS"}.get(villain, "")
				ActionBannerOverlay.show_callout(title, effect, {"vader": Color("d90429"), "thanos": Color("7b2cbf"), "joker": Color("38b000"), "voldemort": Color("00a878")}.get(villain, Color("00e5ff")))
	elif action == "HERO_ABILITY":
		var hero := hero_info(str(board.players[0].character_id))
		ActionBannerOverlay.show_callout(str(hero.power).to_upper(), str(hero.effect).split(".")[0], Color("00e5ff"))
