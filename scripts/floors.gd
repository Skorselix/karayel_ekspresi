extends RefCounted
## Otel vagonu, vagonların ikinci katları ve döner merdivenler.
## Ölçüler vagonun kendi eksenlerinde: x sağ (peron), y yukarı, z arka.

const U = preload("res://scripts/util.gd")
const B = preload("res://scripts/train_builder.gd")
const Goods = preload("res://scripts/goods.gd")
const Passenger = preload("res://scripts/passenger.gd")

const FLOOR := B.FLOOR
const DECK := B.DECK
const RISE := DECK - FLOOR
const HOTEL := 15.0              # otel vagonunun boyu
const HOTEL_DOOR := 6.8          # biniş kapılarının ortaya uzaklığı
const DECK_ON := {"yatak": "otel", "ust1": "v1", "ust2": "v2"}      # hangi üst kat hangi vagonun üstünde
const HOTEL_STAIR := {"at": Vector2(-0.8, -1.6), "wide": 0.6, "low": 0.35, "high": 0.8}
const WAGON_STAIR := {"at": Vector2(-0.955, 3.93), "wide": 0.47, "low": -0.27, "high": -0.27}
const LANE := 0.75               # resepsiyonun önünde koridor sağa kayar
const LANE_FROM := -6.35
const LANE_TO := -0.8
const DESK := Vector2(-5.35, -2.95)      # resepsiyon masası (z)
const LOCKERS := 12
const LOCKER_MID := -4.12         # dolapların ortası (z)
const ROOMS := 3
const ROOM_Z := [-5.4, -0.93, 2.27]      # odaların ön duvarı
const ROOM_LONG := 3.15
const BATH := Vector2(5.47, 7.3)      # ortak banyo (z)
const WALL := 0.55               # odalarla koridorun arasındaki duvar (x)
const CORRIDOR := 1.0           # üst katta koridorun ortası (x)
const LIFT := Vector2(-0.98, -5.81)      # asansörün ortası (x, z)
const SHAFT := Vector2(0.44, 0.38)       # boşluğun yarı eni (x) ve yarı boyu (z)
const UP_ROWS := 4               # yolcu vagonlarının üst katında koltuk sırası

const VELVET := Color(0.52, 0.06, 0.12)
const PANEL := Color(0.36, 0.17, 0.09)


# ---------------------------------------------------------------- döner merdiven

## info: HOTEL_STAIR gibi. rule: hangi yükseltmeyle gelir.
static func _spiral(train, car: Node3D, info: Dictionary, rule: String) -> void:
	var at: Vector2 = info["at"]
	var wide: float = info["wide"]
	var n: Node3D = train.add_kit(U.node(car, Vector3(at.x, FLOOR, at.y)), rule)
	var wood := U.mat(Color(0.36, 0.2, 0.1), 0.45)
	var brass := U.mat(B.BRASS, 0.35, 0.85)
	var iron := U.mat(B.IRON, 0.45, 0.5)
	U.cyl(n, 0.045, RISE + 0.95, Vector3(0, (RISE + 0.95) / 2.0, 0), iron, Vector3.ZERO, -1.0, 12)
	U.sphere(n, 0.07, Vector3(0, RISE + 0.97, 0), brass)
	const STEPS := 14
	for i in STEPS:
		var a := TAU * (i + 0.5) / STEPS
		var y := RISE * (i + 1.0) / STEPS - 0.02
		var out := Vector3(cos(a), 0, sin(a))
		for k in 3:      # içe doğru daralan basamak
			var r := wide * (0.25 + 0.3 * k)
			U.box(n, Vector3(wide * 0.32, 0.04, TAU * r / STEPS + 0.05), out * r + Vector3(0, y, 0), wood, Vector3(0, -a, 0))
		U.box(n, Vector3(0.012, 0.045, TAU * wide / STEPS), out * (wide - 0.012) + Vector3(0, y, 0), brass, Vector3(0, -a, 0))
		if i > 1 and i < STEPS - 1:
			U.cyl(n, 0.011, 0.85, out * (wide - 0.03) + Vector3(0, y + 0.42, 0), brass, Vector3.ZERO, -1.0, 6)
			var b := TAU * (i + 1.5) / STEPS
			var p := out * (wide - 0.03) + Vector3(0, y + 0.85, 0)
			var q := Vector3(cos(b), 0, sin(b)) * (wide - 0.03) + Vector3(0, y + 0.85 + RISE / STEPS, 0)
			if i < STEPS - 2:
				_rod(n, p, q, 0.018, wood)
	U.bake(n)
	var s: float = train._car_center(car) + at.y
	train.stairs.append({"car": car, "at": at, "r": wide * 0.62, "s": s, "low": info["low"], "high": info["high"], "needs": rule, "hotel": rule == "yatak"})


