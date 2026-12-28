extends Node3D
## Beklenmedik olaylar: depoya giren hırsız ve silah çeken şahıslar.

const Passenger = preload("res://scripts/passenger.gd")
const Goods = preload("res://scripts/goods.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Builder = preload("res://scripts/train_builder.gd")

const LOOT_TIME := 18.0         # hırsızın tezgâhta oyalanma süresi (sn)
const DRAW_TIME := 1.8          # silah çeken ilk kurşunu kaç sn sonra sıkar
const SHOT_EVERY := 1.9         # sonraki kurşunlar
const GUARD_TIME := 2.2         # duraktayken jandarma saldırganı kaç sn sonra vurur
const SHOTS := 6                # bu kadar sıkınca kaçar
const HIT_STILL := 0.65         # dururken vurulma ihtimali
const HIT_MOVING := 0.4         # koşarken
const HURT := Vector2(16.0, 26.0)          # bir kurşunun götürdüğü can
const SURRENDER := 0.65         # yakalanınca teslim olma ihtimali
const SURRENDER_AIMED := 0.9    # tabanca elindeyken
const WANTED_SURRENDER := 0.72  # aranan şahsın "Eller yukarı!" deyince teslim olma ihtimali
const HOLD_TIME := 6.0          # teslim olanı kelepçelemek için süre (sn)
const CUFF_TIME := 1.4          # E'yi basılı tutma süresi (sn)
const TROUBLE_AT := Vector2(80.0, 150.0)   # yola çıkınca kelepçesiz aranan kaç sn sonra bela çıkarır
const KILL_EVERY := 9.0         # katil kaç saniyede bir yolcu yaralar
const AIM_TIME := 3.6           # katilin sana nişan alma süresi
const KILLER_HP := 2            # katili indirmek için isabet
const KILLER_REWARD := 20
const BLEED_TIME := 110.0       # yaralı yolcunun dayanma süresi (sn)
const TREAT_TIME := 3.0         # yara sarma (E basılı, sn)
const SAVED_REWARD := 4         # kurtarılan yolcu
const FINE_VICTIM := 8          # ölen her yolcu
const FINE_DESERTER := 8
const FINE_THREAT := 5          # aranmayan yolcuya silah doğrultmak

var day                         # day.gd
var train
var thief = null
var thief_state := ""           # in, loot, out, surrender, down
var thief_item := ""
var _loot := 0
var standoff = null             # silah çekmiş kişi
var standoff_left := 0.0
var held = null                 # ellerini kaldırmış, kelepçe bekleyen aranan
var held_left := 0.0
var cuffing := 0.0
var rampage = null              # ateş açmış katil
var aim_left := 0.0
var _hp := 0
var _kill_left := 0.0
var _troubles: Array = []       # [kişi, kalan sn]
var wounded: Array = []         # [yolcu, kalan sn]
var treating := 0.0
var _shots := 0
var _lost := 0.0
var _guard_in := 0.0

var _spawn_in := -1.0
var _loot_left := 0.0
var _rng := RandomNumberGenerator.new()
var _alarm: AudioStreamPlayer


func setup(the_day) -> void:
	day = the_day
	train = day.train
	_rng.randomize()
	_alarm = Sfx.player(self, Sfx.noise_burst(0.25, 14.0, 0.7, 0.9), -5.0)


func plan_thief(delay: float) -> void:
	_spawn_in = delay


func _storage() -> Dictionary:
	return train.cars[train.STORAGE]


## Dolu raflardan birini seçer.
func _pick_loot() -> String:
	var full: Array = train.count.keys().filter(func(id): return train.count[id] > 0 and Goods.home(id) == "depo")
	return full[_rng.randi() % full.size()] if not full.is_empty() else "su"


func spawn_thief() -> void:
	if thief != null:
		return
	var car := _storage()
	var start: float = car["start"]
	var length: float = car["length"]
	thief_item = _pick_loot()
	var side: float = train.shelf[thief_item]["side"]
	var counter: float = start + length / 2.0 + float(train.shelf[thief_item]["z"])

	thief = Passenger.new()
	add_child(thief)
	thief.setup(_rng, false, {"female": false, "hair": 0, "mustache": _rng.randf() < 0.5, "beard": true,
			"glasses": false, "skin": 2, "shirt": 0, "pants": 2, "thief": true})
	thief.walk_rail(train, Vector2(0.7, start + length + 0.55),
			[Vector2(0.0, start + length + 0.3), Vector2(0.0, start + length - 0.6),
			Vector2(0.0, counter), Vector2(0.42 * side, counter)], 1.5, _start_loot)
	thief._delay = 0.4      # kapının açılmasını bekler
	thief_state = "in"
	train.add_talk(thief)


func _start_loot() -> void:
	thief_state = "loot"
	_loot_left = LOOT_TIME
	day.notify("Depodan tıkırtılar geliyor... (en arka vagon)", 6.0)


func _leave() -> void:
	thief_state = "out"
	_loot = train.take_stock(thief_item, 4)
	thief.show_loot(true)
	var car := _storage()
	var end: float = car["start"] + car["length"]
	thief.walk_rail(train, thief.rail_pos, [Vector2(0.0, thief.rail_pos.y), Vector2(0.0, end - 0.6),
			Vector2(0.0, end + 0.3), Vector2(0.7, end + 0.55)], 1.3, _escaped)


func _escaped() -> void:
	day.fine(10, "Depo soyuldu (%s)" % Goods.ITEMS[thief_item]["low"])
	day.notify("Hırsız balkondan atlayıp kaçtı!", 5.0)
	_remove_thief()


func _remove_thief() -> void:
	if thief == null:
		return
	if standoff == thief:
		standoff = null
	train.remove_talk(thief)
	thief.queue_free()
	thief = null
	thief_state = ""


## Oyuncu hırsıza E bastı.
func confront(aimed: bool) -> void:
	if thief == null or thief_state in ["surrender", "cuffed", "down"] or standoff == thief:
		return
	if _rng.randf() > (SURRENDER_AIMED if aimed else SURRENDER):
		start_standoff(thief)
		return
	if held != null:
		day.notify("Önce elindekini kelepçele!")
		return
	thief.stop()
	thief.face_rail(day.who().pos)
	thief.hands_up = true
	thief_state = "surrender"
	_recover()
	held = thief
	held_left = HOLD_TIME
	cuffing = 0.0
	day.notify("“Aman vurma makinist bey! Teslim oluyorum.”  E'yi BASILI TUT: kelepçele.", 5.0)


func _recover() -> void:
	if thief != null and thief.has_loot:
		thief.show_loot(false)
		train.add_stock(thief_item, _loot)


# ---------------------------------------------------------------- kelepçelenmeyen arananlar

## Tren kalkınca: kelepçesiz her aranan için geri sayım başlar.
func on_departure() -> void:
	_troubles.clear()
	for seat in train.seats:
		var person = seat["person"]
		if person != null and person.papers["problem"] == "wanted" and person.papers["wanted"]["kind"] != "katil" and person.status in ["new", "ok", "rejected"]:      # katil: murder.gd
			_troubles.append([person, _rng.randf_range(TROUBLE_AT.x, TROUBLE_AT.y)])


func make_trouble(person) -> bool:
	var info: Dictionary = person.papers["wanted"]
	match info["kind"]:
		"hirsiz":
			if thief != null:
				return false
			day.orders.cancel_for(person)
			var s: float = train.s_of(person.global_position)
			var x: float = person.position.x
			person.seat["person"] = null
			var car := _storage()
			thief_item = _pick_loot()
			var side: float = train.shelf[thief_item]["side"]
			var counter: float = float(car["start"]) + float(car["length"]) / 2.0 + float(train.shelf[thief_item]["z"])
			thief = person
			thief_state = "in"
			person.set_marker("")
			person.walk_rail(train, Vector2(x, s), [Vector2(x, s - 0.5), Vector2(0, s - 0.5), Vector2(0, counter), Vector2(0.42 * side, counter)], 1.7, _start_loot)
			day.notify("Bir yolcu yerinden kalktı, arka vagonlara gidiyor...", 5.0)
		"ajan":
			for id: String in ["v1", "v2", "personel", "depo"]:
				train.set_fuse(id, false)
			day.faults.break_part("makine")
			day.notify("SABOTAJ! Ajan hatları kesti: vagonlar karardı, makine hasarlı!", 7.0)
			_troubles.append([person, 120.0])
		"firari":
			return day.runaway.start(person)
	return true


## Suçüstü yakalanan katil silahına sarılır, koridorda herkese ateş eder.
func start_rampage(person, text: String) -> void:
	if rampage != null or standoff != null:
		return
	day.orders.cancel_for(person)
	rampage = person
	_hp = KILLER_HP
	_kill_left = 3.0
	aim_left = AIM_TIME
	person.draw_weapon()
	person.get_up()
	_alarm.play()
	day.announce(text, 7.0)


func _update_troubles(delta: float) -> void:
	if day.phase != "driving" or not day.under_way():      # perondan uzaklaşmadan bela çıkmaz
		return
	for entry: Array in _troubles.duplicate():
		var person = entry[0]
		if not is_instance_valid(person) or person.status in ["arrested", "down", "wounded"] or person == thief:
			_troubles.erase(entry)
			continue
		if person == held or person == standoff or day.players.any(func(p): return p.inspecting == person):
			continue
		entry[1] -= delta
		if entry[1] <= 0.0:
			if person.is_seated() and not day.runaway.active() and make_trouble(person):
				_troubles.erase(entry)
			else:
				entry[1] = 5.0


## Yolcu kurşun yedi: yere düşer, süresi dolmadan sarılmazsa ölür.
func hurt_passenger(victim, quiet: bool = false) -> void:
	day.orders.cancel_for(victim)
	victim.fall(true)
	wounded.append([victim, BLEED_TIME])
	if not quiet or wounded.size() == 1:
		day.notify("Bir yolcu yaralandı! Depodan ilk yardım çantası al, yarasını sar.", 5.0)


func _update_wounded(delta: float) -> void:
	for entry: Array in wounded.duplicate():
		var person = entry[0]
		if not is_instance_valid(person) or person.status != "wounded":
			wounded.erase(entry)
			continue
		entry[1] -= delta
		person.set_marker("YARALI  %d" % ceili(entry[1]), Color(1.0, 0.45, 0.35))
		if entry[1] <= 0.0:
			wounded.erase(entry)
			person.fall()
			person.evaluated = true
			day.fine(FINE_VICTIM, "Yaralı yolcu kan kaybından öldü")


## Yaralıya bakıp E basılı.
func treat(person, delta: float, player) -> void:
	if player.pocket["ilkyardim"] <= 0:
		if treating == 0.0:
			day.notify("Cebinde ilk yardım yok. Depodan al.", 3.0)
		treating = 0.001
		return
	treating += delta
	if treating < TREAT_TIME:
		return
	treating = 0.0
	player.pocket["ilkyardim"] -= 1
	person.recover()
	person.set_marker("?" if person.status == "new" else ("OK" if person.status == "ok" else "X"), Color(0.6, 1.0, 0.6))
	day.reward(SAVED_REWARD, "Yaralı yolcu kurtarıldı")


## Ateş edenin görebildiği en yakın oyuncu (yoksa null): arada kapalı kapı olmayacak.
func _sees_player(shooter) -> Variant:
	var at: Vector3 = shooter.head.global_position
	var s: float = train.s_of(at)
	var best = null
	for p in day.players:
		if p.down or p.up != shooter.high() or absf(s - p.pos.y) > 12.0 or p.on_platform() or p.blocked_by_door(at):
			continue
		if best == null or absf(s - p.pos.y) < absf(s - best.pos.y):
			best = p
	return best


func _fire_at_player(shooter, target) -> void:
	_alarm.play()
	shooter.muzzle()
	if _rng.randf() < (HIT_MOVING if target.moving else HIT_STILL) * (0.45 if target.crouch else 1.0):
		day.player_hit(_rng.randf_range(HURT.x, HURT.y), target)
	else:
		day.tell(target, "Kurşun sıyırıp geçti!", 1.5)


func _update_rampage(delta: float) -> void:
	if rampage == null:
		return
	var car: Node3D = rampage.seat["car"]
	# koridorda bir ileri bir geri gezer
	if not rampage.is_walking():
		rampage.walk([Vector3(0, Builder.FLOOR, rampage.position.z), Vector3(0, Builder.FLOOR, _rng.randf_range(-4.2, 4.2))], 1.5)
	_kill_left -= delta
	if _kill_left <= 0.0:
		_kill_left = KILL_EVERY
		var victim = null
		for seat in train.seats:
			var p = seat["person"]
			if seat["car"] == car and p != null and p != rampage and not p.high() and p.is_seated() and not p.duck_goal and p.status not in ["down", "wounded"]:
				if victim == null or p.position.distance_to(rampage.position) < victim.position.distance_to(rampage.position):
					victim = p
		if victim != null:
			_alarm.play()
			rampage.muzzle()
			hurt_passenger(victim)
	# oyuncu aynı vagondaysa ona da nişan alır
	var prey = _sees_player(rampage)
	if prey != null:
		aim_left -= delta
		if aim_left <= 0.0:
			aim_left = SHOT_EVERY + 0.6
			_fire_at_player(rampage, prey)
	else:
		aim_left = AIM_TIME


## Tabanca elde, yolcuya "Eller yukarı!" denir.
func threaten(person) -> void:
	if standoff != null or person == held:
		return
	if held != null:
		day.notify("Önce elindekini kelepçele!")
		return
	if person.status in ["arrested", "down", "wounded"] or person == rampage or not person.is_seated():
		return
	day.orders.cancel_for(person)
	if person.papers["problem"] != "wanted":
		if not person.papers.has("threatened"):
			person.papers["threatened"] = true
			day.fine(FINE_THREAT, "Aranmayan yolcuya silah doğrultuldu")
		day.who()._say(person, "Aman! Ben bir şey yapmadım, makinist bey!")
		return
	if _rng.randf() > WANTED_SURRENDER:
		start_standoff(person)
		return
	held = person
	held_left = HOLD_TIME
	cuffing = 0.0
	person.hands_up = true
	person.set_marker("TESLİM", Color(1.0, 0.85, 0.3))
	day.who()._say(person, "Tamam, tamam! Ateş etme.")
	day.notify("Teslim oldu! E'yi BASILI TUT: kelepçele.", 4.0)


## Oyuncu E'yi basılı tutarken her kare çağrılır.
func cuff(delta: float) -> void:
	cuffing += delta
	if held == null or cuffing < CUFF_TIME:
		return
	var person = held
	held = null
	cuffing = 0.0
	person.put_cuffs()
	if person == thief:
		thief_state = "cuffed"
		if person.papers.has("wanted"):
			day.cross_out(person, "YAKALANDI")
		person.set_marker("KELEPÇELİ", Color(0.6, 0.85, 1.0))
		day.reward(8, "Hırsız suçüstü yakalandı, kelepçelendi")
		return
	person.status = "arrested"
	day.cross_out(person, "YAKALANDI")
	person.set_marker("KELEPÇELİ", Color(0.6, 0.85, 1.0))
	if person == day.runaway.person:
		day.runaway.cuffed(day.who())
		return
	day.notify("Kelepçelendi: %s. Sıradaki durakta jandarmaya teslim edilecek." % person.papers["wanted"]["name"], 6.0)


func start_standoff(person) -> void:
	if standoff != null:
		return
	standoff = person
	standoff_left = DRAW_TIME
	_shots = 0
	_lost = 0.0
	_guard_in = GUARD_TIME
	if person == thief:
		thief.stop()
		thief.face_rail(day.closest(thief.rail_pos.y).pos)
	else:
		_turn_to_player(person)
	day.orders.cancel_for(person)
	person.draw_weapon()
	_alarm.play()
	day.announce("SİLAH ÇEKTİ! 1 ile tabancanı çek ve ateş et!", 3.0)


## Koltuğunda oyuncuya döner.
func _turn_to_player(person) -> void:
	var seat_s: float = train.s_of(person.global_position)
	var foe = day.closest(seat_s)
	var to := Vector2(foe.pos.x - person.position.x, foe.pos.y - seat_s)
	person.rotation.y = atan2(-to.x, -to.y)


## Vurulan kişi olaylarla ilgiliyse burada işlenir (true döner).
func on_shot(person) -> bool:
	if person == rampage:
		_hp -= 1
		if _hp > 0:
			aim_left = AIM_TIME
			day.notify("İsabet! Hâlâ ayakta, bir daha!", 2.5)
			return true
		rampage = null
		person.fall()
		person.evaluated = true
		day.cross_out(person, "ÖLDÜRÜLDÜ")
		day.stats["caught"] += 1
		day.reward(KILLER_REWARD, "Seri katil etkisiz hale getirildi")
		return true
	if person == standoff:
		standoff = null
		person.fall()
		person.evaluated = true
		day.cross_out(person, "ÖLDÜRÜLDÜ")
		day.stats["caught"] += 1
		day.reward(15, "Silahlı şahıs etkisiz hale getirildi")
		day.notify("Şahıs etkisiz. Sıradaki durakta jandarma alacak.", 5.0)
		if person == thief:
			thief_state = "down"
			_recover()
		return true
	if person == thief:
		thief.fall()
		thief_state = "down"
		_recover()
		day.fine(day.FINE_SHOOT_UNARMED, "Silahsız hırsıza ateş edildi")
		return true
	return false


func update(delta: float) -> void:
	_update_troubles(delta)
	_update_rampage(delta)
	if day.phase == "over":
		return
	if _spawn_in >= 0.0:
		_spawn_in -= delta
		if _spawn_in < 0.0:
			spawn_thief()

	_update_wounded(delta)
	if standoff != null:
		_update_standoff(delta)
		return

	if held != null:
		held_left -= delta
		if held_left <= 0.0:
			var slipped = held
			held = null
			slipped.hands_up = false
			if slipped == day.runaway.person:
				day.runaway.slipped()
				return
			if slipped == thief:
				thief_state = "loot"
				_loot_left = 6.0
			day.notify("Fazla bekledin!", 2.0)
			start_standoff(slipped)

	if thief != null and thief_state == "loot":
		_loot_left -= delta
		if _loot_left <= 0.0:
			_leave()


## Silah çeken, vurulana kadar ateş eder. Kurşunu bitince ya da seni uzun süre göremeyince kaçar.
func _update_standoff(delta: float) -> void:
	if day.phase != "driving" and standoff != thief:      # duraktayız: jandarma karışır
		_guard_in -= delta
		if _guard_in <= 0.0 and day.boarding.guard_fire(standoff):
			guards_shot(standoff)
			standoff = null
			return
	if standoff == thief:
		thief.face_rail(day.closest(thief.rail_pos.y).pos)
	else:
		_turn_to_player(standoff)
	var prey = _sees_player(standoff)
	if prey == null:
		_lost += delta
		standoff_left = maxf(standoff_left, 0.8)
	else:
		_lost = 0.0
		standoff_left -= delta
		if standoff_left <= 0.0:
			standoff_left = SHOT_EVERY
			_shots += 1
			_fire_at_player(standoff, prey)
			if day.phase == "over":
				return
	if _shots >= SHOTS or _lost > 20.0:
		var attacker = standoff
		standoff = null
		if attacker == thief:
			_escaped()
		else:
			day.remove_person(attacker)
			day.fine(5, "Silahlı şahıs kaçtı")


## Jandarmanın vurduğu saldırgan.
func guards_shot(person) -> void:
	_alarm.play()
	person.fall()
	person.evaluated = true
	day.cross_out(person, "ÖLDÜRÜLDÜ")
	day.stats["caught"] += 1
	day.announce("Jandarma ateş etti: saldırgan etkisiz!", 5.0)


## Durağa varıldığında.
func on_station() -> void:
	_spawn_in = -1.0
	wounded.clear()
	if rampage != null:                   # jandarma pencereden vurur
		rampage.fall()
		rampage.evaluated = true
		day.cross_out(rampage, "ÖLDÜRÜLDÜ")
		rampage = null
		day.notify("Jandarma katili perondan vurdu.", 5.0)
	if held != null:                      # kelepçe yetişmedi ama jandarma kapıda
		held.hands_up = false
		if held != thief:
			held.status = "rejected"
		held = null
	if standoff != null and standoff != thief:
		guards_shot(standoff)            # perondaki jandarma pencereden vurur
		standoff = null
	if thief == null:
		return
	if thief_state in ["surrender", "cuffed", "down"]:
		if thief_state != "down" and thief.papers.has("wanted"):
			day.reward(day.WANTED_REWARD, "%s (aranan hırsız) teslim edildi" % thief.papers["wanted"]["name"])
		day.notify("Jandarma hırsızı depodan teslim aldı.")
		_remove_thief()
	else:
		_escaped()
