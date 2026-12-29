extends CanvasLayer
## Tamir ekranları: her parçanın kendi küçük oyunu vardır. Hepsi fareyle oynanır.
## İş bitince finished(iş) yayılır; hesabı oda sahibi yapar.

const UI = preload("res://scripts/ui.gd")
const SIZE := Vector2(780, 470)
const STEEL := Color(0.62, 0.64, 0.68)
const BRASS := Color(0.86, 0.66, 0.26)
const IRON := Color(0.2, 0.21, 0.23)
const GOOD := Color(0.35, 0.95, 0.45)

signal finished(job: String)
signal closed

var is_open := false
var job := ""                    # "kazan|3", "kavrama|0|2|1", "parca|makine|1", "mutfak|0|1", "cam|12"
var game: Game

var _board: Board
var _root: Control
var _label: Label
var _end_in := -1.0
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
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.1, 0.11))
		ui.game.draw(self)

	func write(text: String, at: Vector2, font_size: int = 16, color: Color = Color(0.85, 0.85, 0.82)) -> void:
		var font := get_theme_default_font()
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, at - Vector2(w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

	func hex(at: Vector2, r: float, turn: float, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 6:
			points.append(at + Vector2.from_angle(turn + i * PI / 3.0) * r)
		draw_colored_polygon(points, color)
		points.append(points[0])
		draw_polyline(points, color.darkened(0.5), 3.0, true)

	func gear(at: Vector2, r: float, turn: float, color: Color) -> void:
		var teeth := int(r / 5.0)
		var points := PackedVector2Array()
		for i in teeth:
			for k in 4:
				var a := turn + TAU * (i + k * 0.25) / teeth
				points.append(at + Vector2.from_angle(a) * (r + (7.0 if k in [1, 2] else -5.0)))
		draw_colored_polygon(points, color)
		draw_circle(at, r * 0.62, color.darkened(0.25))
		for i in 4:
			draw_line(at, at + Vector2.from_angle(turn + i * PI / 2.0) * r * 0.6, color, 7.0)
		draw_circle(at, 11, IRON)

	## Kaç turun kaldığını gösteren halka.
	func ring(at: Vector2, r: float, share: float) -> void:
		draw_arc(at, r, -PI / 2.0, -PI / 2.0 + TAU, 48, Color(1, 1, 1, 0.12), 9.0, true)
		if share > 0.0:
			draw_arc(at, r, -PI / 2.0, -PI / 2.0 + TAU * minf(share, 1.0), 48, GOOD, 9.0, true)


## Bütün küçük oyunların ortak parçası.
class Game:
	var title := ""
	var hint := ""
	var hard := false            # yedek parça yok: iş uzun sürer
	var done := false
	var mouse := Vector2.ZERO
	var down := false
	var rng := RandomNumberGenerator.new()
	var _last := 0.0

	func start() -> void:
		pass

	func press(_at: Vector2) -> void:
		pass

	func move(_at: Vector2) -> void:
		pass

	func release(_at: Vector2) -> void:
		pass

	func tick(_delta: float) -> void:
		pass

	func draw(_c: Board) -> void:
		pass

	func grab_turn(center: Vector2) -> void:
		_last = (mouse - center).angle()

	## Fareyi merkezin çevresinde döndürünce kaç tur dönüldü (saat yönü artı).
	func turned(center: Vector2) -> float:
		var d := mouse - center
		if d.length() < 26.0:
			return 0.0
		var a := d.angle()
		var step := clampf(wrapf(a - _last, -PI, PI), -0.7, 0.7)
		_last = a
		return step / TAU


# ---------------------------------------------------------------- cıvata: yerine koy, anahtarla döndür

class Bolt extends Game:
	const HOLE := Vector2(330, 235)
	const BOX := Vector2(660, 360)
	var turns := 3.0
	var place := true            # yeni cıvata: önce kutudan alınıp deliğe konur
	var steam := false
	var amount := 0.0
	var spot := BOX
	var held := false

	func start() -> void:
		if not place:
			spot = HOLE
			amount = 0.2
		_say()

	func _say() -> void:
		hint = "Cıvatayı kutudan alıp deliğe koy" if spot != HOLE else "Sol tıkı basılı tut, anahtarı SAAT YÖNÜNDE çevir"

	func press(at: Vector2) -> void:
		if spot != HOLE:
			held = at.distance_to(spot) < 60.0
		else:
			grab_turn(HOLE)

	func move(at: Vector2) -> void:
		if held:
			spot = at
		elif down and spot == HOLE:
			amount = maxf(amount + maxf(turned(HOLE), 0.0), 0.0)
			if amount >= turns:
				done = true

	func release(at: Vector2) -> void:
		if held:
			held = false
			spot = HOLE if at.distance_to(HOLE) < 70.0 else BOX
			_say()

	func tick(delta: float) -> void:
		if steam and spot == HOLE and not down and amount > 0.0:      # buhar gevşetir
			amount = maxf(amount - delta * 0.22, 0.0)

	func draw(c: Board) -> void:
		c.draw_rect(Rect2(60, 70, 540, 330), Color(0.07, 0.17, 0.14) if steam else Color(0.26, 0.27, 0.3))
		for x: float in [95.0, 565.0]:
			for y: float in [105.0, 365.0]:
				c.draw_circle(Vector2(x, y), 12, BRASS.darkened(0.3))
		c.draw_circle(HOLE, 58, IRON)
		c.draw_circle(HOLE, 26, Color(0.02, 0.02, 0.02))
		if steam and amount < turns:
			var force := 1.0 - amount / turns if spot == HOLE else 1.0
			for i in 9:
				var a := i * 0.7 + fmod(Time.get_ticks_msec() * 0.001, 1.0) * 0.4
				var r := 45.0 + fmod(Time.get_ticks_msec() * 0.18 + i * 41.0, 120.0)
				c.draw_circle(HOLE + Vector2.from_angle(a) * r, 7.0 + r * 0.12, Color(1, 1, 1, 0.28 * force * (1.0 - r / 180.0)))
		c.draw_rect(Rect2(BOX - Vector2(70, 50), Vector2(140, 105)), Color(0.4, 0.27, 0.14))
		c.write("CIVATA", BOX + Vector2(0, 78))
		var angle := amount * TAU
		if spot == HOLE:
			c.hex(HOLE, 47.0 - 9.0 * amount / turns, angle, BRASS)
			c.ring(HOLE, 92, amount / turns)
			var hand := (mouse - HOLE).normalized() if down else Vector2.from_angle(angle)
			c.draw_line(HOLE + hand * 34.0, HOLE + hand * 205.0, STEEL.darkened(0.2), 20.0, true)
			c.draw_arc(HOLE, 52, hand.angle() - 2.2, hand.angle() + 2.2, 24, STEEL, 15.0, true)
			c.draw_circle(HOLE + hand * 205.0, 16, STEEL)
		else:
			c.hex(spot, 38, 0.2, BRASS)


# ---------------------------------------------------------------- makine: dişliler ve kol

class Gears extends Game:
	const SHAFTS := [Vector2(210, 250), Vector2(322, 178), Vector2(430, 262)]
	const SIZES := [78.0, 55.0, 82.0]
	const CRANK := Vector2(430, 262)
	var pieces: Array = []       # {r, home, at, shaft}
	var held := -1
	var amount := 0.0
	var turns := 2.5

	func start() -> void:
		turns = 4.0 if hard else 2.5
		var sizes := [82.0, 38.0, 55.0, 78.0]
		var homes := [Vector2(670, 100), Vector2(585, 415), Vector2(685, 255), Vector2(680, 400)]
		for i in 4:
			pieces.append({"r": sizes[i], "home": homes[i], "at": homes[i], "shaft": -1})
		hint = "Dişlileri izlerine uyan millere tak"

	func _ready_now() -> bool:
		return pieces.filter(func(p): return p["shaft"] >= 0).size() == 3

	func press(at: Vector2) -> void:
		if _ready_now():
			grab_turn(CRANK)
			return
		for i in pieces.size():
			if at.distance_to(pieces[i]["at"]) < pieces[i]["r"] and pieces[i]["shaft"] < 0:
				held = i

	func move(at: Vector2) -> void:
		if held >= 0:
			pieces[held]["at"] = at
		elif down and _ready_now():
			amount += maxf(turned(CRANK), 0.0)
			if amount >= turns:
				done = true

	func release(at: Vector2) -> void:
		if held < 0:
			return
		var p: Dictionary = pieces[held]
		held = -1
		for i in 3:
			if at.distance_to(SHAFTS[i]) < 45.0 and absf(p["r"] - SIZES[i]) < 1.0:
				p["at"] = SHAFTS[i]
				p["shaft"] = i
				if _ready_now():
					hint = "Şimdi kolu SAAT YÖNÜNDE çevir, makine çalışsın"
				return
		p["at"] = p["home"]

	func draw(c: Board) -> void:
		c.draw_rect(Rect2(50, 50, 480, 370), Color(0.16, 0.17, 0.19))
		c.draw_rect(Rect2(50, 50, 480, 370), IRON.lightened(0.2), false, 6.0)
		for i in 3:
			c.draw_arc(SHAFTS[i], SIZES[i], 0, TAU, 48, Color(0.55, 0.5, 0.4, 0.5), 3.0, true)
			c.draw_circle(SHAFTS[i], 12, STEEL)
		var a := amount * TAU
		for p: Dictionary in pieces:
			var turn: float = 0.0 if p["shaft"] < 0 else (-a * 82.0 / 55.0 if p["shaft"] == 1 else a * 82.0 / float(p["r"]))
			c.gear(p["at"], p["r"], turn, BRASS if p["shaft"] == 1 else STEEL)
		if _ready_now():
			var hand := (mouse - CRANK).normalized() if down else Vector2.from_angle(a)
			c.draw_line(CRANK, CRANK + hand * 125.0, Color(0.75, 0.12, 0.08), 16.0, true)
			c.draw_circle(CRANK + hand * 125.0, 20, Color(0.3, 0.18, 0.08))
			c.ring(CRANK, 100, amount / turns)


# ---------------------------------------------------------------- silindir: segman ve basınç

class Piston extends Game:
	const RING := Vector2(640, 330)
	const GROOVE := Vector2(300, 210)
	var ring_at := RING
	var held := false
	var level := 0.2
	var band := 0.55
	var kept := 0.0
	var need := 3.5
	var _t := 0.0

	func start() -> void:
		need = 6.5 if hard else 3.5
		hint = "Yeni segmanı tut, pistonun üstündeki yuvaya tak"

	func press(at: Vector2) -> void:
		held = ring_at != GROOVE and at.distance_to(ring_at) < 75.0

	func move(at: Vector2) -> void:
		if held:
			ring_at = at

	func release(at: Vector2) -> void:
		if held:
			held = false
			ring_at = GROOVE if at.distance_to(GROOVE) < 65.0 else RING
			if ring_at == GROOVE:
				hint = "Basılı tutup bırakarak ibreyi yeşil bölgede tut"

	func tick(delta: float) -> void:
		if ring_at != GROOVE:
			return
		_t += delta
		band = 0.55 + 0.24 * sin(_t * 0.9)
		level = clampf(level + (0.62 if down else -0.5) * delta, 0.0, 1.0)
		if absf(level - band) < 0.1:
			kept += delta
			if kept >= need:
				done = true
		else:
			kept = maxf(kept - delta * 0.3, 0.0)

	func draw(c: Board) -> void:
		c.draw_rect(Rect2(150, 70, 300, 330), Color(0.2, 0.21, 0.24))
		c.draw_rect(Rect2(185, 70, 230, 330), Color(0.07, 0.07, 0.08))
		var lift := 26.0 * sin(_t * 6.0) if ring_at == GROOVE else 0.0
		c.draw_rect(Rect2(192, 180 + lift, 216, 100), STEEL)
		c.draw_rect(Rect2(192, 202 + lift, 216, 15), STEEL.darkened(0.6))
		c.draw_rect(Rect2(284, 280 + lift, 32, 120 - lift), STEEL.darkened(0.25))
		c.draw_rect(Rect2(560, 280, 170, 100), Color(0.32, 0.27, 0.2))
		var at := ring_at if ring_at != GROOVE else Vector2(300, 210 + lift)
		c.draw_rect(Rect2(at - Vector2(108, 7), Vector2(216, 14)) if ring_at == GROOVE or held else Rect2(at - Vector2(75, 6), Vector2(150, 12)), BRASS)
		if ring_at != GROOVE:
			c.write("SEGMAN", RING + Vector2(0, 40))
			return
		var bar := Rect2(560, 60, 46, 200)
		c.draw_rect(bar, Color(0.05, 0.05, 0.05))
		c.draw_rect(Rect2(560, 260 - (band + 0.1) * 200, 46, 40), Color(0.15, 0.5, 0.2))
		c.draw_rect(Rect2(550, 257 - level * 200, 66, 6), Color(1.0, 0.35, 0.2))
		c.write("BUHAR", Vector2(583, 45))
		c.ring(Vector2(680, 160), 42, kept / need)


# ---------------------------------------------------------------- tampon: ezikleri çekiçle

class Dents extends Game:
	var dents: Array = []        # {at, ok}
	var meter := 0.0
	var _t := 0.0
	var _flash := 0.0
	var _hit := Vector2.ZERO

	func start() -> void:
		for i in (8 if hard else 5):
			dents.append({"at": Vector2(110 + i * (430.0 / (7 if hard else 4)), 235 + rng.randf_range(-85, 85)), "ok": false})
		hint = "İbre yeşile gelince eziğin üstüne vur"

	func press(at: Vector2) -> void:
		_flash = 0.15
		_hit = at
		for d: Dictionary in dents:
			if not d["ok"] and at.distance_to(d["at"]) < 44.0:
				if absf(meter) < 0.24:
					d["ok"] = true
					hint = "Güzel! Sıradaki ezik"
				else:
					hint = "Zamanı kaçırdın: ibre YEŞİLDEYKEN vur"
		if dents.all(func(d): return d["ok"]):
			done = true

	func tick(delta: float) -> void:
		_t += delta
		meter = sin(_t * (4.2 if hard else 3.4))
		_flash = maxf(_flash - delta, 0.0)

	func draw(c: Board) -> void:
		c.draw_rect(Rect2(50, 95, 560, 280), Color(0.55, 0.1, 0.08))
		c.draw_rect(Rect2(50, 95, 560, 280), Color(0.85, 0.65, 0.22), false, 6.0)
		for d: Dictionary in dents:
			if d["ok"]:
				c.draw_circle(d["at"], 30, Color(0.62, 0.13, 0.1))
			else:
				c.draw_circle(d["at"], 36, Color(0.32, 0.05, 0.04))
				c.draw_arc(d["at"], 36, 2.4, 5.2, 20, Color(0.15, 0.02, 0.02), 6.0, true)
				c.draw_arc(d["at"], 30, -0.8, 1.6, 20, Color(0.8, 0.3, 0.25), 3.0, true)
		c.draw_rect(Rect2(665, 95, 50, 280), Color(0.05, 0.05, 0.05))
		c.draw_rect(Rect2(665, 235 - 0.24 * 140, 50, 0.48 * 140), Color(0.15, 0.5, 0.2))
		c.draw_rect(Rect2(655, 231 + meter * 135, 70, 8), Color(1.0, 0.85, 0.4))
		var at := _hit if _flash > 0.0 else mouse
		var lean := 0.9 if _flash > 0.0 else 0.2
		var hand := Vector2.from_angle(lean)
		c.draw_line(at + hand * 14.0, at + hand * 150.0, Color(0.45, 0.28, 0.14), 13.0, true)
		c.draw_line(at - hand.orthogonal() * 34.0, at + hand.orthogonal() * 34.0, STEEL, 34.0, true)


# ---------------------------------------------------------------- fren: hortumlar ve kelepçe

class Hoses extends Game:
	const COLORS := [Color(0.85, 0.2, 0.15), Color(0.25, 0.55, 0.95), Color(0.95, 0.8, 0.2), Color(0.3, 0.8, 0.35)]
	const CLAMP := Vector2(390, 235)
	var right: Array = []        # sağdaki sıra -> renk
	var joined: Array = []       # bağlanan renkler
	var from := -1
	var amount := 0.0
	var turns := 2.0

	func start() -> void:
		turns = 3.5 if hard else 1.5
		right = [0, 1, 2, 3]
		while right == [0, 1, 2, 3]:
			for i in range(3, 0, -1):
				var k := rng.randi_range(0, i)
				var t: int = right[i]
				right[i] = right[k]
				right[k] = t
		hint = "Kopan hortumları aynı renkteki uca sürükle"

	func _left(i: int) -> Vector2:
		return Vector2(120, 85 + i * 100)

	func _end(i: int) -> Vector2:
		return Vector2(660, 85 + i * 100)

	func press(at: Vector2) -> void:
		if joined.size() == 4:
			grab_turn(CLAMP)
			return
		for i in 4:
			if at.distance_to(_left(i)) < 45.0 and not joined.has(i):
				from = i

	func move(_at: Vector2) -> void:
		if down and joined.size() == 4:
			amount += maxf(turned(CLAMP), 0.0)
			if amount >= turns:
				done = true

	func release(at: Vector2) -> void:
		if from < 0:
			return
		for k in 4:
			if at.distance_to(_end(k)) < 50.0:
				if right[k] == from:
					joined.append(from)
					if joined.size() == 4:
						hint = "Kelepçeyi SAAT YÖNÜNDE çevirip sık"
				else:
					hint = "O renk tutmuyor, hava kaçırır!"
		from = -1

	func _hose(c: Board, a: Vector2, b: Vector2, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 21:
			var t := i / 20.0
			points.append(a.lerp(b, t) + Vector2(0, sin(t * PI) * 34.0))
		c.draw_polyline(points, Color(0.03, 0.03, 0.03), 24.0, true)
		c.draw_polyline(points, color.darkened(0.35), 16.0, true)

	func draw(c: Board) -> void:
		c.draw_rect(Rect2(0, 0, 105, SIZE.y), IRON)
		c.draw_rect(Rect2(675, 0, 105, SIZE.y), IRON)
		for i in 4:
			if joined.has(i):
				_hose(c, _left(i), _end(right.find(i)), COLORS[i])
			elif from == i:
				_hose(c, _left(i), mouse, COLORS[i])
			for at: Vector2 in [_left(i), _end(right.find(i))]:
				c.draw_circle(at, 27, BRASS.darkened(0.2))
				c.draw_circle(at, 19, COLORS[i])
		if joined.size() == 4:
			c.draw_circle(CLAMP, 62, IRON.lightened(0.15))
			var a := amount * TAU
			c.draw_circle(CLAMP, 44, STEEL)
			c.draw_line(CLAMP - Vector2.from_angle(a) * 34.0, CLAMP + Vector2.from_angle(a) * 34.0, IRON, 9.0)
			c.ring(CLAMP, 78, amount / turns)


# ---------------------------------------------------------------- jeneratör: fırçalar ve ip

class Dynamo extends Game:
	const CENTER := Vector2(280, 215)
	const HANDLE := Vector2(640, 120)
	var brushes: Array = []      # {at, home, slot, old, state}
	var held := -1
	var pulls := 0
	var need := 3
	var pull := 0.0              # ip ne kadar çekildi
	var speed := 0.0
	var spin := 0.0
	var _time := 0.0

	func start() -> void:
		need = 5 if hard else 3
		for i in 2:
			var slot := Vector2(280 + (-128 if i == 0 else 128), 215)
			brushes.append({"at": slot, "slot": slot, "home": slot, "old": true, "ok": false})
		for i in 2:
			var home := Vector2(110 + i * 90, 415)
			brushes.append({"at": home, "slot": Vector2(280 + (-128 if i == 0 else 128), 215), "home": home, "old": false, "ok": false})
		hint = "Aşınmış iki fırçayı tutup dışarı at"

	func _old_out() -> bool:
		return brushes[0]["ok"] and brushes[1]["ok"]

	func _fitted() -> bool:
		return brushes[2]["ok"] and brushes[3]["ok"]

	func press(at: Vector2) -> void:
		held = -1
		if _fitted():
			if at.distance_to(HANDLE + Vector2(0, pull)) < 60.0:
				held = 9
				_time = 0.0
			return
		for i in 4:
			var b: Dictionary = brushes[i]
			if not b["ok"] and at.distance_to(b["at"]) < 48.0 and (b["old"] or _old_out()):
				held = i

	func move(at: Vector2) -> void:
		if held == 9:
			pull = clampf(at.y - HANDLE.y, 0.0, 290.0)
		elif held >= 0:
			brushes[held]["at"] = at

	func release(at: Vector2) -> void:
		if held == 9:
			if pull > 230.0 and _time < 0.9:
				pulls += 1
				speed = minf(speed + 9.0, 26.0)
				hint = "Bir daha!  (%d/%d)" % [pulls, need]
				if pulls >= need:
					done = true
			else:
				hint = "Yavaş oldu: ipi HIZLICA sonuna kadar çek"
		elif held >= 0:
			var b: Dictionary = brushes[held]
			if b["old"]:
				b["ok"] = at.distance_to(b["slot"]) > 110.0
				b["at"] = Vector2(-200, -200) if b["ok"] else b["slot"]
				if _old_out():
					hint = "Yeni kömür fırçaları yuvalarına tak"
			else:
				for slot: Vector2 in [brushes[0]["slot"], brushes[1]["slot"]]:
					if at.distance_to(slot) < 60.0 and not brushes.slice(2).any(func(o): return o["ok"] and o["at"] == slot):
						b["at"] = slot
						b["ok"] = true
				if not b["ok"]:
					b["at"] = b["home"]
				if _fitted():
					hint = "İpin kolunu tut, HIZLICA aşağı çekip bırak"
		held = -1

	func tick(delta: float) -> void:
		_time += delta
		if held != 9:
			pull = maxf(pull - delta * 900.0, 0.0)
		speed = maxf(speed - delta * 3.0, 0.0)
		spin += speed * delta

	func draw(c: Board) -> void:
		c.draw_rect(Rect2(60, 60, 440, 310), Color(0.12, 0.22, 0.18))
		c.draw_circle(CENTER, 98, Color(0.55, 0.3, 0.14))
		for i in 12:
			c.draw_line(CENTER + Vector2.from_angle(spin + i * TAU / 12.0) * 34.0, CENTER + Vector2.from_angle(spin + i * TAU / 12.0) * 95.0, Color(0.85, 0.5, 0.22), 6.0)
		c.draw_circle(CENTER, 30, STEEL)
		for x: float in [152.0, 408.0]:
			c.draw_rect(Rect2(x - 32, 188, 64, 54), Color(0.03, 0.03, 0.03))
		if speed > 4.0:
			for x: float in [185.0, 375.0]:
				c.draw_circle(Vector2(x, 215 + rng.randf_range(-12, 12)), rng.randf_range(3, 9), Color(0.7, 0.85, 1.0))
		for b: Dictionary in brushes:
			var size := Vector2(38, 34) if b["old"] else Vector2(56, 44)
			c.draw_rect(Rect2(b["at"] - size / 2.0, size), Color(0.3, 0.27, 0.25) if b["old"] else Color(0.13, 0.13, 0.15))
			c.draw_rect(Rect2(b["at"] - size / 2.0, size), BRASS if not b["old"] else Color(0.5, 0.3, 0.2), false, 3.0)
		c.write("YENİ FIRÇALAR", Vector2(155, 460))
		c.draw_circle(HANDLE + Vector2(0, -50), 34, IRON)
		c.draw_line(HANDLE + Vector2(0, -50), HANDLE + Vector2(0, pull), Color(0.8, 0.72, 0.5), 5.0)
		c.draw_line(HANDLE + Vector2(-34, pull), HANDLE + Vector2(34, pull), Color(0.6, 0.3, 0.12) if _fitted() else Color(0.3, 0.25, 0.2), 20.0)


# ---------------------------------------------------------------- boru: çatlağı lehimle

class Weld extends Game:
	var path: Array = []
	var at_point := 0
	var passes := 1
	var heat := 0.0

	func start() -> void:
		passes = 2 if hard else 1
		_make()
		hint = "Alevi çatlağın solundan başlat, basılı tutup YAVAŞÇA çizgiyi izle"

	func _make() -> void:
		path.clear()
		at_point = 0
		var y := 235.0
		for i in 33:
			y = clampf(y + rng.randf_range(-19, 19), 165, 305)
			path.append(Vector2(110 + i * 17.5, y))

	func tick(delta: float) -> void:
		heat = move_toward(heat, 1.0 if down else 0.0, delta * 3.0)
		if not down or at_point >= path.size():
			return
		var target: Vector2 = path[at_point]
		if mouse.distance_to(target) < 24.0:
			_step += delta
			if _step > 0.045:
				_step = 0.0
				at_point += 1
		elif at_point > 0 and mouse.distance_to(target) > 62.0:
			at_point = maxi(at_point - 2, 0)
			hint = "Çizgiden çıktın, lehim soğudu! Kaldığın yere dön"
		if at_point >= path.size():
			passes -= 1
			if passes <= 0:
				done = true
			else:
				hint = "Parça yok: bir kat daha lehim ister"
				_make()

	var _step := 0.0

	func draw(c: Board) -> void:
		c.draw_rect(Rect2(20, 135, 740, 200), Color(0.6, 0.31, 0.15))
		c.draw_rect(Rect2(20, 150, 740, 26), Color(0.82, 0.5, 0.28))
		for x: float in [40.0, 710.0]:
			c.draw_rect(Rect2(x, 120, 34, 230), BRASS)
		c.draw_polyline(PackedVector2Array(path), Color(0.05, 0.02, 0.01), 7.0, true)
		if at_point > 1:
			c.draw_polyline(PackedVector2Array(path.slice(0, at_point)), Color(0.85, 0.87, 0.9), 13.0, true)
		if at_point < path.size():
			c.draw_arc(path[at_point], 20, 0, TAU, 24, Color(1, 0.9, 0.4, 0.8), 3.0, true)
		if heat > 0.05:
			c.draw_circle(mouse, 20.0 * heat, Color(1.0, 0.6, 0.15, 0.55))
			c.draw_circle(mouse, 9.0 * heat, Color(0.8, 0.92, 1.0))
		c.draw_line(mouse + Vector2(10, 14), mouse + Vector2(85, 120), BRASS, 14.0, true)


# ---------------------------------------------------------------- mutfak aleti: rezistans değiştir

class Coil extends Game:
	const PLATE := Vector2(290, 230)
	const NEW := Vector2(660, 150)
	const BIN := Vector2(660, 385)
	var screws := [0.0, 0.0]     # 0 sıkı, 1 sökülmüş
	var step := 0                # 0 sök, 1 eskiyi at, 2 yeniyi tak, 3 sık
	var old_at := PLATE
	var new_at := NEW
	var held := ""
	var turning := -1
	var turns := 1.0

	func start() -> void:
		turns = 2.0 if hard else 1.0
		hint = "Vidaları SAATİN TERSİNE çevirip sök"

	func _screw(i: int) -> Vector2:
		return PLATE + Vector2(-165 + i * 330, 0)

	func press(at: Vector2) -> void:
		held = ""
		turning = -1
		if step in [0, 3]:
			for i in 2:
				if at.distance_to(_screw(i)) < 95.0:
					turning = i
					grab_turn(_screw(i))
		elif step == 1 and at.distance_to(old_at) < 110.0:
			held = "old"
		elif step == 2 and at.distance_to(new_at) < 90.0:
			held = "new"

	func move(at: Vector2) -> void:
		if held == "old":
			old_at = at
		elif held == "new":
			new_at = at
		elif down and turning >= 0:
			var d := turned(_screw(turning))
			screws[turning] = clampf(screws[turning] - d / turns, 0.0, 1.0)
			if step == 0 and screws.min() >= 1.0:
				step = 1
				hint = "Yanık rezistansı çöpe at"
			elif step == 3 and screws.max() <= 0.0:
				done = true

	func release(at: Vector2) -> void:
		if held == "old":
			if at.distance_to(BIN) < 95.0:
				step = 2
				old_at = BIN
				hint = "Yeni rezistansı yerine tak"
			else:
				old_at = PLATE
		elif held == "new":
			if at.distance_to(PLATE) < 80.0:
				new_at = PLATE
				step = 3
				hint = "Vidaları SAAT YÖNÜNDE çevirip sık"
			else:
				new_at = NEW
		held = ""
		turning = -1

	func _coil(c: Board, at: Vector2, color: Color, k: float) -> void:
		var points := PackedVector2Array()
		for i in 49:
			var t := i / 48.0
			points.append(at + Vector2(-120 + 240 * t, sin(t * TAU * 6.0) * 42.0) * k)
		c.draw_polyline(points, color, 9.0 * k, true)

	func draw(c: Board) -> void:
		c.draw_rect(Rect2(60, 80, 460, 300), STEEL.darkened(0.45))
		c.draw_rect(Rect2(150, 150, 280, 160), Color(0.05, 0.05, 0.05))
		c.draw_rect(Rect2(BIN - Vector2(75, 55), Vector2(150, 110)), Color(0.28, 0.29, 0.31))
		c.write("ÇÖP", BIN + Vector2(0, 80))
		if step < 3:
			c.write("YENİ REZİSTANS", NEW + Vector2(0, 62))
		_coil(c, old_at, Color(0.12, 0.09, 0.08), 0.5 if old_at == BIN else 1.0)
		_coil(c, new_at, Color(0.95, 0.45, 0.15) if step == 3 else Color(0.8, 0.6, 0.45), 1.0 if new_at != NEW else 0.6)
		for i in 2:
			var at := _screw(i)
			var out: float = screws[i]
			c.draw_circle(at, 28.0 + 8.0 * out, STEEL.lightened(0.15))
			var a: float = -out * TAU * turns
			c.draw_line(at - Vector2.from_angle(a) * 22.0, at + Vector2.from_angle(a) * 22.0, IRON, 7.0)
			if step in [0, 3]:
				c.ring(at, 50, out if step == 0 else 1.0 - out)


# ---------------------------------------------------------------- cam: tahtaları çak

class Planks extends Game:
	const FRAME := Rect2(90, 60, 400, 350)
	const HITS := 3
	var planks: Array = []       # {at, home, slot, fixed}
	var nails := {}              # "tahta:uç" -> vuruş
	var held := -1
	var _swing := 0.0

	func start() -> void:
		for i in 3:
			var home := Vector2(650, 110 + i * 105)
			planks.append({"at": home, "home": home, "slot": -1})
		hint = "Tahtaları kırık camın üstüne sürükle"

	func _slot(i: int) -> Vector2:
		return Vector2(290, 118 + i * 117)

	func _nail(slot: int, end: int) -> Vector2:
		return _slot(slot) + Vector2(-170 + 340 * end, 0)

	func press(at: Vector2) -> void:
		held = -1
		_swing = 0.14
		for i in 3:
			if planks[i]["slot"] < 0 and absf(at.x - planks[i]["at"].x) < 110.0 and absf(at.y - planks[i]["at"].y) < 40.0:
				held = i
				return
		for p: Dictionary in planks:
			if p["slot"] >= 0:
				for end in 2:
					if at.distance_to(_nail(p["slot"], end)) < 36.0:
						var key := "%d:%d" % [p["slot"], end]
						nails[key] = mini(int(nails.get(key, 0)) + 1, HITS)
		if nails.size() == 6 and nails.values().all(func(n): return n >= HITS):
			done = true

	func move(at: Vector2) -> void:
		if held >= 0:
			planks[held]["at"] = at

	func release(at: Vector2) -> void:
		if held < 0:
			return
		var p: Dictionary = planks[held]
		held = -1
		if FRAME.grow(20).has_point(at):
			for i in [clampi(int((at.y - 60) / 117.0), 0, 2), 0, 1, 2]:
				if not planks.any(func(o): return o["slot"] == i):
					p["slot"] = i
					p["at"] = _slot(i)
					break
			hint = "Altı çiviye üçer kere vur"
		else:
			p["at"] = p["home"]

	func tick(delta: float) -> void:
		_swing = maxf(_swing - delta, 0.0)

	func draw(c: Board) -> void:
		c.draw_rect(FRAME.grow(26), Color(0.45, 0.28, 0.14))
		c.draw_rect(FRAME, Color(0.04, 0.07, 0.13))
		for i in 14:      # yağmur ve kırıklar
			var x := FRAME.position.x + 15 + i * 28.0
			var y := FRAME.position.y + fmod(Time.get_ticks_msec() * 0.35 + i * 97.0, 320.0)
			c.draw_line(Vector2(x, y), Vector2(x - 5, y + 24), Color(0.6, 0.75, 0.9, 0.5), 2.0)
			var up := i % 2 == 0
			var base := FRAME.position.y if up else FRAME.end.y
			c.draw_colored_polygon(PackedVector2Array([Vector2(x - 14, base), Vector2(x + 14, base), Vector2(x + 3, base + (60.0 + 13.0 * (i % 5)) * (1 if up else -1))]), Color(0.72, 0.85, 0.93, 0.75))
		for p: Dictionary in planks:
			var wide := 392.0 if p["slot"] >= 0 else (392.0 if held >= 0 and planks[held] == p else 210.0)
			c.draw_rect(Rect2(p["at"] - Vector2(wide / 2.0, 38), Vector2(wide, 76)), Color(0.6, 0.41, 0.22))
			for k in 3:
				c.draw_line(p["at"] + Vector2(-wide / 2.0 + 8, -18 + k * 18), p["at"] + Vector2(wide / 2.0 - 8, -15 + k * 17), Color(0.45, 0.29, 0.14), 2.0)
			if p["slot"] >= 0:
				for end in 2:
					var n: int = nails.get("%d:%d" % [p["slot"], end], 0)
					var at := _nail(p["slot"], end)
					c.draw_line(at, at + Vector2(0, -26 + n * 8.0), STEEL, 5.0)
					c.draw_circle(at + Vector2(0, -26 + n * 8.0), 9, STEEL if n < HITS else IRON.lightened(0.2))
		var hand := Vector2.from_angle(0.9 if _swing > 0.0 else 0.3)
		if held < 0:
			c.draw_line(mouse + hand * 12.0, mouse + hand * 115.0, Color(0.42, 0.26, 0.12), 11.0, true)
			c.draw_line(mouse - hand.orthogonal() * 24.0, mouse + hand.orthogonal() * 24.0, STEEL, 26.0, true)


# ---------------------------------------------------------------- sökük ray: travers, ray, çivi

class Rails extends Game:
	const SLOTS := [150.0, 270.0, 390.0, 510.0]
	const RAIL_Y := [165.0, 305.0]
	const HITS := 2
	var ties: Array = []         # {at, home, slot}
	var rails: Array = []        # {at, home, slot}
	var spikes := {}             # "travers:ray" -> vuruş
	var held: Dictionary = {}
	var _swing := 0.0

	func start() -> void:
		for i in 4:
			var home := Vector2(655 + (i % 2) * 62, 105 + (i / 2) * 26 + i * 12)
			ties.append({"at": home, "home": home, "slot": -1, "turn": 0.25 * (i - 1.5)})
		for i in 2:
			var home := Vector2(330, 425 + i * 24)
			rails.append({"at": home, "home": home, "slot": -1})
		_say()

	func _all_in(list: Array) -> bool:
		return list.all(func(p): return p["slot"] >= 0)

	func _say() -> void:
		hint = "Traversleri yerlerine koy" if not _all_in(ties) else ("Rayları traverslerin üstüne oturt" if not _all_in(rails) else "Çivileri çak: her birine %d vuruş" % HITS)

	func press(at: Vector2) -> void:
		if not _all_in(ties):
			for p: Dictionary in ties:
				if p["slot"] < 0 and at.distance_to(p["at"]) < 60.0:
					held = p
		elif not _all_in(rails):
			for p: Dictionary in rails:
				if p["slot"] < 0 and absf(at.y - p["at"].y) < 15.0 and absf(at.x - p["at"].x) < 290.0:
					held = p
		else:
			_swing = 0.12
			for i in 4:
				for k in 2:
					if at.distance_to(Vector2(SLOTS[i], RAIL_Y[k])) < 34.0:
						var key := "%d:%d" % [i, k]
						spikes[key] = mini(int(spikes.get(key, 0)) + 1, HITS)
			if spikes.size() == 8 and spikes.values().all(func(n): return n >= HITS):
				done = true

	func move(at: Vector2) -> void:
		if not held.is_empty():
			held["at"] = at

	func release(at: Vector2) -> void:
		if held.is_empty():
			return
		var p := held
		held = {}
		p["at"] = p["home"]
		if ties.has(p):
			for i in 4:
				if absf(at.x - SLOTS[i]) < 50.0 and at.y > 70.0 and at.y < 400.0 and not ties.any(func(o): return o["slot"] == i):
					p["slot"] = i
					p["at"] = Vector2(SLOTS[i], 235)
					break
		else:
			for i in 2:
				if absf(at.y - RAIL_Y[i]) < 45.0 and not rails.any(func(o): return o["slot"] == i):
					p["slot"] = i
					p["at"] = Vector2(330, RAIL_Y[i])
					break
		_say()

	func tick(delta: float) -> void:
		_swing = maxf(_swing - delta, 0.0)

	func _tie(c: Board, at: Vector2, turn: float) -> void:
		c.draw_set_transform(at, turn)
		c.draw_rect(Rect2(-24, -122, 48, 244), Color(0.36, 0.23, 0.13))
		for x: float in [-12.0, 3.0, 14.0]:
			c.draw_line(Vector2(x, -118), Vector2(x + 2, 118), Color(0.26, 0.16, 0.09), 2.0)
		c.draw_set_transform(Vector2.ZERO)

	func _rail(c: Board, at: Vector2) -> void:
		c.draw_rect(Rect2(at - Vector2(285, 11), Vector2(570, 22)), STEEL.darkened(0.45))
		c.draw_rect(Rect2(at - Vector2(285, 5), Vector2(570, 10)), STEEL)

	func draw(c: Board) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.27, 0.25, 0.22))
		var rock := RandomNumberGenerator.new()
		rock.seed = 3
		for i in 170:      # balast taşları
			c.draw_circle(Vector2(rock.randf() * SIZE.x, rock.randf() * SIZE.y), rock.randf_range(4, 11), Color(0.36, 0.34, 0.31).darkened(rock.randf() * 0.35))
		for y: float in RAIL_Y:      # iki uçtaki sağlam ray
			for x: float in [0.0, 590.0]:
				c.draw_rect(Rect2(x, y - 11, 45, 22), STEEL.darkened(0.45))
				c.draw_rect(Rect2(x, y - 5, 45, 10), STEEL)
		for i in 4:
			c.draw_rect(Rect2(SLOTS[i] - 26, 111, 52, 248), Color(0.95, 0.85, 0.5, 0.45), false, 2.0)
		for p: Dictionary in ties:
			_tie(c, p["at"], 0.0 if p["slot"] >= 0 or held == p else p["turn"])
		if _all_in(ties):
			for i in 2:
				if not rails.any(func(o): return o["slot"] == i):
					c.draw_rect(Rect2(45, RAIL_Y[i] - 12, 570, 24), Color(0.95, 0.85, 0.5, 0.45), false, 2.0)
		for p: Dictionary in rails:
			_rail(c, p["at"])
		if _all_in(rails):
			for i in 4:
				for k in 2:
					var n: int = spikes.get("%d:%d" % [i, k], 0)
					for side: float in [-1.0, 1.0]:
						var at := Vector2(SLOTS[i], RAIL_Y[k] + side * 17.0)
						c.draw_circle(at, 9.0 - n * 1.5, BRASS if n < HITS else IRON.lightened(0.25))
					if n < HITS:
						c.draw_arc(Vector2(SLOTS[i], RAIL_Y[k]), 32, 0, TAU, 28, Color(1.0, 0.85, 0.4, 0.8), 3.0, true)
			var hand := Vector2.from_angle(0.95 if _swing > 0.0 else 0.25)
			c.draw_line(mouse + hand * 12.0, mouse + hand * 150.0, Color(0.42, 0.26, 0.12), 12.0, true)
			c.draw_line(mouse - hand.orthogonal() * 30.0, mouse + hand.orthogonal() * 30.0, STEEL, 26.0, true)


# ---------------------------------------------------------------- çarşaf yıkama: tekneyi çevir, merdaneden geçir

class Wash extends Game:
	const TUB := Vector2(265, 250)
	const CRANK := Vector2(605, 215)
	const TURNS := 6.0
	const WRING := 4.0
	var washed := 0.0
	var wrung := 0.0
	var turn := 0.0
	var _spots: Array = []

	func start() -> void:
		hint = "Kolu çevir: çarşaflar temizlensin"
		for i in 16:
			_spots.append([Vector2.from_angle(i * 2.4) * (24.0 + 6.5 * i), 8.0 + rng.randf() * 11.0])

	func _at() -> Vector2:
		return TUB if washed < TURNS else CRANK

	func press(_a: Vector2) -> void:
		grab_turn(_at())

	func move(_a: Vector2) -> void:
		if not down:
			return
		var step := absf(turned(_at()))
		turn += step * TAU
		if washed < TURNS:
			washed = minf(washed + step, TURNS)
			if washed >= TURNS:
				hint = "Şimdi merdaneyi çevir: suyunu sık"
				turn = 0.0
				grab_turn(CRANK)
		else:
			wrung += step
			if wrung >= WRING:
				done = true

	func draw(c: Board) -> void:
		var share := washed / TURNS
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.3, 0.2, 0.12))
		for i in 9:
			c.draw_line(Vector2(0, 52 * i), Vector2(SIZE.x, 52 * i), Color(0.22, 0.14, 0.08), 3.0)
		# tekne
		c.draw_circle(TUB, 205, Color(0.42, 0.27, 0.14))
		c.draw_arc(TUB, 198, 0, TAU, 60, IRON, 7.0, true)
		c.draw_circle(TUB, 182, Color(0.55, 0.72, 0.82).lerp(Color(0.42, 0.4, 0.32), sin(share * PI) * 0.8))
		if washed < TURNS:
			c.draw_set_transform(TUB, turn * 0.5)
			var cloth := PackedVector2Array()
			for i in 18:
				cloth.append(Vector2.from_angle(TAU * i / 18.0) * (128.0 + 20.0 * sin(i * 2.0 + turn)))
			c.draw_colored_polygon(cloth, Color(0.74, 0.7, 0.58).lerp(Color(0.97, 0.97, 0.95), share))
			for i in 7:
				c.draw_arc(Vector2.from_angle(i * 0.9) * 55.0, 34, i, i + 1.6, 12, Color(0.6, 0.58, 0.5, 0.6), 3.0, true)
			for spot: Array in _spots:
				c.draw_circle(spot[0], spot[1] * (1.0 - share), Color(0.42, 0.3, 0.16, 0.85))
			c.draw_set_transform(Vector2.ZERO)
		for i in 22:      # köpük
			var a := i * 1.7 + turn * 0.3
			c.draw_circle(TUB + Vector2.from_angle(a) * (110.0 + 62.0 * absf(sin(i * 5.1))), 6.0 + 9.0 * absf(sin(i * 3.3)), Color(1, 1, 1, 0.55 * minf(share * 4.0, 1.0)))
		if washed < TURNS:
			var hand := TUB + Vector2.from_angle(turn) * 120.0
			c.draw_line(TUB, hand, Color(0.36, 0.22, 0.1), 17.0, true)
			c.draw_circle(TUB, 17, IRON)
			c.draw_circle(hand, 21, BRASS)
			c.ring(TUB, 216, share)
		# merdane
		c.draw_rect(Rect2(500, 95, 26, 320), Color(0.36, 0.22, 0.1))
		c.draw_rect(Rect2(690, 95, 26, 320), Color(0.36, 0.22, 0.1))
		if washed >= TURNS:
			var k := wrung / WRING
			c.draw_rect(Rect2(545, 215 - 170 * (1.0 - k), 125, 170 * (1.0 - k)), Color(0.85, 0.9, 0.93))
			c.draw_rect(Rect2(540, 235, 135, 175 * k), Color(0.97, 0.97, 0.95))
			for i in 5:
				if down:
					c.draw_line(Vector2(555 + i * 25, 262 + fmod(turn * 30.0 + i * 37, 120.0)), Vector2(555 + i * 25, 274 + fmod(turn * 30.0 + i * 37, 120.0)), Color(0.6, 0.8, 0.95, 0.9), 4.0)
		for y: float in [198.0, 232.0]:
			c.draw_rect(Rect2(522, y - 17, 172, 34), Color(0.8, 0.72, 0.56))
			c.draw_rect(Rect2(522, y - 5, 172, 6), Color(0.9, 0.84, 0.7))
		if washed >= TURNS:
			var hand := CRANK + Vector2.from_angle(turn) * 72.0
			c.draw_circle(CRANK, 22, IRON)
			c.draw_line(CRANK, hand, STEEL, 13.0, true)
			c.draw_circle(hand, 19, BRASS)
			c.ring(CRANK, 105, wrung / WRING)


