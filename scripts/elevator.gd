extends Node
## Otelin insan asansörü: tek kişilik. Misafirler odalarına bununla çıkar, oyuncu da biner.
## OTEL sigortası ister. Arada bir katlar arasında kalır: içerideki yardım düğmesine basar, sen de tamir edersin.

const Sfx = preload("res://scripts/sfx.gd")
const Builder = preload("res://scripts/train_builder.gd")
const Floors = preload("res://scripts/floors.gd")

# --- Ayarlar ---
const RIDE := 5.5                # iki kat arası (sn)
const GATE := 1.0                # kapının açılması, kapanması (sn)
const STUCK_GUEST := 0.13        # misafir binince kalma ihtimali
const STUCK_PLAYER := 0.05       # oyuncu binince
const STUCK_MAX := 2             # günde en çok
const PATIENCE := 14.0           # çalışmayan asansörü bu kadar bekler, sonra şikâyet edip merdivene yürür
const FINE_WALK := 2             # merdivenden çıkmak zorunda kalan misafir
const TRAPPED := [60.0, 150.0]   # içeride bu kadar kalınca şikâyet
const FINE_TRAPPED := 3
const RESCUE := 45.0             # bu süreden önce kurtarana bahşiş
const RESCUE_TIP := 3
const CALL := 11.0               # kalan kişi kaç sn'de bir düğmeye basar
const WAIT_AT := [Vector2(0.0, -5.85), Vector2(0.45, -5.55), Vector2(0.45, -6.15)]      # sırada bekleyenler (x, z)
const PLEAS := ["İmdat! Asansörde kaldım!", "Alo! Sesimi duyan var mı?", "Çıkarın beni buradan, burası çok dar!", "Kimse yok mu? İki katın arasında kaldım!", "Nefesim daraldı, çabuk olun ne olur!"]

var day
var train
var at := 0.0                    # kabinin yeri: 0 alt kat, 1 üst kat
var goal := 0
var gate := 1.0                  # kabinin durduğu kattaki kapı: 0 kapalı, 1 açık
var state := "bos"               # bos, biniyor, kapaniyor, gidiyor, kaldi, aciliyor, iniyor
var rider = null                 # içerideki: Player ya da yolcu
var inside := 0                  # internet: içerideki oyuncunun numarası, -1: yolcu, 0: boş
var called := false              # kalan oyuncu yardım düğmesine bastı
var queue: Array = []            # {person, done, wait, here}
var calls := 0                   # kaç kez imdat denildi (arkadaşlarda da çalsın)
var rings := 0                   # resepsiyon ziline kaç kez basıldı
var _t := 0.0
var _stall := -1.0               # bu yolculukta kalacağı yer
var _stuck_for := 0.0
var _next_call := 0.0
var _stuck_today := 0
var _heard := [0, 0]
var _dip := 0.0                  # zilin düğmesi
var _gates := [0.0, 0.0]
var _was_gate := 1.0
var _alarm: AudioStreamPlayer
var _motor: AudioStreamPlayer
var _rattle: AudioStreamPlayer
var _bell: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()
	_alarm = Sfx.player(self, Sfx.file("asansor_imdat"))
	_motor = Sfx.player(self, Sfx.file("asansor_motor", true))
	_rattle = Sfx.player(self, Sfx.file("asansor_kapi"))
	_bell = Sfx.player(self, Sfx.file("otel_zili"))


func ready_to_work() -> bool:
	return train.has("yatak") and train.powered("v5")


func works() -> bool:
	return ready_to_work() and state != "kaldi"


## Uyarı lambası: kaldıysa yanıp söner, elektriği yoksa sürekli yanar.
func trouble() -> String:
	if train.lift_cab == null or not train.has("yatak"):
		return ""
	return "kaldi" if state == "kaldi" else ("" if train.powered("v5") else "elektrik")


func height() -> float:
	return Builder.FLOOR + Floors.RISE * at


func floor_now() -> int:
	return 1 if at > 0.5 else 0


func center_s() -> float:
	var c: Dictionary = train.car_tagged("otel")
	return float(c["start"]) + float(c["length"]) / 2.0 + Floors.LIFT.y


# ---------------------------------------------------------------- oyuncu

## Bu oyuncu asansörün içinde mi?
func rides(player) -> bool:
	if inside <= 0:
		return false
	if day.guest:      # katılanın ekranında oyuncunun numarası internetten gelir
		return player == day.player and inside == day.multiplayer.get_unique_id()
	return inside == player.id


