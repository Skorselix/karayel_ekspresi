extends CanvasLayer
## Evrak inceleme ekranı. Solda kimlik, sağda bilet ve defter, altta sohbet.
## İki bilgiye tıklayınca karşılaştırır. Oyun durmaz: tren yol almaya devam eder.

const UI = preload("res://scripts/ui.gd")
const Data = preload("res://scripts/data.gd")
const Draw = preload("res://scripts/drawings.gd")
const Talk = preload("res://scripts/talk.gd")
const Compare = preload("res://scripts/compare.gd")

const GOLD := Color(0.95, 0.62, 0.08)
const COLORS := {"bad": Color(0.6, 0.07, 0.05, 0.95), "ok": Color(0.1, 0.36, 0.16, 0.95), "info": Color(0.16, 0.24, 0.4, 0.95),
		"none": Color(0.2, 0.2, 0.22, 0.95)}
const BUTTONS := ["Neden gidiyorsun?", "Nerede ineceksin?", "Kendinden bahset", "Valizindeki ne?", "Cinayet anında ne gördün?"]

signal decided(approve: bool)
signal closed
signal asked(index: int)

var is_open := false
var person = null
var fields := {}                 # bilgi adı -> tıklanan kutu
var result: Array = []           # son karşılaştırma [tür, metin]

var _root: Control
var _mouse_before := Input.MOUSE_MODE_VISIBLE
var _day_data: Dictionary
var _picked: Array = []          # seçili bilgiler (en çok iki)
var _keep := ""                  # yaş hesabında elde kalan bilgi
var _greeting: Label
var _answers := {}               # soru sırası -> cevap yazısı
var _banner: PanelContainer
var _banner_text: Label


func _init() -> void:
	layer = 5


func open(the_person, day_data: Dictionary) -> void:
	close()
	person = the_person
	is_open = true
	_day_data = day_data
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	fields.clear()
	_picked.clear()
	_answers.clear()
	result = []
	var p: Dictionary = person.papers
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_face()
	_build_identity(p)
	_build_right(p)
	_build_talk(p)
	_build_banner()
	_show_result(["info", "Karşılaştırmak için iki bilgiye tıkla."])
	result = []


## Tıklanabilir bilgi kutusu.
func _pickable(parent: Node, id: String, margin: int = 4) -> PanelContainer:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.set_meta("margin", margin)
	box.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			pick(id))
	box.mouse_entered.connect(_paint.bind(box, id, true))
	box.mouse_exited.connect(_paint.bind(box, id, false))
	parent.add_child(box)
	fields[id] = box
	_paint(box, id, false)
	return box


func _paint(box: PanelContainer, id: String, hover: bool) -> void:
	var chosen := _picked.has(id)
	var tint := 0.28 if chosen else (0.16 if hover else 0.0)
	if id == "face":      # yüzün üstü örtülmesin
		tint = 0.0
	var s := UI.style(Color(GOLD, tint), Color.TRANSPARENT, box.get_meta("margin"))
	s.set_corner_radius_all(5)
	s.set_border_width_all(2)
	s.border_color = GOLD if chosen else Color(GOLD, 0.55 if hover else 0.0)
	box.add_theme_stylebox_override("panel", s)


func _card(left: bool, width: float, top: float = 12.0) -> VBoxContainer:
	var card := UI.panel(_root, UI.PAPER, Color(0.35, 0.22, 0.1), 12)
	card.anchor_left = 0.0 if left else 1.0
	card.anchor_right = card.anchor_left
	card.offset_left = 14.0 if left else -14.0 - width
	card.offset_right = card.offset_left + width
	card.offset_top = top
	var box := UI.vbox(card, 2)
	box.custom_minimum_size = Vector2(width - 24, 0)
	return box


func _field(box: Node, id: String, title: String, value: String, size: int = 18) -> void:
	var inner := UI.vbox(_pickable(box, id), 0)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.label(inner, title, 12, Color(0.45, 0.32, 0.2))
	UI.text(inner, value, size, UI.INK, 0)


## Ortada, yolcunun kendisi: yüzüne tıklanır.
func _build_face() -> void:
	var box := _pickable(_root, "face")
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.offset_left = -165
	box.offset_right = 165
	box.offset_top = 90
	box.offset_bottom = 425


func _build_identity(p: Dictionary) -> void:
	var box := _card(true, 330)
	var nation: String = p["nation"]
	UI.label(box, "TEZKİRE-İ OSMANİYE" if nation == "osm" else "PASAPORT", 20, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box)
	var top := UI.hbox(box, 10)
	var photo := _pickable(top, "photo")
	photo.add_child(Draw.Portrait.new(p["photo"]))
	var side := UI.vbox(top, 4)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field(side, "nation", "Tabiiyeti", Data.NATIONS[nation]["name"], 17)
	var stamp := UI.vbox(_pickable(side, "seal"), 0)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.label(stamp, "Mühür", 12, Color(0.45, 0.32, 0.2))
	stamp.add_child(Draw.Seal.new(p["seal"]))
	_field(box, "name", "Adı", p["name"])
	_field(box, "birth", "Doğum yılı", str(p["birth"]))
	_field(box, "city", "Memleketi", p["city"])
	_field(box, "expiry", "Geçerlilik sonu", Data.date_text(p["expiry"]))


