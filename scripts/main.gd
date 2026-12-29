extends Node3D
## Oyunun akışı: ana ekran → tarih → gece seferi → ev → ertesi gün.

const Data = preload("res://scripts/data.gd")
const State = preload("res://scripts/state.gd")
const Day = preload("res://scripts/day.gd")
const Home = preload("res://scripts/home.gd")
const Screens = preload("res://scripts/screens.gd")
const UI = preload("res://scripts/ui.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Net = preload("res://scripts/net.gd")

const INTRO := """Yıl 1914. Sen Şark Demiryolları'nın gözbebeği KARAYEL'in makinistisin. Harp kapıda; hatta casus, firari ve hırsız kol geziyor. Gündüz yolculuk tehlikeli, Karayel yalnız gece sefere çıkıyor. Trene binen herkesin evrakını artık sen kontrol edeceksin.

Haydarpaşa'daki evinde seni bekleyenler var: karın Emine, kızların Elif ve Zehra, kayınvaliden Hatice Hanım. Kira, ekmek, odun, ilaç... hepsi senin yevmiyene bakıyor."""

var state := State.new()
var screens
var net
var day
var home
var graphics := 1            # 0 akıcı, 1 dengeli, 2 güzel
var _slow := 0               # art arda kaç saniye takıldı
var _second := 0.0
var _relief := 1.0           # takılınca kendiliğinden düşen çözünürlük payı

const QUOTA_CHANCES := 2     # kota bu kadar kez kaçırılabilir (maaştan kesilir), sonrakinde işten atılırsın
const GRAPHICS := ["Akıcı", "Dengeli", "Güzel"]
const LINES := [720.0, 900.0, 1440.0]     # 3D görüntünün en çok kaç satır çizileceği
const SETTINGS := "user://ayar.cfg"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	Sfx.buses()
	_load_volume()
	screens = Screens.new()
	add_child(screens)
	net = Net.new()
	net.name = "Net"
	net.main = self
	add_child(net)
	net.changed.connect(func(): if screens.kind == "room": show_room())
	net.joined.connect(func(): guest_wait("Odaya girildi, sefer yükleniyor..."))
	net.lost.connect(_on_lost)
	net.trying.connect(guest_wait)
	_load_graphics()
	get_window().size_changed.connect(_apply_graphics)
	show_title()


func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"run": [KEY_SHIFT], "interact": [KEY_E], "view": [KEY_V], "help": [KEY_TAB],
		"reg_up": [KEY_R], "reg_down": [KEY_F], "brake_up": [KEY_T], "brake_down": [KEY_G],
		"whistle": [KEY_H], "drop": [KEY_Q], "pistol": [KEY_X], "rules": [KEY_K], "crouch": [KEY_C], "case": [KEY_J], "news": [KEY_N],
		"approve": [KEY_1, KEY_KP_1], "reject": [KEY_2, KEY_KP_2],
		"ask1": [KEY_3, KEY_KP_3], "ask2": [KEY_4, KEY_KP_4], "ask3": [KEY_5, KEY_KP_5], "graphics": [KEY_O],
		"posters": [KEY_B], "lantern": [KEY_L], "heal": [KEY_Y],
		"slot1": [KEY_1, KEY_KP_1], "slot2": [KEY_2, KEY_KP_2], "slot3": [KEY_3, KEY_KP_3], "slot4": [KEY_4, KEY_KP_4],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for code in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)
	var buttons := {"primary": MOUSE_BUTTON_LEFT, "secondary": MOUSE_BUTTON_RIGHT}
	for action in buttons:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var ev := InputEventMouseButton.new()
		ev.button_index = buttons[action]
		InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- ses

const VOLUMES := [["Master", "Genel ses"], ["Tren", "Tren (lokomotif, vagon, fren, düdük)"], ["Hava", "Yağmur ve gök gürültüsü"], ["Savas", "Savaş (silah, bomba, megafon)"]]
var volume := {"Master": 1.0, "Tren": 1.0, "Hava": 1.0, "Savas": 1.0}


func _load_volume() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	for bus: String in volume:
		volume[bus] = clampf(float(cfg.get_value("ses", bus, volume[bus])), 0.0, 1.0)
		Sfx.set_volume(bus, volume[bus])


