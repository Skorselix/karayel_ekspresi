extends RefCounted
## Haydarpaşa Cer Atölyesi'nde satılan yükseltmeler. Parası trenin kasasından çıkar.
## Fiyatları buradan değiştirebilirsin (kuruş).

## Katalogdaki bölümler: [resim, ad, açıklama, renk, başlıklar]. Başlık: [resim, ad, ne işe yarar, mallar].
## Mal: [kimlik, ad, açıklama, fiyat, önce gerekenler]. Her başlığın altı ucuzdan pahalıya sıralanır.
const CATALOGUE := [
	["tren", "Lokomotif", "Çekiş, fren, kömür, elektrik", Color(0.42, 0.13, 0.09), [
		["ates", "Ocak ve Kazan", "Yakıt", [
			["tender", "Yüksek tender", "200 yerine 300 kg kömür.", 25, []],
			["kazan", "Kızdırıcılı kazan", "Kömür %20 az gider.", 40, []],
		]],
		["disli", "Buhar Makinesi", "Motor", [
			["ikiz", "İkiz silindir", "İkinci silindir çifti.", 45, ["kazan"]],
			["dingil", "Ağır çeker dingil", "Büyük tekerler, uzun kollar.", 60, ["ikiz"]],
			["kompund", "Kompund makine", "Buharı iki kez kullanan dev silindirler.", 75, ["dingil"]],
		]],
		["dur", "Fren Tertibatı", "Fren", [
			["fren", "Westinghouse havalı fren", "%40 kısa yolda durur.", 30, []],
		]],
		["simsek", "Dinamo", "Jeneratör", [
			["dinamo", "Buharlı dinamo", "Kendi türbini olan ikinci jeneratör.", 30, []],
			["dinamo2", "Siemens dinamo", "Almanya'dan gelen büyük jeneratör.", 50, ["dinamo"]],
		]],
	]],
	["vagon", "Vagonlar", "Yeni vagonlar ve zırh", Color(0.1, 0.25, 0.4), [
		["sapka", "Zenginler", "VIP ve bar", [
			["vip", "VIP salonu", "Zenginler biner, pahalı ister, bahşiş verir.", 90, []],
			["bar", "Bar vagonu", "Zenginlere içki ve kokteyl.", 75, ["vip"]],
		]],
		["otel", "Karayel Otel", "Emanet ve odalar", [
			["otel", "Otel vagonu", "Resepsiyon ve kilitli dolaplar. Misafir için ikinci katı da ister.", 55, ["vip"]],
			["yatak", "Otel vagonu ikinci kat", "Üç oda, ortak banyo, oda servisi, yük asansörü.", 80, ["otel", "camasir", "belge"]],
		]],
		["belge", "İki Kat Ruhsatı", "Üst kat izni ve üst katlar", [
			["belge", "İki katlı tren işletme belgesi", "Devlet Demiryolları onaylı. Bu olmadan üst kat takılmaz.", 50, []],
			["ust1", "1. vagona ikinci kat", "Yolcu vagonunun üstüne 16 koltuk.", 60, ["belge"]],
			["ust2", "2. vagona ikinci kat", "Yolcu vagonunun üstüne 16 koltuk.", 65, ["belge"]],
		]],
		["koli", "Hamule ve Zırh", "Yük, koruma", [
			["yuk", "Yük vagonu", "Duraklarda paralı teslimat alırsın.", 35, []],
			["zirh", "Çelik levhalar", "Pusuda camlar ve yolcular yarı yarıya az vurulur.", 35, []],
		]],
	]],
	["mutfak", "Mutfak", "Yeni yemekler", Color(0.45, 0.28, 0.08), [
		["kar", "Soğuk Hava Dolabı", "Soğutma", [
			["buzdolabi", "Buzdolabı", "Et ve sütlü mallar. Elektriksiz kalırsa içi bozulur.", 25, []],
		]],
		["et", "Izgara ve Mangal", "Etler", [
			["izgara", "Izgara", "Izgara köfte ve hamburger satılır.", 30, ["buzdolabi"]],
			["kebap", "Kebap mangalı", "İki şişlik özel ocak. Pahalıya satılır.", 40, ["buzdolabi"]],
			["doner", "Döner tezgâhı", "Elektrikli. Bir şiş et, somun arasında dört döner eder.", 45, ["buzdolabi"]],
		]],
		["tatli", "Tatlıcı", "Tatlılar", [
			["tatli", "Tatlı tezgâhı", "Baklava; buzdolabı da varsa sütlaç.", 35, []],
		]],
	]],
	["koltuk", "Mobilya", "Rahatlık, raf, temizlik", Color(0.36, 0.14, 0.3), [
		["oturak", "Koltuklar", "Rahatlık", [
			["koltuk", "Kadife koltuklar", "Rahat yolcu siparişini %30 daha uzun bekler.", 30, []],
		]],
		["dolap", "Raf ve Dolap", "Depo", [
			["raf", "Geniş raflar", "Depoda, dolapta ve barda her maldan yarısı kadar daha fazla durur.", 25, []],
		]],
		["sepet", "Çamaşırhane", "Temizlik", [
			["camasir", "Çamaşır makinesi", "Otelin kirli çarşafları depoda yıkanır.", 25, []],
		]],
	]],
]
const WAGONS := ["vip", "bar", "yuk", "otel"]      # trene takılış sırası
const CRANED := ["vip", "bar", "yuk", "otel", "yatak", "ust1", "ust2"]      # vinçle gelenler
const WAGON_NAME := {"vip": "VIP salonu", "bar": "bar vagonu", "yuk": "yük vagonu", "otel": "otel vagonu"}


static func info(id: String) -> Array:
	for item: Array in all():
		if item[0] == id:
			return item
	return []


static func all() -> Array:
	var list: Array = []
	for part: Array in CATALOGUE:
		for group: Array in part[4]:
			list.append_array(group[3])
	return list


## Bir başlığın malları, ucuzdan pahalıya.
static func sorted(group: Array) -> Array:
	var list: Array = group[3].duplicate()
	list.sort_custom(func(a, b): return a[3] < b[3])
	return list


## Alınabilir mi? "" (evet) ya da sebebi.
static func why_not(id: String, owned: Array, cash: int) -> String:
	var item := info(id)
	if item.is_empty():
		return "Böyle bir şey yok."
	if owned.has(id):
		return "Zaten trende."
	for need: String in item[4]:
		if not owned.has(need):
			return "Önce %s gerek." % str(info(need)[1])
	if cash < int(item[3]):
		return "Kasada para yetmiyor: %d kr eksik." % (int(item[3]) - cash)
	return ""
