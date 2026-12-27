extends CanvasLayer
## Valiz arama: eşyaları kenara çek, dibinde saklanan bir şey var mı bak.

const UI = preload("res://scripts/ui.gd")
const CASE := Rect2(170, 45, 440, 370)
const FOUND_TEXT := {"silah": "SİLAH! Ruhsat yok. Sahibini sorgula.", "ruhsatli": "Silah var ama yanında ruhsatı da var. Adı tutuyor mu, bak.",
		"belge": "GİZLİ DEVLET BELGESİ! Sahibi casus.",
		"eser": "KAYITSIZ TARİHİ ESER! Bergama işi mermer baş. Sahibini bul, sor.",
		"sikke": "ESKİ ALTIN SİKKELER! Müzeye bildirilmemiş. Sahibini bul, sor.",
		"yazma": "ÇALINTI EL YAZMASI! Üstünde kütüphane mührü var. Sahibini bul, sor.",
		"mucevher": "GÜMRÜKSÜZ MÜCEVHER! Beyan edilmemiş. Sahibini bul, sor.",
		"sahte": "SAHTE PARA! Bütün numaralar aynı. Sahibini bul, sor.",
		"tutun": "KAÇAK TÜTÜN! Reji bandrolü yok. Sahibini bul, sor.",
		"kinin": "KARABORSA İLAÇ! Hastane damgalı kinin. Sahibini bul, sor.",
		"seker": "KARABORSA ŞEKER! Karnesiz mal. Sahibini bul, sor."}

signal found(id: int)
signal closed(id: int)

