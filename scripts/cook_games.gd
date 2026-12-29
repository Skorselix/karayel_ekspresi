extends RefCounted
## Mutfaktaki küçük oyunlar: her yemeğin hazırlığı ayrıdır. Bitince yemek ocakta pişmeye başlar.
## Oyunların ortak parçası (Game, Board) repair_ui.gd'dedir.

const Base = preload("res://scripts/repair_ui.gd")
const SIZE := Vector2(780, 470)
const STEEL := Color(0.62, 0.64, 0.68)
const BRASS := Color(0.86, 0.66, 0.26)
const IRON := Color(0.2, 0.21, 0.23)
const GOOD := Color(0.35, 0.95, 0.45)
const COPPER := Color(0.75, 0.38, 0.18)
const WOOD := Color(0.45, 0.28, 0.14)
const HOT := Color(1.0, 0.42, 0.12)
const GLOW := Color(1.0, 0.85, 0.4, 0.85)

const TITLES := {"cay": "ÇAY DEMLE", "kahve": "KAHVE PİŞİR", "simit": "SİMİDİ FIRINA VER", "kuru": "BAKLAVAYI FIRINA VER", "ordek": "ÖRDEĞİ FIRINA VER",
		"tost": "TOST BAS", "kofte": "KÖFTELERİ IZGARAYA DİZ", "kebap": "ŞİŞİ DİZ", "doner": "DÖNERİ ŞİŞE TAK", "kes": "DÖNER KES",
		"hamburger": "HAMBURGERİ DİZ", "baklava": "ŞERBETİ DÖK", "sutlac": "SÜTLACI KARIŞTIR"}


static func make(what: String):
	var g = {"cay": Tea, "kahve": Coffee, "simit": Oven, "kuru": Oven, "ordek": Oven, "tost": Toast, "kofte": Grill, "kebap": Skewer, "doner": Spit,
			"kes": Carve, "hamburger": Burger, "baklava": Syrup, "sutlac": Pudding}[what].new()
	g.dish = what
	g.title = TITLES[what]
	return g


## Aşama aşama ilerleyen yemek hazırlığı.
class Cook extends Base.Game:
	var dish := ""
	var stage := 0
	var held := false
	var at := Vector2.ZERO        # sürüklenen şeyin yeri
	var home := Vector2.ZERO
	var time := 0.0

	func tick(delta: float) -> void:
		time += delta
		step(delta)

	func step(_delta: float) -> void:
		pass

	## Arka plan: tezgâh ve duvar karoları.
	func room(c, wall := Color(0.62, 0.66, 0.6)) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), wall)
		for x in 14:
			c.draw_line(Vector2(x * 60, 0), Vector2(x * 60, 330), wall.darkened(0.12), 2.0)
		for y in 6:
			c.draw_line(Vector2(0, y * 60), Vector2(SIZE.x, y * 60), wall.darkened(0.12), 2.0)
		c.draw_rect(Rect2(0, 330, SIZE.x, 140), WOOD)
		c.draw_rect(Rect2(0, 330, SIZE.x, 10), WOOD.lightened(0.18))

	## Bırakılacak yer.
	func target(c, spot: Vector2, r: float) -> void:
		c.draw_arc(spot, r + 4.0 * sin(time * 5.0), 0, TAU, 40, GLOW, 4.0, true)

	## Dikey gösterge. zone: yeşil aralık.
	func bar(c, box: Rect2, level: float, zone: Vector2, word: String, color := HOT) -> void:
		c.draw_rect(box.grow(5), Color(0.05, 0.05, 0.05))
		c.draw_rect(box, Color(0.16, 0.16, 0.17))
		c.draw_rect(Rect2(box.position.x, box.end.y - box.size.y * zone.y, box.size.x, box.size.y * (zone.y - zone.x)), Color(0.15, 0.5, 0.2))
		c.draw_rect(Rect2(box.position.x + 8, box.end.y - box.size.y * clampf(level, 0, 1), box.size.x - 16, box.size.y * clampf(level, 0, 1)), color)
		c.write(word, Vector2(box.get_center().x, box.position.y - 14), 15)

	func flame(c, spot: Vector2, power: float) -> void:
		for i in 5:
			var h := (26.0 + 9.0 * sin(time * 11.0 + i * 1.9)) * power
			var x := spot.x - 34 + i * 17
			c.draw_colored_polygon(PackedVector2Array([Vector2(x - 9, spot.y), Vector2(x, spot.y - h), Vector2(x + 9, spot.y)]), Color(1.0, 0.35 + 0.1 * (i % 2), 0.08, 0.9))
			c.draw_colored_polygon(PackedVector2Array([Vector2(x - 4, spot.y), Vector2(x, spot.y - h * 0.55), Vector2(x + 4, spot.y)]), Color(1.0, 0.85, 0.3, 0.9))


# ---------------------------------------------------------------- çay

