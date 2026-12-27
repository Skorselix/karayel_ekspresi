extends CanvasLayer
## Bar: içki seç, şişelerden çizgiye kadar dök, gerekirse çalkala ya da karıştır.
## İçki bitince finished(içki) yayılır; şişeleri oda sahibi düşer.

const UI = preload("res://scripts/ui.gd")
const Goods = preload("res://scripts/goods.gd")
const SIZE := Vector2(820, 470)
const GOLD := Color(0.86, 0.66, 0.26)
const GLASS := Rect2(150, 70, 170, 330)
const POUR := 0.34               # saniyede dolan pay
const SLACK := 0.07              # çizgiyi bu kadar aşmak sorun değil
const SHAKES := 2600.0           # çalkalamak için farenin gideceği yol (nokta)

signal finished(drink: String)
signal closed

var is_open := false
var day
var drink := ""                  # seçilen içki (boş: liste açık)
var part := 0                    # sıradaki malzeme
var level := 0.0                 # o malzemeden dökülen
var poured: Array = []           # bitenler [malzeme, miktar]
var work := 0.0                  # çalkalama / karıştırma 0..1
var done := false
var hint := ""
var _held := ""
var _mouse := Vector2.ZERO
var _angle := 0.0
var _root: Control
var _box: Control
var _board: Board
var _label: Label
var _end_in := 0.0
var _mouse_before := Input.MOUSE_MODE_VISIBLE


class Board extends Control:
	var ui

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			ui.pointer(event.position, event.pressed)
			accept_event()
		elif event is InputEventMouseMotion:
			ui.drag(event.position)

	func write(text: String, at: Vector2, font_size: int = 16, color: Color = Color(0.9, 0.88, 0.8)) -> void:
		var font := get_theme_default_font()
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, at - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

	func _draw() -> void:
		ui.paint(self)


func setup(the_day) -> void:
	day = the_day
	layer = 5


static func part_name(id: String) -> String:
	return {"su": "SU", "soda": "SODA"}.get(id, id) if not Goods.ITEMS.has(id) or id == "su" else UI.upper(Goods.ITEMS[id]["low"])


## Bu içki için eksik şişe ("" : hepsi var).
func missing(id: String) -> String:
	for p: Array in Goods.DRINKS[id]["parts"]:
		if day.train.count.has(p[0]) and p[0] != "su" and day.train.count[p[0]] <= 0:
			return Goods.ITEMS[p[0]]["low"]
	return ""


func open() -> void:
	if is_open:
		return
	is_open = true
	drink = ""
	done = false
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
	_box = UI.vbox(UI.panel(center, UI.DARK, GOLD, 16), 10)
	_menu()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	_board = null
	Input.mouse_mode = _mouse_before
	closed.emit()


