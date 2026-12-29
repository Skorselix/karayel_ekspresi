extends RefCounted
## Evraklardaki çizimler: fotoğraf (portre) ve devlet mühürleri.

const Passenger = preload("res://scripts/passenger.gd")


class Portrait extends Control:
	var look: Dictionary = {}

	func _init(the_look: Dictionary = {}) -> void:
		look = the_look
		custom_minimum_size = Vector2(108, 132)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if look.is_empty():
			return
		var skin: Color = Passenger.SKIN[look["skin"]]
		var hair: Color = Passenger.HAIR[look["hair"]]
		var female: bool = look["female"]
		var ink := Color(0.1, 0.07, 0.05)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.72, 0.66, 0.52))
		var c := Vector2(size.x / 2.0, 60)
		if female:
			draw_rect(Rect2(c.x - 37, c.y - 14, 74, 62), hair)
		# omuzlar ve boyun
		draw_colored_polygon(PackedVector2Array([Vector2(10, 132), Vector2(22, 108), Vector2(42, 99),
				Vector2(66, 99), Vector2(86, 108), Vector2(98, 132)]), Color(0.25, 0.23, 0.22))
		draw_rect(Rect2(c.x - 10, c.y + 24, 20, 20), skin.darkened(0.08))
		draw_circle(c + Vector2(0, -10), 33, hair)
		for x: float in [-29.0, 29.0]:
			draw_circle(c + Vector2(x, 4), 6, skin)
		draw_circle(c + Vector2(0, 3), 28, skin)
		# kâkül
		draw_colored_polygon(PackedVector2Array([c + Vector2(-28, -8), c + Vector2(-20, -23), c + Vector2(0, -28),
				c + Vector2(20, -23), c + Vector2(28, -8), c + Vector2(14, -16), c + Vector2(-14, -16)]), hair)
		for x: float in [-11.0, 11.0]:
			draw_line(c + Vector2(x - 6, -7), c + Vector2(x + 6, -7), hair.darkened(0.15), 2.5)
			draw_circle(c + Vector2(x, 0), 3.0, ink)
		draw_line(c + Vector2(0, 2), c + Vector2(-2, 12), skin.darkened(0.3), 2.0)
		draw_line(c + Vector2(-7, 21), c + Vector2(7, 21), Color(0.55, 0.2, 0.2), 2.5)
		if look["beard"]:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-27, 8), c + Vector2(-16, 18), c + Vector2(-9, 25),
					c + Vector2(9, 25), c + Vector2(16, 18), c + Vector2(27, 8), c + Vector2(20, 30), c + Vector2(0, 40),
					c + Vector2(-20, 30)]), hair)
		if look["mustache"]:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, 14), c + Vector2(-9, 14), c + Vector2(-17, 21),
					c + Vector2(-8, 19), c + Vector2(0, 18)]), hair)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, 14), c + Vector2(9, 14), c + Vector2(17, 21),
					c + Vector2(8, 19), c + Vector2(0, 18)]), hair)
		match int(look.get("mark", 0)):      # yolcunun solu, bakana göre sağda
			1:
				draw_circle(c + Vector2(17, 12), 2.6, ink)
			2:
				draw_circle(c + Vector2(-17, 12), 2.6, ink)
			3:
				draw_line(c + Vector2(7, -16), c + Vector2(17, -1), Color(0.5, 0.16, 0.12), 2.6)
			4:
				draw_line(c + Vector2(-22, 6), c + Vector2(-12, 17), Color(0.5, 0.16, 0.12), 2.6)
			5:
				draw_line(c + Vector2(-7, 9), c + Vector2(6, 5), Color(0.5, 0.16, 0.12), 2.6)
			6:
				draw_line(c + Vector2(5, 24), c + Vector2(12, 30), Color(0.5, 0.16, 0.12), 2.6)
		if look["glasses"]:
			var gold := Color(0.35, 0.25, 0.05)
			for x: float in [-11.0, 11.0]:
				draw_arc(c + Vector2(x, 0), 8.5, 0, TAU, 24, gold, 2.0, true)
			draw_line(c + Vector2(-2.5, -1), c + Vector2(2.5, -1), gold, 2.0)
			draw_line(c + Vector2(-19.5, -1), c + Vector2(-29, -3), gold, 2.0)
			draw_line(c + Vector2(19.5, -1), c + Vector2(29, -3), gold, 2.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.22, 0.12), false, 3.0)


