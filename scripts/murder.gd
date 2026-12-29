extends Node
## Gizli seri katil: kimse bakmazken aynı vagondan birini öldürür, yerine döner.
## Cesetteki kanıtlar ve yolcuların ifadeleri dedektif defterinde (J) toplanır.

const Papers = preload("res://scripts/papers.gd")
const Compare = preload("res://scripts/compare.gd")
const Builder = preload("res://scripts/train_builder.gd")

# --- Zorluk ayarları ---
const FIRST := Vector2(35.0, 65.0)     # yola çıkınca ilk cinayete kadar (sn)
const EVERY := Vector2(80.0, 125.0)    # sonrakiler
const LEG_MAX := 2                     # iki durak arasında en çok kaç cinayet
const SMALL_CAR := 9                   # vagonda bundan az yolcu varsa ayak başına tek cinayet
const FIND_NEAR := 5.5                 # ceset bu kadar yakından fark edilir (m)
const CLUES_EACH := 2                  # her cesette kaç kanıt saklı
const REWARD := 35                     # gizli katili kelepçeleyip teslim etmek
const FINE_DEAD := 5                   # öldürülen her yolcu
const FINE_GONE := 12                  # katil trenden inip kaybolursa

const SHIRTS := ["kırmızı", "mavi", "yeşil", "sarı", "mor", "beyaz", "turkuaz", "turuncu"]
const TOOLS := {"terzi": "terzi makası", "doktor": "neşter", "ciftci": "bağ bıçağı", "muallim": "tebeşir tozu bulaşmış kâğıt bıçağı",
		"balikci": "balık bıçağı", "marangoz": "marangoz keskisi", "asci": "aşçı bıçağı", "saatci": "ince saatçi tornavidası"}
const NOTHING := ["Uyuyakalmışım, gözümü açtım ki ortalık karışmış.", "Pencereye dönüktüm, hiçbir şey görmedim.", "Karanlıktı makinist bey, bir gölge gördüm o kadar."]
const FAR := ["Ben bu vagondaydım, ötekinde ne olmuş bilmem.", "Bizim vagondan o saatte kimse çıkmadı."]

var day
var train
var active := true               # test için kapatılabilir
var killer = null
var victims: Array = []          # {person, car_no, found, clues: [tür], taken: [tür]}
var clues: Array = []            # bulunanlar [tür, metin]
var marks := {}                  # yolcu numarası -> 1 temiz, 2 şüpheli
var state := ""                  # "", "go" (kurbana gidiyor), "back" (yerine dönüyor)
var solved := false
var shown: Dictionary = {}       # katılanın ekranı: oda sahibinden gelen defter

var _next_in := -1.0
var _leg_kills := 0
var _pool: Array = []
var _victim = null
var _paid := 0
var _numbers := {}
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()


# ---------------------------------------------------------------- katil

func on_departure() -> void:
	_leg_kills = 0
	_next_in = _rng.randf_range(FIRST.x, FIRST.y)
	state = ""
	if killer == null:
		for seat: Dictionary in train.seats:
			var p = seat["person"]
			if p != null and p.papers.get("wanted", {}).get("kind", "") == "katil" and p.status in ["new", "ok", "rejected"]:
				appoint(p)


func appoint(person) -> void:
	killer = person
	solved = false
	_pool = ["silah", "sac", "kumas", "iz", "bilet"]
	if person.look["glasses"]:
		_pool.append("gozluk")
	for i in range(_pool.size() - 1, 0, -1):
		var k := _rng.randi_range(0, i)
		var swap: String = _pool[i]
		_pool[i] = _pool[k]
		_pool[k] = swap


## Katilin vagonunda kaç yolcu var?
func _crowd() -> int:
	return train.seats.filter(func(s): return s["person"] != null and s["car_no"] == killer.seat["car_no"]).size()


func loose() -> bool:
	return killer != null and is_instance_valid(killer) and killer.status in ["new", "ok", "rejected"]


