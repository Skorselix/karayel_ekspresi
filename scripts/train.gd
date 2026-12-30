extends Node3D
## Trenin fiziği (ocak, buhar, hız), ray üzerindeki yerleşimi, duman ve sesler.

const U = preload("res://scripts/util.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Builder = preload("res://scripts/train_builder.gd")
const Goods = preload("res://scripts/goods.gd")
const Passenger = preload("res://scripts/passenger.gd")
const Floors = preload("res://scripts/floors.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const Loads = preload("res://scripts/loads.gd")
const Loko = preload("res://scripts/loko_model.gd")

# --- Oyunu kolaylaştırmak / zorlaştırmak için bu değerlerle oynayabilirsin ---
const WAGON_COUNT := 2            # yolcu vagonu sayısı
## Vagonların kimliği, baştaki sırayla. Sonradan alınanlar (vip, bar, yuk) arkaya eklenir; sıra Cer Atölyesi'nde değişir.
const TAGS := ["v1", "v2", "valiz", "personel", "depo"]
const TAG_NAME := {"tender": "kömür vagonu", "v1": "1. vagon", "v2": "2. vagon", "valiz": "valiz", "personel": "personel", "depo": "depo", "vip": "VIP", "bar": "bar", "yuk": "yük", "otel": "otel"}
const MAX_PRESSURE := 14.0        # bar
const FIREBOX_CAPACITY := 90.0    # ocağa sığan kömür (kg)
const TENDER_CAPACITY := 200.0    # kömür vagonunun kapasitesi (kg)
const TENDER_BIG := 300.0         # yüksek tender
const SHOVEL := 8.0               # bir kürek (kg)
const BURN_IDLE := 0.05           # kg/sn, gaz kapalıyken
const DRAG := 1.25                # fazla yükün yavaşlatması: %10 fazlada bile belli olur
const BURN_FULL := 0.21           # kg/sn, tam gazda
const POWER := 1.1                # tam güçte ivme (m/sn²)
const GAP := 2.4                  # vagonlar arasındaki açık geçit (m)
const DOOR_TIME := 0.33           # vagon kapılarının açılma / kapanma süresi (sn)
const SHAKE_TIME := 1.6
const DOOR_DB := -1.5               # kapı sesinin yüksekliği
const CARGO_MAX := 24              # yük vagonunun taşıdığı en çok ağırlık (ton)
const PLATFORM_DOOR_TIME := 0.67   # peron kapıları
const FUSE_SAVING := 0.025         # kapalı her sigorta kömürü bu oranda azaltır
const SHOVELS := 2                 # kabinde asılı kürek sayısı
const PUFF_FIRST := 0.9            # durduktan kaç sn sonra buhar üfler
const PUFF_EVERY := Vector2(7.0, 15.0)   # dururken aralıkları
const MAX_HOLES := 60             # en çok kaç kurşun deliği görünür
const TAIL_BRAKE := 2.6           # kopan vagonların kendi freni (m/sn²)

signal bumped(hit: float)         # geri giderken kopan vagonlara değdi

var track
var owned: Array = []             # alınan yükseltmeler (upgrades.gd)
var kit: Array = []               # [parça, koşul]: yükseltmeye göre görünen parçalar
var boiler_kit := {}
var fridge_place := {}            # kaşarın buzdolabındaki yeri
var cupboard_place := {}          # ... tel dolaptaki yeri
var fuse_nodes := {}              # panelde sonradan eklenen sigortalar
var fault_nodes := {}
var LUGGAGE := 4                  # valiz vagonunun trendeki sırası
var KITCHEN := 5                  # personel vagonunun
var STORAGE := 6                  # depo vagonunun
var own_walk: Array[Rect2] = []   # vagonların kendi yürünen yerleri (arkalarındaki geçit ve balkon ayrı)
var stop_mid := 0.0               # durunca perona ortalanan yer (trenin burnundan)
var yard := false                 # vinç vagonların yerini değiştiriyor: trene girilmez
var _rear_walk = null             # kurulurken: arka parçanın yürünen yerleri
var cars: Array = []              # {node, start, length}  yolcu vagonlarında: no, doors, rich; vinçteyken: hang
var doors: Array = []             # ara kapılar
var joints: Array = []            # vagon kavramaları {car, name, from, to, bridge, bolts: [{node, mark, home, state, hits, time}]}
var split := -1                   # kopan kavrama (-1: tren bütün)
var lag := 0.0                    # kopan vagonların ne kadar geride kaldığı (m)
var tail_speed := 0.0
var touching := false             # koptu ama şu an tampon tampona
var side_doors: Array = []        # peron tarafındaki biniş kapıları
var platform_doors_open := false
var walk: Array[Rect2] = []       # yürünebilir alanlar (x, trenin önünden uzaklık)
var blocks: Array[Rect2] = []     # engeller
var wheels: Array = []
var rods: Array = []
var seats: Array = []
var interactables: Array = []
var count: Dictionary = {}        # depoda hangi maldan kaç tane var
var shelf: Dictionary = {}        # ürün -> {side, z, models, label} (raftaki yeri)
var kitchen_slots: Array = []     # ocak, fırın, tost makinesi gözleri
var spit_on := false              # döner ocağının düğmesi (kitchen.gd)
var spit_parts := {}              # rezistans malzemesi, düğme kolu, lamba
var tube_models: Array = []       # duvardaki yangın tüpleri
var intercom_lamp: MeshInstance3D
var newspaper_node: Node3D
var panes: Array = []             # yolcu camları {car, car_no, side, at, glass, state, extra}; state 0 sağlam, 1 kırık, 2 tahtalı
var holes: Array = []             # kurşun delikleri [vagon sırası, Vector3 yer]
var horns: Array = []             # megafonların üstündeki yazılar
var fridge_label: Label3D         # buzdolabının derecesi
var fridge_sign: Label3D
var fridge_heat := 0.0            # 0 soğuk, 1: içindekiler bozuldu
var cash_label: Label3D
var held := false                 # biri yerde, raylarda: tren kımıldamaz
var switch_node: Node3D
var total_length := 0.0

## Sigortalar: [kimlik, panelde yazan, ne işe yarar]
const FUSES := [
	["fener", "FENER", "burundaki büyük fener"],
	["silecek", "SİLECEK", "ön cam silecekleri"],
	["kabin", "KABİN", "lokomotif kabininin lambası"],
	["v1", "VAGON 1", "birinci yolcu vagonunun ışıkları"],
	["v2", "VAGON 2", "ikinci yolcu vagonunun ışıkları"],
	["valiz", "VALİZ", "valiz vagonunun ışıkları"],
	["personel", "PERSONEL", "mutfak ışıkları, tost makinesi ve buzdolabı"],
	["depo", "DEPO", "depo vagonunun ışıkları"],
	["v3", "VIP", "VIP salonunun ışıkları"],
	["v4", "BAR", "bar vagonunun ışıkları"],
	["v5", "OTEL", "otelin ışıkları ve asansörü"],
]
const RED_LINE := 12.0            # bar: bunun üstü tehlikeli
const SMOOTH := 8.0               # bar: bunun altında çekiş düşer
const VENT_RATE := 1.7            # vana açıkken saniyede düşen basınç

var fuses := {}                   # kimlik -> açık mı
var fuse_parts := {}              # paneldeki kol ve ışık
var lights: Array = []            # {fuse, lamp, energy, bulb, glow}
var wipers: Array = []
var beam_haze: Node3D
var valve_wheel: Node3D
var printer_paper: Node3D
var venting := false
const LOW_POWER := 0.5            # ocak bu oranın altına düşünce güç zayıflar
const NO_POWER := 0.2             # bunun altında jeneratör durur

## Hasar alabilen yerler (train_builder yerlerini ekler).
var broken := {"fener": false, "makine": false, "silindir": false, "tampon": false, "fren": false,
		"jenerator": false, "boru1": false, "boru2": false}
var spots := {}                   # hasar yeri -> {node, steam, label}
var bolts: Array = []             # kazan cıvataları {node, steam, out, hits}
var platform_walk: Array[Rect2] = []   # duraktayken yürünebilen peron
var door_walk: Array = []               # peron kapılarının eşikleri [alan, kapı]: yalnız kapı açıkken geçilir
var docked := false                     # tren peronda, inilebilir
var platform_blocks: Array[Rect2] = []
var halls := {}                   # durak -> {walk, blocks, roofs}: binaların içi (durak ortasına göre x, z)
var roofs := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
var gen_needle: Node3D            # jeneratörün yük saati: ihtiyaç / üretim, 100 sınırdır
var fire_needle: Node3D           # ocaktaki kömür saati
var load_rows := {}               # yük tablosu: sigorta -> yazı
var load_title: Label3D
var load_sum: Label3D
var cargo := {}                   # yük vagonundaki iş {name, weight, kind}
var wcs: Array = []              # tuvaletler {car, door, label, stains, paper, inside, fuse}
var closets: Array = []          # hizmet dolapları {mop, taken}
var radiators: Array = []        # petekler (kalorifer gelince ısınacak)
var tank_caps := {}              # atık ve su depolarının kapakları
var tank_labels := {}
var decks := {}                  # ikinci katlar: "yatak" (otel), "ust1", "ust2" -> {car, node, hang}
var deck_walk: Array[Rect2] = []
var stairs: Array = []           # döner merdivenler (floors.gd)
var lockers: Array = []          # otelin emanet dolapları {door, label, at, open}
var lifts: Array = []            # asansörün alt ve üst kapısı (elevator.gd)
var lift_cab: Node3D = null      # asansörün kabini
var lift_lamps: Array = []       # asansör uyarı lambaları: resepsiyon ve lokomotif
var desk_bell: Node3D = null     # resepsiyon zilinin düğmesi
var rooms: Array = []            # otel odaları {door, radio, z}
var bath_drops: Node3D           # ortak banyonun akıtan lavabosu
var phone: Node3D
var phone_label: Label3D
var bed_nodes: Array = []        # odaların yatakları {durum: düğüm}
var cargo_node: Node3D
var cargo_blocks: Array[Rect2] = []
var shovels := SHOVELS            # kabinde asılı duranlar
var shovel_models: Array = []
var trays := {}                   # koltuk sırası -> [durum, mal]: "open" boş bekliyor, "food" yeniyor, "trash" çöp
var _tray_nodes := {}
var bin_label: Label3D            # çöp kutusunun üstündeki temizlik yazısı
var bin_fill: Node3D
var gen_wheel: Node3D
var radio_lamp: MeshInstance3D
var map_paper: MeshInstance3D
var grip := 1.0                   # buzda düşer
var shake := 0.0                  # çarpışma sarsıntısı: kalan süre (sn)
var shake_force := 1.0            # 0..1
var fault_lamps := {}             # kabindeki uyarı lambaları: ad -> malzeme
var kitchen_fault := false
var waste_full := false           # kabindeki ATIK lambası
var water_low := false            # SU lambası
var speed_needle: Node3D
var _wiped := 0.0

# Modelin hareketli parçaları (train_builder doldurur)
var fire_mat: StandardMaterial3D
var ember_mat: StandardMaterial3D
var fire_light: OmniLight3D
var embers: Node3D
var fire_door: Node3D
var needle: Node3D
var reg_lever: Node3D
var brake_lever: Node3D
var rev_lever: Node3D
var whistle_handle: Node3D
var coal_pile: Node3D

# Durum
var distance := 0.0               # lokomotifin burnunun hat üzerindeki yeri (m)
var speed := 0.0                  # m/sn (eksi = geri)
var regulator := 0.0              # gaz 0..1
var brake := 0.0                  # fren 0..1
var direction := 1
var pressure := 9.0
var firebox := 66.0
var tender := 150.0
var door_open := false
var whistling := false

var guest := false                # odaya katılmış oyuncunun ekranı
var _net_distance := 0.0
var _shaking := false
var _travel := 0.0
var _side_amount := 0.0
var _snd_open: AudioStreamPlayer
var _snd_close: AudioStreamPlayer
var _time := 0.0
var _fresh_coal := 0.0
var _side_was := false
var listener_s := 8.0             # sesleri dinleyenin trendeki yeri
var _rng := RandomNumberGenerator.new()

var _smoke: CPUParticles3D
var _vent: CPUParticles3D
var _whistle_steam: CPUParticles3D
var _fault_steam: CPUParticles3D
var _cyl_steam: Array = []
var _snd_clack: AudioStreamPlayer
var _snd_vent: AudioStreamPlayer
var _snd_puff: AudioStreamPlayer
var _vent_level := 0.0
var _puff_in := -1.0
var _puff := 0.0
var _puff_steam: Array = []
var _snd_shovel: AudioStreamPlayer
var _snd_crash: AudioStreamPlayer


func setup(the_track) -> void:
	track = the_track
	for info: Array in FUSES:
		if not info[0] in ["v3", "v4", "v5"]:      # onlar vagon alınınca gelir
			fuses[info[0]] = true
	_rng.randomize()
	_add_car(0.0, Builder.LOCO_LENGTH)
	_add_car(9.5, Builder.TENDER_LENGTH)
	var at := 9.5 + Builder.TENDER_LENGTH + GAP
	for i in WAGON_COUNT:
		_add_car(at, Builder.WAGON_LENGTH)
		at += Builder.WAGON_LENGTH + GAP
	_add_car(at, Builder.LUGGAGE_LENGTH)
	at += Builder.LUGGAGE_LENGTH + GAP
	_add_car(at, Builder.KITCHEN_LENGTH)
	_add_car(at + Builder.KITCHEN_LENGTH + GAP, Builder.STORAGE_LENGTH)
	for i in TAGS.size():
		cars[2 + i]["tag"] = TAGS[i]
	cars[0]["tag"] = "loco"
	cars[1]["tag"] = "tender"
	stop_mid = (float(cars[2]["start"]) + float(cars[3]["start"]) + float(cars[3]["length"])) / 2.0

	Builder.build_loco(self, cars[0]["node"])
	Builder.build_tender(self, cars[1]["node"])
	var colors := [Color(0.55, 0.08, 0.08), Color(0.08, 0.3, 0.22), Color(0.1, 0.18, 0.42)]
	for i in WAGON_COUNT:
		# Her kapı ayrı açılır: vagondan çıkıp açık geçitten ötekine girilir
		Builder.build_wagon(self, cars[2 + i]["node"], colors[i % colors.size()], i + 1, "v%d_on" % (i + 1), "v%d_arka" % (i + 1))
		Floors.build_upper(self, cars[2 + i]["node"], "ust%d" % (i + 1), i + 1, colors[i % colors.size()])
	Builder.build_luggage(self, cars[4]["node"], "valiz_on", "valiz_arka")
	Builder.build_kitchen(self, cars[KITCHEN]["node"], "personel_on", "personel_arka")
	Builder.build_storage(self, cars[STORAGE]["node"], "depo_on", "balkon")

	# Loko ile kömür vagonu arası sabittir; ötekiler köprülü açık geçit
	own_walk.append(Rect2(-0.46, Builder.LOCO_LENGTH - 0.12, 0.92, 0.74))
	_link_up()

	# Sabit parçaları birleştir: vagon başına yüzlerce çizim yerine birkaç tane
	var keep: Array = [intercom_lamp, beam_haze, radio_lamp, map_paper]
	for c in cars:
		U.bake(c["node"], keep)
	_make_effects()
	for entry: Array in Goods.SHELVES:
		count[entry[0]] = 0
	refresh_kit()
	for entry: Array in Goods.SHELVES:
		count[entry[0]] = mini(entry[2], cap(entry[0]))
	refresh_kit()
	_place_cars()


# ---------------------------------------------------------------- yükseltmeler

func has(id: String) -> bool:
	return owned.has(id)


## Bu mal için gereken yükseltmeler var mı?
func unlocked(id: String) -> bool:
	return (Goods.NEEDS.get(id, []) as Array).all(func(any): return any.any(func(need): return owned.has(need) and (not need in Upgrades.WAGONS or has_wagon(need))))


## Rafta bu maldan en çok kaç tane durur.
func cap(id: String) -> int:
	if not unlocked(id):
		return 0
	var most: int = Goods.TOST_SMALL if id == "ham_tost" and not has("buzdolabi") else Goods.cap(id)
	return ceili(most * 1.5) if has("raf") else most


func tender_cap() -> float:
	return TENDER_BIG if has("tender") else TENDER_CAPACITY


## Yükseltmeyi takar. gift: yeni açılan mallardan ilk doldurma bizden.
func add_upgrade(id: String, gift: bool = true) -> void:
	if owned.has(id):
		return
	var locked: Array = count.keys().filter(func(good): return cap(good) == 0)
	owned.append(id)
	if id in Upgrades.WAGONS:
		return      # vagonu vinç getirir (attach_wagon)
	if gift:
		give_starters(locked)
	refresh_kit()


func give_starters(goods: Array) -> void:
	for good: String in goods:
		for entry: Array in Goods.SHELVES:
			if entry[0] == good:
				count[good] = mini(entry[2], cap(good))


## Koşul: "izgara" (alındıysa), "!izgara" (alınmadıysa), "mal:ekmek" / "!mal:ekmek" (o mal satılıyorsa), virgül: hepsi.
func _shown(rule: String) -> bool:
	for part: String in rule.split(","):
		var no := part.begins_with("!")
		var what := part.trim_prefix("!")
		var yes: bool = unlocked(what.trim_prefix("mal:")) if what.begins_with("mal:") else owned.has(what)
		if yes == no:
			return false
	return true


func add_kit(node: Node3D, rule: String) -> Node3D:
	kit.append([node, rule])
	return node


func refresh_kit() -> void:
	kit = kit.filter(func(k): return is_instance_valid(k[0]))
	for entry: Array in kit:
		entry[0].visible = _shown(entry[1])
	for id: String in decks:
		var d: Dictionary = decks[id]
		if has(id):
			d["hang"] = null
			d["node"].position = Vector3.ZERO
		d["node"].visible = has(id) or d["hang"] != null
	shelf["ham_tost"] = fridge_place if has("buzdolabi") else cupboard_place
	for id: String in count:
		if shelf.has(id):
			show_stock(id)
	for id: String in fuse_nodes:
		fuse_nodes[id].visible = fuses.has(id)
	for id: String in fault_nodes:
		fault_nodes[id].visible = not id.begins_with("k") or not id.substr(1).is_valid_int() or int(id.substr(1)) < joints.size()


func car_of(id: String) -> Dictionary:
	for c in cars:
		if c.get("id", "") == id:
			return c
	return {}


## Vinçteki ikinci kat.
func hang_deck(id: String, at: Vector3) -> void:
	if decks.has(id):
		decks[id]["hang"] = at
		decks[id]["node"].position = at
		decks[id]["node"].visible = true


## Vagonun üstünde ikinci kat var mı?
func tall(tag: String) -> bool:
	return Floors.DECK_ON.keys().any(func(id): return Floors.DECK_ON[id] == tag and has(id))


## Bu koltuk (oda) şu an kullanılabilir mi?
func seat_open(seat: Dictionary) -> bool:
	return not seat.has("needs") or has(seat["needs"])


## Vagonun koridorunda z0'dan z1'e yürünen yol. Otelde resepsiyonun önünden dolaşır.
func lane(car: Node3D, z0: float, z1: float, y: float = Builder.FLOOR) -> Array:
	var hotel: bool = cars.any(func(c): return c["node"] == car and c.get("tag", "") == "otel")
	var x := func(z: float) -> float: return Floors.LANE if hotel and z > Floors.LANE_FROM and z < Floors.LANE_TO else 0.0
	var list: Array = [Vector3(x.call(z0), y, z0)]
	if hotel:
		var turns: Array = [Floors.LANE_FROM - 0.1, Floors.LANE_FROM + 0.1, Floors.LANE_TO - 0.1, Floors.LANE_TO + 0.35]
		if z1 < z0:
			turns.reverse()
		for z: float in turns:
			if (z - z0) * (z1 - z) > 0.0:
				list.append(Vector3(x.call(z), y, z))
	list.append(Vector3(x.call(z1), y, z1))
	return list


## Resepsiyondan geçen yürüyüşçü masaya çarpmasın: x kayması.
func dodge(at: Vector2) -> float:
	if absf(at.x) > 0.5:
		return 0.0
	var c := car_tagged("otel")
	if c.is_empty():
		return 0.0
	var z := at.y - float(c["start"]) - float(c["length"]) / 2.0
	return Floors.LANE * smoothstep(Floors.LANE_FROM - 0.3, Floors.LANE_FROM + 0.3, z) * (1.0 - smoothstep(Floors.LANE_TO - 0.1, Floors.LANE_TO + 0.5, z))


## Dolabın kapağı (açılıp kapanması _animate içinde).
func open_locker(i: int, open: bool) -> void:
	lockers[i]["open"] = open


## Yatağın görünüşü: hazir (ayrildi), dolu, kirli, bos
func show_bed(i: int, state: String) -> void:
	if i < bed_nodes.size():
		for id: String in bed_nodes[i]:
			bed_nodes[i][id].visible = id == ("hazir" if state == "ayrildi" else state)


## Sonradan alınan vagonlar, takılış sırasıyla (koltuk ve tuvalet numaraları herkeste aynı olsun).
func _by_age() -> Array:
	var list: Array = cars.filter(func(c): return c.has("id"))
	list.sort_custom(func(a, b): return a["born"] < b["born"])
	return list


func has_wagon(id: String) -> bool:
	return cars.any(func(c): return c.get("id", "") == id and not c.has("hang"))


func _finish_joint(i: int, name: String) -> void:
	var joint: Dictionary = joints[i]
	var car := i + 1
	joint["car"] = car
	joint["name"] = name
	joint["from"] = float(cars[car]["start"]) + float(cars[car]["length"])
	joint["to"] = float(cars[car + 1]["start"])
	joint["bridge"] = Rect2(-0.5, joint["from"] + 0.6, 1.0, GAP - 1.2)


## Trenin arkasına yeni vagon ekler. id: "vip" ya da "bar". Vinç indirirken "hang" kaymasıyla durur.
func attach_wagon(id: String) -> int:
	for c in cars:
		if c.get("id", "") == id:
			return cars.find(c)
	var before: Dictionary = cars[-1]
	var index := cars.size()
	var length: float = {"vip": Builder.WAGON_LENGTH, "otel": Floors.HOTEL, "bar": Builder.BAR_LENGTH, "yuk": Builder.FLAT_LENGTH}[id]
	_add_car(float(before["start"]) + float(before["length"]) + GAP, length)
	cars[index]["id"] = id
	cars[index]["born"] = index
	cars[index]["tag"] = id
	if Loads.FUSE_OF.has(id):
		fuses[Loads.FUSE_OF[id]] = true
	if id == "yuk":
		Builder.build_flat(self, cars[index]["node"])
	elif id == "vip":
		Builder.build_wagon(self, cars[index]["node"], Color(0.3, 0.05, 0.1), 3, "vip_on", "vip_arka", true)
	elif id == "otel":
		Floors.build_hotel(self, cars[index]["node"], "otel_on", "otel_arka")
		Floors.build_rooms(self, cars[index]["node"])
	else:
		Builder.build_bar(self, cars[index]["node"], "bar_on", "bar_arka")
	U.bake(cars[index]["node"])
	_link_up()      # son vagonun balkonunun yerine kavrama ve geçit gelir
	if id == "yuk" and not cargo.is_empty():
		set_cargo(cargo)
	if platform_doors_open:
		set_platform_doors(true)
	refresh_kit()
	_place_cars()
	return index


## Vagonların şu anki sırası (lokomotif ve kömür vagonu hariç).
func order() -> Array:
	return cars.slice(2).map(func(c): return c["tag"])


## O sıradaki vagonların başladığı yerler: kimlik -> s
func starts_for(tags: Array) -> Dictionary:
	var out := {}
	var at := 9.5 + Builder.TENDER_LENGTH + GAP
	for tag: String in tags:
		out[tag] = at
		at += float(car_tagged(tag)["length"]) + GAP
	return out


func car_tagged(tag: String) -> Dictionary:
	for c in cars:
		if c.get("tag", "") == tag:
			return c
	return {}


func index_of(tag: String) -> int:
	return cars.find(car_tagged(tag))


## Vagonları yeni sıraya dizer: s'ye bağlı her şey vagonuyla birlikte kayar. Listede olmayanlar arkada kalır.
func arrange(tags: Array) -> void:
	var list: Array = tags.filter(func(t): return index_of(t) > 1)
	for tag: String in order():
		if not list.has(tag):
			list.append(tag)
	if list == order():
		return
	var spans: Array = []      # [eski baş, eski son, kayma]
	var to := starts_for(list)
	for tag: String in list:
		var c := car_tagged(tag)
		spans.append([float(c["start"]) - GAP / 2.0, float(c["start"]) + float(c["length"]) + GAP / 2.0, float(to[tag]) - float(c["start"])])
	var shift := func(s: float) -> float:
		for span: Array in spans:
			if s >= span[0] and s < span[1]:
				return span[2]
		return 0.0
	var move := func(r: Rect2) -> Rect2:
		return Rect2(r.position + Vector2(0, shift.call(r.get_center().y)), r.size)
	for i in own_walk.size():
		own_walk[i] = move.call(own_walk[i])
	for i in blocks.size():
		blocks[i] = move.call(blocks[i])
	for i in cargo_blocks.size():
		cargo_blocks[i] = move.call(cargo_blocks[i])
	for i in deck_walk.size():
		deck_walk[i] = move.call(deck_walk[i])
	for st: Dictionary in stairs:
		st["s"] = float(st["s"]) + float(shift.call(float(st["s"])))
	for door: Dictionary in doors:
		door["rect"] = move.call(door["rect"])
		door["s"] = float(door["s"]) + float(shift.call(float(door["s"])))
	for door: Dictionary in side_doors:
		door["s"] = float(door["s"]) + float(shift.call(float(door["s"])))
	for it: Dictionary in interactables:      # oturulacak yerler
		if it.has("stand"):
			var by: float = shift.call((it["pos"] as Vector2).y)
			it["pos"] += Vector2(0, by)
			it["stand"] += Vector2(0, by)
	var before: Array = cars.duplicate()
	var sorted: Array = cars.slice(0, 2)
	for tag: String in list:
		sorted.append(car_tagged(tag))
	for tag: String in list:
		car_tagged(tag)["start"] = to[tag]
	cars.assign(sorted)
	for hole: Array in holes:
		hole[0] = cars.find(before[hole[0]])
	_link_up()
	if docked:
		dock(true)
	_place_cars()


## Kavramalar, geçitler ve en arkadaki balkon vagonların sırasına göre kurulur.
func _link_up() -> void:
	joints.clear()
	walk.assign(own_walk)
	for i in range(1, cars.size()):
		var rear: Dictionary = cars[i]["rear"]
		var last := i == cars.size() - 1
		rear["link"].visible = not last
		rear["tail"].visible = last
		var middle := float(cars[i]["start"]) + float(cars[i]["length"]) / 2.0
		for w: Array in rear["tail_walk" if last else "walk"]:
			walk.append(Rect2(w[0], middle + w[2], w[1] - w[0], w[3] - w[2]))
		if not last:
			joints.append(rear["joint"])
	for i in joints.size():
		_finish_joint(i, "%s – %s" % [TAG_NAME[cars[i + 1]["tag"]], TAG_NAME[cars[i + 2]["tag"]]])
	for it: Dictionary in interactables:
		if it.has("rear"):      # bu vagonun arkasındaki kavrama (en arkadaysa yok)
			it["joint"] = _index_with(it["rear"]) - 1 if _index_with(it["rear"]) < cars.size() - 1 else -1
		elif it.has("front_of"):
			it["joint"] = _index_with(it["front_of"]) - 2
	total_length = float(cars[-1]["start"]) + float(cars[-1]["length"])
	LUGGAGE = index_of("valiz")
	KITCHEN = index_of("personel")
	STORAGE = index_of("depo")


func _index_with(node: Node3D) -> int:
	for i in cars.size():
		if cars[i]["node"] == node or cars[i]["node"] == node.get_parent():
			return i
	return -1


## Yolcu taşıyan vagonların sırası.
func passenger_cars() -> Array:
	return range(cars.size()).filter(func(i): return cars[i].has("no") and not cars[i].has("hang"))


func car_title(no: int) -> String:
	return "%d. vagon" % no if no <= WAGON_COUNT else ({3: "VIP", 4: "Bar"}.get(no, "Otel"))


# ---------------------------------------------------------------- elektrik

func add_light(fuse: String, lamp: Light3D, energy: float, bulb: StandardMaterial3D) -> void:
	if lamp is OmniLight3D:      # motor aynı anda 32 ışık çizebilir: uzak vagonların lambası yer kaplamasın
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 26.0
		lamp.distance_fade_length = 9.0
	lights.append({"fuse": fuse, "lamp": lamp, "energy": energy, "bulb": bulb, "glow": bulb.emission_energy_multiplier})


func set_fuse(id: String, on: bool) -> void:
	fuses[id] = on
	_snd_clack.play()


## Kapalı sigortalar jeneratörün yükünü, o da kömürü azaltır.
func fuse_saving() -> float:
	return 1.0 - FUSE_SAVING * fuses.values().count(false)


func coal_share() -> float:
	return firebox / FIREBOX_CAPACITY


## Dinamonun şu an verebildiği (kW): ocak %50'nin altına indikçe düşer, %20'de biter.
func output() -> float:
	var share := coal_share()
	if broken["jenerator"] or share <= NO_POWER:
		return 0.0
	return Loads.power(owned) * (1.0 if share >= LOW_POWER else lerpf(0.35, 1.0, (share - NO_POWER) / (LOW_POWER - NO_POWER)))


## Bir sigortanın şu an çektiği (kW): kapalı döner ocağı elektrik yemez.
func kw(id: String) -> int:
	return Loads.kw(id, owned) - (Loads.KW_MORE["doner"] if id == "personel" and owned.has("doner") and not spit_on else 0)


## Açık sigortaların istediği (kW).
func demand() -> int:
	var total := 0
	for id: String in fuses:
		if fuses[id]:
			total += kw(id)
	return total


func wagon_ids() -> Array:
	return cars.filter(func(c): return c.has("id") and not c.has("hang")).map(func(c): return c["id"])


func weight() -> int:
	return Loads.total(Loads.weights(owned, wagon_ids(), cargo.get("weight", 0)))


## Yük / çekiş. 1'in üstünde tren ağırlaşır.
func strain() -> float:
	return weight() / float(Loads.pull(owned)) if split < 0 else 0.7


## Jeneratör ana makineye bağlıdır: ocak %20'nin altındaysa güç üretemez.
func has_power() -> bool:
	return coal_share() > NO_POWER and not broken["jenerator"]


## Devrede akım var mı?
func powered(id: String) -> bool:
	return fuses[id] and has_power() and not (id == "fener" and broken["fener"])


func _update_power(delta: float) -> void:
	var out := output()
	var need := demand()
	var ratio := need / out if out > 0.0 else 0.0
	var strength := 1.0
	if ratio > 1.001:      # dinamo yetmiyor: ışıklar kısılır ve titrer
		strength = clampf(1.0 / ratio, 0.4, 0.92) * (0.88 + 0.12 * sin(_time * 21.0) * sin(_time * 3.7))
	var goal := lerpf(2.2, -2.2, clampf(ratio / 1.5, 0.0, 1.0))
	if ratio > 1.001:
		goal += 0.05 * sin(_time * 21.0)
	_show_loads(out, need)
	gen_needle.rotation.z = lerpf(gen_needle.rotation.z, goal, minf(delta * 4.0, 1.0))
	if has_power():
		gen_wheel.rotation.x += delta * 14.0 * strength
	for entry: Dictionary in lights:
		var on := powered(entry["fuse"])
		var lamp: Light3D = entry["lamp"]
		lamp.visible = on
		lamp.light_energy = float(entry["energy"]) * strength
		var bulb: StandardMaterial3D = entry["bulb"]
		bulb.emission_energy_multiplier = float(entry["glow"]) * strength if on else 0.0
		bulb.albedo_color = Color(1.0, 0.92, 0.7) if on else Color(0.2, 0.2, 0.18)
	# Kamera hüzmenin içindeyken (burunda) koni çirkin görünür, gizle
	var eye := get_viewport().get_camera_3d()
	beam_haze.visible = powered("fener") and (eye == null or eye.global_position.distance_to(beam_haze.global_position) > 14.0
			or cars[0]["node"].to_local(eye.global_position).z > -3.0)
	for id: String in fuse_parts:
		if not fuses.has(id):
			continue
		(fuse_parts[id]["lever"] as Node3D).rotation.x = 0.0 if fuses[id] else 2.4
		(fuse_parts[id]["led"] as StandardMaterial3D).emission_energy_multiplier = 2.0 if fuses[id] else 0.0
		(fuse_parts[id]["led"] as StandardMaterial3D).albedo_color = Color(0.2, 1.0, 0.3) if fuses[id] else Color(0.25, 0.05, 0.05)
	var wiping := powered("silecek")
	_wiped = move_toward(_wiped, 1.0 if wiping else 0.0, delta * (1.5 if wiping else 0.4))
	U.front_glass().set_shader_parameter("wiped", _wiped)
	for arm: Node3D in wipers:
		arm.rotation.z = sin(_time * 4.5) * 0.42 if wiping else 0.42


## Jeneratörün yanındaki yük tablosu: hangi vagon ne yiyor?
func _show_loads(out: float, need: int) -> void:
	var fed: int = Loads.WAGON_FUSES.filter(func(id): return fuses.get(id, false) and out > 0.0).size()
	load_title.text = "BESLENEN: %d VAGON" % fed
	load_sum.text = "ÜRETİM %d kW   YÜK %d kW" % [roundi(out), need]
	load_sum.modulate = Color(1.0, 0.45, 0.3) if need > out + 0.05 else Color(0.6, 1.0, 0.6)
	for id: String in load_rows:
		var row: Label3D = load_rows[id][0]
		var here: bool = fuses.has(id)
		row.visible = here
		load_rows[id][1].visible = here
		if here:
			load_rows[id][1].text = "%d kW" % kw(id)
			var tint := Color(0.95, 0.93, 0.85) if fuses[id] and out > 0.0 else Color(0.42, 0.42, 0.4)
			row.modulate = tint
			load_rows[id][1].modulate = tint


## Yük vagonuna yükü koyar ya da boşaltır.
func set_cargo(load: Dictionary) -> void:
	cargo = load.duplicate()
	for r: Rect2 in cargo_blocks:
		blocks.erase(r)
	cargo_blocks.clear()
	if cargo_node == null:
		return
	for child in cargo_node.get_children():
		cargo_node.remove_child(child)
		child.queue_free()
	if cargo.is_empty():
		return
	for k in Builder.CHUNKS:      # vinç parça parça kaldırır (freight.gd)
		var pile := U.node(cargo_node)
		Builder.cargo_chunk(pile, cargo["kind"], k)
		U.bake(pile)
	var c: float = _car_center(cargo_node.get_parent())
	for side: float in [-1.0, 1.0]:
		var r := Rect2(-1.4 if side < 0.0 else 0.55, c - 4.4, 0.85, 8.8)
		blocks.append(r)
		cargo_blocks.append(r)


func _add_car(start: float, length: float) -> void:
	var node := Node3D.new()
	add_child(node)
	cars.append({"node": node, "start": start, "length": length})


func _car_center(node: Node3D) -> float:
	for c in cars:
		if c["node"] == node or c["node"] == node.get_parent():
			return c["start"] + c["length"] / 2.0
	return 0.0


func add_walk(car: Node3D, x0: float, x1: float, z0: float, z1: float) -> void:
	if _rear_walk != null:
		_rear_walk.append([x0, x1, z0, z1])
		return
	own_walk.append(Rect2(x0, _car_center(car) + z0, x1 - x0, z1 - z0))


func add_block(car: Node3D, x0: float, x1: float, z0: float, z1: float) -> void:
	blocks.append(Rect2(x0, _car_center(car) + z0, x1 - x0, z1 - z0))


# ---------------------------------------------------------------- camlar, kurşun delikleri

func set_pane(index: int, state: int) -> void:
	var pane: Dictionary = panes[index]
	if pane["state"] == state:
		return
	pane["state"] = state
	pane["glass"].visible = state == 0
	if pane["extra"] != null:
		pane["extra"].queue_free()
		pane["extra"] = null
	if state == 1:
		pane["extra"] = Builder.shards(pane["car"], pane["at"], index)
	elif state == 2:
		pane["extra"] = Builder.boards(pane["car"], pane["at"], pane["side"])


func broken_panes(car_no: int) -> int:
	return panes.filter(func(p): return p["car_no"] == car_no and p["state"] == 1).size()


## Duvarda kurşun deliği: dışında ezik, ortası boş.
func add_hole(car: int, at: Vector3) -> void:
	if holes.size() >= MAX_HOLES:
		return
	holes.append([car, at])
	var n := U.node(cars[car]["node"], at)
	var turn := Vector3(0, 0, PI / 2)
	U.cyl(n, 0.034, 0.108, Vector3.ZERO, U.mat(Color(0.5, 0.48, 0.44), 0.4, 0.6), turn, -1.0, 9)
	U.cyl(n, 0.02, 0.112, Vector3.ZERO, U.mat(Color(0.01, 0.01, 0.012), 1.0), turn, -1.0, 7)
	for i in 5:
		var a := i * 1.25 + at.z
		U.box(n, Vector3(0.109, 0.05, 0.007), Vector3(0, cos(a) * 0.045, sin(a) * 0.045), U.mat(Color(0.3, 0.28, 0.25), 0.8), Vector3(a, 0, 0))
	U.bake(n, [], false)


## Dışarıdan görünen bir ışık yanıyor mu? (karartma)
func lit_fuses() -> Array:
	return fuses.keys().filter(func(id): return id != "silecek" and powered(id))


func show_horns(text: String) -> void:
	for label: Label3D in horns:
		label.text = text


# ---------------------------------------------------------------- yolcular

## Koltuktan koridora inen yol (vagonun kendi eksenlerinde).
func path_down(seat: Dictionary) -> Array:
	var pos: Vector3 = seat["pos"]
	var list: Array = seat["way"].duplicate() if seat.has("way") else [Vector3(pos.x, pos.y, pos.z - 0.52), Vector3(0, pos.y, pos.z - 0.52)]
	if seat.has("stair"):      # üst kattan merdivenle iner
		var steps: Array = Floors.stair_path(stairs[seat["stair"]])
		steps.reverse()
		list.append(Vector3((list[-1] as Vector3).x, pos.y, (steps[0] as Vector3).z))
		list.append_array(steps)
	return list


## Koridordan koltuğa.
func path_up(seat: Dictionary) -> Array:
	var list: Array = path_down(seat)
	list.reverse()
	list.append(seat["pos"])
	return list


## Vagonun bu noktasına (x, z) basılabilir mi?
func stands(car: Dictionary, at: Vector2) -> bool:
	var p := Vector2(at.x, at.y + float(car["start"]) + float(car["length"]) / 2.0)
	return own_walk.any(func(r): return r.has_point(p))


func add_talk(person) -> void:
	interactables.append({"node": person.head, "radius": 0.24, "kind": "passenger", "person": person})


func remove_talk(person) -> void:
	for i in range(interactables.size() - 1, -1, -1):
		if interactables[i]["kind"] == "passenger" and interactables[i]["person"] == person:
			interactables.remove_at(i)


func free_seats(car: Node3D) -> Array:
	return seats.filter(func(seat): return seat["car"] == car and seat["person"] == null and seat_open(seat) and not seat.get("shut", false))


func passenger_count() -> int:
	var n := 0
	for seat in seats:
		if seat["person"] != null:
			n += 1
	return n


## Yolcu vagonlarının orta noktasının hat üzerindeki yeri (durak kontrolü için).
func wagons_offset() -> float:
	return distance - stop_mid


## Dünya noktasının trenin burnundan geriye doğru uzaklığı.
func s_of(point: Vector3) -> float:
	for c in cars:
		var node: Node3D = c["node"]
		var local: Vector3 = node.transform.affine_inverse() * point
		if absf(local.z) <= c["length"] / 2.0 + (0.25 if c["start"] == 9.5 and local.z < 0.0 else 1.2) and absf(local.x) < 2.0:
			return c["start"] + c["length"] / 2.0 + local.z
	return 0.0


## Dünyadaki bir noktanın trene göre yeri (yandaki uzaklık fark etmez).
func rail_of(point: Vector3) -> Vector2:
	var best := Vector2(0, 0)
	var least := INF
	for c in cars:
		var local: Vector3 = (c["node"] as Node3D).global_transform.affine_inverse() * point
		var over := maxf(absf(local.z) - float(c["length"]) / 2.0, 0.0)
		if over < least:
			least = over
			best = Vector2(local.x, float(c["start"]) + float(c["length"]) / 2.0 + local.z)
	if best.y < -2.0 or best.y > total_length + lag + 2.0:      # ilerisi ve gerisi rayla birlikte kıvrılır
		for i in 4:
			var from: Vector3 = walker_transform(0.0, best.y, 0.0).affine_inverse() * point
			best = Vector2(from.x, best.y + from.z)
	return best


# ---------------------------------------------------------------- koltuk tepsileri

## Tepsinin durumu: "" kapalı, "open" sipariş bekliyor, "food" üstünde yemek var, "trash" çöp kaldı.
func set_tray(index: int, state: String, item: String = "") -> void:
	if state == "" and not trays.has(index):
		return
	if _tray_nodes.has(index):
		_tray_nodes[index].queue_free()
		_tray_nodes.erase(index)
		for i in range(interactables.size() - 1, -1, -1):
			if interactables[i].get("tray", -1) == index:
				interactables.remove_at(i)
	if state == "":
		trays.erase(index)
		return
	trays[index] = [state, item]
	var seat: Dictionary = seats[index]
	var node := U.node(seat["car"], seat["table"])
	if not seat.get("fixed", false):      # sehpası yoksa öndeki koltuğun sırtından açılır
		U.box(node, Vector3(0.36, 0.018, 0.27), Vector3(0, -0.009, 0), U.mat(Color(0.5, 0.31, 0.16), 0.5))
		U.box(node, Vector3(0.38, 0.03, 0.015), Vector3(0, 0.0, 0.135), U.mat(Color(0.32, 0.18, 0.08), 0.5))
		for x: float in [-0.17, 0.17]:
			U.box(node, Vector3(0.012, 0.012, 0.3), Vector3(x, -0.09, -0.01), U.mat(Color(0.75, 0.6, 0.25), 0.35, 0.8), Vector3(0.6, 0, 0))
	if state == "food":
		Goods.make(node, item, Vector3.ZERO)
	elif state == "trash":
		var paper := U.mat(Color(0.82, 0.78, 0.68), 1.0)
		U.sphere(node, 0.035, Vector3(-0.07, 0.025, 0.03), paper).scale = Vector3(1.2, 0.75, 0.9)
		U.sphere(node, 0.028, Vector3(0.0, 0.02, -0.05), paper)
		U.cyl(node, 0.07, 0.01, Vector3(0.07, 0.006, 0.01), U.mat(Color(0.9, 0.89, 0.85), 0.4))
		U.box(node, Vector3(0.05, 0.012, 0.02), Vector3(0.075, 0.018, 0.0), U.mat(Color(0.45, 0.28, 0.12)), Vector3(0, 0.7, 0))
		for i in 5:
			U.box(node, Vector3(0.012, 0.008, 0.012), Vector3(-0.12 + i * 0.05, 0.004, 0.08 - 0.03 * (i % 3)), U.mat(Color(0.6, 0.4, 0.18)), Vector3(0, i, 0))
	U.bake(node, [], false)
	_tray_nodes[index] = node
	if state != "food":
		var touch := {"node": U.node(node, Vector3(0, 0.05, 0)), "radius": 0.2, "kind": "tray", "tray": index}
		if seat.has("needs"):
			touch["deck"] = true
		interactables.append(touch)


func trash_count() -> int:
	return trays.values().filter(func(t): return t[0] == "trash").size()


func show_mops() -> void:
	for c: Dictionary in closets:
		c["mop"].visible = not c["taken"]


func show_shovels() -> void:
	for i in shovel_models.size():
		shovel_models[i].visible = i < shovels


# ---------------------------------------------------------------- kapılar

func add_door(car: Node3D, node: Node3D, z: float, slide: Vector3, group: String, auto_close: bool, anchor: Node3D) -> void:
	var s := _car_center(car) + z
	var door := {"node": node, "closed": node.position, "slide": slide, "amount": 0.0, "open": false,
			"group": group, "auto": auto_close, "s": s, "rect": Rect2(-0.6, s - 0.06, 1.2, 0.12)}
	doors.append(door)
	interactables.append({"node": anchor, "radius": 0.55, "kind": "door", "door": door})


func set_door_group(group: String, open: bool) -> void:
	for door in doors:
		if door["group"] == group:
			door["open"] = open


## Yakında oyuncu kalmayınca vagon ara kapıları kendiliğinden kapanır.
## walkers: tren içinde yürüyen başkaları (onlara da kapı açılır).
func auto_close_doors(players: Array, walkers: Array = []) -> void:
	var near := {}
	for door in doors:
		for s: float in players:
			if absf(s - float(door["s"])) < 2.2:
				near[door["group"]] = true
		if door.has("wc"):      # tuvalet kapısı yalnız giren çıkan yolcuya açılır
			if door.get("pass", false):
				near[door["group"]] = true
				door["open"] = true
			continue
		for w in walkers:      # uzaklık ya da (uzaklık, üst katta mı)
			if w is Vector2 and door.has("up") != (w.y > 0.5):
				continue
			var s: float = w.x if w is Vector2 else w
			if absf(s - float(door["s"])) < 1.4:
				near[door["group"]] = true
				door["open"] = true
	for door in doors:
		if door["open"] and door["auto"] and not near.has(door["group"]):
			door["open"] = false
	for door in side_doors:      # dış kapı: yanında kimse yoksa ve inen kalmadıysa kapanır
		if door["open"] and not held and not door.get("busy", false) and not players.any(func(s): return absf(s - float(door["s"])) < 2.6):
			door["open"] = false


func set_platform_doors(open: bool) -> void:
	platform_doors_open = open
	for door: Dictionary in side_doors:
		door["open"] = false
	if open:
		dock(true)


## Peronu yürünebilir yapar ya da kapatır (kapılar kapalıyken de tren peronda olabilir).
func dock(on: bool) -> void:
	docked = on
	platform_walk.clear()
	platform_blocks.clear()
	door_walk.clear()
	if on:
		var center := INF
		var here := 0
		for i in track.stations.size():
			var s := wrapf(distance - float(track.stations[i]["offset"]), -track.length / 2.0, track.length / 2.0)
			if absf(s - total_length / 2.0) < absf(center - total_length / 2.0):
				center = s
				here = i
		platform_walk.append(Rect2(1.98, center - track.PLATFORM_FRONT + 0.5, 3.95, track.PLATFORM_FRONT + track.PLATFORM_BACK - 1.0))
		for door: Dictionary in side_doors:
			if door["side"] > 0.0:
				door_walk.append([Rect2(1.1, float(door["s"]) - 0.42, 1.2, 0.84), door])
		if halls.has(here):
			for r: Rect2 in halls[here]["walk"]:
				platform_walk.append(Rect2(r.position + Vector2(0, center), r.size))
			for r: Rect2 in halls[here]["blocks"]:
				platform_blocks.append(Rect2(r.position + Vector2(0, center), r.size))
			for i in halls[here]["roofs"].size():
				var r: Rect2 = halls[here]["roofs"][i]
				roofs[i] = Vector4(r.position.x, r.end.x, r.position.y + center, r.end.y + center)
	else:
		roofs.fill(Vector4.ZERO)


## Biniş kapıları açıkken tren hareket edemez.
func is_locked() -> bool:
	return platform_doors_open or _side_amount > 0.02 or held


## Dış kapıyı elle açar ya da kapatır (duraktayken hepsi zaten açıktır).
func toggle_side(index: int) -> void:
	side_doors[index]["open"] = not side_doors[index]["open"]


func _update_doors(delta: float) -> void:
	var heard := INF      # hareket eden en yakın kapı
	var opening := true
	for door in doors:
		if door["open"] != door.get("was", false):
			door["was"] = door["open"]
			var away := absf(listener_s - float(door["s"]))
			if away < heard:
				heard = away
				opening = door["open"]
		door["amount"] = move_toward(door["amount"], 1.0 if door["open"] else 0.0, delta / DOOR_TIME)
		var node: Node3D = door["node"]
		node.position = door["closed"] + door["slide"] * float(door["amount"])
	for gate: Dictionary in lockers:
		var hinge: Node3D = gate["door"]
		hinge.rotation.y = move_toward(hinge.rotation.y, 1.7 if gate["open"] else 0.0, delta * 6.0)
	for door in side_doors:
		if door["open"] != door["was"]:
			door["was"] = door["open"]
			var away := absf(listener_s - float(door["s"]))
			if away < heard:
				heard = away
				opening = door["open"]
	if platform_doors_open != _side_was:
		_side_was = platform_doors_open
		heard = minf(heard, 2.0)
		opening = platform_doors_open
	if heard < 9.0:
		var sound: AudioStreamPlayer = _snd_open if opening else _snd_close
		sound.volume_db = DOOR_DB - heard * 1.2
		sound.play()
	_side_amount = move_toward(_side_amount, 1.0 if platform_doors_open else 0.0, delta / PLATFORM_DOOR_TIME)
	for door in side_doors:
		door["amount"] = move_toward(door["amount"], 1.0 if door["open"] else 0.0, delta / DOOR_TIME)
		var k := maxf(door["amount"], _side_amount if door["side"] > 0.0 else 0.0)
		if k != door["shown"]:
			door["shown"] = k
			door["node"].position = door["closed"] + Vector3(0.1 * signf(door["side"]) * minf(k * 4.0, 1.0), 0, float(door["toward"]) * 0.9 * k)


# ---------------------------------------------------------------- kumandalar

func throw_coal() -> void:
	firebox = minf(firebox + SHOVEL, FIREBOX_CAPACITY)
	_fresh_coal = 5.0
	_snd_shovel.play()


func take_coal() -> bool:
	if tender <= 0.0:
		return false
	tender = maxf(tender - SHOVEL, 0.0)
	_snd_shovel.play()
	return true


# ---------------------------------------------------------------- depo

func take_stock(id: String, wanted: int = 1) -> int:
	var got := mini(wanted, count[id])
	count[id] -= got
	show_stock(id)
	return got


## Rafa koyar; sığmayanı geri döndürür.
func add_stock(id: String, amount: int) -> int:
	var room: int = cap(id) - int(count[id])
	var put := clampi(amount, 0, room)
	count[id] += put
	show_stock(id)
	return amount - put


func show_stock(id: String) -> void:
	if not shelf.has(id):      # bar vagonu gelince konur
		return
	var place: Dictionary = shelf[id]
	var label: Label3D = place["label"]
	label.text = "×%d" % count[id]
	label.modulate = (Color(0.97, 0.9, 0.7) if place.has("pale") else Color(0.12, 0.08, 0.05)) if count[id] > 0 else Color(0.85, 0.12, 0.08)
	var models: Array = place["models"]
	for i in models.size():
		models[i].visible = i < count[id]


## Depoda ve tenderde eksik olanlar.
func missing_stock() -> int:
	var total := 0
	for id: String in count:
		total += cap(id) - int(count[id])
	return total


func emergency_brake() -> void:
	regulator = 0.0
	brake = 1.0


func toggle_reverser() -> bool:
	if absf(speed) > 0.2:
		return false
	direction = -direction
	return true


# ---------------------------------------------------------------- güncelleme

func update(delta: float) -> void:
	_time += delta
	_update_physics(delta)
	_place_cars()
	_update_parts(delta)
	_update_power(delta)
	_update_doors(delta)
	_update_effects(delta)


func _update_physics(delta: float) -> void:
	if guest:      # oda sahibinin treni izlenir, arada hızla ilerletilir
		_net_distance = fposmod(_net_distance + speed * delta, track.length)
		var off := wrapf(_net_distance - distance, -track.length / 2.0, track.length / 2.0)
		var step := speed * delta + (off - speed * delta) * minf(delta * 5.0, 1.0) if absf(off) < 25.0 else off
		distance = fposmod(distance + step, track.length)
		_travel += step
		return
	firebox = maxf(firebox - lerpf(BURN_IDLE, BURN_FULL, regulator) * (0.8 if has("kazan") else 1.0) * fuse_saving() * clampf(strain(), 0.85, 1.4) * delta, 0.0)
	# Buhar dengesi: kömür %50–80 arasında basınç yeşilde durur. Fazlası kırmızıya iter, azı çekişi düşürür.
	var heat := clampf(firebox / 45.0, 0.0, 1.0) * 0.79 + clampf((firebox - 45.0) / 45.0, 0.0, 1.0) * 0.12
	var produced := heat * (0.17 + 0.53 * regulator) * (0.9 if door_open else 1.0)
	var used := regulator * (0.27 + 0.13 * clampf(absf(speed) / 20.0, 0.0, 1.0))
	var leak := 0.02 + 0.014 * pressure + 0.07 * leaks()
	if broken["makine"]:
		leak += 0.06
	for id: String in ["boru1", "boru2"]:
		if broken[id]:
			leak += 0.03
	pressure += (produced - used - leak) * delta
	if venting:
		pressure -= VENT_RATE * delta
	pressure = clampf(pressure, 0.0, MAX_PRESSURE)

	var power := clampf((pressure - 1.5) / (SMOOTH - 1.5), 0.0, 1.0) * maxf(0.0, 1.0 - 0.3 * leaks())
	if broken["makine"]:
		power *= 0.4
	if broken["silindir"]:
		power *= 0.6
	var load_share := strain()
	power *= 1.0 + 0.5 * clampf(1.0 - load_share, 0.0, 0.4) if load_share <= 1.0 else maxf(1.0 - 1.6 * (load_share - 1.0), 0.45)
	speed += direction * regulator * power * POWER * grip * delta
	var stopping := 1.8 * grip * (0.5 if broken["fren"] else 1.0) * (1.4 if has("fren") else 1.0)
	var resist := 0.06 + 0.0022 * speed * speed + brake * stopping
	if broken["tampon"] and absf(speed) > 11.0:      # sürtüyor: 40 km/sa üstüne çıkamaz
		resist += 1.2
	if load_share > 1.0:      # çekebileceğinden ağır: güçlükle ilerler
		resist += DRAG * (load_share - 1.0) * clampf(absf(speed) / 4.0, 0.0, 1.0)
	speed = move_toward(speed, 0.0, resist * delta)
	if is_locked():
		speed = 0.0
	if split >= 0:
		_update_tail(delta)
	distance = fposmod(distance + speed * delta, track.length)
	_travel += speed * delta


# ---------------------------------------------------------------- kavrama

## Kavramanın dört cıvatası da gitti: arkadaki vagonlar kopar, iki taraf da kendini frenler.
func split_at(index: int) -> void:
	split = index
	lag = 0.0
	tail_speed = speed
	touching = absf(speed) < 0.2
	regulator = 0.0
	brake = 1.0
	jolt(0.4)
	_snd_clack.play()


## Trenin tamamı sarsılır. force: 0..1
func jolt(force: float) -> void:
	shake = SHAKE_TIME
	shake_force = clampf(force, 0.15, 1.0)


func join() -> void:
	split = -1
	lag = 0.0
	touching = false


func _update_tail(delta: float) -> void:
	tail_speed = move_toward(tail_speed, 0.0, TAIL_BRAKE * delta)
	lag += (speed - tail_speed) * delta
	if lag > 0.3:
		touching = false
	if lag <= 0.0:
		lag = 0.0
		if speed < 0.0:      # geri giderken değdi: dur
			if not touching:
				touching = true
				_snd_clack.play()
				bumped.emit(absf(speed - tail_speed))
			speed = 0.0
			tail_speed = 0.0
			regulator = 0.0
			brake = 1.0


## Kopukluk yüzünden bu geçitten geçilemiyor mu?
func gap_open(index: int) -> bool:
	return (split == index and lag > 0.05) or hanging(index)


## Bu kavramanın arkasındaki vagon hâlâ vinçte mi?
func hanging(index: int) -> bool:
	return index >= 0 and index < joints.size() and (cars[index + 2].has("hang") or cars[index + 1].has("hang") or cars[index + 2].has("slide") or cars[index + 1].has("slide"))


## Trende nerede duruluyor: "loko", "tender", "gecit" (açık), "vagon"
func place_of(s: float) -> String:
	if s < 9.25:
		return "loko"
	if s < float(cars[1]["start"]) + float(cars[1]["length"]):
		return "tender"
	for c in cars:
		if s >= float(c["start"]) and s <= float(c["start"]) + float(c["length"]):
			return "vagon" if c.get("id", "") != "yuk" else "gecit"      # yük vagonunun üstü açık
	return "gecit"


## Kaç cıvata atmış?
func leaks() -> int:
	return bolts.filter(func(b): return b["out"]).size()


func _place_cars() -> void:
	for i in cars.size():
		var c: Dictionary = cars[i]
		var mid: float = distance - (c["start"] + c["length"] / 2.0)
		if split >= 0 and i > int(joints[split]["car"]):
			mid -= lag
		var pivot: float = c["length"] * 0.34
		var front: Vector3 = track.pos_at(mid + pivot)
		var back: Vector3 = track.pos_at(mid - pivot)
		var node: Node3D = c["node"]
		node.transform = Transform3D(Basis.looking_at((front - back).normalized(), Vector3.UP),
				(front + back) / 2.0 + Vector3(0, track.RAIL_TOP, 0))
		if shake > 0.0:      # çarpma: vagonlar sırayla zıplar, yalpalar
			var age := SHAKE_TIME - shake - i * 0.09
			if age > 0.0:
				var force := pow(clampf(shake / SHAKE_TIME, 0.0, 1.0), 1.4) * shake_force
				node.transform = node.transform * Transform3D(Basis.from_euler(Vector3(sin(age * 17.0) * 0.012, 0, sin(age * 13.0 + i) * 0.03) * force),
						Vector3(0, absf(sin(age * 11.0)) * 0.17 * force, 0))
		if c.has("slide"):      # sıra değişirken yerine doğru kayan vagon
			node.transform = node.transform * Transform3D(Basis(), Vector3(0, 0, c["slide"]))
		if c.has("hang"):      # vinçteki vagon
			node.transform = node.transform * Transform3D(Basis.from_euler(Vector3(0, 0, float(c.get("sway", 0.0)))), c["hang"])


## Trenin içindeki (x, öne uzaklık s, yükseklik y) noktasının dünya dönüşümü.
func walker_transform(x: float, s: float, y: float) -> Transform3D:
	if s < -2.0 or s > total_length + lag + 2.0:      # trenin ilerisi ve gerisi: ray kıvrılıyorsa ona uyulur
		var on_rail: Transform3D = track.transform_at(distance - s)
		on_rail = on_rail * Transform3D(Basis(), Vector3(x, y + track.RAIL_TOP, 0))
		var past := -2.0 - s if s < -2.0 else s - total_length - lag - 2.0
		return on_rail if past > 8.0 else _on_train(x, s, y).interpolate_with(on_rail, past / 8.0)
	return _on_train(x, s, y)


func _on_train(x: float, s: float, y: float) -> Transform3D:
	for i in cars.size() - 1:
		var a: float = cars[i]["start"] + cars[i]["length"] - 0.3
		var b: float = cars[i + 1]["start"] + 0.3
		if s >= a and s <= b:
			if (split >= 0 and int(joints[split]["car"]) == i and lag > 0.05) or cars[i + 1].has("hang"):
				return _point_on_car(i if s < (a + b) / 2.0 else i + 1, x, s, y)
			return _point_on_car(i, x, s, y).interpolate_with(_point_on_car(i + 1, x, s, y), (s - a) / (b - a))
	var index := 0
	for i in cars.size():
		if s >= float(cars[i]["start"]) - 0.25 and not cars[i].has("hang"):
			index = i
	return _point_on_car(index, x, s, y)


func _point_on_car(i: int, x: float, s: float, y: float) -> Transform3D:
	var c: Dictionary = cars[i]
	var node: Node3D = c["node"]
	return node.transform * Transform3D(Basis(), Vector3(x, y, s - (c["start"] + c["length"] / 2.0)))


func _update_parts(delta: float) -> void:
	for w in wheels:
		var node: Node3D = w["node"]
		node.rotation.x = -fposmod(_travel / float(w["radius"]), TAU)

	var angle := -fposmod(_travel / Loko.WHEEL, TAU)
	for rod in rods:
		Loko.move(rod, angle)

	var heat := clampf(firebox / 20.0, 0.0, 1.0)
	var flicker := 0.85 + 0.1 * sin(_time * 13.0) + 0.05 * sin(_time * 31.0)
	fire_mat.emission_energy_multiplier = heat * 1.6 * flicker
	fire_mat.albedo_color = Color(0.03, 0.02, 0.02).lerp(Color(1.0, 0.42, 0.06), heat)
	ember_mat.emission_energy_multiplier = heat * 2.4 * flicker
	embers.visible = firebox > 0.3
	fire_light.light_energy = heat * flicker * (1.6 if door_open else 0.25)
	fire_door.rotation.y = move_toward(fire_door.rotation.y, -1.9 if door_open else 0.0, delta * 6.0)

	needle.rotation.z = lerpf(2.35, -2.35, pressure / MAX_PRESSURE)
	fire_needle.rotation.z = lerpf(fire_needle.rotation.z, lerpf(2.2, -2.2, coal_share()), minf(delta * 5.0, 1.0))
	speed_needle.rotation.z = lerp_angle(speed_needle.rotation.z, lerpf(2.35, -2.35, clampf(absf(speed) * 3.6 / 100.0, 0.0, 1.0)), minf(delta * 6.0, 1.0))
	_update_fault_lamps()
	reg_lever.rotation.x = lerpf(-0.1, 0.85, regulator)
	brake_lever.rotation.x = lerpf(-0.35, 0.5, brake)
	rev_lever.rotation.x = move_toward(rev_lever.rotation.x, -0.36 if direction > 0 else 0.36, delta * 2.0)
	whistle_handle.position.y = Builder.FLOOR + (1.75 if whistling else 1.85)
	if venting:
		valve_wheel.rotation.z += delta * 5.0
	# Kömür azaldıkça yığın alçalır ve parçalar tek tek eksilir
	var share := tender / tender_cap()
	coal_pile.scale.y = 0.25 + 0.75 * share * (1.35 if has("tender") else 1.0)
	coal_pile.visible = tender > 0.5
	(coal_pile.get_child(0) as MultiMeshInstance3D).multimesh.visible_instance_count = int(ceil(420.0 * sqrt(share)))

	# Kavrama cıvataları: gevşeyen titrer, düşen görünmez
	for joint: Dictionary in joints:
		for bolt: Dictionary in joint["bolts"]:
			var node: Node3D = bolt["node"]
			node.visible = bolt["state"] < 2
			bolt["mark"].visible = bolt["state"] > 0
			if bolt["state"] == 1:
				var rattle := clampf(absf(speed) / 8.0, 0.2, 1.0)
				node.position = bolt["home"] + Vector3(0, 0.045 + 0.012 * rattle * sin(_time * 37.0), 0)
				node.rotation.z = 0.16 * rattle * sin(_time * 23.0)
			else:
				node.position = bolt["home"]
				node.rotation.z = 0.0

	fridge_label.text = "%d°" % roundi(lerpf(-6.0, 14.0, fridge_heat))
	fridge_label.modulate = Color(0.5, 0.85, 1.0).lerp(Color(1.0, 0.3, 0.2), fridge_heat)
	Passenger.train_rock = clampf(absf(speed) / 15.0, 0.0, 1.0)


## Basınç saatinin üstündeki lambalar: [ad, yazı]. Arıza olunca o lamba kırmızı yanar.
const FAULTS := [["fener", "FENER"], ["makine", "MAKİNE"], ["silindir", "SİLİNDİR"], ["tampon", "TAMPON"], ["fren", "FREN"],
		["jenerator", "JENERATÖR"], ["kazan", "KAZAN"], ["boru1", "BORU 1"], ["boru2", "BORU 2"], ["k0", "KAVR. 1"],
		["k1", "KAVR. 2"], ["k2", "KAVR. 3"], ["k3", "KAVR. 4"], ["k4", "KAVR. 5"], ["mutfak", "MUTFAK"], ["cam", "CAMLAR"], ["k5", "KAVR. 6"], ["k6", "KAVR. 7"], ["k7", "KAVR. 8"], ["k8", "KAVR. 9"], ["atik", "ATIK"], ["su", "SU"]]


func has_fault(id: String) -> bool:
	match id:
		"kazan":
			return leaks() > 0
		"mutfak":
			return kitchen_fault
		"atik":
			return waste_full
		"su":
			return water_low
		"cam":
			return panes.any(func(p): return p["state"] == 1)
		"k0", "k1", "k2", "k3", "k4", "k5", "k6", "k7", "k8":
			var index := int(id.substr(1))
			return index < joints.size() and (split == index or joints[index]["bolts"].any(func(b): return b["state"] > 0))
	return broken[id]


func _update_fault_lamps() -> void:
	for id: String in fault_lamps:
		var m: StandardMaterial3D = fault_lamps[id]
		var on := has_fault(id)
		m.albedo_color = Color(1.0, 0.0, 0.0) if on else Color(0.2, 0.03, 0.03)
		m.emission_energy_multiplier = 1.5 + 0.35 * sin(_time * 6.0) if on else 0.0


# ---------------------------------------------------------------- efektler

func _particles(parent: Node3D, pos: Vector3, amount: int, lifetime: float, color: Color, radius: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 8
	m.rings = 4
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA     # burnunun dibindeki buhar ekranı kapatmasın
	mat.distance_fade_min_distance = 0.6
	mat.distance_fade_max_distance = 2.4
	m.material = mat
	p.mesh = m
	p.direction = Vector3.UP
	p.spread = 14.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0.7, 0.6, 0.3)
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 2.8))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.75))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	p.color = color
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


