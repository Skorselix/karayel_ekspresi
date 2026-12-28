extends Node3D
## Duraklar: peronda bekleyenler, trenden inip giden ya da jandarmaya teslim
## edilenler, binip oturanlar.

const Passenger = preload("res://scripts/passenger.gd")
const Papers = preload("res://scripts/papers.gd")
const Builder = preload("res://scripts/train_builder.gd")
const Floors = preload("res://scripts/floors.gd")

const PLATFORM_Y := 1.3          # peron yüksekliği (yerden)
const QUEUE_GAP := 0.42           # aynı kapıdan geçenler arası süre (sn)
const BAD_SHARE := Vector2(0.1, 0.18)   # binenlerin ne kadarı sorunlu (arananlar dahil, en çok beşte bir)
const RICH_LEAST := 0.35         # VIP ve bar bundan boş kalmaz: parasını çıkarsın
const SPAWN_EVERY := 2           # kaç karede bir yolcu üretilir (takılmasın)
const ROUTE := [1, 2, 0]         # sırayla uğranan duraklar; 0 = Haydarpaşa (hem ilk hem son)
const JANDARMA_SPOT := Vector3(4.7, PLATFORM_Y, -7.0)   # durak ortasına göre

signal finished(alighted: int, boarded: int)

var track
var train
var orders
var luggage                      # luggage.gd
var hotel                        # hotel.gd: otel vagonunun misafirleri
var stories                      # stories.gd: rüşvet teklif edecek yolcu
var day_data: Dictionary
var guards: Dictionary = {}      # durak numarası -> iki jandarma
var waiting: Dictionary = {}     # durak numarası -> bekleyen yolcular
var active := false
var _moving := {}                # inip binen kişi -> "in" / "bin" (vurulursa sayaç şaşmasın)
var _fallen: Array = []          # peronda vurulup düşenler
var arrested := 0                # son durakta jandarmaya verilen

var _station := 0
var _alighting := 0              # henüz trenden inmemiş
var _boarding := 0               # henüz kapıdan girmemiş
var _alighted := 0
var _boarded := 0
var _close_timer := 0.0
var _bag_time := 0.0
var _rng := RandomNumberGenerator.new()
var _plan: Array = []            # üretilecek yolcular: spawn_one'ın girdileri
var _tick := 0

var share := 0.45                # kalkışta dolu koltuk payı (zorluğa göre: state.gd, LEVELS)
static var fill := Vector2.ZERO  # deneme için: sıfır değilse payı bu aralık belirler


func setup(the_track, the_train, the_day_data: Dictionary, people: bool = true) -> void:
	track = the_track
	train = the_train
	day_data = the_day_data
	_rng.randomize()
	if people:
		for i in track.stations.size():
			_make_jandarma(i)


## Her durakta otomatik tüfekli iki jandarma bekler.
func _make_jandarma(index: int) -> void:
	var xf: Transform3D = track.transform_at(track.stations[index]["offset"])
	guards[index] = []
	for i in 2:
		var person := Passenger.new()
		add_child(person)
		person.setup(_rng, false, {"female": false, "hair": i, "mustache": i == 0, "beard": false,
				"glasses": false, "skin": 1 - i, "shirt": 0, "pants": 0, "uniform": true, "rifle": true})
		person.set_meta("post", xf * (JANDARMA_SPOT + Vector3(0, 0, i * 1.1)))
		person.set_meta("facing", xf.basis.get_euler().y + PI / 2.0)
		person.position = person.get_meta("post")
		person.rotation.y = person.get_meta("facing")
		person.set_marker("JANDARMA", Color(0.75, 0.88, 1.0))
		guards[index].append(person)