## Bir oyuncu bu vagonun içini görüyor mu?
func watched(car_no: int, from_inside: bool = false) -> bool:
	for car: Dictionary in train.cars:
		if car.get("no", 0) != car_no:
			continue
		var from: float = car["start"]
		var to: float = from + float(car["length"])
		for p in day.players:
			if (p.outside and not from_inside) or (not p.outside and not p.on_ground and p.pos.y > from - 1.8 and p.pos.y < to + 1.8):
				return true
	return false


func _mate(person):
	for seat: Dictionary in train.seats:
		var p = seat["person"]
		if p != null and p != person and seat["car_no"] == person.seat["car_no"] and seat["row"] == person.seat["row"] \
				and signf(seat["pos"].x) == signf(person.seat["pos"].x) and p.is_seated() and p.status in ["new", "ok", "rejected"]:
			return p
	return null


func _choose():
	var list: Array = []
	var mate = _mate(killer)
	for seat: Dictionary in train.seats:
		var p = seat["person"]
		if p != null and p != killer and p != mate and not p.high() and not killer.high() and not p.papers.has("story") and seat["car_no"] == killer.seat["car_no"] and p.is_seated() \
				and p.status in ["new", "ok", "rejected"] and p.papers.get("problem", "") != "wanted" and not p.duck_goal:
			list.append(p)
	return list[_rng.randi() % list.size()] if not list.is_empty() else null


## Katil yerinden kalkıp kurbanına yürür.
func strike(victim = null) -> bool:
	_victim = victim if victim != null else _choose()
	if _victim == null:
		return false
	state = "go"
	day.orders.cancel_for(killer)
	var f := Builder.FLOOR
	var front: float = killer.seat["pos"].z - 0.52
	var there: float = _victim.seat["pos"].z - 0.35
	killer.walk([Vector3(killer.seat["pos"].x, f, front), Vector3(0, f, front), Vector3(0, f, there)], 2.0, _stab)
	return true


func _go_back() -> void:
	state = "back"
	var f := Builder.FLOOR
	var pos: Vector3 = killer.seat["pos"]
	killer.walk([Vector3(0, f, pos.z - 0.52), Vector3(pos.x, f, pos.z - 0.52), pos], 2.2, func(): killer.sit_down(); state = "")


func _stab() -> void:
	if not is_instance_valid(_victim) or not _victim.is_seated() or watched(killer.seat["car_no"]) or day.phase != "driving":
		_next_in = 14.0
		_go_back()
		return
	day.orders.cancel_for(_victim)
	_victim.fall()
	_victim.evaluated = true
	_victim.papers["murdered"] = victims.size()
	var hidden: Array = []
	for i in CLUES_EACH:
		if not _pool.is_empty():
			hidden.append(_pool.pop_front())
	victims.append({"person": _victim, "car_no": killer.seat["car_no"], "found": false, "clues": hidden, "taken": []})
	_leg_kills += 1
	_next_in = _rng.randf_range(EVERY.x, EVERY.y)
	_testify()
	_go_back()


# ---------------------------------------------------------------- kanıtlar

func clue_text(kind: String) -> String:
	var look: Dictionary = killer.look
	match kind:
		"sac":
			var photo: Dictionary = killer.papers["wanted"].get("photo", look)
			var text := "Avcunda birkaç tel saç: %s." % Papers.HAIR_NAMES[look["hair"]]
			return text + (" Dipleri %s: BOYALI!" % Papers.HAIR_NAMES[photo["hair"]] if photo["hair"] != look["hair"] else "")
		"kumas":
			return "Tırnağında kopmuş iplik: %s bir giysiden." % SHIRTS[look["shirt"]]
		"silah":
			return "Cinayet aleti: %s. Bunu kim yanında taşır?" % TOOLS[killer.papers["claims"][0]["value"]]
		"iz":
			return "Kanlı ayak izi %s sıralara gidiyor." % ("öndeki (1–4.)" if killer.seat["row"] <= 4 else "arkadaki (5–8.)")
		"bilet":
			return "Yırtık bilet koçanı: %s'dan binmiş." % killer.papers["from"] if killer.papers["from"] == "Haydarpaşa" else "Yırtık bilet koçanı: %s." % killer.papers["from"]
		"gozluk":
			return "Yere düşmüş boş bir gözlük kılıfı. Katil gözlüklü."
	return ""


