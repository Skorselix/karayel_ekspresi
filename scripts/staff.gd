extends Node3D
## Gündelikçiler: Haydarpaşa salonunda bekler, günlük ücretle tutulur, o gün trende yalnız kendi işini yapar.
## Temizlikçi yerleri ve tuvaletleri siler, biletçi evraka bakıp şüphelendiğini işaretler, tekniker arızaları onarır.

const U = preload("res://scripts/util.gd")
const Passenger = preload("res://scripts/passenger.gd")
const Builder = preload("res://scripts/train_builder.gd")
const Floors = preload("res://scripts/floors.gd")
const Goods = preload("res://scripts/goods.gd")

# --- Zorluk ayarları ---
## [ad, günlük ücret (kr), yürüyüş (m/sn), ne yapar]
const KINDS := {
	"temizlik": ["Temizlikçi", 10, 1.7, "yerleri ve tuvaletleri temizler"],
	"bilet": ["Biletçi", 16, 1.8, "biletlere bakar, şüphelendiğine ! koyar"],
	"teknik": ["Tekniker", 20, 2.4, "arızaları depodaki malzemeyle onarır"],
}
const ORDER := ["temizlik", "bilet", "teknik"]
const WIPE := 5.0                       # yerdeki kiri silme (sn)
const SCRUB := 9.0                      # tuvalet temizleme
const LOOK := 1.8                       # bir yolcunun biletine bakma
const GRAB := 1.5                       # depodan malzeme alma
const DOUBT := Vector2(0.06, 0.22)       # biletçinin masumdan da şüphelenme payı (her ayakta yeniden çekilir)
## Evrakta görünen kusurlar; casus, silah, aranan ve katil biletçinin işi değildir.
const BAD_PAPERS := ["expired", "name", "date", "photo", "station", "seal", "city", "enemy"]

const HOMES := [Vector3(11.4, 1.3, -3.9), Vector3(12.45, 1.3, -3.9), Vector3(13.5, 1.3, -3.9)]
## İş yokken bekledikleri yer: personel vagonunda ranzaların arası (x, vagon ortasına göre z)
const RESTS := {"temizlik": Vector2(-0.42, 4.4), "bilet": Vector2(0.42, 3.8), "teknik": Vector2(0.42, 5.0)}
const CELL := 0.15
const WIDE := 26                        # ızgaranın eni (hücre): x -1.95 .. 1.95
const TONE := Color(1.0, 0.85, 0.5)
const ALARM := Color(1.0, 0.25, 0.15)
const CLEAR := Color(0.45, 1.0, 0.45)
const PACE := 4.2                       # peronda


## Teknikerin cebi: onarım fonksiyonları malzemeyi oyuncudaki gibi buradan düşer.
class Hand:
	extends RefCounted
	@warning_ignore("unused_signal")
	signal message(text: String)
	var pocket := {"civata": 0, "ampul": 0, "parca": 0, "ilkyardim": 0, "tahta": 0, "sarjor": 0}


var day
var train
var hired := {}                         # iş -> true
var crew := {}                          # iş -> {p, state, path, task, t}; state: salon, geliyor, bos, yol, is, dinlen (ranzalara yürüyor), gidiyor
var hand := Hand.new()
var lacks := ""                         # teknikerin bulamadığı malzeme
var _told := {}
var _doubt := 0.1
var _leg := -9
var _grids: Array = [null, null]        # alt ve üst kat
var _sign := []
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()
	var root: Node3D = day.workshop._root
	var plate := U.node(root, Vector3(12.45, 1.3 + 2.55, -4.7))
	U.box(plate, Vector3(2.5, 0.42, 0.05), Vector3.ZERO, U.mat(Color(0.3, 0.16, 0.08), 0.5))
	U.label(plate, "GÜNDELİKÇİLER", Vector3(0, 0, 0.04), 0.005, Vector3.ZERO, Color(1.0, 0.88, 0.55))
	for i in ORDER.size():
		var spot := U.node(root, HOMES[i] + Vector3(0, 1.15, 0))
		train.interactables.append({"node": spot, "radius": 0.5, "kind": "staff", "job": ORDER[i], "platform": true})
		if day.guest:
			continue
		var p := Passenger.new()
		add_child(p)
		p.setup(_rng, false, {"female": false, "hair": [3, 0, 1][i], "mustache": i != 2, "beard": i == 0, "glasses": i == 1, "skin": [2, 0, 1][i],
				"shirt": [6, 1, 3][i], "pants": [1, 0, 1][i], "job": ORDER[i]})
		p.set_marker(_title(ORDER[i]), TONE)
		crew[ORDER[i]] = {"p": p, "state": "salon", "path": [], "task": {}, "t": 0.0}
		_stand_home(ORDER[i])


