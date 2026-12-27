extends Node3D
## Yol olayları ve telsiz: kütük, heyelan, buzlanma, haydut, yıkık köprü.
## Merkez telsizden haber verir; dinlemezsen olayla burun buruna gelirsin.

const U = preload("res://scripts/util.gd")
const Builder = preload("res://scripts/train_builder.gd")
const Passenger = preload("res://scripts/passenger.gd")

# --- Zorluk ayarları ---
const CHANCE := 0.7              # bir ayakta yol olayı çıkma ihtimali (ilk ayakta hep çıkar)
const CLEAR_TIME := 8.0          # kütük / taş temizleme, ray onarma (E basılı, sn)
const DIG_FAR := 33.0            # engelin bu kadar yakınında durmak yeter: gerisi yürünür (m)
const SOFT_HIT := 3.0            # m/sn: bundan yavaşsa çarpma hasarsız
const ICE_SPEED := 9.8           # m/sn (35 km/sa): buzda bunun üstü kaydırır
const ICE_GRACE := 3.0
const ROB_TIME := 16.0
const FINE_RESCUE := 10
const SOUND := "res://sesler/telsiz.ogg"
const SOUND_DB := -20.0

const CALL := {
	"kutuk": "{a} rayına fırtınadan kütük devrilmiş, yol kapalı.\n\n{b} sapmasını haritada işaretle. {p} biterken makasın önünde dur, inip kolu elle çevir. {n} başında ana hatta dönersin. Ya da kütüğün önünde dur, kürekle yoldan çek.",
	"haydut": "{a} civarında haydutlar yolu kesmiş, rayları söküyorlar.\n\nSakın girme! {b} sapmasını haritada işaretle, makasın önünde dur, inip kolu elle çevir. {n} başında ana hatta dönersin.",
	"kopru": "Gece deprem oldu. {a} üstündeki köprü YIKIK!\n\n{b} sapmasındaki köprü sağlam: haritada işaretle, makasın önünde dur, inip kolu elle çevir. {n} başında ana hatta dönersin.",
	"hava": "{a} rayına HAVA SALDIRISI ihtimali var, düşman tayyareleri havada.\n\nMümkünse {b} sapmasını haritada işaretle, makasın önünde dur, inip kolu elle çevir. Girersen ışıkları söndür, yolculara “Sıkı tutunun” de.",
	"buz": "{a} rayı baştan başa buz tutmuş. O blokta sapma yok.\n\nTabelayı görünce hızını 35 km/sa altına indir. Fren de zor tutar, erken davran.",
	"heyelan": "{a} ortasında heyelan var, rayda taşlar duruyor. Dolaşacak yol yok.\n\nTaşlara değmeden önünde dur, kürekle in ve yolu aç.",
}
const CHATTER := ["Hat açık görünüyor Karayel. Yolunuz açık olsun.",
		"Önünüzdeki hat temiz. Fırtına batıdan geliyor, feneri açık tutun.",
		"Merkezden Karayel'e: sefer tarifesinde değişiklik yok. İyi yolculuklar."]
const TITLES := {"kutuk": "KÜTÜK", "haydut": "HAYDUT", "kopru": "KÖPRÜ YIKIK", "buz": "BUZ", "heyelan": "HEYELAN", "hava": "HAVA SALDIRISI"}
const POINT_TIME := 2.4          # makas kolunu çevirme (E basılı, sn)
const DETOUR_TIME := 45.0        # sapmaya yollanınca tarifeye eklenen süre
const AIR_REAL := 0.85           # hava saldırısı ihbarının doğru çıkma ihtimali

var active := true               # test için kapatılabilir
var day
var train
var track
var event := {}                  # {type, block, line, at, call, state, known}
var calling := false             # telsiz çağrı bekliyor
var clearing := 0.0
var blocked := false             # tren engelin önünde duruyor

