extends Node3D
## Haydarpaşa garının içi ve Cer Atölyesi: bekleme salonu, usta, işçiler, vinç.
## Yükseltmeleri trenin kasasından alırız; işçiler gelip takar, yeni vagonu vinç getirir.

const U = preload("res://scripts/util.gd")
const Passenger = preload("res://scripts/passenger.gd")
const Builder = preload("res://scripts/train_builder.gd")
const Floors = preload("res://scripts/floors.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Crane = preload("res://scripts/crane.gd")

const Y := 1.3                   # zemin (peronla aynı)
const HIGH := 5.4                # duvar yüksekliği
const WORK_TIME := 6.0           # işçilerin çekiç salladığı süre (sn)
const PACE := 4.6                # işçilerin yürüyüşü (m/sn)
const DESK := Vector3(9.6, Y, -8.2)
const GATE := Vector3(6.0, Y, -11.0)         # atölyenin perona açılan kapısı
const SIDE_X := Crane.SIDE_X     # yeni vagonun geldiği yan hat
## Vinç: [bitiş anı (sn)] sırasıyla: vagon gelir, kanca iner, kalkar, trene döner, iner, kanca çekilir
const T_ROLL := 6.0
const T_HOOK := 7.5
const T_LIFT := 10.0
const T_SWING := 14.0
const T_LOWER := 17.0
const T_END := 19.0
const LIFT := 3.4
const SLIDE_TIME := 3.0          # sıra değişirken yerinde kalan vagonların kayması (sn)

var day
var train
var track
var job := {}                    # {id, state: go/work/back/crane/bolts, t}
var queue: Array = []
var _root: Node3D
var _crew: Array = []
var _homes: Array = []
var _walking: Array = []         # trenin içinde yürüyen işçiler
var _hits := 0.0
var _sparks: Array = []
var crane                        # crane.gd; yük teslimatı da bunu kullanır
var _resting := false
var _landed := false
var _hammer: AudioStreamPlayer
var _people: Array = []
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	track = day.track
	_rng.randomize()
	_root = U.node(self)
	_root.transform = track.transform_at(track.stations[0]["offset"])
	_build_walls()
	_build_hall()
	_build_shop()
	Crane.rails(track, self, track.stations[0]["offset"], [Crane.SIDE_X, Crane.CRANE_X], track.SIDING)
	U.bake(_root)
	crane = Crane.new()
	add_child(crane)
	crane.setup(track, train)
	crane.rest(float(track.stations[0]["offset"]) - 74.0)
	_plan_walk()
	_hammer = Sfx.player(self, Sfx.clack(), -5.0)
	_hammer.pitch_scale = 1.9
	for i in 3:
		var p: CPUParticles3D = train._particles(self, Vector3.ZERO, 16, 0.35, Color(1.0, 0.75, 0.25), 0.02)
		p.spread = 60.0
		p.gravity = Vector3(0, -6.0, 0)
		p.initial_velocity_max = 2.6
		_sparks.append(p)
	var desk := U.node(_root, DESK + Vector3(0, 1.1, 0))
	train.interactables.append({"node": desk, "radius": 0.95, "kind": "workshop", "platform": true})
	if not day.guest:
		_make_people()


# ---------------------------------------------------------------- insanlar

func _person(look: Dictionary, at: Vector3, yaw: float, marker: String = "", sitting: bool = false) -> Passenger:
	var p := Passenger.new()
	add_child(p)
	p.setup(_rng, sitting, look)
	p.position = _root.transform * at
	p.rotation.y = _root.transform.basis.get_euler().y + yaw
	if marker != "":
		p.set_marker(marker, Color(1.0, 0.85, 0.5))
	if sitting:      # bankta oturanlar kımıldamaz
		p.set_process(false)
	return p


func _make_people() -> void:
	var plain := {"female": false, "hair": 0, "mustache": true, "beard": false, "glasses": false, "skin": 1, "shirt": 1, "pants": 1}
	var chief := plain.duplicate()
	chief.merge({"hair": 3, "beard": true, "glasses": true, "shirt": 6}, true)
	_people.append(_person(chief, DESK + Vector3(0, 0, -0.85), PI, "BAŞUSTA"))
	for i in 3:
		var look := plain.duplicate()
		look.merge({"hair": [0, 1, 2][i], "mustache": i != 2, "beard": i == 1, "skin": i, "shirt": 1, "pants": 0}, true)
		var home := Vector3([12.6, 14.2, 15.6][i], Y, [-14.0, -14.2, -8.6][i])
		var p := _person(look, home, [0.0, 0.0, PI / 2.0][i], "USTA")
		_homes.append([_root.transform * home, p.rotation.y])
		_crew.append(p)
	var clerk := plain.duplicate()
	clerk.merge({"glasses": true, "shirt": 5}, true)
	_people.append(_person(clerk, Vector3(9.2, Y, 9.0), 0.0))
	for i in 3:
		var look := plain.duplicate()
		look.merge({"female": i == 1, "hair": i, "mustache": i == 0, "shirt": 2 + i, "pants": 2}, true)
		_people.append(_person(look, Vector3(11.35 if i < 2 else 12.55, Y, [2.2, 3.4, 5.2][i]), PI / 2.0 if i < 2 else -PI / 2.0, "", true))


# ---------------------------------------------------------------- bina

## z boyunca uzanan duvar; boşluklar: [z0, z1, alt, üst]
func _wall_z(x: float, z0: float, z1: float, high: float, thick: float, m: Material, holes: Array) -> void:
	var z := z0
	for h: Array in holes:
		_slab(Vector3(x, 0, 0), Vector2(z, h[0]), Vector2(0, high), thick, m, true)
		_slab(Vector3(x, 0, 0), Vector2(h[0], h[1]), Vector2(0, h[2]), thick, m, true)
		_slab(Vector3(x, 0, 0), Vector2(h[0], h[1]), Vector2(h[3], high), thick, m, true)
		z = h[1]
	_slab(Vector3(x, 0, 0), Vector2(z, z1), Vector2(0, high), thick, m, true)


func _wall_x(z: float, x0: float, x1: float, high: float, thick: float, m: Material, holes: Array) -> void:
	var x := x0
	for h: Array in holes:
		_slab(Vector3(0, 0, z), Vector2(x, h[0]), Vector2(0, high), thick, m, false)
		_slab(Vector3(0, 0, z), Vector2(h[0], h[1]), Vector2(0, h[2]), thick, m, false)
		_slab(Vector3(0, 0, z), Vector2(h[0], h[1]), Vector2(h[3], high), thick, m, false)
		x = h[1]
	_slab(Vector3(0, 0, z), Vector2(x, x1), Vector2(0, high), thick, m, false)


func _slab(at: Vector3, along: Vector2, up: Vector2, thick: float, m: Material, on_z: bool) -> void:
	var size := along.y - along.x
	var tall := up.y - up.x
	if size < 0.01 or tall < 0.01:
		return
	var mid := (along.x + along.y) / 2.0
	var box := Vector3(thick, tall, size) if on_z else Vector3(size, tall, thick)
	U.box(_root, box, Vector3(at.x if on_z else mid, Y + (up.x + up.y) / 2.0, mid if on_z else at.z), m)


const WINDOWS := [[-3.9, -2.5], [2.6, 4.0], [5.4, 6.8]]      # peron yüzündeki pencereler

func _build_walls() -> void:
	var stone := U.mat(Color(0.74, 0.66, 0.5), 0.95)
	var trim := U.mat(Color(0.86, 0.8, 0.66), 0.9)
	var plaster := U.mat(Color(0.88, 0.84, 0.72), 0.95)
	var brick := U.mat(Color(0.5, 0.27, 0.2), 1.0)
	var slate := U.mat(Color(0.16, 0.18, 0.22), 0.8)
	var holes: Array = []
	for w: Array in WINDOWS:
		holes.append([w[0], w[1], 1.0, 3.7])
	holes.insert(1, [-1.1, 1.1, 0.0, 3.3])
	# Peron yüzü: dışı taş, içi sıva
	_wall_z(6.1, -5.0, 9.8, HIGH, 0.2, stone, holes)
	_wall_z(6.25, -5.0, 9.8, HIGH, 0.1, plaster, holes)
	_wall_z(6.1, -17.2, -5.0, HIGH, 0.2, stone, [[-16.0, -13.6, 1.4, 3.4], [-12.2, -9.8, 0.0, 3.5], [-8.6, -6.2, 1.4, 3.4]])
	_wall_z(6.25, -17.2, -5.0, HIGH, 0.1, brick, [[-16.0, -13.6, 1.4, 3.4], [-12.2, -9.8, 0.0, 3.5], [-8.6, -6.2, 1.4, 3.4]])
	# Salonun ve atölyenin öteki duvarları
	_wall_x(9.75, 6.1, 15.2, HIGH, 0.2, plaster, [])
	_wall_z(15.2, -5.0, 9.8, HIGH, 0.2, plaster, [[-1.2, 1.2, 0.0, 3.2]])
	_wall_x(-4.95, 6.1, 19.4, HIGH, 0.12, plaster, [[8.4, 10.8, 0.0, 3.2]])
	_wall_x(-5.07, 6.1, 19.4, HIGH, 0.12, brick, [[8.4, 10.8, 0.0, 3.2]])
	_wall_x(-17.1, 6.1, 19.4, HIGH, 0.2, brick, [])
	_wall_z(19.4, -17.2, -5.0, HIGH, 0.2, brick, [])
	# Temel ve çatılar
	U.box(_root, Vector3(9.4, Y, 14.8), Vector3(10.6, Y / 2.0 - 0.01, 2.4), stone)
	U.box(_root, Vector3(13.6, Y, 12.2), Vector3(12.7, Y / 2.0 - 0.01, -11.1), stone)
	U.box(_root, Vector3(9.6, 0.15, 15.0), Vector3(10.6, Y + HIGH + 0.05, 2.4), plaster)
	U.box(_root, Vector3(13.8, 0.15, 12.3), Vector3(12.7, Y + HIGH + 0.05, -11.1), slate)
	for side: float in [-1.0, 1.0]:      # dik arduvaz çatı
		U.box(_root, Vector3(6.2, 0.18, 15.2), Vector3(10.6 + 2.45 * side, Y + HIGH + 1.75, 2.4), slate, Vector3(0, 0, -0.62 * side))
		U.box(_root, Vector3(7.9, 0.18, 12.4), Vector3(12.7 + 3.45 * side, Y + HIGH + 1.35, -11.1), slate, Vector3(0, 0, -0.38 * side))
	for z: float in [9.8, -5.0, -17.2]:      # kalkan duvarları
		var middle := 10.6 if z > -4.0 else 12.7
		var wide := 9.4 if z > -4.0 else 13.4
		for k in 8:
			var w := wide * (1.0 - k / 8.0)
			U.box(_root, Vector3(w, 0.42 if z > -4.0 else 0.34, 0.2), Vector3(middle, Y + HIGH + 0.2 + k * (0.42 if z > -4.0 else 0.34), z), stone if z > 0.0 else brick)
	# Kuleler
	for z: float in [9.0, -4.6]:
		U.cyl(_root, 1.0, 5.6, Vector3(6.75, Y + HIGH + 2.9, z), stone, Vector3.ZERO, -1.0, 16)
		U.cyl(_root, 1.12, 0.25, Vector3(6.75, Y + 8.6, z), trim, Vector3.ZERO, -1.0, 16)
		U.cyl(_root, 1.25, 3.2, Vector3(6.75, Y + 12.6, z), slate, Vector3.ZERO, 0.02, 16)
	# Silmeler, pencere kemerleri
	for y: float in [0.25, 4.3, HIGH - 0.1]:
		if y > 0.5:
			U.box(_root, Vector3(0.12, 0.16, 27.0), Vector3(5.97, Y + y, -3.7), trim)
	for w: Array in WINDOWS + [[-16.0, -13.6], [-8.6, -6.2]]:
		var mid: float = (w[0] + w[1]) / 2.0
		var wide: float = w[1] - w[0]
		var hall := mid > -5.0
		var low := 1.0 if hall else 1.4
		var top := 3.7 if hall else 3.4
		U.box(_root, Vector3(0.3, 0.1, wide + 0.3), Vector3(5.98, Y + low - 0.05, mid), trim)
		for i in 7:
			var a := lerpf(-1.25, 1.25, i / 6.0)
			U.box(_root, Vector3(0.1, 0.3, 0.32), Vector3(5.98, Y + top - 0.05 + cos(a) * 0.28, mid + sin(a) * wide * 0.53), trim, Vector3(a, 0, 0))
		for k in 3:
			U.box(_root, Vector3(0.05, top - low, 0.05), Vector3(6.15, Y + (low + top) / 2.0, w[0] + wide * k / 2.0), U.mat(Color(0.25, 0.15, 0.08)))
		for y: float in [low + 0.9, low + 1.8]:
			U.box(_root, Vector3(0.05, 0.05, wide), Vector3(6.15, Y + y, mid), U.mat(Color(0.25, 0.15, 0.08)))
		var glass := U.box(_root, Vector3(0.02, top - low, wide), Vector3(6.12, Y + (low + top) / 2.0, mid), U.dry_glass())
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Kapı çerçeveleri ve tabelalar
	for d: Array in [[0.0, 2.2, 3.3, "BEKLEME SALONU"], [-11.0, 2.4, 3.5, "CER ATÖLYESİ"]]:
		for side: float in [-1.0, 1.0]:
			U.box(_root, Vector3(0.4, d[2], 0.2), Vector3(6.05, Y + d[2] / 2.0, d[0] + side * (d[1] / 2.0 + 0.1)), trim)
		U.box(_root, Vector3(0.42, 0.25, d[1] + 0.4), Vector3(6.05, Y + d[2] + 0.1, d[0]), trim)
		U.box(_root, Vector3(0.08, 0.5, 3.6), Vector3(5.88, Y + d[2] + 0.55, d[0]), U.mat(Color(0.08, 0.2, 0.45)))
		U.label(_root, d[3], Vector3(5.83, Y + d[2] + 0.55, d[0]), 0.0085, Vector3(0, -PI / 2, 0))
		var lamp := U.sphere(_root, 0.13, Vector3(5.75, Y + d[2] + 1.1, d[0]), U.glow(Color(1.0, 0.85, 0.55), 1.6))
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	U.box(_root, Vector3(0.1, 0.8, 5.4), Vector3(5.9, Y + 5.3, 0.0), U.mat(Color(0.08, 0.2, 0.45)))
	U.label(_root, "HAYDARPAŞA", Vector3(5.83, Y + 5.3, 0.0), 0.018, Vector3(0, -PI / 2, 0))


func _light(at: Vector3, energy: float, reach: float, color: Color = Color(1.0, 0.83, 0.58)) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 60.0
	lamp.distance_fade_length = 15.0
	_root.add_child(lamp)


func _build_hall() -> void:
	var wood := U.mat(Color(0.36, 0.2, 0.1), 0.5)
	var brass := U.mat(Color(0.85, 0.65, 0.22), 0.35, 0.85)
	var pale := U.mat(Color(0.9, 0.87, 0.78), 0.3)
	var dark := U.mat(Color(0.28, 0.12, 0.1), 0.3)
	U.box(_root, Vector3(8.95, 0.02, 14.6), Vector3(10.7, Y + 0.002, 2.4), pale)
	for i in 9:      # dama taşlı zemin
		for k in 15:
			if (i + k) % 2 == 0:
				U.box(_root, Vector3(0.98, 0.012, 0.96), Vector3(6.8 + i * 0.98, Y + 0.012, -4.45 + k * 0.97), dark)
	# Ahşap lambri ve sütunlar
	for part: Vector2 in [Vector2(-4.85, -1.3), Vector2(1.3, 9.6)]:
		U.box(_root, Vector3(0.06, 1.05, part.y - part.x), Vector3(15.06, Y + 0.525, (part.x + part.y) / 2.0), wood)
		U.box(_root, Vector3(0.1, 0.06, part.y - part.x), Vector3(15.05, Y + 1.07, (part.x + part.y) / 2.0), brass)
	for z: float in [-4.6, -1.7, 1.7, 5.0, 8.0]:
		U.cyl(_root, 0.17, HIGH - 0.5, Vector3(14.85, Y + HIGH / 2.0 - 0.1, z), pale, Vector3.ZERO, 0.14, 14)
		U.box(_root, Vector3(0.44, 0.2, 0.44), Vector3(14.85, Y + HIGH - 0.35, z), brass)
	for z: float in [-3.4, 0.0, 3.4, 6.8]:      # tavan kirişleri
		U.box(_root, Vector3(9.0, 0.3, 0.3), Vector3(10.7, Y + HIGH - 0.17, z), wood)
	for x: float in [8.4, 10.7, 13.0]:
		U.box(_root, Vector3(0.22, 0.2, 14.6), Vector3(x, Y + HIGH - 0.12, 2.4), wood)
	# Avizeler
	for z: float in [-1.6, 5.0]:
		U.cyl(_root, 0.02, 1.1, Vector3(10.7, Y + HIGH - 0.6, z), brass, Vector3.ZERO, -1.0, 6)
		U.cyl(_root, 0.55, 0.05, Vector3(10.7, Y + HIGH - 1.2, z), brass, Vector3.ZERO, -1.0, 20)
		for i in 10:
			var a := TAU * i / 10.0
			U.sphere(_root, 0.07, Vector3(10.7 + cos(a) * 0.5, Y + HIGH - 1.1, z + sin(a) * 0.5), U.glow(Color(1.0, 0.86, 0.58), 1.5))
		_light(Vector3(10.7, Y + HIGH - 1.7, z), 3.4, 10.0)
	# Sokak kapısı
	U.box(_root, Vector3(0.1, 3.1, 2.3), Vector3(15.25, Y + 1.55, 0), wood)
	for z: float in [-0.56, 0.56]:
		U.box(_root, Vector3(0.04, 1.5, 0.8), Vector3(15.18, Y + 2.0, z), U.mat(Color(0.1, 0.14, 0.22), 0.1, 0.3))
		U.sphere(_root, 0.05, Vector3(15.15, Y + 1.05, z * 0.25), brass)
	U.label(_root, "ÇIKIŞ", Vector3(15.05, Y + 3.45, 0), 0.007, Vector3(0, -PI / 2, 0), Color(1.0, 0.88, 0.55))
	# Saat
	U.cyl(_root, 0.62, 0.1, Vector3(15.05, Y + 4.3, 0), brass, Vector3(0, 0, PI / 2), -1.0, 28)
	U.cyl(_root, 0.54, 0.12, Vector3(15.03, Y + 4.3, 0), U.glow(Color(0.95, 0.92, 0.8), 0.35), Vector3(0, 0, PI / 2), -1.0, 28)
	for i in 12:
		var a := TAU * i / 12.0
		U.box(_root, Vector3(0.02, 0.09, 0.025), Vector3(14.96, Y + 4.3 + cos(a) * 0.45, sin(a) * 0.45), U.mat(Color(0.05, 0.05, 0.05)), Vector3(-a, 0, 0))
	U.box(_root, Vector3(0.02, 0.3, 0.035), Vector3(14.95, Y + 4.42, 0.06), U.mat(Color(0.05, 0.05, 0.05)), Vector3(-0.5, 0, 0))
	U.box(_root, Vector3(0.02, 0.42, 0.025), Vector3(14.95, Y + 4.12, 0.1), U.mat(Color(0.05, 0.05, 0.05)), Vector3(0.5, 0, 0))
	# Gişeler
	U.box(_root, Vector3(6.6, 1.1, 0.5), Vector3(10.6, Y + 0.55, 8.35), wood)
	U.box(_root, Vector3(6.7, 0.07, 0.62), Vector3(10.6, Y + 1.12, 8.33), brass)
	U.box(_root, Vector3(6.6, 0.5, 0.4), Vector3(10.6, Y + 2.85, 8.38), wood)
	for i in 4:
		U.box(_root, Vector3(0.16, 1.5, 0.4), Vector3(7.4 + i * 2.13, Y + 1.87, 8.38), wood)
	for i in 3:
		for k in 7:
			U.cyl(_root, 0.012, 1.45, Vector3(7.75 + i * 2.13 + k * 0.24, Y + 1.87, 8.3), brass, Vector3.ZERO, -1.0, 6)
		U.label(_root, ["GİŞE 1", "GİŞE 2", "EMANET"][i], Vector3(8.47 + i * 2.13, Y + 2.86, 8.16), 0.006, Vector3(0, PI, 0), Color(1.0, 0.86, 0.45))
	# Kalkış levhası
	U.box(_root, Vector3(3.8, 1.2, 0.08), Vector3(10.6, Y + 4.2, 9.6), U.mat(Color(0.05, 0.08, 0.07)))
	U.label(_root, "KALKIŞ:  KARAYEL\nİZMİT  •  ESKİŞEHİR  •  HAYDARPAŞA", Vector3(10.6, Y + 4.2, 9.54), 0.006, Vector3(0, PI, 0), Color(0.95, 0.92, 0.8))
	# Sırt sırta banklar
	for side: float in [-1.0, 1.0]:
		U.box(_root, Vector3(0.5, 0.07, 4.6), Vector3(11.95 + 0.6 * side - 0.0, Y + 0.45, 3.8), wood)
	U.box(_root, Vector3(0.12, 0.95, 4.6), Vector3(11.95, Y + 0.75, 3.8), wood)
	for z: float in [1.6, 3.8, 6.0]:
		U.box(_root, Vector3(1.6, 0.42, 0.08), Vector3(11.95, Y + 0.21, z), U.mat(Color(0.12, 0.12, 0.13), 0.5, 0.5))
	# Afişler
	for info: Array in [[-3.9, "ANADOLU\nHATTI", Color(0.62, 0.2, 0.12)], [-2.6, "İSTANBUL\nBAĞDAT", Color(0.12, 0.3, 0.42)], [3.35, "ESKİŞEHİR\nLÜLETAŞI", Color(0.5, 0.42, 0.14)], [6.5, "HARP\nBONOSU", Color(0.2, 0.35, 0.2)]]:
		U.box(_root, Vector3(0.05, 1.7, 1.15), Vector3(15.05, Y + 2.35, info[0]), brass)
		U.box(_root, Vector3(0.06, 1.6, 1.05), Vector3(15.04, Y + 2.35, info[0]), U.mat(info[2], 0.9))
		U.box(_root, Vector3(0.065, 0.5, 0.85), Vector3(15.035, Y + 2.65, info[0]), U.mat((info[2] as Color).lightened(0.45), 0.9))
		U.box(_root, Vector3(0.07, 0.2, 0.55), Vector3(15.03, Y + 2.55, info[0]), U.mat(Color(0.05, 0.05, 0.06)))
		U.cyl(_root, 0.05, 0.07, Vector3(15.03, Y + 2.72, info[0] + 0.18), U.mat(Color(0.05, 0.05, 0.06)), Vector3(0, 0, PI / 2), -1.0, 10)
		U.label(_root, info[1], Vector3(14.99, Y + 1.98, info[0]), 0.0042, Vector3(0, -PI / 2, 0), Color(0.98, 0.93, 0.78))
	# Saksılar
	for at: Vector3 in [Vector3(7.0, Y, 1.9), Vector3(7.0, Y, -1.9), Vector3(14.3, Y, -4.2), Vector3(14.3, Y, 7.6)]:
		U.cyl(_root, 0.2, 0.45, at + Vector3(0, 0.22, 0), brass, Vector3.ZERO, 0.28, 14)
		for i in 9:
			var a := i * 2.4
			U.box(_root, Vector3(0.09, 0.02, 0.95), at + Vector3(sin(a) * 0.32, 0.95 + 0.12 * (i % 3), cos(a) * 0.32), U.mat(Color(0.12, 0.34, 0.15), 0.8), Vector3(-0.75, a, 0))


func _build_shop() -> void:
	var iron := U.mat(Color(0.2, 0.21, 0.23), 0.5, 0.6)
	var steel := U.mat(Color(0.55, 0.56, 0.6), 0.35, 0.8)
	var wood := U.mat(Color(0.42, 0.27, 0.14), 0.8)
	var brass := U.mat(Color(0.85, 0.65, 0.22), 0.35, 0.85)
	U.box(_root, Vector3(13.2, 0.02, 12.0), Vector3(12.75, Y + 0.002, -11.05), U.mat(Color(0.3, 0.29, 0.28), 1.0))
	for x: float in [9.5, 12.7, 15.9]:      # çelik makaslar
		U.box(_root, Vector3(0.14, 0.2, 12.0), Vector3(x, Y + HIGH - 0.35, -11.05), iron)
		for i in 8:
			U.box(_root, Vector3(0.07, 0.07, 1.6), Vector3(x, Y + HIGH - 0.65, -16.3 + i * 1.5), iron, Vector3(0.45 if i % 2 else -0.45, 0, 0))
		U.box(_root, Vector3(0.12, 0.12, 12.0), Vector3(x, Y + HIGH - 1.0, -11.05), iron)
	for at: Vector3 in [Vector3(9.0, Y + 3.7, -8.6), Vector3(14.4, Y + 3.7, -12.0)]:
		U.cyl(_root, 0.04, 1.2, at + Vector3(0, 0.75, 0), iron, Vector3.ZERO, -1.0, 6)
		U.cyl(_root, 0.34, 0.2, at + Vector3(0, 0.15, 0), iron, Vector3.ZERO, 0.08, 16)
		U.sphere(_root, 0.1, at, U.glow(Color(1.0, 0.9, 0.65), 2.0))
		_light(at - Vector3(0, 0.3, 0), 3.2, 9.5, Color(1.0, 0.88, 0.68))
	# Başustanın masası, kara tahta
	U.box(_root, Vector3(2.0, 0.08, 0.85), DESK + Vector3(0, 0.86, 0), wood)
	for x: float in [-0.9, 0.9]:
		U.box(_root, Vector3(0.1, 0.84, 0.75), DESK + Vector3(x, 0.42, 0), wood)
	U.box(_root, Vector3(1.8, 0.6, 0.05), DESK + Vector3(0, 0.5, 0.38), wood)
	for i in 4:
		U.box(_root, Vector3(0.42, 0.006, 0.3), DESK + Vector3(-0.5 + i * 0.33, 0.905 + i * 0.004, 0.03 * (i % 2)), U.mat(Color(0.35, 0.5, 0.72) if i % 2 else Color(0.93, 0.9, 0.8), 0.9), Vector3(0, 0.3 * i - 0.4, 0))
	U.cyl(_root, 0.05, 0.24, DESK + Vector3(0.82, 1.02, 0.1), brass, Vector3.ZERO, 0.03, 12)
	U.sphere(_root, 0.08, DESK + Vector3(0.82, 1.2, 0.1), U.glow(Color(1.0, 0.82, 0.5), 1.6))
	U.label(_root, "YÜKSELTME VE YENİ VAGON", DESK + Vector3(0, 0.6, 0.42), 0.0042, Vector3.ZERO, Color(1.0, 0.86, 0.45))
	U.box(_root, Vector3(3.2, 1.5, 0.06), Vector3(13.4, Y + 2.2, -5.18), wood)
	U.box(_root, Vector3(3.0, 1.3, 0.08), Vector3(13.4, Y + 2.2, -5.19), U.mat(Color(0.05, 0.1, 0.08), 0.95))
	U.label(_root, "HAYDARPAŞA CER ATÖLYESİ\nMutfak  •  Lokomotif  •  Vagon\nVIP, bar, otel ve üst katlar", Vector3(13.4, Y + 2.2, -5.25), 0.0055, Vector3(0, PI, 0), Color(0.9, 0.93, 0.88))
	# Tamirdeki kazan
	var boiler := Vector3(16.4, Y, -13.2)
	U.cyl(_root, 0.95, 4.2, boiler + Vector3(0, 1.5, 0), U.mat(Color(0.32, 0.15, 0.1), 0.7, 0.4), Vector3(PI / 2, 0, 0), -1.0, 26)
	for z: float in [-2.0, -0.7, 0.7, 2.0]:
		U.cyl(_root, 0.98, 0.1, boiler + Vector3(0, 1.5, z), steel, Vector3(PI / 2, 0, 0), -1.0, 26)
	U.cyl(_root, 0.8, 0.04, boiler + Vector3(0, 1.5, 2.12), U.mat(Color(0.03, 0.03, 0.03)), Vector3(PI / 2, 0, 0), -1.0, 20)
	for i in 12:
		var a := TAU * i / 12.0
		U.sphere(_root, 0.035, boiler + Vector3(cos(a) * 0.88, 1.5 + sin(a) * 0.88, 2.12), U.glow(Color(1.0, 0.35, 0.08), 1.6) if i < 3 else steel)
	for z: float in [-1.4, 1.4]:
		U.box(_root, Vector3(1.7, 0.55, 0.3), boiler + Vector3(0, 0.27, z), wood)
	# Tekerlek takımları
	for k in 3:
		var at := Vector3(8.2 + k * 1.15, Y, -15.9)
		U.cyl(_root, 0.07, 1.5, at + Vector3(0, 0.45, 0), steel, Vector3(PI / 2, 0, 0))
		for z: float in [-0.6, 0.6]:
			U.cyl(_root, 0.45, 0.1, at + Vector3(0, 0.45, z), iron, Vector3(PI / 2, 0, 0), -1.0, 24)
			U.cyl(_root, 0.36, 0.12, at + Vector3(0, 0.45, z), U.mat(Color(0.6, 0.09, 0.07)), Vector3(PI / 2, 0, 0), -1.0, 20)
			U.cyl(_root, 0.12, 0.16, at + Vector3(0, 0.45, z), brass, Vector3(PI / 2, 0, 0), -1.0, 14)
	# Tezgâh, mengene, takımlar
	U.box(_root, Vector3(3.6, 0.1, 0.8), Vector3(13.4, Y + 0.88, -15.3), wood)
	for x: float in [11.8, 13.4, 15.0]:
		U.box(_root, Vector3(0.12, 0.85, 0.7), Vector3(x, Y + 0.42, -15.3), wood)
	U.box(_root, Vector3(0.2, 0.22, 0.3), Vector3(12.3, Y + 1.04, -15.1), iron)
	U.cyl(_root, 0.02, 0.4, Vector3(12.3, Y + 1.06, -14.88), steel, Vector3(0, 0, PI / 2), -1.0, 6)
	U.box(_root, Vector3(3.4, 1.3, 0.05), Vector3(13.4, Y + 2.0, -16.95), wood)
	for i in 9:
		var x := 11.95 + i * 0.36
		U.box(_root, Vector3(0.04, 0.5 + 0.1 * (i % 3), 0.03), Vector3(x, Y + 2.0, -16.9), steel if i % 2 else wood)
		U.box(_root, Vector3(0.16, 0.08, 0.05), Vector3(x, Y + 2.3, -16.9), iron)
	# Örs ve ocak
	var forge := Vector3(18.0, Y, -7.2)
	U.box(_root, Vector3(1.4, 0.8, 1.2), forge + Vector3(0, 0.4, 0), U.mat(Color(0.45, 0.25, 0.18), 1.0))
	U.box(_root, Vector3(1.0, 0.06, 0.8), forge + Vector3(0, 0.82, 0), U.glow(Color(1.0, 0.35, 0.06), 1.5))
	U.box(_root, Vector3(1.4, 0.8, 1.2), forge + Vector3(0, 2.6, 0), iron)
	U.box(_root, Vector3(0.5, 2.4, 0.5), forge + Vector3(0.2, 3.6, 0), iron)
	U.cyl(_root, 0.22, 0.5, Vector3(16.6, Y + 0.25, -7.7), wood, Vector3.ZERO, -1.0, 12)
	U.box(_root, Vector3(0.6, 0.16, 0.22), Vector3(16.6, Y + 0.6, -7.7), iron)
	U.cyl(_root, 0.09, 0.3, Vector3(16.2, Y + 0.6, -7.7), iron, Vector3(0, 0, PI / 2), 0.02, 10)


# ---------------------------------------------------------------- yürünen yerler

func _plan_walk() -> void:
	var walk: Array = [Rect2(5.6, -1.0, 1.4, 2.0), Rect2(6.5, -4.7, 8.2, 12.6),      # salon
			Rect2(5.6, -12.1, 1.4, 2.2), Rect2(6.5, -16.8, 12.5, 11.4), Rect2(8.6, -5.8, 2.0, 1.6)]
	var blocks: Array = [Rect2(11.05, 1.5, 1.8, 4.6), Rect2(6.7, 1.6, 0.6, 0.6), Rect2(6.7, -2.2, 0.6, 0.6), Rect2(14.0, -4.5, 0.6, 0.6), Rect2(14.0, 7.3, 0.6, 0.6),
			Rect2(8.55, -9.4, 2.1, 1.65), Rect2(15.4, -15.5, 2.0, 4.6), Rect2(7.6, -16.8, 3.4, 1.7), Rect2(11.5, -16.8, 3.8, 2.0),
			Rect2(17.2, -7.9, 1.8, 1.5), Rect2(16.0, -8.0, 0.9, 0.6)]
	train.halls[0] = {"walk": walk, "blocks": blocks, "roofs": [Rect2(5.9, -17.3, 13.8, 27.3), Rect2(5.3, 10.8, 3.6, 16.2)]}
	for i in range(1, track.stations.size()):
		train.halls[i] = {"walk": [], "blocks": [], "roofs": [Rect2(5.3, 10.8, 3.6, 16.2)]}


# ---------------------------------------------------------------- alışveriş

## Şu an alışveriş yapılabilir mi? "" (evet) ya da sebebi.
func closed_why() -> String:
	if day.guest:
		return "" if day.phase in ["start", "ready", "done"] else "Atölye yalnız Haydarpaşa'dayken çalışır."
	if day.phase == "done" or (not day._started and day.phase in ["start", "ready"]):
		return ""
	return "Atölye yalnız Haydarpaşa'dayken çalışır."


func buy(id: String, player) -> void:
	var why := closed_why()
	if why == "":
		why = Upgrades.why_not(id, day.state.owned, day.cash)
	if why != "":
		day.tell(player, why)
		return
	var item := Upgrades.info(id)
	day.pay_cash(int(item[3]), str(item[1]))
	day.state.owned.append(id)
	train._snd_clack.play()
	if id == "belge":      # kâğıt iş: hemen geçerli
		train.add_upgrade(id)
		day.orders._ding.play()
		day.announce("%s alındı: kasadan %d kr. Artık vagonların üstüne ikinci kat koyabilirsin." % [item[1], item[3]], 6.0)
		return
	queue.append(id)
	day.announce("%s alındı: kasadan %d kr. %s" % [item[1], item[3], "Vinç getiriyor!" if id in Upgrades.CRANED else "Ustalar yola çıktı."], 5.0)


## Ustalar ya da vinç çalışıyor mu? (tren kalkamaz)
func busy() -> String:
	if job.is_empty() and queue.is_empty():
		return ""
	if job.get("state", "") == "bolts" and job["id"] == "duzen":
		return "Gevşek kavramaları sık: " + ", ".join(loose().map(func(i): return train.joints[i]["name"]))
	if job.get("state", "") == "bolts":
		return "Yeni vagonun kavraması gevşek: 4 cıvatayı sık! (trenin en arkası)"
	if job.get("state", "") == "back":
		return ""
	return "Ustalar hâlâ çalışıyor, biraz bekle."


## Durak ortasının trenin burnuna uzaklığı.
func _center() -> float:
	return wrapf(train.distance - float(track.stations[0]["offset"]), -track.length / 2.0, track.length / 2.0)


func _s(index: int, z: float = 0.0) -> float:
	return float(train.cars[index]["start"]) + float(train.cars[index]["length"]) / 2.0 + z


## İşin yeri: içeri girilecek kapının s'si (-1: dışarıda çalışılır) ve üç ustanın duracağı yerler (x, s).
func _plan(id: String) -> Array:
	var k: int = train.KITCHEN
	var one: int = train.index_of("v1")
	match id:
		"buzdolabi":
			return [_s(train.LUGGAGE), [Vector2(0.35, _s(k, 1.7)), Vector2(0.35, _s(k, 2.3)), Vector2(-0.3, _s(k, 1.2))]]
		"izgara":
			return [_s(train.LUGGAGE), [Vector2(0.35, _s(k, -2.4)), Vector2(0.35, _s(k, -1.7)), Vector2(-0.3, _s(k, -1.0))]]
		"doner":
			return [_s(train.LUGGAGE), [Vector2(0.35, _s(k, 0.3)), Vector2(0.35, _s(k, 0.9)), Vector2(-0.3, _s(k, -0.3))]]
		"kebap":
			return [_s(train.LUGGAGE), [Vector2(-0.35, _s(k, 0.6)), Vector2(-0.35, _s(k, 1.2)), Vector2(0.3, _s(k, 0.0))]]
		"tatli":
			return [_s(train.LUGGAGE), [Vector2(-0.35, _s(k, 2.0)), Vector2(-0.35, _s(k, 2.8)), Vector2(0.3, _s(k, 1.4))]]
		"camasir":
			return [_s(train.STORAGE, 3.4), [Vector2(-0.35, _s(train.STORAGE, 0.8)), Vector2(-0.35, _s(train.STORAGE, 1.4)), Vector2(0.35, _s(train.STORAGE, 1.0))]]
		"raf":
			return [_s(train.STORAGE, 3.4), [Vector2(-0.35, _s(train.STORAGE, -2.6)), Vector2(-0.35, _s(train.STORAGE, -0.8)), Vector2(0.35, _s(train.STORAGE, -1.6))]]
		"koltuk":
			return [_s(one, 5.9), [Vector2(0.3, _s(one, 3.0)), Vector2(-0.3, _s(one, 0.4)), Vector2(0.3, _s(one, -2.2))]]
		"zirh":
			return [-1.0, [Vector2(2.3, _s(2, -2.0)), Vector2(2.3, _s(2, 2.0)), Vector2(2.3, _s(3, 0.0))]]
		"tender":
			return [-1.0, [Vector2(2.3, _s(1, -1.4)), Vector2(2.3, _s(1, 0.2)), Vector2(2.3, _s(1, 1.8))]]
	return [-1.0, [Vector2(2.4, 1.6), Vector2(2.4, 2.8), Vector2(2.4, 4.0)]]      # lokomotif


func _start(id: String) -> void:
	if id in Upgrades.CRANED:
		day.freight.clear_left()
		job = {"id": id, "state": "crane", "t": 0.0}
		return
	job = {"id": id, "state": "go", "t": 0.0, "there": 0}
	var plan := _plan(id)
	for i in _crew.size():
		var p = _crew[i]
		var goal: Vector2 = plan[1][i]
		p.carry("koli" if i == 0 else "")
		var gate: Vector3 = _root.transform * (GATE + Vector3(0.6, 0, 0.0))
		var out: Vector3 = _root.transform * (GATE + Vector3(-1.4, 0, 0.5 * (i - 1)))
		if plan[0] < 0.0:
			p.walk([gate, out, _stand(goal)], PACE, _arrived.bind(p, goal), i * 0.35)
		else:
			var door := float(plan[0])
			p.walk([gate, out, _stand(Vector2(2.9, door)), _stand(Vector2(2.1, door))], PACE, func():
				_walking.append(p)
				var path: Array[Vector2] = [Vector2(1.2, door), Vector2(0.0, door), Vector2(0.0, goal.y), goal]
				p.walk_rail(train, Vector2(2.0, door), path, 3.6, _arrived.bind(p, goal)), i * 0.5)


## Perondaki (x, s) noktasının dünyadaki yeri.
func _stand(at: Vector2) -> Vector3:
	return train.walker_transform(at.x, at.y, 0.95).origin


func _arrived(p, goal: Vector2) -> void:
	job["there"] = int(job.get("there", 0)) + 1
	p.set_meta("goal", goal)
	var side := 1.0 if goal.x > 0.0 and goal.x < 2.0 else -1.0
	if _walking.has(p):
		p.face_rail(goal + Vector2(side, 0))
	else:
		p.rotation.y = _root.transform.basis.get_euler().y + PI / 2.0
	p.carry("")
	if int(job["there"]) >= _crew.size():
		job["state"] = "work"
		job["t"] = 0.0


func _send_back() -> void:
	job["state"] = "back"
	job["there"] = 0
	var plan := _plan(job["id"])
	for i in _crew.size():
		var p = _crew[i]
		var goal: Vector2 = p.get_meta("goal")
		var finish := func(): p.rotation.y = _homes[i][1]; job["there"] = int(job.get("there", 0)) + 1
		var home: Array = [_root.transform * (GATE + Vector3(-1.4, 0, 0.5 * (i - 1))), _root.transform * (GATE + Vector3(0.6, 0, 0)), _homes[i][0]]
		if plan[0] < 0.0:
			p.walk(home, PACE, finish, i * 0.3)
		else:
			var door := float(plan[0])
			var path: Array[Vector2] = [Vector2(0.0, goal.y), Vector2(0.0, door), Vector2(1.2, door), Vector2(2.4, door)]
			p.walk_rail(train, goal, path, 3.4, func():
				_walking.erase(p)
				p.rail_train = null      # yine perondayız
				p.walk(home, PACE, finish))


# ---------------------------------------------------------------- her kare

## Trenin içindeki ustalar (kapılar onlara açılır).
func walkers() -> Array:
	return _walking.filter(func(p): return is_instance_valid(p)).map(func(p): return p.rail_pos.y)


func update(delta: float) -> void:
	if job.is_empty() and not queue.is_empty() and (day.freight.lift.is_empty() or not queue[0] in Upgrades.CRANED):
		_start(queue.pop_front())
	if not job.is_empty():
		job["t"] += delta
		match job["state"]:
			"work":
				if job["t"] >= WORK_TIME:
					train.add_upgrade(job["id"])
					day.orders._ding.play()
					day.announce("%s takıldı! %s" % [Upgrades.info(job["id"])[1], Upgrades.info(job["id"])[2]], 6.0)
					_send_back()
			"back":
				if int(job["there"]) >= _crew.size():
					job = {}
			"crane":
				if job["id"] == "duzen":
					if job["t"] >= _order_time():
						job["state"] = "bolts"
						train.yard = false
						day.kitchen.move_fire()
						day.announce("Vagonlar yerinde! Şimdi değişen %d kavramanın cıvatalarını sık." % new_links(job["from"], job["order"]).size(), 8.0)
				elif job["t"] >= T_END and Floors.DECK_ON.has(job["id"]):
					var id: String = job["id"]
					job = {}
					train.add_upgrade(id)
					day._bell.play()
					day.announce("%s yerine oturdu! Döner merdivenden çık." % Upgrades.info(id)[1], 7.0)
				elif job["t"] >= T_END:
					job["state"] = "bolts"
					day.announce("Vagon indi! Kavramasını sıkıştır: trenin en arkasında 4 cıvata.", 8.0)
			"bolts":
				if loose().is_empty() and job["id"] == "duzen":
					job = {}
					day._bell.play()
					day.announce("Tren yeni düzeniyle hazır!", 5.0)
				elif loose().is_empty():
					_joined(job["id"])
	show_all(delta)


## Atölye işinden sonra hâlâ gevşek duran kavramalar (kaçıncı kavrama).
func loose() -> Array:
	var list: Array = new_links(job["from"], job["order"]) if job.get("id", "") == "duzen" else [train.joints.size() - 1]
	return list.filter(func(i): return train.joints[i]["bolts"].any(func(b): return b["state"] != 0))


## Yeni vagon bağlandı.
func _joined(id: String) -> void:
	job = {}
	train.add_upgrade(id)
	train.give_starters([] if id in ["yuk", "otel"] else ["havyar", "cikolata", "puro"] if id == "vip" else ["s_raki", "s_konyak", "s_viski", "s_cin", "s_vermut", "s_sampanya", "s_limon"])
	train.refresh_kit()
	train.jolt(0.2)
	day._bell.play()
	day.announce("%s trene eklendi! %s" % [Upgrades.info(id)[1], Upgrades.info(id)[2]], 7.0)
	day.wagon_joined(id)


## Vinç, kıvılcım ve sesler: herkesin kendi ekranında.
func show_all(delta: float) -> void:
	var near: bool = _root.position.distance_to(train.cars[2]["node"].global_position) < 420.0
	if visible != near:
		visible = near
	var state: String = job.get("state", "")
	for i in _sparks.size():
		_sparks[i].emitting = state == "work" and i < 2 and fmod(job["t"] + i * 0.3, 0.6) < 0.2
	if state == "work":
		_hits -= delta
		if _hits <= 0.0:
			_hits = 0.3
			_hammer.pitch_scale = _rng.randf_range(1.6, 2.2)
			_hammer.play()
		var spots: Array = _plan(job["id"])[1]
		for i in _sparks.size():
			var at: Vector2 = spots[i]
			var reach := 0.55 if at.x > 0.0 and at.x < 2.0 else -0.55
			_sparks[i].global_position = train.walker_transform(at.x + reach, at.y, Builder.FLOOR + 0.9 if absf(at.x) < 2.0 else 1.6).origin
	if state == "crane":
		_resting = false
		crane.work(true)
		if Floors.DECK_ON.has(job["id"]):
			_run_deck(job["t"])
		elif job["id"] == "duzen":
			_run_order(job["t"])
		else:
			_run_crane(job["t"])
		return
	_landed = false
	if not _resting:
		_resting = true
		_tidy()
		crane.rest(crane.at)
	if day.freight.lift.is_empty():
		crane.work(false, state == "bolts")


## İkinci kat yan hattan kaldırılır, vagonun üstüne iner.
func _run_deck(t: float) -> void:
	var index: int = train.index_of(Floors.DECK_ON[job["id"]])
	if index < 0:
		return
	var down := -Builder.DECK + 0.1      # yan hattaki arabanın üstünde
	var x := lerpf(SIDE_X, 0.0, smoothstep(T_LIFT, T_SWING, t))
	var y := down
	var z := 90.0 * pow(1.0 - minf(t / T_ROLL, 1.0), 2.0)
	if t >= T_HOOK:
		y = lerpf(down, 1.0, smoothstep(T_HOOK, T_LIFT, t))
	if t >= T_SWING:
		y = 1.0 - smoothstep(T_SWING, T_LOWER, t)
	var top := y + 6.3
	var hook := 9.0
	if t >= T_ROLL and t < T_HOOK:
		hook = lerpf(9.0, top, smoothstep(T_ROLL, T_HOOK, t))
	elif t >= T_HOOK and t < T_LOWER:
		hook = top
	elif t >= T_LOWER:
		hook = lerpf(top, 9.0, smoothstep(T_LOWER, T_END, t))
	crane.pose(train.distance - _s(index), x, hook, t >= T_HOOK and t < T_LOWER)
	if t < T_LOWER:
		_landed = false
	elif not _landed:
		_landed = true
		train._snd_clack.play()
		train.jolt(0.3)
	train.hang_deck(job["id"], Vector3(x, y, z))


func _run_crane(t: float) -> void:
	var index: int = train.attach_wagon(job["id"])
	var car: Dictionary = train.cars[index]
	if not car.has("hang") and t < T_LOWER and not _landed:
		car["hang"] = Vector3(SIDE_X, 0, 90.0)
		for bolt: Dictionary in train.joints[-1]["bolts"]:
			bolt["state"] = 1
			bolt["time"] = 9999.0
	var x := SIDE_X
	var y := 0.0
	var z := 0.0
	var hook := 9.0
	var slings := false
	if t < T_ROLL:
		z = 90.0 * pow(1.0 - t / T_ROLL, 2.0)
	elif t < T_HOOK:
		hook = lerpf(9.0, 5.1, smoothstep(T_ROLL, T_HOOK, t))
	elif t < T_LIFT:
		y = LIFT * smoothstep(T_HOOK, T_LIFT, t)
		slings = true
	elif t < T_SWING:
		y = LIFT
		x = lerpf(SIDE_X, 0.0, smoothstep(T_LIFT, T_SWING, t))
		slings = true
	elif t < T_LOWER:
		x = 0.0
		y = LIFT * (1.0 - smoothstep(T_SWING, T_LOWER, t))
		slings = true
	else:
		x = 0.0
		hook = lerpf(5.1, 9.0, smoothstep(T_LOWER, T_END, t))
	if t >= T_HOOK and t < T_LOWER:
		hook = 5.1 + y
	crane.pose(train.distance - _s(index), x, hook, slings)
	if t < T_LOWER:
		car["hang"] = Vector3(x, y, z)
		car["sway"] = sin(t * 1.9) * 0.02 if y > 0.1 else 0.0
	elif not _landed:
		_landed = true
		car.erase("hang")
		train._snd_clack.play()
		train.jolt(0.25)
		train.refresh_kit()


# ---------------------------------------------------------------- vagon düzeni

## Vagonların sırası şu an değiştirilebilir mi? "" (evet) ya da sebebi.
func order_why() -> String:
	if closed_why() != "":
		return closed_why()
	if not job.is_empty() or not queue.is_empty():
		return "Atölye şu an başka işle uğraşıyor, bitmesini bekle."
	if day.guest:
		return ""
	if day.phase == "start" or day.boarding.active:
		return "Yolcular daha yerleşiyor, birazdan."
	if day.depot.busy or not day.freight.lift.is_empty():
		return "Yükleme bitsin, sonra."
	for p in day.players:
		if p.on_ground or p.up or not p.stair.is_empty() or (not p.on_platform() and p.pos.y > 7.9):
			return "Vagonlarda ya da ray kenarında kimse kalmasın."
	return ""


## Yerinden oynaması gereken en az vagon: sırası bozulmayan en uzun dizi yerinde kalır, gerisini vinç taşır.
static func moved(from: Array, to: Array) -> Array:
	var best: Array = []
	for tag: String in to:      # best[i]: i. vagonda biten en uzun dizi
		var mine: Array = []
		for chain: Array in best:
			if from.find(chain[-1]) < from.find(tag) and chain.size() > mine.size():
				mine = chain
		best.append(mine + [tag])
	var keep: Array = []
	for chain: Array in best:
		if chain.size() > keep.size():
			keep = chain
	return to.filter(func(t): return not keep.has(t))


## Yeni sırada başka vagona bağlanan kavramalar (kaçıncı kavrama).
static func new_links(from: Array, to: Array) -> Array:
	var a: Array = ["tender"] + from
	var b: Array = ["tender"] + to
	return range(to.size()).filter(func(i): return a.find(b[i]) + 1 != a.find(b[i + 1]))


func reorder(tags: Array, player) -> void:
	var from: Array = train.order()
	var same: Array = tags.duplicate()
	var now: Array = from.duplicate()
	same.sort()
	now.sort()
	if same != now or tags == from:
		return
	var why := order_why()
	if why != "":
		day.tell(player, why, 4.0)
		return
	day.state.order = tags.duplicate()
	day.freight.clear_left()
	train.arrange(tags)
	job = {"id": "duzen", "state": "crane", "t": 0.0, "from": from, "order": tags.duplicate()}
	for i: int in new_links(from, tags):
		for bolt: Dictionary in train.joints[i]["bolts"]:
			bolt["state"] = 1
			bolt["time"] = 9999.0
	train.yard = true
	day.announce("Vinç vagonların yerini değiştiriyor. Perondan izle, yaklaşma!", 5.0)


## Bir vagonun kaldırılıp konması kaç saniye sürer.
func _each() -> float:
	return clampf(4.6 - 0.35 * moved(job["from"], job["order"]).size(), 2.6, 4.2)


func _order_time() -> float:
	return moved(job["from"], job["order"]).size() * 2.0 * _each() + SLIDE_TIME


## Önce taşınacaklar yan hatta yeni yerlerinin hizasına konur, kalanlar kayar, sonra taşınanlar araya iner.
func _run_order(t: float) -> void:
	var old: Dictionary = train.starts_for(job["from"])
	var new: Dictionary = train.starts_for(job["order"])
	var list: Array = moved(job["from"], job["order"])
	var each := _each()
	var half := list.size() * each
	var slid := smoothstep(half, half + SLIDE_TIME, t)
	for tag: String in job["order"]:
		if not list.has(tag):
			train.car_tagged(tag)["slide"] = (float(old[tag]) - float(new[tag])) * (1.0 - slid)
	var now := 0      # vincin uğraştığı vagon
	if t < half:
		now = int(t / each)
	elif t >= half + SLIDE_TIME:
		now = mini(int((t - half - SLIDE_TIME) / each), list.size() - 1)
	for k in list.size():
		var car: Dictionary = train.car_tagged(list[k])
		var back := float(old[list[k]]) - float(new[list[k]])
		var tall: bool = train.tall(list[k])
		var lift := 3.6 if tall else 4.3
		var out := clampf(t / each - k, 0.0, 1.0)
		var into := clampf((t - half - SLIDE_TIME) / each - k, 0.0, 1.0)
		var u := out if into <= 0.0 else into
		var side := smoothstep(0.38, 0.7, u)
		var x := SIDE_X * (side if into <= 0.0 else 1.0 - side)
		var y := lift * (smoothstep(0.18, 0.38, u) - smoothstep(0.7, 0.9, u))
		var z := back * (1.0 - smoothstep(0.34, 0.72, out))
		if into >= 0.9:
			car.erase("hang")
			if not car.has("down"):
				car["down"] = true
				train._snd_clack.play()
				train.jolt(0.2)
		else:
			car["hang"] = Vector3(x, y, z)
			car["sway"] = sin(t * 1.9) * 0.02 if y > 0.1 else 0.0
		if k == now:
			var top := (7.4 if tall else 5.1) + y
			var hook := lerpf(10.5, top, smoothstep(0.0, 0.18, u) - smoothstep(0.9, 1.0, u))
			if u >= 1.0 or u <= 0.0:
				hook = 10.5
			var goal: float = train.distance - float(new[list[k]]) - float(car["length"]) / 2.0 - z
			crane.pose(lerpf(crane.at, goal, minf(0.2 + smoothstep(0.0, 0.18, u), 1.0)), x, hook, u > 0.18 and u < 0.9)


func _tidy() -> void:
	for car: Dictionary in train.cars:
		car.erase("slide")
		car.erase("down")
		car.erase("hang")


# ---------------------------------------------------------------- internet

func net_state() -> Dictionary:
	return {"job": {} if job.is_empty() else {"id": job["id"], "state": job["state"], "t": snappedf(job["t"], 0.25), "from": job.get("from", []), "order": job.get("order", [])}, "owned": day.state.owned.duplicate(), "lift": day.freight.net_state()}


func net_apply(s: Dictionary) -> void:
	day.state.owned = s["owned"].duplicate()
	day.freight.net_apply(s["lift"])
	var now: Dictionary = s["job"]
	if now.is_empty() or job.get("id", "") != now["id"] or job.get("state", "") != now["state"]:
		job = now.duplicate()
	elif absf(job["t"] - now["t"]) > 0.6:
		job["t"] = now["t"]


func net_update(delta: float) -> void:
	if not job.is_empty():
		job["t"] += delta
	show_all(delta)
