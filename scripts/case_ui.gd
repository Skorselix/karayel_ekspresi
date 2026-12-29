extends CanvasLayer
## Dedektif defteri (J): ilan fotoğrafı, bulunan kanıtlar ve o vagondaki şüpheliler.
## Konuştuklarının altında öğrendiklerin yazar; ötekiler aşağıda küçük durur.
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
var _scroll: ScrollContainer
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
	var down := _scroll.scroll_vertical if is_instance_valid(_scroll) else 0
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
			UI.text(side, "Fotoğraf eski: saçını boyamış, bıyık, sakal ya da gözlük değişmiş olabilir. " + ("Yüzündeki iz değişmez: %s." % Papers.MARKS[int(poster[0].get("photo", poster[0]["look"]).get("mark", 0))] if int(poster[0].get("photo", poster[0]["look"]).get("mark", 0)) > 0 else "Yüzünde belirgin bir iz yok."), 14, UI.INK, 180)
	UI.rule(left)
	UI.label(left, "KANITLAR", 16, UI.INK)
	if book["clues"].is_empty():
		UI.text(left, "Henüz yok. Cesedi incele, yolculara “Cinayet anında ne gördün?” diye sor.", 15, UI.INK, 300)
	for clue: Array in book["clues"]:
		UI.text(left, "• " + clue[1], 15, UI.INK, 300)
	UI.rule(left)
	UI.text(left, "Bulunca: 1 tabanca, E “Eller yukarı!”, E basılı kelepçe. Direnirse çatışırsın." if not book["solved"] else "Katil yakalandı, kimseyi sorgulamana gerek kalmadı.", 13, UI.INK, 300)
	UI.button(left, "J   Kapat", close, Color(0.28, 0.2, 0.12))
	# Sağ sayfa: şüpheliler
	var right := UI.vbox(UI.panel(row, PAGE, Color.TRANSPARENT, 12), 4)
	UI.label(right, "ŞÜPHELİLER   (tıkla: temiz ✕, şüpheli ?)" if not book["solved"] else "VAKA ÇÖZÜLDÜ", 16, UI.INK if not book["solved"] else UI.RED_INK)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(770, 540)
	right.add_child(_scroll)
	var page := UI.vbox(_scroll, 6)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var known: Array = book["people"].filter(func(p): return p.size() > 7 and not p[7].is_empty())
	var others: Array = book["people"].filter(func(p): return p.size() < 8 or p[7].is_empty())
	if not known.is_empty():
		UI.label(page, "KONUŞTUKLARIN", 14, UI.RED_INK)
		var columns := UI.hbox(page, 6)
		var stacks: Array = []
		for i in 3:
			var stack := UI.vbox(columns, 6)
			stack.custom_minimum_size = Vector2(246, 0)
			stacks.append([stack, 0])
		for person: Array in known:      # en kısa sütuna eklenir: boşluk kalmaz
			var best := 0
			for i in 3:
				if stacks[i][1] < stacks[best][1]:
					best = i
			stacks[best][1] += 6
			for note: Array in person[7].slice(2):
				stacks[best][1] += 1 + (str(note[0]).length() + str(note[1]).length()) / 38
			_dossier(stacks[best][0], person)
	if not others.is_empty():
		UI.label(page, "HENÜZ KONUŞMADIKLARIN   (yanına git, E)" if not book["solved"] else "KONUŞMADIKLARIN", 14, UI.RED_INK)
		var grid := GridContainer.new()
		grid.columns = 8
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		page.add_child(grid)
		for person: Array in others:
			var box := UI.vbox(_card(grid, person), 0)
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_face(box, person)
			var l := UI.text(box, person[2], 11, UI.INK if not person[6] else UI.RED_INK, 82, HORIZONTAL_ALIGNMENT_CENTER)
			l.max_lines_visible = 2
	if down > 0:      # işaretleyince sayfa başa sarmasın
		_scroll.set_deferred("scroll_vertical", down)
		await get_tree().process_frame
		if is_instance_valid(_scroll):
			_scroll.scroll_vertical = down


## Tıklanınca işaretlenen kâğıt.
func _card(parent: Node, person: Array) -> PanelContainer:
	var card := UI.panel(parent, Color(0.96, 0.92, 0.8), Color.TRANSPARENT, 5)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			marked.emit(person[0]))
	cards[person[0]] = card
	return card


func _face(parent: Node, person: Array) -> void:
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(82, 84)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var face := Draw.Portrait.new(person[3])
	face.scale = Vector2(0.64, 0.64)
	face.position.x = 6
	frame.add_child(face)
	var sign := Mark.new(person[4])
	sign.position.x = 6
	frame.add_child(sign)


## Konuşulan yolcu: resmi, adı, yeri ve altında ondan öğrenilenler.
func _dossier(parent: Node, person: Array) -> void:
	var box := UI.vbox(_card(parent, person), 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := UI.hbox(box, 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face(top, person)
	var side := UI.vbox(top, 1)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.text(side, person[1], 14, UI.INK if not person[6] else UI.RED_INK, 144)
	UI.text(side, person[2] + ("   YAKALANDI" if person[6] else ""), 12, UI.RED_INK, 144)
	for note: Array in person[7].slice(0, 2):      # bilet ve eşkal resmin yanında
		UI.text(side, note[1], 11, UI.INK, 144)
	for note: Array in person[7].slice(2):
		var said: bool = note[0] in ["İfade", "Önceki ifade"]
		UI.text(box, "%s: %s" % [note[0], note[1] if not said and note[0] in ["Mesleği", "İnecek"] else "“%s”" % note[1]], 12, Color(0.45, 0.06, 0.04) if said else UI.INK, 232)
	if person[7].size() < 3 and not person[6]:
		UI.text(box, "Daha soru sormadın.", 11, Color(0.45, 0.4, 0.3), 232)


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