var is_open := false
var bag_id := 0
var inside := ""
var owner_name := ""
var revealed := false
var items: Array = []        # {at, kind, color, size, turn}
var _held := -1
var _grip := Vector2.ZERO
var _root: Control
var _board: Board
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

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.2, 0.12))
		for i in 8:
			draw_line(Vector2(0, i * 62), Vector2(size.x, i * 62), Color(0.24, 0.16, 0.09), 3.0)
		draw_rect(CASE.grow(16), Color(0.4, 0.22, 0.1))
		draw_rect(CASE.grow(16), Color(0.2, 0.1, 0.05), false, 4.0)
		draw_rect(CASE, Color(0.62, 0.52, 0.38))
		for x: float in [CASE.position.x + 70, CASE.end.x - 70]:
			draw_line(Vector2(x, CASE.position.y), Vector2(x, CASE.end.y), Color(0.5, 0.4, 0.28), 8.0)
		_secret(CASE.get_center() + ui.secret_shift)
		for item: Dictionary in ui.items:
			_cloth(item)
		draw_set_transform(Vector2.ZERO)

	func _secret(at: Vector2) -> void:
		var font := get_theme_default_font()
		match ui.inside:
			"silah", "ruhsatli":
				draw_set_transform(at, 0.3)
				var steel := Color(0.12, 0.13, 0.15)
				draw_rect(Rect2(-75, -22, 120, 24), steel)
				draw_rect(Rect2(-85, -16, 16, 10), steel)
				draw_circle(Vector2(12, -4), 20, steel.lightened(0.1))
				draw_colored_polygon(PackedVector2Array([Vector2(22, -14), Vector2(54, -18), Vector2(80, 52), Vector2(48, 60)]), Color(0.36, 0.19, 0.08))
				draw_arc(Vector2(14, 20), 14, 0, TAU, 20, steel, 5.0, true)
				draw_set_transform(Vector2.ZERO)
				if ui.inside == "ruhsatli":
					draw_rect(Rect2(at + Vector2(-60, 55), Vector2(190, 76)), Color(0.93, 0.89, 0.74))
					draw_string(font, at + Vector2(-50, 78), "SİLAH RUHSATI", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.4, 0.08, 0.05))
					draw_string(font, at + Vector2(-50, 100), ui.owner_name, HORIZONTAL_ALIGNMENT_LEFT, 175, 15, Color(0.15, 0.1, 0.05))
					draw_circle(at + Vector2(108, 114), 11, Color(0.6, 0.1, 0.08, 0.7))
			"belge":
				draw_set_transform(at, -0.12)
				draw_rect(Rect2(-85, -60, 170, 120), Color(0.85, 0.76, 0.52))
				draw_rect(Rect2(-85, -60, 170, 120), Color(0.4, 0.3, 0.15), false, 3.0)
				draw_string(font, Vector2(-62, -30), "HARBİYE", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.15, 0.1, 0.05))
				for i in 4:
					draw_line(Vector2(-62, -14 + i * 13), Vector2(60 - i * 14, -14 + i * 13), Color(0.3, 0.24, 0.15), 2.0)
				draw_string(font, Vector2(-32, 52), "GİZLİ", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.72, 0.06, 0.04))
				draw_set_transform(Vector2.ZERO)
			_:
				_loot(at, font)

	## Kaçak eşyalar.
	func _loot(at: Vector2, font: Font) -> void:
		draw_set_transform(at, -0.15)
		var gold := Color(0.88, 0.68, 0.22)
		match ui.inside:
			"eser":      # mermer baş
				var stone := Color(0.86, 0.84, 0.78)
				draw_colored_polygon(PackedVector2Array([Vector2(-40, 62), Vector2(-26, 26), Vector2(26, 26), Vector2(40, 62)]), stone.darkened(0.12))
				draw_circle(Vector2(0, -8), 42, stone)
				for i in 9:
					draw_circle(Vector2.from_angle(PI + i * PI / 8.0) * 40 + Vector2(0, -10), 12, stone.darkened(0.16 if i % 2 else 0.06))
				for x: float in [-15.0, 15.0]:
					draw_arc(Vector2(x, -8), 8, PI, TAU, 10, stone.darkened(0.45), 3.0)
				draw_line(Vector2(0, -8), Vector2(-5, 12), stone.darkened(0.3), 4.0)
				draw_line(Vector2(-10, 22), Vector2(10, 22), stone.darkened(0.45), 3.0)
				draw_line(Vector2(20, -44), Vector2(6, -20), stone.darkened(0.5), 2.0)
			"sikke":
				for i in 11:
					var c := Vector2.from_angle(i * 2.4) * (12.0 + 6.0 * i)
					draw_circle(c + Vector2(2, 3), 17, gold.darkened(0.5))
					draw_circle(c, 17, gold)
					draw_arc(c, 13, 0, TAU, 20, gold.darkened(0.35), 2.0)
					draw_circle(c, 5, gold.darkened(0.25))
			"yazma":
				draw_rect(Rect2(-70, -52, 140, 104), Color(0.35, 0.1, 0.07))
				draw_rect(Rect2(-64, -46, 128, 92), gold, false, 4.0)
				draw_colored_polygon(PackedVector2Array([Vector2(0, -34), Vector2(24, 0), Vector2(0, 34), Vector2(-24, 0)]), gold)
				draw_circle(Vector2(44, 30), 13, Color(0.2, 0.3, 0.6, 0.85))
			"mucevher":
				draw_arc(Vector2(0, -14), 56, 0.15, PI - 0.15, 30, gold, 6.0, true)
				for i in 9:
					var c := Vector2(0, -14) + Vector2.from_angle(0.3 + i * (PI - 0.6) / 8.0) * 56
					draw_circle(c, 9 if i != 4 else 16, gold)
					draw_circle(c, 6 if i != 4 else 12, Color(0.75, 0.05, 0.15) if i % 2 == 0 else Color(0.1, 0.5, 0.3))
					draw_circle(c - Vector2(2, 2), 2, Color.WHITE)
			"sahte":
				for i in 5:
					draw_rect(Rect2(-78 + i * 7, -44 + i * 8, 140, 62), Color(0.68, 0.76, 0.6).darkened(0.05 * (4 - i)))
					draw_rect(Rect2(-78 + i * 7, -44 + i * 8, 140, 62), Color(0.25, 0.35, 0.2), false, 2.0)
				draw_circle(Vector2(20, 18), 20, Color(0.5, 0.6, 0.42))
				draw_string(font, Vector2(-38, -2), "5 LİRA", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.18, 0.26, 0.14))
				draw_string(font, Vector2(-38, 42), "No 77123", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 0.1, 0.08))
			"tutun":
				for i in 4:
					draw_rect(Rect2(-72 + (i % 2) * 74, -52 + (i / 2) * 54, 68, 48), Color(0.45, 0.28, 0.12).lightened(0.06 * i))
					for k in 6:
						draw_line(Vector2(-68 + (i % 2) * 74 + k * 11, -48 + (i / 2) * 54), Vector2(-62 + (i % 2) * 74 + k * 11, -8 + (i / 2) * 54), Color(0.3, 0.17, 0.07), 3.0)
			"kinin":
				for i in 5:
					var x := -62.0 + i * 31.0
					draw_rect(Rect2(x - 11, -24, 22, 58), Color(0.5, 0.3, 0.12))
					draw_rect(Rect2(x - 6, -38, 12, 16), Color(0.85, 0.82, 0.72))
					draw_rect(Rect2(x - 11, -6, 22, 22), Color(0.93, 0.9, 0.8))
					draw_line(Vector2(x - 6, 5), Vector2(x + 6, 5), Color(0.7, 0.08, 0.06), 4.0)
					draw_line(Vector2(x, -1), Vector2(x, 11), Color(0.7, 0.08, 0.06), 4.0)
			"seker":
				for i in 3:
					var x := -52.0 + i * 52.0
					draw_colored_polygon(PackedVector2Array([Vector2(x - 24, 44), Vector2(x - 10, -40), Vector2(x, -50), Vector2(x + 10, -40), Vector2(x + 24, 44)]), Color(0.25, 0.3, 0.5))
					draw_colored_polygon(PackedVector2Array([Vector2(x - 13, -22), Vector2(x - 8, -40), Vector2(x, -49), Vector2(x + 8, -40), Vector2(x + 13, -22)]), Color(0.97, 0.97, 0.95))
		draw_set_transform(Vector2.ZERO)

	func _cloth(item: Dictionary) -> void:
		draw_set_transform(item["at"], item["turn"])
		var s: Vector2 = item["size"]
		var c: Color = item["color"]
		var shade := c.darkened(0.3)
		match item["kind"]:
			0:      # gömlek
				draw_colored_polygon(PackedVector2Array([Vector2(-0.3, -0.5) * s, Vector2(0.3, -0.5) * s, Vector2(0.62, -0.25) * s, Vector2(0.48, 0.0) * s,
						Vector2(0.36, -0.1) * s, Vector2(0.36, 0.5) * s, Vector2(-0.36, 0.5) * s, Vector2(-0.36, -0.1) * s, Vector2(-0.48, 0.0) * s, Vector2(-0.62, -0.25) * s]), c)
				draw_line(Vector2(0, -0.45) * s, Vector2(0, 0.48) * s, shade, 3.0)
				for i in 4:
					draw_circle(Vector2(6, (-0.3 + i * 0.2) * s.y), 3.5, Color(0.95, 0.95, 0.9))
			1:      # pantolon
				draw_colored_polygon(PackedVector2Array([Vector2(-0.35, -0.5) * s, Vector2(0.35, -0.5) * s, Vector2(0.45, 0.5) * s, Vector2(0.1, 0.5) * s,
						Vector2(0.0, -0.15) * s, Vector2(-0.1, 0.5) * s, Vector2(-0.45, 0.5) * s]), c)
				draw_line(Vector2(-0.35, -0.42) * s, Vector2(0.35, -0.42) * s, shade, 7.0)
			2:      # katlı battaniye / havlu
				draw_rect(Rect2(-s / 2.0, s), c)
				for i in 3:
					draw_line(Vector2(-0.5, -0.28 + i * 0.28) * s, Vector2(0.5, -0.28 + i * 0.28) * s, shade, 5.0)
			3:      # kitap
				draw_rect(Rect2(-s / 2.0, s), c)
				draw_rect(Rect2(-s * 0.42, s * 0.84), shade, false, 3.0)
				draw_line(Vector2(-0.38, -0.5) * s, Vector2(-0.38, 0.5) * s, shade, 6.0)
			4:      # şapka
				draw_circle(Vector2.ZERO, s.x * 0.5, c)
				draw_circle(Vector2.ZERO, s.x * 0.3, shade)
				draw_arc(Vector2.ZERO, s.x * 0.31, 0, TAU, 30, Color(0.1, 0.08, 0.06), 7.0, true)