static func _rod(n: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var d := b - a
	var mi := U.cyl(n, r, d.length() + 0.01, (a + b) / 2.0, m, Vector3.ZERO, -1.0, 7)
	mi.basis = Basis(Quaternion(Vector3.UP, d.normalized()))


## Merdivendeki yer: t 0 (alt) .. 1 (üst); dışındaki kısım koridora bağlanan düz adım.
static func stair_at(st: Dictionary, t: float) -> Vector3:
	var at: Vector2 = st["at"]
	var r: float = st["r"]
	if t < 0.0:
		return Vector3(lerpf(at.x + r, st["low"], minf(-t / EDGE, 1.0)), FLOOR, at.y)
	if t > 1.0:
		return Vector3(lerpf(at.x + r, st["high"], minf((t - 1.0) / EDGE, 1.0)), DECK, at.y)
	return Vector3(at.x + r * cos(TAU * t), FLOOR + RISE * t, at.y + r * sin(TAU * t))


const EDGE := 0.12               # düz adımın t cinsinden boyu


## Yolcunun yürüyeceği noktalar (alttan üste).
static func stair_path(st: Dictionary) -> Array:
	var list: Array = [stair_at(st, -EDGE)]
	for i in 13:
		list.append(stair_at(st, i / 12.0))
	list.append(stair_at(st, 1.0 + EDGE))
	return list


# ---------------------------------------------------------------- üst katın kabuğu

## Zemin (merdiven boşluklu), duvarlar, çatı. hole: Rect2 (x, z). Vagonun çatısının üstüne oturur.
static func _shell(train, id: String, car: Node3D, half: float, hole: Rect2, outer: Material, inner: Material, words: String, shaft := Rect2()) -> Node3D:
	var deck := U.node(car)
	train.decks[id] = {"car": car, "node": deck, "hang": null}
	var brass := U.mat(B.BRASS, 0.35, 0.85)
	var wood := U.mat(Color(0.3, 0.15, 0.07), 0.4)
	var base := DECK - 0.15
	var z0 := hole.position.y
	var z1 := hole.end.y
	for part: Rect2 in _around(Rect2(-1.5, -half, 3.0, z0 + half), shaft):      # asansör boşluğu da açık kalır
		U.box(deck, Vector3(part.size.x, 0.28, part.size.y), Vector3(part.get_center().x, base, part.get_center().y), wood)
		U.box(deck, Vector3(part.size.x - 0.04, 0.02, part.size.y), Vector3(part.get_center().x, base - 0.145, part.get_center().y), inner)
	U.box(deck, Vector3(3.0, 0.28, half - z1), Vector3(0, base, (z1 + half) / 2.0), wood)
	U.box(deck, Vector3(1.5 - hole.end.x, 0.28, z1 - z0), Vector3((1.5 + hole.end.x) / 2.0, base, (z0 + z1) / 2.0), wood)
	U.box(deck, Vector3(hole.position.x + 1.5, 0.28, z1 - z0), Vector3((hole.position.x - 1.5) / 2.0, base, (z0 + z1) / 2.0), wood)
	U.box(deck, Vector3(2.96, 0.02, half - z1), Vector3(0, base - 0.145, (z1 + half) / 2.0), inner)
	var posts := roundi(half * 2.0 / 1.6)
	for side: float in [-1.0, 1.0]:
		U.box(deck, Vector3(0.05, 1.03, half * 2.0), Vector3(1.49 * side, DECK + 0.235, 0), outer)
		U.box(deck, Vector3(0.03, 0.75, half * 2.0), Vector3(1.45 * side, DECK + 0.375, 0), inner)
		B._glass(deck, Vector3(0.015, 0.8, half * 2.0), Vector3(1.47 * side, DECK + 1.15, 0))
		U.box(deck, Vector3(0.05, 0.5, half * 2.0), Vector3(1.49 * side, DECK + 1.8, 0), outer)
		U.box(deck, Vector3(0.03, 0.5, half * 2.0), Vector3(1.45 * side, DECK + 1.8, 0), inner)
		U.box(deck, Vector3(0.02, 0.05, half * 2.0), Vector3(1.525 * side, DECK + 0.62, 0), brass)
		U.box(deck, Vector3(0.02, 0.04, half * 2.0), Vector3(1.525 * side, DECK - 0.24, 0), brass)
		U.label(deck, words, Vector3(1.56 * side, DECK + 0.32, 0), 0.012, Vector3(0, PI / 2 * side, 0), B.BRASS)
		for i in posts + 1:
			U.box(deck, Vector3(0.08, 0.82, 0.18), Vector3(1.47 * side, DECK + 1.15, -half + 0.1 + i * (half * 2.0 - 0.2) / posts), outer)
	for end: float in [-1.0, 1.0]:
		U.box(deck, Vector3(3.02, 2.35, 0.08), Vector3(0, DECK + 0.89, half * end), outer)
		U.box(deck, Vector3(2.9, 2.0, 0.02), Vector3(0, DECK + 1.02, (half - 0.05) * end), inner)
	var roof := U.mat(Color(0.2, 0.2, 0.22))
	U.box(deck, Vector3(3.15, 0.1, half * 2.0 + 0.15), Vector3(0, DECK + 2.09, 0), roof)
	U.box(deck, Vector3(1.8, 0.16, half * 2.0 - 0.4), Vector3(0, DECK + 2.21, 0), roof)
	U.box(deck, Vector3(2.96, 0.02, half * 2.0 - 0.1), Vector3(0, DECK + 2.03, 0), U.mat(B.CREAM))
	for z: float in [z0, z1]:      # boşluğun korkuluğu
		U.box(deck, Vector3(hole.size.x, 0.04, 0.04), Vector3(hole.get_center().x, DECK + 0.85, z), brass)
		for k in 3:
			U.box(deck, Vector3(0.035, 0.85, 0.035), Vector3(hole.position.x + 0.03 + k * (hole.size.x - 0.06) / 2.0, DECK + 0.42, z), brass)
	return deck


## Bir dikdörtgenin delikten arta kalan parçaları (delik sol kenara dayalıdır).
static func _around(whole: Rect2, hole: Rect2) -> Array:
	if hole.size == Vector2.ZERO:
		return [whole]
	return [Rect2(whole.position, Vector2(whole.size.x, hole.position.y - whole.position.y)),
			Rect2(whole.position.x, hole.end.y, whole.size.x, whole.end.y - hole.end.y),
			Rect2(hole.end.x, hole.position.y, whole.end.x - hole.end.x, hole.size.y)]


static func _walk_up(train, car: Node3D, x0: float, x1: float, z0: float, z1: float) -> void:
	var middle: float = train._car_center(car)
	train.deck_walk.append(Rect2(x0, middle + z0, x1 - x0, z1 - z0))


static func _touch(train, parent: Node3D, pos: Vector3, radius: float, kind: String, id: String) -> Dictionary:
	var entry := B._interact(train, parent, pos, radius, kind)
	entry["needs"] = id
	entry["deck"] = true
	return entry


# ---------------------------------------------------------------- yolcu vagonunun ikinci katı

static func build_upper(train, car: Node3D, id: String, number: int, color: Color) -> void:
	var half := B.WAGON_LENGTH / 2.0 - 0.15
	var outer := U.mat(color.darkened(0.12), 0.5, 0.2)
	var inner := U.mat(B.CREAM)
	var wood := U.mat(B.WOOD, 0.6)
	var hole := Rect2(-1.44, 3.44, 0.95, 0.98)
	var deck := _shell(train, id, car, half, hole, outer, inner, "%d. VAGON  ÜST KAT" % number)
	_spiral(train, car, WAGON_STAIR, id)
	U.box(deck, Vector3(0.9, 0.012, half * 2.0 - 0.2), Vector3(0, DECK, 0), U.mat(Color(0.12, 0.2, 0.34), 1.0))
	for z: float in [-3.3, 2.6]:
		B._lamp(train, deck, Vector3(0, DECK + 1.68, z), 0.8, 4.6, "v%d" % number)
	var cloth := U.mat(Color(0.16, 0.34, 0.3), 1.0)
	for i in UP_ROWS:
		var z := -4.35 + i * 1.75
		for side: float in [-1.0, 1.0]:
			U.box(deck, Vector3(0.92, 0.15, 0.52), Vector3(0.96 * side, DECK + 0.455, z), cloth)
			U.box(deck, Vector3(0.92, 0.78, 0.12), Vector3(0.96 * side, DECK + 0.86, z + 0.31), cloth, Vector3(0.06, 0, 0))
			U.box(deck, Vector3(0.94, 0.07, 0.15), Vector3(0.96 * side, DECK + 1.28, z + 0.33), wood)
			U.box(deck, Vector3(0.07, 0.38, 0.46), Vector3(0.53 * side, DECK + 0.19, z), wood)
			U.box(deck, Vector3(0.09, 0.05, 0.46), Vector3(0.53 * side, DECK + 0.66, z), wood)
			U.box(deck, Vector3(0.84, 0.035, 0.36), Vector3(0.98 * side, DECK + 0.7, z - 0.92), wood)      # öndeki masa
			U.cyl(deck, 0.03, 0.68, Vector3(0.98 * side, DECK + 0.34, z - 0.92), U.mat(B.BRASS, 0.35, 0.85))
			for x: float in [0.74, 1.18]:
				train.seats.append({"car": car, "car_no": number, "row": B.ROWS + i + 1, "pos": Vector3(x * side, DECK, z + 0.08), "person": null,
						"table": Vector3(x * side, DECK + 0.72, z - 0.92), "fixed": true, "needs": id, "stair": train.stairs.size() - 1})
	# Arkada: saksılar ve manzara penceresinin önünde sıra
	for x: float in [-1.1, 1.1]:
		U.cyl(deck, 0.17, 0.3, Vector3(x, DECK + 0.15, 5.95), U.mat(Color(0.6, 0.3, 0.18), 0.8), Vector3.ZERO, 0.2)
		for k in 7:
			U.box(deck, Vector3(0.05, 0.6, 0.012), Vector3(x + 0.07 * cos(k * 0.9), DECK + 0.55, 5.95 + 0.07 * sin(k * 0.9)), U.mat(Color(0.15, 0.4, 0.16), 0.9), Vector3(0.35 * sin(k * 0.9), k, -0.35 * cos(k * 0.9)))
	U.box(deck, Vector3(1.5, 0.12, 0.45), Vector3(0, DECK + 0.42, 5.95), cloth)
	U.box(deck, Vector3(1.4, 0.36, 0.36), Vector3(0, DECK + 0.18, 5.95), wood)
	_walk_up(train, car, -0.48, 0.48, -half + 0.1, half - 0.75)
	_walk_up(train, car, -0.48, 1.4, 2.0, half - 0.75)


# ---------------------------------------------------------------- otel vagonunun zemin katı

static func build_hotel(train, car: Node3D, front_group: String, rear_group: String) -> void:
	var color := Color(0.07, 0.17, 0.2)
	var outer := U.mat(color, 0.25, 0.3)
	var inner := U.mat(PANEL, 0.35)
	var brass := U.mat(B.BRASS, 0.35, 0.85)
	var wood := U.mat(B.WOOD, 0.6)
	var half := HOTEL / 2.0
	U.box(car, Vector3(2.7, 0.35, HOTEL - 0.2), Vector3(0, FLOOR - 0.28, 0), U.mat(B.BLACK))
	U.box(car, Vector3(3.0, 0.1, HOTEL), Vector3(0, FLOOR - 0.05, 0), U.mat(Color(0.3, 0.17, 0.09)))
	for i in 25:      # damalı mermer
		for k in 5:
			if (i + k) % 2 == 0:
				U.box(car, Vector3(0.58, 0.01, 0.58), Vector3(-1.16 + k * 0.58, FLOOR + 0.006, -7.0 + i * 0.58), U.mat(Color(0.88, 0.84, 0.76), 0.2))
	var info: Dictionary = train.cars.filter(func(c): return c["node"] == car)[0]
	info["no"] = 5
	info["doors"] = [-HOTEL_DOOR, HOTEL_DOOR]
	info["rich"] = true
	var edge := HOTEL_DOOR - B.DOOR_WIDTH / 2.0
	var far := HOTEL_DOOR + B.DOOR_WIDTH / 2.0
	var drape := U.mat(Color(0.08, 0.3, 0.32), 1.0)
	for side: float in [-1.0, 1.0]:
		var x := 1.49 * side
		var xi := 1.45 * side
		U.box(car, Vector3(0.04, 1.2, edge * 2.0), Vector3(x, FLOOR + 0.25, 0), outer)
		U.box(car, Vector3(0.04, 0.85, edge * 2.0), Vector3(xi, FLOOR + 0.425, 0), inner)
		U.box(car, Vector3(0.04, 0.6, edge * 2.0), Vector3(x, FLOOR + 2.15, 0), outer)
		U.box(car, Vector3(0.04, 0.6, edge * 2.0), Vector3(xi, FLOOR + 2.15, 0), inner)
		U.box(car, Vector3(0.14, 0.05, edge * 2.0), Vector3(xi, FLOOR + 0.86, 0), wood)
		U.box(car, Vector3(0.02, 0.07, edge * 2.0), Vector3(1.52 * side, FLOOR + 0.6, 0), brass)
		U.label(car, "KARAYEL OTEL", Vector3(1.56 * side, FLOOR + 0.28, 0), 0.013, Vector3(0, PI / 2 * side, 0), B.BRASS)
		for i in 9:
			var z := -5.6 + i * 1.4
			if side < 0.0 and i < 3:      # dolapların ve asansörün arkası
				U.box(car, Vector3(0.08, 1.0, 1.42), Vector3(1.47 * side, FLOOR + 1.35, z), outer)
			else:
				B._pane(train, car, 5, side, Vector3(1.47 * side, FLOOR + 1.35, z))
		for i in 10:
			var z := -6.3 + i * 1.4
			U.box(car, Vector3(0.08, 1.0, 0.18), Vector3(1.47 * side, FLOOR + 1.35, z), outer)
			if side > 0.0 or i > 3:
				for dz: float in [-0.13, 0.13]:
					U.box(car, Vector3(0.05, 1.02, 0.1), Vector3(1.39 * side, FLOOR + 1.36, z + dz), drape)
		for end: float in [-1.0, 1.0]:
			var z := HOTEL_DOOR * end
			U.box(car, Vector3(0.04, 0.35, B.DOOR_WIDTH), Vector3(x, FLOOR - 0.175, z), outer)
			U.box(car, Vector3(0.04, 0.35, B.DOOR_WIDTH), Vector3(x, FLOOR + 2.275, z), outer)
			U.box(car, Vector3(0.04, 0.35, B.DOOR_WIDTH), Vector3(xi, FLOOR + 2.275, z), inner)
			U.box(car, Vector3(0.08, 2.8, half - far), Vector3(1.47 * side, FLOOR + 1.05, (far + half) / 2.0 * end), outer)
			B._side_door(train, car, side, z, U.mat(color.lightened(0.12), 0.5, 0.2))
	B._end_walls(car, half, outer)
	B._porch(train, car, half, -1.0)
	B._rear(train, car, half)
	var door_paint := U.mat(color.darkened(0.15), 0.5, 0.2)
	B._end_door(train, car, -half + 0.11, door_paint, front_group, true)
	B._end_door(train, car, half - 0.11, door_paint, rear_group, true)
	var roof := U.mat(Color(0.2, 0.2, 0.22))
	var cap: Node3D = train.add_kit(U.node(car), "!yatak")      # ikinci kat gelince çatı kalkar
	U.box(cap, Vector3(3.15, 0.1, HOTEL + 0.1), Vector3(0, FLOOR + 2.5, 0), roof)
	U.box(cap, Vector3(1.8, 0.2, HOTEL - 0.5), Vector3(0, FLOOR + 2.65, 0), roof)
	U.box(cap, Vector3(3.0, 0.02, HOTEL - 0.1), Vector3(0, FLOOR + 2.44, 0), inner)
	for z: float in [-4.4, 0.6, 4.8]:
		B._lamp(train, car, Vector3(0.3, FLOOR + 2.1, z), 0.9, 4.6, "v5")
	B._chandelier(car, Vector3(0.45, FLOOR + 2.3, -2.6))
	B._chandelier(car, Vector3(0.0, FLOOR + 2.3, 2.7))

	_reception(train, car)
	_spiral(train, car, HOTEL_STAIR, "yatak")
	var rope: Node3D = train.add_kit(U.node(car), "!yatak")      # üst kat yokken merdiven yeri
	var stair_z: float = (HOTEL_STAIR["at"] as Vector2).y
	U.cyl(rope, 0.55, 0.012, Vector3(-0.8, FLOOR + 0.012, stair_z), U.mat(Color(0.3, 0.2, 0.12), 0.7))
	for dz: float in [-0.5, 0.5]:
		U.cyl(rope, 0.018, 0.85, Vector3(-0.2, FLOOR + 0.42, stair_z + dz), brass, Vector3.ZERO, -1.0, 8)
	U.box(rope, Vector3(0.022, 0.022, 1.0), Vector3(-0.2, FLOOR + 0.72, stair_z), U.mat(Color(0.5, 0.06, 0.1), 0.9))
	U.label(rope, "ODALAR\nkapalı", Vector3(-0.18, FLOOR + 0.55, stair_z), 0.0016, Vector3(0, PI / 2, 0), B.CREAM)

	_lounge(car)
	for z: float in [-0.7, 2.1, 4.9]:
		B._radiator(train, car, Vector3(1.36, FLOOR, z), 1.0)

	var armor: Node3D = train.add_kit(U.node(car), "zirh")
	for side: float in [-1.0, 1.0]:
		for i in 5:
			U.box(armor, Vector3(0.05, 0.86, 2.4), Vector3(1.55 * side, FLOOR + 0.3, -5.0 + i * 2.5), U.mat(Color(0.3, 0.32, 0.35), 0.45, 0.6))
	var red := U.mat(Color(0.8, 0.08, 0.05), 0.4)
	for at: Vector3 in [Vector3(-1.39, FLOOR + 1.72, -6.27), Vector3(-1.39, FLOOR + 1.95, 6.2)]:
		U.box(car, Vector3(0.03, 0.22, 0.2), at, U.mat(B.CREAM))
		U.box(car, Vector3(0.05, 0.04, 0.14), at + Vector3(0.04, -0.02, 0), red)
		U.box(car, Vector3(0.05, 0.1, 0.03), at + Vector3(0.03, 0.02, 0), red)
		U.label(car, "İMDAT FRENİ", at + Vector3(0.03, 0.17, 0), 0.0013, Vector3(0, PI / 2, 0), Color(1.0, 0.85, 0.3))
		B._interact(train, car, at + Vector3(0.04, 0, 0), 0.2, "emergency")
	B._megaphone(train, car, half)
	for z: float in [-5.2, 5.2]:
		B._bogie(train, car, z)

	train.add_walk(car, -1.42, 1.42, -half + 0.08, -6.28)
	train.add_walk(car, -0.5, 1.42, -6.45, -5.4)                # asansörün önü
	train.add_walk(car, 0.07, 1.42, -5.7, -2.3)                 # misafir tarafı
	train.add_walk(car, -1.08, -0.27, DESK.x + 0.02, -2.35)     # görevli tarafı
	train.add_walk(car, -1.08, 1.42, -2.92, -2.35)              # masanın arkasına geçiş
	train.add_walk(car, -0.14, 1.42, -2.6, -0.7)                # merdivenin önü
	train.add_walk(car, -0.42, 1.42, -0.95, half - 0.08)        # hol
	train.add_walk(car, -1.42, 1.42, 6.2, half - 0.08)
	train.add_walk(car, -0.48, 0.48, -half, -half + 0.3)
	train.add_walk(car, -0.48, 0.48, half - 0.3, half)


## Bekleme köşesi: iki tekli koltuk, mini masa; arkada palmiye, valiz arabası, saat.
static func _lounge(car: Node3D) -> void:
	var brass := U.mat(B.BRASS, 0.35, 0.85)
	var velvet := U.mat(Color(0.08, 0.3, 0.32), 0.95)
	U.box(car, Vector3(1.0, 0.014, 3.0), Vector3(-0.93, FLOOR + 0.012, 1.3), U.mat(Color(0.45, 0.07, 0.1), 1.0))
	U.box(car, Vector3(0.88, 0.016, 2.86), Vector3(-0.93, FLOOR + 0.012, 1.3), U.mat(Color(0.75, 0.6, 0.35), 1.0))
	U.box(car, Vector3(0.84, 0.018, 2.8), Vector3(-0.93, FLOOR + 0.012, 1.3), U.mat(Color(0.45, 0.07, 0.1), 1.0))
	var back := U.node(car, Vector3(-0.95, FLOOR, 0.2))
	back.rotation.y = PI
	B._armchair(back, Vector3.ZERO, velvet)
	B._armchair(car, Vector3(-0.95, FLOOR, 2.4), velvet)
	B._side_table(car, Vector3(-0.98, FLOOR, 1.3))
	U.box(car, Vector3(0.2, 0.012, 0.15), Vector3(-0.98, FLOOR + 0.685, 1.22), U.mat(Color(0.93, 0.91, 0.84)), Vector3(0, 0.4, 0))      # gazete
	# Palmiye
	for z: float in [-0.65, 3.45]:
		U.cyl(car, 0.16, 0.34, Vector3(-1.2, FLOOR + 0.17, z), brass, Vector3.ZERO, 0.2)
		for k in 9:
			U.box(car, Vector3(0.05, 0.85, 0.012), Vector3(-1.2 + 0.1 * cos(k * 0.7), FLOOR + 0.72, z + 0.1 * sin(k * 0.7)), U.mat(Color(0.14, 0.4, 0.17), 0.85), Vector3(0.32 * sin(k * 0.7), k, -0.32 * cos(k * 0.7)))
	# Valiz arabası
	var c := U.node(car, Vector3(-1.0, FLOOR, 4.7))
	U.box(c, Vector3(0.62, 0.05, 1.1), Vector3(0, 0.2, 0), U.mat(Color(0.45, 0.07, 0.1), 1.0))
	for x: float in [-0.29, 0.29]:
		for z: float in [-0.52, 0.52]:
			U.cyl(c, 0.018, 1.45, Vector3(x, 0.9, z), brass, Vector3.ZERO, -1.0, 8)
			U.cyl(c, 0.07, 0.04, Vector3(x, 0.08, z * 0.85), U.mat(B.BLACK), Vector3(0, 0, PI / 2), -1.0, 12)
		U.cyl(c, 0.018, 1.06, Vector3(x, 1.62, 0), brass, Vector3(PI / 2, 0, 0), -1.0, 8)
	for z: float in [-0.52, 0.52]:
		U.cyl(c, 0.018, 0.6, Vector3(0, 1.62, z), brass, Vector3(0, 0, PI / 2), -1.0, 8)
	# Ayaklı saat
	var dark := U.mat(Color(0.24, 0.11, 0.05), 0.3)
	U.box(car, Vector3(0.28, 1.95, 0.42), Vector3(-1.28, FLOOR + 0.98, 5.75), dark)
	U.cyl(car, 0.15, 0.02, Vector3(-1.13, FLOOR + 1.62, 5.75), U.mat(B.CREAM), Vector3(0, 0, PI / 2), -1.0, 22)
	for a: float in [0.6, 2.4]:
		U.box(car, Vector3(0.008, 0.1, 0.012), Vector3(-1.115, FLOOR + 1.62 + 0.045 * cos(a), 5.75 + 0.045 * sin(a)), U.mat(B.BLACK), Vector3(a, 0, 0))
	U.cyl(car, 0.06, 0.015, Vector3(-1.13, FLOOR + 0.75, 5.75), brass, Vector3(0, 0, PI / 2), -1.0, 16)


## Resepsiyon: masa, zil, defter, çevirmeli telefon, numaralı dolaplar, asansör.
static func _reception(train, car: Node3D) -> void:
	var brass := U.mat(B.BRASS, 0.35, 0.85)
	var dark := U.mat(Color(0.24, 0.11, 0.05), 0.3)
	var marble := U.mat(Color(0.9, 0.88, 0.84), 0.12, 0.05)
	var long := DESK.y - DESK.x
	var mid := (DESK.x + DESK.y) / 2.0
	U.box(car, Vector3(0.28, 1.0, long), Vector3(-0.1, FLOOR + 0.5, mid), dark)
	U.box(car, Vector3(0.4, 0.05, long + 0.06), Vector3(-0.1, FLOOR + 1.025, mid), marble)
	U.box(car, Vector3(0.02, 0.05, long), Vector3(0.05, FLOOR + 0.1, mid), brass)
	for i in 4:
		U.box(car, Vector3(0.015, 0.62, 0.5), Vector3(0.047, FLOOR + 0.55, DESK.x + 0.33 + i * 0.58), U.mat(Color(0.4, 0.19, 0.09), 0.3))
	U.label(car, "RESEPSİYON", Vector3(0.062, FLOOR + 0.82, mid), 0.004, Vector3(0, PI / 2, 0), B.BRASS)
	U.cyl(car, 0.062, 0.018, Vector3(0.0, FLOOR + 1.059, mid + 0.1), dark, Vector3.ZERO, -1.0, 24)      # zil
	U.sphere(car, 0.052, Vector3(0.0, FLOOR + 1.07, mid + 0.1), brass).scale = Vector3(1, 0.72, 1)
	var knob := U.node(car, Vector3(0.0, FLOOR + 1.112, mid + 0.1))
	U.cyl(knob, 0.006, 0.02, Vector3.ZERO, brass, Vector3.ZERO, -1.0, 8)
	U.sphere(knob, 0.011, Vector3(0, 0.012, 0), brass)
	knob.set_meta("y", knob.position.y)
	train.desk_bell = knob
	B._interact(train, car, Vector3(0.0, FLOOR + 1.09, mid + 0.1), 0.13, "deskbell")
	lift_lamp(train, car, Vector3(-0.08, FLOOR + 1.05, DESK.x + 0.42), 0.0)
	U.box(car, Vector3(0.24, 0.03, 0.34), Vector3(-0.12, FLOOR + 1.065, mid - 0.45), U.mat(Color(0.93, 0.89, 0.76)))      # defter
	U.box(car, Vector3(0.005, 0.034, 0.34), Vector3(-0.12, FLOOR + 1.066, mid - 0.45), U.mat(Color(0.4, 0.1, 0.08)))
	_phone(train, car, Vector3(-0.12, FLOOR + 1.05, DESK.y - 0.3))
	# Dolaplar: 6 sütun, 2 sıra
	U.box(car, Vector3(0.04, 1.9, 2.62), Vector3(-1.42, FLOOR + 0.95, LOCKER_MID), dark)
	U.box(car, Vector3(0.34, 0.05, 2.62), Vector3(-1.26, FLOOR + 1.86, LOCKER_MID), dark)
	U.label(car, "EMANET DOLAPLARI", Vector3(-1.08, FLOOR + 1.86, LOCKER_MID), 0.0024, Vector3(0, PI / 2, 0), B.BRASS)
	for k in 7:
		U.box(car, Vector3(0.34, 1.85, 0.03), Vector3(-1.26, FLOOR + 0.93, LOCKER_MID - 1.29 + k * 0.43), dark)
	for y: float in [0.14, 0.98]:
		U.box(car, Vector3(0.34, 0.03, 2.6), Vector3(-1.26, FLOOR + y, LOCKER_MID), dark)
	U.box(car, Vector3(0.34, 0.14, 2.6), Vector3(-1.26, FLOOR + 0.07, LOCKER_MID), dark)
	var metal := U.mat(Color(0.2, 0.3, 0.27), 0.4, 0.5)
	for i in LOCKERS:
		var z := LOCKER_MID - 1.075 + (i % 6) * 0.43
		var y := FLOOR + (1.41 if i < 6 else 0.56)
		var door := U.node(car, Vector3(-1.09, y, z - 0.19))      # menteşe önde
		U.box(door, Vector3(0.025, 0.78, 0.38), Vector3(0, 0, 0.19), metal)
		U.box(door, Vector3(0.03, 0.16, 0.24), Vector3(0.002, 0.22, 0.19), U.mat(B.CREAM))
		U.cyl(door, 0.022, 0.02, Vector3(0.02, -0.06, 0.32), brass, Vector3(0, 0, PI / 2), -1.0, 12)
		U.box(door, Vector3(0.008, 0.03, 0.008), Vector3(0.032, -0.06, 0.32), U.mat(B.BLACK))
		U.label(door, str(i + 1), Vector3(0.02, 0.25, 0.19), 0.0032, Vector3(0, PI / 2, 0), Color(0.1, 0.06, 0.03)).outline_size = 0
		var ticket := U.label(door, "", Vector3(0.02, 0.175, 0.19), 0.0014, Vector3(0, PI / 2, 0), Color(0.45, 0.08, 0.05))
		ticket.outline_size = 0
		U.bake(door, [ticket])
		var entry := B._interact(train, car, Vector3(-1.1, y, z), 0.24, "locker")
		entry["index"] = i
		train.lockers.append({"door": door, "label": ticket, "at": Vector3(-1.25, y - 0.2, z), "open": false, "car": car})
	_lift(train, car, FLOOR, "", car)


static func _phone(train, car: Node3D, at: Vector3) -> void:
	var n := U.node(car, at)
	var black := U.mat(Color(0.04, 0.04, 0.05), 0.2, 0.2)
	var brass := U.mat(B.BRASS, 0.35, 0.85)
	U.box(n, Vector3(0.17, 0.05, 0.2), Vector3(0, 0.025, 0), black)
	U.box(n, Vector3(0.12, 0.06, 0.13), Vector3(0.0, 0.08, 0), black)
	U.cyl(n, 0.058, 0.02, Vector3(-0.055, 0.075, 0), brass, Vector3(0, 0, PI / 2 + 0.5), -1.0, 20)      # kadran
	for i in 9:
		var a := 0.5 + i * 0.6
		U.sphere(n, 0.009, Vector3(-0.066 - 0.018 * cos(a) , 0.08 + 0.036 * cos(a), 0.04 * sin(a)), black)
	U.box(n, Vector3(0.03, 0.05, 0.03), Vector3(0, 0.13, -0.05), brass)
	U.box(n, Vector3(0.03, 0.05, 0.03), Vector3(0, 0.13, 0.05), brass)
	var hand := U.node(n, Vector3(0, 0.17, 0))
	U.cyl(hand, 0.016, 0.2, Vector3.ZERO, black, Vector3(PI / 2, 0, 0), -1.0, 10)
	for z: float in [-0.1, 0.1]:
		U.cyl(hand, 0.034, 0.035, Vector3(0, -0.015, z), black, Vector3.ZERO, 0.026, 14)
	U.bake(hand)
	train.phone = hand
	train.phone_label = U.label(n, "", Vector3(0, 0.38, 0), 0.0035, Vector3.ZERO, Color(1.0, 0.8, 0.3))
	train.phone_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	B._interact(train, n, Vector3(0, 0.1, 0), 0.28, "phone")


## Uyarı lambası: asansör kalınca yanıp söner. turn: levhanın baktığı yön.
static func lift_lamp(train, parent: Node3D, at: Vector3, turn: float) -> void:
	var n := U.node(parent, at)
	n.rotation.y = turn
	var brass := U.mat(B.BRASS, 0.35, 0.85)
	U.box(n, Vector3(0.1, 0.075, 0.2), Vector3(0, 0.037, 0), U.mat(Color(0.24, 0.11, 0.05), 0.3))
	U.box(n, Vector3(0.104, 0.05, 0.18), Vector3(0, 0.037, 0), brass)
	U.cyl(n, 0.034, 0.014, Vector3(0, 0.082, 0), brass, Vector3.ZERO, -1.0, 18)
	for side: float in [-1.0, 1.0]:
		U.label(n, "ASANSÖR", Vector3(0.0535 * side, 0.037, 0), 0.0012, Vector3(0, PI / 2 * side, 0), Color(0.1, 0.05, 0.02)).outline_size = 0
	var lamp := U.glow(Color(0.25, 0.04, 0.03), 0.0)
	lamp.emission = Color(1.0, 0.12, 0.05)
	U.sphere(n, 0.028, Vector3(0, 0.1, 0), lamp)
	train.lift_lamps.append(lamp)


## Katın kapısı: ahşap kasa, körüklü pirinç kapı, üstünde kat göstergesi. y: katın zemini.
static func _lift(train, parent: Node3D, y: float, id: String, car: Node3D) -> void:
	var dark := U.mat(Color(0.24, 0.11, 0.05), 0.3)
	var wood := _grain(Color(0.36, 0.15, 0.075))
	var brass := U.mat(B.BRASS, 0.35, 0.85)
	var iron := U.mat(Color(0.07, 0.07, 0.08), 0.5, 0.5)
	var at := Vector3(LIFT.x, y, LIFT.y)
	var low := id == ""
	var tall := 2.45 if low else 2.03
	var open := 2.02 if low else 1.9      # kapı boşluğunun boyu
	for side: float in [-1.0, 1.0]:
		U.box(parent, Vector3(SHAFT.x * 2.0 + 0.04, tall, 0.03), at + Vector3(0.02, tall / 2.0, (SHAFT.y + 0.015) * side), wood)
		for k in 2:      # dışarıdan görünen yan duvarda tablalar
			U.box(parent, Vector3(0.7, 0.75 if k == 0 else 1.0, 0.012), at + Vector3(0, 0.5 if k == 0 else 1.45, (SHAFT.y + 0.034) * side), dark)
		U.box(parent, Vector3(0.07, tall, 0.07), at + Vector3(SHAFT.x + 0.045, tall / 2.0, (SHAFT.y - 0.005) * side), dark)
		U.box(parent, Vector3(0.012, open, 0.012), at + Vector3(SHAFT.x + 0.084, open / 2.0, (SHAFT.y - 0.03) * side), brass)
	U.box(parent, Vector3(0.02, tall, SHAFT.y * 2.0), at + Vector3(-SHAFT.x - 0.005, tall / 2.0, 0), iron)
	U.box(parent, Vector3(0.07, tall - open, SHAFT.y * 2.0), at + Vector3(SHAFT.x + 0.045, (tall + open) / 2.0, 0), dark)
	U.box(parent, Vector3(0.03, 0.02, SHAFT.y * 2.0), at + Vector3(SHAFT.x + 0.075, open, 0), brass)
	U.box(parent, Vector3(0.08, 0.012, SHAFT.y * 2.0), at + Vector3(SHAFT.x + 0.045, 0.008, 0), brass)      # eşik
	for z: float in [-0.2, 0.2]:      # kabinin rayları
		U.box(parent, Vector3(0.02, tall, 0.03), at + Vector3(-SHAFT.x + 0.015, tall / 2.0, z), U.mat(B.STEEL, 0.3, 0.8))
	var gate := _lattice(parent, at + Vector3(SHAFT.x + 0.045, 0.02, -SHAFT.y + 0.035), SHAFT.y * 2.0 - 0.07, open - 0.04)
	var needle: Node3D = null
	var words: Label3D
	if low:      # yarım daire kat göstergesi
		var dial := U.node(parent, at + Vector3(SHAFT.x + 0.085, 2.12, 0))
		U.cyl(dial, 0.17, 0.012, Vector3.ZERO, brass, Vector3(0, 0, PI / 2), -1.0, 32)
		U.cyl(dial, 0.152, 0.014, Vector3(0.002, 0, 0), U.mat(Color(0.93, 0.89, 0.76), 0.5), Vector3(0, 0, PI / 2), -1.0, 32)
		U.box(dial, Vector3(0.03, 0.18, 0.36), Vector3(0.0, -0.095, 0), dark)
		for k in 2:
			U.label(dial, ["1", "2"][k], Vector3(0.012, 0.085, 0.09 - 0.18 * k), 0.003, Vector3(0, PI / 2, 0), Color(0.1, 0.05, 0.02)).outline_size = 0
		needle = U.node(dial, Vector3(0.014, 0.0, 0))
		U.box(needle, Vector3(0.005, 0.13, 0.01), Vector3(0, 0.06, 0), U.mat(B.BLACK))
		U.label(parent, "ASANSÖR", at + Vector3(SHAFT.x + 0.103, 2.055, 0), 0.0021, Vector3(0, PI / 2, 0), B.BRASS)
		words = U.label(parent, "", at + Vector3(SHAFT.x + 0.1, 1.94, 0), 0.0021, Vector3(0, PI / 2, 0), Color(1.0, 0.75, 0.35))
	else:
		U.label(parent, "ASANSÖR", at + Vector3(SHAFT.x + 0.082, 1.965, 0), 0.0021, Vector3(0, PI / 2, 0), B.BRASS)
		words = U.label(parent, "", at + Vector3(SHAFT.x + 0.09, 1.83, 0), 0.0021, Vector3(0, PI / 2, 0), Color(1.0, 0.75, 0.35))
	# Çağırma düğmesi kasada
	U.box(parent, Vector3(0.01, 0.13, 0.05), at + Vector3(SHAFT.x + 0.085, 1.15, SHAFT.y), brass)
	U.sphere(parent, 0.013, at + Vector3(SHAFT.x + 0.091, 1.15, SHAFT.y), U.mat(B.BLACK, 0.3))
	var entry := B._interact(train, parent, at + Vector3(SHAFT.x, 1.2, 0), 0.42, "lift")
	entry["floor"] = 0 if low else 1
	entry["needs"] = "yatak"
	if not low:
		entry["deck"] = true
	train.lifts.append({"gate": gate, "label": words, "needle": needle})
	if low:
		_cab(train, car)


## Makas gibi toplanan kapı. Düğüm bir kenara dayalıdır: z ölçeği küçülünce kapı açılır.
static func _lattice(parent: Node3D, at: Vector3, wide: float, tall: float) -> Node3D:
	var n := U.node(parent, at)
	var bronze := U.mat(Color(0.42, 0.24, 0.12), 0.32, 0.75)
	var bars := 8
	var gap := wide / (bars - 1)
	for i in bars:
		U.box(n, Vector3(0.016, tall, 0.013), Vector3(0, tall / 2.0, i * gap), bronze)
	for band: float in [0.12, 0.5, 0.88]:      # üç kuşak baklava
		for i in bars - 1:
			for k in 2:
				for way: float in [-1.0, 1.0]:
					U.box(n, Vector3(0.007, 0.155, 0.008), Vector3(0.011 * way, tall * band + (k - 0.5) * 0.12, (i + 0.5) * gap), bronze, Vector3(way * 0.66, 0, 0))
	for y: float in [0.015, tall - 0.015]:
		U.box(n, Vector3(0.022, 0.03, wide), Vector3(0, y, wide / 2.0), bronze)
	var brass := U.mat(Color(0.86, 0.62, 0.2), 0.3, 0.85)
	U.box(n, Vector3(0.035, 0.12, 0.13), Vector3(0.012, tall * 0.5, wide - 0.07), brass)      # kilit kutusu
	U.box(n, Vector3(0.02, 0.02, 0.2), Vector3(0.032, tall * 0.5 - 0.03, wide - 0.12), brass)
	U.bake(n)
	return n


## Kabin: maun kaplama, altın çerçeveli ayna, tablolar, telefon, yardım düğmesi, balıksırtı parke.
static func _cab(train, car: Node3D) -> void:
	var cab := U.node(car, Vector3(LIFT.x, FLOOR, LIFT.y))
	train.lift_cab = cab
	var n := U.node(cab)      # pişecek kısım
	var maun := _grain(Color(0.36, 0.15, 0.075))
	var deep := _grain(Color(0.24, 0.085, 0.04))
	var light := _grain(Color(0.44, 0.19, 0.09))
	var gold := U.mat(Color(0.83, 0.6, 0.24), 0.28, 0.9)
	var black := U.mat(Color(0.03, 0.03, 0.035), 0.2, 0.2)
	var hx := SHAFT.x - 0.03
	var hz := SHAFT.y - 0.02
	var top := 1.98
	U.box(n, Vector3(hx * 2.0, 0.04, hz * 2.0), Vector3(0, -0.006, 0), deep)
	for i in 8:      # balıksırtı parke
		for k in 5:
			var shade := Color(0.4, 0.19, 0.08).lightened(0.05 * ((i * 3 + k * 5) % 4))
			U.box(n, Vector3(0.05, 0.006, 0.165), Vector3(-hx + 0.055 + i * 0.1, 0.015, -hz + 0.075 + k * 0.145), U.mat(shade, 0.35), Vector3(0, PI / 4 if i % 2 == 0 else -PI / 4, 0))
	for side: float in [-1.0, 1.0]:
		U.box(n, Vector3(0.06, 0.012, hz * 2.0), Vector3((hx - 0.02) * side, 0.017, 0), deep)
		U.box(n, Vector3(hx * 2.0, 0.012, 0.05), Vector3(0, 0.017, (hz - 0.02) * side), deep)
	# Duvarlar: altta kısa, üstte uzun tablalar
	U.box(n, Vector3(0.02, top, hz * 2.0), Vector3(-hx, top / 2.0, 0), maun)
	for side: float in [-1.0, 1.0]:
		U.box(n, Vector3(hx * 2.0, top, 0.02), Vector3(0, top / 2.0, hz * side), maun)
	for level: Array in [[0.12, 0.62], [0.84, 1.72]]:
		var h: float = level[1] - level[0]
		var y: float = (level[0] + level[1]) / 2.0
		for tile: Array in [[0.0, 0.32], [-0.255, 0.11], [0.255, 0.11]]:
			_panel(n, Vector3(-hx + 0.012, y, tile[0]), h, tile[1], PI / 2, deep, light)
		for side: float in [-1.0, 1.0]:
			for x: float in [-0.19, 0.19]:
				_panel(n, Vector3(x, y, (hz - 0.012) * side), h, 0.3, 0.0 if side < 0.0 else PI, deep, light)
	for rail: Array in [[0.05, 0.1, 0.03], [0.73, 0.05, 0.045], [1.83, 0.07, 0.04], [1.93, 0.08, 0.07]]:      # süpürgelik, kuşak, korniş
		U.box(n, Vector3(rail[2], rail[1], hz * 2.0), Vector3(-hx + rail[2] / 2.0, rail[0], 0), deep)
		for side: float in [-1.0, 1.0]:
			U.box(n, Vector3(hx * 2.0, rail[1], rail[2]), Vector3(0, rail[0], (hz - rail[2] / 2.0) * side), deep)
	# Tavan: kasetli, ortada göbek
	U.box(n, Vector3(hx * 2.0, 0.03, hz * 2.0), Vector3(0, top + 0.01, 0), maun)
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.17, 0.17]:
			U.box(n, Vector3(0.3, 0.012, 0.25), Vector3(x, top - 0.008, z), light)
			U.box(n, Vector3(0.25, 0.014, 0.2), Vector3(x, top - 0.012, z), deep)
	U.cyl(n, 0.1, 0.02, Vector3(0, top - 0.015, 0), light, Vector3.ZERO, -1.0, 24)
	U.cyl(n, 0.045, 0.03, Vector3(0, top - 0.035, 0), gold, Vector3.ZERO, 0.055, 18)
	# Ayna: altın çerçeve, zincir, güneş gülü
	var m := Vector3(-hx + 0.025, 1.3, 0)
	U.cyl(n, 0.135, 0.022, m, gold, Vector3(0, 0, PI / 2), -1.0, 36)
	U.cyl(n, 0.112, 0.026, m, black, Vector3(0, 0, PI / 2), -1.0, 36)
	for i in 22:
		var a := TAU * i / 22.0
		U.sphere(n, 0.009, m + Vector3(0.012, 0.124 * cos(a), 0.124 * sin(a)), gold)
	var glass := U.sphere(n, 0.095, m + Vector3(0.012, 0, 0), U.mat(Color(0.62, 0.58, 0.54), 0.04, 1.0))
	glass.scale = Vector3(0.22, 1, 1)
	for side: float in [-1.0, 1.0]:
		for i in 9:
			U.sphere(n, 0.008, m + Vector3(0.0, 0.13 + i * 0.027, (0.07 - i * 0.0078) * side), gold)
	for i in 10:
		U.box(n, Vector3(0.008, 0.075, 0.012), m + Vector3(0, 0.39, 0), gold, Vector3(PI * i / 10.0, 0, 0))
	U.sphere(n, 0.02, m + Vector3(0.004, 0.39, 0), gold)
	U.cyl(n, 0.012, 0.06, m + Vector3(0, -0.16, 0), gold, Vector3.ZERO, 0.03, 8)
	# Yan duvarlarda çerçeveli resimler
	for side: float in [-1.0, 1.0]:
		for k in 2:
			var p := Vector3(-0.2, 1.52 - 0.31 * k, (hz - 0.028) * side)
			U.box(n, Vector3(0.2, 0.26, 0.016), p, gold)
			U.box(n, Vector3(0.17, 0.23, 0.018), p - Vector3(0, 0, 0.001 * side), black)
			U.box(n, Vector3(0.115, 0.165, 0.02), p - Vector3(0, 0, 0.002 * side), U.mat(Color(0.88, 0.85, 0.77), 0.7))
			for i in 4:
				U.box(n, Vector3(0.02 + 0.016 * ((i + k) % 3), 0.03 + 0.02 * ((i * 2 + k) % 3), 0.004), p + Vector3(-0.038 + i * 0.025, -0.045 + 0.012 * (i % 2), -0.0115 * side), U.mat(Color(0.35, 0.34, 0.32), 0.8))
	# Duvar telefonu (kapıdan girince solda)
	var f := Vector3(0.2, 1.33, hz - 0.03)
	U.box(n, Vector3(0.09, 0.2, 0.045), f, black)
	U.cyl(n, 0.032, 0.012, f + Vector3(0, -0.02, -0.026), gold, Vector3(PI / 2, 0, 0), -1.0, 18)
	U.box(n, Vector3(0.03, 0.17, 0.03), f + Vector3(-0.055, 0.0, -0.03), black)
	for y: float in [-0.085, 0.085]:
		U.box(n, Vector3(0.04, 0.045, 0.045), f + Vector3(-0.055, y, -0.032), black)
	for i in 9:      # kordon
		U.sphere(n, 0.008, f + Vector3(-0.03 + 0.045 * sin(i * 0.36), -0.11 - 0.028 * sin(i * 0.39), -0.02), black)
	# Düğme levhası (sağda, kapının yanında)
	var b := Vector3(0.24, 1.22, -hz + 0.02)
	U.box(n, Vector3(0.12, 0.3, 0.01), b, gold)
	for i in 2:
		U.cyl(n, 0.02, 0.012, b + Vector3(0, 0.02 + i * 0.075, 0.008), U.mat(Color(0.93, 0.89, 0.76), 0.3), Vector3(PI / 2, 0, 0), -1.0, 18)
	U.cyl(n, 0.03, 0.01, b + Vector3(0, -0.075, 0.008), black, Vector3(PI / 2, 0, 0), -1.0, 20)
	U.cyl(n, 0.022, 0.022, b + Vector3(0, -0.075, 0.012), U.mat(Color(0.8, 0.05, 0.03), 0.3), Vector3(PI / 2, 0, 0), -1.0, 20)
	U.bake(n)
	for i in 2:
		U.label(cab, ["1", "2"][i], b + Vector3(0, 0.02 + i * 0.075, 0.0155), 0.0011, Vector3.ZERO, Color(0.1, 0.05, 0.02)).outline_size = 0
	U.label(cab, "YARDIM", b + Vector3(0, -0.125, 0.007), 0.0009, Vector3.ZERO, Color(0.5, 0.03, 0.02)).outline_size = 0
	# Lamba ve askı halatları
	var bulb := U.glow(Color(1.0, 0.86, 0.6), 1.5)
	U.sphere(cab, 0.055, Vector3(0, top - 0.105, 0), bulb).scale = Vector3(1, 1.2, 1)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.05, top - 0.24, 0)
	lamp.light_color = Color(1.0, 0.82, 0.58)
	lamp.omni_range = 2.4
	cab.add_child(lamp)
	train.add_light("v5", lamp, 0.42, bulb)