func set_volume(bus: String, share: float) -> void:
	volume[bus] = share
	Sfx.set_volume(bus, share)


func _save_volume() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	for bus: String in volume:
		cfg.set_value("ses", bus, volume[bus])
	cfg.save(SETTINGS)


## Ayarlar: ana ekrandan ya da oyunda Esc ile. Tek başınayken oyunu durdurur.
func show_menu() -> void:
	var playing: bool = day != null or home != null
	var box = screens.begin("menu", UI.DARK, 560, 0.62 if playing else 1.0)
	var pale := Color(0.92, 0.9, 0.82)
	UI.label(box, "AYARLAR", 34, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box, Color(0.95, 0.82, 0.5))
	for info: Array in VOLUMES:
		var bus: String = info[0]
		var row := UI.hbox(box, 12)
		UI.text(row, info[1], 18, pale, 320)
		var amount := UI.label(row, "%%%d" % roundi(volume[bus] * 100.0), 18, Color(1.0, 0.86, 0.45), HORIZONTAL_ALIGNMENT_RIGHT)
		amount.custom_minimum_size = Vector2(60, 0)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = volume[bus]
		slider.custom_minimum_size = Vector2(540, 26)
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(func(v: float): set_volume(bus, v); amount.text = "%%%d" % roundi(v * 100.0))
		slider.drag_ended.connect(func(_changed): _save_volume())
		box.add_child(slider)
	UI.rule(box, Color(0.95, 0.82, 0.5))
	var back := show_title if not playing else Callable()
	screens.buttons(box, [["Devam et" if playing else "Geri", func(): _save_volume(); if back.is_valid(): back.call()],
			["Grafik: " + GRAPHICS[graphics], func(): cycle_graphics(); show_menu()]])
	if playing and (not net.active or net.hosting):
		screens.buttons(box, [["Zorluk: %s (%%%d dolu)" % [State.LEVELS[state.level][0], roundi(state.fill() * 100.0)], func(): cycle_level(); show_menu()]])
		UI.text(box, "Yeni zorluk sıradaki duraktan başlar.", 15, Color(0.75, 0.73, 0.66), 540, HORIZONTAL_ALIGNMENT_CENTER)
	if net.hosting and net.code != "":      # sefer başladıktan sonra gelene de verilebilsin
		screens.buttons(box, [["Oda kodunu kopyala", func(): DisplayServer.clipboard_set(net.code); show_menu()]])
		UI.text(box, net.code, 16, Color(0.6, 1.0, 0.65), 540, HORIZONTAL_ALIGNMENT_CENTER)
	if playing:
		screens.buttons(box, [["Odadan ayrıl" if net.active and not net.hosting else ("Odayı kapat, ana ekran" if net.active else "Ana ekrana dön"), show_title]])
		UI.text(box, "Oyun her günün başında kaydedilir. Çıkarsan bu gün baştan başlar." if not net.active or net.hosting else "Oyun durmaz, tren yoluna devam eder.",
				15, Color(0.75, 0.73, 0.66), 540, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- grafik

func _load_graphics() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		graphics = clampi(int(cfg.get_value("grafik", "seviye", 1)), 0, 2)
	_apply_graphics()


## Tam ekranda (özellikle Retina'da) 3D görüntü daha az noktayla çizilir; yazılar net kalır.
func _apply_graphics() -> void:
	var view := get_viewport()
	var height := maxf(float(get_window().size.y), 1.0)
	view.scaling_3d_scale = clampf(LINES[graphics] / height, 0.4, 1.0) * _relief
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][graphics]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][graphics], true)
	if day != null:
		day.weather.moon.shadow_enabled = graphics == 2


func cycle_graphics() -> void:
	graphics = (graphics + 1) % 3
	_relief = 1.0
	_slow = 0
	_apply_graphics()
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("grafik", "seviye", graphics)
	cfg.save(SETTINGS)


