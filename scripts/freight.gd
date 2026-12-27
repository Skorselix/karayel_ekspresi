extends Node3D
## Yük teslimatları: her durakta bir yük memuru bekler. Yük vagonu varsa iş alınır, varılan durakta parası kasaya girer.

const U = preload("res://scripts/util.gd")
const Passenger = preload("res://scripts/passenger.gd")
const Crane = preload("res://scripts/crane.gd")
const Builder = preload("res://scripts/train_builder.gd")

## [ad, görünüşü, en az ton, en çok ton, tonu kaç kr, kırılır mı]
const KINDS := [
	["Un", "cuval", 8, 14, 0.75, false],
	["Kereste", "kereste", 12, 20, 0.7, false],
	["Zeytinyağı", "fici", 8, 14, 0.85, false],
	["Pamuk balyası", "balya", 5, 9, 0.95, false],
	["Makine parçası", "makine", 14, 24, 0.8, false],
	["Cam eşya", "cam", 5, 9, 1.7, true],
	["Cephane", "sandik", 10, 18, 1.35, true],
]
const FAR := 1.55                 # iki durak ötesinin ücret çarpanı
const LATE := 0.5                 # vaktinde varılmazsa ya da yük hasarlıysa ödenen pay
const T_ONE := 4.2               # vincin bir parçayı kaldırıp koyması (sn)
const SPOT := Vector3(5.35, 1.3, 5.3)   # memurun durak ortasına göre yeri

var day
var train
var offers: Array = []            # [{name, kind, weight, to, place, pay, fragile}]
var lift := {}                    # vinç çalışıyor: {load: bindiriyor mu, t, at: durak}
var _cranes: Array = []           # durak -> vinç (Haydarpaşa'da atölyeninki)
var _rack: Node3D                 # yan hattaki kalaslar
var _left: Node3D                 # indirilip durakta kalan yük
var _landed := 0
var _at := -1                     # teklifler hangi durağın
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()
	_rack = U.node(self)
	for z in 5:
		U.box(_rack, Vector3(3.0, 0.3, 0.3), Vector3(Crane.SIDE_X, 0.15, -4.0 + z * 2.0), U.mat(Color(0.36, 0.24, 0.13), 0.95))
	U.bake(_rack)
	_rack.visible = false
	_left = U.node(self)
	for i in day.track.stations.size():
		if i == 0:
			_cranes.append(day.workshop.crane)
		else:
			Crane.rails(day.track, self, day.track.stations[i]["offset"], [Crane.SIDE_X, Crane.CRANE_X], day.track.PLATFORM_BACK)
			var crane := Crane.new()
			add_child(crane)
			crane.setup(day.track, train)
			crane.rest(float(day.track.stations[i]["offset"]) - 40.0)
			_cranes.append(crane)
		var root := U.node(self)
		root.transform = day.track.transform_at(day.track.stations[i]["offset"])
		var wood := U.mat(Color(0.4, 0.25, 0.13), 0.8)
		U.box(root, Vector3(0.6, 0.06, 0.9), SPOT + Vector3(-0.55, 0.92, 0), wood)
		for z: float in [-0.38, 0.38]:
			U.box(root, Vector3(0.5, 0.9, 0.06), SPOT + Vector3(-0.55, 0.45, z), wood)
		U.box(root, Vector3(0.24, 0.02, 0.32), SPOT + Vector3(-0.55, 0.96, 0.1), U.mat(Color(0.93, 0.89, 0.76)))
		U.box(root, Vector3(0.05, 0.4, 1.1), SPOT + Vector3(-0.2, 2.35, 0), U.mat(Color(0.12, 0.28, 0.16)))
		for z: float in [-0.5, 0.5]:
			U.box(root, Vector3(0.05, 2.5, 0.05), SPOT + Vector3(-0.2, 1.25, z), wood)
		U.label(root, "YÜK İŞLERİ", SPOT + Vector3(-0.24, 2.35, 0), 0.0045, Vector3(0, -PI / 2, 0))
		U.bake(root)
		train.interactables.append({"node": U.node(root, SPOT + Vector3(-0.45, 1.2, 0)), "radius": 0.7, "kind": "freight", "platform": true})
		if not day.guest:
			var p := Passenger.new()
			add_child(p)
			p.setup(_rng, false, {"female": false, "hair": i, "mustache": true, "beard": false, "glasses": i == 1, "skin": i % 3, "shirt": 5, "pants": 2})
			p.position = root.transform * SPOT
			p.rotation.y = root.basis.get_euler().y + PI / 2.0
			p.set_marker("YÜK MEMURU", Color(0.7, 1.0, 0.75))


