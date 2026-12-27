extends Node3D
## Duraklardaki ikmal: hamallar para karşılığı taşır, istemezsen depodan kendin taşırsın.

const U = preload("res://scripts/util.gd")
const Goods = preload("res://scripts/goods.gd")
const Car = preload("res://scripts/car.gd")
const Builder = preload("res://scripts/train_builder.gd")
const Passenger = preload("res://scripts/passenger.gd")

const SACK := 40.0               # bir çuval kömür (kg)
const CARRY_CRATES := 3          # bir seferde taşınan koli
const COAL_FEE := 2              # bir çuval kömür, hamaliyesiyle (kuruş)
const Y := 1.3                   # peron yüksekliği
const SPOT := Vector3(6.3, 0.0, 15.0)    # deponun durak ortasına göre yeri

var day
var train
var track
var _order := {}                 # hamalların getirdiği mallar
var busy := false                # hamallar çalışıyor

var _roots: Array = []
var _porters: Array = []         # durak -> 3 hamal
var _jobs := 0
var _labels: Array = []          # [yazı, mal]: trende kaç tane kaldığı
var _label_in := 0.0
var car: Node3D                   # Haydarpaşa'daki araba
var car_mark: Label3D
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	track = day.track
	_rng.randomize()
	for i in track.stations.size():
		_build(i)


func _build(index: int) -> void:
	var xf: Transform3D = track.transform_at(track.stations[index]["offset"])
	var root := U.node(self)
	root.transform = xf
	_roots.append(root)
	var wood := U.mat(Color(0.4, 0.25, 0.13), 0.8)
	var plank := U.mat(Color(0.5, 0.33, 0.18), 0.9)
	var roof := U.mat(Color(0.5, 0.17, 0.12))
	var x := SPOT.x
	# Zemin, arka duvar, çatı, direkler
	U.box(root, Vector3(3.0, 1.3, 11.0), Vector3(7.25, 0.65, 16.5), U.mat(Color(0.6, 0.58, 0.54)))
	U.box(root, Vector3(0.12, 2.6, 11.0), Vector3(8.6, Y + 1.3, 16.5), plank)
	for z: float in [11.0, 22.0]:
		U.box(root, Vector3(2.6, 2.6, 0.12), Vector3(7.3, Y + 1.3, z), plank)
	U.box(root, Vector3(3.6, 0.14, 11.8), Vector3(7.0, Y + 2.75, 16.5), roof, Vector3(0, 0, -0.12))
	for z: float in [11.1, 16.7, 21.9]:
		U.box(root, Vector3(0.12, 2.6, 0.12), Vector3(5.95, Y + 1.3, z), wood)
	U.box(root, Vector3(0.1, 0.5, 5.0), Vector3(5.85, Y + 2.35, 16.5), U.mat(Color(0.08, 0.2, 0.45)))
	U.label(root, "İKMAL DEPOSU", Vector3(5.78, Y + 2.35, 16.5), 0.011, Vector3(0, -PI / 2, 0))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(5.4, Y + 2.3, 16.5)
	lamp.light_color = Color(1.0, 0.82, 0.55)
	lamp.light_energy = 3.0
	lamp.omni_range = 9.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 90.0
	root.add_child(lamp)
	# Mal rafları: trendeki depoyla aynı düzen
	for i in Goods.SHELVES.size():
		var id: String = Goods.SHELVES[i][0]
		var z := 11.72 + (i / 3) * 0.98
		var y: float = Y + [1.42, 0.78, 0.14][i % 3]
		U.box(root, Vector3(0.6, 0.04, 0.98), Vector3(x + 0.05, y - 0.02, z), wood)
		var place: Dictionary = Builder.crate(root, id, Vector3(x, y, z), 1.0)
		_labels.append([place["label"], id])
		place["label"].pixel_size = 0.0021
		_spot(root, Vector3(x - 0.27, y + 0.15, z), 0.33, {"kind": "supply", "item": id})
	# Kömür
	U.box(root, Vector3(1.8, 0.7, 0.1), Vector3(7.0, Y + 0.35, 17.6), wood)
	U.box(root, Vector3(1.8, 0.7, 0.1), Vector3(7.0, Y + 0.35, 21.2), wood)
	U.box(root, Vector3(0.1, 0.4, 3.6), Vector3(6.15, Y + 0.2, 19.4), wood)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 90:
		var cx := rng.randf_range(6.3, 8.3)
		U.box(root, Vector3.ONE * rng.randf_range(0.18, 0.34), Vector3(cx, Y + rng.randf_range(0.05, 0.25 + (cx - 6.2) * 0.45), rng.randf_range(17.8, 21.0)),
				U.mat(Color(0.03, 0.03, 0.034), 0.55), Vector3(rng.randf() * 3.0, rng.randf() * 3.0, 0))
	U.label(root, "KÖMÜR", Vector3(6.08, Y + 0.24, 19.4), 0.007, Vector3(0, -PI / 2, 0))
	_spot(root, Vector3(6.2, Y + 0.5, 19.4), 0.9, {"kind": "sack"})
	if index == 0:
		_park(root)
	U.bake(root)

	if day.guest:      # hamallar oda sahibinden gelir
		return
	# Hamallar
	var team: Array = []
	for i in 3:
		var p := Passenger.new()
		add_child(p)
		p.setup(_rng, false, {"female": false, "hair": [0, 1, 3][i], "mustache": i != 1, "beard": i == 2, "glasses": false,
				"skin": 2 - i, "shirt": 6, "pants": 1})
		p.set_meta("home", xf * Vector3(5.45, Y, 7.3 + i * 0.8))
		p.position = p.get_meta("home")
		p.rotation.y = xf.basis.get_euler().y + PI / 2.0
		p.set_marker("HAMAL", Color(1.0, 0.85, 0.5))
		train.interactables.append({"node": p.body, "radius": 0.45, "kind": "porter", "platform": true})
		team.append(p)
	_porters.append(team)


