extends RefCounted
## Temizlik ve oda tamiri oyunları: tuvalet, paspas.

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
	var g = {"wc": Toilet, "sil": Mop}[what].new()
	g.title = {"wc": "TUVALETİ TEMİZLE", "sil": "YERİ PASPASLA"}[what]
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
