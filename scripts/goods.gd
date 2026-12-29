extends RefCounted
## Depo vagonundaki ürünler. Yeni ürün eklemek için ITEMS'a ve make()'e ekle.

const U = preload("res://scripts/util.gd")

## cook: pişme süresi (sn). Bunlar depoda çiğ durur, personel vagonunda pişer.
const ITEMS := {
	"cay": {"name": "Çay", "low": "çay", "price": 4, "cook": 10.0, "doing": "çay demleniyor", "pot": "demlik"},
	"kahve": {"name": "Kahve", "low": "kahve", "price": 7, "cook": 6.0, "doing": "kahve kaynıyor", "pot": "cezve"},
	"simit": {"name": "Simit", "low": "simit", "price": 6, "cook": 12.0, "doing": "simit pişiyor", "pot": "simit"},
	"tost": {"name": "Tost", "low": "tost", "price": 10, "cook": 6.0, "doing": "tost kızarıyor", "pot": "tost"},
	"su": {"name": "Su", "low": "su", "price": 1},
	"gazete": {"name": "Gazete", "low": "gazete", "price": 2},
	"battaniye": {"name": "Battaniye", "low": "battaniye", "price": 5},
	"yastik": {"name": "Yastık", "low": "yastık", "price": 4},
	"ham_cay": {"name": "Kuru çay", "low": "kuru çay"},
	"ham_kahve": {"name": "Çekilmiş kahve", "low": "çekilmiş kahve"},
	"ham_simit": {"name": "Simit hamuru", "low": "simit hamuru"},
	"ham_tost": {"name": "Ekmek ve kaşar", "low": "ekmek ve kaşar"},
	"hamburger": {"name": "Hamburger", "low": "hamburger", "price": 15, "made": true},
	"kofte": {"name": "Izgara köfte", "low": "ızgara köfte", "price": 9, "cook": 7.0, "doing": "köfte cızırdıyor", "pot": "kofte_ham", "flip": true},
	"doner": {"name": "Döner", "low": "döner", "price": 13, "made": true, "cook": 11.0, "doing": "döner dönüyor", "pot": "doner_4"},
	"ham_doner": {"name": "Döner eti", "low": "döner eti"},
	"kebap": {"name": "Şiş kebap", "low": "şiş kebap", "price": 17, "cook": 6.5, "doing": "kebap cızırdıyor", "pot": "kebap_ham", "flip": true},
	"ham_kebap": {"name": "Çiğ şiş", "low": "çiğ şiş"},
	"kuru": {"name": "Kuru baklava", "low": "kuru baklava", "cook": 10.0, "doing": "baklava kızarıyor", "pot": "kuru"},
	"ham_kuru": {"name": "Baklava tepsisi", "low": "çiğ baklava tepsisi"},
	"baklava": {"name": "Baklava", "low": "baklava", "price": 14, "made": true, "raw": "kuru", "cook": 5.0, "doing": "şerbetini çekiyor", "pot": "kuru"},
	"sutlac": {"name": "Sütlaç", "low": "sütlaç", "price": 11, "cook": 8.0, "doing": "sütlaç kaynıyor", "pot": "sutlac_pot"},
	"ham_sutlac": {"name": "Süt ve pirinç", "low": "süt ve pirinç"},
	"havyar": {"name": "Havyar", "low": "havyar", "price": 26},
	"cikolata": {"name": "Çikolata kutusu", "low": "çikolata kutusu", "price": 15},
	"puro": {"name": "Puro", "low": "puro", "price": 13},
	"k_raki": {"name": "Rakı", "low": "rakı", "price": 14, "drink": true},
	"k_konyak": {"name": "Konyak", "low": "konyak", "price": 17, "drink": true},
	"k_sampanya": {"name": "Şampanya", "low": "şampanya", "price": 22, "drink": true},
	"k_martini": {"name": "Martini", "low": "martini", "price": 20, "drink": true},
	"k_manhattan": {"name": "Manhattan", "low": "manhattan", "price": 22, "drink": true},
	"k_cinfiz": {"name": "Cin fiz", "low": "cin fiz", "price": 19, "drink": true},
	"k_kokteyl": {"name": "Şampanya kokteyli", "low": "şampanya kokteyli", "price": 27, "drink": true},
	"s_raki": {"name": "Rakı şişesi", "low": "rakı"},
	"s_konyak": {"name": "Konyak şişesi", "low": "konyak"},
	"s_viski": {"name": "Viski şişesi", "low": "viski"},
	"s_cin": {"name": "Cin şişesi", "low": "cin"},
	"s_vermut": {"name": "Vermut şişesi", "low": "vermut"},
	"s_sampanya": {"name": "Şampanya şişesi", "low": "şampanya"},
	"s_limon": {"name": "Limon", "low": "limon"},
	"ordek": {"name": "Fırında ördek", "low": "fırında ördek", "price": 18, "cook": 14.0, "doing": "ördek kızarıyor", "pot": "ordek_ham"},
	"ham_ordek": {"name": "Çiğ ördek", "low": "çiğ ördek"},
	"k_sarap": {"name": "Kırmızı şarap", "low": "kırmızı şarap", "price": 9},
	"ham_kofte": {"name": "Köfte", "low": "köfte"},
	"ekmek": {"name": "Hamburger ekmeği", "low": "hamburger ekmeği"},
	"somun": {"name": "Somun ekmek", "low": "somun ekmek"},
	"tahta": {"name": "Tahta", "low": "tahta"},
	"civata": {"name": "Cıvata", "low": "cıvata"},
	"ampul": {"name": "Fener ampulü", "low": "fener ampulü"},
	"parca": {"name": "Yedek parça", "low": "yedek parça"},
	"ilkyardim": {"name": "İlk yardım", "low": "ilk yardım çantası"},
	"sarjor": {"name": "Şarjör", "low": "şarjör"},
}

