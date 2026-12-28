extends CanvasLayer
## Otel resepsiyonunda valiz kontrolü: içindeki değerli eşyalar ve kayıtlı eserler defteri.

const UI = preload("res://scripts/ui.gd")
const Hotel = preload("res://scripts/hotel.gd")

signal decided(id: int, index: int)
signal closed

var is_open := false
var data := {}
var chosen := -1
var _root: Control
var _case: Case
var _info: Label
var _flag: Button
var _mouse_before := Input.MOUSE_MODE_VISIBLE


class Case extends Control:
	var ui

	func spot(i: int) -> Vector2:
		return Vector2(130 + (i % 3) * 165, 120 + (i / 3) * 190)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			for i in ui.data["items"].size():
				if Rect2(spot(i) - Vector2(78, 88), Vector2(156, 176)).has_point(event.position):
					ui.choose(i)
			accept_event()

	func _draw() -> void:
		draw_rect(Rect2(0, 0, 590, 430), Color(0.4, 0.22, 0.1))
		draw_rect(Rect2(0, 0, 590, 430), Color(0.2, 0.1, 0.05), false, 6.0)
		draw_rect(Rect2(18, 18, 554, 394), Color(0.42, 0.08, 0.12))
		for x in 10:
			for y in 7:
				draw_circle(Vector2(46 + x * 56, 44 + y * 58), 3, Color(0.33, 0.05, 0.08))
		var font := get_theme_default_font()
		for i in ui.data["items"].size():
			var item: Array = ui.data["items"][i]
			var at := spot(i)
			draw_rect(Rect2(at - Vector2(72, 82), Vector2(144, 164)), Color(0.55, 0.14, 0.18) if ui.chosen != i else Color(0.7, 0.45, 0.15))
			treasure(self, str(item[0]), at - Vector2(0, 18))
			draw_string(font, at + Vector2(-70, 58), Hotel._title(str(item[0])), HORIZONTAL_ALIGNMENT_CENTER, 140, 14, Color(1.0, 0.95, 0.8))
			var no := int(item[2])
			if no > 0:      # kayıt kâğıdı
				draw_set_transform(at + Vector2(46, -58), 0.12)
				draw_rect(Rect2(-24, -14, 48, 28), Color(0.95, 0.91, 0.76))
				draw_string(font, Vector2(-21, 6), "No %d" % no, HORIZONTAL_ALIGNMENT_CENTER, 42, 12, Color(0.5, 0.08, 0.05))
				draw_set_transform(Vector2.ZERO)

	static func treasure(c: CanvasItem, kind: String, at: Vector2) -> void:
		var gold := Color(0.9, 0.7, 0.24)
		var font := ThemeDB.fallback_font
		c.draw_set_transform(at, 0.0)
		match kind:
			"kolye":
				for i in 15:
					var p := Vector2.from_angle(0.25 + i * (PI - 0.5) / 14.0) * Vector2(44, 50) + Vector2(0, -22)
					c.draw_circle(p, 6.5, Color(0.95, 0.93, 0.9))
					c.draw_circle(p - Vector2(2, 2), 2, Color.WHITE)
				c.draw_circle(Vector2(0, 34), 10, gold)
				c.draw_circle(Vector2(0, 34), 6, Color(0.1, 0.35, 0.7))
			"yuzuk", "mucevher":
				c.draw_arc(Vector2(0, 14), 26, 0, TAU, 34, gold, 8.0, true)
				c.draw_colored_polygon(PackedVector2Array([Vector2(-17, -24), Vector2(17, -24), Vector2(25, -14), Vector2(0, 8), Vector2(-25, -14)]), Color(0.75, 0.92, 1.0) if kind == "yuzuk" else Color(0.85, 0.08, 0.2))
				c.draw_line(Vector2(-25, -14), Vector2(25, -14), Color(1, 1, 1, 0.8), 2.0)
				c.draw_line(Vector2(-8, -24), Vector2(0, 8), Color(1, 1, 1, 0.6), 1.5)
			"para":
				for i in 4:
					c.draw_rect(Rect2(-50 + i * 3, -14 - i * 8, 94, 46), Color(0.72, 0.78, 0.62).darkened(0.05 * (3 - i)))
					c.draw_rect(Rect2(-50 + i * 3, -14 - i * 8, 94, 46), Color(0.25, 0.35, 0.2), false, 2.0)
				c.draw_circle(Vector2(6, -15), 13, Color(0.5, 0.6, 0.42))
				c.draw_rect(Rect2(-8, -40, 14, 48), Color(0.75, 0.25, 0.15, 0.85))
			"saat":
				c.draw_circle(Vector2(0, 8), 32, gold)
				c.draw_circle(Vector2(0, 8), 26, Color(0.97, 0.95, 0.88))
				for i in 12:
					c.draw_line(Vector2(0, 8) + Vector2.from_angle(i * TAU / 12.0) * 20, Vector2(0, 8) + Vector2.from_angle(i * TAU / 12.0) * 24, Color(0.1, 0.1, 0.1), 2.0)
				c.draw_line(Vector2(0, 8), Vector2(0, -9), Color(0.1, 0.1, 0.1), 3.0)
				c.draw_line(Vector2(0, 8), Vector2(12, 14), Color(0.1, 0.1, 0.1), 3.0)
				c.draw_circle(Vector2(0, -28), 6, gold)
				c.draw_arc(Vector2(26, -34), 24, PI * 0.7, PI * 1.9, 20, gold, 4.0, true)
			"cek":
				c.draw_rect(Rect2(-56, -26, 112, 56), Color(0.9, 0.87, 0.74))
				c.draw_rect(Rect2(-52, -22, 104, 48), Color(0.35, 0.3, 0.5), false, 2.0)
				c.draw_string(font, Vector2(-48, -6), "BANK-I OSMANİ", HORIZONTAL_ALIGNMENT_LEFT, 96, 11, Color(0.3, 0.1, 0.1))
				c.draw_line(Vector2(-46, 8), Vector2(20, 8), Color(0.3, 0.3, 0.35), 1.5)
				c.draw_polyline(PackedVector2Array([Vector2(4, 20), Vector2(14, 12), Vector2(20, 22), Vector2(30, 12), Vector2(44, 19)]), Color(0.1, 0.15, 0.5), 2.0, true)
			"kurk":
				for i in 13:
					c.draw_circle(Vector2.from_angle(i * TAU / 13.0) * Vector2(38, 26), 13, Color(0.32, 0.2, 0.12).lightened(0.05 * (i % 3)))
				c.draw_circle(Vector2.ZERO, 26, Color(0.27, 0.16, 0.1))
			"kitap":
				c.draw_rect(Rect2(-32, -40, 64, 80), Color(0.2, 0.28, 0.42))
				c.draw_rect(Rect2(-26, -34, 52, 68), gold, false, 2.0)
				c.draw_line(Vector2(-24, -40), Vector2(-24, 40), Color(0.12, 0.17, 0.28), 4.0)
			"altin", "sikke":
				var metal := gold if kind == "altin" else Color(0.62, 0.55, 0.38)
				for i in 10:
					var p := Vector2.from_angle(i * 2.4) * (8.0 + 4.2 * i) * Vector2(1.1, 0.8)
					c.draw_circle(p + Vector2(2, 3), 14, metal.darkened(0.5))
					c.draw_circle(p, 14, metal if kind == "altin" else metal.darkened(0.06 * (i % 3)))
					c.draw_arc(p, 10, 0.0, TAU if kind == "altin" else 4.5, 18, metal.darkened(0.35), 2.0)
			"eser":
				var stone := Color(0.86, 0.84, 0.78)
				c.draw_colored_polygon(PackedVector2Array([Vector2(-32, 48), Vector2(-20, 20), Vector2(20, 20), Vector2(32, 48)]), stone.darkened(0.12))
				c.draw_circle(Vector2(0, -8), 32, stone)
				for i in 9:
					c.draw_circle(Vector2.from_angle(PI + i * PI / 8.0) * 31 + Vector2(0, -10), 9, stone.darkened(0.16 if i % 2 else 0.06))
				for x: float in [-11.0, 11.0]:
					c.draw_arc(Vector2(x, -8), 6, PI, TAU, 10, stone.darkened(0.45), 2.5)
				c.draw_line(Vector2(0, -8), Vector2(-4, 8), stone.darkened(0.3), 3.0)
				c.draw_line(Vector2(-8, 14), Vector2(8, 14), stone.darkened(0.45), 2.5)
			"yazma":
				c.draw_rect(Rect2(-50, -36, 100, 74), Color(0.35, 0.1, 0.07))
				c.draw_rect(Rect2(-45, -31, 90, 64), gold, false, 3.0)
				c.draw_colored_polygon(PackedVector2Array([Vector2(0, -24), Vector2(17, 0), Vector2(0, 24), Vector2(-17, 0)]), gold)
			"seker":
				for i in 3:
					var x := -34.0 + i * 34.0
					c.draw_colored_polygon(PackedVector2Array([Vector2(x - 16, 34), Vector2(x - 6, -30), Vector2(x + 6, -30), Vector2(x + 16, 34)]), Color(0.95, 0.95, 0.93))
			"silah":
				c.draw_rect(Rect2(-48, -20, 78, 16), Color(0.12, 0.13, 0.15))
				c.draw_circle(Vector2(8, -8), 14, Color(0.2, 0.21, 0.24))
				c.draw_colored_polygon(PackedVector2Array([Vector2(16, -10), Vector2(36, -14), Vector2(52, 36), Vector2(32, 42)]), Color(0.36, 0.19, 0.08))
		c.draw_set_transform(Vector2.ZERO)


