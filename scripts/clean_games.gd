extends RefCounted
## Temizlik ve oda tamiri oyunları: tuvalet, paspas, radyo, musluk.

const Base = preload("res://scripts/repair_ui.gd")
const Cook = preload("res://scripts/cook_games.gd")
const SIZE := Vector2(780, 470)
const STEEL := Color(0.62, 0.64, 0.68)
const BRASS := Color(0.86, 0.66, 0.26)
const IRON := Color(0.2, 0.21, 0.23)
const GOOD := Color(0.35, 0.95, 0.45)
const WOOD := Color(0.45, 0.28, 0.14)
const WHITE := Color(0.95, 0.96, 0.95)


static func make(what: String):
	var g = {"wc": Toilet, "sil": Mop, "radyo": Radio, "musluk": Tap}[what].new()
	g.title = {"wc": "TUVALETİ TEMİZLE", "sil": "YERİ PASPASLA", "radyo": "RADYOYU TAMİR ET", "musluk": "MUSLUĞU TAMİR ET"}[what]
	return g


# ---------------------------------------------------------------- tuvalet: ov, kâğıdı tak, zinciri çek

class Toilet extends Cook.Cook:
	const BOWL := Vector2(290, 265)
	const HOLDER := Vector2(620, 185)
	const SHELF := Vector2(640, 390)
	const CHAIN := Vector2(470, 95)
	var stains: Array = []       # [yer, kalan]
	var pull := 0.0
	var _before := Vector2.ZERO

	func start() -> void:
		hint = "Fırçayı basılı tutup lekeleri ov"
		at = SHELF
		for i in 9:
			stains.append([BOWL + Vector2.from_angle(i * 2.4) * Vector2(24 + 9.0 * i, 16 + 6.5 * i), 1.0, 13.0 + rng.randf() * 10.0])

	func press(p: Vector2) -> void:
		_before = p
		if stage == 1:
			held = p.distance_to(at) < 60.0
		elif stage == 2:
			held = p.distance_to(CHAIN + Vector2(0, 60)) < 75.0

	func move(p: Vector2) -> void:
		if stage == 0 and down:
			var d := p.distance_to(_before)
			for s: Array in stains:
				if p.distance_to(s[0]) < 48.0:
					s[1] = maxf(s[1] - d * 0.006, 0.0)
			if stains.all(func(s): return s[1] <= 0.0):
				stage = 1
				hint = "Yeni kâğıt rulosunu yerine tak"
		elif stage == 1 and held:
			at = p
		elif stage == 2 and held:
			pull = clampf((p.y - 150.0) / 110.0, 0.0, 1.0)
			if pull >= 1.0:
				done = true
		_before = p

	func release(p: Vector2) -> void:
		if stage == 1 and held:
			at = HOLDER if p.distance_to(HOLDER) < 70.0 else SHELF
			if at == HOLDER:
				stage = 2
				hint = "Zinciri aşağı çek, sifonu boşalt"
		if stage == 2 and not done:
			pull = 0.0
		held = false

	func roll(c, p: Vector2) -> void:
		c.draw_circle(p, 38, WHITE)
		c.draw_arc(p, 38, 0, TAU, 30, Color(0.75, 0.75, 0.72), 3.0, true)
		c.draw_arc(p, 25, 0, TAU, 26, Color(0.82, 0.82, 0.8), 2.0, true)
		c.draw_circle(p, 12, Color(0.55, 0.4, 0.25))

	func draw(c) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.62, 0.72, 0.7))
		for x in 14:
			c.draw_line(Vector2(x * 60, 0), Vector2(x * 60, SIZE.y), Color(0.54, 0.64, 0.62), 2.0)
		for y in 8:
			c.draw_line(Vector2(0, y * 60), Vector2(SIZE.x, y * 60), Color(0.54, 0.64, 0.62), 2.0)
		c.draw_rect(Rect2(190, 10, 200, 70), WOOD)      # sifon
		c.draw_line(Vector2(290, 80), Vector2(290, 130), BRASS, 14.0)
		c.draw_set_transform(BOWL, 0.0, Vector2(1.0, 0.75))
		c.draw_circle(Vector2.ZERO, 175, WOOD.lightened(0.15))
		c.draw_circle(Vector2.ZERO, 142, WHITE)
		c.draw_circle(Vector2(0, 10), 70, Color(0.6, 0.8, 0.9) if stage < 2 else Color(0.4, 0.7, 0.95))
		if pull > 0.3:
			for i in 5:
				c.draw_arc(Vector2(0, 10), 18.0 + i * 13.0, time * 9.0 + i, time * 9.0 + i + 3.5, 20, Color(1, 1, 1, 0.8), 5.0, true)
		c.draw_set_transform(Vector2.ZERO)
		for s: Array in stains:
			if s[1] > 0.0:
				c.draw_circle(s[0], s[2], Color(0.45, 0.33, 0.12, 0.8 * s[1]))
				c.draw_circle(s[0] + Vector2(9, 6), s[2] * 0.6, Color(0.38, 0.28, 0.1, 0.8 * s[1]))
		c.draw_line(HOLDER + Vector2(-60, 0), HOLDER + Vector2(60, 0), BRASS, 9.0, true)
		c.draw_rect(Rect2(540, 428, 200, 14), WOOD)
		if stage == 1 and not held:
			c.draw_arc(HOLDER, 44 + 4.0 * sin(time * 5.0), 0, TAU, 34, Color(1.0, 0.85, 0.4, 0.85), 4.0, true)
		roll(c, at)
		c.draw_line(Vector2(380, 45), Vector2(CHAIN.x, 45), BRASS, 8.0, true)
		var handle := CHAIN + Vector2(0, 60 + pull * 90.0)
		for i in 9:
			c.draw_circle(Vector2(CHAIN.x, 45).lerp(handle, i / 9.0), 4, BRASS)
		c.draw_rect(Rect2(handle - Vector2(9, 0), Vector2(18, 42)), WOOD.darkened(0.2))
		if stage == 2 and not held:
			c.draw_arc(handle + Vector2(0, 20), 36 + 4.0 * sin(time * 5.0), 0, TAU, 34, Color(1.0, 0.85, 0.4, 0.85), 4.0, true)
		if stage == 0:
			c.draw_line(mouse + Vector2(10, -10), mouse + Vector2(150, -170), WOOD.lightened(0.3), 13.0, true)
			for i in 7:
				c.draw_line(mouse + Vector2(12, -14), mouse + Vector2.from_angle(1.2 + i * 0.35) * 26.0, WHITE, 6.0, true)
			if down:
				for i in 6:
					c.draw_circle(mouse + Vector2.from_angle(time * 5.0 + i) * 30.0, 7, Color(1, 1, 1, 0.6))