var marks: Array = []            # haritada işaretlenen sapmalar
var turning := 0.0
var calls: Array = []            # telsizde bekleyenler [metin, konu]; konu: "event", "raid" ya da ""
var _near_told := -1
var _chatter_in := -1.0
var _rob_left := 0.0
var _slip := 0.0
var _obstacle: Node3D
var _bandits: Array = []
var _piles: Array = []
var _radio: AudioStreamPlayer
var _first := true
var _last_type := ""
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	track = day.track
	_rng.randomize()
	for line in track.side_blocks.size():
		marks.append(false)
		train.interactables.append({"node": track.levers[line]["node"], "radius": 0.75, "kind": "points", "line": line, "ground": true})
	_radio = AudioStreamPlayer.new()
	if ResourceLoader.exists(SOUND):
		_radio.stream = load(SOUND)
	_radio.volume_db = SOUND_DB
	add_child(_radio)


# ---------------------------------------------------------------- planlama

func on_departure(leg: int) -> void:
	finish()
	hang_up()
	_chatter_in = -1.0
	if not active:
		return
	if (day.state.day == 1 and _first) or _rng.randf() < CHANCE:
		var types: Array = CALL.keys()
		if day.state.day == 1 and _first:
			types = ["kutuk"]
		types.erase(_last_type)
		plan(leg, types[_rng.randi() % types.size()])
		if event["line"] >= 0:
			day.time_left += DETOUR_TIME
	elif _rng.randf() < 0.6:
		_chatter_in = _rng.randf_range(30.0, 90.0)
	_first = false


## Bir ayağa olay koyar. index: ayağın kaçıncı bloğu (verilmezse türe göre seçilir).
func plan(leg: int, type: String, index: int = -1) -> void:
	finish()
	_last_type = type
	if index < 0:
		match type:
			"kopru":
				index = track.BRIDGE_BLOCK
			"kutuk", "haydut", "hava":
				index = track.SIDE_BLOCKS[_rng.randi() % track.SIDE_BLOCKS.size()]
			_:
				index = [3, 5][_rng.randi() % 2]
	var block: int = leg * track.LEG_BLOCKS + index
	var at := fposmod(track.block_start(block) + track.block_length / 2.0, track.length)
	event = {"type": type, "block": block, "line": track.side_of(block), "at": at,
			"call": leg * track.LEG_BLOCKS + maxi(0, index - 3), "state": "planned", "known": false, "real": type != "hava" or _rng.randf() < AIR_REAL}
	_obstacle = U.node(self)
	_obstacle.transform = track.line_transform(at, -1)
	if type in ["kutuk", "heyelan", "haydut"]:      # yanına yürüyüp temizlenir
		for x: float in [-1.7, 1.7]:
			var spot := U.node(_obstacle, Vector3(x, 0.55, 0))
			train.interactables.append({"node": spot, "radius": 1.35, "kind": "clear", "ground": true})
	match type:
		"kutuk":
			_make_log()
		"heyelan":
			_make_rocks()
		"haydut":
			_make_gap()
		"kopru":
			track.break_bridge(block, true)
		"buz":
			_make_ice(block)


func _make_log() -> void:
	var bark := U.mat(Color(0.3, 0.19, 0.1), 1.0)
	U.cyl(_obstacle, 0.42, 8.5, Vector3(0.6, 0.75, 0), bark, Vector3(0, 0.25, PI / 2), 0.3)
	U.cyl(_obstacle, 0.33, 0.04, Vector3(-3.55, 0.75, 1.05), U.mat(Color(0.75, 0.56, 0.35)), Vector3(0, 0.25, PI / 2))
	for i in 5:
		U.cyl(_obstacle, 0.08, 1.7, Vector3(1.8 + i * 0.6, 1.2, 0.5 - i * 0.2), bark, Vector3(0.6 * (i % 3 - 1), 0, 0.5), 0.02, 6)
		U.sphere(_obstacle, 0.75, Vector3(3.4 + i * 0.4, 1.2 + 0.2 * (i % 2), -0.6 + i * 0.2), U.mat(Color(0.12, 0.3, 0.15), 1.0))
	U.bake(_obstacle, [], false)


func _make_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 4:      # temizlendikçe öbek öbek eksilir
		_piles.append(U.node(_obstacle))
	for i in 26:
		var size := rng.randf_range(0.35, 1.1)
		U.box(_piles[i % 4], Vector3(size, size * 0.8, size), Vector3(rng.randf_range(-3.5, 1.6), size * 0.35 + rng.randf_range(0.0, 0.3), rng.randf_range(-2.2, 2.2)),
				U.mat(Color(0.36, 0.34, 0.31).darkened(rng.randf() * 0.3), 1.0), Vector3(rng.randf() * 3.0, rng.randf() * 3.0, rng.randf() * 3.0))
	U.bake(_obstacle, [], false)


