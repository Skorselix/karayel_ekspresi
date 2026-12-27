extends CanvasLayer
## Fener ampulü değiştirme: vidaları sök, camı çıkar, yanık ampulü al, yenisini tak, camı kapat, vidala.

const UI = preload("res://scripts/ui.gd")

const CENTER := Vector2(300, 260)
const GLASS_REST := Vector2(640, 380)
const NEW_REST := Vector2(640, 170)
const BIN := Vector2(90, 440)
const TURNS := 3                 # her vida kaç tık
const STEPS := ["Dört vidayı sök: her birine üç kez tıkla", "Camı tut, sağ alttaki beze sürükle",
		"Yanık ampulü tut, sol alttaki kovaya at", "Yeni ampulü duyun içine sürükle",
		"Camı yerine sürükle", "Dört vidayı sık: her birine üç kez tıkla"]

signal finished
signal closed

var is_open := false
var step := 0
var screws := [0, 0, 0, 0]       # kaç tur söküldü
var glass := CENTER
var old_bulb := CENTER
var new_bulb := NEW_REST

var _held := ""
var _board: Control
var _root: Control
var _label: Label
var _mouse_before := Input.MOUSE_MODE_VISIBLE


class Board extends Control:
	var ui

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			ui.pointer(event.position, event.pressed)
			accept_event()
		elif event is InputEventMouseMotion:
			ui.drag(event.position)

	func _bulb(at: Vector2, dead: bool) -> void:
		draw_circle(at, 40, Color(0.22, 0.2, 0.18) if dead else Color(1.0, 0.94, 0.68))
		draw_arc(at, 40, 0, TAU, 40, Color(0.1, 0.08, 0.05), 2.5, true)
		draw_rect(Rect2(at + Vector2(-15, 34), Vector2(30, 30)), Color(0.72, 0.56, 0.25))
		for i in 3:
			draw_line(at + Vector2(-15, 42 + i * 8), at + Vector2(15, 39 + i * 8), Color(0.35, 0.25, 0.08), 2.0)
		var wire := Color(0.05, 0.05, 0.05) if dead else Color(0.9, 0.5, 0.05)
		draw_polyline(PackedVector2Array([at + Vector2(-9, 30), at + Vector2(-13, -4), at + Vector2(-5, -14), at + Vector2(0, -2),
				at + Vector2(5, -14), at + Vector2(13, -4), at + Vector2(9, 30)]), wire, 2.5, true)
		if dead:
			draw_line(at + Vector2(-22, -20), at + Vector2(4, 8), Color(0.6, 0.6, 0.6), 2.0)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.1, 0.11))
		draw_rect(Rect2(GLASS_REST - Vector2(120, 105), Vector2(230, 200)), Color(0.32, 0.27, 0.2))      # bez
		draw_rect(Rect2(BIN - Vector2(55, 45), Vector2(110, 90)), Color(0.28, 0.29, 0.31))               # kova
		draw_string(get_theme_default_font(), BIN + Vector2(-28, 62), "KOVA", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.8, 0.8, 0.8))
		draw_circle(CENTER, 168, Color(0.7, 0.53, 0.2))
		draw_circle(CENTER, 142, Color(0.09, 0.09, 0.1))
		draw_circle(CENTER, 126, Color(0.55, 0.56, 0.58))
		draw_circle(CENTER, 96, Color(0.42, 0.43, 0.46))
		draw_circle(CENTER + Vector2(0, 52), 24, Color(0.15, 0.13, 0.1))      # duy
		if ui.step <= 2 or ui.old_bulb.distance_to(BIN) > 5.0:
			_bulb(ui.old_bulb, true)
		_bulb(ui.new_bulb, false)
		draw_circle(ui.glass, 132, Color(0.65, 0.8, 0.9, 0.3))
		draw_arc(ui.glass, 132, 0, TAU, 64, Color(0.8, 0.9, 1.0, 0.7), 4.0, true)
		draw_line(ui.glass + Vector2(-70, -60), ui.glass + Vector2(-30, -95), Color(1, 1, 1, 0.5), 5.0)
		for i in 4:
			var at: Vector2 = ui.screw_at(i)
			var out: float = ui.screws[i] / float(TURNS)
			draw_circle(at, 13.0 + out * 5.0, Color(0.75, 0.76, 0.8) if out < 1.0 else Color(0.2, 0.18, 0.12))
			if out < 1.0:
				var a := out * 5.0
				draw_line(at - Vector2(cos(a), sin(a)) * 9.0, at + Vector2(cos(a), sin(a)) * 9.0, Color(0.15, 0.15, 0.15), 3.5)


func setup(_day) -> void:
	layer = 5


func screw_at(i: int) -> Vector2:
	return CENTER + Vector2(cos(PI / 4 + i * PI / 2), sin(PI / 4 + i * PI / 2)) * 155.0


func open() -> void:
	if is_open:
		return
	is_open = true
	step = 0
	screws = [0, 0, 0, 0]
	glass = CENTER
	old_bulb = CENTER
	new_bulb = NEW_REST
	_held = ""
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
	var sheet := UI.panel(center, UI.DARK, Color(0.7, 0.53, 0.2), 16)
	var box := UI.vbox(sheet, 10)
	UI.label(box, "BÜYÜK FENER — AMPUL DEĞİŞİMİ", 22, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	_label = UI.label(box, "", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_board = Board.new()
	_board.ui = self
	_board.custom_minimum_size = Vector2(780, 510)
	box.add_child(_board)
	UI.label(box, "E: vazgeç", 15, Color(0.7, 0.7, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	_show()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit()


func _show() -> void:
	_label.text = "%d/6   %s" % [step + 1, STEPS[step]]
	_board.queue_redraw()


func pointer(at: Vector2, down: bool) -> void:
	if not is_open:
		return
	if not down:
		_drop()
		return
	match step:
		0, 5:
			for i in 4:
				if at.distance_to(screw_at(i)) < 26.0:
					screws[i] = clampi(screws[i] + (1 if step == 0 else -1), 0, TURNS)
			if screws.all(func(n): return n == (TURNS if step == 0 else 0)):
				_next()
				return
		1, 4:
			if at.distance_to(glass) < 132.0:
				_held = "glass"
		2:
			if at.distance_to(old_bulb) < 60.0:
				_held = "old"
		3:
			if at.distance_to(new_bulb) < 60.0:
				_held = "new"
	_show()


func drag(at: Vector2) -> void:
	match _held:
		"glass":
			glass = at
		"old":
			old_bulb = at
		"new":
			new_bulb = at
	if _held != "":
		_board.queue_redraw()


func _drop() -> void:
	var held := _held
	_held = ""
	match held:
		"glass":
			if step == 1:
				if glass.distance_to(CENTER) > 190.0:
					glass = GLASS_REST
					_next()
					return
				glass = CENTER
			elif glass.distance_to(CENTER) < 60.0:
				glass = CENTER
				_next()
				return
			else:
				glass = GLASS_REST
		"old":
			if old_bulb.distance_to(BIN) < 90.0:
				old_bulb = BIN
				_next()
				return
			old_bulb = CENTER
		"new":
			if new_bulb.distance_to(CENTER) < 60.0:
				new_bulb = CENTER
				_next()
				return
			new_bulb = NEW_REST
	_show()


func _next() -> void:
	step += 1
	if step >= STEPS.size():
		close()
		finished.emit()
		return
	_show()
