extends CanvasLayer
## Yük memurunun iş listesi.

const UI = preload("res://scripts/ui.gd")
const Loads = preload("res://scripts/loads.gd")

signal picked(index: int)
signal closed

var is_open := false
var day
var _root: Control
var _shown := 0
var _mouse_before := Input.MOUSE_MODE_VISIBLE


func setup(the_day) -> void:
	day = the_day
	layer = 5


func open() -> void:
	if is_open:
		return
	is_open = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()


func _print() -> int:
	return hash([day.freight.offers, day.train.cargo, day.freight.why_not()])


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_shown = _print()
	var train = day.train
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var box := UI.vbox(UI.panel(center, UI.PAPER, UI.INK, 20), 8)
	UI.label(box, "YÜK İŞLERİ", 26, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box)
	var why: String = day.freight.why_not()
	var heavy: int = train.weight()
	var pull := Loads.pull(train.owned)
	UI.text(box, why if why != "" else "Tren şu an %d ton, lokomotif %d ton çeker. Vaktinde ve sağlam götürürsen parası trenin kasasına girer." % [heavy, pull], 17, UI.RED_INK if why != "" else UI.INK, 700)
	if day.freight.offers.is_empty():
		UI.text(box, "Bu durakta iş kalmadı.", 18, UI.INK, 700)
	for i in day.freight.offers.size():
		var offer: Dictionary = day.freight.offers[i]
		var row := UI.hbox(UI.panel(box, Color(0.97, 0.93, 0.82), Color.TRANSPARENT, 10), 14)
		var side := UI.vbox(row, 1)
		side.custom_minimum_size = Vector2(500, 0)
		UI.label(side, "%s → %s" % [offer["name"], offer["place"]], 20, UI.INK)
		var after: int = heavy + int(offer["weight"])
		UI.label(side, "%d ton%s" % [offer["weight"], "   •   kırılır, çarpma" if offer["fragile"] else ""], 16, UI.INK)
		if train.has_wagon("yuk"):
			UI.label(side, "Yüklersek tren %d ton olur%s" % [after, "" if after <= pull else ": %d ton fazla, ağır gideriz" % (after - pull)], 15, Color(0.1, 0.38, 0.14) if after <= pull else UI.RED_INK)
		var b := UI.button(row, "Al: %d kr" % offer["pay"], func(): picked.emit(i), Color(0.1, 0.38, 0.16))
		b.disabled = why != ""
	UI.button(box, "E   Kapat", close, Color(0.28, 0.2, 0.12))


func update() -> void:
	if is_open and _print() != _shown:
		_build()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit()
