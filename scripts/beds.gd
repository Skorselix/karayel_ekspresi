extends Node
## VIP salonunun üstündeki yataklı kat: yatak satışı, uyuyanlar, çarşaflar.
## Yatak durumları: hazir, ayrildi (yolcu geliyor), dolu, kirli, bos (çarşafsız).

const Builder = preload("res://scripts/train_builder.gd")
const Goods = preload("res://scripts/goods.gd")

# --- Ayarlar (fiyatı goods.gd'de "yatak") ---
const WISH := 0.35                      # VIP bir şey isterken yatak isteme ihtimali
const SLEEP := Vector2(55.0, 95.0)      # kaç sn uyur
const FAR := 1500.0                     # durağa bundan azı kaldıysa kimse yatmak istemez (m)
const WAKE := 800.0                     # durağa bu kadar kala herkes uyanır
const CARRY := 4                        # elde en çok kaç kirli çarşaf

var day
var train
var beds: Array = []          # {state, person, left}
var basket := 0               # teknenin yanındaki sepette bekleyen kirli çarşaf
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()
	for i in Builder.BEDS.size():
		beds.append({"state": "hazir", "person": null, "left": 0.0})


func _mark(i: int, state: String) -> void:
	beds[i]["state"] = state
	train.show_bed(i, state)


func _free() -> int:
	for i in beds.size():
		if beds[i]["state"] == "hazir":
			return i
	return -1


## Yatağın trendeki yeri (x, s).
func _spot(i: int) -> Vector2:
	var at: Vector2 = Builder.BEDS[i]
	return Vector2(at.x, train.deck_s() + at.y)


func _ladder() -> float:
	return train.deck_s() + Builder.LADDER_Z


# ---------------------------------------------------------------- satış

## Bu yolcu şimdi yatak ister mi?
func wants(person) -> bool:
	if not person.rich or not train.has("yatak") or day.phase != "driving" or day.distance_to_stop() < FAR or person == day.murder.killer:
		return false
	if person.get_meta("slept", -1) == day.leg or _rng.randf() > WISH:
		return false
	var asked: int = day.orders.list.filter(func(o): return o["item"] == "yatak").size()
	return beds.filter(func(b): return b["state"] == "hazir").size() > asked


## Yolcu yatağına gider; ücreti kasaya girer.
func give(person, player) -> bool:
	var i := _free()
	if i < 0:
		return false
	var pay: Array = day.orders.deliver(person.order)
	day.pay_cash(-pay[0], "Yatak ücreti")
	player.message.emit("Yatak verildi: kasaya +%d kr%s" % [pay[0], "   VIP bahşişi: sana +%d kr" % pay[1] if pay[1] > 0 else ""])
	person.set_meta("slept", day.leg)
	person.bunk = i
	beds[i]["person"] = person
	_mark(i, "ayrildi")
	var s: float = train.s_of(person.global_position)
	var x: float = person.seat["pos"].x
	var path: Array[Vector2] = [Vector2(x, s - 0.52), Vector2(0, s - 0.52), Vector2(0, _ladder()), Vector2(0.5, _ladder())]
	person.walk_rail(train, Vector2(x, s), path, 1.7, func(): person.climb(Builder.DECK, _to_bed.bind(i, person)))
	return true


func _to_bed(i: int, person) -> void:
	var at := _spot(i)
	var path: Array[Vector2] = [Vector2(0, _ladder()), Vector2(0, at.y), Vector2(at.x * 0.45, at.y)]
	person.walk_rail(train, person.rail_pos, path, 1.5, func():
		person.rail_pos = Vector2(at.x, at.y - 0.86)
		person.rail_y = Builder.DECK + 0.5
		person._climb_to = person.rail_y
		person.lie_down()
		beds[i]["left"] = _rng.randf_range(SLEEP.x, SLEEP.y)
		_mark(i, "dolu"))


func _wake(i: int) -> void:
	var person = beds[i]["person"]
	_mark(i, "kirli")
	beds[i]["person"] = null
	person.wake_up()
	_rising.append([person, i])


var _rising: Array = []       # yataktan doğrulanlar [yolcu, yatak]