## Depo rafları: [ürün, en çok kaç tane, güne kaçla başlar]. Üst üste 3 raf, 4 sütun.
const SHELVES := [
	["ham_cay", 6, 5], ["su", 5, 4], ["civata", 10, 8],
	["ham_kahve", 6, 5], ["gazete", 5, 4], ["ampul", 2, 2],
	["ham_simit", 6, 5], ["battaniye", 4, 3], ["parca", 6, 5],
	["ekmek", 6, 4], ["yastik", 4, 3], ["ilkyardim", 6, 5],
	["sarjor", 6, 5], ["tahta", 8, 6],      # raflara sığmaz: tezgâhta ve sağdaki sehpada durur
	["ham_tost", 6, 5],      # buzdolabı alınana kadar tel dolapta (en çok TOST_SMALL)
	# Bundan sonrası Cer Atölyesi'nden alınan şeylerle açılır (NEEDS)
	["ham_kofte", 6, 4], ["ham_doner", 3, 2], ["ham_kebap", 6, 4], ["ham_sutlac", 5, 3], ["havyar", 4, 2],      # buzdolabında
	["ham_ordek", 4, 3], ["k_sarap", 6, 4],      # otelin odaları için: depodaki kiler
	["ham_kuru", 5, 3], ["cikolata", 5, 3], ["puro", 5, 3],
	["s_raki", 6, 4], ["s_konyak", 6, 4], ["s_viski", 6, 4], ["s_cin", 6, 4], ["s_vermut", 6, 4], ["s_sampanya", 6, 3], ["s_limon", 6, 4],      # bar vagonunda
	["somun", 8, 6],      # döner bunun arasına girer: hamburger ekmeğinin yanında
]
const TOST_SMALL := 3
## Elektrik kesilince bozulanlar: personel vagonundaki dolapta durur.
const COLD := ["ham_tost", "ham_kofte", "ham_doner", "ham_kebap", "ham_sutlac", "havyar"]
const DEPOT_MORE := ["ham_kuru", "cikolata", "puro", "ham_ordek", "k_sarap", "somun"]      # depo vagonundaki ek kasalar
## Bir malın satılması için gereken yükseltmeler: her satırdan biri bulunmalı (upgrades.gd).
const NEEDS := {
	"ham_kofte": [["izgara"]], "kofte": [["izgara"]], "hamburger": [["izgara"]], "ekmek": [["izgara"]], "somun": [["doner"]],
	"ham_doner": [["doner"]], "doner": [["doner"]], "ham_kebap": [["kebap"]], "kebap": [["kebap"]],
	"ham_kuru": [["tatli"]], "kuru": [["tatli"]], "baklava": [["tatli"]],
	"ham_sutlac": [["tatli"], ["buzdolabi"]], "sutlac": [["tatli"], ["buzdolabi"]],
	"ham_ordek": [["yatak"]], "ordek": [["yatak"]], "k_sarap": [["yatak"]],
	"havyar": [["vip"], ["buzdolabi"]], "cikolata": [["vip"]], "puro": [["vip"]],
	"s_raki": [["bar"]], "s_konyak": [["bar"]], "s_viski": [["bar"]], "s_cin": [["bar"]], "s_vermut": [["bar"]], "s_sampanya": [["bar"]], "s_limon": [["bar"]],
	"k_raki": [["bar"]], "k_konyak": [["bar"]], "k_sampanya": [["bar"]], "k_martini": [["bar"]], "k_manhattan": [["bar"]], "k_cinfiz": [["bar"]], "k_kokteyl": [["bar"]],
}
## Bardaki içkiler: [şişe, kadehte ne kadar yer tutar] sırayla dökülür. finish: "", "calkala", "karistir"
const DRINKS := {
	"k_raki": {"glass": "uzun", "parts": [["s_raki", 0.4], ["su", 0.45]], "finish": ""},
	"k_konyak": {"glass": "kadeh", "parts": [["s_konyak", 0.45]], "finish": ""},
	"k_sampanya": {"glass": "flut", "parts": [["s_sampanya", 0.85]], "finish": ""},
	"k_martini": {"glass": "martini", "parts": [["s_cin", 0.55], ["s_vermut", 0.25]], "finish": "karistir"},
	"k_manhattan": {"glass": "martini", "parts": [["s_viski", 0.5], ["s_vermut", 0.3]], "finish": "karistir"},
	"k_cinfiz": {"glass": "uzun", "parts": [["s_cin", 0.35], ["s_limon", 0.15], ["soda", 0.35]], "finish": "calkala"},
	"k_kokteyl": {"glass": "flut", "parts": [["s_konyak", 0.2], ["s_limon", 0.12], ["s_sampanya", 0.5]], "finish": "calkala"},
}
const LIQUID := {"s_raki": Color(0.9, 0.93, 0.95), "su": Color(0.6, 0.8, 0.95), "soda": Color(0.75, 0.88, 0.95), "s_konyak": Color(0.72, 0.32, 0.08),
		"s_viski": Color(0.8, 0.45, 0.12), "s_cin": Color(0.8, 0.92, 0.96), "s_vermut": Color(0.55, 0.12, 0.08), "s_sampanya": Color(0.95, 0.83, 0.45), "s_limon": Color(0.93, 0.9, 0.35)}
