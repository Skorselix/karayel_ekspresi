extends RefCounted
## Lokomotif, kömür vagonu, yolcu vagonları ve depo vagonunun 3D modellerini kurar.
## Araç içi eksenler: x = yan (+ sağ, peron tarafı), y = yukarı (0 = ray üstü), z = arkaya doğru.

const U = preload("res://scripts/util.gd")
const Goods = preload("res://scripts/goods.gd")

const FLOOR := 1.2          # zemin yüksekliği
const LOCO_LENGTH := 9.0
const TENDER_LENGTH := 5.5
const WAGON_LENGTH := 13.0
const KITCHEN_LENGTH := 12.0
const STORAGE_LENGTH := 10.0
const LUGGAGE_LENGTH := 10.0
const BAR_LENGTH := 11.0
const FLAT_LENGTH := 10.0
const ROWS := 6             # yolcu vagonunda koltuk sırası; arkası tuvalet, hizmet dolabı ve merdiven yeri
const DOOR_Z := 5.9         # yan biniş kapılarının vagon ortasına uzaklığı
const DOOR_WIDTH := 0.92
const DECK := FLOOR + 2.74          # yataklı katın zemini
const LADDER_Z := 4.75              # merdivenin VIP vagonunun ortasına uzaklığı
const BEDS := [Vector2(1.0, -4.3), Vector2(-1.0, -4.3), Vector2(1.0, -1.95), Vector2(-1.0, -1.95), Vector2(1.0, 0.4), Vector2(-1.0, 0.4)]      # (x, z)
const FIRE_AT := Vector3(-0.5, FLOOR + 1.27, 1.76)      # ocak kapağının üstündeki kömür saati

const BLACK := Color(0.07, 0.07, 0.08)
const IRON := Color(0.17, 0.17, 0.19)
const STEEL := Color(0.55, 0.56, 0.6)
const RED := Color(0.6, 0.09, 0.07)
const GREEN := Color(0.08, 0.3, 0.2)
const BRASS := Color(0.85, 0.65, 0.22)
const WOOD := Color(0.45, 0.28, 0.14)
const CREAM := Color(0.93, 0.86, 0.68)


# ---------------------------------------------------------------- ortak parçalar

static func _wheel(train, car: Node3D, x: float, z: float, r: float) -> void:
	var w := U.node(car, Vector3(x, r, z))
	var torus := TorusMesh.new()
	torus.inner_radius = r - 0.09
	torus.outer_radius = r
	torus.rings = 20
	torus.ring_segments = 6
	U.mesh(w, torus, Vector3.ZERO, U.mat(IRON, 0.4, 0.7), Vector3(0, 0, PI / 2))
	for i in 4:
		U.box(w, Vector3(0.05, r * 1.85, 0.06), Vector3.ZERO, U.mat(RED), Vector3(PI * i / 4.0, 0, 0))
	U.cyl(w, r * 0.22, 0.16, Vector3.ZERO, U.mat(BRASS, 0.35, 0.8), Vector3(0, 0, PI / 2))
	U.bake(w, [], false)
	train.wheels.append({"node": w, "radius": r})


static func _bogie(train, car: Node3D, z: float) -> void:
	for dz: float in [-0.6, 0.6]:
		for x: float in [-0.75, 0.75]:
			_wheel(train, car, x, z + dz, 0.42)
		U.cyl(car, 0.07, 1.6, Vector3(0, 0.42, z + dz), U.mat(IRON), Vector3(0, 0, PI / 2))
	for x: float in [-0.92, 0.92]:
		U.box(car, Vector3(0.1, 0.22, 1.7), Vector3(x, 0.55, z), U.mat(BLACK))


static func _interact(train, parent: Node3D, pos: Vector3, radius: float, kind: String) -> Dictionary:
	var anchor := U.node(parent, pos)
	var entry := {"node": anchor, "radius": radius, "kind": kind}
	train.interactables.append(entry)
	return entry


static func _lever(train, car: Node3D, pos: Vector3, height: float, knob: Color, text: String, kind: String) -> Node3D:
	U.box(car, Vector3(0.18, 0.14, 0.26), pos + Vector3(0, -0.04, 0), U.mat(IRON))
	var pivot := U.node(car, pos)
	U.box(pivot, Vector3(0.05, height, 0.05), Vector3(0, height / 2.0, 0), U.mat(STEEL, 0.3, 0.8))
	U.sphere(pivot, 0.075, Vector3(0, height, 0), U.mat(knob, 0.4))
	_interact(train, pivot, Vector3(0, height * 0.82, 0), 0.24, kind)
	U.label(car, text, pos + Vector3(0, -0.2, 0.14), 0.0022)
	return pivot


## Yön kolu: zemine oturan dişli kızak ve uzun kol.
static func _floor_lever(train, car: Node3D, pos: Vector3) -> Node3D:
	var iron := U.mat(IRON, 0.5, 0.5)
	var brass := U.mat(BRASS, 0.35, 0.85)
	U.box(car, Vector3(0.2, 0.05, 0.62), pos + Vector3(0, 0.025, 0), iron)
	for x: float in [-0.055, 0.055]:      # yay biçimli kızak
		for i in 9:
			var a := lerpf(-0.42, 0.42, i / 8.0)
			U.box(car, Vector3(0.025, 0.05, 0.075), pos + Vector3(x, 0.05 + cos(a) * 0.52, sin(a) * 0.52), brass, Vector3(a, 0, 0))
		for z: float in [-0.21, 0.21]:
			U.box(car, Vector3(0.025, 0.5, 0.03), pos + Vector3(x, 0.29, z), iron)
	var pivot := U.node(car, pos + Vector3(0, 0.07, 0))
	U.box(pivot, Vector3(0.045, 0.98, 0.045), Vector3(0, 0.49, 0), U.mat(STEEL, 0.3, 0.8))
	U.box(pivot, Vector3(0.02, 0.3, 0.02), Vector3(0, 0.78, 0.05), U.mat(STEEL, 0.3, 0.8))
	U.cyl(pivot, 0.035, 0.16, Vector3(0, 1.0, 0), U.mat(Color(0.15, 0.65, 0.25), 0.4))
	_interact(train, pivot, Vector3(0, 0.88, 0), 0.26, "reverser")
	U.label(car, "YÖN", pos + Vector3(0, 0.36, 0.24), 0.003)
	U.label(car, "İLERİ", pos + Vector3(0.0, 0.63, -0.2), 0.0014, Vector3(-0.6, 0, 0))
	U.label(car, "GERİ", pos + Vector3(0.0, 0.55, 0.29), 0.0014, Vector3(-0.6, 0, 0))
	return pivot


static func _glass(parent: Node3D, size: Vector3, pos: Vector3, material: Material = null) -> void:
	var pane := U.box(parent, size, pos, material if material != null else U.glass())
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Yolcu vagonunun tek camı: kurşun ya da bomba kırar, tahtayla kapatılır.
static func _pane(train, car: Node3D, number: int, side: float, at: Vector3) -> void:
	var holder := U.node(car, at)
	_glass(holder, Vector3(0.015, 1.0, 1.36), Vector3.ZERO)
	var anchor := U.node(car, at - Vector3(0.06 * side, 0.05, 0))
	train.interactables.append({"node": anchor, "radius": 0.42, "kind": "window", "index": train.panes.size()})
	train.panes.append({"car": car, "car_no": number, "side": side, "at": at, "glass": holder, "state": 0, "extra": null})


## Kırık camın kenarda kalan sivri parçaları.
static func shards(car: Node3D, at: Vector3, seed_no: int) -> Node3D:
	var n := U.node(car, at)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	var ice := U.mat(Color(0.33, 0.42, 0.48), 0.1, 0.3)
	for low in 2:
		var z := -0.56
		while z < 0.55:
			var wide := rng.randf_range(0.05, 0.13)
			var tall := rng.randf_range(0.04, 0.17) * (1.7 if rng.randf() < 0.2 else 1.0)
			var y := -0.5 + tall / 2.0 if low == 0 else 0.5 - tall / 2.0
			U.cyl(n, wide * 0.6, tall, Vector3(0, y, z + wide / 2.0), ice, Vector3((0.0 if low == 0 else PI) + rng.randf_range(-0.3, 0.3), 0, 0), 0.0, 3).scale.x = 0.06
			z += wide * rng.randf_range(0.9, 2.2)
	U.bake(n, [], false)
	return n


## Kırık camın üstüne çakılan tahtalar.
static func boards(car: Node3D, at: Vector3, side: float) -> Node3D:
	var n := U.node(car, at - Vector3(0.05 * side, 0, 0))
	var nail := U.mat(Color(0.25, 0.25, 0.28), 0.3, 0.8)
	for i in 3:
		var tilt: float = [0.06, -0.05, 0.03][i]
		U.box(n, Vector3(0.03, 0.27, 1.3), Vector3(0, -0.33 + i * 0.33, 0), U.mat(Color(0.52 - i * 0.05, 0.34, 0.18), 0.95), Vector3(tilt, 0, 0))
		for z: float in [-0.56, 0.56]:
			U.sphere(n, 0.018, Vector3(-0.018 * side, -0.33 + i * 0.33 - tilt * z, z), nail)
	U.bake(n, [], false)
	return n


## Tavandaki megafon: kabindeki mikrofondan gelen anonsu duyurur.
static func _megaphone(train, car: Node3D, half: float) -> void:
	var brass := U.mat(BRASS, 0.35, 0.85)
	var at := Vector3(0.86, FLOOR + 2.08, -half + 0.42)
	U.box(car, Vector3(0.12, 0.12, 0.3), at + Vector3(0, 0.12, -0.12), U.mat(IRON, 0.5, 0.5))
	U.cyl(car, 0.03, 0.34, at, brass, Vector3(PI / 2 + 0.25, 0, 0), 0.15, 16)
	U.cyl(car, 0.158, 0.02, at + Vector3(0, -0.045, 0.17), brass, Vector3(PI / 2 + 0.25, 0, 0), -1.0, 16)
	var text := U.label(car, "", at + Vector3(-0.3, -0.1, 0.35), 0.0042, Vector3.ZERO, Color(1.0, 0.85, 0.35))
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	train.horns.append(text)


## Kabindeki anons mikrofonu (sağ duvar).
static func _microphone(train, car: Node3D) -> void:
	var brass := U.mat(BRASS, 0.35, 0.85)
	var at := Vector3(1.36, FLOOR + 1.4, 3.35)
	U.box(car, Vector3(0.08, 0.34, 0.26), at, U.mat(Color(0.32, 0.18, 0.08), 0.5))
	U.cyl(car, 0.05, 0.05, at + Vector3(-0.07, 0.05, 0), brass, Vector3(0, 0, PI / 2))
	U.cyl(car, 0.04, 0.02, at + Vector3(-0.1, 0.05, 0), U.mat(BLACK), Vector3(0, 0, PI / 2))
	for i in 8:
		U.cyl(car, 0.007, 0.05, at + Vector3(-0.055 - 0.012 * sin(i * 1.7), -0.14 - i * 0.04, 0.05), U.mat(BLACK), Vector3.ZERO, -1.0, 6)
	U.label(car, "MEGAFON", at + Vector3(-0.045, 0.21, 0), 0.0017, Vector3(0, -PI / 2, 0))
	_interact(train, car, at + Vector3(-0.06, 0.03, 0), 0.22, "mic")


## Hasar alabilen yer: duman ve kırmızı ünlem yalnız bozukken görünür.
static func _spot(train, parent: Node3D, id: String, pos: Vector3, radius: float) -> void:
	var node := U.node(parent, pos)
	var label := U.label(node, "!", Vector3(0, 0.3, 0), 0.008, Vector3.ZERO, Color(1.0, 0.25, 0.15))
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visible = false
	train.spots[id] = {"node": node, "label": label}
	var entry := {"node": node, "radius": radius, "kind": "fix", "what": id}
	train.interactables.append(entry)


## Mal kasası: önündeki levhada resmi, adı ve miktarı yazar. side: hangi duvarda (+1 sağ).
static func crate(parent: Node3D, id: String, pos: Vector3, side: float, wide: float = 0.9) -> Dictionary:
	var wood := U.mat(Color(0.6, 0.44, 0.25), 0.9)
	var plank := U.mat(Color(0.48, 0.33, 0.17), 0.9)
	for x: float in [-0.23, 0.23]:
		U.box(parent, Vector3(0.03, 0.26, wide), pos + Vector3(x, 0.13, 0), wood)
	for z: float in [-wide / 2.0 + 0.015, wide / 2.0 - 0.015]:
		U.box(parent, Vector3(0.46, 0.26, 0.03), pos + Vector3(0, 0.13, z), wood)
	U.box(parent, Vector3(0.46, 0.02, wide), pos + Vector3(0, 0.05, 0), plank)
	var face := pos + Vector3(-0.25 * side, 0.15, 0)
	U.box(parent, Vector3(0.012, 0.27, wide - 0.04), face, U.mat(Color(0.93, 0.89, 0.76), 0.9))
	var turn := Vector3(0, -PI / 2.0 * side, 0)
	var picture := U.node(parent, face + Vector3(-0.012 * side, -0.05, 0.24 * side))
	picture.scale = Vector3(0.1, 1.15, 1.15)
	var art := Goods.make(picture, id, Vector3.ZERO)
	if Goods.FLAT.has(id):
		art.rotation.z = PI / 2.0 * side
		art.position.y = 0.09
	_near_only(picture)
	var name_label := U.label(parent, Goods.ITEMS[id]["name"], face + Vector3(-0.012 * side, -0.085, -0.1 * side), 0.0014, turn, Color(0.12, 0.08, 0.05))
	name_label.outline_size = 0
	var count := U.label(parent, "", face + Vector3(-0.012 * side, 0.035, -0.17 * side), 0.0036, turn, Color(0.12, 0.08, 0.05))
	count.outline_size = 0
	for l: Label3D in [name_label, count]:
		l.visibility_range_end = 14.0
	var models: Array = []
	var units := 3 if id in ["battaniye", "yastik", "ham_simit", "ilkyardim"] else 5
	for i in units:
		var z := lerpf(-0.355, 0.355, i / float(units - 1)) * wide
		var item := Goods.make(parent, id, pos + Vector3(0.05 * (1 if i % 2 else -1), 0.13, z))
		_near_only(item)
		models.append(item)
	return {"label": count, "models": models, "side": side}


## Küçük parçalar uzaktan çizilmez (hız için).
static func _near_only(node: Node) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			child.visibility_range_end = 14.0
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_near_only(child)


## Vagon uçlarındaki / kabindeki sürgülü ara kapı. Aynı group'taki kapılar birlikte açılır.
static func _end_door(train, car: Node3D, z: float, paint: Material, group: String, auto_close: bool) -> void:
	var door := U.node(car, Vector3(0, FLOOR, z))
	var brass := U.mat(BRASS, 0.35, 0.85)
	U.box(door, Vector3(0.98, 1.05, 0.05), Vector3(0, 0.525, 0), paint)
	for x: float in [-0.43, 0.43]:
		U.box(door, Vector3(0.12, 0.85, 0.05), Vector3(x, 1.475, 0), paint)
	U.box(door, Vector3(0.98, 0.2, 0.05), Vector3(0, 2.0, 0), paint)
	_glass(door, Vector3(0.74, 0.85, 0.015), Vector3(0, 1.475, 0), U.dry_glass())
	for dz: float in [-0.04, 0.04]:
		U.box(door, Vector3(0.05, 0.22, 0.03), Vector3(-0.37, 1.02, dz), brass)
		U.box(door, Vector3(0.74, 0.04, 0.02), Vector3(0, 1.05, dz * 0.75), brass)
	var anchor := U.node(door, Vector3(0, 1.3, 0))
	train.add_door(car, door, z, Vector3(0.96, 0, 0), group, auto_close, anchor)


## Yandaki yolcu binme kapısı. Sadece peron tarafındaki (side > 0) açılır.
static func _side_door(train, car: Node3D, side: float, z: float, paint: Material) -> void:
	var door := U.node(car, Vector3(1.49 * side, FLOOR, z))
	var brass := U.mat(BRASS, 0.35, 0.85)
	U.box(door, Vector3(0.05, 1.0, DOOR_WIDTH), Vector3(0, 0.5, 0), paint)
	for dz: float in [-0.4, 0.4]:
		U.box(door, Vector3(0.05, 0.85, 0.12), Vector3(0, 1.425, dz), paint)
	U.box(door, Vector3(0.05, 0.25, DOOR_WIDTH), Vector3(0, 1.975, 0), paint)
	_glass(door, Vector3(0.015, 0.85, 0.68), Vector3(0, 1.425, 0))
	for dx: float in [-0.045, 0.045]:
		U.box(door, Vector3(0.03, 0.22, 0.05), Vector3(dx, 1.0, 0.32 * signf(z)), brass)
	# Basamak ve tutamaklar
	U.box(car, Vector3(0.28, 0.05, DOOR_WIDTH), Vector3(1.62 * side, FLOOR - 0.3, z), U.mat(IRON, 0.5, 0.5))
	for dz: float in [-0.49, 0.49]:
		U.box(car, Vector3(0.04, 1.3, 0.04), Vector3(1.55 * side, FLOOR + 0.9, z + dz), brass)
	var index: int = train.side_doors.size()
	train.side_doors.append({"node": door, "closed": door.position, "toward": -signf(z), "s": train._car_center(car) + z, "side": side,
			"open": false, "was": false, "amount": 0.0, "shown": 0.0})
	_interact(train, car, Vector3(1.4 * side, FLOOR + 1.0, z), 0.34, "outdoor")["side"] = index
	_interact(train, car, Vector3(1.5 * side, FLOOR - 0.1, z), 0.42, "stepoff")["side"] = index
	var up := _interact(train, car, Vector3(1.7 * side, FLOOR - 0.2, z), 0.95, "stepup")
	up["side"] = index
	up["ground"] = true
	if side > 0.0:      # perondan da açılır
		var outer := _interact(train, car, Vector3(1.55, FLOOR + 0.9, z), 0.5, "outdoor")
		outer["side"] = index
		outer["platform"] = true


## Uç duvarlar (ortada kapı boşluğu).
static func _end_walls(car: Node3D, half: float, paint: Material) -> void:
	var brass := U.mat(BRASS, 0.35, 0.85)
	for end: float in [-1.0, 1.0]:
		var z := (half - 0.04) * end
		for x: float in [-1.02, 1.02]:
			U.box(car, Vector3(0.95, 2.45, 0.08), Vector3(x, FLOOR + 1.22, z), paint)
		U.box(car, Vector3(1.1, 0.35, 0.08), Vector3(0, FLOOR + 2.27, z), paint)
		for x: float in [-0.57, 0.57]:
			U.box(car, Vector3(0.07, 2.1, 0.12), Vector3(x, FLOOR + 1.05, z), brass)


## Vagonun ucundaki korkuluklu açık sahanlık. end: -1 ön, +1 arka.
static func _porch(train, car: Node3D, half: float, end: float) -> void:
	var iron := U.mat(IRON, 0.5, 0.5)
	var brass := U.mat(BRASS, 0.35, 0.85)
	U.box(car, Vector3(2.8, 0.08, 1.0), Vector3(0, FLOOR - 0.04, (half + 0.5) * end), iron)
	for i in 5:      # kaymaz dişler
		U.box(car, Vector3(2.7, 0.012, 0.03), Vector3(0, FLOOR + 0.004, (half + 0.12 + i * 0.19) * end), U.mat(STEEL, 0.5, 0.6))
	for x: float in [-1.34, 1.34]:
		for z: float in [0.08, 0.95]:
			U.box(car, Vector3(0.05, 1.0, 0.05), Vector3(x, FLOOR + 0.5, (half + z) * end), brass)
		for y: float in [0.5, 1.0]:
			U.box(car, Vector3(0.04, 0.04, 0.9), Vector3(x, FLOOR + y, (half + 0.52) * end), brass)
		# Uçta, geçidin iki yanında kısa korkuluk
		var side := signf(x)
		U.box(car, Vector3(0.05, 1.0, 0.05), Vector3(0.6 * side, FLOOR + 0.5, (half + 0.95) * end), brass)
		for y: float in [0.5, 1.0]:
			U.box(car, Vector3(0.72, 0.04, 0.04), Vector3(0.97 * side, FLOOR + y, (half + 0.95) * end), brass)
		U.box(car, Vector3(0.3, 0.05, 0.6), Vector3(1.5 * side, FLOOR - 0.35, (half + 0.5) * end), iron)      # basamak
	if end > 0.0:
		train.add_walk(car, -1.15, 1.15, half - 0.02, half + 0.85)
	else:
		train.add_walk(car, -1.15, 1.15, -half - 0.85, -half + 0.02)
	var entry := _interact(train, car, Vector3(0, FLOOR + 0.75, (half + 1.15) * end), 0.5, "cross")
	entry["joint"] = 0
	entry["rear" if end > 0.0 else "front_of"] = car
	entry["front"] = end > 0.0


## Arkadaki vagona bağlantı: köprü sacı ve dört cıvatalı iki kavrama kolu.
static func _coupling(train, car: Node3D, half: float) -> void:
	var iron := U.mat(IRON, 0.5, 0.5)
	var steel := U.mat(Color(0.32, 0.33, 0.36), 0.4, 0.7)
	U.box(car, Vector3(1.0, 0.03, 0.62), Vector3(0, FLOOR + 0.015, half + 1.2), iron)
	U.cyl(car, 0.09, 2.4, Vector3(0, 0.72, half + 1.2), iron, Vector3(PI / 2, 0, 0))
	var bolts: Array = []
	for x: float in [-0.8, 0.8]:
		U.box(car, Vector3(0.24, 0.07, 1.75), Vector3(x, FLOOR + 0.045, half + 1.2), steel)
		U.label(car, "KAVRAMA", Vector3(x, FLOOR + 0.086, half + 1.2), 0.0016, Vector3(-PI / 2, 0, 0), CREAM)
		for z: float in [0.5, 1.9]:
			var home := Vector3(x, FLOOR + 0.1, half + z)
			U.cyl(car, 0.085, 0.02, home - Vector3(0, 0.015, 0), U.mat(BLACK), Vector3.ZERO, -1.0, 14)
			var bolt := U.node(car, home)
			U.cyl(bolt, 0.065, 0.07, Vector3(0, 0.03, 0), U.mat(Color(0.85, 0.62, 0.2), 0.35, 0.8), Vector3.ZERO, -1.0, 6)
			U.cyl(bolt, 0.025, 0.05, Vector3(0, 0.08, 0), U.mat(STEEL, 0.3, 0.8), Vector3.ZERO, -1.0, 8)
			var anchor := U.node(car, home + Vector3(0, 0.06, 0))
			var mark := U.label(anchor, "!", Vector3(0, 0.22, 0), 0.006, Vector3.ZERO, Color(1.0, 0.6, 0.15))
			mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			mark.visible = false
			train.interactables.append({"node": anchor, "radius": 0.24, "kind": "joint", "rear": car, "joint": 0, "bolt": bolts.size()})
			bolts.append({"node": bolt, "mark": mark, "home": home, "state": 0, "hits": 0, "time": 0.0})
	_porch(train, car, half, 1.0)
	train.joints.append({"bolts": bolts})


## Vagonun arkası iki türlü kurulur: ardında vagon varsa kavrama ve geçit, en arkadaysa balkon görünür.
static func _rear(train, car: Node3D, half: float) -> void:
	var link := U.node(car)
	train._rear_walk = []
	_coupling(train, link, half)
	var walk: Array = train._rear_walk
	var back := U.node(car)
	train._rear_walk = []
	_balcony(train, back, half)
	for c: Dictionary in train.cars:
		if c["node"] == car:
			c["rear"] = {"link": link, "walk": walk, "tail": back, "tail_walk": train._rear_walk, "joint": train.joints.pop_back()}
	train._rear_walk = null


