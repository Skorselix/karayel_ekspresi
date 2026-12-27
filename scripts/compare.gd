extends RefCounted
## Evrakta tıklanan iki bilgiyi karşılaştırır.
## Sonuç: [tür, metin]. tür: "bad" uyumsuz, "ok" tutuyor, "info" bilgi, "none" ilgisiz.

const Data = preload("res://scripts/data.gd")
const Papers = preload("res://scripts/papers.gd")


## Söylenen sözün konusu: job (neden), dest (nerede), age/news/city/chat (sohbet).
static func topic(p: Dictionary, field: String) -> String:
	if field.begins_with("say"):
		return p["claims"][int(field.substr(3))]["key"]
	return field


static func check(p: Dictionary, face: Dictionary, day_data: Dictionary, first: String, second: String) -> Array:
	var a := topic(p, first)
	var b := topic(p, second)
	for swap in 2:
		var result := _pair(p, face, day_data, a, b, first if swap == 0 else second, second if swap == 0 else first)
		if not result.is_empty():
			return result
		var t := a
		a = b
		b = t
	return ["none", "Bu ikisinin birbiriyle ilgisi yok. Başka bir bilgiye tıkla."]


static func _pair(p: Dictionary, face: Dictionary, day_data: Dictionary, a: String, b: String, _fa: String, fb: String) -> Array:
	var today: int = Papers.to_days(day_data["date"])
	var year: int = day_data["date"][2]
	var age: int = year - int(p["birth"])
	match a + "+" + b:
		"today+birth":
			return ["info", "Kimliğe göre %d yaşında. Şimdi söylediği yaşa tıkla." % age]
		"birth+age":
			var said: int = p["claims"][2]["value"]
			return ["ok", "Yaş tutuyor: %d." % age] if said == age else ["bad", "UYUMSUZ YAŞ: %d dedi, kimliğe göre %d yaşında." % [said, age]]
		"today+age":
			var said: int = p["claims"][2]["value"]
			return ["info", "%d yaşındaysa %d doğumlu olmalı. Şimdi doğum yılına tıkla." % [said, year - said]]
		"today+expiry":
			var left: int = Papers.to_days(p["expiry"]) - today
			return ["ok", "Kimlik geçerli, %d gün daha var." % left] if left >= 0 else ["bad", "KİMLİĞİN SÜRESİ GEÇMİŞ: %d gün önce dolmuş." % -left]
		"today+ticket_date":
			return ["ok", "Bilet bugünün."] if Papers.to_days(p["ticket_date"]) == today else ["bad", "BİLET BUGÜNÜN DEĞİL."]
		"name+ticket_name":
			return ["ok", "Adlar aynı."] if p["name"] == p["ticket_name"] else ["bad", "UYUMSUZ AD: kimlikte %s, bilette %s." % [p["name"], p["ticket_name"]]]
		"to+dest":
			var place: String = p["claims"][1]["value"]
			return ["ok", "Durak tutuyor: %s." % place] if place == p["to"] else ["bad", "UYUMSUZ DURAK: %s dedi, bilette %s yazıyor." % [place, p["to"]]]
		"route+to":
			return ["ok", "%s bu hatta." % p["to"]] if p["to"] in Data.LINE else ["bad", "DURAK BU HATTA YOK: %s." % p["to"]]
		"route+from":
			return ["ok", "%s bu hatta." % p["from"]]
		"route+dest":
			return ["ok", "%s bu hatta." % p["claims"][1]["value"]]
		"nation+city":
			return ["ok", "%s, %s şehri." % [p["city"], Data.NATIONS[p["nation"]]["name"]]] if p["city"] in Data.NATIONS[p["nation"]]["cities"] \
					else ["bad", "UYUMSUZ MEMLEKET: %s, %s şehri değil." % [p["city"], Data.NATIONS[p["nation"]]["name"]]]
		"nation+banned":
			return ["bad", "YASAK TEBAA: %s." % Data.NATIONS[p["nation"]]["name"]] if p["nation"] in day_data["banned"] \
					else ["ok", "%s tebaası trende kalabilir." % Data.NATIONS[p["nation"]]["name"]]
		"nation+seal":
			return ["ok", "Mühür doğru: %s." % Data.NATIONS[p["nation"]]["name"]] if p["seal"] == p["nation"] \
					else ["bad", "SAHTE MÜHÜR: bu %s mührü." % Data.NATIONS[p["seal"]]["name"]]
		"photo+face":
			for key: String in ["hair", "mustache", "beard", "glasses", "skin", "female"]:
				if p["photo"][key] != face[key]:
					return ["bad", "UYUMSUZ FOTOĞRAF: %s tutmuyor." % {"hair": "saç rengi", "mustache": "bıyık", "beard": "sakal", "glasses": "gözlük"}.get(key, "yüz")]
			return ["ok", "Fotoğraf kendisine benziyor."]
		"city+hometown":
			return ["ok", "Memleketini doğru anlatıyor: %s." % p["city"]] if p["claims"][2]["ok"] else ["bad", "UYUMSUZ MEMLEKET: anlattığı yer %s değil." % p["city"]]
		"job+chat":
			return ["ok", "Mesleği ile sohbeti tutuyor."] if p["claims"][2]["ok"] else ["bad", "UYUMSUZ MESLEK: anlattıkları %s işi değil." % JOB_NAMES[p["claims"][0]["value"]]]
		"paper+news":
			return ["ok", "Havadisi gazeteyle tutuyor."] if p["claims"][2]["ok"] else ["bad", "UYUMSUZ HAVADİS: gazete öyle yazmıyor."]
	if a == "paper" and fb == "say2":
		return ["info", "Sohbette harpten söz etmemiş."]
	return []


const JOB_NAMES := {"terzi": "terzi", "doktor": "hekim", "ciftci": "çiftçi", "muallim": "muallim", "balikci": "balıkçı",
		"marangoz": "marangoz", "asci": "aşçı", "saatci": "saatçi"}