## Peron deposundaki alış fiyatı (kuruş, tanesi). Trenin kasasından ödenir.
const COST := {"ham_cay": 1, "ham_kahve": 1, "ham_simit": 1, "ham_tost": 2, "ham_kofte": 2, "ekmek": 1, "somun": 1, "su": 1, "gazete": 1,
		"battaniye": 2, "yastik": 2, "civata": 1, "ampul": 2, "parca": 2, "ilkyardim": 2, "sarjor": 2, "tahta": 1,
		"ham_doner": 4, "ham_kebap": 3, "ham_kuru": 2, "ham_sutlac": 1, "havyar": 6, "ham_ordek": 5, "k_sarap": 3, "cikolata": 3, "puro": 3,
		"s_raki": 2, "s_konyak": 3, "s_viski": 3, "s_cin": 2, "s_vermut": 2, "s_sampanya": 5, "s_limon": 1}
## Alet cebine girenler: bir alışta kaç tane alınır, cepte en çok kaç durur.
const POCKET := {"civata": 4, "ampul": 1, "parca": 2, "ilkyardim": 2, "sarjor": 3, "tahta": 3}
## Kasanın üstündeki resimde dik duranlar (yatık modeller çevrilir).
const FLAT := ["ham_simit", "gazete", "ham_tost", "battaniye", "ham_kofte", "ham_kebap", "ham_kuru", "havyar", "cikolata", "puro"]


static func cap(id: String) -> int:
	for entry: Array in SHELVES:
		if entry[0] == id:
			return entry[1]
	return 0

## Yolcuların istediği şeyler; bir şey ne kadar çok yazılırsa o kadar sık istenir.
const SOLD := ["cay", "cay", "kahve", "kahve", "simit", "simit", "tost", "tost", "su", "gazete", "battaniye", "yastik",
		"hamburger", "hamburger", "kofte", "doner", "doner", "kebap", "kebap", "baklava", "sutlac"]
## Zenginlerin (VIP ve bar) istedikleri. Yemeğe RICH_PRICE kat öderler.
const SOLD_RICH := ["havyar", "havyar", "ordek", "k_sarap", "cikolata", "puro", "kahve", "kebap", "baklava", "doner", "hamburger", "sutlac",
		"k_raki", "k_konyak", "k_sampanya", "k_martini", "k_manhattan", "k_cinfiz", "k_kokteyl"]
const RICH_PRICE := 1.5
## Tepsiye konmaz, eline verilir (gerisini tepsisinden yer, sonra çöpü kalır).
const BY_HAND := ["gazete", "battaniye", "yastik", "puro"]


## Mal nerede durur: "dolap" (buzdolabı), "bar", "depo".
static func home(id: String) -> String:
	return "dolap" if id in COLD else ("bar" if id.begins_with("s_") else "depo")


const HOME_NAME := {"dolap": "personel vagonundaki dolaba", "bar": "bar vagonuna", "depo": "depo vagonuna"}


## Depo rafında bu üründen ne durur (pişecekse çiği).
static func shelf(id: String) -> String:
	return raw(id) if ITEMS[id].has("cook") else id


## Pişmeden önceki hâli.
static func raw(id: String) -> String:
	return ITEMS[id].get("raw", "ham_" + id)


static func price(id: String, rich: bool) -> int:
	var base: int = ITEMS[id]["price"]
	return base if not rich or ITEMS[id].has("drink") or id in ["havyar", "cikolata", "puro", "k_sarap"] else roundi(base * RICH_PRICE)


## Somun ekmek: uzun, ortası şişkin, üstü çizikli. tall: basıklığı, tilt: öne açıklığı.
static func _loaf(n: Node3D, at: Vector3, size: float, tall := 1.0, tilt := 0.0) -> void:
	var loaf := U.node(n, at)
	loaf.rotation.x = tilt
	var crust := U.mat(Color(0.76, 0.47, 0.19), 0.65)
	var body := U.sphere(loaf, 0.05, Vector3.ZERO, crust)
	body.scale = Vector3(2.35, 0.78 * tall, 1.12) * size
	for x: float in [-0.055, 0.0, 0.055]:
		var y := 0.0385 * tall * sqrt(1.0 - pow(x / 0.1175, 2.0)) * size
		U.box(loaf, Vector3(0.012, 0.004, 0.062) * size, Vector3(x * size, y, 0), U.mat(Color(0.95, 0.8, 0.52), 0.9), Vector3(0, 0.5, -x * 2.6 * tall))


static func _bun_top(n: Node3D, y: float, off: Vector3 = Vector3.ZERO) -> void:
	var top := U.sphere(n, 0.075, off + Vector3(0, y, 0), U.mat(Color(0.8, 0.5, 0.2), 0.45))
	top.scale.y = 0.62
	for i in 7:
		var a := i * 2.4
		U.sphere(n, 0.006, off + Vector3(cos(a) * 0.012 * i * 0.6, y + 0.0455 - 0.0008 * i * i * 0.5, sin(a) * 0.012 * i * 0.6), U.mat(Color(0.96, 0.9, 0.72)))