## Sökülmüş raylar ve barikat.
func _make_gap() -> void:
	U.box(_obstacle, Vector3(2.3, 0.3, 5.5), Vector3(0, 0.24, 0), U.mat(Color(0.33, 0.29, 0.24), 1.0))
	var steel := U.mat(Color(0.42, 0.42, 0.45), 0.35, 0.8)
	U.box(_obstacle, Vector3(0.1, 0.12, 5.0), Vector3(2.7, 0.2, 0.6), steel, Vector3(0, 0.5, 0))
	U.box(_obstacle, Vector3(0.1, 0.12, 5.0), Vector3(-2.6, 0.2, -0.4), steel, Vector3(0, -0.7, 0))
	U.box(_obstacle, Vector3(3.4, 0.2, 0.25), Vector3(0, 1.0, -2.0), U.mat(Color(0.4, 0.25, 0.13)))
	for x: float in [-1.4, 1.4]:
		U.box(_obstacle, Vector3(0.18, 1.2, 0.18), Vector3(x, 0.6, -2.0), U.mat(Color(0.4, 0.25, 0.13)), Vector3(0.2, 0, 0))
	U.sphere(_obstacle, 0.13, Vector3(0, 1.25, -2.0), U.glow(Color(1.0, 0.2, 0.05), 3.0))
	U.bake(_obstacle, [], false)


func _make_ice(block: int) -> void:
	var ice := U.mat(Color(0.75, 0.86, 0.95), 0.08, 0.1).duplicate()
	var from: float = track.block_start(block)
	for i in 6:
		var a: float = from + track.block_length * i / 6.0
		track._extrude([[Vector2(-2.2, 0.16), Vector2(2.2, 0.16)]], ice, a, a + track.block_length / 6.0, 12.0, 220.0, -1, self)


## Olay bitti: engel kaldırılır, yol açılır.
func finish() -> void:
	if event.get("type", "") == "kopru":
		track.break_bridge(event["block"], false)
	event = {}
	blocked = false
	clearing = 0.0
	_slip = 0.0
	_rob_left = 0.0
	_piles.clear()
	if train != null:
		train.grip = 1.0
		for i in range(train.interactables.size() - 1, -1, -1):      # engelin tutamakları
			if train.interactables[i]["kind"] == "clear" and train.interactables[i].has("ground"):
				train.interactables.remove_at(i)
	for child in get_children():
		if child is Node3D:
			child.queue_free()
	_obstacle = null
	_bandits.clear()


# ---------------------------------------------------------------- telsiz

func _call(text: String, about: String = "") -> void:
	calls.append([text, about])
	calling = true


## about verilirse yalnız o konudaki çağrı düşer.
func hang_up(about: String = "*") -> void:
	calls = calls.filter(func(c): return about != "*" and c[1] != about)
	calling = not calls.is_empty()


## Telsizin sesi ve lambası: kabinin elektriği yoksa ikisi de susar.
func _ring_radio() -> void:
	var on: bool = calling and train.powered("kabin")
	if on and not _radio.playing:      # cevap verilene kadar cızırdar
		_radio.play()
	elif not on and _radio.playing:
		_radio.stop()
	train.radio_lamp.visible = on and fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.35


func answer() -> void:
	if day.guest:
		day.net.act("radio")
		return
	if not train.powered("kabin"):
		day.notify(day.NO_POWER % "Telsiz", 4.0)
		return
	if not calling:
		if not day.war.raid.is_empty() and day.war.raid.get("known", false):
			day.notify("Son çağrı: %s — PUSU." % track.block_name(day.war.raid["block"]), 5.0)
		elif not event.is_empty() and event["known"]:
			day.notify("Son çağrı: %s — %s." % [track.block_name(event["block"]), TITLES[event["type"]]], 5.0)
		else:
			day.notify("Telsizde yalnız cızırtı var.")
		return
	var call: Array = calls.pop_front()
	calling = not calls.is_empty()
	if call[1] == "event" and not event.is_empty():
		event["known"] = true
	elif call[1] == "raid" and not day.war.raid.is_empty():
		day.war.raid["known"] = true
	day.page("radio", "TELSİZ — MERKEZ", call[0], "Anlaşıldı, tamam")


