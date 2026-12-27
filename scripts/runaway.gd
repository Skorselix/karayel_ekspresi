extends Node3D
## Savaş kaçağı: imdat frenini çeker, tren durunca atlayıp kırlara koşar. Silahla yaklaşan "Dur!" der,
## teslim olursa kelepçeler; kaçak peşinden trene gelir, koltuğuna oturur, sıradaki durakta teslim edilir.

const Builder = preload("res://scripts/train_builder.gd")

const TIME := 80.0               # atladıktan sonra bu kadar sürede yakalanmazsa izini kaybettirir (sn)
const CALL := 9.0                # "Dur!" en çok bu mesafeden işe yarar (m)
const CALL_NEAR := 5.0           # bundan yakınsa neredeyse hep durur
const STOPS := Vector2(0.6, 0.9) # durma ihtimali: uzaktan, yakından
const DEAF := 2.5                # dinlemezse yeniden seslenmeye kadar (sn)
const HOLD := 10.0               # teslim olunca kelepçe için süre (sn)
const DASH := 4.3                # atladığı andaki koşusu
const RUN := 2.9                 # yorulunca (sen 4,8 ile koşarsın)
const SCARED := 3.6              # ensesindeyken
const GROUND := -0.3
const SHOT_REWARD := 8

var day
var train
var person = null
var state := ""                  # ic, kapi, atla, kos, teslim, donus, binis
var left := 0.0                  # kaçağın kaybolmasına kalan süre
var _seat := {}
var _door := {}
var _side := 1.0
var _since := 0.0                # atladığından beri
var _deaf := 0.0
var _turn := 0.0
var _hurt := false
var _captor = null
var _again := 0.0
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()


## Kovalamaca sürüyor mu? (yol süresi durur)
func active() -> bool:
	return person != null


## Kaçak dönüyor: tren onu beklesin.
func waiting() -> bool:
	return state in ["teslim", "donus", "binis"]


func start(who) -> bool:
	if person != null or day.riders.active() or day.war.danger() or train.split >= 0 or day.events.standoff != null or day.events.rampage != null or day.events.held != null:
		return false
	var s: float = train.s_of(who.global_position)
	var best := {}
	for door: Dictionary in train.side_doors:
		if best.is_empty() or absf(float(door["s"]) - s) < absf(float(best["s"]) - s):
			best = door
	person = who
	_door = best
	_seat = who.seat
	_seat["person"] = null
	_hurt = false
	_captor = null
	_since = 0.0
	left = TIME
	state = "ic"
	day.orders.cancel_for(who)
	train.emergency_brake()
	train._snd_clack.play()
	who.set_marker("KAÇAK", Color(1.0, 0.35, 0.25))
	var x: float = who.position.x
	var at: float = _door["s"]
	var path: Array[Vector2] = [Vector2(x, s - 0.52), Vector2(0, s - 0.52), Vector2(0, at)]
	who.walk_rail(train, Vector2(x, s), path, 2.6, func(): state = "kapi"; _since = 0.0)
	day.announce("İMDAT FRENİ! Savaş kaçağı %s treni durdurdu, kaçıyor! Tabancanı al, peşinden in." % who.papers["name"], 7.0)
	return true


## İnilebilecek yan: peron, bina ve uçurum yok.
func _free(side: float, s: float) -> bool:
	return [3.2, 5.0, 8.0].all(func(x): return day.player._on_field(Vector2(x * side, s)))


func update(delta: float) -> void:
	if person == null:
		return
	if not is_instance_valid(person):
		_clear()
		return
	if day.phase != "driving":
		if state in ["donus", "binis"]:
			_sit()
		else:
			_escape()
		return
	_since += delta
	_deaf = maxf(_deaf - delta, 0.0)
	match state:
		"ic", "kapi":
			train.emergency_brake()      # kolu bırakmıyor
			if state == "kapi" and absf(train.speed) < 0.05:
				_pick_side()
				_open()
				if _door["amount"] > 0.9 and _since > 0.4:
					_jump()
		"atla":
			_open()
			_height()
		"kos":
			_run(delta)
		"teslim":
			if day.events.held != person:      # kelepçe yetişmedi (cuffed() çağrılmadıysa)
				_break_away("Fazla bekledin, yine kaçıyor!")
		"donus":
			_follow(delta)
		"binis":
			_open()
			_height()


func _pick_side() -> void:
	var mine: Array = train.side_doors.filter(func(d): return absf(float(d["s"]) - float(_door["s"])) < 0.1)
	mine.shuffle()
	for d: Dictionary in mine:
		if _free(d["side"], d["s"]):
			_door = d
			break
	_side = _door["side"]