func _title(job: String) -> String:
	return String(KINDS[job][0]).replace("i", "İ").to_upper()


func _home(job: String) -> Vector3:
	return day.workshop._root.transform * HOMES[ORDER.find(job)]


func _stand_home(job: String) -> void:
	var p = crew[job]["p"]
	p.position = _home(job)
	p.rotation = Vector3(0, day.workshop._root.transform.basis.get_euler().y + PI, 0)


# ---------------------------------------------------------------- işe alma

func can_hire(job: String) -> bool:
	return not hired.has(job) and not day._started and day.phase in ["start", "ready"]


func prompt(job: String) -> String:
	var k: Array = KINDS[job]
	return "[E] %s tut: bugün için %d kr\n%s   (Kasa: %d kr)" % [k[0], k[1], k[3], day.cash]


func hire(job: String, player) -> void:
	if not can_hire(job):
		return
	var k: Array = KINDS[job]
	if day.cash < int(k[1]):
		player.message.emit("Kasada para yok: %s %d kr istiyor." % [k[0], k[1]])
		return
	hired[job] = true
	day.pay_cash(int(k[1]), "%s yevmiyesi" % k[0])
	train._snd_clack.play()
	day.announce("%s tutuldu: kasadan %d kr. Trene geçiyor." % [k[0], k[1]], 4.0)
	_go_aboard(job)


func _door() -> float:
	return day.workshop._s(train.LUGGAGE)


func _hall_way(job: String) -> Array:
	var base: Transform3D = day.workshop._root.transform
	var home: Vector3 = HOMES[ORDER.find(job)]
	return [base * Vector3(home.x, home.y, -2.9), base * Vector3(7.0, home.y, 0), base * Vector3(4.9, home.y, 0)]


func _go_aboard(job: String) -> void:
	var c: Dictionary = crew[job]
	var p = c["p"]
	c["state"] = "geliyor"
	var s := _door()
	p.walk(_hall_way(job) + [day.workshop._stand(Vector2(2.9, s)), day.workshop._stand(Vector2(2.1, s))], PACE, func():
		p.walk_rail(train, Vector2(2.0, s), [Vector2(1.2, s), Vector2(0.0, s)], 2.4, _put_aboard.bind(job)))


func _put_aboard(job: String) -> void:
	var c: Dictionary = crew[job]
	var p = c["p"]
	p.stop()
	p.rail_train = train
	p.rail_pos = Vector2(0.0, _door())
	_lift(p, Builder.FLOOR)
	c["state"] = "bos"
	c["t"] = 0.0


## Sefer bitti: herkes salona döner, artan malzeme rafa konur.
func _go_home(job: String) -> void:
	var c: Dictionary = crew[job]
	var p = c["p"]
	_drop(c)
	if job == "teknik":
		for id: String in hand.pocket:
			train.add_stock(id, hand.pocket[id])
			hand.pocket[id] = 0
	c["state"] = "gidiyor"
	c["path"] = _route(p, Vector2(0.0, _door()), false)
	if c["path"].is_empty():
		_leave_train(job)