# ---------------------------------------------------------------- yatak yapma: çarşafı ger, yastık, battaniye

class MakeBed extends Game:
	const BED := Rect2(150, 95, 480, 290)
	var corners: Array = []      # çarşafın köşeleri {at, goal, set}
	var pillow := {"at": Vector2(700, 110), "set": false}
	var blanket := {"at": 650.0, "set": false}
	var held = null

	func start() -> void:
		hint = "Çarşafın dört köşesini yatağın köşelerine ger"
		var middle := BED.get_center()
		var goals := [BED.position, Vector2(BED.end.x, BED.position.y), BED.end, Vector2(BED.position.x, BED.end.y)]
		for i in 4:
			corners.append({"at": middle + (goals[i] - middle) * 0.42 + Vector2(rng.randf_range(-22, 22), rng.randf_range(-18, 18)), "goal": goals[i], "set": false})

	func _stretched() -> bool:
		return corners.all(func(q): return q["set"])

	func press(at: Vector2) -> void:
		held = null
		if not _stretched():
			for q: Dictionary in corners:
				if not q["set"] and at.distance_to(q["at"]) < 38.0:
					held = q
		elif not pillow["set"]:
			if at.distance_to(pillow["at"]) < 75.0:
				held = pillow
		elif absf(at.x - float(blanket["at"])) < 60.0:
			held = blanket

	func move(at: Vector2) -> void:
		if held == null:
			return
		if is_same(held, blanket):
			blanket["at"] = clampf(at.x, 285.0, 650.0)
			if blanket["at"] <= 300.0:
				blanket["set"] = true
				done = true
		else:
			held["at"] = at

	func release(at: Vector2) -> void:
		if held == null:
			return
		if is_same(held, pillow):
			if at.distance_to(Vector2(215, 240)) < 85.0:
				pillow["at"] = Vector2(215, 240)
				pillow["set"] = true
				hint = "Battaniyeyi ucundan tutup yastığa doğru çek"
		elif not is_same(held, blanket) and at.distance_to(held["goal"]) < 45.0:
			held["at"] = held["goal"]
			held["set"] = true
			if _stretched():
				hint = "Yastığı başucuna koy"
		held = null

	func draw(c: Board) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.33, 0.06, 0.09))
		for i in 12:
			c.draw_line(Vector2(i * 72, 0), Vector2(i * 72, SIZE.y), Color(0.38, 0.09, 0.12), 8.0)
		c.draw_rect(BED.grow(20), Color(0.27, 0.14, 0.06))
		c.draw_rect(Rect2(BED.position - Vector2(38, 24), Vector2(24, BED.size.y + 48)), Color(0.36, 0.19, 0.08))
		c.draw_rect(BED, Color(0.76, 0.72, 0.62))
		for i in 11:
			c.draw_line(BED.position + Vector2(0, 14 + i * 26), BED.position + Vector2(BED.size.x, 14 + i * 26), Color(0.3, 0.38, 0.52), 4.0)
		var points := PackedVector2Array()
		for i in 4:      # kenarlar gerilmedikçe içe çöker
			var a: Vector2 = corners[i]["at"]
			var b: Vector2 = corners[(i + 1) % 4]["at"]
			var slack := 0.0 if corners[i]["set"] and corners[(i + 1) % 4]["set"] else 0.18
			for k in 6:
				var t := k / 6.0
				points.append(a.lerp(b, t).lerp(BED.get_center(), slack * sin(t * PI)))
		c.draw_colored_polygon(points, Color(0.96, 0.96, 0.93))
		points.append(points[0])
		c.draw_polyline(points, Color(0.78, 0.78, 0.74), 3.0, true)
		if not _stretched():
			for i in 4:
				c.draw_line(corners[i]["at"], BED.get_center(), Color(0.85, 0.85, 0.82), 3.0, true)
			for q: Dictionary in corners:
				if not q["set"]:
					c.draw_arc(q["goal"], 20, 0, TAU, 24, Color(1.0, 0.85, 0.4, 0.8), 3.0, true)
					c.draw_circle(q["at"], 13, BRASS)
		if _stretched() and pillow["set"]:
			var x: float = blanket["at"]
			c.draw_rect(Rect2(x, BED.position.y - 8, BED.end.x + 12 - x, BED.size.y + 16), Color(0.45, 0.07, 0.12))
			c.draw_rect(Rect2(x, BED.position.y - 8, 34, BED.size.y + 16), Color(0.93, 0.92, 0.88))
			for i in 5:
				c.draw_line(Vector2(x + 34, 130 + i * 55), Vector2(BED.end.x + 10, 130 + i * 55), Color(0.55, 0.13, 0.18), 4.0)
			if not blanket["set"]:
				c.draw_line(Vector2(x - 12, 240), Vector2(x - 60, 240), BRASS, 5.0, true)
				c.draw_line(Vector2(x - 60, 240), Vector2(x - 42, 226), BRASS, 5.0, true)
				c.draw_line(Vector2(x - 60, 240), Vector2(x - 42, 254), BRASS, 5.0, true)
		if _stretched():
			if not pillow["set"]:
				c.draw_rect(Rect2(170, 150, 90, 180), Color(1.0, 0.85, 0.4, 0.8), false, 3.0)
			var p: Vector2 = pillow["at"]
			c.draw_rect(Rect2(p - Vector2(42, 85), Vector2(84, 170)), Color(0.99, 0.99, 0.97))
			c.draw_rect(Rect2(p - Vector2(42, 85), Vector2(84, 170)), Color(0.8, 0.8, 0.77), false, 4.0)
			c.draw_rect(Rect2(p - Vector2(30, 70), Vector2(60, 140)), Color(0.88, 0.88, 0.86), false, 2.0)


