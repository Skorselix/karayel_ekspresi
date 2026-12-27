extends RefCounted
## Yolcu sorgusu. Üç soru vardır: neden, nerede, biraz sohbet.
## Masum yolcunun sözleri evrakla, mesleğiyle ve gazeteyle tutar.
## Casusun evrakı kusursuzdur; yalnız TEK bir sözü tutmaz. İpucu odur.

const Data = preload("res://scripts/data.gd")

const TRAIN_NAME := "Karayel"

const WELCOME := ["Karayel Ekspresi'ne hoş geldiniz. Evrakınızı alayım.",
		"Karayel'e hoş geldiniz efendim. Bir iki sorum olacak.",
		"Hoş geldiniz, Karayel Ekspresi. Kimlik ve bilet lütfen."]
const CALM := ["Hoş bulduk makinist bey, buyurun.", "Hoş bulduk. Evraklarım burada.", "Kontrol mü? Tabii, buyurun.",
		"Hoş bulduk evladım, bak bakalım.", "Kolay gelsin makinist bey."]
const NERVOUS := ["Hoş... hoş bulduk. Acele etseniz?", "Daha demin baktılar ya bana.",
		"Uzun sürer mi? Yorgunum da.", "Evraklar tamam, niye bakıyorsunuz ki?"]

## Aynı soru yeniden sorulunca cevabın başına gelir.
const GUN := ["O silah benim değil! Valizleri karıştırmışlar.", "Yollar tekin değil diye aldım... ruhsatı evde kaldı.", "Şey... rahmetli amcamın hatırası efendim."]
const PERMIT := ["Kır bekçisiyim efendim. Ruhsatım yanında, üstünde adım yazıyor.", "Avcıyım ben. Ruhsatı valizde, buyurun bakın."]
const SECRET := ["Ne belgesi? Onu ilk defa görüyorum!", "Ben... bir arkadaş emanet etti, içine bakmadım."]
const CLEAN := ["Valizimde yalnız çamaşır var efendim."]
const AGAIN := ["Dedim ya!", "Söyledim ya makinist bey:", "Yine mi? Peki:", "Kulağınız mı ağır işitiyor?", "Kaç kere diyeceğim:"]

## why: "Neden?" cevabı. talk: aynı mesleğin sohbeti. Casus, başka mesleğin sohbetini yapabilir.
const JOBS := {
	"terzi": {"why": ["Terziyim, sipariş üniformaları teslim edeceğim.", "Kumaş almaya gidiyorum, terzilik yaparım."],
		"talk": ["Bütün gece iğne tuttum, parmaklarım delik deşik.", "Prova yapmadan ceket kesilmez, ustam öyle öğretti."]},
	"doktor": {"why": ["Hekimim, hastaneye takviye çağırdılar.", "Bir hastam ağırlaşmış, muayeneye gidiyorum. Hekimim."],
		"talk": ["Koğuşta kırk yatak var, hepsi dolu. Nöbetten çıktım geldim.", "Tifüs yayılıyor; ellerinizi sık yıkayın, benden söylemesi."]},
	"ciftci": {"why": ["Tohumluk buğday bakmaya gidiyorum, çiftçiyim.", "Çift çubuk sahibiyim, öküz satın alacağım."],
		"talk": ["Bu sene yağmur geç düştü, başaklar cılız kaldı.", "Harmanı kaldıracak adam kalmadı köyde, hepsi askerde."]},
	"muallim": {"why": ["Muallimim, yeni mektebime tayin oldum.", "Mektebe kitap götürüyorum, muallimim ben."],
		"talk": ["Sınıfta altmış çocuk, üç alfabe. Yine de söktüler okumayı.", "Tebeşir tozundan sesim kısıldı, kusura bakmayın."]},
	"balikci": {"why": ["Balıkçıyım, ağ ipi alacağım.", "Tuzlu balık satmaya gidiyorum, balıkçıyım."],
		"talk": ["Lodos çıkınca üç gün denize açılamadık.", "Palamut bu sene bereketliydi, kayık su alacaktı az daha."]},
	"marangoz": {"why": ["Marangozum, köprü iskelesinde iş varmış.", "Kereste bakmaya gidiyorum, doğramacıyım."],
		"talk": ["Ceviz ağacını ağır ağır rendeleyeceksin, yoksa çatlar.", "Talaş ciğerime işledi, öksürüp duruyorum."]},
	"asci": {"why": ["Aşçıyım, kışla mutfağına alındım.", "Bir lokantada ocak başına geçeceğim, aşçıyım."],
		"talk": ["Yüz kişilik kazan kaynatmak sabır ister, dibi tutarsa yandın.", "Soğanı ince doğrayacaksın, gerisi kendi pişer."]},
	"saatci": {"why": ["Saatçiyim, istasyon saatini tamir edeceğim.", "Saat parçası almaya gidiyorum, saatçiyim."],
		"talk": ["Zemberek kırıldı mı o saat bir daha eski saat olmaz.", "Büyüteçle bakmaktan gözlerim bozuldu."]},
}

