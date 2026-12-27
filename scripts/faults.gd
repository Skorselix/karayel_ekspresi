extends Node
## Arızalar: jeneratör ve atan şalterler, kazan cıvataları, çarpışma hasarı, fener ampulü.

# --- Zorluk ayarları ---
const TRIP_SLOW := 26.0              # dinamo biraz aşılınca ortalama kaç sn'de bir şalter atar
const TRIP_FAST := 7.0               # yük üretimin bir buçuk katına varınca
const BOLT_GRACE := 3.0              # basınç kırmızıya girince ilk cıvata kaç sn sonra atar
const BOLT_EVERY := 4.0              # sonrakiler
const BOLT_MAX := 4
const JOINT_EVERY := Vector2(65.0, 115.0)   # yolda kaç sn'de bir kavrama cıvatası gevşer
const JOINT_DROP := 110.0            # gevşeyen cıvata sıkılmazsa kaç sn sonra düşer
const BULB_CHANCE := 0.12            # bir ayakta fener ampulünün patlama ihtimali (2. günden itibaren)
const BULB_WHEN := Vector2(60.0, 180.0)
const DARK_TIME := 40.0              # fenersiz hızlı gitmenin cezasına kalan süre
const FINE_DARK := 5
const FINE_RELIEF := 10              # kömür biterse gelen yardımın bedeli
const NAMES := {"fener": "Büyük fener", "makine": "Lokomotif makinesi", "silindir": "Sağ silindir",
		"tampon": "Ön tampon", "fren": "Fren borusu", "jenerator": "Jeneratör",
		"boru1": "1. vagon buhar borusu", "boru2": "2. vagon buhar borusu"}
const WHERE := {"fener": "burunda", "makine": "geçitte, sol yanda", "silindir": "geçitte, sağ yanda",
		"tampon": "burunda", "fren": "kömür vagonunda", "jenerator": "kabinde", "boru1": "vagonun arkasında",
		"boru2": "vagonun arkasında"}

var active := true                   # test için kapatılabilir
var day
var train

var _trip := 0.0
var _joint_in := 60.0
var _over := 0.0
var _bulb_in := -1.0
var _dark := 0.0
var _dark_fined := false
var _stranded := 0.0
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()
	_joint_in = _rng.randf_range(JOINT_EVERY.x, JOINT_EVERY.y)
	train.bumped.connect(_on_bump)


func on_departure() -> void:
	_bulb_in = -1.0
	if day.state.day > 1 and _rng.randf() < BULB_CHANCE:
		_bulb_in = _rng.randf_range(BULB_WHEN.x, BULB_WHEN.y)
	_dark = 0.0
	_dark_fined = false


# ---------------------------------------------------------------- hasar

func break_part(what: String) -> void:
	if train.broken[what]:
		return
	train.broken[what] = true      # yazı çıkmaz: kabindeki lamba yanar, parçanın üstünde ! belirir


## Çarpışma: rastgele birkaç yer hasar alır.
## bomb: hava saldırısı (kendi sesi var, tampona vurmaz).
func crash(amount: int, bomb: bool = false) -> void:
	train.jolt(0.35 + amount * 0.16)
	if amount >= 2:
		day.war.tumble()
		day.freight.shaken()
		day.stories.shaken()
	if bomb:
		amount += 1
	else:
		train._snd_crash.play()
		break_part("tampon")
	var rest: Array = train.broken.keys().filter(func(k): return not train.broken[k])
	for i in mini(amount - 1, rest.size()):
		var pick: String = rest.pop_at(_rng.randi() % rest.size())
		break_part(pick)


func damaged() -> Array:
	return NAMES.keys().filter(func(k): return train.broken[k])


## Küçük oyun bitti: parça onarılır. Yedek parça varsa harcanır.
func fix_part(what: String, player) -> void:
	if not train.broken.get(what, false) or what == "fener":
		return
	if player.pocket["parca"] > 0:
		player.pocket["parca"] -= 1
	train.broken[what] = false
	day.notify("%s tamir edildi." % NAMES[what], 3.0)


# ---------------------------------------------------------------- kazan cıvataları

func pop_bolt() -> void:
	var tight: Array = train.bolts.filter(func(b): return not b["out"])
	if tight.is_empty():
		return
	var bolt: Dictionary = tight[_rng.randi() % tight.size()]
	bolt["out"] = true
	train._snd_clack.play()


## Küçük oyunla takılan kazan cıvatası.
func fix_bolt(index: int, player) -> void:
	if index < 0 or index >= train.bolts.size() or not train.bolts[index]["out"] or player.pocket["civata"] <= 0:
		return
	train.bolts[index]["out"] = false
	player.pocket["civata"] -= 1
	train._snd_clack.play()


# ---------------------------------------------------------------- vagon kavramaları

func joint_count(index: int, state: int) -> int:
	return train.joints[index]["bolts"].filter(func(b): return b["state"] == state).size()


## Bir cıvata gevşer. Bakımsız kavramanın öteki cıvataları daha çabuk gevşer.
func loosen(index: int = -1) -> void:
	if index < 0:
		index = _rng.randi() % train.joints.size()
		if _rng.randf() < 0.5:
			for i in train.joints.size():
				if joint_count(i, 0) < joint_count(index, 0) and joint_count(i, 0) > 0:
					index = i
	var tight: Array = train.joints[index]["bolts"].filter(func(b): return b["state"] == 0)
	if tight.is_empty():
		return
	var bolt: Dictionary = tight[_rng.randi() % tight.size()]
	bolt["state"] = 1
	bolt["time"] = JOINT_DROP