## Jandarma trene biner, tutuklunun yanına gider, onu önüne katıp indirir.
func _fetch(guard, seat: Dictionary, door: Dictionary, partner) -> void:
	_alighting += 1
	var car: Node3D = seat["car"]
	var floor_y := Builder.FLOOR
	var z: float = door["z"]
	var front: float = train.path_down(seat)[-1].z      # yolcunun koridora çıktığı yer
	var outside := Vector3(2.55, PLATFORM_Y - track.RAIL_TOP, z)
	var beside := front + (0.75 if z > front else -0.75)      # kapı tarafında durur
	guard.reparent(car)
	guard.walk([outside, Vector3(1.45, floor_y, z)] + train.lane(car, z, beside),
			3.0, _escort.bind(guard, seat, door, partner), 1.0)
	if partner != null:
		partner.walk([car.transform * (outside + Vector3(0.5, 0, 0.7))], 3.0, Callable(), 1.6)      # kapıda bekler


func _escort(guard, seat: Dictionary, door: Dictionary, partner) -> void:
	var floor_y := Builder.FLOOR
	var z: float = door["z"]
	var outside := Vector3(2.55, PLATFORM_Y - track.RAIL_TOP, z)
	door["time"] = 0.0
	_alight(seat, door)
	guard.walk(train.lane(seat["car"], guard.position.z, z) + [Vector3(1.45, floor_y, z), outside], 1.5, _guard_out.bind(guard), 1.6)
	if partner != null:
		partner.walk([partner.get_meta("post")], 1.5, func(): partner.rotation = Vector3(0, partner.get_meta("facing"), 0), 4.5)


func _guard_out(guard) -> void:
	if guard.get_meta("fetching", false):
		guard.set_meta("fetching", false)
		_alighting -= 1
	guard.reparent(self)
	guard.walk([guard.get_meta("post")], 1.6, func(): guard.rotation = Vector3(0, guard.get_meta("facing"), 0))


## Bir duraktan binenlerin gidebileceği duraklar (hattın devamındakiler).
func destinations(index: int) -> Array:
	return ROUTE.slice(0, 2) if index == 0 else ROUTE.slice(ROUTE.find(index) + 1)


## Durakta kaç kişi beklesin ki kalkışta koltukların istenen payı dolu olsun?
func crowd_for(index: int, rich: bool) -> int:
	var total := 0
	var staying := 0
	for seat: Dictionary in train.seats:
		if (seat["car_no"] > train.WAGON_COUNT) != rich or not train.seat_open(seat) or seat.get("shut", false):
			continue
		total += 1
		var p = seat["person"]
		if p != null and p.dest != index and p.status in ["new", "ok"]:
			staying += 1
	var part := (maxf(share, RICH_LEAST) if rich else share) if fill == Vector2.ZERO else _rng.randf_range(fill.x, fill.y)
	return maxi(ceili(total * part) - staying, 0)


## Kalabalığı sıraya koyar; update() birkaç karede bir birini perona getirir. now: hemen hepsi.
func plan_crowd(index: int, wanted: Dictionary, all_wanted: Array, now: bool = false) -> void:
	for rich: bool in [false, true]:
		var count := crowd_for(index, rich)
		if not rich and not wanted.is_empty():
			count = maxi(count, 1)
		var bad := roundi(count * _rng.randf_range(BAD_SHARE.x, BAD_SHARE.y)) if not rich else int(_rng.randf() < 0.5)
		for n in count:
			var who: Dictionary = wanted if n == 0 and not rich else {}
			_plan.append([index, who, all_wanted, rich, "bozuk" if n < bad else "temiz"])
	if now:
		while not _plan.is_empty():
			_spawn_one.callv(_plan.pop_front())


## wanted: bu duraktan binecek aranan. all_wanted: eşkali kimseyle karışmasın diye hepsi.
## rich: VIP yolcular; yalnız VIP salonuna ve bara binerler.
func spawn_waiting(index: int, count: int, wanted: Dictionary = {}, all_wanted: Array = [], rich: bool = false) -> void:
	var special := _rng.randi_range(0, count - 1) if not wanted.is_empty() else -1
	for n in count:
		_spawn_one(index, wanted if n == special else {}, all_wanted, rich, "-")


