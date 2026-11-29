extends CanvasLayer
const UI = preload("res://ui/ui_kit.gd")
signal engaged
var overlay: Control
var portrait: Control
var phase_title: Label
var hero_title: Label
var power_name: Label
var explanation: Label
var tactic: Label

func _ready() -> void:
	layer = 50
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.theme = UI.theme()
	add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.05, 0.96)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(shade)
	var card := PanelContainer.new()
	card.position = Vector2(390, 245)
	card.size = Vector2(1140, 590)
	card.add_theme_stylebox_override("panel", UI.panel(UI.CYAN))
	overlay.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	card.add_child(column)
	phase_title = UI.label("", 40, UI.CYAN)
	column.add_child(phase_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	column.add_child(row)
	portrait = preload("res://portrait.gd").new()
	portrait.custom_minimum_size = Vector2(230, 310)
	row.add_child(portrait)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 20)
	row.add_child(words)
	hero_title = UI.label("", 32)
	power_name = UI.label("", 30, Color("e9cc83"))
	explanation = UI.label("", 26)
	tactic = UI.label("", 22, Color("7da5b6"))
	for label in [hero_title, power_name, explanation, tactic]:
		words.add_child(label)
	column.add_child(UI.button("ENGAGE", engage, true))
	overlay.hide()

func open(hero: Dictionary, phase: int) -> void:
	phase_title.text = "PHASE %02d / %s" % [phase, ["TACTICAL", "AGGRESSIVE", "RUTHLESS"][phase - 1]]
	hero_title.text = str(hero.name).to_upper()
	power_name.text = str(hero.power)
	explanation.text = str(hero.effect)
	tactic.text = ["Read the table. Save your free power for a useful swing.", "Expect pressure. Your power refreshes each match.", "Finish decisively. The final director is waiting."][phase - 1]
	portrait.set_character(str(hero.id))
	overlay.show()

func engage() -> void:
	overlay.hide()
	engaged.emit()
	SoundManager.play("ui_click")