## Haydarpaşa: deponun ötesinde duran arabamız ve yolu.
func _park(root: Node3D) -> void:
	var stone := U.mat(Color(0.3, 0.29, 0.28), 1.0)
	U.box(root, Vector3(3.7, Y, 8.0), Vector3(7.65, Y / 2.0, 27.5), stone)
	U.box(root, Vector3(3.7, 0.2, 9.2), Vector3(7.65, Y / 2.0 - 0.1, 36.0), stone, Vector3(atan2(Y, 9.0), 0, 0))
	car = Car.build(root, Vector3(7.35, Y, 27.0), PI)
	var door := Vector3(-Car.DOOR.x, Car.DOOR.y, 0)
	_spot(root, Vector3(7.35, Y, 27.0) + door, 0.95, {"kind": "car"})
	car_mark = U.label(root, "ARABAN", Vector3(7.35, Y + 2.6, 27.0), 0.012, Vector3.ZERO, Color(1.0, 0.85, 0.35))
	car_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	car_mark.visible = false


## Arabadaki n. oturma yeri (trene göre konum).
func car_seat(n: int, stand: Vector2) -> Dictionary:
	var at: Vector2 = train.rail_of(car.global_transform * (Car.SEATS[n % Car.SEATS.size()] as Vector3))
	return {"pos": at, "stand": stand, "yaw": PI, "lift": Car.LIFT, "pitch": -0.08, "car": n}


func _spot(root: Node3D, pos: Vector3, radius: float, extra: Dictionary) -> void:
	var entry := {"node": U.node(root, pos), "radius": radius, "platform": true}
	entry.merge(extra)
	train.interactables.append(entry)