func _build_right(p: Dictionary) -> void:
	var box := _card(false, 300)
	UI.label(box, "YOLCU BİLETİ", 20, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box)
	_field(box, "ticket_name", "Yolcunun adı", p["ticket_name"])
	_field(box, "from", "Bindiği durak", p["from"])
	_field(box, "to", "İneceği durak", p["to"])
	_field(box, "ticket_date", "Bilet tarihi", Data.date_text(p["ticket_date"]))

	var notes := _card(false, 300, 292.0)
	(notes.get_parent() as PanelContainer).add_theme_stylebox_override("panel", UI.style(Color(0.8, 0.84, 0.78), Color(0.2, 0.28, 0.22), 12))
	UI.label(notes, "CEP DEFTERİM", 18, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(notes)
	_field(notes, "today", "Bugün", Data.date_text(_day_data["date"]))
	var names := PackedStringArray()
	for id: String in _day_data["banned"]:
		names.append(Data.NATIONS[id]["name"])
	_field(notes, "banned", "Yasak tebaalar", ", ".join(names) if not names.is_empty() else "yok", 16)
	_field(notes, "route", "Hattımızın durakları", ", ".join(Data.LINE), 16)
	_field(notes, "paper", "Gazete", _day_data["headline"], 15)


func _build_talk(p: Dictionary) -> void:
	var bottom := UI.panel(_root, UI.DARK, Color.TRANSPARENT, 12)
	bottom.anchor_left = 0.5
	bottom.anchor_right = 0.5
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = -290
	bottom.offset_right = 320
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var rows: Array = [0, 1, 2]
	if p.has("found"):
		rows.append(3)
	if p.has("murder"):
		rows.append(4)
	bottom.offset_top = -108 - 54 * rows.size()
	bottom.offset_bottom = -12
	var box := UI.vbox(bottom, 6)
	_greeting = UI.text(box, "“%s”" % p["greeting"], 17, Color(1.0, 0.93, 0.7), 580, HORIZONTAL_ALIGNMENT_CENTER)
	for i: int in rows:
		var row := UI.hbox(box, 8)
		var b := UI.button(row, BUTTONS[i], ask.bind(i), Color(0.2, 0.26, 0.4))
		b.custom_minimum_size = Vector2(178, 46)
		b.add_theme_font_size_override("font_size", 17 if i < 4 else 14)
		var cell: PanelContainer = _pickable(row, "say%d" % i, 6) if i < 3 else UI.panel(row, Color(0.35, 0.16, 0.08, 0.6), Color.TRANSPARENT, 6)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size = Vector2(390, 46)
		var line := UI.text(cell, "", 16, Color(1.0, 0.95, 0.82), 370)
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_answers[i] = line
		if p["asked"].has(i):
			line.text = "“%s”" % p["answers"][i]
		else:
			line.text = "…"
	var decision := UI.hbox(box, 12)
	decision.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.button(decision, "1  GEÇEBİLİR", _decide.bind(true), Color(0.1, 0.38, 0.16))
	UI.button(decision, "2  İNDİR", _decide.bind(false), Color(0.55, 0.1, 0.08))
	UI.button(decision, "E  Kapat", close, Color(0.28, 0.28, 0.3))
	if person.status in ["ok", "rejected"]:
		_greeting.text = "Verilen karar: %s" % ("GEÇEBİLİR" if person.status == "ok" else "İNDİRİLECEK")


func _build_banner() -> void:
	_banner = UI.panel(_root, COLORS["info"], Color.TRANSPARENT, 10)
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.offset_left = -285
	_banner.offset_right = 315
	_banner.offset_top = 14
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_text = UI.text(_banner, "", 20, Color.WHITE, 560, HORIZONTAL_ALIGNMENT_CENTER)


func _show_result(value: Array) -> void:
	result = value
	_banner_text.text = value[1]
	var s := UI.style(COLORS[value[0]], Color(1.0, 0.85, 0.6) if value[0] == "bad" else Color.TRANSPARENT, 10)
	_banner.add_theme_stylebox_override("panel", s)


## Bir bilgiye tıklandı. İkincide karşılaştırır.
func pick(id: String) -> void:
	if not is_open:
		return
	if id.begins_with("say") and not person.papers["asked"].has(int(id.substr(3))):
		ask(int(id.substr(3)))      # cevabı henüz yoksa önce sorulur
		return
	if _picked.size() >= 2:
		# Yaş hesabı sürüyorsa üçüncü tıklama onunla karşılaştırılır; başka konuya geçildiyse baştan
		var goes_on: bool = _keep != "" and _keep != id and Compare.topic(person.papers, id) in ["age", "birth", "today"]
		_picked = [_keep] if goes_on else []
	_keep = ""
	if _picked.has(id):
		_picked.erase(id)
	else:
		_picked.append(id)
	if _picked.size() == 2:
		_show_result(Compare.check(person.papers, person.look, _day_data, _picked[0], _picked[1]))
		if result[0] == "info" and _picked.has("today"):      # yaş hesabı: üçüncü tıklama bununla sürer
			_keep = _picked[0] if _picked[1] == "today" else _picked[1]
	elif _picked.size() == 1:
		_show_result(["info", "Şimdi karşılaştıracağın bilgiye tıkla."])
	for key: String in fields:
		_paint(fields[key], key, false)


## Soru sorar (0: neden, 1: nerede, 2: sohbet). Yeniden sorulunca söylenir ama yine cevaplar.
func ask(index: int) -> void:
	if not is_open:
		return
	var p: Dictionary = person.papers
	if not _answers.has(index):
		return
	var text: String = p["answers"][index]
	if p["asked"].has(index):
		var times: int = p.get("again", 0)
		p["again"] = times + 1
		text = "%s %s" % [Talk.AGAIN[times % Talk.AGAIN.size()], text]
	else:
		p["asked"].append(index)
		asked.emit(index)
	_answers[index].text = "“%s”" % text


func _decide(approve: bool) -> void:
	decided.emit(approve)


func close() -> void:
	if not is_open:
		return
	is_open = false
	person = null
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit()