func setup(_day) -> void:
	layer = 5


func open(the_data: Dictionary) -> void:
	if is_open:
		return
	is_open = true
	data = the_data
	chosen = -1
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
	UI.label(box, "EMANET KONTROLÜ — %s   bilet %d" % [UI.upper(str(data["name"])), int(data["ticket"])], 22, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	var row := UI.hbox(box, 16)
	_case = Case.new()
	_case.ui = self
	_case.custom_minimum_size = Vector2(590, 430)
	row.add_child(_case)
	var page := UI.panel(row, UI.PAPER, Color(0.35, 0.22, 0.1), 14)
	var book := UI.vbox(page, 7)
	UI.label(book, "KAYITLI ESERLER", 19, Color(0.45, 0.08, 0.05), HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(book, "Müze-i Hümayun defteri", 13, Color(0.35, 0.28, 0.2), HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(book)
	for line: Array in data["list"]:
		UI.label(book, "No %d   %s" % [int(line[0]), line[1]], 17, UI.INK)
	UI.rule(book)
	UI.text(book, "Eski eserin (mermer baş, sikke, yazma) kaydı olmalı. Kâğıdı yoksa ya da numarası bu defterde yoksa kaçaktır.", 14, Color(0.35, 0.28, 0.2), 230)
	_info = UI.label(box, "Şüphelendiğin eşyaya tıkla.", 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var foot := UI.hbox(box, 14)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.button(foot, "1   Valizi kapat, dolabına götür", decide.bind(-2), Color(0.14, 0.36, 0.2)).custom_minimum_size = Vector2(320, 42)
	_flag = UI.button(foot, "2   Bu kayıtsız! Sahibine soracağım", accuse, Color(0.5, 0.16, 0.08))
	_flag.custom_minimum_size = Vector2(340, 42)
	_flag.disabled = true
	UI.label(box, "E: şimdilik kapat", 14, Color(0.7, 0.7, 0.7), HORIZONTAL_ALIGNMENT_CENTER)


func choose(i: int) -> void:
	chosen = i
	var item: Array = data["items"][i]
	var no := int(item[2])
	_info.text = Hotel._title(str(item[0])) + ("   " + str(item[1]) if str(item[1]) != "" else "") + ("   Kayıt no %d" % no if no > 0 else ("   Kaydı ya da faturası yok" if no == 0 else ""))
	_flag.disabled = false
	_case.queue_redraw()


func accuse() -> void:
	if chosen >= 0:
		decide(chosen)


func decide(index: int) -> void:
	if not is_open:
		return
	var id := int(data["id"])
	close()
	decided.emit(id, index)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit()