func _make_effects() -> void:
	var loco: Node3D = cars[0]["node"]
	_smoke = _particles(loco, Vector3(0, Builder.FLOOR + 3.3, -3.6), 70, 4.0, Color(0.55, 0.55, 0.57), 0.35)
	_vent = _particles(loco, Vector3(0, Builder.FLOOR + 2.9, -1.95), 30, 1.2, Color(1, 1, 1, 0.8), 0.12)
	_whistle_steam = _particles(loco, Vector3(0, Builder.FLOOR + 2.65, 1.35), 40, 0.9, Color(1, 1, 1), 0.14)
	_whistle_steam.initial_velocity_max = 6.0
	_fault_steam = _particles(loco, Vector3(-1.2, Builder.FLOOR + 1.1, -2.1), 40, 0.7, Color(1, 1, 1, 0.5), 0.06)
	_fault_steam.direction = Vector3(-1, 0.6, 0)
	for side: float in [-1.0, 1.0]:
		var p := _particles(loco, Vector3(1.4 * side, 0.3, -4.2), 30, 1.1, Color(0.95, 0.95, 0.97, 0.7), 0.14)
		p.direction = Vector3(side, 0.1, 0.0)
		p.gravity = Vector3(0, 0.5, 0)
		_cyl_steam.append(p)
	for bolt: Dictionary in bolts:
		var jet := _particles(loco, bolt["node"].position, 22, 0.55, Color(1, 1, 1, 0.55), 0.04)
		jet.local_coords = true
		jet.direction = Vector3(signf(bolt["node"].position.x), 0.5, 0)
		jet.initial_velocity_min = 1.5
		jet.initial_velocity_max = 2.4
		jet.gravity = Vector3(0, 0.8, 0)
		bolt["steam"] = jet
	for id: String in spots:
		var node: Node3D = spots[id]["node"]
		var puff := _particles(node, Vector3.ZERO, 14, 0.8, Color(0.75, 0.75, 0.78, 0.45), 0.05)
		puff.local_coords = true
		puff.gravity = Vector3(0, 0.6, 0)
		puff.initial_velocity_min = 0.3
		puff.initial_velocity_max = 0.8
		spots[id]["steam"] = puff
	_snd_clack = Sfx.player(self, Sfx.clack(), -10.0)
	_snd_shovel = Sfx.player(self, Sfx.noise_burst(0.45, 8.0, 0.55, 0.8), -6.0)
	_snd_crash = Sfx.player(self, Sfx.file("carpma"), -1.0)
	_snd_vent = Sfx.player(self, Sfx.file("buhar", true), -80.0, "Lokomotif")
	_snd_puff = Sfx.player(self, Sfx.file("buhar_ufleme"), -80.0, "Lokomotif")
	for side: float in [-1.0, 1.0]:      # dururken tekerlerin arasından üflenen buhar
		for z: float in [-3.4, -1.0]:
			var p := _particles(loco, Vector3(1.2 * side, 0.45, z), 26, 1.6, Color(0.96, 0.97, 1.0, 0.8), 0.2)
			p.direction = Vector3(side, 0.12, -0.2)
			p.spread = 22.0
			p.gravity = Vector3(0, 0.7, 0)
			p.initial_velocity_min = 2.2
			p.initial_velocity_max = 4.2
			_puff_steam.append(p)
	_snd_open = Sfx.player(self, Sfx.file("kapi_ac"), DOOR_DB)
	_snd_close = Sfx.player(self, Sfx.file("kapi_kapat"), DOOR_DB)