## Kasaların üstünde trendeki miktar ve fiyat yazar.
func show_counts(delta: float) -> void:
	_label_in -= delta
	if _label_in > 0.0 or day.phase == "driving":
		return
	_label_in = 0.5
	for entry: Array in _labels:
		var id: String = entry[1]
		var n: int = train.count[id]
		entry[0].text = "TRENDE %d/%d" % [n, Goods.cap(id)]
		entry[0].modulate = Color(0.75, 0.06, 0.04) if n * 3 <= Goods.cap(id) else (Color(0.1, 0.4, 0.12) if n >= Goods.cap(id) else Color(0.12, 0.08, 0.05))


## Rafı doldurmanın bedeli.
func price_of(id: String) -> int:
	return (Goods.cap(id) - int(train.count[id])) * Goods.COST[id]


## Uzak duraklar çizilmez.
func cull(train_pos: Vector3) -> void:
	for i in _roots.size():
		if i >= _porters.size():
			_roots[i].visible = _roots[i].position.distance_to(train_pos) < 420.0
			continue
		var near: bool = _roots[i].position.distance_to(train_pos) < 420.0
		_roots[i].visible = near
		for p in _porters[i]:
			if p.visible != near:
				p.visible = near
				p.set_process(near)


# ---------------------------------------------------------------- hamallar

func missing_sacks() -> int:
	return ceili((train.TENDER_CAPACITY - train.tender - 4.0) / SACK)


func fee() -> int:
	var goods := 0
	for id: String in train.count:
		goods += price_of(id)
	return missing_sacks() * COAL_FEE + goods + (1 if goods > 0 else 0)


## Hamallara parayı verir; yükleri taşımaya başlarlar.
func hire(station: int) -> void:
	if busy:
		return
	if day.phase == "done":
		day.notify("Sefer bitti ağam, yarına hazırlarız.")
		return
	var price := fee()
	if price <= 0:
		day.notify("Tren zaten dolu ağam, taşınacak bir şey yok.")
		return
	# Kasadaki para kadar: önce kömür (gerekirse veresiye), sonra en çok azalan mallar
	_order.clear()
	var spent := missing_sacks() * COAL_FEE
	var left: int = day.cash - spent - 1
	var ids: Array = train.count.keys().filter(func(id): return train.count[id] < Goods.cap(id))
	ids.sort_custom(func(a, b): return train.count[a] * Goods.cap(b) < train.count[b] * Goods.cap(a))
	for id: String in ids:
		var n := clampi(maxi(left, 0) / int(Goods.COST[id]), 0, Goods.cap(id) - int(train.count[id]))
		if n > 0:
			_order[id] = n
			left -= n * int(Goods.COST[id])
			spent += n * int(Goods.COST[id])
	if not _order.is_empty():
		spent += 1      # hamaliye
	if spent <= 0:
		day.notify("Kasada para yok ağam. Önce yolculara satış yap.", 4.0)
		return
	day.pay_cash(spent, "Hamallara ikmal")
	busy = true
	day.notify("Hamallar işe koyuldu: kasadan %d kr.%s" % [spent, "" if spent >= price else " Para yettiği kadar."], 4.0)
	var pile := _world(station, Vector3(5.4, Y, 19.0))
	var racks := _world(station, Vector3(5.4, Y, 13.8))
	var tender: Vector3 = train.walker_transform(2.35, float(train.cars[1]["start"]) + 2.8, Builder.FLOOR - 0.25).origin
	var hatch: Vector3 = train.walker_transform(2.2, float(train.cars[train.STORAGE]["start"]) + float(train.cars[train.STORAGE]["length"]) / 2.0 + 3.4, Builder.FLOOR - 0.25).origin
	var coal := missing_sacks() > 0
	var goods: bool = not _order.is_empty()
	_jobs = 0
	for i in 3:
		var bring_coal: bool = coal and (i < 2 or not goods)
		_jobs += 1
		_porters[station][i].walk([pile if bring_coal else racks], 3.2,
				_loaded.bind(station, i, bring_coal, tender if bring_coal else hatch))


func _world(station: int, local: Vector3) -> Vector3:
	return _roots[station].transform * local