func _spawn_one(index: int, who: Dictionary, all_wanted: Array, rich: bool, kind: String) -> void:
	var list: Array = waiting.get(index, [])
	var center: float = track.stations[index]["offset"]
	var dests := destinations(index)
	if who.get("secret", false):      # izi sürülecek kadar uzun yolculuk etsin
		dests = [dests[-1]]
	var names: Array = dests.map(func(i): return track.stations[i]["name"])
	# Kapıların denk geleceği yerlerin civarında beklerler
	var mine: Array = train.passenger_cars().filter(func(i): return train.cars[i].get("rich", false) == rich)
	var car: Dictionary = train.cars[mine[_rng.randi() % mine.size()]] if not mine.is_empty() else train.cars[2]
	var along: float = train.stop_mid - float(car["start"]) - float(car["length"]) / 2.0 + _rng.randf_range(-8.0, 7.0)
	var xf: Transform3D = track.transform_at(center + along)
	var look := Papers.random_look(_rng)
	if not who.is_empty():
		look = who["look"].duplicate()
	else:      # masum biri arananla aynı eşkalde olmasın
		while all_wanted.any(func(w): return Papers.mug(w["look"]) == Papers.mug(look)):
			look = Papers.random_look(_rng)
	if rich:
		look["rich"] = true
	var person := Passenger.new()
	add_child(person)
	person.setup(_rng, false, look)
	look["case"] = _rng.randi_range(0, 4)
	person.papers = Papers.make(_rng, look, day_data, track.stations[index]["name"], names, who, kind)
	while rich and person.papers["inside"] != "":      # zenginin valizini uşağı taşır
		person.papers = Papers.make(_rng, look, day_data, track.stations[index]["name"], names, who, kind)
	if rich:
		person.papers["bag"] = false
	if not who.is_empty():
		person.papers["wanted"] = who
	if stories != null:
		stories.dress(person, index, rich)
	if person.papers["bag"]:
		person.hold_case(true)
	var to := names.find(person.papers["to"])
	person.dest = dests[to] if to >= 0 else dests[_rng.randi() % dests.size()]
	person.position = xf * Vector3(_rng.randf_range(2.8, 5.2), PLATFORM_Y, 0)
	person.rotation.y = xf.basis.get_euler().y + PI / 2.0 + _rng.randf_range(-0.4, 0.4)
	var near: bool = train.cars[2]["node"].global_position.distance_to(person.position) < 420.0
	person.visible = near
	person.set_process(near)
	list.append(person)
	waiting[index] = list


## Tren perondayken ve durduğunda çağrılır. leg: kaçıncı ayak (ilk kalkışta -1).
func start(index: int, leg: int) -> void:
	active = true
	_station = index
	_alighting = 0
	_boarding = 0
	_alighted = 0
	_boarded = 0
	arrested = 0
	_close_timer = 0.0
	_bag_time = 0.0
	train.set_platform_doors(true)

	var doors: Array = []
	for i: int in train.passenger_cars():
		var info: Dictionary = train.cars[i]
		for z: float in info["doors"]:
			doors.append({"car": info["node"], "z": z, "time": 1.0, "rich": info["rich"]})

	# 1) İnecekler: durağı gelenler ve indirilmesine karar verilenler
	var free_guards: Array = guards[index].duplicate()
	var prisoners := 0
	for seat in train.seats:
		if seat["person"] != null and seat["person"].status == "arrested":
			prisoners += 1
	var final := leg == ROUTE.size() - 1
	for seat in train.seats:
		var person = seat["person"]
		if person == null:
			continue
		var out: bool = person.status in ["rejected", "arrested", "down", "wounded"]
		if leg >= 0 and (final or ROUTE.find(person.dest) <= leg):
			out = true
		if not out:
			continue
		if orders != null:
			orders.cancel_for(person)
		if person.status in ["down", "wounded"]:      # sedyeyle alınır
			seat["person"] = null
			train.remove_talk(person)
			luggage.take(person)
			person.queue_free()
			arrested += 1
			continue
		if person.status == "arrested" and not free_guards.is_empty():
			var guard = free_guards.pop_front()
			guard.set_meta("fetching", true)
			var partner = null
			if prisoners == 1 and not free_guards.is_empty():
				partner = free_guards.pop_front()
			_fetch(guard, seat, _nearest_door(doors, seat["car"], Vector3(0, 0, seat["pos"].z)), partner)
			continue
		_alight(seat, _nearest_door(doors, seat["car"], Vector3(0, 0, seat["pos"].z)))

	# 2) Binecekler
	var queue: Array = waiting.get(index, [])
	var left_behind: Array = []
	for guard in guards[index]:
		guard.visible = true
		guard.set_process(true)
	for person in queue:
		person.visible = true
		person.set_process(true)
		var door := {}
		var seat := {}
		var best := INF
		for d in doors:
			if d["rich"] != person.rich:
				continue
			var car: Node3D = d["car"]
			var dist: float = person.position.distance_to(car.transform * Vector3(1.5, Builder.FLOOR, d["z"]))
			if dist < best:
				var free: Array = train.free_seats(car)
				if _trouble(person):      # belalılar alt katta oturur
					free = free.filter(func(q): return not q.has("needs"))
				elif free.any(func(q): return q.has("room")) and _rng.randf() < 0.75:      # parası olan oda ister
					free = free.filter(func(q): return q.has("room"))
				if not free.is_empty():
					best = dist
					door = d
					seat = free[_rng.randi() % free.size()]
		if door.is_empty():
			left_behind.append(person)
		else:
			_board(person, seat, door)
	waiting[index] = left_behind