## Dinleyenin lokomotife uzaklığına göre ses payı (0..1).
func _near_loco() -> float:
	return clampf(1.0 - (listener_s - 9.0) / 65.0, 0.12, 1.0)


## Vana açıkken tıslayan buhar; tren dururken arada bir üfleme (önce durur durmaz).
func _update_steam(delta: float) -> void:
	_vent_level = move_toward(_vent_level, 1.0 if _vent.emitting and pressure > 0.6 else 0.0, delta * (9.0 if _vent.emitting else 4.0))
	if _vent_level > 0.01:
		_snd_vent.volume_db = linear_to_db(_vent_level * _near_loco()) - 5.0
		if not _snd_vent.playing:
			_snd_vent.play()
	elif _snd_vent.playing:
		_snd_vent.stop()
	if absf(speed) > 0.4:
		_puff_in = PUFF_FIRST
	elif pressure > 2.0:
		_puff_in -= delta
		if _puff_in <= 0.0:
			_puff_in = _rng.randf_range(PUFF_EVERY.x, PUFF_EVERY.y)
			_puff = 1.1
			_snd_puff.volume_db = linear_to_db(_near_loco()) - 6.0
			_snd_puff.pitch_scale = _rng.randf_range(0.88, 1.08)
			_snd_puff.play()
	_puff = maxf(_puff - delta, 0.0)
	for p: CPUParticles3D in _puff_steam:
		p.emitting = _puff > 0.0