func drop_joint_bolt(index: int, bolt: Dictionary) -> void:
	bolt["state"] = 2
	train._snd_clack.play()
	var left: int = 4 - joint_count(index, 2)
	if left > 0:
		return
	train.split_at(index)
	day.notify("VAGONLAR KOPTU! (%s) Dur, yönü GERİ yap, yavaşça yanaş ve cıvataları tak." % train.joints[index]["name"], 9.0)


## Küçük oyunla sıkılan ya da yenisi takılan kavrama cıvatası.
func fix_joint(index: int, k: int, player) -> void:
	if index < 0 or index >= train.joints.size() or k < 0 or k > 3:
		return
	var bolt: Dictionary = train.joints[index]["bolts"][k]
	if bolt["state"] == 0 or train.gap_open(index) or (bolt["state"] == 2 and player.pocket["civata"] <= 0):
		return
	if bolt["state"] == 2:
		player.pocket["civata"] -= 1
	bolt["state"] = 0
	train._snd_clack.play()
	if train.split == index:
		train.join()
		day.announce("Vagonlar yeniden bağlandı! Kalan cıvataları da tak ki bir daha kopmasın.", 6.0)


func _on_bump(hit: float) -> void:
	train.jolt(hit * 0.18)
	if hit > 4.0:
		crash(1 + int(hit / 4.0))
		day.notify("Vagonlara çok sert vurdun, hasar var! Şimdi kavramaya cıvata tak (%s)." % train.joints[train.split]["name"], 7.0)
	else:
		day.notify("Tamponlar değdi. Kavramaya cıvata tak (%s)." % train.joints[train.split]["name"], 7.0)


func _update_joints(delta: float) -> void:
	if train.split >= 0 or not day.under_way() or absf(train.speed) < 1.0:
		return
	_joint_in -= delta
	if _joint_in <= 0.0:
		_joint_in = _rng.randf_range(JOINT_EVERY.x, JOINT_EVERY.y)
		loosen()
	for i in train.joints.size():
		for bolt: Dictionary in train.joints[i]["bolts"]:
			if bolt["state"] == 1:
				bolt["time"] -= delta
				if bolt["time"] <= 0.0:
					drop_joint_bolt(i, bolt)
					if train.split >= 0:
						return


# ---------------------------------------------------------------- şalterler

func trip(id: String = "") -> void:
	var on: Array = train.fuses.keys().filter(func(k): return train.fuses[k])
	if on.is_empty():
		return
	if id == "":
		id = on[_rng.randi() % on.size()]
	train.set_fuse(id, false)


## Açık sigortalar dinamonun verdiğinden fazlasını isterse biri atar; yük yetene kadar sürer.
func _update_generator(delta: float) -> void:
	var out: float = train.output()
	var need: int = train.demand()
	if out <= 0.0 or need <= out + 0.05:
		_trip = maxf(_trip - delta * 0.1, 0.0)
		return
	var k := clampf((need / out - 1.0) * 2.0, 0.0, 1.0)
	_trip += delta / lerpf(TRIP_SLOW, TRIP_FAST, k) * _rng.randf_range(0.5, 1.5)
	if _trip >= 1.0:
		_trip = 0.0
		trip()


# ---------------------------------------------------------------- her kare

func update(delta: float) -> void:
	if active:
		_update_generator(delta)
		if day.phase == "driving":
			if _bulb_in > 0.0:
				_bulb_in -= delta
				if _bulb_in <= 0.0:
					break_part("fener")
			_update_dark(delta)
			_update_stranded(delta)
			_update_joints(delta)

	# Basınç kırmızıdaysa cıvatalar tek tek atar
	if train.pressure > train.RED_LINE:
		_over += delta
		if _over >= BOLT_GRACE:
			_over = BOLT_GRACE - BOLT_EVERY
			if train.leaks() < BOLT_MAX:
				pop_bolt()
	else:
		_over = minf(maxf(_over - delta, 0.0), BOLT_GRACE)


## Fenersiz hızlı gitmek yasak.
func _update_dark(delta: float) -> void:
	if train.powered("fener") or absf(train.speed) < 11.5:
		_dark = maxf(_dark - delta, 0.0)
		return
	var before := _dark
	_dark += delta
	if before < 5.0 and _dark >= 5.0:
		day.notify("Fenersiz 40'ın üstünde gidiyorsun! Yavaşla ya da feneri yak.", 5.0)
	if _dark > DARK_TIME and not _dark_fined:
		_dark_fined = true
		day.fine(FINE_DARK, "Fenersiz hızlı gidildi")


## Kömür tamamen bitip tren kalırsa yardım gelir, oyun kilitlenmez.
func _update_stranded(delta: float) -> void:
	if train.tender > 0.0 or train.firebox > 4.0 or absf(train.speed) > 0.5 or day.players.any(func(p): return p.holding_coal):
		_stranded = 0.0
		return
	_stranded += delta
	if _stranded > 15.0:
		_stranded = 0.0
		train.tender = 60.0
		day.fine(FINE_RELIEF, "Kömür bitti, yardım drezinası kömür getirdi")
