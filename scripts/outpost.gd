extends Node3D
## Hat kenarındaki yerler: köy (A2002), değirmen (A2009), eski karakol (A2016). Hikâyede düşman tutunca basılır.
## Yerler rayın o noktasına göredir: x yana (eksi: sol), z geriye.

const U = preload("res://scripts/util.gd")
const Passenger = preload("res://scripts/passenger.gd")

# --- Zorluk ayarları ---
const COUNT := 3                  # 1. gün, tek oyuncu
const COUNT_MAX := 7              # her dört günde ve her arkadaşta bir artar
const NOTICE := 27.0              # bu kadar yaklaşınca fark ederler (m)
const SHOOT_EVERY := Vector2(2.2, 4.2)
const HIT_STAND := 0.2            # seviyeyle çarpılır (riders.gd HIT_LEVEL)
const HIT_MOVE := 0.11
const HIT_LOW := 0.04
const HURT := Vector2(9.0, 15.0)
const BLOCK := 1                  # her ayağın kaçıncı ray bloğunda
const FIELD := Rect2(-58.0, -26.0, 56.5, 52.0)
const NAMES := ["köy", "değirmen", "karakol"]

var day
var train
var track
var sites: Array = []             # {root, xf, blocks: [Rect2], cover: [Vector2], goal: Vector2}
var active := -1                  # basılan yer
var men: Array = []               # {p, hp, at, shot, move}
var hostage = null
var alert := false
var _book: Node3D                 # şifre defteri
var _sails: Node3D
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	track = day.track
	_rng.randomize()
	for i in 3:
		var root := U.node(self)
		root.transform = track.line_transform(offset(i), -1)
		var site := {"root": root, "xf": root.transform, "blocks": [], "cover": []}
		sites.append(site)
		[_village, _mill, _fort][i].call(site)
		U.bake(root)


func offset(i: int) -> float:
	return fposmod(track.block_start(i * track.LEG_BLOCKS + BLOCK) + track.block_length / 2.0, track.length)


func rail(i: int) -> String:
	return track.block_name(i * track.LEG_BLOCKS + BLOCK)


func world(i: int, at: Vector2) -> Vector3:
	return sites[i]["xf"] * Vector3(at.x, 0.02, at.y)


func local(i: int, point: Vector3) -> Vector2:
	var p: Vector3 = (sites[i]["xf"] as Transform3D).affine_inverse() * point
	return Vector2(p.x, p.z)


## Bu noktada yürünür mü? 1: burası bizim yer ve boş, 0: burası değil, -1: duvar
func ground(point: Vector3, body: float) -> int:
	for i in sites.size():
		if (sites[i]["xf"] as Transform3D).origin.distance_to(point) > 75.0:
			continue
		var p := local(i, point)
		if not FIELD.has_point(p):
			continue
		return -1 if sites[i]["blocks"].any(func(r): return r.grow(body).has_point(p)) else 1
	return 0


# ---------------------------------------------------------------- binalar