func _update_effects(delta: float) -> void:
	_fresh_coal = maxf(_fresh_coal - delta, 0.0)
	_smoke.emitting = firebox > 0.5
	_smoke.color = Color(0.14, 0.13, 0.13) if _fresh_coal > 0.0 else Color(0.6, 0.6, 0.63)
	_smoke.speed_scale = 1.0 + regulator * 0.6
	_vent.emitting = venting or pressure >= RED_LINE + 0.5
	_fault_steam.emitting = broken["makine"]
	for bolt: Dictionary in bolts:
		bolt["steam"].emitting = bolt["out"] and pressure > 0.5
		bolt["node"].visible = not bolt["out"]
	for id: String in spots:
		spots[id]["steam"].emitting = broken[id]
		spots[id]["label"].visible = broken[id]
	shake = maxf(shake - delta, 0.0)
	_whistle_steam.emitting = whistling and pressure > 1.0
	_update_steam(delta)
	for p in _cyl_steam:
		p.emitting = regulator > 0.05 and absf(speed) < 5.0 and pressure > 3.0


# ---------------------------------------------------------------- internet

## Her pakette giden, sürekli değişen değerler.
func net_fast() -> Array:
	return [distance, snappedf(speed, 0.001), snappedf(lag, 0.01), snappedf(tail_speed, 0.01), snappedf(regulator, 0.01),
			snappedf(brake, 0.01), snappedf(pressure, 0.01), snappedf(firebox, 0.01), snappedf(tender, 0.1)]