func _trouble(person) -> bool:
	return person.papers.has("wanted") or person.papers.has("story") or person.papers.get("armed", false) or person.papers.get("problem", "") == "wanted"


## Uzaktaki duraklarda bekleyenler ne çizilir ne hesaplanır (hız için).
func cull(train_pos: Vector3) -> void:
	for index: int in waiting:
		var near: bool = track.pos_at(track.stations[index]["offset"]).distance_to(train_pos) < 420.0
		for person in waiting[index] + guards[index]:
			if person.visible != near:
				person.visible = near
				person.set_process(near)


func update(delta: float) -> void:
	_tick += 1
	if not _plan.is_empty() and _tick % SPAWN_EVERY == 0:
		_spawn_one.callv(_plan.pop_front())
	if not active or _alighting > 0 or _boarding > 0:
		return
	_close_timer += delta
	if _close_timer > 1.0:      # kapılar açık kalır, makinist kalkışa karar verir
		active = false
		finished.emit(_alighted, _boarded)


func _nearest_door(doors: Array, car: Node3D, at: Vector3) -> Dictionary:
	var best := {}
	for d in doors:
		if d["car"] == car and (best.is_empty() or absf(d["z"] - at.z) < absf(best["z"] - at.z)):
			best = d
	return best


func _alight(seat: Dictionary, door: Dictionary) -> void:
	var person = seat["person"]
	_moving[person] = "in"
	seat["person"] = null
	train.remove_talk(person)
	person.facing_player = false
	_alighting += 1
	if hotel != null and seat.has("room") and hotel.is_guest(seat):      # önce resepsiyondan valizini alır
		hotel.check_out(person, seat, _leave_car.bind(person, seat["car"], door["z"]))
		return
	door["time"] += QUEUE_GAP
	var path: Array = train.path_down(seat)
	path.append_array(_way_out(seat["car"], path[-1].z, door["z"]))
	if hotel != null and person.status in ["rejected", "arrested"]:      # valizine jandarma el koyar
		hotel.seize(person)
	var visits: bool = hotel != null and hotel.is_guest(seat) and hotel.bag_of(person) > 0
	person.walk(path, 1.8, _to_desk.bind(person, seat) if visits else _on_platform.bind(person), door["time"])


## VIP salonundan inen, otel vagonuna girip valizini ister.
func _to_desk(person, seat: Dictionary) -> void:
	var car: Node3D = hotel.car()["node"]
	var z: float = -Floors.HOTEL_DOOR
	person.reparent(car)
	hotel.check_out(person, seat, _leave_car.bind(person, car, z), [Vector3(2.55, PLATFORM_Y - track.RAIL_TOP, z), Vector3(1.45, Builder.FLOOR, z), Vector3(Floors.LANE, Builder.FLOOR, z)])