static func _balcony(train, car: Node3D, half: float) -> void:
	var brass := U.mat(BRASS, 0.35, 0.85)
	var wood := U.mat(WOOD, 0.6)
	U.box(car, Vector3(2.8, 0.1, 0.95), Vector3(0, FLOOR - 0.05, half + 0.47), U.mat(IRON, 0.5, 0.5))
	for i in 9:
		U.box(car, Vector3(0.05, 1.0, 0.05), Vector3(-1.36 + i * 0.34, FLOOR + 0.5, half + 0.92), brass)
	U.box(car, Vector3(2.8, 0.07, 0.07), Vector3(0, FLOOR + 1.02, half + 0.92), wood)
	for x: float in [-1.37, 1.37]:
		U.box(car, Vector3(0.07, 0.07, 0.92), Vector3(x, FLOOR + 1.02, half + 0.46), wood)
		U.box(car, Vector3(0.05, 1.0, 0.05), Vector3(x, FLOOR + 0.5, half + 0.47), brass)
	U.sphere(car, 0.09, Vector3(1.1, FLOOR + 1.9, half + 0.05), U.glow(Color(1.0, 0.1, 0.05), 1.5))
	train.add_walk(car, -0.48, 0.48, half - 0.3, half + 0.2)
	train.add_walk(car, -1.3, 1.3, half + 0.05, half + 0.86)


## fuse: bu lambayı besleyen sigorta.
static func _lamp(train, car: Node3D, pos: Vector3, energy: float, reach: float, fuse: String) -> void:
	var bulb := U.glow(Color(1.0, 0.88, 0.6), 1.5)
	U.box(car, Vector3(0.3, 0.06, 0.3), pos + Vector3(0, 0.3, 0), bulb)
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = Color(1.0, 0.85, 0.62)
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.light_cull_mask = 1          # zemini aydınlatmaz
	car.add_child(lamp)
	train.add_light(fuse, lamp, energy, bulb)


# ---------------------------------------------------------------- lokomotif

static func build_loco(train, car: Node3D) -> void:
	var black := U.mat(BLACK, 0.45, 0.4)
	var iron := U.mat(IRON, 0.5, 0.5)
	var red := U.mat(RED, 0.6)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var boiler := U.mat(Color(0.06, 0.16, 0.13), 0.35, 0.4)
	var along := Vector3(PI / 2, 0, 0)

	# Şasi, kazan, baca
	U.box(car, Vector3(1.2, 0.4, 8.8), Vector3(0, 0.95, 0), black)
	U.cyl(car, 1.05, 5.9, Vector3(0, FLOOR + 1.1, -1.25), boiler, along, -1.0, 32)
	for z: float in [-2.9, -1.3, 0.3, 1.4]:
		U.cyl(car, 1.07, 0.09, Vector3(0, FLOOR + 1.1, z), brass, along, -1.0, 32)
	U.cyl(car, 1.09, 0.9, Vector3(0, FLOOR + 1.1, -3.8), black, along, -1.0, 32)
	U.cyl(car, 0.78, 0.08, Vector3(0, FLOOR + 1.1, -4.27), iron, along, -1.0, 32)
	U.label(car, "1912", Vector3(0, FLOOR + 1.1, -4.33), 0.008, Vector3(0, PI, 0), BRASS)
	U.cyl(car, 0.25, 1.0, Vector3(0, FLOOR + 2.6, -3.6), black, Vector3.ZERO, 0.34)
	U.cyl(car, 0.37, 0.12, Vector3(0, FLOOR + 3.12, -3.6), brass)
	for z: float in [-2.1, -0.4]:
		U.cyl(car, 0.36, 0.4, Vector3(0, FLOOR + 2.15, z), brass)
		U.sphere(car, 0.36, Vector3(0, FLOOR + 2.35, z), brass)
	_headlamp(train, car)

	# Yan yürüyüş sacları, tampon, ön ızgara, silindirler
	# (kabinin ön kapısından çıkılan geçit: iki yan ve burun)
	for side: float in [-1.0, 1.0]:
		U.box(car, Vector3(0.76, 0.06, 6.1), Vector3(1.38 * side, FLOOR - 0.03, -1.3), iron)
		U.box(car, Vector3(0.04, 0.14, 6.9), Vector3(1.77 * side, FLOOR - 0.06, -1.75), red)
		U.cyl(car, 0.32, 1.1, Vector3(1.075 * side, 0.75, -3.25), black, along)
		for z: float in [-5.1, -3.8, -2.5, -1.2, 0.1, 1.4]:
			U.box(car, Vector3(0.04, 1.0, 0.04), Vector3(1.76 * side, FLOOR + 0.5, z), brass)
		U.box(car, Vector3(0.05, 0.05, 6.6), Vector3(1.76 * side, FLOOR + 1.0, -1.85), brass)
	U.box(car, Vector3(3.56, 0.06, 1.0), Vector3(0, FLOOR - 0.03, -4.75), iron)
	U.box(car, Vector3(3.56, 0.05, 0.05), Vector3(0, FLOOR + 1.0, -5.14), brass)
	for x: float in [-0.9, 0.0, 0.9]:
		U.box(car, Vector3(0.04, 1.0, 0.04), Vector3(x, FLOOR + 0.5, -5.14), brass)
	_engine_hatch(train, car)
	_boiler_bolts(train, car)
	_spot(train, car, "tampon", Vector3(-0.7, FLOOR + 0.15, -5.1), 0.5)
	_spot(train, car, "silindir", Vector3(1.2, FLOOR + 0.3, -3.2), 0.55)
	_interact(train, car, Vector3(0.35, FLOOR + 0.1, -5.5), 0.6, "clear")
	for z: float in [0.42, 0.86]:
		U.box(car, Vector3(0.05, 1.5, 0.05), Vector3(-1.84, FLOOR - 0.65, z), brass)
	for i in 4:
		U.box(car, Vector3(0.12, 0.03, 0.44), Vector3(-1.86, FLOOR - 0.12 - i * 0.33, 0.64), iron)
	U.label(car, "İNİŞ", Vector3(-1.7, FLOOR + 0.06, 0.64), 0.003, Vector3(-PI / 2, PI / 2, 0), CREAM)
	_interact(train, car, Vector3(-1.86, FLOOR + 0.1, 0.64), 0.5, "getoff")
	_interact(train, car, Vector3(-1.95, FLOOR - 0.2, 0.64), 0.85, "climb")["ground"] = true
	U.box(car, Vector3(2.9, 0.42, 0.3), Vector3(0, 0.95, -4.45), red)
	for x: float in [-0.95, 0.95]:
		U.cyl(car, 0.1, 0.4, Vector3(x, 0.95, -4.75), iron, along)
		U.cyl(car, 0.19, 0.08, Vector3(x, 0.95, -4.95), iron, along)
	for i in 9:
		var x := -1.2 + i * 0.3
		U.box(car, Vector3(0.07, 0.72, 0.07), Vector3(x, 0.45, -4.72), red, Vector3(0.6, 0, 0))
	U.box(car, Vector3(2.6, 0.07, 0.07), Vector3(0, 0.15, -4.93), red)

	# Tekerlekler ve biyel kolları
	for z: float in [-2.2, -0.7, 0.8]:
		for x: float in [-0.75, 0.75]:
			_wheel(train, car, x, z, 0.7)
	for x: float in [-0.75, 0.75]:
		_wheel(train, car, x, -3.75, 0.4)
		_wheel(train, car, x, 3.2, 0.45)
	for side: float in [-1.0, 1.0]:
		var coupling := U.box(car, Vector3(0.06, 0.09, 3.1), Vector3(0.9 * side, 0.7, -0.7), U.mat(STEEL, 0.3, 0.8))
		var main := U.box(car, Vector3(0.06, 0.09, 1.8), Vector3(0.98 * side, 0.72, -1.6), U.mat(STEEL, 0.3, 0.8))
		train.rods.append({"coupling": coupling, "main": main, "side": side})

	_build_cab(train, car)
	_loco_kits(train, car)
	_tanks(train, car)

	# İsim levhası
	for side: float in [-1.0, 1.0]:
		U.box(car, Vector3(0.03, 0.3, 1.5), Vector3(1.08 * side, FLOOR + 1.1, -0.45), brass)
		U.label(car, "KARAYEL", Vector3(1.105 * side, FLOOR + 1.1, -0.45), 0.0085, Vector3(0, PI / 2 * side, 0), Color(0.35, 0.03, 0.02))

	train.add_walk(car, -1.38, 1.38, 1.76, 4.38)
	train.add_walk(car, -0.46, 0.46, 4.2, 5.2)     # arka kapıdan geçiş
	train.add_walk(car, -1.6, -0.94, 1.3, 2.1)       # ön kapı
	train.add_walk(car, -1.74, -1.12, -5.1, 1.6)     # sol yan
	train.add_walk(car, 1.12, 1.74, -5.1, 1.4)       # sağ yan
	train.add_walk(car, -1.74, 1.74, -5.1, -4.38)    # burun
	train.add_block(car, 1.0, 1.38, 2.15, 2.45)
	train.add_block(car, -0.72, -0.52, 2.02, 2.62)   # yön kolu
	train.add_block(car, 0.6, 1.38, 4.02, 4.38)      # jeneratör
	train.add_block(car, -1.38, -0.78, 3.47, 4.38)   # harita masası
	train.add_block(car, -0.74, -0.42, 3.76, 4.04)   # sandalye


## Cer Atölyesi'nde takılanlar: kızdırıcı, havalı fren pompası.
## Kabinin altında, solda: atık ve temiz su depoları. Durakta yerdeki hortumlar kapaklarına takılır.
static func _tanks(train, car: Node3D) -> void:
	var iron := U.mat(IRON, 0.5, 0.5)
	var brass := U.mat(BRASS, 0.35, 0.85)
	for info: Array in [["atik", 2.15, 1.2, Color(0.36, 0.22, 0.11), "ATIK"], ["su", 3.55, 1.2, Color(0.12, 0.36, 0.58), "SU"]]:
		var z: float = info[1]
		var paint := U.mat(info[3], 0.45, 0.2)
		U.cyl(car, 0.36, info[2], Vector3(-1.2, 0.72, z), paint, Vector3(PI / 2, 0, 0), -1.0, 24)
		for dz: float in [-0.42, 0.0, 0.42]:
			U.cyl(car, 0.37, 0.05, Vector3(-1.2, 0.72, z + dz), iron, Vector3(PI / 2, 0, 0), -1.0, 24)
			U.box(car, Vector3(0.05, 0.3, 0.05), Vector3(-1.2, 1.08, z + dz), iron)
		U.cyl(car, 0.1, 0.1, Vector3(-1.58, 0.62, z - 0.22), brass, Vector3(0, 0, PI / 2), -1.0, 18)
		U.cyl(car, 0.075, 0.03, Vector3(-1.64, 0.62, z - 0.22), iron, Vector3(0, 0, PI / 2), -1.0, 6)
		train.tank_caps[info[0]] = U.node(car, Vector3(-1.62, 0.62, z - 0.22))
		train.tank_labels[info[0]] = U.label(car, info[4], Vector3(-1.575, 0.76, z + 0.22), 0.0042, Vector3(0, -PI / 2, 0), CREAM)
		var entry := _interact(train, car, Vector3(-1.62, 0.7, z - 0.1), 0.5, "cap")
		entry["which"] = info[0]
		entry["ground"] = true


static func _loco_kits(train, car: Node3D) -> void:
	var copper := U.mat(Color(0.78, 0.4, 0.18), 0.25, 0.85)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var iron := U.mat(IRON, 0.5, 0.5)
	var along := Vector3(PI / 2, 0, 0)
	var heater: Node3D = train.add_kit(U.node(car), "kazan")
	U.box(heater, Vector3(1.1, 0.3, 0.62), Vector3(0, FLOOR + 2.1, -2.95), copper)      # kızdırıcı sandığı
	for x: float in [-0.42, -0.21, 0.0, 0.21, 0.42]:
		U.sphere(heater, 0.05, Vector3(x, FLOOR + 2.27, -2.95), brass)
	for side: float in [-1.0, 1.0]:
		U.cyl(heater, 0.07, 3.0, Vector3(0.86 * side, FLOOR + 1.82, -1.6), copper, along)
		U.cyl(heater, 0.07, 1.1, Vector3(1.03 * side, FLOOR + 1.3, -3.1), copper)
		U.box(heater, Vector3(0.02, 0.07, 5.6), Vector3(1.075 * side, FLOOR + 1.36, -1.2), U.mat(Color(0.75, 0.1, 0.06), 0.4))
	var twin: Node3D = train.add_kit(U.node(car), "ikiz")      # ikinci silindir çifti
	for side: float in [-1.0, 1.0]:
		U.cyl(twin, 0.25, 0.95, Vector3(1.12 * side, 1.12, -3.25), copper, along)
		for z: float in [-3.72, -2.78]:
			U.cyl(twin, 0.28, 0.05, Vector3(1.12 * side, 1.12, z), brass, along)
	var axle: Node3D = train.add_kit(U.node(car), "dingil")      # kalın kollar ve karşı ağırlıklar
	for side: float in [-1.0, 1.0]:
		U.box(axle, Vector3(0.09, 0.2, 3.9), Vector3(1.24 * side, 0.42, -0.6), U.mat(Color(0.75, 0.1, 0.06), 0.4))
		for z: float in [-1.9, -0.6, 0.7]:
			U.cyl(axle, 0.15, 0.12, Vector3(1.24 * side, 0.42, z), brass, Vector3(0, 0, PI / 2))
	var pump: Node3D = train.add_kit(U.node(car, Vector3(1.3, FLOOR, -1.75)), "fren")
	for y: float in [0.24, 0.62]:
		U.cyl(pump, 0.14, 0.3, Vector3(0, y, 0), iron)
		U.cyl(pump, 0.155, 0.03, Vector3(0, y + 0.15, 0), brass)
	U.cyl(pump, 0.03, 0.2, Vector3(0, 0.43, 0), U.mat(STEEL, 0.3, 0.8))
	U.box(pump, Vector3(0.06, 0.5, 0.34), Vector3(-0.17, 0.45, 0), iron)
	U.label(pump, "WESTINGHOUSE", Vector3(0.15, 0.24, 0), 0.0012, Vector3(0, PI / 2, 0), CREAM)
	U.cyl(pump, 0.2, 1.7, Vector3(-0.45, -0.45, 1.6), iron, along)      # hava deposu, sacın altında


static func _build_cab(train, car: Node3D) -> void:
	var red := U.mat(RED, 0.6)
	var iron := U.mat(IRON, 0.5, 0.5)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var roof := U.mat(Color(0.12, 0.1, 0.1))

	U.box(car, Vector3(3.0, 0.1, 2.85), Vector3(0, FLOOR - 0.05, 3.075), U.mat(Color(0.3, 0.2, 0.12)))
	U.box(car, Vector3(2.7, 0.3, 2.85), Vector3(0, FLOOR - 0.25, 3.075), U.mat(BLACK))
	# Yan duvarlar ve camlar
	for x: float in [-1.46, 1.46]:
		U.box(car, Vector3(0.08, 1.05, 2.8), Vector3(x, FLOOR + 0.525, 3.1), red)
		U.box(car, Vector3(0.08, 0.45, 2.8), Vector3(x, FLOOR + 2.33, 3.1), red)
		for z: float in [1.75, 3.1, 4.45]:
			U.box(car, Vector3(0.1, 1.05, 0.12), Vector3(x, FLOOR + 1.57, z), red)
		for z: float in [2.425, 3.775]:
			_glass(car, Vector3(0.015, 1.05, 1.23), Vector3(x, FLOOR + 1.575, z))
			U.box(car, Vector3(0.06, 0.04, 1.23), Vector3(x, FLOOR + 2.08, z), brass)
		U.box(car, Vector3(0.12, 0.05, 2.8), Vector3(x, FLOOR + 1.07, 3.1), brass)
	# Ön duvar (kazanın iki yanındaki pencereler)
	U.box(car, Vector3(0.44, 1.05, 0.08), Vector3(1.26, FLOOR + 0.525, 1.7), red)
	_glass(car, Vector3(0.44, 1.06, 0.015), Vector3(1.26, FLOOR + 1.58, 1.7), U.front_glass())
	for x: float in [-1.26, 1.26]:
		U.box(car, Vector3(0.44, 0.45, 0.08), Vector3(x, FLOOR + 2.33, 1.7), red)
	_wiper(train, car, Vector3(1.26, FLOOR + 1.08, 1.655))
	_front_door(train, car)
	U.box(car, Vector3(2.12, 0.4, 0.08), Vector3(0, FLOOR + 2.35, 1.7), red)
	# Arka duvar: iki pencere ve ortada kapı
	for side: float in [-1.0, 1.0]:
		U.box(car, Vector3(0.98, 1.1, 0.08), Vector3(0.99 * side, FLOOR + 0.55, 4.45), red)
		U.box(car, Vector3(0.98, 0.45, 0.08), Vector3(0.99 * side, FLOOR + 2.33, 4.45), red)
		U.box(car, Vector3(0.1, 1.0, 0.08), Vector3(1.43 * side, FLOOR + 1.6, 4.45), red)
		U.box(car, Vector3(0.1, 2.55, 0.1), Vector3(0.52 * side, FLOOR + 1.275, 4.45), brass)
		_glass(car, Vector3(0.84, 1.0, 0.015), Vector3(0.98 * side, FLOOR + 1.6, 4.45))
	U.box(car, Vector3(0.96, 0.45, 0.08), Vector3(0, FLOOR + 2.33, 4.45), red)
	_end_door(train, car, 4.52, U.mat(Color(0.42, 0.06, 0.05), 0.6), "cab", false)
	U.box(car, Vector3(3.2, 0.1, 3.1), Vector3(0, FLOOR + 2.6, 3.1), roof)
	U.box(car, Vector3(2.0, 0.12, 2.7), Vector3(0, FLOOR + 2.7, 3.1), roof)
	_lamp(train, car, Vector3(0, FLOOR + 2.22, 3.3), 0.8, 4.0, "kabin")

	_cab_extras(train, car)
	_cab_details(train, car)
	_fuse_panel(train, car)
	_generator(train, car)
	_map_table(train, car)

	# Ocak aynası (kazanın arka yüzü)
	U.box(car, Vector3(2.12, 2.15, 0.1), Vector3(0, FLOOR + 1.075, 1.7), iron)
	U.box(car, Vector3(0.88, 0.72, 0.04), Vector3(0, FLOOR + 0.65, 1.76), U.mat(BLACK))
	train.fire_mat = U.glow(Color(1.0, 0.42, 0.06), 1.5)
	U.box(car, Vector3(0.68, 0.5, 0.02), Vector3(0, FLOOR + 0.65, 1.785), train.fire_mat)
	train.ember_mat = U.glow(Color(1.0, 0.72, 0.15), 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	train.embers = U.node(car, Vector3(0, FLOOR + 0.42, 1.8))
	for i in 18:
		U.sphere(train.embers, rng.randf_range(0.03, 0.05),
				Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, 0.14), 0), train.ember_mat if i % 3 else U.mat(BLACK))
	train.fire_door = U.node(car, Vector3(-0.37, FLOOR + 0.65, 1.845))
	U.box(train.fire_door, Vector3(0.74, 0.56, 0.05), Vector3(0.37, 0, 0), U.mat(Color(0.24, 0.23, 0.24), 0.4, 0.7))
	U.sphere(train.fire_door, 0.045, Vector3(0.64, 0, 0.05), brass)
	for y: float in [-0.14, 0.14]:
		U.box(train.fire_door, Vector3(0.68, 0.035, 0.02), Vector3(0.37, y, 0.03), U.mat(BLACK))
	train.fire_light = OmniLight3D.new()
	train.fire_light.position = Vector3(0, FLOOR + 0.75, 2.2)
	train.fire_light.light_color = Color(1.0, 0.5, 0.15)
	train.fire_light.omni_range = 3.5
	car.add_child(train.fire_light)
	_interact(train, car, Vector3(0, FLOOR + 0.65, 1.86), 0.45, "firebox")
	U.label(car, "OCAK", Vector3(0, FLOOR + 0.2, 1.78), 0.0022)

	# Basınç göstergesi
	var face_rot := Vector3(PI / 2, 0, 0)
	U.cyl(car, 0.25, 0.05, Vector3(0, FLOOR + 1.62, 1.76), brass, face_rot, -1.0, 28)
	U.cyl(car, 0.22, 0.02, Vector3(0, FLOOR + 1.62, 1.79), U.mat(Color(0.95, 0.93, 0.85)), face_rot, -1.0, 28)
	for i in 11:
		var a := lerpf(2.35, -2.35, i / 10.0)
		var col := Color(0.8, 0.1, 0.05) if i >= 9 else (Color(0.1, 0.5, 0.15) if i >= 5 else BLACK)
		U.box(car, Vector3(0.016, 0.05, 0.004), Vector3(-sin(a) * 0.18, FLOOR + 1.62 + cos(a) * 0.18, 1.803),
				U.mat(col), Vector3(0, 0, a))
	train.needle = U.node(car, Vector3(0, FLOOR + 1.62, 1.81))
	U.box(train.needle, Vector3(0.018, 0.18, 0.006), Vector3(0, 0.07, 0), U.mat(Color(0.75, 0.05, 0.03)))
	U.sphere(train.needle, 0.022, Vector3.ZERO, brass)
	U.label(car, "BASINÇ", Vector3(0, FLOOR + 1.3, 1.78), 0.0022)

	# Borular
	for x: float in [-0.45, 0.45]:
		U.cyl(car, 0.025, 0.8, Vector3(x, FLOOR + 1.7, 1.78), brass)
	U.cyl(car, 0.025, 1.6, Vector3(0, FLOOR + 2.08, 1.78), brass, Vector3(0, 0, PI / 2))

	# Kollar
	train.reg_lever = _lever(train, car, Vector3(0.66, FLOOR + 1.1, 1.82), 0.45, Color(0.85, 0.1, 0.08), "GAZ", "regulator")
	train.brake_lever = _lever(train, car, Vector3(1.18, FLOOR + 0.6, 2.3), 0.68, Color(0.95, 0.75, 0.1), "FREN", "brake")
	train.rev_lever = _floor_lever(train, car, Vector3(-0.62, FLOOR, 2.32))

	# Düdük ipi
	U.cyl(car, 0.008, 0.66, Vector3(0.8, FLOOR + 2.2, 2.5), U.mat(CREAM))
	train.whistle_handle = U.node(car, Vector3(0.8, FLOOR + 1.85, 2.5))
	U.cyl(train.whistle_handle, 0.035, 0.2, Vector3.ZERO, U.mat(WOOD), Vector3(0, 0, PI / 2))
	_interact(train, train.whistle_handle, Vector3.ZERO, 0.24, "whistle")
	U.label(car, "DÜDÜK", Vector3(0.8, FLOOR + 1.72, 2.5), 0.0018)


## Burundaki büyük fener: ışını yolu ve yağmuru aydınlatır.
static func _headlamp(train, car: Node3D) -> void:
	var along := Vector3(PI / 2, 0, 0)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var at := Vector3(0, FLOOR + 2.25, -4.4)
	U.box(car, Vector3(0.5, 0.12, 0.6), at + Vector3(0, -0.38, 0.15), U.mat(BLACK))
	U.cyl(car, 0.34, 0.5, at, U.mat(Color(0.12, 0.12, 0.13), 0.4, 0.6), along, -1.0, 24)
	U.cyl(car, 0.38, 0.08, at + Vector3(0, 0, -0.25), brass, along, -1.0, 24)
	U.cyl(car, 0.1, 0.18, at + Vector3(0, 0.38, 0), brass)
	var lens := U.glow(Color(1.0, 0.95, 0.75), 4.0)
	U.cyl(car, 0.31, 0.03, at + Vector3(0, 0, -0.29), lens, along, -1.0, 24)
	var beam := SpotLight3D.new()
	beam.position = at + Vector3(0, 0.1, -0.5)
	beam.rotation.x = -0.075
	beam.light_color = Color(1.0, 0.93, 0.75)
	beam.spot_range = 120.0
	beam.spot_angle = 26.0
	beam.spot_attenuation = 0.7
	beam.spot_angle_attenuation = 0.6
	car.add_child(beam)
	train.add_light("fener", beam, 16.0, lens)
	# Siste görünen ışık hüzmesi
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	haze.disable_fog = true
	haze.vertex_color_use_as_albedo = true
	haze.albedo_color = Color(1.0, 0.92, 0.72)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer: float in [0.08, 0.16, 0.24, 0.32]:
		for i in 20:
			var a0 := TAU * i / 20.0
			var a1 := TAU * (i + 1) / 20.0
			var near := [Vector3(cos(a0), sin(a0), 0) * 0.28, Vector3(cos(a1), sin(a1), 0) * 0.28]
			var far := [Vector3(cos(a0), sin(a0), 0) * 34.0 * layer + Vector3(0, 0, -34), Vector3(cos(a1), sin(a1), 0) * 34.0 * layer + Vector3(0, 0, -34)]
			for v: Array in [[near[0], 1], [near[1], 1], [far[1], 0], [near[0], 1], [far[1], 0], [far[0], 0]]:
				st.set_color(Color(1, 1, 1, 0.075) if v[1] else Color(1, 1, 1, 0))
				st.add_vertex(v[0])
	var cone := MeshInstance3D.new()
	cone.mesh = st.commit()
	cone.material_override = haze
	cone.position = at + Vector3(0, 0, -0.3)
	cone.rotation.x = -0.05
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(cone)
	train.beam_haze = cone
	var entry := _interact(train, car, at + Vector3(0, -0.1, -0.1), 0.5, "fix")
	entry["what"] = "fener"