## Dolu kadeh: bardağın biçimi DRINKS'ten gelir.
static func _drink(n: Node3D, id: String) -> void:
	var ice := U.mat(Color(0.82, 0.9, 0.95), 0.05, 0.3)
	var color: Color = {"k_raki": Color(0.95, 0.96, 0.97), "k_cinfiz": Color(0.95, 0.95, 0.72), "k_kokteyl": Color(0.93, 0.62, 0.25), "k_manhattan": Color(0.6, 0.16, 0.06),
			"k_martini": Color(0.86, 0.9, 0.75)}.get(id, LIQUID.get("s" + id.substr(1), Color.WHITE))
	var drink := U.mat(color, 0.12, 0.1)
	match DRINKS[id]["glass"]:
		"uzun":
			U.cyl(n, 0.034, 0.012, Vector3(0, 0.006, 0), ice)
			U.cyl(n, 0.033, 0.11, Vector3(0, 0.066, 0), drink, Vector3.ZERO, 0.036)
			U.cyl(n, 0.037, 0.006, Vector3(0, 0.14, 0), ice)
		"kadeh":
			U.cyl(n, 0.036, 0.006, Vector3(0, 0.003, 0), ice)
			U.cyl(n, 0.006, 0.05, Vector3(0, 0.028, 0), ice, Vector3.ZERO, -1.0, 6)
			U.sphere(n, 0.045, Vector3(0, 0.09, 0), drink)
			U.cyl(n, 0.043, 0.03, Vector3(0, 0.118, 0), ice, Vector3.ZERO, 0.034)
		"flut":
			U.cyl(n, 0.034, 0.006, Vector3(0, 0.003, 0), ice)
			U.cyl(n, 0.005, 0.05, Vector3(0, 0.028, 0), ice, Vector3.ZERO, -1.0, 6)
			U.cyl(n, 0.012, 0.11, Vector3(0, 0.108, 0), drink, Vector3.ZERO, 0.026)
			U.cyl(n, 0.027, 0.008, Vector3(0, 0.166, 0), ice)
		"martini":
			U.cyl(n, 0.036, 0.006, Vector3(0, 0.003, 0), ice)
			U.cyl(n, 0.005, 0.08, Vector3(0, 0.043, 0), ice, Vector3.ZERO, -1.0, 6)
			U.cyl(n, 0.006, 0.05, Vector3(0, 0.108, 0), drink, Vector3.ZERO, 0.056)
			U.cyl(n, 0.058, 0.005, Vector3(0, 0.135, 0), ice)
			U.sphere(n, 0.013, Vector3(0.02, 0.14, 0), U.mat(Color(0.4, 0.5, 0.15) if id == "k_martini" else Color(0.7, 0.05, 0.08)))


