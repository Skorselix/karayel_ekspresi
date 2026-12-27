extends CanvasLayer
## Dedektif defteri (J): ilan fotoğrafı, bulunan kanıtlar ve o vagondaki şüpheliler.
## Şüphelinin resmine tıklayınca: temiz (çizik) → şüpheli (soru işareti) → boş.

const UI = preload("res://scripts/ui.gd")
const Draw = preload("res://scripts/drawings.gd")
const Papers = preload("res://scripts/papers.gd")
const PAGE := Color(0.9, 0.85, 0.7)

signal closed
signal marked(number: int)

var is_open := false
var day
var cards := {}                  # numara -> düğme
var _root: Control
var _shown := 0
var _mouse_before := Input.MOUSE_MODE_VISIBLE


class Mark extends Control:
	var kind := 0

	func _init(the_kind: int) -> void:
		kind = the_kind
		custom_minimum_size = Vector2(70, 82)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var red := Color(0.75, 0.05, 0.04)
		if kind == 1:
			draw_line(Vector2(6, 6), Vector2(64, 76), Color(0.12, 0.35, 0.15), 5.0, true)
			draw_line(Vector2(64, 6), Vector2(6, 76), Color(0.12, 0.35, 0.15), 5.0, true)
		elif kind == 2:
			draw_arc(Vector2(35, 40), 33.0, 0, TAU, 30, red, 5.0, true)
			draw_string(get_theme_default_font(), Vector2(46, 26), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, red)


func setup(the_day) -> void:
	day = the_day
	layer = 5


func open() -> void:
	if is_open:
		return
	if day.murder.book().is_empty():
		day.notify("Şimdilik çözülecek bir vaka yok.")
		return
	is_open = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()


func _build() -> void:
	if _root != null:
		_root.queue_free()
	cards.clear()
	var book: Dictionary = day.murder.book()
	_shown = hash(book)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	if book.is_empty():
		return
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var row := UI.hbox(UI.panel(center, Color(0.27, 0.13, 0.07, 0.98), UI.INK, 12), 10)
	# Sol sayfa: ilan ve kanıtlar
	var left := UI.vbox(UI.panel(row, PAGE, Color.TRANSPARENT, 12), 5)
	left.custom_minimum_size = Vector2(320, 0)
	UI.label(left, "DEDEKTİF DEFTERİ", 22, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(left, "%s, %d cinayet" % [book["car"], book["dead"]], 15, UI.RED_INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(left)
	var poster: Array = day.posters.filter(func(p): return p["kind"] == "katil")
	if poster.is_empty():
		UI.text(left, "Seri katilin ilanı yok. Kabindeki yazıcıya bak.", 15, UI.INK, 300)
	else:
		var top := UI.hbox(left, 10)
		var frame := Control.new()
		frame.custom_minimum_size = Vector2(108, 132)
		top.add_child(frame)
		var photo := Draw.Portrait.new(poster[0].get("photo", poster[0]["look"]))
		photo.material = UI.grey()
		frame.add_child(photo)
		var side := UI.vbox(top, 3)
		UI.text(side, Papers.title(poster[0]), 16, UI.RED_INK, 180)
		if poster[0].get("secret", false):
			UI.text(side, "Fotoğraf eski: saçını boyamış, bıyık, sakal ya da gözlük değişmiş olabilir. Yüzündeki iz değişmez.", 14, UI.INK, 180)
	UI.rule(left)
	UI.label(left, "KANITLAR", 16, UI.INK)
	if book["clues"].is_empty():
		UI.text(left, "Henüz yok. Cesedi incele, yolculara “Cinayet anında ne gördün?” diye sor.", 15, UI.INK, 300)
	for clue: Array in book["clues"]:
		UI.text(left, "• " + clue[1], 15, UI.INK, 300)
	UI.rule(left)
	UI.text(left, "Bulunca: 1 tabanca, E “Eller yukarı!”, E basılı kelepçe. Direnirse çatışırsın.", 13, UI.INK, 300)
	UI.button(left, "J   Kapat", close, Color(0.28, 0.2, 0.12))
	# Sağ sayfa: şüpheliler
	var right := UI.vbox(UI.panel(row, PAGE, Color.TRANSPARENT, 12), 4)
	UI.label(right, "ŞÜPHELİLER   (tıkla: temiz ✕, şüpheli ?)" if not book["solved"] else "VAKA ÇÖZÜLDÜ", 16, UI.INK if not book["solved"] else UI.RED_INK)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(770, 520)
	right.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(grid)
	for person: Array in book["people"]:
		var card := UI.panel(grid, Color(0.96, 0.92, 0.8), Color.TRANSPARENT, 5)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				marked.emit(person[0]))
		var box := UI.vbox(card, 0)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var frame := Control.new()
		frame.custom_minimum_size = Vector2(82, 84)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(frame)
		var face := Draw.Portrait.new(person[3])
		face.scale = Vector2(0.64, 0.64)
		face.position.x = 6
		frame.add_child(face)
		var sign := Mark.new(person[4])
		sign.position.x = 6
		frame.add_child(sign)
		for line: Array in [[person[1], 11], [person[2] + (", " + person[5] if person[5] != "" else ""), 10]]:
			var l := UI.text(box, line[0], line[1], UI.INK if not person[6] else UI.RED_INK, 82, HORIZONTAL_ALIGNMENT_CENTER)
			l.max_lines_visible = 2
		cards[person[0]] = card


func update() -> void:
	if is_open and hash(day.murder.book()) != _shown:
		_build()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit()
