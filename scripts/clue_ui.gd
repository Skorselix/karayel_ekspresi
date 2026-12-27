extends CanvasLayer
## Cesedi inceleme: karanlıkta merceği gezdir, izleri bul, üstüne tıkla.

const UI = preload("res://scripts/ui.gd")

const SIZE := Vector2(760, 470)
const LENS := 74.0
const NAMES := {"sac": "saç teli", "kumas": "iplik", "silah": "cinayet aleti", "iz": "ayak izi", "bilet": "bilet koçanı", "gozluk": "gözlük kılıfı"}

signal closed
signal found(data: String)

var is_open := false
var _root: Control
var _view: Scene
var _info: Label
var _index := 0
var _left: Array = []
var _mouse_before := Input.MOUSE_MODE_VISIBLE


## Yerde yatan yolcu, üstünde saklı izler ve merceğin ışığı.
class Scene extends Control:
	var ui
	var spots := {}            # tür -> yer
	var decoys: Array = []     # oyalayan şeyler [tür, yer, açı]
	var lens := SIZE / 2.0
	var taken := {}            # bulunan tür -> kaç sn önce

	func _init(the_ui, kinds: Array) -> void:
		ui = the_ui
		custom_minimum_size = SIZE
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		clip_contents = true
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var home := {"sac": [Vector2(196, 176), Vector2(212, 330)], "kumas": [Vector2(226, 172), Vector2(240, 336)], "silah": [Vector2(330, 80), Vector2(420, 410), Vector2(560, 90)],
				"iz": [Vector2(640, 150), Vector2(110, 90), Vector2(655, 380)], "bilet": [Vector2(520, 400), Vector2(90, 380), Vector2(450, 70)], "gozluk": [Vector2(60, 230), Vector2(600, 260), Vector2(330, 420)]}
		for kind: String in kinds:
			spots[kind] = home[kind][rng.randi() % home[kind].size()] + Vector2(rng.randf_range(-12, 12), rng.randf_range(-10, 10))
		for i in 16:
			var at := Vector2(rng.randf_range(30, SIZE.x - 30), rng.randf_range(30, SIZE.y - 30))
			if spots.values().all(func(s): return s.distance_to(at) > 46.0):
				decoys.append([i % 4, at, rng.randf() * TAU])

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			lens = event.position
			queue_redraw()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			lens = event.position
			for kind: String in spots:
				if not taken.has(kind) and spots[kind].distance_to(event.position) < 27.0:
					taken[kind] = 0.0
					ui.hit(kind)
			queue_redraw()

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.2, 0.125, 0.07))
		for i in 11:      # döşeme tahtaları
			draw_line(Vector2(0, i * 47), Vector2(size.x, i * 47), Color(0.11, 0.065, 0.035), 3.0)
			draw_line(Vector2((i * 271) % 760, i * 47), Vector2((i * 271) % 760, i * 47 + 47), Color(0.11, 0.065, 0.035), 3.0)
		draw_rect(Rect2(0, 200, size.x, 92), Color(0.3, 0.05, 0.07))      # koridor halısı
		var blood := Color(0.33, 0.02, 0.02)
		for b: Array in [[Vector2(300, 262), 58.0], [Vector2(340, 290), 44.0], [Vector2(262, 292), 30.0], [Vector2(376, 312), 22.0]]:
			draw_circle(b[0], b[1], blood)
		# gövde: baş solda, sırtüstü
		var cloth := Color(0.24, 0.25, 0.3)
		var skin := Color(0.78, 0.6, 0.46)
		draw_line(Vector2(258, 226), Vector2(206, 176), cloth, 30.0)
		draw_line(Vector2(258, 268), Vector2(220, 330), cloth, 30.0)
		draw_circle(Vector2(200, 170), 15, skin)
		draw_circle(Vector2(216, 337), 15, skin)
		draw_colored_polygon(PackedVector2Array([Vector2(236, 208), Vector2(400, 216), Vector2(400, 276), Vector2(236, 286)]), cloth)
		draw_line(Vector2(400, 232), Vector2(566, 218), Color(0.14, 0.13, 0.15), 33.0)
		draw_line(Vector2(400, 262), Vector2(556, 290), Color(0.14, 0.13, 0.15), 33.0)
		draw_rect(Rect2(562, 198, 38, 34), Color(0.06, 0.05, 0.05))
		draw_rect(Rect2(552, 276, 38, 34), Color(0.06, 0.05, 0.05))
		draw_circle(Vector2(196, 247), 40, Color(0.16, 0.1, 0.07))
		draw_circle(Vector2(205, 247), 33, skin)
		for y: float in [236.0, 258.0]:      # kapalı gözler
			draw_line(Vector2(200, y - 6), Vector2(200, y + 6), Color(0.2, 0.1, 0.07), 2.5)
		draw_circle(Vector2(318, 248), 15, blood)
		for d: Array in decoys:
			_decoy(d[0], d[1], d[2])
		for kind: String in spots:
			_item(kind, spots[kind], 1.0 if not taken.has(kind) else 0.35)
			if taken.has(kind):
				draw_arc(spots[kind], 27.0, 0, TAU, 30, Color(0.4, 1.0, 0.45), 3.0, true)
				draw_string(get_theme_default_font(), spots[kind] + Vector2(-40, 44), NAMES[kind], HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color(0.6, 1.0, 0.6))
		# karanlık: yalnız merceğin içi görünür
		var night := Color(0.015, 0.012, 0.02, 0.965)
		var ring := PackedVector2Array()
		for i in 49:
			ring.append(lens + Vector2.from_angle(TAU * i / 48.0) * LENS)
		for i in 48:
			var a := Vector2.from_angle(TAU * i / 48.0)
			var b := Vector2.from_angle(TAU * (i + 1) / 48.0)
			draw_colored_polygon(PackedVector2Array([ring[i], ring[i + 1], lens + b * 1300.0, lens + a * 1300.0]), night)
		draw_arc(lens, LENS + 4.0, 0, TAU, 60, Color(0.85, 0.65, 0.22), 9.0, true)
		draw_line(lens + Vector2(1, 1).normalized() * (LENS + 8), lens + Vector2(1, 1).normalized() * (LENS + 70), Color(0.4, 0.22, 0.1), 15.0)
		draw_arc(lens + Vector2(-6, -6), LENS - 16.0, PI * 1.05, PI * 1.45, 16, Color(1, 1, 1, 0.16), 6.0, true)
		for kind: String in taken:
			draw_arc(spots[kind], 27.0, 0, TAU, 30, Color(0.4, 1.0, 0.45, 0.5), 2.0, true)

	func _decoy(kind: int, at: Vector2, turn: float) -> void:
		draw_set_transform(at, turn)
		match kind:
			0:
				draw_circle(Vector2.ZERO, 6, Color(0.5, 0.42, 0.25))      # düğme
				draw_circle(Vector2(-2, 0), 1.2, Color(0.15, 0.1, 0.05))
				draw_circle(Vector2(2, 0), 1.2, Color(0.15, 0.1, 0.05))
			1:
				draw_line(Vector2(-13, 0), Vector2(9, 0), Color(0.72, 0.68, 0.58), 4.0)      # izmarit
				draw_line(Vector2(9, 0), Vector2(14, 0), Color(0.2, 0.17, 0.15), 4.0)
			2:
				draw_colored_polygon(PackedVector2Array([Vector2(-8, -5), Vector2(3, -8), Vector2(9, 2), Vector2(-2, 8)]), Color(0.55, 0.52, 0.45))      # buruşuk kâğıt
			3:
				for i in 4:
					draw_circle(Vector2(i * 5 - 8, (i % 2) * 4), 2.0, Color(0.62, 0.45, 0.22))      # kırıntı
		draw_set_transform(Vector2.ZERO)

	func _item(kind: String, at: Vector2, alpha: float) -> void:
		draw_set_transform(at, 0.4)
		var pale := Color(0.93, 0.88, 0.72, alpha)
		match kind:
			"sac":
				for i in 5:
					draw_arc(Vector2(-6 + i * 3, 6), 13.0 + i, PI * 1.1, PI * 1.75, 12, Color(0.95, 0.85, 0.55, alpha), 1.6, true)
			"kumas":
				for i in 4:
					draw_arc(Vector2(i * 5 - 8, (i % 2) * 5), 6.0, i, i + 3.6, 10, Color(0.95, 0.5, 0.3, alpha), 2.4, true)
			"silah":
				draw_colored_polygon(PackedVector2Array([Vector2(-2, -4), Vector2(27, -3), Vector2(33, 1), Vector2(-2, 5)]), Color(0.78, 0.8, 0.84, alpha))
				draw_line(Vector2(-24, 0), Vector2(-2, 0), Color(0.42, 0.24, 0.1, alpha), 9.0)
				draw_circle(Vector2(24, 0), 5, Color(0.5, 0.03, 0.03, alpha))
			"iz":
				draw_set_transform(at, 0.4, Vector2(1.7, 0.8))
				draw_circle(Vector2(-5, 0), 10, Color(0.62, 0.05, 0.04, alpha))
				draw_set_transform(at, 0.4)
				draw_circle(Vector2(17, 0), 7, Color(0.62, 0.05, 0.04, alpha))
			"bilet":
				draw_colored_polygon(PackedVector2Array([Vector2(-18, -10), Vector2(12, -10), Vector2(16, -4), Vector2(11, 1), Vector2(17, 6), Vector2(12, 10), Vector2(-18, 10)]), pale)
				for i in 3:
					draw_line(Vector2(-13, -5 + i * 5), Vector2(6, -5 + i * 5), Color(0.2, 0.12, 0.08, alpha), 1.6)
			"gozluk":
				draw_line(Vector2(-17, 0), Vector2(17, 0), Color(0.45, 0.13, 0.08, alpha), 17.0)
				draw_line(Vector2(-14, -2), Vector2(14, -2), Color(0.9, 0.7, 0.3, alpha), 1.6)
		draw_set_transform(Vector2.ZERO)


func setup(_day) -> void:
	layer = 5


func open(index: int, kinds: Array) -> void:
	if is_open:
		return
	is_open = true
	_index = index
	_left = kinds.duplicate()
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
	var box := UI.vbox(UI.panel(center, UI.DARK, Color(0.45, 0.1, 0.08), 14), 8)
	UI.label(box, "CESEDİ İNCELE", 24, Color(1.0, 0.75, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
	_info = UI.label(box, "", 17, Color(0.92, 0.9, 0.82), HORIZONTAL_ALIGNMENT_CENTER)
	_view = Scene.new(self, kinds)
	box.add_child(_view)
	UI.button(box, "E   Kapat", close, Color(0.28, 0.28, 0.3))
	_tell()


func _tell() -> void:
	_info.text = "Merceği gezdir, izlerin üstüne tıkla. Kalan iz: %d" % _left.size() if not _left.is_empty() else "Bütün izler bulundu. Yolculara sor, defterine bak (J)."


func hit(kind: String) -> void:
	_left.erase(kind)
	_tell()
	found.emit("%d|%s" % [_index, kind])


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit()