class Tea extends Cook:
	const TAP := Vector2(170, 92)
	const SINK := Vector2(170, 270)
	const STOVE := Vector2(430, 262)
	const TIN := Vector2(665, 265)
	var water := 0.0
	var spoons := 0

	func start() -> void:
		at = SINK
		hint = "Musluğa basılı tut, demliği yeşil çizgiye kadar doldur"

	func press(p: Vector2) -> void:
		if stage == 1:
			held = p.distance_to(at) < 80.0
		elif stage == 2:
			held = p.distance_to(TIN) < 75.0

	func move(p: Vector2) -> void:
		if held and stage == 1:
			at = p

	func release(p: Vector2) -> void:
		if stage == 0:
			if water >= 0.62 and water <= 0.84:
				stage = 1
				hint = "Demliği ocağa taşı"
		elif held and stage == 1:
			at = STOVE if p.distance_to(STOVE) < 80.0 else SINK
			if at == STOVE:
				stage = 2
				hint = "Kutudan üç kaşık çay at"
		elif held and stage == 2 and p.distance_to(STOVE) < 95.0:
			spoons += 1
			hint = "Kutudan %d kaşık çay daha at" % (3 - spoons)
			if spoons >= 3:
				done = true
		held = false

	func step(delta: float) -> void:
		if stage == 0 and down and mouse.distance_to(TAP) < 95.0:
			water += delta * 0.42
			if water > 0.97:
				water = 0.35
				hint = "Taştı! Yeşilde bırak"

	func pot(c, p: Vector2) -> void:
		var blue := Color(0.16, 0.3, 0.55)
		c.draw_line(p + Vector2(48, 6), p + Vector2(88, -30), blue, 15.0, true)
		c.draw_arc(p + Vector2(-52, -2), 27, PI * 0.45, PI * 1.55, 16, IRON, 9.0, true)
		c.draw_circle(p, 58, blue)
		c.draw_rect(Rect2(p + Vector2(-50, 30), Vector2(100, 26)), blue)
		c.draw_rect(Rect2(p + Vector2(-34, -70), Vector2(68, 18)), Color(0.94, 0.94, 0.9))
		c.draw_circle(p + Vector2(0, -78), 8, IRON)
		var glass := Rect2(p + Vector2(-12, -38), Vector2(24, 84))      # su camı
		c.draw_rect(glass, Color(0.85, 0.9, 0.92))
		c.draw_rect(Rect2(glass.position.x, glass.end.y - 84 * 0.84, 24, 84 * 0.22), Color(0.3, 0.75, 0.35))
		c.draw_rect(Rect2(glass.position.x + 5, glass.end.y - 84 * minf(water, 1.0), 14, 84 * minf(water, 1.0)), Color(0.2, 0.5, 0.85) if spoons == 0 else Color(0.62, 0.25, 0.08))

	func draw(c) -> void:
		room(c)
		c.draw_rect(Rect2(80, 318, 180, 26), STEEL)
		c.draw_line(TAP + Vector2(-60, -14), TAP + Vector2(6, -14), BRASS, 18.0, true)
		c.draw_line(TAP + Vector2(0, -14), TAP + Vector2(0, 26), BRASS, 16.0, true)
		c.draw_line(TAP + Vector2(-46, -40), TAP + Vector2(-14, -40), BRASS, 11.0, true)
		if stage == 0 and down and mouse.distance_to(TAP) < 95.0:
			c.draw_line(TAP + Vector2(0, 32), SINK + Vector2(0, -78), Color(0.55, 0.78, 0.95, 0.85), 11.0, true)
		c.draw_rect(Rect2(STOVE + Vector2(-85, 58), Vector2(170, 20)), IRON)
		flame(c, STOVE + Vector2(0, 62), 1.0 if stage > 0 else 0.6)
		c.draw_rect(Rect2(TIN - Vector2(50, 55), Vector2(100, 125)), Color(0.12, 0.35, 0.2))
		c.draw_rect(Rect2(TIN - Vector2(50, 20), Vector2(100, 40)), Color(0.94, 0.94, 0.9))
		c.write("ÇAY", TIN + Vector2(0, 8), 20, Color(0.1, 0.2, 0.12))
		if stage == 1 and not held:
			target(c, STOVE, 70)
		pot(c, at)
		if stage == 0:
			target(c, TAP, 46)
		if stage == 2:
			if held:
				c.draw_line(mouse, mouse + Vector2(70, -40), STEEL, 7.0, true)
				c.draw_circle(mouse, 17, Color(0.2, 0.1, 0.05))
			else:
				target(c, TIN, 70)
			for i in 3:
				c.draw_circle(STOVE + Vector2(-26 + i * 26, -108), 9, GOOD if i < spoons else Color(0, 0, 0, 0.35))


# ---------------------------------------------------------------- kahve

