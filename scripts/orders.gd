extends Node
## Yolcu siparişleri: kim ne istiyor, ne kadar bekleyecek, ne kadar ödeyecek.

const U = preload("res://scripts/util.gd")
const Goods = preload("res://scripts/goods.gd")
const Sfx = preload("res://scripts/sfx.gd")

const MAX_ORDERS := 6          # aynı anda en fazla sipariş (VIP ve bar birer tane artırır)
const PATIENCE := 160.0        # yolcunun bekleme süresi (sn), 1. gün
const PATIENCE_STEP := 3.5     # her gün bu kadar kısalır
const FIRST_ORDER := 5.0
const INTERVAL := Vector2(10.0, 18.0)   # bütün zorluklarda aynı
const RETRY := 3.0             # isteyecek kimse yoksa bu kadar sonra yeniden bakılır
const TAKE_TIME := 9.0            # yemek dışındakiler tepside bu kadar durur, sonra yolcu alır
const EAT_TIME := Vector2(14.0, 24.0)   # tepsideki yemeğin bitmesi (sn)

const TIPS := [[20.0, 4], [40.0, 3], [60.0, 2], [90.0, 1]]   # VIP bahşişi: bu kadar sn içinde kaç kr

signal message(text: String)
signal expired(item: String)

var train
var beds                       # beds.gd: yataklı kat
var day
var list: Array = []           # {person, item, time, label}
var meals: Array = []          # tepsisinden yiyenler [yolcu, koltuk sırası, kalan sn]
var money := 0                 # bahşişler: makinistin kendi kazancı
var sold := 0                  # satışlar: trenin kasası
var delivered := 0
var patience := PATIENCE

var _timer := FIRST_ORDER
var _ding: AudioStreamPlayer


func setup(the_train) -> void:
	train = the_train
	_ding = Sfx.player(self, Sfx.bell(), -16.0)
	_ding.pitch_scale = 1.6


## driving: tren yolda mı (durakta sabır işlemez), moving: ilerliyor mu (dururken yeni sipariş gelmez).
func update(delta: float, driving: bool = true, moving: bool = true) -> void:
	_update_meals(delta)
	if not driving:
		return
	for order: Dictionary in list.duplicate():
		if order.get("dark", false):      # önünde duruyor, ışık bekliyor: süre işlemez
			if lit(order["person"]):
				_light_came(order)
			continue
		order["time"] -= delta
		order["person"].show_time(order["time"])
		order["age"] += delta
		if order["time"] <= 0.0:
			_remove(order)
			expired.emit(order["item"])
	if not moving:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = randf_range(INTERVAL.x, INTERVAL.y) * (1.0 - 0.15 * (train.passenger_cars().size() - train.WAGON_COUNT))
		if list.size() < MAX_ORDERS + train.passenger_cars().size() - train.WAGON_COUNT and create_order().is_empty():
			_timer = RETRY


func create_order(item: String = "") -> Dictionary:
	var candidates: Array = []
	for seat in train.seats:
		var person = seat["person"]
		if person != null and person.status in ["new", "ok"] and person.is_seated() and not person.papers.has("story") and person.order.is_empty() and not person.duck_goal and not person.eating and not person.armed_now and not person.urge:
			candidates.append(person)
			if person.rich:      # zenginler daha sık ister
				candidates.append(person)
	# Önünde çöp duran yemek isteyemez: önce tepsisi temiz olanlara bak
	var clean := candidates.filter(func(p): return train.trays.get(train.seats.find(p.seat), ["", ""])[0] != "trash")
	if not clean.is_empty():
		candidates = clean
	candidates = candidates.filter(func(p): return train.trays.get(train.seats.find(p.seat), ["", ""])[0] != "food")      # önüne koyduğumuzu daha almadı
	if candidates.is_empty():
		return {}
	var chosen = candidates.pick_random()
	if item == "":
		if beds != null and beds.wants(chosen):
			item = "yatak"
	if item == "":
		var menu: Array = (Goods.SOLD_RICH if chosen.rich else Goods.SOLD).filter(func(id): return train.unlocked(id))
		item = menu.pick_random()
	var place: int = train.seats.find(chosen.seat)
	var messy: bool = train.trays.get(place, ["", ""])[0] == "trash"
	if messy and not item in Goods.BY_HAND:
		return {}      # önündeki çöp toplanmadan yemek istemez
	if not messy and item != "yatak":      # sipariş veren önündeki tepsiyi açar
		train.set_tray(place, "open")
	var order := {"person": chosen, "item": item, "time": patience * (1.3 if train.has("koltuk") else 1.0), "age": 0.0}
	chosen.show_want(item, order["time"])
	chosen.order = order
	list.append(order)
	_ding.play()
	message.emit("Yeni sipariş: %s" % describe(order))
	return order


