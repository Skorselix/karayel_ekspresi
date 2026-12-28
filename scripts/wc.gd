extends Node
## Tuvaletler ve yerlerin temizliği: kim ne zaman gider, neden gidemez, ne kirlenir, paspas nerede.
## Tuvalet: {tag, uses, limit, dirty, person, state, left}. Yerdeki kir: {id, tag, at, kind}.

const U = preload("res://scripts/util.gd")
const Builder = preload("res://scripts/train_builder.gd")

# --- Zorluk ayarları ---
const EVERY := Vector2(24.0, 42.0)      # kaç sn'de bir yolcu tuvalete kalkar
const STAY := Vector2(6.0, 10.0)        # içeride kaç sn kalır
const LIMIT := Vector2i(5, 8)           # kaç kullanımda kirlenir
const COMPLAIN := 40.0                  # gidemeyen kaç sn sonra şikâyet eder
const BURST := 75.0                     # ... kaç sn sonra dayanamaz
const FINE_WAIT := 1                    # şikâyet
const FINE_BURST := 2                   # altına kaçıran
const MUD_EVERY := Vector2(45.0, 80.0)  # yerler kaç sn'de bir kirlenir
const MUD_MOST := 7
const PRESSED_MOST := 2                 # aynı anda en çok kaç sıkışan
const LAST := 700.0                     # durağa bu kadar kala kimse kalkmaz (m)

var day
var train
var rooms: Array = []
var spots: Array = []
var pressed: Array = []           # sıkışanlar [yolcu, kaç sn, şikâyet etti mi]
var _next := 1
var _timer := 25.0
var _mud := 40.0
var _nodes := {}
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()
	sync_rooms()


## Yeni vagon geldiyse onun tuvaleti de sayılır.
func sync_rooms() -> void:
	for i in range(rooms.size(), train.wcs.size()):
		rooms.append({"uses": 0, "limit": _rng.randi_range(LIMIT.x, LIMIT.y), "dirty": false, "person": null, "state": "", "left": 0.0})
		show_room(i)


## Yolcunun gideceği tuvalet: kendi vagonundaki; otelde kalan üst kattaki ortak banyoya gider.
func room_of(seat: Dictionary) -> int:
	for i in train.wcs.size():
		if train.wcs[i]["car"] == seat["car"] and train.wcs[i].has("up") == seat.has("room"):
			return i
	return -1


## Koltuktan tuvaletin içine yol.
func _route(seat: Dictionary, i: int) -> Array:
	var spot: Vector3 = train.wcs[i]["inside"]
	var path: Array
	if seat.has("room"):
		path = seat["way"].duplicate()
		path.append(Vector3((path[-1] as Vector3).x, spot.y, float(train.wcs[i]["door"]["closed"].z)))
	else:
		path = train.path_down(seat)
		path.append(Vector3(0, spot.y, spot.z))
	path.append(spot)
	return path


## Bu tuvalet neden çalışmıyor? "" ise çalışıyor.
func why_shut(i: int) -> String:
	var fuse: String = train.wcs[i]["fuse"]
	if not train.fuses.has(fuse) or not train.powered(fuse):
		return "elektrik yok"
	if day.water.waste >= 100.0:
		return "atık deposu dolu"
	if day.water.why_dry("wc") != "":
		return "su yok"
	if rooms[i]["dirty"]:
		return "tuvalet pis"
	return ""


# ---------------------------------------------------------------- yolcular

func _can_go(p) -> bool:
	return p != null and p.is_seated() and p.status in ["new", "ok"] and p.order.is_empty() and not p.eating and not p.duck_goal and not p.facing_player \
			and not p.armed_now and not p.hands_up and not p.papers.has("story") and p.bunk < 0 and p.get_meta("wc", -1) != day.leg and p != day.murder.killer and room_of(p.seat) >= 0