class Coffee extends Cook:
	const POT := Vector2(300, 265)
	const CAN := Vector2(620, 130)
	const SUGAR := Vector2(620, 280)
	var coffee := 0
	var sugar := 0
	var what := ""
	var stirred := 0.0
	var foam := 0.0

	func start() -> void:
		hint = "Cezveye iki kaşık kahve, bir kaşık şeker koy"

	func press(p: Vector2) -> void:
		if stage == 0:
			what = "kahve" if p.distance_to(CAN) < 75.0 and coffee < 2 else ("seker" if p.distance_to(SUGAR) < 75.0 and sugar < 1 else "")
		elif stage == 1:
			grab_turn(POT)
		elif stage == 2:
			if foam >= 0.74 and foam <= 0.93:
				done = true
			else:
				hint = "Erken çektin! Köpük yeşile gelince tıkla"
				foam = 0.0

	func move(_p: Vector2) -> void:
		if stage == 1 and down:
			stirred += absf(turned(POT))
			if stirred >= 2.5:
				stage = 2
				hint = "Köpük yeşile gelince tıkla: cezveyi çek"

	func release(p: Vector2) -> void:
		if stage == 0 and what != "" and p.distance_to(POT) < 110.0:
			if what == "kahve":
				coffee += 1
			else:
				sugar += 1
			if coffee == 2 and sugar == 1:
				stage = 1
				hint = "Basılı tut, kaşıkla karıştır"
		what = ""

	func step(delta: float) -> void:
		if stage == 2:
			foam += delta * 0.33
			if foam > 1.0:
				foam = 0.0
				hint = "Taştı! Yeşildeyken tıkla"

	func draw(c) -> void:
		room(c, Color(0.6, 0.55, 0.46))
		c.draw_rect(Rect2(POT + Vector2(-90, 62), Vector2(180, 18)), IRON)
		flame(c, POT + Vector2(0, 64), 0.9)
		c.draw_line(POT + Vector2(60, -30), POT + Vector2(195, -62), WOOD.darkened(0.3), 16.0, true)
		c.draw_colored_polygon(PackedVector2Array([POT + Vector2(-72, 60), POT + Vector2(-50, -45), POT + Vector2(-62, -62), POT + Vector2(62, -62), POT + Vector2(50, -45), POT + Vector2(72, 60)]), COPPER)
		var top := POT + Vector2(0, -60)
		c.draw_set_transform(top, 0.0, Vector2(1.0, 0.36))
		c.draw_circle(Vector2.ZERO, 62, COPPER.darkened(0.35))
		c.draw_circle(Vector2.ZERO, 53, Color(0.25, 0.13, 0.06) if coffee > 0 else Color(0.6, 0.75, 0.85))
		c.draw_set_transform(Vector2.ZERO)
		if stage == 1:
			var hand := (mouse - POT).normalized() if down else Vector2.from_angle(time)
			var tip := top + Vector2(hand.x * 34.0, hand.y * 12.0)
			c.draw_line(tip, tip + Vector2(26, -120), WOOD.lightened(0.2), 9.0, true)
			c.ring(POT + Vector2(0, -60), 105, stirred / 2.5)
		if stage == 2:
			for i in 14:
				var a := i * 2.4
				c.draw_circle(top + Vector2(cos(a) * 42.0 * minf(foam + 0.3, 1.0), sin(a) * 13.0 - foam * 34.0), 9.0 + 9.0 * foam, Color(0.62, 0.42, 0.22))
			bar(c, Rect2(60, 110, 40, 210), foam, Vector2(0.74, 0.93), "KÖPÜK", Color(0.62, 0.42, 0.22))
		for info: Array in [[CAN, Color(0.42, 0.24, 0.1), "KAHVE", coffee, 2], [SUGAR, Color(0.8, 0.8, 0.78), "ŞEKER", sugar, 1]]:
			var p: Vector2 = info[0]
			c.draw_rect(Rect2(p - Vector2(52, 48), Vector2(104, 96)), info[1])
			c.draw_rect(Rect2(p - Vector2(56, 54), Vector2(112, 14)), BRASS)
			c.write("%s  %d/%d" % [info[2], info[3], info[4]], p + Vector2(0, 12), 17, Color.WHITE if info[1].v < 0.6 else Color(0.2, 0.2, 0.2))
			if stage == 0 and what == "" and info[3] < info[4]:
				target(c, p, 74)
		if what != "":
			c.draw_line(mouse, mouse + Vector2(75, -38), STEEL, 7.0, true)
			c.draw_circle(mouse, 17, Color(0.25, 0.13, 0.06) if what == "kahve" else Color(0.95, 0.95, 0.95))


# ---------------------------------------------------------------- fırın: yağla, dereceyi ayarla, sür, kapat