func _house(site: Dictionary, at: Vector2, size: Vector3, turn: float = 0.0) -> void:
	var n := U.node(site["root"], Vector3(at.x, 0, at.y))
	var wall := U.mat(Color(0.62, 0.55, 0.42).darkened(_rng.randf() * 0.25), 1.0)
	var wood := U.mat(Color(0.27, 0.17, 0.09), 0.9)
	var tile := U.mat(Color(0.42, 0.17, 0.1), 0.95)
	U.box(n, size, Vector3(0, size.y / 2.0, 0), wall)
	U.box(n, Vector3(size.x + 0.1, 0.5, size.z + 0.1), Vector3(0, 0.25, 0), U.mat(Color(0.35, 0.33, 0.3), 1.0))
	for s: float in [-1.0, 1.0]:
		U.box(n, Vector3(size.x * 0.62, 0.16, size.z + 0.9), Vector3(size.x * 0.27 * s, size.y + 0.62, 0), tile, Vector3(0, 0, -0.52 * s))
		U.box(n, Vector3(0.14, size.y, 0.14), Vector3(size.x / 2.0 * s, size.y / 2.0, size.z / 2.0), wood)
		U.box(n, Vector3(0.14, size.y, 0.14), Vector3(size.x / 2.0 * s, size.y / 2.0, -size.z / 2.0), wood)
		U.box(n, Vector3(size.x * 0.5, 1.0, 0.12), Vector3(0, size.y + 0.4, size.z / 2.0 * s - 0.04 * s), wall)
	U.box(n, Vector3(0.06, 2.0, 1.0), Vector3(size.x / 2.0 + 0.02, 1.0, turn), wood)      # kapı ve pencere raya bakar
	for z: float in [-size.z * 0.3, size.z * 0.32]:
		if absf(z - turn) > 0.9:
			U.box(n, Vector3(0.05, 0.75, 0.75), Vector3(size.x / 2.0 + 0.02, 1.65, z), U.glow(Color(1.0, 0.68, 0.28), 0.9))
			U.box(n, Vector3(0.07, 0.06, 0.75), Vector3(size.x / 2.0 + 0.03, 1.65, z), wood)
			U.box(n, Vector3(0.07, 0.75, 0.06), Vector3(size.x / 2.0 + 0.03, 1.65, z), wood)
	site["blocks"].append(Rect2(at.x - size.x / 2.0, at.y - size.z / 2.0, size.x, size.z))


func _fire(site: Dictionary, at: Vector2) -> void:
	var n := U.node(site["root"], Vector3(at.x, 0, at.y))
	for i in 8:
		var a := TAU * i / 8.0
		U.sphere(n, 0.17, Vector3(cos(a) * 0.6, 0.08, sin(a) * 0.6), U.mat(Color(0.3, 0.29, 0.28), 1.0))
	for i in 4:
		U.cyl(n, 0.07, 1.0, Vector3(0, 0.2, 0), U.mat(Color(0.2, 0.11, 0.05), 1.0), Vector3(1.25, i * 0.8, 0), -1.0, 6)
	U.sphere(n, 0.26, Vector3(0, 0.35, 0), U.glow(Color(1.0, 0.45, 0.1), 3.5)).scale = Vector3(1, 1.5, 1)
	U.sphere(n, 0.14, Vector3(0.05, 0.62, 0), U.glow(Color(1.0, 0.75, 0.3), 4.0)).scale = Vector3(1, 1.8, 1)
	var light := OmniLight3D.new()
	light.position.y = 1.7
	light.light_color = Color(1.0, 0.62, 0.3)
	light.light_energy = 4.5
	light.omni_range = 21.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 170.0
	n.add_child(light)
	site["blocks"].append(Rect2(at.x - 0.6, at.y - 0.6, 1.2, 1.2))


func _wall(site: Dictionary, at: Vector2, size: Vector3, color: Color) -> void:
	U.box(site["root"], size, Vector3(at.x, size.y / 2.0, at.y), U.mat(color, 1.0))
	site["blocks"].append(Rect2(at.x - size.x / 2.0, at.y - size.z / 2.0, size.x, size.z))


func _sign(site: Dictionary, text: String) -> void:
	var dark := U.mat(Color(0.25, 0.16, 0.09), 1.0)
	U.cyl(site["root"], 0.06, 2.4, Vector3(-6.5, 1.2, 0), dark, Vector3.ZERO, -1.0, 8)
	U.box(site["root"], Vector3(0.08, 0.55, 2.3), Vector3(-6.45, 2.2, 0), dark)
	U.label(site["root"], text, Vector3(-6.39, 2.2, 0), 0.008, Vector3(0, PI / 2.0, 0))