func _leave_train(job: String) -> void:
	var c: Dictionary = crew[job]
	var p = c["p"]
	c["state"] = "salon"
	p.led = false
	_lift(p, Builder.FLOOR)
	p.set_marker(_title(job), TONE)
	var s := _door()
	var back := _hall_way(job)
	back.reverse()
	p.rail_pos = Vector2(0.0, s)
	p.walk_rail(train, p.rail_pos, [Vector2(1.2, s), Vector2(2.4, s)], 2.4, func():
		p.rail_train = null
		p.walk([day.workshop._stand(Vector2(2.9, s))] + back + [_home(job)], PACE, _stand_home.bind(job)))


# ---------------------------------------------------------------- yol bulma

func _lift(p, y: float) -> void:
	p.rail_y = y
	p._climb_to = y


## Yürünen yerler değiştiyse (vagon geldi, kavrama koptu) ızgara yeniden kurulur.
func _refresh_grids() -> void:
	var now := [train.total_length, train.walk.size(), train.deck_walk.size(), train.blocks.size(), train.order(), range(train.joints.size()).map(func(i): return train.gap_open(i))]
	if now == _sign:
		return
	_sign = now
	var floor_rects: Array = train.walk.duplicate()
	for i in train.joints.size():
		if not train.gap_open(i):
			floor_rects.append(train.joints[i]["bridge"])
	_grids = [_grid(floor_rects, train.blocks), _grid(train.deck_walk, [])]
	for c: Dictionary in crew.values():
		if c["state"] in ["yol", "dinlen"]:
			_drop(c)


func _grid(rects: Array, blocks: Array) -> AStarGrid2D:
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, WIDE, ceili(train.total_length / CELL) + 20)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	g.fill_solid_region(g.region, true)
	for r: Rect2 in rects:
		var cells := _cells(r)
		g.fill_solid_region(cells, false)
		g.fill_weight_scale_region(cells, 4.0)
	for r: Rect2 in rects:      # duvar diplerinden değil ortadan yürünsün
		if minf(r.size.x, r.size.y) > 0.6:
			g.fill_weight_scale_region(_cells(r.grow(-0.2)), 1.0)
	for r: Rect2 in blocks:
		g.fill_solid_region(_cells(r.grow(0.14)), true)
	return g


## Merkezi dikdörtgenin içinde kalan hücreler.
func _cells(r: Rect2) -> Rect2i:
	var a := Vector2i(ceili((r.position.x + 1.95) / CELL - 0.5), ceili((r.position.y + 1.0) / CELL - 0.5))
	var b := Vector2i(floori((r.end.x + 1.95) / CELL - 0.5) + 1, floori((r.end.y + 1.0) / CELL - 0.5) + 1)
	return Rect2i(a, (b - a).max(Vector2i.ZERO)).intersection(Rect2i(0, 0, WIDE, ceili(train.total_length / CELL) + 20))


func _point(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL - 1.95, (cell.y + 0.5) * CELL - 1.0)


## Noktaya en yakın basılabilir hücre; 1.6 m içinde yoksa (-1, -1).
func _near(g: AStarGrid2D, at: Vector2) -> Vector2i:
	var mid := Vector2i(floori((at.x + 1.95) / CELL), floori((at.y + 1.0) / CELL))
	var best := Vector2i(-1, -1)
	var least := 1.6
	for y in range(mid.y - 11, mid.y + 12):
		for x in WIDE:
			var cell := Vector2i(x, y)
			if g.is_in_boundsv(cell) and not g.is_point_solid(cell):
				var d := _point(cell).distance_to(at)
				if d < least:
					least = d
					best = cell
	return best


func _leg_path(from: Vector2, to: Vector2, up: bool) -> Array:
	var g: AStarGrid2D = _grids[1 if up else 0]
	var a := _near(g, from)
	var b := _near(g, to)
	if a.x < 0 or b.x < 0:
		return []
	var ids := g.get_id_path(a, b)
	var y := Builder.DECK if up else Builder.FLOOR
	var out: Array = []
	for i in ids.size():
		if i == 0 or i == ids.size() - 1 or ids[i] - ids[i - 1] != ids[i + 1] - ids[i]:      # yalnız dönüşler
			var q := _point(ids[i])
			out.append(Vector3(q.x, y, q.y))
	return out