## Kazanın solundaki makine kapağı (arıza burada tamir edilir).
static func _engine_hatch(train, car: Node3D) -> void:
	var steel := U.mat(STEEL, 0.3, 0.8)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var hatch := U.node(car, Vector3(-1.05, FLOOR + 0.95, -2.1))
	U.box(hatch, Vector3(0.12, 0.6, 0.9), Vector3.ZERO, U.mat(Color(0.2, 0.2, 0.22), 0.4, 0.7))
	U.cyl(hatch, 0.13, 0.06, Vector3(-0.08, 0.1, -0.22), brass, Vector3(0, 0, PI / 2))
	U.cyl(hatch, 0.13, 0.06, Vector3(-0.08, 0.1, 0.18), steel, Vector3(0, 0, PI / 2))
	for z: float in [-0.35, -0.1, 0.12, 0.34]:
		U.cyl(hatch, 0.02, 0.5, Vector3(-0.08, -0.02, z), brass)
	U.label(car, "MAKİNE", Vector3(-1.13, FLOOR + 1.35, -2.1), 0.003, Vector3(0, -PI / 2, 0))
	_spot(train, car, "makine", Vector3(-1.15, FLOOR + 1.0, -2.1), 0.45)


## Kazanın iki yanındaki sekiz cıvata. Basınç kırmızıda kalırsa rastgele biri atar.
static func _boiler_bolts(train, car: Node3D) -> void:
	var brass := U.mat(Color(0.9, 0.68, 0.22), 0.35, 0.85)
	var hole := U.mat(Color(0.01, 0.01, 0.01), 1.0)
	for side: float in [-1.0, 1.0]:
		for z: float in [-3.45, -1.45, -0.2, 0.95]:
			var at := Vector3(1.02 * side, FLOOR + 1.42, z)
			var lean := Vector3(0, 0, -side * (PI / 2.0 - 0.31))
			U.cyl(car, 0.1, 0.04, at, U.mat(IRON, 0.5, 0.5), lean, -1.0, 12)
			U.cyl(car, 0.04, 0.05, at, hole, lean, -1.0, 8)
			var bolt := U.node(car, at)
			U.cyl(bolt, 0.062, 0.12, Vector3.ZERO, brass, lean, -1.0, 6)
			var anchor := U.node(car, at + Vector3(0.05 * side, 0, 0))
			train.interactables.append({"node": anchor, "radius": 0.24, "kind": "bolt", "index": train.bolts.size()})
			train.bolts.append({"node": bolt, "out": false, "hits": 0})


## Kabinden öne açılan camlı kapı (solda). Dışarı doğru kayar.
static func _front_door(train, car: Node3D) -> void:
	var paint := U.mat(Color(0.42, 0.06, 0.05), 0.6)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var door := U.node(car, Vector3(-1.26, FLOOR, 1.7))
	U.box(door, Vector3(0.42, 1.05, 0.05), Vector3(0, 0.525, 0), paint)
	U.box(door, Vector3(0.42, 0.06, 0.05), Vector3(0, 2.08, 0), paint)
	for x: float in [-0.19, 0.19]:
		U.box(door, Vector3(0.05, 1.05, 0.05), Vector3(x, 1.57, 0), paint)
	_glass(door, Vector3(0.36, 1.0, 0.015), Vector3(0, 1.55, 0), U.front_glass())
	U.box(door, Vector3(0.04, 0.2, 0.06), Vector3(0.14, 0.95, 0.03), brass)
	_wiper(train, door, Vector3(0, 1.08, -0.045))
	U.label(door, "ÖNE ÇIKIŞ", Vector3(0, 0.75, 0.035), 0.0014)
	var anchor := U.node(door, Vector3(0, 1.15, 0))
	train.add_door(car, door, 1.7, Vector3(-0.44, 0, 0), "on", false, anchor)
	var entry: Dictionary = train.doors[-1]
	var rect: Rect2 = entry["rect"]
	entry["rect"] = Rect2(-1.8, rect.position.y, 0.9, rect.size.y)
	train.interactables[-1]["radius"] = 0.34


static func _wiper(train, parent: Node3D, pos: Vector3) -> void:
	var arm := U.node(parent, pos)
	U.box(arm, Vector3(0.018, 0.42, 0.012), Vector3(0, 0.21, 0), U.mat(BLACK))
	U.box(arm, Vector3(0.03, 0.3, 0.018), Vector3(0, 0.4, -0.005), U.mat(Color(0.15, 0.15, 0.16)))
	U.cyl(arm, 0.025, 0.04, Vector3.ZERO, U.mat(BRASS, 0.35, 0.85), Vector3(PI / 2, 0, 0))
	train.wipers.append(arm)


## Işık kontrol ünitesi: vagon vagon sigortalar (arka duvar, sağ).
static func _fuse_panel(train, car: Node3D) -> void:
	var panel := U.node(car, Vector3(0.98, FLOOR + 1.52, 4.34))
	U.box(panel, Vector3(0.88, 1.02, 0.08), Vector3(0, 0, 0.03), U.mat(Color(0.23, 0.26, 0.25), 0.5, 0.4))
	U.box(panel, Vector3(0.8, 0.94, 0.01), Vector3(0, 0, -0.015), U.mat(Color(0.1, 0.11, 0.11)))
	U.label(panel, "SİGORTALAR", Vector3(0, 0.42, -0.025), 0.0017, Vector3(0, PI, 0), CREAM)
	for i in train.FUSES.size():
		var info: Array = train.FUSES[i]
		var x: float = 0.314 - (i % 5) * 0.157
		var y := 0.17 if i < 5 else -0.24
		var spot := Vector3(x, y, -0.03)
		var whole := panel
		if info[0] in ["v3", "v4"]:
			whole = U.node(panel)
			train.fuse_nodes[info[0]] = whole
		U.box(whole, Vector3(0.12, 0.2, 0.02), spot, U.mat(Color(0.85, 0.8, 0.68), 0.5))
		var lever := U.node(whole, spot + Vector3(0, 0, -0.015))
		U.box(lever, Vector3(0.035, 0.1, 0.04), Vector3(0, 0.04, -0.015), U.mat(Color(0.65, 0.08, 0.05), 0.4))
		var led := U.glow(Color(0.2, 1.0, 0.3), 2.0)
		U.sphere(whole, 0.017, spot + Vector3(0, 0.135, 0), led)
		U.label(whole, info[1], spot + Vector3(0, -0.13, 0), 0.00095, Vector3(0, PI, 0))
		train.fuse_parts[info[0]] = {"lever": lever, "led": led}
		var entry := _interact(train, panel, spot, 0.085, "fuse")
		entry["fuse"] = info[0]
	for x: float in [-0.3, 0.0, 0.3]:
		U.cyl(panel, 0.015, 0.5, Vector3(x, 0.73, 0.04), U.mat(BLACK))


## Kabinin içini dolduran ayrıntılar + buhar vanası + ilan yazıcısı.
static func _cab_details(train, car: Node3D) -> void:
	var brass := U.mat(BRASS, 0.35, 0.85)
	var copper := U.mat(Color(0.72, 0.36, 0.17), 0.3, 0.8)
	var iron := U.mat(IRON, 0.5, 0.5)
	var wood := U.mat(Color(0.32, 0.18, 0.08), 0.5)
	var dark := U.mat(BLACK, 0.5, 0.4)
	var leather := U.mat(Color(0.35, 0.16, 0.08), 0.7)
	var face := Vector3(PI / 2, 0, 0)
	var side := Vector3(0, 0, PI / 2)

	# Zemin tahtaları ve tavan kirişleri
	for i in 9:
		U.box(car, Vector3(0.3, 0.012, 2.62), Vector3(-1.24 + i * 0.31, FLOOR + 0.004, 3.08),
				U.mat(Color(0.33, 0.21, 0.12) if i % 2 else Color(0.27, 0.17, 0.09)))
	for z: float in [2.0, 2.75, 3.95]:
		U.box(car, Vector3(2.84, 0.07, 0.08), Vector3(0, FLOOR + 2.5, z), wood)
	# Perçinler
	for y: float in [0.12, 1.02, 2.02]:
		for i in 11:
			U.sphere(car, 0.014, Vector3(-1.0 + i * 0.2, FLOOR + y, 1.755), iron)

	# Buhar vanası (el çarkı)
	var wheel := U.node(car, Vector3(-0.72, FLOOR + 1.78, 1.88))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.1
	ring.outer_radius = 0.13
	ring.rings = 20
	ring.ring_segments = 8
	var red := U.mat(Color(0.75, 0.07, 0.05), 0.4)
	U.mesh(wheel, ring, Vector3.ZERO, red, face)
	for i in 3:
		U.box(wheel, Vector3(0.21, 0.022, 0.015), Vector3.ZERO, red, Vector3(0, 0, PI * i / 3.0))
	U.sphere(wheel, 0.03, Vector3(0, 0, 0.01), brass)
	train.valve_wheel = wheel
	U.cyl(car, 0.03, 0.14, Vector3(-0.72, FLOOR + 1.78, 1.8), brass, face)
	U.cyl(car, 0.035, 0.75, Vector3(-0.72, FLOOR + 2.15, 1.79), copper)
	U.label(car, "BUHAR VANASI", Vector3(-0.72, FLOOR + 1.6, 1.8), 0.0015)
	_interact(train, car, Vector3(-0.72, FLOOR + 1.78, 1.88), 0.17, "valve")

	# Küçük göstergeler ve borular
	for spot: Array in [[Vector3(0.34, FLOOR + 1.9, 1.77), 0.09], [Vector3(0.58, FLOOR + 1.84, 1.77), 0.075], [Vector3(-0.36, FLOOR + 1.9, 1.77), 0.09]]:
		U.cyl(car, spot[1], 0.04, spot[0], brass, face)
		U.cyl(car, spot[1] * 0.85, 0.012, spot[0] + Vector3(0, 0, 0.018), U.mat(Color(0.95, 0.93, 0.85)), face)
		U.box(car, Vector3(0.008, spot[1] * 0.9, 0.004), spot[0] + Vector3(0.01, 0.015, 0.027), U.mat(Color(0.7, 0.05, 0.03)), Vector3(0, 0, -0.6))
	for x: float in [-0.92, -0.84, 0.86, 0.97]:
		U.cyl(car, 0.018, 1.0, Vector3(x, FLOOR + 0.75, 1.78), copper)
	_speed_gauge(train, car, Vector3(0.905, FLOOR + 1.47, 1.77))
	_fire_gauge(train, car, FIRE_AT)
	_log_book(train, car, Vector3(-1.27, FLOOR + 1.0, 2.45))
	_fault_panel(train, car)
	_microphone(train, car)
	U.cyl(car, 0.022, 1.9, Vector3(0, FLOOR + 1.03, 1.78), copper, side)
	U.cyl(car, 0.03, 0.42, Vector3(0.45, FLOOR + 1.4, 1.79), U.mat(Color(0.45, 0.72, 0.85), 0.1, 0.1))     # su seviyesi camı
	for y: float in [1.18, 1.62]:
		U.sphere(car, 0.035, Vector3(0.45, FLOOR + y, 1.79), brass)
	for x: float in [-0.25, -0.12, 0.12, 0.25]:      # musluklar
		U.cyl(car, 0.014, 0.08, Vector3(x, FLOOR + 1.1, 1.8), brass, face)
		U.box(car, Vector3(0.06, 0.014, 0.014), Vector3(x, FLOOR + 1.1, 1.85), red)

	# Makinist taburesi, kürek, yağdanlık, fener, dolap
	U.cyl(car, 0.17, 0.06, Vector3(1.12, FLOOR + 0.56, 2.8), leather)
	U.cyl(car, 0.03, 0.52, Vector3(1.12, FLOOR + 0.28, 2.8), iron)
	U.cyl(car, 0.14, 0.03, Vector3(1.12, FLOOR + 0.02, 2.8), iron)
	_seat(train, car, Vector3(1.12, FLOOR + 0.58, 2.8), 0.0, Vector2(0.62, 2.8))
	for i in train.SHOVELS:      # arka kapının iki yanında birer kürek
		var x: float = [-0.57, 0.56][i % 2]
		U.box(car, Vector3(0.2, 0.05, 0.05), Vector3(x, FLOOR + 1.12, 4.39), wood)
		U.label(car, "KÜREK", Vector3(x, FLOOR + 1.3, 4.37), 0.0013, Vector3(0, PI, 0), CREAM)
		_interact(train, car, Vector3(x, FLOOR + 0.75, 4.3), 0.26, "shovel")
		var shovel := U.node(car, Vector3(x, FLOOR, 4.33))
		U.cyl(shovel, 0.018, 0.95, Vector3(0, 0.75, 0.0), U.mat(WOOD), Vector3(0.05, 0, 0))
		U.box(shovel, Vector3(0.12, 0.03, 0.03), Vector3(0, 1.22, 0.02), U.mat(WOOD))
		U.box(shovel, Vector3(0.21, 0.27, 0.025), Vector3(0, 0.2, -0.02), iron, Vector3(0.12, 0, 0))
		train.shovel_models.append(shovel)
	# Aile fotoğrafı, saat, takvim (arka duvar sol)
	U.box(car, Vector3(0.24, 0.3, 0.02), Vector3(-0.86, FLOOR + 1.28, 4.39), wood)
	U.box(car, Vector3(0.19, 0.25, 0.01), Vector3(-0.86, FLOOR + 1.28, 4.375), U.mat(Color(0.75, 0.7, 0.58)))
	for i in 4:
		var h: float = [0.15, 0.13, 0.1, 0.08][i]
		U.cyl(car, 0.016, h, Vector3(-0.80 - i * 0.04, FLOOR + 1.18 + h / 2.0, 4.367), dark)
		U.sphere(car, 0.014, Vector3(-0.80 - i * 0.04, FLOOR + 1.195 + h, 4.367), U.mat(Color(0.5, 0.4, 0.3)))
	U.cyl(car, 0.13, 0.04, Vector3(0, FLOOR + 2.33, 4.38), brass, face)
	U.cyl(car, 0.11, 0.01, Vector3(0, FLOOR + 2.33, 4.355), U.mat(Color(0.95, 0.93, 0.85)), face)
	U.box(car, Vector3(0.01, 0.07, 0.006), Vector3(0, FLOOR + 2.36, 4.345), dark)
	U.box(car, Vector3(0.05, 0.01, 0.006), Vector3(0.02, FLOOR + 2.33, 4.345), dark)

	# İlan yazıcısı (interkomun altında)
	var at := Vector3(-1.32, FLOOR + 0.66, 3.1)
	U.box(car, Vector3(0.2, 0.2, 0.36), at, U.mat(Color(0.17, 0.2, 0.18), 0.4, 0.5))
	U.box(car, Vector3(0.012, 0.03, 0.26), at + Vector3(0.1, 0.03, 0), dark)
	U.cyl(car, 0.035, 0.3, at + Vector3(0, 0.12, 0), U.mat(Color(0.9, 0.88, 0.8)), face)
	for z: float in [-0.13, -0.08]:
		U.sphere(car, 0.013, at + Vector3(0.1, -0.05, z), brass)
	U.label(car, "İLAN YAZICISI", at + Vector3(0.105, -0.14, 0), 0.0013, Vector3(0, PI / 2, 0))
	var paper := U.node(car, at + Vector3(0.13, 0.0, 0))
	U.box(paper, Vector3(0.008, 0.2, 0.22), Vector3(0, -0.06, 0), U.mat(Color(0.93, 0.91, 0.84)), Vector3(0, 0, 0.25))
	U.box(paper, Vector3(0.008, 0.09, 0.08), Vector3(0.006, -0.03, 0), U.mat(Color(0.3, 0.3, 0.3)), Vector3(0, 0, 0.25))
	paper.visible = false
	train.printer_paper = paper
	_interact(train, car, at + Vector3(0.1, 0, 0), 0.24, "printer")


## Hız saati (gaz kolunun yanında), 0–100 km/sa.
static func _speed_gauge(train, car: Node3D, at: Vector3) -> void:
	var brass := U.mat(BRASS, 0.35, 0.85)
	var face := Vector3(PI / 2, 0, 0)
	var r := 0.135
	U.cyl(car, r + 0.014, 0.05, at, brass, face, -1.0, 28)
	U.cyl(car, r, 0.02, at + Vector3(0, 0, 0.02), U.mat(Color(0.95, 0.93, 0.85)), face, -1.0, 28)
	for i in 11:
		var a := lerpf(2.35, -2.35, i / 10.0)
		var long := i % 2 == 0
		U.box(car, Vector3(0.009 if long else 0.006, 0.026 if long else 0.016, 0.004), at + Vector3(-sin(a) * (r - 0.018), cos(a) * (r - 0.018), 0.032),
				U.mat(BLACK), Vector3(0, 0, a))
		if long:
			var number := U.label(car, str(i * 10), at + Vector3(-sin(a) * (r - 0.052), cos(a) * (r - 0.052), 0.034), 0.00095, Vector3.ZERO, Color(0.08, 0.06, 0.05))
			number.outline_size = 0
	train.speed_needle = U.node(car, at + Vector3(0, 0, 0.04))
	train.speed_needle.rotation.z = 2.35
	U.box(train.speed_needle, Vector3(0.009, r * 0.78, 0.005), Vector3(0, r * 0.3, 0), U.mat(Color(0.75, 0.05, 0.03)))
	U.sphere(train.speed_needle, 0.013, Vector3.ZERO, brass)
	var unit := U.label(car, "km/sa", at + Vector3(0, -r * 0.55, 0.034), 0.0008, Vector3.ZERO, Color(0.08, 0.06, 0.05))
	unit.outline_size = 0
	U.label(car, "HIZ", at + Vector3(0, -r - 0.05, 0.03), 0.0019)


## İbreli saat. marks: rakamlar (eşit aralıklı), zones: [başlangıç, renk] (0..1). İbreyi döndürür.
static func _dial(parent: Node3D, r: float, marks: Array, zones: Array, word: String) -> Node3D:
	var brass := U.mat(BRASS, 0.35, 0.85)
	var face := Vector3(PI / 2, 0, 0)
	U.cyl(parent, r + 0.016, 0.05, Vector3(0, 0, 0.03), brass, face, -1.0, 28)
	U.cyl(parent, r, 0.02, Vector3(0, 0, 0.05), U.mat(Color(0.95, 0.93, 0.85)), face, -1.0, 28)
	for i in 41:      # renkli kuşak
		var share := i / 40.0
		var a := lerpf(2.2, -2.2, share)
		var tint: Color = zones[0][1]
		for zone: Array in zones:
			if share >= zone[0]:
				tint = zone[1]
		U.box(parent, Vector3(r * 0.115, r * 0.1, 0.002), Vector3(-sin(a) * r * 0.92, cos(a) * r * 0.92, 0.061), U.mat(tint), Vector3(0, 0, a))
	for i in marks.size():
		var a := lerpf(2.2, -2.2, i / float(marks.size() - 1))
		U.box(parent, Vector3(0.006, r * 0.13, 0.003), Vector3(-sin(a) * r * 0.8, cos(a) * r * 0.8, 0.062), U.mat(BLACK), Vector3(0, 0, a))
		var number := U.label(parent, str(marks[i]), Vector3(-sin(a) * r * 0.58, cos(a) * r * 0.58, 0.063), r * 0.0068, Vector3.ZERO, Color(0.08, 0.06, 0.05))
		number.outline_size = 0
	var hand := U.node(parent, Vector3(0, 0, 0.068))
	U.box(hand, Vector3(0.009, r * 0.8, 0.005), Vector3(0, r * 0.31, 0), U.mat(Color(0.75, 0.05, 0.03)))
	U.sphere(hand, 0.014, Vector3.ZERO, brass)
	var unit := U.label(parent, word, Vector3(0, -r * 0.55, 0.063), r * 0.0065, Vector3.ZERO, Color(0.08, 0.06, 0.05))
	unit.outline_size = 0
	return hand


const RED_ZONE := Color(0.75, 0.08, 0.05)
const AMBER_ZONE := Color(0.92, 0.62, 0.08)
const GREEN_ZONE := Color(0.15, 0.5, 0.2)


## Jeneratörün yük saati: 100 dinamonun sınırıdır, üstünde sigortalar atar.
static func _power_gauge(train, g: Node3D, at: Vector3) -> void:
	var dial := U.node(g, at)
	dial.rotation.y = PI      # kabine bakar
	U.box(dial, Vector3(0.44, 0.38, 0.05), Vector3.ZERO, U.mat(Color(0.2, 0.22, 0.21), 0.5, 0.4))
	train.gen_needle = _dial(dial, 0.155, [0, 50, 100, 150], [[0.0, GREEN_ZONE], [0.68, RED_ZONE]], "YÜK %")
	U.label(dial, "JENERATÖR", Vector3(0, 0.205, 0.03), 0.0014)


## Jeneratörün yanındaki kara tahta: beslenen vagonlar ve her birinin yediği elektrik.
static func _load_board(train, car: Node3D, at: Vector3) -> void:
	var board := U.node(car, at)
	board.rotation.y = -PI / 2.0
	U.box(board, Vector3(0.78, 0.8, 0.02), Vector3.ZERO, U.mat(Color(0.32, 0.18, 0.08), 0.5))
	U.box(board, Vector3(0.73, 0.75, 0.012), Vector3(0, 0, 0.008), U.mat(Color(0.06, 0.09, 0.08), 0.9))
	train.load_title = U.label(board, "", Vector3(0, 0.33, 0.018), 0.0016, Vector3.ZERO, Color(1.0, 0.85, 0.45))
	for i in train.FUSES.size():
		var info: Array = train.FUSES[i]
		var x: float = -0.19 if i < 5 else 0.17
		var y: float = 0.225 - (i % 5) * 0.09
		var name := U.label(board, info[1], Vector3(x - 0.06, y, 0.018), 0.00125)
		var kw := U.label(board, "", Vector3(x + 0.12, y, 0.018), 0.00125)
		train.load_rows[info[0]] = [name, kw]
	train.load_sum = U.label(board, "", Vector3(0, -0.285, 0.018), 0.0014)


## Ocağın yanındaki saat: içeride yanan kömür. Yeşil %50–80.
static func _fire_gauge(train, car: Node3D, at: Vector3) -> void:
	var dial := U.node(car, at)
	train.fire_needle = _dial(dial, 0.125, [0, 20, 40, 60, 80, 100], [[0.0, RED_ZONE], [0.21, AMBER_ZONE], [0.5, GREEN_ZONE], [0.81, AMBER_ZONE]], "KÖMÜR %")
	U.label(dial, "OCAK", Vector3(0, -0.175, 0.03), 0.0019)


## Seyir defteri: sol duvarda eğik bir rahlenin üstünde açık duran defter.
static func _log_book(train, car: Node3D, at: Vector3) -> void:
	var wood := U.mat(Color(0.32, 0.18, 0.08), 0.5)
	var stand := U.node(car, at)
	stand.rotation = Vector3(0, PI / 2.0, 0)
	U.box(stand, Vector3(0.46, 0.03, 0.3), Vector3(0, 0, 0), wood, Vector3(0.45, 0, 0))
	U.box(stand, Vector3(0.46, 0.04, 0.03), Vector3(0, -0.05, 0.14), wood)
	for x: float in [-0.18, 0.18]:
		U.box(stand, Vector3(0.03, 0.22, 0.03), Vector3(x, -0.1, -0.12), wood)
	var book := U.node(stand, Vector3(0, 0.03, 0))
	book.rotation.x = 0.45
	U.box(book, Vector3(0.38, 0.02, 0.26), Vector3.ZERO, U.mat(Color(0.35, 0.08, 0.06), 0.7))
	for x: float in [-0.092, 0.092]:
		U.box(book, Vector3(0.175, 0.012, 0.24), Vector3(x, 0.014, 0), U.mat(Color(0.93, 0.89, 0.76)))
		for i in 7:
			U.box(book, Vector3(0.14, 0.002, 0.005), Vector3(x, 0.021, -0.09 + i * 0.03), U.mat(Color(0.35, 0.3, 0.25)))
	U.cyl(book, 0.005, 0.17, Vector3(0.12, 0.03, 0.03), U.mat(BRASS, 0.3, 0.8), Vector3(PI / 2, 0.6, 0), 0.002, 6)
	U.label(stand, "SEYİR DEFTERİ", Vector3(0, -0.13, 0.13), 0.0013)
	_interact(train, stand, Vector3(0, 0.05, 0), 0.24, "log")


