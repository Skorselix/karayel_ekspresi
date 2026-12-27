extends Node3D
## Yük teslimatları: her durakta bir yük memuru bekler. Yük vagonu varsa iş alınır, varılan durakta parası kasaya girer.

const U = preload("res://scripts/util.gd")
const Passenger = preload("res://scripts/passenger.gd")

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
const SPOT := Vector3(5.35, 1.3, 5.3)   # memurun durak ortasına göre yeri

var day
var train
var offers: Array = []            # [{name, kind, weight, to, place, pay, fragile}]
var _at := -1                     # teklifler hangi durağın
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()
	for i in day.track.stations.size():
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
	train.jolt(0.2)
	train._snd_clack.play()
	day.announce("%s yüklendi, %s gidiyor. Seyir defterinde yazar." % [day.job["name"], toward(day.job["place"])], 4.0)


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
	train.set_cargo({})