## Kişinin bulunduğu yerden noktaya yol: (x, yükseklik, burundan uzaklık). Kat değişiyorsa döner merdivenden.
func _route(p, to: Vector2, up: bool) -> Array:
	var from: Vector2 = p.rail_pos
	if p.high() != up:
		return _climb(from, to, up)
	var path := _leg_path(from, to, up)
	if path.is_empty() and up:      # başka vagonun üst katı: önce aşağı iner
		var foot := Vector2.ZERO
		var least := INF
		var down: Array = []
		for st: Dictionary in train.stairs:
			var low := Vector2(st["low"], st["s"])
			var way := _climb(from, low, false) if train.has(st["needs"]) else []
			if not way.is_empty() and absf(low.y - from.y) < least:
				least = absf(low.y - from.y)
				foot = low
				down = way
		var rest := _climb(foot, to, true) if not down.is_empty() else []
		return down + rest if not rest.is_empty() else []
	return path


## Öteki kattan "up" katındaki noktaya, en uygun merdivenle.
func _climb(from: Vector2, to: Vector2, up: bool) -> Array:
	var best: Array = []
	var least := INF
	for st: Dictionary in train.stairs:
		if not train.has(st["needs"]):
			continue
		var s: float = st["s"]
		var ends := [Vector2(st["low"], s), Vector2(st["high"], s)]
		var first := _leg_path(from, ends[0 if up else 1], not up)
		var last := _leg_path(ends[1 if up else 0], to, up)
		var far := absf(from.y - s) + absf(to.y - s)
		if first.is_empty() or last.is_empty() or far >= least:
			continue
		var steps: Array = Floors.stair_path(st).map(func(q): return Vector3(q.x, q.y, q.z - float((st["at"] as Vector2).y) + s))
		if not up:
			steps.reverse()
		least = far
		best = first + steps + last
	return best


func _advance(c: Dictionary, speed: float, delta: float) -> bool:
	var p = c["p"]
	var left := speed * delta
	var path: Array = c["path"]
	while not path.is_empty():
		var here := Vector3(p.rail_pos.x, p.rail_y, p.rail_pos.y)
		var d: Vector3 = path[0] - here
		if Vector2(d.x, d.z).length() > 0.03:
			p._heading = lerp_angle(p._heading, atan2(-d.x, -d.z), minf(delta * 12.0, 1.0))
		if d.length() > left:
			here += d.normalized() * left
			p.rail_pos = Vector2(here.x, here.z)
			_lift(p, here.y)
			return false
		left -= d.length()
		p.rail_pos = Vector2(path[0].x, path[0].z)
		_lift(p, path[0].y)
		path.pop_front()
	return true


# ---------------------------------------------------------------- işler
## İş: {key, at (x, burundan uzaklık), up, time, rank, reach, need}

func _task(key: String, at: Vector2, up: bool, time: float, rank: int = 0, need: String = "") -> Dictionary:
	return {"key": key, "at": at, "up": up, "time": time, "rank": rank, "need": need}


func _in_car(car: Node3D, at: Vector3) -> Vector2:
	return Vector2(at.x, train._car_center(car) + at.z)


## Bakılan parçanın yeri ve katı.
func _at_node(node: Node3D) -> Array:
	var at: Vector2 = train.rail_of(node.global_position)
	var height: float = (train.walker_transform(at.x, at.y, 0.0).affine_inverse() * node.global_position).y
	return [at, height > Builder.DECK]


func _tasks(job: String) -> Array:
	match job:
		"temizlik":
			return _dirt()
		"bilet":
			return _tickets()
	return _faults()