## Basınç saatinin üstündeki arıza lambaları: her parça ve bölge için bir tane.
static func _fault_panel(train, car: Node3D) -> void:
	var panel := U.node(car, Vector3(0, FLOOR + 2.3, 1.79))
	panel.rotation.x = 0.22      # yukarıdaki pano makiniste doğru eğik
	U.box(panel, Vector3(2.08, 0.4, 0.05), Vector3(0, 0, 0), U.mat(BRASS, 0.35, 0.85))
	U.box(panel, Vector3(2.03, 0.35, 0.02), Vector3(0, 0, 0.022), U.mat(Color(0.07, 0.08, 0.08), 0.5, 0.3))
	for i in train.FAULTS.size():
		var info: Array = train.FAULTS[i]
		var at := Vector3(-0.93 + (i % 11) * 0.186, 0.115 if i < 11 else -0.06, 0.036)
		var lamp := U.glow(Color(1.0, 0.0, 0.0), 0.0)
		var spot := U.node(panel)
		train.fault_nodes[info[0]] = spot
		U.cyl(spot, 0.036, 0.012, at, U.mat(STEEL, 0.4, 0.7), Vector3(PI / 2, 0, 0), -1.0, 18)
		U.sphere(spot, 0.03, at + Vector3(0, 0, 0.004), lamp)
		U.label(spot, info[1], at + Vector3(0, -0.062, 0.002), 0.0011 if info[1].length() > 7 else 0.0014, Vector3.ZERO, CREAM)
		train.fault_lamps[info[0]] = lamp


## Sigortaların altındaki jeneratör: ana makineye kayışla bağlı.
static func _generator(train, car: Node3D) -> void:
	var g := U.node(car, Vector3(0.98, FLOOR, 4.21))
	var green := U.mat(Color(0.13, 0.24, 0.2), 0.45, 0.4)
	var iron := U.mat(IRON, 0.5, 0.5)
	var copper := U.mat(Color(0.72, 0.36, 0.17), 0.3, 0.8)
	U.box(g, Vector3(0.76, 0.08, 0.34), Vector3(0, 0.04, 0), iron)
	U.cyl(g, 0.2, 0.46, Vector3(0.08, 0.29, 0.02), green, Vector3(0, 0, PI / 2))
	for x: float in [-0.1, 0.0, 0.1, 0.2]:
		U.cyl(g, 0.208, 0.03, Vector3(0.08 + x - 0.05, 0.29, 0.02), copper, Vector3(0, 0, PI / 2))
	var wheel := U.node(g, Vector3(-0.27, 0.29, 0.02))
	U.cyl(wheel, 0.19, 0.05, Vector3.ZERO, iron, Vector3(0, 0, PI / 2))
	for i in 3:
		U.box(wheel, Vector3(0.06, 0.36, 0.035), Vector3.ZERO, U.mat(BRASS, 0.35, 0.85), Vector3(PI * i / 3.0, 0, 0))
	train.gen_wheel = wheel
	_power_gauge(train, g, Vector3(0.04, 0.7, 0.06))
	_load_board(train, car, Vector3(1.41, FLOOR + 0.6, 3.55))
	# İkinci dinamolar: jeneratörün altına ve yanına sıkışır
	var turbine: Node3D = train.add_kit(U.node(g), "dinamo")
	U.cyl(turbine, 0.1, 0.3, Vector3(0.36, 0.14, -0.06), copper, Vector3(0, 0, PI / 2))
	U.cyl(turbine, 0.075, 0.14, Vector3(0.14, 0.14, -0.06), U.mat(BRASS, 0.35, 0.85), Vector3(0, 0, PI / 2))
	var big: Node3D = train.add_kit(U.node(g), "dinamo2")
	U.cyl(big, 0.24, 0.12, Vector3(0.39, 0.29, 0.02), iron, Vector3(0, 0, PI / 2))
	for i in 6:
		U.sphere(big, 0.025, Vector3(0.46, 0.29 + 0.17 * cos(i * PI / 3.0), 0.02 + 0.17 * sin(i * PI / 3.0)), U.mat(BRASS, 0.35, 0.85))
	for x: float in [-0.12, 0.12]:
		U.cyl(g, 0.014, 0.2, Vector3(x, 0.93, 0.1), U.mat(BLACK))
	U.cyl(g, 0.03, 0.5, Vector3(-0.27, 0.08, -0.1), iron, Vector3(0.9, 0, 0))
	_spot(train, car, "jenerator", Vector3(1.0, FLOOR + 0.42, 4.0), 0.36)


## Oturulabilen yer. yaw: oturunca bakılan yön, stand: kalkınca durulan yer (x, z).
static func _seat(train, car: Node3D, pos: Vector3, yaw: float, stand: Vector2) -> void:
	var entry := _interact(train, car, pos, 0.24, "seat")
	var middle: float = train._car_center(car)
	entry["pos"] = Vector2(pos.x, middle + pos.z)
	entry["stand"] = Vector2(stand.x, middle + stand.y)
	entry["yaw"] = yaw


## Harita masası, sandalye ve telsiz (kabinin sol arka köşesi).
static func _map_table(train, car: Node3D) -> void:
	var wood := U.mat(Color(0.36, 0.21, 0.1), 0.5)
	var dark := U.mat(BLACK, 0.5, 0.4)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var table := U.node(car, Vector3(-1.09, FLOOR, 3.93))
	U.box(table, Vector3(0.62, 0.04, 0.9), Vector3(0, 0.76, 0), wood)
	for x: float in [-0.27, 0.27]:
		for z: float in [-0.41, 0.41]:
			U.box(table, Vector3(0.05, 0.74, 0.05), Vector3(x, 0.37, z), wood)
	U.box(table, Vector3(0.56, 0.12, 0.84), Vector3(0, 0.68, 0), U.mat(Color(0.28, 0.16, 0.08), 0.6))
	U.sphere(table, 0.02, Vector3(0.3, 0.68, 0.0), brass)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	train.map_paper = MeshInstance3D.new()
	train.map_paper.mesh = quad
	train.map_paper.material_override = U.mat(Color(0.86, 0.8, 0.62), 0.95)
	train.map_paper.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)), Vector3(-0.02, 0.785, 0.02))
	table.add_child(train.map_paper)
	_interact(train, table, Vector3(0.0, 0.79, 0.02), 0.26, "map")
	# Telsiz
	var radio := U.node(table, Vector3(-0.17, 0.78, 0.36))
	U.box(radio, Vector3(0.2, 0.2, 0.17), Vector3(0, 0.1, 0), U.mat(Color(0.24, 0.28, 0.2), 0.5, 0.3))
	U.cyl(radio, 0.055, 0.02, Vector3(0.1, 0.12, -0.03), dark, Vector3(0, 0, PI / 2))
	for i in 3:
		U.cyl(radio, 0.012, 0.02, Vector3(0.105, 0.04, -0.05 + i * 0.04), brass, Vector3(0, 0, PI / 2))
	U.cyl(radio, 0.005, 0.55, Vector3(-0.07, 0.45, 0.05), brass)
	train.radio_lamp = U.sphere(radio, 0.022, Vector3(0.1, 0.165, 0.05), U.glow(Color(1.0, 0.45, 0.05), 3.0))
	train.radio_lamp.visible = false
	U.cyl(radio, 0.03, 0.05, Vector3(0.14, 0.025, 0.02), dark)      # mikrofon
	_interact(train, radio, Vector3(0.05, 0.13, 0), 0.17, "radio")
	U.cyl(table, 0.03, 0.1, Vector3(0.24, 0.83, -0.34), U.mat(Color(0.9, 0.9, 0.85), 0.3))
	# Sandalye
	var chair := U.node(car, Vector3(-0.58, FLOOR, 3.9))
	U.box(chair, Vector3(0.32, 0.04, 0.32), Vector3(0, 0.46, 0), wood)
	U.box(chair, Vector3(0.28, 0.04, 0.28), Vector3(0, 0.49, 0), U.mat(Color(0.35, 0.16, 0.08), 0.7))
	for x: float in [-0.13, 0.13]:
		for z: float in [-0.13, 0.13]:
			U.box(chair, Vector3(0.035, 0.46, 0.035), Vector3(x, 0.23, z), wood)
	U.box(chair, Vector3(0.03, 0.4, 0.3), Vector3(0.15, 0.68, 0), wood)
	_seat(train, car, Vector3(-0.56, FLOOR + 0.55, 3.9), PI / 2.0, Vector2(-0.15, 3.5))


## İnterkom (sol duvar) ve gazete.
static func _cab_extras(train, car: Node3D) -> void:
	var wood := U.mat(Color(0.32, 0.18, 0.08), 0.5)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var dark := U.mat(BLACK, 0.5, 0.4)
	var side := Vector3(0, 0, PI / 2)
	var at := Vector3(-1.34, FLOOR + 1.42, 3.1)

	var box := U.node(car, at)
	U.box(box, Vector3(0.14, 0.44, 0.3), Vector3.ZERO, wood)
	U.cyl(box, 0.085, 0.02, Vector3(0.078, 0.06, 0), brass, side)
	U.cyl(box, 0.065, 0.022, Vector3(0.08, 0.06, 0), dark, side)
	for i in 3:
		U.box(box, Vector3(0.006, 0.008, 0.11), Vector3(0.093, 0.035 + i * 0.025, 0), brass)
	for z: float in [-0.065, 0.065]:
		U.sphere(box, 0.042, Vector3(0.0, 0.255, z), brass)
	U.cyl(box, 0.022, 0.16, Vector3(0.09, -0.11, 0.1), dark)
	U.sphere(box, 0.032, Vector3(0.09, -0.03, 0.1), dark)
	var lamp := U.glow(Color(1.0, 0.08, 0.04), 3.0)
	train.intercom_lamp = U.sphere(box, 0.032, Vector3(0.08, -0.13, -0.06), lamp)
	train.intercom_lamp.visible = false
	U.label(car, "İNTERKOM", at + Vector3(0.1, -0.3, 0), 0.0017, Vector3(0, PI / 2, 0))
	_interact(train, car, at + Vector3(0.06, 0, 0), 0.28, "intercom")

	var paper := U.node(car, Vector3(-0.93, FLOOR + 0.79, 3.66))
	var ink := U.mat(Color(0.35, 0.33, 0.3))
	U.box(paper, Vector3(0.22, 0.016, 0.3), Vector3(0, 0.008, 0), U.mat(Color(0.88, 0.86, 0.78)))
	for column: float in [-0.072, 0.072]:
		for i in 6:
			U.box(paper, Vector3(0.009, 0.002, 0.12), Vector3(-0.035 + i * 0.025, 0.017, column), ink)
	var title := U.label(paper, "HAKİKAT", Vector3(-0.072, 0.019, 0), 0.0017, Vector3.ZERO, Color(0.1, 0.07, 0.05))
	title.basis = Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0))
	title.outline_size = 0
	train.newspaper_node = paper
	_interact(train, car, Vector3(-0.93, FLOOR + 0.82, 3.66), 0.17, "newspaper")



# ---------------------------------------------------------------- kömür vagonu

static func iron_paint() -> StandardMaterial3D:
	return U.mat(IRON, 0.5, 0.5)


