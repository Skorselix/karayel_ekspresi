extends Node3D
## Cephe hattı: pusudan açılan ateş, hava saldırısı ve megafon anonsları.
## Pusuda bütün ışıklar sönmeli, yolcular yere yatmalı; blok bitene kadar karartma sürer.

const U = preload("res://scripts/util.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Builder = preload("res://scripts/train_builder.gd")

# --- Zorluk ayarları ---
const RAID_CHANCE := 0.5          # bir ayakta pusu ihtimali (ilk günün ikinci ayağında hep çıkar)
const RAID_TIME := 13.0           # ilk işaretten ateşe kadar süre (sn), 1. gün
const RAID_TIME_MIN := 9.0
const BLIND_TIME := 5.0           # ışıklar sönünce kaç sn daha rastgele sıkarlar
const SEEN_TIME := 2.5            # karanlıkta yanan ışığı kaç sn sonra görürler
const SHOT_EVERY := Vector2(0.22, 0.5)
const HURT_CHANCE := 0.13         # yatmayan yolcunun bulunduğu vagona giren kurşunun yaralama ihtimali
const HURT_MAX := 3               # bir pusuda en çok kaç yolcu yaralanır
const PANE_CHANCE := 0.55
const PANE_MAX := 4
const PLAYER_CHANCE := 0.2        # ayakta duran makinistin bulunduğu vagona giren kurşunun vurma ihtimali (çömelene değmez)
const WARN_BLOCKS := 2.0          # telsiz pusuyu kaç blok önceden haber verir
const EARLY := 700.0              # anons bu kadar yol kala yapılırsa yersiz sayılmaz (m)
const REWARD_CALM := 5            # yarasız atlatılan pusu
const FINE_FALSE := 2             # tehlike yokken "yere yatın"
const BRACE_TIME := 45.0          # "sıkı tutunun" anonsunun etkisi
const BOMB_EVERY := Vector2(2.4, 4.2)
const COLD_AFTER := 40.0          # kırık camlı vagonda kaç sn sonra üşürler
const COLD_EVERY := 45.0
const FINE_COLD := 3

const SAYS := [["yat", "YERE YATIN!"], ["tutun", "SIKI TUTUNUN!"], ["kalk", "TEHLİKE GEÇTİ, YERİNİZE OTURUN"]]
const LIGHT_CAR := {"kabin": 0, "fener": 0}      # gerisi vagonun kendi adı

var active := true                # test için kapatılabilir
var day
var train
var track
var raid := {}                    # {block, state: planned/alarm/fire/dark, left, side}
var brace_left := 0.0
var lying := false
var _calm := 0.0
var _seen := 0.0
var _shot_in := 0.0
var _panes_hit := 0
var _hurt := 0
var _bomb_in := 0.0
var _hits := 0
var _cold := {}                   # vagon no -> üşüme süresi
var _up_in := -1.0
var _horn_time := 0.0
var _first := true
var _rng := RandomNumberGenerator.new()
const RAID_CALL := "{a} rayında PUSU var, düşman sırtta bekliyor! Orada sapma yok, haritaya kırmızıyla işaretle.\n\nOraya girmeden mikrofondan “Yere yatın” de, sonra panelden BÜTÜN ışıkları söndür. Sen de C’ye basılı tutup çömel, ayakta durana kurşun gelir.\n\nBlok bitene kadar ışık yakma. Çıkınca ışıkları aç, “Tehlike geçti” de."

var _guns: AudioStreamPlayer
var _gun_level := 0.0
var _shells: AudioStreamPlayer     # bombardımanın içindeyken dönen top sesi
var _shell_level := 0.0
var _voice: AudioStreamPlayer
var _glass: Array = []
var _bombs := {}
var _flares: Array = []


func setup(the_day) -> void:
	day = the_day
	train = day.train
	track = day.track
	_rng.randomize()
	_guns = Sfx.player(self, Sfx.file("baskin", true), -80.0, "Savas")
	_shells = Sfx.player(self, Sfx.file("top_atesi", true), -80.0, "Savas")
	_voice = Sfx.player(self, Sfx.file("megafon"), -5.0, "Savas")
	_voice.max_polyphony = 1
	for i in 3:
		_glass.append(Sfx.player(self, Sfx.file("cam_%d" % (i + 1)), -2.0, "Savas"))
	_bombs["isabet"] = [Sfx.player(self, Sfx.file("bomba_isabet"), 0.0, "Savas")]
	_bombs["yakin"] = [Sfx.player(self, Sfx.file("bomba_yakin"), -2.0, "Savas"), Sfx.player(self, Sfx.file("bomba_yakin"), -4.0, "Savas")]
	_bombs["uzak"] = []
	for i in 5:
		_bombs["uzak"].append(Sfx.player(self, Sfx.file("bomba_uzak_%d" % (i + 1)), -3.0, "Savas"))
	for i in 7:      # karşı sırttaki namlu alevleri
		var n := U.node(self)
		U.sphere(n, 0.35, Vector3.ZERO, U.glow(Color(1.0, 0.72, 0.25), 5.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		_flares.append(n)


# ---------------------------------------------------------------- planlama

func on_departure(leg: int) -> void:
	end_raid()
	if not active:
		return
	var forced: bool = day.state.day == 1 and leg == 1
	if forced or (not (day.state.day == 1 and leg == 0) and _rng.randf() < RAID_CHANCE):
		plan_raid(leg)


func plan_raid(leg: int, index: int = -1) -> void:
	if index < 0:
		var free: Array = [1, 3, 5].filter(func(i): return day.roads.event.is_empty() or day.roads.event["block"] != leg * track.LEG_BLOCKS + i)
		index = free[_rng.randi() % free.size()]
	raid = {"block": leg * track.LEG_BLOCKS + index, "state": "planned", "left": maxf(RAID_TIME - 0.5 * (day.state.day - 1), RAID_TIME_MIN),
			"side": 1.0 if _rng.randf() < 0.5 else -1.0, "called": false, "known": false}
	_calm = 0.0
	_seen = 0.0
	_panes_hit = 0
	_hurt = 0


func end_raid() -> void:
	raid = {}
	day.roads.hang_up("raid")
	train.show_horns("")


## Pusu ya da bombardıman sürüyor mu?
func danger() -> bool:
	return under_fire() or air_now() or day.events.rampage != null or day.events.standoff != null or day.riders.active()


## Telsizin haber verdiği tehlikeye az kaldı mı? (anons erken yapılabilir)
func expected() -> bool:
	var e: Dictionary = day.roads.event
	return (raid.get("known", false) and day.roads._ahead(track.block_start(raid["block"])) < EARLY) \
			or (e.get("type", "") == "hava" and e["known"] and day.roads._ahead(track.block_start(e["block"])) < EARLY)


func under_fire() -> bool:
	return raid.get("state", "planned") != "planned"


func air_now() -> bool:
	var e: Dictionary = day.roads.event
	return e.get("type", "") == "hava" and e.get("real", false) and not day.roads.on_bypass() and _in_block(e["block"])


func _in_block(block: int) -> bool:
	return track.block_of(train.distance) == block


# ---------------------------------------------------------------- anons

## Mikrofondan anons. index: SAYS sırası.
func say(index: int) -> void:
	if index < 0 or index >= SAYS.size():
		return
	if not train.powered("kabin"):
		day.notify(day.NO_POWER % "Mikrofon", 4.0)
		return
	var kind: String = SAYS[index][0]
	day.fx_all("anons|%d" % index)
	match kind:
		"yat":
			if not danger() and not expected():
				day.fine(FINE_FALSE, "Yersiz alarm verildi, yolcular korktu")
			_lie(true)
		"tutun":
			brace_left = BRACE_TIME
			day.announce("Yolcular sıkı tutunuyor.", 3.0)
		"kalk":
			if under_fire() or air_now():
				day.announce("Ateş altında kimse kalkmıyor!", 3.0)
				return
			_lie(false)


func _lie(down: bool) -> void:
	lying = down
	_up_in = -1.0
	for seat in train.seats:
		var person = seat["person"]
		if person != null and (not down or (person.is_seated() and not person.armed_now and person != day.events.rampage and not person.cuffed)):
			person.duck_in = _rng.randf_range(0.1, 1.3)
			person.duck_goal = down


## Megafon sesi ve yazısı (her oyuncunun kendi ekranında).
func show_say(index: int) -> void:
	train.show_horns(SAYS[index][1])
	_horn_time = 5.0
	_voice.play()


## Sarsıntıda tutunmayan ya da yatmayan yolculardan biri düşüp yaralanabilir.
func tumble() -> void:
	if brace_left > 0.0 or lying:
		return
	var list := _sitting(-1)
	if not list.is_empty() and _rng.randf() < 0.45:
		day.events.hurt_passenger(list[_rng.randi() % list.size()], true)


## Oturan, ayakta kalmış (yere yatmamış) yolcular. car: vagon sırası ya da -1.
func _sitting(car: int) -> Array:
	var list: Array = []
	for seat in train.seats:
		var p = seat["person"]
		if p != null and p.is_seated() and not p.duck_goal and p.status in ["new", "ok", "rejected"] and not p.armed_now \
				and (car < 0 or seat["car"] == train.cars[car]["node"]):
			list.append(p)
	return list


# ---------------------------------------------------------------- patlama

## Her oyuncuda görünen ve duyulan patlama. kind: isabet, yakin, uzak
func boom(at: Vector3, kind: String) -> void:
	var size: float = {"isabet": 1.0, "yakin": 1.6, "uzak": 3.0}[kind]
	var n := U.node(self, at)
	var light := OmniLight3D.new()
	light.position.y = 2.5
	light.light_color = Color(1.0, 0.6, 0.25)
	light.light_energy = 9.0
	light.omni_range = 45.0 if kind != "uzak" else 90.0
	n.add_child(light)
	var tween := n.create_tween().set_parallel()
	tween.tween_property(light, "light_energy", 0.0, 0.8)
	for k in 9:      # üst üste binen alev topları: parlar, kızarır, dağılır
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.disable_fog = true
		m.albedo_color = Color(1.0, 0.93, 0.65, 0.95) if k < 2 else Color(1.0, 0.55 - 0.04 * (k % 4), 0.12, 0.85)
		var a := k * 2.4
		var from := Vector3(cos(a) * 0.3, 0.5, sin(a) * 0.3) * size
		var blob := U.sphere(n, 1.0, from, m)
		blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blob.scale = Vector3.ONE * 0.1
		var late := 0.02 * k
		var life := 0.45 + 0.05 * (k % 4)
		tween.tween_property(blob, "scale", Vector3.ONE * _rng.randf_range(0.7, 1.25) * size, life * 0.5).set_delay(late).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(blob, "position", from + Vector3(cos(a) * 1.1, 0.6 + 0.35 * (k % 5), sin(a) * 1.1) * size, life).set_delay(late).set_ease(Tween.EASE_OUT)
		tween.tween_property(m, "albedo_color", Color(0.35, 0.1, 0.03, 0.0), life).set_delay(late + 0.08)
	if kind != "uzak":
		for info: Array in [[Color(0.13, 0.1, 0.07, 1.0), 70, 11.0, -9.8, 0.2, 1.9], [Color(0.24, 0.22, 0.2, 0.75), 34, 4.2, 0.9, 0.85, 4.0]]:
			var p: CPUParticles3D = train._particles(n, Vector3(0, 0.4, 0), info[1], info[5], info[0], info[4])
			p.one_shot = true
			p.explosiveness = 0.95
			p.spread = 34.0
			p.initial_velocity_min = info[2] * 0.35
			p.initial_velocity_max = info[2] * size
			p.gravity = Vector3(0, info[3], 0)
			p.emitting = true
	get_tree().create_timer(5.0, false).timeout.connect(n.queue_free)
	var list: Array = _bombs[kind]
	var sound: AudioStreamPlayer = list[_rng.randi() % list.size()]
	sound.pitch_scale = _rng.randf_range(0.93, 1.05)
	if kind == "uzak":      # ses ışıktan sonra gelir
		get_tree().create_timer(0.7, false).timeout.connect(sound.play)
	else:
		sound.play()


func glass_sound() -> void:
	_glass[_rng.randi() % _glass.size()].play()


func _boom_all(at: Vector3, kind: String) -> void:
	day.fx_all("boom|%s|%.1f|%.1f|%.1f" % [kind, at.x, at.y, at.z])


## Sigortanın aydınlattığı vagonun sırası.
func _car_of(fuse: String) -> int:
	if LIGHT_CAR.has(fuse):
		return LIGHT_CAR[fuse]
	if train.index_of(fuse) > 0:
		return train.index_of(fuse)
	for i in train.cars.size():
		if train.Loads.FUSE_OF.get(train.cars[i].get("id", ""), "") == fuse:
			return i
	return train.STORAGE


func _fits(pane: Dictionary, car_no: int, side: float) -> bool:
	return pane["state"] == 0 and (car_no == 0 or pane["car_no"] == car_no) and (side == 0.0 or pane["side"] == side)


## Bir vagonun sağlam camlarından birini kırar. car_no: 1, 2 ya da 0 (rastgele).
func break_pane(car_no: int = 0, side: float = 0.0) -> bool:
	var whole: Array = range(train.panes.size()).filter(func(i): return _fits(train.panes[i], car_no, side))
	if whole.is_empty():
		return false
	train.set_pane(whole[_rng.randi() % whole.size()], 1)
	day.fx_all("cam")
	return true


# ---------------------------------------------------------------- hava saldırısı

## Trene yakın ya da tam isabet bir bomba.
func drop_bomb(direct: bool) -> void:
	var s := _rng.randf_range(8.0, train.total_length - 4.0)
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var out := _rng.randf_range(2.6, 3.4) if direct else _rng.randf_range(11.0, 24.0)
	_boom_all(train.walker_transform(out * side, s, -0.2).origin, "isabet" if direct else "yakin")
	if direct:
		_hits += 1
		day.faults.crash(2, true)
		for i in 2:
			break_pane(0, side)
		day.fx_all("flash")
	else:
		train.jolt(0.35)
		if _rng.randf() < 0.35:
			break_pane(0, side)


func _update_air(delta: float) -> void:
	var e: Dictionary = day.roads.event
	if e.get("type", "") != "hava" or not e.get("real", false) or not _in_block(e["block"]):
		_bomb_in = 1.5
		_hits = 0 if e.is_empty() else _hits
		return
	_bomb_in -= delta
	if _bomb_in > 0.0:
		return
	if day.roads.on_bypass():      # sapmadan geçiyoruz: bombalar ana hatta düşer, uzaktan duyulur
		_bomb_in = _rng.randf_range(4.0, 7.5)
		var p: Vector3 = track.line_pos(train.distance + _rng.randf_range(-60.0, 260.0), -1)
		var away: Vector3 = (p - train.cars[2]["node"].global_position).normalized() * _rng.randf_range(90.0, 150.0)
		_boom_all(p + Vector3(away.x, 0, away.z), "uzak")
		return
	_bomb_in = _rng.randf_range(BOMB_EVERY.x, BOMB_EVERY.y)
	var into: float = fposmod(train.distance - track.block_start(e["block"]), track.length) / track.block_length
	var most: int = 1 if train.lit_fuses().is_empty() else 2      # karanlıkta tren zor vurulur
	drop_bomb(_hits < most and into > 0.2 and (_rng.randf() < 0.3 or (into > 0.6 and _hits == 0)))


# ---------------------------------------------------------------- pusu

func _update_raid(delta: float) -> void:
	if raid.is_empty() or day.phase != "driving":
		return
	var into: float = fposmod(train.distance - track.block_start(raid["block"]), track.length)
	if raid["state"] == "planned":      # ekrana yazı çıkmaz: telsiz söyler, harita gösterir, silah sesi duyulur
		if not raid["called"] and day.roads._ahead(track.block_start(raid["block"])) < track.block_length * WARN_BLOCKS:
			raid["called"] = true
			day.roads._call(RAID_CALL.format({"a": track.block_name(raid["block"])}), "raid")
		if into < 60.0:
			raid["state"] = "alarm"
			day.roads.hang_up("raid")
		return
	if into > track.block_length + 20.0 and into < track.length / 2.0:
		_raid_over()
		return
	var lit: int = train.lit_fuses().size()
	match raid["state"]:
		"alarm":
			raid["left"] -= delta
			if raid["left"] <= 0.0:
				raid["state"] = "fire" if lit > 0 else "dark"
				_calm = 0.0
		"fire":
			_calm = _calm + delta if lit == 0 else 0.0
			if _calm > BLIND_TIME:
				raid["state"] = "dark"
				_seen = 0.0
				return
			_shot_in -= delta
			if _shot_in <= 0.0:
				_shot_in = _rng.randf_range(SHOT_EVERY.x, SHOT_EVERY.y) * (1.0 if lit > 0 else 2.2) * lerpf(1.6, 0.9, minf(lit / 5.0, 1.0))
				_shot(lit > 0)
		"dark":
			_seen = _seen + delta if lit > 0 else 0.0
			if _seen > SEEN_TIME:
				raid["state"] = "fire"
				_calm = 0.0


## Bir kurşun: cam kırar, duvarı deler, ayakta kalanı yaralar.
func _shot(seen: bool) -> void:
	var targets: Array = train.lit_fuses().map(func(id): return _car_of(id)) if seen else range(1, train.cars.size())
	var i: int = targets[_rng.randi() % targets.size()]
	if i == 0 and _rng.randf() < 0.6:
		i = 1
	var side: float = raid["side"]
	var half: float = float(train.cars[i]["length"]) / 2.0 - 0.7
	var at := Vector3(1.47 * side, Builder.FLOOR + _rng.randf_range(0.3, 2.0), _rng.randf_range(-half, half))
	if i == 1:
		at.y = Builder.FLOOR + _rng.randf_range(0.15, 0.9)
	var no: int = train.cars[i].get("no", 0)
	var wagon := no > 0
	var soft := 0.5 if train.has("zirh") else 1.0      # çelik levhalar
	if i > 0:
		if wagon and at.y > Builder.FLOOR + 0.85 and at.y < Builder.FLOOR + 1.85:
			if _panes_hit < PANE_MAX and _rng.randf() < PANE_CHANCE * soft and break_pane(no, side):
				_panes_hit += 1
			at.y = Builder.FLOOR + 0.6
		train.add_hole(i, at)
	if wagon and _hurt < HURT_MAX and _rng.randf() < HURT_CHANCE * soft:
		var list := _sitting(i)
		if not list.is_empty():
			_hurt += 1
			day.events.hurt_passenger(list[_rng.randi() % list.size()], true)
	if seen:
		for p in day.players:
			if not p.down and not p.crouch and not p.on_platform() and _rng.randf() < PLAYER_CHANCE / day.players.size() \
					and p.pos.y > float(train.cars[i]["start"]) - 1.0 and p.pos.y < float(train.cars[i]["start"]) + float(train.cars[i]["length"]) + 1.0:
				day.player_hit(_rng.randf_range(9.0, 16.0), p)


func _raid_over() -> void:
	end_raid()
	_up_in = 20.0
	if _hurt == 0:
		day.reward(REWARD_CALM, "Pusu yarasız atlatıldı")
	else:
		day.announce("Silah sesleri arkada kaldı.", 4.0)


# ---------------------------------------------------------------- soğuk

## Kırık camlı vagonda yolcular üşür: ceza.
func _update_cold(delta: float) -> void:
	if day.phase != "driving":
		return
	for index: int in train.passenger_cars():
		var no: int = train.cars[index]["no"]
		var broken: int = train.broken_panes(no)
		if broken == 0 or under_fire():
			_cold[no] = minf(float(_cold.get(no, 0.0)), COLD_AFTER) if broken > 0 else 0.0
			continue
		var before := float(_cold.get(no, 0.0))
		_cold[no] = before + delta
		if before < COLD_AFTER * 0.5 and _cold[no] >= COLD_AFTER * 0.5:
			var list := _sitting(index)
			if not list.is_empty():
				var who = list[_rng.randi() % list.size()]
				day.say_to_all(who, "Üşüyorum, camı kapatın!")
				day.player._say(who, "Üşüyorum, camı kapatın!")
		if _cold[no] >= COLD_AFTER + COLD_EVERY:
			_cold[no] = COLD_AFTER
			var cold_people := _sitting(index).size()
			if cold_people > 0:
				day.fine(FINE_COLD, "%s: %d yolcu üşüdü (kırık cam)" % [train.car_title(no), cold_people])


# ---------------------------------------------------------------- her kare

func update(delta: float) -> void:
	brace_left = maxf(brace_left - delta, 0.0)
	if _up_in > 0.0:
		_up_in -= delta
		if _up_in <= 0.0 and lying and not danger():
			_lie(false)
	if day.phase == "driving":
		_update_air(delta)
		_update_raid(delta)
		_update_cold(delta)
	show_all(delta)


## Ses ve namlu alevleri: herkesin kendi bilgisayarında.
func show_all(delta: float) -> void:
	if _horn_time > 0.0:
		_horn_time -= delta
		if _horn_time <= 0.0:
			train.show_horns("")
	var state: String = raid.get("state", "")
	var goal := {"alarm": 0.12, "fire": 1.0}.get(state, 0.0) as float
	_gun_level = move_toward(_gun_level, goal, delta * 1.5)
	if _gun_level > 0.01:
		_guns.volume_db = linear_to_db(_gun_level) - 1.0
		if not _guns.playing:
			_guns.play(_rng.randf_range(0.0, 8.0))
	elif _guns.playing:
		_guns.stop()
	# Düşen top saldırısının içine girince baştan başlar, çıkınca söner
	_shell_level = move_toward(_shell_level, 1.0 if air_now() and day.phase == "driving" else 0.0, delta * (2.5 if air_now() else 0.5))
	if _shell_level > 0.01:
		_shells.volume_db = linear_to_db(_shell_level) - 3.0
		if not _shells.playing:
			_shells.play()
	elif _shells.playing:
		_shells.stop()
	for n: Node3D in _flares:
		n.visible = false
	if state in ["fire", "alarm"] and _rng.randf() < (0.5 if state == "fire" else 0.12):
		var n: Node3D = _flares[_rng.randi() % _flares.size()]
		n.global_position = train.walker_transform(raid["side"] * _rng.randf_range(38.0, 60.0), _rng.randf_range(-25.0, train.total_length + 15.0), _rng.randf_range(0.6, 3.0)).origin
		n.visible = true


func reset_station() -> void:
	end_raid()
	if lying:
		_lie(false)
	_cold.clear()


# ---------------------------------------------------------------- internet

func net_state() -> Dictionary:
	return {"raid": {} if raid.is_empty() else {"block": raid["block"], "state": raid["state"], "left": ceilf(raid["left"]), "side": raid["side"], "known": raid["known"]}, "lying": lying}


func net_apply(s: Dictionary) -> void:
	raid = s["raid"]
	lying = s["lying"]
