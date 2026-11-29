extends Window
const UI = preload("res://ui/ui_kit.gd")
var guide: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/guide.json"))
var revealed := false
var content: VBoxContainer
var tabs: HBoxContainer
var current_tab := "GAME RULES"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var stack := UI.window_content(self, "Rules Codex")
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	stack.add_child(tabs)
	for tab_name in ["GAME RULES", "CHARACTERS", "PHASES & INVASIONS", "ENEMIES"]:
		tabs.add_child(UI.button(tab_name, show_tab.bind(tab_name)))
	content = UI.scroll_stack(stack)
	stack.add_child(UI.button("BACK", hide))
	show_tab(current_tab)
	hide()

func open(final_revealed: bool = false) -> void:
	revealed = final_revealed
	show_tab(current_tab)
	popup_centered_clamped(Vector2i(1580, 950), 0.95)

func tile(parent: Node, heading: String, body: String, accent: Color = UI.CYAN) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UI.panel(Color(accent, 0.5)))
	parent.add_child(card)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 10)
	card.add_child(words)
	words.add_child(UI.label(heading, 29, accent))
	words.add_child(UI.label(body, 23))
	return card

func grid(columns: int = 2) -> GridContainer:
	var result := GridContainer.new()
	result.columns = columns
	result.add_theme_constant_override("h_separation", 18)
	result.add_theme_constant_override("v_separation", 18)
	content.add_child(result)
	return result

func character(parent: Node, entry: Dictionary, enemy: bool) -> void:
	var locked: bool = entry.get("secret", false) and not revealed
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(650, 235)
	card.add_theme_stylebox_override("panel", UI.panel())
	parent.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	card.add_child(row)
	var portrait := preload("res://portrait.gd").new()
	portrait.character_id = "hidden" if locked else str(entry.id)
	portrait.custom_minimum_size = Vector2(140, 190)
	row.add_child(portrait)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 10)
	row.add_child(words)
	words.add_child(UI.label("??? / HIDDEN DIRECTOR" if locked else str(entry.name).to_upper(), 28, UI.CYAN))
	if locked:
		words.add_child(UI.label("Reach the final encounter to reveal this enemy.", 23))
		return
	words.add_child(UI.label(str(entry.power), 24, Color("e9cc83")))
	words.add_child(UI.label(str(entry.effect), 22))
	if enemy:
		var brain := "EXPECTIMAX" if entry.id in ["vader", "joker"] else "MINIMAX"
		var theme_name: String = {"system_protocol": "TACTICAL CYAN", "vader": "IMPERIAL CRIMSON", "thanos": "INFINITY PURPLE", "joker": "ACID GREEN", "voldemort": "DARK EMERALD"}.get(entry.id, "")
		words.add_child(UI.label(brain + " / " + theme_name, 17, Color("829dab")))

func show_tab(tab_name: String) -> void:
	current_tab = {"QUICK START": "GAME RULES", "HEROES": "CHARACTERS", "CAMPAIGN": "PHASES & INVASIONS"}.get(tab_name, tab_name)
	UI.clear(content)
	for button in tabs.get_children():
		button.modulate = UI.CYAN if button.text == current_tab else Color.WHITE
	match current_tab:
		"GAME RULES":
			var basics := grid(3)
			tile(basics, "MATCH", "Same color or symbol. Empty your hand to win.")
			tile(basics, "DRAW", "Take one card. Your turn ends.")
			tile(basics, "POWER", "One free hero power every match.")
			var actions := grid(2)
			tile(actions, "+2", "Enemy draws two. Play again.", Color("ffb45a"))
			tile(actions, "SKIP / REVERSE", "Play again in this two-player duel.")
			tile(actions, "WILD", "Choose the next active color.", Color("b98cf2"))
			tile(actions, "UNO!", "One card left. Finish it before your rival!", Color("ffe179"))
			tile(content, "THREE HEARTS", "A defeat costs one heart. Retry keeps your wins; zero hearts ends the run.")
			tile(content, "THE TIME CUT", "At the turn limit, fewer cards wins. A tied hand favors you.")
		"CHARACTERS":
			content.add_child(UI.label("ONCE PER MATCH / FREE ACTION", 21, UI.CYAN))
			var heroes := grid()
			for entry in guide.heroes:
				character(heroes, entry, false)
		"PHASES & INVASIONS":
			var phases := grid(3)
			for i in range(3):
				tile(phases, "%02d / %s" % [i + 1, ["TACTICAL", "AGGRESSIVE", "RUTHLESS"][i]], "%d%% per eligible action\n3 matches / %d random invasions max\n%d-turn time cut" % [[15, 35, 85][i], i + 1, [24, 28, 32][i]])
			var notes := grid()
			tile(notes, "SAFE OPENING", "Random invasions wait for four resolved turns.")
			tile(notes, "SPOTLIGHT / C", "Forced encounters ignore safety and the normal phase cap.")
			tile(notes, "ONE INVADER", "An invader stays for the match. Powers: once in Phase 1; twice later, ten turns apart.")
			tile(notes, "THE FINAL CUT", "The last match guarantees the hidden director.")
			tile(content, "BETWEEN MATCHES", "A: fewer cards, sharper enemy. B: easier search. C: forced invasion, larger enemy hand.")
		"ENEMIES":
			var enemies := grid()
			for entry in guide.enemies:
				character(enemies, entry, true)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		hide()