## İçerideki oyuncu yürüyemez, yalnız çevresine bakar. true: bu karede yürüme yok.
func carry(player, delta: float) -> bool:
	if not rides(player):
		return false
	var s := center_s()
	var out := state == "iniyor"
	player.up = goal == 1 if out else player.up
	player.stair = {}
	player.pos = player.pos.move_toward(Vector2(-0.12 if out else Floors.LIFT.x + 0.04, s), delta * 1.9)
	return true


func prompt(level: int, player) -> String:
	if state == "kaldi":
		return "ASANSÖR KALDI: içeride %s\n[E] Yeniden çalıştır" % ("arkadaşın var" if inside > 0 else "misafir var")
	if not train.powered("v5"):
		return "Asansör çalışmıyor: OTEL sigortası kapalı"
	if state != "bos" or rider != null:
		return "Asansör dolu: tek kişilik" if inside != 0 else "Asansör yolda..."
	if floor_now() != level:
		return "[E] Asansörü çağır"
	return "[E] Asansöre bin: %s" % ("odalara çık" if level == 0 else "resepsiyona in")


func use(level: int, player) -> void:
	if state == "kaldi":
		player.start_fix("asansor")
		return
	if not train.powered("v5"):
		player.message.emit("Otelin elektriği yok, asansör çalışmaz.")
		return
	if state != "bos" or rider != null:
		return
	if floor_now() != level:
		_go(level)
		return
	_enter(player, 1 - level, STUCK_PLAYER)


## İçerideyken ekranda yazan.
func prompt_inside(_player) -> String:
	if state == "kaldi":
		return "Asansör iki katın arasında kaldı!\n" + ("[E] YARDIM düğmesine bas" if not called else "[E] Arıza kapağını aç, içeriden çalıştır")
	if state != "iniyor" and not train.powered("v5"):
		return "Elektrik kesildi, asansör durdu.\n[E] Kapıyı zorla, çık"
	return ""


func use_inside(player) -> void:
	if state == "kaldi":
		if not called:
			called = true
			_cry()
		else:
			player.start_fix("asansor")
	elif state != "iniyor" and not train.powered("v5"):
		_let_out()


## Ayrılan arkadaş.
func left(player) -> void:
	if rider == player:
		_empty()


# ---------------------------------------------------------------- misafir

## Yolcu asansörle üst kata çıkmak istiyor. done: üst kattaki koridora varınca; takes_stairs: vazgeçip merdivene yönelince.
func request(person, done: Callable, takes_stairs: Callable) -> void:
	var spot: Vector2 = WAIT_AT[mini(queue.size(), WAIT_AT.size() - 1)]
	var e := {"person": person, "done": done, "stairs": takes_stairs, "wait": 0.0, "all": 0.0, "here": false}
	queue.append(e)
	person.walk([Vector3(Floors.LANE, Builder.FLOOR, clampf(person.position.z, -5.3, -2.0)), Vector3(Floors.LANE, Builder.FLOOR, -5.5), Vector3(spot.x, Builder.FLOOR, spot.y)], 1.8, func():
		e["here"] = true
		person.rotation.y = PI / 2.0)


## Misafir trenden iniyor ya da götürülüyor: sıradaysa çıkar, içerideyse kapı açılır.
func release(person) -> void:
	queue = queue.filter(func(e): return e["person"] != person)
	if rider is Dictionary and rider["person"] == person:
		if state == "kaldi":
			day.fine(FINE_TRAPPED, "%s inene kadar asansörde kaldı" % person.papers["name"])
		var top := at > 0.5
		_empty()
		at = 1.0 if top else 0.0
		person.position = Vector3(-0.12, height(), Floors.LIFT.y)


func _guest_ok(p) -> bool:
	return is_instance_valid(p) and not p.status in ["down", "wounded", "arrested"] and not p.seat.is_empty()


# ---------------------------------------------------------------- hareket

func _enter(who, to: int, chance: float) -> void:
	rider = who
	inside = -1 if who is Dictionary else who.id
	goal = to
	state = "biniyor"
	called = false
	_t = 0.7
	_stall = -1.0
	if _stuck_today < STUCK_MAX and _rng.randf() < chance:
		_stall = _rng.randf_range(0.35, 0.62)
		_stuck_today += 1


## Boş kabini çağırır.
func _go(to: int) -> void:
	goal = to
	_stall = -1.0
	state = "kapaniyor"


func _empty() -> void:
	rider = null
	inside = 0
	called = false
	_stall = -1.0
	state = "aciliyor"
	if at > 0.02 and at < 0.98:      # ara yerdeyse en yakın kata gider
		goal = floor_now()
		state = "gidiyor"


## Elektrik yokken kapı zorlanır: en yakın kata çıkılır.
func _let_out() -> void:
	goal = floor_now()
	state = "iniyor"
	_t = 0.8