## Oyuncu cesede bakıyor: mercekli küçük oyun açılır.
func examine(person, player) -> void:
	var i: int = person.papers.get("murdered", -1)
	if i < 0 or i >= victims.size():
		return
	_found(victims[i])
	var left: Array = victims[i]["clues"].filter(func(k): return not k in victims[i]["taken"])
	if left.is_empty():
		day.tell(player, "Üstünde başka iz kalmadı. J: dedektif defteri")
		return
	day.fx("ceset|%d|%s" % [i, ",".join(left)], player)


## Küçük oyunda kanıt bulundu. data: "sıra|tür"
func take_clue(data: String) -> void:
	var i := int(data.get_slice("|", 0))
	var kind := data.get_slice("|", 1)
	if i < 0 or i >= victims.size() or not kind in victims[i]["clues"] or kind in victims[i]["taken"] or not is_instance_valid(killer):
		return
	victims[i]["taken"].append(kind)
	clues.append([kind, clue_text(kind)])
	day.announce("Yeni kanıt! " + clues[-1][1] + "   (J: defter)", 6.0)


func _found(entry: Dictionary) -> void:
	if entry["found"]:
		return
	entry["found"] = true
	entry["person"].set_marker("CİNAYET", Color(1.0, 0.25, 0.2))
	day.announce("CİNAYET! %s: bir yolcu öldürülmüş. Cesedi incele (E), yolcuları sorgula, defterine bak (J)." % train.car_title(entry["car_no"]), 7.0)


# ---------------------------------------------------------------- ifadeler

## Cinayetten sonra herkesin bir ifadesi olur: "Cinayet anında ne gördün?" sorusunun cevabı.
func _testify() -> void:
	var car_no: int = killer.seat["car_no"]
	var mate = _mate(killer)
	var decoy = null
	var group: Array = []
	for seat: Dictionary in train.seats:
		var p = seat["person"]
		if p == null or not p.papers.has("answers") or not p.status in ["new", "ok", "rejected"]:
			continue
		if seat["car_no"] != car_no:
			_say(p, FAR[_rng.randi() % FAR.size()])
		elif p != killer:
			group.append(p)
	var paired: Array = group.filter(func(p): return p != mate and _mate(p) != null)
	if not paired.is_empty() and _rng.randf() < 0.6:
		decoy = paired[_rng.randi() % paired.size()]
	for p in group:
		var next = _mate(p)
		if p == mate:
			_say(p, "Yanımdaki bir ara kalktı, “hava alacağım” dedi. Sonra sessizce oturdu.")
		elif p == decoy:
			_say(p, "Yanımdaki kalkıp koridorda gezindi. Su içmeye gitmiş, öyle dedi.")
		else:
			_say(p, _saw(next))
	if mate != null and _rng.randf() < 0.5:
		_say(killer, "Yerimden hiç kalkmadım. Yanımdaki uyuyordu, o da bilir.")
	else:
		_say(killer, "Ben mi? Bütün yol uyudum, yerimden kımıldamadım.")


func _say(person, line: String) -> void:
	if person.papers["asked"].has(4):      # önceki cinayet için verdiği ifade defterde kalır
		person.papers["told"] = person.papers.get("told", []) + [person.papers["answers"][4]]
	person.papers["answers"].resize(5)
	person.papers["answers"][4] = line
	person.papers["murder"] = true
	person.papers["asked"].erase(4)