func _dirt() -> Array:
	var list: Array = []
	if day.water.why_dry("paspas") != "":
		return list
	for s: Dictionary in day.wc.spots:
		var car: Dictionary = train.car_tagged(s["tag"])
		if not car.is_empty():
			list.append(_task("sil|%d" % s["id"], _in_car(car["node"], Vector3(s["at"].x, 0, s["at"].y)), s["up"], WIPE))
	for i in day.wc.rooms.size():
		var room: Dictionary = day.wc.rooms[i]
		if room["dirty"] and room["state"] != "icerde":
			list.append(_task("wc|%d" % i, _in_car(train.wcs[i]["car"], train.wcs[i]["inside"]), train.wcs[i].has("up"), SCRUB))
	return list


func _tickets() -> Array:
	var list: Array = []
	for seat: Dictionary in train.seats:      # başka bir olay işareti sildiyse geri koyar
		var q = seat["person"]
		if q != null and q.has_meta("bilet") and q.status == "new":
			_mark(q)
	for i in train.seats.size():
		var seat: Dictionary = train.seats[i]
		var p = seat["person"]
		if p == null or not p.is_seated() or p.status != "new" or p.facing_player or p.has_meta("bilet"):
			continue
		var way: Array = train.path_down(seat)
		var at: Vector3 = way[0] if seat.has("room") else way[1]
		var t := _task("bilet|%d" % i, _in_car(seat["car"], at), p.high(), LOOK)
		t["person"] = p
		list.append(t)
	return list


func _faults() -> Array:
	var list: Array = []
	for it: Dictionary in train.interactables:
		var found: Array = []      # [iş, süre, öncelik, malzeme]
		match it["kind"]:
			"joint":
				var i := int(it["joint"])
				if i >= 0 and not train.gap_open(i) and train.joints[i]["bolts"][it["bolt"]]["state"] > 0:
					var out: bool = train.joints[i]["bolts"][it["bolt"]]["state"] == 2
					found = ["kavrama|%d|%d" % [i, it["bolt"]], 4.0, 0, "civata" if out else ""]
			"bolt":
				if train.bolts[it["index"]]["out"]:
					found = ["kazan|%d" % it["index"], 4.0, 0, "civata"]
			"fix":
				var what: String = it["what"]
				if train.broken[what]:
					found = ["parca|%s" % what, 7.0, 0 if what in ["makine", "jenerator"] else 1, "ampul" if what == "fener" else "parca"]
			"slot":
				if day.kitchen.slots[it["index"]]["broken"] and day.kitchen.fire <= 0.0:
					found = ["mutfak|%d" % it["index"], 7.0, 1, "parca"]
			"window":
				if train.panes[it["index"]]["state"] == 1:
					found = ["cam|%d" % it["index"], 5.0, 2, "tahta"]
			"lift":
				if int(it["floor"]) == 0 and day.hotel.elevator.state == "kaldi" and train.powered("v5"):
					found = ["asansor", 7.0, 0, ""]
			"oda_radyo":
				if day.hotel.jobs.get(it["index"], {}).get("kind", "") == "radyo" and day.hotel.jobs[it["index"]]["state"] == "is":
					found = ["radyo|%d" % it["index"], 6.0, 1, ""]
			"oda_musluk":
				if day.hotel.leak() >= 0:
					found = ["musluk|%d" % day.hotel.leak(), 6.0, 1, ""]
		if not found.is_empty():
			var spot := _at_node(it["node"])
			list.append(_task(found[0], spot[0], spot[1], found[1], found[2], found[3]))
	return list


## Teknikerin sıradaki işi: malzemesi yanında ya da rafta olanlar. Cebinde yoksa önce rafa gider.
func _with_parts(list: Array) -> Array:
	var able: Array = []
	var short := ""
	for t: Dictionary in list:
		var id: String = t["need"]
		if id == "" or hand.pocket[id] > 0:
			able.append(t)
		elif int(train.count[id]) > 0:
			t["fetch"] = true
			able.append(t)
		else:
			short = id
	if short != lacks:
		lacks = short
		var p = crew["teknik"]["p"]
		p.set_marker(_title("teknik") + ("\n%s yok" % Goods.ITEMS[short]["low"] if short != "" else ""), Color(1.0, 0.55, 0.35) if short != "" else TONE)
		if short != "" and not _told.has(short):
			_told[short] = true
			day.notify("Tekniker: depoda %s kalmadı, tamir bekliyor." % Goods.ITEMS[short]["low"], 5.0)
		elif short == "":
			_told.clear()
	return able