## Durağa göre yeni iş listesi.
func refresh(station: int, legs_left: Array) -> void:
	if station == _at and not offers.is_empty():
		return
	_at = station
	offers.clear()
	if legs_left.is_empty():
		return
	var pool: Array = KINDS.duplicate()
	for i in 3:
		var kind: Array = pool.pop_at(_rng.randi() % pool.size())
		var far: bool = legs_left.size() > 1 and _rng.randf() < 0.45
		var to: int = legs_left[1] if far else legs_left[0]
		var tons := _rng.randi_range(kind[2], kind[3])
		offers.append({"name": kind[0], "kind": kind[1], "weight": tons, "to": to, "place": day.track.stations[to]["name"],
				"pay": roundi(tons * kind[4] * (FAR if far else 1.0)) + 2, "fragile": kind[5]})


static func toward(place: String) -> String:
	return place + ("'ya" if place == "Haydarpaşa" else "'e")


func why_not() -> String:
	if not lift.is_empty():
		return "Vinç yükü %s, biraz bekle." % ("bindiriyor" if lift["load"] else "indiriyor")
	if day.workshop.job.get("state", "") == "crane":
		return "Vinç şu an vagonla uğraşıyor, biraz bekle."
	if not train.has_wagon("yuk"):
		return "Yük vagonun yok. Haydarpaşa Cer Atölyesi'nden alabilirsin."
	if not train.cargo.is_empty():
		return "Yük vagonu dolu: %s, %s gidiyor." % [train.cargo["name"], toward(day.job.get("place", ""))]
	if day.phase == "done":
		return "Bugünlük iş kalmadı."
	return ""


func take(index: int, player) -> void:
	if index < 0 or index >= offers.size():
		return
	var why := why_not()
	if why != "":
		day.tell(player, why, 4.0)
		return
	day.job = offers.pop_at(index)
	train.set_cargo({"name": day.job["name"], "weight": day.job["weight"], "kind": day.job["kind"]})
	_start(true)
	day.announce("%s alındı, %s gidiyor. Vinç yüklüyor, bitince kalkabiliriz." % [day.job["name"], toward(day.job["place"])], 5.0)


## Çarpışmada kırılan yük.
func shaken() -> void:
	if day.job.get("fragile", false) and not day.job.get("hurt", false):
		day.job["hurt"] = true
		day.announce("%s hasar gördü, yarı ücret alacağız." % day.job["name"], 4.0)


## Durağa varıldı: yükün yeriyse teslim edilir.
func arrive(station: int, late: bool) -> void:
	if day.job.is_empty() or (day.job["to"] != station and day.job["to"] in day.boarding.destinations(station) and station != 0):
		return
	late = late or day.job["to"] != station      # durağını kaçırdıysak buradan geri yollanır
	var pay: int = day.job["pay"]
	if late or day.job.get("hurt", false):
		pay = roundi(pay * LATE)
	day.pay_cash(-pay, "%s teslimatı" % day.job["name"])
	day.delivered.append("%s teslim edildi: kasaya +%d kr%s" % [day.job["name"], pay, " (geç)" if late else (" (hasarlı)" if day.job.get("hurt", false) else "")])
	day.job = {}
	_start(false)


# ---------------------------------------------------------------- vinç

func _start(load: bool) -> void:
	clear_left()
	lift = {"load": load, "t": 0.0, "at": day.here() if load else _nearest()}


func _nearest() -> int:
	var track = day.track
	var best := 0
	for i in track.stations.size():
		if _far(i) < _far(best):
			best = i
	return best


