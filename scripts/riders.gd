extends Node3D
## Düşman süvarisi: rayı söküp treni durdurur, atlarla çevresinde dolaşıp ateş eder, ikisi depoya girer.
## Canlarını yeterince düşürürsen kaçarlar; süre dolarsa çaldıklarıyla giderler. Yerler trene göredir: (x, s).

const U = preload("res://scripts/util.gd")
const Passenger = preload("res://scripts/passenger.gd")
const Goods = preload("res://scripts/goods.gd")

# --- Zorluk ayarları ---
const COUNT := 4                 # 1. gün, tek oyuncu
const COUNT_MAX := 8             # her üç günde ve her arkadaşta bir artar
const HEALTH := 2                # bir askeri düşüren isabet
const FLEE_AT := 0.45            # toplam canları bu paya inince kaçarlar
const TIME := 55.0               # bu kadar sürede püskürtülmezse çalıp giderler (sn)
const LOOT_EVERY := 5.0          # depodaki asker kaç sn'de bir çuvala mal atar
const SHOOT_EVERY := Vector2(2.4, 4.6)
const HIT_STAND := 0.24          # ayakta, dururken vurulma ihtimali (seviyeyle çarpılır)
const HIT_MOVE := 0.13
const HIT_LOW := 0.04            # çömelmişken
const HIT_LEVEL := [0.55, 0.75, 1.0, 1.25]      # Kolay, Normal, Zor, Hardcore
const HURT := Vector2(10.0, 17.0)
const CASH_MAX := 25             # kasadan götürebilecekleri
const REWARD := 12
const RANGE := 45.0              # tabancanın atlılara menzili
const GROUND := -0.33

var day
var train
var state := ""                  # "", "fight", "leave"
var men: Array = []              # {p, hp, role, step, at: Vector2, v, side, shot, t, bag}
var horses: Array = []           # binicisiz atlar {at, yaw, v, node}
var left := 0.0
var _full := 1
var _stolen := {}
var _won := false
var _hoof := 0.0
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()


func active() -> bool:
	return state != ""


func start() -> void:
	clear()
	state = "fight"
	left = TIME
	_won = false
	_stolen = {}
	var n := mini(COUNT + (day.state.day - 1) / 3 + day.players.size() - 1, COUNT_MAX)
	for i in n:
		var side := 1.0 if i % 2 == 0 else -1.0
		var role := "loot" if i in [0, 2] else "ride"
		var p := Passenger.new()
		add_child(p)
		p.setup(_rng, false, {"female": false, "hair": i % 3, "mustache": i % 3 != 1, "beard": i % 2 == 0, "glasses": false, "skin": i % 3,
				"shirt": 0, "pants": 0, "uniform": true, "enemy": true, "rifle": true, "horse": true, "coat": i})
		men.append({"p": p, "hp": HEALTH, "role": role, "step": "ride", "at": Vector2(side * (30.0 + 3.0 * i), -12.0 + 9.0 * i), "v": 0.0, "side": side,
				"goal": Vector2.ZERO, "shot": _rng.randf_range(3.5, 6.0), "t": 0.0, "bag": {}})
		_aim_ride(men[-1])
	_full = n * HEALTH
	day.announce("DÜŞMAN SÜVARİSİ! Rayı sökmüşler, depoya giriyorlar. Ateş et!", 5.0)
	day.events._alarm.play()


func clear() -> void:
	if not _hatch().is_empty():
		_hatch()["busy"] = false
	for m: Dictionary in men:
		if is_instance_valid(m["p"]):
			m["p"].queue_free()
	men.clear()
	for h: Dictionary in horses:
		h["node"].queue_free()
	horses.clear()
	state = ""


func health() -> int:
	return men.reduce(func(sum, m): return sum + int(m["hp"]), 0)


## Ekrandaki kısa durum satırı.
func status() -> String:
	if state == "leave":
		return "SÜVARİLER KAÇIYOR" if _won else "SÜVARİLER MALLARLA GİDİYOR"
	var inside := men.filter(func(m): return m["hp"] > 0 and m["step"] in ["inside", "looting"]).size()
	return "SÜVARİ BASKINI  %d atlı" % alive().size() + ("  •  %d'%s DEPODA" % [inside, "i" if inside == 1 else "si"] if inside > 0 else "")


func alive() -> Array:
	return men.filter(func(m): return m["hp"] > 0)


## Dışarıda, atının üstünde ya da kapının önünde olanlar: aralarında vagon duvarı var.
func outside(person) -> bool:
	return men.any(func(m): return m["p"] == person and not m["step"] in ["inside", "looting"])


func targets() -> Array:
	return alive().map(func(m): return m["p"])


func _hatch() -> Dictionary:
	for door: Dictionary in train.side_doors:
		if door["side"] > 0.0 and float(door["s"]) > float(train.cars[train.STORAGE]["start"]) and float(door["s"]) < float(train.cars[train.STORAGE]["start"]) + float(train.cars[train.STORAGE]["length"]):
			return door
	return {}