func _event_text() -> String:
	var block: int = event["block"]
	var line: int = event["line"]
	return (CALL[event["type"]] as String).format({"a": track.block_name(block), "p": track.block_name(block - 1),
			"n": track.block_name(block + 1), "b": track.side_name(line) if line >= 0 else ""})


# ---------------------------------------------------------------- makas

## Trenin altından geçtiği makas çevrilemez.
func can_switch(line: int) -> bool:
	var from: float = track.block_start(track.side_blocks[line]) - 4.0
	var tail := fposmod(train.distance - from, track.length)
	return tail > track.block_length + train.total_length + train.lag + 8.0


## Haritada sapmayı işaretler; makas yerinde elle çevrilir.
func toggle_mark(line: int) -> void:
	if day.guest:
		day.net.act("mark", line)
		return
	marks[line] = not marks[line]
	_near_told = -1
	train._snd_clack.play()


## Makas kolunun başında E basılı.
func turn_points(line: int, delta: float) -> void:
	if not can_switch(line):
		if turning == 0.0:
			day.notify("Tren makasın üstünde, kol dönmüyor! Geri çekil.")
		turning = 0.001
		return
	turning += delta
	if turning < POINT_TIME:
		return
	turning = 0.0
	track.set_switch(line, not track.side_on[line])
	marks[line] = track.side_on[line]
	train._snd_clack.play()
	day.announce("Makas çevrildi: %s. Trene binip devam et." % (track.side_name(line) if track.side_on[line] else track.block_name(track.side_blocks[line])), 5.0)


func points_prompt(line: int) -> String:
	if turning > 0.01:
		return "Kolu çeviriyorsun...  %%%d" % roundi(turning / POINT_TIME * 100.0)
	return "[E] BASILI TUT: makası çevir   (şimdi: %s)" % (track.side_name(line) if track.side_on[line] else track.block_name(track.side_blocks[line]))


## Sapmadan mı gidiyoruz (ya da olayın sapması açık mı)?
func on_bypass() -> bool:
	return not event.is_empty() and event["line"] >= 0 and track.side_on[event["line"]]


## Sıradaki makasa kalan yol, işaretliyse ekrana yazılır.
func points_text() -> String:
	for line in marks.size():
		if marks[line] == track.side_on[line]:
			continue
		var d := _ahead(track.block_start(track.side_blocks[line]) - 14.0)
		if d < -9.0 or d > 900.0:
			continue
		if d < 420.0 and _near_told != line and absf(train.speed) > 1.0:
			_near_told = line
			day.announce("%s makasına yaklaşıyorsun. Kolun yanında dur, burundaki merdivenden inip çevir." % track.side_name(line), 6.0)
		return "\nMakas %s: %s" % [track.side_name(line), "%d m" % roundi(d) if d > 12.0 else "BURADA, DUR ve inip çevir!"]
	return ""


# ---------------------------------------------------------------- her kare

## Trenin burnundan noktaya kalan yol (eksi: geçildi).
func _ahead(at: float) -> float:
	return wrapf(at - train.distance, -track.length / 2.0, track.length / 2.0)


func update(delta: float) -> void:
	_ring_radio()
	if day.phase != "driving":
		return
	if _chatter_in > 0.0:
		_chatter_in -= delta
		if _chatter_in <= 0.0:
			_call(CHATTER[_rng.randi() % CHATTER.size()])
	if event.is_empty():
		return
	if event["state"] == "planned" and _ahead(track.block_start(event["call"])) <= 0.0:
		event["state"] = "called"
		_call(_event_text(), "event")
	var d := _ahead(event["at"])
	if calling and d < -5.0:
		hang_up("event")
	if event["type"] == "buz":
		_update_ice(delta)
		return
	if event["type"] == "hava":      # bombaları war.gd atar
		if d < -track.block_length / 2.0 - train.total_length:
			finish()
		return
	var bypass: bool = event["line"] >= 0 and track.side_on[event["line"]]
	if bypass or d < -8.0:
		blocked = false
		if d < -track.block_length:
			finish()
		return
	match event["type"]:
		"kutuk", "heyelan":
			_update_obstacle(d)
		"haydut":
			_update_bandits(d, delta)
		"kopru":
			_update_bridge(d)
	if not event.is_empty():
		var d2 := _ahead(event["at"])
		blocked = event["type"] != "kopru" and d2 < 7.0 and absf(train.speed) < 0.4 and _rob_left <= 0.0 \
				and (event["type"] != "haydut" or event["state"] == "robbed")


