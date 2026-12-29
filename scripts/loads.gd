extends RefCounted
## Trenin hesabı: her vagonun ağırlığı (ton) ve elektriği (kW), lokomotifin çekişi ve dinamosu.
## Başlangıçtaki tren ikisinde de tam sınırdadır. Sayıları buradan değiştirebilirsin.

const PULL := 76                 # lokomotifin ağırlaşmadan çektiği yük (ton)
const PULL_MORE := {"kazan": 18, "ikiz": 22, "dingil": 26, "kompund": 28}      # yükseltmelerin kattığı çekiş
const POWER := 18                # dinamonun ürettiği (kW), ocak %50'nin üstündeyken
const POWER_MORE := {"dinamo": 8, "dinamo2": 12}

## Vagonların boş ağırlığı ve sigortası.
const TENDER := 12
const WEIGHT := {"v1": 14, "v2": 14, "valiz": 10, "personel": 14, "depo": 12, "vip": 18, "bar": 16, "yuk": 8, "otel": 14}
const FUSE_OF := {"vip": "v3", "bar": "v4", "otel": "v5"}
const NAME := {"v1": "1. yolcu vagonu", "v2": "2. yolcu vagonu", "valiz": "Valiz vagonu", "personel": "Mutfak vagonu", "depo": "Depo vagonu",
		"vip": "VIP salonu", "bar": "Bar vagonu", "yuk": "Yük vagonu", "otel": "Otel vagonu"}
const WEIGHT_MORE := {"tender": 4, "zirh": 6, "yatak": 7, "ust1": 6, "ust2": 6}      # trene ağırlık ekleyen yükseltmeler
## Sigortaların çektiği elektrik.
const KW := {"fener": 3, "silecek": 1, "kabin": 2, "v1": 3, "v2": 3, "valiz": 1, "personel": 4, "depo": 1, "v3": 5, "v4": 5, "v5": 2}
const KW_MORE := {"buzdolabi": 2, "doner": 2, "yatak": 2, "ust1": 1, "ust2": 1}      # sonradan takılanlar
const KW_AT := {"buzdolabi": "personel", "doner": "personel", "yatak": "v5", "ust1": "v1", "ust2": "v2"}      # hangi sigortaya bağlılar
const WAGON_FUSES := ["v1", "v2", "valiz", "personel", "depo", "v3", "v4", "v5"]


static func _more(owned: Array, table: Dictionary) -> int:
	var total := 0
	for id: String in table:
		if owned.has(id):
			total += int(table[id])
	return total


static func pull(owned: Array) -> int:
	return PULL + _more(owned, PULL_MORE)


static func power(owned: Array) -> int:
	return POWER + _more(owned, POWER_MORE)


## Bir sigortanın çektiği kW.
static func kw(fuse: String, owned: Array) -> int:
	var total := int(KW[fuse])
	for id: String in KW_MORE:
		if KW_AT[id] == fuse and owned.has(id):
			total += int(KW_MORE[id])
	return total


## Defterdeki ağırlık satırları: [ad, ton]. wagons: takılı vagonların kimlikleri, cargo: yükün ağırlığı.
static func weights(owned: Array, wagons: Array, cargo: int) -> Array:
	var list: Array = [["Kömür vagonu", TENDER + (int(WEIGHT_MORE["tender"]) if owned.has("tender") else 0)]]
	for id: String in ["v1", "v2", "valiz", "personel", "depo"] + wagons:
		list.append([NAME[id], WEIGHT[id]])
	if owned.has("zirh"):
		list.append(["Çelik levhalar", WEIGHT_MORE["zirh"]])
	for id: String in ["ust1", "ust2", "yatak"]:
		if owned.has(id):
			list.append([{"ust1": "1. vagonun üst katı", "ust2": "2. vagonun üst katı", "yatak": "Otelin ikinci katı"}[id], WEIGHT_MORE[id]])
	if cargo > 0:
		list.append(["Yük", cargo])
	return list


static func total(list: Array) -> int:
	return list.reduce(func(sum, line): return sum + int(line[1]), 0)


## Katalogdaki kısa bilgi: bu alınca ne artar, ne eksilir?
static func effect(id: String) -> String:
	var parts := PackedStringArray()
	if PULL_MORE.has(id):
		parts.append("+%d ton çekiş" % PULL_MORE[id])
	if POWER_MORE.has(id):
		parts.append("+%d kW elektrik" % POWER_MORE[id])
	if WEIGHT.has(id):
		parts.append("%d ton çekiş ister" % WEIGHT[id])
	if WEIGHT_MORE.has(id):
		parts.append("%d ton ağırlık" % WEIGHT_MORE[id])
	if FUSE_OF.has(id):
		parts.append("%d kW yer" % KW[FUSE_OF[id]])
	if KW_MORE.has(id):
		parts.append("%d kW yer" % KW_MORE[id])
	return "   ".join(parts)