static var _woods := {}


## Cilalı maun: damarı resimden gelir.
static func _grain(color: Color) -> StandardMaterial3D:
	if _woods.has(color):
		return _woods[color]
	var m: StandardMaterial3D = U.mat(color, 0.45).duplicate()
	_woods[color] = m
	m.albedo_texture = load("res://resimler/maun.jpg")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.7, 1.7, 1.7)
	return m


static func _panel(n: Node3D, at: Vector3, tall: float, wide: float, turn: float, frame: Material, face: Material) -> void:
	var p := U.node(n, at)
	p.rotation.y = turn
	U.box(p, Vector3(wide, tall, 0.008), Vector3.ZERO, frame)
	U.box(p, Vector3(wide - 0.035, tall - 0.035, 0.014), Vector3.ZERO, face)


# ---------------------------------------------------------------- otel vagonunun ikinci katı

static func build_rooms(train, car: Node3D) -> void:
	var half := HOTEL / 2.0 - 0.15
	var outer := U.mat(Color(0.07, 0.17, 0.2), 0.25, 0.3)
	var inner := U.mat(PANEL, 0.35)
	var brass := U.mat(B.BRASS, 0.35, 0.85)
	var hole := Rect2(-1.42, -2.22, 1.23, 1.24)
	var deck := _shell(train, "yatak", car, half, hole, outer, inner, "KARAYEL OTEL", Rect2(LIFT - SHAFT, SHAFT * 2.0))
	U.box(deck, Vector3(0.8, 0.012, half * 2.0 - 0.2), Vector3(CORRIDOR, DECK, 0), U.mat(Color(0.4, 0.05, 0.09), 1.0))
	for z: float in [-3.7, 4.6]:
		B._lamp(train, deck, Vector3(CORRIDOR, DECK + 1.66, z), 0.75, 5.6, "v5")
	for i in ROOMS:
		_room(train, U.node(deck), car, i, ROOM_Z[i])      # ayrı düğüm: her odayı yalnız kendi lambaları aydınlatır
	_bath(train, U.node(deck), car)
	_lift(train, deck, DECK, "yatak", car)
	B._closet(train, deck, inner, -7.3, -6.5, DECK, "yatak")
	U.label(deck, "ODALAR", Vector3(WALL + 0.03, DECK + 1.8, -0.55), 0.003, Vector3(0, PI / 2, 0), B.BRASS)
	for k in 6:      # koridorda aplikler
		var z := -4.6 + k * 2.0
		if absf(z + 1.6) > 0.8:
			U.sphere(deck, 0.05, Vector3(WALL + 0.07, DECK + 1.45, z), U.glow(Color(1.0, 0.8, 0.45), 1.4))
			U.cyl(deck, 0.015, 0.12, Vector3(WALL + 0.05, DECK + 1.36, z), brass)
	_walk_up(train, car, -0.5, 1.42, -half + 0.1, ROOM_Z[0] - 0.03)
	_walk_up(train, car, WALL + 0.03, 1.42, -half + 0.1, half - 0.1)
	_walk_up(train, car, -0.12, 1.42, ROOM_Z[0] + ROOM_LONG + 0.03, ROOM_Z[1] - 0.03)


