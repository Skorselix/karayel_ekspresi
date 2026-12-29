extends RefCounted
## Kalan asansörü elle katına çekip yeniden çalıştırma oyunu. Ortak parça (Game, Board) repair_ui.gd'dedir.

const Base = preload("res://scripts/repair_ui.gd")
const STEEL := Color(0.62, 0.64, 0.68)
const BRASS := Color(0.86, 0.66, 0.26)
const IRON := Color(0.2, 0.21, 0.23)
const GOOD := Color(0.35, 0.95, 0.45)
const GLOW := Color(1.0, 0.85, 0.4, 0.85)


## 1 şalteri indir, 2 çarkı çevirip kabini yeşil çizgiye getir, 3 frene bas, 4 şalteri kaldır.
class Winch extends Base.Game:
	const WHEEL := Vector2(420, 255)
	const KNIFE := Vector2(660, 250)      # şalterin menteşesi
	const PEDAL := Rect2(350, 398, 140, 46)
	const LOW := 0.93
	const HIGH := 1.02
	var step := 0
	var h := 0.42                # kabinin yeri: 1 = üst kat çizgisi
	var spin := 0.0
	var blade := 1.0             # şalter: 1 yukarıda (açık), 0 aşağıda
	var held := ""
	var wobble := 0.0
	var _t := 0.0
	var _idle := 1.0

	func start() -> void:
		h = rng.randf_range(0.34, 0.5)
		hint = "Önce akımı kes: şalterin kolunu AŞAĞI çek"

	func _tip() -> Vector2:
		var a := lerpf(-0.75, 0.75, blade)      # menteşe sağda, kol sola bakar
		return KNIFE - Vector2(cos(a), sin(a)) * 100.0

	func press(at: Vector2) -> void:
		held = ""
		if (step == 0 or step == 3) and at.distance_to(_tip()) < 58.0:
			held = "salter"
		elif step == 1 and at.distance_to(WHEEL) < 135.0:
			held = "cark"
			grab_turn(WHEEL)
		elif step == 1 and PEDAL.grow(10).has_point(at):
			if h >= LOW and h <= HIGH:
				step = 3
				hint = "Fren tuttu. Şimdi şalteri YUKARI kaldır"
			else:
				wobble = 0.5
				hint = "Kabin kat çizgisinde değil, fren tutmaz! Önce yeşile getir"

	func release(_at: Vector2) -> void:
		held = ""
		if step == 0:
			blade = 1.0
		elif step == 3:
			blade = 0.0

	func move(at: Vector2) -> void:
		if held == "salter":
			blade = clampf(inverse_lerp(KNIFE.y + 60.0, KNIFE.y - 60.0, at.y), 0.0, 1.0)
			if step == 0 and blade <= 0.02:
				step = 1
				held = ""
				hint = "Çarkı saat yönünde çevir. Kabin YEŞİLDEYKEN fren pedalına bas"
			elif step == 3 and blade >= 0.98:
				step = 4
				held = ""
				hint = "Asansör çalışıyor!"
				done = true
		elif held == "cark":
			var turn := turned(WHEEL)
			spin += turn * TAU
			h = clampf(h + turn * 0.115, 0.05, 1.12)
			_idle = 0.0

	func tick(delta: float) -> void:
		_t += delta
		_idle += delta
		wobble = maxf(wobble - delta, 0.0)
		if step == 1 and _idle > 0.25:      # bırakınca ağırlığıyla yavaşça iner
			var fall := 0.016 * delta
			h = maxf(h - fall, 0.05)
			spin -= fall / 0.115 * TAU

	func draw(c: Base.Board) -> void:
		c.draw_rect(Rect2(0, 0, 780, 470), Color(0.17, 0.12, 0.09))
		for i in 13:
			c.draw_line(Vector2(i * 62, 0), Vector2(i * 62, 470), Color(0.14, 0.095, 0.07), 3.0)
		_shaft(c)
		_wheel(c)
		_switch(c)

	func _shaft(c: Base.Board) -> void:
		c.draw_rect(Rect2(40, 20, 190, 430), Color(0.05, 0.05, 0.06))
		c.draw_rect(Rect2(40, 20, 190, 430), Color(0.42, 0.24, 0.12), false, 6.0)
		for x: float in [58.0, 212.0]:
			c.draw_line(Vector2(x, 24), Vector2(x, 446), STEEL.darkened(0.45), 4.0)
		var top := 96.0      # üst kat çizgisinde kabinin tavanı
		var y := lerpf(300.0, top, h) + sin(_t * 30.0) * 5.0 * wobble
		c.draw_line(Vector2(135, 40), Vector2(135, y), STEEL, 4.0, true)
		c.draw_circle(Vector2(135, 40), 14, IRON)
		c.draw_circle(Vector2(135, 40), 9, STEEL)
		# Kabin ve içindeki
		var cab := Rect2(70, y, 130, 150)
		c.draw_rect(cab, Color(0.42, 0.14, 0.06))
		c.draw_rect(cab.grow(-9), Color(0.55, 0.2, 0.09))
		c.draw_circle(Vector2(135, y + 20), 8, Color(1.0, 0.86, 0.5) if step == 4 or fmod(_t, 1.1) < 0.7 else Color(0.4, 0.3, 0.2))
		var wave := sin(_t * 9.0) * 0.4 if step < 3 else 0.0
		c.draw_rect(Rect2(121, y + 82, 28, 58), Color(0.14, 0.16, 0.24))
		c.draw_circle(Vector2(135, y + 66), 14, Color(0.93, 0.74, 0.58))
		c.draw_rect(Rect2(121, y + 48, 28, 9), Color(0.1, 0.08, 0.07))
		for side: float in [-1.0, 1.0]:
			var a := Vector2(135 + 14 * side, y + 88)
			c.draw_line(a, a + (Vector2.from_angle(-PI / 2 + side * (0.6 + wave)) if step < 3 else Vector2(side * 0.2, 1.0)) * 30.0, Color(0.14, 0.16, 0.24), 8.0, true)
		if step < 3:
			c.write("!" if fmod(_t, 0.8) < 0.5 else "", Vector2(178, y + 52), 30, Color(1.0, 0.4, 0.3))
		for i in 7:      # kapının kafesi
			c.draw_line(Vector2(76 + i * 19.6, y + 9), Vector2(76 + i * 19.6, y + 141), Color(0.75, 0.52, 0.22, 0.55), 2.0)
		c.draw_rect(cab, BRASS.darkened(0.3), false, 3.0)
		# Kat çizgisi: kabinin eşiği yeşilde olmalı
		var bottom := y + 150.0
		var hi := lerpf(300.0, top, HIGH) + 150.0
		var lo := lerpf(300.0, top, LOW) + 150.0
		var ok := h >= LOW and h <= HIGH
		c.draw_rect(Rect2(204, hi, 58, lo - hi), Color(GOOD, 0.85 if ok else 0.45))
		c.draw_line(Vector2(196, bottom), Vector2(262, bottom), Color.WHITE, 3.0)
		c.write("KAT", Vector2(284, (hi + lo) / 2.0 + 6), 17, GOOD if ok else Color(0.8, 0.8, 0.75))

	func _wheel(c: Base.Board) -> void:
		var on := step == 1
		c.draw_circle(WHEEL, 118, IRON.darkened(0.3))
		c.gear(WHEEL + Vector2(0, 0), 60, -spin * 1.6, STEEL.darkened(0.35))
		c.draw_arc(WHEEL, 100, 0, TAU, 64, Color(0.62, 0.09, 0.06), 17.0, true)
		c.draw_arc(WHEEL, 104, 0, TAU, 64, Color(0.85, 0.2, 0.13), 4.0, true)
		for i in 5:
			var a := spin + TAU * i / 5.0
			c.draw_line(WHEEL + Vector2.from_angle(a) * 18, WHEEL + Vector2.from_angle(a) * 94, Color(0.55, 0.08, 0.05), 13.0, true)
		c.draw_circle(WHEEL, 23, BRASS)
		c.draw_circle(WHEEL, 9, IRON)
		var knob := WHEEL + Vector2.from_angle(spin - 0.6) * 100.0
		c.draw_circle(knob, 17, Color(0.3, 0.17, 0.08))
		c.draw_circle(knob - Vector2(4, 4), 6, Color(0.5, 0.3, 0.15))
		if on and h < LOW:      # saat yönü oku
			c.draw_arc(WHEEL, 134, -2.4, -0.7, 26, GLOW, 5.0, true)
			var e := WHEEL + Vector2.from_angle(-0.7) * 134.0
			c.draw_line(e, e + Vector2(-20, -3), GLOW, 5.0, true)
			c.draw_line(e, e + Vector2(1, -21), GLOW, 5.0, true)
		var ready := on and h >= LOW and h <= HIGH
		c.draw_rect(PEDAL, Color(0.35, 0.36, 0.39) if step < 3 else Color(0.2, 0.45, 0.25))
		for i in 6:
			c.draw_line(PEDAL.position + Vector2(14 + i * 22, 6), PEDAL.position + Vector2(14 + i * 22, 40), IRON, 5.0)
		c.draw_rect(PEDAL.grow(5), GLOW if ready and fmod(_t, 0.5) < 0.32 else Color(0.1, 0.1, 0.1), false, 4.0)
		c.write("FREN", Vector2(PEDAL.get_center().x, 460), 15, GLOW if ready else Color(0.8, 0.8, 0.75))

	func _switch(c: Base.Board) -> void:
		c.draw_rect(Rect2(560, 90, 190, 320), Color(0.12, 0.13, 0.14))
		c.draw_rect(Rect2(560, 90, 190, 320), BRASS.darkened(0.35), false, 5.0)
		c.write("AKIM", Vector2(655, 122), 18, BRASS)
		for info: Array in [[168.0, "AÇIK"], [332.0, "KAPALI"]]:
			c.draw_rect(Rect2(570, info[0] - 9, 26, 18), Color(0.75, 0.42, 0.2))
			c.write(info[1], Vector2(655 + 52, info[0] + 6), 14)
		c.draw_circle(Vector2(655, 385), 9, GOOD if blade > 0.95 and step == 4 else (Color(0.95, 0.2, 0.12) if step == 0 and fmod(_t, 0.6) < 0.35 else Color(0.25, 0.06, 0.05)))
		var tip := _tip()
		c.draw_line(KNIFE, tip, Color(0.8, 0.46, 0.22), 13.0, true)
		c.draw_circle(KNIFE, 14, STEEL)
		c.draw_circle(tip, 19, Color(0.09, 0.09, 0.1))
		c.draw_circle(tip - Vector2(5, 5), 6, Color(0.3, 0.3, 0.32))
		if step == 0 or step == 3:
			c.draw_arc(tip, 28, 0, TAU, 30, GLOW, 4.0, true)
			var way := 1.0 if step == 0 else -1.0
			var a := Vector2(738, 250 - 34 * way)
			var b := Vector2(738, 250 + 34 * way)
			c.draw_line(a, b, GLOW, 5.0, true)
			c.draw_line(b, b + Vector2(-9, -13 * way), GLOW, 5.0, true)
			c.draw_line(b, b + Vector2(9, -13 * way), GLOW, 5.0, true)