# ---------------------------------------------------------------- ekran

func setup(_day) -> void:
	layer = 5


static func make(what: String) -> Game:
	var part := what.split("|")
	var g: Game
	match part[0]:
		"kazan":
			var b := Bolt.new()
			b.steam = true
			b.turns = 4.0
			b.title = "KAZAN CIVATASI"
			g = b
		"kavrama":
			var b := Bolt.new()
			b.place = part[3] == "2"
			b.turns = 3.0 if b.place else 2.0
			b.title = "KAVRAMA CIVATASI"
			g = b
		"mutfak":
			g = Coil.new()
			g.title = "MUTFAK ALETİ TAMİRİ"
			g.hard = part[2] == "1"
		"pisir":      # yemek hazırlığı
			g = load("res://scripts/cook_games.gd").make(part[2])
			if part.size() > 3:      # fırına kaç tane birden
				g.many = clampi(int(part[3]), 1, 3)
		"wc", "sil", "radyo", "musluk":
			g = load("res://scripts/clean_games.gd").make(part[0])
		"asansor":
			g = load("res://scripts/lift_game.gd").Winch.new()
			g.title = "ASANSÖRÜ ÇALIŞTIR"
		"camasir":
			g = Wash.new()
			g.title = "ÇARŞAFLARI YIKA"
		"yatak":
			g = MakeBed.new()
			g.title = "YATAĞI YAP"
		"ray":
			g = Rails.new()
			g.title = "SÖKÜK RAYI ONAR"
		"cam":
			g = Planks.new()
			g.title = "KIRIK CAMI KAPAT"
		"parca":
			g = {"makine": Gears, "silindir": Piston, "tampon": Dents, "fren": Hoses, "jenerator": Dynamo, "boru1": Weld, "boru2": Weld}[part[1]].new()
			g.title = {"makine": "LOKOMOTİF MAKİNESİ", "silindir": "SAĞ SİLİNDİR", "tampon": "ÖN TAMPON", "fren": "FREN BORUSU",
					"jenerator": "JENERATÖR", "boru1": "BUHAR BORUSU", "boru2": "BUHAR BORUSU"}[part[1]]
			g.hard = part[2] == "1"
	g.rng.randomize()
	return g