## Koridora açılan kapı. Yazı pirinç levhada durur.
static func _inner_door(train, deck: Node3D, car: Node3D, z: float, words: String, group: String) -> Dictionary:
	var dark := U.mat(Color(0.3, 0.15, 0.07), 0.35)
	var brass := U.mat(B.BRASS, 0.35, 0.85)
	var door := U.node(deck, Vector3(WALL + 0.045, DECK, z))
	U.box(door, Vector3(0.035, 1.9, 0.7), Vector3(0, 0.95, 0), dark)
	for y: float in [0.5, 1.3]:
		U.box(door, Vector3(0.045, 0.6, 0.48), Vector3(0, y, 0), U.mat(Color(0.42, 0.23, 0.12), 0.35))
		for dy: float in [-0.31, 0.31]:
			U.box(door, Vector3(0.05, 0.012, 0.5), Vector3(0, y + dy, 0), brass)
	U.sphere(door, 0.03, Vector3(0.035, 0.98, -0.27), brass)
	U.box(door, Vector3(0.05, 0.13, 0.28), Vector3(0.002, 1.72, 0), brass)
	U.label(door, words, Vector3(0.031, 1.72, 0), 0.0032 if words.length() < 5 else 0.0022, Vector3(0, PI / 2, 0), Color(0.12, 0.06, 0.02)).outline_size = 0
	var middle: float = train._car_center(car)
	var entry := {"node": door, "closed": door.position, "slide": Vector3(0, 0, 0.68), "amount": 0.0, "open": false, "group": group, "auto": true,
			"s": middle + z, "rect": Rect2(WALL - 0.12, middle + z - 0.33, 0.2, 0.66), "wc": true, "up": true}
	train.doors.append(entry)
	train.interactables.append({"node": U.node(deck, Vector3(WALL + 0.06, DECK + 1.1, z)), "radius": 0.34, "kind": "door", "door": entry, "deck": true, "needs": "yatak"})
	_walk_up(train, car, 0.1, 0.9, z - 0.33, z + 0.33)
	return entry