## Koridordan kapıya, oradan perona.
func _way_out(car: Node3D, from: float, z: float) -> Array:
	var path: Array = train.lane(car, from, z)
	path.append(Vector3(1.45, Builder.FLOOR, z))
	path.append(Vector3(2.55, PLATFORM_Y - track.RAIL_TOP, z))
	return path


func _leave_car(from: float, person, car: Node3D, z: float) -> void:
	if is_instance_valid(person):
		person.walk(_way_out(car, from, z), 1.9, _on_platform.bind(person))


## Trenden indi: artık dünyaya bağlı. İstasyona ya da jandarmaya yürür.
func _on_platform(person) -> void:
	_moving.erase(person)
	_alighting -= 1
	_alighted += 1
	person.reparent(self)
	var xf: Transform3D = track.transform_at(track.stations[_station]["offset"])
	var here: Vector3 = xf.affine_inverse() * person.position
	var bag: bool = luggage != null and luggage.has_bag(person)
	if person.status in ["rejected", "arrested"]:
		if bag:      # valizine jandarma el koyar
			luggage.take(person)
		arrested += 1
		person.walk([
			xf * Vector3(4.2, PLATFORM_Y, here.z),
			xf * (JANDARMA_SPOT + Vector3(-0.2, 0, 2.0 + 0.5 * (arrested % 3))),
		], 1.3, person.queue_free)
		return
	var door_z := _rng.randf_range(-0.4, 0.4)
	if bag:      # valiz vagonuna uğrar, valizini alır
		var car: Node3D = train.cars[train.LUGGAGE]["node"]
		var hatch: Vector3 = car.global_transform * Vector3(2.7, PLATFORM_Y - track.RAIL_TOP, _rng.randf_range(-0.4, 0.4))
		person.walk([xf * Vector3(4.0, PLATFORM_Y, here.z), hatch], 2.4, func():
			luggage.take(person)
			person.hold_case(true)
			person.walk([xf * Vector3(4.4, PLATFORM_Y, (xf.affine_inverse() * hatch).z), xf * Vector3(4.4, PLATFORM_Y, door_z), xf * Vector3(6.4, PLATFORM_Y, door_z)], 2.2, person.queue_free, 0.5))
		return
	person.walk([
		xf * Vector3(4.3, PLATFORM_Y, here.z),
		xf * Vector3(4.3, PLATFORM_Y, door_z),
		xf * Vector3(6.4, PLATFORM_Y, door_z),
	], _rng.randf_range(1.3, 1.8), person.queue_free)


func _board(person, seat: Dictionary, door: Dictionary) -> void:
	seat["person"] = person          # koltuğu ayır
	_moving[person] = "bin"
	person.seat = seat
	_boarding += 1
	if hotel != null and hotel.is_guest(seat):      # valizini resepsiyona bırakacak
		person.hold_case(true)
		if not seat.has("room"):
			_desk_first(person, seat, door)
			return
	elif luggage != null and person.papers.get("bag", false):
		_bag_drop(person, seat, door)
		return
	_go_in(person, seat, door, true)


## Önce valiz vagonuna: valizini rafa koyar, sonra yolcu vagonuna yürür.
func _bag_drop(person, seat: Dictionary, door: Dictionary) -> void:
	var car: Node3D = train.cars[train.LUGGAGE]["node"]
	person.reparent(car)
	var outside := Vector3(2.55, PLATFORM_Y - track.RAIL_TOP, _rng.randf_range(-0.5, 0.5))
	var speed := clampf(person.position.distance_to(outside) / 4.5, 2.2, 4.4)
	_bag_time += QUEUE_GAP
	person.walk([outside, Vector3(1.45, Builder.FLOOR, 0), Vector3(0.3, Builder.FLOOR, _rng.randf_range(-0.3, 0.3))], speed, func():
		person.hold_case(false)
		luggage.add(person)
		person.walk([Vector3(1.45, Builder.FLOOR, 0), outside], 2.6, _go_in.bind(person, seat, door, false), 0.4), _bag_time)


