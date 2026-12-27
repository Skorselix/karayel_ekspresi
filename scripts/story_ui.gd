extends CanvasLayer
## Konuşma penceresi: solda yüz, sağda söz, altta seçenekler (fareyle ya da 1-2-3 ile).

const UI = preload("res://scripts/ui.gd")
const Draw = preload("res://scripts/drawings.gd")

signal picked(index: int)
signal closed

var is_open := false
var choices: Array = []
var _root: Control
var _mouse_before := Input.MOUSE_MODE_VISIBLE


func setup(_day) -> void:
	layer = 5


## data: {title, text, look, choices, name}
func open(data: Dictionary) -> void:
	if is_open:
		close()
	is_open = true
	choices = data["choices"]
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var sheet := UI.panel(_root, UI.PAPER, Color(0.35, 0.22, 0.1), 20)
	sheet.anchor_left = 0.5
	sheet.anchor_right = 0.5
	sheet.anchor_top = 1.0
	sheet.anchor_bottom = 1.0
	sheet.offset_left = -390
	sheet.offset_right = 390
	sheet.offset_bottom = -26
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box := UI.vbox(sheet, 10)
	UI.label(box, data["title"], 23, Color(0.45, 0.08, 0.05), HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box)
	var row := UI.hbox(box, 18)
	var look: Dictionary = data.get("look", {})
	for key: String in ["hair", "skin", "mark"]:      # internetten gelince ondalık olur
		if look.has(key):
			look[key] = int(look[key])
	if not look.is_empty():
		var frame := UI.panel(row, Color(0.8, 0.72, 0.55), Color(0.35, 0.22, 0.1), 6)
		frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		frame.add_child(Draw.Portrait.new(look))
	var words := UI.text(row, data["text"], 19, UI.INK, 590 if not look.is_empty() else 720)
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := UI.vbox(box, 7)
	for i in choices.size():
		UI.button(list, "%d   %s" % [i + 1, choices[i]], pick.bind(i))


func pick(index: int) -> void:
	if is_open and index >= 0 and index < choices.size():
		close()
		picked.emit(index)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit()