func _loaded(station: int, i: int, coal: bool, to: Vector3) -> void:
	var p = _porters[station][i]
	p.carry("komur" if coal else "koli")
	p.walk([to + _roots[station].basis * Vector3(0, 0, i * 0.7)], 3.4, _delivered.bind(station, i, coal), 0.4 + i * 0.3)


func _delivered(station: int, i: int, coal: bool) -> void:
	var p = _porters[station][i]
	p.carry("")
	if coal:
		var both: bool = _jobs > 1 and train.tender < train.TENDER_CAPACITY - 1.0
		train.tender = lerpf(train.tender, train.TENDER_CAPACITY, 0.5 if both and i == 0 else 1.0)
		train._snd_shovel.play()
	else:
		for id: String in _order:
			train.add_stock(id, _order[id])
		_order.clear()
	_jobs -= 1
	if _jobs <= 0:
		busy = false
		train.tender = train.TENDER_CAPACITY
		day.notify("İkmal tamam: kömür ve depo dolu." if train.missing_stock() == 0 else "İkmal tamam.", 4.0)
	p.walk([p.get_meta("home")], 1.8, func(): p.rotation.y = _roots[station].basis.get_euler().y + PI / 2.0)


# ---------------------------------------------------------------- elle taşıma

func take_sack(player) -> void:
	if not player.haul.is_empty():
		day.notify("Ellerin dolu. Önce bunu bırak (Q: geri koy).")
		return
	day.pay_cash(1, "Kömür çuvalı")
	player.set_haul(["komur"])
	day.notify("Kömür çuvalı sırtında (kasadan 1 kr). Kömür vagonundaki yığına boşalt.", 4.0)


func take_crate(id: String, player) -> void:
	# Yanda taşınan malzeme (şarjör, ilk yardım, cıvata...) önce üstünü doldurur
	var unit: int = Goods.COST[id]
	if Goods.POCKET.has(id) and player.haul.is_empty() and player.can_carry(id) and player.pocket[id] < Goods.POCKET[id]:
		var want: int = mini(Goods.POCKET[id] - player.pocket[id], maxi(day.cash, 0) / unit)
		if want <= 0:
			day.notify("Trenin kasasında para kalmadı! Yolculara satış yap.", 4.0)
			return
		player.pocket[id] += want
		day.pay_cash(want * unit, Goods.ITEMS[id]["name"])
		day.notify("Yanına aldın: %d %s (kasadan %d kr). Bir daha basarsan trene koli taşırsın." % [want, Goods.ITEMS[id]["low"], want * unit], 4.0)
		return
	if player.haul.has("komur") or player.haul.size() >= CARRY_CRATES:
		day.notify("Ellerin dolu. Önce bunu bırak (Q: geri koy).")
		return
	if player.haul.has(id):
		day.notify("O koliyi zaten aldın.")
		return
	var on_way := 0      # arkadaşının taşıdığı koli de sayılır
	for p in day.players:
		on_way += int(p.haul_n.get(id, 0))
	var n: int = Goods.cap(id) - int(train.count[id]) - on_way
	if n <= 0:
		day.notify("Trende zaten dolu: %d/%d %s." % [train.count[id], Goods.cap(id), Goods.ITEMS[id]["low"]])
		return
	n = mini(n, maxi(day.cash, 0) / unit)
	if n <= 0:
		day.notify("Trenin kasasında para kalmadı! Yolculara satış yap.", 4.0)
		return
	day.pay_cash(n * unit, "%d %s" % [n, Goods.ITEMS[id]["low"]])
	player.haul_n[id] = n
	player.set_haul(player.haul + [id])
	day.notify("%d %s alındı, kasadan %d kr. %s" % [n, Goods.ITEMS[id]["low"], n * unit,
			"Personel vagonundaki buzdolabına koy." if id in Goods.COLD else "Trendeki depoda rafına koy (E)."], 4.0)
