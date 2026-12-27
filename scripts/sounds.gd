extends Node
## Kayıtlardan gelen tren sesleri: lokomotif, vagon içi, vagon arası, fren.
## Hepsi oyuncunun bulunduğu yere göre açılıp kısılır.

const Sfx = preload("res://scripts/sfx.gd")

# --- Ses ayarları (dB) ---
const LOCO_DB := 0.0              # lokomotif, kabindeyken
const CABIN_DB := -5.0            # vagonların içindeki ses
const GAP_DB := -2.0              # vagon arasındaki açık geçit
const BRAKE_DB := -3.0            # fren
const WHISTLE_DB := -2.0          # düdük
const RAIN_DB := -6.0             # dışarıdaki yağmur
const WINDOW_DB := -8.0           # cama vuran yağmur
const THUNDER_DB := -3.0          # gök gürültüsü
const TOP_SPEED := 17.0           # m/sn: bu hızda kayıttaki en hızlı bölüme gelinir
const LOOP_FROM := 34.5           # kayıtta son hızın döndüğü bölüm (sn)
const LOOP_TO := 78.0
## Lokomotif kaydındaki her "çuf"un başladığı an (sn). Hızlanırken ileri, yavaşlarken geri
## doğru sırayla çalınır; sabit hızda aynı bölgede kalır.
const CHUFFS := [0.37, 2.05, 3.42, 4.61, 5.76, 6.74, 7.74, 8.67, 9.54, 10.36, 11.17, 11.92, 12.66, 13.35,
		14.02, 14.70, 15.38, 16.06, 16.70, 17.38, 18.04, 18.70, 19.35, 19.96, 20.59, 21.17, 21.75, 22.33, 22.88,
		23.38, 23.90, 24.43, 24.93, 25.40, 25.88, 26.35, 26.81, 27.28, 27.73, 28.18, 28.64, 29.06, 29.52, 29.96,
		30.42, 30.84, 31.28, 31.72, 32.16, 32.57, 33.00, 33.42, 33.85]

var day
var train
var player
var chuff := -1                   # çalan çuf (-1: susuyor, CHUFFS.size(): son hız döngüsü)

var _loco: Array = []             # sırayla kullanılan iki çalar
var _gain := [0.0, 0.0]
var _active := 0
var _left := 0.0                  # sıradaki çufa kalan süre
var _cross := 14.0                # geçiş hızı (1/sn)
var _loco_level := 0.0
var _smooth := -30.0
var _cabin: AudioStreamPlayer
var _gap: AudioStreamPlayer
var _brake: AudioStreamPlayer
var _brake_end: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _window: AudioStreamPlayer
var _thunder: AudioStreamPlayer
var _horn := {}                   # "yakin" / "uzak" -> {kisa, uzun, son}
var _horn_time := -1.0            # düdük kaç sn'dir basılı (-1: değil)
var _horn_near := 1.0             # 1: kabinde (yakın kayıt), 0: uzakta (uzak kayıt)
var _levels := {"cabin": 0.0, "gap": 0.0, "brake": 0.0, "rain": 0.0, "window": 0.0}
var _filter: AudioEffectLowPassFilter
var _rng := RandomNumberGenerator.new()


func setup(the_day) -> void:
	day = the_day
	train = day.train
	player = day.player
	_rng.randomize()
	Sfx.buses()
	_filter = AudioServer.get_bus_effect(AudioServer.get_bus_index("Lokomotif"), 0)
	for i in 2:
		_loco.append(Sfx.player(self, Sfx.file("lokomotif"), -80.0))
	_cabin = Sfx.player(self, Sfx.file("vagon_ici", true), -80.0)
	_gap = Sfx.player(self, Sfx.file("vagon_arasi", true), -80.0)
	_brake = Sfx.player(self, Sfx.file("fren", true), -80.0)
	_brake_end = Sfx.player(self, Sfx.file("fren_son"), -80.0)
	_rain = Sfx.player(self, Sfx.file("yagmur_dis", true), -80.0)
	_window = Sfx.player(self, Sfx.file("yagmur_cam", true), -80.0)
	_thunder = Sfx.player(self, Sfx.file("gok_gurultusu"), THUNDER_DB)
	day.weather.flashed.connect(_on_flash)
	for where: String in ["yakin", "uzak"]:
		var long: AudioStreamOggVorbis = Sfx.file("duduk_%s_uzun" % where, true)
		long.loop_offset = LONG_START[where]
		_horn[where] = {"kisa": Sfx.player(self, Sfx.file("duduk_%s_kisa" % where), -80.0),
				"uzun": Sfx.player(self, long, -80.0), "son": Sfx.player(self, Sfx.file("duduk_%s_son" % where), -80.0)}
	for p: AudioStreamPlayer in [_rain, _window, _thunder]:
		p.bus = "Hava"
	for p: AudioStreamPlayer in [_cabin, _gap]:
		p.bus = "Tren"
	for set: Dictionary in _horn.values():
		for p: AudioStreamPlayer in set.values():
			p.bus = "Tren"
	for p: AudioStreamPlayer in [_loco[0], _loco[1], _brake, _brake_end]:
		p.bus = "Lokomotif"
		p.max_polyphony = 1