static func build_tender(train, car: Node3D) -> void:
	var black := U.mat(BLACK, 0.45, 0.4)
	var green := U.mat(Color(0.06, 0.16, 0.13), 0.45, 0.3)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var half := TENDER_LENGTH / 2.0

	U.box(car, Vector3(2.7, 0.35, TENDER_LENGTH), Vector3(0, FLOOR - 0.28, 0), black)
	U.box(car, Vector3(3.0, 0.1, TENDER_LENGTH), Vector3(0, FLOOR - 0.05, 0), U.mat(Color(0.3, 0.2, 0.12)))
	# Dış duvarlar
	U.box(car, Vector3(0.08, 1.0, TENDER_LENGTH), Vector3(-1.46, FLOOR + 0.5, 0), green)
	U.box(car, Vector3(0.12, 0.06, TENDER_LENGTH), Vector3(-1.46, FLOOR + 1.02, 0), brass)
	U.box(car, Vector3(0.08, 1.3, TENDER_LENGTH), Vector3(1.46, FLOOR + 0.65, 0), green)
	U.box(car, Vector3(0.12, 0.06, TENDER_LENGTH), Vector3(1.46, FLOOR + 1.32, 0), brass)
	# Kömürlük
	U.box(car, Vector3(0.08, 0.95, 3.9), Vector3(-0.45, FLOOR + 0.475, 0), black)
	U.box(car, Vector3(1.9, 1.25, 0.08), Vector3(0.5, FLOOR + 0.625, 1.95), black)
	U.box(car, Vector3(1.9, 0.22, 0.08), Vector3(0.5, FLOOR + 0.11, -1.95), black)
	for x: float in [-1.02, 1.02]:
		U.box(car, Vector3(0.95, 1.0, 0.08), Vector3(x, FLOOR + 0.5, half - 0.04), green)
	# Loko ile arasındaki geçiş sacı
	U.box(car, Vector3(2.8, 0.06, 0.6), Vector3(0, FLOOR - 0.04, -half - 0.25), U.mat(IRON, 0.5, 0.5))

	var walls: Node3D = train.add_kit(U.node(car), "tender")      # yüksek tahta bordalar
	var plank := U.mat(Color(0.42, 0.27, 0.13), 0.9)
	for k in 3:
		U.box(walls, Vector3(0.05, 0.15, 3.9), Vector3(1.46, FLOOR + 1.43 + k * 0.17, 0), plank)
		U.box(walls, Vector3(1.9, 0.15, 0.05), Vector3(0.5, FLOOR + 1.34 + k * 0.17, 1.95), plank)
		U.box(walls, Vector3(0.05, 0.15, 2.6), Vector3(-0.45, FLOOR + 1.04 + k * 0.17, 0.62), plank)
	for z: float in [-1.9, -0.6, 0.7, 1.9]:
		U.box(walls, Vector3(0.07, 0.6, 0.07), Vector3(1.42, FLOOR + 1.6, z), iron_paint())
	# Kömür yığını (miktar azaldıkça alçalır)
	train.coal_pile = U.node(car, Vector3(0, FLOOR, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lump := BoxMesh.new()
	lump.size = Vector3(0.24, 0.2, 0.22)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = lump
	mm.instance_count = 420
	for i in mm.instance_count:
		var x := rng.randf_range(-0.27, 1.27)
		var z := rng.randf_range(-1.78, 1.76)
		var top := lerpf(0.25, 1.1, clampf((z + 1.8) / 2.2, 0.0, 1.0))
		var basis := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
		basis = basis.scaled(Vector3.ONE * rng.randf_range(0.7, 1.25))
		var y := rng.randf_range(0.06, top) if i > 180 else top - rng.randf_range(0.0, 0.14)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(x, y, z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = U.mat(Color(0.075, 0.075, 0.085), 0.4, 0.0)
	train.coal_pile.add_child(mmi)
	_interact(train, car, Vector3(0.4, FLOOR + 0.3, -1.7), 0.75, "coal")
	# Kömürlük lambası (kabin sigortasına bağlı)
	U.cyl(car, 0.03, 2.3, Vector3(1.38, FLOOR + 1.2, -2.2), black)
	U.box(car, Vector3(0.9, 0.04, 0.04), Vector3(0.95, FLOOR + 2.34, -2.2), black)
	_lamp(train, car, Vector3(0.5, FLOOR + 2.0, -2.2), 1.3, 5.0, "kabin")
	U.label(car, "KÖMÜR", Vector3(-0.5, FLOOR + 0.75, -1.0), 0.004, Vector3(0, -PI / 2, 0))

	U.cyl(car, 0.035, 3.6, Vector3(-1.38, FLOOR + 0.62, 0), U.mat(Color(0.72, 0.36, 0.17), 0.3, 0.8), Vector3(PI / 2, 0, 0))
	U.label(car, "FREN BORUSU", Vector3(-1.34, FLOOR + 0.8, 0.4), 0.0022, Vector3(0, PI / 2, 0))
	_spot(train, car, "fren", Vector3(-1.34, FLOOR + 0.62, 0.4), 0.4)

	for z: float in [-1.6, 1.6]:
		_bogie(train, car, z)

	train.add_walk(car, -1.38, 1.38, -half, -1.95)
	train.add_walk(car, -1.38, -0.49, -half, half - 0.08)
	train.add_walk(car, -1.38, 1.38, 1.99, half - 0.08)
	train.add_walk(car, -0.52, 0.52, half - 0.3, half + 0.05)
	_rear(train, car, half)


# ---------------------------------------------------------------- yolcu vagonu

static func build_wagon(train, car: Node3D, color: Color, number: int, front_group: String, rear_group: String, rich: bool = false) -> void:
	var outer := U.mat(color, 0.5, 0.2) if not rich else U.mat(color, 0.25, 0.3)
	var inner := U.mat(CREAM) if not rich else U.mat(Color(0.36, 0.17, 0.09), 0.35)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var wood := U.mat(WOOD, 0.6)
	var half := WAGON_LENGTH / 2.0

	U.box(car, Vector3(2.7, 0.35, WAGON_LENGTH - 0.2), Vector3(0, FLOOR - 0.28, 0), U.mat(BLACK))
	U.box(car, Vector3(3.0, 0.1, WAGON_LENGTH), Vector3(0, FLOOR - 0.05, 0), U.mat(Color(0.55, 0.37, 0.2)))
	U.box(car, Vector3(0.9 if not rich else 2.8, 0.012, WAGON_LENGTH), Vector3(0, FLOOR + 0.006, 0), U.mat(Color(0.45, 0.07, 0.1), 1.0))
	var info: Dictionary = train.cars.filter(func(c): return c["node"] == car)[0]
	info["no"] = number
	info["doors"] = [-DOOR_Z, DOOR_Z]
	info["rich"] = rich

	# Yan duvarlar: ortada pencereli bölüm, iki uçta biniş kapıları
	var edge := DOOR_Z - DOOR_WIDTH / 2.0
	var far := DOOR_Z + DOOR_WIDTH / 2.0
	for side: float in [-1.0, 1.0]:
		var x := 1.49 * side
		var xi := 1.45 * side
		U.box(car, Vector3(0.04, 1.2, edge * 2.0), Vector3(x, FLOOR + 0.25, 0), outer)
		U.box(car, Vector3(0.04, 0.85, edge * 2.0), Vector3(xi, FLOOR + 0.425, 0), inner)
		U.box(car, Vector3(0.04, 0.6, edge * 2.0), Vector3(x, FLOOR + 2.15, 0), outer)
		U.box(car, Vector3(0.04, 0.6, edge * 2.0), Vector3(xi, FLOOR + 2.15, 0), inner)
		U.box(car, Vector3(0.14, 0.05, edge * 2.0), Vector3(xi, FLOOR + 0.86, 0), wood)
		U.box(car, Vector3(0.02, 0.07, edge * 2.0), Vector3(1.52 * side, FLOOR + 0.6, 0), brass)
		for i in 8:
			if i == 7 and side < 0.0 and not rich:      # hizmet dolabının arkası
				U.box(car, Vector3(0.08, 1.0, 1.36), Vector3(1.47 * side, FLOOR + 1.35, -4.69 + i * 1.34), outer)
				continue
			_pane(train, car, number, side, Vector3(1.47 * side, FLOOR + 1.35, -4.69 + i * 1.34))
		for i in 9:
			U.box(car, Vector3(0.08, 1.0, 0.18), Vector3(1.47 * side, FLOOR + 1.35, -5.36 + i * 1.34), outer)
		for end: float in [-1.0, 1.0]:
			var z := DOOR_Z * end
			U.box(car, Vector3(0.04, 0.35, DOOR_WIDTH), Vector3(x, FLOOR - 0.175, z), outer)
			U.box(car, Vector3(0.04, 0.35, DOOR_WIDTH), Vector3(x, FLOOR + 2.275, z), outer)
			U.box(car, Vector3(0.04, 0.35, DOOR_WIDTH), Vector3(xi, FLOOR + 2.275, z), inner)
			U.box(car, Vector3(0.08, 2.8, half - far), Vector3(1.47 * side, FLOOR + 1.05, (far + half) / 2.0 * end), outer)
			_side_door(train, car, side, z, U.mat(color.lightened(0.12), 0.5, 0.2))

	_end_walls(car, half, outer)
	_porch(train, car, half, -1.0)
	_rear(train, car, half)
	var door_paint := U.mat(color.darkened(0.15), 0.5, 0.2)
	_end_door(train, car, -half + 0.11, door_paint, front_group, true)
	_end_door(train, car, half - 0.11, door_paint, rear_group, true)

	# Çatı ve lambalar
	var roof := U.mat(Color(0.2, 0.2, 0.22))
	var cap: Node3D = train.add_kit(U.node(car), "!yatak") if rich else car      # yataklı kat gelince çatı kalkar
	U.box(cap, Vector3(3.15, 0.1, WAGON_LENGTH + 0.1), Vector3(0, FLOOR + 2.5, 0), roof)
	U.box(cap, Vector3(1.8, 0.2, WAGON_LENGTH - 0.5), Vector3(0, FLOOR + 2.65, 0), roof)
	U.box(cap, Vector3(3.0, 0.02, WAGON_LENGTH - 0.1), Vector3(0, FLOOR + 2.44, 0), inner)
	if rich:
		_deck(train, car, outer, inner)
	for z: float in [-3.3, 3.3]:
		_lamp(train, car, Vector3(0, FLOOR + 2.1, z), 0.95, 5.2, "v%d" % number)

	if rich:
		_rich_seats(train, car, number)
	else:
		# Koltuklar (sıra 1 en önde). Kumaşı "koltuk" yükseltmesiyle değişir.
		for info2: Array in [["!koltuk", U.mat(Color(0.13, 0.25, 0.45), 1.0), 0.12], ["koltuk", U.mat(Color(0.5, 0.07, 0.13), 0.9), 0.16]]:
			var cloth: Node3D = train.add_kit(U.node(car), info2[0])
			for i in ROWS:
				var z := -4.69 + i * 1.34
				for side: float in [-1.0, 1.0]:
					U.box(cloth, Vector3(0.92, info2[2], 0.5), Vector3(0.96 * side, FLOOR + 0.38 + info2[2] / 2.0, z), info2[1])
					U.box(cloth, Vector3(0.92, 0.75, 0.1), Vector3(0.96 * side, FLOOR + 0.84, z + 0.3), info2[1])
					if info2[0] == "koltuk":
						for k in 6:
							U.sphere(cloth, 0.018, Vector3((0.62 + 0.14 * k) * side, FLOOR + 0.92, z + 0.245), brass)
						U.box(cloth, Vector3(0.4, 0.16, 0.03), Vector3(0.96 * side, FLOOR + 1.1, z + 0.24), U.mat(Color(0.93, 0.9, 0.82), 1.0))
		for i in ROWS:
			var z := -4.69 + i * 1.34
			for side: float in [-1.0, 1.0]:
				U.box(car, Vector3(0.94, 0.07, 0.13), Vector3(0.96 * side, FLOOR + 1.24, z + 0.3), wood)
				U.box(car, Vector3(0.07, 0.38, 0.44), Vector3(0.53 * side, FLOOR + 0.19, z), wood)
				for x: float in [0.74, 1.18]:
					train.seats.append({"car": car, "car_no": number, "row": i + 1,
							"pos": Vector3(x * side, FLOOR, z + 0.08), "person": null, "table": Vector3(x * side, FLOOR + 0.74, z - (0.83 if i > 0 else 0.52))})
				if i > 0:      # öndeki koltuğun sırtında katlı duran tepsiler
					for x: float in [0.74, 1.18]:
						U.box(car, Vector3(0.36, 0.26, 0.018), Vector3(x * side, FLOOR + 0.88, z - 0.975), U.mat(Color(0.5, 0.31, 0.16), 0.5))
						U.box(car, Vector3(0.07, 0.02, 0.022), Vector3(x * side, FLOOR + 1.03, z - 0.972), brass)
				else:      # en öndeki sıranın tepsisi alçak bir bölmeye bağlı
					U.box(car, Vector3(0.94, 0.92, 0.04), Vector3(0.96 * side, FLOOR + 0.46, z - 0.69), wood)
					U.box(car, Vector3(0.98, 0.04, 0.07), Vector3(0.96 * side, FLOOR + 0.93, z - 0.69), brass)
		_wagon_end(train, car, "v%d" % number, inner)
		for side: float in [-1.0, 1.0]:      # camların altındaki petekler (kalorifer sonra bağlanacak)
			for z: float in [-3.9, -1.22, 1.46, 2.95]:
				_radiator(train, car, Vector3(1.36 * side, FLOOR, z), side)
	# Çelik levhalar (yükseltme)
	var armor: Node3D = train.add_kit(U.node(car), "zirh")
	for side: float in [-1.0, 1.0]:
		for i in 4:
			U.box(armor, Vector3(0.05, 0.86, 2.55), Vector3(1.55 * side, FLOOR + 0.3, -3.99 + i * 2.66), U.mat(Color(0.3, 0.32, 0.35), 0.45, 0.6))
			for z: float in [-1.15, 0.0, 1.15]:
				for y: float in [-0.05, 0.65]:
					U.sphere(armor, 0.028, Vector3(1.58 * side, FLOOR + y, -3.99 + i * 2.66 + z), U.mat(STEEL, 0.4, 0.7))

	# İmdat freni (vagonun iki başında)
	var red := U.mat(Color(0.8, 0.08, 0.05), 0.4)
	for z: float in [-5.25, 5.25]:
		var at := Vector3(-1.39, FLOOR + 1.72, z) if z < 0.0 or rich else Vector3(-0.485, FLOOR + 2.15, 5.1)      # arkadaki dolabın alnında
		U.box(car, Vector3(0.03, 0.22, 0.2), at, U.mat(CREAM))
		U.box(car, Vector3(0.05, 0.04, 0.14), at + Vector3(0.04, -0.02, 0), red)
		U.box(car, Vector3(0.05, 0.1, 0.03), at + Vector3(0.03, 0.02, 0), red)
		U.label(car, "İMDAT FRENİ", at + Vector3(0.03, 0.17, 0), 0.0013, Vector3(0, PI / 2, 0), Color(1.0, 0.85, 0.3))
		_interact(train, car, at + Vector3(0.04, 0, 0), 0.2, "emergency")

	_megaphone(train, car, half)
	if not rich:
		var pipe := U.mat(Color(0.72, 0.36, 0.17), 0.3, 0.8)
		U.cyl(car, 0.05, 1.7, Vector3(-1.38, FLOOR + 0.85, 5.55), pipe)
		U.cyl(car, 0.075, 0.08, Vector3(-1.38, FLOOR + 0.9, 5.55), brass)
		_spot(train, car, "boru%d" % number, Vector3(-1.34, FLOOR + 0.9, 5.55), 0.4)

	for z: float in [-4.4, 4.4]:
		_bogie(train, car, z)

	train.add_walk(car, -1.42, 1.42, -half + 0.08, -5.4)
	train.add_walk(car, -1.42, 1.42, 5.36, half - 0.08)
	train.add_walk(car, -0.48, 0.48, -half, half)


## Vagonun arkası: sağda tuvalet, karşısında hizmet dolabı, dolabın yanında üst kata çıkan merdivenin yeri.
static func _wagon_end(train, car: Node3D, fuse: String, paint: Material, shift: float = 0.0) -> void:
	_washroom(train, car, fuse, paint, 3.55 + shift, 5.3 + shift)
	_closet(train, car, paint, 4.55 + shift, 5.3 + shift)
	_stair_bay(train, car, fuse, 3.95 + shift)


## Tuvalet odası: kapı, klozet, sifon, lavabo, ayna, kâğıt.
static func _washroom(train, car: Node3D, fuse: String, paint: Material, z0: float, z1: float) -> void:
	var white := U.mat(Color(0.95, 0.95, 0.93), 0.15)
	var wood := U.mat(WOOD, 0.5)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var tile := U.mat(Color(0.78, 0.85, 0.84), 0.3)
	var dark := U.mat(Color(0.25, 0.3, 0.32), 0.4)
	var door_z := z0 + 0.87
	var deep := z1 - z0
	for x in 3:      # damalı yer
		for k in 6:
			U.box(car, Vector3(0.31, 0.012, deep / 6.0), Vector3(0.67 + x * 0.31, FLOOR + 0.008, z0 + (k + 0.5) * deep / 6.0), tile if (x + k) % 2 else dark)
	for z: float in [z0, z1]:
		U.box(car, Vector3(0.95, 2.42, 0.05), Vector3(0.98, FLOOR + 1.21, z), paint)
	for part: Vector2 in [Vector2(z0, door_z - 0.33), Vector2(door_z + 0.33, z1)]:
		U.box(car, Vector3(0.05, 2.42, part.y - part.x), Vector3(0.51, FLOOR + 1.21, (part.x + part.y) / 2.0), paint)
		U.box(car, Vector3(0.06, 0.9, part.y - part.x), Vector3(0.505, FLOOR + 0.45, (part.x + part.y) / 2.0), wood)
		train.add_block(car, 0.485, 0.535, part.x, part.y)
	U.box(car, Vector3(0.05, 0.4, 0.66), Vector3(0.51, FLOOR + 2.22, door_z), paint)
	var door := U.node(car, Vector3(0.475, FLOOR, door_z))      # duvarın önünden kayar
	U.box(door, Vector3(0.035, 2.02, 0.68), Vector3(0, 1.01, 0), wood)
	for y: float in [0.5, 1.4]:
		U.box(door, Vector3(0.045, 0.62, 0.46), Vector3(0, y, 0), U.mat(WOOD.lightened(0.15), 0.5))
	U.sphere(door, 0.028, Vector3(-0.03, 1.02, 0.26), brass)
	U.box(door, Vector3(0.05, 0.2, 0.2), Vector3(-0.002, 1.62, 0), brass)
	U.label(door, "WC", Vector3(-0.031, 1.62, 0), 0.0045, Vector3(0, -PI / 2, 0), Color(0.15, 0.08, 0.03)).outline_size = 0
	var s: float = train._car_center(car) + door_z
	var entry := {"node": door, "closed": door.position, "slide": Vector3(0, 0, -0.66), "amount": 0.0, "open": false, "group": "wc_%d" % train.wcs.size(), "auto": true, "s": s, "rect": Rect2(0.46, s - 0.33, 0.09, 0.66), "wc": true}
	train.doors.append(entry)
	train.interactables.append({"node": U.node(car, Vector3(0.45, FLOOR + 1.15, door_z)), "radius": 0.36, "kind": "door", "door": entry})
	var sign := U.label(car, "BOŞ", Vector3(0.47, FLOOR + 2.16, door_z), 0.0034, Vector3(0, -PI / 2, 0), Color(0.55, 1.0, 0.6))
	# Klozet (arkada), sifon, lavabo (önde)
	var bz := z1 - 0.32
	U.cyl(car, 0.13, 0.36, Vector3(1.02, FLOOR + 0.18, bz), white, Vector3.ZERO, 0.17)
	U.sphere(car, 0.24, Vector3(1.02, FLOOR + 0.36, bz - 0.04), white).scale = Vector3(0.85, 0.42, 1.0)
	U.cyl(car, 0.22, 0.035, Vector3(1.02, FLOOR + 0.45, bz - 0.04), wood)
	U.cyl(car, 0.13, 0.04, Vector3(1.02, FLOOR + 0.452, bz - 0.04), U.mat(Color(0.55, 0.75, 0.85), 0.1))
	U.box(car, Vector3(0.5, 0.26, 0.2), Vector3(1.02, FLOOR + 1.95, z1 - 0.14), wood)
	U.cyl(car, 0.02, 1.4, Vector3(1.02, FLOOR + 1.15, z1 - 0.07), brass)
	U.cyl(car, 0.006, 0.7, Vector3(0.8, FLOOR + 1.6, z1 - 0.2), brass, Vector3.ZERO, -1.0, 6)
	U.cyl(car, 0.018, 0.1, Vector3(0.8, FLOOR + 1.22, z1 - 0.2), wood)
	U.box(car, Vector3(0.36, 0.1, 0.44), Vector3(1.24, FLOOR + 0.82, z0 + 0.32), white)
	U.cyl(car, 0.13, 0.02, Vector3(1.22, FLOOR + 0.872, z0 + 0.32), U.mat(Color(0.75, 0.82, 0.85), 0.1))
	U.cyl(car, 0.015, 0.16, Vector3(1.38, FLOOR + 0.95, z0 + 0.32), brass)
	U.cyl(car, 0.012, 0.13, Vector3(1.32, FLOOR + 1.02, z0 + 0.32), brass, Vector3(0, 0, PI / 2))
	U.cyl(car, 0.035, 0.8, Vector3(1.3, FLOOR + 0.4, z0 + 0.32), brass)
	U.box(car, Vector3(0.36, 0.46, 0.02), Vector3(1.1, FLOOR + 1.45, z0 + 0.04), brass)
	U.box(car, Vector3(0.31, 0.41, 0.022), Vector3(1.1, FLOOR + 1.45, z0 + 0.042), U.mat(Color(0.68, 0.76, 0.82), 0.04, 0.9))
	var paper := U.node(car, Vector3(1.37, FLOOR + 0.8, bz - 0.35))
	U.cyl(paper, 0.06, 0.11, Vector3.ZERO, white, Vector3(PI / 2, 0, 0))
	U.box(paper, Vector3(0.004, 0.14, 0.1), Vector3(-0.058, -0.07, 0), white)
	U.cyl(car, 0.012, 0.18, Vector3(1.37, FLOOR + 0.8, bz - 0.35), brass, Vector3(PI / 2, 0, 0), -1.0, 8)
	var stains := U.node(car)
	for k in 9:
		U.cyl(stains, 0.03 + 0.012 * (k % 4), 0.006, Vector3(0.75 + 0.075 * k, FLOOR + 0.019, z1 - 0.75 + 0.2 * sin(k * 2.7)), U.mat(Color(0.36, 0.28, 0.1), 0.6), Vector3.ZERO, -1.0, 10)
	for k in 6:
		U.sphere(stains, 0.022, Vector3(1.02 + 0.15 * cos(k * 1.3), FLOOR + 0.42 - 0.03 * (k % 3), bz - 0.04 + 0.2 * sin(k * 1.3)), U.mat(Color(0.4, 0.3, 0.1), 0.7))
	for k in 4:
		U.sphere(stains, 0.035, Vector3(0.72 + 0.16 * k, FLOOR + 0.03, bz - 0.45 + 0.06 * (k % 2)), white).scale = Vector3(1, 0.6, 1.2)
	U.bake(stains)
	U.bake(paper)
	stains.visible = false
	var bowl := _interact(train, car, Vector3(1.0, FLOOR + 0.6, bz - 0.1), 0.5, "wc")
	bowl["index"] = train.wcs.size()
	bowl["door"] = entry
	train.wcs.append({"car": car, "door": entry, "label": sign, "stains": stains, "paper": paper, "inside": Vector3(0.95, FLOOR, door_z), "fuse": fuse})
	train.add_walk(car, 0.4, 0.66, door_z - 0.33, door_z + 0.33)
	train.add_walk(car, 0.54, 1.4, z0 + 0.03, bz - 0.24)


## Hizmet dolabı: paspas, kova, tuvalet kâğıtları.
static func _closet(train, car: Node3D, paint: Material, z0: float, z1: float) -> void:
	var wood := U.mat(WOOD, 0.5)
	var white := U.mat(Color(0.95, 0.95, 0.93), 0.9)
	var deep := z1 - z0
	var mid := (z0 + z1) / 2.0
	for z: float in [z0, z1]:
		U.box(car, Vector3(0.95, 2.42, 0.05), Vector3(-0.98, FLOOR + 1.21, z), paint)
	U.box(car, Vector3(0.05, 0.5, deep), Vector3(-0.51, FLOOR + 2.17, mid), wood)
	U.box(car, Vector3(0.02, 2.0, deep), Vector3(-1.4, FLOOR + 1.0, mid), U.mat(Color(0.3, 0.2, 0.12)))
	U.label(car, "HİZMET\nDOLABI", Vector3(-0.48, FLOOR + 2.15, z0 + 0.2), 0.0018, Vector3(0, PI / 2, 0), CREAM)
	for k in 2:      # üst raf: kâğıt ruloları
		U.box(car, Vector3(0.5, 0.025, deep - 0.06), Vector3(-1.12, FLOOR + 1.4 + k * 0.28, mid), wood)
		for i in 5:
			U.cyl(car, 0.055, 0.1, Vector3(-1.0 - 0.13 * (i % 2), FLOOR + 1.47 + k * 0.28, z0 + 0.12 + i * 0.12), white)
	U.cyl(car, 0.13, 0.26, Vector3(-0.95, FLOOR + 0.13, z0 + 0.22), U.mat(STEEL, 0.35, 0.7), Vector3.ZERO, 0.17)
	U.cyl(car, 0.155, 0.01, Vector3(-0.95, FLOOR + 0.24, z0 + 0.22), U.mat(Color(0.4, 0.62, 0.78), 0.1))
	var mop := U.node(car, Vector3(-0.85, FLOOR, z1 - 0.2))
	mop_model(mop)
	mop.rotation.z = 0.12
	U.bake(mop)
	var entry := _interact(train, car, Vector3(-0.72, FLOOR + 1.0, mid), 0.45, "closet")
	entry["index"] = train.closets.size()
	train.closets.append({"mop": mop, "taken": false})


## Paspas: altı y=0'da, sapı yukarı.
static func mop_model(n: Node3D) -> void:
	U.cyl(n, 0.014, 1.15, Vector3(0, 0.68, 0), U.mat(Color(0.6, 0.42, 0.22), 0.7), Vector3.ZERO, -1.0, 8)
	U.cyl(n, 0.05, 0.05, Vector3(0, 0.13, 0), U.mat(IRON, 0.5, 0.5))
	for i in 12:
		var a := TAU * i / 12.0
		U.cyl(n, 0.014, 0.16, Vector3(cos(a) * 0.06, 0.06, sin(a) * 0.06), U.mat(Color(0.86, 0.84, 0.76), 1.0), Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5), -1.0, 5)


## Üst kata çıkan döner merdivenin yeri. İkinci kat alınana kadar iple kapalı durur.
static func _stair_bay(train, car: Node3D, _fuse: String, z: float) -> void:
	var brass := U.mat(BRASS, 0.35, 0.85)
	var rope := U.mat(Color(0.5, 0.06, 0.1), 0.9)
	U.cyl(car, 0.42, 0.012, Vector3(-0.98, FLOOR + 0.008, z), U.mat(Color(0.3, 0.2, 0.12), 0.7))
	for dz: float in [-0.5, 0.5]:
		U.cyl(car, 0.018, 0.85, Vector3(-0.53, FLOOR + 0.42, z + dz), brass, Vector3.ZERO, -1.0, 8)
		U.sphere(car, 0.032, Vector3(-0.53, FLOOR + 0.87, z + dz), brass)
	for k in 7:
		var t0 := k / 7.0 - 0.5
		U.box(car, Vector3(0.022, 0.022, 0.15), Vector3(-0.53, FLOOR + 0.74 - 0.12 * (1.0 - pow((t0 + 0.07) * 2.0, 2.0)), z + t0 + 0.07), rope)
	U.box(car, Vector3(0.012, 0.2, 0.42), Vector3(-0.535, FLOOR + 0.55, z), U.mat(CREAM))
	U.label(car, "ÜST KAT\nyakında", Vector3(-0.525, FLOOR + 0.55, z), 0.0016, Vector3(0, PI / 2, 0), Color(0.35, 0.05, 0.05)).outline_size = 0


## Dökme demir petek (şimdilik süs: kalorifer sonra bağlanacak). side: duvar yönü.
static func _radiator(train, car: Node3D, at: Vector3, side: float) -> void:
	var iron := U.mat(Color(0.62, 0.58, 0.5), 0.45, 0.4)
	var brass := U.mat(BRASS, 0.35, 0.85)
	for k in 7:
		var z := -0.24 + k * 0.08
		U.cyl(car, 0.026, 0.46, at + Vector3(0, 0.36, z), iron, Vector3.ZERO, -1.0, 8)
		U.sphere(car, 0.03, at + Vector3(0, 0.6, z), iron)
	for y: float in [0.16, 0.56]:
		U.cyl(car, 0.018, 0.54, at + Vector3(0, y, 0), iron, Vector3(PI / 2, 0, 0), -1.0, 8)
	for z: float in [-0.2, 0.2]:
		U.box(car, Vector3(0.05, 0.13, 0.04), at + Vector3(0, 0.065, z), iron)
	U.cyl(car, 0.014, 0.2, at + Vector3(0, 0.1, -0.32), brass)
	U.cyl(car, 0.035, 0.02, at + Vector3(-0.03 * side, 0.2, -0.32), U.mat(Color(0.7, 0.1, 0.08), 0.5), Vector3(0, 0, PI / 2), -1.0, 10)
	train.radiators.append(car)


## Yerdeki kir: "camur" (ayak izleri) ya da "cis".
static func stain(n: Node3D, kind: String, seed_no: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	if kind == "cis":
		for i in 6:
			U.cyl(n, rng.randf_range(0.09, 0.2), 0.006, Vector3(rng.randf_range(-0.16, 0.16), 0.0005 * i, rng.randf_range(-0.2, 0.2)), U.mat(Color(0.78, 0.68, 0.2), 0.08), Vector3.ZERO, -1.0, 16)
	else:
		for i in 9:
			U.cyl(n, rng.randf_range(0.03, 0.1), 0.006, Vector3(rng.randf_range(-0.2, 0.2), 0.0004 * i, rng.randf_range(-0.32, 0.32)), U.mat(Color(0.2, 0.13, 0.07), 0.9), Vector3.ZERO, -1.0, 10)
		for i in 3:
			U.box(n, Vector3(0.09, 0.007, 0.24), Vector3(0.12 * (1 if i % 2 else -1), 0.002, -0.3 + i * 0.3), U.mat(Color(0.24, 0.16, 0.08), 0.9), Vector3(0, rng.randf_range(-0.3, 0.3), 0))
	U.bake(n, [], false)


## Kadife berjer.
static func _armchair(car: Node3D, at: Vector3, velvet: Material) -> void:
	var gold := U.mat(BRASS, 0.35, 0.85)
	U.box(car, Vector3(0.62, 0.2, 0.58), at + Vector3(0, 0.4, 0), velvet)
	U.box(car, Vector3(0.62, 0.85, 0.13), at + Vector3(0, 0.85, 0.32), velvet, Vector3(0.08, 0, 0))
	U.cyl(car, 0.31, 0.13, at + Vector3(0, 1.26, 0.35), velvet, Vector3(PI / 2 + 0.08, 0, 0), -1.0, 18)
	for x: float in [-0.35, 0.35]:
		U.box(car, Vector3(0.12, 0.42, 0.56), at + Vector3(x, 0.5, 0.02), velvet)
		U.cyl(car, 0.075, 0.58, at + Vector3(x, 0.72, 0.02), velvet, Vector3(PI / 2, 0, 0), -1.0, 12)
		U.cyl(car, 0.05, 0.02, at + Vector3(x, 0.72, -0.28), gold, Vector3(PI / 2, 0, 0), -1.0, 12)
		for z: float in [-0.22, 0.28]:
			U.cyl(car, 0.03, 0.3, at + Vector3(x * 0.8, 0.15, z), gold, Vector3.ZERO, 0.045, 8)


static func _side_table(car: Node3D, at: Vector3) -> void:
	var gold := U.mat(BRASS, 0.35, 0.85)
	U.cyl(car, 0.2, 0.03, at + Vector3(0, 0.66, 0), U.mat(Color(0.93, 0.92, 0.9), 0.2))
	U.cyl(car, 0.21, 0.015, at + Vector3(0, 0.645, 0), gold)
	U.cyl(car, 0.025, 0.62, at + Vector3(0, 0.32, 0), gold)
	U.cyl(car, 0.13, 0.02, at + Vector3(0, 0.02, 0), gold)
	U.cyl(car, 0.035, 0.05, at + Vector3(0.07, 0.7, 0.03), gold)
	U.sphere(car, 0.055, at + Vector3(0.07, 0.77, 0.03), U.glow(Color(1.0, 0.78, 0.42), 1.6))


## VIP salonu: sekiz berjer, sehpalar, perdeler, avizeler.
static func _rich_seats(train, car: Node3D, number: int) -> void:
	var velvet := U.mat(Color(0.52, 0.06, 0.12), 0.95)
	var gold := U.mat(BRASS, 0.35, 0.85)
	var drape := U.mat(Color(0.42, 0.04, 0.09), 1.0)
	for side: float in [-1.0, 1.0]:
		for i in 9:      # perdeler
			for dz: float in [-0.13, 0.13]:
				U.box(car, Vector3(0.05, 1.02, 0.1), Vector3(1.39 * side, FLOOR + 1.36, -5.36 + i * 1.34 + dz), drape)
				U.box(car, Vector3(0.06, 0.03, 0.11), Vector3(1.385 * side, FLOOR + 1.12, -5.36 + i * 1.34 + dz), gold)
		U.cyl(car, 0.018, 10.8, Vector3(1.37 * side, FLOOR + 1.9, 0), gold, Vector3(PI / 2, 0, 0), -1.0, 8)
		for i in 8:      # duvar panoları
			U.box(car, Vector3(0.012, 0.6, 1.1), Vector3(1.425 * side, FLOOR + 0.42, -4.69 + i * 1.34), U.mat(Color(0.47, 0.24, 0.12), 0.3))
		U.label(car, "VIP SALON", Vector3(1.56 * side, FLOOR + 0.28, 0), 0.013, Vector3(0, PI / 2 * side, 0), BRASS)
		U.box(car, Vector3(0.02, 0.04, 10.8), Vector3(1.52 * side, FLOOR - 0.02, 0), gold)
	for i in 4:
		var z := -3.75 + i * 2.35
		for side: float in [-1.0, 1.0]:
			_armchair(car, Vector3(0.98 * side, FLOOR, z), velvet)
			_side_table(car, Vector3(1.12 * side, FLOOR, z - 1.12))
			train.seats.append({"car": car, "car_no": number, "row": i + 1, "pos": Vector3(0.98 * side, FLOOR, z), "person": null,
					"table": Vector3(1.05 * side, FLOOR + 0.675, z - 1.12), "fixed": true})
	for z: float in [-3.3, 3.3]:
		_chandelier(car, Vector3(0, FLOOR + 2.3, z))


## VIP salonunun üstündeki yataklı kat. Zemini DECK'te; merdiven boşluğu sağ arkada.
static func _deck(train, car: Node3D, outer: Material, inner: Material) -> void:
	var brass := U.mat(BRASS, 0.35, 0.85)
	var wood := U.mat(Color(0.3, 0.15, 0.07), 0.4)
	var rug := U.mat(Color(0.4, 0.05, 0.09), 1.0)
	var drape := U.mat(Color(0.42, 0.04, 0.09), 1.0)
	var half := WAGON_LENGTH / 2.0 - 0.15
	var from := LADDER_Z - 0.5
	var to := LADDER_Z + 0.5
	# Salondan görünen merdiven
	var steps: Node3D = train.add_kit(U.node(car), "yatak")
	for z: float in [-0.24, 0.24]:
		U.box(steps, Vector3(0.05, 3.55, 0.05), Vector3(1.02, FLOOR + 1.72, LADDER_Z + z), brass, Vector3(0, 0, -0.2))
	for i in 11:
		var y := 0.18 + i * 0.27
		U.box(steps, Vector3(0.13, 0.035, 0.48), Vector3(0.7 + y * 0.2, FLOOR + y, LADDER_Z), wood)
	var low := _interact(train, car, Vector3(0.95, FLOOR + 1.35, LADDER_Z), 0.5, "ladder")
	low["needs"] = "yatak"

	var deck := U.node(car)
	train.deck = deck
	var base := DECK - 0.15
	U.box(deck, Vector3(3.0, 0.28, from + half), Vector3(0, base, (from - half) / 2.0), wood)
	U.box(deck, Vector3(2.0, 0.28, to - from), Vector3(-0.5, base, LADDER_Z), wood)
	U.box(deck, Vector3(0.1, 0.28, to - from), Vector3(1.45, base, LADDER_Z), wood)
	U.box(deck, Vector3(3.0, 0.28, half - to), Vector3(0, base, (to + half) / 2.0), wood)
	U.box(deck, Vector3(2.96, 0.02, from + half), Vector3(0, base - 0.145, (from - half) / 2.0), inner)
	U.box(deck, Vector3(0.95, 0.012, half * 2.0 - 0.2), Vector3(0, DECK, 0), rug)
	for side: float in [-1.0, 1.0]:
		U.box(deck, Vector3(0.05, 1.03, half * 2.0), Vector3(1.49 * side, DECK + 0.235, 0), outer)
		U.box(deck, Vector3(0.03, 0.75, half * 2.0), Vector3(1.45 * side, DECK + 0.375, 0), inner)
		_glass(deck, Vector3(0.015, 0.8, half * 2.0), Vector3(1.47 * side, DECK + 1.15, 0))
		U.box(deck, Vector3(0.05, 0.5, half * 2.0), Vector3(1.49 * side, DECK + 1.8, 0), outer)
		U.box(deck, Vector3(0.03, 0.5, half * 2.0), Vector3(1.45 * side, DECK + 1.8, 0), inner)
		U.box(deck, Vector3(0.02, 0.05, half * 2.0), Vector3(1.525 * side, DECK + 0.62, 0), brass)
		U.box(deck, Vector3(0.02, 0.04, half * 2.0), Vector3(1.525 * side, DECK - 0.24, 0), brass)
		U.label(deck, "YATAKLI VAGON", Vector3(1.56 * side, DECK + 0.32, 0), 0.012, Vector3(0, PI / 2 * side, 0), BRASS)
		for i in 9:
			U.box(deck, Vector3(0.08, 0.82, 0.2), Vector3(1.47 * side, DECK + 1.15, -half + 0.1 + i * (half * 2.0 - 0.2) / 8.0), outer)
	for end: float in [-1.0, 1.0]:
		U.box(deck, Vector3(3.02, 2.35, 0.08), Vector3(0, DECK + 0.89, half * end), outer)
		U.box(deck, Vector3(2.9, 2.0, 0.02), Vector3(0, DECK + 1.02, (half - 0.05) * end), inner)
	var roof := U.mat(Color(0.2, 0.2, 0.22))
	U.box(deck, Vector3(3.15, 0.1, half * 2.0 + 0.15), Vector3(0, DECK + 2.09, 0), roof)
	U.box(deck, Vector3(1.8, 0.16, half * 2.0 - 0.4), Vector3(0, DECK + 2.21, 0), roof)
	U.box(deck, Vector3(2.96, 0.02, half * 2.0 - 0.1), Vector3(0, DECK + 2.03, 0), U.mat(CREAM))
	for z: float in [-3.1, 2.6]:
		_lamp(train, deck, Vector3(0, DECK + 1.68, z), 0.8, 4.2, "v3")
	# Merdiven boşluğunun korkuluğu
	for z: float in [from, to]:
		U.box(deck, Vector3(0.9, 0.04, 0.04), Vector3(0.98, DECK + 0.85, z), brass)
		for x: float in [0.55, 0.98, 1.4]:
			U.box(deck, Vector3(0.035, 0.85, 0.035), Vector3(x, DECK + 0.42, z), brass)
	var high := _interact(train, deck, Vector3(0.85, DECK + 0.25, LADDER_Z), 0.5, "ladder")
	high["needs"] = "yatak"
	high["deck"] = true
	# Yataklar: ahşap karyola, bölmeler, perdeler
	for i in BEDS.size():
		var at: Vector2 = BEDS[i]
		var side := signf(at.x)
		var n := U.node(deck, Vector3(at.x, DECK, at.y))
		U.box(n, Vector3(0.88, 0.2, 2.06), Vector3(0, 0.22, 0), wood)
		for z: float in [-1.02, 1.02]:
			U.box(n, Vector3(0.88, 0.62 if z < 0.0 else 0.95, 0.06), Vector3(0, 0.31 if z < 0.0 else 0.47, z), wood)
			for x: float in [-0.42, 0.42]:
				U.sphere(n, 0.045, Vector3(x, 0.66 if z < 0.0 else 0.99, z), brass)
		U.box(n, Vector3(0.9, 1.75, 0.04), Vector3(0.0, 0.87, 1.13), inner)
		U.box(n, Vector3(0.05, 1.5, 0.22), Vector3(-0.42 * side, 1.05, 1.0), drape)
		U.box(n, Vector3(0.05, 1.5, 0.22), Vector3(-0.42 * side, 1.05, -1.0), drape)
		U.cyl(n, 0.012, 2.2, Vector3(-0.42 * side, 1.8, 0), brass, Vector3(PI / 2, 0, 0), -1.0, 6)
		U.sphere(n, 0.05, Vector3(0.36 * side, 1.35, 1.04), U.glow(Color(1.0, 0.78, 0.42), 1.4))
		var white := U.mat(Color(0.93, 0.92, 0.88), 1.0)
		var warm := U.mat(Color(0.45, 0.07, 0.12), 1.0)
		var stained := U.mat(Color(0.7, 0.66, 0.55), 1.0)
		var ticking := U.mat(Color(0.72, 0.68, 0.58), 1.0)
		var looks := {}
		for id: String in ["hazir", "dolu", "kirli", "bos"]:
			looks[id] = U.node(n)
			U.box(looks[id], Vector3(0.8, 0.16, 1.94), Vector3(0, 0.4, 0), ticking if id == "bos" else (stained if id == "kirli" else white))
		for k in 6:      # çizgili döşek
			U.box(looks["bos"], Vector3(0.03, 0.005, 1.94), Vector3(-0.33 + k * 0.132, 0.482, 0), U.mat(Color(0.25, 0.32, 0.45), 1.0))
		U.box(looks["bos"], Vector3(0.5, 0.1, 0.3), Vector3(0, 0.53, 0.76), ticking)
		for id: String in ["hazir", "dolu"]:
			U.sphere(looks[id], 0.2, Vector3(0, 0.52, 0.78), white).scale = Vector3(1.45, 0.42, 0.85)
		U.box(looks["hazir"], Vector3(0.84, 0.06, 1.3), Vector3(0, 0.5, -0.32), warm)
		U.box(looks["hazir"], Vector3(0.85, 0.065, 0.2), Vector3(0, 0.505, 0.33), white)
		U.box(looks["dolu"], Vector3(0.84, 0.3, 1.42), Vector3(0, 0.6, -0.26), warm)
		U.box(looks["dolu"], Vector3(0.5, 0.2, 0.34), Vector3(0, 0.78, -0.82), warm)      # ayakların tümseği
		U.box(looks["dolu"], Vector3(0.85, 0.305, 0.14), Vector3(0, 0.6, 0.47), white)
		U.sphere(looks["kirli"], 0.2, Vector3(0.12, 0.52, 0.7), stained).scale = Vector3(1.3, 0.42, 0.9)
		for k in 7:      # buruşuk çarşaf ve battaniye
			U.box(looks["kirli"], Vector3(0.5, 0.05, 0.16), Vector3(0.1 * sin(k * 2.1), 0.5, -0.8 + k * 0.17), stained if k % 2 else warm, Vector3(0.2 * sin(k * 1.7), 0.5 * cos(k * 2.3), 0.15 * sin(k)))
		for id: String in looks:
			U.bake(looks[id])
			looks[id].visible = id == "hazir"
		train.bed_nodes.append(looks)
		var entry := _interact(train, n, Vector3(-0.12 * side, 0.6, 0), 0.75, "bed")
		entry["index"] = i
		entry["needs"] = "yatak"
		entry["deck"] = true
	# Arka taraf: iki berjer, çarşaf dolabı, lavabo, ayna
	var velvet := U.mat(Color(0.1, 0.2, 0.32), 0.95)
	_armchair(deck, Vector3(0.98, DECK, 2.5), velvet)
	_side_table(deck, Vector3(1.12, DECK, 1.85))
	U.box(deck, Vector3(0.5, 1.6, 1.0), Vector3(-1.18, DECK + 0.8, 2.3), wood)
	for z: float in [2.06, 2.54]:
		U.box(deck, Vector3(0.02, 1.45, 0.44), Vector3(-0.92, DECK + 0.82, z), inner)
		U.sphere(deck, 0.025, Vector3(-0.9, DECK + 0.8, z + (0.17 if z < 2.3 else -0.17)), brass)
	U.box(deck, Vector3(0.5, 0.06, 0.8), Vector3(-1.18, DECK + 0.8, 3.7), U.mat(Color(0.93, 0.92, 0.9), 0.2))
	U.box(deck, Vector3(0.44, 0.76, 0.72), Vector3(-1.2, DECK + 0.4, 3.7), wood)
	U.sphere(deck, 0.17, Vector3(-1.14, DECK + 0.86, 3.7), U.mat(Color(0.95, 0.95, 0.95), 0.1)).scale = Vector3(1, 0.4, 1.2)
	U.cyl(deck, 0.27, 0.03, Vector3(-1.4, DECK + 1.35, 3.7), brass, Vector3(0, 0, PI / 2), -1.0, 20)
	U.cyl(deck, 0.24, 0.035, Vector3(-1.395, DECK + 1.35, 3.7), U.mat(Color(0.65, 0.72, 0.78), 0.05, 0.9), Vector3(0, 0, PI / 2), -1.0, 20)
	var middle: float = train._car_center(car)
	train.deck_walk.append(Rect2(-0.52, middle - half + 0.1, 1.04, half * 2.0 - 0.2))
	train.deck_walk.append(Rect2(-1.3, middle + to + 0.1, 2.6, half - to - 0.2))


## Depodaki kollu çamaşır teknesi.
static func _washer(train, car: Node3D, at: Vector3) -> void:
	var n: Node3D = train.add_kit(U.node(car, at), "camasir")
	var plank := U.mat(Color(0.5, 0.33, 0.18), 0.85)
	var iron := U.mat(IRON, 0.5, 0.5)
	var brass := U.mat(BRASS, 0.35, 0.85)
	for i in 14:      # fıçı tahtaları
		var a := TAU * i / 14.0
		U.box(n, Vector3(0.035, 0.52, 0.15), Vector3(cos(a) * 0.3, 0.52, sin(a) * 0.3), plank, Vector3(0, -a, 0))
	for y: float in [0.36, 0.7]:
		U.cyl(n, 0.325, 0.035, Vector3(0, y, 0), iron)
	U.cyl(n, 0.28, 0.03, Vector3(0, 0.66, 0), U.mat(Color(0.7, 0.82, 0.9), 0.1))
	for i in 9:
		U.sphere(n, 0.045 + 0.012 * (i % 3), Vector3(cos(i * 2.4) * 0.17, 0.69, sin(i * 2.4) * 0.17), U.mat(Color(0.95, 0.97, 1.0), 0.3))
	for i in 3:
		var a := TAU * i / 3.0
		U.box(n, Vector3(0.05, 0.3, 0.05), Vector3(cos(a) * 0.25, 0.14, sin(a) * 0.25), plank)
	U.box(n, Vector3(0.07, 0.75, 0.07), Vector3(-0.2, 1.05, -0.36), plank)      # sıkma merdaneleri
	U.box(n, Vector3(0.07, 0.75, 0.07), Vector3(-0.2, 1.05, 0.36), plank)
	for y: float in [1.18, 1.32]:
		U.cyl(n, 0.06, 0.66, Vector3(-0.2, y, 0), U.mat(Color(0.86, 0.8, 0.68), 0.7), Vector3(PI / 2, 0, 0))
	U.cyl(n, 0.16, 0.025, Vector3(-0.2, 1.32, 0.43), iron, Vector3(PI / 2, 0, 0), -1.0, 16)
	U.cyl(n, 0.018, 0.12, Vector3(-0.1, 1.42, 0.49), brass, Vector3(PI / 2, 0, 0), -1.0, 8)
	U.box(n, Vector3(0.04, 0.5, 0.3), Vector3(0.12, 0.88, 0.02), U.mat(Color(0.62, 0.65, 0.68), 0.35, 0.7), Vector3(0, 0, -0.35))      # tahta rende
	U.label(n, "ÇAMAŞIR", Vector3(-0.32, 1.62, 0), 0.0024, Vector3(0, PI / 2, 0), CREAM)
	var entry := _interact(train, car, at + Vector3(0.1, 0.85, 0), 0.45, "washer")
	entry["needs"] = "camasir"


static func _chandelier(car: Node3D, at: Vector3) -> void:
	var gold := U.mat(BRASS, 0.35, 0.85)
	var crystal := U.glow(Color(1.0, 0.88, 0.62), 1.3)
	U.cyl(car, 0.012, 0.16, at + Vector3(0, 0.08, 0), gold, Vector3.ZERO, -1.0, 6)
	U.cyl(car, 0.2, 0.025, at, gold)
	for i in 8:
		var a := TAU * i / 8.0
		U.sphere(car, 0.028, at + Vector3(cos(a) * 0.19, 0.035, sin(a) * 0.19), crystal)
		U.cyl(car, 0.012, 0.06, at + Vector3(cos(a) * 0.15, -0.04, sin(a) * 0.15), crystal, Vector3.ZERO, 0.004, 6)


# ---------------------------------------------------------------- bar vagonu

## Şişe rafı: beş şişe ve altında adı, adedi.
static func _bottles(train, car: Node3D, id: String, at: Vector3) -> void:
	var node: Node3D = U.node(car)
	var models: Array = []
	for i in 5:
		models.append(Goods.make(node, id, at + Vector3(0, 0, -0.3 + i * 0.15) if id != "s_limon" else at + Vector3(0, 0, -0.32 + i * 0.16)))
	U.box(node, Vector3(0.012, 0.075, 0.72), at + Vector3(0.115, -0.045, 0), U.mat(Color(0.12, 0.08, 0.05), 0.5))
	U.label(node, UI_NAME.get(id, ""), at + Vector3(0.123, -0.045, 0.12), 0.0014, Vector3(0, PI / 2, 0), CREAM)
	var count := U.label(node, "", at + Vector3(0.123, -0.045, -0.24), 0.0018, Vector3(0, PI / 2, 0), CREAM)
	train.shelf[id] = {"label": count, "models": models, "side": -1.0, "z": at.z, "pale": true}


const UI_NAME := {"s_raki": "RAKI", "s_konyak": "KONYAK", "s_viski": "VİSKİ", "s_cin": "CİN", "s_vermut": "VERMUT", "s_sampanya": "ŞAMPANYA", "s_limon": "LİMON"}


static func build_bar(train, car: Node3D, front_group: String, rear_group: String) -> void:
	var outer := U.mat(Color(0.05, 0.09, 0.16), 0.25, 0.3)
	var inner := U.mat(Color(0.32, 0.15, 0.08), 0.35)
	var gold := U.mat(BRASS, 0.35, 0.85)
	var velvet := U.mat(Color(0.08, 0.28, 0.2), 0.95)
	var drape := U.mat(Color(0.07, 0.24, 0.17), 1.0)
	var length := BAR_LENGTH
	var half := length / 2.0
	var door_z := 4.55
	var edge := DOOR_WIDTH / 2.0
	var info: Dictionary = train.cars.filter(func(c): return c["node"] == car)[0]
	info["no"] = 4
	info["doors"] = [door_z]
	info["rich"] = true
	U.box(car, Vector3(2.7, 0.35, length - 0.2), Vector3(0, FLOOR - 0.28, 0), U.mat(BLACK))
	U.box(car, Vector3(3.0, 0.1, length), Vector3(0, FLOOR - 0.05, 0), U.mat(Color(0.3, 0.17, 0.09)))
	for i in 18:      # damalı zemin
		for k in 4:
			if (i + k) % 2 == 0:
				U.box(car, Vector3(0.6, 0.01, 0.6), Vector3(-0.9 + k * 0.6, FLOOR + 0.006, -5.1 + i * 0.6), U.mat(Color(0.85, 0.8, 0.7), 0.3))
	for side: float in [-1.0, 1.0]:
		for part: Vector2 in ([Vector2(-half, half)] if side < 0.0 else [Vector2(-half, door_z - edge), Vector2(door_z + edge, half)]):
			var size := part.y - part.x
			var mid := (part.x + part.y) / 2.0
			U.box(car, Vector3(0.04, 1.3, size), Vector3(1.49 * side, FLOOR + 0.3, mid), outer)
			U.box(car, Vector3(0.04, 0.95, size), Vector3(1.45 * side, FLOOR + 0.475, mid), inner)
			_glass(car, Vector3(0.015, 1.0, size), Vector3(1.47 * side, FLOOR + 1.42, mid))
			var posts := maxi(int(size / 1.6), 1)
			for i in posts + 1:
				var z := part.x + 0.08 + (size - 0.16) * i / posts
				U.box(car, Vector3(0.08, 1.05, 0.16), Vector3(1.47 * side, FLOOR + 1.42, z), outer)
				U.box(car, Vector3(0.05, 1.0, 0.24), Vector3(1.39 * side, FLOOR + 1.42, z), drape)
		U.box(car, Vector3(0.04, 0.58, length), Vector3(1.49 * side, FLOOR + 2.18, 0), outer)
		U.box(car, Vector3(0.04, 0.58, length), Vector3(1.45 * side, FLOOR + 2.18, 0), inner)
		U.box(car, Vector3(0.02, 0.05, length), Vector3(1.52 * side, FLOOR + 0.9, 0), gold)
		U.label(car, "BAR", Vector3(1.56 * side, FLOOR + 0.42, -0.6), 0.018, Vector3(0, PI / 2 * side, 0), BRASS)
	_side_door(train, car, 1.0, door_z, U.mat(Color(0.08, 0.14, 0.24), 0.3, 0.3))
	_end_walls(car, half, outer)
	_porch(train, car, half, -1.0)
	_rear(train, car, half)
	var door_paint := U.mat(Color(0.04, 0.07, 0.13), 0.3, 0.3)
	_end_door(train, car, -half + 0.11, door_paint, front_group, true)
	_end_door(train, car, half - 0.11, door_paint, rear_group, true)
	var roof := U.mat(Color(0.2, 0.2, 0.22))
	U.box(car, Vector3(3.15, 0.1, length + 0.1), Vector3(0, FLOOR + 2.5, 0), roof)
	U.box(car, Vector3(1.8, 0.2, length - 0.5), Vector3(0, FLOOR + 2.65, 0), roof)
	U.box(car, Vector3(3.0, 0.02, length - 0.1), Vector3(0, FLOOR + 2.44, 0), inner)
	for z: float in [-2.8, 2.8]:
		_lamp(train, car, Vector3(0, FLOOR + 2.1, z), 0.95, 5.0, "v4")
		_chandelier(car, Vector3(0, FLOOR + 2.24, z * 0.5))
	# Tezgâh
	var marble := U.mat(Color(0.9, 0.88, 0.85), 0.15, 0.05)
	U.box(car, Vector3(0.42, 0.95, 4.9), Vector3(-0.94, FLOOR + 0.475, -1.6), inner)
	U.box(car, Vector3(0.6, 0.06, 5.0), Vector3(-0.96, FLOOR + 0.98, -1.6), marble)
	U.box(car, Vector3(0.02, 0.04, 5.0), Vector3(-0.655, FLOOR + 0.95, -1.6), gold)
	U.cyl(car, 0.022, 4.8, Vector3(-0.66, FLOOR + 0.18, -1.6), gold, Vector3(PI / 2, 0, 0), -1.0, 8)
	for i in 8:
		U.box(car, Vector3(0.015, 0.62, 0.46), Vector3(-0.725, FLOOR + 0.52, -3.7 + i * 0.6), U.mat(Color(0.45, 0.22, 0.11), 0.3))
	# Aynalı raf
	U.box(car, Vector3(0.05, 1.15, 5.0), Vector3(-1.4, FLOOR + 1.62, -1.6), inner)
	U.box(car, Vector3(0.012, 1.0, 4.8), Vector3(-1.37, FLOOR + 1.64, -1.6), U.mat(Color(0.55, 0.62, 0.68), 0.05, 0.9))
	for y: float in [1.28, 1.72]:
		U.box(car, Vector3(0.24, 0.025, 4.9), Vector3(-1.26, FLOOR + y - 0.012, -1.6), gold)
	var order := ["s_raki", "s_konyak", "s_viski", "s_cin", "s_vermut", "s_sampanya", "s_limon"]
	for i in order.size():
		_bottles(train, car, order[i], Vector3(-1.24, FLOOR + (1.28 if i < 4 else 1.72), -3.5 + (i % 4) * 1.2 + (0.0 if i < 4 else 0.6)))
	# Tezgâhın üstü: çalkalayıcı, buz kovası, kadehler
	var steel := U.mat(Color(0.75, 0.76, 0.8), 0.15, 0.9)
	U.cyl(car, 0.05, 0.16, Vector3(-0.86, FLOOR + 1.09, -1.2), steel, Vector3.ZERO, 0.04)
	U.cyl(car, 0.038, 0.06, Vector3(-0.86, FLOOR + 1.2, -1.2), steel, Vector3.ZERO, 0.02)
	U.cyl(car, 0.1, 0.16, Vector3(-0.9, FLOOR + 1.09, -2.2), steel, Vector3.ZERO, 0.12)
	for i in 5:
		U.box(car, Vector3(0.05, 0.05, 0.05), Vector3(-0.9 + 0.04 * (i % 3 - 1), FLOOR + 1.18, -2.2 + 0.05 * (i % 2)), U.mat(Color(0.85, 0.93, 0.98), 0.05), Vector3(i, i * 0.7, 0))
	for i in 3:
		Goods.make(car, ["k_martini", "k_kokteyl", "k_konyak"][i], Vector3(-0.9, FLOOR + 1.01, -3.6 + i * 0.22))
	U.label(car, "BAR", Vector3(-0.71, FLOOR + 0.72, -1.4), 0.005, Vector3(0, PI / 2, 0), BRASS)
	_interact(train, car, Vector3(-0.86, FLOOR + 1.1, -1.2), 0.55, "bar")
	_interact(train, car, Vector3(-0.95, FLOOR + 1.35, -2.7), 0.6, "bar")
	_interact(train, car, Vector3(-0.95, FLOOR + 1.35, 0.1), 0.6, "bar")
	# Piyano
	var ebony := U.mat(Color(0.03, 0.025, 0.03), 0.15, 0.2)
	U.box(car, Vector3(0.4, 1.2, 1.45), Vector3(-1.2, FLOOR + 0.6, 2.55), ebony)
	U.box(car, Vector3(0.24, 0.06, 1.4), Vector3(-0.92, FLOOR + 0.72, 2.55), ebony)
	U.box(car, Vector3(0.17, 0.02, 1.26), Vector3(-0.91, FLOOR + 0.755, 2.55), U.mat(Color(0.95, 0.94, 0.9), 0.3))
	for i in 17:
		if not i % 7 in [2, 6]:
			U.box(car, Vector3(0.1, 0.02, 0.03), Vector3(-0.95, FLOOR + 0.77, 1.97 + i * 0.072), ebony)
	U.box(car, Vector3(0.02, 0.24, 0.34), Vector3(-0.99, FLOOR + 1.02, 2.55), U.mat(Color(0.95, 0.92, 0.82)), Vector3(0, 0, 0.2))
	# Koltuklar
	for i in 4:
		var z := -3.6 + i * 2.1
		_armchair(car, Vector3(0.98, FLOOR, z), velvet)
		_side_table(car, Vector3(1.14, FLOOR, z - 1.05))
		train.seats.append({"car": car, "car_no": 4, "row": i + 1, "pos": Vector3(0.98, FLOOR, z), "person": null,
				"table": Vector3(1.07, FLOOR + 0.675, z - 1.05), "fixed": true})
	_megaphone(train, car, half)
	for z: float in [-3.5, 3.5]:
		_bogie(train, car, z)
	train.add_walk(car, -0.6, 0.55, -half + 0.08, half - 0.08)
	train.add_walk(car, -1.4, 1.42, 4.1, half - 0.1)
	train.add_walk(car, -0.48, 0.48, -half, half)


# ---------------------------------------------------------------- yük vagonu

## Üstü açık yük vagonu: ortada geçit, iki yanda yük.
static func build_flat(train, car: Node3D) -> void:
	var half := FLAT_LENGTH / 2.0
	var iron := U.mat(IRON, 0.5, 0.5)
	var plank := U.mat(Color(0.42, 0.29, 0.17), 0.95)
	U.box(car, Vector3(2.7, 0.35, FLAT_LENGTH - 0.2), Vector3(0, FLOOR - 0.28, 0), U.mat(BLACK))
	U.box(car, Vector3(3.0, 0.1, FLAT_LENGTH), Vector3(0, FLOOR - 0.05, 0), plank)
	for i in 16:
		U.box(car, Vector3(2.96, 0.012, 0.02), Vector3(0, FLOOR + 0.004, -4.7 + i * 0.63), U.mat(Color(0.2, 0.13, 0.08)))
	for side: float in [-1.0, 1.0]:
		U.box(car, Vector3(0.05, 0.4, FLAT_LENGTH), Vector3(1.48 * side, FLOOR + 0.2, 0), U.mat(Color(0.3, 0.33, 0.24), 0.7))
		for i in 7:
			U.box(car, Vector3(0.08, 1.75, 0.09), Vector3(1.49 * side, FLOOR + 0.87, -4.6 + i * 1.53), iron)
		U.label(car, "YÜK", Vector3(1.52 * side, FLOOR + 0.2, -0.1), 0.009, Vector3(0, PI / 2 * side, 0), CREAM)
	for x: float in [-0.52, 0.52]:      # geçidin kenarları
		U.box(car, Vector3(0.04, 0.05, FLAT_LENGTH - 0.3), Vector3(x, FLOOR + 0.03, 0), iron)
	_porch(train, car, half, -1.0)
	_rear(train, car, half)
	for z: float in [-3.0, 3.0]:
		_bogie(train, car, z)
	train.cargo_node = U.node(car)
	train.add_walk(car, -1.4, 1.4, -half + 0.05, half - 0.05)
	train.add_walk(car, -0.48, 0.48, -half, half)


const CHUNKS := 3                # yük kaç parçada kaldırılır
const CHUNK := 2.92              # bir parçanın vagon boyunca uzunluğu


## Yükün bir parçası (k. bölüm): vagonun iki yanını doldurur, üst üste dört sıra; ortası geçit.
static func cargo_chunk(n: Node3D, kind: String, k: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = k * 13 + kind.length()
	var rope := U.mat(Color(0.62, 0.52, 0.34), 1.0)
	var iron := U.mat(IRON, 0.5, 0.5)
	var from := (k - CHUNKS / 2.0) * CHUNK + 0.03
	var size := CHUNK - 0.06
	var mid := from + size / 2.0
	var top := 2.1      # yığının boyu (halat üstünden geçer)
	for side: float in [-1.0, 1.0]:
		var x := 1.0 * side      # yığının ortası; 0.58–1.42 arası dolu
		U.box(n, Vector3(0.86, 0.06, size), Vector3(x, FLOOR + 0.03, mid), U.mat(Color(0.35, 0.24, 0.14), 0.95))
		for layer in 4:
			match kind:
				"cuval":
					for z in 4:
						for a in 2:
							var sack := U.sphere(n, 0.25, Vector3(x - 0.21 + a * 0.42, FLOOR + 0.24 + layer * 0.43, from + 0.36 + z * 0.71 + (0.05 if layer % 2 else -0.05)),
									U.mat(Color(0.8, 0.72, 0.54).darkened(rng.randf() * 0.22), 1.0))
							sack.scale = Vector3(0.88, 1.0, 1.5)
					top = 1.8
				"kereste":
					for a in 3:
						for b in 2:
							U.cyl(n, 0.135, size - rng.randf() * 0.12, Vector3(x - 0.28 + a * 0.28 , FLOOR + 0.2 + (layer * 2 + b) * 0.255, mid), U.mat(Color(0.52, 0.34, 0.18).darkened(rng.randf() * 0.25), 0.95), Vector3(PI / 2, 0, 0), -1.0, 10)
							for end: float in [-1.0, 1.0]:      # kesik uçlar açık renk
								U.cyl(n, 0.11, 0.01, Vector3(x - 0.28 + a * 0.28, FLOOR + 0.2 + (layer * 2 + b) * 0.255, mid + end * (size / 2.0 + 0.001)), U.mat(Color(0.82, 0.62, 0.38), 0.9), Vector3(PI / 2, 0, 0), -1.0, 10)
					top = 2.15
				"fici":
					for z in 4:      # yatık varil
						var at := Vector3(x, FLOOR + 0.34 + layer * 0.55, from + 0.36 + z * 0.71)
						U.cyl(n, 0.3, 0.8, at, U.mat(Color(0.44, 0.27, 0.13).darkened(rng.randf() * 0.2), 0.7), Vector3(0, 0, PI / 2), -1.0, 14)
						for e: float in [-0.27, 0.0, 0.27]:
							U.cyl(n, 0.31, 0.04, at + Vector3(e, 0, 0), iron, Vector3(0, 0, PI / 2), -1.0, 14)
					top = 2.35
				"sandik":
					for z in 3:
						var at := Vector3(x, FLOOR + 0.33 + layer * 0.52, from + 0.48 + z * 0.95)
						var paint := U.mat(Color(0.35, 0.38, 0.22).darkened(rng.randf() * 0.2), 0.9)
						U.box(n, Vector3(0.82, 0.5, 0.92), at, paint)
						for e: float in [-0.34, 0.34]:
							U.box(n, Vector3(0.85, 0.52, 0.07), at + Vector3(0, 0, e), U.mat(Color(0.22, 0.24, 0.13), 0.9))
						for s: float in [-1.0, 1.0]:
							U.box(n, Vector3(0.01, 0.12, 0.3), at + Vector3(0.421 * s, 0.05, 0), U.mat(Color(0.85, 0.8, 0.55), 0.9))
					top = 2.14
				"cam":
					for z in 4:
						var at := Vector3(x, FLOOR + 0.33 + layer * 0.52, from + 0.36 + z * 0.71)
						U.box(n, Vector3(0.8, 0.5, 0.66), at, U.mat(Color(0.7, 0.54, 0.34).darkened(rng.randf() * 0.2), 1.0))
						U.box(n, Vector3(0.82, 0.09, 0.68), at + Vector3(0, 0.02, 0), U.mat(Color(0.75, 0.1, 0.06), 0.8))
					top = 2.14
				"makine":
					for z in 2:
						var at := Vector3(x, FLOOR + 0.06 + layer * 0.55, from + 0.75 + z * 1.4)
						for e: float in [-0.5, 0.5]:
							U.box(n, Vector3(0.84, 0.1, 0.12), at + Vector3(0, 0.05, e), U.mat(Color(0.4, 0.25, 0.13), 0.9))
						if (z + layer) % 2 == 0:
							U.cyl(n, 0.22, 1.24, at + Vector3(-0.2, 0.32, 0), U.mat(STEEL, 0.35, 0.8), Vector3(PI / 2, 0, 0), -1.0, 16)
							U.cyl(n, 0.22, 1.24, at + Vector3(0.21, 0.32, 0), U.mat(STEEL.darkened(0.25), 0.35, 0.8), Vector3(PI / 2, 0, 0), -1.0, 16)
						else:
							U.box(n, Vector3(0.8, 0.43, 1.2), at + Vector3(0, 0.32, 0), U.mat(Color(0.16, 0.26, 0.2), 0.5, 0.5))
							for e: float in [-0.35, 0.0, 0.35]:
								U.cyl(n, 0.15, 0.84, at + Vector3(0, 0.33, e), U.mat(BRASS, 0.35, 0.85), Vector3(0, 0, PI / 2), -1.0, 14)
					top = 2.3
				"balya":
					for z in 3:
						var at := Vector3(x, FLOOR + 0.33 + layer * 0.52, from + 0.48 + z * 0.95)
						U.box(n, Vector3(0.82, 0.5, 0.9), at, U.mat(Color(0.93, 0.91, 0.85).darkened(rng.randf() * 0.16), 1.0), Vector3(0, rng.randf_range(-0.03, 0.03), 0))
						for e: float in [-0.25, 0.25]:
							U.box(n, Vector3(0.84, 0.52, 0.04), at + Vector3(0, 0, e), rope)
					top = 2.14
		for z: float in [0.22, 0.78]:      # yığını saran halatlar
			var at := from + size * z
			U.box(n, Vector3(0.88, 0.03, 0.05), Vector3(x, FLOOR + top + 0.02, at), rope)
			for e: float in [-0.44, 0.44]:
				U.box(n, Vector3(0.03, top, 0.05), Vector3(x + e, FLOOR + top / 2.0, at), rope)


# ---------------------------------------------------------------- valiz vagonu

## Raflardaki valiz yerleri: solda 3 kat x 6, sağda kapının iki yanında 3 kat x 2'şer.
static func bag_places() -> Array:
	var list: Array = []
	for y: float in [0.86, 0.2, 1.52]:
		for i in 6:
			list.append(Vector3(-1.1, FLOOR + y, -3.7 + i * 1.48))
		for z: float in [-3.7, -2.2, 2.2, 3.7]:
			list.append(Vector3(1.1, FLOOR + y, z))
	return list


static func build_luggage(train, car: Node3D, front_group: String, rear_group: String) -> void:
	var outer := U.mat(Color(0.3, 0.33, 0.2), 0.7, 0.1)
	var plank := U.mat(Color(0.2, 0.23, 0.13), 0.8)
	var inner := U.mat(Color(0.66, 0.6, 0.46))
	var wood := U.mat(WOOD, 0.6)
	var length := LUGGAGE_LENGTH
	var half := length / 2.0
	var edge := DOOR_WIDTH / 2.0
	U.box(car, Vector3(2.7, 0.35, length - 0.2), Vector3(0, FLOOR - 0.28, 0), U.mat(BLACK))
	U.box(car, Vector3(3.0, 0.1, length), Vector3(0, FLOOR - 0.05, 0), U.mat(Color(0.42, 0.31, 0.2)))
	for side: float in [-1.0, 1.0]:      # sağda peron tarafındaki valiz kapısı
		for part: Vector2 in ([Vector2(-half, half)] if side < 0.0 else [Vector2(-half, -edge), Vector2(edge, half)]):
			var size := part.y - part.x
			var mid := (part.x + part.y) / 2.0
			U.box(car, Vector3(0.04, 2.1, size), Vector3(1.49 * side, FLOOR + 0.7, mid), outer)
			U.box(car, Vector3(0.04, 1.75, size), Vector3(1.45 * side, FLOOR + 0.875, mid), inner)
			_glass(car, Vector3(0.015, 0.35, size), Vector3(1.47 * side, FLOOR + 1.92, mid))
			for i in int(size / 1.1):
				U.box(car, Vector3(0.02, 2.0, 0.07), Vector3(1.52 * side, FLOOR + 0.66, part.x + 0.35 + i * 1.1), plank)
		U.box(car, Vector3(0.04, 0.37, length), Vector3(1.49 * side, FLOOR + 2.27, 0), outer)
		U.box(car, Vector3(0.04, 0.37, length), Vector3(1.45 * side, FLOOR + 2.27, 0), inner)
		U.label(car, "VALİZ", Vector3(1.55 * side, FLOOR + 0.85, -2.6), 0.014, Vector3(0, PI / 2 * side, 0), CREAM)
	_side_door(train, car, 1.0, 0.001, U.mat(Color(0.38, 0.42, 0.26), 0.7))
	_end_walls(car, half, outer)
	_porch(train, car, half, -1.0)
	_rear(train, car, half)
	var door_paint := U.mat(Color(0.24, 0.27, 0.15), 0.6)
	_end_door(train, car, -half + 0.11, door_paint, front_group, true)
	_end_door(train, car, half - 0.11, door_paint, rear_group, true)
	var roof := U.mat(Color(0.2, 0.2, 0.22))
	U.box(car, Vector3(3.15, 0.1, length + 0.1), Vector3(0, FLOOR + 2.5, 0), roof)
	U.box(car, Vector3(1.8, 0.2, length - 0.5), Vector3(0, FLOOR + 2.65, 0), roof)
	U.box(car, Vector3(3.0, 0.02, length - 0.1), Vector3(0, FLOOR + 2.44, 0), inner)
	for z: float in [-2.5, 2.5]:
		_lamp(train, car, Vector3(0, FLOOR + 2.1, z), 0.95, 4.8, "valiz")
	# Raflar
	for y: float in [0.18, 0.84, 1.5]:
		U.box(car, Vector3(0.62, 0.04, 8.9), Vector3(-1.13, FLOOR + y, 0), wood)
		for z: float in [-2.95, 2.95]:
			U.box(car, Vector3(0.62, 0.04, 3.0), Vector3(1.13, FLOOR + y, z), wood)
	for i in 7:
		U.box(car, Vector3(0.05, 2.0, 0.05), Vector3(-0.85, FLOOR + 1.0, -4.44 + i * 1.48), wood)
	for z: float in [-4.4, -2.95, -1.5, 1.5, 2.95, 4.4]:
		U.box(car, Vector3(0.05, 2.0, 0.05), Vector3(0.85, FLOOR + 1.0, z), wood)
	U.label(car, "VALİZLER", Vector3(0, FLOOR + 2.25, -half + 0.2), 0.004, Vector3.ZERO, CREAM)
	_megaphone(train, car, half)
	for z: float in [-3.0, 3.0]:
		_bogie(train, car, z)
	train.add_walk(car, -0.62, 0.62, -half + 0.08, half - 0.08)
	train.add_walk(car, -0.62, 1.42, -0.42, 0.42)
	train.add_walk(car, -0.48, 0.48, -half, half)


# ---------------------------------------------------------------- personel vagonu (mutfak + yatakhane)

static func build_kitchen(train, car: Node3D, front_group: String, rear_group: String) -> void:
	var outer := U.mat(Color(0.12, 0.2, 0.38), 0.5, 0.2)
	var inner := U.mat(Color(0.86, 0.84, 0.76))
	var wood := U.mat(WOOD, 0.6)
	var iron := U.mat(IRON, 0.5, 0.5)
	var black := U.mat(BLACK, 0.45, 0.4)
	var brass := U.mat(BRASS, 0.35, 0.85)
	var steel := U.mat(STEEL, 0.3, 0.8)
	var white := U.mat(Color(0.94, 0.94, 0.9), 0.4)
	var length := KITCHEN_LENGTH
	var half := length / 2.0

	U.box(car, Vector3(2.7, 0.35, length - 0.2), Vector3(0, FLOOR - 0.28, 0), black)
	U.box(car, Vector3(3.0, 0.1, length), Vector3(0, FLOOR - 0.05, 0), U.mat(Color(0.5, 0.36, 0.22)))
	for i in 9:        # mutfakta damalı yer karosu
		for k in 2:
			U.box(car, Vector3(0.55, 0.01, 0.6), Vector3(-0.275 + k * 0.55, FLOOR + 0.006, -5.2 + i * 0.6),
					white if (i + k) % 2 else iron)
	for side: float in [-1.0, 1.0]:
		U.box(car, Vector3(0.04, 1.75, length), Vector3(1.49 * side, FLOOR + 0.525, 0), outer)
		U.box(car, Vector3(0.04, 1.4, length), Vector3(1.45 * side, FLOOR + 0.7, 0), inner)
		U.box(car, Vector3(0.04, 0.45, length), Vector3(1.49 * side, FLOOR + 2.225, 0), outer)
		U.box(car, Vector3(0.04, 0.45, length), Vector3(1.45 * side, FLOOR + 2.225, 0), inner)
		for i in 7:
			var z := clampf(-half + i * 2.0, -half + 0.25, half - 0.25)
			U.box(car, Vector3(0.08, 0.6, 0.5), Vector3(1.47 * side, FLOOR + 1.7, z), outer)
		_glass(car, Vector3(0.015, 0.6, length - 0.2), Vector3(1.47 * side, FLOOR + 1.7, 0))
		U.box(car, Vector3(0.02, 0.07, length), Vector3(1.52 * side, FLOOR + 0.95, 0), brass)
		U.label(car, "PERSONEL", Vector3(1.55 * side, FLOOR + 0.5, 0), 0.012, Vector3(0, PI / 2 * side, 0), CREAM)

	_end_walls(car, half, outer)
	_porch(train, car, half, -1.0)
	_rear(train, car, half)
	var door_paint := U.mat(Color(0.1, 0.16, 0.3), 0.5, 0.2)
	_end_door(train, car, -half + 0.11, door_paint, front_group, true)
	_end_door(train, car, half - 0.11, door_paint, rear_group, true)
	var roof := U.mat(Color(0.2, 0.2, 0.22))
	U.box(car, Vector3(3.15, 0.1, length + 0.1), Vector3(0, FLOOR + 2.5, 0), roof)
	U.box(car, Vector3(1.8, 0.2, length - 0.5), Vector3(0, FLOOR + 2.65, 0), roof)
	U.box(car, Vector3(3.0, 0.02, length - 0.1), Vector3(0, FLOOR + 2.44, 0), inner)
	for z: float in [-2.6, 2.8]:
		_lamp(train, car, Vector3(0, FLOOR + 2.1, z), 0.95, 5.0, "personel")

	# Ocak: iki göz
	U.box(car, Vector3(0.72, 0.86, 1.5), Vector3(-1.07, FLOOR + 0.43, -3.6), black)
	U.box(car, Vector3(0.74, 0.03, 1.52), Vector3(-1.07, FLOOR + 0.875, -3.6), iron)
	U.box(car, Vector3(0.02, 0.05, 1.3), Vector3(-0.69, FLOOR + 0.78, -3.6), brass)
	for z: float in [-3.95, -3.25]:
		U.cyl(car, 0.16, 0.02, Vector3(-1.02, FLOOR + 0.9, z), black)
		U.cyl(car, 0.12, 0.012, Vector3(-1.02, FLOOR + 0.912, z), U.glow(Color(1.0, 0.3, 0.05), 1.4))
		U.cyl(car, 0.03, 0.03, Vector3(-0.68, FLOOR + 0.68, z), steel, Vector3(0, 0, PI / 2))
	U.cyl(car, 0.09, 1.55, Vector3(-1.32, FLOOR + 1.65, -4.25), black)
	U.label(car, "OCAK", Vector3(-0.69, FLOOR + 0.45, -3.6), 0.0032, Vector3(0, PI / 2, 0))
	_slot(train, car, "Ocak (ön göz)", ["cay", "kahve"], Vector3(-1.02, FLOOR + 0.92, -3.95))
	_slot(train, car, "Ocak (arka göz)", ["cay", "kahve"], Vector3(-1.02, FLOOR + 0.92, -3.25))

	# Fırın: önü açık, içi kızıl
	var brick := U.mat(Color(0.55, 0.25, 0.17), 1.0)
	U.box(car, Vector3(0.74, 0.72, 1.1), Vector3(-1.07, FLOOR + 0.36, -2.1), brick)
	U.box(car, Vector3(0.74, 0.3, 1.1), Vector3(-1.07, FLOOR + 1.33, -2.1), brick)
	U.box(car, Vector3(0.1, 0.5, 1.1), Vector3(-1.39, FLOOR + 0.95, -2.1), U.glow(Color(0.9, 0.25, 0.04), 0.9))
	for dz: float in [-0.47, 0.47]:
		U.box(car, Vector3(0.74, 0.48, 0.16), Vector3(-1.07, FLOOR + 0.95, -2.1 + dz), brick)
	U.cyl(car, 0.08, 1.0, Vector3(-1.3, FLOOR + 1.95, -2.1), black)
	U.label(car, "FIRIN", Vector3(-0.69, FLOOR + 1.34, -2.1), 0.0032, Vector3(0, PI / 2, 0))
	for k in 3:      # aynı anda üç tepsi
		var bay := _slot(train, car, "Fırın", ["simit", "kuru"], Vector3(-0.98, FLOOR + 0.74, -2.34 + k * 0.24))
		bay["small"] = true

	# Tost makinesi tezgâhta
	U.box(car, Vector3(0.72, 0.06, 1.2), Vector3(-1.07, FLOOR + 0.87, -0.8), wood)
	U.box(car, Vector3(0.6, 0.82, 1.1), Vector3(-1.1, FLOOR + 0.42, -0.8), U.mat(Color(0.3, 0.42, 0.38)))
	U.box(car, Vector3(0.36, 0.08, 0.34), Vector3(-1.05, FLOOR + 0.94, -0.8), steel)
	U.box(car, Vector3(0.36, 0.05, 0.34), Vector3(-1.2, FLOOR + 1.16, -0.8), steel, Vector3(0, 0, 1.1))
	U.box(car, Vector3(0.05, 0.03, 0.2), Vector3(-1.12, FLOOR + 1.34, -0.8), black)
	U.label(car, "TOST", Vector3(-0.7, FLOOR + 0.72, -0.8), 0.0032, Vector3(0, PI / 2, 0))
	_slot(train, car, "Tost makinesi", ["tost"], Vector3(-1.03, FLOOR + 0.98, -0.8))

	# Karşı tezgâh: evye, tabaklar, tencereler
	U.box(car, Vector3(0.68, 0.06, 3.4), Vector3(1.08, FLOOR + 0.87, -2.0), wood)
	U.box(car, Vector3(0.58, 0.82, 3.3), Vector3(1.12, FLOOR + 0.42, -2.0), U.mat(Color(0.3, 0.42, 0.38)))
	U.box(car, Vector3(0.42, 0.02, 0.6), Vector3(1.06, FLOOR + 0.905, -3.0), steel)
	U.cyl(car, 0.016, 0.26, Vector3(1.32, FLOOR + 1.02, -3.0), brass)
	# Izgara: köfte iki yüzü çevrilerek pişer (atölyeden alınır)
	var plain: Node3D = train.add_kit(U.node(car), "!izgara")
	for k in 3:
		U.cyl(plain, 0.13 - k * 0.02, 0.012, Vector3(1.08, FLOOR + 0.91 + k * 0.012, -2.1), white)
	U.cyl(plain, 0.1, 0.16, Vector3(1.1, FLOOR + 0.98, -1.1), U.mat(Color(0.75, 0.38, 0.18), 0.3, 0.8))
	var grill: Node3D = train.add_kit(U.node(car), "izgara")
	U.box(grill, Vector3(0.5, 0.1, 0.86), Vector3(1.08, FLOOR + 0.94, -2.1), black)
	U.box(grill, Vector3(0.42, 0.012, 0.78), Vector3(1.08, FLOOR + 0.993, -2.1), U.glow(Color(1.0, 0.28, 0.05), 0.9))
	for k in 9:
		U.box(grill, Vector3(0.44, 0.014, 0.018), Vector3(1.08, FLOOR + 1.005, -2.46 + k * 0.09), steel)
	U.label(grill, "IZGARA", Vector3(0.76, FLOOR + 0.72, -2.1), 0.0032, Vector3(0, -PI / 2, 0))
	_slot(train, car, "Izgara (ön)", ["kofte"], Vector3(1.05, FLOOR + 1.012, -2.32), "izgara")
	_slot(train, car, "Izgara (arka)", ["kofte"], Vector3(1.05, FLOOR + 1.012, -1.88), "izgara")
	# Hazırlık tahtası: ekmek + köfte = hamburger
	U.box(grill, Vector3(0.42, 0.03, 0.56), Vector3(1.06, FLOOR + 0.915, -0.95), U.mat(Color(0.78, 0.6, 0.36), 0.8))
	U.box(grill, Vector3(0.02, 0.012, 0.22), Vector3(0.92, FLOOR + 0.937, -0.78), steel)
	U.label(grill, "HAZIRLIK", Vector3(0.76, FLOOR + 0.72, -0.95), 0.0032, Vector3(0, -PI / 2, 0))
	var table := _slot(train, car, "Hazırlık tahtası", [], Vector3(1.05, FLOOR + 0.93, -1.0), "izgara")
	table["board"] = true

	# Döner tezgâhı: dik şiş, arkasında köz
	var cabinet := U.mat(Color(0.3, 0.42, 0.38))
	var doner: Node3D = train.add_kit(U.node(car, Vector3(1.1, FLOOR, 0.55)), "doner")
	U.box(doner, Vector3(0.62, 0.06, 0.94), Vector3(-0.02, 0.87, 0), steel)
	U.box(doner, Vector3(0.56, 0.82, 0.88), Vector3(0.02, 0.42, 0), cabinet)
	U.box(doner, Vector3(0.06, 0.7, 0.62), Vector3(0.27, 1.27, 0), black)
	for k in 5:
		U.box(doner, Vector3(0.02, 0.05, 0.54), Vector3(0.235, 1.02 + k * 0.125, 0), U.glow(Color(1.0, 0.3, 0.05), 1.3))
	U.box(doner, Vector3(0.42, 0.04, 0.62), Vector3(0.08, 1.64, 0), steel)
	U.cyl(doner, 0.17, 0.02, Vector3(-0.02, 0.92, 0), steel)
	U.cyl(doner, 0.009, 0.72, Vector3(-0.02, 1.28, 0), steel, Vector3.ZERO, -1.0, 6)
	U.box(doner, Vector3(0.02, 0.05, 0.42), Vector3(-0.24, 0.92, 0.0), steel, Vector3(0, 0, 0.2))      # bıçak
	U.label(doner, "DÖNER", Vector3(-0.335, 0.6, 0), 0.0034, Vector3(0, -PI / 2, 0))
	_slot(train, car, "Döner", ["doner"], Vector3(1.08, FLOOR + 0.93, 0.55), "doner")["spit"] = true

	# Kebap mangalı ve tatlı tezgâhı: soldaki masanın yerine
	var brazier: Node3D = train.add_kit(U.node(car, Vector3(-1.07, FLOOR, 0.85)), "kebap")
	U.box(brazier, Vector3(0.62, 0.8, 1.0), Vector3(-0.02, 0.4, 0), brick)
	U.box(brazier, Vector3(0.6, 0.12, 1.0), Vector3(-0.02, 0.86, 0), black)
	U.box(brazier, Vector3(0.36, 0.02, 0.84), Vector3(0.0, 0.925, 0), U.glow(Color(1.0, 0.3, 0.05), 1.2))
	for z: float in [-0.44, 0.0, 0.44]:
		U.box(brazier, Vector3(0.56, 0.05, 0.03), Vector3(-0.02, 0.95, z), steel)
	U.box(brazier, Vector3(0.5, 0.36, 1.0), Vector3(-0.1, 1.85, 0), copper_mat(), Vector3(0, 0, 0.25))      # davlumbaz
	U.label(brazier, "KEBAP", Vector3(0.3, 0.6, 0), 0.0034, Vector3(0, PI / 2, 0))
	_slot(train, car, "Kebap mangalı (ön)", ["kebap"], Vector3(-1.04, FLOOR + 0.965, 0.62), "kebap")
	_slot(train, car, "Kebap mangalı (arka)", ["kebap"], Vector3(-1.04, FLOOR + 0.965, 1.08), "kebap")
	var sweets: Node3D = train.add_kit(U.node(car, Vector3(-1.07, FLOOR, 2.42)), "tatli")
	U.box(sweets, Vector3(0.62, 0.82, 1.5), Vector3(-0.02, 0.41, 0), U.mat(Color(0.75, 0.5, 0.52), 0.6))
	U.box(sweets, Vector3(0.68, 0.06, 1.56), Vector3(0.0, 0.85, 0), U.mat(Color(0.93, 0.92, 0.9), 0.2))
	U.cyl(sweets, 0.17, 0.03, Vector3(0.03, 0.89, -0.38), copper_mat())      # şerbet kazanı
	U.cyl(sweets, 0.13, 0.2, Vector3(-0.18, 0.98, -0.1), copper_mat(), Vector3.ZERO, 0.15)
	U.cyl(sweets, 0.125, 0.01, Vector3(-0.18, 1.07, -0.1), U.mat(Color(0.85, 0.55, 0.12), 0.1))
	U.cyl(sweets, 0.15, 0.03, Vector3(0.03, 0.89, 0.42), black)
	U.cyl(sweets, 0.12, 0.012, Vector3(0.03, 0.908, 0.42), U.glow(Color(1.0, 0.3, 0.05), 1.2))
	U.label(sweets, "TATLI", Vector3(0.305, 0.6, 0), 0.0034, Vector3(0, PI / 2, 0))
	_slot(train, car, "Şerbet tepsisi", ["baklava"], Vector3(-1.04, FLOOR + 0.91, 2.04), "tatli")
	_slot(train, car, "Sütlaç ocağı", ["sutlac"], Vector3(-1.04, FLOOR + 0.92, 2.84), "tatli")

	# Yangın tüpleri (ön kapının yanında)
	U.box(car, Vector3(0.03, 0.62, 0.62), Vector3(1.42, FLOOR + 1.1, -4.75), white)
	U.label(car, "YANGIN TÜPÜ", Vector3(1.38, FLOOR + 1.5, -4.75), 0.0022, Vector3(0, -PI / 2, 0), Color(1.0, 0.35, 0.25))
	for z: float in [-4.9, -4.6]:
		train.tube_models.append(tube(car, Vector3(1.3, FLOOR + 0.85, z)))
	_interact(train, car, Vector3(1.28, FLOOR + 1.1, -4.75), 0.42, "tube")

	# Yatakhane: ranzalar, dolap, masa
	var sheet := U.mat(Color(0.75, 0.75, 0.7), 1.0)
	var blanket := U.mat(Color(0.35, 0.38, 0.25), 1.0)
	for side: float in [-1.0, 1.0]:
		for y: float in [0.42, 1.42]:
			U.box(car, Vector3(0.74, 0.06, 1.95), Vector3(1.07 * side, FLOOR + y, 4.4), wood)
			U.box(car, Vector3(0.7, 0.12, 1.9), Vector3(1.07 * side, FLOOR + y + 0.09, 4.4), sheet)
			U.box(car, Vector3(0.72, 0.05, 1.25), Vector3(1.07 * side, FLOOR + y + 0.16, 4.7), blanket)
			U.box(car, Vector3(0.5, 0.1, 0.3), Vector3(1.07 * side, FLOOR + y + 0.2, 3.65), white)
		for z: float in [3.42, 5.38]:
			U.box(car, Vector3(0.06, 1.85, 0.06), Vector3(0.71 * side, FLOOR + 0.92, z), wood)
	_fridge(train, car, Vector3(1.12, FLOOR, 1.95))
	_cupboard(train, car, Vector3(1.12, FLOOR, 1.95))
	var dining: Node3D = train.add_kit(U.node(car), "!kebap,!tatli")
	U.box(dining, Vector3(0.7, 0.05, 1.1), Vector3(-1.07, FLOOR + 0.75, 1.6), wood)
	U.box(dining, Vector3(0.08, 0.72, 0.08), Vector3(-1.07, FLOOR + 0.36, 1.6), wood)
	U.cyl(dining, 0.12, 0.01, Vector3(-1.0, FLOOR + 0.785, 1.45), white)
	U.cyl(dining, 0.035, 0.09, Vector3(-1.1, FLOOR + 0.82, 1.85), U.mat(Color(0.62, 0.12, 0.03), 0.2))
	for z: float in [0.75, 2.45]:
		U.cyl(train.add_kit(U.node(car), "!kebap" if z < 1.0 else "!tatli"), 0.17, 0.45, Vector3(-1.05, FLOOR + 0.225, z), wood)
	U.box(train.add_kit(U.node(car), "!doner"), Vector3(0.3, 0.55, 0.06), Vector3(1.25, FLOOR + 1.35, 0.4), U.mat(Color(0.2, 0.25, 0.4)), Vector3(0, 0.3, 0))

	for z: float in [-3.9, 3.9]:
		_bogie(train, car, z)
	_megaphone(train, car, half)
	train.add_walk(car, -0.6, 0.6, -half + 0.08, half - 0.08)
	train.add_walk(car, -0.48, 0.48, -half, half)


static func copper_mat() -> StandardMaterial3D:
	return U.mat(Color(0.75, 0.38, 0.18), 0.3, 0.8)


## Elektrikli buzdolabı: üç katlı, altı kasalık (atölyeden alınır).
static func _fridge(train, car: Node3D, at: Vector3) -> void:
	var white := U.mat(Color(0.9, 0.92, 0.92), 0.25, 0.1)
	var steel := U.mat(STEEL, 0.3, 0.8)
	var f: Node3D = train.add_kit(U.node(car, at), "buzdolabi")
	U.box(f, Vector3(0.06, 1.95, 1.5), Vector3(0.29, 0.975, 0), white)
	for z: float in [-0.72, 0.72]:
		U.box(f, Vector3(0.6, 1.95, 0.06), Vector3(0, 0.975, z), white)
	for y: float in [0.05, 0.62, 1.2, 1.92]:
		U.box(f, Vector3(0.6, 0.06, 1.5), Vector3(0, y, 0), white)
	U.box(f, Vector3(0.05, 0.3, 1.38), Vector3(-0.28, 1.74, 0), white)
	U.cyl(f, 0.16, 0.3, Vector3(0, 2.08, 0.35), steel)
	U.label(f, "BUZDOLABI", Vector3(-0.31, 1.74, -0.28), 0.0028, Vector3(0, -PI / 2, 0), Color(0.15, 0.3, 0.5)).outline_size = 0
	var shelves := ["ham_sutlac", "havyar", "ham_tost", "ham_kofte", "ham_doner", "ham_kebap"]
	for k in shelves.size():
		var id: String = shelves[k]
		var z := -0.35 + (k % 2) * 0.7
		var y: float = [0.1, 0.68, 1.26][k / 2]
		var own: Node3D = train.add_kit(U.node(f), "mal:" + id)
		var place := crate(own, id, Vector3(0.02, y, z * 0.93), 1.0, 0.66)
		place["z"] = at.z + z
		var entry := _interact(train, f, Vector3(-0.26, y + 0.2, z), 0.28, "item")
		entry["item"] = id
		if id == "ham_tost":
			train.fridge_place = place
			entry["needs"] = "buzdolabi"
		else:
			train.shelf[id] = place
	train.fridge_label = U.label(f, "", Vector3(-0.33, 1.74, 0.42), 0.0034, Vector3(0, -PI / 2, 0), Color(0.5, 0.85, 1.0))
	train.fridge_sign = U.label(f, "", Vector3(-0.35, 2.1, 0), 0.0045, Vector3.ZERO, Color(1.0, 0.4, 0.25))
	train.fridge_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED


## Buzdolabı alınana kadar: önü telli küçük dolap, içinde yalnız ekmek ve kaşar.
static func _cupboard(train, car: Node3D, at: Vector3) -> void:
	var wood := U.mat(WOOD, 0.6)
	var wire := U.mat(Color(0.5, 0.5, 0.45), 0.5, 0.6)
	var f: Node3D = train.add_kit(U.node(car, at), "!buzdolabi")
	U.box(f, Vector3(0.05, 1.3, 0.96), Vector3(0.27, 0.65, 0), wood)
	for z: float in [-0.46, 0.46]:
		U.box(f, Vector3(0.56, 1.3, 0.05), Vector3(0, 0.65, z), wood)
	for y: float in [0.05, 0.62, 1.28]:
		U.box(f, Vector3(0.58, 0.05, 0.98), Vector3(0, y, 0), wood)
	for k in 8:
		U.box(f, Vector3(0.006, 0.52, 0.006), Vector3(-0.27, 0.34, -0.4 + k * 0.115), wire)
	for k in 5:
		U.box(f, Vector3(0.006, 0.006, 0.88), Vector3(-0.27, 0.14 + k * 0.1, 0), wire)
	U.label(f, "TEL DOLAP", Vector3(-0.3, 1.18, 0), 0.0024, Vector3(0, -PI / 2, 0), CREAM)
	train.cupboard_place = crate(f, "ham_tost", Vector3(0.02, 0.68, 0), 1.0, 0.8)
	train.cupboard_place["z"] = at.z
	var entry := _interact(train, f, Vector3(-0.26, 0.88, 0), 0.34, "item")
	entry["item"] = "ham_tost"
	entry["without"] = "buzdolabi"


static func _slot(train, car: Node3D, name: String, accepts: Array, pos: Vector3, needs: String = "") -> Dictionary:
	var spot := {"name": name, "accepts": accepts, "pos": pos, "car": car, "needs": needs}
	var entry := _interact(train, car, pos + Vector3(0.05, 0.1, 0), 0.3 if name != "Fırın" else 0.2, "slot")
	if needs != "":
		entry["needs"] = needs
	entry["index"] = train.kitchen_slots.size()
	train.kitchen_slots.append(spot)
	return spot


## Yangın tüpü modeli (duvarda ve elde).
static func tube(parent: Node3D, pos: Vector3) -> Node3D:
	var n := U.node(parent, pos)
	var red := U.mat(Color(0.8, 0.06, 0.04), 0.35)
	U.cyl(n, 0.075, 0.38, Vector3(0, 0.19, 0), red)
	U.sphere(n, 0.075, Vector3(0, 0.38, 0), red)
	U.cyl(n, 0.02, 0.1, Vector3(0, 0.47, 0), U.mat(BLACK))
	U.cyl(n, 0.012, 0.2, Vector3(-0.05, 0.45, 0.06), U.mat(BLACK), Vector3(PI / 2, 0, 0))
	U.cyl(n, 0.077, 0.1, Vector3(0, 0.2, 0), U.mat(Color(0.94, 0.94, 0.9)))
	return n


# ---------------------------------------------------------------- depo vagonu

## Trenin kasası: alışveriş buradan ödenir, satışlar buraya girer.
static func _cash_box(train, car: Node3D, at: Vector3) -> void:
	var steel := U.mat(Color(0.16, 0.24, 0.2), 0.4, 0.5)
	var brass := U.mat(BRASS, 0.35, 0.85)
	U.box(car, Vector3(0.4, 0.3, 0.5), at + Vector3(0, 0.15, 0), steel)
	U.box(car, Vector3(0.42, 0.03, 0.52), at + Vector3(0, 0.3, 0), brass)
	U.cyl(car, 0.05, 0.03, at + Vector3(0.21, 0.17, 0.1), brass, Vector3(0, 0, PI / 2))
	U.box(car, Vector3(0.03, 0.03, 0.14), at + Vector3(0.215, 0.17, -0.1), brass)
	for i in 5:
		U.cyl(car, 0.028, 0.008, at + Vector3(0.05 * (i % 2), 0.32 + i * 0.009, 0.12), brass)
	U.label(car, "KASA", at + Vector3(0.215, 0.255, 0), 0.0022, Vector3(0, PI / 2, 0))
	train.cash_label = U.label(car, "", at + Vector3(0.2, 0.5, 0), 0.0032, Vector3(0, PI / 2, 0), Color(1.0, 0.87, 0.4))
	_interact(train, car, at + Vector3(0.2, 0.2, 0), 0.3, "cash")


## Büyük çöp kutusu: vagonlardan toplanan çöpler buraya atılır. Üstünde temizlik puanı yazar.
static func _trash_bin(train, car: Node3D, at: Vector3) -> void:
	var tin := U.mat(Color(0.3, 0.36, 0.32), 0.45, 0.5)
	var dark := U.mat(IRON, 0.5, 0.5)
	U.cyl(car, 0.25, 0.74, at + Vector3(0, 0.37, 0), tin, Vector3.ZERO, 0.29, 18)
	for y: float in [0.12, 0.42, 0.72]:
		U.cyl(car, 0.265 + y * 0.045, 0.03, at + Vector3(0, y, 0), dark, Vector3.ZERO, -1.0, 18)
	U.cyl(car, 0.25, 0.01, at + Vector3(0, 0.745, 0), U.mat(Color(0.03, 0.03, 0.03), 1.0), Vector3.ZERO, -1.0, 18)
	train.bin_fill = U.node(car, at + Vector3(0, 0.62, 0))
	for i in 9:
		var a := i * 2.4
		U.sphere(train.bin_fill, 0.055, Vector3(cos(a) * 0.05 * sqrt(i), 0.03 * (i % 3), sin(a) * 0.05 * sqrt(i)), U.mat([Color(0.82, 0.78, 0.68), Color(0.6, 0.45, 0.3), Color(0.9, 0.9, 0.86)][i % 3], 1.0))
	train.bin_fill.visible = false
	U.box(car, Vector3(0.03, 0.34, 0.6), at + Vector3(0.33, 1.32, 0), U.mat(Color(0.12, 0.2, 0.15), 0.6))
	train.bin_label = U.label(car, "ÇÖP", at + Vector3(0.31, 1.32, 0), 0.0021, Vector3(0, -PI / 2, 0), CREAM)
	_interact(train, car, at + Vector3(-0.1, 0.72, 0), 0.4, "bin")


static func build_storage(train, car: Node3D, front_group: String, rear_group: String) -> void:
	var outer := U.mat(Color(0.36, 0.22, 0.1), 0.8)
	var plank := U.mat(Color(0.25, 0.15, 0.07), 0.9)
	var inner := U.mat(Color(0.72, 0.6, 0.42))
	var wood := U.mat(WOOD, 0.6)
	var half := STORAGE_LENGTH / 2.0

	U.box(car, Vector3(2.7, 0.35, STORAGE_LENGTH - 0.2), Vector3(0, FLOOR - 0.28, 0), U.mat(BLACK))
	U.box(car, Vector3(3.0, 0.1, STORAGE_LENGTH), Vector3(0, FLOOR - 0.05, 0), U.mat(Color(0.4, 0.28, 0.16)))
	# Sağ duvarda yükleme kapısı var (duraklarda açılır)
	var door_z := 3.4
	var edge := DOOR_WIDTH / 2.0
	for side: float in [-1.0, 1.0]:
		var parts := [Vector2(-half, half)] if side < 0.0 else [Vector2(-half, door_z - edge), Vector2(door_z + edge, half)]
		for part: Vector2 in parts:
			var size := part.y - part.x
			var mid := (part.x + part.y) / 2.0
			U.box(car, Vector3(0.04, 1.75, size), Vector3(1.49 * side, FLOOR + 0.525, mid), outer)
			U.box(car, Vector3(0.04, 1.4, size), Vector3(1.45 * side, FLOOR + 0.7, mid), inner)
			_glass(car, Vector3(0.015, 0.6, size), Vector3(1.47 * side, FLOOR + 1.7, mid))
			for z: float in [part.x + 0.12, part.y - 0.12]:
				U.box(car, Vector3(0.08, 0.65, 0.24), Vector3(1.47 * side, FLOOR + 1.7, z), outer)
			for i in int(size / 0.98):
				U.box(car, Vector3(0.02, 1.7, 0.07), Vector3(1.52 * side, FLOOR + 0.52, part.x + 0.3 + i * 0.98), plank)
		U.box(car, Vector3(0.04, 0.45, STORAGE_LENGTH), Vector3(1.49 * side, FLOOR + 2.225, 0), outer)
		U.box(car, Vector3(0.04, 0.45, STORAGE_LENGTH), Vector3(1.45 * side, FLOOR + 2.225, 0), inner)
		U.label(car, "DEPO", Vector3(1.55 * side, FLOOR + 0.75, -0.6), 0.014, Vector3(0, PI / 2 * side, 0), CREAM)
	_side_door(train, car, 1.0, door_z, U.mat(Color(0.42, 0.27, 0.13), 0.7))

	_end_walls(car, half, outer)
	_porch(train, car, half, -1.0)
	var door_paint := U.mat(Color(0.3, 0.18, 0.08), 0.6)
	_end_door(train, car, -half + 0.11, door_paint, front_group, true)
	_end_door(train, car, half - 0.11, door_paint, rear_group, true)

	var roof := U.mat(Color(0.2, 0.2, 0.22))
	U.box(car, Vector3(3.15, 0.1, STORAGE_LENGTH + 0.1), Vector3(0, FLOOR + 2.5, 0), roof)
	U.box(car, Vector3(1.8, 0.2, STORAGE_LENGTH - 0.5), Vector3(0, FLOOR + 2.65, 0), roof)
	U.box(car, Vector3(3.0, 0.02, STORAGE_LENGTH - 0.1), Vector3(0, FLOOR + 2.44, 0), inner)
	for z: float in [-2.5, 2.5]:
		_lamp(train, car, Vector3(0, FLOOR + 2.1, z), 0.95, 4.8, "depo")

	# Üç katlı raflar: her gözde resimli, miktarı yazılı bir kasa
	for i in Goods.SHELVES.size():
		var id: String = Goods.SHELVES[i][0]
		var column := i / 3
		var side := 1.0 if column < 2 else -1.0
		var z := -3.15 + (column % 2) * 2.3
		var y: float = FLOOR + [1.48, 0.8, 0.12][i % 3]
		if i >= 14:      # gerisi personel vagonunda, barda ya da aşağıdaki ek kasalarda
			break
		if i >= 12:      # tezgâhın üstünde şarjör, sağdaki sehpada tahta
			var left := i == 12
			var where := Vector3(-1.08, FLOOR + 0.88, 2.27) if left else Vector3(1.1, FLOOR + 0.62, 2.1)
			var top := crate(car, id, where, -1.0 if left else 1.0)
			top["z"] = where.z
			train.shelf[id] = top
			var spot := _interact(train, car, where + Vector3(0.24 if left else -0.26, 0.17, 0), 0.34, "item")
			spot["item"] = id
			continue
		if i % 3 == 0:      # dikmeler
			for dz: float in [-1.08, 1.08]:
				for x: float in [0.84, 1.4]:
					U.box(car, Vector3(0.06, 1.95, 0.06), Vector3(x * side, FLOOR + 0.975, z + dz), wood)
		U.box(car, Vector3(0.6, 0.04, 2.2), Vector3(1.13 * side, y - 0.02, z), wood)
		var place := crate(car, id, Vector3(1.1 * side, y, z), side)
		place["z"] = z
		train.shelf[id] = place
		var more: String = {6: "ham_kuru", 7: "puro", 10: "cikolata"}.get(i, "")      # sonradan açılan malların yeri
		for dz: float in [-0.76, 0.76]:      # yanlardaki kapalı koliler
			var tall := 0.3 + 0.1 * ((i + int(dz > 0.0)) % 3)
			var box: Node3D = train.add_kit(U.node(car), "!mal:" + more) if more != "" and dz > 0.0 else car
			U.box(box, Vector3(0.44, tall, 0.42), Vector3(1.14 * side, y + tall / 2.0, z + dz), U.mat(Color(0.63, 0.48, 0.3), 1.0))
			U.box(box, Vector3(0.45, 0.03, 0.08), Vector3(1.14 * side, y + tall * 0.6, z + dz), U.mat(Color(0.42, 0.3, 0.18), 1.0))
		if more != "":
			var second: Node3D = train.add_kit(U.node(car), "mal:" + more)
			var where := Vector3(1.1 * side, y, z + 0.78)
			var extra := crate(second, more, where, side, 0.6)
			extra["z"] = where.z
			train.shelf[more] = extra
			_interact(train, car, Vector3(0.84 * side, y + 0.17, z + 0.78), 0.28, "item")["item"] = more
		var entry := _interact(train, car, Vector3(0.84 * side, y + 0.17, z), 0.34, "item")
		entry["item"] = id
	# Arka taraf: tezgâh, fıçılar, çuvallar
	U.box(car, Vector3(0.62, 0.06, 1.6), Vector3(-1.1, FLOOR + 0.85, 2.6), wood)
	for z: float in [1.9, 3.3]:
		U.box(car, Vector3(0.56, 0.82, 0.06), Vector3(-1.1, FLOOR + 0.41, z), wood)
	U.cyl(car, 0.26, 0.75, Vector3(-1.12, FLOOR + 0.375, 4.35), plank)
	for y: float in [0.15, 0.6]:
		U.cyl(car, 0.27, 0.05, Vector3(-1.12, FLOOR + y, 4.35), U.mat(IRON, 0.5, 0.5))
	U.box(car, Vector3(0.56, 0.05, 1.0), Vector3(1.12, FLOOR + 0.59, 2.1), wood)
	for z: float in [1.66, 2.54]:
		U.box(car, Vector3(0.5, 0.57, 0.05), Vector3(1.12, FLOOR + 0.285, z), wood)
	for k in 7:      # sehpanın altındaki tahta yığını
		U.box(car, Vector3(0.14, 0.04, 0.8), Vector3(1.0 + 0.16 * (k % 3), FLOOR + 0.04 + 0.05 * (k / 3), 2.1), U.mat(Color(0.55, 0.37, 0.2), 0.95))
	_cash_box(train, car, Vector3(-1.08, FLOOR + 0.88, 3.05))
	_trash_bin(train, car, Vector3(1.08, FLOOR, 4.42))
	_washer(train, car, Vector3(-1.08, FLOOR, 1.05))

	_megaphone(train, car, half)
	_rear(train, car, half)
	for z: float in [-3.0, 3.0]:
		_bogie(train, car, z)

	train.add_walk(car, -0.62, 0.62, -half + 0.08, half - 0.08)
	train.add_walk(car, -0.62, 1.42, door_z - 0.42, door_z + 0.42)
	train.add_walk(car, -0.48, 0.48, -half, half)