# ---------------------------------------------------------------- paspas: kovaya batır, sıkıp sil

class Mop extends Cook.Cook:
	const BUCKET := Vector2(665, 330)
	var dirt: Array = []         # [yer, kalan, boy]
	var wet := 0.0               # paspasın kalan temizliği
	var _before := Vector2.ZERO

	func start() -> void:
		hint = "Paspası kovaya batır"
		for i in 17:
			dirt.append([Vector2(275, 235) + Vector2.from_angle(i * 2.4) * Vector2(20 + 11.5 * i, 14 + 9.0 * i), 1.0, 20.0 + rng.randf() * 18.0])

	func press(p: Vector2) -> void:
		_before = p
		if p.distance_to(BUCKET) < 95.0:
			wet = 1.0
			hint = "Kirin üstünde basılı tutup sil"

	func move(p: Vector2) -> void:
		if down and wet > 0.0:
			var d := p.distance_to(_before)
			var worked := false
			for s: Array in dirt:
				if s[1] > 0.0 and p.distance_to(s[0]) < 62.0:
					s[1] = maxf(s[1] - d * 0.0065, 0.0)
					worked = true
			if worked:
				wet = maxf(wet - d * 0.00042, 0.0)
				if wet <= 0.0:
					hint = "Paspas kirlendi: yeniden kovaya batır"
			if dirt.all(func(s): return s[1] <= 0.0):
				done = true
		_before = p

	func draw(c) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.5, 0.33, 0.18))
		for i in 9:
			c.draw_line(Vector2(0, 55 * i), Vector2(SIZE.x, 55 * i), Color(0.4, 0.25, 0.13), 4.0)
			c.draw_line(Vector2(90 + (i * 173) % 640, 55 * i), Vector2(90 + (i * 173) % 640, 55 * i + 55), Color(0.4, 0.25, 0.13), 3.0)
		for s: Array in dirt:
			if s[1] > 0.0:
				c.draw_circle(s[0], s[2], Color(0.2, 0.13, 0.06, 0.75 * s[1]))
				c.draw_circle(s[0] + Vector2(s[2] * 0.7, -5), s[2] * 0.5, Color(0.16, 0.1, 0.05, 0.7 * s[1]))
			else:
				c.draw_circle(s[0], s[2], Color(0.75, 0.6, 0.4, 0.14))
		c.draw_set_transform(BUCKET, 0.0, Vector2(1.0, 0.6))
		c.draw_circle(Vector2(0, 40), 92, STEEL.darkened(0.35))
		c.draw_circle(Vector2.ZERO, 92, STEEL)
		c.draw_circle(Vector2.ZERO, 80, Color(0.35, 0.6, 0.78))
		for i in 8:
			c.draw_circle(Vector2.from_angle(i * 0.8 + time * 0.4) * (28.0 + 5 * i), 12, Color(1, 1, 1, 0.6))
		c.draw_set_transform(Vector2.ZERO)
		if wet <= 0.0:
			c.draw_arc(BUCKET, 100 + 4.0 * sin(time * 5.0), 0, TAU, 44, Color(1.0, 0.85, 0.4, 0.85), 4.0, true)
		var tint := WHITE.lerp(Color(0.4, 0.3, 0.18), 1.0 - wet) if wet > 0.0 else Color(0.36, 0.27, 0.17)
		c.draw_line(mouse, mouse + Vector2(120, -240), WOOD.lightened(0.35), 14.0, true)
		for i in 11:
			var a := PI * i / 10.0
			c.draw_line(mouse, mouse + Vector2(cos(a) * 58.0, sin(a) * 26.0 + 6.0 * sin(time * 9.0 + i) * float(down)), tint, 12.0, true)
		c.draw_rect(Rect2(620, 60, 100, 16), Color(0, 0, 0, 0.5))
		c.draw_rect(Rect2(620, 60, 100 * wet, 16), Color(0.4, 0.75, 1.0))
		c.write("PASPAS", Vector2(670, 50), 15)