func _village(site: Dictionary) -> void:
	_house(site, Vector2(-26, -15), Vector3(6, 3.0, 7), 1.5)
	_house(site, Vector2(-41, -17), Vector3(7, 3.4, 6))
	_house(site, Vector2(-50, -2), Vector3(6, 3.0, 8), -1.0)
	_house(site, Vector2(-43, 16), Vector3(7, 3.2, 6), 1.0)
	_house(site, Vector2(-27, 16), Vector3(6, 2.8, 6))
	_fire(site, Vector2(-34, 1))
	var stone := U.mat(Color(0.42, 0.4, 0.38), 1.0)
	U.cyl(site["root"], 0.95, 0.9, Vector3(-25, 0.45, 2), stone, Vector3.ZERO, -1.0, 14)      # kuyu
	U.cyl(site["root"], 0.75, 0.92, Vector3(-25, 0.46, 2), U.mat(Color(0.02, 0.03, 0.05), 0.2), Vector3.ZERO, -1.0, 14)
	for z: float in [-0.9, 0.9]:
		U.box(site["root"], Vector3(0.12, 2.1, 0.12), Vector3(-25, 1.05, 2 + z), U.mat(Color(0.3, 0.2, 0.1)))
	U.box(site["root"], Vector3(1.6, 0.1, 2.4), Vector3(-25, 2.15, 2), U.mat(Color(0.35, 0.2, 0.1)))
	site["blocks"].append(Rect2(-25.9, 1.1, 1.8, 1.8))
	for k: Array in [[Vector2(-20, -6), Vector3(0.5, 1.0, 5.0)], [Vector2(-20, 9), Vector3(0.5, 1.0, 5.0)], [Vector2(-36, -9), Vector3(3.0, 1.1, 1.0)]]:
		_wall(site, k[0], k[1], Color(0.45, 0.42, 0.37))
	site["cover"] = [Vector2(-22.5, -6), Vector2(-22.5, 9), Vector2(-31, -14), Vector2(-36, -11.5), Vector2(-45, 4), Vector2(-37, 12), Vector2(-29, 4), Vector2(-39, -4), Vector2(-28, -7)]
	site["goal"] = Vector2(-37, 3)
	_sign(site, "AKPINAR KÖYÜ")


func _mill(site: Dictionary) -> void:
	var stone := U.mat(Color(0.6, 0.57, 0.5), 1.0)
	var wood := U.mat(Color(0.3, 0.19, 0.1), 0.9)
	var root: Node3D = site["root"]
	U.cyl(root, 3.4, 8.0, Vector3(-44, 4.0, 0), stone, Vector3.ZERO, 2.5, 20)
	U.cyl(root, 2.9, 2.4, Vector3(-44, 9.1, 0), wood, Vector3.ZERO, 0.1, 20)
	U.box(root, Vector3(0.1, 2.1, 1.2), Vector3(-40.65, 1.05, 0), wood)
	U.box(root, Vector3(0.1, 0.8, 0.8), Vector3(-41.0, 4.2, 0), U.glow(Color(1.0, 0.68, 0.28), 0.9))
	_sails = U.node(root, Vector3(-40.6, 7.4, 0))
	U.cyl(_sails, 0.18, 1.0, Vector3(-0.3, 0, 0), wood, Vector3(0, 0, PI / 2))
	for i in 4:
		var arm := U.node(_sails)
		arm.rotation.x = TAU * i / 4.0
		U.box(arm, Vector3(0.1, 5.2, 0.14), Vector3(0.1, 2.7, 0), wood)
		U.box(arm, Vector3(0.04, 4.0, 1.2), Vector3(0.1, 3.2, 0.62), U.mat(Color(0.75, 0.7, 0.58), 1.0))
	site["blocks"].append(Rect2(-47.2, -3.2, 6.4, 6.4))
	_house(site, Vector2(-30, -16), Vector3(8, 3.4, 8), 0.0)
	_house(site, Vector2(-32, 18), Vector3(6, 2.8, 5))
	_fire(site, Vector2(-33, 0))
	var sack := U.mat(Color(0.72, 0.64, 0.48), 1.0)
	for k: Vector2 in [Vector2(-26, 6), Vector2(-26, -6), Vector2(-38, 9)]:      # un çuvalları
		for i in 9:
			U.sphere(root, 0.46, Vector3(k.x + (i % 3 - 1) * 0.75, 0.3 + (i / 6) * 0.5, k.y + (i / 3 % 2) * 0.7 - 0.3), sack).scale = Vector3(1, 0.75, 0.8)
		site["blocks"].append(Rect2(k.x - 1.2, k.y - 0.8, 2.4, 1.6))
	U.box(root, Vector3(1.6, 0.12, 3.0), Vector3(-21, 0.9, 1), wood)      # araba
	for z: float in [-1.0, 1.0]:
		for x: float in [-0.9, 0.9]:
			U.cyl(root, 0.62, 0.1, Vector3(-21 + x, 0.62, 1 + z), wood, Vector3(0, 0, PI / 2), -1.0, 14)
	U.box(root, Vector3(1.6, 0.5, 0.08), Vector3(-21, 1.2, 2.5), wood)
	site["blocks"].append(Rect2(-22.1, -0.8, 2.2, 3.6))
	site["cover"] = [Vector2(-24, 1), Vector2(-28.5, 6), Vector2(-28.5, -6), Vector2(-40, 9), Vector2(-36, -11), Vector2(-38, -5), Vector2(-31, 13), Vector2(-39, 5)]
	site["goal"] = Vector2(-37, 1.5)
	_sign(site, "TAŞ DEĞİRMEN")


