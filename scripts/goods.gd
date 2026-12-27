extends RefCounted
## Depo vagonundaki ürünler. Yeni ürün eklemek için ITEMS'a ve make()'e ekle.

const U = preload("res://scripts/util.gd")

## cook: pişme süresi (sn). Bunlar depoda çiğ durur, personel vagonunda pişer.
const ITEMS := {
	"cay": {"name": "Çay", "low": "çay", "price": 4, "cook": 16.0, "doing": "çay demleniyor", "pot": "demlik"},
	"kahve": {"name": "Kahve", "low": "kahve", "price": 7, "cook": 11.0, "doing": "kahve kaynıyor", "pot": "cezve"},
	"simit": {"name": "Simit", "low": "simit", "price": 6, "cook": 20.0, "doing": "simit pişiyor", "pot": "simit"},
	"tost": {"name": "Tost", "low": "tost", "price": 10, "cook": 13.0, "doing": "tost kızarıyor", "pot": "tost"},
	"su": {"name": "Su", "low": "su", "price": 1},
	"gazete": {"name": "Gazete", "low": "gazete", "price": 2},
	"battaniye": {"name": "Battaniye", "low": "battaniye", "price": 5},
	"yastik": {"name": "Yastık", "low": "yastık", "price": 4},
	"ham_cay": {"name": "Kuru çay", "low": "kuru çay"},
	"ham_kahve": {"name": "Çekilmiş kahve", "low": "çekilmiş kahve"},
	"ham_simit": {"name": "Simit hamuru", "low": "simit hamuru"},
	"ham_tost": {"name": "Ekmek ve kaşar", "low": "ekmek ve kaşar"},
	"hamburger": {"name": "Hamburger", "low": "hamburger", "price": 15, "made": true},
	"kofte": {"name": "Pişmiş köfte", "low": "pişmiş köfte", "cook": 9.0, "doing": "köfte cızırdıyor", "pot": "kofte_ham"},
	"ham_kofte": {"name": "Köfte", "low": "köfte"},
	"ekmek": {"name": "Hamburger ekmeği", "low": "hamburger ekmeği"},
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
	["ham_tost", 6, 5], ["ham_kofte", 6, 4],      # personel vagonundaki buzdolabında durur
]
## Elektrik kesilince bozulanlar.
const COLD := ["ham_tost", "ham_kofte"]
## Peron deposundaki alış fiyatı (kuruş, tanesi). Trenin kasasından ödenir.
const COST := {"ham_cay": 1, "ham_kahve": 1, "ham_simit": 1, "ham_tost": 2, "ham_kofte": 2, "ekmek": 1, "su": 1, "gazete": 1,
		"battaniye": 2, "yastik": 2, "civata": 1, "ampul": 2, "parca": 2, "ilkyardim": 2, "sarjor": 2, "tahta": 1}
## Alet cebine girenler: bir alışta kaç tane alınır, cepte en çok kaç durur.
const POCKET := {"civata": 4, "ampul": 1, "parca": 2, "ilkyardim": 2, "sarjor": 3, "tahta": 3}
## Kasanın üstündeki resimde dik duranlar (yatık modeller çevrilir).
const FLAT := ["ham_simit", "gazete", "ham_tost", "battaniye", "ham_kofte"]


static func cap(id: String) -> int:
	for entry: Array in SHELVES:
		if entry[0] == id:
			return entry[1]
	return 0

const SOLD := ["cay", "kahve", "simit", "tost", "cay", "kahve", "simit", "tost", "hamburger", "hamburger", "su", "gazete", "battaniye", "yastik"]


## Depo rafında bu üründen ne durur (pişecekse çiği).
static func shelf(id: String) -> String:
	return "ham_" + id if ITEMS[id].has("cook") else id


static func _bun_top(n: Node3D, y: float, off: Vector3 = Vector3.ZERO) -> void:
	var top := U.sphere(n, 0.075, off + Vector3(0, y, 0), U.mat(Color(0.8, 0.5, 0.2), 0.45))
	top.scale.y = 0.62
	for i in 7:
		var a := i * 2.4
		U.sphere(n, 0.006, off + Vector3(cos(a) * 0.012 * i * 0.6, y + 0.0455 - 0.0008 * i * i * 0.5, sin(a) * 0.012 * i * 0.6), U.mat(Color(0.96, 0.9, 0.72)))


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