## Bilinen şehirler: [doğru söz, yanlış söz]
const CITY := {
	"İstanbul": ["Memlekette vapur düdüğüyle uyanırdım, Boğaz ayağımızın altındaydı.", "Memleketimde deniz yoktur, bozkırın ortasıdır."],
	"İzmir": ["Memlekette Kordon'da denize karşı otururduk.", "Memleketimde ömrümde deniz görmedim, her yer bozkır."],
	"Konya": ["Memleketimde ufka kadar ova, deniz yüzü görmedik.", "Çocukluğum memleketin limanında, vapurlara el sallayarak geçti."],
	"Bursa": ["Memlekette Uludağ'ın karı yaza kadar kalkmaz, ipek böceği beslerdik.", "Memleketim dümdüz çöldür, dağ nedir bilmezdik."],
	"Halep": ["Memlekette kapalı çarşıda sabun kokusu eksik olmaz.", "Memlekette evimizin önü Karadeniz'di, hamsi tutardık."],
	"Şam": ["Memlekette Emevi Camii'nin avlusunda koşardık.", "Memleketimde Boğaz vapurlarına binerdik her sabah."],
	"Trabzon": ["Memlekette hamsi çıktı mı bayram ederdik, evimiz denize bakar.", "Memleketim çöl kenarıdır, deve güderdik."],
	"Adana": ["Memlekette pamuk toplardık, sıcaktan damda yatardık.", "Memleketimde yaz nedir bilmeyiz, temmuzda kar yağar."],
	"Edirne": ["Memlekette Selimiye'nin minareleri her yerden görünür.", "Memlekette evimiz Akdeniz'e bakardı, portakal bahçemiz vardı."],
	"Ankara": ["Memlekette tiftik keçisi beslerdik, kışı ayaz olur.", "Memlekette iskelede balık ağı çekerdik."],
	"Berlin": ["Memleketim Berlin'de Spree kıyısında otururduk.", "Memleketimde evimizin penceresinden Eyfel Kulesi görünürdü."],
	"Viyana": ["Memlekette Tuna kıyısında vals çalınırdı.", "Memleketimde evimiz okyanus kıyısındaydı."],
	"Budapeşte": ["Memleketimi Tuna ikiye böler, köprülerini özledim.", "Memleketimde nehir yoktur, köprü de görmedim."],
	"Paris": ["Memlekette Eyfel Kulesi'ne bakarak büyüdüm.", "Memleketimde Tuna kıyısında gezerdik."],
	"Londra": ["Memlekette Thames'in sisi hiç kalkmaz.", "Memleketimde hep güneş vardır, sis nedir bilmem."],
}

## Her gün için gazeteyle [tutan, tutmayan] söz.
const NEWS := [
	["İngiltere ile Fransa da harp ilan etmiş, hepimize geçmiş olsun.", "Neyse ki Rusya ile aramız iyi, harp bize sıçramaz."],
	["Kafkaslarda kış pek ağırmış, askere acıyorum.", "Duydunuz mu, Bulgaristan çoktan harbe girmiş."],
	["Boğaz'da zırhlıları batırmışız, sokaklar bayram yeri.", "Yazık oldu, düşman donanması Boğaz'ı geçmiş diyorlar."],
	["Bulgarlar da bizim safa geçmiş, Berlin yolu açılacak.", "Bulgaristan'ın tarafsız kalması iyi oldu bence."],
	["Gelibolu boşalmış, düşman çekilip gitmiş çok şükür.", "Oğlum yazdı, Gelibolu'da düşman daha siperlerinde duruyor."],
	["Kut'ta koca bir İngiliz ordusu teslim olmuş.", "Kut'ta İngilizler kuşatmayı yarmış, öyle konuşuluyor."],
	["Çar tahtı bırakmış, Petrograd karışıkmış.", "Çar'ın yeri sağlam, Rusya'da yaprak kımıldamıyor."],
	["Rusya ile sulh imzalanmış, Kars geri geliyormuş.", "Rusya ile sulh olmaz artık, şarkta toplar susmaz."],
	["Bulgaristan silah bırakmış, işler kötüye gidiyor.", "Bulgar müttefikimiz Selanik'te hâlâ kahramanca çarpışıyor."],
	["Mütareke imzalanmış, nihayet evlere döneceğiz.", "Harp daha yıllar sürer, mütarekenin lafı bile yok."],
]