## Tren engelin içinden geçemez.
func _hold(at: float) -> void:
	train.distance = fposmod(at, track.length)
	train.speed = 0.0
	train.regulator = 0.0


func _update_obstacle(d: float) -> void:
	if d > 1.6 or train.speed <= 0.0:
		return
	var hit := absf(train.speed)
	_hold(event["at"] - 1.6)
	if hit < SOFT_HIT:
		train.jolt(0.2)      # hafif dokunuş
		day.notify("%s önünde durdun. Küreği al, trenden in ve temizle." % ("Kütüğün" if event["type"] == "kutuk" else "Taşların"), 6.0)
		return
	day.faults.crash(2 + clampi(int(hit / 5.0), 0, 3))
	day.fx_all("flash")
	day.notify("ÇARPIŞMA! %s tosladın, tren ağır hasarlı. Hasarlı yerleri tamir et." % ("Kütüğe" if event["type"] == "kutuk" else "Taşlara"), 9.0)
	finish()


## Engel önümüzde ve yanına yürünecek kadar yakın mı?
func can_clear() -> bool:
	return not event.is_empty() and event["type"] in ["kutuk", "heyelan", "haydut"] and not on_bypass() and absf(train.speed) < 0.1 \
			and _ahead(event["at"]) < DIG_FAR + 3.0 and _ahead(event["at"]) > -8.0 and _rob_left <= 0.0 and (event["type"] != "haydut" or event["state"] == "robbed")


## Kütük ve taş kürek ister; sökük ray elle döşenir.
func needs_shovel() -> bool:
	return event.get("type", "") != "haydut"


func clear_track(delta: float) -> void:
	if not can_clear():
		return
	clearing += delta
	_show_piles()
	if clearing >= CLEAR_TIME:
		day.announce("Raylar onarıldı, yol açık." if event["type"] == "haydut" else "Yol temizlendi, devam!", 4.0)
		finish()


## Temizlendikçe taşlar eksilir.
func _show_piles() -> void:
	for i in _piles.size():
		if is_instance_valid(_piles[i]):
			_piles[i].visible = clearing < CLEAR_TIME * (i + 1) / 5.0


func clear_prompt(shovel: bool) -> String:
	if needs_shovel() and not shovel:
		return "%s: önce kabindeki küreği al" % ("Kütük" if event.get("type", "") == "kutuk" else "Taşlar")
	var what: String = {"kutuk": "kütüğü kürekle yoldan it", "heyelan": "taşları kürekle", "haydut": "rayı onar"}.get(event.get("type", ""), "")
	return "[E] BASILI TUT: %s  %%%d" % [what, roundi(clearing / CLEAR_TIME * 100.0)]


func _update_bandits(d: float, delta: float) -> void:
	if event["state"] == "robbed":
		if d <= 1.6 and train.speed > 0.0:
			_hold(event["at"] - 1.6)
		return
	if _rob_left > 0.0:
		_hold(train.distance)
		_rob_left -= delta
		if _rob_left <= 0.0:
			_robbed()
		return
	if d < 130.0:                     # makinist sökük rayı görüp frene asılır
		train.regulator = 0.0
		train.brake = 1.0
		if d <= 1.6:
			_hold(event["at"] - 1.6)
		if absf(train.speed) < 0.2:
			_start_robbery()


func _start_robbery() -> void:
	_rob_left = ROB_TIME
	day.notify("HAYDUTLAR! Yolu kesmişler, depoyu soyuyorlar...", ROB_TIME)
	day.events._alarm.play()
	var middle: float = float(train.cars[train.STORAGE]["start"]) + 6.0
	for i in 3:
		var p := Passenger.new()
		add_child(p)
		p.setup(_rng, false, {"female": false, "hair": 0, "mustache": true, "beard": i != 1, "glasses": false,
				"skin": 2, "shirt": 0, "pants": 2, "thief": true, "rifle": i == 0})
		var from: Vector3 = train.walker_transform(12.0 + i, middle + i * 1.5, -0.3).origin
		var to: Vector3 = train.walker_transform(2.4, middle + i * 1.5, -0.3).origin
		p.position = from
		p.walk([to], 2.6, func(): p.show_loot(true); p.walk([from], 2.0, Callable(), 4.0))
		_bandits.append(p)