## Kapı boşluklu koridor duvarı ve ön, arka bölmeler.
static func _box_room(deck: Node3D, z0: float, z1: float, door_z: float, paint: Material, low: Material, trim: Material) -> void:
	for z: float in [z0, z1]:
		U.box(deck, Vector3(2.0, 2.0, 0.05), Vector3(-0.45, DECK + 1.0, z), paint)
	for part: Vector2 in [Vector2(z0, door_z - 0.33), Vector2(door_z + 0.33, z1)]:
		var mid := (part.x + part.y) / 2.0
		U.box(deck, Vector3(0.05, 2.0, part.y - part.x), Vector3(WALL, DECK + 1.0, mid), paint)
		U.box(deck, Vector3(0.065, 0.75, part.y - part.x), Vector3(WALL, DECK + 0.375, mid), low)
		U.box(deck, Vector3(0.075, 0.025, part.y - part.x), Vector3(WALL, DECK + 0.76, mid), trim)
	U.box(deck, Vector3(0.05, 0.1, 0.66), Vector3(WALL, DECK + 1.95, door_z), paint)
	for z: float in [z0 + 0.03, z1 - 0.03]:      # içeride alçak ahşap kaplama
		U.box(deck, Vector3(1.96, 0.75, 0.012), Vector3(-0.45, DECK + 0.375, z), low)
		U.box(deck, Vector3(1.96, 0.025, 0.02), Vector3(-0.45, DECK + 0.76, z), trim)