func _saw(mate) -> String:
	var look: Dictionary = killer.look
	var luck := _rng.randf()
	if luck < 0.4:
		var seen := ["Kalkanın saçı %s gibiydi, ışık vurunca gördüm." % Papers.HAIR_NAMES[look["hair"]],
				"Üstünde %s bir şey vardı." % SHIRTS[look["shirt"]],
				"Bir %s geçti yanımdan, hızlı hızlı." % ("kadın" if look["female"] else "adam"),
				"Gözlüğü parladı karanlıkta." if look["glasses"] else "Gözlüğü yoktu, gözlerini gördüm."]
		if not look["female"]:
			seen.append("Sakallıydı." if look["beard"] else "Sakalı yoktu, ondan eminim.")
			seen.append("Bıyıklı biriydi." if look["mustache"] else "Bıyıksızdı.")
		return seen[_rng.randi() % seen.size()]
	if luck < 0.6:
		return "Ayak sesi %s sıralardan geldi." % ("öndeki" if killer.seat["row"] <= 4 else "arkadaki")
	if luck < 0.8 and mate != null:
		return "Yanımdaki hiç kalkmadı, onunla konuşuyorduk. Ona kefilim."
	return NOTHING[_rng.randi() % NOTHING.size()]


# ---------------------------------------------------------------- dedektif defteri

func number_of(person) -> int:
	if not _numbers.has(person):
		_numbers[person] = _numbers.size() + 1
	return _numbers[person]


func mark(number: int) -> void:
	marks[number] = (int(marks.get(number, 0)) + 1) % 3


## Bir yolcudan öğrenilenler: [başlık, metin]. Evrakına bakılınca bilet ve eşkal, soruldukça cevaplar.
func notes(p) -> Array:
	var q: Dictionary = p.papers
	var asked: Array = q["asked"]
	var list: Array = [["Bilet", "%s → %s" % [q["from"], q["to"]]]]
	var mark: int = p.look.get("mark", 0)
	list.append(["Eşkal", ("%s giysi" % SHIRTS[p.look["shirt"]] if not p.look.get("rich", false) else "şık giyimli") + (", " + Papers.MARKS[mark] if mark > 0 else ", yüzünde iz yok")])
	if asked.has(0):
		list.append(["Mesleği", str(Compare.JOB_NAMES[q["claims"][0]["value"]])])
	if asked.has(1):
		list.append(["İnecek", str(q["claims"][1]["value"])])
	if asked.has(2):
		list.append(["Sohbet", q["answers"][2]])
	if asked.has(3):
		list.append(["Valizi", q["answers"][3]])
	for line: String in q.get("told", []):
		list.append(["Önceki ifade", line])
	if asked.has(4) and q["answers"].size() > 4:
		list.append(["İfade", q["answers"][4]])
	return list


## Defterde görünen her şey: kanıtlar ve o vagondaki şüpheliler.
func book() -> Dictionary:
	if day.guest:
		return shown
	var found: Array = victims.filter(func(v): return v["found"])
	if found.is_empty():
		return {}
	var car_no: int = found[-1]["car_no"]
	var list: Array = []
	for seat: Dictionary in train.seats:
		var p = seat["person"]
		if p == null or seat["car_no"] != car_no or p.status in ["down", "wounded"] or not p.papers.has("name"):
			continue
		var seen: bool = p.status != "new" or not p.papers["asked"].is_empty()
		var look := {}
		for key: String in ["female", "hair", "mustache", "beard", "glasses", "skin"]:
			look[key] = p.look[key]
		look["mark"] = p.look.get("mark", 0) if seen else 0      # izi ancak yakından bakınca görürsün
		list.append([number_of(p), p.papers["name"] if seen else "evrakına bakılmadı", "%d. sıra %s" % [seat["row"], "sağ" if seat["pos"].x > 0.0 else "sol"],
				look, int(marks.get(number_of(p), 0)), Compare.JOB_NAMES[p.papers["claims"][0]["value"]] if p.papers["asked"].has(0) else "", p.status == "arrested", notes(p) if seen else []])
	return {"car": train.car_title(car_no), "dead": found.size(), "clues": clues.duplicate(), "people": list, "solved": solved}


