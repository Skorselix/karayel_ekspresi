extends RefCounted
## Yolcuların görünüşünü, kimliğini ve biletini üretir. Bazılarında bir sorun olur.

const Data = preload("res://scripts/data.gd")

const Talk = preload("res://scripts/talk.gd")

const SPY_SHARE := 0.4            # sorunluların ne kadarı evrakı temiz casus
const WEAPON_SHARE := 0.14        # sorunluların ne kadarı temiz evraklı ama valizinde ruhsatsız silah taşıyor
const PERMIT_CHANCE := 0.07       # ruhsatlı silah: suçsuz
const PROBLEM_CHANCE := 0.15      # sorunlu yolcu oranı (tek tek üretilenlerde; kalabalığın payı boarding.gd'de)
const MARK_CHANCE := 0.4          # yüzünde ben ya da yara izi olanlar
## Yüzdeki değişmeyen iz: kılık değiştiren de bunu gizleyemez.
const MARKS := ["", "sol yanağında ben", "sağ yanağında ben", "kaşında yara izi", "yanağında yara izi", "burnunda yara izi", "çenesinde yara izi"]
const KILLER_MOLE := 0.2          # gizli katilin yüzünde ben olma ihtimali
const KILLER_SCAR := 0.35         # ... yara izi olma ihtimali; gerisinde hiçbir iz yoktur
const HAIR_NAMES := ["siyah", "kumral", "sarı", "kır"]


static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var female := rng.randf() < 0.4
	return {
		"female": female,
		"hair": rng.randi_range(0, 3),
		"mustache": not female and rng.randf() < 0.5,
		"beard": not female and rng.randf() < 0.25,
		"glasses": rng.randf() < 0.22,
		"skin": rng.randi_range(0, 3),
		"shirt": rng.randi_range(0, 7),
		"pants": rng.randi_range(0, 3),
		"mark": rng.randi_range(1, MARKS.size() - 1) if rng.randf() < MARK_CHANCE else 0,
	}