## Atlının dolaşacağı sıradaki nokta.
func _aim_ride(m: Dictionary) -> void:
	var s := _rng.randf_range(12.0, train.total_length + 4.0)
	m["goal"] = Vector2(m["side"] * _rng.randf_range(5.5, 11.0), s)


# ---------------------------------------------------------------- vurulma

func on_shot(person) -> bool:
	for m: Dictionary in men:
		if m["p"] != person or m["hp"] <= 0:
			continue
		m["hp"] -= 1
		if m["hp"] > 0:
			day.who().message.emit("İsabet!")
			return true
		if person.mounted:
			_loose(m["at"], person.rotation.y, 7.0)
		if not m["bag"].is_empty():      # çuvalı düşürdü
			_return(m["bag"])
		person.show_loot(false)
		if person.rail_train == null:
			person.position = train.walker_transform(m["at"].x, m["at"].y, GROUND).origin
		person.fall()
		day.who().message.emit("Süvari düştü! Kalan: %d" % alive().size())
		return true
	return false


func _return(bag: Dictionary) -> void:
	for id: String in bag:
		train.add_stock(id, bag[id])
		_stolen.erase(id)
	bag.clear()


func _loose(at: Vector2, yaw: float, v: float) -> Dictionary:
	var n := U.node(self)
	Passenger.horse(n, horses.size())
	U.bake(n)
	horses.append({"at": at, "yaw": yaw, "v": v, "node": n, "stride": 0.0})
	return horses[-1]


# ---------------------------------------------------------------- her kare

func update(delta: float) -> void:
	if state == "":
		return
	if state == "fight":
		left -= delta
		if health() <= _full * FLEE_AT:
			_won = true
			_leave()
		elif left <= 0.0:
			_leave()
	_hatch()["busy"] = false      # içeride kimse yoksa kapı kendi kapanır
	for m: Dictionary in men:
		if m["hp"] > 0:
			_move(m, delta)
			if state == "fight" and not m["step"] in ["inside", "looting", "off"]:
				_shoot(m, delta)
	for h: Dictionary in horses:
		if h["v"] > 0.0:
			var away := Vector2(signf(h["at"].x), 0.25)
			h["at"] += away.normalized() * h["v"] * delta
			h["yaw"] = atan2(-away.x, -away.y)
	show_all(delta)
	if state == "leave" and alive().all(func(m): return absf(m["at"].x) > 48.0):
		_finish()


func _place(m: Dictionary) -> void:
	var p = m["p"]
	if p.rail_train != null:
		return
	p.position = train.walker_transform(m["at"].x, m["at"].y, GROUND).origin


## Hedefe doğru sürer, döner. Vardıysa true.
func _drive(m: Dictionary, goal: Vector2, speed: float, delta: float) -> bool:
	var d: Vector2 = goal - m["at"]
	var p = m["p"]
	if d.length() < 0.5:
		m["v"] = move_toward(m["v"], 0.0, delta * 14.0)
		p.gallop = m["v"]
		return m["v"] < 0.4
	var want := minf(speed, 1.2 + d.length() * 1.1)
	m["v"] = move_toward(m["v"], want, delta * 7.0)
	m["at"] += d.normalized() * minf(m["v"] * delta, d.length())
	var xf: Transform3D = train.walker_transform(m["at"].x, m["at"].y, GROUND)
	p.rotation.y = lerp_angle(p.rotation.y, xf.basis.get_euler().y + atan2(-d.x, -d.y), minf(delta * 5.0, 1.0))
	p.gallop = m["v"]
	return false


func _move(m: Dictionary, delta: float) -> void:
	var p = m["p"]
	var door := _hatch()
	match m["step"]:
		"ride":
			if state == "leave":
				_drive(m, Vector2(m["side"] * 60.0, m["at"].y + 6.0), 10.0, delta)
			elif m["role"] == "loot":
				if _drive(m, Vector2(3.6, float(door["s"]) + (0.9 if men.find(m) == 0 else -1.6)), 8.0, delta):
					m["step"] = "off"      # atından iner, depoya tırmanır
					m["t"] = 0.8
					p.ride(false)
					p.gallop = 0.0
					m["horse"] = _loose(m["at"], p.rotation.y - train.walker_transform(m["at"].x, m["at"].y, 0.0).basis.get_euler().y, 0.0)
			elif _drive(m, m["goal"], 7.0, delta):
				m["t"] -= delta
				if m["t"] <= 0.0:
					m["t"] = _rng.randf_range(0.6, 2.2)
					_aim_ride(m)
			_place(m)
		"off":
			door["open"] = true
			door["busy"] = true
			m["t"] -= delta
			_place(m)
			if m["t"] <= 0.0 and door["amount"] > 0.9:
				m["step"] = "inside"
				var s: float = door["s"]
				var shelf := float(train.cars[train.STORAGE]["start"]) + (3.2 if men.find(m) == 0 else 5.4)
				var path: Array[Vector2] = [Vector2(1.2, s), Vector2(0.0, s), Vector2(0.0, shelf), Vector2(0.35, shelf)]
				p.walk_rail(train, Vector2(2.2, s), path, 1.7, func(): m["step"] = "looting"; m["t"] = LOOT_EVERY * 0.6; p.face_rail(Vector2(1.4, shelf)))
		"inside", "looting":
			door["open"] = true
			door["busy"] = true
			m["at"] = p.rail_pos
			if state == "leave" or (m["step"] == "looting" and left < 9.0):
				_climb_out(m, door)
			elif m["step"] == "looting":
				m["t"] -= delta
				if m["t"] <= 0.0:
					m["t"] = LOOT_EVERY
					_grab(m)
		"out":
			door["open"] = true
			door["busy"] = true
			m["at"] = p.rail_pos