func open(what: String) -> void:
	if is_open:
		return
	job = what
	game = make(what)
	game.start()
	is_open = true
	_end_in = -1.0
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
	var sheet := UI.panel(center, UI.DARK, BRASS, 16)
	var box := UI.vbox(sheet, 10)
	UI.label(box, game.title + ("   (yedek parça yok, uzun sürer)" if game.hard else ""), 22, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	_label = UI.label(box, game.hint, 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_board = Board.new()
	_board.ui = self
	_board.custom_minimum_size = SIZE
	_board.clip_contents = true
	box.add_child(_board)
	UI.label(box, "E: vazgeç", 15, Color(0.7, 0.7, 0.7), HORIZONTAL_ALIGNMENT_CENTER)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	Input.mouse_mode = _mouse_before
	closed.emit()


func pointer(at: Vector2, pressed: bool) -> void:
	if not is_open or game.done:
		return
	game.mouse = at
	game.down = pressed
	if pressed:
		game.press(at)
	else:
		game.release(at)


func drag(at: Vector2) -> void:
	if not is_open or game.done:
		return
	game.mouse = at
	game.move(at)


func _process(delta: float) -> void:
	if not is_open:
		return
	if _end_in >= 0.0:
		_end_in -= delta
		if _end_in < 0.0:
			var ready_job := job
			close()
			finished.emit(ready_job)
		return
	if not game.done:
		game.tick(delta)
	_label.text = game.hint
	_board.queue_redraw()
	if game.done:
		_label.text = "TAMAM!"
		_label.add_theme_color_override("font_color", GOOD)
		_end_in = 0.45