func net_fast_apply(s: Array) -> void:
	_net_distance = s[0]
	speed = s[1]
	lag = s[2]
	tail_speed = s[3]
	regulator = s[4]
	brake = s[5]
	pressure = s[6]
	if s[7] > firebox + 1.0:
		_fresh_coal = 5.0
	firebox = s[7]
	tender = s[8]


## Yalnız değişince giden durum.
func net_state() -> Dictionary:
	return {"owned": owned.duplicate(), "wagons": _by_age().map(func(c): return [c["id"], c.has("hang")]), "order": order(), "yard": yard, "fuses": fuses.duplicate(), "broken": broken.duplicate(), "count": count.duplicate(),
			"bolts": bolts.map(func(b): return b["out"]), "doors": doors.map(func(d): return d["open"]), "sides": side_doors.map(func(d): return d["open"]), "trays": trays.duplicate(), "shovels": shovels,
			"joints": joints.map(func(j): return j["bolts"].map(func(b): return b["state"])),
			"platform": platform_doors_open, "dock": docked, "split": split, "touching": touching, "door": door_open, "vent": venting,
			"whistle": whistling, "dir": direction, "held": held, "panes": panes.map(func(p): return p["state"]),
			"holes": holes.duplicate(), "cargo": cargo.duplicate(), "heat": snappedf(fridge_heat, 0.02), "shake": shake_force if shake > 0.0 else 0.0}