class Oven extends Cook:
	const DIAL := Vector2(635, 175)
	const MOUTH := Rect2(60, 90, 400, 220)
	const TRAY := Vector2(610, 395)
	var goal := 220.0
	var heat := 40.0
	var dabs: Array = []          # yağlanacak yerler
	var lid := 0.0                # kapak: 0 açık, 1 kapalı
	var brushing := false
	var many := 1

	func start() -> void:
		if many > 1:
			title = "%d SİMİDİ FIRINA VER" % many if dish == "simit" else "%d TEPSİ BAKLAVAYI FIRINA VER" % many
		goal = {"simit": 220.0, "kuru": 180.0, "ordek": 200.0}[dish] + 10.0 * rng.randi_range(-1, 1)
		at = TRAY
		if dish != "simit":
			brushing = true
			for i in 15:
				dabs.append([Vector2(-150 + (i % 5) * 75, -45 + (i / 5) * 45), false])
			hint = "Fırçayı sür: %s yağla" % ("baklavanın her yerini" if dish == "kuru" else "ördeğin her yerini")
		else:
			_ask_heat()

	func _ask_heat() -> void:
		hint = "Düğmeyi çevir: fırını %d dereceye getir" % roundi(goal)

	func press(p: Vector2) -> void:
		if brushing:
			return
		if stage == 0:
			grab_turn(DIAL)
		elif stage == 1:
			held = p.distance_to(at) < 120.0
		elif stage == 2:
			held = true

	func move(p: Vector2) -> void:
		if brushing:
			if down:
				for d: Array in dabs:
					if p.distance_to(Vector2(390, 235) + d[0] * 1.5) < 62.0:
						d[1] = true
				if dabs.all(func(d): return d[1]):
					brushing = false
					_ask_heat()
		elif stage == 0 and down:
			heat = clampf(heat + turned(DIAL) * 220.0, 40.0, 300.0)
		elif stage == 1 and held:
			at = p
		elif stage == 2 and held:
			lid = clampf(maxf(lid, (MOUTH.end.y + 60.0 - p.y) / 220.0), 0.0, 1.0)
			if lid >= 0.95:
				done = true

	func release(p: Vector2) -> void:
		if brushing:
			return
		if stage == 0:
			if absf(heat - goal) <= 7.0:
				stage = 1
				hint = "Tepsiyi fırına sür"
		elif stage == 1 and held:
			at = MOUTH.get_center() + Vector2(0, 40) if MOUTH.has_point(p) else TRAY
			if at != TRAY:
				stage = 2
				hint = "Kapağı aşağıdan tutup yukarı çek, kapat"
		held = false

	func food(c, p: Vector2, k: float) -> void:
		c.draw_rect(Rect2(p - Vector2(125, 28) * k, Vector2(250, 56) * k), Color(0.3, 0.3, 0.33))
		if dish == "simit":
			for i in many:
				c.draw_arc(p + Vector2(-39 * (many - 1) + i * 78, -4) * k, 24 * k, 0, TAU, 26, Color(0.95, 0.86, 0.66), 13.0 * k, true)
		elif dish == "kuru":
			for i in 12:
				var q := p + Vector2(-95 + (i % 6) * 38, -12 + (i / 6) * 22) * k
				c.draw_colored_polygon(PackedVector2Array([q + Vector2(-17, 0) * k, q + Vector2(0, -10) * k, q + Vector2(17, 0) * k, q + Vector2(0, 10) * k]), Color(0.93, 0.8, 0.5))
				c.draw_circle(q, 3.5 * k, Color(0.4, 0.62, 0.25))
		else:
			var skin := Color(0.92, 0.72, 0.5) if brushing else Color(0.85, 0.55, 0.25)
			c.draw_set_transform(p, 0.0, Vector2(1.7, 1.0) * k)
			c.draw_circle(Vector2(0, -16), 38, skin)
			c.draw_set_transform(Vector2.ZERO)
			for s: float in [-1.0, 1.0]:
				c.draw_line(p + Vector2(58 * s, -8) * k, p + Vector2(98 * s, -30) * k, skin.darkened(0.12), 17.0 * k, true)
				c.draw_circle(p + Vector2(103 * s, -33) * k, 8 * k, Color(0.95, 0.93, 0.85))
			c.draw_line(p + Vector2(-24, -34) * k, p + Vector2(28, -38) * k, skin.lightened(0.25), 7.0 * k, true)

	func draw(c) -> void:
		if brushing:
			c.draw_rect(Rect2(Vector2.ZERO, SIZE), WOOD)
			for i in 8:
				c.draw_line(Vector2(0, 58 * i), Vector2(SIZE.x, 58 * i), WOOD.darkened(0.2), 3.0)
			food(c, Vector2(390, 245), 2.5)
			for d: Array in dabs:
				if d[1]:
					c.draw_circle(Vector2(390, 235) + d[0] * 1.5, 36, Color(1.0, 0.85, 0.35, 0.28))
			c.draw_line(mouse, mouse + Vector2(110, -90), WOOD.lightened(0.3), 13.0, true)
			c.draw_line(mouse + Vector2(-18, 14), mouse + Vector2(16, -12), Color(0.95, 0.8, 0.4), 26.0, true)
			return
		var brick := Color(0.55, 0.25, 0.17)
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), brick)
		for y in 12:
			c.draw_line(Vector2(0, y * 40), Vector2(SIZE.x, y * 40), brick.darkened(0.3), 3.0)
			for x in 12:
				c.draw_line(Vector2(x * 72 + (36 if y % 2 else 0), y * 40), Vector2(x * 72 + (36 if y % 2 else 0), y * 40 + 40), brick.darkened(0.3), 3.0)
		var warm := clampf((heat - 40.0) / 220.0, 0.0, 1.0)
		c.draw_rect(MOUTH.grow(14), IRON)
		c.draw_rect(MOUTH, Color(0.08, 0.03, 0.02).lerp(Color(0.85, 0.28, 0.06), warm))
		for i in 7:
			flame(c, Vector2(100 + i * 53, MOUTH.end.y), 0.25 + 0.6 * warm)
		if stage == 1 and not held:
			target(c, MOUTH.get_center(), 80)
		if stage == 2:
			food(c, at, 0.85)
			var h := MOUTH.size.y * lid
			c.draw_rect(Rect2(MOUTH.position.x, MOUTH.end.y - h, MOUTH.size.x, h), Color(0.25, 0.25, 0.28))
			c.draw_line(Vector2(180, MOUTH.end.y - h + 14), Vector2(340, MOUTH.end.y - h + 14), BRASS, 12.0, true)
			if lid < 0.05:
				c.draw_rect(Rect2(MOUTH.position.x, MOUTH.end.y + 14, MOUTH.size.x, 60), Color(0.25, 0.25, 0.28))
				c.draw_line(Vector2(180, MOUTH.end.y + 42), Vector2(340, MOUTH.end.y + 42), BRASS, 12.0, true)
				target(c, Vector2(260, MOUTH.end.y + 42), 40)
		c.draw_circle(DIAL, 100, Color(0.93, 0.89, 0.78))
		c.draw_arc(DIAL, 100, 0, TAU, 50, BRASS, 9.0, true)
		for i in 14:
			var a := lerpf(-2.3, 2.3, i / 13.0) - PI / 2.0
			c.draw_line(DIAL + Vector2.from_angle(a) * 76.0, DIAL + Vector2.from_angle(a) * 92.0, IRON, 4.0 if i % 2 == 0 else 2.0)
		var mark := lerpf(-2.3, 2.3, (goal - 40.0) / 260.0) - PI / 2.0
		c.draw_arc(DIAL, 84, mark - 0.13, mark + 0.13, 10, Color(0.15, 0.6, 0.25), 17.0)
		var a := lerpf(-2.3, 2.3, (heat - 40.0) / 260.0) - PI / 2.0
		c.draw_line(DIAL, DIAL + Vector2.from_angle(a) * 78.0, Color(0.75, 0.1, 0.06), 8.0, true)
		c.draw_circle(DIAL, 24, BRASS)
		c.write("%d°" % roundi(heat), DIAL + Vector2(0, 58), 26, Color(0.2, 0.12, 0.06))
		if stage <= 1:
			food(c, at, 1.0)


# ---------------------------------------------------------------- tost