func _fort(site: Dictionary) -> void:
	var stone := U.mat(Color(0.46, 0.45, 0.43), 1.0)
	var root: Node3D = site["root"]
	U.box(root, Vector3(9, 4.2, 11), Vector3(-46, 2.1, 0), stone)
	for i in 6:
		for x: float in [-50.0, -42.0]:
			U.box(root, Vector3(1.0, 0.7, 1.0), Vector3(x, 4.5, -5.0 + i * 2.0), stone)
	U.box(root, Vector3(0.1, 2.3, 1.6), Vector3(-41.47, 1.15, 0), U.mat(Color(0.2, 0.12, 0.06)))
	for z: float in [-3.4, 3.4]:
		U.box(root, Vector3(0.1, 0.5, 1.2), Vector3(-41.47, 2.4, z), U.glow(Color(1.0, 0.68, 0.28), 0.9))
	U.cyl(root, 0.06, 5.0, Vector3(-42.2, 6.5, 0), U.mat(Color(0.3, 0.3, 0.3)), Vector3.ZERO, -1.0, 8)
	U.box(root, Vector3(0.04, 0.9, 1.6), Vector3(-42.2, 8.4, 0.85), U.mat(Color(0.2, 0.22, 0.24), 1.0))
	site["blocks"].append(Rect2(-50.5, -5.5, 9, 11))
	var cloth := U.mat(Color(0.4, 0.4, 0.3), 1.0)
	for z: float in [-15.0, 15.0]:      # çadırlar
		for s: float in [-1.0, 1.0]:
			U.box(root, Vector3(3.4, 0.06, 5.0), Vector3(-31 + 1.1 * s, 1.25, z), cloth, Vector3(0, 0, -0.95 * s))
		U.box(root, Vector3(0.08, 2.6, 0.08), Vector3(-31, 1.3, z + 2.5), U.mat(Color(0.3, 0.2, 0.1)))
		site["blocks"].append(Rect2(-32.8, z - 2.5, 3.6, 5.0))
	_fire(site, Vector2(-33, 6))
	var bag := Color(0.5, 0.45, 0.33)
	for k: Array in [[Vector2(-22, -6), Vector3(0.9, 1.05, 5.0)], [Vector2(-22, 6), Vector3(0.9, 1.05, 5.0)], [Vector2(-34, -7), Vector3(4.0, 1.05, 0.9)]]:
		_wall(site, k[0], k[1], bag)
		for i in 5:
			var long: bool = k[1].z > k[1].x
			U.sphere(root, 0.5, Vector3(k[0].x + (0.0 if long else (i - 2) * 0.8), 1.05, k[0].y + ((i - 2) * 1.0 if long else 0.0)), U.mat(bag, 1.0)).scale = Vector3(0.9, 0.4, 1.0)
	U.box(root, Vector3(1.1, 0.08, 1.8), Vector3(-37, 0.85, 0), U.mat(Color(0.33, 0.21, 0.11)))      # masa
	for z: float in [-0.75, 0.75]:
		U.box(root, Vector3(0.9, 0.82, 0.08), Vector3(-37, 0.41, z), U.mat(Color(0.33, 0.21, 0.11)))
	U.sphere(root, 0.09, Vector3(-37, 1.05, 0.6), U.glow(Color(1.0, 0.8, 0.4), 3.0))
	site["blocks"].append(Rect2(-37.6, -0.9, 1.2, 1.8))
	site["cover"] = [Vector2(-24.5, -6), Vector2(-24.5, 6), Vector2(-34, -9.5), Vector2(-28, -11), Vector2(-28, 11), Vector2(-39.5, 4), Vector2(-39.5, -3), Vector2(-30, 0)]
	site["goal"] = Vector2(-37, 0)
	_sign(site, "ESKİ KARAKOL")


