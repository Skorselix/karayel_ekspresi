extends RefCounted
## Oyunun kalıcı durumu: gün, kese, aile. Her günün başında kaydedilir.

const Data = preload("res://scripts/data.gd")

const SAVE_PATH := "user://kayit.cfg"

const INFLATION := 0.05       # her gün pahalılık artışı
const START_MONEY := 15

## Zorluk: [ad, kalkışta dolu koltuk payı, kime göre]. Siparişler her zorlukta aynıdır (orders.gd).
## Hesap: bir ayakta (yol 355 sn + bekleme 80 sn) kömür, sürüş, yol olayı, tamir ve siparişler toplam 350 sn kadar iş tutar.
## Bir evrak yürümesiyle 18–25 sn. Artan süreye 2 kişi 16–22, 3 kişi 30–42, 4 kişi 45 ve üstü evrak sığdırır.
const LEVELS := [
	["Kolay", 0.2, "Tek başına oynayana göre. 10 kadar yolcu."],
	["Normal", 0.4, "2 kişiye göre. 20 kadar yolcu."],
	["Zor", 0.6, "3 kişiye göre. 30 kadar yolcu."],
	["Hardcore", 0.86, "4 ve daha kalabalık ekibe göre. 40'tan fazla yolcu."],
]
const NORMAL := 1

const WISHES := {
	"emine": [["Entarilik kumaş", 12], ["Sabun ve kına", 6]],
	"elif": [["Okul defteri ve kalem", 6], ["Kışlık yün çorap", 7]],
	"zehra": [["Bez bebek", 9], ["Horoz şekeri", 3]],
	"hatice": [["Romatizma merhemi", 9], ["Tütün", 5]],
}

var day := 1
var level := NORMAL            # LEVELS sırası
var money := START_MONEY
var family: Array = []
var hunger := 0
var cold := 0
var rent_missed := 0
var caught_total := 0
var slipped_yesterday := 0
var caught_yesterday := 0
var quota_missed := 0         # kota kaç sefer dolmadı (üçüncüde işten atılırsın)
var quota_short := 0          # dünkü eksik (0: kota tamamdı)
var seen: Array = []          # çıkmış hikâyeler ve rüşvetler (hepsi bitince baştan)
var favors: Array = []        # ilerde dokunacak iyilikler [kimlik, gün]
var bribe_warned := 0         # kaç rüşvet ihtarı var
var order: Array = []         # vagonların sırası (boşsa alınış sırası)
var motor := 1                # kaydın türü (ağırlık hesabı olan sürüm)
var cash := 0                 # trenin kasasında biriken (kota düştükten sonra)
var owned: Array = []         # Cer Atölyesi'nden alınanlar


func _init() -> void:
	new_game()


func new_game() -> void:
	day = 1
	money = START_MONEY
	hunger = 0
	cold = 0
	rent_missed = 0
	caught_total = 0
	slipped_yesterday = 0
	caught_yesterday = 0
	quota_missed = 0
	quota_short = 0
	cash = 0
	owned = []
	seen = []
	order = []
	favors = []
	bribe_warned = 0
	family = [
		{"id": "emine", "name": "Emine", "role": "karın", "sick": 0},
		{"id": "elif", "name": "Elif", "role": "büyük kızın", "sick": 0},
		{"id": "zehra", "name": "Zehra", "role": "küçük kızın", "sick": 0},
		{"id": "hatice", "name": "Hatice Hanım", "role": "kayınvaliden", "sick": 0},
	]


const KEYS := ["day", "money", "family", "hunger", "cold", "rent_missed", "caught_total", "slipped_yesterday", "caught_yesterday", "cash", "owned", "quota_missed", "quota_short", "level", "seen", "favors", "bribe_warned", "order"]


## Evin durumu: arkadaşların ekranına gider.
func pack() -> Dictionary:
	var out := {}
	for key: String in KEYS:
		out[key] = get(key)
	return out


func unpack(data: Dictionary) -> void:
	for key: String in KEYS:
		if data.has(key):
			set(key, data[key])


func save_game() -> void:
	var cfg := ConfigFile.new()
	for key in KEYS:
		cfg.set_value("oyun", key, get(key))
	cfg.set_value("oyun", "motor", 1)
	cfg.save(SAVE_PATH)


func load_game() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	for key in cfg.get_section_keys("oyun"):
		set(key, cfg.get_value("oyun", key))
	if not cfg.has_section_key("oyun", "motor"):      # ağırlık ve elektrik hesabından önceki kayıt: lokomotif güçlendirilmiş gelsin
		var gift: Array = ["dinamo"] if owned.any(func(id): return id in ["buzdolabi", "doner", "vip"]) else []
		if owned.has("zirh") or owned.has("tender") or owned.has("vip"):
			gift.append("kazan")
		if owned.has("vip"):
			gift.append_array(["dinamo2", "ikiz"])
		for id: String in gift:
			if not owned.has(id):
				owned.append(id)
	if owned.has("yatak") and not owned.has("otel"):      # yataklı katı önceden alana otel vagonu, belgesi ve çekecek makine hediye
		for id: String in ["belge", "otel", "kazan", "ikiz", "dingil", "kompund", "dinamo", "dinamo2"]:
			if not owned.has(id):
				owned.append(id)
	return true