class Toast extends Cook:
	const PLATE := Vector2(300, 330)
	const CHEESE := Vector2(660, 350)
	const TOP := Vector2(660, 200)
	const UP := 70.0
	var lever := 0.0
	var brown := 0.0

	func start() -> void:
		at = CHEESE
		hint = "Kaşarı ekmeğin üstüne koy"

	func press(p: Vector2) -> void:
		held = p.distance_to(at) < 85.0 if stage < 2 else p.distance_to(Vector2(520, 110 + lever * 130.0)) < 90.0

	func move(p: Vector2) -> void:
		if not held:
			return
		if stage < 2:
			at = p
		else:
			lever = clampf((p.y - 110.0) / 130.0, 0.0, 1.0)

	func release(p: Vector2) -> void:
		if held and stage < 2:
			var ok := p.distance_to(PLATE) < 120.0
			if ok:
				stage += 1
			at = TOP if stage == 1 else (Vector2(-300, 0) if stage == 2 else CHEESE)
			hint = ["Kaşarı ekmeğin üstüne koy", "Öteki dilimi üstüne kapat", "Kolu aşağı bastır, kızarma yeşile gelince bırak"][stage]
		elif stage == 2:
			if brown >= 0.62 and brown <= 0.86:
				done = true
		held = false

	func step(delta: float) -> void:
		if stage < 2:
			return
		if not held:
			lever = move_toward(lever, 0.0, delta * 3.0)
		if lever > 0.85:
			brown += delta * 0.36
			if brown > 0.98:
				brown = 0.3
				hint = "Yanıyordu! Yeşildeyken bırak"

	func bread(c, p: Vector2, tint: float) -> void:
		c.draw_rect(Rect2(p - Vector2(95, 14), Vector2(190, 28)), Color(0.93, 0.8, 0.55).lerp(Color(0.6, 0.35, 0.12), tint))
		c.draw_rect(Rect2(p - Vector2(95, 14), Vector2(190, 28)), Color(0.55, 0.33, 0.13), false, 4.0)

	func draw(c) -> void:
		room(c, Color(0.52, 0.58, 0.6))
		c.draw_rect(Rect2(PLATE + Vector2(-140, 18), Vector2(280, 46)), STEEL)
		c.draw_rect(Rect2(PLATE + Vector2(-140, 18), Vector2(280, 8)), HOT if stage == 2 else STEEL.darkened(0.3))
		bread(c, PLATE, brown)
		if stage >= 1:
			c.draw_rect(Rect2(PLATE - Vector2(100, 30), Vector2(200, 16)), Color(0.98, 0.78, 0.25))
			if brown > 0.4:
				for i in 4:
					c.draw_circle(PLATE + Vector2(-78 + i * 50, -14 + 9.0 * brown), 8, Color(0.98, 0.78, 0.25))
		if stage >= 2:
			bread(c, PLATE - Vector2(0, 44), brown)
			var y := 110.0 + lever * 130.0
			c.draw_line(Vector2(120, 300), Vector2(120, 120), IRON, 18.0, true)
			c.draw_line(Vector2(120, 150 + lever * 60), Vector2(520, y), STEEL, 17.0, true)
			c.draw_rect(Rect2(170, y - 40 + 14 * lever + 60 * (1.0 - lever) * 0.4, 260, 36), IRON)
			c.draw_circle(Vector2(520, y), 24, Color(0.75, 0.12, 0.08))
			if not held:
				target(c, Vector2(520, y), 38)
			bar(c, Rect2(660, 100, 44, 230), brown, Vector2(0.62, 0.86), "KIZARMA", Color(0.8, 0.5, 0.18))
			if lever > 0.85:
				for i in 6:
					var k := fmod(time * 0.8 + i * 0.17, 1.0)
					c.draw_circle(Vector2(200 + i * 40, 250 - k * 120.0), 9 + 13 * k, Color(1, 1, 1, 0.3 * (1.0 - k)))
		else:
			target(c, PLATE - Vector2(0, 16), 60)
			if stage == 0:
				c.draw_rect(Rect2(at - Vector2(70, 14), Vector2(140, 28)), Color(0.98, 0.78, 0.25))
				bread(c, TOP, 0.0)
			else:
				bread(c, at, 0.0)


# ---------------------------------------------------------------- köfte: diz, yelpazele

class Grill extends Cook:
	const SPOTS := [Vector2(190, 215), Vector2(330, 215), Vector2(470, 215)]
	const PILE := Vector2(670, 330)
	var placed := 0
	var heat := 0.25
	var kept := 0.0
	var _before := 0.0

	func start() -> void:
		at = PILE
		hint = "Üç köfteyi ızgaraya diz"

	func press(p: Vector2) -> void:
		_before = p.x
		held = stage == 0 and p.distance_to(PILE) < 80.0

	func move(p: Vector2) -> void:
		if held:
			at = p
		elif stage == 1 and down:
			heat = minf(heat + absf(p.x - _before) * 0.00062, 1.0)
		_before = p.x

	func release(p: Vector2) -> void:
		if held and p.distance_to(SPOTS[placed]) < 85.0:
			placed += 1
			if placed == 3:
				stage = 1
				hint = "Basılı tutup sağa sola salla: közü yeşilde tut"
		held = false
		at = PILE

	func step(delta: float) -> void:
		if stage == 0:
			return
		heat = maxf(heat - delta * 0.3, 0.0)
		if heat >= 0.5 and heat <= 0.82:
			kept += delta
			if kept >= 2.2:
				done = true

	func patty(c, p: Vector2) -> void:
		c.draw_circle(p, 42, Color(0.72, 0.28, 0.26).lerp(Color(0.4, 0.2, 0.12), kept / 3.0))
		c.draw_arc(p, 42, 0, TAU, 30, Color(0.45, 0.16, 0.14), 4.0, true)

	func draw(c) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.17, 0.16, 0.16))
		c.draw_rect(Rect2(90, 100, 480, 235), Color(0.12, 0.05, 0.03).lerp(Color(0.95, 0.32, 0.06), heat))
		for i in 34:
			c.draw_circle(Vector2(110 + (i * 53) % 440, 125 + (i * 37) % 190), 15, Color(0.25, 0.08, 0.05).lerp(HOT, clampf(heat + 0.2 * sin(time * 3.0 + i), 0.0, 1.0)))
		for i in 13:
			c.draw_line(Vector2(100 + i * 38, 100), Vector2(100 + i * 38, 335), STEEL, 7.0)
		c.draw_rect(Rect2(90, 100, 480, 235), IRON, false, 14.0)
		for i in 3:
			if i < placed:
				patty(c, SPOTS[i])
			elif i == placed and stage == 0:
				target(c, SPOTS[i], 44)
		if stage == 0:
			c.draw_circle(PILE, 82, Color(0.93, 0.93, 0.9))
			for i in 3 - placed:
				patty(c, PILE + Vector2(-20 + i * 20, -12 + i * 12) if not (held and i == 0) else at)
		else:
			bar(c, Rect2(650, 80, 44, 230), heat, Vector2(0.5, 0.82), "KÖZ")
			c.ring(Vector2(672, 390), 40, kept / 2.2)
			var p := mouse if down else Vector2(330, 390)
			c.draw_line(p + Vector2(0, 20), p + Vector2(0, 110), WOOD.lightened(0.2), 13.0, true)
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-75, -60), p + Vector2(75, -60), p + Vector2(28, 32), p + Vector2(-28, 32)]), Color(0.78, 0.62, 0.36))
			for i in 5:
				c.draw_line(p + Vector2(-60 + i * 30, -58), p + Vector2(-20 + i * 10, 30), Color(0.55, 0.4, 0.2), 3.0)