func _pick() -> void:
	var list: Array = []
	for seat: Dictionary in train.seats:
		if _can_go(seat["person"]):
			list.append(seat["person"])
	if list.is_empty():
		return
	var p = list.pick_random()
	p.set_meta("wc", day.leg)
	var i := room_of(p.seat)
	if why_shut(i) == "" and rooms[i]["person"] == null:
		_send(p, i)
	elif pressed.size() < PRESSED_MOST:
		pressed.append([p, 0.0, false])
		p.urge = true


## Koltuktan tuvalete: vagonun kendi eksenleriyle.
func _send(p, i: int) -> void:
	var room: Dictionary = rooms[i]
	room["person"] = p
	room["state"] = "gidiyor"
	room["left"] = 40.0
	p.urge = false
	p.bunk = 100 + i
	var from: Vector3 = p.seat["pos"]
	p.position = from
	p.walk(_route(p.seat, i), 1.9, _inside.bind(i, p))


func _inside(i: int, p) -> void:
	var room: Dictionary = rooms[i]
	if room["person"] != p:
		return
	room["state"] = "icerde"
	room["left"] = _rng.randf_range(STAY.x, STAY.y)


func _leave(i: int) -> void:
	var room: Dictionary = rooms[i]
	var p = room["person"]
	room["state"] = "donuyor"
	room["left"] = 40.0
	day.water.use("wc")
	room["uses"] += 1
	if room["uses"] >= room["limit"]:
		room["dirty"] = true
		show_room(i)
	if train.wcs[i].has("up") and _rng.randf() < 0.5 and day.water.why_dry("dus") == "":      # duş da aldı
		day.water.use("dus")
	var path: Array = _route(p.seat, i)
	path.reverse()
	path.append(p.seat["pos"])
	p.walk(path, 1.8, _seated.bind(i, p))


func _seated(i: int, p) -> void:
	if rooms[i]["person"] == p:
		rooms[i]["person"] = null
		rooms[i]["state"] = ""
	p.bunk = -1
	p.sit_down()


## Durağa varıldı: koridorda kalan yerine döner.
func all_back() -> void:
	for room: Dictionary in rooms:
		var p = room["person"]
		room["person"] = null
		room["state"] = ""
		if p != null and is_instance_valid(p) and p.bunk >= 100:
			p.stop()
			p.bunk = -1
			p.position = p.seat["pos"]
			p.rotation = Vector3.ZERO
			p.sit_down()
			p._sit = 1.0
	for entry: Array in pressed:
		if is_instance_valid(entry[0]):
			entry[0].urge = false
	pressed.clear()


func _update_pressed(delta: float) -> void:
	for entry: Array in pressed.duplicate():
		var p = entry[0]
		if not is_instance_valid(p) or not p.is_seated() or not p.status in ["new", "ok"]:
			if is_instance_valid(p):
				p.urge = false
			pressed.erase(entry)
			continue
		var i := room_of(p.seat)
		if rooms[i]["person"] == null and why_shut(i) == "":
			pressed.erase(entry)
			_send(p, i)
			continue
		if why_shut(i) == "":      # yalnız sıra bekliyor
			continue
		entry[1] += delta
		if entry[1] > COMPLAIN and not entry[2]:
			entry[2] = true
			day.fine(FINE_WAIT, "Yolcu tuvalete gidemedi: %s" % why_shut(i))
		elif entry[1] > BURST:
			pressed.erase(entry)
			p.urge = false
			if _rng.randf() < 0.6:
				day.fine(FINE_BURST, "Bir yolcu altına kaçırdı (%s). Paspasla sil." % train.car_title(p.seat["car_no"]))
				add_spot(train.cars[_car_index(p.seat["car"])]["tag"], Vector2(0.1 * signf(p.seat["pos"].x), p.seat["pos"].z - 0.35), "cis", p.high())


func _car_index(node: Node3D) -> int:
	for i in train.cars.size():
		if train.cars[i]["node"] == node:
			return i
	return 2


# ---------------------------------------------------------------- yerler

