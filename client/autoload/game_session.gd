extends Node
signal updated

const SAVE_VERSION := 1
var save_path := "user://campaign_save.json"
var selected_character_id := "iron_man"
var is_continuing_campaign := false
var max_lives := 3
var current_lives := 3
var campaign: Dictionary = {}
var board: Dictionary = {}
var question: Dictionary = {}
var briefed_phase := 0
var final_revealed := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_save()

func has_save() -> bool:
	return FileAccess.file_exists(save_path) and not board.is_empty() and not campaign.get("completed", false) and current_lives > 0

func snapshot() -> Dictionary:
	return {"version": SAVE_VERSION, "selected_character_id": selected_character_id, "max_lives": max_lives,
		"current_lives": current_lives, "campaign": campaign, "game_state": board,
		"question": question, "briefed_phase": briefed_phase, "final_revealed": final_revealed}

func save() -> Error:
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(snapshot()))
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path + ".tmp"), ProjectSettings.globalize_path(save_path))

func load_save() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary or data.get("version") != SAVE_VERSION or not data.get("game_state") is Dictionary or not data.get("campaign") is Dictionary:
		return false
	var players = data.game_state.get("players", [])
	if not players is Array or players.size() != 2 or not data.game_state.get("top_card") is Dictionary:
		return false
	selected_character_id = str(data.get("selected_character_id", "iron_man"))
	current_lives = clampi(int(data.get("current_lives", 3)), 0, max_lives)
	campaign = data.campaign
	board = data.game_state
	question = data.get("question", {})
	briefed_phase = int(data.get("briefed_phase", 0))
	final_revealed = bool(data.get("final_revealed", false))
	updated.emit()
	return true

func begin(character: String) -> void:
	selected_character_id = character
	current_lives = max_lives
	campaign = {}
	board = {}
	question = {}
	briefed_phase = 0
	is_continuing_campaign = false
	updated.emit()

func capture(new_board: Dictionary, new_campaign: Dictionary, new_question: Dictionary) -> void:
	board = new_board.duplicate(true)
	campaign = new_campaign.duplicate(true)
	question = new_question.duplicate(true)
	current_lives = int(campaign.get("current_lives", current_lives))
	selected_character_id = str(campaign.get("hero_id", selected_character_id))
	final_revealed = final_revealed or board.get("active_villain") == "voldemort"
	save()
	updated.emit()