func fixed(player) -> void:
	if state != "kaldi":
		return
	state = "gidiyor"
	_stall = -1.0
	train._snd_clack.play()
	if rider is Dictionary:
		var name: String = rider["person"].papers["name"]
		var quick := _stuck_for < RESCUE
		if quick:
			day.orders.money += RESCUE_TIP
		player.message.emit("Asansör çalıştı. %s: “%s”%s" % [name, "Allah razı olsun, canımı kurtardınız!" if quick else "Sonunda! Bir daha binersem...", "   bahşiş: sana +%d kr" % RESCUE_TIP if quick else ""])
	else:
		day.announce("Asansör yeniden çalışıyor.", 3.0)


## Kabin, kapı: oda sahibinde de arkadaşta da aynı işler.
func _advance(delta: float) -> void:
	var power: bool = train.powered("v5")
	match state:
		"kapaniyor":
			if power:
				gate = move_toward(gate, 0.0, delta / GATE)
		"gidiyor":
			if power:
				gate = 0.0
				at = move_toward(at, float(goal), delta / RIDE)
		"aciliyor", "iniyor", "bos":
			if train.has("yatak"):
				gate = move_toward(gate, 1.0, delta / GATE)


func update(delta: float) -> void:
	if train.lift_cab == null or not train.has("yatak"):
		return
	queue = queue.filter(func(e): return _guest_ok(e["person"]))
	if rider is Dictionary and not _guest_ok(rider["person"]):
		_empty()
	elif rider != null and not rider is Dictionary and not is_instance_valid(rider):
		_empty()
	_advance(delta)
	match state:
		"bos":
			if not queue.is_empty() and queue[0]["here"] and train.powered("v5"):
				if floor_now() == 1:
					_go(0)
				elif gate > 0.95:
					var e: Dictionary = queue.pop_front()
					_enter(e, 1, STUCK_GUEST)
					e["person"].set_marker("")
					e["person"].walk([Vector3(Floors.LIFT.x + 0.05, Builder.FLOOR, Floors.LIFT.y)], 1.5, func(): e["in"] = true)
					for i in queue.size():      # sıra ilerler
						if queue[i]["here"]:
							queue[i]["person"].walk([Vector3(WAIT_AT[mini(i, 2)].x, Builder.FLOOR, WAIT_AT[mini(i, 2)].y)], 1.2)
		"biniyor":
			_t -= delta
			if _t <= 0.0 and (not rider is Dictionary or rider.get("in", false)):
				state = "kapaniyor"
				if rider is Dictionary:
					rider["person"].rotation.y = -PI / 2.0
		"kapaniyor":
			if gate <= 0.0:
				state = "gidiyor"
		"gidiyor":
			if _stall >= 0.0 and absf(at - (1.0 - float(goal))) >= _stall:
				_get_stuck()
			elif at == float(goal):
				state = "aciliyor"
		"kaldi":
			_stuck(delta)
		"aciliyor":
			if gate >= 1.0:
				state = "iniyor" if rider != null else "bos"
				_t = 0.8
				if rider is Dictionary:
					var e: Dictionary = rider
					e["person"].walk([Vector3(-0.12, height(), Floors.LIFT.y)], 1.6, e["done"])
		"iniyor":
			_t -= delta
			if _t <= 0.0:
				if rider != null and not rider is Dictionary:
					rider.up = goal == 1
					rider.pos = Vector2(-0.12, center_s())
					rider.forced += 1
				rider = null
				inside = 0
				state = "bos"
				if at > 0.02 and at < 0.98:      # elektrik gelince yerine gider
					state = "gidiyor"
	if rider is Dictionary and state in ["kapaniyor", "gidiyor", "kaldi", "aciliyor"]:
		rider["person"].position.y = height()
	_impatient(delta)


func _get_stuck() -> void:
	state = "kaldi"
	_stuck_for = 0.0
	called = false
	_next_call = 1.5
	train._snd_clack.play()
	if rider is Dictionary:
		rider["person"].set_marker("İMDAT!", Color(1.0, 0.35, 0.25))
	else:
		day.tell(rider, "Asansör sarsıldı ve iki katın arasında durdu!", 4.0)


func _stuck(delta: float) -> void:
	var before := _stuck_for
	_stuck_for += delta
	if rider is Dictionary:
		_next_call -= delta
		if _next_call <= 0.0:
			_next_call = CALL + _rng.randf_range(-2.0, 3.0)
			_cry()
		for limit: float in TRAPPED:
			if before < limit and _stuck_for >= limit:
				day.fine(FINE_TRAPPED, "%s: “Asansörde mahsur kaldım, kimse gelmiyor!”" % rider["person"].papers["name"])
	elif called:
		_next_call -= delta
		if _next_call <= 0.0:
			_next_call = CALL * 1.5
			_cry()