func _shelf(id: String) -> Dictionary:
	var place: Dictionary = train.shelf[id]
	var t := _task("raf|" + id, Vector2(0.45 * float(place["side"]), day.workshop._s(train.STORAGE, float(place["z"]))), false, GRAB)
	t["look"] = Vector2(1.1 * float(place["side"]), t["at"].y)
	return t


func _pick(job: String) -> void:
	var c: Dictionary = crew[job]
	var p = c["p"]
	var list := _tasks(job)
	if job == "teknik":
		list = _with_parts(list)
	var shop: float = day.workshop._s(train.STORAGE)
	var cost := func(t: Dictionary) -> float:
		if t.get("fetch", false) and absf(p.rail_pos.y - shop) < 6.0:      # hazır depodayken öteki malzemeleri de alır
			return -100.0
		return t["rank"] * 1000.0 + absf(t["at"].y - p.rail_pos.y) + (12.0 if t["up"] != p.high() else 0.0)
	list.sort_custom(func(a, b): return cost.call(a) < cost.call(b))
	for i in mini(list.size(), 12):      # yolu kapalıysa sıradakine bakar
		var t: Dictionary = list[i]
		var goal: Dictionary = _shelf(t["need"]) if t.get("fetch", false) else t
		var path := _route(p, goal["at"], goal["up"])
		if path.is_empty():
			continue
		if goal["key"].begins_with("sil|"):      # kirin üstüne basmadan önünde durur
			while path.size() > 1 and Vector2(path[-1].x, path[-1].z).distance_to(goal["at"]) < 0.5:
				var before: Vector3 = path[-2]
				var d: Vector2 = Vector2(before.x, before.z) - goal["at"]
				path.pop_back()
				if d.length() >= 0.5:
					var q: Vector2 = goal["at"] + d.normalized() * 0.5
					path.append(Vector3(q.x, before.y, q.y))
					break
		c["task"] = goal
		c["path"] = path
		c["state"] = "yol"
		return
	if c["state"] == "bos":
		_rest(job)


## Yapacak iş yok: ranzaların yanında bekler.
func _rest(job: String) -> void:
	var c: Dictionary = crew[job]
	var p = c["p"]
	var spot := Vector2(RESTS[job].x, day.workshop._s(train.KITCHEN, RESTS[job].y))
	if not p.high() and p.rail_pos.distance_to(spot) < 0.3:
		return
	c["path"] = _route(p, spot, false)
	if not c["path"].is_empty():
		c["state"] = "dinlen"


## İş hâlâ duruyor mu? (oyuncu yapmış, yolcu kalkmış olabilir)
func _still(job: String, t: Dictionary) -> bool:
	if t["key"].begins_with("raf|"):
		return int(train.count[t["key"].substr(4)]) > 0
	if t.has("person"):
		var p = t["person"]
		return is_instance_valid(p) and p.is_seated() and p.status == "new" and not p.facing_player
	return _tasks(job).any(func(o): return o["key"] == t["key"])


func _drop(c: Dictionary) -> void:
	var p = c["p"]
	c["state"] = "bos"
	c["task"] = {}
	c["path"] = []
	c["t"] = 0.0
	p.led = false
	p.working = false


func _finish(job: String, t: Dictionary) -> void:
	var part: PackedStringArray = t["key"].split("|")
	match part[0]:
		"sil":
			day.wc.wiped(int(part[1]), null)
		"wc":
			day.wc.cleaned(int(part[1]), null)
		"bilet":
			_judge(t["person"])
		"raf":
			var id := part[1]
			var want: int = _faults().filter(func(o): return o["need"] == id).size()
			hand.pocket[id] += train.take_stock(id, clampi(want, 1, Goods.POCKET[id]))
		_:
			if t["key"] == "parca|fener":
				day.change_bulb(hand)
			else:
				day.finish_fix(hand, t["key"])
			train._snd_clack.play()