# ---------------------------------------------------------------- baskın

## i: hangi yer. who: esirin görünüşü (boşsa masada defter durur).
func start(i: int, who: Dictionary) -> void:
	clear()
	active = i
	var n := mini(COUNT + (day.state.day - 1) / 4 + day.players.size() - 1, COUNT_MAX)
	var spots: Array = sites[i]["cover"].duplicate()
	for k in n:
		var at: Vector2 = spots.pop_at(_rng.randi() % spots.size())
		var p := Passenger.new()
		add_child(p)
		p.setup(_rng, false, {"female": false, "hair": k % 3, "mustache": k % 2 == 0, "beard": k % 3 == 0, "glasses": false, "skin": k % 3,
				"shirt": 0, "pants": 0, "uniform": true, "enemy": true, "rifle": true, "lantern": true})
		p.position = world(i, at)
		p.rotation.y = _rng.randf() * TAU
		men.append({"p": p, "hp": 2 if k == 0 else 1, "at": at, "shot": _rng.randf_range(1.0, 3.0), "move": _rng.randf_range(2.0, 6.0)})
	if not who.is_empty():
		hostage = Passenger.new()
		add_child(hostage)
		hostage.setup(_rng, false, who)
		hostage.position = world(i, sites[i]["goal"])
		hostage.rotation.y = (sites[i]["xf"] as Transform3D).basis.get_euler().y - PI / 2.0
		hostage.cuffed = true
		hostage.set_marker("ESİR", Color(1.0, 0.85, 0.4))
	show_book(who.is_empty())


func show_book(on: bool) -> void:
	if on and _book == null:
		_book = U.node(sites[2]["root"], Vector3(-37, 0.92, -0.1))
		U.box(_book, Vector3(0.26, 0.06, 0.36), Vector3.ZERO, U.mat(Color(0.5, 0.07, 0.05), 0.6))
		U.box(_book, Vector3(0.24, 0.045, 0.34), Vector3(0.015, 0.002, 0), U.mat(Color(0.9, 0.86, 0.72), 1.0))
	elif not on and _book != null:
		_book.queue_free()
		_book = null


func clear() -> void:
	for m: Dictionary in men:
		if is_instance_valid(m["p"]):
			m["p"].queue_free()
	men.clear()
	if hostage != null and is_instance_valid(hostage):
		hostage.queue_free()
	hostage = null
	show_book(false)
	active = -1
	alert = false


func alive() -> Array:
	return men.filter(func(m): return m["hp"] > 0)


func targets() -> Array:
	return alive().map(func(m): return m["p"])