# ---------------------------------------------------------------- şiş kebap

class Skewer extends Cook:
	const ORDER := ["et", "domates", "et", "biber", "et"]
	const LOOK := {"et": Color(0.6, 0.22, 0.17), "domates": Color(0.88, 0.18, 0.1), "biber": Color(0.3, 0.6, 0.2)}
	const PLACES := {"et": Vector2(170, 365), "domates": Vector2(390, 365), "biber": Vector2(610, 365)}
	var count := 0
	var what := ""

	func start() -> void:
		_say()

	func _say() -> void:
		hint = "Sıradaki: %s. Alıp şişin ucuna tak" % Base.UI.upper(ORDER[count])

	func press(p: Vector2) -> void:
		what = ""
		for id: String in PLACES:
			if p.distance_to(PLACES[id]) < 75.0:
				what = id

	func release(p: Vector2) -> void:
		if what != "" and p.distance_to(Vector2(120, 160)) < 130.0:
			if what == ORDER[count]:
				count += 1
				if count == ORDER.size():
					done = true
				else:
					_say()
			else:
				hint = "O değil! Üstteki sıraya bak"
		what = ""

	func piece(c, id: String, p: Vector2, r: float) -> void:
		var color: Color = LOOK[id]
		if id == "et":
			c.draw_rect(Rect2(p - Vector2(r, r * 0.85), Vector2(r * 2, r * 1.7)), color)
			c.draw_line(p + Vector2(-r * 0.6, -r * 0.3), p + Vector2(r * 0.5, r * 0.1), color.lightened(0.3), 5.0, true)
		else:
			c.draw_circle(p, r, color)
			c.draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.25, color.lightened(0.45))

	func draw(c) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), WOOD)
		for i in 8:
			c.draw_line(Vector2(0, 58 * i), Vector2(SIZE.x, 58 * i), WOOD.darkened(0.2), 3.0)
		for i in ORDER.size():
			piece(c, ORDER[i], Vector2(230 + i * 80, 42), 20)
			if i < count:
				c.draw_circle(Vector2(230 + i * 80, 42), 9, GOOD)
		c.draw_line(Vector2(90, 160), Vector2(720, 160), STEEL, 10.0, true)
		c.draw_colored_polygon(PackedVector2Array([Vector2(92, 152), Vector2(56, 160), Vector2(92, 168)]), STEEL)
		c.draw_rect(Rect2(690, 145, 60, 30), WOOD.darkened(0.4))
		for i in count:
			piece(c, ORDER[i], Vector2(640 - i * 88, 160), 40)
		target(c, Vector2(110, 160), 40)
		for id: String in PLACES:
			c.draw_circle(PLACES[id], 78, Color(0.93, 0.93, 0.9))
			for k in 3:
				piece(c, id, PLACES[id] + Vector2(-26 + k * 26, 14 if k == 1 else -10), 25)
		if what != "":
			piece(c, what, mouse, 38)


# ---------------------------------------------------------------- döner: tak ve kes

class Spit extends Cook:
	const POLE := Vector2(330, 250)
	const MEAT := Vector2(620, 270)
	const NUT := Vector2(330, 70)
	var turns := 0.0

	func start() -> void:
		at = MEAT
		hint = "Eti kaldır, şişe geçir"

	func press(p: Vector2) -> void:
		if stage == 0:
			held = p.distance_to(at) < 120.0
		else:
			grab_turn(NUT)

	func move(p: Vector2) -> void:
		if stage == 0 and held:
			at = p
		elif stage == 1 and down:
			turns += maxf(turned(NUT), 0.0)
			if turns >= 2.0:
				done = true

	func release(p: Vector2) -> void:
		if stage == 0 and held:
			at = POLE if p.distance_to(POLE) < 85.0 else MEAT
			if at == POLE:
				stage = 1
				hint = "Üstteki somunu SAAT YÖNÜNDE çevirip sıkıştır"
		held = false

	func draw(c) -> void:
		room(c, Color(0.4, 0.42, 0.42))
		c.draw_rect(Rect2(130, 60, 40, 340), IRON)
		for i in 6:
			c.draw_rect(Rect2(172, 90 + i * 48, 12, 30), HOT)
		c.draw_rect(Rect2(230, 395, 200, 20), STEEL)
		c.draw_line(Vector2(330, 60), Vector2(330, 400), STEEL, 9.0)
		if stage == 0:
			target(c, POLE, 75)
		for i in 9:
			var w := 62.0 + i * 7.0 + 6.0 * sin(i * 2.3)
			c.draw_rect(Rect2(at + Vector2(-w, 118 - i * 27), Vector2(w * 2, 24)), Color(0.7, 0.32, 0.27) if i % 3 else Color(0.88, 0.62, 0.55))
		if stage == 1:
			c.hex(NUT, 34, turns * TAU, BRASS)
			c.ring(NUT, 54, turns / 2.0)
			var hand := (mouse - NUT).normalized() if down else Vector2.from_angle(turns * TAU)
			c.draw_line(NUT + hand * 30, NUT + hand * 130, STEEL, 15.0, true)