const SHORT_PRESS := 0.42          # bundan kısa basış: kısa düdük
const LONG_START := {"yakin": 0.48, "uzak": 0.46}      # uzun kayıtta dönen bölümün başı


## Kısa basış tek kısa düdük; basılı tutulursa bırakana kadar uzun düdük.
func _update_horn(delta: float, near: bool) -> void:
	_horn_near = move_toward(_horn_near, 1.0 if near else 0.0, delta * 2.0)
	var on: bool = train.whistling and train.pressure > 1.0
	if on and _horn_time < 0.0:
		_horn_time = 0.0
		for set: Dictionary in _horn.values():
			set["son"].stop()
			set["uzun"].stop()
			set["kisa"].play()
	elif on:
		var before := _horn_time
		_horn_time += delta
		if before < SHORT_PRESS and _horn_time >= SHORT_PRESS:
			for set: Dictionary in _horn.values():
				set["uzun"].play(0.25)
	elif _horn_time >= 0.0:
		if _horn_time >= SHORT_PRESS:
			for set: Dictionary in _horn.values():
				set["uzun"].stop()
				set["son"].play()
		_horn_time = -1.0
	var held := _horn_time >= SHORT_PRESS
	for where: String in _horn:
		var weight := _horn_near if where == "yakin" else 1.0 - _horn_near
		var db := WHISTLE_DB + linear_to_db(maxf(sqrt(weight), 0.0001))
		_horn[where]["uzun"].volume_db = db
		_horn[where]["son"].volume_db = db
		# Uzun düdüğe geçince kısa kaydın sönüşü altta duyulmasın
		var short: AudioStreamPlayer = _horn[where]["kisa"]
		short.volume_db = move_toward(short.volume_db, -80.0, delta * 260.0) if held else db


func _on_flash() -> void:
	_thunder.pitch_scale = _rng.randf_range(0.9, 1.05)
	_thunder.play()


## Hıza karşılık kayıttaki an (sn).
static func moment(speed: float) -> float:
	return CHUFFS[-1] * pow(clampf(absf(speed) / TOP_SPEED, 0.0, 1.0), 0.85)


static func nearest(time: float) -> int:
	var best := 0
	for i in CHUFFS.size():
		if absf(CHUFFS[i] - time) < absf(CHUFFS[best] - time):
			best = i
	return best


## Diğer çalara geçer; ikisi arasında kısa bir yumuşatma olur.
func _jump(time: float, seconds: float) -> void:
	_active = 1 - _active
	_cross = 1.0 / seconds
	(_loco[_active] as AudioStreamPlayer).play(time)


func _update_loco(delta: float, level: float) -> void:
	var speed: float = absf(train.speed)
	if speed < 0.25:
		if chuff >= 0:
			chuff = -1
		_loco_level = move_toward(_loco_level, 0.0, delta * 1.5)
	else:
		_loco_level = move_toward(_loco_level, 1.0, delta * 4.0)
		var want := nearest(moment(speed))
		var last := CHUFFS.size()
		_left -= delta
		if chuff < 0:
			chuff = want
			_start_chuff(0.02)
		elif chuff == last:      # son hız: kaydın sonu döner durur
			var p: AudioStreamPlayer = _loco[_active]
			if want < last - 3:
				chuff = want
				_start_chuff(0.12)
			elif p.get_playback_position() > LOOP_TO or not p.playing:
				_jump(LOOP_FROM, 0.8)
		elif _left <= 0.0:
			if want >= last - 1 and chuff >= last - 3:
				if chuff != last - 1:
					_jump(CHUFFS[-1], 0.1)
				chuff = last
				return
			var next := want
			if want > chuff and want - chuff <= 3:      # ağır ağır hızlanıyor: kayıt olduğu gibi aksın
				next = chuff + 1
			elif want < chuff and chuff - want <= 3:     # yavaşlıyor: bir önceki çufa
				next = chuff - 1
			elif want == chuff:                          # sabit hız: komşu çuflar arasında gezin
				next = clampi(chuff + (1 if _rng.randf() < 0.5 else -1), 0, last - 1)
			var flows := next == chuff + 1
			chuff = next
			if flows:
				_left += CHUFFS[chuff + 1] - CHUFFS[chuff] if chuff + 1 < last else 0.42
			else:
				_start_chuff(0.07)
	for i in 2:
		_gain[i] = move_toward(_gain[i], 1.0 if i == _active else 0.0, delta * _cross)
		var p: AudioStreamPlayer = _loco[i]
		var g: float = _gain[i] * _loco_level * db_to_linear(level)
		p.volume_db = linear_to_db(maxf(g, 0.0001))
		if p.playing and (_loco_level <= 0.0 or (i != _active and _gain[i] <= 0.0)):
			p.stop()