func add_spot(tag: String, at: Vector2, kind: String, up: bool = false) -> void:
	spots.append({"id": _next, "tag": tag, "at": at, "kind": kind, "up": up})
	_next += 1
	_show_spot(spots[-1])


## Ayakkabı çamuru.
func add_mud() -> void:
	if spots.size() >= MUD_MOST:
		return
	var cars: Array = train.passenger_cars()
	if cars.is_empty():
		return
	var car: Dictionary = train.cars[cars.pick_random()]
	var half := float(car["length"]) / 2.0 - 1.2
	for n in 12:      # üst üste gelmesin
		var at := Vector2(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-half, half))
		if train.stands(car, at) and not spots.any(func(s): return s["tag"] == car["tag"] and s["at"].distance_to(at) < 1.0):
			add_spot(car["tag"], at, "camur")
			return


func _show_spot(s: Dictionary) -> void:
	var car: Dictionary = train.car_tagged(s["tag"])
	if car.is_empty():
		return
	var y := Builder.DECK if s["up"] else Builder.FLOOR
	var n := U.node(car["node"], Vector3(s["at"].x, y + 0.014, s["at"].y))
	Builder.stain(n, s["kind"], s["id"])
	_nodes[s["id"]] = n
	var entry := {"node": U.node(n, Vector3(0, 0.12, 0)), "radius": 0.5, "kind": "spot", "spot": s["id"]}
	if s["up"]:
		entry["deck"] = true
	train.interactables.append(entry)


func _hide_spot(id: int) -> void:
	for i in range(train.interactables.size() - 1, -1, -1):
		if train.interactables[i].get("spot", -1) == id:
			train.interactables.remove_at(i)
	if _nodes.has(id):
		_nodes[id].queue_free()
		_nodes.erase(id)


func wiped(id: int, _player) -> void:
	for s: Dictionary in spots.duplicate():
		if s["id"] == id:
			spots.erase(s)
			_hide_spot(id)
			day.water.use("paspas")
			day.hygiene = minf(day.hygiene + 3.0, 100.0)


## Temizlik puanını düşüren pislik sayısı.
func mess() -> int:
	return (spots.size() + 2 * rooms.filter(func(r): return r["dirty"]).size() + spots.filter(func(s): return s["kind"] == "cis").size()) / 2


# ---------------------------------------------------------------- oyuncu

func prompt(i: int, player) -> String:
	var room: Dictionary = rooms[i]
	if room["person"] != null and room["state"] == "icerde":
		return "Tuvalet dolu"
	if room["dirty"]:
		return "[E] Tuvaleti temizle, kâğıdı yenile" if player.mop else "Tuvalet pis: karşıdaki dolaptan paspası al"
	var why := why_shut(i)
	return "Tuvalet çalışmıyor: %s" % why if why != "" else "Tuvalet temiz"


func use(i: int, player) -> void:
	var room: Dictionary = rooms[i]
	if room["person"] != null and room["state"] == "icerde":
		player.message.emit("Kapıyı çaldın. “DOLU!”")
	elif room["dirty"]:
		if not player.mop:
			player.message.emit("Paspas lazım: tuvaletin karşısındaki hizmet dolabında.")
		elif day.water.why_dry("paspas") != "":
			player.message.emit(day.water.why_dry("paspas") + ". Temizlik yapılamıyor.")
		else:
			player.start_fix("wc|%d" % i)


func cleaned(i: int, _player) -> void:
	if i < 0 or i >= rooms.size() or not rooms[i]["dirty"]:
		return
	rooms[i]["dirty"] = false
	rooms[i]["uses"] = 0
	rooms[i]["limit"] = _rng.randi_range(LIMIT.x, LIMIT.y)
	day.water.use("paspas")
	day.hygiene = minf(day.hygiene + 6.0, 100.0)
	show_room(i)