func _open() -> void:
	_door["open"] = true
	_door["busy"] = true


func _jump() -> void:
	state = "atla"
	var s: float = _door["s"]
	var path: Array[Vector2] = [Vector2(1.2 * _side, s), Vector2(3.0 * _side, s)]
	person.walk_rail(train, person.rail_pos, path, 3.2, func():
		state = "kos"
		_since = 0.0
		_turn = 0.0
		_door["busy"] = false
		_level(GROUND)
		_talk(true, true)
		day.notify("Kaçak %s tarafına atladı!" % ("sağ" if _side > 0.0 else "sol"), 4.0))


## Basamaktan inerken ya da çıkarken ayağının yüksekliği.
func _height() -> void:
	_level(lerpf(Builder.FLOOR, GROUND, smoothstep(1.55, 2.5, absf(person.rail_pos.x))))


func _level(y: float) -> void:
	person.rail_y = y
	person._climb_to = y


## Nişan alınınca seçilsin: yerdeyken uzaktan da seslenilir.
func _talk(ground: bool, far: bool) -> void:
	train.remove_talk(person)
	train.add_talk(person)
	var entry: Dictionary = train.interactables[-1]
	if ground:
		entry["ground"] = true
		entry["radius"] = 0.55
	if far:
		entry["far"] = CALL


## Yerdeki en yakın oyuncu.
func _chaser() -> Variant:
	var best = null
	for p in day.players:
		if p.on_ground and not p.down and (best == null or p.pos.distance_to(person.rail_pos) < best.pos.distance_to(person.rail_pos)):
			best = p
	return best


func _run(delta: float) -> void:
	if absf(train.speed) > 0.6:      # tren kalktı: peşini bıraktık
		_escape()
		return
	left -= delta
	if left <= 0.0:
		_escape()
		return
	_turn -= delta
	var foe = _chaser()
	var gap: float = foe.pos.distance_to(person.rail_pos) if foe != null else INF
	if not person.is_walking() or (gap < 8.0 and _turn <= 0.0):
		_turn = 2.2
		_flee(foe)
	person._speed = DASH if _since < 6.0 else (SCARED if gap < 8.0 else RUN)


## Peşindekinden uzağa, gidilebilecek bir yere koşar.
func _flee(foe) -> void:
	var from: Vector2 = person.rail_pos
	var goal := from
	var best := -INF
	for i in 24:
		var p := Vector2(_side * _rng.randf_range(3.6, 13.5), from.y + _rng.randf_range(-26.0, 26.0))
		if from.distance_to(p) < 5.0 or p.y < -110.0 or p.y > train.total_length + 80.0:
			continue
		if not [0.33, 0.66, 1.0].all(func(k): return day.player._on_field(from.lerp(p, k))):
			continue
		var score: float = _rng.randf_range(0.0, 8.0)
		if foe != null:
			score += p.distance_to(foe.pos) + 1.4 * from.lerp(p, 0.4).distance_to(foe.pos)
		else:
			score += p.distance_to(from)
		if score > best:
			best = score
			goal = p
	if goal != from:
		var path: Array[Vector2] = [goal]
		person.walk_rail(train, from, path, RUN)


## Oyuncu ona E bastı.
func call_out(player) -> void:
	if state != "kos":
		if state in ["ic", "kapi", "atla"]:
			player.message.emit("Durmuyor, atlayacak!")
		return
	if not player.armed:
		player.message.emit("Silahsız kimseyi durduramazsın. Tabancanı çek.")
		return
	if _deaf > 0.0:
		return
	_deaf = DEAF
	var gap: float = player.pos.distance_to(person.rail_pos)
	if _rng.randf() > (STOPS.y if gap < CALL_NEAR else STOPS.x):
		player._say(person, "O cepheye bir daha dönmem!")
		_turn = 0.0
		return
	_give_up("Tamam, ateş etme! Pes ediyorum.", player)


func _give_up(line: String, player) -> void:
	state = "teslim"
	person.stop()
	person.face_rail(player.pos)
	person.hands_up = true
	person.set_marker("TESLİM", Color(1.0, 0.85, 0.3))
	_talk(true, false)
	day.events.held = person
	day.events.held_left = HOLD
	day.events.cuffing = 0.0
	player._say(person, line)
	day.notify("Kaçak teslim oldu! Yanına git, E'yi BASILI TUT: kelepçele.", 5.0)


## Kelepçe gecikti.
func slipped() -> void:
	_break_away("Fazla bekledin, yine kaçıyor!")


