extends Node
## Valiz vagonundaki valizler: kimin, nerede duruyor, içinde ne saklı.

const Builder = preload("res://scripts/train_builder.gd")
const Passenger = preload("res://scripts/passenger.gd")
const U = preload("res://scripts/util.gd")
const REWARD_PAPER := 6           # gizli belge ele geçirmek

var day
var train
var bags := {}                    # numara -> {name, place, kind, inside, searched, found, person, node}
var _next := 1
var _places: Array = []


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_places = Builder.bag_places()


func _show(id: int) -> void:
	var bag: Dictionary = bags[id]
	var car: Node3D = train.cars[train.LUGGAGE]["node"]
	var at: Vector3 = _places[bag["place"]]
	var side := signf(at.x)
	var n := U.node(car, at + Vector3(0, 0.2, 0))
	Passenger.suitcase(U.node(n), bag["kind"])
	var tag := U.label(n, bag["name"], Vector3(-0.105 * side, -0.06, 0), 0.0015, Vector3(0, -PI / 2.0 * side, 0), Color(1.0, 0.95, 0.8))
	tag.visibility_range_end = 6.0
	bag["tag"] = tag
	bag["node"] = n
	train.interactables.append({"node": n, "radius": 0.32, "kind": "bag", "bag": id})
	_mark(id)


func _mark(id: int) -> void:
	var bag: Dictionary = bags[id]
	bag["tag"].text = bag["name"] + ("\nŞÜPHELİ" if bag["found"] else ("\nbakıldı" if bag["searched"] else ""))
	bag["tag"].modulate = Color(1.0, 0.5, 0.3) if bag["found"] else (Color(0.6, 0.95, 0.6) if bag["searched"] else Color(1.0, 0.95, 0.8))


func _hide(id: int) -> void:
	for i in range(train.interactables.size() - 1, -1, -1):
		if train.interactables[i].get("bag", -1) == id:
			train.interactables.remove_at(i)
	bags[id]["node"].queue_free()
	bags.erase(id)


## Yolcu valizini rafa koydu.
func add(person) -> void:
	var taken: Array = bags.values().map(func(b): return b["place"])
	var place := 0
	while taken.has(place):
		place += 1
	if place >= _places.size():
		return
	bags[_next] = {"name": person.papers["name"], "place": place, "kind": person.look.get("case", 0), "inside": person.papers.get("inside", ""),
			"searched": false, "found": false, "person": person}
	_show(_next)
	_next += 1


## Sahibi iniyor: valiz raftan alınır. Valizi yoksa false.
func take(person) -> bool:
	for id: int in bags.keys():
		if bags[id]["person"] == person:
			_hide(id)
			return true
	return false


func has_bag(person) -> bool:
	return bags.values().any(func(b): return b["person"] == person)


func open(id: int, player) -> void:
	if not bags.has(id):
		return
	var bag: Dictionary = bags[id]
	day.fx("bag|%d|%s|%s" % [id, bag["inside"], bag["name"]], player)


func closed(id: int) -> void:
	if bags.has(id) and not bags[id]["searched"]:
		bags[id]["searched"] = true
		_mark(id)


## Oyuncu saklanan şeyi buldu.
func found(id: int) -> void:
	if not bags.has(id) or bags[id]["inside"] == "" or bags[id]["found"]:
		return
	var bag: Dictionary = bags[id]
	bag["found"] = true
	bag["searched"] = true
	_mark(id)
	var person = bag["person"]
	if bag["inside"] == "belge":
		day.reward(REWARD_PAPER, "Gizli devlet belgesi ele geçirildi")
	if person != null and is_instance_valid(person) and person.papers.has("answers"):
		person.papers["found"] = bag["inside"]
		if person.status in ["new", "ok"]:
			person.set_marker("VALİZ!", Color(1.0, 0.6, 0.25))
	day.who().message.emit("%s: yerine git, valizini sor." % bag["name"])


func prompt(id: int) -> String:
	if not bags.has(id):
		return ""
	return "[E] %s: valizi %s" % [bags[id]["name"], "yeniden ara" if bags[id]["searched"] else "ara"]


# ---------------------------------------------------------------- internet

func net_state() -> Dictionary:
	var out := {}
	for id: int in bags:
		var b: Dictionary = bags[id]
		out[id] = [b["name"], b["place"], b["kind"], b["searched"], b["found"]]
	return out


func net_apply(s: Dictionary) -> void:
	for id: int in bags.keys():
		if not s.has(id):
			_hide(id)
	for id: int in s:
		var b: Array = s[id]
		if not bags.has(id):
			bags[id] = {"name": b[0], "place": b[1], "kind": b[2], "searched": b[3], "found": b[4], "person": null, "inside": ""}
			_show(id)
		elif bags[id]["searched"] != b[3] or bags[id]["found"] != b[4]:
			bags[id]["searched"] = b[3]
			bags[id]["found"] = b[4]
			_mark(id)