func prompt_spot(id: int, player) -> String:
	var kind := "çamuru" if _kind(id) == "camur" else "ıslaklığı"
	return "[E] Yerdeki %s sil" % kind if player.mop else "Yer kirli: hizmet dolabından paspası al"


func _kind(id: int) -> String:
	for s: Dictionary in spots:
		if s["id"] == id:
			return s["kind"]
	return ""


func use_spot(id: int, player) -> void:
	if not player.mop:
		player.message.emit("Paspas lazım: vagonun sonunda, solda hizmet dolabı.")
	elif day.water.why_dry("paspas") != "":
		player.message.emit(day.water.why_dry("paspas") + ". Paspas ıslanmıyor.")
	else:
		player.start_fix("sil|%d" % id)


func show_room(i: int) -> void:
	if i < train.wcs.size():
		train.wcs[i]["stains"].visible = rooms[i]["dirty"]
		train.wcs[i]["paper"].visible = not rooms[i]["dirty"]


# ---------------------------------------------------------------- her kare

func update(delta: float) -> void:
	sync_rooms()
	if day.phase == "driving" and absf(train.speed) > 0.5:
		_timer -= delta
		if _timer <= 0.0:
			_timer = _rng.randf_range(EVERY.x, EVERY.y)
			if day.distance_to_stop() > LAST:
				_pick()
		_mud -= delta
		if _mud <= 0.0:
			_mud = _rng.randf_range(MUD_EVERY.x, MUD_EVERY.y)
			add_mud()
	_update_pressed(delta)
	for i in rooms.size():
		var room: Dictionary = rooms[i]
		var p = room["person"]
		train.wcs[i]["door"]["pass"] = false
		if p != null and (not is_instance_valid(p) or not p.status in ["new", "ok"]):
			room["person"] = null
			room["state"] = ""
			p = null
		if p == null:
			continue
		room["left"] -= delta
		if room["left"] <= 0.0:
			if room["state"] == "icerde":
				_leave(i)
			else:      # yolda takıldıysa
				_seated(i, p)
				p.stop()
				p.position = p.seat["pos"]
		var near: bool = absf(p.position.z - train.wcs[i]["inside"].z) < 0.9 and absf(p.position.y - train.wcs[i]["inside"].y) < 0.5
		if near and room["state"] != "icerde":
			train.wcs[i]["door"]["pass"] = true
		elif room["state"] == "icerde":
			train.wcs[i]["door"]["open"] = false
	show_all()


## Kapıların üstündeki yazı: herkesin ekranında.
func show_all() -> void:
	for i in mini(rooms.size(), train.wcs.size()):
		var label: Label3D = train.wcs[i]["label"]
		var full: bool = rooms[i]["state"] == "icerde"
		var why := why_shut(i)
		label.text = "DOLU" if full else ("BOŞ" if why == "" else UI.upper(why))
		label.modulate = Color(1.0, 0.45, 0.35) if full or why != "" else Color(0.55, 1.0, 0.6)


const UI = preload("res://scripts/ui.gd")


# ---------------------------------------------------------------- internet

func net_state() -> Array:
	return [rooms.map(func(r): return [r["dirty"], r["state"]]), spots.duplicate(true), day.water.net_state(), train.closets.map(func(c): return c["taken"])]


func net_apply(s: Array) -> void:
	day.water.net_apply(s[2])
	sync_rooms()
	for i in mini(s[3].size(), train.closets.size()):
		train.closets[i]["taken"] = s[3][i]
	train.show_mops()
	for i in mini(s[0].size(), rooms.size()):
		rooms[i]["state"] = s[0][i][1]
		if rooms[i]["dirty"] != s[0][i][0]:
			rooms[i]["dirty"] = s[0][i][0]
			show_room(i)
	var ids: Array = s[1].map(func(q): return q["id"])
	for id: int in _nodes.keys():
		if not ids.has(id):
			_hide_spot(id)
	spots = s[1]
	for q: Dictionary in spots:
		if not _nodes.has(q["id"]):
			_show_spot(q)