## VIP yolcu: önce otel vagonunda valizini bırakır, sonra salona geçer.
func _desk_first(person, seat: Dictionary, door: Dictionary) -> void:
	var car: Node3D = hotel.car()["node"]
	var z: float = -Floors.HOTEL_DOOR
	person.reparent(car)
	var outside := Vector3(2.55, PLATFORM_Y - track.RAIL_TOP, z)
	_bag_time += QUEUE_GAP * 2.0
	person.walk([outside, Vector3(1.45, Builder.FLOOR, z), Vector3(Floors.LANE, Builder.FLOOR, z)], clampf(person.position.distance_to(outside) / 5.0, 2.0, 4.4),
			hotel.check_in.bind(person, seat, z, func(from: float):
				var path: Array = train.lane(car, from, z)
				path.append_array([Vector3(1.45, Builder.FLOOR, z), outside])
				person.walk(path, 2.4, _go_in.bind(person, seat, door, false), 0.7)), _bag_time)


func _go_in(person, seat: Dictionary, door: Dictionary, queue: bool) -> void:
	person.reparent(door["car"])
	var floor_y := Builder.FLOOR
	var z: float = door["z"]
	var outside := Vector3(2.55, PLATFORM_Y - track.RAIL_TOP, z)
	var speed := clampf(person.position.distance_to(outside) / 5.0, 2.0, 4.2)
	if queue:
		door["time"] += QUEUE_GAP
	person.walk([outside, Vector3(1.45, floor_y, z), Vector3(0, floor_y, z)],
			speed, _inside.bind(person, seat), door["time"] if queue else 0.0)


func _inside(person, seat: Dictionary) -> void:
	_moving.erase(person)
	_boarding -= 1
	_boarded += 1
	train.add_talk(person)
	person.set_marker("?", Color(1, 1, 1))
	if seat.has("room"):
		hotel.check_in(person, seat, person.position.z)
	else:
		person.walk(train.path_up(seat), 1.8, person.sit_down)


# ---------------------------------------------------------------- peronda silah

## Tren duraktayken vurulabilecek, koltukta olmayan yolcular.
func shootable() -> Array:
	if not train.platform_doors_open:
		return []
	var list: Array = waiting.get(_station, []).duplicate()
	for person in _moving:
		if is_instance_valid(person) and not list.has(person):
			list.append(person)
	return list.filter(func(p): return is_instance_valid(p) and p.visible and not p.status in ["down", "wounded", "arrested"])


## Yolda ya da peronda vurulan yolcunun iniş/biniş kaydı kapatılır.
func on_shot(person) -> void:
	var was: String = _moving.get(person, "")
	_moving.erase(person)
	if was == "in":
		_alighting -= 1
	elif was == "bin":
		_boarding -= 1
		if person.seat.get("person") == person:
			person.seat["person"] = null
	for index: int in waiting:
		waiting[index].erase(person)
	if was != "" or not person.get_parent() in train.cars.map(func(c): return c["node"]):
		_fallen.append(person)


## Kalkarken yerde kalanları jandarma kaldırır.
func clear_fallen() -> void:
	for person in _fallen:
		if is_instance_valid(person):
			person.queue_free()
	_fallen.clear()


## Duraktaki jandarma saldırgana ateş eder. Kimse yoksa false.
func guard_fire(target) -> bool:
	var best = null
	for guard in guards.get(_station, []):
		if guard.get_meta("fetching", false):
			continue
		if best == null or guard.global_position.distance_to(target.global_position) < best.global_position.distance_to(target.global_position):
			best = guard
	if best == null:
		return false
	var to: Vector3 = target.global_position - best.global_position
	if not best.is_walking():
		best.rotation.y = atan2(-to.x, -to.z)
	best.muzzle()
	return true