func net_apply(s: Dictionary) -> void:
	for entry: Array in s["wagons"]:      # önce vagonlar: gerisi onların kapılarını, camlarını sayar
		var index := attach_wagon(entry[0])
		if entry[1] and not cars[index].has("hang"):
			cars[index]["hang"] = Vector3(-14.0, 0.0, 0.0)
		elif not entry[1]:
			cars[index].erase("hang")
	arrange(s["order"])
	yard = s["yard"]
	if owned != s["owned"]:
		owned = s["owned"].duplicate()
		refresh_kit()
	for id: String in s["fuses"]:
		fuses[id] = s["fuses"][id]
	for id: String in s["broken"]:
		broken[id] = s["broken"][id]
	for id: String in s["count"]:
		if count[id] != s["count"][id]:
			count[id] = s["count"][id]
			show_stock(id)
	for i in bolts.size():
		bolts[i]["out"] = s["bolts"][i]
	for i in doors.size():
		doors[i]["open"] = s["doors"][i]
	for i in side_doors.size():
		side_doors[i]["open"] = s["sides"][i]
	for i: int in trays.keys():
		if not s["trays"].has(i):
			set_tray(i, "")
	for i: int in s["trays"]:
		if trays.get(i, []) != s["trays"][i]:
			set_tray(i, s["trays"][i][0], s["trays"][i][1])
	shovels = s["shovels"]
	show_shovels()
	for i in joints.size():
		for k in 4:
			joints[i]["bolts"][k]["state"] = s["joints"][i][k]
	if s["platform"] != platform_doors_open:
		distance = _net_distance if _net_distance > 0.0 else distance
		set_platform_doors(s["platform"])
	if s["dock"] != docked:
		distance = _net_distance if _net_distance > 0.0 else distance
		dock(s["dock"])
	split = s["split"]
	touching = s["touching"]
	door_open = s["door"]
	venting = s["vent"]
	whistling = s["whistle"]
	direction = s["dir"]
	held = s["held"]
	fridge_heat = s["heat"]
	if s["cargo"] != cargo:
		set_cargo(s["cargo"])
	for i in panes.size():
		set_pane(i, s["panes"][i])
	for i in range(holes.size(), s["holes"].size()):
		add_hole(s["holes"][i][0], s["holes"][i][1])
	if s["shake"] > 0.0 and not _shaking:
		jolt(s["shake"])
	_shaking = s["shake"] > 0.0