# ---------------------------------------------------------------- radyo: yanık lambayı değiştir, istasyonu bul

class Radio extends Cook.Cook:
	const TUBES := [Vector2(180, 190), Vector2(300, 190), Vector2(420, 190)]
	const SPARE := Vector2(675, 330)
	const TRASH := Vector2(675, 150)
	const KNOB := Vector2(300, 385)
	var bad := 0
	var turn := 0.0              # düğmenin açısı
	var tune := 0.0              # ibrenin yeri 0..1
	var station := 0.6
	var lock := 0.0              # istasyonda ne kadar durdu
	var _angle := 0.0

	func start() -> void:
		bad = rng.randi() % 3
		station = rng.randf_range(0.35, 0.85)
		at = TUBES[bad]
		hint = "Kararmış lambayı sök, kenara koy"

	func press(p: Vector2) -> void:
		if stage in [0, 1]:
			held = p.distance_to(at) < 60.0
		elif stage == 2:
			held = p.distance_to(KNOB) < 95.0
			_angle = (p - KNOB).angle()

	func move(p: Vector2) -> void:
		if not held:
			return
		if stage < 2:
			at = p
		else:
			var a := (p - KNOB).angle()
			var d := wrapf(a - _angle, -PI, PI)
			_angle = a
			turn += d
			tune = clampf(tune + d / (TAU * 1.6), 0.0, 1.0)

	func release(p: Vector2) -> void:
		if stage == 0 and held:
			if p.distance_to(TUBES[bad]) > 110.0:
				stage = 1
				at = SPARE
				hint = "Yeni lambayı boş yuvaya tak"
			else:
				at = TUBES[bad]
		elif stage == 1 and held:
			if p.distance_to(TUBES[bad]) < 65.0:
				stage = 2
				at = TUBES[bad]
				hint = "Düğmeyi çevir, ibreyi istasyonda tut"
			else:
				at = SPARE
		held = false

	func tick(delta: float) -> void:
		time += delta
		if stage == 2:
			lock = clampf(lock + (delta if absf(tune - station) < 0.035 else -delta * 1.5), 0.0, 1.0)
			if lock >= 1.0:
				done = true

	func bulb(c, p: Vector2, dead: bool, lit: bool) -> void:
		c.draw_rect(Rect2(p + Vector2(-20, 34), Vector2(40, 26)), Color(0.15, 0.12, 0.1))
		if lit:
			c.draw_circle(p, 46, Color(1.0, 0.65, 0.2, 0.22))
		c.draw_circle(p + Vector2(0, -20), 26, Color(0.2, 0.17, 0.15) if dead else Color(0.75, 0.8, 0.85, 0.85))
		c.draw_rect(Rect2(p + Vector2(-26, -20), Vector2(52, 56)), Color(0.2, 0.17, 0.15) if dead else Color(0.75, 0.8, 0.85, 0.85))
		c.draw_rect(Rect2(p + Vector2(-10, -18), Vector2(20, 46)), Color(0.08, 0.07, 0.07) if dead else (Color(1.0, 0.55, 0.15) if lit else Color(0.4, 0.4, 0.42)))
		c.draw_line(p + Vector2(-18, -28), p + Vector2(-18, 20), Color(1, 1, 1, 0.45), 3.0)

	func draw(c) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.3, 0.2, 0.13))
		c.draw_rect(Rect2(40, 40, 520, 410), Color(0.42, 0.23, 0.11))
		c.draw_rect(Rect2(40, 40, 520, 410), Color(0.22, 0.11, 0.05), false, 8.0)
		c.draw_rect(Rect2(80, 90, 440, 165), Color(0.12, 0.09, 0.07))
		c.draw_rect(Rect2(590, 60, 170, 180), Color(0.24, 0.15, 0.09))
		c.draw_rect(Rect2(590, 250, 170, 180), Color(0.24, 0.15, 0.09))
		word(c, Vector2(675, 86), "ESKİ", 15)
		word(c, Vector2(675, 276), "YENİ", 15)
		for i in 3:
			c.draw_rect(Rect2(TUBES[i] + Vector2(-30, 52), Vector2(60, 14)), BRASS.darkened(0.3))
			if i != bad:
				bulb(c, TUBES[i], false, stage == 2)
		c.draw_rect(Rect2(90, 275, 420, 40), Color(0.95, 0.88, 0.65))      # skala
		for i in 21:
			c.draw_line(Vector2(100 + i * 20, 275), Vector2(100 + i * 20, 290 if i % 5 else 300), Color(0.3, 0.2, 0.1), 2.0)
		if stage == 2:
			var x := 100 + 400 * station
			c.draw_rect(Rect2(x - 14, 300, 28, 12), Color(0.3, 0.75, 0.35))
			for i in 24:      # ses dalgası: istasyona yaklaştıkça düzelir
				var clean := 1.0 - minf(absf(tune - station) * 6.0, 1.0)
				var y := lerpf(rng.randf_range(-22, 22), sin(time * 9.0 + i * 0.6) * 18.0, clean)
				c.draw_line(Vector2(100 + i * 17, 440), Vector2(100 + i * 17, 440 - absf(y)), Color(1.0, 0.75, 0.3, 0.8), 5.0)
		c.draw_line(Vector2(100 + 400 * tune, 272), Vector2(100 + 400 * tune, 318), Color(0.8, 0.08, 0.05), 4.0)
		c.draw_circle(KNOB, 48, BRASS.darkened(0.25))
		c.draw_circle(KNOB, 40, Color(0.12, 0.08, 0.06))
		for i in 12:
			c.draw_line(KNOB + Vector2.from_angle(turn + i * TAU / 12.0) * 33, KNOB + Vector2.from_angle(turn + i * TAU / 12.0) * 40, BRASS, 3.0)
		c.draw_line(KNOB, KNOB + Vector2.from_angle(turn - PI / 2.0) * 34, Color(1, 0.95, 0.8), 5.0, true)
		if stage == 2:
			c.draw_arc(KNOB, 60, -PI / 2.0, -PI / 2.0 + TAU * lock, 40, GOOD, 7.0, true)
			if not held:
				c.draw_arc(KNOB, 72 + 4.0 * sin(time * 5.0), 0, TAU, 40, Color(1.0, 0.85, 0.4, 0.8), 4.0, true)
		if stage == 1 and not held:
			c.draw_arc(TUBES[bad], 52 + 4.0 * sin(time * 5.0), 0, TAU, 34, Color(1.0, 0.85, 0.4, 0.85), 4.0, true)
		if stage >= 1:
			bulb(c, TRASH + Vector2(0, 5), true, false)
		bulb(c, at, stage == 0, stage == 2)
		if stage == 0:
			for i in 3:
				c.draw_circle(at + Vector2(sin(time * 2.0 + i) * 9, -60 - fmod(time * 30.0 + i * 22.0, 66.0)), 9, Color(0.7, 0.7, 0.7, 0.3))

	func word(c, p: Vector2, text: String, size: int) -> void:
		c.draw_string(ThemeDB.fallback_font, p - Vector2(80, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 160, size, Color(0.95, 0.88, 0.7))


# ---------------------------------------------------------------- musluk: vanayı kapat, contayı değiştir, sık

class Tap extends Cook.Cook:
	const VALVE := Vector2(130, 350)
	const NUT := Vector2(400, 170)
	const SPARE := Vector2(675, 340)
	var shut := 0.0              # vana 0..1
	var loose := 0.0             # somun 0 sıkı .. 1 çıktı
	var _angle := 0.0

	func start() -> void:
		at = SPARE
		hint = "Önce vanayı saat yönünde çevir, suyu kapat"

	func press(p: Vector2) -> void:
		if stage == 0:
			held = p.distance_to(VALVE) < 100.0
			_angle = (p - VALVE).angle()
		elif stage in [1, 3]:
			held = p.distance_to(NUT) < 260.0
			_angle = (p - NUT).angle()
		elif stage == 2:
			held = p.distance_to(at) < 60.0

	func move(p: Vector2) -> void:
		if not held:
			return
		if stage == 2:
			at = p
			return
		var from := VALVE if stage == 0 else NUT
		var a := (p - from).angle()
		var d := wrapf(a - _angle, -PI, PI)
		_angle = a
		if stage == 0:
			shut = clampf(shut + d / (TAU * 1.5), 0.0, 1.0)
			if shut >= 1.0:
				stage = 1
				held = false
				hint = "Anahtarı ters yöne çevir, somunu sök"
		elif stage == 1:
			loose = clampf(loose - d / (TAU * 1.5), 0.0, 1.0)
			if loose >= 1.0:
				stage = 2
				held = false
				hint = "Yeni contayı yerine koy"
		else:
			loose = clampf(loose - d / (TAU * 1.5), 0.0, 1.0)
			if loose <= 0.0:
				done = true

	func release(p: Vector2) -> void:
		if stage == 2 and held:
			if p.distance_to(NUT) < 75.0:
				stage = 3
				at = NUT
				hint = "Anahtarı saat yönünde çevir, sık"
			else:
				at = SPARE
		held = false

	func draw(c) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.72, 0.8, 0.8))
		for x in 14:
			c.draw_line(Vector2(x * 60, 0), Vector2(x * 60, SIZE.y), Color(0.62, 0.7, 0.7), 2.0)
		for y in 8:
			c.draw_line(Vector2(0, y * 60), Vector2(SIZE.x, y * 60), Color(0.62, 0.7, 0.7), 2.0)
		c.draw_line(Vector2(130, 470), Vector2(130, 170), BRASS.darkened(0.15), 30.0)
		c.draw_line(Vector2(130, 170), Vector2(400, 170), BRASS.darkened(0.15), 30.0)
		c.draw_circle(Vector2(130, 170), 21, BRASS)
		c.draw_line(Vector2(400, 170), Vector2(400, 250), BRASS, 34.0)
		c.draw_line(Vector2(400, 90), Vector2(400, 170), BRASS, 24.0)
		c.draw_rect(Rect2(345, 66, 110, 22), BRASS.lightened(0.1))
		c.draw_set_transform(Vector2(400, 420), 0.0, Vector2(1.0, 0.32))      # lavabo
		c.draw_circle(Vector2.ZERO, 180, WHITE)
		c.draw_circle(Vector2(0, -12), 150, Color(0.8, 0.86, 0.88))
		c.draw_set_transform(Vector2.ZERO)
		if stage == 0:
			for i in 9:      # sızan su
				var t := fmod(time * 1.6 + i * 0.13, 1.0)
				c.draw_circle(NUT + Vector2(cos(i * 2.2) * 70.0 * t, -10 + 190.0 * t * t), 7.0 * (1.0 - shut * 0.8), Color(0.35, 0.65, 0.95, 0.8))
		var spin := (1.0 - loose) * TAU * 1.5
		var lift := 60.0 if stage == 2 else 0.0
		if stage >= 2:
			c.draw_circle(NUT, 26, Color(0.1, 0.1, 0.1))
		if stage == 2:
			c.draw_arc(NUT, 46 + 4.0 * sin(time * 5.0), 0, TAU, 34, Color(1.0, 0.85, 0.4, 0.9), 4.0, true)
		if stage != 2:
			var pts := PackedVector2Array()
			for i in 6:
				pts.append(NUT - Vector2(0, lift) + Vector2.from_angle(spin + i * TAU / 6.0) * 40)
			c.draw_colored_polygon(pts, STEEL)
			c.draw_circle(NUT - Vector2(0, lift), 20, STEEL.darkened(0.35))
		c.draw_rect(Rect2(590, 250, 170, 180), Color(0.4, 0.27, 0.16))
		c.draw_string(ThemeDB.fallback_font, Vector2(595, 280), "CONTA", HORIZONTAL_ALIGNMENT_CENTER, 160, 16, Color(0.95, 0.88, 0.7))
		if stage <= 2:
			c.draw_arc(at, 22, 0, TAU, 30, Color(0.65, 0.12, 0.08), 13.0, true)
		if stage in [1, 3]:      # anahtar
			var dir := Vector2.from_angle(_angle if held else -0.5)
			c.draw_line(NUT + dir * 46, NUT + dir * 230, IRON, 24.0, true)
			c.draw_arc(NUT, 48, dir.angle() - 1.1, dir.angle() + 1.1, 20, IRON, 18.0, true)
			if not held:
				c.draw_arc(NUT + dir * 210, 34 + 4.0 * sin(time * 5.0), 0, TAU, 30, Color(1.0, 0.85, 0.4, 0.9), 4.0, true)
		for i in 5:      # vana
			var a := shut * TAU * 1.5 + i * TAU / 5.0
			c.draw_line(VALVE, VALVE + Vector2.from_angle(a) * 62, Color(0.65, 0.1, 0.07), 10.0, true)
		c.draw_arc(VALVE, 64, 0, TAU, 44, Color(0.75, 0.13, 0.09), 14.0, true)
		c.draw_circle(VALVE, 16, BRASS)
		if stage == 0 and not held:
			c.draw_arc(VALVE, 86 + 4.0 * sin(time * 5.0), 0, TAU, 44, Color(1.0, 0.85, 0.4, 0.85), 4.0, true)