## Yolcu trenden iniyorsa ya da vurulduysa siparişi iptal olur.
func cancel_for(person) -> void:
	if not person.order.is_empty():
		_remove(person.order)


## Yalnız VIP yolcu bahşiş bırakır; ne kadar çabuk olursan o kadar çok.
static func tip_for(order: Dictionary) -> int:
	if order["person"].rich:
		for step: Array in TIPS:
			if float(order["age"]) <= float(step[0]):
				return step[1]
	return 0


## Yolcunun vagonunda ışık var mı? Karanlıkta yemez, para vermez.
func lit(person) -> bool:
	return train.powered("v%d" % person.seat["car_no"])


## Karanlık vagonda verilen sipariş tepside bekler.
func leave_dark(order: Dictionary) -> void:
	order["dark"] = true
	var place: int = train.seats.find(order["person"].seat)
	if place >= 0 and train.trays.get(place, ["", ""])[0] != "trash":
		train.set_tray(place, "food", order["item"])
	order["person"].show_time(-1.0)


## Işık geldi: yer ve öder.
func _light_came(order: Dictionary) -> void:
	var item: String = order["item"]
	var pay: Array = deliver(order)
	day.pay_cash(-pay[0], Goods.ITEMS[item]["name"] + " satışı")
	message.emit("Işık geldi: %s parası kasada, +%d kr%s" % [Goods.ITEMS[item]["low"], pay[0], "   bahşiş +%d kr" % pay[1] if pay[1] > 0 else ""])


## Siparişi teslim eder: [kasaya giren, bahşiş].
func deliver(order: Dictionary) -> Array:
	var price := Goods.price(order["item"], order["person"].rich)
	var tip := tip_for(order)
	sold += price
	money += tip
	delivered += 1
	var person = order["person"]
	var place: int = train.seats.find(person.seat)
	_remove(order)
	if place >= 0 and order["item"] != "yatak" and train.trays.get(place, ["", ""])[0] != "trash":
		train.set_tray(place, "food", order["item"])
		if order["item"] in Goods.BY_HAND:      # gazeteyi, battaniyeyi birazdan alır
			meals.append([person, place, TAKE_TIME])
			return [price, tip]
		person.eating = true
		meals.append([person, place, randf_range(EAT_TIME.x, EAT_TIME.y)])
	return [price, tip]


## Yemeği biten (ya da kalkıp giden) çöpünü tepside bırakır.
func _update_meals(delta: float) -> void:
	for meal: Array in meals.duplicate():
		meal[2] -= delta
		var here: bool = is_instance_valid(meal[0]) and train.seats[meal[1]]["person"] == meal[0] and meal[0].status in ["new", "ok", "rejected"]
		if meal[2] > 0.0 and here:
			continue
		if is_instance_valid(meal[0]):
			meal[0].eating = false
		train.set_tray(meal[1], "" if train.trays.get(meal[1], ["", ""])[1] in Goods.BY_HAND else "trash")
		meals.erase(meal)


func _remove(order: Dictionary) -> void:
	list.erase(order)
	order["person"].order = {}
	order["person"].show_want("")
	var place: int = train.seats.find(order["person"].seat)
	if place >= 0 and (train.trays.get(place, ["", ""])[0] == "open" or order.get("dark", false)):
		train.set_tray(place, "")


func describe(order: Dictionary) -> String:
	var seat: Dictionary = order["person"].seat
	return "%s (%s, %d. sıra)" % [Goods.ITEMS[order["item"]]["name"], train.car_title(seat["car_no"]), seat["row"]]


func summary() -> String:
	if list.is_empty():
		return ""
	var text := "SİPARİŞLER"
	for order in list:
		if order.get("dark", false):
			text += "\n%s  ışık bekliyor" % describe(order)
			continue
		var t := int(order["time"])
		text += "\n%s  %d:%02d" % [describe(order), t / 60, t % 60]
		if tip_for(order) > 0:
			text += "  bahşiş %d" % tip_for(order)
	return text