func _start_chuff(seconds: float) -> void:
	_jump(CHUFFS[chuff], seconds)
	_left = CHUFFS[chuff + 1] - CHUFFS[chuff] if chuff + 1 < CHUFFS.size() else 0.42


func _loop(p: AudioStreamPlayer, id: String, target: float, db: float, delta: float, rate := 3.0) -> void:
	_levels[id] = move_toward(_levels[id], target, delta * rate)
	if _levels[id] > 0.002:
		p.volume_db = db + linear_to_db(_levels[id])
		if not p.playing:
			p.play()
	elif p.playing:
		p.stop()


func update(delta: float) -> void:
	var s: float = player.pos.y
	train.listener_s = s
	var where: String = train.place_of(s)
	if player.outside:
		where = "dis"
	elif player.on_platform():
		where = "peron"
	elif s < 6.25:
		where = "burun"      # lokomotifin dış geçidi
	var moving := clampf(absf(train.speed) / 12.0, 0.0, 1.0)

	# Açık bir vagon kapısının yakınında dışarının sesi içeri dolar
	var leak := 0.0
	if where == "vagon":
		for door: Dictionary in train.doors:
			leak = maxf(leak, float(door["amount"]) * clampf(1.0 - absf(s - float(door["s"])) / 6.0, 0.0, 1.0))

	# Lokomotif: kabinde gür, arkaya gittikçe kısık, ama hiç susmaz
	var level: float = {"loko": 0.0, "tender": -3.0, "dis": -3.0, "peron": -5.0}.get(where, 0.0)
	var cutoff: float = {"vagon": lerpf(1100.0, 6000.0, leak), "gecit": 7000.0}.get(where, 18000.0)
	if where in ["vagon", "gecit"]:
		level = lerpf(-6.0, -15.0, clampf((s - 15.0) / 70.0, 0.0, 1.0)) - (3.0 * (1.0 - leak) if where == "vagon" else 0.0)
	if train.regulator < 0.04:
		level -= 4.0      # gaz kapalı, tren kendi hızıyla gidiyor
	_filter.cutoff_hz = lerpf(_filter.cutoff_hz, cutoff, minf(delta * 6.0, 1.0))
	_smooth = lerpf(_smooth, level, minf(delta * 5.0, 1.0))
	_update_loco(delta, LOCO_DB + _smooth)

	# Arkada kopup duran vagondaysan yol sesi onun hızına uyar
	var rolling := moving
	if train.split >= 0 and s > float(train.joints[train.split]["to"]):
		rolling = clampf(absf(train.tail_speed) / 12.0, 0.0, 1.0)
	_cabin.pitch_scale = lerpf(0.88, 1.03, rolling)
	_gap.pitch_scale = lerpf(0.85, 1.05, rolling)
	var swell := sqrt(rolling)
	_loop(_cabin, "cabin", swell * {"vagon": 1.0, "tender": 0.35, "loko": 0.2, "gecit": 0.3}.get(where, 0.0), CABIN_DB, delta)
	_loop(_gap, "gap", swell * {"vagon": 0.04 + 0.55 * leak, "tender": 0.45, "gecit": 1.0, "dis": 0.3, "loko": 0.08}.get(where, 0.0), GAP_DB, delta, 4.0)

	# Yağmur: dışarıda üstüne, içeride camlara vurur
	var closed_in: bool = where in ["vagon", "loko"]
	_loop(_rain, "rain", 0.05 + 0.5 * leak if closed_in else 1.0, RAIN_DB, delta)
	_loop(_window, "window", 1.0 if closed_in else 0.0, WINDOW_DB, delta)
	_thunder.volume_db = THUNDER_DB - (6.0 * (1.0 - leak) if closed_in else 0.0)
	_update_horn(delta, where in ["loko", "burun", "tender"])

	# Fren: çekili olduğu sürece, tren durana kadar; her yerden duyulur
	var squeal: float = clampf(train.brake * 1.6, 0.0, 1.0) * clampf(absf(train.speed) / 2.5, 0.0, 1.0) if train.brake > 0.05 else 0.0
	if squeal > 0.0:
		squeal = maxf(squeal, 0.35)
	var before: float = _levels["brake"]
	var near: float = {"loko": 0.0, "vagon": -5.0, "gecit": -1.0, "peron": -4.0}.get(where, -2.0)
	_loop(_brake, "brake", squeal, BRAKE_DB + near, delta, 5.0)
	if squeal <= 0.0 and before > 0.2 and not _brake_end.playing:      # son gıcırtı
		_brake_end.volume_db = BRAKE_DB + near - 4.0
		_brake_end.play()

