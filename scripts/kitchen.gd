extends Node3D
## Personel vagonunun mutfağı: ocak, fırın, tost makinesi. Unutulan yemek yanar,
## yanan yemek yangın çıkarır; yangın söndürülmezse bütün treni sarar.

const U = preload("res://scripts/util.gd")
const Goods = preload("res://scripts/goods.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Builder = preload("res://scripts/train_builder.gd")

# --- Zorluk ayarları ---
const KEEP := 24.0          # hazır olduktan kaç sn sonra yanmaya başlar
const BURN := 12.0           # yanmaya başladıktan kaç sn sonra alev alır
const FIRE_START := 10.0    # yangının ilk şiddeti (yüzde)
const FIRE_GROW := 1.8      # yangın saniyede bu kadar büyür (100 = tren yandı)
const SPRAY_POWER := 20.0   # tüpün saniyede düşürdüğü şiddet
const TUBE_SECONDS := 9.0   # bir tüp kaç sn sıkar
const TUBES := 2            # duvardaki tüp sayısı (durakta yenilenir)
const FINE_FIRE := 8
const TURN_KEEP := 13.0      # ızgarada çevrilmeyen köfte kaç sn sonra yanar
const SPIT_KEEP := 70.0       # pişmiş döner ne kadar yanmadan döner
const PORTIONS := 4          # bir şiş etten çıkan döner
const TOGETHER := ["simit", "kuru"]      # fırına üçer üçer sürülen küçük şeyler
const FRIDGE_TIME := 85.0    # elektriksiz buzdolabında her şey kaç sn sonra bozulur
const FRIDGE_COOL := 25.0
const FLAME_AT := [0.0, 22.0, 38.0, 54.0, 70.0, 84.0]   # hangi alev kaçta çıkar

signal message(text: String, seconds: float)
signal burned_down

var day
var train
var _near_fire: CPUParticles3D
var slots: Array = []
var fire := 0.0             # 0: yangın yok
var tubes := TUBES
var spare := 0.0            # yarım bırakılıp asılan tüpte kalan sn

var _flames: Array = []     # {node, particles}
var _light: OmniLight3D
var _fire_smoke: CPUParticles3D
var _ding: AudioStreamPlayer
var _alarm: AudioStreamPlayer
var _crackle: AudioStreamPlayer
var _crackle_in := 0.0
var _warned := 0


## Vagonların sırası değişti: komşu vagona sıçrayan alev yeni komşuda çıkar.
func move_fire() -> void:
	var next: Node3D = train.cars[train.KITCHEN - 1]["node"]
	if _near_fire.get_parent() != next:
		_near_fire.reparent(next, false)


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_ding = Sfx.player(self, Sfx.bell(), -9.0)
	_ding.pitch_scale = 1.3
	_alarm = Sfx.player(self, Sfx.bell(), -4.0)
	_alarm.pitch_scale = 0.7
	_crackle = Sfx.player(self, Sfx.noise_burst(0.6, 5.0, 0.35, 0.9), -5.0)
	for spot: Dictionary in train.kitchen_slots:
		var slot := spot.duplicate()
		slot.merge({"item": "", "state": "empty", "t": 0.0, "model": null, "broken": false, "side": 1, "shape": "", "left": 0})
		slot["label"] = U.label(slot["car"], "", slot["pos"] + Vector3(0.12, 0.42 if not slot.has("spit") else 0.62, 0), 0.0021 if not slot.has("small") else 0.0016)
		slot["label"].billboard = BaseMaterial3D.BILLBOARD_ENABLED
		slot["smoke"] = _puff(slot["car"], slot["pos"] + Vector3(0, 0.15, 0), 14, 1.1, Color(0.9, 0.9, 0.92, 0.35), 0.045)
		slots.append(slot)
	var car: Node3D = train.cars[train.KITCHEN]["node"]
	var behind: Node3D = train.cars[train.KITCHEN - 1]["node"]
	var floor_y := Builder.FLOOR
	var at := [[car, Vector3(-0.95, floor_y + 1.0, -2.4)], [car, Vector3(-0.95, floor_y + 0.9, -0.7)],
			[car, Vector3(0.95, floor_y + 0.8, -1.6)], [car, Vector3(0.95, floor_y + 0.6, 1.4)],
			[car, Vector3(-0.95, floor_y + 0.6, 3.4)], [behind, Vector3(0.95, floor_y + 0.9, 4.6)]]
	for spot: Array in at:
		var p: CPUParticles3D = _puff(spot[0], spot[1], 26, 0.7, Color(1.0, 0.45, 0.08), 0.13)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		if spot[0] == behind:
			_near_fire = p
		p.emission_box_extents = Vector3(0.3, 0.05, 0.4)
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 0.9, 0.35, 0.95))
		ramp.set_color(1, Color(0.9, 0.15, 0.02, 0.0))
		p.color = Color.WHITE
		p.color_ramp = ramp
		p.initial_velocity_max = 1.6
		_flames.append(p)
	_fire_smoke = _puff(car, Vector3(0, floor_y + 1.9, -1.0), 30, 2.2, Color(0.1, 0.1, 0.1, 0.55), 0.22)
	_fire_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fire_smoke.emission_box_extents = Vector3(0.9, 0.1, 3.5)
	_fire_smoke.initial_velocity_max = 0.3
	_light = OmniLight3D.new()
	_light.position = Vector3(-0.4, floor_y + 1.4, -1.6)
	_light.light_color = Color(1.0, 0.45, 0.12)
	_light.omni_range = 6.0
	_light.visible = false
	car.add_child(_light)