## pos: ürünün alt yüzeyinin ortası.
static func make(parent: Node, id: String, pos: Vector3) -> Node3D:
	var n := U.node(parent, pos)
	var white := U.mat(Color(0.94, 0.94, 0.9), 0.4)
	match id:
		"cay":
			U.cyl(n, 0.065, 0.01, Vector3(0, 0.005, 0), white)
			var tea := U.mat(Color(0.62, 0.12, 0.03), 0.15, 0.2)
			U.cyl(n, 0.034, 0.045, Vector3(0, 0.032, 0), tea, Vector3.ZERO, 0.023)
			U.cyl(n, 0.023, 0.05, Vector3(0, 0.079, 0), tea, Vector3.ZERO, 0.037)
			U.cyl(n, 0.038, 0.006, Vector3(0, 0.106, 0), U.mat(Color(0.85, 0.65, 0.22), 0.3, 0.8))
		"kahve":
			U.cyl(n, 0.07, 0.01, Vector3(0, 0.005, 0), white)
			U.cyl(n, 0.04, 0.065, Vector3(0, 0.043, 0), white, Vector3.ZERO, 0.048)
			U.cyl(n, 0.04, 0.005, Vector3(0, 0.077, 0), U.mat(Color(0.22, 0.11, 0.04), 0.3))
			U.box(n, Vector3(0.035, 0.035, 0.012), Vector3(0.058, 0.045, 0), white)
		"su":
			U.cyl(n, 0.04, 0.17, Vector3(0, 0.085, 0), U.mat(Color(0.45, 0.72, 0.95), 0.1, 0.2))
			U.cyl(n, 0.04, 0.035, Vector3(0, 0.187, 0), U.mat(Color(0.45, 0.72, 0.95), 0.1, 0.2), Vector3.ZERO, 0.018)
			U.cyl(n, 0.02, 0.025, Vector3(0, 0.215, 0), U.mat(Color(0.1, 0.25, 0.8)))
			U.cyl(n, 0.042, 0.05, Vector3(0, 0.09, 0), white)
		"simit":
			var ring := TorusMesh.new()
			ring.inner_radius = 0.045
			ring.outer_radius = 0.1
			ring.rings = 20
			ring.ring_segments = 8
			U.mesh(n, ring, Vector3(0, 0.028, 0), U.mat(Color(0.66, 0.36, 0.1), 0.6))
		"tost":
			var bread := U.mat(Color(0.88, 0.68, 0.38))
			U.box(n, Vector3(0.15, 0.03, 0.11), Vector3(0, 0.015, 0), bread)
			U.box(n, Vector3(0.165, 0.012, 0.12), Vector3(0, 0.036, 0), U.mat(Color(0.98, 0.78, 0.25)))
			U.box(n, Vector3(0.155, 0.012, 0.115), Vector3(0, 0.048, 0), U.mat(Color(0.8, 0.2, 0.15)))
			U.box(n, Vector3(0.15, 0.03, 0.11), Vector3(0, 0.069, 0), bread)
		"gazete":
			U.box(n, Vector3(0.2, 0.025, 0.15), Vector3(0, 0.0125, 0), white)
			var ink := U.mat(Color(0.15, 0.15, 0.17))
			U.box(n, Vector3(0.16, 0.002, 0.028), Vector3(0, 0.027, -0.047), ink)
			for i in 4:
				U.box(n, Vector3(0.16, 0.002, 0.007), Vector3(0, 0.027, -0.012 + i * 0.022), ink)
		"battaniye":
			var red := U.mat(Color(0.65, 0.12, 0.14), 1.0)
			U.box(n, Vector3(0.24, 0.045, 0.19), Vector3(0, 0.023, 0), red)
			U.box(n, Vector3(0.23, 0.04, 0.18), Vector3(0, 0.067, 0), red)
			for x: float in [-0.06, 0.06]:
				U.box(n, Vector3(0.025, 0.094, 0.195), Vector3(x, 0.046, 0), U.mat(Color(0.95, 0.82, 0.5), 1.0))
		"yastik":
			var soft := U.sphere(n, 0.1, Vector3(0, 0.05, 0), U.mat(Color(0.9, 0.92, 1.0), 1.0))
			soft.scale = Vector3(1.25, 0.5, 0.95)
		"ham_cay", "ham_kahve":
			var tea_tin := id == "ham_cay"
			U.cyl(n, 0.055, 0.13, Vector3(0, 0.065, 0), U.mat(Color(0.12, 0.35, 0.2) if tea_tin else Color(0.42, 0.24, 0.1), 0.5))
			U.cyl(n, 0.058, 0.02, Vector3(0, 0.138, 0), U.mat(Color(0.85, 0.65, 0.22), 0.3, 0.8))
			U.cyl(n, 0.056, 0.05, Vector3(0, 0.065, 0), white)
		"ham_simit":
			U.box(n, Vector3(0.24, 0.012, 0.2), Vector3(0, 0.006, 0), U.mat(Color(0.35, 0.35, 0.38), 0.4, 0.7))
			var dough := TorusMesh.new()
			dough.inner_radius = 0.045
			dough.outer_radius = 0.09
			dough.rings = 18
			dough.ring_segments = 8
			U.mesh(n, dough, Vector3(0, 0.03, 0), U.mat(Color(0.95, 0.88, 0.7), 1.0))
		"ham_tost":
			var loaf := U.mat(Color(0.93, 0.82, 0.6))
			U.box(n, Vector3(0.13, 0.05, 0.11), Vector3(-0.05, 0.025, 0), loaf)
			U.box(n, Vector3(0.08, 0.05, 0.1), Vector3(0.08, 0.025, 0), U.mat(Color(0.98, 0.78, 0.25)))
		"demlik":
			var enamel := U.mat(Color(0.16, 0.3, 0.55), 0.3, 0.2)
			U.cyl(n, 0.1, 0.13, Vector3(0, 0.065, 0), enamel, Vector3.ZERO, 0.085)
			U.cyl(n, 0.065, 0.08, Vector3(0, 0.17, 0), white, Vector3.ZERO, 0.055)
			U.sphere(n, 0.018, Vector3(0, 0.22, 0), U.mat(Color(0.1, 0.1, 0.1)))
			U.cyl(n, 0.014, 0.13, Vector3(0.13, 0.1, 0), enamel, Vector3(0, 0, -0.8))
		"cezve":
			var copper := U.mat(Color(0.75, 0.38, 0.18), 0.3, 0.8)
			U.cyl(n, 0.06, 0.09, Vector3(0, 0.045, 0), copper, Vector3.ZERO, 0.045)
			U.cyl(n, 0.042, 0.006, Vector3(0, 0.09, 0), U.mat(Color(0.2, 0.1, 0.04)))
			U.box(n, Vector3(0.2, 0.015, 0.02), Vector3(0.14, 0.08, 0), U.mat(Color(0.3, 0.18, 0.08)))
		"civata":
			var bolt := U.mat(Color(0.8, 0.62, 0.25), 0.35, 0.8)
			U.cyl(n, 0.045, 0.035, Vector3(0, 0.13, 0), bolt, Vector3.ZERO, -1.0, 6)
			U.cyl(n, 0.022, 0.115, Vector3(0, 0.058, 0), U.mat(Color(0.62, 0.63, 0.66), 0.35, 0.8))
		"ampul":
			U.sphere(n, 0.075, Vector3(0, 0.15, 0), U.mat(Color(0.98, 0.93, 0.7), 0.1))
			U.cyl(n, 0.035, 0.07, Vector3(0, 0.055, 0), U.mat(Color(0.75, 0.62, 0.3), 0.3, 0.8))
			U.cyl(n, 0.012, 0.02, Vector3(0, 0.01, 0), U.mat(Color(0.1, 0.1, 0.1)))
		"parca":
			var iron := U.mat(Color(0.5, 0.52, 0.56), 0.35, 0.8)
			U.cyl(n, 0.075, 0.04, Vector3(0, 0.1, 0), iron, Vector3(0, 0, PI / 2))
			U.cyl(n, 0.03, 0.05, Vector3(0, 0.1, 0), U.mat(Color(0.12, 0.12, 0.13)), Vector3(0, 0, PI / 2))
			for i in 8:
				var a := TAU * i / 8.0
				U.box(n, Vector3(0.04, 0.03, 0.03), Vector3(0, 0.1 + cos(a) * 0.085, sin(a) * 0.085), iron, Vector3(a, 0, 0))
		"ilkyardim":
			U.box(n, Vector3(0.1, 0.15, 0.2), Vector3(0, 0.075, 0), white)
			U.box(n, Vector3(0.04, 0.025, 0.08), Vector3(0, 0.162, 0), U.mat(Color(0.3, 0.3, 0.3)))
			var cross := U.mat(Color(0.8, 0.05, 0.05))
			for x: float in [-0.052, 0.052]:
				U.box(n, Vector3(0.006, 0.1, 0.032), Vector3(x, 0.075, 0), cross)
				U.box(n, Vector3(0.006, 0.032, 0.1), Vector3(x, 0.075, 0), cross)
		"sarjor":
			var steel := U.mat(Color(0.2, 0.21, 0.24), 0.35, 0.8)
			U.box(n, Vector3(0.05, 0.16, 0.08), Vector3(0, 0.08, 0), steel)
			U.box(n, Vector3(0.058, 0.02, 0.09), Vector3(0, 0.01, 0), steel)
			for i in 2:
				U.cyl(n, 0.014, 0.05, Vector3(0, 0.172 + i * 0.012, -0.008 + i * 0.01), U.mat(Color(0.85, 0.6, 0.2), 0.3, 0.8), Vector3(PI / 2, 0, 0))
		"ekmek", "ekmek_acik":
			var bun := U.mat(Color(0.85, 0.58, 0.28), 0.6)
			U.cyl(n, 0.075, 0.03, Vector3(0, 0.015, 0), bun, Vector3.ZERO, 0.07)
			if id == "ekmek":
				_bun_top(n, 0.03)
			else:
				_bun_top(n, 0.0, Vector3(0, 0, 0.17))
		"somun":
			_loaf(n, Vector3(0, 0.038, 0), 1.0)
		"ham_kofte", "kofte_ham":
			var raw := U.mat(Color(0.72, 0.28, 0.26), 0.7)
			U.cyl(n, 0.065, 0.022, Vector3(0, 0.011, 0), raw)
			if id == "ham_kofte":
				U.cyl(n, 0.065, 0.022, Vector3(0.02, 0.036, 0.01), raw)
		"kofte", "kofte_yari":
			var done := U.mat(Color(0.3, 0.15, 0.07), 0.6)
			U.cyl(n, 0.063, 0.024, Vector3(0, 0.012, 0), done if id == "kofte" else U.mat(Color(0.5, 0.24, 0.16), 0.7))
			for x: float in [-0.03, 0.0, 0.03]:
				U.box(n, Vector3(0.008, 0.003, 0.1), Vector3(x, 0.025, 0), U.mat(Color(0.1, 0.05, 0.03)))
		"kofte_yanik":
			U.cyl(n, 0.06, 0.02, Vector3(0, 0.01, 0), U.mat(Color(0.03, 0.025, 0.02), 1.0))
		"hamburger":
			var bread := U.mat(Color(0.85, 0.58, 0.28), 0.6)
			U.cyl(n, 0.075, 0.03, Vector3(0, 0.015, 0), bread, Vector3.ZERO, 0.07)
			U.cyl(n, 0.08, 0.008, Vector3(0, 0.034, 0), U.mat(Color(0.3, 0.62, 0.2), 0.8))
			U.cyl(n, 0.072, 0.024, Vector3(0, 0.05, 0), U.mat(Color(0.3, 0.15, 0.07), 0.6))
			_bun_top(n, 0.062)
		"ham_doner":
			U.cyl(n, 0.05, 0.16, Vector3(0, 0.08, 0), U.mat(Color(0.7, 0.3, 0.26), 0.7), Vector3.ZERO, 0.075, 12)
			U.cyl(n, 0.008, 0.21, Vector3(0, 0.1, 0), U.mat(Color(0.6, 0.6, 0.63), 0.3, 0.8), Vector3.ZERO, -1.0, 6)
		"doner_1", "doner_2", "doner_3", "doner_4", "doner_ham":
			var left := 4 if id == "doner_ham" else int(id.right(1))
			var meat := U.mat(Color(0.7, 0.32, 0.27) if id == "doner_ham" else Color(0.42, 0.2, 0.09), 0.7)
			var wide := 0.045 + 0.022 * left
			for i in 11:      # üst üste geçirilmiş et katları
				var w := wide * (0.62 + 0.055 * i + 0.09 * ((i * 7) % 5) / 5.0)
				U.cyl(n, w * 0.93, 0.05, Vector3(0.006 * sin(i * 2.1), 0.05 + i * 0.041, 0.006 * cos(i * 1.7)), meat if i % 3 else U.mat(Color(0.6, 0.36, 0.2) if id != "doner_ham" else Color(0.88, 0.62, 0.55), 0.8),
						Vector3(0.05 * sin(i * 1.3), i, 0.05 * cos(i)), w, 11)
			U.sphere(n, 0.035, Vector3(0, 0.52, 0), U.mat(Color(0.8, 0.15, 0.08), 0.5))
		"doner":
			_loaf(n, Vector3(0, 0.026, 0.006), 0.92, 0.5)      # somunun altı
			U.box(n, Vector3(0.17, 0.012, 0.075), Vector3(0, 0.044, 0.004), U.mat(Color(0.96, 0.87, 0.66), 0.9))
			for i in 9:
				U.box(n, Vector3(0.034, 0.02, 0.085), Vector3(-0.076 + i * 0.019, 0.058 + 0.006 * (i % 2), 0.01), U.mat(Color(0.4, 0.2, 0.09) if i % 3 else Color(0.55, 0.3, 0.14), 0.7), Vector3(0, i * 0.8, 0.2))
			U.box(n, Vector3(0.16, 0.014, 0.05), Vector3(0, 0.066, 0.045), U.mat(Color(0.35, 0.62, 0.22), 0.8))
			for x: float in [-0.05, 0.01, 0.06]:
				U.cyl(n, 0.018, 0.008, Vector3(x, 0.07, 0.052), U.mat(Color(0.85, 0.16, 0.1), 0.5), Vector3(0.5, 0, 0), -1.0, 10)
			_loaf(n, Vector3(0, 0.088, -0.014), 0.92, 0.62, 0.32)      # üstü
		"ham_kebap", "kebap", "kebap_ham", "kebap_yari", "kebap_yanik":
			var flesh: Color = {"kebap": Color(0.38, 0.17, 0.07), "kebap_yari": Color(0.55, 0.26, 0.16), "kebap_yanik": Color(0.03, 0.025, 0.02)}.get(id, Color(0.74, 0.3, 0.27))
			for k in (2 if id in ["ham_kebap", "kebap"] else 1):
				var off := Vector3(0, 0, -0.03 + k * 0.06) if id in ["ham_kebap", "kebap"] else Vector3.ZERO
				U.cyl(n, 0.004, 0.26, off + Vector3(0, 0.02, 0), U.mat(Color(0.7, 0.7, 0.73), 0.3, 0.8), Vector3(0, 0, PI / 2), -1.0, 6)
				for i in 5:
					var pepper := i % 2 == 1 and id != "kebap_yanik"
					U.box(n, Vector3(0.032, 0.03, 0.034), off + Vector3(-0.076 + i * 0.038, 0.02, 0), U.mat(Color(0.3, 0.5, 0.15) if pepper else flesh, 0.7), Vector3(i * 0.7, 0, 0))
			if id == "kebap":
				U.cyl(n, 0.12, 0.008, Vector3(0, 0.003, 0), white, Vector3.ZERO, -1.0, 18)
		"ham_kuru", "kuru":
			U.box(n, Vector3(0.2, 0.012, 0.2), Vector3(0, 0.006, 0), U.mat(Color(0.35, 0.35, 0.38), 0.4, 0.7))
			for i in 9:
				U.box(n, Vector3(0.055, 0.03, 0.055), Vector3(-0.06 + 0.06 * (i % 3), 0.026, -0.06 + 0.06 * (i / 3)), U.mat(Color(0.95, 0.88, 0.68) if id == "ham_kuru" else Color(0.82, 0.55, 0.2), 0.6))
		"baklava":
			U.cyl(n, 0.1, 0.012, Vector3(0, 0.006, 0), white)
			for i in 4:
				var spot := Vector3(-0.034 + 0.068 * (i % 2), 0.03, -0.034 + 0.068 * (i / 2))
				U.box(n, Vector3(0.056, 0.036, 0.056), spot, U.mat(Color(0.83, 0.52, 0.14), 0.25, 0.1), Vector3(0, 0.3, 0))
				U.sphere(n, 0.012, spot + Vector3(0, 0.02, 0), U.mat(Color(0.35, 0.6, 0.2)))
		"sutlac":
			U.cyl(n, 0.05, 0.05, Vector3(0, 0.025, 0), U.mat(Color(0.62, 0.32, 0.18), 0.7), Vector3.ZERO, 0.07)
			U.cyl(n, 0.066, 0.006, Vector3(0, 0.05, 0), U.mat(Color(0.96, 0.92, 0.82), 0.5))
			U.cyl(n, 0.035, 0.004, Vector3(0.01, 0.054, 0), U.mat(Color(0.5, 0.26, 0.1), 0.6))
		"sutlac_pot":
			U.cyl(n, 0.11, 0.12, Vector3(0, 0.06, 0), U.mat(Color(0.75, 0.38, 0.18), 0.3, 0.8))
			U.cyl(n, 0.1, 0.01, Vector3(0, 0.118, 0), U.mat(Color(0.97, 0.95, 0.88), 0.5))
			for x: float in [-0.13, 0.13]:
				U.box(n, Vector3(0.05, 0.015, 0.04), Vector3(x, 0.1, 0), U.mat(Color(0.75, 0.38, 0.18), 0.3, 0.8))
		"ham_sutlac":
			U.cyl(n, 0.045, 0.15, Vector3(-0.04, 0.075, 0), U.mat(Color(0.93, 0.94, 0.95), 0.3), Vector3.ZERO, 0.03)
			U.cyl(n, 0.022, 0.025, Vector3(-0.04, 0.16, 0), U.mat(Color(0.75, 0.75, 0.78), 0.3, 0.7))
			U.sphere(n, 0.05, Vector3(0.05, 0.04, 0), U.mat(Color(0.85, 0.78, 0.6), 1.0))
		"havyar":
			U.cyl(n, 0.1, 0.01, Vector3(0, 0.005, 0), U.mat(Color(0.85, 0.65, 0.22), 0.3, 0.8))
			U.cyl(n, 0.055, 0.035, Vector3(0, 0.027, 0), U.mat(Color(0.8, 0.85, 0.92), 0.15, 0.3), Vector3.ZERO, 0.065)
			for i in 14:
				var a := i * 2.4
				U.sphere(n, 0.014, Vector3(cos(a) * 0.012 * sqrt(i), 0.05, sin(a) * 0.012 * sqrt(i)), U.mat(Color(0.03, 0.035, 0.05), 0.15, 0.3))
		"ham_ordek", "ordek_ham", "ordek":
			var skin := U.mat(Color(0.93, 0.8, 0.68) if id != "ordek" else Color(0.55, 0.26, 0.08), 0.5 if id != "ordek" else 0.25)
			U.cyl(n, 0.115, 0.012, Vector3(0, 0.006, 0), white if id == "ordek" else U.mat(Color(0.35, 0.35, 0.38), 0.4, 0.7), Vector3.ZERO, -1.0, 18)
			U.sphere(n, 0.062, Vector3(0, 0.058, 0), skin).scale = Vector3(1.35, 0.85, 1.0)
			for z: float in [-0.05, 0.05]:
				U.sphere(n, 0.028, Vector3(0.05, 0.05, z), skin).scale = Vector3(1.5, 0.9, 0.9)
				U.cyl(n, 0.008, 0.05, Vector3(0.105, 0.06, z * 0.8), U.mat(Color(0.93, 0.88, 0.75), 0.7), Vector3(0, 0, PI / 2 - 0.3), -1.0, 6)
				U.sphere(n, 0.03, Vector3(-0.01, 0.065, z * 1.15), skin).scale = Vector3(1.3, 0.5, 0.5)
			if id == "ordek":
				for i in 5:
					U.sphere(n, 0.013, Vector3(0.085 * cos(i * 1.25 + 0.6), 0.02, 0.085 * sin(i * 1.25 + 0.6)), U.mat([Color(0.9, 0.5, 0.1), Color(0.25, 0.5, 0.15)][i % 2], 0.6))
		"k_sarap":
			var red := U.mat(Color(0.25, 0.02, 0.05), 0.1, 0.2)
			U.cyl(n, 0.036, 0.13, Vector3(-0.045, 0.065, 0), U.mat(Color(0.06, 0.12, 0.07), 0.12, 0.2), Vector3.ZERO, -1.0, 14)
			U.cyl(n, 0.036, 0.04, Vector3(-0.045, 0.15, 0), U.mat(Color(0.06, 0.12, 0.07), 0.12, 0.2), Vector3.ZERO, 0.013, 14)
			U.cyl(n, 0.013, 0.07, Vector3(-0.045, 0.2, 0), U.mat(Color(0.4, 0.05, 0.08), 0.4), Vector3.ZERO, -1.0, 8)
			U.cyl(n, 0.038, 0.05, Vector3(-0.045, 0.07, 0), U.mat(Color(0.93, 0.88, 0.72), 0.8), Vector3.ZERO, -1.0, 14)
			U.cyl(n, 0.026, 0.005, Vector3(0.05, 0.003, 0), white, Vector3.ZERO, -1.0, 12)
			U.cyl(n, 0.004, 0.06, Vector3(0.05, 0.035, 0), white, Vector3.ZERO, -1.0, 6)
			U.cyl(n, 0.014, 0.05, Vector3(0.05, 0.09, 0), red, Vector3.ZERO, 0.03, 14)
		"cikolata":
			U.box(n, Vector3(0.2, 0.035, 0.15), Vector3(0, 0.018, 0), U.mat(Color(0.5, 0.06, 0.1), 0.4))
			U.box(n, Vector3(0.205, 0.037, 0.018), Vector3(0, 0.019, 0), U.mat(Color(0.88, 0.68, 0.25), 0.3, 0.8))
			U.box(n, Vector3(0.018, 0.037, 0.155), Vector3(0, 0.019, 0), U.mat(Color(0.88, 0.68, 0.25), 0.3, 0.8))
		"puro":
			U.box(n, Vector3(0.2, 0.03, 0.13), Vector3(0, 0.015, 0), U.mat(Color(0.42, 0.24, 0.1), 0.5))
			for i in 4:
				U.cyl(n, 0.012, 0.16, Vector3(0, 0.038, -0.042 + i * 0.028), U.mat(Color(0.3, 0.17, 0.08), 0.9), Vector3(0, 0, PI / 2), -1.0, 8)
				U.cyl(n, 0.013, 0.014, Vector3(0.04, 0.038, -0.042 + i * 0.028), U.mat(Color(0.85, 0.65, 0.2), 0.3, 0.6), Vector3(0, 0, PI / 2), -1.0, 8)
		"s_limon":
			for i in 3:
				var lemon := U.sphere(n, 0.045, Vector3(-0.04 + 0.04 * i, 0.04 + (0.05 if i == 1 else 0.0), 0.02 * (i % 2)), U.mat(Color(0.95, 0.85, 0.15), 0.5))
				lemon.scale.x = 1.25
		"s_raki", "s_konyak", "s_viski", "s_cin", "s_vermut", "s_sampanya":
			var body: Color = {"s_raki": Color(0.75, 0.85, 0.9), "s_konyak": Color(0.5, 0.2, 0.05), "s_viski": Color(0.65, 0.35, 0.1), "s_cin": Color(0.25, 0.5, 0.42),
					"s_vermut": Color(0.35, 0.07, 0.06), "s_sampanya": Color(0.08, 0.2, 0.1)}[id]
			var cap := U.mat(Color(0.88, 0.7, 0.25) if id in ["s_sampanya", "s_konyak"] else Color(0.15, 0.1, 0.08), 0.35, 0.6)
			var fat := 0.042 if id != "s_viski" else 0.05
			U.cyl(n, fat, 0.13, Vector3(0, 0.065, 0), U.mat(body, 0.12, 0.2), Vector3.ZERO, -1.0, 4 if id == "s_viski" else 14)
			U.cyl(n, fat, 0.045, Vector3(0, 0.152, 0), U.mat(body, 0.12, 0.2), Vector3.ZERO, 0.015, 14)
			U.cyl(n, 0.014, 0.06, Vector3(0, 0.2, 0), U.mat(body, 0.12, 0.2), Vector3.ZERO, -1.0, 8)
			U.cyl(n, 0.017, 0.03 if id != "s_sampanya" else 0.06, Vector3(0, 0.235 if id != "s_sampanya" else 0.22, 0), cap, Vector3.ZERO, -1.0, 8)
			U.cyl(n, fat + 0.002, 0.055, Vector3(0, 0.065, 0), U.mat(Color(0.93, 0.88, 0.72), 0.8), Vector3.ZERO, -1.0, 4 if id == "s_viski" else 14)
		"k_raki", "k_konyak", "k_sampanya", "k_martini", "k_manhattan", "k_cinfiz", "k_kokteyl":
			_drink(n, id)
		"tahta":
			for i in 3:
				U.box(n, Vector3(0.05, 0.022, 0.3), Vector3(-0.055 + 0.055 * i, 0.011 + 0.024 * (i % 2), 0), U.mat(Color(0.62 - 0.05 * i, 0.43, 0.24), 0.95))
			U.box(n, Vector3(0.05, 0.022, 0.3), Vector3(0.0, 0.06, 0.0), U.mat(Color(0.55, 0.37, 0.2), 0.95), Vector3(0, 0.25, 0))
		"komur":
			var coal := U.mat(Color(0.03, 0.03, 0.035), 0.5)
			for i in 9:
				U.box(n, Vector3(0.09, 0.08, 0.1), Vector3(-0.02 + 0.03 * (i % 2), 0.05 + 0.06 * (i / 3), -0.09 + 0.09 * (i % 3)), coal,
						Vector3(i * 0.7, i * 1.1, 0))
	U.bake(n, [], false)
	return n