func _menu() -> void:
	UI.label(_box, "BAR", 28, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	var wanted: Array = []
	for person in get_tree().get_nodes_in_group("kisi"):
		var item: String = person.order.get("item", "")
		if item != "" and Goods.DRINKS.has(item):
			wanted.append(item)
	for id: String in Goods.DRINKS:
		var row := UI.hbox(_box, 12)
		var gone := missing(id)
		var b := UI.button(row, Goods.ITEMS[id]["name"], pick.bind(id), Color(0.45, 0.28, 0.06) if wanted.has(id) else Color(0.2, 0.17, 0.14))
		b.custom_minimum_size = Vector2(250, 40)
		b.disabled = gone != ""
		var names := PackedStringArray()
		for p: Array in Goods.DRINKS[id]["parts"]:
			names.append(part_name(p[0]).to_lower() if p[0] in ["su", "soda"] else Goods.ITEMS[p[0]]["low"])
		UI.text(row, " + ".join(names) + ("   (%s bitti)" % gone if gone != "" else ""), 16, Color(0.85, 0.83, 0.75), 300)
		var tag := UI.label(row, "İSTENİYOR ×%d" % wanted.count(id) if wanted.has(id) else "%d kr" % Goods.ITEMS[id]["price"], 16, Color(1.0, 0.85, 0.35), HORIZONTAL_ALIGNMENT_RIGHT)
		tag.custom_minimum_size = Vector2(130, 0)
	UI.label(_box, "E: vazgeç", 15, Color(0.7, 0.7, 0.7), HORIZONTAL_ALIGNMENT_CENTER)


func pick(id: String) -> void:
	if missing(id) != "":
		return
	drink = id
	part = 0
	level = 0.0
	work = 0.0
	poured.clear()
	_held = ""
	for child in _box.get_children():
		child.queue_free()
	UI.label(_box, UI.upper(Goods.ITEMS[id]["name"]), 24, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	_label = UI.label(_box, "", 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_board = Board.new()
	_board.ui = self
	_board.custom_minimum_size = SIZE
	_board.clip_contents = true
	_box.add_child(_board)
	UI.label(_box, "E: vazgeç", 15, Color(0.7, 0.7, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	_say()


func _parts() -> Array:
	return Goods.DRINKS[drink]["parts"]


func _say() -> void:
	if part < _parts().size():
		hint = "%s şişesine basılı tut, çizgiye gelince bırak" % part_name(_parts()[part][0])
	else:
		hint = "Çalkalayıcıyı tut, hızlı hızlı SALLA" if Goods.DRINKS[drink]["finish"] == "calkala" else "Kaşığı tut, bardağın içinde ÇEVİR"


## Şişenin tezgâhtaki yeri.
func bottle_at(i: int) -> Vector2:
	return Vector2(470 + i * 120, 300)


func pointer(at: Vector2, pressed: bool) -> void:
	_mouse = at
	if done:
		return
	if not pressed:
		if _held != "" and part < _parts().size():
			_let_go()
		_held = ""
		return
	if part >= _parts().size():
		_held = "alet"
		_angle = (at - GLASS.get_center()).angle()
		return
	for i in _parts().size():
		if Rect2(bottle_at(i) - Vector2(50, 120), Vector2(100, 220)).has_point(at):
			if i != part:
				hint = "Sıra %s şişesinde" % part_name(_parts()[part][0])
			else:
				_held = _parts()[i][0]


func _let_go() -> void:
	var goal: float = _parts()[part][1]
	if level < goal - SLACK:
		return
	poured.append([_parts()[part][0], minf(level, goal)])
	level = 0.0
	part += 1
	if part >= _parts().size() and Goods.DRINKS[drink]["finish"] == "":
		_finish()
	else:
		_say()


func drag(at: Vector2) -> void:
	var before := _mouse
	_mouse = at
	if done or _held != "alet":
		return
	if Goods.DRINKS[drink]["finish"] == "calkala":
		work += minf(at.distance_to(before), 90.0) / SHAKES
	else:
		var a := (at - GLASS.get_center()).angle()
		work += absf(clampf(wrapf(a - _angle, -PI, PI), -0.6, 0.6)) / (TAU * 3.0)
		_angle = a
	if work >= 1.0:
		_finish()


func _finish() -> void:
	done = true
	_held = ""
	_end_in = 0.6
	hint = "HAZIR!"


func _process(delta: float) -> void:
	if not is_open or drink == "":
		return
	if done:
		_end_in -= delta
		if _end_in <= 0.0:
			var made := drink
			close()
			finished.emit(made)
			return
	elif _held != "" and _held != "alet":
		level += POUR * delta
		if level > float(_parts()[part][1]) + SLACK:      # taştı: bardak boşalır, baştan
			level = 0.0
			part = 0
			poured.clear()
			_held = ""
			hint = "Fazla kaçtı! Bardağı boşalttın, baştan dök"
	_label.text = hint
	_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5) if done else Color.WHITE)
	_board.queue_redraw()


# ---------------------------------------------------------------- çizim

func paint(c: Board) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.1, 0.07, 0.06))
	c.draw_rect(Rect2(0, 400, SIZE.x, 70), Color(0.88, 0.86, 0.82))
	c.draw_rect(Rect2(0, 400, SIZE.x, 6), GOLD)
	for i in 9:
		c.draw_rect(Rect2(20 + i * 90, 20, 70, 370), Color(0.16, 0.1, 0.08))
	var g := GLASS
	if _held == "alet" and Goods.DRINKS[drink]["finish"] == "calkala":
		g.position = _mouse - g.size / 2.0
	# İçki katları (karışınca tek renk)
	var y := g.end.y - 8.0
	var tall := g.size.y - 16.0
	var layers: Array = poured.duplicate()
	if level > 0.0 and part < _parts().size():
		layers.append([_parts()[part][0], level])
	var mixed := Color(0, 0, 0)
	var total := 0.0
	for l: Array in layers:
		mixed += (Goods.LIQUID[l[0]] as Color) * float(l[1])
		total += l[1]
	for l: Array in layers:
		var h: float = tall * float(l[1])
		var color: Color = Goods.LIQUID[l[0]]
		if total > 0.0:
			color = color.lerp(Color(mixed.r / total, mixed.g / total, mixed.b / total), clampf(work, 0.0, 1.0))
		if drink == "k_raki" and layers.size() > 1:      # su değince ağarır
			color = Color(0.94, 0.95, 0.96)
		c.draw_rect(Rect2(g.position.x + 8, y - h, g.size.x - 16, h + 1), Color(color, 0.92))
		y -= h
	for i in 3:
		if Goods.DRINKS[drink]["finish"] != "" and total > 0.1:      # buz
			c.draw_rect(Rect2(g.position.x + 26 + i * 42, y + 6 + 8 * (i % 2), 30, 28), Color(0.9, 0.96, 1.0, 0.55))
	c.draw_rect(g, Color(0.85, 0.93, 1.0, 0.13))
	c.draw_line(g.position, Vector2(g.position.x, g.end.y), Color(0.9, 0.95, 1.0, 0.8), 4.0, true)
	c.draw_line(Vector2(g.end.x, g.position.y), g.end, Color(0.9, 0.95, 1.0, 0.8), 4.0, true)
	c.draw_line(Vector2(g.position.x, g.end.y), g.end, Color(0.9, 0.95, 1.0, 0.9), 9.0, true)
	c.draw_line(g.position + Vector2(18, 20), Vector2(g.position.x + 18, g.end.y - 30), Color(1, 1, 1, 0.22), 6.0, true)
	# Sıradaki malzemenin çizgisi
	if part < _parts().size():
		var under := 0.0
		for l: Array in poured:
			under += l[1]
		var line: float = GLASS.end.y - 8.0 - tall * (under + float(_parts()[part][1]))
		c.draw_dashed_line(Vector2(GLASS.position.x - 26, line), Vector2(GLASS.end.x + 26, line), Color(1.0, 0.8, 0.3), 3.0, 9.0)
		c.write(part_name(_parts()[part][0]), Vector2(GLASS.position.x - 74, line + 6), 17, Color(1.0, 0.85, 0.4))
	# Şişeler
	for i in _parts().size():
		if part >= _parts().size() and Goods.DRINKS[drink]["finish"] == "calkala":      # çalkalarken önü açık olsun
			break
		var id: String = _parts()[i][0]
		var home := bottle_at(i)
		var color: Color = Goods.LIQUID[id]
		if _held == id and not done:      # bardağın üstünde eğilir, akar
			var neck := Vector2(GLASS.get_center().x + 26, 46)
			c.draw_line(neck, Vector2(neck.x - 8, y + 4), Color(color, 0.9), 9.0, true)
			c.draw_set_transform(neck + Vector2(8, -6), -2.1)
			_bottle(c, Vector2(0, 128), id, color, true)
			c.draw_set_transform(Vector2.ZERO)
		else:
			_bottle(c, home, id, color, i == part)
		c.write(part_name(id), home + Vector2(0, 128), 15, Color(0.15, 0.1, 0.05) if i != part else Color(0.6, 0.15, 0.05))
	# Alet
	if part >= _parts().size() and Goods.DRINKS[drink]["finish"] != "":
		if Goods.DRINKS[drink]["finish"] == "calkala":
			c.draw_rect(Rect2(g.position + Vector2(-6, -44), Vector2(g.size.x + 12, 50)), Color(0.75, 0.76, 0.8))
			c.draw_rect(Rect2(g.position + Vector2(52, -74), Vector2(66, 32)), Color(0.82, 0.83, 0.87))
		else:
			var tip := GLASS.get_center() + Vector2(cos(_angle), sin(_angle) * 0.35) * 55.0 + Vector2(0, 60)
			c.draw_line(tip, tip + Vector2(46, -270), Color(0.85, 0.86, 0.9), 7.0, true)
			c.draw_circle(tip, 13, Color(0.85, 0.86, 0.9))
		c.draw_rect(Rect2(450, 60, 300, 20), Color(1, 1, 1, 0.12))
		c.draw_rect(Rect2(450, 60, 300 * clampf(work, 0.0, 1.0), 20), Color(0.35, 0.95, 0.45))


func _bottle(c: Board, foot: Vector2, id: String, color: Color, bright: bool) -> void:
	var body := Color(0.16, 0.34, 0.2) if id == "s_sampanya" else (Color(0.22, 0.42, 0.34) if id == "s_cin" else color.darkened(0.15))
	if not bright:
		body = body.darkened(0.35)
	if id == "s_limon":
		c.draw_circle(foot + Vector2(0, 58), 40, body)
		c.draw_circle(foot + Vector2(36, 58), 12, body)
		c.draw_circle(foot + Vector2(-12, 44), 9, Color(1, 1, 1, 0.3))
		return
	c.draw_rect(Rect2(foot + Vector2(-32, -30), Vector2(64, 130)), body)
	c.draw_colored_polygon(PackedVector2Array([foot + Vector2(-32, -30), foot + Vector2(32, -30), foot + Vector2(11, -68), foot + Vector2(-11, -68)]), body)
	c.draw_rect(Rect2(foot + Vector2(-11, -108), Vector2(22, 42)), body)
	c.draw_rect(Rect2(foot + Vector2(-13, -120), Vector2(26, 18)), GOLD if id in ["s_sampanya", "s_konyak"] else Color(0.12, 0.08, 0.06))
	c.draw_rect(Rect2(foot + Vector2(-32, 6), Vector2(64, 58)), Color(0.93, 0.88, 0.72))
	c.draw_rect(Rect2(foot + Vector2(-26, -24), Vector2(7, 118)), Color(1, 1, 1, 0.25))