static func _pick(list: Array, rng: RandomNumberGenerator) -> Variant:
	return list[rng.randi() % list.size()]


## Evraka uygun cevapları hazırlar. p["problem"] "spy" ise bir tanesi çelişir ve
## p["tell"] çelişkinin açıklamasını tutar (durak raporunda görünür).
static func prepare(p: Dictionary, day_index: int, date: Array, route: Array, rng: RandomNumberGenerator) -> void:
	var spy: bool = p["problem"] == "spy"
	var job: String = _pick(JOBS.keys(), rng)
	var age: int = int(date[2]) - int(p["birth"])
	var kinds := ["age", "news", "job", "job"]
	if CITY.has(p["city"]):
		kinds.append_array(["city", "city"])
	var kind: String = _pick(kinds, rng)
	var tell := ""
	if spy:
		tell = "dest" if rng.randf() < 0.2 else kind

	var place: String = p["to"]
	if tell == "dest":
		var others: Array = route.filter(func(n): return n != p["to"] and n != p["from"])
		if others.is_empty():
			tell = kind
		else:
			place = _pick(others, rng)
			p["tell"] = "ineceğini söylediği durak biletinde yazmıyordu"
	var where: String = _pick(["%s'de ineceğim, bekleyenim var.", "%s, Allah nasip ederse.", "%s durağında ineceğim efendim."], rng)
	where = where.replace("%s'de", place + _locative(place)).replace("%s", place)

	var chat := ""
	var said_age := age
	match kind:
		"age":
			if tell == "age":
				said_age += rng.randi_range(9, 14) * (1 if age < 35 or rng.randf() < 0.5 else -1)
				p["tell"] = "%d yaşındayım dedi, kimliğine göre %d yaşında" % [said_age, age]
			chat = _pick(["%d yaşıma geldim, böyle kıtlık görmedim.", "Geçen ay %d yaşına bastım, evde ekmek bölüşüp kutladık.",
					"İnsan %d yaşında yollara düşer mi, düştük işte."], rng) % said_age
		"news":
			chat = NEWS[day_index][1 if tell == "news" else 0]
			if tell == "news":
				p["tell"] = "anlattığı havadis gazeteyle tutmuyordu"
		"city":
			chat = CITY[p["city"]][1 if tell == "city" else 0]
			if tell == "city":
				p["tell"] = "kimlikteki memleketini (%s) tanımıyordu" % p["city"]
		"job":
			var other := job
			if tell == "job":
				while other == job:
					other = _pick(JOBS.keys(), rng)
				p["tell"] = "söylediği meslekle anlattıkları tutmuyordu"
			chat = _pick(JOBS[other]["talk"], rng)
	p["hint"] = tell
	# Karşılaştırma ekranı için: her cevabın konusu ve doğru olup olmadığı
	var topic: String = {"age": "age", "news": "news", "city": "hometown", "job": "chat"}[kind]
	p["claims"] = [{"key": "job", "value": job}, {"key": "dest", "value": place},
			{"key": topic, "value": said_age, "ok": tell != kind}]
	p["answers"] = [_pick(JOBS[job]["why"], rng), where, chat]
	p["answers"].append(_pick({"silah": GUN, "ruhsatli": PERMIT, "belge": SECRET}.get(p.get("inside", ""), CLEAN), rng))
	p["asked"] = []
	p["welcome"] = _pick(WELCOME, rng)
	var nervous := rng.randf() < (0.4 if p["problem"] != "" else 0.18)    # masumlar da heyecanlanabilir
	p["greeting"] = _pick(NERVOUS if nervous else CALM, rng)


static func _locative(place: String) -> String:
	return {"Haydarpaşa": "'da", "İzmit": "'te", "Bağdat": "'ta", "Halep": "'te", "Konya": "'da", "Selanik": "'te"}.get(place, "'de")