## Yardım düğmesi: içerideki zil çalar, sesi resepsiyondaki ve lokomotifteki hoparlörden gelir.
func _cry() -> void:
	calls += 1
	if rider is Dictionary:
		day.announce("OTEL ASANSÖRÜ: “%s”" % PLEAS[(calls - 1) % PLEAS.size()], 4.0)
	elif rider != null:
		for p in day.players:
			day.tell(p, "Yardım zili çalıyor." if p == rider else "OTEL ASANSÖRÜ: arkadaşın içeride kaldı!", 4.0)


## Sıradakiler: asansör çalışmıyorsa söylenir, sonra merdivenden çıkar.
func _impatient(delta: float) -> void:
	for e: Dictionary in queue.duplicate():
		if not e["here"]:
			continue
		e["all"] += delta
		if not works():
			e["wait"] += delta
			e["person"].set_marker("ASANSÖR?", Color(1.0, 0.7, 0.3))
		if e["wait"] < PATIENCE and e["all"] < 75.0:
			continue
		queue.erase(e)
		e["person"].set_marker("")
		if e["wait"] >= PATIENCE:
			day.fine(FINE_WALK, "%s: “Asansör çalışmıyor, bu yaşta merdiven mi çıkacağım?”" % e["person"].papers["name"])
		e["stairs"].call()


# ---------------------------------------------------------------- resepsiyon zili

func ring_desk() -> void:
	rings += 1


# ---------------------------------------------------------------- herkesin ekranında

func show_all(delta: float, guest := false) -> void:
	var cab: Node3D = train.lift_cab
	if cab == null:
		return
	if guest:
		_advance(delta)
	cab.position.y = height()
	var here := floor_now()
	var level: bool = absf(at - float(here)) < 0.02
	for i in train.lifts.size():
		var landing: Dictionary = train.lifts[i]
		_gates[i] = gate if level and here == i else 0.0
		landing["gate"].scale.z = lerpf(1.0, 0.15, smoothstep(0.0, 1.0, _gates[i]))
		if landing["needle"] != null:
			landing["needle"].rotation.x = lerpf(-0.95, 0.95, at)
		landing["label"].text = "ARIZALI" if trouble() == "kaldi" else ("ELEKTRİK YOK" if trouble() != "" else ("DOLU" if inside != 0 else ("YOLDA" if state in ["kapaniyor", "gidiyor"] else "")))
	if not train.has("yatak"):
		train.lifts[0]["gate"].scale.z = 1.0
		train.lifts[0]["label"].text = "KAPALI"
	# Uyarı lambaları
	var t := Time.get_ticks_msec() / 1000.0
	var what := trouble()
	var glow := 0.0 if what == "" else (2.4 if what == "elektrik" or fmod(t, 0.7) < 0.38 else 0.0)
	for lamp: StandardMaterial3D in train.lift_lamps:
		lamp.emission_energy_multiplier = glow
		lamp.albedo_color = Color(1.0, 0.1, 0.05) if glow > 0.0 else Color(0.25, 0.04, 0.03)
	# Sesler: uzaklaştıkça kısılır, lokomotifte hoparlörden gelir
	var away := absf(train.listener_s - center_s())
	var moving: bool = state == "gidiyor" and train.powered("v5")
	if moving and away < 14.0:
		_motor.volume_db = -15.0 - away * 1.3
		if not _motor.playing:
			_motor.play()
	elif _motor.playing:
		_motor.stop()
	if (gate < _was_gate and _was_gate >= 1.0) or (gate > _was_gate and _was_gate <= 0.0):
		_rattle.volume_db = -9.0 - away * 1.3
		if away < 14.0:
			_rattle.play()
	_was_gate = gate
	if calls != _heard[0]:
		_heard[0] = calls
		_alarm.volume_db = -5.0 - minf(away, 26.0) * 0.75 if train.listener_s > 9.6 else -13.0
		_alarm.play()
	if rings != _heard[1]:
		_heard[1] = rings
		_dip = 0.16
		_bell.volume_db = -5.0 - away * 0.9
		if away < 30.0:
			_bell.play()
	_dip = maxf(_dip - delta, 0.0)
	if train.desk_bell != null:
		train.desk_bell.position.y = float(train.desk_bell.get_meta("y")) - 0.007 * sin(PI * _dip / 0.16)


func net_state() -> Array:
	return [snappedf(at, 0.05), goal, state, inside, called, calls, rings]


func net_apply(s: Array) -> void:
	if absf(at - float(s[0])) > 0.09 or s[2] != "gidiyor":
		at = s[0]
	goal = s[1]
	state = s[2]
	inside = s[3]
	called = s[4]
	calls = s[5]
	rings = s[6]