## Kılık değiştirir: saçını boyar, bıyık, sakal ya da gözlükten bir ikisini değiştirir. Cinsiyet, ten ve iz kalır.
static func disguise(look: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var out := look.duplicate()
	while mini(out["hair"], 2) == mini(look["hair"], 2):      # siyah beyaz fotoğrafta da belli olsun
		out["hair"] = rng.randi_range(0, 3)
	var parts: Array = ["glasses"] if look["female"] else ["glasses", "mustache", "beard"]
	for i in (1 if look["female"] else 2):
		var what: String = parts.pop_at(rng.randi() % parts.size())
		out[what] = not look[what]
	return out


## Gerçeğine çok benzeyen ad: "Hasan oğlu Mehmet" → "Hasan oğlu Mahmut", "Karl Weber" → "Karl Wegner".
static func similar_name(name: String, rng: RandomNumberGenerator) -> String:
	var words := name.split(" ")
	var able: Array = range(words.size()).filter(func(i): return Data.TWINS.has(words[i]) or Data.TWINS.has(words[i].trim_suffix("a")))
	if able.is_empty():
		return name + " "
	var at: int = able[rng.randi() % able.size()]
	if Data.TWINS.has(words[at]):
		words[at] = _pick(Data.TWINS[words[at]], rng)
	else:      # Petrova, Volkova...
		words[at] = str(_pick(Data.TWINS[words[at].trim_suffix("a")], rng)) + "a"
	return " ".join(words)


static func _pick(list: Array, rng: RandomNumberGenerator) -> Variant:
	return list[rng.randi() % list.size()]


static func random_name(rng: RandomNumberGenerator, nation: String, female: bool) -> String:
	var n: Dictionary = Data.NATIONS[nation]
	var first: String = _pick(n["female" if female else "male"], rng)
	if nation == "osm":   # soyadı yok: "Hasan oğlu Mehmet", "Ali kızı Fatma"
		var father: String = _pick(n["male"], rng)
		while father == first:
			father = _pick(n["male"], rng)
		return "%s %s %s" % [father, "kızı" if female else "oğlu", first]
	var last: String = _pick(n["last"], rng)
	if female:
		last += n.get("female_suffix", "")
	return "%s %s" % [first, last]


## Gün sayısı <-> tarih (1970'ten önceki tarihler için kendi hesabımız).
static func to_days(date: Array) -> int:
	var d: int = date[0]
	var m: int = date[1]
	var y: int = date[2]
	if m <= 2:
		y -= 1
	var era := y / 400
	var yoe := y - era * 400
	var doy := (153 * (m + (-3 if m > 2 else 9)) + 2) / 5 + d - 1
	var doe := yoe * 365 + yoe / 4 - yoe / 100 + doy
	return era * 146097 + doe


static func from_days(z: int) -> Array:
	var era := z / 146097
	var doe := z - era * 146097
	var yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
	var y := yoe + era * 400
	var doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
	var mp := (5 * doy + 2) / 153
	var d := doy - (153 * mp + 2) / 5 + 1
	var m := mp + (3 if mp < 10 else -9)
	return [d, m, y + (1 if m <= 2 else 0)]


static func _allowed_nation(rng: RandomNumberGenerator, banned: Array) -> String:
	var weights := {"osm": 55, "alm": 16, "avu": 13, "bul": 14, "rus": 10, "ing": 5, "fra": 5}
	var total := 0
	for key in weights:
		if not banned.has(key):
			total += weights[key]
	var roll := rng.randi_range(1, total)
	for key in weights:
		if banned.has(key):
			continue
		roll -= weights[key]
		if roll <= 0:
			return key
	return "osm"


## day: Data.DAYS'ten biri. from: biniş durağı. destinations: gidilebilecek duraklar.
## wanted: boş değilse bu yolcu aranan kişidir.
## forced: "-" şansa bağlı, "temiz", "bozuk" (rastgele bir sorun) ya da sorunun adı.
static func make(rng: RandomNumberGenerator, look: Dictionary, day: Dictionary, from: String,
		destinations: Array, wanted: Dictionary = {}, forced: String = "-") -> Dictionary:
	var problem := ""
	if not forced in ["-", "temiz", "bozuk"]:
		problem = forced
	elif not wanted.is_empty():
		problem = "wanted"
	elif forced == "bozuk" or (forced == "-" and rng.randf() < PROBLEM_CHANCE):
		var choices: Array = day["problems"].filter(func(p): return p != "wanted" and p != "spy")
		var luck := rng.randf()
		problem = "spy" if luck < SPY_SHARE else ("weapon" if luck < SPY_SHARE + WEAPON_SHARE else _pick(choices, rng))
	if problem == "enemy" and day["banned"].is_empty():
		problem = "expired"

	var nation := _allowed_nation(rng, day["banned"])
	if problem == "enemy":
		nation = _pick(day["banned"], rng)
	if not wanted.is_empty():
		nation = wanted["nation"]
	var female: bool = look["female"]
	var name: String = random_name(rng, nation, female)
	if not wanted.is_empty():
		while name == wanted["name"]:
			name = random_name(rng, nation, female)
		if not wanted["alias"]:
			name = wanted["name"]
		elif not wanted.get("secret", false):      # sahte ad gerçeğini andırır
			name = similar_name(wanted["name"], rng)
	var today: int = to_days(day["date"])

	var photo := {"female": female, "hair": look["hair"], "mustache": look["mustache"],
			"beard": look["beard"], "glasses": look["glasses"], "skin": look["skin"], "mark": look.get("mark", 0)}
	var p := {
		"problem": problem,
		"nation": nation,
		"name": name,
		"ticket_name": name,
		"birth": int(day["date"][2]) - rng.randi_range(18, 62),
		"city": _pick(Data.NATIONS[nation]["cities"], rng),
		"expiry": from_days(today + rng.randi_range(20, 900)),
		"seal": nation,
		"photo": photo,
		"ticket_date": day["date"].duplicate(),
		"from": from,
		"to": _pick(destinations, rng),
		"armed": false,
	}

	match problem:
		"expired":
			p["expiry"] = from_days(today - rng.randi_range(3, 400))
		"name":
			p["ticket_name"] = similar_name(name, rng)
		"date":
			p["ticket_date"] = from_days(today - rng.randi_range(1, 40))
		"photo":
			var options := ["hair", "glasses"]
			if not female:
				options.append_array(["mustache", "beard"])
			var what: String = _pick(options, rng)
			if what == "hair":
				photo["hair"] = (int(look["hair"]) + rng.randi_range(1, 3)) % 4
			else:
				photo[what] = not look[what]
		"station":
			p["to"] = _pick(["Bağdat", "Halep", "Edirne", "Selanik", "Konya"], rng)
		"seal":
			while p["seal"] == nation:
				p["seal"] = _pick(Data.NATION_ORDER, rng)
		"city":
			var other := nation
			while other == nation:
				other = _pick(Data.NATION_ORDER, rng)
			p["city"] = _pick(Data.NATIONS[other]["cities"], rng)

	# Valiz: çoğu yolcunun vardır; bazılarının dibinde silah ya da gizli belge saklıdır
	var inside := ""
	if problem == "" and forced in ["-", "temiz"] and rng.randf() < PERMIT_CHANCE:
		inside = "ruhsatli"
	if problem == "weapon":
		inside = "silah"
	elif problem == "spy" and rng.randf() < 0.55:
		inside = "belge"
	elif problem == "wanted" and rng.randf() < 0.5:
		inside = "silah"
	p["problem"] = problem
	p["inside"] = inside
	p["bag"] = inside != "" or rng.randf() < 0.32

	# Bazı casuslar silahlıdır: indirmeye kalkarsan tabanca çekerler
	if day["problems"].has("wanted"):
		if problem == "wanted":
			p["armed"] = rng.randf() < 0.75
		elif problem in ["seal", "enemy", "photo"]:
			p["armed"] = rng.randf() < 0.22
		elif problem == "spy":
			p["armed"] = rng.randf() < 0.3
	var index := Data.DAYS.find(day)
	Talk.prepare(p, maxi(index, 0), day["date"], ["Haydarpaşa", "İzmit", "Eskişehir"], rng)
	return p


## Umum Müdürlük'ün bildirdiği aranan şahıs: adı, fotoğrafı ve suçu.
## alias: sahte adla geziyor; yalnız eşkalinden tanınır.
static func wanted_person(rng: RandomNumberGenerator, day: Dictionary, alias: bool, kind: String) -> Dictionary:
	var nation := _allowed_nation(rng, day["banned"])
	var look := random_look(rng)
	if kind == "firari" and look["female"]:      # asker kaçağı erkektir
		look = random_look(rng)
		while look["female"]:
			look = random_look(rng)
	return {"nation": nation, "look": look, "photo": look, "name": random_name(rng, nation, look["female"]), "alias": alias,
			"kind": kind, "crime": _pick(KINDS[kind]["crimes"], rng), "desc": describe(look), "caught": "", "secret": false}


## Adı bilinmeyen seri katil: elde yalnız eski bir fotoğrafı var, kılığını değiştirmiş.
static func secret_killer(rng: RandomNumberGenerator, day: Dictionary) -> Dictionary:
	var person := wanted_person(rng, day, true, "katil")
	var old: Dictionary = person["look"].duplicate()
	var luck := rng.randf()
	old["mark"] = rng.randi_range(1, 2) if luck < KILLER_MOLE else (rng.randi_range(3, MARKS.size() - 1) if luck < KILLER_MOLE + KILLER_SCAR else 0)
	person["photo"] = old
	person["look"] = disguise(old, rng)
	person["desc"] = describe(old)
	person["secret"] = true
	return person


## İlanda görünen ad.
static func title(person: Dictionary) -> String:
	return "ADI BİLİNMİYOR" if person.get("secret", false) and person["caught"] == "" else person["name"]


## Aranma sebepleri. Kelepçelenmezse her tür başka bir bela çıkarır (events.gd).
const KINDS := {
	"katil": {"title": "SERİ KATİL", "crimes": ["Galata cinayetleri", "üç jandarmayı vurma", "han odasında beş cinayet"]},
	"hirsiz": {"title": "HIRSIZ", "crimes": ["banka soygunu", "ordu ambarını soyma", "posta treni soygunu"]},
	"ajan": {"title": "DÜŞMAN AJANI", "crimes": ["köprü sabotajı", "telgraf hattı kesme", "düşmana haber sızdırma"]},
	"firari": {"title": "SAVAŞ KAÇAĞI", "crimes": ["cepheden firar", "sahte terhis kâğıdı", "silahıyla kaçma"]},
}


## Siyah beyaz fotoğrafta ayırt edilebilenler (sarı ile kır saç aynı görünür).
static func mug(look: Dictionary) -> String:
	return "%s %d %s %s %s" % [look["female"], mini(look["hair"], 2), look["mustache"], look["beard"], look["glasses"]]


## Eşkal metni: "kır saçlı, bıyıklı, sakalsız, gözlüklü erkek"
static func describe(look: Dictionary) -> String:
	var parts := PackedStringArray([HAIR_NAMES[look["hair"]] + " saçlı"])
	if not look["female"]:
		parts.append("bıyıklı" if look["mustache"] else "bıyıksız")
		parts.append("sakallı" if look["beard"] else "sakalsız")
	parts.append("gözlüklü" if look["glasses"] else "gözlüksüz")
	return ", ".join(parts) + (" kadın" if look["female"] else " erkek")
