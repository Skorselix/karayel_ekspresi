extends CanvasLayer
## Kabindeki mikrofon: vagonlardaki megafonlara anons yapar.

const UI = preload("res://scripts/ui.gd")
const War = preload("res://scripts/war.gd")
const WHEN := ["pusuda, silah sesinde", "bomba, buz ya da çarpmadan önce", "tehlike bitince"]

signal said(index: int)
signal closed

var is_open := false
var _root: Control
var _mouse_before := Input.MOUSE_MODE_VISIBLE


func setup(_day) -> void:
	layer = 5


func open() -> void:
	if is_open:
		return
	is_open = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var box := UI.vbox(UI.panel(center, UI.DARK, Color(0.7, 0.53, 0.2), 16), 10)
	UI.label(box, "MEGAFON ANONSU", 24, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	for i in War.SAYS.size():
		var b := UI.button(box, "%d   “%s”" % [i + 1, War.SAYS[i][1]], pick.bind(i), [Color(0.5, 0.12, 0.08), Color(0.42, 0.3, 0.1), Color(0.1, 0.35, 0.16)][i])
		b.custom_minimum_size = Vector2(520, 52)
		UI.label(box, WHEN[i], 14, Color(0.72, 0.7, 0.64), HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(box, "E: kapat", 15, Color(0.7, 0.7, 0.7), HORIZONTAL_ALIGNMENT_CENTER)


func pick(index: int) -> void:
	close()
	said.emit(index)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit()