class Seal extends Control:
	var nation := "osm"

	func _init(the_nation: String = "osm") -> void:
		nation = the_nation
		custom_minimum_size = Vector2(56, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _star(c: Vector2, r: float, color: Color) -> void:
		var points := PackedVector2Array()
		for i in 10:
			var a := -PI / 2.0 + i * PI / 5.0
			points.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.42))
		draw_colored_polygon(points, color)

	func _draw() -> void:
		var c := Vector2(28, 28)
		var paper := Color(0.93, 0.88, 0.74)
		match nation:
			"osm":
				var red := Color(0.72, 0.08, 0.06)
				draw_arc(c, 25, 0, TAU, 48, red, 2.5, true)
				draw_circle(c + Vector2(-3, 0), 16, red)
				draw_circle(c + Vector2(3, 0), 13, paper)
				_star(c + Vector2(10, 0), 7, red)
			"alm":
				var black := Color(0.06, 0.06, 0.06)
				draw_arc(c, 25, 0, TAU, 48, black, 2.5, true)
				for i in 4:
					var t := Transform2D(i * PI / 2.0, c)
					draw_colored_polygon(t * PackedVector2Array([Vector2(-3, -2), Vector2(-9, -19),
							Vector2(9, -19), Vector2(3, -2)]), black)
				draw_rect(Rect2(c - Vector2(3.5, 3.5), Vector2(7, 7)), black)
			"avu":
				var gold := Color(0.66, 0.47, 0.03)
				draw_arc(c, 25, 0, TAU, 48, gold, 2.5, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-15, 10), c + Vector2(-17, -11),
						c + Vector2(-7, -2), c + Vector2(0, -15), c + Vector2(7, -2), c + Vector2(17, -11),
						c + Vector2(15, 10)]), gold)
				draw_rect(Rect2(c + Vector2(-15, 12), Vector2(30, 4)), gold)
			"bul":
				var green := Color(0.05, 0.45, 0.2)
				draw_arc(c, 25, 0, TAU, 48, green, 2.5, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -18), c + Vector2(15, 0),
						c + Vector2(0, 18), c + Vector2(-15, 0)]), green)
				draw_circle(c, 5, paper)
			"ing":
				var blue := Color(0.08, 0.16, 0.55)
				draw_arc(c, 25, 0, TAU, 48, blue, 2.5, true)
				draw_rect(Rect2(c + Vector2(-18, -4), Vector2(36, 8)), blue)
				draw_rect(Rect2(c + Vector2(-4, -18), Vector2(8, 36)), blue)
				for x: float in [-1.0, 1.0]:
					draw_line(c + Vector2(-13 * x, -13), c + Vector2(13 * x, 13), blue, 3.0, true)
			"fra":
				draw_rect(Rect2(c + Vector2(-17, -15), Vector2(11.5, 30)), Color(0.08, 0.2, 0.62))
				draw_rect(Rect2(c + Vector2(-5.5, -15), Vector2(11, 30)), Color(0.98, 0.97, 0.94))
				draw_rect(Rect2(c + Vector2(5.5, -15), Vector2(11.5, 30)), Color(0.75, 0.1, 0.1))
				draw_arc(c, 25, 0, TAU, 48, Color(0.08, 0.2, 0.62), 2.5, true)
			"rus":
				var plum := Color(0.42, 0.1, 0.36)
				draw_arc(c, 25, 0, TAU, 48, plum, 2.5, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -18), c + Vector2(17, 13),
						c + Vector2(-17, 13)]), plum)
				draw_circle(c + Vector2(0, 3), 5, paper)
