extends Node3D
## Rüşvet teklifleri ve küçük hikâyeler: kime denk gelir, ne sorar, sonra ne olur. Metinler tales.gd'de.

const U = preload("res://scripts/util.gd")
const Passenger = preload("res://scripts/passenger.gd")
const Goods = preload("res://scripts/goods.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Builder = preload("res://scripts/train_builder.gd")
const Tales = preload("res://scripts/tales.gd")

# --- Sıklık ve paralar ---
const STORY_DAY := 0.8            # bir günde hikâye çıkma ihtimali (1. gün hep var)
const SECOND := 0.3               # aynı gün ikincisi
const BRIBE_DAY := 0.45           # bir günde rüşvet teklifi ihtimali (2. günden itibaren)
const FINE := 8                   # yakalanınca: rüşvet geri alınır + bu; her seferinde 8 artar
const SEIZED := 4                 # reddedip kaçak eşyayı teslim etmek
const FAVOR_DAYS := Vector2i(1, 3)      # iyilik kaç gün sonra döner
const BOMB_TIME := 55.0           # tik tak başlayınca (sn)
const GIVER := Vector3(4.4, 1.3, -20.0)      # peronda konuşanın yeri (durak ortasına göre)
const TAKER := Vector3(4.4, 1.3, -12.8)
const GOLD := Color(1.0, 0.82, 0.25)

var day
var train
var state
var list: Array = []              # bugünün hikâyeleri {id, step, ...}
var bribe := ""                   # bugünkü teklif (dağıtılınca boşalır)
var bribe_from := 0               # hangi duraktan sonra
var bomb := {}                    # tik tak eden koli {node, left}
var _talks := {}                  # oyuncu -> açık konuşma
var _rng := RandomNumberGenerator.new()
var _tick: AudioStreamPlayer
var _beat := 0.0


## Güne başlarken, yolcular üretilmeden önce.
func plan(the_day) -> void:
	day = the_day
	train = day.train
	state = day.state
	_rng.randomize()
	if day.guest:
		return
	if state.day > 1 and _rng.randf() < BRIBE_DAY:
		bribe = _fresh(Tales.BRIBES.keys())
		bribe_from = _rng.randi_range(0, 1)
	if state.day == 1 or _rng.randf() < STORY_DAY:
		var first := _fresh(Tales.STORIES.keys().filter(func(id): return state.day > 1 or Tales.STORIES[id]["kind"] == "emanet" and Tales.STORIES[id]["from"] == 0))
		_plan_story(first)
		if state.day > 2 and _rng.randf() < SECOND:
			_plan_story(_fresh(Tales.STORIES.keys().filter(func(id): return Tales.STORIES[id]["kind"] != Tales.STORIES[first]["kind"])))


## Daha görülmemiş olanlardan biri; hepsi görüldüyse baştan.
func _fresh(ids: Array) -> String:
	var left := ids.filter(func(id): return not state.seen.has(id))
	if left.is_empty():
		for id: String in ids:
			state.seen.erase(id)
		left = ids
	var id: String = left[_rng.randi() % left.size()]
	state.seen.append(id)
	return id


func _plan_story(id: String) -> void:
	var tale: Dictionary = Tales.STORIES[id]
	var entry := {"id": id, "kind": tale["kind"], "step": "bekliyor", "people": []}
	if tale["kind"] == "yolcu":
		entry["leg"] = _rng.randi_range(0, 2)
		entry["after"] = _rng.randf_range(25.0, 60.0)
	list.append(entry)


func setup() -> void:
	_tick = Sfx.player(self, Sfx.clack(), -6.0)
	if day.guest:
		return
	for i in list.size():
		var s: Dictionary = list[i]
		s["place"] = Vector3(0, 0, -2.4 * i)      # aynı durakta iki kişi üst üste durmasın
		if s["kind"] != "yolcu":
			var tale: Dictionary = Tales.STORIES[s["id"]]
			s["npc"] = _stand(tale["who"], tale["from"], GIVER + s["place"], "!")


## Peronda duran, konuşulabilen biri.
func _stand(look: Dictionary, stop: int, spot: Vector3, mark: String):
	var p := Passenger.new()
	add_child(p)
	var held := look.duplicate()
	held["lantern"] = true      # elinde fenerle bekler, uzaktan görülür
	p.setup(_rng, false, held)
	var xf: Transform3D = day.track.transform_at(day.track.stations[stop % 3]["offset"])
	p.position = xf * spot
	p.rotation.y = xf.basis.get_euler().y + PI / 2.0
	p.set_marker(mark, GOLD)
	train.interactables.append({"node": p.head, "radius": 0.45, "kind": "story", "platform": true, "npc": p})
	return p


func _drop(p) -> void:
	for i in range(train.interactables.size() - 1, -1, -1):
		if train.interactables[i].get("npc") == p:
			train.interactables.remove_at(i)
	if is_instance_valid(p):
		p.queue_free()


# ---------------------------------------------------------------- konuşma

func _ask(player, title: String, text: String, look: Dictionary, choices: Array, answer: Callable) -> void:
	_talks[player.id] = answer
	var face := {}
	if not look.is_empty():
		for key: String in ["female", "hair", "mustache", "beard", "glasses", "skin"]:
			face[key] = look[key]
		face["mark"] = look.get("mark", 0)
	day.fx("story|" + JSON.stringify({"title": title, "text": text, "look": face, "choices": choices}), player)


func choose(index: int, player) -> void:
	if not _talks.has(player.id):
		return
	var answer: Callable = _talks[player.id]
	_talks.erase(player.id)
	answer.call(index, player)


## İlerde dokunacak bir iyilik.
func _favor(id: String) -> void:
	if id != "" and Tales.FAVORS.has(id):
		state.favors.append([id, state.day + _rng.randi_range(FAVOR_DAYS.x, FAVOR_DAYS.y)])


## Sabah: vakti gelen bir iyilik interkomdan haber verilir ve hemen etkisini gösterir.
func morning() -> void:
	for f: Array in state.favors.duplicate():
		if int(f[1]) > state.day:
			continue
		state.favors.erase(f)
		var info: Array = Tales.FAVORS[f[0]]
		var n: int = info[2]
		var extra := ""
		match info[1]:
			"para":
				day.reward(n, "Bir iyiliğin karşılığı")
				extra = "Kesene: +%d kr" % n
			"kasa":
				day.pay_cash(-n, "Bağış")
				extra = "Trenin kasasına: +%d kr" % n
			"komur":
				train.tender = train.tender_cap()
				extra = "Tender doldu."
			"mal":
				var got := PackedStringArray()
				var ids: Array = train.count.keys().filter(func(id): return train.cap(id) > train.count[id] and not id.begins_with("s_"))
				for i in mini(n, ids.size()):
					var id: String = ids.pop_at(_rng.randi() % ids.size())
					train.add_stock(id, 3)
					got.append(Goods.ITEMS[id]["low"])
				extra = "Depoya geldi: " + ", ".join(got) if not got.is_empty() else "Depo zaten doluydu, komşulara dağıttık."
			"ilac":
				var sick: Array = state.family.filter(func(m): return m["sick"] > 0)
				if sick.is_empty():
					day.reward(n, "Bir iyiliğin karşılığı")
					extra = "Evde hasta yokmuş, ilaç parasını yolladı: +%d kr" % n
				else:
					sick[0]["sick"] = 0
					extra = "%s iyileşti." % sick[0]["name"]
			"torpil":
				state.bribe_warned = maxi(state.bribe_warned - 1, 0)
				day.reward(n, "Kumandanlık takdiri")
				extra = "Kesene: +%d kr" % n
		day.ring("SANA BİR HABER VAR", "%s\n\n%s" % [info[0], extra])
		return


# ---------------------------------------------------------------- rüşvet

## Yeni üretilen yolcu bugünkü teklifin sahibi olabilir mi?
func dress(person, stop: int, rich: bool) -> void:
	if bribe == "" or stop == 0 and bribe_from > 0 or not person.papers.has("answers"):
		return
	var info: Dictionary = Tales.BRIBES[bribe]
	var p: Dictionary = person.papers
	if p.has("wanted"):
		return
	if info["on"] == "valiz":
		if p["problem"] != "" or p["inside"] != "" or (info["rich"] and train.has_wagon("vip")) != rich:
			return
		p["inside"] = info["item"]
		p["bag"] = true
		p["problem"] = "kacak"
		p["answers"][3] = "Şey… valizime ne diye baktınız ki? Gelin şunu konuşalım."
	elif not p["problem"] in info["needs"]:
		return
	p["bribe"] = bribe
	p["armed"] = false
	bribe = ""


## E ile konuşunca: valizinde kaçak eşya bulunan yolcu teklifini yapar.
func offer(person, player) -> bool:
	var id: String = person.papers.get("bribe", "")
	if id == "" or person.papers.has("bribe_done") or person.status in ["down", "wounded", "arrested"]:
		return false
	var info: Dictionary = Tales.BRIBES[id]
	var pay := _rng.randi_range(info["pay"][0], info["pay"][1])
	person.papers["bribe_done"] = true
	_ask(player, "RÜŞVET TEKLİFİ", info["text"], person.look, ["Parayı al, sus (+%d kr)" % pay, "Reddet: sıradaki durakta jandarmaya"], func(index: int, p):
		if not is_instance_valid(person) or person.status in ["down", "wounded", "arrested"]:
			return
		if index >= 0 and person.status == "new":
			day.stats["checked"] += 1
		if index == 0:
			day.reward(pay, "Kimse görmeden cebine giren")
			person.papers["bribed"] = pay
			person.papers["real"] = person.papers["problem"]
			person.papers["problem"] = ""
			person.status = "ok"
			person.set_marker("OK", Color(0.45, 1.0, 0.45))
			p._say(person, "Anlaştık. Sizi tanımıyorum, siz de beni.")
			p.message.emit("İneceği durakta yakalanırsa senin adını verebilir.")
		elif index == 1:
			if info["on"] == "valiz":
				day.reward(SEIZED, "Kaçak eşya teslim edildi")
			person.status = "rejected"
			person.set_marker("X", Color(1.0, 0.3, 0.2))
			day.orders.cancel_for(person)
			p._say(person, "Pişman olacaksınız!")
		else:      # cevap vermeden kapattı: yeniden sorulabilir
			person.papers.erase("bribe_done"))
	return true


## İndirme kararı verilince araya girer. true: karar beklesin.
func before_reject(person, player) -> bool:
	var id: String = person.papers.get("bribe", "")
	return id != "" and Tales.BRIBES[id]["on"] == "indir" and player != null and offer(person, player)


func _check_bribed() -> void:
	for seat: Dictionary in train.seats:
		var person = seat["person"]
		if person == null or not person.papers.has("bribed") or person.status in ["down", "wounded"]:
			continue
		if day.ROUTE.find(person.dest) > day.leg and day.leg < day.ROUTE.size() - 1:
			continue
		var info: Dictionary = Tales.BRIBES[person.papers["bribe"]]
		var pay: int = person.papers["bribed"]
		person.papers.erase("bribed")
		if _rng.randf() < float(info["risk"]):
			state.bribe_warned += 1
			day.fine(pay + FINE * state.bribe_warned, "%s yakalandı, rüşveti söyledi" % person.papers["name"])
			day.ring("UMUM MÜDÜRLÜK — RÜŞVET İHTARI", Tales.WARNINGS[mini(state.bribe_warned, Tales.WARNINGS.size()) - 1] % [day.next_station()["name"], person.papers["name"]])
			person.status = "rejected"
			person.set_marker("YAKALANDI", Color(1.0, 0.3, 0.2))
			person.evaluated = true
		else:
			_favor(info.get("favor", ""))


# ---------------------------------------------------------------- hikâyeler: konuşmaya gelen

func _of(npc) -> Dictionary:
	for s: Dictionary in list:
		if s.get("npc") == npc or s.get("npc2") == npc or s.get("child") == npc:
			return s
	return {}


## Bir "story" düğmesine E.
func use(it: Dictionary, player) -> void:
	if it.get("what", "") == "koli":
		_take_bomb(player)
		return
	if it.get("what", "") == "hedef":
		_free(player)
		return
	var s := _of(it["npc"])
	if s.is_empty():
		return
	var tale: Dictionary = Tales.STORIES[s["id"]]
	if it["npc"] == s.get("npc2"):
		_deliver(s, tale, player)
	elif it["npc"] == s.get("child"):
		_child(s, tale, player)
	elif s["step"] == "bekliyor":
		_offer_job(s, tale, player)
	else:
		player.message.emit("Yolun açık olsun!")


func prompt(it: Dictionary) -> String:
	if it.get("what", "") == "koli":
		return "[E] Koliyi kap!  %d sn" % ceili(bomb.get("left", 0.0))
	if it.get("what", "") == "hedef":
		var rest: int = day.outpost.alive().size()
		return "Önce %d askeri etkisiz hale getir" % rest if rest > 0 else ("[E] Esiri çöz" if day.outpost.hostage != null else "[E] Şifre defterini al")
	var s := _of(it["npc"])
	return "[E] Konuş" if not s.is_empty() and (s["step"] == "bekliyor" or it["npc"] != s.get("npc")) else "Seni uğurluyor"


func _offer_job(s: Dictionary, tale: Dictionary, player) -> void:
	var text: String = tale["ask"]
	if tale.has("site"):
		text = text % day.outpost.rail(tale["site"])
	var yes := "Tamam, sen merak etme"
	if tale["kind"] == "baskin":
		yes = "Treni orada durdururum (tehlikeli)"
	_ask(player, tale["title"], text, tale["who"], [yes, "Yapamam, kusura bakma"], _take_job.bind(s, tale))


func _take_job(index: int, p, s: Dictionary, tale: Dictionary) -> void:
	if s["step"] != "bekliyor" or index < 0:
		return
	s["npc"].set_marker("")
	if index == 1:
		s["step"] = "bitti"
		p._say(s["npc"], "Anladım… Başkasına sorarım.")
		return
	s["step"] = "yolda"
	p._say(s["npc"], "Allah razı olsun!")
	match tale["kind"]:
		"emanet":
			s["npc2"] = _stand(tale["to_who"], tale["to"], TAKER + s.get("place", Vector3.ZERO), "!")
			day.announce("Emanet sende: %s. %s peronunda bekleyene ver." % [tale["item"], _place(tale["to"])], 6.0)
		"paket":
			_put_bomb()
			s["after"] = _rng.randf_range(40.0, 70.0)
			day.announce("Koli valiz vagonunda. İzmit'te alacaklar.", 5.0)
		"baskin":
			day.outpost.start(tale["site"], {} if s["id"] == "karakol" else {"female": false, "hair": 3 if s["id"] == "koy" else 1, "mustache": true, "beard": s["id"] == "koy", "glasses": false, "skin": 2, "shirt": 5, "pants": 2})
			var spot := U.node(self)
			spot.position = day.outpost.world(tale["site"], day.outpost.sites[tale["site"]]["goal"]) + Vector3(0, 1.0, 0)
			s["spot"] = spot
			train.interactables.append({"node": spot, "radius": 0.8, "kind": "story", "ground": true, "what": "hedef", "npc": spot})
			day.announce("%s rayında dur, solda in (dış kapı). Yol sana kaç metre kaldığını yazar." % day.outpost.rail(tale["site"]), 8.0)


func _place(stop: int) -> String:
	return day.track.stations[stop % 3]["name"]


func _deliver(s: Dictionary, tale: Dictionary, player) -> void:
	if s["step"] != "yolda":
		return
	s["step"] = "bitti"
	var pay: int = tale["pay"]
	var text: String = tale["end"]
	if s.get("shaken", false) and tale.has("crash"):
		pay = tale["crash"]
		text = tale["end_crash"]
	elif s.get("late", false) and tale.has("late"):
		pay = tale["late"]
	s["npc2"].set_marker("")
	day.reward(pay, "Emanet yerine ulaştı")
	if not s.get("shaken", false):
		_favor(tale.get("favor", ""))
	_ask(player, "EMANET YERİNE ULAŞTI", text, tale["to_who"], ["Güle güle kullan (+%d kr)" % pay], func(_i, _p): pass)


# ---------------------------------------------------------------- trendeki yolcular

## Yanındaki boş koltuk (yoksa boş).
func _beside(person) -> Dictionary:
	var free: Array = train.seats.filter(func(q): return q["car"] == person.seat["car"] and q["row"] == person.seat["row"] and q["person"] == null and signf(q["pos"].x) == signf(person.seat["pos"].x))
	return free[0] if not free.is_empty() else {}


func _free_person(kind: String, alone: bool = false):
	var fit: Array = []
	for seat: Dictionary in train.seats:
		var p = seat["person"]
		if p == null or not p.is_seated() or p.high() or not p.status in ["new", "ok"] or p.rich or not p.order.is_empty() or p.eating or p.armed_now or p == day.murder.killer:
			continue
		if p.papers["problem"] != "" or p.papers["inside"] != "" or p.papers.has("wanted") or p.papers.has("bribe") or p.papers.has("story"):
			continue
		if day.ROUTE.find(p.dest) < day.leg:
			continue
		if kind == "kadin" and not p.look["female"] or kind in ["erkek", "ihtiyar"] and p.look["female"]:
			continue
		if alone and _beside(p).is_empty():
			continue
		fit.append(p)
	if fit.is_empty():
		return null
	if kind == "ihtiyar":      # kır saçlı varsa o
		var old := fit.filter(func(p): return p.look["hair"] == 3)
		if not old.is_empty():
			fit = old
	return fit[_rng.randi() % fit.size()]


func _begin(s: Dictionary) -> void:
	var tale: Dictionary = Tales.STORIES[s["id"]]
	if tale["who"] == "cocuk":
		var s0: float = float(train.cars[train.STORAGE]["start"]) + 5.35
		s["child"] = _kid(Vector2(0.45, s0), "!")
		s["step"] = "sahnede"
		day.announce("Depodan bir hapşırık sesi geldi…", 5.0)
		return
	var person = _free_person(tale["who"], tale.get("child", false))
	if person == null:
		return
	s["person"] = person
	s["step"] = "sahnede"
	person.papers["story"] = s["id"]
	person.set_marker("!", GOLD)
	if tale.get("child", false):
		var next := _beside(person)
		if not next.is_empty():
			var kid := Passenger.new()
			next["car"].add_child(kid)
			kid.setup(_rng, true, {"female": true, "hair": person.look["hair"], "mustache": false, "beard": false, "glasses": false, "skin": person.look["skin"], "shirt": 1, "pants": 0, "child": true})
			kid.position = next["pos"] + Vector3(0, 0.17, 0)
			s["people"].append(kid)
			s["kid"] = kid
	if s["id"] in ["dogum", "ihtiyar", "kayip"]:
		day.announce("Yolcu vagonundan biri sana sesleniyor!", 5.0)


## Trende ayakta duran çocuk.
func _kid(at: Vector2, mark: String):
	var kid := Passenger.new()
	add_child(kid)
	kid.setup(_rng, false, {"female": false, "hair": _rng.randi_range(0, 2), "mustache": false, "beard": false, "glasses": false, "skin": _rng.randi_range(0, 3), "shirt": 3, "pants": 1, "child": true})
	kid.rail_train = train
	kid.rail_pos = at
	kid._heading = _rng.randf() * TAU
	kid.set_marker(mark, GOLD)
	train.interactables.append({"node": kid.head, "radius": 0.5, "kind": "story", "npc": kid})
	return kid


## Hikâyesi olan yolcuya E. true: konuşma bizde.
func talk(person, player) -> bool:
	if person.papers.has("found") and Tales.BRIBES.get(person.papers.get("bribe", ""), {}).get("on", "") == "valiz" and person.status in ["new", "ok"] and offer(person, player):
		return true
	var id: String = person.papers.get("story", "")
	if id == "":
		return false
	for s: Dictionary in list:
		if s.get("person") == person and s["step"] == "sahnede":
			_start_talk(s, Tales.STORIES[id], player)
			return true
		if s.get("person") == person and s["step"] == "bekleniyor":
			return _bring(s, Tales.STORIES[id], player)
	return false


func person_prompt(person, player) -> String:
	if person.papers.has("found") and person.papers.has("bribe") and not person.papers.has("bribe_done"):
		return "[E] Valizindekini sor"
	for s: Dictionary in list:
		if s.get("person") == person:
			if s["step"] == "sahnede":
				return "[E] Derdini dinle"
			if s["step"] == "bekleniyor":
				return ("[E] Ver" if _has(Tales.STORIES[s["id"]], player) else str(Tales.STORIES[s["id"]]["wait"])) + "   %d sn" % ceili(s["left"])
	return ""


func _start_talk(s: Dictionary, tale: Dictionary, player) -> void:
	_ask(player, tale["title"], tale["text"], s["person"].look if s.has("person") else s["child"].look, tale["choices"], func(index: int, p):
		if s["step"] == "sahnede" and index >= 0:
			_answer(s, tale, index, p))


func _done(s: Dictionary) -> void:
	s["step"] = "bitti"
	var person = s.get("person")
	if person != null and is_instance_valid(person):
		person.papers.erase("story")
		if person.status in ["new", "ok"]:
			person.set_marker("?" if person.status == "new" else "OK", Color(1, 1, 1) if person.status == "new" else Color(0.45, 1.0, 0.45))


func _answer(s: Dictionary, tale: Dictionary, index: int, player) -> void:
	var person = s.get("person")
	match s["id"]:
		"biletsiz":
			if index == 0:
				day.expense(4, "Küçük kızın bileti")
				player._say(person, "Bunu hiç unutmayacağım!")
				_favor("biletsiz")
			elif index == 1:
				s["risk"] = true
				player._say(person, "Sağ olun, sesimizi çıkarmayız.")
			else:
				person.status = "rejected"
				person.evaluated = true
				person.set_marker("X", Color(1.0, 0.3, 0.2))
			s["step"] = "bitti"
			person.papers.erase("story")
			if index < 2:
				_done(s)
		"yazitura":
			if index == 2:
				player._say(person, "Akıllı adamsınız.")
			else:
				var won := _rng.randf() < 0.5
				var side: String = ["Yazı", "Tura"][index if won else 1 - index]
				if won:
					day.reward(5, "Yazı tura")
				else:
					day.expense(5, "Yazı tura")
				player._say(person, "%s geldi! %s" % [side, "Helal olsun." if won else "Şansınıza küsün."])
			_done(s)
		"kayip":
			if index == 1:
				_done(s)
				return
			var car: int = [train.LUGGAGE, train.KITCHEN, train.STORAGE][_rng.randi() % 3]
			s["child"] = _kid(Vector2(0.0, float(train.cars[car]["start"]) + float(train.cars[car]["length"]) * 0.52), "")
			s["step"] = "araniyor"
			player.message.emit("Çocuk arka vagonlardan birinde olabilir.")
		"kemanci":
			if index == 1:
				_done(s)
				return
			s["step"] = "caliyor"
			s["left"] = tale["time"]
			person.set_marker("♪", GOLD)
			for o: Dictionary in day.orders.list:      # yolcular oyalanır
				o["time"] += 40.0
			player._say(person, "Bu parça cephedekilere!")
		"cirak":
			var kid = s["child"]
			if index == 0:
				s["step"] = "calisiyor"
				kid.set_marker("ÇIRAK", Color(0.75, 0.9, 1.0))
				_walk(kid, Vector2(-0.3, 8.75))
				day.announce("Çırak ocağı devraldı: son durağa kadar kömürü o atar.", 6.0)
			elif index == 1:
				s["step"] = "teslim"
				kid.set_marker("X", Color(1.0, 0.3, 0.2))
			else:
				s["step"] = "sakli"
				kid.set_marker("")
		"tehdit":
			var foe = _free_person("erkek")
			if index == 1 or foe == null:
				_done(s)
				if foe == null or _rng.randf() < 0.5:
					return
			_done(s)
			s["foe"] = foe
			s["step"] = "pusuda"
			s["left"] = _rng.randf_range(14.0, 24.0)
			foe.papers["armed"] = true
			foe.papers["story"] = "tehdit"
			foe.set_marker("!", Color(1.0, 0.45, 0.3))
			player.message.emit("Üstünde kırmızı ! olan adam. Tabancan hazır olsun (1).")
		_:
			if tale["choices"].size() > 1 and index == 1:
				_done(s)
				return
			s["step"] = "bekleniyor"
			s["left"] = tale["time"]
			s["given"] = []
			person.set_marker("BEKLİYOR", GOLD)
			day.announce("%s: %s" % [tale["title"], tale["wait"]], 5.0)


func _has(tale: Dictionary, player) -> bool:
	if tale.get("kit", false):
		return player.pocket["ilkyardim"] > 0
	return tale["items"].any(func(id): return player.tray.has(id))


func _bring(s: Dictionary, tale: Dictionary, player) -> bool:
	if not _has(tale, player):
		player.message.emit(tale["wait"])
		return true
	if tale.get("kit", false):
		player.pocket["ilkyardim"] -= 1
		if player.pocket["ilkyardim"] <= 0 and player.held == "ilkyardim":
			player.held = ""
	else:
		for id: String in tale["items"]:
			if player.tray.has(id) and not s["given"].has(id):
				player.tray.erase(id)
				s["given"].append(id)
		player._refresh_tray()
		if s["given"].size() < tale["items"].size():
			var rest: Array = tale["items"].filter(func(id): return not s["given"].has(id)).map(func(id): return Goods.ITEMS[id]["low"])
			player.message.emit("Tamam, şimdi de %s!" % " ve ".join(rest))
			return true
	if int(tale["pay"]) > 0:
		day.reward(tale["pay"], "Yolcuya yardım")
	_favor(tale.get("favor", ""))
	var look: Dictionary = s["person"].look
	_done(s)
	_ask(player, tale["title"], tale["end"], look, ["Ne mutlu" + (" (+%d kr)" % tale["pay"] if int(tale["pay"]) > 0 else "")], func(_i, _p): pass)
	return true


func _child(s: Dictionary, tale: Dictionary, player) -> void:
	if s["id"] == "cirak":
		if s["step"] == "sahnede":
			_start_talk(s, tale, player)
		else:
			player.message.emit("“Ocak bende ağabey, sen yola bak!”" if s["step"] == "calisiyor" else "Çocuk susuyor.")
		return
	if s["step"] != "araniyor":
		return
	s["step"] = "getiriliyor"
	player._say(s["child"], "Tamam, buldun beni!")
	var home: float = train.s_of(s["person"].global_position) - 0.45
	_walk(s["child"], Vector2(0.0, home), func():
		s["child"].set_marker("")
		day.reward(tale["pay"], "Kayıp çocuk bulundu")
		_favor(tale["favor"])
		_done(s))


func _walk(kid, to: Vector2, done: Callable = Callable()) -> void:
	var path: Array[Vector2] = [Vector2(0.0, kid.rail_pos.y), Vector2(0.0, to.y), to]
	kid.walk_rail(train, kid.rail_pos, path, 2.6, done)


## Yürüyen çocuklar: kapılar onlara açılır.
func walkers() -> Array:
	return list.filter(func(s): return s.has("child") and is_instance_valid(s["child"]) and s["child"].is_walking()).map(func(s): return s["child"].rail_pos.y)


# ---------------------------------------------------------------- tik tak eden koli

func _put_bomb() -> void:
	var car: Node3D = train.cars[train.LUGGAGE]["node"]
	var n := U.node(car, Vector3(0.42, Builder.FLOOR, 3.6))
	U.box(n, Vector3(0.44, 0.34, 0.4), Vector3(0, 0.17, 0), U.mat(Color(0.55, 0.4, 0.22), 1.0))
	for z: float in [-0.12, 0.12]:
		U.box(n, Vector3(0.45, 0.35, 0.03), Vector3(0, 0.17, z), U.mat(Color(0.3, 0.2, 0.1), 1.0))
	U.bake(n, [], false)
	bomb = {"node": n, "left": BOMB_TIME, "on": false}


func _start_bomb() -> void:
	bomb["on"] = true
	train.interactables.append({"node": bomb["node"], "radius": 0.6, "kind": "story", "what": "koli", "npc": bomb["node"]})
	day.announce("Valiz vagonundaki koliden TİK TAK sesi geliyor! Kap ve trenden at!", 7.0)


func _take_bomb(player) -> void:
	if bomb.is_empty() or player.bomb:
		return
	if not player.haul.is_empty() or player.tube:
		player.message.emit("Önce elindekini bırak (Q).")
		return
	player.bomb = true
	for i in range(train.interactables.size() - 1, -1, -1):
		if train.interactables[i].get("what", "") == "koli":
			train.interactables.remove_at(i)
	bomb["node"].visible = false
	day.tell(player, "Koli sende! Vagonların arasındaki geçide ya da açık dış kapıya çık, Q ile at!", 6.0)


## Q: koliyi atar. Açık bir yer değilse atılamaz.
func throw_bomb(player) -> void:
	var open: bool = player.on_ground or player.on_platform() or train.place_of(player.pos.y) in ["gecit", "tender"]
	var side := 1.0
	for door: Dictionary in train.side_doors:
		if float(door["amount"]) > 0.6 and absf(float(door["s"]) - player.pos.y) < 1.1:
			open = true
			side = door["side"]
	if not open:
		player.message.emit("Burada atılmaz! Vagonların arasındaki geçide çık.")
		return
	player.bomb = false
	var at: Vector3 = train.walker_transform(16.0 * side, player.pos.y, -0.2).origin
	_end_bomb()
	day.war._boom_all(at, "yakin")
	train.jolt(0.5)
	day.reward(Tales.STORIES["tiktak"]["pay"], "Bombalı koli trenden atıldı")
	day.announce("Koli dışarıda patladı! Bütün treni kurtardın.", 6.0)


func _end_bomb() -> void:
	for i in range(train.interactables.size() - 1, -1, -1):
		if train.interactables[i].get("what", "") == "koli":
			train.interactables.remove_at(i)
	if not bomb.is_empty() and is_instance_valid(bomb["node"]):
		bomb["node"].queue_free()
	bomb = {}
	for s: Dictionary in list:
		if s["kind"] == "paket":
			s["step"] = "bitti"


func _explode() -> void:
	var carrier = null
	for p in day.players:
		if p.bomb:
			carrier = p
			p.bomb = false
	var s: float = carrier.pos.y if carrier != null else float(train.cars[train.LUGGAGE]["start"]) + 8.6
	_end_bomb()
	day.war._boom_all(train.walker_transform(2.4, s, 1.0).origin, "isabet")
	day.faults.crash(3, true)
	for p in day.players:
		if absf(p.pos.y - s) < 7.0 and not p.on_ground:
			day.player_hit(35.0, p)
	day.announce("Koli patladı! Treni onar.", 5.0)


# ---------------------------------------------------------------- baskın

func goal_text() -> String:
	return "Esirin yanına git." if day.outpost.hostage != null else "Masadaki defteri al."


func _free(player) -> void:
	if not day.outpost.alive().is_empty():
		player.message.emit("Önce askerleri etkisiz hale getir!")
		return
	for s: Dictionary in list:
		if s["kind"] != "baskin" or s["step"] != "yolda":
			continue
		var tale: Dictionary = Tales.STORIES[s["id"]]
		s["step"] = "bitti"
		_drop(s["spot"])
		s.erase("spot")
		day.outpost.show_book(false)
		var look := {}
		if day.outpost.hostage != null:
			day.outpost.hostage.cuffed = false
			day.outpost.hostage.set_marker("")
			look = day.outpost.hostage.look
		day.reward(tale["pay"], "Baskın başarıldı")
		_favor(tale["favor"])
		_ask(player, tale["title"], tale["end"], look, ["Trene dönüyorum (+%d kr)" % tale["pay"]], func(_i, _p): pass)


## Sağ üstteki yazıya eklenen satır: yolda nereye gidiliyor?
func hint() -> String:
	var lines := ""
	var stop: int = day.here()
	for s: Dictionary in list:
		if day.phase != "driving" and s["kind"] != "yolcu":
			if s["step"] == "bekliyor" and Tales.STORIES[s["id"]]["from"] == stop and day.phase != "done":
				lines += "\nPeronda biri seni bekliyor (!)"
			elif s["kind"] == "emanet" and s["step"] == "yolda" and Tales.STORIES[s["id"]]["to"] % 3 == stop:
				lines += "\nEmaneti bekleyen peronda (!)"
				continue
		if s["step"] != "yolda":
			continue
		var tale: Dictionary = Tales.STORIES[s["id"]]
		if s["kind"] == "emanet":
			lines += "\nEmanet: %s → %s" % [tale["item"], _place(tale["to"])]
		elif s["kind"] == "baskin":
			var d: float = wrapf(day.outpost.offset(tale["site"]) - train.distance, -day.track.length / 2.0, day.track.length / 2.0)
			lines += "\n%s — %s: %s" % [day.outpost.rail(tale["site"]), day.outpost.NAMES[tale["site"]], "%d m" % roundi(d) if d > 12.0 else ("SOLDA, DUR VE İN" if d > -60.0 else "geçtin, %d m geride" % roundi(-d))]
	return lines


# ---------------------------------------------------------------- akış

func update(delta: float) -> void:
	for s: Dictionary in list:
		if s.has("person") and s["step"] in ["sahnede", "bekleniyor", "caliyor", "araniyor", "getiriliyor"] and (not is_instance_valid(s["person"]) or not s["person"].status in ["new", "ok"]):
			s.erase("person")
			s["step"] = "bitti"
		if day.phase != "driving":
			continue
		match s["step"]:
			"bekliyor":
				if s["kind"] == "yolcu" and s["leg"] == day.leg:
					s["after"] -= delta
					if s["after"] <= 0.0:
						s["after"] = 8.0      # uygun biri yoksa biraz sonra yeniden
						_begin(s)
			"yolda":
				if s["kind"] == "paket" and not bomb.is_empty() and not bomb["on"]:
					s["after"] -= delta
					if s["after"] <= 0.0:
						_start_bomb()
			"bekleniyor":
				s["left"] -= delta
				if s["left"] <= 0.0:
					day.announce(Tales.STORIES[s["id"]]["fail"], 5.0)
					_done(s)
			"caliyor":
				s["left"] -= delta
				if s["left"] <= 0.0:
					day.reward(Tales.STORIES[s["id"]]["pay"], "Kemancının payı")
					_done(s)
			"calisiyor":
				if train.firebox < train.FIREBOX_CAPACITY * 0.62 and train.tender > 1.0 and not s["child"].is_walking():
					var n := minf(delta * 1.6, train.tender)
					train.firebox += n
					train.tender -= n
			"pusuda":
				s["left"] -= delta
				var foe = s["foe"]
				if not is_instance_valid(foe) or not foe.is_seated() or not foe.status in ["new", "ok"]:
					s["step"] = "bitti"
				elif s["left"] <= 0.0 and day.events.standoff == null and not day.players.all(func(p): return p.on_ground):
					s["step"] = "bitti"
					foe.papers.erase("story")
					day.events.start_standoff(foe)
	if not bomb.is_empty() and bomb["on"]:
		bomb["left"] -= delta
		_beat -= delta
		if _beat <= 0.0:
			_beat = clampf(bomb["left"] / 40.0, 0.25, 1.0)
			_tick.pitch_scale = 2.2
			_tick.play()
		if bomb["left"] <= 0.0:
			_explode()
	_cull()


func _cull() -> void:
	var at: Vector3 = train.cars[2]["node"].global_position
	for s: Dictionary in list:
		for key: String in ["npc", "npc2"]:
			var p = s.get(key)
			if p != null and is_instance_valid(p):
				var near: bool = p.position.distance_to(at) < 420.0
				if p.visible != near:
					p.visible = near
					p.set_process(near)


## Tren çarptı: ürken kuş, kırılan emanet.
func shaken() -> void:
	for s: Dictionary in list:
		if s["step"] == "yolda":
			s["shaken"] = true


func on_station() -> void:
	_check_bribed()
	var stop: int = day.ROUTE[day.leg]
	for s: Dictionary in list:
		var tale: Dictionary = Tales.STORIES[s["id"]]
		if s.get("risk", false):
			s["risk"] = false
			if _rng.randf() < 0.35:
				day.fine(6, "Biletsiz çocuk fark edildi")
			else:
				_favor("biletsiz")
		if s["kind"] == "emanet" and s["step"] == "yolda" and day.time_left < 0.0:
			s["late"] = true
		if s["kind"] == "yolcu" and s["step"] == "teslim":
			day.reward(3, "Kaçak çocuk jandarmaya teslim edildi")
		if s["kind"] == "yolcu" and s["step"] == "calisiyor" and stop == 0:
			_favor("cirak")
		if s["kind"] == "yolcu" and s["step"] != "bekliyor" and not (s["step"] in ["calisiyor", "sakli"] and stop != 0):
			_done(s)
			if s.has("child"):
				_drop(s["child"])
				s.erase("child")
			if s.has("kid"):
				if is_instance_valid(s["kid"]):
					s["kid"].queue_free()
				s.erase("kid")
		if s["kind"] == "baskin" and s["step"] == "yolda" and tale["site"] == day.leg:
			s["step"] = "bitti"
			_drop(s["spot"])
			s.erase("spot")
	if day.outpost.active == day.leg:
		day.outpost.clear()
	if not bomb.is_empty():      # patlamadan varıldı
		for p in day.players:
			p.bomb = false
		_end_bomb()
		day.announce("Koliyi istasyondaki istihkâmcılar etkisiz hale getirdi.", 5.0)


# ---------------------------------------------------------------- internet

func net_state() -> Array:
	return [not bomb.is_empty() and bomb["node"].visible, not bomb.is_empty() and bomb["on"], day.outpost._book != null]


func net_apply(s: Array) -> void:
	if s[0] and bomb.is_empty():
		_put_bomb()
	elif not s[0] and not bomb.is_empty() and is_instance_valid(bomb["node"]):
		bomb["node"].visible = false
	if not s[1] and not s[0] and not bomb.is_empty():
		bomb["node"].queue_free()
		bomb = {}
	if not bomb.is_empty():
		bomb["on"] = s[1]
	day.outpost.show_book(s[2])


## Katılanın ekranında yalnız tik tak sesi.
func net_update(delta: float) -> void:
	if not bomb.is_empty() and bomb["on"]:
		bomb["left"] -= delta
		_beat -= delta
		if _beat <= 0.0:
			_beat = clampf(bomb["left"] / 40.0, 0.25, 1.0)
			_tick.pitch_scale = 2.2
			_tick.play()