## Kusurlu evrakı kaçırmaz ama masumdan da şüphelenebilir.
func _judge(person) -> void:
	person.set_meta("bilet", true)
	if person.papers.get("problem", "") in BAD_PAPERS or _rng.randf() < _doubt:
		person.set_meta("supheli", true)
	_mark(person)


## Soru işaretinin yerine: şüpheliye kırmızı !, temize OK. Hikâye, yara gibi başka işaretlere dokunmaz.
func _mark(person) -> void:
	if person._marker == null or person._marker.text == "?":
		var bad: bool = person.has_meta("supheli")
		person.set_marker("!" if bad else "OK", ALARM if bad else CLEAR)


# ---------------------------------------------------------------- her kare

## Trende yürüyenler: kapılar onlara, bulundukları katta açılır.
func walkers() -> Array:
	return crew.values().filter(func(c): return c["p"].rail_train != null and (c["p"].led or c["p"].is_walking())).map(func(c): return Vector2(c["p"].rail_pos.y, 1.0 if c["p"].high() else 0.0))


func update(delta: float) -> void:
	if hired.is_empty():
		return
	if day.leg != _leg:
		_leg = day.leg
		_doubt = _rng.randf_range(DOUBT.x, DOUBT.y)
	if train.yard:      # vinç vagonları taşıyor
		return
	_refresh_grids()
	for job: String in hired:
		var c: Dictionary = crew[job]
		if c["state"] == "geliyor" and day.phase in ["leaving", "driving"]:      # tren kalkıyor: içeri atlar
			_put_aboard(job)
		if day.phase == "done" and c["state"] in ["bos", "yol", "is", "dinlen"]:
			_go_home(job)
		_work(job, c, delta)


func _work(job: String, c: Dictionary, delta: float) -> void:
	var p = c["p"]
	match c["state"]:
		"bos":
			c["t"] -= delta
			if c["t"] <= 0.0:
				c["t"] = 0.7
				_pick(job)
		"yol":
			c["t"] -= delta
			if c["t"] <= 0.0:
				c["t"] = 0.5
				if not _still(job, c["task"]):
					_drop(c)
					return
			p.led = true
			_pass_wc(c)
			if _advance(c, KINDS[job][2], delta):
				p.led = false
				p.working = true
				p.face_rail(_look_at(c["task"]))
				c["state"] = "is"
				c["t"] = c["task"]["time"]
		"is":
			_pass_wc(c)
			c["t"] -= delta
			if c["t"] <= 0.0:
				var t: Dictionary = c["task"]
				_drop(c)
				if _still(job, t):
					_finish(job, t)
		"dinlen":
			c["t"] -= delta
			if c["t"] <= 0.0:      # yolda iş çıkarsa döner
				c["t"] = 0.7
				_pick(job)
				if c["state"] != "dinlen":
					return
			p.led = true
			if _advance(c, KINDS[job][2], delta):
				p.face_rail(Vector2(0.0, p.rail_pos.y))
				_drop(c)
		"gidiyor":
			p.led = true
			if _advance(c, KINDS[job][2], delta):
				_leave_train(job)


func _look_at(t: Dictionary) -> Vector2:
	if t.has("person"):
		return _in_car(t["person"].seat["car"], t["person"].seat["pos"])
	return t.get("look", t["at"])


## Tuvaletin kapısı temizlikçiye de açılır.
func _pass_wc(c: Dictionary) -> void:
	var p = c["p"]
	for i in train.wcs.size():
		var door: Dictionary = train.wcs[i]["door"]
		if absf(p.rail_pos.y - float(door["s"])) < 0.9 and p.high() == train.wcs[i].has("up") and (c["task"].get("key", "") == "wc|%d" % i or p.rail_pos.x > 0.4):
			door["pass"] = true


# ---------------------------------------------------------------- internet

func net_state() -> Array:
	return hired.keys()


func net_apply(s: Array) -> void:
	hired.clear()
	for job: String in s:
		hired[job] = true