## Bir oda: geniş yatak, elbise dolabı, çalışma masası, radyo, perdeli pencere.
static func _room(train, deck: Node3D, car: Node3D, i: int, z0: float) -> void:
	var z1 := z0 + ROOM_LONG
	var hue: Color = [Color(0.2, 0.36, 0.3), Color(0.45, 0.16, 0.2), Color(0.2, 0.28, 0.46)][i]
	var paint := U.mat(hue.lerp(Color(0.95, 0.88, 0.72), 0.55), 0.8)
	var dark := U.mat(Color(0.3, 0.15, 0.07), 0.35)
	var brass := U.mat(B.BRASS, 0.35, 0.85)
	var cloth := U.mat(hue, 1.0)
	var door_z := z0 + 0.5
	_box_room(deck, z0, z1, door_z, paint, dark, brass)
	for k in 7:      # duvar kâğıdının çizgileri
		for z: float in [z0 + 0.028, z1 - 0.028]:
			U.box(deck, Vector3(0.05, 1.2, 0.006), Vector3(-1.3 + k * 0.29, DECK + 1.38, z), U.mat(hue.lerp(Color(0.95, 0.88, 0.72), 0.3), 0.8))
	U.box(deck, Vector3(1.55, 0.014, 1.0), Vector3(-0.4, DECK + 0.006, z0 + 0.66), cloth)      # halı
	U.box(deck, Vector3(1.42, 0.016, 0.87), Vector3(-0.4, DECK + 0.006, z0 + 0.66), U.mat(Color(0.8, 0.66, 0.4), 1.0))
	U.box(deck, Vector3(1.34, 0.018, 0.79), Vector3(-0.4, DECK + 0.006, z0 + 0.66), cloth)
	var entry := _inner_door(train, deck, car, door_z, "A10%d" % (i + 1), "oda_%d" % i)
	_walk_up(train, car, -0.98, WALL - 0.03, z0 + 0.06, z0 + 1.16)
	_walk_up(train, car, -0.26, WALL - 0.03, z0 + 0.06, z0 + 1.38)

	# Pencere: iki yana toplanmış perdeler, saçaklı pelmet
	var mid := z0 + 1.75
	U.cyl(deck, 0.014, 2.5, Vector3(-1.37, DECK + 1.68, mid), brass, Vector3(PI / 2, 0, 0), -1.0, 8)
	U.box(deck, Vector3(0.1, 0.16, 2.5), Vector3(-1.38, DECK + 1.7, mid), cloth)
	U.box(deck, Vector3(0.11, 0.02, 2.5), Vector3(-1.38, DECK + 1.62, mid), brass)
	for side: float in [-1.0, 1.0]:
		for k in 5:
			var z := mid + side * (1.2 - k * 0.075)
			U.cyl(deck, 0.045, 0.66, Vector3(-1.37, DECK + 1.3, z), cloth, Vector3(0.05 * k * side, 0, 0), 0.05, 8)
			U.cyl(deck, 0.05, 0.4, Vector3(-1.37, DECK + 0.8, z + side * 0.02 * k), cloth, Vector3(-0.05 * k * side, 0, 0), 0.035, 8)
		U.box(deck, Vector3(0.13, 0.04, 0.34), Vector3(-1.36, DECK + 0.99, mid + side * 1.07), brass)      # bağı

	# Yatak: geniş, kapitone başlıklı
	var n := U.node(deck, Vector3(-0.86, DECK, z0 + 2.18))
	n.scale = Vector3(1.32, 1.0, 1.02)
	var looks := _bed(n, dark, brass)
	train.bed_nodes.append(looks)
	U.box(deck, Vector3(1.05, 0.6, 0.05), Vector3(-0.86, DECK + 1.12, z1 - 0.07), cloth)
	for k in 8:
		U.sphere(deck, 0.018, Vector3(-1.28 + (k % 4) * 0.28, DECK + 1.0 + 0.24 * (k / 4), z1 - 0.1), brass)
	_touch(train, deck, Vector3(-0.8, DECK + 0.55, z0 + 1.85), 0.6, "bed", "yatak")["index"] = i

	# Aynalı elbise dolabı, tablo
	U.box(deck, Vector3(0.4, 1.8, 0.8), Vector3(-1.23, DECK + 0.9, z0 + 0.48), dark)
	U.box(deck, Vector3(0.44, 0.05, 0.86), Vector3(-1.23, DECK + 1.82, z0 + 0.48), brass)
	U.box(deck, Vector3(0.012, 1.3, 0.34), Vector3(-1.025, DECK + 1.0, z0 + 0.28), U.mat(Color(0.68, 0.76, 0.82), 0.04, 0.9))
	U.box(deck, Vector3(0.012, 1.3, 0.34), Vector3(-1.025, DECK + 1.0, z0 + 0.68), U.mat(Color(0.42, 0.23, 0.12), 0.35))
	U.sphere(deck, 0.02, Vector3(-1.01, DECK + 0.95, z0 + 0.53), brass)
	U.box(deck, Vector3(0.5, 0.38, 0.02), Vector3(0.12, DECK + 1.42, z1 - 0.045), brass)
	U.box(deck, Vector3(0.43, 0.31, 0.022), Vector3(0.12, DECK + 1.42, z1 - 0.047), U.mat([Color(0.35, 0.5, 0.55), Color(0.6, 0.45, 0.25), Color(0.3, 0.42, 0.28)][i], 0.6))
	U.box(deck, Vector3(0.43, 0.12, 0.024), Vector3(0.12, DECK + 1.325, z1 - 0.048), U.mat(Color(0.25, 0.3, 0.2), 0.7))

	# Çalışma masası, lamba, radyo, kapitone sandalye
	U.box(deck, Vector3(0.68, 0.045, 0.44), Vector3(0.17, DECK + 0.74, z0 + 1.62), dark)
	U.box(deck, Vector3(0.6, 0.012, 0.32), Vector3(0.17, DECK + 0.765, z0 + 1.63), U.mat(hue.darkened(0.2), 0.7))
	for x: float in [-0.13, 0.47]:
		U.box(deck, Vector3(0.05, 0.72, 0.38), Vector3(x, DECK + 0.36, z0 + 1.62), dark)
	U.box(deck, Vector3(0.44, 0.06, 0.42), Vector3(0.15, DECK + 0.44, z0 + 2.42), dark)
	U.box(deck, Vector3(0.44, 0.1, 0.4), Vector3(0.15, DECK + 0.48, z0 + 2.42), cloth)
	U.box(deck, Vector3(0.44, 0.62, 0.06), Vector3(0.15, DECK + 0.86, z0 + 2.65), cloth)
	U.box(deck, Vector3(0.48, 0.05, 0.08), Vector3(0.15, DECK + 1.18, z0 + 2.65), dark)
	for x: float in [-0.04, 0.34]:
		for dz: float in [-0.18, 0.18]:
			U.box(deck, Vector3(0.04, 0.42, 0.04), Vector3(x, DECK + 0.21, z0 + 2.42 + dz), dark)
	var shade := U.glow(Color(1.0, 0.78, 0.42), 1.5)
	U.cyl(deck, 0.045, 0.02, Vector3(-0.09, DECK + 0.775, z0 + 1.52), brass)
	U.cyl(deck, 0.01, 0.2, Vector3(-0.09, DECK + 0.87, z0 + 1.52), brass)
	U.cyl(deck, 0.07, 0.09, Vector3(-0.09, DECK + 1.0, z0 + 1.52), shade, Vector3.ZERO, 0.04, 16)
	var radio := U.node(deck, Vector3(0.36, DECK + 0.765, z0 + 1.54))
	U.box(radio, Vector3(0.24, 0.2, 0.15), Vector3(0, 0.1, 0), U.mat(Color(0.42, 0.22, 0.1), 0.35))
	for dz: float in [-1.0, 1.0]:
		U.cyl(radio, 0.055, 0.012, Vector3(-0.05, 0.12, 0.078 * dz), U.mat(Color(0.75, 0.62, 0.35), 0.8), Vector3(PI / 2, 0, 0), -1.0, 16)
		for y: float in [0.06, 0.13]:
			U.cyl(radio, 0.016, 0.02, Vector3(0.07, y, 0.082 * dz), brass, Vector3(PI / 2, 0, 0), -1.0, 10)
	U.cyl(radio, 0.005, 0.24, Vector3(0.1, 0.3, 0), brass)
	U.bake(radio)
	var smoke := U.label(deck, "", Vector3(0.36, DECK + 1.2, z0 + 1.57), 0.003, Vector3.ZERO, Color(1.0, 0.6, 0.3))
	smoke.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_touch(train, deck, Vector3(0.34, DECK + 0.89, z0 + 1.5), 0.27, "oda_radyo", "yatak")["index"] = i
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.4, DECK + 1.6, z0 + 1.5)
	lamp.light_color = Color(1.0, 0.84, 0.6)
	lamp.light_energy = 0.5
	lamp.omni_range = 2.5
	lamp.light_cull_mask = 1
	deck.add_child(lamp)
	train.add_light("v5", lamp, 0.5, shade)
	train.rooms.append({"door": entry, "radio": smoke, "z": z0})
	var f := DECK
	train.seats.append({"car": car, "car_no": 5, "row": 1 + i, "room": i, "pos": Vector3(0.15, f, z0 + 2.42), "person": null,
			"table": Vector3(0.1, f + 0.775, z0 + 1.66), "fixed": true, "needs": "yatak", "stair": train.stairs.size() - 1,
			"way": [Vector3(-0.2, f, z0 + 2.2), Vector3(-0.2, f, z0 + 1.1), Vector3(0.0, f, door_z), Vector3(CORRIDOR, f, door_z)]})