func _go_back(person, i: int) -> void:
	var at := _spot(i)
	person.sleeping = false
	person.rail_pos = Vector2(at.x * 0.45, at.y)
	person.rail_y = Builder.DECK
	person._climb_to = person.rail_y
	var path: Array[Vector2] = [Vector2(0, at.y), Vector2(0, _ladder()), Vector2(0.5, _ladder())]
	person.walk_rail(train, person.rail_pos, path, 1.6, func(): person.climb(Builder.FLOOR, _to_seat.bind(person)))


func _to_seat(person) -> void:
	var s: float = train.deck_s() + person.seat["pos"].z
	var x: float = person.seat["pos"].x
	var path: Array[Vector2] = [Vector2(0, _ladder()), Vector2(0, s - 0.52), Vector2(x, s - 0.52)]
	person.walk_rail(train, person.rail_pos, path, 1.7, func():
		person.leave_rail()
		person.bunk = -1)


## Durağa varıldı: hâlâ üst katta ya da yolda olan varsa koltuğuna döner.
func all_back() -> void:
	_rising.clear()
	for i in beds.size():
		if beds[i]["person"] != null:
			_mark(i, "kirli" if beds[i]["state"] == "dolu" else "hazir")
			beds[i]["person"] = null
	for seat: Dictionary in train.seats:
		var p = seat["person"]
		if p != null and p.bunk >= 0:
			p.stop()
			p.sleeping = false
			p.bunk = -1
			p._fall = 0.0
			p._rising = false
			p.leave_rail()
			p._sit = 1.0


func update(delta: float) -> void:
	for i in beds.size():
		var b: Dictionary = beds[i]
		if b["person"] == null:
			continue
		if not is_instance_valid(b["person"]):
			b["person"] = null
			_mark(i, "kirli" if b["state"] == "dolu" else "hazir")
		elif b["state"] == "dolu":
			b["left"] -= delta
			if b["left"] <= 0.0 or (day.phase == "driving" and day.distance_to_stop() < WAKE):
				_wake(i)
	for entry: Array in _rising.duplicate():
		if not is_instance_valid(entry[0]):
			_rising.erase(entry)
		elif entry[0]._fall <= 0.0:
			_rising.erase(entry)
			_go_back(entry[0], entry[1])


# ---------------------------------------------------------------- çarşaflar

func prompt(i: int, player) -> String:
	match beds[i]["state"]:
		"kirli":
			return "[E] Kirli çarşafları çıkar" if player.dirty < CARRY else "Ellerin çarşaf dolu: depodaki tekneye götür"
		"bos":
			return "[E] Temiz çarşaf ser" if player.clean > 0 else "Çarşafsız yatak: kirlileri depoda yıka, geri getir"
		"dolu":
			return "Uyuyor"
		"ayrildi":
			return "Yatak satıldı, yolcu geliyor"
	return "Yatak hazır"


func use(i: int, player) -> void:
	match beds[i]["state"]:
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
		player.message.emit("Yıkanacak bir şey yok. Kirli çarşaflar üst kattaki yataklardan çıkar.")


## Küçük oyunlar bitti.
func washed(player) -> void:
	var n: int = player.dirty + basket
	if n <= 0:
		return
	player.clean += n
	day.water.use("camasir")
	player.dirty = 0
	basket = 0
	player.message.emit("%d çarşaf yıkandı, sıkıldı. Üst kattaki yataklara ser." % n)


func made(i: int, player) -> void:
	if i < 0 or i >= beds.size() or beds[i]["state"] != "bos" or player.clean <= 0:
		return
	player.clean -= 1
	_mark(i, "hazir")
	player.message.emit("Yatak hazır, yeniden satılır.")


## Ayrılan arkadaşın elindekiler sepete döner.
func drop_all(player) -> void:
	basket += player.dirty + player.clean
	player.dirty = 0
	player.clean = 0


# ---------------------------------------------------------------- internet

func net_state() -> Array:
	return [beds.map(func(b): return b["state"]), basket]


func net_apply(s: Array) -> void:
	basket = s[1]
	for i in beds.size():
		if beds[i]["state"] != s[0][i]:
			_mark(i, s[0][i])