var secret_shift := Vector2.ZERO


func setup(_day) -> void:
	layer = 5


func open(id: int, what: String, who: String) -> void:
	if is_open:
		return
	is_open = true
	bag_id = id
	inside = what
	owner_name = who
	revealed = false
	_held = -1
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 7919 + 13
	secret_shift = Vector2(rng.randf_range(-105, 105), rng.randf_range(-75, 70))
	items.clear()
	var colors := [Color(0.75, 0.74, 0.68), Color(0.24, 0.3, 0.42), Color(0.5, 0.18, 0.15), Color(0.32, 0.38, 0.25), Color(0.6, 0.5, 0.3), Color(0.2, 0.18, 0.18), Color(0.45, 0.45, 0.5)]
	# Alttakiler geniş: her köşeyi örtsün
	for i in 6:
		items.append({"at": CASE.position + Vector2(78 + (i % 3) * 142, 98 + (i / 3) * 175), "kind": [2, 0, 1][(i + id) % 3], "color": colors[rng.randi() % 7],
				"size": Vector2(178, 200), "turn": rng.randf_range(-0.16, 0.16)})
	for i in 5:
		var kind := [3, 4, 0, 2, 1][i] as int
		items.append({"at": CASE.position + Vector2(rng.randf_range(90, 350), rng.randf_range(80, 290)), "kind": kind, "color": colors[rng.randi() % 7],
				"size": {3: Vector2(84, 112), 4: Vector2(125, 125)}.get(kind, Vector2(140, 150)), "turn": rng.randf_range(-0.7, 0.7)})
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
	UI.label(box, "VALİZ — %s" % UI.upper(who), 22, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	_label = UI.label(box, "Eşyaları valizin dışına sürükle, dibine bak. Şüpheli şeye tıkla.", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_board = Board.new()
	_board.ui = self
	_board.custom_minimum_size = Vector2(780, 460)
	_board.clip_contents = true
	box.add_child(_board)
	UI.label(box, "E: valizi kapat", 15, Color(0.7, 0.7, 0.7), HORIZONTAL_ALIGNMENT_CENTER)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit(bag_id)


func _hit(item: Dictionary, at: Vector2) -> bool:
	var p: Vector2 = (at - item["at"]).rotated(-item["turn"])
	return absf(p.x) < item["size"].x * 0.5 and absf(p.y) < item["size"].y * 0.5


func pointer(at: Vector2, pressed: bool) -> void:
	if not is_open:
		return
	if not pressed:
		_held = -1
		if inside == "" and items.all(func(i): return not CASE.grow(-30).has_point(i["at"])):
			_label.text = "Valiz temiz. Saklı bir şey yok."
		_board.queue_redraw()
		return
	for i in range(items.size() - 1, -1, -1):
		if _hit(items[i], at):
			var item: Dictionary = items.pop_at(i)      # tutulan en üste gelir
			items.append(item)
			_held = items.size() - 1
			_grip = item["at"] - at
			_board.queue_redraw()
			return
	if inside != "" and not revealed and at.distance_to(CASE.get_center() + secret_shift) < 80.0:
		revealed = true
		_label.text = FOUND_TEXT[inside]
		_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.35) if inside != "ruhsatli" else Color(1.0, 0.86, 0.45))
		found.emit(bag_id)


func drag(at: Vector2) -> void:
	if _held >= 0:
		items[_held]["at"] = at + _grip
		_board.queue_redraw()