class Carve extends Cook:
	const EDGE := 455.0
	const CUTS := 3
	var cuts := 0
	var from := -1.0
	var shown := 0.0
	var slices: Array = []

	func start() -> void:
		hint = "Bıçağı etin kenarında yukarıdan aşağı çek"

	func press(p: Vector2) -> void:
		from = p.y if absf(p.x - EDGE) < 75.0 and p.y < 190.0 else -1.0
		if from < 0.0:
			hint = "Etin üstünden başla, aşağı çek"

	func move(p: Vector2) -> void:
		if from < 0.0 or not down:
			return
		if absf(p.x - EDGE) > 95.0:
			from = -1.0
			hint = "Kaydı! Kenardan ayrılma"
			return
		shown = clampf((p.y - from) / 190.0, 0.0, 1.0)
		if shown >= 1.0:
			from = -1.0
			shown = 0.0
			cuts += 1
			for i in 4:
				slices.append([Vector2(420 + rng.randf() * 110, 372 + rng.randf() * 22), rng.randf() * 0.8 - 0.4])
			hint = "Güzel! %d dilim daha" % (CUTS - cuts)
			if cuts >= CUTS:
				done = true

	func release(_p: Vector2) -> void:
		from = -1.0
		shown = 0.0

	func draw(c) -> void:
		room(c, Color(0.4, 0.42, 0.42))
		c.draw_rect(Rect2(180, 40, 36, 340), IRON)
		for i in 6:
			c.draw_rect(Rect2(218, 70 + i * 48, 12, 30), HOT)
		c.draw_line(Vector2(350, 30), Vector2(350, 385), STEEL, 9.0)
		for i in 11:
			var w := 68.0 + i * 4.5 + 6.0 * sin(i * 2.3 + time * 0.4) - cuts * 4.0
			c.draw_rect(Rect2(350 - w, 335 - i * 27, w * 2, 25), Color(0.42, 0.2, 0.09) if i % 3 else Color(0.6, 0.36, 0.2))
		c.draw_rect(Rect2(385, 401, 210, 12), Color(0.93, 0.93, 0.9))
		c.draw_set_transform(Vector2(490, 392), 0.0, Vector2(1.0, 0.17))      # ikiye açılmış somun
		c.draw_circle(Vector2.ZERO, 92, Color(0.72, 0.44, 0.18))
		c.draw_set_transform(Vector2(490, 386), 0.0, Vector2(1.0, 0.13))
		c.draw_circle(Vector2.ZERO, 86, Color(0.96, 0.86, 0.64))
		c.draw_set_transform(Vector2.ZERO)
		for s: Array in slices:
			c.draw_set_transform(s[0], s[1])
			c.draw_rect(Rect2(-24, -6, 48, 12), Color(0.45, 0.22, 0.1))
			c.draw_set_transform(Vector2.ZERO)
		if from < 0.0:
			target(c, Vector2(EDGE, 100), 34)
			c.draw_line(Vector2(EDGE + 60, 100), Vector2(EDGE + 60, 300), GLOW, 5.0, true)
			c.draw_line(Vector2(EDGE + 60, 300), Vector2(EDGE + 46, 278), GLOW, 5.0, true)
			c.draw_line(Vector2(EDGE + 60, 300), Vector2(EDGE + 74, 278), GLOW, 5.0, true)
		c.draw_line(mouse + Vector2(4, 0), mouse + Vector2(30, -170), Color(0.85, 0.87, 0.9), 15.0, true)
		c.draw_line(mouse + Vector2(4, 0), mouse + Vector2(-8, 60), WOOD.darkened(0.2), 20.0, true)


# ---------------------------------------------------------------- hamburger: katları üst üste düşür

class Burger extends Cook:
	const MID := 390.0
	const LAYERS := [["MARUL", Color(0.35, 0.68, 0.22), 26.0], ["KÖFTE", Color(0.32, 0.16, 0.08), 30.0], ["DOMATES", Color(0.86, 0.18, 0.1), 20.0], ["ÜST EKMEK", Color(0.85, 0.56, 0.26), 60.0]]
	var stack: Array = []        # düşenlerin x'i
	var falling := false
	var y := 70.0
	var x := MID

	func start() -> void:
		_say()

	func _say() -> void:
		hint = "%s: ekmeğin üstüne gelince tıkla" % LAYERS[stack.size()][0]

	func _top() -> float:
		var h := 372.0
		for i in stack.size():
			h -= LAYERS[i][2]
		return h

	func press(_p: Vector2) -> void:
		falling = true

	func step(delta: float) -> void:
		if stack.size() >= LAYERS.size():
			return
		if not falling:
			x = MID + sin(time * (1.7 + 0.25 * stack.size())) * 250.0
			y = 70.0
			return
		y += delta * 900.0
		if y >= _top() - LAYERS[stack.size()][2]:
			falling = false
			if absf(x - MID) < 62.0:
				stack.append(x)
				if stack.size() == LAYERS.size():
					done = true
				else:
					_say()
			else:
				hint = "Iskaladın! Tam üstündeyken tıkla"

	func layer(c, i: int, p: Vector2) -> void:
		var h: float = LAYERS[i][2]
		var color: Color = LAYERS[i][1]
		if i == 3:
			c.draw_set_transform(p + Vector2(0, h), 0.0, Vector2(1.0, 0.55))
			c.draw_arc(Vector2.ZERO, 55, PI, TAU, 40, color, 110.0)
			c.draw_set_transform(Vector2.ZERO)
			for k in 8:
				c.draw_circle(p + Vector2(-70 + k * 20, 24 - 14.0 * sin(k / 7.0 * PI)), 3.5, Color(0.97, 0.93, 0.78))
			return
		c.draw_rect(Rect2(p - Vector2(112, 0), Vector2(224, h)), color)
		if i == 0:
			for k in 12:
				c.draw_circle(p + Vector2(-110 + k * 20, h), 12, color.lightened(0.1 if k % 2 else 0.0))

	func draw(c) -> void:
		room(c, Color(0.6, 0.55, 0.46))
		c.draw_rect(Rect2(MID - 175, 412, 350, 14), Color(0.93, 0.93, 0.9))
		c.draw_rect(Rect2(MID - 110, 372, 220, 40), Color(0.8, 0.5, 0.22))
		var h := 372.0
		for i in stack.size():
			h -= LAYERS[i][2]
			layer(c, i, Vector2(stack[i], h))
		if stack.size() < LAYERS.size():
			if not falling:
				c.draw_line(Vector2(x, 0), Vector2(x, y - 6), STEEL, 4.0)
			layer(c, stack.size(), Vector2(x, y))
			c.draw_line(Vector2(MID - 62, _top() - 6), Vector2(MID + 62, _top() - 6), GLOW, 4.0)