## Üç saniye üst üste 45 FPS altında kalırsa çözünürlüğü bir kademe düşürür.
func _process(delta: float) -> void:
	_second += delta
	if _second < 1.0:
		return
	_second = 0.0
	if day == null or screens.is_open or DisplayServer.get_name() == "headless" or not get_window().has_focus():
		_slow = 0
		return
	_slow = _slow + 1 if Engine.get_frames_per_second() < 45.0 else 0
	if _slow >= 3 and _relief > 0.6:
		_slow = 0
		_relief -= 0.15
		_apply_graphics()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("graphics") and day != null and not screens.is_open:
		cycle_graphics()
		day.notify("Grafik: %s   (%d FPS)" % [GRAPHICS[graphics], Engine.get_frames_per_second()])
		return
	if screens.is_open or (day == null and home == null):
		return
	var inspecting: bool = day != null and day.ui_open()
	if event.is_action_pressed("help") and day != null:
		day.hud.toggle_help()
	elif event.is_action_pressed("ui_cancel") and not inspecting:
		show_menu()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not inspecting \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var current = day.player if day != null else home
		current.click_blocked = true
		if day != null:
			day.hud.hide_help()


func _clear() -> void:
	screens.close()
	for node in [day, home]:
		if node != null:
			remove_child(node)
			node.queue_free()
	day = null
	home = null


func _capture() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- ekranlar