## Evlerin arkası korur.
func sees(from: Vector3, to: Vector3) -> bool:
	if active < 0:
		return true
	var a := local(active, from)
	var b := local(active, to)
	for r: Rect2 in sites[active]["blocks"]:
		if r.size.x * r.size.y < 12.0:      # alçak duvarların üstünden ateş edilir
			continue
		for i in 24:
			if r.has_point(a.lerp(b, (i + 0.5) / 24.0)):
				return false
	return true


func on_shot(person) -> bool:
	for m: Dictionary in men:
		if m["p"] != person or m["hp"] <= 0:
			continue
		alert = true
		m["hp"] -= 1
		if m["hp"] > 0:
			day.who().message.emit("İsabet! Komutan hâlâ ayakta.")
			return true
		person.fall()
		var rest := alive().size()
		day.announce("Düşman düştü! Kalan: %d" % rest if rest > 0 else "Hepsi etkisiz! %s" % day.stories.goal_text(), 4.0)
		return true
	return false


func _players() -> Array:
	return day.players.filter(func(p): return p.on_ground and not p.down)


func update(delta: float) -> void:
	show_all(delta)
	if active < 0 or alive().is_empty():
		return
	var foes := _players()
	if foes.is_empty():
		return
	for m: Dictionary in alive():
		var p = m["p"]
		var near = foes[0]
		for q in foes:
			if q.camera.global_position.distance_to(p.position) < near.camera.global_position.distance_to(p.position):
				near = q
		var eye: Vector3 = near.camera.global_position
		var d: float = eye.distance_to(p.position)
		if not alert and d < NOTICE:
			alert = true
			day.announce("Seni fark ettiler! Siper al (C), ateş et.", 4.0)
			day.events._alarm.play()
		if not alert:
			continue
		if not p.is_walking():
			p.rotation.y = lerp_angle(p.rotation.y, atan2(-(eye.x - p.position.x), -(eye.z - p.position.z)), minf(delta * 6.0, 1.0))
			m["move"] -= delta
			if m["move"] <= 0.0:
				m["move"] = _rng.randf_range(4.0, 8.0)
				_relocate(m)
		m["shot"] -= delta
		if m["shot"] <= 0.0 and d < 42.0:
			m["shot"] = _rng.randf_range(SHOOT_EVERY.x, SHOOT_EVERY.y)
			if not sees(p.position + Vector3(0, 1.4, 0), eye):
				continue
			p.muzzle()
			day.events._alarm.play()
			var luck: float = (HIT_LOW if near.crouch else (HIT_MOVE if near.moving else HIT_STAND)) * day.riders.HIT_LEVEL[day.state.level] * (0.6 if d > 24.0 else 1.0)
			if _rng.randf() < luck:
				day.player_hit(_rng.randf_range(HURT.x, HURT.y), near)


## Önü açık başka bir siperin arkasına geçer.
func _relocate(m: Dictionary) -> void:
	var free: Array = sites[active]["cover"].filter(func(c): return not men.any(func(o): return o["hp"] > 0 and o["at"].distance_to(c) < 1.5) and c.distance_to(m["at"]) < 17.0)
	free = free.filter(func(c): return range(20).all(func(i): return not sites[active]["blocks"].any(func(r): return r.grow(0.35).has_point(m["at"].lerp(c, i / 19.0)))))
	if free.is_empty():
		return
	m["at"] = free[_rng.randi() % free.size()]
	m["p"].walk([world(active, m["at"])], 3.4)


## Değirmenin kanatları döner, uzaktaki yer çizilmez: herkesin ekranında.
func show_all(delta: float) -> void:
	_sails.rotation.x = fposmod(_sails.rotation.x + delta * 0.5, TAU)
	var at: Vector3 = train.cars[0]["node"].global_position
	for site: Dictionary in sites:
		site["root"].visible = (site["xf"] as Transform3D).origin.distance_to(at) < 420.0