## Vagonla birlikte giden duman / alev.
func _puff(parent: Node3D, at: Vector3, amount: int, life: float, color: Color, radius: float) -> CPUParticles3D:
	var p: CPUParticles3D = train._particles(parent, at, amount, life, color, radius)
	p.local_coords = true
	p.gravity = Vector3(0, 0.5, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.5
	return p


# ---------------------------------------------------------------- pişirme

func _name(id: String) -> String:
	return Goods.ITEMS[id]["name"]


## Tepside bu göze uygun malzeme varsa kimliğini döndürür.
func _fitting(slot: Dictionary, tray: Array) -> String:
	for id: String in slot["accepts"]:
		if tray.has(Goods.raw(id)):
			return id
	return ""


## Bakılan göz doluysa aynı aletin boş gözü (fırında üç, ocakta iki göz).
func _free_twin(slot: Dictionary, tray: Array) -> Dictionary:
	if slot["state"] in ["empty", "ready", "burning", "turn"] or slot.has("board") or slot.has("spit") or _fitting(slot, tray) == "":
		return slot
	var other := _empty_twin(slot)
	return slot if other.is_empty() else other


## Yükseltmesi alınmamış göz yoktur.
func active(slot: Dictionary) -> bool:
	return slot["needs"] == "" or train.has(slot["needs"])


func use(slot: Dictionary, player) -> void:
	if fire > 0.0:
		message.emit("Mutfak yanıyor! Önce yangını söndür.", 3.0)
		return
	if slot["broken"]:
		player.start_fix("mutfak|%d" % slots.find(slot))
		return
	if slot.has("board"):
		_use_board(slot, player)
		return
	if slot.has("spit") and slot["state"] == "ready":
		if player.tray.has("somun"):
			player.start_fix("pisir|%d|kes" % slots.find(slot))
		else:
			message.emit("Döner hazır! Tepsine somun ekmek al (depoda, sol rafta), sonra kes.", 3.5)
		return
	slot = _free_twin(slot, player.tray)
	match slot["state"]:
		"empty":
			var id := _fitting(slot, player.tray)
			if id == "":
				var names := PackedStringArray()
				for a: String in slot["accepts"]:
					if train.unlocked(a):
						names.append(Goods.ITEMS[Goods.raw(a)]["low"])
				if slot["accepts"][0] == "baklava":
					message.emit("Önce baklava tepsisini fırında pişir, sonra buraya getir: şerbetini çeksin.", 4.0)
				elif names.is_empty():
					message.emit("Sütlaç için buzdolabı da lazım (Cer Atölyesi).", 4.0)
				else:
					message.emit("%s için %s getir." % [slot["name"], " ya da ".join(names)], 4.0)
				return
			if id == "tost" and not train.powered("personel"):
				message.emit("Tost makinesine elektrik gelmiyor: PERSONEL sigortasını aç.", 4.0)
				return
			if id == "doner" and not train.powered("personel"):
				message.emit("Döner ocağına elektrik gelmiyor: PERSONEL sigortasını aç.", 4.0)
				return
			if id in ["cay", "kahve"] and day.water.why_dry(id) != "":
				message.emit("%s: %s yapılamaz. Durakta soldan inip hortumu tak." % [day.water.why_dry(id), Goods.ITEMS[id]["low"]], 4.0)
				return
			var many := _batch(slot, id, player.tray)
			player.start_fix("pisir|%d|%s%s" % [slots.find(slot), id, "|%d" % many if many > 1 else ""])
		"cooking":
			message.emit("Daha olmadı, %d sn var." % ceili(slot["t"]), 2.0)
		"turn":
			slot["side"] = 2
			slot["state"] = "cooking"
			slot["t"] = Goods.ITEMS[slot["item"]]["cook"]
			train._snd_clack.play()
		"ready":
			if player.tray.size() >= player.TRAY_SIZE:
				message.emit("Tepsi dolu. Teslim et ya da Q ile bırak.", 3.0)
				return
			var got := 0
			var name := _name(slot["item"])
			for one: Dictionary in _ready_with(slot):      # fırında pişenlerin hepsi birden alınır
				if player.tray.size() < player.TRAY_SIZE:
					player.tray.append(one["item"])
					_clear(one)
					got += 1
			player._refresh_tray()
			message.emit("%s tepside." % (name if got == 1 else "%d %s" % [got, name.to_lower()]), 2.0)
		"burning":
			message.emit("%s yanmış, çöpe gitti. Ucuz atlattın!" % _name(slot["item"]), 3.5)
			_clear(slot)


## Hazırlık oyunu bitti: malzeme tepsiden gider, yemek pişmeye başlar.
func put_in(index: int, id: String, player) -> void:
	if index < 0 or index >= slots.size() or fire > 0.0:
		return
	var slot: Dictionary = slots[index]
	if id == "hamburger":
		if player.tray.has("ekmek") and player.tray.has("kofte"):
			player.tray.erase("ekmek")
			player.tray.erase("kofte")
			player.tray.append("hamburger")
			player._refresh_tray()
			player.message.emit("Hamburger tepside.")
		return
	if id == "kes":
		_cut_doner(slot, player)
		return
	if not Goods.ITEMS.has(id) or not id in slot["accepts"] or not player.tray.has(Goods.raw(id)):
		return
	if slot["state"] != "empty" or slot["broken"]:      # bu arada arkadaşı kapmış olabilir
		slot = _free_twin(slot, player.tray)
		if slot["state"] != "empty" or slot["broken"]:
			player.message.emit("%s dolmuş, biraz bekle." % slot["name"])
			return
	if id in ["cay", "kahve"]:
		if day.water.why_dry(id) != "":
			return
		day.water.use(id)
	for i in _batch(slot, id, player.tray):
		var bay := slot if i == 0 else _empty_twin(slot)
		player.tray.erase(Goods.raw(id))
		bay["item"] = id
		bay["state"] = "cooking"
		bay["t"] = Goods.ITEMS[id]["cook"]
		bay["side"] = 1
		if bay.has("spit"):
			train.spit_on = true
		show_slot(bay)
	player._refresh_tray()


## Aynı aletin boş bir gözü; yoksa {}.
func _empty_twin(slot: Dictionary) -> Dictionary:
	for other: Dictionary in slots:
		if other["accepts"] == slot["accepts"] and other["needs"] == slot["needs"] and other["state"] == "empty" and not other["broken"]:
			return other
	return {}


## Tepsideki küçük hamurlardan kaçı birden sürülür? Ördek ve ocaktakiler tek tek.
func _batch(slot: Dictionary, id: String, tray: Array) -> int:
	if not id in TOGETHER:
		return 1
	var free: int = slots.filter(func(s): return s["accepts"] == slot["accepts"] and s["state"] == "empty" and not s["broken"]).size()
	return clampi(mini(free, tray.count(Goods.raw(id))), 1, 3)


## Bu gözle birlikte alınabilecek, pişmiş aynı şeyler.
func _ready_with(slot: Dictionary) -> Array:
	if not slot["item"] in TOGETHER:
		return [slot]
	var list: Array = slots.filter(func(s): return s != slot and s["item"] == slot["item"] and s["state"] == "ready" and s["accepts"] == slot["accepts"])
	list.push_front(slot)
	return list


# ---------------------------------------------------------------- döner ocağı

func _spit() -> Dictionary:
	for slot: Dictionary in slots:
		if slot.has("spit"):
			return slot
	return {}


## Döner ocağı ısıtıyor mu? Düğmesi açık ve personel sigortasında elektrik varsa.
func spit_hot() -> bool:
	return train.spit_on and train.has("doner") and train.powered("personel")


func switch_spit(player) -> void:
	if fire > 0.0:
		return
	train.spit_on = not train.spit_on
	train._snd_clack.play()
	if train.spit_on and not train.powered("personel"):
		player.message.emit("Düğme açık ama elektrik yok: PERSONEL sigortasına bak.")
	elif not train.spit_on and _spit()["state"] in ["ready", "burning"]:
		player.message.emit("Ocak kapandı: et yanmaz, istediğin zaman kes.")


func spit_prompt() -> String:
	return "[E] Döner ocağını %s   (%d kW)%s" % ["KAPAT" if train.spit_on else "AÇ", train.Loads.KW_MORE["doner"], "\nELEKTRİK YOK" if train.spit_on and not train.powered("personel") else ""]


func _show_spit() -> void:
	if train.spit_parts.is_empty():
		return
	var hot := spit_hot()
	train.spit_parts["heat"].emission_energy_multiplier = 1.3 if hot else 0.0
	train.spit_parts["heat"].albedo_color = Color(1.0, 0.3, 0.05) if hot else Color(0.16, 0.09, 0.07)
	train.spit_parts["led"].emission_energy_multiplier = 2.0 if hot else 0.0
	train.spit_parts["led"].albedo_color = Color(0.25, 1.0, 0.3) if hot else Color(0.2, 0.05, 0.04)
	train.spit_parts["key"].rotation.z = 0.45 if train.spit_on else -0.45


## Dönen şişten ekmek arası döner keser.
func _cut_doner(slot: Dictionary, player) -> void:
	if not player.tray.has("somun") or slot["state"] != "ready" or slot["item"] != "doner":
		return
	player.tray.erase("somun")
	player.tray.append("doner")
	player._refresh_tray()
	train._snd_clack.play()
	slot["left"] -= 1
	if slot["left"] <= 0:
		_clear(slot)
		train.spit_on = false      # şiş boşaldı: ocak kendiliğinden kapanır
	else:
		show_slot(slot)


## Hazırlık tahtası: ekmek ve pişmiş köfte tepsideyse hamburger dizilir.
func _use_board(slot: Dictionary, player) -> void:
	if not player.tray.has("ekmek"):
		message.emit("Hamburger için hamburger ekmeği (depoda, sol rafta) ve pişmiş köfte lazım.", 4.0)
	elif not player.tray.has("kofte"):
		message.emit("Arasına pişmiş köfte lazım: buzdolabından al, ızgarada iki yüzünü pişir.", 4.0)
	else:
		player.start_fix("pisir|%d|hamburger" % slots.find(slot))


func prompt(slot: Dictionary, tray: Array) -> String:
	if fire > 0.0:
		return "YANGIN!"
	if slot["broken"]:
		return "BOZUK: %s\n[E] Tamir et%s" % [slot["name"], "" if day.who().pocket["parca"] > 0 else " (yedek parça yok, uzun sürer)"]
	if slot.has("board"):
		if tray.has("ekmek") and tray.has("kofte"):
			return "[E] Hamburger hazırla"
		return "Hazırlık tahtası   hamburger: " + ("ekmek tamam, pişmiş köfte getir" if tray.has("ekmek") else ("köfte tamam, ekmek getir" if tray.has("kofte") else "ekmek + pişmiş köfte"))
	if slot.has("spit") and slot["state"] == "ready":
		return ("[E] Somun arası döner kes" if tray.has("somun") else "Döner hazır: somun ekmek getir, kes") + "   (%d porsiyon)" % slot["left"]
	slot = _free_twin(slot, tray)
	match slot["state"]:
		"empty":
			var id := _fitting(slot, tray)
			if id == "":
				var makes: Array = slot["accepts"].filter(func(a): return train.unlocked(a)).map(func(a): return Goods.ITEMS[a]["low"])
				return "%s (boş)%s" % [slot["name"], "   " + ", ".join(makes) if not makes.is_empty() else ""]
			var many := _batch(slot, id, tray)
			return "[E] %s: %s koy" % [slot["name"], ("%d " % many if many > 1 else "") + Goods.ITEMS[Goods.raw(id)]["low"]]
		"cooking":
			if slot.has("spit") and not spit_hot():
				return "Döner ocağı kapalı: yandaki düğmeden aç" if not train.spit_on else "Döner ocağına elektrik gelmiyor"
			return "%s: %s  %d sn" % [slot["name"], Goods.ITEMS[slot["item"]]["doing"], ceili(slot["t"])]
		"turn":
			return "[E] %s ÇEVİR" % ("Köfteyi" if slot["item"] == "kofte" else "Şişi")
		"ready":
			var ripe := mini(_ready_with(slot).size(), day.who().TRAY_SIZE - tray.size())
			return "[E] %s al" % (_name(slot["item"]) if ripe < 2 else "%d %s" % [ripe, _name(slot["item"]).to_lower()])
		"burning":
			return "[E] YANIYOR! Hemen al"
	return ""


func _clear(slot: Dictionary) -> void:
	if slot["model"] != null:
		slot["model"].queue_free()
	slot["model"] = null
	slot["left"] = 0
	slot["shape"] = ""
	slot["item"] = ""
	slot["state"] = "empty"
	slot["label"].text = ""
	slot["smoke"].emitting = false


# ---------------------------------------------------------------- yangın

func ignite(slot: Dictionary) -> void:
	fire = maxf(fire, FIRE_START)
	_warned = 0
	_alarm.play()
	train.spit_on = false
	for each: Dictionary in slots:      # ocakta ne varsa ziyan oldu
		_clear(each)
	slot["broken"] = true      # söndürülse bile tamir ister
	day.fine(FINE_FIRE, "Mutfakta yangın çıktı (%s)" % slot["name"])


## Küçük oyun bitti: alet yine çalışır.
func fix_slot(index: int, player) -> void:
	if index < 0 or index >= slots.size() or not slots[index]["broken"] or fire > 0.0:
		return
	var slot: Dictionary = slots[index]
	if player.pocket["parca"] > 0:
		player.pocket["parca"] -= 1
	slot["broken"] = false
	slot["label"].text = ""
	slot["smoke"].emitting = false
	_ding.play()


## Oyuncu tüpü sıkıyor.
func spray(delta: float, camera: Camera3D, player) -> void:
	if player.tube_left <= 0.0:
		return
	player.tube_left -= delta
	if player.tube_left <= 0.0:
		message.emit("Tüp bitti! Q ile bırak, duvardan yenisini al.", 4.0)
	if fire <= 0.0:
		return
	for i in _flames.size():
		if fire < FLAME_AT[i]:
			break
		var to: Vector3 = _flames[i].global_position + Vector3(0, 0.15, 0) - camera.global_position
		if to.length() < 5.0 and to.normalized().dot(-camera.global_basis.z) > 0.86 \
				and not player.blocked_by_door(_flames[i].global_position):
			fire = maxf(fire - SPRAY_POWER * delta, 0.0)
			if fire <= 0.0:
				_ding.play()
				message.emit("Yangın söndü ama alet bozuldu: yedek parçayla tamir et.", 5.0)
			return


func use_mount(player) -> void:
	if player.tube:
		player.drop_tube()
	elif tubes <= 0:
		message.emit("Tüp kalmadı! Durakta yenilenecek.", 4.0)
	else:
		tubes -= 1
		player.tube_left = spare if spare > 0.0 else TUBE_SECONDS
		spare = 0.0
		player.take_tube()
		message.emit("Yangın tüpü elinde. Alevlere bak, sol tıkı basılı tut.", 5.0)
	_show_tubes()


func return_tube(player) -> void:
	if player.tube_left > 0.5:      # dolu sayılırsa askıya geri
		tubes += 1
		spare = player.tube_left if player.tube_left < TUBE_SECONDS - 0.01 else 0.0
	player.tube_left = 0.0
	_show_tubes()


func _show_tubes() -> void:
	for i in train.tube_models.size():
		train.tube_models[i].visible = i < tubes


func restock() -> void:
	tubes = TUBES
	spare = 0.0
	for p in day.players:
		if p.tube:
			tubes = maxi(tubes - 1, 0)
			p.tube_left = TUBE_SECONDS
	_show_tubes()


# ---------------------------------------------------------------- görüntü

## Gözün üstündeki yazı ve duman.
## Gözde o an görünen model.
func _shape(slot: Dictionary) -> String:
	if slot["state"] == "empty" or slot["item"] == "":
		return ""
	if slot.has("board"):
		return ""
	if slot.has("spit"):
		return "doner_%d" % clampi(slot["left"], 1, 4) if slot["state"] in ["ready", "burning"] else "doner_ham"
	if Goods.ITEMS[slot["item"]].has("flip"):
		return slot["item"] + ("_yanik" if slot["state"] == "burning" else ("" if slot["state"] == "ready" else ("_yari" if slot["side"] == 2 or slot["state"] == "turn" else "_ham")))
	return Goods.ITEMS[slot["item"]]["pot"]


func show_slot(slot: Dictionary) -> void:
	var shape := _shape(slot)
	if slot["shape"] != shape:
		if slot["model"] != null:
			slot["model"].queue_free()
		slot["shape"] = shape
		slot["model"] = Goods.make(slot["car"], shape, slot["pos"]) if shape != "" else null
	if slot.has("spit") and slot["model"] != null and spit_hot():      # şiş döner
		slot["model"].rotation.y = fmod(Time.get_ticks_msec() * 0.0011, TAU)
	var label: Label3D = slot["label"]
	var smoke: CPUParticles3D = slot["smoke"]
	if slot["broken"]:
		label.text = "BOZUK"
		label.modulate = Color(1.0, 0.4, 0.2)
		smoke.color = Color(0.12, 0.12, 0.12, 0.5)
		smoke.emitting = true
		return
	match slot["state"]:
		"empty":
			label.text = ""
			smoke.emitting = false
		"cooking":
			if slot["item"] == "tost" and not train.powered("personel"):
				label.text = "ELEKTRİK YOK"      # tost makinesi sigortaya bağlı
				label.modulate = Color(1.0, 0.7, 0.2)
				return
			if slot.has("spit") and not spit_hot():
				label.text = "KAPALI" if not train.spit_on else "ELEKTRİK YOK"
				label.modulate = Color(1.0, 0.7, 0.2)
				smoke.emitting = false
				return
			label.text = "%d" % ceili(slot["t"]) if not Goods.ITEMS[slot["item"]].has("flip") else "%d. yüz  %d" % [slot["side"], ceili(slot["t"])]
			label.modulate = Color.WHITE
			smoke.color = Color(0.9, 0.9, 0.92, 0.3)
			smoke.emitting = slot["t"] < Goods.ITEMS[slot["item"]]["cook"] * 0.5
		"turn":
			label.text = "ÇEVİR!  %d" % ceili(slot["t"])
			label.modulate = Color(1.0, 0.75, 0.2)
			smoke.emitting = true
		"ready":
			if slot.has("board"):
				label.text = ""
				return
			label.text = ("HAZIR  %d" if not slot.has("small") else "HAZIR\n%d") % ceili(slot["t"])
			if slot.has("spit"):
				label.text = "%d porsiyon" % slot["left"] + ("\nocak kapalı" if not spit_hot() else ("" if slot["t"] > 20.0 else "\nyanacak  %d" % ceili(slot["t"])))
				smoke.emitting = spit_hot()
			label.modulate = Color(0.45, 1.0, 0.45) if slot["t"] > 6.0 or (slot.has("spit") and not spit_hot()) else Color(1.0, 0.7, 0.2)
		"burning":
			label.text = ("YANIYOR!  %d" if not slot.has("small") else "YANIYOR\n%d") % ceili(slot["t"])
			label.modulate = Color(1.0, 0.25, 0.15)
			smoke.color = Color(0.08, 0.08, 0.08, 0.8)
			smoke.emitting = true


func net_state() -> Array:
	var list: Array = []
	for slot: Dictionary in slots:
		list.append([slot["item"], slot["state"], ceilf(slot["t"]), slot["broken"], slot["side"], slot["left"]])
	return [list, snappedf(fire, 1.0), tubes, train.spit_on]


func net_apply(state: Array) -> void:
	for i in slots.size():
		var slot: Dictionary = slots[i]
		var now: Array = state[0][i]
		slot["item"] = now[0]
		slot["state"] = now[1]
		slot["t"] = now[2]
		slot["broken"] = now[3]
		slot["side"] = now[4]
		slot["left"] = now[5]
		show_slot(slot)
	fire = state[1]
	tubes = state[2]
	train.spit_on = state[3]
	_show_tubes()


# ---------------------------------------------------------------- her kare

## Elektrik yoksa buzdolabı ısınır; sonunda içindekiler bozulur.
func _update_fridge(delta: float) -> void:
	if not train.has("buzdolabi"):      # tel dolap elektrik istemez
		train.fridge_heat = 0.0
		return
	var on: bool = train.powered("personel")
	train.fridge_heat = clampf(train.fridge_heat + (-delta / FRIDGE_COOL if on else delta / FRIDGE_TIME), 0.0, 1.0)
	if train.fridge_heat >= 1.0:
		for id: String in Goods.COLD:
			if train.count[id] > 0:
				train.count[id] = 0
				train.show_stock(id)


func show_fridge() -> void:
	train.fridge_sign.text = "BOZULDU" if train.fridge_heat >= 0.99 else ("ISINIYOR!" if train.fridge_heat > 0.45 else "")


func update(delta: float) -> void:
	_update_fridge(delta)
	for slot: Dictionary in slots:
		if slot["broken"] or slot["state"] == "empty" or slot.has("board"):      # yangın hepsini boşaltmış olabilir
			show_slot(slot)
			continue
		if slot["item"] == "tost" and slot["state"] == "cooking" and not train.powered("personel"):
			show_slot(slot)
			continue
		if slot.has("spit") and not spit_hot():      # ocak kapalı: et ne pişer ne yanar
			if slot["state"] == "burning":
				slot["state"] = "ready"
				slot["t"] = 12.0
			show_slot(slot)
			continue
		slot["t"] -= delta
		show_slot(slot)
		match slot["state"]:
			"cooking":
				if slot["t"] <= 0.0:
					_ding.play()
					if Goods.ITEMS[slot["item"]].has("flip") and slot["side"] == 1:
						slot["state"] = "turn"
						slot["t"] = TURN_KEEP
					else:
						slot["state"] = "ready"
						slot["t"] = KEEP if not slot.has("spit") else SPIT_KEEP
						slot["left"] = PORTIONS if slot.has("spit") else 0
			"ready", "turn":
				if slot["t"] <= 0.0:
					slot["state"] = "burning"
					slot["t"] = BURN
					_alarm.play()
			"burning":
				if slot["t"] <= 0.0:
					ignite(slot)

	if fire > 0.0:
		fire += FIRE_GROW * delta
		_crackle_in -= delta
		if _crackle_in <= 0.0:
			_crackle_in = 0.45
			_crackle.volume_db = lerpf(-16.0, -2.0, fire / 100.0)
			_crackle.play()
		var steps := [40.0, 70.0]
		if _warned < steps.size() and fire > steps[_warned]:
			_warned += 1
			_alarm.play()
			message.emit("Yangın büyüyor, yolcular çığlık atıyor!" if _warned == 1 else "Alevler yolcu vagonuna sıçradı! SON ŞANSIN!", 5.0)
		if fire >= 100.0:
			fire = 100.0
			burned_down.emit()
	show_fire()


func show_fire() -> void:
	show_fridge()
	_show_spit()
	_light.visible = fire > 0.0
	_light.light_energy = (0.8 + fire * 0.03) * (0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.02))
	_fire_smoke.emitting = fire > 15.0
	for i in _flames.size():
		_flames[i].emitting = fire > 0.0 and fire >= FLAME_AT[i]
