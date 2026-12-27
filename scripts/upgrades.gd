extends RefCounted
## Haydarpaşa Cer Atölyesi'nde satılan yükseltmeler. Parası trenin kasasından çıkar.
## Fiyatları buradan değiştirebilirsin (kuruş).

## [kimlik, ad, açıklama, fiyat, önce gerekenler]
const GROUPS := [
	["MUTFAK", [
		["buzdolabi", "Buzdolabı", "Et ve sütlü mallar. Elektriksiz kalırsa içi bozulur.", 25, []],
		["izgara", "Izgara", "Izgara köfte ve hamburger satılır.", 30, ["buzdolabi"]],
		["doner", "Döner tezgâhı", "Bir şiş et dört döner eder.", 45, ["buzdolabi"]],
		["kebap", "Kebap mangalı", "İki şişlik özel ocak. Pahalıya satılır.", 40, ["buzdolabi"]],
		["tatli", "Tatlı tezgâhı", "Baklava; buzdolabı da varsa sütlaç.", 35, []],
	]],
	["LOKOMOTİF", [
		["kazan", "Kızdırıcılı kazan", "Kömür %20 az gider.", 40, []],
		["ikiz", "İkiz silindir", "İkinci silindir çifti.", 45, ["kazan"]],
		["dingil", "Ağır çeker dingil", "Büyük tekerler, uzun kollar.", 60, ["ikiz"]],
		["fren", "Westinghouse havalı fren", "%40 kısa yolda durur.", 30, []],
		["tender", "Yüksek tender", "200 yerine 300 kg kömür.", 25, []],
	]],
	["VAGONLAR", [
		["koltuk", "Kadife koltuklar", "Rahat yolcu siparişini %30 daha uzun bekler.", 30, []],
		["zirh", "Çelik levhalar", "Pusuda camlar ve yolcular yarı yarıya az vurulur.", 35, []],
		["raf", "Geniş raflar", "Depoda, dolapta ve barda her maldan yarısı kadar daha fazla durur.", 25, []],
	]],
	["ELEKTRİK", [
		["dinamo", "Buharlı dinamo", "Kendi türbini olan ikinci jeneratör.", 30, []],
		["dinamo2", "Siemens dinamo", "Almanya'dan gelen büyük jeneratör.", 50, ["dinamo"]],
	]],
	["YENİ VAGON VE YATAK", [
		["vip", "VIP salonu", "Zenginler biner, pahalı ister, bahşiş verir.", 90, []],
		["bar", "Bar vagonu", "Zenginlere içki ve kokteyl.", 75, ["vip"]],
		["yuk", "Yük vagonu", "Duraklarda paralı teslimat alırsın.", 35, []],
		["camasir", "Çamaşır makinesi", "Kirli çarşafları depoda yıkarsın.", 25, []],
		["yatak", "Yataklı kat", "Salonun üstüne altı paralı yatak.", 80, ["vip", "camasir"]],
	]],
]
const WAGONS := ["vip", "bar", "yuk"]      # trene takılış sırası
const CRANED := ["vip", "bar", "yuk", "yatak"]      # vinçle gelenler
const WAGON_NAME := {"vip": "VIP salonu", "bar": "bar vagonu", "yuk": "yük vagonu"}


static func info(id: String) -> Array:
	for group: Array in GROUPS:
		for item: Array in group[1]:
			if item[0] == id:
				return item
	return []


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