func _robbed() -> void:
	event["state"] = "robbed"
	var lost := 0
	for id: String in train.count:
		lost += train.take_stock(id, ceili(train.count[id] * 0.5))
	var loot: int = clampi(day.cash / 3, 0, 25)
	day.pay_cash(loot, "Haydutlar aldı")
	day.notify("Haydutlar %d parça mal ve kasadan %d kr götürdü. Sökük raya yanaş, in ve rayı onar." % [lost, loot], 9.0)
	for p in _bandits:
		if is_instance_valid(p):
			p.queue_free()
	_bandits.clear()


func _update_bridge(d: float) -> void:
	var edge: float = d - track.BRIDGE_HALF
	if edge > 3.0 or train.speed <= 0.0:
		return
	var hit := absf(train.speed)
	if hit < SOFT_HIT:
		_hold(event["at"] - track.BRIDGE_HALF - 3.0)
		event["known"] = true
		day.notify("Köprü yok! Geri git, makasın önünde dur, inip kolu %s sapmasına çevir." % track.side_name(event["line"]), 7.0)
		return
	# Tren uçuruma sarkar; yardım treni makasın gerisine çeker
	var line: int = event["line"]
	day.faults.crash(4)
	day.fx_all("flash")
	day.fine(FINE_RESCUE, "Yıkık köprüde yardım treni çağrıldı")
	day.time_left -= 60.0
	_hold(track.block_start(event["block"]) - 45.0)
	event["known"] = true
	track.set_switch(line, true)
	marks[line] = true
	hang_up()
	day.page("crash", "KÖPRÜ YIKIKTI!",
			"Lokomotifin burnu boşluğa sarktı. Yardım treni sizi makasın gerisine çekti ve makası %s sapmasına çevirdi.\n\nTren ağır hasarlı. Bir dakika kaybettin.\n\nTelsiz bunun haberini vermişti." % track.side_name(line),
			"Tamir edip devam", Callable(), true)


func _update_ice(delta: float) -> void:
	var from := -_ahead(track.block_start(event["block"]))
	if from < 0.0:
		return
	if from > track.block_length + train.total_length:
		finish()
		return
	train.grip = 0.55
	if from > track.block_length or absf(train.speed) < ICE_SPEED:
		_slip = move_toward(_slip, 0.0, delta)
		return
	if _slip >= 0.0 and _slip < 0.001:
		day.notify("BUZ! 35 km/sa altına in!", 3.0)
	_slip += delta
	if _slip > ICE_GRACE:
		_slip = -8.0
		train.speed *= 0.4
		day.faults.crash(2)
		day.fx_all("flash")
		day.notify("Tekerlekler buzda kaydı, tren sarsıldı! Hasarlı yerleri tamir et.", 7.0)


# ---------------------------------------------------------------- internet

func net_state() -> Dictionary:
	return {"event": event, "calling": calling, "blocked": blocked, "clearing": snappedf(clearing, 0.2), "sides": track.side_on.duplicate(), "marks": marks.duplicate()}


## Katılan oyuncuda: engeli kurar, telsizi çalar, makasları çevirir.
func net_apply(state: Dictionary) -> void:
	for line in state["sides"].size():
		if track.side_on[line] != state["sides"][line]:
			track.set_switch(line, state["sides"][line])
	var now: Dictionary = state["event"]
	if now.is_empty():
		if not event.is_empty():
			finish()
	else:
		if event.get("type", "") != now["type"] or event.get("block", -1) != now["block"]:
			plan(now["block"] / track.LEG_BLOCKS, now["type"], now["block"] % track.LEG_BLOCKS)
		event = now
	blocked = state["blocked"]
	marks = state["marks"]
	calling = state["calling"]
	clearing = state["clearing"]
	_show_piles()


func net_update() -> void:
	_ring_radio()