## Koridorun sonundaki ortak banyo: mermer, altın, buzlu cam; klozet, lavabo ve camlı duş.
static func _bath(train, deck: Node3D, car: Node3D) -> void:
	var z0 := BATH.x
	var z1 := BATH.y
	var marble := U.mat(Color(0.93, 0.91, 0.87), 0.08)
	var black := U.mat(Color(0.07, 0.08, 0.1), 0.08)
	var green := U.mat(Color(0.1, 0.32, 0.27), 0.2)
	var gold := U.mat(B.BRASS, 0.3, 0.9)
	var white := U.mat(Color(0.96, 0.96, 0.95), 0.08)
	var door_z := z0 + 0.45
	_box_room(deck, z0, z1, door_z, marble, green, gold)
	U.box(deck, Vector3(0.012, 0.75, z1 - z0), Vector3(-1.43, DECK + 0.375, (z0 + z1) / 2.0), green)
	for x in 7:
		for k in 6:
			U.box(deck, Vector3(0.285, 0.012, 0.305), Vector3(-1.3 + x * 0.285, DECK + 0.008, z0 + 0.15 + k * 0.305), marble if (x + k) % 2 else black)
	B.frosted(deck, -1.0, (z0 + z1) / 2.0, z1 - z0, DECK + 1.15, 0.82)
	var entry := _inner_door(train, deck, car, door_z, "BANYO  WC", "banyo")
	var sign := U.label(deck, "BOŞ", Vector3(WALL + 0.035, DECK + 1.98, door_z), 0.003, Vector3(0, PI / 2, 0), Color(0.55, 1.0, 0.6))
	_walk_up(train, car, -1.0, WALL - 0.03, z0 + 0.06, z0 + 1.02)
	# Klozet (arka solda) ve sifon
	var at := Vector3(-0.98, DECK, z1 - 0.34)
	U.cyl(deck, 0.13, 0.36, at + Vector3(0, 0.18, 0), white, Vector3.ZERO, 0.17)
	U.sphere(deck, 0.24, at + Vector3(0, 0.36, -0.04), white).scale = Vector3(0.85, 0.42, 1.0)
	U.cyl(deck, 0.22, 0.035, at + Vector3(0, 0.45, -0.04), U.mat(Color(0.3, 0.15, 0.07), 0.3))
	U.cyl(deck, 0.13, 0.04, at + Vector3(0, 0.452, -0.04), U.mat(Color(0.55, 0.75, 0.85), 0.1))
	U.box(deck, Vector3(0.5, 0.24, 0.18), at + Vector3(0, 1.7, 0.2), white)
	U.box(deck, Vector3(0.52, 0.02, 0.2), at + Vector3(0, 1.83, 0.2), gold)
	U.cyl(deck, 0.018, 1.2, at + Vector3(0, 1.0, 0.27), gold)
	U.cyl(deck, 0.006, 0.6, at + Vector3(-0.2, 1.38, 0.13), gold, Vector3.ZERO, -1.0, 6)
	U.sphere(deck, 0.025, at + Vector3(-0.2, 1.06, 0.13), white)
	var paper := U.node(deck, Vector3(-1.38, DECK + 0.78, z1 - 0.7))
	U.cyl(paper, 0.06, 0.11, Vector3.ZERO, white, Vector3(PI / 2, 0, 0))
	U.box(paper, Vector3(0.004, 0.14, 0.1), Vector3(0.058, -0.07, 0), white)
	U.bake(paper)
	U.cyl(deck, 0.012, 0.18, Vector3(-1.38, DECK + 0.78, z1 - 0.7), gold, Vector3(PI / 2, 0, 0), -1.0, 8)
	# Mermer tezgâhlı lavabo, altın çerçeveli ayna
	U.box(deck, Vector3(0.36, 0.72, 0.62), Vector3(-1.24, DECK + 0.36, z0 + 0.42), green)
	U.box(deck, Vector3(0.42, 0.05, 0.7), Vector3(-1.23, DECK + 0.755, z0 + 0.42), marble)
	U.cyl(deck, 0.15, 0.03, Vector3(-1.2, DECK + 0.785, z0 + 0.42), white, Vector3.ZERO, 0.17, 20)
	U.cyl(deck, 0.12, 0.034, Vector3(-1.2, DECK + 0.787, z0 + 0.42), U.mat(Color(0.7, 0.8, 0.84), 0.1), Vector3.ZERO, -1.0, 20)
	U.cyl(deck, 0.014, 0.18, Vector3(-1.38, DECK + 0.87, z0 + 0.42), gold)
	U.cyl(deck, 0.012, 0.13, Vector3(-1.32, DECK + 0.96, z0 + 0.42), gold, Vector3(0, 0, PI / 2))
	for dz: float in [-0.09, 0.09]:
		U.sphere(deck, 0.022, Vector3(-1.38, DECK + 0.82, z0 + 0.42 + dz), gold)
	U.cyl(deck, 0.27, 0.012, Vector3(-1.415, DECK + 1.36, z0 + 0.42), gold, Vector3(0, 0, PI / 2), -1.0, 28)
	U.cyl(deck, 0.235, 0.016, Vector3(-1.412, DECK + 1.36, z0 + 0.42), U.mat(Color(0.68, 0.76, 0.82), 0.04, 0.9), Vector3(0, 0, PI / 2), -1.0, 28)
	# Duş: altın profilli cam kabin, büyük başlık
	var s := Vector3(0.12, DECK, z1 - 0.42)
	U.box(deck, Vector3(0.8, 0.06, 0.78), s + Vector3(0, 0.03, 0), white)
	U.cyl(deck, 0.04, 0.01, s + Vector3(0, 0.065, 0), gold)
	for x: float in [-0.4, 0.4]:
		U.box(deck, Vector3(0.025, 1.8, 0.025), s + Vector3(x, 0.93, -0.39), gold)
	U.box(deck, Vector3(0.82, 0.025, 0.025), s + Vector3(0, 1.83, -0.39), gold)
	U.box(deck, Vector3(0.025, 0.025, 0.78), s + Vector3(-0.4, 1.83, 0), gold)
	B._glass(deck, Vector3(0.012, 1.75, 0.76), s + Vector3(-0.4, 0.94, 0), U.dry_glass())
	B._glass(deck, Vector3(0.4, 1.75, 0.012), s + Vector3(-0.2, 0.94, -0.39), U.dry_glass())
	U.cyl(deck, 0.012, 1.0, s + Vector3(0, 1.3, 0.37), gold)
	U.cyl(deck, 0.012, 0.3, s + Vector3(0, 1.8, 0.23), gold, Vector3(PI / 2, 0, 0))
	U.cyl(deck, 0.12, 0.03, s + Vector3(0, 1.77, 0.08), gold, Vector3.ZERO, 0.05, 20)
	for x: float in [-0.09, 0.09]:
		U.sphere(deck, 0.028, s + Vector3(x, 1.05, 0.35), gold)
	for k in 2:      # havlular
		U.box(deck, Vector3(0.03, 0.42, 0.2), Vector3(WALL - 0.05, DECK + 1.1, z0 + 0.95 + k * 0.02), white)
	U.cyl(deck, 0.01, 0.26, Vector3(WALL - 0.06, DECK + 1.32, z0 + 0.96), gold, Vector3(PI / 2, 0, 0), -1.0, 8)
	# Kir, kâğıt, akıtan lavabo
	var stains := U.node(deck)
	for k in 9:
		U.cyl(stains, 0.03 + 0.012 * (k % 4), 0.006, Vector3(-0.95 + 0.11 * k, DECK + 0.019, z0 + 0.85 + 0.2 * sin(k * 2.7)), U.mat(Color(0.36, 0.28, 0.1), 0.6), Vector3.ZERO, -1.0, 10)
	for k in 6:
		U.sphere(stains, 0.022, at + Vector3(0.15 * cos(k * 1.3), 0.42 - 0.03 * (k % 3), -0.04 + 0.2 * sin(k * 1.3)), U.mat(Color(0.4, 0.3, 0.1), 0.7))
	for k in 4:
		U.sphere(stains, 0.035, Vector3(-0.7 + 0.2 * k, DECK + 0.03, z0 + 0.7 + 0.08 * (k % 2)), white).scale = Vector3(1, 0.6, 1.2)
	U.bake(stains)
	stains.visible = false
	var drops := U.node(deck, Vector3(-1.2, DECK + 0.8, z0 + 0.42))
	for k in 6:
		U.sphere(drops, 0.013, Vector3(0.22 + 0.02 * sin(k * 2.0), 0.0 - 0.12 * k, 0.05 * cos(k * 3.0)), U.mat(Color(0.5, 0.75, 1.0), 0.05))
	U.cyl(drops, 0.34, 0.006, Vector3(0.45, -0.776, 0.1), U.mat(Color(0.45, 0.65, 0.8), 0.05, 0.3), Vector3.ZERO, -1.0, 20)
	U.bake(drops)
	drops.visible = false
	train.bath_drops = drops
	_touch(train, deck, Vector3(-1.15, DECK + 0.85, z0 + 0.42), 0.36, "oda_musluk", "yatak")
	var bowl := _touch(train, deck, at + Vector3(0.02, 0.55, -0.15), 0.42, "wc", "yatak")
	bowl["index"] = train.wcs.size()
	bowl["door"] = entry
	train.wcs.append({"car": car, "door": entry, "label": sign, "stains": stains, "paper": paper, "inside": Vector3(-0.4, DECK, z0 + 0.65), "fuse": "v5", "up": true})
	B._chandelier(deck, Vector3(-0.45, DECK + 1.98, z0 + 0.6))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.4, DECK + 1.6, z0 + 0.7)
	lamp.light_color = Color(1.0, 0.92, 0.78)
	lamp.light_energy = 0.9
	lamp.omni_range = 2.6
	lamp.light_cull_mask = 1
	deck.add_child(lamp)
	train.add_light("v5", lamp, 0.9, U.glow(Color.WHITE, 1.0))