func fill() -> float:
	return LEVELS[clampi(level, 0, LEVELS.size() - 1)][1]


## Oyun içinde değiştirilen zorluk günün başındaki kayda da işlenir.
func change_level(to: int) -> void:
	level = to
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		cfg.set_value("oyun", "level", level)
		cfg.save(SAVE_PATH)


func saved_day() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 0
	return cfg.get_value("oyun", "day", 0)


func erase_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


## Maaş yalnız temel giderlere yeter: kira + erzak + yakacak + fatura.
## İlaç, istekler ve cezalar satışlardan ve ikramiyelerden çıkar.
func salary() -> int:
	var total := 0
	for item: Dictionary in expenses(Data.DAYS[clampi(day - 1, 0, Data.DAYS.size() - 1)]["date"][1]):
		if item["kind"] in ["kira", "yiyecek", "yakacak", "fatura"]:
			total += item["cost"]
	return total


## Bu akşamın masrafları. {id, label, cost, kind, member}
func expenses(month: int) -> Array:
	var k := 1.0 + INFLATION * (day - 1)
	var winter := 1.4 if month in [12, 1, 2, 3] else 1.0
	var list: Array = [
		{"id": "kira", "label": "Kira", "cost": roundi(22 * k), "kind": "kira"},
		{"id": "yiyecek", "label": "Ekmek ve erzak (5 kişilik)", "cost": roundi(24 * k), "kind": "yiyecek"},
		{"id": "yakacak", "label": "Odun ve kömür", "cost": roundi(9 * k * winter), "kind": "yakacak"},
		{"id": "fatura", "label": "Su parası ve gaz yağı", "cost": roundi(6 * k), "kind": "fatura"},
	]
	for person in family:
		if person["sick"] > 0:
			list.append({"id": "ilac_" + person["id"], "label": "İlaç: %s hasta (%d. gün)" % [person["name"], person["sick"]],
					"cost": roundi(12 * k), "kind": "ilac", "member": person["id"]})
	var who: Dictionary = family[(day - 1) % family.size()]
	var wish: Array = WISHES[who["id"]][(day - 1) / family.size() % 2]
	list.append({"id": "istek", "label": "%s (%s istedi)" % [wish[0], who["name"]],
			"cost": roundi(wish[1] * k), "kind": "istek", "member": who["id"]})
	return list


## Ödenenlere göre aileyi günceller. {lines: Array, over: String}
func sleep(list: Array, paid: Array, rng: RandomNumberGenerator) -> Dictionary:
	var lines: Array = []
	for item: Dictionary in list:
		var ok := paid.has(item["id"])
		if ok:
			money -= item["cost"]
		match item["kind"]:
			"kira":
				rent_missed = 0 if ok else rent_missed + 1
				if not ok:
					lines.append("Kira ödenmedi. Ev sahibi kapıya dayandı. (%d/3)" % rent_missed)
			"yiyecek":
				hunger = 0 if ok else hunger + 1
				if not ok:
					lines.append("Evde ekmek kalmadı. Çocuklar aç yattı.")
			"yakacak":
				cold = 0 if ok else cold + 1
				if not ok:
					lines.append("Soba yanmadı. Ev buz gibiydi.")
			"fatura":
				if not ok:
					lines.append("Gaz yağı alınamadı; akşamı karanlıkta geçirdiniz.")
			"ilac":
				for person in family:
					if person["id"] == item["member"]:
						if ok:
							person["sick"] = 0
							lines.append("%s ilacını içti, iyileşiyor." % person["name"])
						else:
							person["sick"] += 1
							lines.append("%s ilaçsız kaldı, hastalığı ağırlaşıyor." % person["name"])
			"istek":
				if ok:
					lines.append("İstek alındı; evde yüzler güldü.")

	# Yeni hastalık
	var chance := 0.1 + (0.35 if cold > 0 else 0.0) + (0.25 if hunger > 0 else 0.0)
	if rng.randf() < chance:
		var healthy: Array = family.filter(func(p): return p["sick"] == 0)
		if not healthy.is_empty():
			var person: Dictionary = healthy[rng.randi() % healthy.size()]
			person["sick"] = 1
			lines.append("%s gece ateşlendi." % person["name"])

	var over := ""
	if hunger >= 3:
		over = "Ailen üç gündür aç. Emine kızları ve annesini alıp köye döndü."
	elif rent_missed >= 3:
		over = "Ev sahibi eşyalarınızı sokağa koydu. Ailen dağıldı."
	else:
		for person in family:
			if person["sick"] >= 4:
				over = "%s ilaçsızlıktan ağırlaştı, hastaneye kaldırıldı. Artık çalışacak gücün kalmadı." % person["name"]
	return {"lines": lines, "over": over}