func show_title() -> void:
	net.leave()
	_clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var box = screens.begin("title", UI.DARK, 560, 1.0)
	UI.label(box, "KARAYEL EKSPRESİ", 46, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(box, "Buharlı Tren  •  1914 – 1918", 20, Color(0.9, 0.88, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box, Color(0.95, 0.82, 0.5))
	var saved := state.saved_day()
	var actions: Array = [["Yeni oyun", choose_level]]
	if saved > 0:
		actions.push_front(["Devam et (%d. gün)" % saved, continue_game])
	screens.buttons(box, actions)
	screens.buttons(box, [["Arkadaşlarla oyna", show_friends], ["Nasıl oynanır", show_howto]])
	screens.buttons(box, [["Ayarlar (ses, grafik)", show_menu]])
	UI.label(box, "Sürüm " + FileAccess.get_file_as_string("res://surum.txt").strip_edges(), 14, Color(0.6, 0.57, 0.5), HORIZONTAL_ALIGNMENT_CENTER)


func show_howto() -> void:
	screens.message_page("howto", "NASIL OYNANIR", Screens.HOWTO, [["Geri", show_title]])


# ---------------------------------------------------------------- arkadaşlarla oynama

func _field(box: Node, text: String, hint: String) -> LineEdit:
	var line := LineEdit.new()
	line.text = text
	line.placeholder_text = hint
	line.custom_minimum_size = Vector2(0, 44)
	line.add_theme_font_size_override("font_size", 20)
	line.context_menu_enabled = false
	box.add_child(line)
	return line


func _saved(key: String) -> String:
	var cfg := ConfigFile.new()
	return cfg.get_value("oda", key, "") if cfg.load(SETTINGS) == OK else ""


var _last_code := ""              # tutmayan kod kutuda kalsın, düzeltilebilsin


func _remember(key: String, value: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("oda", key, value)
	cfg.save(SETTINGS)


func show_friends(note: String = "") -> void:
	net.leave()
	_clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var box = screens.begin("friends", UI.DARK, 620, 1.0)
	UI.label(box, "ARKADAŞLARLA OYNA", 34, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(box, "2–6 kişi, aynı tren. Bir kişi odayı kurar, ötekiler kodla katılır.", 17, Color(0.9, 0.88, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	if note != "":
		UI.text(box, note, 18, Color(1.0, 0.6, 0.45), 600, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box, Color(0.95, 0.82, 0.5))
	UI.label(box, "Adın", 15, Color(0.8, 0.78, 0.7))
	var who := _field(box, _saved("ad"), "Trende görünecek ad")
	who.max_length = 14
	UI.label(box, "Oda kodu (yalnız katılacaksan)", 15, Color(0.8, 0.78, 0.7))
	var where := _field(box, _last_code, "örnek: mavi-tren-gece-yolu")
	screens.buttons(box, [["Odayı ben kuruyorum", func(): host_room(who.text)], ["Odaya katıl", func(): join_room(where.text, who.text)],
			["Geri", show_title]])


func host_room(nick: String, use_tunnel: bool = true, port: int = Net.PORT) -> void:
	_remember("ad", nick)
	var error: String = net.host(nick, use_tunnel, port)
	if error != "":
		show_friends(error)
		return
	show_room()


## Oda ekranı: kod, kimler geldi, başlat.
func show_room() -> void:
	screens.close()
	var box = screens.begin("room", UI.DARK, 680, 1.0)
	UI.label(box, "ODAN HAZIR", 34, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box, Color(0.95, 0.82, 0.5))
	var pale := Color(0.92, 0.9, 0.82)
	match "baglaniyor" if net.tunnel_state in ["yok", "hata", "soruluyor"] and net.trying_second() else net.tunnel_state:
		"bekliyor":
			UI.label(box, "Oda kodu alınıyor...", 22, pale, HORIZONTAL_ALIGNMENT_CENTER)
		"baglaniyor", "soruluyor":
			UI.label(box, "Oda internete açılıyor, birazdan kodun çıkacak...", 22, pale, HORIZONTAL_ALIGNMENT_CENTER)
		"yayiliyor":
			UI.label(box, "ODA KODU (şimdiden gönderebilirsin)", 16, pale, HORIZONTAL_ALIGNMENT_CENTER)
			UI.text(box, net.code, 28, Color(1.0, 0.85, 0.45), 660, HORIZONTAL_ALIGNMENT_CENTER)
			UI.text(box, "Oda açıldı, adresin internete yayılması bekleniyor. Cloudflare'de bu ara 2–15 dakika sürebiliyor. Arkadaşın kodu yazıp beklesin, hazır olunca kendiliğinden girer.\nODAYI KAPATMA: yeniden kurarsan kod değişir, beklemek baştan başlar.", 17, Color(1.0, 0.75, 0.5), 660, HORIZONTAL_ALIGNMENT_CENTER)
		"hazir":
			UI.label(box, "ODA KODU (arkadaşlarına gönder)", 16, pale, HORIZONTAL_ALIGNMENT_CENTER)
			UI.text(box, net.code, 28, Color(0.6, 1.0, 0.65), 660, HORIZONTAL_ALIGNMENT_CENTER)
			UI.label(box, "Elle yazdırma: kopyala, gönder, o yapıştırsın. Kod her oda kuruşta değişir.", 15, Color(0.75, 0.73, 0.66), HORIZONTAL_ALIGNMENT_CENTER)
		"yok":
			UI.text(box, "İnternetten oynamak için bilgisayarında ücretsiz \"cloudflared\" programı olmalı. Yalnız odayı kuranda gerekir.\n\nKurulumu README dosyasında \"Arkadaşlarla oynamak\" başlığında, tek satır komut. İnen cloudflared dosyası İndirilenler klasöründe kalsın.\n\nKurduktan sonra geri dönüp odayı yeniden kur.",
					18, Color(1.0, 0.75, 0.5), 660)
		"hata":
			UI.text(box, "Oda internete açılamadı. Güvenlik duvarı ya da virüs programı cloudflared'i engelliyor olabilir. Geri dönüp yeniden dene, olmazsa telefonunun internetini paylaş.", 18, Color(1.0, 0.6, 0.45), 660, HORIZONTAL_ALIGNMENT_CENTER)
	var here := Net.local_address()
	if here != "":
		UI.label(box, "Aynı Wi-Fi'daki arkadaşın kod yerine şunu da yazabilir:  %s" % here, 15, Color(0.75, 0.73, 0.66), HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box, Color(0.95, 0.82, 0.5))
	var names := PackedStringArray([net.nick + " (sen)"])
	for id in net.friends:
		names.append(net.friends[id])
	UI.text(box, "Trendekiler (%d/%d):  %s" % [names.size(), Net.MAX_PLAYERS, ", ".join(names)], 20, Color.WHITE, 660, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(box, "Sefer başladıktan sonra da katılabilirler.", 15, Color(0.75, 0.73, 0.66), HORIZONTAL_ALIGNMENT_CENTER)
	var actions: Array = [["Yeni oyun", choose_level]]
	var saved := state.saved_day()
	if saved > 0:
		actions.push_front(["Devam et (%d. gün)" % saved, continue_game])
	if net.code != "":
		actions.append(["Kodu kopyala", func(): DisplayServer.clipboard_set(net.code); show_room()])
	actions.append(["Vazgeç", show_title])
	screens.buttons(box, actions)


func join_room(where: String, nick: String) -> void:
	_remember("ad", nick)
	_last_code = where.strip_edges()
	var error: String = net.join(where, nick)
	if error != "":
		show_friends(error)
		return
	guest_wait("Odaya bağlanılıyor...")


func guest_wait(text: String) -> void:
	_clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var box = screens.begin("wait", UI.DARK, 560, 1.0)
	UI.label(box, "KARAYEL EKSPRESİ", 34, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	UI.text(box, text, 20, Color(0.92, 0.9, 0.82), 540, HORIZONTAL_ALIGNMENT_CENTER)
	screens.buttons(box, [["Odadan ayrıl", show_title]])


func start_guest_day() -> void:
	_clear()
	day = Day.new()
	day.state = state
	day.screens = screens
	day.guest = true
	net.on_day(day)
	add_child(day)
	_apply_graphics()
	screens.message_page("morning", "%d. GECE — %s" % [state.day, Data.date_text(day.day_data["date"])],
			"Trene bindin! Oda sahibi: %s.\n\nHerkes her işi yapabilir: biri sürer, biri kömür atar, biri evrak bakar, biri mutfağa koşar. Kazandığınız para ortak.\n\nTab: bütün tuşlar" % net.friends.get(1, ""),
			[["Göreve başla", _capture]])


## Arkadaş da eve gelir: aileyle konuşur, deftere bakar.
func start_guest_home(data: Dictionary) -> void:
	_clear()
	state.unpack(data["state"])
	home = Home.new()
	home.guest = true
	home.net = net
	home.state = state
	home.screens = screens
	add_child(home)
	screens.message_page("payday", "YEVMİYE", data["text"], [["Eve gir", _capture]])


func guest_night(text: String) -> void:
	if home == null:
		return
	home.done = true
	screens.message_page("night", "GECE", text + "\n\nYeni gece başlayınca kendiliğinden trene bineceksin.", [["Bekle", Callable()]])


func guest_over(text: String) -> void:
	guest_wait(text)


func _on_lost(reason: String) -> void:
	show_friends(reason)


# ---------------------------------------------------------------- oyun akışı

## Yeni oyundan önce: tren ne kadar dolu olsun?
func choose_level() -> void:
	var box = screens.begin("level", UI.DARK, 760, 1.0)
	UI.label(box, "ZORLUK", 34, Color(0.95, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(box, Color(0.95, 0.82, 0.5))
	for info: Array in State.LEVELS:
		var row := UI.hbox(box, 14)
		var title := UI.label(row, info[0], 21, Color(1.0, 0.86, 0.45))
		title.custom_minimum_size = Vector2(110, 0)
		var part := UI.label(row, "%%%d dolu" % roundi(info[1] * 100.0), 19, Color.WHITE)
		part.custom_minimum_size = Vector2(110, 0)
		UI.text(row, info[2], 17, Color(0.85, 0.83, 0.75), 500)
	UI.label(box, "Sipariş sıklığı hepsinde aynıdır.", 16, Color(0.85, 0.83, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(box, "Sonradan da değiştirebilirsin: Esc → Zorluk", 15, Color(0.75, 0.73, 0.66), HORIZONTAL_ALIGNMENT_CENTER)
	var actions: Array = []
	for i in State.LEVELS.size():
		actions.append([State.LEVELS[i][0], func(): state.level = i; new_game()])
	screens.buttons(box, actions)
	screens.buttons(box, [["Geri", show_room if net.active and net.hosting else show_title]])


func cycle_level() -> void:
	state.change_level((state.level + 1) % State.LEVELS.size())


func new_game() -> void:
	state.erase_save()
	state.new_game()
	screens.message_page("intro", "HAYDARPAŞA, 1914", INTRO, [["İşe başla", start_day]])


func continue_game() -> void:
	if not state.load_game():
		state.new_game()
	start_day()


func start_day() -> void:
	_clear()
	state.save_game()
	day = Day.new()
	day.process_mode = Node.PROCESS_MODE_PAUSABLE
	day.state = state
	day.screens = screens
	day.day_finished.connect(_on_day_finished, CONNECT_DEFERRED)
	day.game_over.connect(_on_game_over, CONNECT_DEFERRED)
	day.net = net
	add_child(day)
	net.on_day(day)
	_apply_graphics()
	var data: Dictionary = day.day_data
	screens.date_card(state.day, data["date"], _morning.bind(data))


func _morning(data: Dictionary) -> void:
	screens.message_page("morning", "%d. GECE — %s" % [state.day, Data.date_text(data["date"])],
			"Sefer: Haydarpaşa → İzmit → Eskişehir → Haydarpaşa\n\nGündüz hatlar düşman uçaklarının gözü önünde; bu yüzden yalnız gece yol alıyoruz. Fırtına var.\n\nİnterkom çalıyor: emirleri al, yazıcıdan ilanları topla. Hazır olunca düdüğü çal.",
			[["Göreve başla", _capture]])


var payday := ""


func _on_day_finished(result: Dictionary) -> void:
	var before: int = state.money
	var gain := net_result(result)
	state.money = maxi(0, before + gain)
	state.cash = result["kept"]
	state.quota_short = result["short"]
	if result["short"] > 0:
		state.quota_missed += 1
		if state.quota_missed > QUOTA_CHANCES:
			_on_game_over("Trenin kotası üçüncü kez dolmadı. Umum Müdürlük seni işten attı; Karayel artık başka bir makinistin.")
			return
	var stats: Dictionary = result["stats"]
	state.caught_total += stats["caught"]
	state.caught_yesterday = stats["caught"]
	state.slipped_yesterday = stats["slipped"]
	_clear()
	home = Home.new()
	home.process_mode = Node.PROCESS_MODE_PAUSABLE
	home.net = net
	home.state = state
	home.screens = screens
	home.finished.connect(_on_home_done, CONNECT_DEFERRED)
	add_child(home)
	var till := "Trenin kasası:  %d kr   (kota %d kr)\n" % [result["cash"], result["quota"]]
	till += "Kota eksiği, maaştan:  −%d kr" % result["short"] if result["short"] > 0 else "Kota tamam. Trende kalan:  %d kr" % result["kept"]
	payday = "%s\n\nYevmiye:  +%d kr\nBahşiş:  +%d kr\nİkramiye:  +%d kr\nCeza ve masraf:  −%d kr\n\nBugünün neti:  %+d kr\nKesede:  %d kr\n\nDenetlenen yolcu: %d   •   Yakalanan suçlu: %d   •   Kaçan: %d" % [
			till, result["salary"], result["tips"], result["rewards"], result["fines"], gain, state.money,
			stats["checked"], stats["caught"], stats["slipped"]]
	if result["short"] > 0:
		payday += "\n\n" + ("İHTAR: Kota dolmadı, eksik maaşından kesildi." if state.quota_missed == 1 else "SON İHTAR: Kota bir daha dolmazsa işten atılacaksın.")
	net.to_all("home", {"state": state.pack(), "text": payday})
	var text := payday
	screens.message_page("payday", "YEVMİYE", text, [["Eve gir", _capture]])


func net_result(result: Dictionary) -> int:
	return result["salary"] - result["short"] + result["tips"] + result["rewards"] - result["fines"]


func _on_home_done(over: String) -> void:
	if over != "":
		_on_game_over(over)
	elif state.day >= Data.DAYS.size():
		_show_ending()
	else:
		state.day += 1
		start_day()


func _on_game_over(reason: String) -> void:
	var survived := state.day
	state.erase_save()
	_clear()
	net.to_all("over", "OYUN BİTTİ\n\n%s\n\nOda sahibi yeni oyun başlatırsa kendiliğinden katılırsın." % reason)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	screens.message_page("over", "OYUN BİTTİ", "%s\n\n%d. güne kadar dayandın. Toplam %d sahte evrak yakaladın." % [
			reason, survived, state.caught_total], [["Yeni oyun", choose_level], ["Ana ekran", show_title]])


func _show_ending() -> void:
	state.erase_save()
	_clear()
	net.to_all("over", "HARP BİTTİ! Karayel dört yılı sizinle geçirdi. Tebrikler.")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var sick := 0
	for person: Dictionary in state.family:
		if person["sick"] > 0:
			sick += 1
	var family := "Ailen sağ salim yanında." if sick == 0 else "Evde hâlâ %d hasta var, ama hep beraberiz." % sick
	screens.message_page("ending", "HARP BİTTİ", "Dört uzun yıl geride kaldı. %s\n\nKesede %d kuruşun var, %d sahte evrak yakaladın.\n\nTrenler bu defa askerleri evlerine taşıyor." % [
			family, state.money, state.caught_total], [["Ana ekran", show_title]])