## Karyola ve dört hâli: hazir, dolu, kirli, bos.
static func _bed(n: Node3D, wood: Material, brass: Material) -> Dictionary:
	U.box(n, Vector3(0.84, 0.2, 1.78), Vector3(0, 0.22, 0), wood)
	for z: float in [-0.88, 0.88]:
		U.box(n, Vector3(0.84, 0.6 if z < 0.0 else 0.95, 0.05), Vector3(0, 0.3 if z < 0.0 else 0.47, z), wood)
		for x: float in [-0.4, 0.4]:
			U.sphere(n, 0.04, Vector3(x, 0.64 if z < 0.0 else 0.98, z), brass)
	var white := U.mat(Color(0.93, 0.92, 0.88), 1.0)
	var warm := U.mat(Color(0.45, 0.07, 0.12), 1.0)
	var stained := U.mat(Color(0.7, 0.66, 0.55), 1.0)
	var ticking := U.mat(Color(0.72, 0.68, 0.58), 1.0)
	var looks := {}
	for id: String in ["hazir", "dolu", "kirli", "bos"]:
		looks[id] = U.node(n)
		U.box(looks[id], Vector3(0.78, 0.16, 1.68), Vector3(0, 0.4, 0), ticking if id == "bos" else (stained if id == "kirli" else white))
	for k in 6:      # çizgili döşek
		U.box(looks["bos"], Vector3(0.03, 0.005, 1.68), Vector3(-0.33 + k * 0.132, 0.482, 0), U.mat(Color(0.25, 0.32, 0.45), 1.0))
	U.box(looks["bos"], Vector3(0.5, 0.1, 0.3), Vector3(0, 0.53, 0.65), ticking)
	for id: String in ["hazir", "dolu"]:
		U.sphere(looks[id], 0.2, Vector3(0, 0.52, 0.66), white).scale = Vector3(1.45, 0.42, 0.8)
		U.box(looks[id], Vector3(0.82, 0.06, 1.12), Vector3(0, 0.5, -0.27), warm)
		U.box(looks[id], Vector3(0.83, 0.065, 0.18), Vector3(0, 0.505, 0.3), white)
	U.sphere(looks["kirli"], 0.2, Vector3(0.12, 0.52, 0.6), stained).scale = Vector3(1.3, 0.42, 0.9)
	for k in 7:      # buruşuk çarşaf ve battaniye
		U.box(looks["kirli"], Vector3(0.5, 0.05, 0.16), Vector3(0.1 * sin(k * 2.1), 0.5, -0.68 + k * 0.15), stained if k % 2 else warm, Vector3(0.2 * sin(k * 1.7), 0.5 * cos(k * 2.3), 0.15 * sin(k)))
	for id: String in looks:
		U.bake(looks[id])
		looks[id].visible = id == "hazir"
	return looks
