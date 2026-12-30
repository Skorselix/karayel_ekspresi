extends Node3D
## Bir iş günü: Haydarpaşa → İzmit → Eskişehir → Haydarpaşa.
## Duraklar, süre, evrak denetimi, cezalar, interkom ve gazete burada.

const Data = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const Papers = preload("res://scripts/papers.gd")
const Passenger = preload("res://scripts/passenger.gd")
const Track = preload("res://scripts/track.gd")
const Train = preload("res://scripts/train.gd")
const Player = preload("res://scripts/player.gd")
const Hud = preload("res://scripts/hud.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Boarding = preload("res://scripts/boarding.gd")
const Orders = preload("res://scripts/orders.gd")
const Events = preload("res://scripts/events.gd")
const Kitchen = preload("res://scripts/kitchen.gd")
const Goods = preload("res://scripts/goods.gd")
const Weather = preload("res://scripts/weather.gd")
const Faults = preload("res://scripts/faults.gd")
const Depot = preload("res://scripts/depot.gd")
const Roads = preload("res://scripts/roads.gd")
const MapUi = preload("res://scripts/map_ui.gd")
const Sounds = preload("res://scripts/sounds.gd")
const BulbUi = preload("res://scripts/bulb_ui.gd")
const InspectUi = preload("res://scripts/inspect_ui.gd")
const War = preload("res://scripts/war.gd")
const Luggage = preload("res://scripts/luggage.gd")
const RepairUi = preload("res://scripts/repair_ui.gd")
const MicUi = preload("res://scripts/mic_ui.gd")
const BagUi = preload("res://scripts/bag_ui.gd")
const Murder = preload("res://scripts/murder.gd")
const ClueUi = preload("res://scripts/clue_ui.gd")
const CaseUi = preload("res://scripts/case_ui.gd")
const Workshop = preload("res://scripts/workshop.gd")
const Staff = preload("res://scripts/staff.gd")
const ShopUi = preload("res://scripts/shop_ui.gd")
const BarUi = preload("res://scripts/bar_ui.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const Stories = preload("res://scripts/stories.gd")
const StoryUi = preload("res://scripts/story_ui.gd")
const Outpost = preload("res://scripts/outpost.gd")
const Water = preload("res://scripts/water.gd")
const Wc = preload("res://scripts/wc.gd")
const Hotel = preload("res://scripts/hotel.gd")
const CheckUi = preload("res://scripts/check_ui.gd")
const Runaway = preload("res://scripts/runaway.gd")
const Riders = preload("res://scripts/riders.gd")
const Freight = preload("res://scripts/freight.gd")
const FreightUi = preload("res://scripts/freight_ui.gd")
const LogUi = preload("res://scripts/log_ui.gd")

# --- Zorluk ayarları ---
const LEG_TIME := 355.0          # bir sonraki durağa süre (sn), 1. gün
const LEG_STEP := 4.0            # her gün bu kadar kısalır
const LEG_MIN := 305.0
const COMPANY_AID := 20          # her sabah kasaya eklenen şirket yardımı
const QUOTA := 40                # sefer sonunda idareye verilen, 1. gün
const QUOTA_STEP := 3            # her gün bu kadar artar
const QUOTA_MAX := 80
const WAIT_TIME := 60.0          # durakta kalkışa kadar tanınan süre (sn)
const WAIT_MORE := 45.0          # süre dolduktan sonra her bu kadar sn'de bir ceza daha
const REDOCK := 34.0             # kalktıktan sonra bu kadar metre içinde durursa yine perondayız
const MOVED := 0.6               # tren bu kadar metre gidince kalkmış sayılır
const RIDE_TIME := 1.6           # arabaya binince eve geçene kadar (sn)
const CRASH_PAUSE := 1.5         # kazadan sonra sayfa açılmadan geçen süre (sn)
const FINE_WAIT := 6             # vaktinde kalkmamak
const STOP_ZONE := 16.0          # perona bu kadar metre yakın durmak yeterli
const ORDER_STOP := 250.0        # durağa bu kadar kala yeni sipariş gelmez (m)
const FINE_SLIPPED := 4          # hiç bakmadığın bozuk evraklı her yolcu
const FINE_SLIPPED_MAX := 16     # ... bir durakta en çok
const TRASH_FREE := 4            # bu kadar çöp göz yumulur, fazlası temizlik puanını düşürür
const TRASH_COST := 0.035        # fazla her çöpün saniyede götürdüğü puan
const DIRTY := [[40.0, 8], [70.0, 4]]   # temizlik bunun altındaysa durakta kesilen ceza
const FINE_APPROVED := 10        # bozuk evraka "geçebilir" demek
const FINE_WRONG_REJECT := 8     # düzgün yolcuyu indirmek
const FINE_MISSED := 15          # durağı geçmek
const FINE_INTERCOM := 4         # interkoma bakmamak
const FINE_SHOOT_UNARMED := 25
const FINE_SHOOT_INNOCENT := 50
const CATCH_BONUS := 3           # yakalanan her sahte evrak / casus
const WANTED_REWARD := 25        # kelepçeli teslim edilen aranan
const NO_POWER := "%s çalışmıyor: kabinin elektriği yok. Panelden KABİN sigortasını aç."
const BLEED := 0.55               # yaralıyken saniyede giden can
const KILLER_DAYS := 0.8          # bir günde seri katil bulunma ihtimali (1. gün hep var)
const SECRET_SHARE := 0.7        # katilin adının bilinmeme, kılık değiştirmiş olma ihtimali
const ROUTE := [1, 2, 0]
const MATE_SHIRTS := [1, 2, 3, 4, 6, 7]

signal day_finished(result: Dictionary)
signal game_over(reason: String)

var state
var screens
# --- Birden çok oyuncu ---
var net = null               # net.gd; tek başına oynarken kapalıdır
var guest := false           # başkasının odasına katılmış ekran: hesap yapmaz, geleni gösterir
var players: Array = []      # oda sahibi + arkadaşların kopyaları (katılanda yalnız kendisi)
var actor = null             # o an işlenen oyuncu: ona özel mesajlar ona gider
var mates := {}              # ağ numarası -> öteki oyuncuların karakteri
var hud_state := {}          # katılanın ekran yazıları (oda sahibinden gelir)
var crowd: Node3D            # katılanda bütün yolcular burada durur
var ringing := false
var day_data: Dictionary
var track
var train
var boarding
var orders
var player
var hud
var events
var inspect
var kitchen
var weather
var faults
var depot
var roads
var map_ui
var bulb_ui
var sounds
var war
var luggage
var repair_ui
var mic_ui
var bag_ui
var murder
var clue_ui
var case_ui
var hygiene := 100.0         # vagonların temizlik puanı
var riders
var runaway                      # imdat frenini çekip kaçan savaş kaçağı
var hotel                        # otel vagonu: valizler, dolaplar, odalar, telefon
var check_ui                     # emanet kontrolü
var water                        # temiz su ve atık depoları, hortumlar
var wc                           # tuvaletler, yerlerin kiri
var stories                  # rüşvet teklifleri ve küçük hikâyeler
var story_ui
var outpost                  # köy, değirmen, karakol
var freight
var freight_ui
var log_ui
var job := {}                # yük vagonundaki teslimat {name, to, place, pay, fragile, hurt}
var delivered: Array = []    # durak raporuna yazılacak teslimatlar
var workshop
var staff
var shop_ui
var bar_ui
var cash := COMPANY_AID      # trenin kasası (depo vagonunda)
var quota := QUOTA
var cash_log: Array = []     # [tutar, sebep]
var posters: Array = []      # cepteki ilanlar
var printed: Array = []      # yazıcıda bekleyenler

var leg := 0                 # 0: İzmit'e, 1: Eskişehir'e, 2: Haydarpaşa'ya
var phase := "start"         # start, ready (kalkışa hazır), leaving (kapılar kapandı, tren kımıldamadı), driving, stopped, done, over
var time_left := LEG_TIME
var wait_left := WAIT_TIME   # durakta kalan süre
var no_rush := true          # ilk durak: geri sayım yok, istediğin zaman kalkarsın
var station_text := ""
var _ride := 0.0             # herkes arabada: geçen süre
var ledger: Array = []       # [tutar, sebep]  (ceza eksi, ikramiye artı)
var strikes := 0
var stats := {"checked": 0, "caught": 0, "slipped": 0, "wrong": 0}
var wanted: Array = []
var news_extras: Array = []
var messages: Array = []     # okunmamış interkom mesajları [başlık, metin]
var thief_leg := -1

var _rng := RandomNumberGenerator.new()
var _report_from := 0
var _missed := false
var _started := false
var _left_from := 0.0        # son kalkışta trenin yeri
var _warned := false
var _left_at := 0.0          # perondan kalkılan yer
var _stood := 0.0
var _resumed := false        # kalktıktan sonra peronda yeniden durduk
var _ring_timer := 0.0
var _unanswered := 0.0
var _intercom_fined := false
var _bell: AudioStreamPlayer
var _ring: AudioStreamPlayer
var _line: AudioStreamPlayer


func _ready() -> void:
	_rng.randomize()
	day_data = Data.DAYS[clampi(state.day - 1, 0, Data.DAYS.size() - 1)]
	weather = Weather.new()
	add_child(weather)
	track = Track.new()
	add_child(track)
	track.build()
	train = Train.new()
	if not guest:
		train.owned = state.owned.duplicate()
	add_child(train)
	train.setup(track)
	for id: String in Upgrades.WAGONS:
		if train.has(id):
			train.attach_wagon(id)
	train.arrange(state.order)
	train.give_starters(train.count.keys())
	train.refresh_kit()
	train.distance = fposmod(float(track.stations[0]["offset"]) - train.wagons_offset(), track.length)
	train.update(0.0)

	orders = Orders.new()
	add_child(orders)
	orders.setup(train)
	orders.day = self
	boarding = Boarding.new()
	add_child(boarding)
	boarding.setup(track, train, day_data, not guest)
	boarding.orders = orders
	_apply_level()
	boarding.finished.connect(_on_boarding_finished)
	cash = state.cash + COMPANY_AID
	cash_log.append([COMPANY_AID, "Şirket yardımı"])
	quota = mini(QUOTA + QUOTA_STEP * (state.day - 1), QUOTA_MAX)
	train.guest = guest
	crowd = Node3D.new()
	add_child(crowd)
	outpost = Outpost.new()
	add_child(outpost)
	outpost.setup(self)
	stories = Stories.new()
	add_child(stories)
	stories.plan(self)
	if not guest:
		boarding.stories = stories
		_spawn_passengers()

	player = Player.new()
	player.day = self
	player.guest = guest
	add_child(player)
	player.setup(train)
	players = [player]
	player.orders = orders
	hud = Hud.new()
	add_child(hud)
	events = Events.new()
	add_child(events)
	events.setup(self)
	faults = Faults.new()
	add_child(faults)
	faults.setup(self)
	depot = Depot.new()
	add_child(depot)
	depot.setup(self)
	roads = Roads.new()
	add_child(roads)
	roads.setup(self)
	map_ui = MapUi.new()
	add_child(map_ui)
	map_ui.setup(self)
	bulb_ui = BulbUi.new()
	add_child(bulb_ui)
	bulb_ui.setup(self)
	war = War.new()
	add_child(war)
	war.setup(self)
	luggage = Luggage.new()
	add_child(luggage)
	luggage.setup(self)
	boarding.luggage = luggage
	workshop = Workshop.new()
	add_child(workshop)
	workshop.setup(self)
	murder = Murder.new()
	add_child(murder)
	murder.setup(self)
	clue_ui = ClueUi.new()
	case_ui = CaseUi.new()
	runaway = Runaway.new()
	add_child(runaway)
	runaway.setup(self)
	riders = Riders.new()
	add_child(riders)
	riders.setup(self)
	water = Water.new()
	add_child(water)
	water.setup(self)
	wc = Wc.new()
	add_child(wc)
	wc.setup(self)
	hotel = Hotel.new()
	add_child(hotel)
	hotel.setup(self)
	boarding.hotel = hotel
	staff = Staff.new()
	add_child(staff)
	staff.setup(self)
	freight = Freight.new()
	add_child(freight)
	freight.setup(self)
	freight_ui = FreightUi.new()
	log_ui = LogUi.new()
	story_ui = StoryUi.new()
	repair_ui = RepairUi.new()
	mic_ui = MicUi.new()
	bag_ui = BagUi.new()
	shop_ui = ShopUi.new()
	bar_ui = BarUi.new()
	check_ui = CheckUi.new()
	for ui in [repair_ui, mic_ui, bag_ui, shop_ui, bar_ui, clue_ui, case_ui, freight_ui, log_ui, story_ui, check_ui]:
		add_child(ui)
		ui.setup(self)
	repair_ui.closed.connect(player.release_click)
	mic_ui.closed.connect(player.release_click)
	shop_ui.closed.connect(player.release_click)
	bar_ui.closed.connect(player.release_click)
	clue_ui.closed.connect(player.release_click)
	case_ui.closed.connect(player.release_click)
	freight_ui.closed.connect(player.release_click)
	log_ui.closed.connect(player.release_click)
	story_ui.closed.connect(player.release_click)
	check_ui.closed.connect(player.release_click)
	check_ui.decided.connect(func(id: int, index: int): _do_or_send("emanet", [id, index]))
	story_ui.picked.connect(func(index: int): _do_or_send("story", index))
	stories.setup()
	freight_ui.picked.connect(func(index: int): _do_or_send("freight", index))
	clue_ui.found.connect(func(data: String): _do_or_send("clue", data))
	case_ui.marked.connect(func(number: int): _do_or_send("suspect", number); case_ui.update())
	shop_ui.picked.connect(func(id: String): _do_or_send("buy", id))
	shop_ui.ordered.connect(func(tags: Array): _do_or_send("order", tags))
	bar_ui.finished.connect(func(id: String): _do_or_send("drink", id))
	repair_ui.finished.connect(func(job: String): _do_or_send("fixed", job))
	mic_ui.said.connect(func(index: int): _do_or_send("say", index))
	bag_ui.found.connect(func(id: int): _do_or_send("bag_found", id))
	bag_ui.closed.connect(func(id: int): player.release_click(); _do_or_send("bag_closed", id))
	map_ui.closed.connect(player.release_click)
	bulb_ui.closed.connect(player.release_click)
	bulb_ui.finished.connect(_on_bulb_changed)
	kitchen = Kitchen.new()
	add_child(kitchen)
	kitchen.setup(self)
	kitchen.message.connect(notify)
	kitchen.burned_down.connect(func(): _end_game("Mutfaktaki yangın söndürülemedi. Alevler vagondan vagona atladı, Karayel kül oldu."))
	inspect = InspectUi.new()
	add_child(inspect)
	inspect.decided.connect(decide)
	inspect.closed.connect(_on_inspect_closed)
	inspect.asked.connect(func(index: int): if guest: net.act("asked", index))

	player.message.connect(func(text: String): tell(player, text))
	orders.message.connect(announce)
	orders.patience = orders.PATIENCE - orders.PATIENCE_STEP * (state.day - 1)
	orders.expired.connect(func(item: String): notify("Bir yolcu %s beklemekten vazgeçti." % Goods.ITEMS[item]["low"]))
	time_left = leg_time()
	_bell = Sfx.player(self, Sfx.bell(), -6.0)
	_ring = Sfx.player(self, Sfx.file("interkom"), -7.0)
	_line = Sfx.player(self, Sfx.file("interkom_acik"), -11.0)
	_line.process_mode = Node.PROCESS_MODE_ALWAYS      # emir okunurken oyun durur, hat cızırdar
	sounds = Sounds.new()
	add_child(sounds)
	sounds.setup(self)

	train.refresh_kit()      # peron depolarının rafları da
	if guest:
		weather.enabled = false      # şimşekler oda sahibiyle aynı anda çakar
		phase = ""
		return
	if state.day > 1 and _rng.randf() < float(day_data["thief"]):
		thief_leg = _rng.randi_range(1, 2)
	_morning_briefing()
	stories.morning()
	boarding.start(0, -1)


func _spawn_passengers() -> void:
	# Her gün 2-3 aranan: ilk ikisi sabah emrinde, üçüncüsü yolda bildirilir. Çoğu gün biri seri katildir.
	var kinds: Array = Papers.KINDS.keys()
	for i in range(kinds.size() - 1, 0, -1):      # karıştır: hepsi farklı sebepten aransın
		var k := _rng.randi_range(0, i)
		var swap: String = kinds[i]
		kinds[i] = kinds[k]
		kinds[k] = swap
	if state.day == 1 or _rng.randf() < KILLER_DAYS:
		kinds.erase("katil")
		kinds.insert(0 if state.day == 1 else _rng.randi_range(0, 1), "katil")
	for i in (2 if state.day == 1 else _rng.randi_range(2, 3)):
		var person := _new_wanted(kinds[i])
		while wanted.any(func(w): return Papers.mug(w["look"]) in [Papers.mug(person["look"]), Papers.mug(person["photo"])] or Papers.mug(w["photo"]) == Papers.mug(person["photo"])):
			person = _new_wanted(kinds[i])
		person["known"] = false
		wanted.append(person)
	boarding.plan_crowd(0, wanted[0], wanted, true)


func _new_wanted(kind: String) -> Dictionary:
	if kind == "katil" and (state.day == 1 or _rng.randf() < SECRET_SHARE):
		return Papers.secret_killer(_rng, day_data)
	return Papers.wanted_person(_rng, day_data, state.day > 1 and _rng.randf() < 0.5, kind)


## Zorluk: doluluk ve sipariş temposu.
func _apply_level() -> void:
	var info: Array = state.LEVELS[clampi(state.level, 0, state.LEVELS.size() - 1)]
	boarding.share = info[1]


## Sıradaki durağın kalabalığı, tren oraya yönelince toplanır.
func _fill_next() -> void:
	_apply_level()
	if ROUTE[leg] != 0:
		boarding.plan_crowd(ROUTE[leg], wanted[leg + 1] if leg + 1 < wanted.size() else {}, wanted)


## Vinçle gelen vagon bağlandı: zenginler gelmeye başlar.
func wagon_joined(id: String) -> void:
	if guest or id in ["yuk", "otel"] or phase in ["done", "over"]:
		return
	if phase == "ready" and not _started:      # Haydarpaşa'dakiler hemen biner
		boarding.spawn_waiting(0, boarding.crowd_for(0, true), {}, wanted, true)
		phase = "start"
		boarding.start(0, -1)


## Evrak, harita ya da ampul ekranı açık mı?
func ui_open() -> bool:
	return inspect.is_open or map_ui.is_open or bulb_ui.is_open or repair_ui.is_open or mic_ui.is_open or bag_ui.is_open or shop_ui.is_open or bar_ui.is_open or clue_ui.is_open or case_ui.is_open or freight_ui.is_open or log_ui.is_open or story_ui.is_open or check_ui.is_open or (net_on() and screens.is_open)


## Perondan yeterince uzaklaşıldı mı? (belalar yolda başlar)
func under_way() -> bool:
	return phase == "driving" and absf(wrapf(train.distance - _left_from, -track.length / 2.0, track.length / 2.0)) > 250.0


# ---------------------------------------------------------------- oyuncular

func net_on() -> bool:
	return net != null and net.active


## O an iş yapan oyuncu (kimse yoksa bu bilgisayardaki).
func who():
	return actor if actor != null else player


## Trende s noktasına en yakın, ayaktaki oyuncu.
func closest(s: float):
	var best = players[0]
	for p in players:
		if not p.down and (best.down or absf(p.pos.y - s) < absf(best.pos.y - s)):
			best = p
	return best


## Yalnız bir oyuncuya mesaj.
func tell(p, text: String, seconds: float = 3.0) -> void:
	if p.remote:
		net.to(p.id, "msg", [text, seconds])
	else:
		hud.show_message(text, seconds)


## Herkese mesaj.
func announce(text: String, seconds: float = 3.0) -> void:
	for p in players:
		tell(p, text, seconds)


## Bir oyuncunun ekranında olan şey: harita ya da ampul açılır, ekran kızarır...
func fx(what: String, p) -> void:
	if p.remote:
		net.to(p.id, "fx", what)
	else:
		show_fx(what)


func fx_all(what: String) -> void:
	for p in players:
		fx(what, p)


func show_fx(what: String) -> void:
	var part := what.split("|")
	match part[0]:
		"fix":
			repair_ui.open(what.substr(4))
		"bag":
			bag_ui.open(int(part[1]), part[2], part[3])
		"mic":
			mic_ui.open()
		"shop":
			shop_ui.open()
		"bar":
			bar_ui.open()
		"log":
			log_ui.open()
		"story":
			story_ui.open(JSON.parse_string(what.substr(6)))
		"freight":
			freight_ui.open()
		"kontrol":
			check_ui.open(JSON.parse_string(what.substr(8)))
		"ceset":
			clue_ui.open(int(part[1]), Array(part[2].split(",")))
		"anons":
			war.show_say(clampi(int(part[1]), 0, 2))
		"boom":
			war.boom(Vector3(float(part[2]), float(part[3]), float(part[4])), part[1])
		"cam":
			war.glass_sound()
		"flash":
			hud.flash()
		"blackout":
			hud.blackout()
		"map":
			map_ui.open()
		"bulb":
			bulb_ui.open()
		"news":
			screens.newspaper(day_data, news_extras)
		"close":
			inspect.close()
			map_ui.close()
			bulb_ui.close()
			repair_ui.close()
			mic_ui.close()
			bag_ui.close()
			shop_ui.close()
			bar_ui.close()
			clue_ui.close()
			case_ui.close()
			freight_ui.close()
			log_ui.close()
			story_ui.close()
			check_ui.close()


## Sayfa açar. all: herkeste; düğmenin işini yalnız oda sahibininki yapar.
func page(kind: String, title: String, body: String, button: String, action: Callable = Callable(), all: bool = false) -> void:
	for p in (players if all else [who()]):
		if p.remote:
			net.to(p.id, "page", [kind, title, body, button])
		else:
			show_page(kind, title, body, button, action)


func show_page(kind: String, title: String, body: String, button: String, action: Callable = Callable()) -> void:
	if kind == "intercom":
		_ring.stop()
		_line.play()
		action = _line.stop
	if kind == "crash":      # önce sarsıntı ve ses, sayfa sonra
		await get_tree().create_timer(CRASH_PAUSE, false).timeout
		if not is_inside_tree() or phase == "over":
			return
	screens.message_page(kind, title, body, [[button, action]], Color(0.07, 0.07, 0.08, 0.94) if kind == "crash" else UI.PAPER)


## Kendi ekranında biten iş: oda sahibiysek yapılır, değilsek ona gönderilir.
func _do_or_send(what: String, data: Variant) -> void:
	if guest:
		net.act(what, data)
	else:
		act(player, what, data)


func act(p, what: String, data: Variant) -> void:
	var before = actor
	actor = p
	match what:
		"fixed":
			finish_fix(p, str(data))
		"say":
			war.say(int(data))
		"bag_found":
			luggage.found(int(data))
		"bag_closed":
			luggage.closed(int(data))
		"buy":
			workshop.buy(str(data), p)
		"drink":
			serve_drink(p, str(data))
		"clue":
			murder.take_clue(str(data))
		"freight":
			freight.take(int(data), p)
		"order":
			workshop.reorder(data, p)
		"story":
			stories.choose(int(data), p)
		"suspect":
			murder.mark(int(data))
		"emanet":
			hotel.checked(int(data[0]), int(data[1]), p)
	actor = before


## Bar ekranında hazırlanan içki tepsiye konur, şişelerden düşer.
func serve_drink(p, id: String) -> void:
	if not Goods.DRINKS.has(id) or not train.has_wagon("bar") or p.tray.size() >= p.TRAY_SIZE:
		return
	var used: Array = Goods.DRINKS[id]["parts"].map(func(part): return part[0]).filter(func(part): return part.begins_with("s_"))
	if used.any(func(part): return train.count[part] <= 0):
		tell(p, "Şişe bitti! Durakta ikmal yap.")
		return
	for part: String in used:
		train.take_stock(part)
	p.tray.append(id)
	p._refresh_tray()


## Tamir ekranı bitti: iş hâlâ geçerliyse uygulanır.
func finish_fix(p, job: String) -> void:
	var part := job.split("|")
	match part[0]:
		"kazan":
			faults.fix_bolt(int(part[1]), p)
		"kavrama":
			if part.size() > 2:
				faults.fix_joint(int(part[1]), int(part[2]), p)
		"parca":
			if part.size() > 1:
				faults.fix_part(part[1], p)
		"mutfak":
			kitchen.fix_slot(int(part[1]), p)
		"ray":
			roads.rails_fixed()
		"pisir":
			if part.size() > 2:
				kitchen.put_in(int(part[1]), part[2], p)
		"wc":
			wc.cleaned(int(part[1]), p)
		"sil":
			wc.wiped(int(part[1]), p)
		"camasir":
			hotel.washed(p)
		"yatak":
			hotel.made(int(part[1]), p)
		"asansor":
			hotel.elevator.fixed(p)
		"radyo", "musluk":
			hotel.fixed(int(part[1]), part[0], p)
		"cam":
			var i := int(part[1])
			if i >= 0 and i < train.panes.size() and train.panes[i]["state"] == 1 and p.pocket["tahta"] > 0:
				p.pocket["tahta"] -= 1
				train.set_pane(i, 2)
				train._snd_clack.play()


func say_to_all(person, line: String) -> void:
	if net_on() and not guest:
		net.say(person, line)


func add_mate(id: int, nick: String) -> Passenger:
	var person := Passenger.new()
	crowd.add_child(person)
	var n := mates.size()
	person.setup(_rng, false, {"female": false, "hair": n % 4, "mustache": n % 2 == 0, "beard": n % 3 == 2, "glasses": n % 4 == 3,
			"skin": n % 4, "shirt": MATE_SHIRTS[n % 6], "pants": 2})
	person.remove_from_group("kisi")
	person.puppet = true
	person.set_marker(nick, Color(1.0, 0.93, 0.6))
	mates[id] = person
	return person


func move_mate(id: int, m: Array) -> void:
	var at := Vector2(m[0], m[1])
	mates[id].net_mate(train, at, m[2], m[7], m[3], m[4], m[5], m[6], m[8])


func drop_mate(id: int) -> void:
	if mates.has(id):
		mates[id].queue_free()
		mates.erase(id)


## Oda sahibinde: katılan arkadaş için bir oyuncu kopyası.
func add_friend(id: int, nick: String):
	var p := Player.new()
	p.day = self
	p.remote = true
	p.pad.remote = true
	p.id = id
	p.nick = nick
	add_child(p)
	p.setup(train)
	p.orders = orders
	p.pos = Vector2(0.0, 8.0)
	p.message.connect(func(text: String): tell(p, text))
	players.append(p)
	add_mate(id, nick)
	return p


func remove_friend(id: int) -> void:
	for p in players.duplicate():
		if p.id == id and p.remote:
			close_papers(p)
			if p.tube:
				p.drop_tube()
			if p.shovel:
				p.hang_shovel()
			if not p.haul.is_empty():
				p.held = ""
				p.drop_item()
			hotel.drop_all(p)
			water.drop_by(p)
			p.put_mop()
			for item: String in p.pocket:      # cebindekiler depoya döner
				train.add_stock(item, p.pocket[item])
			players.erase(p)
			p.queue_free()
	drop_mate(id)
	if not players.is_empty() and players.all(func(p): return p.down):      # yardım edecek kimse kalmadı
		for p in players:
			p.down = false
			p.hp = 30.0


func _update_players(delta: float) -> void:
	train.venting = false
	train.whistling = false
	train.held = players.any(func(p): return p.on_ground or (p.on_platform() and phase in ["leaving", "driving"])) or (phase == "leaving" and depot.busy) or runaway.waiting()
	for p in players.duplicate():
		actor = p
		p.update(delta)
		if phase == "over":
			break
		if p.remote:
			move_mate(p.id, p.mate_state())
	actor = null
	var walkers: Array = []
	if events.thief != null and events.thief.is_walking():
		walkers.append(events.thief.rail_pos.y)
	walkers.append_array(workshop.walkers())
	walkers.append_array(stories.walkers())
	walkers.append_array(staff.walkers())
	train.auto_close_doors(players.map(func(p): return p.pos.y), walkers)


## Makinist düdüğü çaldı: kapılar kapanır. Kalkış süresi tren kımıldayana kadar işler.
func depart() -> void:
	if phase != "ready":
		return
	for p in players:
		if p.on_ground:
			notify("Önce trene bin!" if p == who() else "%s hâlâ aşağıda!" % p.nick)
			return
		if p.on_platform():
			notify("Önce trene bin!" if p == who() else "%s hâlâ peronda!" % p.nick)
			return
	if depot.busy:
		notify("Hamallar hâlâ yüklüyor, biraz bekle.")
		return
	for why: String in [workshop.busy(), freight.busy(), water.busy()]:
		if why != "":
			notify(why, 5.0)
			return
	train.set_platform_doors(false)
	boarding.clear_fallen()
	phase = "leaving"
	_resumed = false
	_left_from = train.distance
	announce("Kapılar kapandı. Freni bırak, gazı aç: tren kımıldayınca yol süresi başlar.", 5.0)


## Tren kımıldadı: durak bitti, yol süresi başlar.
func _set_off() -> void:
	train.dock(false)
	if _resumed:      # yeniden durmuştu: yol kaldığı yerden sürer
		phase = "driving"
		return
	var from := "Haydarpaşa"
	if _started:
		from = next_station()["name"]
		leg += 1
	phase = "driving"
	time_left = leg_time()
	_missed = false
	_warned = false
	_left_at = _left_from
	faults.on_departure()
	events.on_departure()
	roads.on_departure(leg)
	war.on_departure(leg)
	murder.on_departure()
	_fill_next()
	announce("Yola çıkıldı. Sıradaki durak: %s." % next_station()["name"], 4.0)
	if _started:
		_station_events(from)
		if leg == thief_leg:
			events.plan_thief(_rng.randf_range(60.0, 140.0))
	_started = true


## Kalktıktan hemen sonra peronda yeniden durduk: kapı açılıp inilebilir, bekleme süresi kaldığı yerden işler.
func _check_redock(delta: float) -> void:
	var near := absf(wrapf(train.distance - _left_at, -track.length / 2.0, track.length / 2.0)) < REDOCK
	_stood = _stood + delta if near and absf(train.speed) < 0.05 and train.regulator < 0.02 else 0.0
	if _stood < 0.5:
		return
	_stood = 0.0
	_resumed = true
	phase = "leaving"
	_left_from = train.distance
	train.dock(true)
	announce("Yine perondayız: dış kapıyı açıp inebilirsin." + ("" if no_rush else " Bekleme süresi kaldığı yerden işliyor."), 5.0)


## Trenin en yakın olduğu durağın numarası.
func here() -> int:
	var best := 0
	var least := INF
	for i in track.stations.size():
		var d := absf(wrapf(train.wagons_offset() - float(track.stations[i]["offset"]), -track.length / 2.0, track.length / 2.0))
		if d < least:
			least = d
			best = i
	return best


func _on_bulb_changed() -> void:
	if guest:
		net.act("bulb")
		return
	change_bulb(player)


func change_bulb(p) -> void:
	if p.pocket["ampul"] <= 0 or not train.broken["fener"]:
		return
	p.pocket["ampul"] -= 1
	train.broken["fener"] = false
	announce("Yeni ampul takıldı, fener yanıyor!", 5.0)


func leg_time() -> float:
	return maxf(LEG_TIME - LEG_STEP * (state.day - 1), LEG_MIN)


## Aranan ilanı metni.
func _wanted_text(list: Array) -> String:
	var text := "ARANANLAR"
	for person: Dictionary in list:
		text += "\n• %s — %s (%s)" % [Papers.KINDS[person["kind"]]["title"], Papers.title(person), person["crime"]]
		if person["secret"]:
			text += "\n   Adı bilinmiyor, elde eski bir fotoğrafı var. Kılık değiştirmiş; kimse görmezken öldürür. Kanıt topla, yolcuları sorgula."
	return text + "\nFotoğrafları interkomun altındaki yazıcıdan çıkıyor. Al, cebine koy (B)."


const QUOTA_WARNING := [
	"Makinist! Dünkü seferde trenin kotası dolmadı. Eksik kalan %d kr maaşından kesildi.\n\nBu ilk ihtarın. Bir daha olursa yine maaşından keseriz.",
	"Makinist! Kota yine dolmadı, %d kr maaşından kesildi.\n\nBU SON HAKKINIZ. Kotaya bir daha ulaşamazsanız işten atılacaksınız.",
]


func _morning_briefing() -> void:
	var text: String = day_data["briefing"]
	if state.day > 1 and state.slipped_yesterday > 0:
		text = "Dünkü seferde %d bozuk evrak elinden kaçmış. Gözünü aç!\n\n" % state.slipped_yesterday + text
	elif state.day > 1 and state.caught_yesterday >= 3:
		text = "Dünkü dikkatin için teşekkür ederiz.\n\n" + text
	var first := wanted.slice(0, 2)
	text += "\n\n" + _wanted_text(first) + "\nSahte adla gezebilirler. Kelepçeleyip teslim ettiğin her biri için %d kuruş ikramiye var." % WANTED_REWARD
	if state.quota_missed > 0 and state.quota_short > 0:
		ring("UMUM MÜDÜRLÜK — İHTAR", QUOTA_WARNING[clampi(state.quota_missed - 1, 0, 1)] % state.quota_short)
	ring("UMUM MÜDÜRLÜK — GECE EMRİ", text, first)


# ---------------------------------------------------------------- para

func fine(amount: int, reason: String) -> void:
	ledger.append([-amount, reason])
	if phase != "stopped":
		announce("CEZA −%d kr: %s" % [amount, reason], 4.0)


## Ceza olmayan harcama.
func expense(amount: int, reason: String) -> void:
	ledger.append([-amount, reason])


func reward(amount: int, reason: String) -> void:
	ledger.append([amount, reason])
	if phase != "stopped":
		announce("+%d kr: %s" % [amount, reason], 4.0)


## Yakalanan ya da öldürülen arananın ilanına kırmızı çizik atılır.
func cross_out(person, how: String) -> void:
	if person == null or not person.papers.has("wanted"):
		return
	person.papers["wanted"]["caught"] = how
	hud.redraw_posters(posters)


## Depodaki kutuya atılan çöp temizlik puanını biraz toparlar.
func dump_trash(count: int) -> void:
	hygiene = minf(hygiene + count * 1.5, 100.0)
	train.bin_fill.visible = true


func _update_hygiene(delta: float) -> void:
	hygiene = maxf(hygiene - maxi(train.trash_count() + wc.mess() - TRASH_FREE, 0) * TRASH_COST * delta, 0.0)


## Trenin kasası. Alışverişte artı, satışta eksi tutar verilir.
func pay_cash(amount: int, reason: String) -> void:
	cash -= amount
	cash_log.append([-amount, reason])


func show_cash(p) -> void:
	var lines := PackedStringArray(["Kasada:  %d kr" % cash, "Bu seferin kotası:  %d kr" % quota, ""])
	lines.append("Kota tamam! Artan %d kr trende kalır, Haydarpaşa'da yükseltme alırsın." % (cash - quota) if cash >= quota else "Kotaya %d kr var. Sefer sonunda eksik kalırsa maaşından kesilir." % (quota - cash))
	if state.quota_missed > 0:
		lines.append("Doldurulmayan kota: %d. Üçüncüde işten atılırsın." % state.quota_missed)
	lines.append("")
	for entry: Array in cash_log.slice(-8):
		lines.append("%+d kr   %s" % entry)
	var was = actor
	actor = p
	page("cash", "TRENİN KASASI", "\n".join(lines), "Kapat")
	actor = was


func ledger_total() -> int:
	var total := 0
	for entry: Array in ledger:
		total += entry[0]
	return total


func notify(text: String, seconds: float = 3.0) -> void:
	hud.show_message(text, seconds)


# ---------------------------------------------------------------- her kare

func _process(delta: float) -> void:
	if guest:
		_guest_process(minf(delta, 0.05))
		return
	if phase == "over":
		return
	delta = minf(delta, 0.05)
	train.kitchen_fault = kitchen.fire > 0.0 or kitchen.slots.any(func(slot): return slot["broken"])
	train.waste_full = water.waste >= water.HIGH
	train.water_low = water.clean <= water.LOW
	train.update(delta)
	if phase == "driving":
		if not runaway.active():      # kovalamaca sürerken yol süresi durur
			time_left -= delta
		_check_station()
		_check_redock(delta)
		if screens.is_open and not net_on():
			return
	elif phase == "done":
		_update_ride(delta)
		if phase == "over":
			return
	elif phase == "leaving" and absf(wrapf(train.distance - _left_from, -track.length / 2.0, track.length / 2.0)) > MOVED:
		_set_off()
	elif phase in ["ready", "leaving"]:
		station_text = "%s durağı — ikmal yapabilirsin\nHazırsan kabinde düdük ipine tıkla" % track.stations[here()]["name"]
		if phase == "leaving":
			station_text = "Kapılar kapandı\nTreni kaldır: fren bırak (G), gaz aç (R)"
		station_text += water.hint() + stories.hint()
		var before := wait_left
		if not no_rush and freight.lift.is_empty():      # vinç çalışırken süre durur
			wait_left -= delta
		if before > 15.0 and wait_left <= 15.0:
			_bell.play()
			announce("Kalkışa 15 saniye! " + ("Kabine geç, düdüğü çal." if phase == "ready" else "Treni kımıldat!"), 5.0)
		elif wait_left <= 0.0:
			var turn := int(-wait_left / WAIT_MORE)
			if before > 0.0 or turn > int(-before / WAIT_MORE):
				fine(FINE_WAIT, "Tren durakta fazla bekletildi")
	if phase == "driving":
		station_text += "\nRay: " + _rail_name() + stories.hint()
	boarding.cull(train.cars[2]["node"].global_position)
	depot.cull(train.cars[2]["node"].global_position)
	boarding.update(delta)
	orders.update(delta, phase == "driving", absf(train.speed) > 1.0 and (phase != "driving" or absf(distance_to_stop()) > ORDER_STOP))
	_update_hygiene(delta)
	events.update(delta)
	if phase == "over":
		return
	kitchen.update(delta)
	if phase == "over":
		return
	faults.update(delta)
	roads.update(delta)
	war.update(delta)
	runaway.update(delta)
	riders.update(delta)
	outpost.update(delta)
	stories.update(delta)
	hotel.update(delta)
	water.update(delta)
	wc.update(delta)
	staff.update(delta)
	freight.update(delta)
	freight_ui.update()
	log_ui.update()
	murder.update(delta)
	case_ui.update()
	workshop.update(delta)
	depot.show_counts(delta)
	train.cash_label.text = "%d kr\nkota %d" % [cash, quota]
	train.bin_label.text = "TEMİZLİK\n%d/100" % roundi(hygiene)
	if phase == "over":
		return
	if screens.is_open and not net_on():
		return
	for p in players:
		if p.bleeding and not p.down:
			p.hp -= BLEED * delta
			if p.hp <= 0.0:
				_fell(p, "Yaranı sarmadın, kan kaybından öldün. Karayel karanlıkta makinistsiz kaldı.")
	if phase == "over":
		return
	_update_intercom(delta)
	_update_players(delta)
	if phase == "over":
		return
	sounds.update(delta)
	weather.update(delta, train, player)
	map_ui.update(delta)
	depot.car_mark.visible = phase == "done"
	hud.refresh(delta, self)


## Katılanın ekranı: hesap yok, yalnız gelen durum canlandırılır.
func _guest_process(delta: float) -> void:
	train.kitchen_fault = kitchen.fire > 0.0 or kitchen.slots.any(func(slot): return slot["broken"])
	train.waste_full = water.waste >= water.HIGH
	train.water_low = water.clean <= water.LOW
	train.update(delta)
	depot.cull(train.cars[2]["node"].global_position)
	train.intercom_lamp.visible = ringing and fmod(Time.get_ticks_msec() / 1000.0, 0.7) < 0.4
	for slot: Dictionary in kitchen.slots:
		if slot["state"] in ["cooking", "ready", "burning", "turn"] and not slot.has("board"):
			slot["t"] = maxf(slot["t"] - delta, 0.0)
			kitchen.show_slot(slot)
	kitchen.show_fire()
	roads.net_update()
	war.show_all(delta)
	riders.show_all(delta)
	outpost.show_all(delta)
	stories.net_update(delta)
	water.show_all()
	wc.show_all()
	hotel.show_all(delta, true)
	freight.net_update(delta)
	freight_ui.update()
	log_ui.update()
	workshop.net_update(delta)
	case_ui.update()
	depot.show_counts(delta)
	train.cash_label.text = "%d kr\nkota %d" % [cash, quota]
	train.bin_label.text = "TEMİZLİK\n%d/100" % roundi(hygiene)
	player.update(delta)
	sounds.update(delta)
	weather.update(delta, train, player)
	map_ui.update(delta)
	depot.car_mark.visible = phase == "done"
	hud.refresh(delta, self)


## Katılanlara giden genel durum.
func net_state() -> Dictionary:
	return {"phase": phase, "leg": leg, "started": _started, "ringing": not messages.is_empty() and train.powered("kabin"), "paper": not printed.is_empty(),
			"cash": cash, "quota": quota, "news": news_extras.duplicate(), "posters": posters.duplicate(true), "clean": roundi(hygiene), "job": job.duplicate(), "offers": freight.offers.duplicate(true), "sacks": depot.sacks.duplicate()}


func net_apply(s: Dictionary) -> void:
	phase = s["phase"]
	leg = s["leg"]
	_started = s["started"]
	ringing = s["ringing"]
	train.printer_paper.visible = s["paper"]
	news_extras = s["news"]
	cash = s["cash"]
	quota = s["quota"]
	if depot.sacks != s["sacks"]:
		depot.sacks = s["sacks"].duplicate()
		depot.show_sacks()
	if s["posters"].size() > posters.size():
		hud.show_posters(s["posters"], true)
	elif s["posters"] != posters:
		hud.redraw_posters(s["posters"])
	posters = s["posters"]
	hygiene = s["clean"]
	job = s["job"]
	freight.offers = s["offers"]
	wanted = posters


func _rail_name() -> String:
	var block: int = track.block_of(train.distance)
	var line: int = track.side_of(block)
	return track.side_name(line) if line >= 0 and track.side_on[line] else track.block_name(block)


func next_station() -> Dictionary:
	return track.stations[ROUTE[leg]]


## Sıradaki perona kalan mesafe (eksi: biraz geçtin).
func distance_to_stop() -> float:
	var half: float = track.length / 2.0
	return wrapf(float(next_station()["offset"]) - train.wagons_offset(), -half, half)


func _check_station() -> void:
	var station := next_station()
	var d := distance_to_stop()
	var v := absf(train.speed)
	if train.split >= 0:      # yolcusuz durağa girilmez
		station_text = "VAGONLAR KOPTU" + ("" if train.touching else "\n%d m geride" % roundi(train.lag))
		return
	if absf(d) <= STOP_ZONE and v < 0.25:
		_arrive()
		return

	var text := "Sıradaki durak: %s\n" % station["name"]
	if absf(d) <= STOP_ZONE:
		text += "PERONDASIN, DUR!"
	elif d < 0.0:
		text += "%d m geride kaldı (yönü GERİ yap)" % roundi(-d)
	else:
		text += "%d m" % roundi(d)
		if v > 4.0 and d < v * v / 2.4 + 60.0:
			text += "\nFrene başla!"
		if not _warned and v > 4.0 and d < v * v / 2.4 + 260.0:
			_warned = true
			_bell.play()
			if not players.any(func(p): return p.at_controls()):
				notify("İstasyona yaklaşıyorsun, kabine dön! (imdat freni de durdurur)", 5.0)
	station_text = text + roads.points_text()

	if d < -60.0 and not _missed:
		_missed = true
		fine(FINE_MISSED, "%s peronunda durulmadı" % station["name"])
	if d < -250.0 and ROUTE[leg] != 0:     # o durağı kaçırdın, sıradakine
		leg += 1
		_fill_next()
		_missed = false
		_warned = false
		time_left = leg_time()
		notify("%s kaçırıldı. Sıradaki durak: %s" % [station["name"], next_station()["name"]], 5.0)


# ---------------------------------------------------------------- durak

func _arrive() -> void:
	phase = "stopped"
	train.regulator = 0.0
	fx_all("close")
	roads.hang_up()
	var station := next_station()
	station_text = "%s durağı" % station["name"]
	events.on_station()
	war.reset_station()
	murder.on_station()
	_evaluate()
	stories.on_station()
	riders.clear()
	wc.all_back()
	delivered.clear()
	freight.arrive(ROUTE[leg], time_left < 0.0)
	var timing := "Vaktinden %d sn önce vardın." % int(maxf(time_left, 0.0))
	if time_left < 0.0:
		var late := int(-time_left)
		timing = "%d sn geç kaldın." % late
		fine(mini(25, 5 + late / 6), "Sefer gecikti (%d sn)" % late)
	_show_report(station["name"], timing)


## Durağa varınca: kim kontrol edildi, kim kaçtı?
func _evaluate() -> void:
	var unchecked := 0
	for seat in train.seats:
		var person = seat["person"]
		if person != null and person.status == "arrested":
			stats["caught"] += 1
			reward(murder.REWARD if person.papers["wanted"]["secret"] else WANTED_REWARD, "%s (aranan) kelepçeli teslim edildi" % person.papers["wanted"]["name"])
			person.evaluated = true
			continue
		if person != null and person == murder.killer and murder.loose() and person.papers["wanted"]["secret"] and person.status != "rejected":
			if ROUTE.find(person.dest) <= leg or leg == ROUTE.size() - 1:
				murder.got_away()
				person.evaluated = true
			continue      # kim olduğu raporda belli edilmez
		if person == null or person.evaluated:
			continue
		person.evaluated = true
		var problem: String = person.papers["problem"]
		var who: String = person.papers["name"]
		match person.status:
			"new":
				if problem != "":
					unchecked += 1
					stats["slipped"] += 1
			"ok":
				if problem != "":
					stats["slipped"] += 1
					fine(FINE_APPROVED, "%s geçti ama %s" % [who, Data.problem_text(person.papers)])
			"rejected":
				if problem != "":
					stats["caught"] += 1
					reward(CATCH_BONUS, "%s yakalandı: %s" % [who, Data.problem_text(person.papers)])
				else:
					stats["wrong"] += 1
					fine(FINE_WRONG_REJECT, "%s yersiz indirildi, evrakı düzgündü" % who)
	if unchecked > 0:
		fine(mini(unchecked * FINE_SLIPPED, FINE_SLIPPED_MAX), "Evrakına bakılmayan %d sorunlu yolcu" % unchecked)
	for level: Array in DIRTY:
		if hygiene < level[0]:
			fine(level[1], "Vagonlar pis (temizlik %d/100)" % roundi(hygiene))
			break


func _show_report(station_name: String, timing: String) -> void:
	var lines := PackedStringArray([timing, ""])
	for i in range(_report_from, ledger.size()):
		lines.append("%+d kr   %s" % [ledger[i][0], ledger[i][1]])
	if _report_from == ledger.size():
		lines.append("Ceza yok. Temiz iş.")
	_report_from = ledger.size()
	for line: String in delivered:
		lines.append(line)
	lines.append("")
	lines.append("Bugünkü ceza/ikramiye toplamı: %+d kr   •   Bahşiş: %d kr" % [ledger_total(), orders.money])
	lines.append("Trenin kasası: %d kr   •   Sefer kotası: %d kr   •   Temizlik: %d/100" % [cash, quota, roundi(hygiene)])
	page("report", "%s İSTASYONU" % UI.upper(station_name), "\n".join(lines), "Devam", _leave_report, true)


func _leave_report() -> void:
	boarding.start(ROUTE[leg], leg)


func _on_boarding_finished(alighted: int, boarded: int) -> void:
	var taken: int = boarding.arrested
	var text := "%d yolcu indi, %d yolcu bindi." % [alighted, boarded]
	if taken > 0:
		text += " Jandarma %d kişiyi aldı." % taken
	_bell.play()
	for i in 2:      # binenlerin ayakkabısından
		wc.add_mud()
	freight.refresh(here(), boarding.destinations(here()) if leg < ROUTE.size() - 1 else [])

	if phase == "start":
		phase = "ready"
		no_rush = true
		notify(text + " Geri sayım yok: hazır olunca kabinde düdük ipine tıkla.", 8.0)
		return

	if leg == ROUTE.size() - 1:
		phase = "done"      # kapılar açık kalır: perondaki arabaya yürünür
		announce(text + " Sefer bitti! Trenden in, peronda deponun ötesindeki arabana bin. Önce istersen Cer Atölyesi'ne uğra.", 10.0)
		return

	phase = "ready"
	no_rush = false
	wait_left = WAIT_TIME
	kitchen.restock()
	notify(text + " Kömür ve mal için hamallarla konuş ya da depodan taşı. Kalkış: düdük ipine tıkla.", 9.0)


## Duraktan ayrılırken: gazete ilavesi ve interkom haberi.
func _station_events(station_name: String) -> void:
	var small: Array = day_data["small"]
	if leg == 1:
		news_extras.append(small[0])
		var text := ""
		var late := wanted.slice(2)
		if not late.is_empty():
			text = "EK EMİR — Eskişehir'den binecek:\n" + _wanted_text(late)
		if day_data["midday"] != "":
			text += ("\n\n" if text != "" else "") + day_data["midday"]
		if text != "":
			ring("UMUM MÜDÜRLÜK", text, late)
	else:
		news_extras.append(small[1])
	notify("%s'de gazeteci bir ilave uzattı (N ile oku)." % station_name, 4.0)


# ---------------------------------------------------------------- interkom, gazete

func ring(title: String, text: String, people: Array = []) -> void:
	messages.append([title, text, people])
	_ring_timer = 0.6


func _update_intercom(delta: float) -> void:
	var ringing: bool = not messages.is_empty() and train.powered("kabin")      # elektriksiz çalmaz
	train.intercom_lamp.visible = ringing and fmod(Time.get_ticks_msec() / 1000.0, 0.7) < 0.4
	if not ringing:
		return
	_ring_timer -= delta
	if _ring_timer <= 0.0:
		_ring_timer = 2.8
		_ring.play()
	if phase == "driving":
		_unanswered += delta
		if _unanswered > 120.0 and not _intercom_fined:
			_intercom_fined = true
			fine(FINE_INTERCOM, "İnterkoma cevap verilmedi")


func answer_intercom() -> void:
	if not train.powered("kabin"):
		notify(NO_POWER % "İnterkom", 4.0)
		return
	if messages.is_empty():
		notify("İnterkomdan yalnız parazit geliyor.")
		return
	var message: Array = messages.pop_front()
	_unanswered = 0.0
	printed.append_array(message[2])
	train.printer_paper.visible = not printed.is_empty()
	page("intercom", message[0], message[1], "Anlaşıldı")


## Yazıcıdaki ilanları cebe koyar.
func take_posters() -> void:
	if not train.powered("kabin"):
		notify(NO_POWER % "Yazıcı", 4.0)
		return
	if printed.is_empty():
		notify("Yazıcı boş. İlanlar interkom emriyle gelir.")
		return
	for person: Dictionary in printed:
		person["known"] = true
		posters.append(person)
	notify("%d ilan cebinde. B: fotoğraflara bak, yolcularla karşılaştır." % printed.size(), 5.0)
	printed.clear()
	train.printer_paper.visible = false
	if not who().remote:
		hud.show_posters(posters, true)


func read_news() -> void:
	fx("news", who())


func show_rules() -> void:
	var known: Array = wanted.filter(func(w): return w["known"])
	screens.rules(day_data, known)


# ---------------------------------------------------------------- evrak denetimi

func open_inspect(person, p = player) -> void:
	if players.any(func(o): return o != p and o.inspecting == person):
		notify("Evrakına arkadaşın bakıyor.")
		return
	if not train.powered("v%d" % person.seat["car_no"]):
		notify("Karanlıkta evrak okunmaz! Kabinden %s sigortasını aç." % UI.upper(train.car_title(person.seat["car_no"])), 4.0)
		return
	if person.status in ["down", "wounded"] or person.papers.is_empty() or person.duck_goal:
		return
	person.facing_player = true
	p.begin_inspect(person)
	if p.remote:
		net.show_papers(p, person)
	else:
		inspect.open(person, day_data)


func decide(approve: bool) -> void:
	var person = inspect.person
	if person == null:
		return
	if guest:
		net.act("decide", approve)
		inspect.close()
		return
	inspect.close()
	decide_on(person, approve)


func decide_on(person, approve: bool) -> void:
	if not approve and stories.before_reject(person, who()):      # araya rüşvet teklifi girdi
		return
	if person.status == "new":
		stats["checked"] += 1
	person.status = "ok" if approve else "rejected"
	if approve:
		person.set_marker("OK", Color(0.45, 1.0, 0.45))
	else:
		person.set_marker("X", Color(1.0, 0.3, 0.2))
		orders.cancel_for(person)
	if not approve and person.papers["armed"]:
		events.start_standoff(person)


## Arkadaşın baktığı evrak kapandı.
func close_papers(p) -> void:
	if p.inspecting != null and is_instance_valid(p.inspecting):
		p.inspecting.facing_player = false
	p.inspecting = null


func _on_inspect_closed() -> void:
	var person = player.inspecting
	if person != null and is_instance_valid(person):
		person.facing_player = false
	player.end_inspect()
	if guest:
		net.act("close_papers")


# ---------------------------------------------------------------- tabanca

func remove_person(person) -> void:
	orders.cancel_for(person)
	train.remove_talk(person)
	for seat in train.seats:
		if seat["person"] == person:
			seat["person"] = null
	person.queue_free()


## Merminin ilk değdiği kişiyi bulur.
func shoot(origin: Vector3, direction: Vector3, shooter = player) -> void:
	var targets: Array = []
	for seat in train.seats:
		var person = seat["person"]
		if person != null and person.bunk < 0 and person.status not in ["down", "wounded"] and (not person.is_walking() or person == events.rampage):
			targets.append(person)
	if events.thief != null and events.thief.status != "down":
		targets.append(events.thief)

	if runaway.active():
		targets.append(runaway.person)
	var outdoors: Array = boarding.shootable()      # perondakiler: aralarında vagon kapısı yok
	var cavalry: Array = riders.targets()
	cavalry.append_array(outpost.targets())
	targets.append_array(cavalry)
	targets.append_array(outdoors)
	var best = null
	var best_t: float = riders.RANGE if not cavalry.is_empty() else 16.0
	for person in targets:
		var chest: Vector3 = person.body.global_position + Vector3(0, 0.28, 0)
		for part: Array in [[person.head.global_position, 0.17], [chest, 0.27]]:
			var center: Vector3 = part[0]
			var t := (center - origin).dot(direction)
			if t < 0.2 or t > best_t or (t > 16.0 and not person in cavalry) or (origin + direction * t).distance_to(center) > float(part[1]):
				continue
			if riders.outside(person) or (person == runaway.person and runaway.state in ["kos", "teslim", "donus"]) or outpost.men.any(func(m): return m["p"] == person):
				if not shooter.clear_shot(center) or not outpost.sees(origin, center):
					continue
			elif not person in outdoors and not shooter.on_platform() and shooter.blocked_by_door(center):
				continue
			best = person
			best_t = t
	if best == null:
		notify("Kurşun boşa gitti.", 2.0)
		return
	if runaway.on_shot(best) or riders.on_shot(best) or outpost.on_shot(best) or events.on_shot(best):
		return

	if riders.active() and best.papers.get("problem", "") == "":      # çatışmada araya giren yolcu: yaralanır, cinayet sayılmaz
		events.hurt_passenger(best, true)
		fine(FINE_SHOOT_UNARMED, "Çatışmada yolcu vuruldu")
		return
	orders.cancel_for(best)
	best.evaluated = true
	boarding.on_shot(best)
	best.fall()
	cross_out(best, "ÖLDÜRÜLDÜ")
	if best.papers["problem"] != "":
		fine(FINE_SHOOT_UNARMED, "Silah çekmemiş yolcuya ateş edildi")
		return
	strikes += 1
	fine(FINE_SHOOT_INNOCENT, "Suçsuz yolcuya ateş edildi")
	if strikes >= 2:
		_end_game("İki suçsuz yolcuyu vurdun. Divan-ı Harbe sevk edildin.")


## Oyuncu kurşun yedi: can gider, sarılana kadar kanar.
func player_hit(amount: float, p = player) -> void:
	p.hp -= amount
	p.bleeding = true
	fx("flash", p)
	if p.hp <= 0.0:
		_fell(p, "Kurşunlar seni yere serdi. Karayel bu gece makinistsiz kaldı; ailen seni bekliyor.")
		return
	tell(p, "VURULDUN! Kanaman var. İlk yardımı eline al (2–4), SAĞ TIK basılı tut. Çanta depoda.", 5.0)


## Canı bitti. Tek başınaysan oyun biter; ayakta arkadaşın varsa o ayıltana kadar baygın kalırsın.
func _fell(p, reason: String) -> void:
	if not players.any(func(o): return o != p and not o.down):
		_end_game(reason if players.size() == 1 else "Herkes yere serildi. Karayel bu gece makinistsiz kaldı.")
		return
	p.down = true
	p.hp = 0.0
	p.bleeding = false
	p.armed = false
	p.held = ""
	if p.tube:
		p.drop_tube()
	close_papers(p)
	fx("close", p)
	for other in players:
		if other != p:
			tell(other, "%s BAYILDI! İlk yardım çantasını eline al (2–4), ona bakıp SOL TIK basılı tut." % p.nick, 8.0)


## Arkadaşı ilk yardım yaptı.
func revive(p, helper) -> void:
	var was_down: bool = p.down
	p.down = false
	p.bleeding = false
	p.hp = maxf(p.hp, 0.0) + 55.0 if not was_down else 55.0
	p.hp = minf(p.hp, 100.0)
	tell(p, "%s seni %s!" % [helper.nick, "ayılttı" if was_down else "iyileştirdi"], 4.0)
	tell(helper, "%s %s." % [p.nick, "ayıldı" if was_down else "iyileşti"], 3.0)


func _end_game(reason: String) -> void:
	if phase == "over":
		return
	phase = "over"
	fx_all("close")
	game_over.emit(reason)


# ---------------------------------------------------------------- son durak

## Son durakta arabaya binilir. Ayaktaki herkes binince eve gidilir.
func use_car(p) -> void:
	if phase != "done":
		tell(p, "Araban seni bekliyor. Önce sefer bitsin.")
		return
	if p.seat.has("car"):
		return
	if not p.haul.is_empty() or p.tube:
		tell(p, "Önce elindekini bırak (Q).")
		return
	var taken: Array = players.map(func(q): return q.seat.get("car", -1))
	var free := 0
	while taken.has(free):
		free += 1
	p.sit(depot.car_seat(free, p.pos))
	if net_on():
		announce("%s arabaya bindi." % p.nick, 3.0)


func _update_ride(delta: float) -> void:
	var able: Array = players.filter(func(p): return not p.down)
	var inside: Array = able.filter(func(p): return p.seat.has("car"))
	station_text = "Haydarpaşa — sefer bitti\nAtölyeye uğra ya da arabana bin, eve git" + stories.hint()
	if able.size() > 1:
		station_text += "\n%d/%d kişi bindi" % [inside.size(), able.size()]
	if inside.is_empty() or inside.size() < able.size():
		_ride = 0.0
		return
	if kitchen.fire > 0.0:
		if _ride == 0.0:
			announce("Mutfak yanıyor! Önce yangını söndür.")
		_ride = 0.01
		station_text = "Haydarpaşa — sefer bitti\nMUTFAK YANIYOR! Önce söndür"
		return
	if _ride < RIDE_TIME / 2.0 and _ride + delta >= RIDE_TIME / 2.0:
		fx_all("blackout")
	_ride += delta
	if _ride >= RIDE_TIME:
		_go_home()


func _go_home() -> void:
	var fines := 0
	var rewards := 0
	for entry: Array in ledger:
		if entry[0] < 0:
			fines -= entry[0]
		else:
			rewards += entry[0]
	phase = "over"
	var short := maxi(quota - cash, 0)
	day_finished.emit({"salary": state.salary(), "tips": orders.money, "fines": fines, "rewards": rewards, "stats": stats,
			"cash": cash, "quota": quota, "short": short, "kept": maxi(cash - quota, 0)})


func _unhandled_input(event: InputEvent) -> void:
	if phase == "over" or ui_open():
		return
	if event.is_action_pressed("rules"):
		show_rules()
	elif event.is_action_pressed("news"):
		read_news()