# ---------------------------------------------------------------- her kare

func update(delta: float) -> void:
	for entry: Dictionary in victims:
		if entry["found"] or not is_instance_valid(entry["person"]):
			continue
		var s: float = train.s_of(entry["person"].global_position)
		for p in day.players:
			if not p.down and not p.outside and not p.on_ground and absf(p.pos.y - s) < FIND_NEAR and watched(entry["car_no"]):
				_found(entry)
				break
	if killer == null:
		return
	if not loose():
		if is_instance_valid(killer) and not solved and killer.status in ["arrested", "down", "wounded"] and state != "gone":
			_solve()
		return
	if state == "back" and _next_in > EVERY.x - 1.0 and absf(killer.position.x) < 0.4 and watched(killer.seat["car_no"], true):
		state = ""      # kurbanının başından dönerken görüldü
		killer.stop()
		day.events.start_rampage(killer, "SUÇÜSTÜ! Katili kurbanının başında gördün, silahını çekti! (%s)" % train.car_title(killer.seat["car_no"]))
		return
	if not active or state != "" or day.phase != "driving" or not day.under_way() or _leg_kills >= (LEG_MAX if _crowd() >= SMALL_CAR else 1):
		return
	if killer == day.events.rampage or killer == day.events.held or killer == day.events.standoff:
		return
	_next_in -= delta
	if _next_in > 0.0:
		return
	if day.war.danger() or not killer.is_seated() or not killer.order.is_empty() or killer.eating or watched(killer.seat["car_no"]) \
			or day.players.any(func(p): return p.inspecting == killer) or not strike():
		_next_in = 3.0


func _solve() -> void:
	solved = true
	_drop_questions()
	day.announce("VAKA ÇÖZÜLDÜ! Seri katil: %s." % killer.papers["wanted"]["name"], 6.0)


# ---------------------------------------------------------------- durak

## Durakta: ölenler için ceza; bakılmamış cesetten jandarma bir kanıt çıkarır.
func on_station() -> void:
	if state != "" and loose() and not killer.is_seated():
		state = ""
		killer.stop()
		killer.position = killer.seat["pos"]
		killer.sit_down()
	for entry: Dictionary in victims:
		if is_instance_valid(killer) and entry["taken"].is_empty() and not entry["clues"].is_empty() and not entry.get("closed", false):
			entry["found"] = true
			entry["taken"].append(entry["clues"][0])
			clues.append([entry["clues"][0], "(Jandarma buldu) " + clue_text(entry["clues"][0])])
		entry["closed"] = true
	if victims.size() > _paid:
		day.fine(FINE_DEAD * (victims.size() - _paid), "%d yolcu öldürüldü" % (victims.size() - _paid))
		_paid = victims.size()


## Vaka kapandı: kimseye artık "Cinayet anında ne gördün?" diye sorulmaz.
func _drop_questions() -> void:
	for seat: Dictionary in train.seats:
		var p = seat["person"]
		if p == null or not p.papers.has("murder"):
			continue
		if p.papers["asked"].has(4):      # duyduğun ifade defterde kalır
			p.papers["told"] = p.papers.get("told", []) + [p.papers["answers"][4]]
		p.papers.erase("murder")
		p.papers["asked"].erase(4)
		p.papers["answers"].resize(4)


## Katil bu durakta iniyor ve yakalanmadı.
func got_away() -> void:
	day.fine(FINE_GONE, "Seri katil trenden inip kayboldu")
	state = "gone"
	_drop_questions()
	killer = null


# ---------------------------------------------------------------- internet

func net_state() -> Dictionary:
	return book()


func net_apply(s: Dictionary) -> void:
	shown = s