func _break_away(text: String) -> void:
	person.hands_up = false
	person.set_marker("KAÇAK", Color(1.0, 0.35, 0.25))
	state = "kos"
	_since = 2.0
	_turn = 0.0
	left = maxf(left, 30.0)
	_talk(true, true)
	day.notify(text, 3.0)


func cuffed(player) -> void:
	state = "donus"
	_captor = player
	_again = 0.0
	day.notify("%s kelepçelendi! Trene dön, önüne katıp getiriyorsun." % person.papers["name"], 6.0)


## Kelepçeli, yakalayanın peşinden yürür; o trene binince kendi kapısından girer.
func _follow(delta: float) -> void:
	_again -= delta
	if _again > 0.0:
		return
	_again = 0.25
	var p = _captor if is_instance_valid(_captor) and day.players.has(_captor) else null
	if p == null or not p.on_ground or p.down or signf(p.pos.x) != _side or absf(p.pos.x) < 1.0:
		_board()
		return
	var gap: Vector2 = p.pos - person.rail_pos
	if gap.length() < 1.9:
		person.stop()
		return
	var goal: Vector2 = p.pos - gap.normalized() * 1.5
	goal.x = _side * maxf(absf(goal.x), 2.6)
	var path: Array[Vector2] = [goal]
	person.walk_rail(train, person.rail_pos, path, 4.7 if gap.length() > 4.0 else 2.9)


func _board() -> void:
	state = "binis"
	_talk(false, false)
	var s: float = _door["s"]
	var pos: Vector3 = _seat["pos"]
	var home: float = train.s_of((_seat["car"] as Node3D).global_transform * pos)
	var path: Array[Vector2] = [Vector2(3.0 * _side, person.rail_pos.y), Vector2(3.0 * _side, s), Vector2(1.2 * _side, s), Vector2(0.0, s), Vector2(0.0, home - 0.52), Vector2(pos.x, home - 0.52)]
	person.walk_rail(train, person.rail_pos, path, 4.2, _sit)


func _sit() -> void:
	_door["busy"] = false
	_seat["person"] = person
	person.leave_rail()
	_talk(false, false)
	day.notify("Kaçak yerine oturdu. Sıradaki durakta jandarma alacak.", 5.0)
	_clear()


func _escape() -> void:
	if day.events.held == person:
		day.events.held = null
	if not _door.is_empty():
		_door["busy"] = false
	var name: String = person.papers["name"]
	day.fine(day.events.FINE_DESERTER, "Savaş kaçağı %s kaçıp gitti" % name)
	day.remove_person(person)
	_clear()


func _clear() -> void:
	person = null
	state = ""
	_door = {}
	_seat = {}
	_captor = null


## Vurulursa: koşarken ilk kurşun bacağına gelir ve durur; sonrakinde düşer.
func on_shot(who) -> bool:
	if who != person or person == null:
		return false
	if state == "kos" and not _hurt:
		_hurt = true
		_give_up("Ah, bacağım! Tamam, durdum!", day.closest(person.rail_pos.y))
		return true
	if day.events.held == person:
		day.events.held = null
	var tied: bool = person.status == "arrested" or state == "teslim"
	person.reparent(self)
	person.rail_train = null
	person.fall()
	person.evaluated = true
	_door["busy"] = false
	train.remove_talk(person)
	day.cross_out(person, "ÖLDÜRÜLDÜ")
	if tied:
		day.fine(day.FINE_SHOOT_UNARMED, "Teslim olmuş kaçağa ateş edildi")
	else:
		day.reward(SHOT_REWARD, "Savaş kaçağı kaçarken vuruldu")
	_clear()
	return true


## Ekranın üstündeki uyarı.
func hint() -> String:
	var foe = _chaser()
	match state:
		"ic", "kapi", "atla":
			return "İMDAT FRENİ!  Savaş kaçağı atlamak üzere"
		"kos":
			var far := roundi((foe if foe != null else day.player).pos.distance_to(person.rail_pos))
			return "KAÇAK %s tarafta, %d m  (%d sn)\nSilahla yaklaş, “Dur!” de" % ["sağ" if _side > 0.0 else "sol", far, ceili(left)]
		"donus":
			return "Kaçak kelepçeli, peşinden geliyor. Trene bin."
		"binis":
			return "Kaçak trene biniyor, bekle."
	return ""


func prompt(player) -> String:
	match state:
		"kos":
			if not player.armed:
				return "Silahsız durmaz  (1: tabanca)"
			return "[E] “Dur, yoksa ateş ederim!”"
		"donus", "binis":
			return "Kelepçeli"
	return ""
