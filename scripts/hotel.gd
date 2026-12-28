extends Node
## Otel vagonu: emanete bırakılan valizler, numaralı dolaplar, odalar, oda servisi, telefon, yük asansörü, çarşaflar.
## Valizin yeri: ["yer", n] masanın önünde, ["el", oyuncu], ["dolap", n].

const U = preload("res://scripts/util.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Builder = preload("res://scripts/train_builder.gd")
const Floors = preload("res://scripts/floors.gd")
const Goods = preload("res://scripts/goods.gd")
const Passenger = preload("res://scripts/passenger.gd")

# --- Ayarlar ---
const ROOM_PRICE := 12           # odanın ücreti (kasaya)
const SERVICE := 2               # oda servisi ücreti (yemeğin üstüne)
const CLAIM_TIME := 80.0         # inen misafir valizini bu kadar bekler (sn)
const CLAIM_TIPS := [[25.0, 2], [50.0, 1]]      # çabuk verene bahşiş
const FINE_LATE := 3             # valizi bekletmek
const FINE_LOOSE := 2            # valizi dolaba koymamak
const RELIC := 0.45              # valizde eski eser olma ihtimali
const UNLISTED := 0.4            # ... kayıtsız olma ihtimali
const CALLS := Vector2(30.0, 60.0)      # telefon kaç sn'de bir çalar
const RING_TIME := 50.0          # açılmazsa kaç sn çalar
const JOB_TIME := 210.0          # sipariş ve tamir için süre
const FINE_JOB := 2
const FIX_TIP := 3
const TIPS := [[70.0, 4], [110.0, 3], [150.0, 2], [200.0, 1]]      # oda servisi bahşişi
const LAST := 900.0              # durağa bu kadar kala arayan olmaz
const LIFT_TIME := 3.5
const CARRY := 4                 # elde en çok kaç kirli çarşaf
const PLACES := 9                # masanın önünde yan yana duran valiz
const PLAIN := ["kolye", "para", "saat", "cek", "yuzuk", "kurk", "kitap", "altin"]
const RELICS := ["eser", "sikke", "yazma"]
const VALUE := {"kolye": "İnci kolye", "para": "Banknot destesi", "saat": "Altın köstekli saat", "cek": "Osmanlı Bankası çeki", "yuzuk": "Pırlanta yüzük", "kurk": "Samur kürk",
		"kitap": "Deri ciltli roman", "altin": "Reşat altınları", "eser": "Mermer baş", "sikke": "Eski sikkeler", "yazma": "El yazması"}
const FOOD := ["ordek", "ordek", "kebap", "doner", "hamburger", "kofte", "tost", "havyar"]
const DRINK := ["k_sarap", "k_sarap", "k_sarap", "cay", "kahve", "k_sampanya", "k_konyak"]
const SWEET := ["baklava", "sutlac", "cikolata"]

var day
var train
var bags := {}                   # numara -> {name, ticket, no, kind, items, place, checked, found, person}
var lockers: Array = []          # dolaplar: {ticket, bag}
var beds: Array = []             # odaların yatakları: hazir, dolu, kirli, bos
var jobs := {}                   # oda -> {kind: siparis/radyo/musluk, items, all, state: caliyor/is, left, age}
var claims: Array = []           # masada valizini bekleyenler {person, bag, left, done}
var lift := {"at": 0, "items": [], "left": 0.0}
var basket := 0                  # teknenin yanındaki sepette bekleyen kirli çarşaf
var _next := 1
var _call := 25.0
var _nodes := {}                 # numara -> model
var _shown_place := {}
var _lift_shown: Array = [null, null]
var _bell: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()
	for i in Floors.LOCKERS:
		lockers.append({"ticket": 0, "bag": 0})
	for i in Floors.ROOMS:
		beds.append("hazir")
	_bell = Sfx.player(self, Sfx.bell(), -9.0)
	_bell.pitch_scale = 1.9


func car() -> Dictionary:
	return train.car_tagged("otel")


static func room_name(i: int) -> String:
	return "A10%d" % (i + 1)


# ---------------------------------------------------------------- giriş: valiz bırakma

## Bu koltuğun yolcusu valizini emanete bırakır mı? VIP salonundakiler ve odada kalanlar.
func is_guest(seat: Dictionary) -> bool:
	return seat.get("car_no", 0) in [3, 5] and train.has_wagon("otel")


## Valizinde ne var? Eski eserin kaydı olmalı.
func _pack(person) -> Array:
	var items: Array = []
	var pool: Array = PLAIN.filter(func(k): return k != "kolye" or person.look["female"])
	if person.look["female"]:
		pool.append("yuzuk")
	else:
		pool.append("saat")
	pool.shuffle()
	for kind: String in pool.slice(0, _rng.randi_range(2, 4)):
		if not items.any(func(q): return q[0] == kind):
			items.append([kind, _worth(kind), ""])
	var inside: String = person.papers.get("inside", "")
	if inside in RELICS or inside in ["mucevher", "seker", "silah"]:      # kaçakçı (tales.gd, BRIBES)
		items.append([inside, "", "kacak"])
	elif person.papers.get("problem", "") == "" and not person.papers.has("story") and not person.papers.has("bribe") and _rng.randf() < RELIC:
		var kind: String = RELICS.pick_random()
		if _rng.randf() < UNLISTED:
			items.append([kind, "", "kacak"])
			person.papers["inside"] = kind
			person.papers["problem"] = "kacak"
			if person.papers.has("answers"):
				person.papers["answers"][3] = ["Kayıt mı? Şey… onu yaptıracaktım, vakit olmadı.", "O eski püskü bir şey canım, aile yadigârı!", "Müzeye haber vermeyi unutmuşum. Aramızda kalamaz mı?"].pick_random()
			if _rng.randf() < 0.6:
				person.papers["bribe"] = kind
		else:
			items.append([kind, "", "kayitli"])
	items.shuffle()
	# Kayıt numaraları: kayıtlının numarası defterde vardır; kaçağın kâğıdı ya yoktur ya defterde bulunmaz
	for item: Array in items:
		if item[2] == "kayitli":
			item.append(_rng.randi_range(100, 989))
		elif item[2] == "kacak":
			item.append(_rng.randi_range(100, 989) if item[0] in RELICS and _rng.randf() < 0.5 else 0)
	return items


func _worth(kind: String) -> String:
	match kind:
		"para":
			return "%d lira" % (_rng.randi_range(8, 60) * 10)
		"cek":
			return "%d lira" % (_rng.randi_range(5, 40) * 50)
		"altin":
			return "%d adet" % _rng.randi_range(6, 40)
		"kitap":
			return "okunmuş"
	return "%d lira değerinde" % (_rng.randi_range(3, 45) * 10)


## Kapıdan giren misafir: masaya valizini bırakır, dolap numarasını alır, yerine geçer.
## z: girdiği kapı, then: valizi bırakınca ne yapacağı (VIP salonuna döner); boşsa odasına çıkar.
func check_in(person, seat: Dictionary, z: float, then: Callable = Callable()) -> void:
	var node: Node3D = car()["node"]
	var place := _free_place()
	var at := _place_z(place)
	var id := _next
	_next += 1
	var no := -1
	for i in lockers.size():
		if lockers[i]["ticket"] == 0:
			no = i
			break
	var ticket := _rng.randi_range(1000, 9899)
	while lockers.any(func(l): return l["ticket"] == ticket):
		ticket += 1
	if no >= 0:
		lockers[no]["ticket"] = ticket
	bags[id] = {"name": person.papers["name"], "ticket": ticket, "no": no, "kind": person.look.get("case", 0), "items": _pack(person), "place": ["yolda", place], "checked": false, "found": false, "person": person}
	var path: Array = train.lane(node, z, at)
	person.walk(path, 1.9, func():
		person.rotation.y = PI / 2.0
		person.hold_case(false)
		if bags.has(id):
			bags[id]["place"] = ["yer", place]
			_show_bag(id)
		if then.is_valid():
			then.call(at)
			return
		var way: Array = train.path_up(seat)
		var first: Vector3 = way[0]
		var steps: Array = [Vector3(Floors.LANE, Builder.FLOOR, first.z)]
		steps.append_array(way)
		person.walk(steps, 1.8, func():
			person.sit_down()
			if seat.has("room") and seat["person"] == person:
				beds[seat["room"]] = "dolu"
				train.show_bed(seat["room"], "dolu")
				day.pay_cash(-ROOM_PRICE, "Oda %s ücreti" % room_name(seat["room"]))
				day.announce("%s odasına yerleşti: kasaya +%d kr" % [room_name(seat["room"]), ROOM_PRICE], 3.0)
				_rooms_shut(), 0.7))


func _free_place() -> int:
	for n in PLACES:
		if not bags.values().any(func(b): return b["place"][0] in ["yer", "yolda"] and b["place"][1] == n):
			return n
	return PLACES - 1


func _place_z(n: int) -> float:
	return Floors.DESK.x + 0.12 + n * 0.27


func bag_of(person) -> int:
	for id: int in bags:
		if bags[id]["person"] == person:
			return id
	return 0


func seize(person) -> void:
	if bag_of(person) > 0:
		_forget(bag_of(person))


func _show_bag(id: int) -> void:
	var b: Dictionary = bags[id]
	var place: Array = b["place"]
	if _nodes.has(id):
		_nodes[id].queue_free()
		_nodes.erase(id)
	for i in range(train.interactables.size() - 1, -1, -1):
		if train.interactables[i].get("suitcase", 0) == id:
			train.interactables.remove_at(i)
	_shown_place[id] = [place.duplicate(), b["checked"], b["found"]]
	var c := car()
	if c.is_empty() or not place[0] in ["yer", "dolap"]:
		return
	var n: Node3D
	if place[0] == "yer":
		n = U.node(c["node"], Vector3(0.24, Builder.FLOOR + 0.19, _place_z(place[1])))
		n.rotation.y = PI / 2.0
	else:
		n = U.node(c["node"], train.lockers[place[1]]["at"] + Vector3(0.0, 0.03, 0))
		n.rotation.y = PI / 2.0
		n.scale = Vector3(1.0, 1.0, 0.6)
	Passenger.suitcase(U.node(n), b["kind"])
	_nodes[id] = n
	if place[0] == "yer":
		var tag := U.label(n, "%s\nbilet %d%s" % [b["name"], b["ticket"], "\nŞÜPHELİ" if b["found"] else ("\nbakıldı" if b["checked"] else "")], Vector3(0, 0.34, 0), 0.0017, Vector3.ZERO,
				Color(1.0, 0.5, 0.3) if b["found"] else (Color(0.65, 0.95, 0.65) if b["checked"] else Color(1.0, 0.95, 0.8)))
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.visibility_range_end = 5.0
		train.interactables.append({"node": n, "radius": 0.22, "kind": "suitcase", "suitcase": id})


func _forget(id: int) -> void:
	var b: Dictionary = bags[id]
	b["place"] = ["yok", 0]
	_show_bag(id)
	for l: Dictionary in lockers:
		if l["bag"] == id:
			l["bag"] = 0
	if b["no"] >= 0 and lockers[b["no"]]["ticket"] == b["ticket"]:
		lockers[b["no"]]["ticket"] = 0
	for p in day.players:
		if p.bag_id() == id:
			p.set_haul([])
	bags.erase(id)
	_shown_place.erase(id)


# ---------------------------------------------------------------- valizi kontrol etme, dolaba kilitleme

func prompt_bag(id: int, player) -> String:
	if not bags.has(id):
		return ""
	var b: Dictionary = bags[id]
	if player.bag_id() > 0:
		return "Elin dolu: önce elindeki valizi dolaba koy"
	return "%s   bilet %d\n[E] Valizi aç, kontrol et" % [b["name"], b["ticket"]] if not b["checked"] else "%s   bilet %d\n[E] Valizi al, dolabına kilitle" % [b["name"], b["ticket"]]


func use_bag(id: int, player) -> void:
	if not bags.has(id) or player.bag_id() > 0:
		return
	if not bags[id]["checked"]:
		open_check(id, player)
	else:
		take(id, player)


func open_check(id: int, player) -> void:
	var b: Dictionary = bags[id]
	var list: Array = []      # defterdeki kayıtlı eserler: bu valizin kayıtlıları ve başkaları
	for item: Array in b["items"]:
		if item[2] == "kayitli":
			list.append([item[3], VALUE[item[0]]])
	var rng := RandomNumberGenerator.new()
	rng.seed = b["ticket"]
	while list.size() < 6:
		var no := rng.randi_range(100, 989)
		if not list.any(func(q): return q[0] == no) and not b["items"].any(func(q): return q.size() > 3 and q[3] == no):
			list.append([no, VALUE[RELICS[rng.randi() % 3]]])
	list.sort_custom(func(x, y): return x[0] < y[0])
	var items: Array = b["items"].map(func(q): return [q[0], q[1], q[3] if q.size() > 3 else -1])
	day.fx("kontrol|" + JSON.stringify({"id": id, "name": b["name"], "ticket": b["ticket"], "items": items, "list": list}), player)


## Kontrol bitti. index: -1 yalnız kapatıldı, -2 temiz: valiz ele alınır, 0+: kayıtsız denen eşya.
func checked(id: int, index: int, player) -> void:
	if not bags.has(id):
		return
	var b: Dictionary = bags[id]
	if index == -1:
		return
	b["checked"] = true
	if index >= 0 and index < b["items"].size():
		var item: Array = b["items"][index]
		var person = b["person"]
		b["found"] = true
		_show_bag(id)
		if item[2] == "kacak":
			if person != null and is_instance_valid(person) and person.papers.has("answers"):
				person.papers["found"] = person.papers["inside"]
				if person.status in ["new", "ok"]:
					person.set_marker("VALİZ!", Color(1.0, 0.6, 0.25))
			player.message.emit("%s kayıtsız! Sahibi %s: yerine git, valizini sor." % [_title(item[0]), b["name"]])
		else:
			b["found"] = false
			_show_bag(id)
			day.fine(3, "%s: “Bunun kaydı var!” Boş yere şüphelendin" % b["name"])
		return
	_show_bag(id)
	take(id, player)


static func _title(kind: String) -> String:
	return VALUE.get(kind, {"mucevher": "Gümrüksüz mücevher", "seker": "Karaborsa şeker", "silah": "Ruhsatsız tabanca"}.get(kind, kind))


func take(id: int, player) -> void:
	if not player.haul.is_empty() or player.tube or player.mop or not player.tray.is_empty():
		player.message.emit("Önce elindekini bırak (Q).")
		return
	var b: Dictionary = bags[id]
	for l: Dictionary in lockers:
		if l["bag"] == id:
			l["bag"] = 0
	b["place"] = ["el", player.id]
	_show_bag(id)
	player.armed = false
	player.held = ""
	player.set_haul(["valiz|%d|%d|%s|%d" % [id, b["kind"], b["name"], b["ticket"]]])
	train._snd_clack.play()


## Q: valiz masanın önüne döner.
func drop(player) -> void:
	var id: int = player.bag_id()
	player.set_haul([])
	if bags.has(id):
		bags[id]["place"] = ["yer", _free_place()]
		_show_bag(id)
		player.message.emit("Valiz masanın önüne döndü.")


func prompt_locker(i: int, player) -> String:
	var l: Dictionary = lockers[i]
	var name := "DOLAP %d" % (i + 1)
	var id: int = player.bag_id()
	if id > 0:
		return name + ("   dolu" if l["bag"] > 0 else "   bilet %s\n[E] Valizi koy, kilitle   (elindeki: bilet %d)" % [str(l["ticket"]) if l["ticket"] > 0 else "yok", bags[id]["ticket"] if bags.has(id) else 0])
	if l["bag"] > 0:
		return name + "\n[E] Kilidi aç, valizi al"
	return name + ("   bilet %d, valizi bekleniyor" % l["ticket"] if l["ticket"] > 0 else "   boş")


func use_locker(i: int, player) -> void:
	var l: Dictionary = lockers[i]
	var id: int = player.bag_id()
	if id > 0:
		if l["bag"] > 0:
			player.message.emit("Bu dolap dolu.")
			return
		l["bag"] = id
		player.set_haul([])
		if bags.has(id):
			bags[id]["place"] = ["dolap", i]
			_show_bag(id)
			player.message.emit("Kilitlendi. Bilet ve dolap uyuyor." if l["ticket"] == bags[id]["ticket"] else "Kilitlendi ama bu dolap başka biletin! Sahibi %d numarayı söyleyecek." % (bags[id]["no"] + 1))
		_swing(i)
	elif l["bag"] > 0:
		var back: int = l["bag"]
		_swing(i)
		take(back, player)


var _open := {}                  # dolap -> kaç sn daha açık görünür


func _swing(i: int) -> void:
	_open[i] = 1.3
	train._snd_clack.play()


# ---------------------------------------------------------------- çıkış: valizi geri verme

## İnen misafir masaya gelir, dolap numarasını söyler. done: valizini alınca (ya da vazgeçince) çağrılır.
## start: VIP salonundan gelenin otele girdiği yol; odadan inenlerde boş.
func check_out(person, seat: Dictionary, done: Callable, start: Array = []) -> void:
	if seat.has("room"):
		leave_room(seat["room"])
	var node: Node3D = car()["node"]
	var id := bag_of(person)
	var path: Array = start if not start.is_empty() else train.path_down(seat)
	if id == 0 or person.status in ["rejected", "arrested"]:
		if id > 0:
			_forget(id)
		person.walk(path, 1.9, func(): done.call(path[-1].z), 0.2)
		return
	var n := claims.size() % 5
	var at: float = Floors.DESK.x + 0.35 + n * 0.5
	if start.is_empty():
		path.append(Vector3(Floors.LANE, Builder.FLOOR, path[-1].z))
	path.append_array(train.lane(node, path[-1].z, at))
	var claim := {"person": person, "bag": id, "left": CLAIM_TIME, "age": 0.0, "done": done, "z": at, "here": false}
	claims.append(claim)
	person.walk(path, 2.0, func():
		person.rotation.y = PI / 2.0
		claim["here"] = true
		if not bags.has(id):
			_go(claim)
		elif bags[id]["place"][0] == "yer":      # dolaba konmamış: kendisi alır
			day.fine(FINE_LOOSE, "%s: “Valizim yerde kalmış, kilitlenmemiş!”" % bags[id]["name"])
			_go(claim)
		else:
			train.add_talk(person)
			person.set_marker("DOLAP %d" % (bags[id]["no"] + 1), Color(1.0, 0.85, 0.35)), 0.2)
	day.announce("Otelde inen misafirler var: dolabı aç, valizlerini ver.", 4.0)


func _go(claim: Dictionary) -> void:
	claims.erase(claim)
	var person = claim["person"]
	if bags.has(claim["bag"]):
		_forget(claim["bag"])
	if not is_instance_valid(person):
		return
	train.remove_talk(person)
	person.set_marker("")
	person.hold_case(true)
	claim["done"].call(claim["z"])


func _claim(person) -> Dictionary:
	for c: Dictionary in claims:
		if c["person"] == person and c["here"]:
			return c
	return {}


func person_prompt(person, player) -> String:
	var c := _claim(person)
	if not c.is_empty() and bags.has(c["bag"]):
		var b: Dictionary = bags[c["bag"]]
		var words := "%s   DOLAP %d   bilet %d   %d sn" % [b["name"], b["no"] + 1, b["ticket"], ceili(c["left"])]
		return words + ("\n[E] Valizi ver" if player.bag_id() > 0 else "\nDolabını aç, valizini getir")
	var i := room_of(person)
	if i >= 0 and jobs.has(i) and jobs[i]["state"] == "is" and jobs[i]["kind"] == "siparis" and not player.armed:
		var mine: Array = jobs[i]["items"].filter(func(k): return player.tray.has(k))
		return "[E] Oda servisi: %s ver" % _names(mine) if not mine.is_empty() else "[E] Evraka bak\n%s bekliyor (asansörle yolla)" % _names(jobs[i]["items"])
	return ""


## E ile yolcuya bakınca. true: iş burada bitti.
func use_person(person, player) -> bool:
	var c := _claim(person)
	if not c.is_empty():
		var id: int = player.bag_id()
		if id == 0:
			player.message.emit("“Dolap %d, bilet %d. Valizimi rica edeyim.”" % [bags[c["bag"]]["no"] + 1, bags[c["bag"]]["ticket"]])
		elif id != c["bag"]:
			player.message.emit("“Bu benim valizim değil! Bilet numaram %d.”" % bags[c["bag"]]["ticket"])
		else:
			player.set_haul([])
			var tip := 0
			for step: Array in CLAIM_TIPS:
				if tip == 0 and c["age"] <= float(step[0]):
					tip = step[1]
			day.orders.money += tip
			player.message.emit("“Teşekkür ederim.” %s" % ("Bahşiş: +%d kr" % tip if tip > 0 else ""))
			_go(c)
		return true
	var i := room_of(person)
	if i < 0 or not jobs.has(i) or jobs[i]["state"] != "is" or jobs[i]["kind"] != "siparis" or player.armed:
		return false
	return _serve(i, person, player)


# ---------------------------------------------------------------- odalar ve telefon

func room_of(person) -> int:
	return person.seat.get("room", -1) if person != null and not person.seat.is_empty() and person.seat.get("person") == person else -1


func guest_in(i: int):
	for seat: Dictionary in train.seats:
		if seat.get("room", -1) == i:
			return seat["person"]
	return null


## Temizlenmemiş oda satılmaz.
func _rooms_shut() -> void:
	for seat: Dictionary in train.seats:
		if seat.has("room"):
			seat["shut"] = beds[seat["room"]] != "hazir"


func leave_room(i: int) -> void:
	jobs.erase(i)
	_show_fault(i)
	if beds[i] == "dolu":
		_mark(i, "kirli")


func _show_fault(i: int) -> void:
	if i >= train.rooms.size():
		return
	var kind: String = jobs[i]["kind"] if jobs.has(i) else ""
	train.bath_drops.visible = jobs.values().any(func(j): return j["kind"] == "musluk" and j["state"] == "is")
	train.rooms[i]["radio"].text = "ARIZALI" if kind == "radyo" else ""


func _names(items: Array) -> String:
	return " ve ".join(items.map(func(k): return Goods.ITEMS[k]["low"]))


func _ready_for_call() -> Array:
	return range(Floors.ROOMS).filter(func(i):
		var p = guest_in(i)
		return p != null and p.is_seated() and p.status in ["new", "ok"] and not jobs.has(i) and not p.eating and not p.duck_goal and p != day.murder.killer)


func ring_now(i: int, kind: String = "") -> void:
	if kind == "":
		var luck := _rng.randf()
		kind = "siparis" if luck < 0.64 else ("radyo" if luck < 0.82 or jobs.values().any(func(j): return j["kind"] == "musluk") else "musluk")
	var items: Array = []
	if kind == "siparis":
		for list: Array in [FOOD, DRINK] + ([SWEET] if _rng.randf() < 0.25 else []):
			var can: Array = list.filter(func(k): return train.unlocked(k))
			if not can.is_empty():
				items.append(can.pick_random())
	jobs[i] = {"kind": kind, "items": items, "all": items.duplicate(), "state": "caliyor", "left": RING_TIME, "age": 0.0}
	day.announce("Resepsiyonun telefonu çalıyor!", 3.0)


func ringing() -> int:
	for i: int in jobs:
		if jobs[i]["state"] == "caliyor":
			return i
	return -1


func prompt_phone() -> String:
	return "[E] Telefonu aç" if ringing() >= 0 else "Telefon: odalar buradan arar"


func answer(player) -> void:
	var i := ringing()
	if i < 0:
		player.message.emit("Hat boş.")
		return
	var job: Dictionary = jobs[i]
	job["state"] = "acik"
	var words := ""
	match job["kind"]:
		"siparis":
			var ask: Array = job["items"].map(func(k): return "bir " + Goods.ITEMS[k]["low"])
			words = "“Alo, resepsiyon mu? Burası oda %s. %s rica ediyorum%s.”" % [room_name(i), ask[0].capitalize().replace("Bir ", "Bir ") if ask.size() == 1 else "%s, yanına da %s" % [ask[0], " ve ".join(ask.slice(1))],
					["", ", mümkünse sıcak sıcak", ", acelem var"].pick_random()]
		"radyo":
			words = "“Oda %s. Radyom cızırdayıp sustu, cephe haberlerini kaçırıyorum. Biri gelip baksın.”" % room_name(i)
		"musluk":
			words = "“Oda %s. Koridorun sonundaki banyonun lavabosu su akıtıyor, yerler göl oldu! Çabuk birini yollayın.”" % room_name(i)
	var p = guest_in(i)
	day.stories._ask(player, "TELEFON — ODA %s" % room_name(i), words, p.look if p != null else {}, ["Hemen geliyor efendim."], func(_index: int, q):
		if jobs.has(i) and jobs[i]["state"] == "acik":
			jobs[i]["state"] = "is"
			jobs[i]["left"] = JOB_TIME
			_show_fault(i)
			day.tell(q, {"siparis": "Oda %s: %s. Tepsiyi yük asansörüyle yolla." % [room_name(i), _names(jobs[i]["items"])], "radyo": "Oda %s: radyoyu tamir et." % room_name(i),
					"musluk": "Üst kattaki banyonun musluğunu tamir et."}[jobs[i]["kind"]], 5.0))


func _serve(i: int, person, player) -> bool:
	var job: Dictionary = jobs[i]
	var mine: Array = job["items"].filter(func(k): return player.tray.has(k))
	if mine.is_empty():
		return false
	if not train.powered("v5"):
		player.message.emit("Oda karanlık. Önce otelin elektriğini aç.")
		return true
	for k: String in mine:
		player.tray.erase(k)
		job["items"].erase(k)
	player._refresh_tray()
	if not job["items"].is_empty():
		player._say(person, "Teşekkürler. %s de gelecekti?" % _names(job["items"]).capitalize())
		return true
	var pay := SERVICE
	for k: String in job["all"]:
		pay += Goods.price(k, true)
	var tip := 0
	for step: Array in TIPS:
		if tip == 0 and job["age"] <= float(step[0]):
			tip = step[1]
	day.orders.sold += pay
	day.orders.money += tip
	day.orders.delivered += 1
	day.pay_cash(-pay, "Oda servisi %s" % room_name(i))
	player._say(person, "Harika görünüyor, teşekkür ederim!")
	player.message.emit("Oda servisi: kasaya +%d kr%s" % [pay, "   bahşiş: sana +%d kr" % tip if tip > 0 else ""])
	var place: int = train.seats.find(person.seat)
	if train.trays.get(place, ["", ""])[0] != "trash":
		train.set_tray(place, "food", job["all"][0])
		person.eating = true
		day.orders.meals.append([person, place, _rng.randf_range(18.0, 30.0)])
	jobs.erase(i)
	return true


## Ortak banyonun musluğunu hangi oda bildirdi?
func leak() -> int:
	for i: int in jobs:
		if jobs[i]["kind"] == "musluk" and jobs[i]["state"] == "is":
			return i
	return -1


func prompt_fix(i: int, kind: String) -> String:
	var name := "Radyo" if kind == "radyo" else "Lavabo"
	if jobs.has(i) and jobs[i]["kind"] == kind and jobs[i]["state"] == "is":
		return "[E] %s tamir et" % ("Radyoyu" if kind == "radyo" else "Musluğu")
	return name + (": çalışıyor" if kind == "radyo" else "")


func use_fix(i: int, kind: String, player) -> void:
	if jobs.has(i) and jobs[i]["kind"] == kind and jobs[i]["state"] == "is":
		player.start_fix("%s|%d" % [kind, i])


func fixed(i: int, kind: String, player) -> void:
	if not jobs.has(i) or jobs[i]["kind"] != kind or jobs[i]["state"] != "is":
		return
	jobs.erase(i)
	_show_fault(i)
	day.orders.money += FIX_TIP
	player.message.emit("%s tamam. Misafirin bahşişi: sana +%d kr" % ["Radyo" if kind == "radyo" else "Musluk", FIX_TIP])


func summary() -> String:
	var text := ""
	for i: int in jobs:
		var job: Dictionary = jobs[i]
		var t := int(job["left"])
		match job["state"]:
			"caliyor", "acik":
				text += "\nTELEFON ÇALIYOR (otel resepsiyonu)"
			"is":
				text += "\nODA %s: %s  %d:%02d" % [room_name(i), _names(job["items"]) if job["kind"] == "siparis" else ("radyo tamiri" if job["kind"] == "radyo" else "banyo musluğu"), t / 60, t % 60]
	for c: Dictionary in claims:
		if c["here"] and bags.has(c["bag"]):
			text += "\nOTEL: dolap %d valizi  %d sn" % [bags[c["bag"]]["no"] + 1, ceili(c["left"])]
	return text


# ---------------------------------------------------------------- yük asansörü

func prompt_lift(level: int, player) -> String:
	if not train.powered("v5"):
		return "Asansör çalışmıyor: OTEL sigortası kapalı"
	if lift["left"] > 0.0:
		return "Asansör yolda..."
	if lift["at"] != level:
		return "[E] Asansörü çağır"
	if not player.tray.is_empty() and lift["items"].size() < player.TRAY_SIZE:
		return "[E] %s: asansöre koy, %s yolla" % [_names(player.tray), "yukarı" if level == 0 else "aşağı"]
	if not lift["items"].is_empty():
		return "[E] %s al" % _names(lift["items"])
	return "Yük asansörü: tepsindekini koy" if level == 0 else "Yük asansörü boş"


func use_lift(level: int, player) -> void:
	if not train.powered("v5"):
		player.message.emit("Otelin elektriği yok, asansör çalışmaz.")
		return
	if lift["left"] > 0.0:
		return
	if lift["at"] != level:
		_send()
	elif not player.tray.is_empty() and lift["items"].size() < player.TRAY_SIZE:
		while not player.tray.is_empty() and lift["items"].size() < player.TRAY_SIZE:
			lift["items"].append(player.tray.pop_front())
		player._refresh_tray()
		player.message.emit("Asansör %s gidiyor. Merdivenden %s, karşıla." % (["yukarı", "çık"] if level == 0 else ["aşağı", "in"]))
		_send()
	elif not lift["items"].is_empty():
		if not player.haul.is_empty() or player.tube or player.mop:
			player.message.emit("Önce elindekini bırak (Q).")
			return
		player.tray.append_array(lift["items"])
		lift["items"] = []
		player._refresh_tray()
		train._snd_clack.play()


func _send() -> void:
	lift["left"] = LIFT_TIME
	lift["at"] = 1 - int(lift["at"])
	train._snd_clack.play()


func _show_lift() -> void:
	for level in train.lifts.size():
		var gate: Dictionary = train.lifts[level]
		var here: bool = lift["at"] == level and lift["left"] <= 0.0
		gate["open"] = here
		gate["label"].text = "BURADA" if here else ("GELİYOR" if lift["at"] == level else ("GİDİYOR" if lift["left"] > 0.0 else ("YUKARIDA" if level == 0 else "AŞAĞIDA")))
		var items: Array = lift["items"] if here else []
		if _lift_shown[level] != items:
			_lift_shown[level] = items.duplicate()
			for child in gate["tray"].get_children():
				child.queue_free()
			for k in items.size():
				Goods.make(gate["tray"], items[k], Vector3(-0.05 + 0.12 * (k % 2), 0, -0.2 + 0.13 * k))


# ---------------------------------------------------------------- çarşaflar

func _mark(i: int, state: String) -> void:
	beds[i] = state
	train.show_bed(i, state)
	_rooms_shut()


func prompt_bed(i: int, player) -> String:
	match beds[i]:
		"kirli":
			return "[E] Kirli çarşafları çıkar" if player.dirty < CARRY else "Ellerin çarşaf dolu: depodaki tekneye götür"
		"bos":
			return "[E] Temiz çarşaf ser" if player.clean > 0 else "Çarşafsız yatak: kirlileri depoda yıka, geri getir"
		"dolu":
			return "Misafirin yatağı"
	return "Yatak hazır: oda satılabilir"


func use_bed(i: int, player) -> void:
	match beds[i]:
		"kirli":
			if player.dirty >= CARRY:
				player.message.emit("Ellerin çarşaf dolu: depodaki tekneye götür.")
				return
			player.dirty += 1
			_mark(i, "bos")
			train._snd_clack.play()
		"bos":
			if player.clean > 0:
				player.start_fix("yatak|%d" % i)
			else:
				player.message.emit("Temiz çarşaf yok: kirlileri depodaki teknede yıka.")


func wash_prompt(player) -> String:
	var n: int = player.dirty + basket
	if n > 0:
		return "[E] %d çarşafı yıka" % n
	return "Çamaşır teknesi: temiz çarşaflar sende" if player.clean > 0 else "Çamaşır teknesi: yıkanacak bir şey yok"


func wash(player) -> void:
	if player.dirty + basket > 0 and day.water.why_dry("camasir") != "":
		player.message.emit(day.water.why_dry("camasir") + ": çamaşır yıkanamaz.")
	elif player.dirty + basket > 0:
		player.start_fix("camasir")
	else:
		player.message.emit("Yıkanacak bir şey yok. Kirli çarşaflar otel odalarından çıkar.")


## Küçük oyunlar bitti.
func washed(player) -> void:
	var n: int = player.dirty + basket
	if n <= 0:
		return
	player.clean += n
	day.water.use("camasir")
	player.dirty = 0
	basket = 0
	player.message.emit("%d çarşaf yıkandı, sıkıldı. Oteldeki yataklara ser." % n)


func made(i: int, player) -> void:
	if i < 0 or i >= beds.size() or beds[i] != "bos" or player.clean <= 0:
		return
	player.clean -= 1
	_mark(i, "hazir")
	player.message.emit("Yatak hazır. Oda %s yeniden satılır." % room_name(i))


## Ayrılan arkadaşın elindekiler sepete, valizi masaya döner.
func drop_all(player) -> void:
	basket += player.dirty + player.clean
	player.dirty = 0
	player.clean = 0
	if player.bag_id() > 0:
		drop(player)


# ---------------------------------------------------------------- her kare

func update(delta: float) -> void:
	if car().is_empty():
		return
	_rooms_shut()
	if lift["left"] > 0.0 and train.powered("v5"):
		lift["left"] = maxf(lift["left"] - delta, 0.0)
		if lift["left"] <= 0.0:
			_bell.play()
	for id: int in bags.keys():      # sahibi trenden atıldıysa ya da öldüyse valiz jandarmaya kalır
		var p = bags[id]["person"]
		if p == null or not is_instance_valid(p) or (p.status in ["down"] and not claims.any(func(c): return c["person"] == p)):
			_forget(id)
	var movers: Array = claims.map(func(c): return c["person"]) + bags.values().map(func(b): return b["person"])
	for room: Dictionary in train.rooms:      # girip çıkan misafire kapısı açılır
		room["door"]["pass"] = movers.any(func(p): return p != null and is_instance_valid(p) and p.is_walking() and p.high() and absf(p.position.z - float(room["z"]) - 0.5) < 0.85)
	for claim: Dictionary in claims.duplicate():
		var p = claim["person"]
		if not is_instance_valid(p) or p.status in ["down", "wounded"]:
			claims.erase(claim)
			continue
		if not claim["here"]:
			continue
		claim["left"] -= delta
		claim["age"] += delta
		if claim["left"] <= 0.0:
			day.fine(FINE_LATE, "%s valizini alamadı, müdüriyete yazacak" % p.papers["name"])
			_go(claim)
	if day.phase == "driving":
		for i: int in jobs.keys():
			var job: Dictionary = jobs[i]
			var p = guest_in(i)
			if p == null or not p.status in ["new", "ok"]:
				jobs.erase(i)
				_show_fault(i)
				continue
			if job["state"] == "acik":
				job["age"] += delta
				if job["age"] > 40.0:      # ahize açık kaldı
					job["state"] = "is"
					job["left"] = JOB_TIME
					job["age"] = 0.0
					_show_fault(i)
				continue
			job["left"] -= delta
			job["age"] += delta
			if job["state"] == "caliyor" and job["left"] <= RING_TIME - 0.1:
				pass
			if job["left"] <= 0.0:
				day.fine(FINE_JOB, "Oda %s: %s" % [room_name(i), "telefona kimse bakmadı" if job["state"] == "caliyor" else ("sipariş gelmedi" if job["kind"] == "siparis" else "tamirci gelmedi")])
				jobs.erase(i)
				_show_fault(i)
		if absf(train.speed) > 0.5 and train.has("yatak"):
			_call -= delta
			if _call <= 0.0:
				_call = _rng.randf_range(CALLS.x, CALLS.y)
				var able := _ready_for_call()
				if not able.is_empty() and ringing() < 0 and train.powered("v5") and day.distance_to_stop() > LAST:
					ring_now(able.pick_random())
	show_all(delta)


## Herkesin ekranında: telefon, asansör, dolap etiketleri.
func show_all(delta: float) -> void:
	if train.phone == null:
		return
	var on := ringing() >= 0
	var t := Time.get_ticks_msec() / 1000.0
	train.phone.rotation.z = sin(t * 40.0) * 0.12 if on and fmod(t, 1.6) < 0.9 else 0.0
	train.phone_label.text = "TELEFON!" if on else ""
	if on and fmod(t, 1.6) < 0.1 and not _bell.playing:
		_bell.play()
	_show_lift()
	for i in lockers.size():
		var gate: Dictionary = train.lockers[i]
		_open[i] = maxf(_open.get(i, 0.0) - delta, 0.0)
		gate["open"] = _open[i] > 0.0
		var words := "BİLET %d" % lockers[i]["ticket"] if lockers[i]["ticket"] > 0 else ""
		if gate["label"].text != words:
			gate["label"].text = words


# ---------------------------------------------------------------- internet

func net_state() -> Array:
	var list := {}
	for id: int in bags:
		var b: Dictionary = bags[id]
		list[id] = [b["name"], b["ticket"], b["no"], b["kind"], b["place"], b["checked"], b["found"]]
	var calls := {}
	for i: int in jobs:
		calls[i] = [jobs[i]["kind"], jobs[i]["state"]]
	return [list, lockers.map(func(l): return [l["ticket"], l["bag"]]), beds.duplicate(), basket, calls, [lift["at"], lift["items"].duplicate(), snappedf(lift["left"], 0.5)]]


func net_apply(s: Array) -> void:
	for id: int in bags.keys():
		if not s[0].has(id):
			bags[id]["place"] = ["yok", 0]
			_show_bag(id)
			bags.erase(id)
	for id: int in s[0]:
		var b: Array = s[0][id]
		bags[id] = {"name": b[0], "ticket": b[1], "no": b[2], "kind": b[3], "place": b[4], "checked": b[5], "found": b[6], "items": [], "person": null}
		if _shown_place.get(id, []) != [b[4], b[5], b[6]]:
			_show_bag(id)
	for i in lockers.size():
		if lockers[i]["bag"] != s[1][i][1]:
			_open[i] = 1.3
		lockers[i] = {"ticket": s[1][i][0], "bag": s[1][i][1]}
	for i in beds.size():
		if beds[i] != s[2][i]:
			beds[i] = s[2][i]
			train.show_bed(i, beds[i])
	basket = s[3]
	jobs = {}
	for i: int in s[4]:
		jobs[i] = {"kind": s[4][i][0], "state": s[4][i][1], "items": [], "left": 0.0}
	if train.bath_drops != null:
		train.bath_drops.visible = leak() >= 0
	for i in train.rooms.size():
		var broken: String = jobs[i]["kind"] if jobs.has(i) and jobs[i]["state"] == "is" else ""
		train.rooms[i]["radio"].text = "ARIZALI" if broken == "radyo" else ""
	lift = {"at": s[5][0], "items": s[5][1], "left": s[5][2]}