func _grab(m: Dictionary) -> void:
	var full: Array = train.count.keys().filter(func(id): return train.count[id] > 0 and Goods.home(id) == "depo")
	if full.is_empty():
		return
	var id: String = full[_rng.randi() % full.size()]
	var got: int = train.take_stock(id, 3)
	m["bag"][id] = int(m["bag"].get(id, 0)) + got
	_stolen[id] = int(_stolen.get(id, 0)) + got
	m["p"].show_loot(true)


func _climb_out(m: Dictionary, door: Dictionary) -> void:
	m["step"] = "out"
	var p = m["p"]
	if _won and not m["bag"].is_empty():      # kaçarken çuvalı bırakır
		_return(m["bag"])
		p.show_loot(false)
	var s: float = door["s"]
	var path: Array[Vector2] = [Vector2(0.0, p.rail_pos.y), Vector2(0.0, s), Vector2(1.2, s), Vector2(2.5, s)]
	p.walk_rail(train, p.rail_pos, path, 3.4, func():
		p.rail_train = null
		p.stop()
		p.rotation = Vector3(0, p.rotation.y, 0)
		m["at"] = Vector2(3.4, s)
		m["side"] = 1.0
		m["role"] = "ride"
		m["step"] = "ride"
		_aim_ride(m)
		p.ride(true)
		var h: Dictionary = m.get("horse", {})
		if horses.has(h):
			h["node"].queue_free()
			horses.erase(h))


func _shoot(m: Dictionary, delta: float) -> void:
	m["shot"] -= delta
	if m["shot"] > 0.0 or absf(m["at"].x) > 16.0:
		return
	m["shot"] = _rng.randf_range(SHOOT_EVERY.x, SHOOT_EVERY.y)
	m["p"].muzzle()
	day.events._alarm.play()
	var near: Array = day.players.filter(func(p): return not p.down and absf(p.pos.y - m["at"].y) < 15.0)
	if not near.is_empty():
		var prey = near[_rng.randi() % near.size()]
		if _rng.randf() < HIT_LEVEL[day.state.level] * (HIT_LOW if prey.crouch else (HIT_MOVE if prey.moving else HIT_STAND)):
			day.player_hit(_rng.randf_range(HURT.x, HURT.y), prey)
			return
	var luck := _rng.randf()
	if luck < 0.22:
		day.war.break_pane(0, m["side"])
	elif luck < 0.34:
		var list: Array = day.war._sitting(-1)
		if not list.is_empty() and day.events.wounded.size() < 3:
			day.events.hurt_passenger(list[_rng.randi() % list.size()], true)


func _leave() -> void:
	state = "leave"
	if _won:
		day.reward(REWARD, "Düşman süvarisi püskürtüldü")
		return
	var loot: int = clampi(day.cash / 3, 0, CASH_MAX)
	if loot > 0:
		day.pay_cash(loot, "Düşman askeri aldı")
	_stolen["para"] = loot


func _finish() -> void:
	var lost := 0
	for id: String in _stolen:
		if id != "para":
			lost += int(_stolen[id])
	var text := "Süvariler kaçtı!" if _won else "Süvariler %d parça mal ve kasadan %d kr ile kaçtı." % [lost, _stolen.get("para", 0)]
	for m: Dictionary in men:
		if m["hp"] > 0:
			m["p"].queue_free()
	men = men.filter(func(m): return m["hp"] <= 0)
	state = ""
	day.roads.riders_gone()
	day.announce(text + " Ray sökük: in ve onar.", 6.0)


## Binicisiz atlar: herkesin ekranında.
func show_all(delta: float) -> void:
	for h: Dictionary in horses:
		var xf: Transform3D = train.walker_transform(h["at"].x, h["at"].y, GROUND)
		h["node"].transform = xf * Transform3D(Basis(Vector3.UP, h["yaw"]), Vector3.ZERO)
		h["stride"] += delta * (4.0 + h["v"])
		Passenger.run_horse(h["node"], h["stride"], h["v"] > 0.3)


# ---------------------------------------------------------------- internet

func net_state() -> Array:
	return horses.map(func(h): return [h["at"].snappedf(0.1), snappedf(h["yaw"], 0.05), h["v"]])


func net_apply(s: Array) -> void:
	while horses.size() > s.size():
		horses.pop_back()["node"].queue_free()
	while horses.size() < s.size():
		_loose(Vector2.ZERO, 0.0, 0.0)
	for i in s.size():
		horses[i]["at"] = s[i][0]
		horses[i]["yaw"] = s[i][1]
		horses[i]["v"] = s[i][2]