# ---------------------------------------------------------------- baklava şerbeti

class Syrup extends Cook:
	const BOX := Rect2(150, 130, 480, 290)
	var cells: Array = []        # {at, fill}

	func start() -> void:
		hint = "Basılı tut, şerbeti her dilime gezdir"
		for i in 15:
			cells.append({"at": BOX.position + Vector2(48 + (i % 5) * 96, 48 + (i / 5) * 97), "fill": 0.0})

	func step(delta: float) -> void:
		if not down:
			return
		for q: Dictionary in cells:
			var d := mouse.distance_to(q["at"])
			if d < 85.0:
				q["fill"] = minf(float(q["fill"]) + delta * 2.6 * (1.0 - d / 120.0), 1.0)
		if cells.all(func(q): return q["fill"] >= 0.75):
			done = true

	func draw(c) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.88, 0.86, 0.82))
		c.draw_rect(BOX.grow(20), COPPER)
		c.draw_rect(BOX, Color(0.9, 0.72, 0.4))
		for q: Dictionary in cells:
			var p: Vector2 = q["at"]
			var shape := PackedVector2Array([p + Vector2(-44, 0), p + Vector2(0, -42), p + Vector2(44, 0), p + Vector2(0, 42)])
			c.draw_colored_polygon(shape, Color(0.96, 0.85, 0.58).lerp(Color(0.8, 0.45, 0.1), q["fill"]))
			shape.append(shape[0])
			c.draw_polyline(shape, Color(0.6, 0.35, 0.12), 4.0, true)
			c.draw_circle(p, 9, Color(0.4, 0.62, 0.25))
			if q["fill"] >= 0.75:
				c.draw_line(p + Vector2(-20, -10), p + Vector2(8, -28), Color(1, 1, 0.85, 0.7), 5.0, true)
		var pour := mouse + Vector2(-6, -70)
		if down:
			c.draw_line(pour + Vector2(0, 8), mouse, Color(0.88, 0.58, 0.15, 0.9), 9.0, true)
			c.draw_circle(mouse, 15, Color(0.88, 0.58, 0.15, 0.7))
		c.draw_line(pour, pour + Vector2(100, -42), COPPER.darkened(0.2), 12.0, true)
		c.draw_circle(pour + Vector2(16, -12), 34, COPPER)
		c.draw_circle(pour + Vector2(16, -17), 24, Color(0.88, 0.58, 0.15))


# ---------------------------------------------------------------- sütlaç: ne yavaş ne hızlı karıştır

class Pudding extends Cook:
	const POT := Vector2(310, 235)
	var pace := 0.0              # sn'de kaç tur
	var kept := 0.0
	var turn := 0.0
	var _sum := 0.0

	func start() -> void:
		hint = "Basılı tut, tencereyi aynı hızda karıştır"

	func press(_p: Vector2) -> void:
		grab_turn(POT)

	func move(_p: Vector2) -> void:
		if down:
			var s := absf(turned(POT))
			_sum += s
			turn += s * TAU

	func step(delta: float) -> void:
		pace = lerpf(pace, _sum / delta, minf(delta * 5.0, 1.0))
		_sum = 0.0
		var level := pace / 2.6
		if level >= 0.3 and level <= 0.75:
			kept += delta
			hint = "Böyle devam et"
			if kept >= 3.5:
				done = true
		elif level > 0.75:
			hint = "Çok hızlı, taşıyor!"
		elif kept > 0.0:
			hint = "Durma, dibi tutar!"
			kept = maxf(kept - delta * 0.5, 0.0)

	func draw(c) -> void:
		c.draw_rect(Rect2(Vector2.ZERO, SIZE), IRON)
		for i in 12:
			var a := TAU * i / 12.0
			c.draw_circle(POT + Vector2.from_angle(a) * 208.0, 13 + 3.0 * sin(time * 9.0 + i), HOT)
		c.draw_circle(POT, 200, STEEL.darkened(0.2))
		c.draw_circle(POT, 180, Color(0.97, 0.95, 0.88))
		for i in 4:
			c.draw_arc(POT, 50.0 + i * 34.0, turn + i, turn + i + 2.2, 30, Color(0.86, 0.82, 0.7), 6.0, true)
		for i in 26:
			var a := i * 2.4 + turn * (0.6 + 0.02 * i)
			c.draw_circle(POT + Vector2.from_angle(a) * (20.0 + 5.8 * i), 5, Color(1, 1, 1))
		if pace > 2.0:
			for i in 7:
				c.draw_circle(POT + Vector2.from_angle(i * 0.9 + time * 3.0) * 196.0, 13, Color(0.97, 0.95, 0.88))
		var hand := POT + (mouse - POT).limit_length(140.0) if down else POT + Vector2(60, 20)
		c.draw_line(hand, hand + Vector2(120, -130), WOOD.lightened(0.25), 17.0, true)
		c.draw_circle(hand, 24, WOOD.lightened(0.2))
		bar(c, Rect2(620, 90, 48, 240), pace / 2.6, Vector2(0.3, 0.75), "HIZ", Color(0.4, 0.7, 0.95))
		c.ring(Vector2(644, 395), 40, kept / 3.5)
