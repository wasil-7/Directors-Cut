extends Control

@onready var http_request: HTTPRequest = $HTTPRequest
@onready var console_log: RichTextLabel = $TrashTalkConsole
@onready var glitch_overlay: ColorRect = $VFXLayer/GlitchOverlay
@onready var player_hand: HBoxContainer = $HandScroll/PlayerHand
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
var api_url := "http://127.0.0.1:8000"

func _ready() -> void:
	sounds = preload("res://sfx.gd").new()
	add_child(sounds)
	$Mute.pressed.connect(func():
		sounds.muted = not sounds.muted
		$Mute.text = "SOUND OFF" if sounds.muted else "SOUND ON")
	apply_theme()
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
		submit_turn("PLAY_CARD", pending_wild, str(color_name)))
	color_dialog.canceled.connect(func(): set_locked(false))
	add_child(color_dialog)
	http_request.timeout = 15.0
	http_request.request_completed.connect(_on_ai_response_received)
	$Restart.pressed.connect(func(): send_request("/campaign/start", {}))
	send_request("/campaign/start", {})

func log_line(message: String) -> void:
	if reveal_tween and reveal_tween.is_valid():
		reveal_tween.kill()
	var previous: int = console_log.visible_characters
	if previous < 0:
		previous = console_log.get_total_character_count()
	console_log.append_text(message + "\n")
	if console_log.text.length() > 16000:
		console_log.text = console_log.text.right(12000)
		previous = 0
	var total := console_log.get_total_character_count()
	console_log.visible_characters = previous
	reveal_tween = create_tween()
	reveal_tween.tween_method(func(count: int):
		console_log.visible_characters = count
		console_log.scroll_to_line(maxi(0, console_log.get_line_count() - 1)), previous, total, clampf(float(total - previous) / 100.0, 0.1, 3.0))

func set_locked(value: bool) -> void:
	busy = value
	var ended: bool = board.get("winner_id") != null
	draw_pile.disabled = value or board.is_empty() or ended
	for child in player_hand.get_children():
		child.disabled = value or ended
	$Restart.disabled = value
	$Continue.disabled = value

func send_request(path: String, payload: Dictionary) -> void:
	if busy:
		return
	endpoint = path
	set_locked(true)
	var result := http_request.request(api_url + path, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(payload))
	if result != OK:
		log_line("[ERROR] Cannot send request. Start the backend and retry.")
		set_locked(false)

func _on_draw_pile_pressed() -> void:
	submit_turn("Draw")

func _on_card_played(card_data: Dictionary) -> void:
	if busy:
		return
	var top: Dictionary = board.get("top_card", {})
	if card_data.card_type == "wild":
		pending_wild = str(card_data.id)
		set_locked(true)
		color_dialog.popup_centered(Vector2i(620, 160))
		return
	if card_data.color != (board.get("active_color") if board.get("active_color") != null else top.get("color")) and card_data.value != top.get("value"):
		log_line("[SYSTEM] Match the color or value.")
		return
	submit_turn("PLAY_CARD", str(card_data.id))

func submit_turn(action: String, card_id: String = "", chosen_color: String = "") -> void:
	if busy or board.is_empty() or board.get("winner_id") != null:
		return
	send_request("/game/evaluate_turn", {"game_state": board, "campaign": campaign, "action": action, "card_id": card_id, "chosen_color": chosen_color})

func _on_ai_response_received(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		log_line("[ERROR] Backend unavailable or rejected turn (%s). Your board is preserved; retry. %s" % [response_code, body.get_string_from_utf8().left(180)])
		set_locked(false)
		return
	var response = JSON.parse_string(body.get_string_from_utf8())
	if not response is Dictionary or not response.get("game_state") is Dictionary:
		log_line("[ERROR] Invalid backend response; retry.")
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
		sounds.play({"Draw": "draw", "PLAY_CARD": "play", "INVASION": "invasion", "ABILITY": "ability"}.get(effect, "play"))
		log_line("[%s] %s %s" % [event.get("actor", "SYSTEM"), event.get("action", ""), event.get("card", "")])
	if response.get("event") == "INVASION_TRIGGERED":
		trigger_invasion_cinematic(str(response.get("villain", "system_protocol")))
	if response.has("taunt"):
		log_line("> " + str(response.taunt))
	var accent: Color = {"thanos": Color("cb9dff"), "vader": Color("ff526e"), "joker": Color("48e5ab"), "voldemort": Color("8aff80")}.get(board.active_villain, Color("4ca5ff"))
	console_log.add_theme_color_override("default_color", accent)
	$VillainCount.add_theme_color_override("font_color", accent)
	$VillainPortrait.accent = accent
	$VillainPortrait.queue_redraw()
	render_board()
	if board.get("winner_id") != null:
		show_match_result()

func render_board() -> void:
	for child in player_hand.get_children():
		player_hand.remove_child(child)
		child.queue_free()
	for card in board.players[0].cards:
		var button := Button.new()
		button.text = str(card.color).to_upper() + "\n\n" + str(card.value)
		button.custom_minimum_size = Vector2(140, 180)
		button.add_theme_stylebox_override("normal", card_style(str(card.color)))
		var hover := card_style(str(card.color))
		hover.bg_color = hover.bg_color.lightened(0.12)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", hover)
		button.pivot_offset = Vector2(70, 90)
		button.mouse_entered.connect(func(): create_tween().tween_property(button, "modulate", Color(1.2, 1.2, 1.2), 0.12))
		button.mouse_exited.connect(func(): create_tween().tween_property(button, "modulate", Color.WHITE, 0.12))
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
	$CampaignHUD.text = "PHASE %d / 3     MATCH %d / 3     INVASION RISK %d%%     DIFFICULTY %.2f" % [campaign.get("current_phase", 1), campaign.get("game_number_in_phase", 1), int(risk * 100), campaign.get("difficulty_modifier", 1.0)]
	$Status.text = "Your turn" if board.get("winner_id") == null else "Match ended: " + str(board.winner_id)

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

func trigger_invasion_cinematic(_villain_id: String) -> void:
	var mat := glitch_overlay.material as ShaderMaterial
	var tween := create_tween()
	tween.tween_property(mat, "shader_parameter/glitch_intensity", 1.0, 0.1)
	tween.tween_property(mat, "shader_parameter/glitch_intensity", 0.0, 0.6)

func show_match_result() -> void:
	var victory: bool = board.winner_id == board.players[0].id
	sounds.play("victory" if victory else "defeat")
	match_dialog.title = "CAMPAIGN COMPLETE" if campaign.get("completed", false) else ("VICTORY" if victory else "DEFEAT")
	match_dialog.dialog_text = "Nine matches won. The final cut is yours." if campaign.get("completed", false) else ("Choose your next modifier to continue." if victory else "The director has taken this cut. Start a new campaign.")
	match_dialog.get_ok_button().text = "NEXT MATCH" if campaign.get("awaiting_choice", false) else "NEW CAMPAIGN"
	match_dialog.get_cancel_button().text = "VIEW BOARD"
	match_dialog.popup_centered(Vector2i(720, 200))

func _on_match_continue() -> void:
	if campaign.get("awaiting_choice", false):
		show_intermission()
	else:
		send_request("/campaign/start", {})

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
