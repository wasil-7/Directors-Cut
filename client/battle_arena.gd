extends Control

@onready var http_request = $HTTPRequest
@onready var console_log = $TrashTalkConsole
@onready var glitch_overlay = $VFXLayer/GlitchOverlay
@onready var player_hand = $PlayerHand

var current_top_card = {"id": "start_1", "name": "Red 5", "color": "Red", "value": "5", "card_type": "standard"}

func _ready():
	http_request.request_completed.connect(_on_ai_response_received)
	deal_starting_hand()

func deal_starting_hand():
	var colors = ["Red", "Blue", "Green", "Yellow"]
	
	for child in player_hand.get_children():
		child.queue_free()
		
	for i in range(7):
		var card_btn = Button.new()
		var c_color = colors[randi() % colors.size()]
		var c_value = str(randi() % 10)
		
		card_btn.text = c_color + "\n" + c_value
		card_btn.custom_minimum_size = Vector2(130, 180)
		
		var style = StyleBoxFlat.new()
		style.bg_color = get_color_from_string(c_color)
		card_btn.add_theme_stylebox_override("normal", style)
		
		var card_data = {
			"id": "h_" + str(i), 
			"name": c_color + " " + c_value, 
			"color": c_color, 
			"value": c_value, 
			"card_type": "standard"
		}
		
		card_btn.set_meta("card_data", card_data)
		var click_callable = Callable(self, "_on_card_played").bind(card_btn, card_data)
		card_btn.pressed.connect(click_callable)
		
		player_hand.add_child(card_btn)

func _on_card_played(btn_node: Button, card_data: Dictionary):
	if card_data["color"] != current_top_card["color"] and card_data["value"] != current_top_card["value"]:
		console_log.text += "\n[SYSTEM] Invalid move."
		return
		
	current_top_card = card_data
	btn_node.queue_free() 
	
	console_log.text += "\n[PLAYER] Played: " + card_data["name"]
	
	var hand_data = []
	for child in player_hand.get_children():
		if child != btn_node and child.has_meta("card_data"):
			hand_data.append(child.get_meta("card_data"))

	var live_payload = {
		"game_state": {
			"game_id": "game_001",
			"top_card": current_top_card,
			"players": [
				{
					"id": "p1", "name": "Human", "character_id": "iron_man", "is_ai": false,
					"cards": hand_data
				},
				{
					"id": "ai", "name": "System", "character_id": "vader", "is_ai": true,
					"cards": [
						{"id": "c2", "name": "Blue 7", "color": "Blue", "value": "7", "card_type": "standard"}
					]
				}
			],
			"current_turn": 2,
			"active_villain": "vader",
			"deck": []
		},
		"campaign": {
			"campaign_id": "camp_001",
			"current_phase": 1,
			"game_number_in_phase": 1,
			"invasions_occurred": 0,
			"difficulty_modifier": 1.0,
			"active_boss_pool": ["thanos", "vader", "joker", "voldemort"]
		}
	}
	
	trigger_ai_turn(live_payload)

func trigger_ai_turn(payload: Dictionary):
	var url = "http://127.0.0.1:8000/game/evaluate_turn"
	var headers = ["Content-Type: application/json"]
	var body = JSON.stringify(payload)
	
	http_request.request(url, headers, HTTPClient.METHOD_POST, body)
	console_log.text += "\n[SYSTEM] Payload sent. Awaiting calculation..."

func _on_ai_response_received(_result, response_code, _headers, body):
	if response_code != 200:
		console_log.text += "\n[ERROR] Server returned code: " + str(response_code)
		console_log.text += "\n[DETAILS] " + body.get_string_from_utf8()
		return
		
	var json = JSON.new()
	var error = json.parse(body.get_string_from_utf8())
	
	if error == OK:
		var response = json.data
		process_ai_action(response)

func process_ai_action(response: Dictionary):
	if response["event"] == "INVASION_TRIGGERED":
		console_log.text += "\n[WARNING] UNAUTHORIZED ACCESS DETECTED!"
		console_log.text += "\n[" + response["villain"].to_upper() + "] " + response["taunt"]
		trigger_invasion_cinematic(response["villain"])
	else:
		var move = response["recommended_move"]
		if typeof(move) == TYPE_STRING and move == "Draw":
			console_log.text += "\n[SYSTEM] Opponent drew a card."
		else:
			console_log.text += "\n[SYSTEM] Opponent plays: " + move["value"]
			
		if response.has("taunt"):
			console_log.text += "\n> " + response["taunt"]

func get_color_from_string(c_str: String) -> Color:
	if c_str == "Red": return Color(0.8, 0.2, 0.2)
	if c_str == "Blue": return Color(0.2, 0.4, 0.8)
	if c_str == "Green": return Color(0.2, 0.8, 0.3)
	if c_str == "Yellow": return Color(0.9, 0.8, 0.2)
	return Color(0.5, 0.5, 0.5)

func trigger_invasion_cinematic(_villain_id: String):
	var mat = glitch_overlay.material as ShaderMaterial
	var tween = create_tween()
	tween.tween_property(mat, "shader_parameter/glitch_intensity", 1.0, 0.1)
	tween.tween_property(mat, "shader_parameter/glitch_intensity", 0.0, 0.6)


func _on_draw_pile_pressed():
	# 1. Generate a new card
	var colors = ["Red", "Blue", "Green", "Yellow"]
	var new_card = {
		"id": "h_" + str(randi()), 
		"name": colors[randi() % 4] + " " + str(randi() % 10), 
		"color": colors[randi() % 4], 
		"value": str(randi() % 10), 
		"card_type": "standard"
	}
	
	# 2. Add it to the UI visually
	var card_btn = Button.new()
	card_btn.text = new_card["name"]
	card_btn.custom_minimum_size = Vector2(130, 180)
	card_btn.set_meta("card_data", new_card)
	var click_callable = Callable(self, "_on_card_played").bind(card_btn, new_card)
	card_btn.pressed.connect(click_callable)
	player_hand.add_child(card_btn)
	
	console_log.text += "\n[PLAYER] Drew a card."
	
	# 3. Notify AI of the "Draw" action
	# We send a payload where the player did not play a card
	var draw_payload = {
		"game_state": {
			"game_id": "game_001",
			"top_card": current_top_card,
			"players": [
				{"id": "p1", "name": "Human", "cards": []}, # Hand updated locally
				{"id": "ai", "name": "System", "cards": []}
			],
			"current_turn": 2,
			"active_villain": "vader"
		},
		"campaign": {"campaign_id": "camp_001"}
	}
	trigger_ai_turn(draw_payload)