func _far(i: int) -> float:
	return absf(wrapf(train.distance - float(day.track.stations[i]["offset"]), -day.track.length / 2.0, day.track.length / 2.0))


## Vinç yükle uğraşıyor mu? (tren kalkamaz)
func busy() -> String:
	if lift.is_empty():
		return ""
	return "Vinç hâlâ yükü %s, biraz bekle." % ("bindiriyor" if lift["load"] else "indiriyor")


func update(delta: float) -> void:
	if not lift.is_empty():
		lift["t"] += delta
		if lift["t"] >= T_ONE * Builder.CHUNKS:
			var loaded: bool = lift["load"]
			show_all(0.0)
			lift = {}
			if loaded:
				day.announce("%s yüklendi. Yol açık!" % train.cargo.get("name", "Yük"), 4.0)
			else:
				train.set_cargo({})
	show_all(delta)


func clear_left() -> void:
	for pile in _left.get_children():
		pile.queue_free()
	_rack.visible = false


## Parçanın vagondaki yerine göre kayması. u: 0 yan hatta, 1 vagonda.
static func path(u: float) -> Vector3:
	return Vector3(Crane.SIDE_X * (1.0 - smoothstep(0.36, 0.66, u)), lerpf(lerpf(-0.9, 2.3, smoothstep(0.16, 0.36, u)), 0.0, smoothstep(0.66, 0.88, u)), 0)


## Vinç ve taşınan yük: herkesin kendi ekranında.
func show_all(_delta: float) -> void:
	for i in range(1, _cranes.size()):
		_cranes[i].visible = _far(i) < 420.0
	if _rack.visible and lift.is_empty() and _rack.global_position.distance_to(train.cars[2]["node"].global_position) > 300.0:
		clear_left()
	if lift.is_empty() or train.cargo_node == null:
		return
	var car: Dictionary = train.car_of("yuk")
	if car.is_empty():
		return
	var total := T_ONE * Builder.CHUNKS
	var t: float = clampf(lift["t"], 0.0, total)
	var u := (t if lift["load"] else total - t) / T_ONE
	var piles: Array = train.cargo_node.get_children()
	_rack.visible = true
	_rack.global_transform = car["node"].global_transform
	for k in piles.size():
		piles[k].position = path(clampf(u - k, 0.0, 1.0))
	var now := mini(int(u), Builder.CHUNKS - 1)
	var f := clampf(u - now, 0.0, 1.0)
	var crane = _cranes[lift["at"]]
	var at := path(f)
	var held := f > 0.16 and f < 0.88
	var hook := lerpf(9.5, 5.0 + at.y, smoothstep(0.0, 0.16, f) - smoothstep(0.88, 1.0, f))
	var s: float = float(car["start"]) + float(car["length"]) / 2.0 + (now - 1) * Builder.CHUNK
	crane.pose(lerpf(crane.at, train.distance - s, 0.25), at.x, hook, held, 0.4)
	crane.work(t < total)
	var down := int(t / T_ONE + 0.12)
	if down != _landed:
		_landed = down
		if down > 0:
			train._snd_clack.play()
			if lift["load"]:
				train.jolt(0.12)
	if t >= total:
		crane.work(false)
		crane.rest(crane.at)
		if not lift["load"]:      # indirilen yük durakta kalır
			for pile in piles:
				pile.reparent(_left)
		else:
			_rack.visible = false


func net_state() -> Dictionary:
	return {} if lift.is_empty() else {"load": lift["load"], "t": snappedf(lift["t"], 0.25), "at": lift["at"]}


func net_apply(s: Dictionary) -> void:
	if s.is_empty():
		if not lift.is_empty():
			lift["t"] = 999.0
			show_all(0.0)
		lift = {}
	elif lift.is_empty() or lift["load"] != s["load"]:
		clear_left()
		lift = s.duplicate()
	elif absf(float(lift["t"]) - float(s["t"])) > 0.6:
		lift["t"] = s["t"]


func net_update(delta: float) -> void:
	if not lift.is_empty():
		lift["t"] = float(lift["t"]) + delta
	show_all(delta)
