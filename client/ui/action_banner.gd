extends CanvasLayer
const UI = preload("res://ui/ui_kit.gd")
signal displayed(text: String)
var queue: Array[Dictionary] = []
var panel: PanelContainer
var headline: Label
var detail: Label
var motion: Tween
var showing := false
var history: Array[String] = []

func _ready() -> void:
	layer = 80
	panel = PanelContainer.new()
	panel.position = Vector2(300, 325)
	panel.size = Vector2(1320, 390)
	panel.pivot_offset = Vector2(660, 195)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(words)
	headline = UI.label("", 100, Color.WHITE)
	headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(headline)
	detail = UI.label("", 30)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(detail)
	panel.hide()

func show_callout(text: String, subtitle: String = "", color: Color = UI.CYAN) -> void:
	if queue.size() < 12:
		queue.append({"text": text, "subtitle": subtitle, "color": color})
	if not showing:
		next()

func next() -> void:
	if queue.is_empty():
		showing = false
		panel.hide()
		return
	showing = true
	var data: Dictionary = queue.pop_front()
	headline.text = data.text
	detail.text = data.subtitle
	panel.add_theme_stylebox_override("panel", UI.panel(data.color, Color("101821")))
	headline.add_theme_color_override("font_color", data.color)
	panel.modulate.a = 0
	panel.scale = Vector2(1.18, 1.18) if GameConfig.values.screen_shake else Vector2.ONE
	panel.show()
	history.append(data.text)
	if history.size() > 30:
		history.pop_front()
	displayed.emit(data.text)
	motion = create_tween()
	motion.set_parallel(true)
	motion.tween_property(panel, "modulate:a", 1.0, 0.12)
	motion.tween_property(panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK)
	motion.chain().tween_interval(0.65)
	motion.chain().tween_property(panel, "modulate:a", 0.0, 0.25)
	motion.finished.connect(next)

func clear() -> void:
	queue.clear()
	if is_instance_valid(motion):
		motion.kill()
	showing = false
	if is_instance_valid(panel):
		panel.hide()
